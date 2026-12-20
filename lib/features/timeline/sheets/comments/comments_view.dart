import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../feed/feed_models.dart';
import '../../data/timeline_models.dart';
import '../../look/li_icons.dart';
import '../../look/li_look.dart';
import '../../timeline_controller.dart';
import '../../timeline_nav.dart';
import '../post_menu_sheet.dart' show ChoiceMark;
import '../reactions_sheet.dart' show showReplyReactionsSheet;
import '../sheet_look.dart';
import '../sheet_shells.dart';
import 'comment_lines.dart';
import 'comment_menu.dart';
import 'comment_reaction_picker.dart';
import 'comment_row.dart';
import 'comments_session.dart';

/// The clock a comment's age is read against. A test pins it here (the controller keeps its own clock private).
@visibleForTesting
DateTime Function() commentsClock = DateTime.now;

/// What the comments sheet and the post page draw between their top and the box (spec §5.4), as a sliver of their
/// `CustomScrollView`: "Most relevant ▾" (or "Most recent"), then the comments ([commentLines]) with their answers and
/// thread lines, a spinner while a page is read, and the empty and failed states. Every row acts through the
/// timeline's controller and nav; [session] holds the box and what the rows remember.
///
/// The rows are built lazily, only those near the screen: a post with a hundred comments (one read on portal `main`)
/// opens as quickly as one with five, and asks for the photos it shows, not every commenter's at once. They listen to
/// the controller and [session], never to the box's words or focus, so typing a comment rebuilds none of them.
///
/// [focusId] names a comment to bring into view and tint once it is read (a link to a comment, a notification): the
/// next pages are read until it is found (at most five), and an answer the Most relevant view leaves out turns the
/// order to Most recent.
class CommentsSection extends StatefulWidget {
  const CommentsSection({super.key, required this.session, this.focusId});

  final CommentsSession session;
  final String? focusId;

  @override
  State<CommentsSection> createState() => _CommentsSectionState();
}

class _CommentsSectionState extends State<CommentsSection> {
  /// How many screens [_reveal] moves through at most to build a comment far down the list.
  static const _revealSteps = 60;

  final Map<String, GlobalKey> _keys = {};
  bool _focused = false;
  int _pagesForFocus = 0;

  GlobalKey _keyOf(String id) => _keys.putIfAbsent(id, () => GlobalKey(debugLabel: 'comment:$id'));

  static String _idOf(CommentLine line) => line is CommentNoticeLine ? 'notice:${line.reply.id}' : line.reply.id;

  /// Each line's key, worked out for the whole list so a lazily built line gets the same key in any order: its
  /// comment's global key (what [_reveal] scrolls to) where the comment first appears. A comment the server sent twice
  /// (a page that overlaps the one before) is drawn once more under a plain key: two lines may not share a global key.
  List<Key> _keysFor(List<CommentLine> lines) {
    final keyed = <String>{};
    return [
      for (final (index, line) in lines.indexed)
        if (keyed.add(_idOf(line))) _keyOf(_idOf(line)) else ValueKey('comment-again:$index:${_idOf(line)}'),
    ];
  }

  /// Brings [CommentsSection.focusId] into view once its line is drawn.
  void _focus(TimelineController controller, ReplyState state, List<CommentLine> lines) {
    final id = widget.focusId;
    if (id == null || _focused || !state.loaded || state.loading) return;
    if (lines.any((l) => l is CommentRowLine && l.reply.id == id)) {
      _focused = true;
      unawaited(_reveal(id));
      return;
    }
    final inTree = flattenReplies(state.replies).any((r) => r.id == id);
    if (inTree && state.sort == ReplySort.relevant) {
      unawaited(controller.loadReplies(widget.session.item, sort: ReplySort.recent));
    } else if (!inTree && state.hasMore && !state.loadingMore && _pagesForFocus < 5) {
      _pagesForFocus++;
      unawaited(controller.loadMoreReplies(widget.session.item));
    } else if (!inTree && !state.hasMore) {
      _focused = true;
    }
  }

