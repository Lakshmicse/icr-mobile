import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:provider/provider.dart';

import '../../feed/feed_models.dart';
import '../../forum/widgets/forum_bits.dart' show showImageViewer;
import '../../timeline/card/group_card_context.dart';
import '../../timeline/card/li_post_card.dart';
import '../../timeline/look/li_group_art.dart';
import '../../timeline/look/li_group_kit.dart';
import '../../timeline/look/li_icons.dart';
import '../../timeline/look/li_look.dart';
import '../../timeline/timeline_controller.dart';
import '../../timeline/timeline_nav.dart';
import '../data/group_models.dart';
import '../group_feed_controller.dart';
import '../groups_controller.dart';
import '../groups_nav.dart';
import '../groups_scope.dart';
import '../join/join_flows.dart';
import '../sheets/group_sheets.dart';
import 'group_admin_rows.dart';
import 'group_more_sheet.dart';
import 'group_page_scope.dart';
import 'group_sections.dart';
import 'group_top_card.dart';
import 'page_words.dart';

/// A group's page (GROUPS.md §2.2), drawn from [seed] (a list's card) until its own read comes; [tab] is an older
/// link's `?tab=` (About, Manage or the members page over the page); [replace] puts the page in place of the one on
/// top (`pushReplacement` through `GroupsScope.push`): the form after creating a group, "See all groups" on the
/// not-found page, "Continue to group" from a list.
Future<void> openGroupScreen(
  BuildContext context,
  String slug, {
  GroupSummary? seed,
  GroupLegacyTab? tab,
  bool replace = false,
}) {
  if (seed != null) context.read<GroupsController>().seed(seed);
  return GroupsScope.push<void>(
    context,
    (_) => GroupPageScreen(slug: slug, tab: tab),
    place: '/groups/$slug',
    replace: replace,
  );
}

/// A group's page, LinkedIn's (LI-OUT §4-§6, LI-MEM §2, §10) over ICR's group (decision 7): the fixed toolbar with the
/// group's search look-alike, then one scroll view (pull to refresh) holding the top card, the sections the reader's
/// standing calls for (the setup tips, the welcome note, About, and an outsider's Activity, connections, highlights,
/// admins and suggestions), and, when the reader may read the posts, All / Recommended (pinned under the toolbar once
/// it reaches it) and the group's posts in the group look of the timeline's card. Over it float the guest footer
/// ("Join group to …", once the top card's buttons have scrolled away, for a reader with no standing) and the compose
/// button (for whoever may post).
///
/// The group is read fresh on every open (decision 30) and the page then reads only what the reader's `viewer` calls
/// for (§2.2.9). A group the reader deleted (in Manage) closes its page; one that cannot be found draws "This group is
/// not available".
class GroupPageScreen extends StatefulWidget {
  const GroupPageScreen({super.key, required this.slug, this.tab});

  final String slug;

  /// An older link's `?tab=`, opened over the page once the group has been read.
  final GroupLegacyTab? tab;

  @override
  State<GroupPageScreen> createState() => _GroupPageScreenState();
}

class _GroupPageScreenState extends State<GroupPageScreen> {
  late final GroupsController _groups = context.read<GroupsController>();
  late final TimelineController _timeline = context.read<TimelineController>();
  final _scroll = ScrollController();
  final _topKey = GlobalKey();
  final _buttonsKey = GlobalKey();
  StreamSubscription<String>? _pins;

  GroupFeedController? _feed;

  /// The group object the reads of §2.2.9 last ran for, and which of them ran this open.
  GroupDetail? _fanned;
  bool _feedStarted = false;
  bool _facesRead = false;
  bool _glanceRead = false;
  bool _readable = false;

  /// The buttons row's foot, in the scroll view's offsets (the top card is the first thing in it).
  double? _buttonsFoot;
  bool _guestFooter = false;
  bool _composeShown = true;
  bool _pinning = false;
  bool _closing = false;

  /// The group was already deleted when the page opened (an old notice): the page shows what its read says instead.
  bool _deletedAtOpen = false;

  String get _slug => widget.slug;

  /// The next page is asked once the list is this close to its end (§2.2.5).
  static const _loadMoreWithin = 600.0;

