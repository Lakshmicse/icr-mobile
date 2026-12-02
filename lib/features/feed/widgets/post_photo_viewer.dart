import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/util/time_ago.dart';
import '../../forum/mentions/mention_widgets.dart';
import '../../forum/widgets/forum_bits.dart' show ForumPicture;
import '../../timeline/card/clamped_words.dart';
import '../../timeline/card/post_body.dart' show postWordsOf;
import '../../timeline/card/post_text.dart';
import '../../timeline/data/timeline_models.dart' show groupedNumber;
import '../../timeline/look/li_icons.dart';
import '../../timeline/look/li_look.dart';
import '../../timeline/look/reaction_art.dart';
import '../feed_models.dart';
import '../feed_styles.dart';
import 'feed_avatar.dart';

/// What the photo viewer reads and does, handed over by the screen that opens it (the timeline's card through
/// `openTimelinePhotos`, or any other screen). Every action gets a context inside the viewer, so a sheet or a message
/// it shows lands over the photos.
class PhotoViewerHost {
  const PhotoViewerHost({
    required this.listenable,
    required this.post,
    required this.onLike,
    required this.onComments,
    required this.onShare,
    this.onRepost,
    this.onPickReaction,
    this.onMore,
    this.onFollow,
    this.onOpenAuthor,
    this.onOpenMention,
    this.now,
  });

  /// Tells the viewer the post changed (a like landed, a comment was counted).
  final Listenable listenable;

  /// The post as it is now; null once it has gone.
  final FeedPost? Function() post;

  final void Function(BuildContext viewer) onLike;

  /// Holding Like: gets the button's place on screen, for the reactions.
  final void Function(BuildContext viewer, Rect anchor)? onPickReaction;
  final void Function(BuildContext viewer) onComments;

  /// Repost; absent for a post that may not be reposted (no Repost is drawn).
  final void Function(BuildContext viewer)? onRepost;

  /// Send.
  final void Function(BuildContext viewer) onShare;

  /// The three dots: the post's own menu.
  final void Function(BuildContext viewer)? onMore;

  /// "Follow" beside the name, for someone the reader does not follow. The timeline passes none (LinkedIn's viewer
  /// has no Follow; it is in the menu).
  final void Function(BuildContext viewer)? onFollow;

  /// The author's photo and name. Like every action it gets the viewer's own context: the screen that opened the
  /// viewer may have gone since (its card left the list), and a profile cannot be pushed from there.
  final void Function(BuildContext viewer)? onOpenAuthor;

  /// A member tagged in the words: gets their id.
  final void Function(BuildContext viewer, String memberId)? onOpenMention;

  /// The clock the age reads against (a golden pins it).
  final DateTime? now;
}

/// The viewer's own colours: LinkedIn's photo page (spec §6.1), whatever the app's theme.
abstract final class PhotoViewerLook {
  static const page = LiLook.viewer;
  static const panel = LiLook.viewerRampBottom;
  static const ink = LiLook.white;
  static const soft = LiLook.viewerBack;
  static const follow = Color(0xFF71B7FB);
  static const shadow = [Shadow(color: Color(0x99000000), blurRadius: 6)];

  /// The rail's buttons (photo-viewer.xml): 64 dp wide; a 32 dp glyph 4.2 dp from the top with its 16.4 dp count
  /// 4.2 dp under it (61 dp in all), or alone in 48 dp (Send). The rail ends 28.6 dp above the line of words, which
  /// is 48 dp tall at the foot.
  static const rail = 64.0;
  static const railGlyph = 32.0;
  static const railPad = 4.2;
  static const railCount = 16.4;
  static const railBottom = 48 + 28.6;

  /// The foot: the author's 40 dp photo 16 dp in, the words' row 48 dp tall under it, 5.4 dp apart (their name sits
  /// 41.9 dp above that row, photo-viewer.xml), the three dots 64.4 x 48.4 dp ending 16 dp above the foot.
  static const caption = 48.0;
  static const captionGap = 5.4;
  static const more = Size(64.4, 48.4);

  /// The words over the dark page: 14 sp white, "more" in the back arrow's grey, links in LinkedIn's light blue.
  static final words = LiWordsStyle(
    plain: LiType.body.copyWith(color: ink),
    bold: LiType.bodyBold.copyWith(color: ink),
    title: LiType.bodyTitle.copyWith(color: ink),
    link: LiType.bodyLink.copyWith(color: follow),
    more: LiType.bodyMore.copyWith(color: soft),
  );
}

/// Opens a post's photos full screen. [initial] is the photo shown first.
Future<void> showPostPhotoViewer(BuildContext context, {required PhotoViewerHost host, int initial = 0}) {
  return Navigator.of(context).push<void>(
    MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (_) => PostPhotoViewer(host: host, initial: initial),
    ),
  );
}

