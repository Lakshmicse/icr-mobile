import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/auth/auth_controller.dart';
import '../../feed/session_viewer.dart' show viewerOf;
import '../../timeline/look/li_group_art.dart';
import '../../timeline/look/li_group_kit.dart';
import '../../timeline/look/li_icons.dart';
import '../../timeline/look/li_look.dart';
import '../../timeline/timeline_controller.dart';
import '../../timeline/timeline_nav.dart';
import '../data/group_models.dart';
import '../groups_controller.dart';
import '../groups_nav.dart';
import '../groups_scope.dart';
import '../manage/manage_kit.dart' show ClosesWhenGroupDeleted;
import 'group_people_controller.dart';
import 'people_filters.dart';
import 'person_row.dart';
import 'person_sheet.dart';

/// The people page (GROUPS.md §2.11): one page for the five lists (members, admins, requests, invited, blocked); it
/// reads the group itself.
///
/// Pushed over the page it was opened from inside the groups' scopes, carrying its website path (the members page's
/// `/groups/<slug>/members`, a manager's list `/groups/<slug>/manage?tab=<list>`), so Android's restore reopens it.
Future<void> openGroupPeople(BuildContext context, String slug, {GroupPeopleList list = GroupPeopleList.members}) =>
    GroupsScope.push<void>(
      context,
      (_) => GroupPeopleScreen(slug: slug, list: list),
      place: list == GroupPeopleList.members ? '/groups/$slug/members' : '/groups/$slug/manage?tab=${list.name}',
    );

/// LinkedIn's members page (LI-MEM §6, m07) for any of a group's five lists, with the website's data and actions
/// (WEB §16.2-16.3, §17): the toolbar with the list's title (and "Invite" over the invitations, for someone who may
/// invite), a 1.9 dp strip of the window under its shadow, the search (300 ms after the last key), the filter pills
/// (members and admins), then the rows ([GroupPersonRow]), 20 a page, the next near the end, the reader's own row
/// first on the members list while they are a member.
///
/// Members and admins need `viewer.canSeeMembers`, the other three `viewer.canManage`: anyone else (or a refusal)
/// finds the website's "Only members can see who is in this group"; a group that is gone, the not-found state.
class GroupPeopleScreen extends StatefulWidget {
  const GroupPeopleScreen({super.key, required this.slug, this.list = GroupPeopleList.members});

  final String slug;
  final GroupPeopleList list;

  @override
  State<GroupPeopleScreen> createState() => _GroupPeopleScreenState();
}

class _GroupPeopleScreenState extends State<GroupPeopleScreen> with ClosesWhenGroupDeleted {
  late final GroupsController _groups = context.read<GroupsController>();
  late final GroupPeopleController _people = GroupPeopleController(_groups, widget.slug, widget.list);
  final _search = TextEditingController();
  final _scroll = ScrollController();
  Timer? _typing;

  @override
  String get groupSlug => widget.slug;

  /// How long the search waits after the last key (the website's `useSettled`).
  static const typingPause = Duration(milliseconds: 300);

  /// The next page is asked when the list is this close to its end.
  static const nearEnd = 600.0;

  String get _slug => widget.slug;
  GroupPeopleList get _list => widget.list;