  @override
  void initState() {
    super.initState();
    _deletedAtOpen = _groups.viewOf(_slug).deleted;
    _scroll.addListener(_onScroll);
    _pins = GroupFeedEvents.stream.listen((slug) {
      if (slug == _slug && mounted) unawaited(_feed?.refresh());
    });
    // The page is read on every open; the read starts once the page is built (the controller tells its listeners at
    // once). An older link's tab opens over the page once that read has answered.
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      await _groups.loadGroup(_slug, quietly: _groups.viewOf(_slug).group != null);
      if (mounted) _openTab();
    });
  }

  @override
  void dispose() {
    _pins?.cancel();
    _scroll.dispose();
    final feed = _feed;
    if (feed != null) {
      feed.removeListener(_onFeed);
      feed.dispose();
    }
    super.dispose();
  }

  GroupFeedController _feedOf() =>
      _feed ??= GroupFeedController(repository: _groups.repository, timeline: _timeline, slug: _slug)
        ..addListener(_onFeed);

  void _onFeed() {
    if (!mounted) return;
    setState(() {});
    WidgetsBinding.instance.addPostFrameCallback((_) => _maybeLoadMore());
  }

  // --- what the page reads, per reader (§2.2.9) -----------------------------------------------------------------------

  void _fanOut(GroupDetail group) {
    if (!mounted) return;
    final viewer = group.viewer;
    if (viewer.canReadPosts) {
      final feed = _feedOf();
      if (!_feedStarted) {
        _feedStarted = true;
        unawaited(feed.start());
      } else if (!_readable) {
        // The posts opened again (a private group joined after leaving it).
        unawaited(feed.refresh());
      }
      feed.noteAdmins([
        for (final a in group.admins) a.id,
        if (viewer.role == GroupRole.owner || viewer.role == GroupRole.manager) ?_groups.viewerId,
      ]);
      _glanceRead = false;
    } else if (!_glanceRead) {
      _glanceRead = true;
      unawaited(_groups.loadGlance(_slug));
      unawaited(_groups.loadSuggestions());
    }
    _readable = viewer.canReadPosts;
    if (viewer.canSeeMembers) {
      if (!_facesRead) {
        _facesRead = true;
        unawaited(_groups.loadFaces(_slug));
      }
    } else {
      _facesRead = false;
    }
    if (viewer.status == GroupStanding.active && !viewer.canManage) unawaited(_groups.checkWelcome(group));
    if (viewer.status == GroupStanding.invited && !_groups.invitationsLoaded) unawaited(_groups.loadInvitations());
  }

  /// Pull to refresh: the group and the first page of its posts again, and what the reader's standing reads.
  Future<void> _refresh() async {
    final feed = _feed;
    final reads = <Future<void>>[
      _groups.loadGroup(_slug, quietly: true),
      if (feed != null && _readable) feed.refresh(),
    ];
    await Future.wait(reads);
    final group = _groups.viewOf(_slug).group;
    if (group == null || !mounted) return;
    await Future.wait([
      if (group.viewer.canSeeMembers) _groups.loadFaces(_slug),
      if (!group.viewer.canReadPosts) _groups.loadSuggestions(refresh: true),
      if (group.viewer.canReadPosts && feed == null) _feedOf().start(),
    ]);
  }

  /// An older link's `?tab=`: About over the page, or Manage / the members page once the reader may open them.
  void _openTab() {
    final tab = widget.tab;
    final group = _groups.viewOf(_slug).group;
    if (tab == null || group == null) return;
    final nav = context.read<GroupsNav>();
    switch (tab) {
      case GroupLegacyTab.about:
        unawaited(nav.openAbout(context, group));
      case GroupLegacyTab.manage:
        if (group.viewer.canManage) unawaited(_after(() => nav.openManage(context, _slug)));
      case GroupLegacyTab.members:
        if (group.viewer.canSeeMembers) unawaited(_after(() => nav.openPeople(context, _slug)));
    }
  }

  /// Opens a page over this one; once it closes, a manage action that changed the posts (a held post let through, a
  /// member removed, the review switch) reads the group and the first page again.
  Future<void> _after(Future<Object?> Function() open) async {
    await open();
    if (!mounted || !_groups.feedStale(_slug)) return;
    _groups.clearFeedStale(_slug);
    unawaited(_groups.loadGroup(_slug, quietly: true));
    if (_readable) unawaited(_feed?.refresh());
  }

  // --- scrolling --------------------------------------------------------------------------------------------------

  void _onScroll() {
    _updateFooter();
    _maybeLoadMore();
  }

  void _maybeLoadMore() {
    if (!mounted || !_scroll.hasClients) return;
    if (_scroll.position.extentAfter < _loadMoreWithin) unawaited(_feed?.loadMore());
  }

  /// The guest footer shows while the top card's buttons row is under the toolbar.
  void _updateFooter() {
    final foot = _buttonsFoot;
    final show = foot != null && _scroll.hasClients && _scroll.offset >= foot;
    if (show != _guestFooter) setState(() => _guestFooter = show);
  }

  void _measureButtons() {
    if (!mounted) return;
    final row = _buttonsKey.currentContext?.findRenderObject();
    final card = _topKey.currentContext?.findRenderObject();
    if (row is! RenderBox || card is! RenderBox || !row.attached || !card.attached || !row.hasSize) return;
    final foot = row.localToGlobal(Offset(0, row.size.height), ancestor: card).dy;
    if (foot != _buttonsFoot) {
      _buttonsFoot = foot;
      _updateFooter();
    }
  }

  bool _onUserScroll(UserScrollNotification note) {
    if (note.depth != 0 || note.metrics.axis != Axis.vertical) return false;
    final show = switch (note.direction) {
      ScrollDirection.reverse => false,
      ScrollDirection.forward => true,
      ScrollDirection.idle => note.metrics.pixels <= note.metrics.minScrollExtent ? true : _composeShown,
    };
    if (show != _composeShown) setState(() => _composeShown = show);
    return false;
  }

  // --- what the controls do -------------------------------------------------------------------------------------------

  GroupDetail? get _group => _groups.viewOf(_slug).group;

  void _withGroup(void Function(GroupDetail group) act) {
    final group = _group;
    if (group != null) act(group);
  }

  /// The compose button (§2.2.7): the post box fixed to the group, then what the website says and the post first after
  /// the pinned one.
  Future<void> _compose() async {
    final group = _group;
    if (group == null || !group.viewer.canPost) return;
    final post = await context.read<GroupsNav>().composeInGroup(context, group);
    if (post == null || !mounted) return;
    showGroupToast(context, post.heldForGroup ? GroupPageWords.postedHeld : GroupPageWords.posted);
    _feedOf().insertOwn(post);
  }

  /// Pin or unpin from the strip or the post's menu (§2.4, decision 33): the toast, then the first page again; the pin
  /// controls wait until it lands.
  Future<void> _pin(BuildContext card, FeedPost post, {required bool pin}) async {
    final group = _group;
    if (group == null || _pinning) return;
    setState(() => _pinning = true);
    final error = await _groups.setPinned(group, post, pinned: pin);
    if (mounted) showGroupToast(context, error ?? (pin ? GroupPageWords.pinned : GroupPageWords.unpinned));
    await _feed?.refresh();
    if (mounted) setState(() => _pinning = false);
  }

  void _reported(BuildContext card) => showGroupToast(card.mounted ? card : context, GroupPageWords.reported);

  bool _isAdminAuthor(String authorId) => _feed?.isAdminAuthor(authorId) ?? false;

  void _openPicture(FeedPicture? picture) {
    if (picture != null) unawaited(showImageViewer(context, [picture]));
  }

  void _onTip(GroupSetupTip tip) => _withGroup((group) {
    final nav = context.read<GroupsNav>();
    switch (tip) {
      case GroupSetupTip.approval:
        unawaited(_after(() => nav.openJoinRules(context, group)));
      case GroupSetupTip.welcome:
        unawaited(_after(() => nav.openWelcomeEditor(context, group)));
      case GroupSetupTip.cover || GroupSetupTip.location || GroupSetupTip.rules || GroupSetupTip.industries:
        unawaited(_after(() => nav.openEdit(context, group)));
      case GroupSetupTip.invite:
        unawaited(_after(() => nav.openInvite(context, group)));
      case GroupSetupTip.post:
        unawaited(_compose());
    }
  });

  /// The setup tips still open for [group] (§2.2.4 item 1), in the website's order.
  List<GroupSetupTip> _tipsOf(GroupDetail group) {
    final viewer = group.viewer;
    final closed = _groups.dismissedTips(_slug);
    final feed = _feed;
    bool blank(String? s) => s == null || s.trim().isEmpty;
    final postless = feed != null && feed.loadedOnce && !feed.loading && feed.posts.isEmpty;
    return [
      if (group.joinRules?.approval == GroupJoinApproval.admin) GroupSetupTip.approval,
      if (blank(group.welcomeNote)) GroupSetupTip.welcome,
      if (group.cover == null) GroupSetupTip.cover,
      if (blank(group.location)) GroupSetupTip.location,
      if (blank(group.rules)) GroupSetupTip.rules,
      if (group.industries.isEmpty) GroupSetupTip.industries,
      if (group.memberCount < 5 && viewer.canInvite) GroupSetupTip.invite,
      if (postless && viewer.canPost) GroupSetupTip.post,
    ].where((tip) => !closed.contains(tip.id)).toList();
  }

  /// The top card's handlers, acting from [page], a context under the page's [GroupPageActions] (the badge sheet's
  /// "Start a post" finds the page's own post box flow there).
  GroupTopCardActions _actionsFor(GroupSummary shown, BuildContext page) {
    final nav = page.read<GroupsNav>();
    return GroupTopCardActions(
      onCover: () => _openPicture(shown.cover),
      onLogo: () => _openPicture(shown.logo),
      onInfo: () => _withGroup((g) => unawaited(nav.openAbout(page, g))),
      onType: () => _withGroup((g) => unawaited(nav.openAbout(page, g))),
      onBell: () => unawaited(showGroupBellSheet(page, _slug)),
      onBadge: () => _withGroup((g) => unawaited(showGroupBadgeSheet(page, g))),
      onMembers: () => unawaited(_after(() => nav.openPeople(page, _slug))),
      onJoin: () => _withGroup((g) => unawaited(joinGroupFlow(page, g))),
      onWithdraw: () => _withGroup((g) => unawaited(withdrawRequestFlow(page, g))),
      onAccept: () => _withGroup((g) => unawaited(joinGroupFlow(page, g, accept: true))),
      onIgnore: () => _withGroup((g) => unawaited(ignoreInvitationFlow(page, g))),
      onInvite: () => _withGroup((g) => unawaited(_after(() => nav.openInvite(page, g)))),
      onShare: () => _withGroup((g) => unawaited(showGroupShareSheet(page, g))),
      onManage: () => unawaited(_after(() => nav.openManage(page, _slug))),
      onMore: () => _withGroup((g) => unawaited(_after(() => showGroupMoreSheet(page, g)))),
      onRequests: () => unawaited(_after(() => nav.openPeople(page, _slug, list: GroupPeopleList.requests))),
      onPending: () => unawaited(_after(() => nav.openPendingPosts(page, _slug))),
    );
  }

  // --- a deleted group (§2.13) ----------------------------------------------------------------------------------------

  /// The reader deleted the group (in Manage): once this page is on top it closes, back to the Groups page or a page of
  /// the group under it, else the Groups page opens in its place.
  void _closeIfDeleted(GroupView view) {
    if (!view.deleted || _deletedAtOpen || _closing) return;
    if (!(ModalRoute.of(context)?.isCurrent ?? true)) return;
    _closing = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final below = sitePlacesBelow(context);
      final next = below.isEmpty ? null : Uri.tryParse(below.first)?.path;
      if (next != null && (next == '/groups' || next == '/groups/$_slug' || next.startsWith('/groups/$_slug/'))) {
        Navigator.of(context).pop();
      } else {
        unawaited(context.read<GroupsNav>().openGroups(context, replace: true));
      }
    });
  }

  /// "See all groups" on the not-found page (§2.2.8): back to the Groups page when it lies right under this one (the
  /// reader opened the group from its lists, which have dropped it by now), else the Groups page in this one's place
  /// (a link, a notice), so the reader never finds two Groups pages.
  void _seeAllGroups(GroupsNav nav) {
    final below = sitePlacesBelow(context);
    final next = below.isEmpty ? null : Uri.tryParse(below.first)?.path;
    if (next == '/groups') {
      Navigator.of(context).pop();
    } else {
      unawaited(nav.openGroups(context, replace: true));
    }
  }

  // --- drawing --------------------------------------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final groups = context.watch<GroupsController>();
    final view = groups.viewOf(_slug);
    final group = view.group;
    _closeIfDeleted(view);
    if (group != null && !identical(group, _fanned)) {
      _fanned = group;
      WidgetsBinding.instance.addPostFrameCallback((_) => _fanOut(group));
    }
    if (group?.viewer.status == null) WidgetsBinding.instance.addPostFrameCallback((_) => _measureButtons());
    final gesture = MediaQuery.paddingOf(context).bottom;
    final viewer = group?.viewer;
    final footer = _guestFooter && group != null && viewer?.status == null;
    final compose = viewer?.canPost ?? false;
    final search = group == null
        ? null
        : (group.viewer.canReadPosts ? GroupPageWords.searchPostsIn(group.name) : group.name);

    return GroupPageActions(
      compose: _compose,
      child: Builder(
        builder: (page) => Scaffold(
          key: const ValueKey('group-page'),
          backgroundColor: view.notFound ? LiLook.white : LiLook.groupGap,
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              LiToolbar(
                groupPlacement: true,
                middle: view.notFound
                    ? null
                    : _SearchLookAlike(
                        words: search,
                        onTap: group != null && group.viewer.canReadPosts
                            ? () => unawaited(context.read<GroupsNav>().openSearch(context, group))
                            : null,
                      ),
              ),
              Expanded(
                child: MediaQuery.removePadding(
                  context: context,
                  removeTop: true,
                  child: Stack(
                    children: [
                      Positioned.fill(child: LiToolbarShadow.over(_body(view, gesture, page))),
                      if (footer)
                        Positioned(
                          left: 0,
                          right: 0,
                          bottom: gesture,
                          child: _GuestFooter(group: group, onJoin: () => unawaited(joinGroupFlow(context, group))),
                        ),
                      if (compose)
                        Positioned(
                          right: LiLook.groupFabRight,
                          bottom: gesture + LiLook.groupFabRight,
                          child: _ComposeButton(shown: _composeShown, onTap: () => unawaited(_compose())),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _body(GroupView view, double gesture, BuildContext page) {
    final nav = context.read<GroupsNav>();
    if (view.notFound) {
      return ColoredBox(
        key: const ValueKey('group-not-found'),
        color: LiLook.white,
        child: LiEmptyState(
          art: GroupArtKind.posts,
          title: GroupPageWords.notFoundTitle,
          body: GroupPageWords.notFoundBody,
          action: LiGroupPill(
            key: const ValueKey('group-not-found-all'),
            label: GroupPageWords.seeAllGroups,
            look: LiPillLook.primary,
            onTap: () => _seeAllGroups(nav),
          ),
        ),
      );
    }
    final shown = view.shown;
    final group = view.group;
    final failed = view.error != null && !view.loading;
    if (shown == null) {
      if (failed) return _Failed(text: view.error!, onRetry: () => unawaited(_groups.loadGroup(_slug)));
      return const Center(child: LiSpinner(key: ValueKey('group-loading')));
    }
    final top = GroupTopCard(
      key: _topKey,
      shown: shown,
      group: group,
      faces: _groups.facesOf(_slug),
      invitation: _groups.invitationFor(_slug),
      busy: _groups.busy(_slug),
      actions: _actionsFor(shown, page),
      buttonsKey: _buttonsKey,
    );
    final footerRoom = group != null && group.viewer.status == null ? LiLook.groupGuestBar : 0.0;
    final slivers = <Widget>[
      SliverToBoxAdapter(child: top),
      if (group == null)
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(top: 48),
            child: failed
                ? _Failed(text: view.error!, onRetry: () => unawaited(_groups.loadGroup(_slug)))
                : const Center(child: LiSpinner(key: ValueKey('group-loading'))),
          ),
        )
      else ...[
        for (final section in _sections(group))
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.only(top: LiLook.groupSectionGap),
              child: section,
            ),
          ),
        if (group.viewer.canReadPosts) ...[
          const SliverToBoxAdapter(child: SizedBox(height: LiLook.groupSectionGap)),
          SliverPersistentHeader(
            pinned: true,
            delegate: _PillsHeader(sort: _feed?.sort ?? GroupFeedSort.all, onSort: _setSort),
          ),
          ..._posts(group),
        ],
      ],
      SliverToBoxAdapter(child: SizedBox(height: gesture + footerRoom)),
    ];
    Widget scroll = NotificationListener<UserScrollNotification>(
      onNotification: _onUserScroll,
      child: RefreshIndicator(
        color: LiLook.blue,
        onRefresh: _refresh,
        child: CustomScrollView(
          key: const ValueKey('group-feed-scroll'),
          controller: _scroll,
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: slivers,
        ),
      ),
    );
    if (group != null) {
      final viewer = group.viewer;
      final feed = _feed;
      final posts = feed?.posts ?? const <FeedPost>[];
      final offer = viewer.canManage && posts.isNotEmpty && feed?.pinned == null ? posts.first.id : null;
      scroll = GroupCardContext(
        groupId: group.id,
        slug: _slug,
        member: viewer.status == GroupStanding.active,
        manager: viewer.canManage,
        privateGroup: group.isPrivate,
        isAdminAuthor: _isAdminAuthor,
        offerPinPostId: offer,
        pinning: _pinning,
        onPin: _pin,
        onReported: _reported,
        child: scroll,
      );
    }
    return scroll;
  }

  void _setSort(GroupFeedSort sort) => unawaited(_feed?.setSort(sort));

  /// The sections under the top card, in the order of §2.2.4.
  List<Widget> _sections(GroupDetail group) {
    final viewer = group.viewer;
    final nav = context.read<GroupsNav>();
    final out = <Widget>[];
    final tips = viewer.canManage ? _tipsOf(group) : const <GroupSetupTip>[];
    if (tips.isNotEmpty) {
      out.add(
        GroupSetupSection(
          tips: tips,
          onAction: _onTip,
          onDismiss: (tip) => unawaited(_groups.dismissTip(_slug, tip.id)),
        ),
      );
    }
    final member = viewer.status == GroupStanding.active;
    final welcome = member && !viewer.canManage ? _groups.welcomeOf(_slug) : null;
    if (welcome != null) {
      out.add(
        GroupWelcomeSection(
          group: group,
          welcome: welcome,
          onView: () => unawaited(nav.openWelcome(context, group, welcome)),
          onClose: () => unawaited(_groups.dismissTip(_slug, GroupsController.welcomeTip)),
        ),
      );
    }
    final about = GroupAboutCard(group: group, onShowAll: () => unawaited(nav.openAbout(context, group)));
    if (viewer.canReadPosts) {
      if (!member) out.add(about);
      return out;
    }
    final glance = _groups.glanceOf(_slug);
    if (glance != null && glance.newMembers >= 1) out.add(GroupActivityCard(glance: glance));
    out.add(about);
    if (group.connections.count >= 1) {
      out.add(
        GroupConnectionsCard(
          connections: group.connections,
          onPerson: (person) => unawaited(context.read<TimelineNav>().openProfile(context, person.id)),
        ),
      );
    }
    if (glance != null && glance.highlights.isNotEmpty) out.add(GroupHighlightsCard(highlights: glance.highlights));
    if (group.admins.isNotEmpty) out.add(GroupAdminsCard(group: group, keyPrefix: 'group'));
    final suggestions = _groups.suggestionsExcept(_slug);
    if (suggestions.isNotEmpty) {
      out.add(
        GroupSuggestionsCard(
          groups: suggestions,
          onOpen: (g) => unawaited(nav.openGroup(context, g.slug, seed: g)),
        ),
      );
    }
    return out;
  }

  /// The posts (§2.2.5): a spinner while the first page comes, the API's sentence when it failed, the empty block, or
  /// the cards 7.6 dp apart with a spinner row while the next page comes.
  List<Widget> _posts(GroupDetail group) {
    final feed = _feed;
    final posts = feed?.posts ?? const <FeedPost>[];
    if (posts.isEmpty) {
      final Widget block;
      if (feed != null && feed.error != null && !feed.loading) {
        block = Padding(
          padding: const EdgeInsets.only(top: 48),
          child: _Failed(
            key: const ValueKey('group-feed-error'),
            retryKey: const ValueKey('group-feed-retry'),
            text: feed.error!,
            onRetry: () => unawaited(feed.refresh()),
          ),
        );
      } else if (feed == null || !feed.loadedOnce || feed.loading) {
        block = const Padding(
          padding: EdgeInsets.only(top: 48),
          child: Center(child: LiSpinner()),
        );
      } else {
        block = _EmptyFeed(canPost: group.viewer.canPost);
      }
      return [SliverToBoxAdapter(child: block)];
    }
    return [
      SliverList.builder(
        key: const ValueKey('group-feed'),
        itemCount: posts.length,
        itemBuilder: (context, i) => Padding(
          padding: EdgeInsets.only(top: i == 0 ? 0 : LiLook.groupPostGap),
          child: LiPostCard(key: ValueKey(posts[i].id), post: posts[i], look: PostCardLook.group),
        ),
      ),
      if (feed != null && feed.loadingMore)
        const SliverToBoxAdapter(
          child: SizedBox(
            key: ValueKey('group-feed-more'),
            height: 48,
            child: Center(child: LiSpinner()),
          ),
        ),
    ];
  }
}

/// The toolbar's search look-alike (LI-OUT §4.1): the magnifier (19.8 dp of #666666 ink) at x 76.2, the dark words
/// 16/400 #191919 at x 101 on a 53.7 dp baseline, one line cut with "…", and a 1 dp #666666 line from x 72 to 8 dp short
/// of the right edge; one tap target opening the group's search. While the reader may not read the posts the words are
/// the group's name and it is inert; while the page is read it holds no words.
class _SearchLookAlike extends StatelessWidget {
  const _SearchLookAlike({required this.words, required this.onTap});

  final String? words;
  final VoidCallback? onTap;

  /// The bar starts 24 dp down the screen and the middle 56 dp in (after the back button).
  static const _x = LiLook.groupToolbar;
  static const _y = LiLook.statusBar;
  static const _right = 411.43 - 403.4;

  @override
  Widget build(BuildContext context) {
    final text = words;
    return Stack(
      children: [
        const Positioned(
          left: 76.2 - _x,
          top: 35.4 - _y,
          width: 24,
          height: 24,
          child: OverflowBox(
            maxWidth: LiLook.groupSearchGlyph,
            maxHeight: LiLook.groupSearchGlyph,
            child: LiIcon(LiGlyph.search, size: LiLook.groupSearchGlyph, color: LiLook.secondary),
          ),
        ),
        if (text != null)
          Positioned(
            left: 101.0 - _x,
            right: _right,
            top: 0,
            child: Baseline(
              baseline: 53.7 - _y,
              baselineType: TextBaseline.alphabetic,
              child: Text(text, style: LiType.groupField, maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
          ),
        const Positioned(
          left: 72 - _x,
          right: _right,
          top: 67.4 - _y,
          height: LiLook.hairline,
          child: ColoredBox(color: LiLook.secondary),
        ),
        Positioned(
          left: 72 - _x,
          right: _right,
          top: 35.4 - _y,
          height: 33.1,
          child: Semantics(
            container: true,
            button: onTap != null,
            label: text,
            onTap: onTap,
            excludeSemantics: true,
            child: GestureDetector(
              key: const ValueKey('group-search-field'),
              behavior: HitTestBehavior.opaque,
              onTap: onTap,
            ),
          ),
        ),
      ],
    );
  }
}

/// All and Recommended (LI-OUT §4.4): two pills in a 48 dp white row, the chosen one filled #01754F, and a 1 dp line
/// under them; pinned under the toolbar once the page reaches it.
class _PillsHeader extends SliverPersistentHeaderDelegate {
  _PillsHeader({required this.sort, required this.onSort});

  final GroupFeedSort sort;
  final ValueChanged<GroupFeedSort> onSort;

  @override
  double get minExtent => LiLook.groupPillsRow + LiLook.hairline;

  @override
  double get maxExtent => minExtent;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) => ColoredBox(
    key: const ValueKey('group-pills'),
    color: LiLook.white,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: LiLook.groupPillsRow,
          child: Row(
            children: [
              const SizedBox(width: LiLook.groupSide),
              LiGroupPill(
                key: const ValueKey('group-sort:all'),
                label: GroupPageWords.all,
                look: sort == GroupFeedSort.all ? LiPillLook.choiceOn : LiPillLook.choice,
                semanticLabel: GroupPageWords.viewAll,
                onTap: () => onSort(GroupFeedSort.all),
              ),
              const SizedBox(width: 8),
              LiGroupPill(
                key: const ValueKey('group-sort:recommended'),
                label: GroupPageWords.recommended,
                look: sort == GroupFeedSort.recommended ? LiPillLook.choiceOn : LiPillLook.choice,
                semanticLabel: GroupPageWords.viewRecommended,
                onTap: () => onSort(GroupFeedSort.recommended),
              ),
            ],
          ),
        ),
        const LiDivider(),
      ],
    ),
  );

  @override
  bool shouldRebuild(_PillsHeader old) => old.sort != sort || old.onSort != onSort;
}

/// A group with no posts (§2.2.5): a white block, the posts picture, "No posts to show" and who may change that.
class _EmptyFeed extends StatelessWidget {
  const _EmptyFeed({required this.canPost});

  final bool canPost;

  @override
  Widget build(BuildContext context) => ColoredBox(
    key: const ValueKey('group-feed-empty'),
    color: LiLook.white,
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 32, horizontal: LiLook.groupSide),
      child: Column(
        children: [
          const GroupIllustration(GroupArtKind.posts),
          const SizedBox(height: 16),
          Text(GroupPageWords.noPosts, style: LiType.emptyTitle, textAlign: TextAlign.center),
          const SizedBox(height: 8),
          Text(
            canPost ? GroupPageWords.beFirst : GroupPageWords.nothingYet,
            style: LiType.emptyBody,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    ),
  );
}

/// A read that failed: the API's sentence, 14/400 #666666 centred, and "Try again" under it.
class _Failed extends StatelessWidget {
  const _Failed({
    super.key = const ValueKey('group-error'),
    required this.text,
    required this.onRetry,
    this.retryKey = const ValueKey('group-retry'),
  });

  final String text;
  final VoidCallback onRetry;
  final Key retryKey;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(text, style: LiType.emptyBody, textAlign: TextAlign.center),
          const SizedBox(height: 16),
          LiGroupPill(key: retryKey, label: GroupPageWords.tryAgain, look: LiPillLook.primary, onTap: onRetry),
        ],
      ),
    ),
  );
}

