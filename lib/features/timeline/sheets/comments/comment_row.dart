import 'package:flutter/material.dart';

import '../../../../core/config.dart';
import '../../../feed/feed_models.dart';
import '../../../feed/widgets/feed_avatar.dart';
import '../../data/timeline_models.dart' show postAge;
import '../../look/li_icons.dart';
import '../../look/li_look.dart';
import '../../look/reaction_art.dart';
import '../sheet_look.dart';
import 'comment_words.dart';
import 'thread_line.dart';

/// What a comment row does when touched; each takes the row's own comment.
class CommentRowActions {
  const CommentRowActions({
    required this.onOpenProfile,
    required this.onMore,
    required this.onLike,
    required this.onPickReaction,
    this.onReply,
    required this.onFaces,
    required this.onExpand,
    required this.onOpenLink,
    required this.onOpenPicture,
    this.onFollow,
  });

  /// A member: the comment's writer (photo, name) or one tagged in its words.
  final ValueChanged<String> onOpenProfile;
  final ValueChanged<FeedReply> onMore;

  /// The like's tap: Like, or take the reaction back.
  final ValueChanged<FeedReply> onLike;

  /// The like's long press: LinkedIn's six reactions above [anchor] (the like's place on screen).
  final void Function(FeedReply reply, Rect anchor) onPickReaction;

  /// Reply: the box answers the comment. Null where the reader may not comment (a locked discussion, comments off,
  /// Connections only without a connection): there is no box to answer from, so no Reply is drawn (web_behaviour §8.3).
  final ValueChanged<FeedReply>? onReply;

  /// The faces at the row's end: who reacted to the comment.
  final ValueChanged<FeedReply> onFaces;

  /// "… more": the words open in place.
  final ValueChanged<FeedReply> onExpand;
  final ValueChanged<Uri> onOpenLink;
  final ValueChanged<FeedReply> onOpenPicture;

  /// "Follow" beside the time; null where the row offers none.
  final ValueChanged<FeedReply>? onFollow;
}

/// One comment as LinkedIn's comments sheet draws it (spec §5.4, `comments-open.png`), with the piece of its thread
/// line it owns ([role]): no bubble; the 32 dp photo at x 12.2 dp (an answer 40 dp further in); the name in 14 sp 600
/// with " • 3rd+" in 12 sp 400 #666666 (or the "Author" chip for the post's author), the time right-aligned,
/// "Follow" in 14 sp 600 blue for someone the reader does not follow, and the ⋮; the headline in 12 sp 400 #666666
/// on one line; 8 dp under it the words; 4.2 dp under them the like and reply glyphs with their counts in 14 sp 400
/// #1A1A1A (no reply glyph where the reader may not comment, [CommentRowActions.onReply]), and the comment's faces
/// at the right.
class LiCommentRow extends StatelessWidget {
  const LiCommentRow({
    super.key,
    required this.reply,
    required this.actions,
    required this.now,
    this.indent = false,
    this.role = ThreadRole.none,
    this.lead,
    this.degree,
    this.postAuthor = false,
    this.replies = 0,
    this.expanded = false,
    this.focused = false,
  });

  final FeedReply reply;
  final CommentRowActions actions;

  /// The clock the age is read against.
  final DateTime now;

  /// An answer: 40 dp further in.
  final bool indent;
  final ThreadRole role;

  /// The person an answer is to, named before its words.
  final FeedAuthor? lead;

  /// "1st", "2nd", "3rd+", or null when not known (portal `main`, the reader, a relation on its way).
  final String? degree;

  /// The post's author wrote it: "Author" in place of the degree.
  final bool postAuthor;

  /// How many answers hang under it, beside the reply glyph.
  final int replies;
  final bool expanded;

  /// The comment a link or a notification named: tinted.
  final bool focused;

  double get _shift => indent ? LiLook.replyIndent : 0;

