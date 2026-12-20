import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../feed/feed_models.dart';
import '../../feed/widgets/feed_avatar.dart';
import '../look/li_look.dart';
import '../sheets/comments_sheet.dart';
import '../timeline_controller.dart';
import 'card_look.dart';
import 'group_bits.dart';
import 'post_media.dart' show pictureProvider, screenPixels;
import 'post_text.dart';

/// One comment previewed under a group post's bar (GROUPS.md §2.3.7, decision 36; LI-MEM §10.5), for every reader
/// (settlement S1): the post's newest comment ([FeedPost.latestReply]; LinkedIn chooses one, ICR shows the newest).
/// Right under the bar, no line: the commenter's 32 dp photo at x 16, 16 dp down; from x 56 to 387.4 their name in
/// 14 sp 500 #1A1A1A with " • 2nd" in 12 sp 400 #666666 on its baseline (31.2 dp down), their headline in 12 sp 400
/// #666666 on one line (48.0 dp down), the words in 14 sp 400 #1A1A1A on a 16.4 dp pitch, at most three lines, their
/// #hashtags and addresses in 14 sp 700 #0A66C2 (first baseline 75.0 dp down); a picture-only comment draws its
/// picture 120 dp tall, a file its name in #666666. Then a 48 dp row 4.2 dp under the last line: "Like" at x 56, a
/// 1 x 16 dp #E8E8E8 rule at x 88, "Reply" at x 97.1, both 12 sp 500 #666666, baseline 28.5 dp down. 160 dp for a
/// three-line comment.
///
/// The preview carries no reaction state (`ForumReplyPreviewDto`), so its "Like" cannot like: the preview, its
/// "Like" and its "Reply" each open the comments sheet at this comment, which brings it into view and tints it; the
/// reply starts from that row's own Reply in the sheet.
class GroupCommentPreview extends StatelessWidget {
  const GroupCommentPreview({super.key, required this.item, required this.reply});

  /// The post as the list holds it (the sheet takes it).
  final FeedPost item;
  final FeedReplyPreview reply;

  /// The headline's step under the name: a comment whose author has none draws everything under it this much higher.
  static const _headlineStep = GroupCardLook.previewHeadlineBaseline - GroupCardLook.previewNameBaseline;

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<TimelineController>();
    final author = reply.author;
    final degree = controller.degreeLabelOf(author.id);
    final headline = author.headline?.trim() ?? '';
    final excerpt = reply.excerpt.trim();
    final picture = reply.photo;
    final file = reply.attachmentName?.trim() ?? '';
    final grow = CardLook.textGrowth(context);
    final id = item.id;
    void open() => showTimelineComments(context, item, replyId: reply.id);

    // Where the lines sit, from the preview's top; the words' block starts where its first baseline lands at 75.0.
    final nameBaseline = GroupCardLook.previewNameBaseline * grow;
    final headlineBaseline = GroupCardLook.previewHeadlineBaseline * grow;
    final lift = headline.isEmpty ? _headlineStep * grow : 0.0;
    final wordsTop = GroupCardLook.previewTextBaseline * grow - lift - GroupLines.of(LiType.previewText).ascent * grow;
    // The head holds the photo (16 dp down, 32 dp tall) whatever comes under it.
    final headHeight = math.max(wordsTop, LiLook.groupPreviewTop + LiLook.groupPreviewPhoto + LiLook.groupNameGap / 2);

    Widget line(double baseline, Widget child) => Positioned(
      left: LiLook.groupPreviewLeft,
      right: GroupCardLook.previewRight,
      top: 0,
      child: Baseline(baseline: baseline, baselineType: TextBaseline.alphabetic, child: child),
    );

