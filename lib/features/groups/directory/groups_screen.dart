import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../timeline/look/li_group_kit.dart';
import '../../timeline/look/li_look.dart';
import '../data/group_models.dart';
import '../groups_controller.dart';
import '../groups_nav.dart';
import '../groups_scope.dart';
import 'directory_kit.dart';
import 'directory_words.dart';
import 'discover_tab.dart';
import 'my_groups_tab.dart';

/// The Groups page (GROUPS.md §2.1): My groups with the invitations received above it, Requested and Discover, on
/// [tab]; [search] opens Discover with the words searched, [showInvitations] scrolls My groups to the invitations,
/// [replace] puts the page in place of the one on top.
///
/// Pushed bare over the app (no bottom bar, decision 4) inside the groups' scopes, carrying its website path
/// (`/groups`, `?tab=`, `&q=`), so Android's restore reopens it on the same tab.
Future<void> openGroupsScreen(
  BuildContext context, {
  GroupsTab tab = GroupsTab.mine,
  String? search,
  bool showInvitations = false,
  bool replace = false,
}) => GroupsScope.push<void>(
  context,
  (_) => GroupsScreen(tab: tab, search: search, showInvitations: showInvitations),
  place: groupsPagePath(tab: tab, search: search, showInvitations: showInvitations),
  replace: replace,
);

/// The website's address of the Groups page opened on [tab] (`/groups`, `/groups?tab=requested`, …): with words,
/// Discover searching them (`/groups?tab=discover&q=…`); with [showInvitations], `/groups?tab=invitations`.
String groupsPagePath({GroupsTab tab = GroupsTab.mine, String? search, bool showInvitations = false}) {
  final words = search?.trim() ?? '';
  if (words.isNotEmpty) return Uri(path: '/groups', queryParameters: {'tab': 'discover', 'q': words}).toString();
  if (showInvitations) return '/groups?tab=invitations';
  return switch (tab) {
    GroupsTab.mine => '/groups',
    GroupsTab.requested => '/groups?tab=requested',
    GroupsTab.discover => '/groups?tab=discover',
  };
}

/// LinkedIn's Groups page (LI-OUT §3, LI-MEM §11) with the website's lists (WEB §4): the toolbar ("Groups" and
/// "Create"), its shadow over the tabs ("My groups", "Requested", "Discover", the chosen one green with its
/// underline, a #DFDEDA line under them), and the pager under them, which also swipes; the window's #F4F2EE shows
/// under what the lists hold.
///
/// Opening it reads My groups and the invitations (each once per open); Discover reads the directory the first time
/// it shows, then 300 ms after the last key. Words given in [search] open Discover with them typed and searched at
/// once. [clock] is when an invitation's age is counted from (a test's fixed one; the phone's otherwise).
class GroupsScreen extends StatefulWidget {
  const GroupsScreen({super.key, this.tab = GroupsTab.mine, this.search, this.showInvitations = false, this.clock});

  final GroupsTab tab;
  final String? search;
  final bool showInvitations;
  final DateTime Function()? clock;

  @override
  State<GroupsScreen> createState() => _GroupsScreenState();
}

class _GroupsScreenState extends State<GroupsScreen> with SingleTickerProviderStateMixin {
  late final GroupsController _groups = context.read<GroupsController>();
  late final TabController _tabs;
  final _words = TextEditingController();
  final _searchFocus = FocusNode();
  Timer? _typing;

  /// The words Discover last asked the directory for on this page; null until the tab first shows.
  String? _asked;

  /// How long the search waits after the last key (the website's `useSettled`).
  static const typingPause = Duration(milliseconds: 300);

  DateTime _now() => (widget.clock ?? DateTime.now)();

