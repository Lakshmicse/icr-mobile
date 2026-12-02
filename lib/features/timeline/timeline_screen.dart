import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/util/links.dart' show showMessage;
import '../feed/feed_models.dart';
import '../feed/widgets/home_header.dart';
import '../shell/app_shell.dart';
import '../shell/icr_bottom_nav.dart' show AppTab;
import 'card/li_post_card.dart';
import 'composer/post_composer.dart';
import 'data/timeline_models.dart';
import 'look/li_icons.dart';
import 'look/li_look.dart';
import 'modules/timeline_module.dart';
import 'timeline_controller.dart';
import 'timeline_nav.dart';

/// Home: LinkedIn's Android home timeline (HOME_TIMELINE.md §1.4-§1.7, §1.13), over the API the website's timeline
/// reads. It reads [TimelineController] and [TimelineNav] from `TimelineScope` above it.
///
/// - The white status bar, then LinkedIn's top bar ([HomeHeader]) as a floating header: it scrolls away going down
///   and comes back on any upward scroll (snapping when the finger lifts), and while it is fully away the 6 dp shadow
///   of spec §1.1 sits under the status bar ([LiStatusShadow]).
/// - The feed on LinkedIn's #E9E3DC with 4 dp (11 px) above the first card and between every two: the posts
///   ([LiPostCard]) and, after the 1st, 3rd, 5th, 7th, 10th and 14th, the rows between posts ([TimelineModule]).
/// - Pull to refresh; the next page asked for well before the end; the "New posts" pill under the bar; grey cards
///   while page 1 is read, the error and empty states, and the website's end line (`web_behaviour.md` §2.2, §2.5).
/// - What the reader looks at (`web_behaviour.md` §11): a card is on screen while at least half of it shows, or a
///   part of it 45 % of the list's height; the controller is told as cards come and go, and whether Home is shown at
///   all (another tab, the drawer, Discover or a page over it hides it).
///
/// The Saathi button, the bottom bar and the profile drawer stay ICR's: the shell around it draws them.
class TimelineScreen extends StatefulWidget {
  const TimelineScreen({super.key, required this.viewer});

  /// The reader as the header draws them (photo, initials). A new photo or name is put on their own posts at once.
  final FeedAuthor viewer;

  /// How far ahead of the end the next page is asked for: about a screen and a half of LinkedIn's phone.
  static const loadMoreWithin = 1200.0;

  /// A card counts as on screen with this share of it visible (`web_behaviour.md` §11) ...
  static const visibleShare = 0.5;

  /// ... or with a visible part this share of the list's height (a card taller than two screens).
  static const screenShare = 0.45;

  /// The pill's distance below the bar, or below the status bar while the bar is away.
  static const pillTop = 8.0;

  @override
  State<TimelineScreen> createState() => _TimelineScreenState();
}

class _TimelineScreenState extends State<TimelineScreen> with TickerProviderStateMixin {
  final _scroll = ScrollController();
  final _listKey = GlobalKey();

  /// How much of the bar has scrolled away (0 shown, [HomeHeader.height] gone), as its header last laid it out.
  double _shrink = 0;
  bool _barScheduled = false;

  /// The bar is fully away: the status bar's shadow shows.
  final _barGone = ValueNotifier<bool>(false);

  /// How much of the bar shows, for the pill under it.
  final _barShown = ValueNotifier<double>(HomeHeader.height);

  final _probes = <String, _SignalProbeState>{};
  bool _measureScheduled = false;

