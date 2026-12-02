import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/auth/auth_controller.dart';
import '../../feed/feed_models.dart';
import '../../feed/session_viewer.dart' show viewerOf;
import '../../forum/forum_callbacks.dart';
import '../../forum/thread_screen.dart' show openThreadPage;
import '../card/li_post_card.dart';
import '../look/li_icons.dart';
import '../look/li_look.dart';
import '../sheets/comments/comment_bar.dart';
import '../sheets/comments/comments_session.dart';
import '../sheets/comments/comments_view.dart';
import '../timeline_controller.dart';
import '../timeline_nav.dart';
import '../timeline_scope.dart';
import 'post_page_scope.dart';

/// A timeline post's own page (HOME_TIMELINE.md §1.11): opened from a `/community/<slug>` link, a notification about
/// a post, or the photo viewer's comment button. [replyId] brings one comment into view; [focusBox] opens with the
/// comment box in focus.
Future<void> openTimelinePost(BuildContext context, FeedPost post, {String? replyId, bool focusBox = false}) =>
    TimelineScope.push<void>(context, (_) => TimelinePostScreen(post: post, replyId: replyId, focusBox: focusBox));

/// The post at `/community/<slug>`: a timeline post opens [openTimelinePost]; any other kind keeps the discussion
/// page (`ThreadScreen`), as does a post that cannot be read (that page says why). The post is read again as the page
/// opens ([fresh]), so comments and reactions since it was first read show; a caller that has just read it passes
/// `fresh: false`.
Future<void> openTimelinePostBySlug(BuildContext context, String slug, {String? replyId, bool fresh = true}) async {
  final controller = context.read<TimelineController>();
  final nav = context.read<TimelineNav>();
  final post = await controller.postBySlug(slug, fresh: fresh);
  if (!context.mounted) return;
  if (post != null && post.kind == ThreadKind.post) {
    return openTimelinePost(context, post, replyId: replyId);
  }
  await openThreadPage(
    context,
    repository: controller.repository.forum,
    viewer: viewerOf(Provider.of<AuthController?>(context, listen: false)?.user),
    slug: slug,
    focusReplyId: replyId,
    unread: controller.unread,
    callbacks: ForumCallbacks(
      onBell: () => nav.openNotifications(context),
      onOpenMember: (id) => nav.openProfile(context, id),
      onOpenCompany: (id) => nav.openCompany(context, id),
    ),
  );
}

/// The post page: a white page under a 44 dp bar with the back arrow; the post's card with its words open
/// (`LiPostCard(inPostPage: true)`); its comments drawn as the comments sheet draws them, a page at a time as the
/// page scrolls; the comment box pinned at the foot. Opening it counts one view for the post's author
/// ([TimelineController.recordView]).
///
/// The card's own sheets know they are on this page ([TimelinePostPageScope]): its menu leaves out what takes a post
/// off the timeline, deleting the post closes the page, and its Comment puts this page's box in focus.
class TimelinePostScreen extends StatefulWidget {
  const TimelinePostScreen({super.key, required this.post, this.replyId, this.focusBox = false});

  /// The post as it was opened (the feed's copy, or one read by its slug).
  final FeedPost post;
  final String? replyId;
  final bool focusBox;

  @override
  State<TimelinePostScreen> createState() => _TimelinePostScreenState();
}

class _TimelinePostScreenState extends State<TimelinePostScreen> {
  late final TimelineController _controller = context.read<TimelineController>();
  late final CommentsSession _session = CommentsSession(controller: _controller, item: widget.post);
  final _scroll = ScrollController();

  /// The post read whole, when it was opened with only the list's excerpt of its words (portal `main`, a
  /// discussion): the page draws all of them.
  FeedPost? _whole;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_nearEnd);
    _controller.recordView(widget.post);
    // After the first frame: the read tells the controller's listeners at once, and the page is being built now.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(_controller.loadReplies(widget.post));
      _session.askWhoMayComment();
    });
    if (!widget.post.actionTarget.hasWholeText) unawaited(_readWhole());
  }

  Future<void> _readWhole() async {
    final whole = await _controller.fullPost(widget.post);
    if (mounted && whole != null) setState(() => _whole = whole);
  }

  @override
  void dispose() {
    _scroll.dispose();
    _session.dispose();
    super.dispose();
  }

  void _nearEnd() {
    if (!_scroll.hasClients || _scroll.position.extentAfter > 400) return;
    final state = _controller.repliesOf(widget.post);
    if (state.hasMore && !state.loading && !state.loadingMore) unawaited(_controller.loadMoreReplies(widget.post));
  }

  void _leave() {
    if (mounted) Navigator.of(context).maybePop();
  }

  @override
  Widget build(BuildContext context) {
    // The card follows the feed's latest copy itself; it is handed the copy whose words are whole when there is one.
    final post = _whole ?? widget.post;
    return Scaffold(
      key: const ValueKey('timeline-post-page'),
      backgroundColor: LiLook.white,
      body: SafeArea(
        child: TimelinePostPageScope(
          postId: post.actionTarget.id,
          onDeleted: _leave,
          onComment: _session.focus.requestFocus,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const _BackBar(),
              Expanded(
                // Slivers, so only the comments near the screen are built (CommentsSection).
                child: CustomScrollView(
                  key: const ValueKey('post-page-scroll'),
                  controller: _scroll,
                  slivers: [
                    SliverToBoxAdapter(
                      child: LiPostCard(post: post, inPostPage: true, onComment: _session.focus.requestFocus),
                    ),
                    const SliverToBoxAdapter(
                      child: ColoredBox(
                        color: LiLook.divider,
                        child: SizedBox(height: LiLook.hairline),
                      ),
                    ),
                    CommentsSection(session: _session, focusId: widget.replyId),
                  ],
                ),
              ),
              CommentBar(session: _session, autofocus: widget.focusBox),
            ],
          ),
        ),
      ),
    );
  }
}

/// The page's bar: 44 dp, white, the back arrow in a 44 dp square at the left in the top bar's grey.
class _BackBar extends StatelessWidget {
  const _BackBar();

  @override
  Widget build(BuildContext context) => SizedBox(
    height: LiLook.topBar,
    child: Align(
      alignment: Alignment.centerLeft,
      child: Semantics(
        button: true,
        label: 'Back',
        excludeSemantics: true,
        child: InkResponse(
          key: const ValueKey('post-back'),
          onTap: () => Navigator.of(context).maybePop(),
          radius: LiLook.barButton / 2,
          child: const SizedBox.square(
            dimension: LiLook.barButton,
            child: Center(
              child: LiIcon(LiGlyph.back, size: LiLook.barGlyph, color: LiLook.secondary),
            ),
          ),
        ),
      ),
    ),
  );
}
