import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/config.dart';
import '../../feed/feed_models.dart';
import '../look/li_icons.dart';
import '../look/li_look.dart';
import '../timeline_nav.dart';
import 'video_frame.dart';

/// Where a picture comes from: a bundled one (the demo, tests) or an address.
///
/// [pixels] is how wide the picture is drawn, in physical pixels ([screenPixels]). A picture the API stores is then
/// asked as its copy at the served width at or above that (`AppConfig.sizedUpload`), and any picture is decoded no
/// wider than that served width: a 2560 px phone photo decoded whole held 18.75 MiB of the 100 MiB image cache for one
/// tile, so a few photo posts pushed the rest out and the cards above changed height as they came back. The served
/// width, not the box's, because a photo cropped to fill its tile is drawn wider than the tile. Without [pixels] the
/// picture is read as stored: for a full-size view only.
ImageProvider pictureProvider(FeedPicture picture, {int? pixels}) {
  final asset = picture.asset;
  if (asset != null) return AssetImage(asset);
  final url = picture.url!;
  if (pixels == null) return CachedNetworkImageProvider(url);
  // Only the width: the picture keeps its own shape.
  return ResizeImage(
    CachedNetworkImageProvider(AppConfig.sizedUpload(url, pixels)),
    width: AppConfig.uploadWidthFor(pixels),
  );
}

/// [extent] dp on this screen, in physical pixels.
int screenPixels(BuildContext context, double extent) =>
    (extent * (MediaQuery.maybeDevicePixelRatioOf(context) ?? 3)).ceil();

/// The screen's width in physical pixels: a picture drawn edge to edge (or a little inside it); null where nothing
/// says how wide the screen is.
int? screenWidthPixels(BuildContext context) {
  final width = MediaQuery.maybeSizeOf(context)?.width;
  return width == null ? null : screenPixels(context, width);
}

/// A post's photos edge to edge (spec §3.4, HOME_TIMELINE.md §1.8): one photo alone as tall as its own shape makes
/// it, several in the website's layouts (`PostImages.tsx`): two side by side; three, one wide over two; four, one wide
/// over three; five or more, two over three, the fifth counting the rest ("+N"). 2 dp white gaps. A tap opens the
/// photos full screen at that photo ([onOpen]); each tile reads its ALT text to a screen reader.
class PostPhotos extends StatelessWidget {
  const PostPhotos({super.key, required this.itemId, required this.images, required this.alts, this.onOpen});

  /// The timeline item's id, for each tile's key (`li-photo:<id>:<i>`).
  final String itemId;
  final List<FeedPicture> images;
  final List<String> alts;
  final ValueChanged<int>? onOpen;

  /// The most tiles a card draws.
  static const maxTiles = 5;

  @override
  Widget build(BuildContext context) {
    if (images.isEmpty) return const SizedBox.shrink();
    if (images.length == 1) {
      // Edge to edge: as wide as the screen.
      final pixels = screenWidthPixels(context);
      return SinglePhoto(
        picture: images.first,
        pixels: pixels,
        tile: _tile(0, pixels: pixels),
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        const gap = LiLook.photoGap;
        Widget row(List<int> tiles, double height, {int more = 0}) {
          final each = (width - gap * (tiles.length - 1)) / tiles.length;
          // A tile's longer side: the photo fills it, cropped.
          final pixels = screenPixels(context, math.max(each, height));
          return SizedBox(
            height: height,
            child: Row(
              children: [
                for (final (n, i) in tiles.indexed) ...[
                  if (n > 0) const SizedBox(width: gap),
                  SizedBox(
                    width: each,
                    child: _tile(i, pixels: pixels, more: i == tiles.last ? more : 0),
                  ),
                ],
              ],
            ),
          );
        }

        final n = images.length;
        final List<Widget> rows;
        if (n == 2) {
          // Two squares side by side: the website's 2:1 grid.
          rows = [
            row([0, 1], (width - gap) / 2),
          ];
        } else if (n == 3) {
          // One wide over two squares: the website's 1:1 grid on rows of 1fr 1fr.
          final lower = (width - gap) / 2;
          rows = [
            row([0], lower),
            const SizedBox(height: gap),
            row([1, 2], lower),
          ];
        } else if (n == 4) {
          // One wide over three squares: rows of 2fr 1fr.
          final lower = (width - 2 * gap) / 3;
          rows = [
            row([0], 2 * lower + gap),
            const SizedBox(height: gap),
            row([1, 2, 3], lower),
          ];
        } else {
          // Two over three, the fifth counting the photos not drawn: the website's 6:5 grid on rows of 3fr 2fr.
          rows = [
            row([0, 1], (width - gap) / 2),
            const SizedBox(height: gap),
            row([2, 3, 4], (width - 2 * gap) / 3, more: n - maxTiles),
          ];
        }
        return Column(mainAxisSize: MainAxisSize.min, children: rows);
      },
    );
  }