/// A post's photos full screen, as LinkedIn's Android shows them (spec §6.1): a black page with the photos fitted to
/// its width to swipe through (dots count them), the back arrow at the top left in light grey, Like, Comment, Repost
/// and Send down the right edge as white outlines with their counts under them, and at the foot, on a dark ramp, the
/// author (40 dp photo, name 16 sp 600) and their headline, then one line of the words ending "… more" with the three
/// dots beside it. "… more" (or a tap on the line) opens the words whole in a sheet over the photos.
class PostPhotoViewer extends StatefulWidget {
  const PostPhotoViewer({super.key, required this.host, this.initial = 0});

  final PhotoViewerHost host;
  final int initial;

  @override
  State<PostPhotoViewer> createState() => _PostPhotoViewerState();
}

class _PostPhotoViewerState extends State<PostPhotoViewer> {
  late final PageController _pages = PageController(initialPage: widget.initial);
  late int _index = widget.initial;

  /// The post as last read: drawn while it is gone for a moment (the feed reading again).
  FeedPost? _last;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  static String? _count(int? n) => n == null || n <= 0 ? null : groupedNumber(n);

  @override
  Widget build(BuildContext context) {
    final host = widget.host;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: PhotoViewerLook.panel,
        systemNavigationBarIconBrightness: Brightness.light,
      ),
      child: Scaffold(
        backgroundColor: PhotoViewerLook.page,
        body: Builder(
          builder: (viewer) => ListenableBuilder(
            listenable: host.listenable,
            builder: (context, _) {
              final post = _last = host.post() ?? _last;
              return Stack(
                children: [
                  Column(
                    children: [
                      Expanded(child: _photos(viewer, post)),
                      if (post != null) _Panel(host: host, post: post, viewer: viewer),
                    ],
                  ),
                  if (post != null)
                    Positioned(
                      right: 0,
                      bottom: MediaQuery.paddingOf(context).bottom + PhotoViewerLook.railBottom,
                      child: _rail(viewer, post),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _photos(BuildContext viewer, FeedPost? post) {
    final photos = post?.images ?? const <FeedPicture>[];
    final at = photos.isEmpty ? 0 : _index.clamp(0, photos.length - 1);
    return Stack(
      children: [
        if (photos.isNotEmpty)
          Positioned.fill(
            child: PageView.builder(
              key: const ValueKey('viewer-pages'),
              controller: _pages,
              itemCount: photos.length,
              onPageChanged: (i) => setState(() => _index = i),
              itemBuilder: (_, i) => InteractiveViewer(
                maxScale: 5,
                child: SizedBox.expand(
                  child: ForumPicture(key: ValueKey('viewer-photo:$i'), picture: photos[i], fit: BoxFit.contain),
                ),
              ),
            ),
          ),
        // The back arrow: a 48.4 dp box 8 dp in, under the status bar, its glyph in LinkedIn's light grey.
        Positioned(
          top: 0,
          left: 8,
          child: SafeArea(
            bottom: false,
            child: Semantics(
              button: true,
              label: 'Back',
              excludeSemantics: true,
              child: InkResponse(
                key: const ValueKey('viewer-back'),
                onTap: () => Navigator.of(context).maybePop(),
                radius: 24,
                child: const SizedBox.square(
                  dimension: LiLook.panelRow,
                  child: Center(child: LiIcon(LiGlyph.back, color: PhotoViewerLook.soft)),
                ),
              ),
            ),
          ),
        ),
        if (photos.length > 1)
          Positioned(
            left: 0,
            right: 0,
            bottom: 10,
            child: IgnorePointer(
              child: _Dots(count: photos.length, index: at),
            ),
          ),
      ],
    );
  }

  /// Like, Comment, Repost and Send down the right edge (spec §6.1).
  Widget _rail(BuildContext viewer, FeedPost post) {
    final host = widget.host;
    final mine = post.myReaction;
    final onRepost = host.onRepost;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _RailAction(
          key: const ValueKey('viewer-like'),
          glyph: mine == null
              ? null
              : ReactionBadge(key: const ValueKey('viewer-my-reaction'), kind: mine, size: PhotoViewerLook.railGlyph),
          icon: LiGlyph.like,
          count: _count(post.reactions),
          label: mine != null ? 'Unlike' : 'Like',
          onTap: () => host.onLike(viewer),
          onHold: host.onPickReaction == null ? null : (rect) => host.onPickReaction!(viewer, rect),
        ),
        _RailAction(
          key: const ValueKey('viewer-comments'),
          icon: LiGlyph.comment,
          count: _count(post.comments),
          label: 'Comment',
          onTap: () => host.onComments(viewer),
        ),
        if (onRepost != null)
          _RailAction(
            key: const ValueKey('viewer-repost'),
            icon: LiGlyph.repost,
            count: _count(post.shares),
            label: 'Repost',
            onTap: () => onRepost(viewer),
          ),
        _RailAction(
          key: const ValueKey('viewer-share'),
          icon: LiGlyph.send,
          label: 'Send',
          onTap: () => host.onShare(viewer),
        ),
      ],
    );
  }
}

/// One dot a photo, the one shown drawn as a longer pill.
class _Dots extends StatelessWidget {
  const _Dots({required this.count, required this.index});

  final int count;
  final int index;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Photo ${index + 1} of $count',
      child: Row(
        key: const ValueKey('viewer-dots'),
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (var i = 0; i < count; i++)
            AnimatedContainer(
              key: ValueKey('viewer-dot:$i'),
              duration: const Duration(milliseconds: 160),
              margin: const EdgeInsets.symmetric(horizontal: 3),
              width: i == index ? 20 : 7,
              height: 7,
              decoration: BoxDecoration(
                color: i == index ? PhotoViewerLook.ink : const Color(0x80FFFFFF),
                borderRadius: BorderRadius.circular(4),
                boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 3)],
              ),
            ),
        ],
      ),
    );
  }
}

