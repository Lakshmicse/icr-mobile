// LinkedIn's "People I follow" (capture n01, its empty state; 1080 x 2400 px at 2.625 px per dp), measured 15 Dec 2026
// with work/pxa.py and work/groups/tfit.py; everything else is the kit's (docs/network/NETWORK.md "Kit"):
//
//   Toolbar   the back arrow's ink 19.8-36.2 dp across (centre 28 dp), the title "People I follow" 20 sp Medium
//             #191919 (PIL Medium coverage 1.01 at 20 sp; 355 px wide) from x 73.5 dp, ink 44.2-64.0 dp down:
//             the Groups toolbar's (`LiToolbar`: 20.4/500 at x 72, arrow centred at x 28), reused as it is.
//   Picture   336 x 336 px (128.0 dp), centred across (x 141.7-269.7 dp), ink from y 1090 px: the kit's 128 dp
//             empty picture (`MnEmptyState`, the groups' people picture; LinkedIn's own art is not ours to copy).
//   Sentence  "Looks like you are not following anyone." 14 sp Regular #666666 (coverage 0.95, 649 px wide),
//             centred, no title above it; its baseline 81 px (30.9 dp) under the picture's foot (the kit's
//             `emptyBodyBaselineAlone`, 82 px on n20: kept, a pixel apart). The look is LinkedIn's; the words are
//             not (`mnNoneFollowing`): this tab lists only people followed outside one's connections.
//   Placement the picture and sentence (1090-1515 px, centre 1302.5) sit in the middle of the page under the toolbar
//             (210-2400 px, centre 1305): centred, not hung from the top as n20's are. Here they are centred in the
//             room under the tabs.
//
// Not captured (LinkedIn showed no one followed): the rows are the kit's `MnPersonRow` (n19's), as on every My Network
// list; the tabs `MnTabs` (n19/n20's Received | Sent); the count line `MnListHeader`'s look (n02's "0 connections"),
// wrapping to a second line where the website's sentence is longer than the width.

import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/util/links.dart';
import '../../../account/widgets/account_session.dart' show maybeAuth;
import '../../../timeline/look/li_group_art.dart';
import '../../../timeline/look/li_group_kit.dart';
import '../../../timeline/look/li_look.dart';
import '../../connections/connection_models.dart';
import '../../connections/connections_repository.dart';
import '../look/mn_kit.dart';
import '../my_network_controller.dart' show MyNetworkController;
import '../my_network_nav.dart' show MyNetworkNav;
import '../my_network_words.dart' show mnCouldNotLoad;
import 'my_follow_controller.dart';
import 'my_follow_words.dart';

/// Following and followers (NETWORK.md D8; the website's `/network?tab=following[&list=followers]`, its
/// `FollowingPanel`): one page with two tabs, **Following** (the people the reader follows outside their connections)
/// and **Followers** (everyone following them, connections included), each a list of LinkedIn's person rows with a
/// Following or Follow pill. Follow sends at once; Following asks "Unfollow `<name>`?" first; either way the row stays,
/// so a mistake is undone in place. The count over each list is the API's, kept in step with what changes.
///
/// The title is the website's "`<first name>`'s Network", which names neither tab: LinkedIn's own title for its one
/// list, "People I follow" (n01), would repeat the Following tab and be wrong over Followers.
///
/// [followers] opens on Followers. [repository], [viewerId] and [viewerFirstName] default to the session's;
/// [onOpenMember] (a profile slug or id) to the app's member page through the website's `/members/<x>`.
///
/// Keys: `mn-follow-tab-following` / `-followers`, `mn-follow-list-<tab>`, `mn-follow-count-<tab>`,
/// `mn-follow-row-<tab>-<id>`, `mn-follow-pill-<tab>-<id>`; the kit's `mn-empty`, `mn-loading`, `mn-error`,
/// `mn-error-retry`.
class MyFollowScreen extends StatefulWidget {
  const MyFollowScreen({
    super.key,
    this.followers = false,
    this.repository,
    this.viewerId,
    this.viewerFirstName,
    this.onOpenMember,
  });

  /// Open on the Followers tab rather than Following.
  final bool followers;

  final ConnectionsRepository? repository;

  /// The reader's account id (the Followers list is theirs); the session's when null.
  final String? viewerId;

  /// The reader's first name, for the title; the session's when null.
  final String? viewerFirstName;

  final ValueChanged<String>? onOpenMember;

  @override
  State<MyFollowScreen> createState() => _MyFollowScreenState();
}

class _MyFollowScreenState extends State<MyFollowScreen> {
  late final MyFollowController _controller;
  late MnFollowTab _tab = widget.followers ? MnFollowTab.followers : MnFollowTab.following;
  late final String _title;

