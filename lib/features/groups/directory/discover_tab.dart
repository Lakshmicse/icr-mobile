import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../timeline/look/li_group_art.dart';
import '../../timeline/look/li_group_kit.dart';
import '../../timeline/look/li_look.dart';
import '../data/group_models.dart';
import '../groups_controller.dart';
import '../join/group_join_pill.dart';
import 'directory_kit.dart';
import 'directory_words.dart';
import 'my_groups_tab.dart' show openGroupFrom;

/// The Groups page's Discover tab (GROUPS.md §2.1.3, decision 42): the website's search over the paged directory
/// (`GET /groups?page&limit=12[&search]`), drawn as LinkedIn's two-column grid of cards (LI-OUT §3.4).
///
/// Its search row stays under the tabs; under it, the count line ("12 groups found", once the first page is in), then
/// the grid: two columns 12.2 dp from the sides and 8 dp apart both ways, the first row 12.2 dp under the count line;
/// the next page is asked when the grid is within 600 dp of its end. The page owns the words, the 300 ms wait after
/// the last key and which words were asked ([asked], null until the tab first shows).
class DiscoverTab extends StatefulWidget {
  const DiscoverTab({
    super.key,
    required this.words,
    required this.focusNode,
    required this.asked,
    required this.onTyped,
    required this.onCleared,
    required this.onSubmitted,
    required this.onRetry,
    required this.onShown,
  });

  /// The search field's words.
  final TextEditingController words;
  final FocusNode focusNode;

  /// The words this page last asked the directory for; null before the tab first showed.
  final String? asked;
  final ValueChanged<String> onTyped;
  final VoidCallback onCleared;
  final ValueChanged<String> onSubmitted;
  final VoidCallback onRetry;

  /// The page was built (the tab chosen, or a swipe bringing it in): the directory is read the first time.
  final VoidCallback onShown;

  @override
  State<DiscoverTab> createState() => _DiscoverTabState();
}

class _DiscoverTabState extends State<DiscoverTab> {
  final _scroll = ScrollController();

  /// The next page is asked when the grid is this close to its end (GROUPS.md §2.1.3).
  static const nearEnd = 600.0;

