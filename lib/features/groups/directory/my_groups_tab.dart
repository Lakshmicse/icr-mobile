import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../timeline/look/li_group_art.dart';
import '../../timeline/look/li_group_kit.dart';
import '../../timeline/look/li_look.dart';
import '../data/group_models.dart';
import '../groups_controller.dart';
import '../groups_nav.dart';
import '../join/join_flows.dart';
import 'directory_kit.dart';
import 'directory_words.dart';
import 'group_rows.dart';

/// The Groups page's My groups tab (GROUPS.md §2.1.1): the invitations received (while there is one), the groups the
/// reader is an ACTIVE member of in the API's order, and the footer under them on the window's #F4F2EE; LinkedIn's
/// "Discover groups" empty state when they are in none. One read of `GET /groups/mine` (every page) and one of
/// `GET /groups/invitations` per page open, which the page starts; the controller reads both again quietly after any
/// membership change.
class MyGroupsTab extends StatelessWidget {
  const MyGroupsTab({
    super.key,
    required this.now,
    required this.onDiscover,
    required this.onSearchOthers,
    required this.onRetry,
  });

  /// The clock an invitation's age is read on.
  final DateTime Function() now;

  /// "Discover" under the empty state: the Discover tab.
  final VoidCallback onDiscover;

  /// The footer: the Discover tab with its field focused.
  final VoidCallback onSearchOthers;

  /// "Try again" after a failed first read.
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final groups = context.watch<GroupsController>();
    if (!groups.mineLoaded) return _firstRead(groups.mineError, onRetry);
    final invitations = groups.invitations;
    final mine = groups.mine;
    return CustomScrollView(
      key: const ValueKey('groups-mine-list'),
      slivers: [
        if (invitations.isNotEmpty)
          SliverToBoxAdapter(
            child: InvitationsSection(
              invitations: invitations,
              now: now(),
              busy: groups.busy,
              onOpen: (group) => openGroupFrom(context, group),
              onIgnore: (group) => unawaited(ignoreInvitationFlow(context, group)),
              onAccept: (group) => unawaited(joinGroupFlow(context, group, accept: true, fromList: true)),
            ),
          ),
        if (mine.isEmpty)
          DirectoryFill(
            child: _Empty(title: GroupsPageWords.emptyTitle, body: GroupsPageWords.emptyBody, onDiscover: onDiscover),
          )
        else ...[
          SliverList.builder(
            itemCount: mine.length,
            itemBuilder: (context, i) {
              final group = mine[i];
              return MyGroupRow(
                key: ValueKey('groups-row:${group.slug}'),
                group: group,
                divider: i < mine.length - 1,
                onOpen: () => openGroupFrom(context, group),
                onMore: () => unawaited(showGroupRowSheet(context, group)),
              );
            },
          ),
          SliverToBoxAdapter(child: SearchOthersFooter(onTap: onSearchOthers)),
          SliverToBoxAdapter(child: SizedBox(height: MediaQuery.paddingOf(context).bottom)),
        ],
      ],
    );
  }
}

/// The Groups page's Requested tab (GROUPS.md §2.1.2): the groups the reader asked to join (the same read as My
/// groups), each with "Withdraw"; with none, LinkedIn's empty state in the website's words.
class RequestedTab extends StatelessWidget {
  const RequestedTab({super.key, required this.onDiscover, required this.onRetry});

  final VoidCallback onDiscover;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final groups = context.watch<GroupsController>();
    if (!groups.mineLoaded) return _firstRead(groups.mineError, onRetry);
    final requested = groups.requested;
    return CustomScrollView(
      key: const ValueKey('groups-requested-list'),
      slivers: [
        if (requested.isEmpty)
          DirectoryFill(
            child: _Empty(
              title: GroupsPageWords.noRequestsTitle,
              body: GroupsPageWords.noRequestsBody,
              onDiscover: onDiscover,
            ),
          )
        else ...[
          SliverList.builder(
            itemCount: requested.length,
            itemBuilder: (context, i) {
              final group = requested[i];
              return RequestedGroupRow(
                key: ValueKey('groups-requested-row:${group.slug}'),
                group: group,
                busy: groups.busy(group.slug),
                divider: i < requested.length - 1,
                onOpen: () => openGroupFrom(context, group),
                onWithdraw: () => unawaited(withdrawRequestFlow(context, group)),
              );
            },
          ),
          SliverToBoxAdapter(child: SizedBox(height: MediaQuery.paddingOf(context).bottom)),
        ],
      ],
    );
  }
}

/// Opens [group]'s page from a list, drawn from the list's card until its own read comes (GROUPS.md §2.1).
void openGroupFrom(BuildContext context, GroupSummary group) =>
    unawaited(context.read<GroupsNav>().openGroup(context, group.slug, seed: group));

/// My groups and Requested before their first read has answered: the spinner, or why it failed and "Try again".
Widget _firstRead(String? error, VoidCallback onRetry) => DirectoryBlank(
  child: Center(
    child: error == null ? const DirectoryLoading() : DirectoryFailure(message: error, onRetry: onRetry),
  ),
);

/// LinkedIn's empty state for My groups and Requested (LI-OUT §3.3, decision 44; `groups-empty`): the members art,
/// the title, the words and the "Discover" pill (88 x 32 dp in its 48 dp box, `groups-empty-discover`).
class _Empty extends StatelessWidget {
  const _Empty({required this.title, required this.body, required this.onDiscover});

  final String title;
  final String body;
  final VoidCallback onDiscover;

  @override
  Widget build(BuildContext context) => KeyedSubtree(
    key: const ValueKey('groups-empty'),
    child: LiEmptyState(
      art: GroupArtKind.members,
      title: title,
      body: body,
      action: LiGroupPill(
        key: const ValueKey('groups-empty-discover'),
        label: GroupsPageWords.discover,
        look: LiPillLook.primary,
        width: LiLook.groupEmptyPillWidth,
        onTap: onDiscover,
      ),
    ),
  );
}
