import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../feed/feed_models.dart';
import '../../feed/widgets/feed_avatar.dart';
import '../../forum/follow_events.dart';
import '../../forum/forum_models.dart' show ForumReactor;
import '../data/timeline_models.dart';
import '../look/li_icons.dart';
import '../look/li_look.dart';
import '../look/reaction_art.dart';
import '../timeline_controller.dart';
import '../timeline_nav.dart';
import 'sheet_look.dart';
import 'sheet_shells.dart';

/// Reads one page of who reacted, narrowed to [kind] (null: everyone).
typedef ReactorsLoader = Future<ReactorsPage> Function({ReactionKind? kind, int page});

/// Who reacted to [post] (spec §5.5, HOME_TIMELINE.md §1.10): LinkedIn's Reactions sheet (the comments sheet's shell),
/// "Reactions", the tabs "All N" and one per reaction given with its badge and count, opened on [tab], and the people
/// a page at a time as the list scrolls (`GET /forum/threads/:id/reactions`, 20 a page, the rate limit's way).
Future<void> showReactionsSheet(BuildContext context, FeedPost post, {ReactionKind? tab}) {
  final controller = context.read<TimelineController>();
  final shown = controller.postById(post.actionTarget.id) ?? post.actionTarget;
  return showLiSheet<void>(
    context,
    shell: LiSheetShell.list,
    builder: (_) => ReactionsSheet(
      counts: shown.reactionCounts,
      total: shown.reactions,
      initial: tab,
      load: ({kind, page = 1}) => controller.reactors(post, kind: kind, page: page),
    ),
  );
}

/// Who reacted to a comment (its faces): the same sheet over `GET /forum/replies/:id/reactions`.
Future<void> showReplyReactionsSheet(BuildContext context, FeedReply reply, {ReactionKind? tab}) {
  final controller = context.read<TimelineController>();
  return showLiSheet<void>(
    context,
    shell: LiSheetShell.list,
    builder: (_) => ReactionsSheet(
      counts: reply.reactionCounts,
      total: reply.likes,
      initial: tab,
      load: ({kind, page = 1}) => controller.replyReactors(reply, kind: kind, page: page),
    ),
  );
}

/// The tabs a sheet draws for [counts]: the kinds given, the most given first, LinkedIn's order on a tie (Like,
/// Celebrate, Support, Love, Insightful, Funny; reactors.png: 88 Like, 4 Insightful, 2 Love).
List<ReactionKind> reactionTabs(Map<ReactionKind, int> counts) {
  final kinds = [
    for (final kind in ReactionKind.values)
      if ((counts[kind] ?? 0) > 0) kind,
  ];
  final order = {for (var i = 0; i < kinds.length; i++) kinds[i]: i};
  kinds.sort((a, b) {
    final byCount = counts[b]!.compareTo(counts[a]!);
    return byCount != 0 ? byCount : order[a]!.compareTo(order[b]!);
  });
  return kinds;
}

class _TabState {
  List<ForumReactor> people = const [];
  int page = 0;
  bool hasMore = true;
  bool loading = false;
  String? error;
}

/// The Reactions sheet's content (see [showReactionsSheet]).
class ReactionsSheet extends StatefulWidget {
  const ReactionsSheet({super.key, required this.counts, required this.total, required this.load, this.initial});

  /// How many gave each kind (the tabs' counts; the endpoint sends none).
  final Map<ReactionKind, int> counts;

  /// Everyone who reacted ("All N"); the counts' sum when the post's own total is behind.
  final int total;
  final ReactorsLoader load;

  /// The tab to open on; null opens "All".
  final ReactionKind? initial;

  @override
  State<ReactionsSheet> createState() => _ReactionsSheetState();
}

class _ReactionsSheetState extends State<ReactionsSheet> {
  late final List<ReactionKind> _kinds = reactionTabs(widget.counts);

  /// The tab shown: null for "All".
  late ReactionKind? _tab = _kinds.contains(widget.initial) ? widget.initial : null;
  final Map<ReactionKind?, _TabState> _tabs = {};
  final ScrollController _scroll = ScrollController();

