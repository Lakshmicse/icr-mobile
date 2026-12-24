import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../feed/feed_models.dart';
import '../../feed/widgets/feed_avatar.dart';
import '../look/li_icons.dart';
import '../look/li_look.dart';
import 'composer_environment.dart';
import 'composer_look.dart';
import 'composer_rules.dart';
import 'composer_sheets.dart';

/// What a post carries, drawn under its words in the post box (HOME_TIMELINE.md §1.12): the photos with a remove
/// button and "ALT" on each, the one video, the document strip, the poll, or the post a repost carries. Each shows
/// at once from what was picked and says so while it is being stored.

/// A picture the box has: the picked bytes, else the stored or bundled picture.
ImageProvider? composerImage({Uint8List? bytes, FeedPicture? picture}) {
  if (bytes != null) return MemoryImage(bytes);
  final asset = picture?.asset;
  if (asset != null) return AssetImage(asset);
  final url = picture?.url;
  if (url != null) return CachedNetworkImageProvider(url);
  return null;
}

/// The photos: one at its own shape (4:5 to 1.91:1, as the card draws one, spec §3.4), several in a grid of squares
/// (two a row up to four, then three), 4 dp apart, each with its X and its "ALT".
class ComposerPhotos extends StatelessWidget {
  const ComposerPhotos({super.key, required this.photos, required this.onRemove, required this.onAlt, this.onEdit});

  final List<ComposerPhoto> photos;
  final ValueChanged<ComposerPhoto> onRemove;
  final ValueChanged<ComposerPhoto> onAlt;

  /// The pencil beside a photo's X (owner, 24 Dec 2026: every picture can be cropped, filtered and adjusted before it
  /// goes up), on the photos the box holds the picture of ([ComposerPhoto.bytes]: picked now, or kept in a draft); a
  /// photo already on a post being edited has none.
  final ValueChanged<ComposerPhoto>? onEdit;

  static const gap = 4.0;

  @override
  Widget build(BuildContext context) {
    final count = photos.length;
    Widget tile(int i, {double? aspect}) => _PhotoTile(
      index: i,
      count: count,
      photo: photos[i],
      aspect: aspect,
      onRemove: () => onRemove(photos[i]),
      onAlt: () => onAlt(photos[i]),
      onEdit: onEdit == null || photos[i].bytes == null ? null : () => onEdit!(photos[i]),
    );
    if (count == 1) return KeyedSubtree(key: const ValueKey('composer-photos'), child: tile(0));
    final columns = count <= 4 ? 2 : 3;
    return LayoutBuilder(
      key: const ValueKey('composer-photos'),
      builder: (context, constraints) {
        final side = (constraints.maxWidth - gap * (columns - 1)) / columns;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [for (var i = 0; i < count; i++) SizedBox.square(dimension: side, child: tile(i, aspect: 1))],
        );
      },
    );
  }
}

class _PhotoTile extends StatelessWidget {
  const _PhotoTile({
    required this.index,
    required this.count,
    required this.photo,
    required this.onRemove,
    required this.onAlt,
    this.onEdit,
    this.aspect,
  });

  final int index;
  final int count;
  final ComposerPhoto photo;

