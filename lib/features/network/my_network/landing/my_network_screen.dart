import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../../core/auth/auth_controller.dart';
import '../../../../core/util/links.dart' show openSitePage;
import '../../../feed/feed_models.dart';
import '../../../feed/session_viewer.dart' show viewerOf;
import '../../../feed/widgets/home_header.dart';
import '../../../messaging/messaging_launcher.dart';
import '../../../notifications/notifications_bell.dart' show bellUnread;
import '../../../notifications/notifications_screen.dart' show openNotifications;
import '../../../shell/app_shell.dart';
import '../../../shell/icr_bottom_nav.dart' show AppTab;
import '../../../timeline/look/li_group_kit.dart' show showGroupToast, showLiDialog;
import '../../../timeline/look/li_look.dart';
import '../../connections/connection_models.dart';
import '../../connections/connection_words.dart' show ignoredToast, nowConnectedToast, withdrawBody;
import '../look/mn_kit.dart';
import '../my_network_controller.dart';
import '../my_network_nav.dart';
import '../my_network_words.dart';
import 'mn_landing_parts.dart';

/// The My Network tab (NETWORK.md D2, D4, D5): LinkedIn Android's My Network page (`n11`-`n17`) with the website's
/// content, top to bottom:
///
/// - Home's top bar ([HomeHeader]: the photo opening the drawer, the search pill, Post, Messages, the bell). As on the
///   captures it slides away going down and comes back on any upward scroll, snapping when the finger lifts, and no
///   shadow is drawn under the status bar while it is away (`n12`-`n17`; Home draws one, My Network does not).
/// - "Manage my network", LinkedIn's row with its arrow, opening the page of the reader's lists (D9).
/// - "Invites received" (with the count when any wait), opening the Invitation manager, and the first three received
///   invitations with Ignore and Accept ([MnInvitesBlock]); an answer changes the tab's badge at once.
/// - People you may know: the website's sections of LinkedIn's two-column cards, each running on in place through its
///   cohort as its foot comes near, then "Suggestions for you", which runs on the same way once every section has
///   (to the API's 50 pages). A card's Connect sends at once and turns Pending; Pending asks to withdraw; the X takes
///   the card away. Nothing is read again after an action.
/// - Pull to refresh reads the summary, the invitations and the first page again (the cards stay until it comes).
/// - At the foot, room for Saathi's launcher, which floats over every tab, so the last card scrolls clear of it.
///
/// Grey cards while the first page is read, "No one to suggest yet" when there is nobody, and the failure with Try
/// again for the page and for a next page. The bands between blocks and the rest of the landing's own lengths are in
/// [MnLandingLook]; the cards, rows and titles are the kit's. A page that lands above the screen leaves the view
/// still ([_KeepStill]), as the browser's scroll anchoring does on the website.
///
/// The session's [MyNetworkController] is [controller], else the one provided above, else
/// [MyNetworkController.current]. The tab tells it it is shown ([MyNetworkController.tabShown]) each time the shell
/// brings it on screen, so the first open reads the landing and a later one the summary (once a minute).
///
/// Keys: `my-network-list`, `mn-manage-my-network`, `mn-invites-received`, `mn-list-<list key>` (a list's title),
/// `mn-card-<user id>`, and [MnInvitesBlock]'s and [MnLandingSkeleton]'s.
class MyNetworkScreen extends StatefulWidget {
  const MyNetworkScreen({super.key, this.controller, this.viewer, this.onOpenMember, this.onMessage, this.now});

  /// The session's controller; the provided one (or [MyNetworkController.current]) when null.
  final MyNetworkController? controller;

  /// The reader as the top bar draws them; the signed-in session's when null.
  final FeedAuthor? viewer;

  /// Opens a member's page by their slug or id; the website's `/members/<x>` (the app's page for it) when null.
  final ValueChanged<String>? onOpenMember;

  /// Message on an accepted invitation, by the member's account id; the app's conversation with them when null.
  final ValueChanged<String>? onMessage;

  /// "Now", for when an invitation came; the clock when null.
  final DateTime Function()? now;

  /// A list's next page is asked for while its foot is within this much of the screen (dp), below its bottom or above
  /// its top: the website's 400 CSS px (`rootMargin: '400px 0px'`), and a little more for a phone's fling.
  static const nearFoot = 600.0;

