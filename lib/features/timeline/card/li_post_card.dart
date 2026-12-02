import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../feed/feed_models.dart';
import '../data/timeline_models.dart';
import '../look/li_icons.dart';
import '../look/li_look.dart';
import '../timeline_controller.dart';
import 'action_bar.dart';
import 'card_bits.dart';
import 'card_sheets.dart';
import 'context_line.dart';
import 'post_body.dart';
import 'post_embeds.dart';
import 'post_header.dart';
import 'post_media.dart';
import 'post_panels.dart';
import 'post_poll.dart';

/// A post on the Home timeline, drawn as LinkedIn's Android card (HOME_TIMELINE.md §1.8, `linkedin_android_spec.md`
/// §3): full width and white, no corners or border, the feed's 4 dp gaps around it (the list's, not the card's).
///
/// Top to bottom: the line above the post when the reason it was ranked is worth saying, with the ⋮ and X at its end
/// (`<name> likes this`, "Suggested", `<name> reposted this` over a wordless repost's original, never on the reader's
/// own posts); the author's head; the words, cut at three rows with "… more"; the photos, video, document, article or
/// certificate edge to edge; a repost's original or its "no longer available" in a box; the poll; LinkedIn's bar —
/// Like, Comment, Repost, Send and the reaction faces; "N impressions" under the reader's own post. While the reader
/// has hidden it, muted its author or reported it, the panel stands in its place.
///
/// It reads the [TimelineController] and `TimelineNav` above it and acts only through them and the sheets' entry
/// points, so the card needs nothing but the post. [post] is the item as the timeline lists it; the card draws the
/// controller's latest copy of it, and a wordless repost's original ([FeedPost.actionTarget]) under the repost's line.
class LiPostCard extends StatelessWidget {
  const LiPostCard({super.key, required this.post, this.inPostPage = false, this.onComment});

  /// The item as the feed holds it (a wordless repost's original is inside it).
  final FeedPost post;

  /// Drawn on the post page: the words open in full, no line above it, no X, no panel.
  final bool inPostPage;

  /// Comment, when the screen has its own comment box (the post page); else the comments sheet opens.
  final VoidCallback? onComment;

  /// The copy to draw: the timeline's latest ([latest], which follows every reaction and save), keeping the whole
  /// words the post page read when the timeline holds only the list's excerpt of them.
  FeedPost _drawn(FeedPost? latest) {
    if (latest == null) return post;
    if (!inPostPage || latest.hasWholeText || !post.hasWholeText) return latest;
    return latest.copyWith(bodyHtml: post.bodyHtml, body: post.body, mentions: post.mentions);
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<TimelineController>();
    final item = _drawn(controller.postById(post.id));
    final id = item.id;
    if (!inPostPage) {
      final panel = controller.panelOf(item);
      if (panel != null) return PostPanelView(item: item, panel: panel);
    }

    final shown = item.actionTarget;
    final now = DateTime.now();
    final own = controller.isOwn(item);
    final line = inPostPage ? null : contextLineOf(item, viewerId: controller.viewerId);
    final more = CornerButton(
      key: ValueKey('li-more:$id'),
      glyph: LiGlyph.more,
      label: 'View more options',
      onTap: () => CardSheets.of(context).menu(context, item),
    );
    final hide = own || inPostPage
        ? null
        : CornerButton(
            key: ValueKey('li-hide:$id'),
            glyph: LiGlyph.close,
            label: 'Hide Post',
            onTap: () async {
              final failed = await controller.hide(item);
              if (context.mounted) showCardMessage(context, failed);
            },
          );

    // What follows the words: edge-to-edge media first, then the boxed blocks, as the website orders them.
    final media = <Widget>[
      if (shown.images.isNotEmpty)
        PostPhotos(
          itemId: id,
          images: shown.images,
          alts: shown.imageAlts,
          onOpen: (index) => CardSheets.of(context).photos(context, item, index),
        ),
      for (final (i, url) in shown.videos.indexed)
        PostVideoTile(key: ValueKey(i == 0 ? 'li-video:$id' : 'li-video:$id:$i'), url: url),
      if (shown.file case final file?) PostFileStrip(key: ValueKey('li-file:$id'), file: file),
      if (shown.article case final article?) PostArticleEmbed(key: ValueKey('li-article:$id'), article: article),
      if (shown.achievement case final achievement?) PostAchievement(achievement: achievement),
    ];
    final boxes = <Widget>[
      if (shown.repostOf case final original?)
        RepostedBox(key: ValueKey('li-repost-of:$id'), original: original, now: now)
      else if (shown.repostGone)
        const RepostGoneBox(),
      if (shown.poll != null) PostPoll(item: item, post: shown, now: now),
    ];
    final hasWords = postWordsOf(shown).isNotEmpty;
    final after = media.isNotEmpty || boxes.isNotEmpty;

    return ColoredBox(
      key: ValueKey('li-card:$id'),
      color: LiLook.white,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (line != null) PostContextLine(line: line, itemId: id, more: more, hide: hide),
          PostHeader(
            item: item,
            post: shown,
            now: now,
            more: line == null ? more : null,
            hide: line == null ? hide : null,
          ),
          if (hasWords)
            PostBody(
              item: item,
              post: shown,
              // 8 dp before a picture or a box, 4 dp before the bar (spec §3.3).
              bottom: after ? LiLook.bodyBottomMedia : LiLook.bodyBottomBar,
              alwaysOpen: inPostPage,
            )
          else if (after)
            SizedBox(height: media.isNotEmpty ? LiLook.bodyTop : LiLook.bodyBottomMedia),
          for (final (i, block) in media.indexed) ...[if (i > 0) const SizedBox(height: LiLook.photoGap), block],
          for (final (i, box) in boxes.indexed) ...[
            if (i > 0 || media.isNotEmpty) const SizedBox(height: LiLook.bodyBottomMedia),
            box,
          ],
          // The bar sits right under a picture (spec §3.4), 8 dp under a box.
          if (boxes.isNotEmpty) const SizedBox(height: LiLook.bodyBottomMedia),
          PostActionBar(item: item, post: shown, onComment: onComment),
          if (controller.isOwn(shown) && shown.impressions != null)
            ImpressionsRow(key: ValueKey('li-impressions:$id'), post: shown, count: shown.impressions!),
        ],
      ),
    );
  }
}