  @override
  void initState() {
    super.initState();
    // Read once the page is in: a read tells the session's controller, which the page and those under it watch.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_open());
    });
  }

  @override
  void dispose() {
    _typing?.cancel();
    _search.dispose();
    _scroll.dispose();
    _people.dispose();
    super.dispose();
  }

  /// The group as held (or read now), then page 1 when the reader may see this list.
  Future<void> _open() async {
    if (_groups.viewOf(_slug).group == null) await _groups.loadGroup(_slug);
    if (!mounted) return;
    final group = _groups.viewOf(_slug).group;
    if (group == null || !_allowed(group)) return;
    await _people.start();
  }

  bool _allowed(GroupDetail group) => _list.managersOnly ? group.viewer.canManage : group.viewer.canSeeMembers;

  // --- the search and the filters ------------------------------------------------------------------------------------

  void _typed(String words) {
    _typing?.cancel();
    _typing = Timer(typingPause, () => unawaited(_people.setSearch(words)));
  }

  void _cleared() {
    _typing?.cancel();
    unawaited(_people.setSearch(''));
  }

  Future<void> _openFilter(GroupPeopleFilter filter) async {
    final picked = await showGroupFilterSheet(
      context,
      filter: filter,
      source: _people,
      chosen: _people.valuesOf(filter),
    );
    if (picked == null || !mounted) return;
    await _people.setFilter(filter, picked);
  }

  bool _nearEnd(ScrollNotification note) {
    if (note.metrics.axis == Axis.vertical && note.metrics.extentAfter < nearEnd) unawaited(_people.loadMore());
    return false;
  }

  // --- ways out ----------------------------------------------------------------------------------------------------

  Future<void> _invite(GroupDetail group) async {
    await context.read<GroupsNav>().openInvite(context, group);
    if (mounted) unawaited(_people.refresh());
  }

  void _profile(String userId) => unawaited(context.read<TimelineNav>().openProfile(context, userId));

  void _message(String userId) => unawaited(context.read<TimelineNav>().openMessages(context, userId: userId));

  void _toast(String text) {
    if (mounted) showGroupToast(context, text);
  }

  // --- the rows' actions (GROUPS.md §2.11's table; decision 49 says which ask first) -------------------------------

  Future<void> _approve(GroupMember m) async {
    if (_people.busy(m.id)) return;
    final error = await _people.approve(m);
    _toast(error ?? '${m.name} is now a member.');
  }

  Future<void> _decline(GroupMember m) async {
    if (_people.busy(m.id)) return;
    final error = await _people.decline(m);
    _toast(error ?? "${m.name}'s request was declined.");
  }

  Future<void> _withdraw(GroupMember m) async {
    if (_people.busy(m.id)) return;
    final error = await _people.withdraw(m);
    _toast(error ?? 'The invitation to ${m.name} was withdrawn.');
  }

  Future<void> _unblock(GroupMember m) async {
    if (_people.busy(m.id)) return;
    final error = await _people.unblock(m);
    _toast(error ?? '${m.name} can join again.');
  }

  Future<void> _more(GroupDetail group, GroupMember m) async {
    if (_people.busy(m.id)) return;
    final timeline = context.read<TimelineController>();
    final action = await showPersonSheet(context, viewer: group.viewer, member: m, timeline: timeline);
    if (action == null || !mounted) return;
    final name = m.name;
    switch (action) {
      case PersonAction.connect:
        final error = await timeline.connect(m.id);
        final connected = timeline.relationOf(m.id)?.isConnected ?? false;
        _toast(error ?? (connected ? 'You and $name are now connected.' : 'Invitation sent to $name.'));
      case PersonAction.withdrawInvitation:
        final sure = await showLiDialog(
          context,
          title: 'Withdraw invitation?',
          message: 'If you withdraw your invitation to $name, you cannot invite them again for 21 days.',
          action: 'Withdraw',
        );
        if (!sure || !mounted) return;
        final error = await timeline.withdraw(m.id);
        _toast(error ?? 'Invitation withdrawn.');
      case PersonAction.makeOwner || PersonAction.makeManager || PersonAction.makeMember:
        final role = action.role!;
        final ask = switch (role) {
          GroupRole.owner => (
            title: 'Make $name an owner?',
            message: "Owners can change anyone's role, remove managers and delete the group.",
          ),
          // Demoting an owner asks first; making anyone else a manager or a member does not.
          _ when m.role == GroupRole.owner => (
            title: 'Remove $name as an owner?',
            message: 'They will no longer be able to change roles or delete the group.',
          ),
          _ => null,
        };
        if (ask != null) {
          final sure = await showLiDialog(context, title: ask.title, message: ask.message, action: action.label);
          if (!sure || !mounted) return;
        }
        final error = await _people.setRole(m, role);
        _toast(error ?? '$name is now ${role.label}.');
      case PersonAction.remove:
        final sure = await showLiDialog(
          context,
          title: 'Remove $name?',
          message: '$name will leave ${group.name}. Their posts stay in the group, and they can join again.',
          action: 'Remove',
        );
        if (!sure || !mounted) return;
        final error = await _people.remove(m);
        _toast(error ?? '$name was removed from the group.');
      case PersonAction.block:
        final sure = await showLiDialog(
          context,
          title: 'Remove and block $name?',
          message:
              '$name will leave ${group.name} and cannot find it, join it or be invited until you lift the block. '
              'Their posts stay in the group.',
          action: 'Remove and block',
        );
        if (!sure || !mounted) return;
        final error = await _people.remove(m, block: true);
        _toast(error ?? '$name was removed and cannot rejoin.');
    }
  }

  // --- drawing -------------------------------------------------------------------------------------------------------

  String? _title(GroupView view) => switch (_list) {
    GroupPeopleList.members => view.shown?.membersLine,
    GroupPeopleList.admins => 'Admins',
    GroupPeopleList.requests => 'Requests',
    GroupPeopleList.invited => 'Invited',
    GroupPeopleList.blocked => 'Blocked',
  };

  String get _hint => switch (_list) {
    GroupPeopleList.members => 'Search members',
    GroupPeopleList.admins => 'Search group admins',
    GroupPeopleList.requests => 'Search requests',
    GroupPeopleList.invited => 'Search invited people',
    GroupPeopleList.blocked => 'Search blocked people',
  };

  @override
  Widget build(BuildContext context) {
    // The group was deleted from Manage: every page of it closes once it is on top (GROUPS.md §2.13).
    closeIfDeleted(context);
    final groups = context.watch<GroupsController>();
    final view = groups.viewOf(_slug);
    final group = view.group;
    return ListenableBuilder(
      listenable: _people,
      builder: (context, _) {
        final notFound = view.notFound || _people.notFound;
        final Widget body;
        if (notFound) {
          body = _Blank(child: _notFound());
        } else if (group == null) {
          body = view.error != null
              ? _Blank(
                  child: _Failure(message: view.error!, onRetry: () => unawaited(_open())),
                )
              : const _Blank(
                  child: Center(child: LiSpinner(key: ValueKey('people-loading'))),
                );
        } else if (!_allowed(group) || _people.refused) {
          body = _Blank(child: _notAllowed());
        } else {
          body = _listFrame(group);
        }
        final invites = _list == GroupPeopleList.invited && (group?.viewer.canInvite ?? false) && !notFound;
        return Scaffold(
          key: ValueKey('people-page:${_list.name}'),
          backgroundColor: LiLook.window,
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              LiToolbar(
                title: notFound ? null : _title(view),
                actions: [
                  if (invites)
                    LiToolbarAction(
                      key: const ValueKey('people-invite'),
                      label: 'Invite',
                      semanticLabel: 'Invite people',
                      onTap: () => unawaited(_invite(group!)),
                    ),
                ],
              ),
              Expanded(child: LiToolbarShadow.over(body)),
            ],
          ),
        );
      },
    );
  }

  Widget _notFound() => KeyedSubtree(
    key: const ValueKey('people-not-found'),
    child: LiEmptyState(
      art: GroupArtKind.posts,
      title: 'This group is not available',
      body: 'It may have been removed, or the link may be wrong.',
      action: LiGroupPill(
        key: const ValueKey('people-not-found-all'),
        label: 'See all groups',
        look: LiPillLook.primary,
        onTap: () => unawaited(context.read<GroupsNav>().openGroups(context, replace: true)),
      ),
    ),
  );

  Widget _notAllowed() => KeyedSubtree(
    key: const ValueKey('people-not-allowed'),
    child: LiEmptyState(
      art: GroupArtKind.members,
      title: 'Only members can see who is in this group',
      body: 'Join the group to see its members.',
      action: LiGroupPill(
        key: const ValueKey('people-go-to-group'),
        label: 'Go to the group',
        look: LiPillLook.primary,
        onTap: () => unawaited(
          context.read<GroupsNav>().openGroup(context, _slug, seed: _groups.viewOf(_slug).shown, replace: true),
        ),
      ),
    ),
  );

  /// The strip, the search, the pills and the list.
  Widget _listFrame(GroupDetail group) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const SizedBox(
        height: LiLook.groupSearchStrip,
        child: ColoredBox(color: LiLook.window),
      ),
      LiListSearchRow(
        hint: _hint,
        controller: _search,
        onChanged: _typed,
        onClear: _cleared,
        fieldKey: const ValueKey('people-search'),
        clearKey: const ValueKey('people-search-clear'),
      ),
      if (_people.filterable)
        GroupFilterPills(
          valuesOf: _people.valuesOf,
          onOpen: (filter) => unawaited(_openFilter(filter)),
          onReset: () => unawaited(_people.resetFilters()),
        ),
      Expanded(child: _listArea(group)),
    ],
  );

  Widget _listArea(GroupDetail group) {
    if (!_people.loadedOnce) {
      final error = _people.error;
      if (error != null && !_people.loading) {
        return _Blank(
          child: _Failure(message: error, onRetry: () => unawaited(_people.refresh())),
        );
      }
      return const _Blank(
        child: Center(child: LiSpinner(key: ValueKey('people-loading'))),
      );
    }
    final viewerId = _groups.viewerId;
    final ownFirst =
        _list == GroupPeopleList.members && !_people.filtered && group.viewer.status == GroupStanding.active;
    final shown = [
      for (final m in _people.rows)
        if (!(ownFirst && m.id == viewerId)) m,
    ];
    if (shown.isEmpty && !ownFirst) {
      // Every row held left before the next page came, and more wait (GROUPS.md §2.11): the controller reads on, so
      // the list's empty words would be false. So would they be after a read that failed (new words or filters whose
      // page 1 could not be read): the page says why, with "Try again".
      if (_people.drained || _people.moreError != null) return _readingOn();
      if (_people.filtered) {
        return _Blank(
          child: Align(
            alignment: Alignment.topCenter,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 24, 16, 0),
              child: Text(
                'Nobody matches your search and filters.',
                key: const ValueKey('people-none-found'),
                style: LiType.emptyBody,
                textAlign: TextAlign.center,
              ),
            ),
          ),
        );
      }
      return _Blank(
        child: KeyedSubtree(key: const ValueKey('people-empty'), child: _empty(group)),
      );
    }
    if (_people.hasMore) {
      // A short first page cannot be scrolled: ask for the next one as soon as it is drawn.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _scroll.hasClients && _scroll.position.extentAfter < nearEnd) unawaited(_people.loadMore());
      });
    }
    // Only the reader's own row is drawn while more wait (every other row held left, or the page holding the reader's
    // row comes later): a list of one row cannot be scrolled to ask again, so it says what is happening under it, as
    // an emptied list does: the spinner while the next page is due or on its way. And whatever a list holds, a read
    // that failed (a next page, or page 1 for new words or filters) puts the API's sentence and "Try again" under its
    // rows (GROUPS.md §2.11): a list too short to scroll has no other way to ask again. Every read clears the sentence
    // as it starts, so it is never drawn beside a read on its way.
    final ownAlone = ownFirst && shown.isEmpty && _people.hasMore;
    final failed = _people.moreError;
    final rows = <Widget>[
      if (ownFirst) _ownRow(group),
      for (final m in shown) _row(group, m, own: m.id == viewerId),
      if (failed != null)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 24),
          child: _Failure(message: failed, onRetry: () => unawaited(_people.retryMore())),
        )
      else if (_people.loadingMore || ownAlone)
        const SizedBox(height: 48, child: Center(child: LiSpinner())),
    ];
    return NotificationListener<ScrollNotification>(
      onNotification: _nearEnd,
      child: ListView.builder(
        key: const ValueKey('people-list'),
        controller: _scroll,
        padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom),
        itemCount: rows.length,
        itemBuilder: (context, i) => rows[i],
      ),
    );
  }

  /// The list emptied while more wait on the server: the spinner while the next page is due or on its way; the API's
  /// sentence and "Try again" when it could not be read.
  Widget _readingOn() {
    final error = _people.moreError;
    if (error != null) {
      return _Blank(
        child: _Failure(message: error, onRetry: () => unawaited(_people.retryMore())),
      );
    }
    return const _Blank(
      child: Center(child: LiSpinner(key: ValueKey('people-loading'))),
    );
  }

  /// The reader's own row (LI-MEM §6.3: first, with no buttons): their name and photo from the session (as the API
  /// sent them when the session is not in reach), their line as the API sent it, their role's chip.
  Widget _ownRow(GroupDetail group) {
    final auth = context.read<AuthController?>();
    final session = auth == null ? null : viewerOf(auth.user);
    final read = _people.own;
    final name = session?.name ?? read?.name ?? 'You';
    final line = session?.headline ?? read?.line;
    final role = group.viewer.role;
    return GroupPersonRow(
      key: const ValueKey('people-me'),
      name: name,
      photo: session?.photo ?? read?.avatar,
      line: line,
      role: role,
      semanticLabel: _label(name, role, line, null),
      onTap: () {
        final id = _groups.viewerId;
        if (id != null) _profile(id);
      },
    );
  }

  Widget _row(GroupDetail group, GroupMember m, {required bool own}) {
    final busy = _people.busy(m.id);
    final chip = _list == GroupPeopleList.requests || _list == GroupPeopleList.invited ? null : m.role;
    final since = m.since;
    final meta = since == null
        ? null
        : switch (_list) {
            GroupPeopleList.requests => 'Asked on ${groupDay(since)}',
            GroupPeopleList.invited => 'Invited on ${groupDay(since)}',
            GroupPeopleList.blocked => 'Blocked on ${groupDay(since)}',
            _ => null,
          };
    final (end, inset) = switch (_list) {
      _ when own => (null, LiLook.groupSide),
      GroupPeopleList.members || GroupPeopleList.admins => (
        _MemberButtons(
          member: m,
          viewer: group.viewer,
          busy: busy,
          onMore: () => unawaited(_more(group, m)),
          onMessage: () => _message(m.id),
        ),
        LiLook.groupMemberDividerEnd,
      ),
      GroupPeopleList.invited => (
        LiGroupPill(
          key: ValueKey('people-withdraw:${m.id}'),
          label: 'Withdraw',
          look: LiPillLook.secondary,
          semanticLabel: 'Withdraw the invitation to ${m.name}',
          enabled: !busy,
          onTap: () => unawaited(_withdraw(m)),
        ),
        LiLook.groupSide,
      ),
      GroupPeopleList.blocked => (
        LiGroupPill(
          key: ValueKey('people-unblock:${m.id}'),
          label: 'Unblock',
          look: LiPillLook.secondary,
          semanticLabel: 'Unblock ${m.name}',
          enabled: !busy,
          onTap: () => unawaited(_unblock(m)),
        ),
        LiLook.groupSide,
      ),
      GroupPeopleList.requests => (null, LiLook.groupSide),
    };
    return GroupPersonRow(
      key: ValueKey('people-row:${m.id}'),
      name: m.name,
      photo: m.avatar,
      line: m.line,
      role: chip,
      meta: meta,
      note: _list == GroupPeopleList.requests ? m.note : null,
      end: end,
      endInset: inset,
      below: _list == GroupPeopleList.requests
          ? Row(
              children: [
                LiGroupPill(
                  key: ValueKey('people-decline:${m.id}'),
                  label: 'Decline',
                  look: LiPillLook.textGrey,
                  semanticLabel: "Decline ${m.name}'s request",
                  enabled: !busy,
                  onTap: () => unawaited(_decline(m)),
                ),
                const SizedBox(width: 8),
                LiGroupPill(
                  key: ValueKey('people-approve:${m.id}'),
                  label: 'Approve',
                  look: LiPillLook.primary,
                  semanticLabel: "Approve ${m.name}'s request",
                  enabled: !busy,
                  onTap: () => unawaited(_approve(m)),
                ),
              ],
            )
          : null,
      semanticLabel: _label(m.name, chip, m.line, meta),
      onTap: () => _profile(m.id),
    );
  }

  static String _label(String name, GroupRole? role, String? line, String? meta) =>
      [name, if (role == GroupRole.owner || role == GroupRole.manager) role!.label, ?line, ?meta].join(', ');

  Widget _empty(GroupDetail group) => switch (_list) {
    GroupPeopleList.members => const LiEmptyState(
      art: GroupArtKind.members,
      title: 'No members to show',
      body: 'Members of the group appear here.',
    ),
    GroupPeopleList.admins => const LiEmptyState(
      art: GroupArtKind.admins,
      title: 'No admins to show',
      body: "The group's owners and managers appear here.",
    ),
    GroupPeopleList.requests => LiEmptyState(
      art: GroupArtKind.requests,
      title: 'No requests to review',
      body: 'Nice job! Check back later for new requests to join your group.',
      action: LiGroupPill(
        label: 'View group posts',
        look: LiPillLook.primary,
        onTap: () => unawaited(context.read<GroupsNav>().openGroup(context, _slug, seed: group.summary)),
      ),
    ),
    GroupPeopleList.invited when group.viewer.canInvite => LiEmptyState(
      art: GroupArtKind.invited,
      title: 'Build your community',
      body: 'Invite people to join the group',
      action: LiGroupPill(label: 'Invite people', look: LiPillLook.filled, onTap: () => unawaited(_invite(group))),
    ),
    GroupPeopleList.invited => const LiEmptyState(
      art: GroupArtKind.invited,
      title: 'No pending invitations',
      body: 'People invited to the group appear here until they answer.',
    ),
    GroupPeopleList.blocked => const LiEmptyState(
      art: GroupArtKind.blocked,
      title: 'No blocked members',
      body:
          'Once you block a member from a group, they will be removed from the group and will no longer be able to '
          'request to join.',
    ),
  };
}