  TimelineController? _controller;
  ValueListenable<AppTab?>? _shellTab;
  ValueListenable<TickerModeData>? _ticker;
  bool? _visible;
  String? _shownError;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_scheduleMeasure);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final controller = context.read<TimelineController>();
    if (!identical(controller, _controller)) {
      _controller?.removeListener(_onControllerChanged);
      _controller = controller..addListener(_onControllerChanged);
      _visible = null;
    }
    final shellTab = AppShell.shownTab(context);
    if (!identical(shellTab, _shellTab)) {
      _shellTab?.removeListener(_syncVisibility);
      _shellTab = shellTab?..addListener(_syncVisibility);
    }
    // An opaque page pushed over the shell takes Home offstage, which turns its tickers off: the page covers it.
    final ticker = TickerMode.getValuesNotifier(context);
    if (!identical(ticker, _ticker)) {
      _ticker?.removeListener(_syncVisibility);
      _ticker = ticker..addListener(_syncVisibility);
    }
    _syncVisibility();
  }

  @override
  void activate() {
    super.activate();
    // Moved under another ticker mode: listen to the new one.
    final ticker = TickerMode.getValuesNotifier(context);
    if (!identical(ticker, _ticker)) {
      _ticker?.removeListener(_syncVisibility);
      _ticker = ticker..addListener(_syncVisibility);
      _syncVisibility();
    }
  }

  @override
  void didUpdateWidget(TimelineScreen old) {
    super.didUpdateWidget(old);
    // A new photo or name from the profile page: the reader's own posts and comments are drawn with it at once.
    // After this frame, because telling the controller's listeners rebuilds widgets and this runs while they build.
    final before = old.viewer;
    final now = widget.viewer;
    if (before.id == now.id &&
        (before.name != now.name || before.photo?.url != now.photo?.url || before.photo?.asset != now.photo?.asset)) {
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (mounted) _controller?.restampViewer(widget.viewer);
      });
    }
  }

  @override
  void dispose() {
    _controller?.removeListener(_onControllerChanged);
    _shellTab?.removeListener(_syncVisibility);
    _ticker?.removeListener(_syncVisibility);
    // The cards' probes have already told the controller they left the screen, so their time stops counting; the
    // controller itself goes with the session that made it.
    _scroll.dispose();
    _barGone.dispose();
    _barShown.dispose();
    super.dispose();
  }

  /// Home shows when its tab is the one in front with nothing of the shell over it, and no page covers the shell.
  void _syncVisibility() {
    final tab = _shellTab;
    final visible = (tab == null || tab.value == AppTab.home) && (_ticker?.value.enabled ?? true);
    if (visible == _visible) return;
    _visible = visible;
    _controller?.setVisible(visible);
    if (visible) _scheduleMeasure();
  }

  void _onControllerChanged() {
    _scheduleMeasure();
    final c = _controller;
    if (c == null) return;
    final error = c.error;
    // A refresh that failed while posts are on screen keeps them and says so; with nothing on screen the error
    // state says it instead.
    if (error != null && error != _shownError && c.posts.isNotEmpty) {
      _shownError = error;
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (mounted) showMessage(context, error);
      });
    } else if (error == null) {
      _shownError = null;
    }
  }

  // --- the bar --------------------------------------------------------------------------------------------------

  /// The floating header laid the bar out [shrink] dp away (during layout, so the screen follows after the frame).
  void _barMoved(double shrink) {
    _shrink = shrink;
    if (_barScheduled) return;
    _barScheduled = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _barScheduled = false;
      if (!mounted) return;
      _barGone.value = _shrink >= HomeHeader.height - 0.5;
      _barShown.value = math.max(0, HomeHeader.height - _shrink);
    });
  }

  // --- on screen ----------------------------------------------------------------------------------------------------

  void _register(_SignalProbeState probe) {
    _probes[probe.widget.post.id] = probe;
    _scheduleMeasure();
  }

  void _unregister(_SignalProbeState probe, String id) {
    if (!identical(_probes[id], probe)) return;
    _probes.remove(id);
    if (probe.onScreen) {
      probe.onScreen = false;
      _controller?.noteOffScreen(probe.widget.post);
    }
  }

  /// Measures once, after the frame being drawn: scrolling, a page arriving and a card changing all ask.
  void _scheduleMeasure() {
    if (_measureScheduled || !mounted) return;
    _measureScheduled = true;
    SchedulerBinding.instance.addPostFrameCallback((_) => _measure());
    SchedulerBinding.instance.ensureVisualUpdate();
  }

  void _measure() {
    _measureScheduled = false;
    final controller = _controller;
    if (!mounted || controller == null || _visible != true) return;
    final list = _listKey.currentContext?.findRenderObject();
    if (list is! RenderBox || !list.attached || !list.hasSize) return;
    final listTop = list.localToGlobal(Offset.zero).dy;
    final height = list.size.height;
    // The bar covers the list's top while it shows.
    final top = listTop + (HomeHeader.height - _shrink).clamp(0.0, HomeHeader.height);
    final bottom = listTop + height;
    for (final probe in _probes.values.toList()) {
      final post = probe.widget.post;
      final on = controller.panelOf(post) == null && probe.isOnScreen(top: top, bottom: bottom, screen: height);
      if (on == probe.onScreen) continue;
      probe.onScreen = on;
      on ? controller.noteOnScreen(post) : controller.noteOffScreen(post);
    }
    // Near the end, or a short page that leaves nothing to scroll: the next page.
    if (_scroll.hasClients && _scroll.position.extentAfter < TimelineScreen.loadMoreWithin) {
      unawaited(controller.loadMore());
    }
  }

  // --- actions ------------------------------------------------------------------------------------------------------

  /// The bar's "+": the post box; a post that went up leads the feed (the controller put it there), so the feed goes
  /// back to its top to show it, as LinkedIn's does.
  Future<void> _compose() async {
    final post = await openPostComposer(context);
    if (post == null || !mounted || !_scroll.hasClients) return;
    await _scroll.animateTo(0, duration: const Duration(milliseconds: 350), curve: Curves.easeOutCubic);
  }

  /// The pill: page 1 again (a new ranking), and back to the top of the feed.
  void _showNewPosts() {
    unawaited(_controller?.showNewPosts());
    if (_scroll.hasClients) {
      unawaited(_scroll.animateTo(0, duration: const Duration(milliseconds: 350), curve: Curves.easeOutCubic));
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<TimelineController>();
    final nav = context.read<TimelineNav>();
    final viewer = widget.viewer;
    final header = HomeHeader(
      photo: viewer.photo,
      initials: viewer.initials,
      unread: controller.unread,
      onAvatarTap: () => nav.openAccount(context),
      onBellTap: () => nav.openNotifications(context),
      onSearchTap: () => nav.openSearch(context),
      onCompose: _compose,
      onMessages: () => nav.openMessages(context),
    );
    final statusBar = MediaQuery.paddingOf(context).top;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      // LinkedIn's status bar stays white, the bar on screen or not (spec §1.1).
      value: SystemUiOverlayStyle.dark.copyWith(statusBarColor: LiLook.white),
      child: Material(
        color: LiLook.canvas,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ColoredBox(
              color: LiLook.white,
              child: SizedBox(height: statusBar),
            ),
            Expanded(
              child: Stack(
                children: [
                  Positioned.fill(
                    // The box the cards are measured against: the list's own area, under the bar while it shows.
                    child: KeyedSubtree(
                      key: _listKey,
                      child: RefreshIndicator(
                        color: LiLook.blue,
                        backgroundColor: LiLook.white,
                        // The spinner comes down from under the bar, which is always shown at the top of the feed.
                        edgeOffset: HomeHeader.height,
                        onRefresh: controller.pullToRefresh,
                        child: CustomScrollView(
                          key: const ValueKey('timeline-list'),
                          controller: _scroll,
                          physics: const AlwaysScrollableScrollPhysics(),
                          slivers: [
                            SliverPersistentHeader(
                              floating: true,
                              delegate: _FloatingBar(header: header, vsync: this, onLaidOut: _barMoved),
                            ),
                            ..._feed(controller, nav),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    child: ValueListenableBuilder<bool>(
                      valueListenable: _barGone,
                      builder: (context, gone, _) => gone ? const LiStatusShadow() : const SizedBox.shrink(),
                    ),
                  ),
                  if (controller.newPostsCount > 0 && controller.capabilities.updates)
                    ValueListenableBuilder<double>(
                      valueListenable: _barShown,
                      builder: (context, shown, pill) =>
                          Positioned(top: shown + TimelineScreen.pillTop, left: 0, right: 0, child: pill!),
                      child: Center(child: _NewPostsPill(onTap: _showNewPosts)),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _feed(TimelineController c, TimelineNav nav) {
    const gap = SliverToBoxAdapter(child: SizedBox(height: LiLook.gap));
    if (c.posts.isEmpty) {
      final error = c.error;
      if (error != null && !c.loading) {
        return [
          SliverFillRemaining(
            hasScrollBody: false,
            // A pull to refresh's read: page 1, the bell, and the server check when the same outage kept it from
            // answering (without it the LinkedIn pass's features would stay off for the session).
            child: _ErrorState(message: error, onRetry: () => unawaited(c.pullToRefresh())),
          ),
        ];
      }
      if (c.isEmpty) {
        return [
          SliverFillRemaining(
            hasScrollBody: false,
            child: _EmptyState(
              recent: c.sort == TimelineSort.recent,
              onBrowse: () => nav.openPath(context, '/community'),
            ),
          ),
        ];
      }
      return const [gap, SliverToBoxAdapter(child: _Skeleton())];
    }

    final entries = c.entries;
    final indexOf = <Key, int>{for (final (i, e) in entries.indexed) _keyOf(e): i};
    return [
      gap,
      SliverList(
        delegate: SliverChildBuilderDelegate(
          (context, i) {
            final entry = entries[i];
            final Widget child = switch (entry) {
              TimelinePostEntry(:final post) => _SignalProbe(
                post: post,
                child: LiPostCard(post: post),
              ),
              TimelineModuleEntry() => TimelineModule(entry: entry),
            };
            return KeyedSubtree(
              key: _keyOf(entry),
              child: Padding(
                padding: const EdgeInsets.only(bottom: LiLook.gap),
                child: _WholePixels(child: child),
              ),
            );
          },
          childCount: entries.length,
          // A post put at the top (the reader's own) keeps every card below it as it was (an opened "… more").
          findChildIndexCallback: (key) => indexOf[key],
        ),
      ),
      SliverToBoxAdapter(child: _Foot(controller: c)),
    ];
  }

  static Key _keyOf(TimelineEntry entry) => switch (entry) {
    TimelinePostEntry(:final post) => ValueKey('entry:${post.id}'),
    TimelineModuleEntry(:final kind) => ValueKey('entry:module:${kind.name}'),
  };
}

/// Gives a card the height Android would: its own, rounded up to a whole pixel of the phone (Android measures every
/// view in whole pixels). Flutter lays a card out at whatever fraction its lines add up to, which would put every
/// 11 px gap below it on a pixel's edge, drawn as 10 rows and two blends; whole cards keep each gap 11 rows of
/// #E9E3DC, as on LinkedIn (spec §2). The sliver of a pixel added under the card is the card's white.
class _WholePixels extends SingleChildRenderObjectWidget {
  const _WholePixels({required super.child});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderWholePixels(MediaQuery.devicePixelRatioOf(context));

  @override
  void updateRenderObject(BuildContext context, _RenderWholePixels renderObject) =>
      renderObject.devicePixelRatio = MediaQuery.devicePixelRatioOf(context);
}

class _RenderWholePixels extends RenderProxyBox {
  _RenderWholePixels(this._devicePixelRatio);

  double _devicePixelRatio;

  set devicePixelRatio(double value) {
    if (value == _devicePixelRatio) return;
    _devicePixelRatio = value;
    markNeedsLayout();
  }

  @override
  void performLayout() {
    final child = this.child;
    if (child == null) {
      size = constraints.smallest;
      return;
    }
    child.layout(constraints, parentUsesSize: true);
    final pixels = (child.size.height * _devicePixelRatio - 0.001).ceilToDouble();
    size = constraints.constrain(Size(child.size.width, pixels / _devicePixelRatio));
  }

  /// White under the whole card first, on whole pixels: the card's own white then ends on a fraction of a pixel over
  /// white, not over the canvas, and the row it ends in stays pure white.
  @override
  void paint(PaintingContext context, Offset offset) {
    if (child != null && size.height > child!.size.height) {
      context.canvas.drawRect(
        offset & size,
        Paint()
          ..color = LiLook.white
          ..isAntiAlias = false,
      );
    }
    super.paint(context, offset);
  }
}

/// LinkedIn's top bar in the scroll flow: it slides away going down and back on the way up (`floating`), snapping
/// fully in or out when the finger lifts, never fading as Material's app bar would (LinkedIn's slides). Its builder
/// is told how far it is away, which the status bar's shadow and the pill follow.
class _FloatingBar extends SliverPersistentHeaderDelegate {
  _FloatingBar({required this.header, required this.vsync, required this.onLaidOut});

  final Widget header;
  @override
  final TickerProvider vsync;
  final ValueChanged<double> onLaidOut;

  @override
  double get minExtent => HomeHeader.height;

  @override
  double get maxExtent => HomeHeader.height;

  @override
  FloatingHeaderSnapConfiguration get snapConfiguration =>
      FloatingHeaderSnapConfiguration(curve: Curves.easeOut, duration: const Duration(milliseconds: 200));

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    onLaidOut(shrinkOffset);
    return header;
  }

  @override
  bool shouldRebuild(_FloatingBar oldDelegate) => header != oldDelegate.header || vsync != oldDelegate.vsync;
}

/// A post's card, watched for whether it is on screen (`web_behaviour.md` §11). It only registers with the screen,
/// which measures every card at once after a frame.
class _SignalProbe extends StatefulWidget {
  const _SignalProbe({required this.post, required this.child});

  final FeedPost post;
  final Widget child;

  @override
  State<_SignalProbe> createState() => _SignalProbeState();
}

class _SignalProbeState extends State<_SignalProbe> {
  _TimelineScreenState? _screen;
  bool onScreen = false;
  late String _id = widget.post.id;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _screen ??= context.findAncestorStateOfType<_TimelineScreenState>()?.._register(this);
  }

  @override
  void didUpdateWidget(_SignalProbe old) {
    super.didUpdateWidget(old);
    if (old.post.id != widget.post.id) {
      _screen?._unregister(this, _id);
      _id = widget.post.id;
      _screen?._register(this);
    } else {
      _screen?._scheduleMeasure();
    }
  }

  @override
  void dispose() {
    _screen?._unregister(this, _id);
    super.dispose();
  }

  /// Whether at least half of the card shows between [top] and [bottom], or a part of it [TimelineScreen.screenShare]
  /// of the [screen]'s height.
  bool isOnScreen({required double top, required double bottom, required double screen}) {
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize || box.size.height <= 0) return false;
    final y0 = box.localToGlobal(Offset.zero).dy;
    final h = box.size.height;
    final shown = math.min(y0 + h, bottom) - math.max(y0, top);
    if (shown <= 0) return false;
    return shown >= TimelineScreen.visibleShare * h || shown >= TimelineScreen.screenShare * screen;
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// "New posts" (HOME_TIMELINE.md §1.6): LinkedIn's blue pill with white 14 sp 600 words after an up arrow, over the
/// feed under the bar. A tap reads page 1 again and goes back to the top.
class _NewPostsPill extends StatelessWidget {
  const _NewPostsPill({required this.onTap});

  final VoidCallback onTap;

  static const _shape = StadiumBorder();

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'New posts',
      excludeSemantics: true,
      child: Material(
        key: const ValueKey('timeline-new-posts'),
        color: LiLook.blue,
        shape: _shape,
        elevation: 3,
        shadowColor: const Color(0x66000000),
        child: InkWell(
          customBorder: _shape,
          onTap: onTap,
          child: SizedBox(
            height: LiLook.pillButton,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: LiLook.pillButtonPad),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const RotatedBox(
                    quarterTurns: 3,
                    child: LiIcon(LiGlyph.arrowRight, size: LiLook.footerArrow, color: LiLook.white),
                  ),
                  const SizedBox(width: LiLook.reasonGlyphGap),
                  Text('New posts', style: LiType.pill.copyWith(color: LiLook.white)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Under the last card: the next page's spinner, or the website's end line once there is nothing more
/// (`web_behaviour.md` §2.2: "You have seen every post on your timeline.").
class _Foot extends StatelessWidget {
  const _Foot({required this.controller});

  final TimelineController controller;

  @override
  Widget build(BuildContext context) {
    if (controller.loadingMore) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 16),
        child: Center(
          child: SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2, color: LiLook.blue)),
        ),
      );
    }
    if (controller.hasMore || controller.loading) return const SizedBox(height: 54);
    return Padding(
      key: const ValueKey('timeline-end'),
      padding: const EdgeInsets.fromLTRB(LiLook.side, 16, LiLook.side, 16),
      child: Text(
        'You have seen every post on your timeline.',
        textAlign: TextAlign.center,
        style: LiType.body.copyWith(color: LiLook.secondary),
        textHeightBehavior: liParagraph,
      ),
    );
  }
}

/// Page 1 failed with nothing on screen (`web_behaviour.md` §2.5): the website's "Couldn’t load data", the API's
/// sentence, and "Try again".
class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return _Notice(
      key: const ValueKey('timeline-error'),
      title: 'Couldn’t load data',
      body: message,
      action: _OutlinedPill(key: const ValueKey('timeline-retry'), label: 'Try again', onTap: onRetry),
    );
  }
}

/// Nothing on the timeline yet (`web_behaviour.md` §2.5), with the way to the Community.
class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.recent, required this.onBrowse});

  /// The Recent order's own words (Home asks Top; kept for when it offers the choice).
  final bool recent;
  final VoidCallback onBrowse;

  @override
  Widget build(BuildContext context) {
    return _Notice(
      key: const ValueKey('timeline-empty'),
      title: recent ? 'Nothing from your network yet' : 'Your timeline is empty',
      body: recent
          ? 'Recent order lists posts by people you follow, your chapters and councils, your company and the '
                'hashtags you follow.'
          : 'Follow a few members or a hashtag, or join a chapter, and their posts appear here.',
      action: _FilledPill(key: const ValueKey('timeline-browse'), label: 'Browse the Community', onTap: onBrowse),
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice({super.key, required this.title, required this.body, required this.action});

  final String title;
  final String body;
  final Widget action;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(32, 48, 32, 48),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(title, textAlign: TextAlign.center, style: LiType.authorName),
          const SizedBox(height: 8),
          Text(
            body,
            textAlign: TextAlign.center,
            style: LiType.body.copyWith(color: LiLook.secondary),
            textHeightBehavior: liParagraph,
          ),
          const SizedBox(height: 16),
          action,
        ],
      ),
    );
  }
}

/// LinkedIn's outlined pill (spec §4.2's Connect): 32 dp, a 1 dp blue border, 14 sp 600 blue words.
class _OutlinedPill extends StatelessWidget {
  const _OutlinedPill({super.key, required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    const shape = StadiumBorder(
      side: BorderSide(color: LiLook.blue, width: LiLook.hairline),
    );
    return Material(
      color: LiLook.white,
      shape: shape,
      child: InkWell(
        customBorder: shape,
        onTap: onTap,
        child: SizedBox(
          height: LiLook.pillButton,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: LiLook.pillButtonPad + 4),
            child: Center(widthFactor: 1, child: Text(label, style: LiType.pill)),
          ),
        ),
      ),
    );
  }
}