  @override
  void initState() {
    super.initState();
    final user = maybeAuth(context)?.user;
    _title = mnFollowTitle(widget.viewerFirstName ?? user?.firstName);
    _controller = MyFollowController(
      repository: widget.repository ?? MyNetworkController.of(context)?.repository ?? connectionsRepositoryOf(context),
      viewerId: widget.viewerId ?? user?.id,
    );
    _controller.show(_tab);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _select(int index) {
    final next = MnFollowTab.values[index];
    if (next == _tab) return;
    setState(() => _tab = next);
    _controller.show(next);
  }

  void _openMember(FollowListPerson person) {
    final open = widget.onOpenMember;
    if (open != null) return open(person.openKey);
    unawaited(openSitePage(context, '/members/${Uri.encodeComponent(person.openKey)}'));
  }

  void _say(String? text) {
    if (text != null && mounted) showGroupToast(context, text);
  }

  Future<void> _pill(FollowListPerson person) async {
    if (_controller.isBusy(person.id)) return;
    if (!person.viewerFollows) {
      _say(await _controller.follow(person.id));
      return;
    }
    final first = person.firstName.trim().isEmpty ? person.fullName : person.firstName.trim();
    final sure = await showLiDialog(
      context,
      title: mnUnfollowTitle(person.fullName),
      message: mnUnfollowBody(first),
      action: mnUnfollow,
    );
    if (!sure || !mounted) return;
    _say(await _controller.unfollow(person.id));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: LiLook.white,
    appBar: LiToolbar(title: _title),
    body: LiToolbarShadow.over(
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MnTabs(
            labels: const [mnFollowingTab, mnFollowersTab],
            index: _tab.index,
            onTap: _select,
            tabKeys: const [Key('mn-follow-tab-following'), Key('mn-follow-tab-followers')],
          ),
          Expanded(
            child: IndexedStack(
              index: _tab.index,
              children: [
                for (final tab in MnFollowTab.values)
                  _MnFollowTabView(
                    tab: tab,
                    controller: _controller,
                    active: tab == _tab,
                    onOpen: _openMember,
                    onPill: (p) => unawaited(_pill(p)),
                    onSay: _say,
                  ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

/// One tab's list: its own scroll position (kept while the other tab is open), the first page's loading, failure and
/// empty states, the count line, the rows and a foot that reads the next page as it nears.
class _MnFollowTabView extends StatefulWidget {
  const _MnFollowTabView({
    required this.tab,
    required this.controller,
    required this.active,
    required this.onOpen,
    required this.onPill,
    required this.onSay,
  });

  final MnFollowTab tab;
  final MyFollowController controller;

  /// The tab on screen: only it asks for next pages.
  final bool active;
  final ValueChanged<FollowListPerson> onOpen;
  final ValueChanged<FollowListPerson> onPill;
  final ValueChanged<String?> onSay;

  @override
  State<_MnFollowTabView> createState() => _MnFollowTabViewState();
}

class _MnFollowTabViewState extends State<_MnFollowTabView> {
  /// How near the foot a next page is asked for (as P08's lists): about six rows.
  static const _moreWithin = 600.0;

  final _scroll = ScrollController();

  MnFollowTab get _tab => widget.tab;
  MyFollowController get _c => widget.controller;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _nearFoot(ScrollMetrics metrics) {
    final list = _c.listOf(_tab);
    if (widget.active && list.hasNext && metrics.extentAfter < _moreWithin) unawaited(_c.loadMore(_tab));
  }

  /// After a page lands with the foot still in view (a short list, a tall screen), the next is asked at once.
  void _checkFoot() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      final list = _c.listOf(_tab);
      if (list.moreFailed || list.loadingMore) return;
      _nearFoot(_scroll.position);
    });
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _c,
    builder: (context, _) {
      final list = _c.listOf(_tab);
      return NotificationListener<ScrollNotification>(
        onNotification: (n) {
          if (n is ScrollStartNotification && n.dragDetails != null) _c.retryMore(_tab);
          _nearFoot(n.metrics);
          return false;
        },
        child: RefreshIndicator(
          color: LiLook.blue,
          onRefresh: () async => widget.onSay(await _c.refresh(_tab)),
          child: CustomScrollView(
            key: Key('mn-follow-list-${_tab.name}'),
            controller: _scroll,
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: _slivers(context, list),
          ),
        ),
      );
    },
  );

  List<Widget> _slivers(BuildContext context, MnFollowList list) {
    final gesture = MediaQuery.paddingOf(context).bottom;
    // A tab never opened draws nothing (its spinner would turn unseen behind the other).
    if (!list.started) return const [SliverToBoxAdapter(child: SizedBox.shrink())];
    if (list.loading) return const [SliverToBoxAdapter(child: MnLoadingRow())];
    if (list.failed) {
      return [
        SliverToBoxAdapter(
          child: MnErrorRow(message: mnCouldNotLoad, onRetry: () => unawaited(_c.retry(_tab))),
        ),
      ];
    }
    final rows = list.rows;
    if (rows.isEmpty) {
      // A reader with connections follows them (connecting makes two people follow each other), so an empty Following
      // says why they are not here and opens them (My Network's summary; nothing more while it is unread).
      final connected =
          _tab == MnFollowTab.following && (MyNetworkController.of(context)?.summary?.connections ?? 0) > 0;
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: Padding(
            padding: EdgeInsets.only(bottom: gesture),
            child: Center(
              child: MnEmptyState(
                title: '',
                body: switch (_tab) {
                  MnFollowTab.following => connected ? mnNoneFollowingConnected : mnNoneFollowing,
                  MnFollowTab.followers => mnNoneFollowers,
                },
                art: const GroupIllustration(GroupArtKind.members),
                // A hugging pill cannot cut its words: at a large text size it shrinks rather than overflow.
                action: connected
                    ? FittedBox(
                        fit: BoxFit.scaleDown,
                        child: MnPill(
                          key: const Key('mn-follow-see-connections'),
                          kind: MnPillKind.connect,
                          label: mnSeeConnections,
                          onTap: () => unawaited(MyNetworkNav.openConnections(context)),
                        ),
                      )
                    : null,
                top: 0,
              ),
            ),
          ),
        ),
      ];
    }
    if (list.hasNext) _checkFoot();
    final total = list.total;
    return [
      if (total != null)
        SliverToBoxAdapter(
          child: MnFollowCountLine(
            key: Key('mn-follow-count-${_tab.name}'),
            text: _tab == MnFollowTab.following ? mnFollowingCount(total) : mnFollowersCount(total),
          ),
        ),
      SliverList.builder(
        itemCount: rows.length,
        itemBuilder: (context, i) => _row(rows[i], last: i == rows.length - 1 && !list.hasNext),
      ),
      if (list.loadingMore)
        const SliverToBoxAdapter(child: MnLoadingRow())
      else if (list.moreFailed)
        SliverToBoxAdapter(
          child: MnErrorRow(
            message: mnCouldNotLoad,
            onRetry: () {
              _c.retryMore(_tab);
              unawaited(_c.loadMore(_tab));
            },
          ),
        ),
      SliverToBoxAdapter(child: SizedBox(height: gesture + 16)),
    ];
  }

  Widget _row(FollowListPerson p, {required bool last}) {
    final follows = p.viewerFollows;
    final kind = follows ? MnPillKind.following : MnPillKind.follow;
    return MnPersonRow(
      key: Key('mn-follow-row-${_tab.name}-${p.id}'),
      name: p.fullName,
      headline: p.line,
      photoUrl: p.avatarUrl,
      onTap: () => widget.onOpen(p),
      divider: !last,
      trailing: MnPill(
        key: Key('mn-follow-pill-${_tab.name}-${p.id}'),
        kind: kind,
        busy: _c.isBusy(p.id),
        semanticLabel: MnSuggestionCard.pillSentence(kind, p.fullName),
        onTap: () => widget.onPill(p),
      ),
    );
  }
}

/// The line over a list ("You are following 8 people out of your network", "12 people follow you"): the look of
/// LinkedIn's "0 connections" line on n02 ([MnListHeader]: 16 sp #666666, its baseline 81 px down a 133 px row, a
/// hairline under it), except that the website's longer sentence wraps to a second line rather than being cut, the
/// row growing by that line.
class MnFollowCountLine extends StatelessWidget {
  const MnFollowCountLine({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    final painter = TextPainter(
      text: TextSpan(text: 'Hg', style: MnType.listCount),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
    )..layout();
    final descent = painter.height - painter.computeDistanceToActualBaseline(TextBaseline.alphabetic);
    painter.dispose();
    final under = MnLook.headerRow - MnLook.headerBaseline - descent;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: MnLook.headerRow),
          child: Padding(
            padding: EdgeInsets.fromLTRB(MnLook.listSide, 0, MnLook.listSide, under < 0 ? 0 : under),
            child: Align(
              alignment: AlignmentDirectional.topStart,
              heightFactor: 1,
              child: Baseline(
                baseline: MnLook.headerBaseline,
                baselineType: TextBaseline.alphabetic,
                child: Text(text, style: MnType.listCount, maxLines: 2, overflow: TextOverflow.ellipsis),
              ),
            ),
          ),
        ),
        const SizedBox(
          height: LiLook.hairline,
          child: ColoredBox(color: LiLook.divider),
        ),
      ],
    );
  }
}