/// A members or admins row's buttons (LI-MEM §6.3): the ⋮ in a 48 dp box at x 311.2, drawn only when its sheet has a
/// row ([personActions], the network's rows from the reader's relation to the person, asked in a batch), and Message
/// in a 48 dp box at x 359.2. The pair is 96 dp wide, so the text column keeps its 243 dp whether the ⋮ is drawn or
/// not.
class _MemberButtons extends StatelessWidget {
  const _MemberButtons({
    required this.member,
    required this.viewer,
    required this.busy,
    required this.onMore,
    required this.onMessage,
  });

  final GroupMember member;
  final GroupViewer viewer;
  final bool busy;
  final VoidCallback onMore;
  final VoidCallback onMessage;

  @override
  Widget build(BuildContext context) {
    final relation = context.watch<TimelineController>().relationOf(member.id);
    final more = personActions(viewer, member, relation).isNotEmpty;
    return SizedBox(
      width: 2 * 48,
      height: 48,
      child: Row(
        children: [
          if (more)
            PersonMoreButton(key: ValueKey('people-row-more:${member.id}'), onTap: busy ? null : onMore)
          else
            const SizedBox(width: 48),
          LiRoundButton(
            key: ValueKey('people-row-message:${member.id}'),
            glyph: LiGlyph.send,
            semanticLabel: 'Message',
            onTap: onMessage,
          ),
        ],
      ),
    );
  }
}

/// A list's state drawn on white down to the gesture area, where the window shows (LI-OUT §3.3, g02).
class _Blank extends StatelessWidget {
  const _Blank({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom),
    child: ColoredBox(
      color: LiLook.white,
      child: SizedBox.expand(child: child),
    ),
  );
}

/// The API's sentence 14/400 #666666 centred, 16 dp, "Try again".
class _Failure extends StatelessWidget {
  const _Failure({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        key: const ValueKey('people-error'),
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(message, style: LiType.emptyBody, textAlign: TextAlign.center),
          const SizedBox(height: 16),
          LiGroupPill(
            key: const ValueKey('people-retry'),
            label: 'Try again',
            look: LiPillLook.primary,
            onTap: onRetry,
          ),
        ],
      ),
    ),
  );
}
