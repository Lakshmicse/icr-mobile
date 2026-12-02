import 'package:flutter/widgets.dart';

/// Marks what the post page (`TimelinePostScreen`) draws, so the sheets its card opens know where they are: the ⋮
/// menu leaves out what only the timeline offers ("Not interested", `Hide posts by <name>`, as the website's menu
/// does off the timeline) and leaves the page once its post is deleted, and the card's Comment puts the page's own
/// box in focus instead of opening the comments sheet over the comments already on the page.
class TimelinePostPageScope extends InheritedWidget {
  const TimelinePostPageScope({
    super.key,
    required this.postId,
    required this.onDeleted,
    required this.onComment,
    required super.child,
  });

  /// The post the page shows (a wordless repost's original when it was opened from one).
  final String postId;

  /// The post was deleted from the page's own menu: the page closes.
  final VoidCallback onDeleted;

  /// The card's Comment (or a reply): the page's box takes the focus.
  final VoidCallback onComment;

  /// The page around [context], when there is one.
  static TimelinePostPageScope? of(BuildContext context) =>
      context.getInheritedWidgetOfExactType<TimelinePostPageScope>();

  @override
  bool updateShouldNotify(TimelinePostPageScope oldWidget) => postId != oldWidget.postId;
}