  /// Square in a grid; null draws the one photo at its own shape.
  final double? aspect;
  final VoidCallback onRemove;
  final VoidCallback onAlt;
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) {
    final image = composerImage(bytes: photo.bytes, picture: photo.picture);
    final picture = image == null
        ? const ColoredBox(color: LiLook.fieldFill)
        : Image(image: image, fit: BoxFit.cover, gaplessPlayback: true, excludeFromSemantics: true);
    final hasAlt = photo.alt.isNotEmpty;
    final body = Stack(
      fit: StackFit.expand,
      children: [
        picture,
        if (photo.uploading) const _Uploading(),
        Positioned(
          top: 8,
          right: 8,
          child: MediaRoundButton(
            key: ValueKey('composer-photo-remove:$index'),
            glyph: LiGlyph.close,
            label: ComposerWords.removePhoto,
            onTap: onRemove,
          ),
        ),
        if (onEdit != null)
          Positioned(
            top: 8,
            right: 8 + ComposerLook.mediaButton + 8,
            child: MediaRoundButton(
              key: ValueKey('composer-photo-edit:$index'),
              glyph: LiGlyph.pencil,
              label: ComposerWords.editPhoto,
              onTap: onEdit!,
            ),
          ),
        Positioned(
          left: 8,
          bottom: 8,
          child: _AltChip(key: ValueKey('composer-photo-alt:$index'), set: hasAlt, index: index, onTap: onAlt),
        ),
      ],
    );
    return Semantics(
      key: ValueKey('composer-photo:$index'),
      image: true,
      label: hasAlt ? photo.alt : ComposerWords.photoN(index + 1, count),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(ComposerLook.boxRadius),
        child: aspect != null || image == null
            ? AspectRatio(aspectRatio: aspect ?? 4 / 3, child: body)
            : _OwnShape(image: image, child: body),
      ),
    );
  }
}

/// One photo at its own shape, clamped as the card clamps it (4:5 to 1.91:1), 4:3 until its size is known.
class _OwnShape extends StatefulWidget {
  const _OwnShape({required this.image, required this.child});

  final ImageProvider image;
  final Widget child;

  @override
  State<_OwnShape> createState() => _OwnShapeState();
}

class _OwnShapeState extends State<_OwnShape> {
  double _aspect = 4 / 3;
  ImageStream? _stream;
  late final ImageStreamListener _listener = ImageStreamListener((info, _) {
    final w = info.image.width.toDouble(), h = info.image.height.toDouble();
    if (!mounted || w <= 0 || h <= 0) return;
    setState(() => _aspect = (w / h).clamp(LiLook.photoMinAspect, LiLook.photoMaxAspect));
  });

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _resolve();
  }

  @override
  void didUpdateWidget(_OwnShape oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.image != widget.image) _resolve();
  }

  void _resolve() {
    final stream = widget.image.resolve(createLocalImageConfiguration(context));
    if (stream.key == _stream?.key) return;
    _stream?.removeListener(_listener);
    _stream = stream..addListener(_listener);
  }

  @override
  void dispose() {
    _stream?.removeListener(_listener);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AspectRatio(aspectRatio: _aspect, child: widget.child);
}

/// "Uploading…" over a picture or a tile: a dimmed face and a small white spinner. The forum's upload reports no
/// progress, so none is counted.
class _Uploading extends StatelessWidget {
  const _Uploading();

  @override
  Widget build(BuildContext context) => Semantics(
    label: ComposerWords.uploading,
    child: const ColoredBox(
      color: Color(0x66000000),
      child: Center(
        child: SizedBox.square(dimension: 24, child: CircularProgressIndicator(strokeWidth: 2, color: LiLook.white)),
      ),
    ),
  );
}

/// The round button laid over media (remove, edit): 28 dp of 60 % black with a white 16 dp glyph.
class MediaRoundButton extends StatelessWidget {
  const MediaRoundButton({super.key, required this.glyph, required this.label, required this.onTap});

  final LiGlyph glyph;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    excludeSemantics: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        width: ComposerLook.mediaButton,
        height: ComposerLook.mediaButton,
        decoration: const BoxDecoration(color: ComposerLook.mediaScrim, shape: BoxShape.circle),
        alignment: Alignment.center,
        child: LiIcon(glyph, size: 16, color: LiLook.white),
      ),
    ),
  );
}

/// "ALT" on a photo: 60 % black until the photo has its words, then LinkedIn's blue.
class _AltChip extends StatelessWidget {
  const _AltChip({super.key, required this.set, required this.index, required this.onTap});