  @override
  Widget build(BuildContext context) {
    final author = reply.author;
    final left = LiLook.commentText + _shift;
    final follow = actions.onFollow;
    final headline = author.headline?.trim();
    final hasHeadline = headline != null && headline.isNotEmpty;
    final words = reply.body.trim();
    final picture = reply.photo;
    // The time's right edge: at Follow's box, or 8 dp before the ⋮ (spec §5.4).
    final trailing =
        SheetLook.moreRight + LiLook.cornerButton + (follow != null ? SheetLook.followBox : SheetLook.timeGap);
    return Semantics(
      container: true,
      label: 'Comment by ${author.name}',
      child: Stack(
        children: [
          if (focused) const Positioned.fill(child: ColoredBox(color: SheetLook.focusFill)),
          Positioned.fill(
            child: CustomPaint(painter: ThreadLinePainter(role: role)),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: SheetLook.commentTop),
              Padding(
                padding: EdgeInsets.only(left: left, right: trailing),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Expanded(
                      // The name and the headline open the profile, as LinkedIn's block of the two does.
                      child: GestureDetector(
                        key: ValueKey('comment-name:${reply.id}'),
                        behavior: HitTestBehavior.opaque,
                        onTap: () => actions.onOpenProfile(author.id),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SizedBox(
                              height: hasHeadline ? SheetLook.nameToHeadline : SheetLook.nameToBody,
                              child: Align(alignment: Alignment.topLeft, child: _nameLine()),
                            ),
                            if (hasHeadline)
                              SizedBox(
                                height: SheetLook.headlineToBody,
                                child: Align(
                                  alignment: Alignment.topLeft,
                                  child: Text(
                                    headline,
                                    style: LiType.commentHeadline,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    Text(
                      reply.edited ? '(edited) ${postAge(reply.createdAt, now)}' : postAge(reply.createdAt, now),
                      style: LiType.commentMeta,
                      maxLines: 1,
                    ),
                  ],
                ),
              ),
              if (words.isNotEmpty || lead != null)
                Padding(
                  padding: EdgeInsets.only(left: left, right: SheetLook.commentRight),
                  child: CommentWords(
                    key: ValueKey('comment-words:${reply.id}'),
                    text: reply.body,
                    mentions: reply.mentions,
                    lead: lead,
                    expanded: expanded,
                    onExpand: () => actions.onExpand(reply),
                    onOpenMember: actions.onOpenProfile,
                    onOpenLink: actions.onOpenLink,
                  ),
                ),
              if (picture != null)
                Padding(
                  padding: EdgeInsets.only(left: left, right: SheetLook.commentRight, top: LiLook.sheetButtonGap),
                  child: _Picture(
                    key: ValueKey('comment-picture:${reply.id}'),
                    picture: picture,
                    label: 'Picture in ${author.name}’s comment',
                    onTap: () => actions.onOpenPicture(reply),
                  ),
                )
              else if (reply.attachmentName != null && reply.attachmentUrl != null)
                Padding(
                  padding: EdgeInsets.only(left: left, right: SheetLook.commentRight, top: LiLook.sheetButtonGap),
                  child: _FileChip(
                    name: reply.attachmentName!,
                    onTap: () => actions.onOpenLink(Uri.parse(reply.attachmentUrl!)),
                  ),
                ),
              const SizedBox(height: SheetLook.reactionGap),
              Padding(
                padding: EdgeInsets.only(left: left - SheetLook.likeOutdent, right: SheetLook.facesRight),
                child: SizedBox(height: SheetLook.reactionRow, child: _reactions(context)),
              ),
            ],
          ),
          // The photo's 48 dp touch box, from the row's top (spec §5.4: the 32 dp photo 8 dp down).
          Positioned(
            left: SheetLook.photoBoxLeft + _shift,
            top: 0,
            child: Semantics(
              button: true,
              label: 'View ${author.name}’s profile',
              excludeSemantics: true,
              child: InkResponse(
                key: ValueKey('comment-author:${reply.id}'),
                onTap: () => actions.onOpenProfile(author.id),
                radius: LiLook.avatar / 2,
                child: SizedBox.square(
                  dimension: LiLook.avatar,
                  child: Center(
                    child: FeedAvatar(photo: author.photo, initials: author.initials, size: LiLook.commentPhoto),
                  ),
                ),
              ),
            ),
          ),
          if (follow != null)
            Positioned(
              right: SheetLook.moreRight + LiLook.cornerButton,
              top: 0,
              width: SheetLook.followBox,
              height: SheetLook.followHeight,
              child: Semantics(
                button: true,
                label: 'Follow ${author.name}',
                excludeSemantics: true,
                child: InkWell(
                  key: ValueKey('comment-follow:${reply.id}'),
                  onTap: () => follow(reply),
                  child: Padding(
                    padding: const EdgeInsets.only(left: SheetLook.followPad, top: SheetLook.commentTop),
                    child: Text('Follow', style: LiType.commentFollow, maxLines: 1),
                  ),
                ),
              ),
            ),
          Positioned(
            right: SheetLook.moreRight,
            top: 0,
            child: Semantics(
              button: true,
              label: 'View more options for ${author.name}’s comment.',
              excludeSemantics: true,
              child: InkResponse(
                key: ValueKey('comment-more:${reply.id}'),
                onTap: () => actions.onMore(reply),
                radius: LiLook.cornerButton / 2,
                child: const SizedBox.square(
                  dimension: LiLook.cornerButton,
                  child: Center(child: LiIcon(LiGlyph.more, size: LiLook.cornerGlyph)),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Name, then " • 3rd+" in the smaller grey on the name's baseline, or the "Author" chip 4.2 dp after the name. A
  /// long name is cut, never the degree. Two texts, not one paragraph of two sizes: Flutter draws the larger run of
  /// such a paragraph 2 px below its own line's baseline (measured at the reference density, 1 Dec 2026).
  Widget _nameLine() => Row(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.baseline,
    textBaseline: TextBaseline.alphabetic,
    children: [
      Flexible(
        child: Text(reply.author.name, style: LiType.commentName, maxLines: 1, overflow: TextOverflow.ellipsis),
      ),
      if (postAuthor) ...[
        const SizedBox(width: SheetLook.chipGap),
        const AuthorChip(),
      ] else if (degree != null)
        Text(' • $degree', style: LiType.commentMeta, maxLines: 1),
    ],
  );

  Widget _reactions(BuildContext context) {
    final mine = reply.myReaction;
    final onReply = actions.onReply;
    return Row(
      children: [
        _Action(
          key: ValueKey('comment-like:${reply.id}'),
          glyph: mine == null
              ? const LiIcon(LiGlyph.like, size: SheetLook.commentGlyph)
              : ReactionArt.badge(mine, SheetLook.commentGlyph),
          count: reply.likes,
          ink: mine == null ? null : reactionInk(mine),
          semantics: mine == null ? 'Like' : '${reactionLabels[mine]}, tap to take it back',
          onTap: () => actions.onLike(reply),
          onLongPressAt: (rect) => actions.onPickReaction(reply, rect),
        ),
        if (onReply != null) ...[
          const SizedBox(width: SheetLook.actionGap),
          _Action(
            key: ValueKey('comment-reply:${reply.id}'),
            glyph: const LiIcon(LiGlyph.comment, size: SheetLook.commentGlyph),
            count: replies,
            semantics: replies == 0 ? 'Reply' : 'Reply, $replies ${replies == 1 ? 'reply' : 'replies'}',
            onTap: () => onReply(reply),
          ),
        ],
        const Spacer(),
        if (reply.reactionCounts.values.any((n) => n > 0))
          Semantics(
            button: true,
            label: '${reply.likes} ${reply.likes == 1 ? 'reaction' : 'reactions'}',
            excludeSemantics: true,
            child: GestureDetector(
              key: ValueKey('comment-faces:${reply.id}'),
              behavior: HitTestBehavior.opaque,
              onTap: () => actions.onFaces(reply),
              child: SizedBox(
                height: SheetLook.reactionRow,
                child: Center(child: ReactionFaces.counts(reply.reactionCounts)),
              ),
            ),
          ),
      ],
    );
  }
}

/// A glyph under a comment with its count once there is one: [16 px][20 dp glyph][8 dp][count], the whole of it the
/// touch target, as tall as the row.
class _Action extends StatelessWidget {
  const _Action({
    super.key,
    required this.glyph,
    required this.count,
    required this.semantics,
    required this.onTap,
    this.onLongPressAt,
    this.ink,
  });

  final Widget glyph;
  final int count;
  final String semantics;
  final VoidCallback onTap;

  /// A long press, with where the action sits on screen (the reaction picker opens above it).
  final ValueChanged<Rect>? onLongPressAt;

  /// The count's colour: the reader's reaction's ink once they reacted.
  final Color? ink;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: semantics,
    value: count > 0 ? '$count' : null,
    excludeSemantics: true,
    child: InkWell(
      onTap: onTap,
      onLongPress: onLongPressAt == null
          ? null
          : () {
              final box = context.findRenderObject() as RenderBox?;
              onLongPressAt!(box == null ? Rect.zero : box.localToGlobal(Offset.zero) & box.size);
            },
      child: Padding(
        padding: const EdgeInsets.only(left: SheetLook.actionInset),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            glyph,
            if (count > 0) ...[
              const SizedBox(width: SheetLook.countGap),
              Text(
                groupedCount(count),
                style: ink == null ? LiType.commentCount : LiType.commentCount.copyWith(color: ink),
              ),
            ],
          ],
        ),
      ),
    ),
  );
}

/// "1,204".
String groupedCount(int n) => n.toString().replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+$)'), (m) => '${m[1]},');

/// "Author" beside the post author's own comment (spec §5.4): 14 sp 400 at 75 % black on an #E8E8E8 chip 16.4 dp
/// tall with 8 dp at its sides and 4 dp corners.
class AuthorChip extends StatelessWidget {
  const AuthorChip({super.key});

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(color: LiLook.divider, borderRadius: BorderRadius.circular(LiLook.chipRadius)),
    child: SizedBox(
      height: SheetLook.chipBox,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: LiLook.chipPad),
        child: Center(widthFactor: 1, child: Text('Author', style: LiType.authorChip)),
      ),
    ),
  );
}

/// A comment's picture: as wide as the words at most, no taller than 240 dp, 8 dp corners and a hairline.
class _Picture extends StatelessWidget {
  const _Picture({super.key, required this.picture, required this.label, required this.onTap});

  final FeedPicture picture;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final asset = picture.asset;
    final url = picture.url;
    // A comment's picture is never wider than the comment column, so it is asked for and decoded at the screen's
    // width at most (review R28): the API serves `?w=` copies of a public upload.
    final pixels = (MediaQuery.sizeOf(context).width * (MediaQuery.maybeDevicePixelRatioOf(context) ?? 3)).ceil();
    final image = asset != null
        ? Image.asset(asset, fit: BoxFit.cover)
        : url != null
        ? Image.network(
            AppConfig.sizedUpload(url, pixels),
            cacheWidth: AppConfig.uploadWidthFor(pixels),
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => const SizedBox.shrink(),
          )
        : const SizedBox.shrink();
    return Align(
      alignment: Alignment.centerLeft,
      child: Semantics(
        image: true,
        button: true,
        label: label,
        child: GestureDetector(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: SheetLook.pictureMaxHeight),
            child: DecoratedBox(
              position: DecorationPosition.foreground,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(SheetLook.pictureRadius),
                border: Border.all(color: LiLook.divider, width: LiLook.hairline),
              ),
              child: ClipRRect(borderRadius: BorderRadius.circular(SheetLook.pictureRadius), child: image),
            ),
          ),
        ),
      ),
    );
  }
}

