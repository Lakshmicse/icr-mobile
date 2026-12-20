import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../timeline/look/li_group_art.dart';
import '../../timeline/look/li_group_kit.dart';
import '../../timeline/look/li_icons.dart';
import '../../timeline/look/li_look.dart';
import '../data/group_models.dart';
import '../groups_controller.dart';
import '../groups_nav.dart';
import '../groups_scope.dart';
import 'analytics_screen.dart';
import 'manage_kit.dart';
import 'pending_posts_screen.dart';

/// Manage group (GROUPS.md §2.13), then [section]'s page over it (a deep link's or a notification's `?tab=`).
Future<void> openGroupManage(BuildContext context, String slug, {GroupManageSection? section}) =>
    GroupsScope.push<void>(
      context,
      (_) => GroupManageScreen(slug: slug, section: section),
      place: '/groups/$slug/manage',
    );

/// The website's sentence for a join setting, under Manage's "Automatic member approval" (WEB §16.5).
String joinApprovalLine(GroupJoinApproval approval) => switch (approval) {
  GroupJoinApproval.anyone => 'People join as soon as they press Join, if they pass the profile limits you set.',
  GroupJoinApproval.criteria =>
    'People who match your industries, job titles or skills join at once. Everyone else asks to join.',
  GroupJoinApproval.admin => 'Select members who can join this group without admin approval.',
};

/// What those who run a group look after (WEB §16), in LinkedIn's look: white cards on #F4F2EE, 8 dp apart, each a
/// header and rows that open a page (Membership: the people lists; Content: pending posts and "Review new posts";
/// Analytics: Growth and Engagement; Settings: Edit group, how members join, the welcome note and, for owners and
/// staff, "Delete this group"). The group is read fresh on every open, and again whenever a page it opened closes.
class GroupManageScreen extends StatefulWidget {
  const GroupManageScreen({super.key, required this.slug, this.section});

  final String slug;

  /// The section to open over Manage once the group is read and the reader may manage it.
  final GroupManageSection? section;

  @override
  State<GroupManageScreen> createState() => _GroupManageScreenState();
}

class _GroupManageScreenState extends State<GroupManageScreen> with ClosesWhenGroupDeleted {
  bool _sectionOpened = false;
  bool _deleting = false;

  @override
  String get groupSlug => widget.slug;

  String get _slug => widget.slug;

  @override
  void initState() {
    super.initState();
    final groups = context.read<GroupsController>();
    // A page already read (the group page under this one) is drawn while the fresh read comes. The read starts once
    // this page is built: the controller tells its listeners at once, and the tree is still being built now.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(groups.loadGroup(_slug, quietly: groups.viewOf(_slug).group != null));
    });
  }

  /// Opens a page over Manage; once it closes, the group is read again (its counts).
  Future<void> _open(Future<Object?> Function() opener) async {
    await opener();
    if (!mounted) return;
    final groups = context.read<GroupsController>();
    if (!groups.viewOf(_slug).deleted) unawaited(groups.loadGroup(_slug, quietly: true));
  }

  void _people(GroupPeopleList list) =>
      unawaited(_open(() => context.read<GroupsNav>().openPeople(context, _slug, list: list)));

  void _analytics({required bool growth}) => unawaited(_open(() => openGroupAnalytics(context, _slug, growth: growth)));

  void _openSection(GroupManageSection section) {
    final nav = context.read<GroupsNav>();
    switch (section) {
      case GroupManageSection.members:
        _people(GroupPeopleList.members);
      case GroupManageSection.admins:
        _people(GroupPeopleList.admins);
      case GroupManageSection.requests:
        _people(GroupPeopleList.requests);
      case GroupManageSection.invited:
        _people(GroupPeopleList.invited);
      case GroupManageSection.blocked:
        _people(GroupPeopleList.blocked);
      case GroupManageSection.pending:
        unawaited(_open(() => nav.openPendingPosts(context, _slug)));
      case GroupManageSection.analytics:
        _analytics(growth: true);
      case GroupManageSection.engagement:
        _analytics(growth: false);
    }
  }

  /// "Delete this group": the dialog and the delete Edit group's foot runs too. Deleted, the group's view is marked
  /// so, and every page of it (this one too) closes back to the Groups page.
  Future<void> _delete(GroupDetail group) async {
    if (_deleting) return;
    await deleteGroupFlow(
      context,
      group,
      busy: (on) {
        if (mounted) setState(() => _deleting = on);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    closeIfDeleted(context);
    final view = context.watch<GroupsController>().viewOf(_slug);
    final group = view.group;
    final section = widget.section;
    if (!_sectionOpened && section != null && group != null && group.viewer.canManage && !view.deleted) {
      _sectionOpened = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _openSection(section);
      });
    }
    return ManagePageFrame(key: const ValueKey('manage-page'), title: 'Manage group', body: _body(view));
  }

  Widget _body(GroupView view) {
    final group = view.group;
    if (view.notFound) {
      return ManageCentred(
        child: KeyedSubtree(
          key: const ValueKey('manage-not-found'),
          child: LiEmptyState(
            art: GroupArtKind.posts,
            title: 'This group is not available',
            body: 'It may have been removed, or the link may be wrong.',
            action: LiGroupPill(
              label: 'See all groups',
              look: LiPillLook.primary,
              onTap: () => unawaited(context.read<GroupsNav>().openGroups(context, replace: true)),
            ),
          ),
        ),
      );
    }
    if (group == null) {
      final error = view.error;
      return ManageCentred(
        child: error == null
            ? const LiSpinner()
            : ManageFailure(
                message: error,
                onRetry: () => unawaited(context.read<GroupsController>().loadGroup(_slug)),
              ),
      );
    }
    if (!group.viewer.canManage) {
      return ManageCentred(
        child: KeyedSubtree(
          key: const ValueKey('manage-not-allowed'),
          child: LiEmptyState(
            art: GroupArtKind.admins,
            title: 'Only the people who run this group can manage it',
            body: 'Its owners and managers look after its members, posts and settings.',
            action: LiGroupPill(
              label: 'Go to the group',
              look: LiPillLook.primary,
              onTap: () => unawaited(returnToGroupPage(context, _slug)),
            ),
          ),
        ),
      );
    }
    return _ManageCards(
      group: group,
      onPeople: _people,
      onPending: () => unawaited(_open(() => context.read<GroupsNav>().openPendingPosts(context, _slug))),
      onReview: () => unawaited(showReviewPostsSheet(context, group)),
      onAnalytics: _analytics,
      onEdit: () => unawaited(_open(() => context.read<GroupsNav>().openEdit(context, group))),
      onJoinRules: () => unawaited(_open(() => context.read<GroupsNav>().openJoinRules(context, group))),
      onWelcomeNote: () => unawaited(_open(() => context.read<GroupsNav>().openWelcomeEditor(context, group))),
      onDelete: _deleting ? null : () => unawaited(_delete(group)),
    );
  }
}

