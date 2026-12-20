import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../feed/feed_models.dart';
import '../../timeline/card/group_card_context.dart';
import '../../timeline/card/li_post_card.dart';
import '../../timeline/look/li_group_kit.dart';
import '../../timeline/look/li_look.dart';
import '../../timeline/timeline_controller.dart';
import '../data/group_models.dart';
import '../group_feed_controller.dart';
import '../groups_controller.dart';
import '../groups_nav.dart';
import '../groups_scope.dart';
import 'group_page_scope.dart';
import 'page_text.dart';
import 'page_words.dart';

/// Search in this group (GROUPS.md §2.8): posts in the group, or "Search all of ICR".
Future<void> openGroupSearch(BuildContext context, GroupDetail group) =>
    GroupsScope.push<void>(context, (_) => GroupSearchScreen(group: group), place: group.sitePath);

/// LinkedIn's in-group search (LI-OUT §11): a bare field in the toolbar (hint "Search", focused with the keyboard
/// up); while nothing has been searched, or the words are being changed, "Search posts in this group" (which runs the
/// search, as the keyboard's search key does) and "Search all of ICR" (the global search with the words). The results
/// are the group's posts holding the words, in the group look of the timeline's card, paged as the group's feed
/// (a second `GroupFeedController` with the words); "No posts match …" when there are none.
class GroupSearchScreen extends StatefulWidget {
  const GroupSearchScreen({super.key, required this.group});

  final GroupDetail group;

  @override
  State<GroupSearchScreen> createState() => _GroupSearchScreenState();
}

class _GroupSearchScreenState extends State<GroupSearchScreen> {
  final _field = TextEditingController();
  final _focus = FocusNode();
  final _scroll = ScrollController();
  GroupFeedController? _results;

  /// The words the results are for; null before the first search.
  String? _searched;

  /// The words changed since the search ran: the two rows are back.
  bool _changing = false;
  bool _pinning = false;

  GroupDetail get _group => widget.group;

