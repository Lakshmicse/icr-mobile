import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../feed/feed_models.dart';
import '../../feed/widgets/feed_avatar.dart';
import '../data/timeline_models.dart' show postAge;
import '../look/li_icons.dart';
import '../look/li_look.dart';
import '../post/timeline_post_screen.dart' show openTimelinePostBySlug;
import '../timeline_controller.dart';
import '../timeline_nav.dart';
import 'card_look.dart';
import 'clamped_words.dart';
import 'group_bits.dart';
import 'group_header.dart' show GroupThirdLine;
import 'post_media.dart';
import 'post_text.dart';

/// A box inside a card (a repost's original, a gone repost, a poll): 12 dp in from each side, a 1 dp #E8E8E8 line
/// with 8 dp corners, as the website frames them (web_behaviour.md §6.8).
BoxDecoration get _boxed => BoxDecoration(
  border: Border.all(color: LiLook.divider, width: LiLook.hairline),
  borderRadius: BorderRadius.circular(8),
);

/// A post's document (web_behaviour.md §6.6, in LinkedIn's type): an edge-to-edge strip on #F2F2F2, a 40 x 48 dp badge
/// in the file type's colour holding its extension, the file's name (14 sp, 600, two lines) and "PDF · 1.2 MB". It
/// opens the file.
class PostFileStrip extends StatelessWidget {
  const PostFileStrip({super.key, required this.file});

  final FeedFile file;

  /// The website's badge colours: PDF red, Word blue, Excel green, anything else slate.
  static Color badgeColour(String extension) => switch (extension) {
    'PDF' => const Color(0xFFC0392B),
    'DOC' || 'DOCX' => const Color(0xFF2B579A),
    'XLS' || 'XLSX' => const Color(0xFF217346),
    _ => const Color(0xFF5E6B7A),
  };

  @override
  Widget build(BuildContext context) {
    final extension = file.extension;
    final size = file.sizeLabel;
    final meta = [if (extension.isNotEmpty) extension, ?size].join(' · ');
    final url = file.url;
    return Semantics(
      container: true,
      button: url != null,
      label: 'Open ${file.name}',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: url == null ? null : () => context.read<TimelineNav>().openLink(context, url),
        child: ColoredBox(
          color: LiLook.fieldFill,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: LiLook.side, vertical: 10),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 48,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: badgeColour(extension),
                    borderRadius: BorderRadius.circular(LiLook.logoRadius),
                  ),
                  child: Text(
                    extension.isEmpty ? 'FILE' : extension,
                    style: LiType.cta.copyWith(color: LiLook.white, fontWeight: FontWeight.w700),
                    maxLines: 1,
                    overflow: TextOverflow.clip,
                  ),
                ),
                const SizedBox(width: LiLook.side),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        file.fileName?.trim().isNotEmpty == true ? file.name : 'Document',
                        style: LiType.bodyTitle,
                        textHeightBehavior: liParagraph,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (meta.isNotEmpty) Text(meta, style: LiType.headline, maxLines: 1),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The member's article a post announces (web_behaviour.md §6.7): the cover edge to edge at 1.91:1, then on #F2F2F2
/// its title (14 sp, 600), its opening (two lines) and "Article · N min read". It opens the article.
class PostArticleEmbed extends StatelessWidget {
  const PostArticleEmbed({super.key, required this.article});

  final FeedArticle article;