/// A button of the right rail: a 64 dp column with its white 32 dp outline glyph (or the reader's reaction, as its
/// face) and the count under it in 14 sp white (spec §6.1).
class _RailAction extends StatelessWidget {
  const _RailAction({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.count,
    this.glyph,
    this.onHold,
  });

  final LiGlyph icon;

  /// Drawn in place of [icon]: the reader's own reaction, as its face.
  final Widget? glyph;
  final String label;
  final String? count;
  final VoidCallback onTap;

  /// Holding the button: gets its place on screen.
  final ValueChanged<Rect>? onHold;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: count == null ? label : '$label, $count',
      excludeSemantics: true,
      child: InkResponse(
        onTap: onTap,
        onLongPress: onHold == null
            ? null
            : () {
                final box = context.findRenderObject() as RenderBox?;
                if (box == null || !box.hasSize) return;
                onHold!(box.localToGlobal(Offset.zero) & box.size);
              },
        radius: 30,
        child: SizedBox(
          width: PhotoViewerLook.rail,
          height: count == null ? 48 : 61,
          child: Column(
            children: [
              SizedBox(height: count == null ? 8 : PhotoViewerLook.railPad),
              glyph ?? LiIcon(icon, size: PhotoViewerLook.railGlyph, color: PhotoViewerLook.ink, stroke: 2),
              if (count != null) ...[
                const SizedBox(height: PhotoViewerLook.railPad),
                SizedBox(
                  height: PhotoViewerLook.railCount,
                  child: Text(
                    count!,
                    style: LiType.actionCount.copyWith(color: PhotoViewerLook.ink, shadows: PhotoViewerLook.shadow),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Under the photo, on LinkedIn's dark ramp: the author and their headline, then one line of the post's words with
/// "… more" and the three dots beside it.
class _Panel extends StatelessWidget {
  const _Panel({required this.host, required this.post, required this.viewer});

  final PhotoViewerHost host;
  final FeedPost post;
  final BuildContext viewer;

  void _openWords() {
    final mention = host.onOpenMention;
    showPostTextSheet(
      viewer,
      post: post,
      onOpenMention: mention == null ? null : (id) => mention(viewer, id),
      now: host.now,
    );
  }

  void _openLink(PostLink link) {
    if (link.kind == PostLinkKind.member) host.onOpenMention?.call(viewer, link.value);
  }

  @override
  Widget build(BuildContext context) {
    final author = post.author;
    final headline = author.headline ?? '';
    final words = postWordsOf(post);
    final more = host.onMore;
    final openAuthor = host.onOpenAuthor;
    final onAuthor = openAuthor == null ? null : () => openAuthor(viewer);
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [LiLook.viewerRampTop, LiLook.viewerRampBottom],
        ),
      ),
      child: SafeArea(
        top: false,
        child: Stack(
          children: [
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 12),
                SizedBox(
                  height: 40,
                  child: Row(
                    children: [
                      const SizedBox(width: 16),
                      GestureDetector(
                        key: const ValueKey('viewer-author'),
                        onTap: onAuthor,
                        child: FeedAvatar(photo: author.photo, initials: author.initials, size: 40, label: author.name),
                      ),
                      const SizedBox(width: LiLook.avatarGap),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: GestureDetector(
                                    onTap: onAuthor,
                                    behavior: HitTestBehavior.opaque,
                                    child: Text(
                                      author.name,
                                      style: LiType.authorName.copyWith(color: LiLook.viewerName),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ),
                                if (post.showFollow && host.onFollow != null) ...[
                                  Text('  •  ', style: LiType.degree.copyWith(color: PhotoViewerLook.soft)),
                                  Semantics(
                                    button: true,
                                    label: 'Follow ${author.name}',
                                    excludeSemantics: true,
                                    child: GestureDetector(
                                      key: const ValueKey('viewer-follow'),
                                      onTap: () => host.onFollow!(viewer),
                                      behavior: HitTestBehavior.opaque,
                                      child: Text(
                                        'Follow',
                                        style: LiType.commentFollow.copyWith(color: PhotoViewerLook.follow),
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            if (headline.isNotEmpty)
                              Text(
                                headline,
                                style: LiType.headline.copyWith(color: PhotoViewerLook.soft),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                          ],
                        ),
                      ),
                      // The rail stands over this end of the row.
                      const SizedBox(width: PhotoViewerLook.rail),
                    ],
                  ),
                ),
                const SizedBox(height: PhotoViewerLook.captionGap),
                SizedBox(
                  height: PhotoViewerLook.caption,
                  child: Row(
                    children: [
                      const SizedBox(width: LiLook.side),
                      Expanded(
                        child: words.isEmpty
                            ? const SizedBox.shrink()
                            : GestureDetector(
                                key: const ValueKey('viewer-words'),
                                behavior: HitTestBehavior.opaque,
                                onTap: _openWords,
                                child: Align(
                                  alignment: Alignment.centerLeft,
                                  child: ClampedWords(
                                    runs: words,
                                    style: PhotoViewerLook.words,
                                    maxRows: 1,
                                    onLink: _openLink,
                                    clampedKey: const ValueKey('post-body-more'),
                                  ),
                                ),
                              ),
                      ),
                      SizedBox(width: PhotoViewerLook.more.width),
                    ],
                  ),
                ),
              ],
            ),
            if (more != null)
              Positioned(
                right: 0,
                bottom: 16,
                width: PhotoViewerLook.more.width,
                height: PhotoViewerLook.more.height,
                child: Semantics(
                  button: true,
                  label: 'More options',
                  excludeSemantics: true,
                  child: InkResponse(
                    key: const ValueKey('viewer-more'),
                    onTap: () => more(viewer),
                    radius: 20,
                    // LinkedIn's viewer has "•••" here, not the card's ⋮ (spec §6.1).
                    child: const Center(
                      child: LiIcon(LiGlyph.moreHorizontal, size: LiLook.cornerGlyph, color: PhotoViewerLook.ink),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// The post's words, whole, in a sheet over the photos (LinkedIn's "… more" in its photo viewer): when it was
/// posted and under what, a discussion's title, what it says with its tagged members and links, and its tags. The
/// sheet is as tall as the words, up to most of the screen, where they scroll.
Future<void> showPostTextSheet(
  BuildContext context, {
  required FeedPost post,
  ValueChanged<String>? onOpenMention,
  DateTime? now,
}) {
  final topic = post.topic;
  // A timeline post's title is only its opening line: never drawn (HOME_TIMELINE.md §1.8).
  final title = post.hasTitle ? post.title.trim() : '';
  final body = post.body.trim();
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (sheet) => ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(sheet).height * 0.83),
      child: Material(
        key: const ValueKey('post-text-sheet'),
        color: Colors.white,
        clipBehavior: Clip.antiAlias,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(14))),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  margin: const EdgeInsets.only(top: 8, bottom: 4),
                  width: 44,
                  height: 4,
                  decoration: BoxDecoration(color: const Color(0xFF1F1F1F), borderRadius: BorderRadius.circular(2)),
                ),
              ),
              Flexible(
                child: SingleChildScrollView(
                  key: const ValueKey('post-text-scroll'),
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(text: timeAgo(post.createdAt, now: now)),
                            if (topic != null) ...[
                              const TextSpan(text: ' • '),
                              TextSpan(text: topic, style: HomeType.topic),
                            ],
                          ],
                        ),
                        style: HomeType.meta,
                      ),
                      if (title.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Text(
                          title,
                          key: const ValueKey('post-text-title'),
                          style: HomeType.title.copyWith(fontSize: 16, height: 22 / 16),
                        ),
                      ],
                      if (body.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        MentionText(
                          key: const ValueKey('post-text-body'),
                          text: body,
                          style: HomeType.body.copyWith(fontSize: 15, height: 22 / 15),
                          mentions: post.mentions,
                          onOpen: onOpenMention,
                        ),
                      ],
                      if (post.tags.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          runSpacing: 2,
                          children: [for (final tag in post.tags) Text(tag, style: HomeType.hashtag)],
                        ),
                      ],
                    ],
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