/// LinkedIn's filled pill (the composer's enabled "Post"): #0A66C2 with white 14 sp 600 words.
class _FilledPill extends StatelessWidget {
  const _FilledPill({super.key, required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    const shape = StadiumBorder();
    return Material(
      color: LiLook.blue,
      shape: shape,
      child: InkWell(
        customBorder: shape,
        onTap: onTap,
        child: SizedBox(
          height: LiLook.pillButton,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: LiLook.pillButtonPad + 4),
            child: Center(widthFactor: 1, child: Text(label, style: LiType.postButton)),
          ),
        ),
      ),
    );
  }
}

/// Grey cards while page 1 is read, as LinkedIn draws its feed loading: the photo, the name and headline bars, three
/// lines of words and a picture, on white cards 4 dp apart.
class _Skeleton extends StatelessWidget {
  const _Skeleton();

  static const _bar = LiLook.divider;
  static const _block = LiLook.fieldFill;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Loading posts',
      child: const Column(
        key: ValueKey('timeline-skeleton'),
        children: [
          _SkeletonCard(picture: true),
          SizedBox(height: LiLook.gap),
          _SkeletonCard(picture: false),
          SizedBox(height: LiLook.gap),
          _SkeletonCard(picture: true),
        ],
      ),
    );
  }
}