  @override
  void initState() {
    super.initState();
    final words = widget.search?.trim() ?? '';
    final start = words.isNotEmpty
        ? GroupsTab.discover
        : widget.showInvitations
        ? GroupsTab.mine
        : widget.tab;
    _words.text = words;
    _tabs = TabController(length: GroupsTab.values.length, vsync: this, initialIndex: start.index)
      ..addListener(_tabMoved);
    // Read once the page is in: each read tells the session's controller, which this page watches.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _readLists();
      if (_onDiscover) _search(_words.text);
    });
  }

  @override
  void dispose() {
    _typing?.cancel();
    _tabs.removeListener(_tabMoved);
    _tabs.dispose();
    _words.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  bool get _onDiscover => _tabs.index == GroupsTab.discover.index;

  /// My groups, Requested and the invitations: read on every open (and by "Try again").
  void _readLists() {
    unawaited(_groups.loadMine(refresh: true));
    unawaited(_groups.loadInvitations(refresh: true));
  }

  void _tabMoved() {
    if (!mounted) return;
    // Discover reads the directory the first time it shows.
    if (_onDiscover && _asked == null) _search(_words.text);
    setState(() {});
  }

  void _goTo(GroupsTab tab, {bool focusSearch = false}) {
    _tabs.animateTo(tab.index);
    // A field not built yet takes the focus once it is (the pager builds Discover as it slides in).
    if (focusSearch) _searchFocus.requestFocus();
  }

  // --- Discover's search -------------------------------------------------------------------------------------------

  void _typed(String words) {
    _typing?.cancel();
    _typing = Timer(typingPause, () => _search(words));
  }

  void _cleared() {
    _typing?.cancel();
    _search('');
  }

  void _submitted(String words) {
    _typing?.cancel();
    _search(words);
  }

  /// Page 1 for [words] (trimmed), unless those words are what is shown already; [again] reads them all the same.
  void _search(String words, {bool again = false}) {
    if (!mounted) return;
    final trimmed = words.trim();
    if (!again && trimmed == _asked) return;
    setState(() => _asked = trimmed);
    unawaited(_groups.searchDirectory(trimmed));
  }

  Future<void> _create() async {
    // The form opens the new group's page itself (GROUPS.md §2.18); My groups is read again by the controller.
    await context.read<GroupsNav>().openCreate(context);
  }

  @override
  Widget build(BuildContext context) {
    void toDiscover() => _goTo(GroupsTab.discover);
    return Scaffold(
      key: const ValueKey('groups-page'),
      backgroundColor: LiLook.window,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LiToolbar(
            title: GroupsPageWords.title,
            actions: [
              LiToolbarAction(
                key: const ValueKey('groups-create'),
                label: GroupsPageWords.create,
                semanticLabel: GroupsPageWords.createLabel,
                onTap: () => unawaited(_create()),
              ),
            ],
          ),
          Expanded(
            child: LiToolbarShadow.over(
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  LiTabRow(
                    tabs: GroupsPageWords.tabs,
                    index: _tabs.index,
                    onTap: (i) => _tabs.animateTo(i),
                    tabKeys: const [
                      ValueKey('groups-tab:mine'),
                      ValueKey('groups-tab:requested'),
                      ValueKey('groups-tab:discover'),
                    ],
                  ),
                  Expanded(
                    child: TabBarView(
                      controller: _tabs,
                      children: [
                        KeepTabAlive(
                          child: MyGroupsTab(
                            now: _now,
                            onDiscover: toDiscover,
                            onSearchOthers: () => _goTo(GroupsTab.discover, focusSearch: true),
                            onRetry: _readLists,
                          ),
                        ),
                        KeepTabAlive(
                          child: RequestedTab(onDiscover: toDiscover, onRetry: _readLists),
                        ),
                        KeepTabAlive(
                          child: DiscoverTab(
                            words: _words,
                            focusNode: _searchFocus,
                            asked: _asked,
                            onTyped: _typed,
                            onCleared: _cleared,
                            onSubmitted: _submitted,
                            onRetry: () => _search(_asked ?? _words.text, again: true),
                            onShown: () {
                              if (_asked == null) _search(_words.text);
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