/// A comment's file that is not a picture: its name on a grey chip, which opens it.
class _FileChip extends StatelessWidget {
  const _FileChip({required this.name, required this.onTap});

  final String name;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.centerLeft,
    child: Material(
      color: LiLook.fieldFill,
      borderRadius: BorderRadius.circular(LiLook.chipRadius),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: LiLook.chipPad, vertical: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const LiIcon(LiGlyph.document, size: 20),
              const SizedBox(width: 6),
              Flexible(
                child: Text(name, style: LiType.commentCount, maxLines: 1, overflow: TextOverflow.ellipsis),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// "Some replies may not be displayed in the **Most relevant** view. To see these replies, select **Most recent**."
/// (spec §5.4): 14 sp 400 #666666 with the two names of the views in 700, on a row of at least 49.9 dp at x 52.2 dp,
/// where the thread line ends. A tap shows the replies: the order turns to Most recent.
class RepliesNotice extends StatelessWidget {
  const RepliesNotice({super.key, required this.onShowRecent, this.role = ThreadRole.last});

  final VoidCallback onShowRecent;
  final ThreadRole role;

  static const sentence =
      'Some replies may not be displayed in the Most relevant view. To see these replies, select Most recent.';

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: sentence,
    excludeSemantics: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onShowRecent,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: SheetLook.noticeRow),
        child: Stack(
          children: [
            Positioned.fill(
              child: CustomPaint(painter: ThreadLinePainter(role: role)),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                SheetLook.noticeLeft,
                SheetLook.noticeTop,
                SheetLook.noticeRight,
                SheetLook.noticeTop,
              ),
              child: Text.rich(
                TextSpan(
                  style: LiType.repliesNotice,
                  children: [
                    const TextSpan(text: 'Some replies may not be displayed in the '),
                    TextSpan(text: 'Most relevant', style: LiType.repliesNoticeBold),
                    const TextSpan(text: ' view. To see these replies, select '),
                    TextSpan(text: 'Most recent', style: LiType.repliesNoticeBold),
                    const TextSpan(text: '.'),
                  ],
                ),
                textHeightBehavior: liParagraph,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// A comment the reader took off their own view ("I don’t want to see this"): one line in its place, with Undo
/// (the website's `feed.CardReplies.hidden`). The thread line keeps running past it when it is an answer.
class HiddenCommentLine extends StatelessWidget {
  const HiddenCommentLine({
    super.key,
    required this.reply,
    required this.onUndo,
    this.indent = false,
    this.role = ThreadRole.none,
    this.busy = false,
  });

  final FeedReply reply;
  final VoidCallback onUndo;
  final bool indent;
  final ThreadRole role;
  final bool busy;

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      Positioned.fill(
        child: CustomPaint(
          painter: ThreadLinePainter(role: role, anchor: LiLook.panelRow / 2),
        ),
      ),
      SizedBox(
        height: LiLook.panelRow,
        child: Padding(
          padding: EdgeInsets.only(left: LiLook.commentText + (indent ? LiLook.replyIndent : 0)),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  'You won’t see this comment again.',
                  key: ValueKey('comment-hidden:${reply.id}'),
                  style: LiType.repliesNotice,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Semantics(
                button: true,
                label: 'Undo',
                excludeSemantics: true,
                child: InkWell(
                  key: ValueKey('comment-undo:${reply.id}'),
                  onTap: busy ? null : onUndo,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: LiLook.side, vertical: LiLook.side),
                    child: Text('Undo', style: LiType.undo),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ],
  );
}