/// The guest footer (LI-OUT §4.6): a white bar 56.4 dp tall over the gesture area with a 1 dp line on top, the logo
/// (32 dp at 12.2, 12.2), "Join group to …" 14/400 #1A1A1A on up to two lines, and the Join pill (88 x 32, a stronger
/// shadow) 12.2 dp from the right; the bar and its pill both join.
class _GuestFooter extends StatelessWidget {
  const _GuestFooter({required this.group, required this.onJoin});

  final GroupDetail group;
  final VoidCallback onJoin;

  static const _firstBaseline = 859.43 - 833.9;
  static const _pillWidth = 88.0;

  @override
  Widget build(BuildContext context) {
    final words = group.isPrivate && !group.viewer.canReadPosts
        ? GroupPageWords.guestPrivate
        : GroupPageWords.guestPublic;
    return Semantics(
      container: true,
      button: true,
      label: GroupPageWords.joinGroup,
      onTap: onJoin,
      child: GestureDetector(
        key: const ValueKey('group-guest-footer'),
        behavior: HitTestBehavior.opaque,
        onTap: onJoin,
        child: SizedBox(
          height: LiLook.groupGuestBar,
          child: ColoredBox(
            color: LiLook.white,
            child: Stack(
              children: [
                const Positioned(left: 0, right: 0, top: 0, child: LiDivider()),
                Positioned(
                  left: LiLook.groupSide,
                  top: LiLook.groupSide,
                  child: ExcludeSemantics(
                    child: GroupLogoArt(logo: group.logo, size: LiLook.groupFace),
                  ),
                ),
                Positioned(
                  left: 52.2,
                  right: LiLook.groupSide + _pillWidth + 8,
                  top: 0,
                  child: ExcludeSemantics(
                    child: Baseline(
                      baseline: _firstBaseline,
                      baselineType: TextBaseline.alphabetic,
                      child: Text(words, style: LiType.guestFooter, maxLines: 2, overflow: TextOverflow.ellipsis),
                    ),
                  ),
                ),
                Positioned(
                  right: LiLook.groupSide,
                  top: LiLook.groupSide - 8,
                  child: LiGroupPill(
                    key: const ValueKey('group-guest-join'),
                    label: GroupPageWords.join,
                    look: LiPillLook.filled,
                    glyph: LiGlyph.plus,
                    width: _pillWidth,
                    strongShadow: true,
                    semanticLabel: GroupPageWords.joinGroup,
                    onTap: onJoin,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The compose button (LI-MEM §2.10): a 56 dp #0A66C2 disc with Material's resting elevation 6, the white pencil
/// (18.3 dp of ink); it shrinks away while the page scrolls down and comes back on any scroll up (decision 71).
class _ComposeButton extends StatelessWidget {
  const _ComposeButton({required this.shown, required this.onTap});

  final bool shown;
  final VoidCallback onTap;

  /// [LiGlyph.edit] at 24 dp inks 18.7 dp; LinkedIn's white pencil inks 18.3.
  static const _glyph = 24 * 18.3 / 18.7;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    ignoring: !shown,
    child: AnimatedScale(
      scale: shown ? 1 : 0,
      duration: const Duration(milliseconds: 150),
      child: Semantics(
        container: true,
        button: true,
        label: GroupPageWords.startPost,
        onTap: onTap,
        excludeSemantics: true,
        child: Material(
          key: const ValueKey('group-fab'),
          color: LiLook.blue,
          shape: const CircleBorder(),
          elevation: 6,
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: const SizedBox.square(
              dimension: LiLook.groupFab,
              child: Center(
                child: LiIcon(LiGlyph.edit, size: _glyph, color: LiLook.white),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
