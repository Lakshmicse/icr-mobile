import 'package:flutter/widgets.dart';

import '../../feed/feed_models.dart';

/// The post card's only window on the group it is drawn in (GROUPS.md §5.3): a group's page and its search put one
/// above their cards, and `LiPostCard(look: PostCardLook.group)` and the post menu read it. The card never imports
/// the groups feature; everything it needs from the group is here.
///
/// A post page or a sheet pushed on the root navigator does not carry it (Home's look there).
class GroupCardContext extends InheritedWidget {
  const GroupCardContext({
    super.key,
    required this.groupId,
    required this.slug,
    required this.member,
    required this.manager,
    required this.privateGroup,
    required this.isAdminAuthor,
    this.offerPinPostId,
    this.pinning = false,
    this.onPin,
    this.onReported,
    required super.child,
  });

  final String groupId;
  final String slug;

  /// The reader is an ACTIVE member (`viewer.status == ACTIVE`): the post menu's "Copy link to post". Comments, their
  /// count and the previewed comment follow the API's rule for every reader (settlement S1,
  /// `TimelineController.canComment`), not this flag.
  final bool member;

  /// The reader runs the group (`viewer.canManage`): "Pin to top of group" / "Unpin from top of group" and the strip.
  final bool manager;

  /// A private group: the lock is the audience glyph on its cards.
  final bool privateGroup;

  /// Whether a post's author runs the group (the "★ Admin" line): the group feed's own marks
  /// (`GroupFeedController.isAdminAuthor`).
  final bool Function(String authorId) isAdminAuthor;

  /// The post that carries the "Pin this post" strip (the first post while nothing is pinned, no search is typed and
  /// the reader runs the group); null for none.
  final String? offerPinPostId;

  /// A pin or unpin and its re-read are on their way: the strip and the menu rows wait.
  final bool pinning;

  /// Pins [post] ([pin] true) or unpins it.
  final Future<void> Function(BuildContext context, FeedPost post, {required bool pin})? onPin;

  /// The page's own notice after "Report post" ("Thanks. A moderator will look at your report.").
  final void Function(BuildContext context)? onReported;

  /// The nearest one above [context], or null outside a group's list; the card rebuilds when it changes.
  static GroupCardContext? of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<GroupCardContext>();

  @override
  bool updateShouldNotify(GroupCardContext old) =>
      groupId != old.groupId ||
      slug != old.slug ||
      member != old.member ||
      manager != old.manager ||
      privateGroup != old.privateGroup ||
      isAdminAuthor != old.isAdminAuthor ||
      offerPinPostId != old.offerPinPostId ||
      pinning != old.pinning ||
      onPin != old.onPin ||
      onReported != old.onReported;
}
