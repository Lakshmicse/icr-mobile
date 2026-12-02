import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../feed/feed_models.dart';
import '../post/post_page_scope.dart';
import '../timeline_controller.dart';
import 'comments/comment_bar.dart';
import 'comments/comments_session.dart';
import 'comments/comments_view.dart';
import 'sheet_shells.dart';

/// A post's comments (spec §5.4, HOME_TIMELINE.md §1.10): LinkedIn's comments sheet, its top at 73.1 dp with 8 dp
/// corners, "Most relevant ▾" or "Most recent" (the server sorts on the LinkedIn pass, the phone on portal `main`),
/// the comments as LinkedIn draws them, a page at a time as the list scrolls, and the box pinned at its foot. [replyId]
/// brings one comment into view and tints it (a link to a comment, a notification).
///
/// On the post page, whose comments are already under the card, the card's Comment puts the page's own box in focus
/// instead of opening the sheet over them.
Future<void> showTimelineComments(BuildContext context, FeedPost post, {String? replyId}) {
  final page = TimelinePostPageScope.of(context);
  if (page != null && page.postId == post.actionTarget.id && replyId == null) {
    page.onComment();
    return Future.value();
  }
  return showLiSheet<void>(
    context,
    shell: LiSheetShell.list,
    builder: (_) => TimelineCommentsSheet(post: post, replyId: replyId),
  );
}

/// The comments sheet's content (see [showTimelineComments]).
class TimelineCommentsSheet extends StatefulWidget {
  const TimelineCommentsSheet({super.key, required this.post, this.replyId});

  /// The post as the feed lists it (a wordless repost's comments are its original's).
  final FeedPost post;
  final String? replyId;

  @override
  State<TimelineCommentsSheet> createState() => _TimelineCommentsSheetState();
}

class _TimelineCommentsSheetState extends State<TimelineCommentsSheet> {
  late final TimelineController _controller = context.read<TimelineController>();
  late final CommentsSession _session = CommentsSession(controller: _controller, item: widget.post);
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_nearEnd);
    // Read afresh on every opening; what was read before stays on screen until the answer comes. After the first
    // frame: the read tells the controller's listeners at once, and the scope above is being built now.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(_controller.loadReplies(widget.post));
      _session.askWhoMayComment();
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    _session.dispose();
    super.dispose();
  }

  /// The next page of comments once the list nears its end (the LinkedIn pass pages them ten at a time).
  void _nearEnd() {
    if (!_scroll.hasClients || _scroll.position.extentAfter > 400) return;
    final state = _controller.repliesOf(widget.post);
    if (state.hasMore && !state.loading && !state.loadingMore) unawaited(_controller.loadMoreReplies(widget.post));
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Expanded(
        child: CustomScrollView(
          key: const ValueKey('comments-list'),
          controller: _scroll,
          slivers: [CommentsSection(session: _session, focusId: widget.replyId)],
        ),
      ),
      CommentBar(session: _session),
    ],
  );
}
