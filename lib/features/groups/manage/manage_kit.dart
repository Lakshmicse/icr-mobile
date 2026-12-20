import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/util/screen_trail.dart' show SitePlace;
import '../../timeline/look/li_group_kit.dart';
import '../../timeline/look/li_look.dart';
import '../data/group_models.dart';
import '../groups_controller.dart';
import '../groups_nav.dart';
import '../groups_scope.dart' show sitePlacesBelow;

/// What Manage's pages share (GROUPS.md §2.13-§2.17): the page frame, deleting a group and how a page of a group the
/// reader deleted closes, the way back to the group's page, and the website's dates and ages.

// --- the frame -----------------------------------------------------------------------------------------------------

/// A page of Manage's: LinkedIn's group toolbar (back at the 52 dp placement, [title], [actions]) over [body] on
/// [ground], the toolbar's shadow drawn over the body's top (GROUPS.md §2.0). The body runs to the screen's foot,
/// under the gesture area: a list pads its own end ([bottomInset]).
class ManagePageFrame extends StatelessWidget {
  const ManagePageFrame({
    super.key,
    required this.title,
    required this.body,
    this.actions = const [],
    this.ground = LiLook.window,
  });

  final String title;
  final Widget body;
  final List<Widget> actions;
  final Color ground;

  /// The gesture area under a page's last row: a list ends this far above the screen's foot.
  static double bottomInset(BuildContext context) => MediaQuery.paddingOf(context).bottom;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: ground,
    body: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LiToolbar(title: title, actions: actions),
        Expanded(child: LiToolbarShadow.over(body)),
      ],
    ),
  );
}

/// A page's centred progress, failure (the API's sentence and "Try again") or empty state, on white above the gesture
/// area, which shows the window's #F4F2EE as under LinkedIn's empty Groups page (`g02`).
class ManageCentred extends StatelessWidget {
  const ManageCentred({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Expanded(
        child: ColoredBox(
          color: LiLook.white,
          child: Center(child: child),
        ),
      ),
      SizedBox(
        height: ManagePageFrame.bottomInset(context),
        child: const ColoredBox(color: LiLook.window),
      ),
    ],
  );
}

/// The API's sentence for a read that failed, 14/400 #666666 centred, and an outlined "Try again" pill under it.
class ManageFailure extends StatelessWidget {
  const ManageFailure({super.key, required this.message, required this.onRetry, this.retryKey});

  final String message;
  final VoidCallback onRetry;
  final Key? retryKey;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 24),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(message, style: LiType.emptyBody, textAlign: TextAlign.center),
        const SizedBox(height: 16),
        LiGroupPill(key: retryKey, label: 'Try again', look: LiPillLook.primary, onTap: onRetry),
      ],
    ),
  );
}

// --- deleting a group, and a deleted group's pages ---------------------------------------------------------------------

/// "Delete this group" (GROUPS.md §2.13), from Manage's row and from the foot of Edit group (§2.18): the dialog
/// naming the group ("Delete Facility Heads Bengaluru?"), then `DELETE /groups/:slug`. Once deleted, the group's view
/// is marked so, and every page of the group closes as it comes on top ([ClosesWhenGroupDeleted]); a refusal is the
/// API's sentence in a toast. [busy] hears true once the reader confirms and false when the API refuses (a deleted
/// group's pages close instead). Answers whether the group was deleted.
Future<bool> deleteGroupFlow(BuildContext context, GroupDetail group, {ValueChanged<bool>? busy}) async {
  final groups = context.read<GroupsController>();
  final sure = await showLiDialog(
    context,
    title: 'Delete ${group.name}?',
    message: 'The group and its posts will no longer be visible to anyone. This cannot be undone here.',
    action: 'Delete',
  );
  if (!sure || !context.mounted) return false;
  busy?.call(true);
  final error = await groups.delete(group);
  if (error == null) return true;
  busy?.call(false);
  if (context.mounted) showGroupToast(context, error);
  return false;
}

