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
import 'group_bits.dart';
import 'group_card_context.dart';
import 'group_comment_preview.dart';
import 'group_counts_line.dart';
import 'group_header.dart';
import 'group_pin_rows.dart';
import 'legacy_repost.dart' show legacyQuoteOf;
import 'post_body.dart';
import 'post_embeds.dart';
import 'post_header.dart';
import 'post_media.dart';
import 'post_panels.dart';
import 'post_poll.dart';

/// How a post card is drawn: Home's (HOME_TIMELINE.md §1.8) or a group's list's (GROUPS.md §2.3: the "★ Admin" line,
/// "+ Follow", the counts line above a labelled bar, one comment previewed, "Pinned by admin").
enum PostCardLook { home, group }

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
  const LiPostCard({
    super.key,
    required this.post,
    this.inPostPage = false,
    this.onComment,
    this.look = PostCardLook.home,
  });

  /// The item as the feed holds it (a wordless repost's original is inside it).
  final FeedPost post;

  /// Drawn on the post page: the words open in full, no line above it, no X, no panel.
  final bool inPostPage;

  /// Comment, when the screen has its own comment box (the post page); else the comments sheet opens.
  final VoidCallback? onComment;

  /// Home's card, or a group's (GROUPS.md §2.3), which needs a [GroupCardContext] above it (a group's page and its
  /// search put one there); without one it is drawn as Home's.
  final PostCardLook look;

  /// The copy to draw: the timeline's latest ([latest], which follows every reaction and save), keeping the whole
  /// words the post page read when the timeline holds only the list's excerpt of them.
  FeedPost _drawn(FeedPost? latest) => _drawnCopy(post, latest, inPostPage: inPostPage);

  @override
  Widget build(BuildContext context) {
    if (look == PostCardLook.group) {
      final group = GroupCardContext.of(context);
      assert(group != null, 'LiPostCard(look: PostCardLook.group) is drawn under a GroupCardContext (GROUPS.md §5.3).');
      if (group != null) return _GroupCard(post: post, group: group, inPostPage: inPostPage, onComment: onComment);
    }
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
        const RepostGoneBox()
      // A repost an older app build wrote as words: its original, read by the link in them (legacy_repost.dart).
      else if (legacyQuoteOf(shown) != null)
        LegacyRepostBox(key: ValueKey('li-repost-of:$id'), item: shown, now: now),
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
            // On the post page a member group's row above the card names the group (GROUPS.md §2.5).
            showPlace: !inPostPage || shown.group?.kind != FeedGroupKind.group,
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

/// [post]'s copy to draw: the timeline's [latest], keeping the whole words a post page read when the timeline holds
/// only the list's excerpt of them.
FeedPost _drawnCopy(FeedPost post, FeedPost? latest, {required bool inPostPage}) {
  if (latest == null) return post;
  if (!inPostPage || latest.hasWholeText || !post.hasWholeText) return latest;
  return latest.copyWith(bodyHtml: post.bodyHtml, body: post.body, mentions: post.mentions);
}

/// A post in a group's own list, drawn as LinkedIn's group card (GROUPS.md §2.3; LI-OUT §5, LI-MEM §10), full width
/// and white like Home's, the list's 7.6 dp gaps around it.
///
/// Top to bottom: "Pinned by admin" with the ⋮ on the group's pinned post, or the "Pin this post" strip on the post
/// [GroupCardContext.offerPinPostId] names (unless it waits for review); the head (72 dp, 64 under the pinned row:
/// "★ Admin" once for the group's owners and managers, "+ Follow", the ⋮, no X); the words on the 18.29 dp pitch;
/// Home's photos, video, document, article, certificate and poll in Home's places, 12.6 dp under the words' last
/// baseline; a repost's original in LinkedIn's bordered box; the counts line ("12" and "3 comments • 1 repost", for
/// every reader); the labelled bar (Comment greyed where the API would refuse the reader's comment, Repost where the
/// post cannot be reposted); "N impressions" under the reader's own post; and the newest comment previewed.
///
/// It sends the timeline no signals, draws no panels (a hidden, muted or reported post stays in the group's list:
/// those are the timeline's), no line above a post but a wordless repost's "`<name>` reposted this" (drawn as Home
/// draws one), and no " • in `<group>`". Every notice is the group page's toast.
class _GroupCard extends StatelessWidget {
  const _GroupCard({required this.post, required this.group, required this.inPostPage, this.onComment});

  final FeedPost post;
  final GroupCardContext group;
  final bool inPostPage;
  final VoidCallback? onComment;

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<TimelineController>();
    final item = _drawnCopy(post, controller.postById(post.id), inPostPage: inPostPage);
    final id = item.id;
    final shown = item.actionTarget;
    final now = DateTime.now();
    final pinned = item.groupPinned;
    final offerPin = !pinned && group.manager && group.offerPinPostId == id && !item.heldForGroup && !item.pending;
    void menu() => CardSheets.of(context).menu(context, item);
    final reposted = item.isWordlessRepost ? ContextLine(ContextLineKind.reposted, person: item.author) : null;

    // What follows the words: edge-to-edge media first, then the boxed blocks, as Home orders them.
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
        GroupRepostBox(key: ValueKey('li-repost-of:$id'), item: item, original: original, now: now)
      else if (shown.repostGone)
        const GroupRepostGoneBox()
      else if (legacyQuoteOf(shown) != null)
        LegacyRepostBox(key: ValueKey('li-repost-of:$id'), item: shown, now: now, group: true),
      if (shown.poll != null) PostPoll(item: item, post: shown, now: now),
    ];
    final hasWords = postWordsOf(shown).isNotEmpty;
    final after = media.isNotEmpty || boxes.isNotEmpty;
    final reply = shown.latestReply;

    return ColoredBox(
      key: ValueKey('li-card:$id'),
      color: LiLook.white,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (pinned)
            GroupPinnedRow(
              key: ValueKey('li-pinned:$id'),
              more: GroupMoreButton(key: ValueKey('li-more:$id'), height: LiLook.groupPinnedRow, onTap: menu),
            )
          else if (offerPin)
            GroupPinStrip(item: item, group: group),
          if (reposted != null)
            PostContextLine(
              line: reposted,
              itemId: id,
              more: pinned
                  ? null
                  : CornerButton(key: ValueKey('li-more:$id'), glyph: LiGlyph.more, label: 'Post options', onTap: menu),
            ),
          GroupPostHeader(
            item: item,
            post: shown,
            now: now,
            group: group,
            pinned: pinned,
            more: pinned || reposted != null
                ? null
                : GroupMoreButton(key: ValueKey('li-more:$id'), height: LiLook.groupMoreBox, onTap: menu),
          ),
          if (hasWords)
            PostBody(
              item: item,
              post: shown,
              // 12.6 dp from the last baseline to a picture or a box, 8.4 dp to the counts line or the bar.
              bottom: after ? LiLook.groupBodyToBox : LiLook.groupBodyToCounts,
              alwaysOpen: inPostPage,
              group: true,
            )
          else if (boxes.isNotEmpty && media.isEmpty)
            const SizedBox(height: LiLook.groupGuide),
          for (final (i, block) in media.indexed) ...[if (i > 0) const SizedBox(height: LiLook.photoGap), block],
          for (final (i, box) in boxes.indexed) ...[
            if (i > 0 || media.isNotEmpty) const SizedBox(height: LiLook.bodyBottomMedia),
            box,
          ],
          // The counts line sits right under a picture or a box (g09-feed-1: the link box's foot is the row's top).
          if (groupCountsShown(shown)) GroupCountsLine(item: item, post: shown),
          GroupActionBar(item: item, post: shown, onComment: onComment),
          if (controller.isOwn(shown) && shown.impressions != null)
            ImpressionsRow(key: ValueKey('li-impressions:$id'), post: shown, count: shown.impressions!),
          if (reply != null) GroupCommentPreview(item: item, reply: reply),
        ],
      ),
    );
  }
}
