import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../timeline/look/li_group_kit.dart';
import '../../timeline/look/li_icons.dart';
import '../../timeline/look/li_look.dart';
import '../data/group_models.dart';
import '../groups_nav.dart';
import '../join/join_flows.dart';
import '../sheets/group_sheets.dart';
import 'group_page_scope.dart';
import 'page_words.dart';

/// The group page's more sheet (the round "•••", GROUPS.md §2.9.1; LI-OUT §7, LI-MEM §3.2): its rows by the reader's
/// standing, in LinkedIn's groups sheet (`group-sheet-row:<id>`), each acting once the sheet has closed. It answers
/// once the chosen row's page, sheet or flow is done, so the page can read what changed.
///
/// - no standing: "Share this group"; staff who may run it add "Manage group" and "Edit group";
/// - REQUESTED: "Share this group", "Withdraw request"; staff who may run it add "Manage group" and "Edit group";
/// - INVITED: "Share this group"; staff who may run it add "Manage group" and "Edit group";
/// - an ACTIVE member: "Manage group notifications", "Leave this group";
/// - an owner or manager: "Invite people" (when they may invite), "Edit group", "Manage group notifications", "Leave
///   this group".
///
/// Staff keep Manage and Edit whatever their standing, as on the website: the API answers `canManage` for them with a
/// request or an invitation too (decision 46). "Report this group" is never offered: no route reports a group
/// (decision 10).
Future<void> showGroupMoreSheet(BuildContext context, GroupDetail group) async {
  final nav = context.read<GroupsNav>();
  final viewer = group.viewer;
  const share = ('share', LiGlyph.forward, GroupPageWords.shareThisGroup);
  const manage = ('manage', LiGlyph.settings, GroupPageWords.manageGroup);
  const edit = ('edit', LiGlyph.edit, GroupPageWords.editGroup);
  const withdraw = ('withdraw', LiGlyph.leave, GroupPageWords.withdrawRequest);
  const notifications = ('notifications', LiGlyph.bell, GroupPageWords.notifications);
  const leave = ('leave', LiGlyph.leave, GroupPageWords.leaveThisGroup);
  const invite = ('invite', LiGlyph.personPlus, GroupPageWords.invitePeople);
  final rows = switch (viewer.status) {
    GroupStanding.requested => [
      share,
      withdraw,
      if (viewer.canManage) ...[manage, edit],
    ],
    GroupStanding.invited => [
      share,
      if (viewer.canManage) ...[manage, edit],
    ],
    GroupStanding.active when viewer.canManage => [if (viewer.canInvite) invite, edit, notifications, leave],
    GroupStanding.active => [notifications, leave],
    GroupStanding.blocked || null => [
      share,
      if (viewer.canManage) ...[manage, edit],
    ],
  };
  final chosen = await showGroupSheet<String>(
    context,
    builder: (sheet) => Column(
      key: const ValueKey('group-more-sheet'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (id, glyph, label) in rows)
          GroupSheetRow(
            key: ValueKey('group-sheet-row:$id'),
            glyph: glyph,
            label: label,
            onTap: () => Navigator.of(sheet).pop(id),
          ),
      ],
    ),
  );
  if (chosen == null || !context.mounted) return;
  switch (chosen) {
    case 'share':
      await showGroupShareSheet(context, group);
    case 'manage':
      await nav.openManage(context, group.slug);
    case 'edit':
      await nav.openEdit(context, group);
    case 'withdraw':
      await withdrawRequestFlow(context, group);
    case 'invite':
      await nav.openInvite(context, group);
    case 'notifications':
      await showGroupBellSheet(context, group.slug);
    case 'leave':
      await leaveGroupFlow(context, group);
  }
}

/// The Active Group badge's sheet (GROUPS.md §2.9.4, WEB §8.5): "Active Group" once earned, else "Earn an Active Group
/// badge"; what it takes; how far the group is (posts, and people posting or commenting, each "N of M" over an 8 dp
/// bar); and for whoever may post, "Start a post", which closes the sheet and opens the group's post box.
Future<void> showGroupBadgeSheet(BuildContext context, GroupDetail group) async {
  final badge = group.activity ?? const GroupActivityBadge();
  final start = await showGroupSheet<bool>(
    context,
    builder: (sheet) =>
        _BadgeSheet(badge: badge, canPost: group.viewer.canPost, onStart: () => Navigator.of(sheet).pop(true)),
  );
  if (start != true || !context.mounted) return;
  final page = GroupPageActions.maybeOf(context);
  if (page != null) {
    await page.compose();
    return;
  }
  final post = await context.read<GroupsNav>().composeInGroup(context, group);
  if (post == null || !context.mounted) return;
  showGroupToast(context, post.heldForGroup ? GroupPageWords.postedHeld : GroupPageWords.posted);
}

class _BadgeSheet extends StatelessWidget {
  const _BadgeSheet({required this.badge, required this.canPost, required this.onStart});

  final GroupActivityBadge badge;
  final bool canPost;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) => Column(
    key: const ValueKey('group-badge-sheet'),
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      GroupSheetTitle(badge.earned ? GroupPageWords.activeGroup : GroupPageWords.earnBadge),
      const SizedBox(height: 8),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: LiLook.groupSheetGlyphLeft),
        child: Text(GroupPageWords.badgeBody(badge), style: LiType.emptyBody),
      ),
      const SizedBox(height: 16),
      _Progress(
        key: const ValueKey('group-badge-posts'),
        label: GroupPageWords.badgePosts,
        value: badge.posts,
        target: badge.targetPosts,
      ),
      const SizedBox(height: 16),
      _Progress(
        key: const ValueKey('group-badge-people'),
        label: GroupPageWords.badgePeople,
        value: badge.contributors,
        target: badge.targetContributors,
      ),
      if (canPost) ...[
        const SizedBox(height: 8),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: LiLook.groupSheetGlyphLeft),
          child: LayoutBuilder(
            builder: (context, constraints) => LiGroupPill(
              key: const ValueKey('group-badge-start-post'),
              label: GroupPageWords.badgeStartPost,
              look: LiPillLook.filled,
              width: constraints.maxWidth,
              onTap: onStart,
            ),
          ),
        ),
      ],
    ],
  );
}

/// One of the badge's two measures: the label 14/500 #191919, "N of M" 14/400 #666666 at the right, and under them an
/// 8 dp bar (#E8E8E8, filled #01754F as far as the group has come).
class _Progress extends StatelessWidget {
  const _Progress({super.key, required this.label, required this.value, required this.target});

  final String label;
  final int value;
  final int target;

  @override
  Widget build(BuildContext context) {
    final share = target <= 0 ? 1.0 : (value / target).clamp(0.0, 1.0);
    return Semantics(
      container: true,
      label: '$label, ${GroupPageWords.ofTarget(value, target)}',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: LiLook.groupSheetGlyphLeft),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Expanded(child: Text(label, style: LiType.suggestTitle)),
                const SizedBox(width: 8),
                Text(GroupPageWords.ofTarget(value, target), style: LiType.countsText),
              ],
            ),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: const BorderRadius.all(Radius.circular(4)),
              child: SizedBox(
                height: 8,
                child: Stack(
                  children: [
                    const Positioned.fill(child: ColoredBox(color: LiLook.divider)),
                    Positioned.fill(
                      child: FractionallySizedBox(
                        alignment: Alignment.centerLeft,
                        widthFactor: share,
                        child: const ColoredBox(color: LiLook.green),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