  Widget _tile(int i, {required int? pixels, int more = 0}) {
    final alt = i < alts.length ? alts[i].trim() : '';
    final picture = Image(
      image: pictureProvider(images[i], pixels: pixels),
      fit: BoxFit.cover,
      errorBuilder: _broken,
    );
    final open = onOpen;
    return Semantics(
      container: true,
      button: open != null,
      image: true,
      label: alt.isNotEmpty ? alt : 'View image',
      excludeSemantics: true,
      child: GestureDetector(
        key: ValueKey('li-photo:$itemId:$i'),
        behavior: HitTestBehavior.opaque,
        onTap: open == null ? null : () => open(i),
        child: Stack(
          fit: StackFit.expand,
          children: [
            const ColoredBox(color: LiLook.divider),
            picture,
            if (more > 0) ...[
              const ColoredBox(color: Color(0x80000000)),
              Center(child: Text('+$more', style: _moreStyle)),
            ],
          ],
        ),
      ),
    );
  }

  /// "+N" on the fifth tile: white 28 sp, bold, over a 50 % black veil (web_behaviour.md §6.4; not captured on
  /// LinkedIn Android, whose feed showed no post with more photos).
  static const _moreStyle = TextStyle(
    inherit: false,
    fontFamily: 'Roboto',
    fontSize: 28,
    fontWeight: FontWeight.w700,
    color: LiLook.white,
    height: LiType.robotoLine,
  );
}

Widget _broken(BuildContext context, Object error, StackTrace? stack) => const ColoredBox(color: LiLook.divider);

/// One photo across the card, as tall as its shape makes it (spec §3.4): a landscape photo no wider than 1.91:1 (a
/// wider one is cropped to it), a portrait one no taller than 4:5, where a narrower photo is fitted whole with white
/// bars at its sides rather than cropped. The API sends no picture sizes, so the box takes the photo's own shape once
/// it is read; until then it holds a square. A shape once read is remembered for the run of the app, so a card built
/// again (scrolled back to, its picture read again) is laid out at its shape at once rather than jumping from a square.
class SinglePhoto extends StatefulWidget {
  const SinglePhoto({super.key, required this.picture, required this.tile, this.maxHeight, this.pixels});

  final FeedPicture picture;

  /// The tappable tile that draws the photo; this widget sizes and frames it.
  final Widget tile;

  /// No taller than this (a repost's box), the photo cropped to it.
  final double? maxHeight;

  /// How wide [tile] draws the photo, in physical pixels ([pictureProvider]): the shape is read from the same copy.
  final int? pixels;

  @override
  State<SinglePhoto> createState() => _SinglePhotoState();
}

class _SinglePhotoState extends State<SinglePhoto> {
  ImageStream? _stream;
  late final ImageStreamListener _listener = ImageStreamListener(_onImage, onError: (_, _) {});
  double? _aspect;