  @override
  State<MyNetworkScreen> createState() => _MyNetworkScreenState();
}

class _MyNetworkScreenState extends State<MyNetworkScreen> with TickerProviderStateMixin {
  final _scroll = ScrollController();

  /// Each list's foot, by the list's key: what the screen measures to ask for its next page.
  final _feet = <String, GlobalKey>{};
  static const _restKey = 'rest';

  MyNetworkController? _c;
  ValueListenable<AppTab?>? _shellTab;
  bool? _shown;
  bool _feetScheduled = false;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_scheduleFeet);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _bind();
    final tab = AppShell.shownTab(context);
    if (!identical(tab, _shellTab)) {
      _shellTab?.removeListener(_tabMoved);
      _shellTab = tab?..addListener(_tabMoved);
      _shown = null;
    }
    _tabMoved();
  }

  @override
  void didUpdateWidget(MyNetworkScreen old) {
    super.didUpdateWidget(old);
    if (!identical(old.controller, widget.controller)) {
      _bind();
      _shown = null;
      _tabMoved();
    }
  }

  void _bind() {
    final c = widget.controller ?? context.read<MyNetworkController?>() ?? MyNetworkController.current;
    if (identical(c, _c)) return;
    _c?.removeListener(_changed);
    _c = c?..addListener(_changed);
  }

  @override
  void dispose() {
    _c?.removeListener(_changed);
    _shellTab?.removeListener(_tabMoved);
    _scroll.dispose();
    super.dispose();
  }

  /// The tab came on screen (or this page was opened outside a shell): the controller is told after the frame, since
  /// it answers by changing what this page draws.
  void _tabMoved() {
    final tab = _shellTab;
    final shown = tab == null || tab.value == AppTab.network;
    if (shown == _shown) return;
    _shown = shown;
    if (!shown) return;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (mounted && _shown == true) _c?.tabShown();
    });
    SchedulerBinding.instance.ensureVisualUpdate();
  }

  void _changed() {
    if (!mounted) return;
    if (SchedulerBinding.instance.schedulerPhase == SchedulerPhase.persistentCallbacks) {
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() {});
      });
    } else {
      setState(() {});
    }
    _scheduleFeet();
  }

  // --- Running on as the foot nears ------------------------------------------------------------------------------

  GlobalKey _footKey(String key) => _feet.putIfAbsent(key, () => GlobalKey(debugLabel: 'mn-foot-$key'));

  /// Measures every list's foot once, after the frame: scrolling, a page arriving and a card leaving all ask.
  void _scheduleFeet() {
    if (_feetScheduled || !mounted) return;
    _feetScheduled = true;
    SchedulerBinding.instance.addPostFrameCallback((_) => _checkFeet());
    SchedulerBinding.instance.ensureVisualUpdate();
  }

  /// Each list whose foot is near the screen asks for its next page (the website's observer): a section its cohort's,
  /// "Suggestions for you" the next page of suggestions once every section has finished. Near is a band around the
  /// screen, [MyNetworkScreen.nearFoot] below its bottom and as much above its top, as the website's `rootMargin`: a
  /// foot the reader flung far past while its page was on its way asks for nothing more until they come back to it
  /// (its pages would land above them, one after another). A list in error waits for its Try again. The controller
  /// keeps it to one request per list, and a page that leaves the foot near is followed by the next, since this runs
  /// again when it arrives.
  void _checkFeet() {
    _feetScheduled = false;
    final c = _c;
    if (!mounted || c == null || !c.loaded || !_scroll.hasClients) return;
    final position = _scroll.position;
    final pixels = position.pixels;
    final screen = position.viewportDimension;
    bool near(String key) {
      final box = _feet[key]?.currentContext?.findRenderObject();
      if (box is! RenderBox || !box.attached || !box.hasSize) return false;
      final viewport = RenderAbstractViewport.maybeOf(box);
      if (viewport == null) return false;
      // How far the screen would scroll for the foot's bottom to meet its bottom (from the layout, so right for a foot
      // laid out below the screen too, where its painted position is not): positive while the foot is below the
      // screen, down to minus the screen's height once it has reached the screen's top, lower still above it.
      final reveal = viewport.getOffsetToReveal(box, 1).offset;
      final below = reveal - pixels;
      return below <= MyNetworkScreen.nearFoot && below >= -(screen + MyNetworkScreen.nearFoot);
    }

    for (final s in c.sections) {
      if (!s.hasMore || s.loading || s.error) continue;
      if (near(s.key)) unawaited(c.loadMoreSection(s));
    }
    final rest = c.suggestionsForYou;
    if (c.suggestionsReady && rest.hasMore && !rest.loading && !rest.error && near(_restKey)) {
      unawaited(c.loadMoreSuggestions());
    }
  }

  // --- Actions ----------------------------------------------------------------------------------------------------

  void _say(String? text) {
    if (text != null && text.trim().isNotEmpty && mounted) showGroupToast(context, text);
  }

  void _openMember(ConnectionPerson person) {
    final open = widget.onOpenMember;
    if (open != null) return open(person.openKey);
    unawaited(openSitePage(context, '/members/${person.openKey}'));
  }

  void _message(ConnectionPerson person) {
    final send = widget.onMessage;
    if (send != null) return send(person.id);
    unawaited(MessagingLauncher.withPerson(context, person.id));
  }

  Future<void> _connect(MnSuggestion s) async {
    final text = await _c?.connect(s.id);
    _say(text);
  }

  /// Pending pressed: the website's question (first name, 21 days), then the withdrawal. Like the website's card
  /// (web_behaviour.md §15.4), nothing is said when it works, since Connect coming back says it; a refusal says why.
  Future<void> _withdraw(MnSuggestion s) async {
    final person = s.person;
    final sure = await showLiDialog(
      context,
      title: mnWithdrawTitle,
      message: withdrawBody(person.first, NetworkLimits.reinviteDays),
      action: mnWithdraw,
      cancel: mnCancel,
    );
    if (!sure || !mounted) return;
    final text = await _c?.withdraw(s.id);
    _say(text);
  }

  Future<void> _dismiss(MnSuggestion s) async {
    final text = await _c?.dismiss(s.id);
    _say(text);
  }

  Future<void> _accept(ConnectionInvitation invitation) async {
    final c = _c;
    if (c == null) return;
    final text = await c.accept(invitation.id);
    _say(text ?? nowConnectedToast(invitation.person.fullName));
  }

  Future<void> _ignore(ConnectionInvitation invitation) async {
    final c = _c;
    if (c == null) return;
    final text = await c.ignore(invitation.id);
    _say(text ?? ignoredToast);
  }

  /// Pull to refresh: everything read again; a failure with cards on screen keeps them and says so (with nothing on
  /// screen the page's own failure says it).
  Future<void> _refresh() async {
    final c = _c;
    if (c == null) return;
    final text = await c.reload();
    if (c.loaded) _say(text);
  }

  // --- The page ---------------------------------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final viewer = widget.viewer ?? viewerOf(Provider.of<AuthController?>(context)?.user);
    final header = HomeHeader(
      photo: viewer.photo,
      initials: viewer.initials,
      unread: bellUnread(context),
      onAvatarTap: () => AppShell.openDrawer(context),
      onBellTap: () => unawaited(openNotifications(context)),
    );
    final statusBar = MediaQuery.paddingOf(context).top;
    final c = _c;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      // White under the status bar, the bar on screen or not (n11-n17).
      value: SystemUiOverlayStyle.dark.copyWith(statusBarColor: LiLook.white),
      child: Material(
        color: LiLook.white,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(height: statusBar),
            Expanded(
              child: RefreshIndicator(
                color: LiLook.blue,
                backgroundColor: LiLook.white,
                // The spinner comes down from under the bar, which is always shown at the top of the page.
                edgeOffset: HomeHeader.height,
                onRefresh: _refresh,
                child: CustomScrollView(
                  key: const ValueKey('my-network-list'),
                  controller: _scroll,
                  physics: const AlwaysScrollableScrollPhysics(),
                  // A foot is measured only once it is laid out: lay out as far below the screen as a foot may be
                  // and still count as near.
                  cacheExtent: MyNetworkScreen.nearFoot,
                  slivers: [
                    SliverPersistentHeader(
                      floating: true,
                      delegate: _FloatingBar(header: header, vsync: this),
                    ),
                    if (c == null)
                      _box(
                        'signed-out',
                        const MnEmptyState(key: ValueKey('mn-signed-out'), title: mnSignInTitle, body: mnSignInBody),
                      )
                    else
                      ..._landing(c),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// [sliver] as one of the landing's own: keyed by [key], so it stays itself when slivers come and go above it, and
  /// kept still when anything above the screen changes height ([_KeepStill]).
  Widget _kept(String key, Widget sliver) => _KeepStill(key: ValueKey('mn-sliver-$key'), sliver: sliver);

  /// [child] as one of the landing's slivers ([_kept]).
  Widget _box(String key, Widget child) => _kept(key, SliverToBoxAdapter(child: child));

  List<Widget> _landing(MyNetworkController c) => [
    _box(
      'manage',
      MnSectionHeader(
        key: const ValueKey('mn-manage-my-network'),
        title: mnManageMyNetwork,
        onTap: () => unawaited(MyNetworkNav.openManageMyNetwork(context)),
      ),
    ),
    _box('manage-band', const MnBand()),
    _box(
      'invites',
      ValueListenableBuilder<int>(
        valueListenable: c.badge,
        builder: (context, waiting, _) => MnInvitesBlock(
          waiting: waiting,
          rows: c.invitationsPreview,
          failed: c.invitationsFailed,
          onRetry: () => unawaited(c.retryInvitations()),
          isBusy: c.isInvitationBusy,
          onOpenManager: () => unawaited(MyNetworkNav.openInvitationManager(context)),
          onAccept: (i) => unawaited(_accept(i)),
          onIgnore: (i) => unawaited(_ignore(i)),
          onOpenMember: _openMember,
          onMessage: _message,
          now: widget.now?.call(),
        ),
      ),
    ),
    _box('invites-band', const MnBand(height: MnLandingLook.invitesBand)),
    ..._suggestions(c),
    // Room for Saathi's launcher, which floats over every tab (52 dp, 16 dp above the tab's bottom: `app_shell.dart`,
    // `open_assistant.dart`), so the last card's pill scrolls clear of it, with 20 dp to spare.
    _box('saathi-room', const SizedBox(height: 88)),
  ];

  /// People you may know: grey cards while the first page is read; its failure; nobody; else the sections and
  /// "Suggestions for you", a band between every two drawn.
  List<Widget> _suggestions(MyNetworkController c) {
    final title = _box(
      'pymk',
      const MnSectionHeader(key: ValueKey('mn-people-you-may-know'), title: mnPeopleYouMayKnow),
    );
    if (!c.loaded) {
      if (c.failed) {
        return [
          title,
          _box(
            'pymk-error',
            MnErrorRow(message: mnCouldNotLoad, onRetry: () => unawaited(c.load()), retryLabel: mnTryAgain),
          ),
        ];
      }
      return [title, _box('pymk-skeleton', const MnLandingSkeleton())];
    }
    final rest = c.suggestionsForYou;
    final nobody = c.sections.every((s) => s.people.isEmpty && !s.hasMore) && rest.people.isEmpty && !rest.hasMore;
    if (nobody) return [title, _box('pymk-none', const MnNoSuggestions())];

    final slivers = <Widget>[];
    var drawn = 0;
    void list({
      required String key,
      required String heading,
      required List<MnSuggestion> people,
      required bool hasMore,
      required bool loading,
      required bool error,
      required VoidCallback onRetry,
    }) {
      // The foot keeps its sliver (and its key) whether or not cards stand above it.
      final foot = KeyedSubtree(
        key: _footKey(key),
        child: MnGridFoot(loading: loading, error: error, onRetry: onRetry, end: people.isNotEmpty),
      );
      if (people.isEmpty) {
        // Every card here was closed, or none came yet: the foot alone keeps asking for the rest of its people.
        if (hasMore) slivers.add(_box('$key-foot', foot));
        return;
      }
      if (drawn++ > 0) slivers.add(_box('$key-band', const MnBand()));
      slivers
        ..add(_box('$key-title', MnSectionHeader(key: ValueKey('mn-list-$key'), title: heading)))
        ..add(_kept('$key-cards', mnSuggestionGrid(count: people.length, builder: (context, i) => _card(c, people[i]))))
        ..add(_box('$key-foot', foot));
    }

    for (final s in c.sections) {
      list(
        key: s.key,
        heading: s.title,
        people: s.people,
        hasMore: s.hasMore,
        loading: s.loading,
        error: s.error,
        onRetry: () => unawaited(c.loadMoreSection(s)),
      );
    }
    list(
      key: _restKey,
      heading: rest.title,
      people: rest.people,
      // Until every section has finished, the pages hold the sections' people: nothing to ask for yet.
      hasMore: rest.hasMore && (c.suggestionsReady || rest.people.isNotEmpty),
      loading: rest.loading,
      error: rest.error,
      onRetry: () => unawaited(c.loadMoreSuggestions()),
    );
    return slivers;
  }

  Widget _card(MyNetworkController c, MnSuggestion s) => mnLandingCard(
    suggestion: s,
    state: c.tileStateOf(s.id),
    busy: c.isBusy(s.id),
    onConnect: () => unawaited(_connect(s)),
    onWithdraw: () => unawaited(_withdraw(s)),
    onDismiss: () => unawaited(_dismiss(s)),
    onOpen: () => _openMember(s.person),
  );
}

/// LinkedIn's top bar in the scroll flow, as on Home: it slides away going down and back on the way up (`floating`),
/// snapping fully in or out when the finger lifts, never fading.
class _FloatingBar extends SliverPersistentHeaderDelegate {
  _FloatingBar({required this.header, required this.vsync});

  final Widget header;
  @override
  final TickerProvider vsync;

  @override
  double get minExtent => HomeHeader.height;

  @override
  double get maxExtent => HomeHeader.height;

  @override
  FloatingHeaderSnapConfiguration get snapConfiguration =>
      FloatingHeaderSnapConfiguration(curve: Curves.easeOut, duration: const Duration(milliseconds: 200));

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) => header;

  @override
  bool shouldRebuild(_FloatingBar oldDelegate) => header != oldDelegate.header || vsync != oldDelegate.vsync;
}

/// Keeps what the reader is looking at still when something above the screen changes height: a page landing for a
/// list whose foot is above the screen (the reader flung past it while the page was on its way, or it is within
/// [MyNetworkScreen.nearFoot] above the screen's top), cards or rows leaving up there. A scroll view keeps its offset,
/// not its content, so without this the view would jump by the height inserted; the website has the browser's scroll
/// anchoring for it.
///
/// The landing's slivers each sit in one. The one the screen's top edge falls in remembers how much of the landing
/// stood above it; when that changes, it asks its viewport to move the offset by as much, in the same layout
/// ([SliverGeometry.scrollOffsetCorrection]), so the frame is never drawn jumped and a fling carries on (the position
/// starts its run again from the moved offset). What changes on screen or below it moves nothing.
class _KeepStill extends SingleChildRenderObjectWidget {
  const _KeepStill({required Key super.key, required Widget sliver}) : super(child: sliver);

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderKeepStill();
}

class _RenderKeepStill extends RenderProxySliver {
  /// How much stood above this sliver at its last layout, while the screen's top edge fell inside it; null otherwise.
  double? _aboveWhileTop;

  /// Less than this is the arithmetic's own noise, not a change above.
  static const _noise = 0.001;

  @override
  void performLayout() {
    final child = this.child!;
    child.layout(constraints, parentUsesSize: true);
    final laid = child.geometry!;
    // The sliver inside asked for its own correction first (a list placing rows it built going up): let it.
    if (laid.scrollOffsetCorrection != null) {
      geometry = laid;
      return;
    }
    final above = constraints.precedingScrollExtent;
    final was = _aboveWhileTop;
    if (was != null && (above - was).abs() > _noise) {
      _aboveWhileTop = above;
      geometry = SliverGeometry(scrollOffsetCorrection: above - was);
      return;
    }
    final scrolled = constraints.scrollOffset;
    _aboveWhileTop = scrolled > 0 && scrolled < laid.scrollExtent ? above : null;
    geometry = laid;
  }
}