    final link = LiType.previewText.copyWith(fontWeight: FontWeight.w700, color: LiLook.blue);
    final words = <Widget>[
      if (excerpt.isNotEmpty)
        Text.rich(
          TextSpan(
            style: LiType.previewText,
            children: [
              for (final run in postRunsFromPlain(excerpt))
                TextSpan(text: run.text, style: run.link != null ? link : null),
            ],
          ),
          textHeightBehavior: liParagraph,
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
        ),
      if (picture != null) ...[
        if (excerpt.isNotEmpty) const SizedBox(height: LiLook.groupNameGap),
        Align(
          alignment: Alignment.centerLeft,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(GroupCardLook.previewPictureRadius),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: GroupCardLook.previewPictureMaxWidth),
              child: Image(
                image: pictureProvider(picture, pixels: screenPixels(context, GroupCardLook.previewPictureMaxWidth)),
                height: GroupCardLook.previewPicture,
                fit: BoxFit.contain,
                errorBuilder: (_, _, _) => const SizedBox(
                  width: GroupCardLook.previewPicture,
                  height: GroupCardLook.previewPicture,
                  child: ColoredBox(color: LiLook.divider),
                ),
              ),
            ),
          ),
        ),
      ] else if (file.isNotEmpty)
        Text(
          file,
          style: LiType.previewText.copyWith(color: LiLook.secondary),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
    ];
    // The "Like | Reply" row starts 4.2 dp under the words' last baseline, 8 dp under a picture.
    final belowWords = picture != null
        ? LiLook.groupNameGap
        : (words.isEmpty ? 0.0 : GroupLines.below(LiType.previewText, GroupCardLook.previewActionsGap));

    return Semantics(
      container: true,
      button: true,
      label: '${author.name}’s comment${excerpt.isEmpty ? '' : ': $excerpt'}',
      onTapHint: 'open the comments',
      child: GestureDetector(
        key: ValueKey('li-preview:$id'),
        behavior: HitTestBehavior.opaque,
        onTap: open,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: headHeight,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned(
                    left: LiLook.groupPreviewTop,
                    top: LiLook.groupPreviewTop,
                    child: FeedAvatar(photo: author.photo, initials: author.initials, size: LiLook.groupPreviewPhoto),
                  ),
                  line(
                    nameBaseline,
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Flexible(
                          child: Text(
                            author.name,
                            style: LiType.previewName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (degree != null) Text('\u00A0• $degree', style: LiType.degree, maxLines: 1),
                      ],
                    ),
                  ),
                  if (headline.isNotEmpty)
                    line(
                      headlineBaseline,
                      Text(headline, style: LiType.headline, maxLines: 1, overflow: TextOverflow.ellipsis),
                    ),
                ],
              ),
            ),
            if (words.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(left: LiLook.groupPreviewLeft, right: GroupCardLook.previewRight),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: words,
                ),
              ),
            SizedBox(height: belowWords),
            _PreviewActions(id: id, onTap: open),
          ],
        ),
      ),
    );
  }
}

/// The preview's 48 dp "Like | Reply" row: "Like" at x 56, the 1 x 16 dp #E8E8E8 rule at x 88 (8 dp after "Like",
/// further when a larger text setting widens it), "Reply" at x 97.1; each word's touch box is the row's height.
class _PreviewActions extends StatelessWidget {
  const _PreviewActions({required this.id, required this.onTap});

  final String id;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final grow = CardLook.textGrowth(context);
    final height = LiLook.groupPreviewActions * grow;
    final baseline = GroupCardLook.previewActionsBaseline * grow;
    final painter = TextPainter(
      text: TextSpan(text: 'Like', style: LiType.previewAction),
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final likeWidth = painter.width;
    painter.dispose();
    final ruleX = math.max(LiLook.groupPreviewRuleX, GroupCardLook.previewLikeLeft + likeWidth + LiLook.groupNameGap);
    final replyX = ruleX + (LiLook.groupPreviewReplyX - LiLook.groupPreviewRuleX);

    Widget word(String key, String text, double left) => Positioned(
      left: left - LiLook.groupNameGap / 2,
      top: 0,
      bottom: 0,
      child: Semantics(
        container: true,
        button: true,
        label: text,
        onTap: onTap,
        excludeSemantics: true,
        child: GestureDetector(
          key: ValueKey(key),
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: LiLook.groupNameGap / 2),
            child: Baseline(
              baseline: baseline,
              baselineType: TextBaseline.alphabetic,
              child: Text(text, style: LiType.previewAction, maxLines: 1, softWrap: false),
            ),
          ),
        ),
      ),
    );

    return SizedBox(
      height: height,
      child: Stack(
        children: [
          word('li-preview-like:$id', 'Like', GroupCardLook.previewLikeLeft),
          Positioned(
            left: ruleX,
            top: (height - GroupCardLook.previewRuleHeight) / 2,
            child: const SizedBox(
              width: LiLook.hairline,
              height: GroupCardLook.previewRuleHeight,
              child: ColoredBox(color: LiLook.divider),
            ),
          ),
          word('li-preview-reply:$id', 'Reply', replyX),
        ],
      ),
    );
  }
}