  /// Whom the reader follows (from the forum's list, kept current by follows made anywhere); null until read, and
  /// until then no row offers Follow, which could be wrong.
  Set<String>? _following;
  StreamSubscription<FollowChange>? _follows;

  /// What the reader did from this sheet: followed (Following), invited (Pending).
  final Set<String> _invited = {};
  final Set<String> _busy = {};

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_nearEnd);
    _follows = FollowEvents.stream.listen((change) {
      final known = _following;
      if (known == null || !mounted) return;
      setState(() => change.follows ? known.add(change.memberId) : known.remove(change.memberId));
    });
    unawaited(_loadFollowing());
    unawaited(_loadMore());
  }

  @override
  void dispose() {
    unawaited(_follows?.cancel());
    _scroll.dispose();
    super.dispose();
  }

  TimelineController get _controller => context.read<TimelineController>();

  Future<void> _loadFollowing() async {
    try {
      final ids = await _controller.repository.followingIds();
      if (mounted) setState(() => _following = {...ids});
    } catch (_) {
      // Without the list no row offers Follow; Connect still works.
    }
  }

  _TabState get _state => _tabs.putIfAbsent(_tab, _TabState.new);

  void _nearEnd() {
    if (!_scroll.hasClients) return;
    if (_scroll.position.extentAfter < 400) unawaited(_loadMore());
  }

  /// The next page of the tab shown (one page at a time, HOME_TIMELINE.md §1.15).
  Future<void> _loadMore() async {
    final tab = _tab;
    final state = _state;
    if (state.loading || !state.hasMore) return;
    setState(() {
      state.loading = true;
      state.error = null;
    });
    final page = await widget.load(kind: tab, page: state.page + 1);
    if (!mounted) return;
    setState(() {
      state.loading = false;
      if (page.error != null) {
        state.error = page.error;
        state.hasMore = false;
        return;
      }
      final held = {for (final r in state.people) r.person.id};
      state.people = [
        ...state.people,
        for (final r in page.reactors)
          if (held.add(r.person.id)) r,
      ];
      state.page = page.page;
      state.hasMore = page.hasMore;
    });
  }

  void _select(ReactionKind? tab) {
    if (tab == _tab) return;
    setState(() => _tab = tab);
    if (_scroll.hasClients) _scroll.jumpTo(0);
    if (_state.page == 0) unawaited(_loadMore());
  }

  Future<void> _follow(FeedAuthor person) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    final following = _following?.contains(person.id) ?? false;
    setState(() {
      _busy.add(person.id);
      following ? _following?.remove(person.id) : _following?.add(person.id);
    });
    final error = await _controller.setFollowing(person, !following);
    if (!mounted) return;
    setState(() {
      _busy.remove(person.id);
      if (error != null) following ? _following?.add(person.id) : _following?.remove(person.id);
    });
    if (error != null) liToast(messenger, error);
  }

  Future<void> _connect(FeedAuthor person) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    setState(() {
      _busy.add(person.id);
      _invited.add(person.id);
    });
    final error = await _controller.connect(person.id);
    if (!mounted) return;
    setState(() {
      _busy.remove(person.id);
      if (error != null) _invited.remove(person.id);
    });
    liToast(messenger, error ?? 'Invitation sent to ${person.name}.');
  }

  /// What a row offers at its end (spec §5.5: "+ Follow" or "Connect"): Follow for someone the reader does not follow,
  /// else Connect for someone they follow and could still invite (their relation says), else nothing. A row the reader
  /// acted on keeps its word until the sheet closes: "Following" (a tap takes the follow back) or "Pending".
  _RowAction? _actionFor(FeedAuthor person) {
    final controller = _controller;
    if (person.id == controller.viewerId) return null;
    if (_invited.contains(person.id)) return _RowAction.pending;
    final following = _following;
    if (following == null) return null;
    if (_followedHere.contains(person.id)) {
      return following.contains(person.id) ? _RowAction.following : _RowAction.follow;
    }
    if (!following.contains(person.id)) return _RowAction.follow;
    final relation = controller.relationOf(person.id);
    if (relation == null) return null;
    if (relation.state == RelationState.invitedByMe) return _RowAction.pending;
    return relation.canConnect ? _RowAction.connect : null;
  }

  /// People followed (or unfollowed) from this sheet, whose row keeps saying so until it closes.
  final Set<String> _followedHere = {};

  @override
  Widget build(BuildContext context) {
    // Watching the controller: a relation that arrives puts Connect on its row.
    context.watch<TimelineController>();
    final nav = context.read<TimelineNav>();
    final state = _state;
    final total = _total;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: SheetLook.reactionsTitleBox,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: LiLook.sheetPad),
            child: Align(
              alignment: Alignment.topLeft,
              child: Text('Reactions', style: LiType.reactionsTitle, maxLines: 1),
            ),
          ),
        ),
        _Tabs(kinds: _kinds, counts: widget.counts, total: total, selected: _tab, onSelect: _select),
        Expanded(
          child: ListView.builder(
            key: const ValueKey('reactions-list'),
            controller: _scroll,
            padding: const EdgeInsets.only(top: SheetLook.reactorsTop),
            itemCount: state.people.length + 1,
            itemBuilder: (context, i) {
              if (i == state.people.length) return _foot(state);
              final reactor = state.people[i];
              final person = reactor.person;
              return _ReactorRow(
                key: ValueKey('reactor:${person.id}'),
                reactor: reactor,
                degree: _controller.degreeLabelOf(person.id),
                action: _actionFor(person),
                busy: _busy.contains(person.id),
                onOpen: () => nav.openProfile(context, person.id),
                onFollow: () {
                  _followedHere.add(person.id);
                  unawaited(_follow(person));
                },
                onConnect: () => unawaited(_connect(person)),
              );
            },
          ),
        ),
      ],
    );
  }

  int get _total {
    final sum = widget.counts.values.fold<int>(0, (a, b) => a + b);
    return widget.total > sum ? widget.total : sum;
  }

  Widget _foot(_TabState state) {
    if (state.loading) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 16),
        child: Center(child: SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2))),
      );
    }
    final error = state.error;
    if (error != null) {
      return Padding(
        padding: const EdgeInsets.all(LiLook.sheetPad),
        child: Text(error, key: const ValueKey('reactions-error'), style: LiType.fieldHint),
      );
    }
    if (state.people.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(LiLook.sheetPad),
        child: Text('No reactions here yet.', key: const ValueKey('reactions-empty'), style: LiType.fieldHint),
      );
    }
    return const SizedBox(height: LiLook.sheetPad);
  }
}