class _SkeletonCard extends StatelessWidget {
  const _SkeletonCard({required this.picture});

  final bool picture;

  @override
  Widget build(BuildContext context) {
    Widget bar(double width, double height) => Container(
      width: width,
      height: height,
      decoration: BoxDecoration(color: _Skeleton._bar, borderRadius: BorderRadius.circular(height / 2)),
    );
    return ColoredBox(
      color: LiLook.white,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(LiLook.side, LiLook.cardTop, LiLook.side, 0),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: LiLook.avatar,
                  height: LiLook.avatar,
                  decoration: const BoxDecoration(color: _Skeleton._bar, shape: BoxShape.circle),
                ),
                const SizedBox(width: LiLook.avatarGap),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 4),
                    bar(132, 12),
                    const SizedBox(height: 8),
                    bar(196, 10),
                    const SizedBox(height: 8),
                    bar(56, 10),
                  ],
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(LiLook.side, 16, LiLook.side, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                bar(double.infinity, 12),
                const SizedBox(height: 8),
                bar(double.infinity, 12),
                const SizedBox(height: 8),
                bar(220, 12),
              ],
            ),
          ),
          if (picture) const SizedBox(height: 220, child: ColoredBox(color: _Skeleton._block)),
          const SizedBox(height: LiLook.actionBar),
        ],
      ),
    );
  }
}
