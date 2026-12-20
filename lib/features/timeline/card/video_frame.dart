import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:video_player/video_player.dart';

/// A video's first frame as the picture of its tile, read without playing it: LinkedIn shows a frame of a video where
/// the timeline drew a black tile (device check, 1 Dec 2026). Nothing plays here and nothing is heard (ICR's network
/// and data cost rule out LinkedIn's muted autoplay); the tile's own tap opens the player.
///
/// A frame is read only while its tile is on screen (in the viewport of the list it scrolls in, on a page nobody has
/// covered) and let go as soon as it leaves, and at most [VideoFrames.max] are held at once: each holds a decoder.
/// Until the frame is read, or when it cannot be, nothing is drawn and the tile under it stays dark.
class VideoFrame extends StatefulWidget {
  const VideoFrame({super.key, required this.url});

  /// The video's address.
  final String url;

  @override
  State<VideoFrame> createState() => _VideoFrameState();
}

/// The tiles whose first frame is held: at most [max] at once, first come first served; a tile that comes on screen
/// while [max] are held waits until one of them leaves.
abstract final class VideoFrames {
  /// How many frames may be held at once.
  static const max = 2;

  static final _held = <_VideoFrameState>[];
  static final _waiting = <_VideoFrameState>[];

  /// Videos whose frame could not be read: not asked again in this run of the app.
  static final _failed = <String>{};

  /// Makes the player that reads a frame; a test hands in its own.
  @visibleForTesting
  static VideoPlayerController Function(Uri url) create = _network;

  // A frame is never played, so it has nothing to pause when the app goes to the background: no lifecycle observer
  // for it. Not `mixWithOthers`: the Android plugin keeps that for every player made after, the full player too.
  static VideoPlayerController _network(Uri url) =>
      VideoPlayerController.networkUrl(url, videoPlayerOptions: VideoPlayerOptions(allowBackgroundPlayback: true));

  /// How many frames are held now.
  @visibleForTesting
  static int get held => _held.length;

  /// Back to the start: nothing held, nothing failed, real players (between tests).
  @visibleForTesting
  static void reset() {
    _held.clear();
    _waiting.clear();
    _failed.clear();
    create = _network;
  }

  static void _ask(_VideoFrameState tile) {
    if (_held.contains(tile) || _waiting.contains(tile) || _failed.contains(tile.widget.url)) return;
    if (_held.length < max) {
      _held.add(tile);
      tile._start();
    } else {
      _waiting.add(tile);
    }
  }

  static void _release(_VideoFrameState tile) {
    _waiting.remove(tile);
    if (!_held.remove(tile)) return;
    tile._stop();
    while (_waiting.isNotEmpty && _held.length < max) {
      final next = _waiting.removeAt(0);
      _held.add(next);
      next._start();
    }
  }
}

class _VideoFrameState extends State<VideoFrame> {
  VideoPlayerController? _controller;
  bool _ready = false;
  bool _disposed = false;
  bool _checking = false;
  bool _ticking = true;
  ScrollPosition? _position;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // A page pushed over this one, or a tab not shown, stops its tickers: the tile is off screen then.
    _ticking = TickerMode.valuesOf(context).enabled;
    final position = Scrollable.maybeOf(context)?.position;
    if (position != _position) {
      _position?.removeListener(_check);
      _position = position?..addListener(_check);
    }
    _check();
  }

  @override
  void didUpdateWidget(VideoFrame oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url) {
      VideoFrames._release(this);
      _check();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _position?.removeListener(_check);
    VideoFrames._release(this);
    super.dispose();
  }

  /// Once the frame being drawn is laid out (the tile has moved, or the list scrolled), asks for a frame or lets it go.
  void _check() {
    if (_checking || _disposed) return;
    _checking = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _checking = false;
      if (!mounted) return;
      _onScreen() ? VideoFrames._ask(this) : VideoFrames._release(this);
    });
    SchedulerBinding.instance.ensureVisualUpdate();
  }

  /// Whether any of the tile shows: inside the list's viewport and the screen, on a page nobody covers.
  bool _onScreen() {
    if (!_ticking) return false;
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return false;
    final tile = box.localToGlobal(Offset.zero) & box.size;
    final view = View.maybeOf(context);
    var area = view == null ? tile : Offset.zero & (view.physicalSize / view.devicePixelRatio);
    final viewport = Scrollable.maybeOf(context)?.context.findRenderObject();
    if (viewport is RenderBox && viewport.attached && viewport.hasSize) {
      area = area.intersect(viewport.localToGlobal(Offset.zero) & viewport.size);
    }
    return tile.overlaps(area);
  }

  Future<void> _start() async {
    final controller = VideoFrames.create(Uri.parse(widget.url));
    _controller = controller;
    try {
      await controller.initialize();
      // Nothing is heard should anything ever start it.
      await controller.setVolume(0);
    } catch (_) {
      if (!identical(_controller, controller)) return;
      VideoFrames._failed.add(widget.url);
      VideoFrames._release(this);
      return;
    }
    // Let go meanwhile (scrolled away, the page closed): that player is already being disposed.
    if (_disposed || !identical(_controller, controller)) return;
    setState(() => _ready = true);
  }

  void _stop() {
    final controller = _controller;
    _controller = null;
    _ready = false;
    if (controller == null) return;
    if (_disposed || !mounted) {
      controller.dispose();
      return;
    }
    // Off the screen first: the player goes once a frame without its picture is drawn.
    setState(() {});
    SchedulerBinding.instance.addPostFrameCallback((_) => controller.dispose());
    SchedulerBinding.instance.ensureVisualUpdate();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    final size = controller?.value.size ?? Size.zero;
    if (controller == null || !_ready || size.isEmpty) return const SizedBox.shrink();
    // Filling the 16:9 tile, cropped where the video is another shape.
    return IgnorePointer(
      child: ClipRect(
        child: FittedBox(
          fit: BoxFit.cover,
          child: SizedBox(width: size.width, height: size.height, child: VideoPlayer(controller)),
        ),
      ),
    );
  }
}