  final bool set;
  final int index;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: ComposerWords.altFor(index + 1),
    excludeSemantics: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        height: 24,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        decoration: BoxDecoration(
          color: set ? LiLook.blue : ComposerLook.mediaScrim,
          borderRadius: BorderRadius.circular(12),
        ),
        alignment: Alignment.center,
        child: Text(ComposerWords.alt, style: LiType.cta.copyWith(color: LiLook.white)),
      ),
    ),
  );
}

/// The one video: a black 16:9 face with the play mark and its name, an X, and "Uploading…" while it is stored.
class ComposerVideoTile extends StatelessWidget {
  const ComposerVideoTile({super.key, required this.video, required this.onRemove});

  final ComposerVideo video;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) => Semantics(
    key: const ValueKey('composer-video'),
    label: video.name,
    child: ClipRRect(
      borderRadius: BorderRadius.circular(ComposerLook.boxRadius),
      child: AspectRatio(
        aspectRatio: 16 / 9,
        child: Stack(
          fit: StackFit.expand,
          children: [
            const ColoredBox(color: LiLook.viewer),
            Center(
              child: video.uploading
                  ? const SizedBox.square(
                      dimension: 24,
                      child: CircularProgressIndicator(strokeWidth: 2, color: LiLook.white),
                    )
                  : Container(
                      width: 48,
                      height: 48,
                      decoration: const BoxDecoration(color: ComposerLook.mediaScrim, shape: BoxShape.circle),
                      alignment: Alignment.center,
                      child: const LiIcon(LiGlyph.play, size: 24, color: LiLook.white),
                    ),
            ),
            Positioned(
              left: 12,
              right: 48,
              bottom: 10,
              child: Text(
                video.uploading ? ComposerWords.uploading : video.name,
                style: LiType.composerSubline.copyWith(color: LiLook.white),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            Positioned(
              top: 8,
              right: 8,
              child: MediaRoundButton(
                key: const ValueKey('composer-video-remove'),
                glyph: LiGlyph.close,
                label: ComposerWords.removeVideo,
                onTap: onRemove,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// The document strip (the card's `PostFile`, web_behaviour §6.6): a 40 x 48 dp badge in the type's colour with its
/// extension, the name (two lines) and "PDF · 1.2 MB", and an X.
class ComposerDocumentStrip extends StatelessWidget {
  const ComposerDocumentStrip({super.key, required this.document, required this.onRemove});

  final ComposerDocument document;
  final VoidCallback onRemove;

  static Color badgeOf(String extension) => switch (extension) {
    'PDF' => ComposerLook.pdfBadge,
    'DOC' || 'DOCX' => ComposerLook.wordBadge,
    'XLS' || 'XLSX' => ComposerLook.excelBadge,
    _ => ComposerLook.fileBadge,
  };

  @override
  Widget build(BuildContext context) {
    final ext = document.extension;
    final meta = document.uploading
        ? ComposerWords.uploading
        : [if (ext.isNotEmpty) ext, ?document.sizeLabel].join(' · ');
    return Semantics(
      key: const ValueKey('composer-file'),
      label: document.name,
      child: Container(
        decoration: BoxDecoration(
          color: ComposerLook.stripFill,
          borderRadius: BorderRadius.circular(ComposerLook.boxRadius),
        ),
        padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
        child: Row(
          children: [
            Container(
              width: ComposerLook.badgeWidth,
              height: ComposerLook.badgeHeight,
              decoration: BoxDecoration(color: badgeOf(ext), borderRadius: BorderRadius.circular(LiLook.logoRadius)),
              alignment: Alignment.center,
              child: document.uploading
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2, color: LiLook.white),
                    )
                  : Text(
                      ext.isEmpty ? '' : ext,
                      style: LiType.cta.copyWith(color: LiLook.white, fontWeight: FontWeight.w700),
                    ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(document.name, style: LiType.commentName, maxLines: 2, overflow: TextOverflow.ellipsis),
                  if (meta.isNotEmpty) Text(meta, style: LiType.composerSubline),
                ],
              ),
            ),
            Semantics(
              button: true,
              label: ComposerWords.removeDocument,
              excludeSemantics: true,
              child: InkResponse(
                key: const ValueKey('composer-file-remove'),
                onTap: onRemove,
                radius: 20,
                child: const SizedBox.square(dimension: 40, child: Center(child: LiIcon(LiGlyph.close, size: 16))),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A poll as its card shows it before anyone votes (the website's post box preview): the question, each option as an
/// outlined blue pill, and "Poll runs for 1 week" under them. A poll written in the box has a pencil and an X; one an
/// edited post was posted with says it cannot change, and has no question line when it was posted without one.
class ComposerPollCard extends StatelessWidget {
  const ComposerPollCard({
    super.key,
    required this.question,
    required this.options,
    required this.foot,
    this.onEdit,
    this.onRemove,
  });

  final String question;
  final List<String> options;
  final String foot;
  final VoidCallback? onEdit;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      border: Border.all(color: LiLook.divider, width: LiLook.hairline),
      borderRadius: BorderRadius.circular(ComposerLook.boxRadius),
    ),
    padding: const EdgeInsets.all(LiLook.sheetPad),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (question.isNotEmpty || onEdit != null || onRemove != null) ...[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(question, style: LiType.bodyTitle, textHeightBehavior: liParagraph),
              ),
              if (onEdit != null)
                _CardIcon(
                  key: const ValueKey('composer-poll-edit'),
                  glyph: LiGlyph.edit,
                  label: ComposerWords.editPoll,
                  onTap: onEdit!,
                ),
              if (onRemove != null)
                _CardIcon(
                  key: const ValueKey('composer-poll-remove'),
                  glyph: LiGlyph.close,
                  label: ComposerWords.removePoll,
                  onTap: onRemove!,
                  size: 16,
                ),
            ],
          ),
          const SizedBox(height: 12),
        ],
        for (final option in options) ...[
          Container(
            height: LiLook.pillButton,
            decoration: BoxDecoration(
              border: Border.all(color: LiLook.blue, width: LiLook.hairline),
              borderRadius: BorderRadius.circular(LiLook.pillButton / 2),
            ),
            alignment: Alignment.center,
            child: Text(option, style: LiType.pill, maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
          const SizedBox(height: 8),
        ],
        const SizedBox(height: 2),
        Text(foot, style: LiType.composerSubline),
      ],
    ),
  );
}

class _CardIcon extends StatelessWidget {
  const _CardIcon({super.key, required this.glyph, required this.label, required this.onTap, this.size = 20});

  final LiGlyph glyph;
  final String label;
  final VoidCallback onTap;
  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    excludeSemantics: true,
    child: InkResponse(
      onTap: onTap,
      radius: 18,
      child: SizedBox.square(
        dimension: 32,
        child: Center(child: LiIcon(glyph, size: size)),
      ),
    ),
  );
}

/// The post a repost with thoughts carries, drawn boxed under the words as its card will show it (web_behaviour
/// §6.8): the author's 32 dp photo, name and headline, its title when it is a discussion, three lines of its words,
/// and its first picture (or video) edge to edge inside the box. It is there to be read: pressing it opens nothing.
class ComposerRepostBox extends StatelessWidget {
  const ComposerRepostBox({super.key, required this.post});

  final FeedPost post;

  @override
  Widget build(BuildContext context) {
    final author = post.author;
    final picture = post.images.isEmpty ? null : composerImage(picture: post.images.first);
    final words = post.body.trim();
    return Semantics(
      key: const ValueKey('composer-repost-of'),
      container: true,
      label: ComposerWords.reposting(author.name),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(ComposerLook.boxRadius),
        child: DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: BoxDecoration(
            border: Border.all(color: LiLook.divider, width: LiLook.hairline),
            borderRadius: BorderRadius.circular(ComposerLook.boxRadius),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        FeedAvatar(photo: author.photo, initials: author.initials, size: LiLook.commentPhoto),
                        const SizedBox(width: 8),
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
                              if (author.headline?.trim().isNotEmpty ?? false)
                                Text(
                                  author.headline!.trim(),
                                  style: LiType.commentHeadline,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    if (post.hasTitle && post.title.trim().isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(post.title.trim(), style: LiType.bodyTitle, textHeightBehavior: liParagraph, maxLines: 2),
                    ],
                    if (words.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(
                        words,
                        style: post.kind == ThreadKind.post
                            ? LiType.body
                            : LiType.body.copyWith(color: LiLook.secondary),
                        textHeightBehavior: liParagraph,
                        maxLines: LiLook.bodyRows,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ],
                ),
              ),
              if (picture != null)
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 360),
                  child: AspectRatio(
                    aspectRatio: 1.91,
                    child: Image(image: picture, fit: BoxFit.cover, excludeFromSemantics: true),
                  ),
                )
              else if (post.videos.isNotEmpty)
                AspectRatio(
                  aspectRatio: 16 / 9,
                  child: ColoredBox(
                    color: LiLook.viewer,
                    child: Center(
                      child: Container(
                        width: 56,
                        height: 56,
                        decoration: const BoxDecoration(color: ComposerLook.mediaScrim, shape: BoxShape.circle),
                        alignment: Alignment.center,
                        child: const LiIcon(LiGlyph.play, size: 28, color: LiLook.white),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// "Alternative text" for one photo (the website's Editor step): what the photo shows, for a screen reader, 1,000
/// characters at most. Answers the words (empty to take them off), or null when the sheet was closed.
Future<String?> showAltSheet(BuildContext context, {required String initial, required int index}) =>
    showComposeSheet<String>(
      context,
      builder: (context) => _AltSheet(initial: initial, index: index),
    );

class _AltSheet extends StatefulWidget {
  const _AltSheet({required this.initial, required this.index});

  final String initial;
  final int index;

  @override
  State<_AltSheet> createState() => _AltSheetState();
}

class _AltSheetState extends State<_AltSheet> {
  late final TextEditingController _words = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _words.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    OutlineInputBorder outline(Color color, double width) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(LiLook.fieldRadius),
      borderSide: BorderSide(color: color, width: width),
    );
    return Column(
      key: const ValueKey('composer-alt'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const ComposeSheetTitle(ComposerWords.altTitle),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: LiLook.sheetPad),
          child: Text(ComposerWords.altHelp, style: LiType.repliesNotice, textHeightBehavior: liParagraph),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(LiLook.sheetPad, 12, LiLook.sheetPad, 4),
          child: TextField(
            key: const ValueKey('composer-alt-field'),
            controller: _words,
            autofocus: true,
            minLines: 3,
            maxLines: 6,
            style: LiType.fieldInput,
            cursorColor: LiLook.text,
            inputFormatters: [LengthLimitingTextInputFormatter(PostLimits.altChars)],
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: ComposerWords.altFor(widget.index + 1),
              hintStyle: LiType.commentHint,
              contentPadding: const EdgeInsets.all(12),
              enabledBorder: outline(LiLook.secondary, LiLook.hairline),
              focusedBorder: outline(LiLook.text, 2),
              border: outline(LiLook.secondary, LiLook.hairline),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: LiLook.sheetPad),
          child: Align(
            alignment: AlignmentDirectional.centerEnd,
            child: Text('${_words.text.length} / ${PostLimits.altChars}', style: LiType.composerSubline),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(LiLook.sheetPad),
          child: ComposeSheetButton(
            key: const ValueKey('composer-alt-save'),
            label: ComposerWords.save,
            filled: true,
            onTap: () => Navigator.of(context).pop(_words.text.trim()),
          ),
        ),
      ],
    );
  }
}