  @override
  void initState() {
    super.initState();
    // After the frame: a read tells the session's controller, which the page watches.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onShown();
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// Asks the next page when the grid is near its end: after a scroll, and after a page that leaves it short.
  void _checkEnd() {
    if (!mounted || !_scroll.hasClients) return;
    final position = _scroll.position;
    if (!position.hasContentDimensions) return;
    if (position.extentAfter < nearEnd) unawaited(context.read<GroupsController>().loadMoreDirectory());
  }

  bool _onScroll(ScrollNotification note) {
    if (note.metrics.axis == Axis.vertical && note.metrics.extentAfter < nearEnd) {
      unawaited(context.read<GroupsController>().loadMoreDirectory());
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final groups = context.watch<GroupsController>();
    final asked = widget.asked;
    final loading = asked == null || groups.discoverLoading;
    final error = loading ? null : groups.discoverError;
    final found = groups.discover;
    final shown = !loading && error == null && groups.discoverLoaded;
    if (shown && groups.discoverHasMore && !groups.discoverLoadingMore) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _checkEnd());
    }
    final words = groups.discoverSearch.trim();
    return ColoredBox(
      color: LiLook.white,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LiListSearchRow(
            hint: GroupsPageWords.searchHint,
            controller: widget.words,
            focusNode: widget.focusNode,
            onChanged: widget.onTyped,
            onClear: widget.onCleared,
            onSubmitted: widget.onSubmitted,
            fieldKey: const ValueKey('groups-search'),
            clearKey: const ValueKey('groups-search-clear'),
          ),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) => NotificationListener<ScrollNotification>(
                onNotification: _onScroll,
                child: CustomScrollView(
                  controller: _scroll,
                  slivers: [
                    SliverToBoxAdapter(
                      child: _CountLine(text: shown ? GroupsPageWords.found(groups.discoverTotal) : null),
                    ),
                    if (loading)
                      const SliverToBoxAdapter(
                        child: Padding(
                          padding: EdgeInsets.only(top: _underCount),
                          child: Center(child: DirectoryLoading()),
                        ),
                      )
                    else if (error != null)
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.only(top: _underCount),
                          child: Center(
                            child: DirectoryFailure(message: error, onRetry: widget.onRetry),
                          ),
                        ),
                      )
                    else if (found.isEmpty)
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(LiLook.groupSide, _underCount, LiLook.groupSide, 0),
                          child: Text(
                            words.isEmpty ? GroupsPageWords.noneYet : GroupsPageWords.noneFound(words),
                            key: const ValueKey('groups-discover-empty'),
                            style: LiType.emptyBody,
                            textAlign: TextAlign.center,
                          ),
                        ),
                      )
                    else ...[
                      SliverPadding(
                        padding: const EdgeInsets.only(top: LiLook.groupSide),
                        sliver: _Grid(groups: found, width: constraints.maxWidth),
                      ),
                      if (groups.discoverLoadingMore)
                        const SliverToBoxAdapter(
                          child: SizedBox(
                            key: ValueKey('groups-more'),
                            height: 48,
                            child: Center(child: LiSpinner()),
                          ),
                        ),
                    ],
                    SliverToBoxAdapter(
                      child: SizedBox(height: MediaQuery.paddingOf(context).bottom + LiLook.groupSide),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// What sits 24 dp under the count line: the spinner of a first page, a failure, or "No group matches …".
const _underCount = 24.0;

/// The count line (`groups-found`): 32 dp, its words 12/400 #666666 at x 12.2, centred on it. Empty while the first
/// page of a search is on its way.
class _CountLine extends StatelessWidget {
  const _CountLine({required this.text});

  final String? text;

  @override
  Widget build(BuildContext context) {
    final words = text;
    return SizedBox(
      height: 32,
      child: words == null
          ? null
          : Padding(
              padding: const EdgeInsets.symmetric(horizontal: LiLook.groupSide),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  words,
                  key: const ValueKey('groups-found'),
                  style: LiType.personMeta,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
    );
  }
}

/// The grid (`groups-grid`, LI-OUT §3.4): rows of two cards, 222.5 dp tall and 8 dp apart, the first column 12.2 dp
/// from the left and the second 8 dp after it, 12.2 dp from the right; the two share the width as LinkedIn's do, the
/// first taking the odd pixel (189.7 and 189.3 dp on the reference phone). The API's order, never re-sorted.
class _Grid extends StatelessWidget {
  const _Grid({required this.groups, required this.width});

  final List<GroupSummary> groups;
  final double width;

  @override
  Widget build(BuildContext context) {
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final inner = math.max(0.0, width - 2 * LiLook.groupSide - LiLook.groupSectionGap);
    final first = math.min(inner, (inner * dpr / 2).ceilToDouble() / dpr);
    final second = inner - first;
    final rows = (groups.length + 1) ~/ 2;
    return SliverList.builder(
      key: const ValueKey('groups-grid'),
      itemCount: rows,
      itemBuilder: (context, row) {
        final left = groups[row * 2];
        final right = row * 2 + 1 < groups.length ? groups[row * 2 + 1] : null;
        return Padding(
          padding: EdgeInsets.only(
            left: LiLook.groupSide,
            right: LiLook.groupSide,
            bottom: row == rows - 1 ? 0 : LiLook.groupSectionGap,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              DiscoverCard(key: ValueKey('groups-card:${left.slug}'), group: left, width: first),
              const SizedBox(width: LiLook.groupSectionGap),
              if (right != null) DiscoverCard(key: ValueKey('groups-card:${right.slug}'), group: right, width: second),
            ],
          ),
        );
      },
    );
  }
}

/// A Discover card (LI-OUT §3.4), [width] wide and 222.5 dp tall: white, 7.5 dp corners, a 1 dp #E8E8E8 edge and a
/// 1-2 dp shadow; the cover strip (62.1 dp, centre-cropped, or the default art) clipped by the top corners; the logo
/// 96 dp square centred 12.2 dp down in a 1 dp frame of black 8 %; the name 16/500 #1A1A1A centred on one line with
/// "…" (its box 6.1 dp in from each side) on a 133.4 dp baseline; "`<N> members`" 12/400 #666666 centred on 158.9;
/// the join pill ([GroupJoinPill], the Discover look) 12.2 dp in from each side with its top at 178.3. No dismiss X
/// (decision 42: no route). The card opens the group (one tap target, "`<name>, <N> members`"); the pill joins, asks,
/// accepts, withdraws or leaves.
class DiscoverCard extends StatelessWidget {
  const DiscoverCard({super.key, required this.group, required this.width});

  final GroupSummary group;
  final double width;

  /// The name's and the count's box: 16 px in from each side (177.5 dp in a 189.7 dp card).
  static const _textInset = 16 * LiLook.refPx;

  /// The card's edge and the logo's frame: black at 9 %, #E8E8E8 on white and a darker line over a cover, as
  /// LinkedIn's (g04: the edge 2 px inside the card, the frame 2-3 px just outside the 96 dp logo).
  static const _line = Color(0x17000000);
  static const _edge = 2 * LiLook.refPx;
  static const _frame = 1.0;

  /// The pill's 48 dp touch box starts 8 dp above the drawn pill.
  static const _pillBox = LiLook.groupDiscoverPillTop - 8;

  static const _shape = RoundedRectangleBorder(
    borderRadius: BorderRadius.all(Radius.circular(LiLook.groupDiscoverRadius)),
    side: BorderSide(color: _line, width: _edge),
  );

  @override
  Widget build(BuildContext context) {
    final members = group.membersLine;
    const logo = LiLook.groupDiscoverLogo;
    return SizedBox(
      width: width,
      height: LiLook.groupDiscoverCardHeight,
      child: DecoratedBox(
        decoration: const ShapeDecoration(shape: _shape, shadows: _cardShadow),
        child: Material(
          color: LiLook.white,
          shape: _shape,
          clipBehavior: Clip.antiAlias,
          child: Stack(
            children: [
              Positioned.fill(
                child: Semantics(
                  container: true,
                  button: true,
                  label: GroupsPageWords.rowLabel(group.name, members),
                  onTap: () => openGroupFrom(context, group),
                  excludeSemantics: true,
                  child: InkWell(
                    onTap: () => openGroupFrom(context, group),
                    child: Stack(
                      children: [
                        Positioned(
                          left: 0,
                          right: 0,
                          top: 0,
                          child: GroupCoverArt(cover: group.cover, height: LiLook.groupDiscoverCover),
                        ),
                        Positioned(
                          left: (width - logo) / 2 - _frame,
                          top: LiLook.groupSide - _frame,
                          child: DecoratedBox(
                            position: DecorationPosition.foreground,
                            decoration: BoxDecoration(
                              border: Border.all(color: _line, width: _frame),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.all(_frame),
                              child: GroupLogoArt(logo: group.logo, size: logo),
                            ),
                          ),
                        ),
                        Positioned(
                          left: _textInset,
                          right: _textInset,
                          top: 0,
                          child: Baseline(
                            baseline: LiLook.groupDiscoverNameBaseline,
                            baselineType: TextBaseline.alphabetic,
                            // The words' box is the whole width, so they are centred in it.
                            child: SizedBox(
                              width: double.infinity,
                              child: Text(
                                group.name,
                                style: LiType.discoverName,
                                textAlign: TextAlign.center,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                softWrap: false,
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          left: _textInset,
                          right: _textInset,
                          top: 0,
                          child: Baseline(
                            baseline: LiLook.groupDiscoverCountBaseline,
                            baselineType: TextBaseline.alphabetic,
                            child: SizedBox(
                              width: double.infinity,
                              child: Text(
                                members,
                                style: LiType.discoverCount,
                                textAlign: TextAlign.center,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                softWrap: false,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Positioned(
                left: LiLook.groupSide,
                top: _pillBox,
                child: GroupJoinPill(group: group, width: width - 2 * LiLook.groupSide),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A Discover card's 1-2 dp shadow, fitted to LinkedIn's in `g04-discover.png` (LI-OUT §3.4: under the first row's
/// cards #DDDDDD #EAEAEA #F2F2F2 #F8F8F8 #FCFCFC #FEFEFE, at their sides #E4E4E4 or #EDEDED fading over 4-5 px, above
/// them #F2F2F2 #FBFBFB #FEFEFE): black 22 %, 1 px down, blurred σ 2 px (0.76 dp; a blur radius r is σ = 0.577 r +
/// 0.5). LinkedIn's lean with Android's light (darker on a card's left, and further down the screen); a fixed shadow
/// takes the first row's middle.
const _cardShadow = [BoxShadow(offset: Offset(0, LiLook.refPx), blurRadius: 0.4537, color: Color(0x38000000))];