  /// Scrolls comment [id]'s line into view. Only the lines near the screen are built, so while it is not, the list
  /// goes back to its top and on a screen at a time until it is; then it is eased into place.
  Future<void> _reveal(String id) async {
    for (var step = 0; step < _revealSteps; step++) {
      if (!mounted) return;
      final target = _keys[id]?.currentContext;
      if (target != null && target.mounted) {
        await Scrollable.ensureVisible(target, alignment: 0.1, duration: const Duration(milliseconds: 250));
        return;
      }
      final position = Scrollable.maybeOf(context)?.position;
      if (position == null || !position.hasContentDimensions) return;
      if (step > 0 && position.pixels >= position.maxScrollExtent) return;
      final next = step == 0 ? position.minScrollExtent : position.pixels + position.viewportDimension;
      position.jumpTo(math.min(next, position.maxScrollExtent));
      // A frame even when the jump moved nothing: this runs after a frame, when none is scheduled yet.
      WidgetsBinding.instance.ensureVisualUpdate();
      await WidgetsBinding.instance.endOfFrame;
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<TimelineController>();
    final session = widget.session;
    final item = session.item;
    final post = controller.postById(item.actionTarget.id) ?? item.actionTarget;
    final state = controller.repliesOf(item);
    final lines = commentLines(
      state.replies,
      sort: state.sort,
      postAuthorId: post.author.id,
      viewerId: controller.viewerId,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focus(controller, state, lines);
    });
    final keys = _keysFor(lines);
    final indexOfKey = {for (final (index, key) in keys.indexed) key: index};
    return SliverMainAxisGroup(
      slivers: [
        SliverToBoxAdapter(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (state.replies.isNotEmpty)
                CommentsSort(
                  sort: state.sort,
                  onChanged: (sort) => unawaited(controller.loadReplies(item, sort: sort)),
                ),
              if (state.replies.isEmpty && state.loading) const _Spinner(),
              if (state.replies.isEmpty && !state.loading && state.error != null)
                _Failed(text: state.error!, onRetry: () => unawaited(controller.loadReplies(item))),
              if (state.replies.isEmpty && !state.loading && state.error == null && state.loaded) const _Empty(),
            ],
          ),
        ),
        ListenableBuilder(
          listenable: session,
          builder: (context, _) => SliverList.builder(
            itemCount: lines.length,
            // A row keeps its element when lines move (a new comment drawn first, a page read).
            findChildIndexCallback: (key) => indexOfKey[key],
            // Painted into the list's own layer, as the rows were in a Column: a layer per row drew some words and
            // photos a pixel away from the goldens, which line up with LinkedIn's captures.
            addRepaintBoundaries: false,
            itemBuilder: (context, index) {
              final line = lines[index];
              return KeyedSubtree(
                key: keys[index],
                child: CommentLineView(
                  line: line,
                  session: session,
                  post: post,
                  focused: line.reply.id == widget.focusId,
                ),
              );
            },
          ),
        ),
        if (state.loadingMore) const SliverToBoxAdapter(child: _Spinner()),
      ],
    );
  }
}

/// One [CommentLine] drawn, its touches wired to the controller, the nav and [session].
class CommentLineView extends StatelessWidget {
  const CommentLineView({
    super.key,
    required this.line,
    required this.session,
    required this.post,
    this.focused = false,
  });

  final CommentLine line;
  final CommentsSession session;

  /// The post the comments are under, as the feed holds it now.
  final FeedPost post;
  final bool focused;

  @override
  Widget build(BuildContext context) {
    final controller = context.read<TimelineController>();
    final item = session.item;
    return switch (line) {
      CommentRowLine(:final reply, :final indent, :final lead, :final replies, :final role) => LiCommentRow(
        key: ValueKey('comment:${reply.id}'),
        reply: reply,
        actions: _actions(context, reply),
        now: commentsClock(),
        indent: indent,
        role: role,
        lead: lead,
        degree: reply.author.id == controller.viewerId ? null : controller.degreeLabelOf(reply.author.id),
        postAuthor: reply.author.id == post.author.id,
        replies: replies,
        expanded: session.isExpanded(reply),
        focused: focused,
      ),
      CommentNoticeLine(:final role) => RepliesNotice(
        key: const ValueKey('comments-notice'),
        role: role,
        onShowRecent: () => unawaited(controller.loadReplies(item, sort: ReplySort.recent)),
      ),
      CommentHiddenLine(:final reply, :final indent, :final role) => HiddenCommentLine(
        reply: reply,
        indent: indent,
        role: role,
        busy: session.isHiding(reply),
        onUndo: () async {
          final messenger = ScaffoldMessenger.maybeOf(context);
          final error = await session.hide(reply, hidden: false);
          if (error != null) liToast(messenger, error);
        },
      ),
    };
  }

  CommentRowActions _actions(BuildContext context, FeedReply reply) {
    final controller = context.read<TimelineController>();
    final nav = context.read<TimelineNav>();
    final item = session.item;
    void say(String? error) {
      if (error != null) liToast(ScaffoldMessenger.maybeOf(context), error);
    }

    return CommentRowActions(
      onOpenProfile: (id) => unawaited(nav.openProfile(context, id)),
      onMore: (r) => unawaited(showCommentMenu(context, item: item, reply: r, session: session)),
      onLike: (r) async => say(await controller.likeReply(item, r, r.myReaction == null ? ReactionKind.like : null)),
      onPickReaction: (r, anchor) async {
        final kind = await showCommentReactionPicker(
          context,
          anchor: anchor,
          kinds: offeredReactions(linkedinPass: controller.capabilities.linkedinPass),
          current: r.myReaction,
        );
        if (kind == null || !context.mounted) return;
        say(await controller.likeReply(item, r, kind == r.myReaction ? null : kind));
      },
      // No box, no Reply: a locked discussion, comments off, Connections only without a connection.
      onReply: controller.canComment(item) ? session.replyTo : null,
      onFaces: (r) => unawaited(showReplyReactionsSheet(context, r)),
      onExpand: session.expand,
      onOpenLink: (uri) => unawaited(nav.openLink(context, uri.toString())),
      onOpenPicture: (r) {
        final picture = r.photo;
        if (picture == null) return;
        unawaited(openCommentPicture(context, picture, label: 'Picture in ${r.author.name}’s comment'));
      },
      onFollow: session.offersFollow(reply.author) ? (r) async => say(await session.follow(r.author)) : null,
    );
  }
}