/// A page of one group that closes once the reader deletes the group (GROUPS.md §2.13: Manage, the group page and
/// anything over them close back to the Groups page). Each page goes when it is the one on top, so the pages above it
/// go first: the top one closes, the next becomes the top and closes in turn. A page that found its group already
/// deleted when it opened (an old notice) shows what its own read says instead.
mixin ClosesWhenGroupDeleted<T extends StatefulWidget> on State<T> {
  /// The group whose pages close.
  String get groupSlug;

  bool _deletedAtOpen = false;
  bool _closing = false;

  @override
  void initState() {
    super.initState();
    _deletedAtOpen = context.read<GroupsController>().viewOf(groupSlug).deleted;
  }

  /// Called from `build`: watches the group's deleted mark and the route's place on top, and closes the page once both
  /// hold.
  void closeIfDeleted(BuildContext context) {
    final deleted = context.select<GroupsController, bool>((g) => g.viewOf(groupSlug).deleted);
    // Read on every build: the page builds again when it comes back on top (the page above it closed).
    final onTop = ModalRoute.of(context)?.isCurrent ?? true;
    if (!deleted || _deletedAtOpen || _closing || !onTop) return;
    _closing = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) closeDeletedGroupPage(this.context, groupSlug);
    });
  }
}

/// Closes the page [context] is on, a page of the deleted group [slug]: a page of the same group or the Groups page
/// under it takes over (the group's page closes itself in turn); with neither (a page opened from a notice or a link),
/// the Groups page opens in its place (`GroupsNav.openGroups(replace: true)`).
void closeDeletedGroupPage(BuildContext context, String slug) {
  final below = sitePlacesBelow(context);
  final next = below.isEmpty ? null : below.first;
  if (next != null && (isGroupsPagePath(next) || isPageOfGroup(next, slug))) {
    Navigator.of(context).pop();
    return;
  }
  unawaited(context.read<GroupsNav>().openGroups(context, replace: true));
}

/// Back to [slug]'s own page (Manage's "Go to the group", the pending page's "View group feed"): the page itself when
/// it lies under this one (every page over it closes), else the group's page in this page's place.
Future<void> returnToGroupPage(BuildContext context, String slug) async {
  if (sitePlacesBelow(context).any((place) => isGroupPagePath(place, slug))) {
    Navigator.of(context).popUntil((route) {
      final place = sitePlaceOfRoute(route);
      return route.isFirst || (place != null && isGroupPagePath(place, slug));
    });
    return;
  }
  await context.read<GroupsNav>().openGroup(context, slug, replace: true);
}

/// The website path a pushed page stands for: the first [SitePlace] in its screen (as `ScreenTrail` reads it).
String? sitePlaceOfRoute(Route<dynamic> route) {
  if (route is! ModalRoute) return null;
  final context = route.subtreeContext;
  if (context is! Element) return null;
  String? found;
  void visit(Element element) {
    if (found != null) return;
    final widget = element.widget;
    if (widget is SitePlace && widget.path != null) {
      found = widget.path;
      return;
    }
    element.visitChildren(visit);
  }

  visit(context);
  return found;
}

/// The Groups page (`/groups`, whatever its `?tab=`).
bool isGroupsPagePath(String path) => Uri.tryParse(path)?.path == '/groups';

/// [slug]'s own page (`/groups/<slug>`, whatever its `?tab=`).
bool isGroupPagePath(String path, String slug) => Uri.tryParse(path)?.path == '/groups/$slug';

/// A page of [slug]: its own page, Manage and Manage's pages, its people (`/groups/<slug>/…`).
bool isPageOfGroup(String path, String slug) {
  final at = Uri.tryParse(path)?.path;
  return at != null && (at == '/groups/$slug' || at.startsWith('/groups/$slug/'));
}

// --- the website's dates (WEB §0) ----------------------------------------------------------------------------------

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

/// A calendar day as the website writes it: "3 Dec 2026".
String webDay(DateTime at) {
  final local = at.isUtc ? at.toLocal() : at;
  return '${local.day} ${_months[local.month - 1]} ${local.year}';
}

/// A chart's day: "19 Nov".
String webDayShort(DateTime at) {
  final local = at.isUtc ? at.toLocal() : at;
  return '${local.day} ${_months[local.month - 1]}';
}

/// How long ago, as the website's `timeAgo` writes it in English: "just now" (under a minute), "4m ago", "3h ago",
/// "6d ago", then the day ("3 Dec 2026").
String webAgo(DateTime at, DateTime now) {
  final seconds = now.difference(at).inSeconds;
  final minutes = seconds ~/ 60;
  final hours = minutes ~/ 60;
  final days = hours ~/ 24;
  if (seconds < 60) return 'just now';
  if (minutes < 60) return '${minutes}m ago';
  if (hours < 24) return '${hours}h ago';
  if (days < 7) return '${days}d ago';
  return webDay(at);
}