  static const _loadMoreWithin = 600.0;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_maybeLoadMore);
  }

  @override
  void dispose() {
    _field.dispose();
    _focus.dispose();
    _scroll.dispose();
    _dropResults();
    super.dispose();
  }

  void _dropResults() {
    final results = _results;
    if (results == null) return;
    results.removeListener(_onResults);
    results.dispose();
    _results = null;
  }

  /// The results changed: drawn again, and the next page asked once they are laid out if they end within reach (a
  /// first page shorter than the screen is never scrolled).
  void _onResults() {
    if (!mounted) return;
    setState(() {});
    WidgetsBinding.instance.addPostFrameCallback((_) => _maybeLoadMore());
  }

  void _maybeLoadMore() {
    if (!mounted || !_scroll.hasClients) return;
    if (_scroll.position.extentAfter < _loadMoreWithin) unawaited(_results?.loadMore());
  }

  /// Runs the search for the words typed (nothing when there are none).
  void _search() {
    final words = _field.text.trim();
    if (words.isEmpty) return;
    _focus.unfocus();
    _dropResults();
    final results = GroupFeedController(
      repository: context.read<GroupsController>().repository,
      timeline: context.read<TimelineController>(),
      slug: _group.slug,
      search: words,
    )..addListener(_onResults);
    _results = results;
    setState(() {
      _searched = words;
      _changing = false;
    });
    unawaited(results.start());
  }

  void _changed(String _) {
    if (_searched != null && !_changing) setState(() => _changing = true);
  }

  /// Pin or unpin from a result's menu: the toast, the results again, and the group's page under this one reads its
  /// first page again (decision 33).
  Future<void> _pin(BuildContext card, FeedPost post, {required bool pin}) async {
    if (_pinning) return;
    setState(() => _pinning = true);
    final groups = context.read<GroupsController>();
    final group = groups.viewOf(_group.slug).group ?? _group;
    final error = await groups.setPinned(group, post, pinned: pin);
    if (mounted) showGroupToast(context, error ?? (pin ? GroupPageWords.pinned : GroupPageWords.unpinned));
    GroupFeedEvents.pinned(_group.slug);
    await _results?.refresh();
    if (mounted) setState(() => _pinning = false);
  }

  @override
  Widget build(BuildContext context) {
    final showRows = _searched == null || _changing;
    final group = context.select<GroupsController, GroupDetail?>((g) => g.viewOf(_group.slug).group) ?? _group;
    return Scaffold(
      key: const ValueKey('group-search-page'),
      backgroundColor: showRows ? LiLook.white : LiLook.groupGap,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LiToolbar(
            groupPlacement: true,
            middle: _SearchField(controller: _field, focusNode: _focus, onChanged: _changed, onSubmit: _search),
          ),
          Expanded(
            child: MediaQuery.removePadding(
              context: context,
              removeTop: true,
              child: LiToolbarShadow.over(showRows ? _rows() : _resultsView(group)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _rows() => ColoredBox(
    color: LiLook.white,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          container: true,
          button: true,
          label: '${GroupPageWords.searchPosts}, ${GroupPageWords.searchIn(_group.name)}',
          onTap: _search,
          excludeSemantics: true,
          child: Material(
            color: LiLook.callout,
            child: InkWell(
              key: const ValueKey('group-search-posts'),
              onTap: _search,
              child: SizedBox(
                height: 56,
                child: Stack(
                  children: [
                    Positioned(
                      left: 16.4,
                      right: 16,
                      top: 0,
                      child: Baseline(
                        baseline: 27.43,
                        baselineType: TextBaseline.alphabetic,
                        child: Text(GroupPageWords.searchPosts, style: LiType.suggestTitle, maxLines: 1),
                      ),
                    ),
                    Positioned(
                      left: 16.4,
                      right: 16,
                      top: 0,
                      child: Baseline(
                        baseline: 44.57,
                        baselineType: TextBaseline.alphabetic,
                        child: Text(
                          GroupPageWords.searchIn(_group.name),
                          style: LiType.suggestSub,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        const LiDivider(),
        // "Search all of ICR": its words' baseline 28.57 dp under the line, its 48 dp button 13.3 dp under it (LI-OUT
        // §11).
        SizedBox(
          height: _searchAllTop + 48,
          child: Stack(
            children: [
              Positioned(
                left: 0,
                right: 0,
                top: _searchAllTop,
                height: 48,
                child: Semantics(
                  container: true,
                  button: true,
                  label: GroupPageWords.searchAll,
                  onTap: _searchAll,
                  excludeSemantics: true,
                  child: InkWell(key: const ValueKey('group-search-all'), onTap: _searchAll),
                ),
              ),
              Positioned(
                left: 16.4,
                right: 16,
                top: 0,
                child: IgnorePointer(
                  child: Baseline(
                    baseline: 28.57 - LiLook.hairline,
                    baselineType: TextBaseline.alphabetic,
                    child: Text(GroupPageWords.searchAll, style: LiType.searchAllLink, maxLines: 1),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  static const _searchAllTop = 149.3 - 136.0 - LiLook.hairline;

  void _searchAll() => unawaited(context.read<GroupsNav>().searchAll(context, _field.text.trim()));

  Widget _resultsView(GroupDetail group) {
    final results = _results;
    final words = _searched ?? '';
    if (results == null) return const SizedBox.shrink();
    final posts = results.posts;
    if (posts.isEmpty) {
      if (results.error != null && !results.loading) {
        return Center(
          key: const ValueKey('group-search-failed'),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(results.error!, style: LiType.emptyBody, textAlign: TextAlign.center),
                const SizedBox(height: 16),
                LiGroupPill(
                  key: const ValueKey('group-search-retry'),
                  label: GroupPageWords.tryAgain,
                  look: LiPillLook.primary,
                  onTap: () => unawaited(results.refresh()),
                ),
              ],
            ),
          ),
        );
      }
      if (!results.loadedOnce || results.loading) {
        return const Align(
          alignment: Alignment.topCenter,
          child: Padding(padding: EdgeInsets.only(top: 48), child: LiSpinner()),
        );
      }
      return ColoredBox(
        key: const ValueKey('group-search-empty'),
        color: LiLook.white,
        child: Align(
          alignment: Alignment.topCenter,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 48, 24, 0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(GroupPageWords.noMatches(words), style: LiType.emptySmallTitle, textAlign: TextAlign.center),
                const SizedBox(height: 8),
                Text(GroupPageWords.noMatchesBody, style: LiType.emptyBody, textAlign: TextAlign.center),
              ],
            ),
          ),
        ),
      );
    }
    final viewer = group.viewer;
    final gesture = MediaQuery.paddingOf(context).bottom;
    return GroupCardContext(
      groupId: group.id,
      slug: group.slug,
      member: viewer.status == GroupStanding.active,
      manager: viewer.canManage,
      privateGroup: group.isPrivate,
      isAdminAuthor: results.isAdminAuthor,
      pinning: _pinning,
      onPin: _pin,
      onReported: (card) => showGroupToast(card.mounted ? card : context, GroupPageWords.reported),
      child: CustomScrollView(
        key: const ValueKey('group-search-results'),
        controller: _scroll,
        slivers: [
          SliverList.builder(
            itemCount: posts.length,
            itemBuilder: (context, i) => Padding(
              padding: EdgeInsets.only(top: i == 0 ? 0 : LiLook.groupPostGap),
              child: LiPostCard(key: ValueKey(posts[i].id), post: posts[i], look: PostCardLook.group),
            ),
          ),
          if (results.loadingMore)
            const SliverToBoxAdapter(
              child: SizedBox(height: 48, child: Center(child: LiSpinner())),
            ),
          SliverToBoxAdapter(child: SizedBox(height: gesture)),
        ],
      ),
    );
  }
}

/// The toolbar's bare field (LI-OUT §11): x 56-355.4, its words 16/400 (the hint "Search" #666666, its baseline
/// 57.9 dp down the screen), no magnifier and no line; focused with the keyboard up.
class _SearchField extends StatelessWidget {
  const _SearchField({
    required this.controller,
    required this.focusNode,
    required this.onChanged,
    required this.onSubmit,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final ValueChanged<String> onChanged;
  final VoidCallback onSubmit;

  /// The field ends 56 dp short of the right edge (x 355.4).
  static const _right = 411.43 - 355.4;
  static const _baseline = 57.9 - LiLook.statusBar;

  @override
  Widget build(BuildContext context) {
    final ascent = LineFacts.ascentOf(LiType.groupField, MediaQuery.textScalerOf(context));
    return Stack(
      children: [
        Positioned(
          left: 0,
          right: _right,
          top: _baseline - ascent,
          child: TextField(
            key: const ValueKey('group-search-input'),
            controller: controller,
            focusNode: focusNode,
            autofocus: true,
            style: LiType.groupField,
            cursorColor: LiLook.blue,
            cursorWidth: 2,
            maxLines: 1,
            textInputAction: TextInputAction.search,
            onChanged: onChanged,
            onSubmitted: (_) => onSubmit(),
            decoration: InputDecoration.collapsed(
              hintText: GroupPageWords.searchHint,
              hintStyle: LiType.groupFieldHint,
            ),
          ),
        ),
      ],
    );
  }
}