  @override
  Widget build(BuildContext context) {
    final cover = article.cover;
    final excerpt = article.excerpt.trim();
    return Semantics(
      container: true,
      button: true,
      label: 'Article: ${article.title}',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => context.read<TimelineNav>().openPath(context, article.sitePath),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (cover != null)
              AspectRatio(
                aspectRatio: 1200 / 628,
                child: Image(
                  image: pictureProvider(cover, pixels: screenWidthPixels(context)),
                  fit: BoxFit.cover,
                  errorBuilder: _blank,
                ),
              ),
            ColoredBox(
              color: LiLook.fieldFill,
              child: Padding(
                padding: const EdgeInsets.all(LiLook.side),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      article.title,
                      style: LiType.bodyTitle,
                      textHeightBehavior: liParagraph,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (excerpt.isNotEmpty)
                      Text(
                        excerpt,
                        style: LiType.bodyMore,
                        textHeightBehavior: liParagraph,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    const SizedBox(height: 6),
                    Text('Article · ${article.readMinutes} min read', style: LiType.headline, maxLines: 1),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Widget _blank(BuildContext context, Object error, StackTrace? stack) => const ColoredBox(color: LiLook.divider);

/// A celebration's certificate (web_behaviour.md §6.3, in LinkedIn's type): its picture edge to edge, then
/// "Celebrating a new certification", its title, "Verified by ICR" (or "No longer verified"), who issued it and when,
/// whom to, and "View certificate", which opens the page that checks it.
class PostAchievement extends StatelessWidget {
  const PostAchievement({super.key, required this.achievement});

  final FeedAchievement achievement;

  static const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

  @override
  Widget build(BuildContext context) {
    final a = achievement;
    final image = a.image;
    final issued = a.issuedAt;
    final when = issued == null ? null : '${_months[issued.month - 1]} ${issued.year}';
    final issuer = a.issuedByIcr ? 'ICR' : a.issuer;
    final by = [?issuer, ?when].join(' · ');
    final verify = a.verifyPath;
    void open() {
      if (verify != null) context.read<TimelineNav>().openPath(context, verify);
    }

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: verify == null ? null : open,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (image != null)
            AspectRatio(
              aspectRatio: 1200 / 627,
              child: Image(
                image: pictureProvider(image, pixels: screenWidthPixels(context)),
                fit: BoxFit.cover,
                errorBuilder: _blank,
              ),
            ),
          ColoredBox(
            color: LiLook.fieldFill,
            child: Padding(
              padding: const EdgeInsets.all(LiLook.side),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Celebrating a new certification', style: LiType.headline),
                  const SizedBox(height: 4),
                  Text(a.title, style: LiType.bodyTitle, textHeightBehavior: liParagraph),
                  const SizedBox(height: 4),
                  Text(
                    a.valid ? 'Verified by ICR' : 'No longer verified',
                    style: LiType.cta.copyWith(color: a.valid ? LiLook.green : LiLook.secondary),
                  ),
                  if (by.isNotEmpty) Text(by, style: LiType.headline),
                  if (a.holderName?.trim().isNotEmpty == true)
                    Text('Issued to ${a.holderName}', style: LiType.headline),
                  if (verify != null) ...[
                    const SizedBox(height: 6),
                    Semantics(button: true, child: Text('View certificate', style: LiType.pill)),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The post a repost with words carries, boxed under the reposter's words (web_behaviour.md §6.8): its author's
/// 32 dp photo, name, headline and age, a discussion's title, its opening (three lines), and its first picture or
/// video. The box opens the original: its post page, or the discussion page for another kind.
class RepostedBox extends StatelessWidget {
  const RepostedBox({super.key, required this.original, required this.now});

  final RepostedPost original;
  final DateTime now;

  /// The original's picture is no taller than this inside the box (the website's 360 px).
  static const maxPicture = 360.0;

  @override
  Widget build(BuildContext context) {
    final o = original;
    final author = o.author;
    final headline = author.headline?.trim() ?? '';
    final excerpt = o.excerpt.trim();
    final picture = o.firstImage;
    final video = o.firstVideo;
    final article = o.article;
    final more = o.images.length - 1;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: LiLook.side),
      child: Semantics(
        container: true,
        button: true,
        label: 'Reposted from ${author.name}',
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => openTimelinePostBySlug(context, o.slug),
          child: Container(
            decoration: _boxed,
            clipBehavior: Clip.antiAlias,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.all(LiLook.side),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          FeedAvatar(
                            photo: author.photo,
                            initials: author.initials,
                            size: LiLook.commentPhoto,
                            label: author.name,
                          ),
                          const SizedBox(width: LiLook.avatarGap),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  author.name,
                                  style: LiType.commentName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                if (headline.isNotEmpty)
                                  Text(
                                    headline,
                                    style: LiType.commentHeadline,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                Text(postAge(o.createdAt, now), style: LiType.commentMeta),
                              ],
                            ),
                          ),
                        ],
                      ),
                      if (o.hasTitle && o.title.trim().isNotEmpty) ...[
                        const SizedBox(height: LiLook.avatarGap),
                        Text(o.title.trim(), style: LiType.bodyTitle, textHeightBehavior: liParagraph),
                      ],
                      if (excerpt.isNotEmpty) ...[
                        SizedBox(height: o.hasTitle ? 2 : LiLook.avatarGap),
                        Text(
                          excerpt,
                          // A post's own words in the primary ink; a discussion's opening in the secondary.
                          style: o.kind == ThreadKind.post ? LiType.body : LiType.bodyMore,
                          textHeightBehavior: liParagraph,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ],
                  ),
                ),
                if (picture != null)
                  Stack(
                    children: [
                      SinglePhoto(
                        picture: picture,
                        maxHeight: maxPicture,
                        pixels: screenWidthPixels(context),
                        tile: Image(
                          image: pictureProvider(picture, pixels: screenWidthPixels(context)),
                          fit: BoxFit.cover,
                          errorBuilder: _blank,
                        ),
                      ),
                      if (more > 0)
                        Positioned(
                          right: LiLook.side,
                          bottom: LiLook.side,
                          child: DecoratedBox(
                            decoration: BoxDecoration(color: LiLook.scrim, borderRadius: BorderRadius.circular(999)),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                              child: Text('+$more', style: LiType.cta.copyWith(color: LiLook.white)),
                            ),
                          ),
                        ),
                    ],
                  )
                else if (video != null)
                  // The video's first frame, as on the card's own tile; the box opens the original.
                  AspectRatio(
                    aspectRatio: 16 / 9,
                    child: VideoStill(url: video),
                  )
                else if (article != null)
                  DecoratedBox(
                    decoration: const BoxDecoration(
                      border: Border(
                        top: BorderSide(color: LiLook.divider, width: LiLook.hairline),
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(LiLook.side),
                      child: Text(
                        article.title,
                        style: LiType.bodyTitle,
                        textHeightBehavior: liParagraph,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The frame of a repost's box on a group's card (LI-MEM §10.7): a 1 dp #E8E8E8 line drawn over what it holds, so
/// it runs down a picture's sides, with 7.5 dp outer corners (7 dp on the stroke's centre line), 11.8 dp in from each
/// edge (x 11.8-399.6 on the reference phone).
const _groupBoxFrame = BoxDecoration(
  border: Border.fromBorderSide(BorderSide(color: LiLook.divider, width: LiLook.hairline)),
  borderRadius: BorderRadius.all(Radius.circular(LiLook.groupLinkBoxRadius)),
);

/// A repost with words on a group's card (GROUPS.md §2.3.4; LI-MEM §10.7): the original in [_groupBoxFrame]. Its head
/// (67.4 dp): the author's 40 dp photo 8 dp in from the box's top and left, then at 56 dp in their name in 16 sp 700
/// #404040 with " • 3rd+" in 12 sp 400 #666666 on its baseline (14.9 dp under the photo's top), the headline in 12 sp
/// 400 #666666 (31.6) and "3mo • " with a 9.1 dp globe (48.0; 31.6 when there is no headline, the head keeping its
/// height); "+ Follow" at the box's top right (91.8 x 37.7 dp, the word ending 12.2 dp inside it) while the reader
/// does not follow them ([RepostedPost.showFollow]); no ⋮. Then the original's words 8 dp in, 14 sp 400 #1A1A1A on the
/// 18.29 dp pitch, their first baseline 82.7 dp under the box's top, three rows and "… more" in #666666; then 12.6 dp
/// under their last baseline its picture across the box's inside at its own shape (no taller than
/// [RepostedBox.maxPicture]), the frame running down its sides, or its video or article as Home's box draws them. The
/// box opens the original.
class GroupRepostBox extends StatelessWidget {
  const GroupRepostBox({super.key, required this.item, required this.original, required this.now});

  /// The reposting post as the list holds it (its id keys the box's "+ Follow").
  final FeedPost item;
  final RepostedPost original;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<TimelineController>();
    final o = original;
    final author = o.author;
    final degree = controller.degreeLabelOf(author.id);
    final headline = author.headline?.trim() ?? '';
    final excerpt = o.excerpt.trim();
    final title = o.hasTitle ? o.title.trim() : '';
    final runs = [
      if (title.isNotEmpty) PostRun(title, title: true),
      if (title.isNotEmpty && excerpt.isNotEmpty) const PostRun('\n'),
      ...postRunsFromPlain(excerpt),
    ];
    final picture = o.firstImage;
    final video = o.firstVideo;
    final article = o.article;
    final more = o.images.length - 1;
    final follow = o.showFollow && author.id != controller.viewerId;
    final grow = CardLook.textGrowth(context);
    final inset = GroupCardLook.repostInset;
    final textRight = follow ? LiLook.groupFollowBoxWidth + LiLook.groupNameGap : inset;
    final globeSize = GroupThirdLine.globeSize;
    // An author with no headline has the age in the headline's place, as the post's own head does; the head keeps its
    // height.
    final third = headline.isEmpty ? LiLook.groupHeadlineBaseline : LiLook.groupThirdBaseline;

    Widget line(double baseline, Widget child) => Positioned(
      left: GroupCardLook.repostTextLeft,
      right: textRight,
      top: inset,
      child: Baseline(baseline: baseline * grow, baselineType: TextBaseline.alphabetic, child: child),
    );

    final head = SizedBox(
      height: math.max(GroupCardLook.repostHead, inset + LiLook.groupThirdBaseline * grow + inset),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: inset,
            top: inset,
            child: FeedAvatar(
              photo: author.photo,
              initials: author.initials,
              size: GroupCardLook.repostPhoto,
              label: author.name,
            ),
          ),
          line(
            LiLook.groupNameBaseline,
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Flexible(
                  child: Text(author.name, style: LiType.groupAuthor, maxLines: 1, overflow: TextOverflow.ellipsis),
                ),
                if (degree != null) Text('\u00A0• $degree', style: LiType.degree, maxLines: 1),
              ],
            ),
          ),
          if (headline.isNotEmpty)
            line(
              LiLook.groupHeadlineBaseline,
              LayoutBuilder(
                builder: (context, box) => Text(
                  wordCut(headline, LiType.headline, box.maxWidth, MediaQuery.textScalerOf(context)),
                  style: LiType.headline,
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.clip,
                ),
              ),
            ),
          Positioned(
            left: GroupCardLook.repostTextLeft,
            right: textRight,
            top: inset,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Baseline(
                  baseline: third * grow,
                  baselineType: TextBaseline.alphabetic,
                  child: Text('${postAge(o.createdAt, now)} • ', style: LiType.time, maxLines: 1, softWrap: false),
                ),
                Padding(
                  padding: EdgeInsets.only(
                    top: math.max(0, third * grow - GroupThirdLine.glyphAboveBaseline - globeSize / 2),
                  ),
                  child: LiIcon(
                    LiGlyph.globe,
                    size: globeSize,
                    color: LiLook.secondary,
                    stroke: GroupThirdLine.globeStroke,
                  ),
                ),
              ],
            ),
          ),
          if (follow)
            Positioned(
              right: 0,
              top: 0,
              child: GroupFollowButton(
                key: ValueKey('li-repost-follow:${item.id}'),
                name: author.name,
                height: GroupCardLook.repostFollowHeight,
                onTap: () async {
                  final place = groupNoticePlace(context);
                  final failed = await controller.setFollowing(author, true);
                  if (place != null && place.mounted) groupNotice(place, failed);
                },
              ),
            ),
        ],
      ),
    );

    final media = picture != null
        ? Stack(
            children: [
              SinglePhoto(
                picture: picture,
                maxHeight: RepostedBox.maxPicture,
                pixels: screenWidthPixels(context),
                tile: Image(
                  image: pictureProvider(picture, pixels: screenWidthPixels(context)),
                  fit: BoxFit.cover,
                  errorBuilder: _blank,
                ),
              ),
              if (more > 0)
                Positioned(
                  right: LiLook.side,
                  bottom: LiLook.side,
                  child: DecoratedBox(
                    decoration: BoxDecoration(color: LiLook.scrim, borderRadius: BorderRadius.circular(999)),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      child: Text('+$more', style: LiType.cta.copyWith(color: LiLook.white)),
                    ),
                  ),
                ),
            ],
          )
        : video != null
        ? AspectRatio(
            aspectRatio: 16 / 9,
            child: VideoStill(url: video),
          )
        : article != null
        ? DecoratedBox(
            decoration: const BoxDecoration(
              border: Border(
                top: BorderSide(color: LiLook.divider, width: LiLook.hairline),
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.all(LiLook.side),
              child: Text(
                article.title,
                style: LiType.bodyTitle,
                textHeightBehavior: liParagraph,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          )
        : null;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: GroupCardLook.repostSide),
      child: Semantics(
        container: true,
        button: true,
        label: 'Reposted from ${author.name}',
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => openTimelinePostBySlug(context, o.slug),
          child: Container(
            foregroundDecoration: _groupBoxFrame,
            clipBehavior: Clip.antiAlias,
            decoration: const BoxDecoration(
              color: LiLook.white,
              borderRadius: BorderRadius.all(Radius.circular(LiLook.groupLinkBoxRadius)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                head,
                if (runs.isNotEmpty)
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      inset,
                      GroupLines.above(LiType.groupBody, GroupCardLook.repostWordsBaseline - GroupCardLook.repostHead),
                      inset,
                      GroupLines.below(LiType.groupBody, LiLook.groupBodyToBox),
                    ),
                    child: ClampedWords(runs: runs, style: LiWordsStyle.group, incomplete: excerpt.endsWith('…')),
                  ),
                ?media,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A repost with words whose original was removed or is no longer public, on a group's card: Home's sentence in the
/// group box's frame ([GroupRepostBox]).
class GroupRepostGoneBox extends StatelessWidget {
  const GroupRepostGoneBox({super.key});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: GroupCardLook.repostSide),
    child: Container(
      decoration: _groupBoxFrame,
      padding: const EdgeInsets.all(LiLook.groupSide),
      child: Text(RepostGoneBox.words, style: LiType.bodyMore, textHeightBehavior: liParagraph),
    ),
  );
}

/// A repost whose original was removed or is no longer public (web_behaviour.md §6.8).
class RepostGoneBox extends StatelessWidget {
  const RepostGoneBox({super.key});

  static const words = 'The post this shared is no longer available.';

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: LiLook.side),
      child: Container(
        decoration: _boxed,
        padding: const EdgeInsets.all(LiLook.side),
        child: Text(words, style: LiType.bodyMore, textHeightBehavior: liParagraph),
      ),
    );
  }
}

/// The original a repost from an older app build quotes in its words (legacy_repost.dart), boxed as the API's reposts
/// box theirs (owner, 29 Dec 2026): [RepostedBox], or [GroupRepostBox] on a group's card, once it is read;
/// [RepostGoneBox] when it is gone; while it is read, an empty frame of the box's look. The read starts when the box
/// is first built ([TimelineController.readLegacyRepost]) and happens once per repost.
class LegacyRepostBox extends StatefulWidget {
  const LegacyRepostBox({super.key, required this.item, required this.now, this.group = false});

  /// The repost.
  final FeedPost item;
  final DateTime now;

  /// On a group's card: the group's box and frame.
  final bool group;

  @override
  State<LegacyRepostBox> createState() => _LegacyRepostBoxState();
}

class _LegacyRepostBoxState extends State<LegacyRepostBox> {
  @override
  void initState() {
    super.initState();
    _read();
  }

  @override
  void didUpdateWidget(LegacyRepostBox old) {
    super.didUpdateWidget(old);
    if (old.item.id != widget.item.id) _read();
  }

  void _read() => unawaited(context.read<TimelineController>().readLegacyRepost(widget.item));

  @override
  Widget build(BuildContext context) {
    final read = context.watch<TimelineController>().legacyRepostOf(widget.item);
    final original = read?.original;
    if (original != null) {
      return widget.group
          ? GroupRepostBox(item: widget.item, original: original, now: widget.now)
          : RepostedBox(original: original, now: widget.now);
    }
    if (read != null) return widget.group ? const GroupRepostGoneBox() : const RepostGoneBox();
    return _RepostWaiting(group: widget.group);
  }
}

/// The box a repost's original fills once read: its frame, a blank photo and two blank lines.
class _RepostWaiting extends StatelessWidget {
  const _RepostWaiting({required this.group});

  final bool group;

  @override
  Widget build(BuildContext context) {
    Widget line(double share, double height) => FractionallySizedBox(
      widthFactor: share,
      alignment: AlignmentDirectional.centerStart,
      child: Container(
        height: height,
        decoration: BoxDecoration(color: LiLook.divider, borderRadius: BorderRadius.circular(height / 2)),
      ),
    );
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: group ? GroupCardLook.repostSide : LiLook.side),
      child: Semantics(
        label: 'Loading the post this shared',
        child: Container(
          key: const ValueKey('li-repost-waiting'),
          decoration: group ? _groupBoxFrame : _boxed,
          padding: EdgeInsets.all(group ? LiLook.groupSide : LiLook.side),
          child: Row(
            children: [
              Container(
                width: LiLook.commentPhoto,
                height: LiLook.commentPhoto,
                decoration: const BoxDecoration(color: LiLook.divider, shape: BoxShape.circle),
              ),
              const SizedBox(width: LiLook.avatarGap),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [line(.5, 10), const SizedBox(height: 8), line(.8, 8)],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