enum _RowAction { follow, following, connect, pending }

/// The tabs row (spec §5.5): 48 dp, each tab 89.9 dp from the left, "All N" in 16 sp 600, a reaction's tab its 24 dp
/// badge and count; the chosen one LinkedIn's green with a 2 dp line at its foot, over the strip's own 1 dp rule and
/// the sheet-wide 1 dp line. More tabs than fit scroll sideways.
class _Tabs extends StatelessWidget {
  const _Tabs({
    required this.kinds,
    required this.counts,
    required this.total,
    required this.selected,
    required this.onSelect,
  });

  final List<ReactionKind> kinds;
  final Map<ReactionKind, int> counts;
  final int total;
  final ReactionKind? selected;
  final ValueChanged<ReactionKind?> onSelect;

  @override
  Widget build(BuildContext context) {
    final tabs = <Widget>[
      _Tab(
        key: const ValueKey('reactions-tab:all'),
        on: selected == null,
        label: 'All ${groupedNumber(total)}',
        semantics: '${groupedNumber(total)} All reactions',
        onTap: () => onSelect(null),
      ),
      for (final kind in kinds)
        _Tab(
          key: ValueKey('reactions-tab:${reactionKindToApi(kind)}'),
          on: selected == kind,
          kind: kind,
          label: groupedNumber(counts[kind] ?? 0),
          semantics: '${groupedNumber(counts[kind] ?? 0)} ${reactionLabels[kind]} reactions',
          onTap: () => onSelect(kind),
        ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: LiLook.tabRow,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Stack(
              children: [
                // The strip's own rule runs under the tabs only; the chosen tab's green lies over it.
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: const ColoredBox(
                    color: SheetLook.tabRule,
                    child: SizedBox(height: LiLook.hairline),
                  ),
                ),
                Row(children: tabs),
              ],
            ),
          ),
        ),
        const ColoredBox(
          color: LiLook.divider,
          child: SizedBox(height: LiLook.hairline),
        ),
      ],
    );
  }
}