  /// The shapes read so far, by picture (a bounded memory: the oldest goes first).
  static final _aspects = <String, double>{};
  static const _remembered = 500;

  String get _picture => widget.picture.asset ?? widget.picture.url ?? '';

  @override
  void initState() {
    super.initState();
    _aspect = _aspects[_picture];
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _resolve();
  }

  @override
  void didUpdateWidget(SinglePhoto oldWidget) {
    super.didUpdateWidget(oldWidget);
    final old = oldWidget.picture;
    if (old.asset != widget.picture.asset || old.url != widget.picture.url) {
      _aspect = _aspects[_picture];
      _resolve();
    } else if (oldWidget.pixels != widget.pixels) {
      _resolve();
    }
  }

  void _resolve() {
    final stream = pictureProvider(
      widget.picture,
      pixels: widget.pixels,
    ).resolve(createLocalImageConfiguration(context));
    if (stream.key == _stream?.key) return;
    _stream?.removeListener(_listener);
    _stream = stream..addListener(_listener);
  }

  void _onImage(ImageInfo info, bool synchronous) {
    final image = info.image;
    final aspect = image.height == 0 ? null : image.width / image.height;
    info.dispose();
    if (aspect != null) {
      _aspects.remove(_picture);
      _aspects[_picture] = aspect;
      if (_aspects.length > _remembered) _aspects.remove(_aspects.keys.first);
    }
    if (!mounted || aspect == _aspect) return;
    // Told at once from the cache while the stream is being listened to (before this widget builds): no rebuild to
    // ask for.
    if (synchronous) {
      _aspect = aspect;
    } else {
      setState(() => _aspect = aspect);
    }
  }

  @override
  void dispose() {
    _stream?.removeListener(_listener);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final aspect = _aspect ?? 1;
    final box = aspect.clamp(LiLook.photoMinAspect, LiLook.photoMaxAspect);
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final natural = width / box;
        final height = math.min(natural, widget.maxHeight ?? natural);
        // Narrower than 4:5: the photo is fitted whole in the 4:5 box, white at its sides (home-07); cut to a
        // shorter box, it fills it.
        final photoWidth = aspect < LiLook.photoMinAspect && height == natural
            ? math.min(width, height * aspect)
            : width;
        return ColoredBox(
          color: LiLook.white,
          child: SizedBox(
            width: width,
            height: height,
            child: Center(
              child: SizedBox(width: photoWidth, height: height, child: widget.tile),
            ),
          ),
        );
      },
    );
  }
}

/// A video under the words: a 16:9 tile with a play button that opens the player full screen (HOME_TIMELINE.md §1.8;
/// the website plays it in place). Its picture is the video's first frame while the tile is on screen, as LinkedIn
/// shows one ([VideoFrame]: never played, let go off screen, two at most); black until it is read or when it cannot
/// be.
class PostVideoTile extends StatelessWidget {
  const PostVideoTile({super.key, required this.url});

  final String url;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      button: true,
      label: 'Play video',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => context.read<TimelineNav>().openVideo(context, url),
        child: AspectRatio(
          aspectRatio: 16 / 9,
          child: VideoStill(url: url),
        ),
      ),
    );
  }
}

/// A video's picture with the play button over it: its first frame ([VideoFrame]) on black, the button a 56 dp scrim
/// disc (the website's play mark) holding a white triangle.
class VideoStill extends StatelessWidget {
  const VideoStill({super.key, required this.url});

  final String url;

  static const _disc = 56.0;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: LiLook.viewer,
      child: Stack(
        fit: StackFit.expand,
        children: [
          VideoFrame(url: url),
          Center(
            child: Container(
              width: _disc,
              height: _disc,
              decoration: const BoxDecoration(color: LiLook.scrim, shape: BoxShape.circle),
              alignment: Alignment.center,
              child: const LiIcon(LiGlyph.play, size: 32, color: LiLook.white),
            ),
          ),
        ],
      ),
    );
  }
}