/// Manage's four cards (GROUPS.md §2.13): each a 20/700 header and rows of 48 dp (54.1 with a sub-line), the 24 dp
/// glyph at x 24, the words 16/500 #404040 at x 64, a count 14/500 #0A66C2 before the chevron; 8 dp under the last
/// row; 8 dp of #F4F2EE between the cards.
class _ManageCards extends StatelessWidget {
  const _ManageCards({
    required this.group,
    required this.onPeople,
    required this.onPending,
    required this.onReview,
    required this.onAnalytics,
    required this.onEdit,
    required this.onJoinRules,
    required this.onWelcomeNote,
    required this.onDelete,
  });

  final GroupDetail group;
  final ValueChanged<GroupPeopleList> onPeople;
  final VoidCallback onPending;
  final VoidCallback onReview;
  final void Function({required bool growth}) onAnalytics;
  final VoidCallback onEdit;
  final VoidCallback onJoinRules;
  final VoidCallback onWelcomeNote;

  /// Null while a delete is on its way.
  final VoidCallback? onDelete;

  static Widget _card(String title, List<Widget> rows) => LiCardSection(
    title: title,
    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [...rows, const SizedBox(height: 8)]),
  );

  static Widget _row(
    String id,
    LiGlyph glyph,
    String label, {
    required VoidCallback onTap,
    int? count,
    String? sub,
    int subLines = 1,
  }) => LiChevronRow(
    key: ValueKey('manage-row:$id'),
    glyph: glyph,
    label: label,
    count: count,
    sub: sub,
    subLines: subLines,
    onTap: onTap,
  );

  @override
  Widget build(BuildContext context) {
    final waiting = group.waiting;
    final approval = group.joinRules?.approval ?? group.joinApproval;
    final hasNote = (group.welcomeNote ?? '').trim().isNotEmpty;
    final delete = onDelete;
    const gap = SizedBox(height: LiLook.groupSectionGap);
    return ListView(
      padding: EdgeInsets.only(bottom: ManagePageFrame.bottomInset(context)),
      children: [
        _card('Membership', [
          _row(
            'members',
            LiGlyph.groupPeople,
            'Members',
            count: group.memberCount,
            onTap: () => onPeople(GroupPeopleList.members),
          ),
          _row('admins', LiGlyph.starFilled, 'Admins', onTap: () => onPeople(GroupPeopleList.admins)),
          _row(
            'requests',
            LiGlyph.personPlus,
            'Requests',
            count: waiting?.requests,
            onTap: () => onPeople(GroupPeopleList.requests),
          ),
          _row('invited', LiGlyph.send, 'Invited', onTap: () => onPeople(GroupPeopleList.invited)),
          _row('blocked', LiGlyph.block, 'Blocked', onTap: () => onPeople(GroupPeopleList.blocked)),
        ]),
        gap,
        _card('Content', [
          _row('pending', LiGlyph.clock, 'Pending posts', count: waiting?.heldPosts, onTap: onPending),
          _row('review', LiGlyph.check, 'Review new posts', sub: group.postApproval ? 'On' : 'Off', onTap: onReview),
        ]),
        gap,
        _card('Analytics', [
          _row('growth', LiGlyph.trending, 'Growth', onTap: () => onAnalytics(growth: true)),
          _row('engagement', LiGlyph.poll, 'Engagement', onTap: () => onAnalytics(growth: false)),
        ]),
        gap,
        _card('Settings', [
          _row('edit', LiGlyph.edit, 'Edit group', onTap: onEdit),
          _row(
            'join-rules',
            LiGlyph.settings,
            'Automatic member approval',
            sub: joinApprovalLine(approval),
            subLines: 4,
            onTap: onJoinRules,
          ),
          _row(
            'welcome-note',
            LiGlyph.messaging,
            'Automatic welcome note',
            sub: hasNote ? 'On' : 'Off',
            onTap: onWelcomeNote,
          ),
          if (group.viewer.canAdminister) _row('delete', LiGlyph.trash, 'Delete this group', onTap: delete ?? () {}),
        ]),
      ],
    );
  }
}