class _Tab extends StatelessWidget {
  const _Tab({
    super.key,
    required this.on,
    required this.label,
    required this.semantics,
    required this.onTap,
    this.kind,
  });

  final bool on;
  final String label;
  final String semantics;
  final VoidCallback onTap;

  /// The reaction this tab narrows to; null for "All".
  final ReactionKind? kind;

  @override
  Widget build(BuildContext context) {
    final badge = kind;
    return Semantics(
      button: true,
      selected: on,
      label: semantics,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          width: LiLook.tabWidth,
          height: LiLook.tabRow,
          child: Stack(
            children: [
              Positioned.fill(
                left: badge == null ? SheetLook.allTabInset : SheetLook.kindTabInset,
                child: Row(
                  children: [
                    if (badge != null) ...[
                      ReactionArt.badge(badge, LiLook.menuIcon),
                      const SizedBox(width: SheetLook.tabCountGap),
                    ],
                    Flexible(
                      child: Text(
                        label,
                        style: on ? LiType.reactionsTabSelected : LiType.reactionsTab,
                        maxLines: 1,
                        overflow: TextOverflow.fade,
                        softWrap: false,
                      ),
                    ),
                  ],
                ),
              ),
              if (on)
                const Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: ColoredBox(
                    color: LiLook.green,
                    child: SizedBox(height: LiLook.tabUnderline),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One person (spec §5.5): an 80 dp row; their 52.2 dp photo wearing the reaction's 20 dp badge at its bottom
/// right; the name in 16 sp 600 with " • 3rd+", the headline in 12 sp 400 #1A1A1A on two lines at most, the pair
/// centred on the row at x 88 dp; the text action at the right; a 1 dp line under it from x 88 dp.
class _ReactorRow extends StatelessWidget {
  const _ReactorRow({
    super.key,
    required this.reactor,
    required this.degree,
    required this.action,
    required this.busy,
    required this.onOpen,
    required this.onFollow,
    required this.onConnect,
  });

  final ForumReactor reactor;
  final String? degree;
  final _RowAction? action;
  final bool busy;
  final VoidCallback onOpen;
  final VoidCallback onFollow;
  final VoidCallback onConnect;

  @override
  Widget build(BuildContext context) {
    final person = reactor.person;
    final headline = person.headline?.trim();
    final what = action;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: LiLook.reactorRow,
          child: Stack(
            children: [
              Positioned.fill(
                child: Semantics(
                  button: true,
                  label: '${person.name} reacted with ${reactionLabels[reactor.reaction]}',
                  child: InkWell(onTap: onOpen),
                ),
              ),
              Positioned(
                left: SheetLook.reactorPhotoLeft,
                top: (LiLook.reactorRow - LiLook.reactorPhoto) / 2,
                child: IgnorePointer(
                  child: FeedAvatar(photo: person.photo, initials: person.initials, size: LiLook.reactorPhoto),
                ),
              ),
              Positioned(
                left: SheetLook.reactorBadgeLeft,
                top: SheetLook.reactorBadgeTop,
                child: ReactionArt.badge(reactor.reaction, LiLook.reactorBadge, ring: true),
              ),
              Positioned(
                left: LiLook.reactorText,
                top: 0,
                bottom: 0,
                width: SheetLook.reactorTextWidth,
                child: IgnorePointer(
                  child: _ReactorWords(name: person.name, degree: degree, headline: headline),
                ),
              ),
              if (what != null)
                Positioned(
                  right: SheetLook.reactorRight,
                  top: (LiLook.reactorRow - LiLook.pillButton) / 2,
                  height: LiLook.pillButton,
                  child: _ActionText(
                    key: ValueKey('reactor-action:${person.id}'),
                    action: what,
                    name: person.name,
                    onTap: busy
                        ? null
                        : switch (what) {
                            _RowAction.follow || _RowAction.following => onFollow,
                            _RowAction.connect => onConnect,
                            _RowAction.pending => null,
                          },
                  ),
                ),
            ],
          ),
        ),
        const Padding(
          padding: EdgeInsets.only(left: LiLook.reactorText, right: SheetLook.reactorDividerRight),
          child: ColoredBox(
            color: LiLook.divider,
            child: SizedBox(height: LiLook.hairline),
          ),
        ),
      ],
    );
  }
}

/// "+ Follow", "Connect" (a person with a plus), and after a tap "Following" / "Pending" in grey: 14 sp 600, no
/// border, 8 dp inside its 32 dp box, the glyph 4.2 dp before the word.
class _ActionText extends StatelessWidget {
  const _ActionText({super.key, required this.action, required this.name, required this.onTap});

  final _RowAction action;
  final String name;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final (glyph, word, ink, semantics) = switch (action) {
      _RowAction.follow => (LiGlyph.plus, 'Follow', LiLook.blue, 'Follow $name'),
      _RowAction.following => (LiGlyph.check, 'Following', LiLook.secondary, 'Unfollow $name'),
      _RowAction.connect => (LiGlyph.personPlus, 'Connect', LiLook.blue, 'Invite $name to connect'),
      _RowAction.pending => (LiGlyph.clock, 'Pending', LiLook.secondary, 'Invitation to $name pending'),
    };
    return Semantics(
      button: true,
      label: semantics,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(LiLook.pillButton / 2),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: SheetLook.reactorActionPad),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              LiIcon(glyph, size: LiLook.reasonGlyph, color: ink),
              const SizedBox(width: SheetLook.reactorActionGap),
              Text(word, style: LiType.reactionsAction.copyWith(color: ink)),
            ],
          ),
        ),
      ),
    );
  }
}