/// "Most relevant ▾" (spec §5.4): 14 sp 400 #1A1A1A, 12.2 dp in and down, the filled caret 4.2 dp after it, in the
/// 107 px between the control bar and the first comment. A tap offers the two orders on a Compose sheet.
class CommentsSort extends StatelessWidget {
  const CommentsSort({super.key, required this.sort, required this.onChanged});

  final ReplySort sort;
  final ValueChanged<ReplySort> onChanged;

  static String label(ReplySort sort) => switch (sort) {
    ReplySort.relevant => 'Most relevant',
    ReplySort.recent => 'Most recent',
  };

  Future<void> _choose(BuildContext context) async {
    final chosen = await showLiSheet<ReplySort>(
      context,
      shell: LiSheetShell.menu,
      builder: (sheet) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final option in ReplySort.values)
            Semantics(
              button: true,
              selected: option == sort,
              label: label(option),
              excludeSemantics: true,
              child: InkWell(
                key: ValueKey('comments-sort:${option.name}'),
                onTap: () => Navigator.of(sheet).pop(option),
                child: SizedBox(
                  height: LiLook.menuRow,
                  child: Row(
                    children: [
                      const SizedBox(width: LiLook.sheetPad),
                      Expanded(child: Text(label(option), style: LiType.menuRow)),
                      ChoiceMark(on: option == sort),
                      const SizedBox(width: LiLook.sheetPad),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
    if (chosen != null && chosen != sort) onChanged(chosen);
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    height: SheetLook.sortBlock,
    child: Align(
      alignment: Alignment.topLeft,
      child: Padding(
        padding: const EdgeInsets.only(left: LiLook.commentPhotoLeft, top: SheetLook.sortTextTop),
        child: Semantics(
          button: true,
          label: 'Sort comments: ${label(sort)}',
          excludeSemantics: true,
          child: GestureDetector(
            key: const ValueKey('comments-sort'),
            behavior: HitTestBehavior.opaque,
            onTap: () => unawaited(_choose(context)),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label(sort), style: LiType.commentsSort),
                const SizedBox(width: SheetLook.sortCaretGap),
                const Padding(
                  padding: EdgeInsets.only(top: SheetLook.sortCaretDrop),
                  child: LiIcon(LiGlyph.caretDown, size: LiLook.pillGlyph, color: LiLook.text),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class _Spinner extends StatelessWidget {
  const _Spinner();

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.symmetric(vertical: LiLook.sheetPad),
    child: Center(child: SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2))),
  );
}

/// No comments yet: two quiet lines in the middle of the room.
class _Empty extends StatelessWidget {
  const _Empty();

  @override
  Widget build(BuildContext context) => Padding(
    key: const ValueKey('comments-empty'),
    padding: const EdgeInsets.symmetric(vertical: 40, horizontal: LiLook.sheetPad),
    child: Column(
      children: [
        Text('No comments yet', style: LiType.sendTitle),
        const SizedBox(height: 4),
        Text('Be the first to comment.', style: LiType.commentHint),
      ],
    ),
  );
}

/// The comments could not be read: the API's sentence and "Try again".
class _Failed extends StatelessWidget {
  const _Failed({required this.text, required this.onRetry});

  final String text;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Padding(
    key: const ValueKey('comments-failed'),
    padding: const EdgeInsets.all(LiLook.sheetPad),
    child: Column(
      children: [
        Text(text, style: LiType.commentHint, textAlign: TextAlign.center),
        TextButton(
          onPressed: onRetry,
          child: Text('Try again', style: LiType.undo),
        ),
      ],
    ),
  );
}

/// A comment's picture full size (the photo viewer's black, spec §6.1): pinch to zoom, the back arrow at the top left.
Future<void> openCommentPicture(BuildContext context, FeedPicture picture, {required String label}) {
  return Navigator.of(context).push<void>(
    MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (page) {
        final asset = picture.asset;
        final url = picture.url;
        return Scaffold(
          backgroundColor: LiLook.viewer,
          body: SafeArea(
            child: Stack(
              children: [
                Positioned.fill(
                  child: InteractiveViewer(
                    maxScale: 4,
                    child: Center(
                      child: Semantics(
                        image: true,
                        label: label,
                        child: asset != null
                            ? Image.asset(asset, fit: BoxFit.contain)
                            : Image.network(url ?? '', fit: BoxFit.contain),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: 0,
                  top: 0,
                  child: Semantics(
                    button: true,
                    label: 'Back',
                    excludeSemantics: true,
                    child: InkResponse(
                      key: const ValueKey('comment-picture-back'),
                      onTap: () => Navigator.of(page).pop(),
                      child: const SizedBox.square(
                        dimension: LiLook.menuRow,
                        child: Center(child: LiIcon(LiGlyph.back, color: LiLook.viewerBack)),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}