/// A reactor's name and headline, centred on the row as LinkedIn's two TextViews are (reactors.png): the name's box is
/// 49 px (18.67 dp) and the headline's 37 px for one line, 77 px for two, so the pair starts at (80 dp - their
/// height) / 2 and the headline right under the name's box. The boxes are LinkedIn's, not Flutter's (which rounds a
/// 16 sp line to 19 dp), so the baselines land where the capture has them.
class _ReactorWords extends StatelessWidget {
  const _ReactorWords({required this.name, required this.degree, required this.headline});

  final String name;
  final String? degree;
  final String? headline;

  static const _nameBox = 49 * LiLook.refPx;
  static const _oneLine = 37 * LiLook.refPx;
  static const _twoLines = 77 * LiLook.refPx;

  @override
  Widget build(BuildContext context) {
    final words = headline;
    final hasHeadline = words != null && words.isNotEmpty;
    return LayoutBuilder(
      builder: (context, box) {
        var lines = 0;
        if (hasHeadline) {
          final painter = TextPainter(
            text: TextSpan(text: words, style: LiType.reactionsHeadline),
            textDirection: Directionality.of(context),
            textScaler: MediaQuery.textScalerOf(context),
            textHeightBehavior: liParagraph,
            maxLines: 2,
          )..layout(maxWidth: box.maxWidth);
          lines = painter.computeLineMetrics().length.clamp(1, 2);
          painter.dispose();
        }
        final height = _nameBox + (lines == 0 ? 0 : (lines == 1 ? _oneLine : _twoLines));
        final top = (LiLook.reactorRow - height) / 2;
        return Stack(
          children: [
            Positioned(
              left: 0,
              right: 0,
              top: top,
              // Two texts on one baseline (a paragraph of two sizes draws its larger run 2 px low); the name is cut,
              // the degree kept (spec §5.5: "name ellipsizes").
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Flexible(
                    child: Text(name, style: LiType.reactionsName, maxLines: 1, overflow: TextOverflow.ellipsis),
                  ),
                  if (degree != null) Text(' • $degree', style: LiType.degree, maxLines: 1),
                ],
              ),
            ),
            if (hasHeadline)
              Positioned(
                left: 0,
                right: 0,
                top: top + _nameBox,
                child: Text(
                  words,
                  style: LiType.reactionsHeadline,
                  textHeightBehavior: liParagraph,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
          ],
        );
      },
    );
  }
}
