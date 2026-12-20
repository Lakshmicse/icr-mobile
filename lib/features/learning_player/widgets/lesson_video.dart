import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:video_player/video_player.dart';

import '../../../core/config.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text.dart';
import '../lesson_models.dart';
import '../lesson_rules.dart';
import '../lesson_words.dart';
import '../progress_reporter.dart';
import 'fullscreen_video.dart';

/// Makes the player for a stream; a test hands in its own.
typedef LessonVideoFactory =
    VideoPlayerController Function(Uri url, {Map<String, String> httpHeaders, VideoFormat? formatHint});

/// The viewer's own speed and captions, remembered between lessons for this run of the app (the website keeps them
/// in the browser's `icr.player.prefs`).
abstract final class LessonVideoPrefs {
  static double rate = 1;

  /// The captions' language; null is Off.
  static String? captions;

  static void reset() {
    rate = 1;
    captions = null;
  }
}

/// The speeds the player offers (`VIDEO_PLAYBACK_RATES`).
const videoPlaybackRates = [0.75, 1.0, 1.25, 1.5, 1.75, 2.0];

/// How long the controls stay up after a tap, while playing.
const _controlsIdle = Duration(seconds: 3);
const _watermarkMove = Duration(seconds: 20);

/// A pass is renewed this long before it runs out.
const _renewAhead = Duration(seconds: 60);

/// Lets the page move the playhead (a chapter or a transcript line).
class LessonVideoHandle {
  _LessonVideoState? _state;

  void seekTo(int sec) => _state?._seekTo(sec.toDouble());
}

enum _VideoError { failed, unsupported, expired }

/// The lesson's video stage (the website's `VideoPlayer`): the picture with ICR's own controls over it, captions,
/// chapters, speed, full screen and the viewer's name drifting over the picture. It decides nothing about who may
/// watch: it is handed a pass (`playback.stream`), asks for another a minute before it runs out or when the stream
/// fails, and reports what was watched through [onBeat] (left out for anyone but a learner).
///
/// Nothing starts by itself (owner's call, 20 Nov 2026) unless [autoPlay] (a free preview). The video is never
/// saved: the app has no way to save a stream.
class LessonVideo extends StatefulWidget {
  const LessonVideo({
    super.key,
    required this.playback,
    this.autoPlay = false,
    this.onBeat,
    this.onEnded,
    this.onFlush,
    this.renew,
    this.handle,
    this.apiBase,
    this.now,
  });

  final LessonPlayback playback;
  final bool autoPlay;

  /// A progress report; null for a preview or staff.
  final void Function(ProgressBeat beat)? onBeat;

  /// The video ran to its end.
  final VoidCallback? onEnded;

  /// The app is going to the background: send what waits now.
  final VoidCallback? onFlush;

  /// A fresh pass for the same lesson; null when none could be had.
  final Future<LessonPlayback?> Function()? renew;
  final LessonVideoHandle? handle;

  /// The app's API address, for a local stream's origin (default [AppConfig.apiBaseUrl]).
  final String? apiBase;

  /// The wall clock; a test hands in its own.
  final DateTime Function()? now;

  /// Makes the player; a test swaps it. Never with background playback or `mixWithOthers`: the Android plugin
  /// keeps those for every player made after (`timeline/card/video_frame.dart`).
  @visibleForTesting
  static LessonVideoFactory create = _network;

  /// Where the watermark moves to; a test seeds it.
  @visibleForTesting
  static math.Random random = math.Random();

  /// Back to the real player, a fresh random and the default speed and captions (between tests).
  @visibleForTesting
  static void reset() {
    create = _network;
    random = math.Random();
    LessonVideoPrefs.reset();
  }

  static VideoPlayerController _network(
    Uri url, {
    Map<String, String> httpHeaders = const {},
    VideoFormat? formatHint,
  }) => VideoPlayerController.networkUrl(url, httpHeaders: httpHeaders, formatHint: formatHint);

  @override
  State<LessonVideo> createState() => _LessonVideoState();
}

class _LessonVideoState extends State<LessonVideo> with WidgetsBindingObserver {
  VideoPlayerController? _c;
  PlaybackStream? _stream;
  late final PlayedClock _clock;

  /// Which load the current player came from: an answer from an older one is ignored.
  int _gen = 0;
  int _failedGen = -1;
  bool _loading = true;
  _VideoError? _error;
  bool _ended = false;
  bool _wantPlay = false;
  bool _wasPlaying = false;
  bool _controlsUp = true;
  bool _fullscreen = false;
  Route<void>? _fullRoute;
  double? _dragging;
  String? _caption;
  Offset _wm = const Offset(0.08, 0.12);
  double _doubleTapX = 0;
  DateTime? _lastRenewAt;
  Future<bool>? _renewing;
  Timer? _beatTimer;
  Timer? _idle;
  Timer? _seekTimer;
  Timer? _renewTimer;
  Timer? _wmTimer;
  final _tick = ValueNotifier<int>(0);

  DateTime _now() => (widget.now ?? DateTime.now)();

  LessonPlayback get _p => widget.playback;

  double get _length {
    final d = _c?.value.duration ?? Duration.zero;
    return d > Duration.zero ? d.inMilliseconds / 1000 : _p.durationSec.toDouble();
  }

  double get _position => _dragging ?? (_c?.value.position.inMilliseconds ?? 0) / 1000;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.handle?._state = this;
    _stream = _p.stream;
    final start = startPositionFor(_p.positionSec, _p.durationSec).toDouble();
    _clock = PlayedClock(startAt: start, now: _now);
    _wantPlay = widget.autoPlay;
    final saved = LessonVideoPrefs.captions;
    if (saved != null && _p.captions.any((c) => c.language == saved)) _caption = saved;
    final every = Duration(seconds: math.max(5, _p.heartbeatSeconds));
    _beatTimer = Timer.periodic(every, (_) {
      if (_c?.value.isPlaying ?? false) _emit();
    });
    if (_p.watermark != null) {
      _wm = _randomSpot();
      _wmTimer = Timer.periodic(_watermarkMove, (_) => _changed(() => _wm = _randomSpot()));
    }
    if (_stream == null) {
      _loading = false;
      _error = _VideoError.failed;
    } else {
      unawaited(_load(start, play: widget.autoPlay));
      _scheduleRenew();
    }
  }

  @override
  void didUpdateWidget(LessonVideo old) {
    super.didUpdateWidget(old);
    if (old.handle != widget.handle) {
      if (old.handle?._state == this) old.handle?._state = null;
      widget.handle?._state = this;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      _emitIfNews();
      widget.onFlush?.call();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (widget.handle?._state == this) widget.handle?._state = null;
    for (final t in [_beatTimer, _idle, _seekTimer, _renewTimer, _wmTimer]) {
      t?.cancel();
    }
    _emitIfNews();
    // Never left on a full-screen page whose player is gone (it is taken down after this frame).
    final full = _fullRoute;
    if (full != null && full.isActive) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!full.isActive) return;
        full.navigator?.removeRoute(full);
        unawaited(FullscreenVideo.restore());
      });
    }
    final c = _c;
    _c = null;
    if (c != null) {
      c.removeListener(_onValue);
      unawaited(c.dispose());
    }
    _tick.dispose();
    super.dispose();
  }

  Offset _randomSpot() =>
      Offset(0.04 + LessonVideo.random.nextDouble() * 0.62, 0.06 + LessonVideo.random.nextDouble() * 0.72);

  void _changed([VoidCallback? fn]) {
    if (!mounted) return;
    setState(fn ?? () {});
    _tick.value++;
  }

  // ---- Loading ------------------------------------------------------------

  Future<void> _load(double startAt, {required bool play}) async {
    final gen = ++_gen;
    final stream = _stream!;
    final old = _c;
    _c = null;
    if (old != null) {
      old.removeListener(_onValue);
      unawaited(old.dispose());
    }
    final cookie = cookieHeader(stream.cookies);
    final c = LessonVideo.create(
      Uri.parse(streamUrlFor(stream.url, widget.apiBase ?? AppConfig.apiBaseUrl)),
      httpHeaders: {'Cookie': ?cookie},
      formatHint: stream.isHls ? VideoFormat.hls : null,
    );
    _c = c;
    _wasPlaying = false;
    _changed(() {
      _loading = true;
      _error = null;
    });
    c.addListener(_onValue);
    try {
      await c.initialize();
    } catch (e) {
      if (!mounted || gen != _gen) return;
      return _failedOnce(gen, e is PlatformException ? (e.message ?? e.code) : '$e');
    }
    if (!mounted || gen != _gen) return;
    try {
      if (LessonVideoPrefs.rate != 1) await c.setPlaybackSpeed(LessonVideoPrefs.rate);
      if (_caption != null) await _applyCaption(c);
      if (startAt > 0) await c.seekTo(Duration(milliseconds: (startAt * 1000).round()));
    } catch (_) {
      // A player that could not take a setting plays without it.
    }
    if (!mounted || gen != _gen) return;
    _clock.moved(startAt);
    _changed(() => _loading = false);
    if (play) {
      _wantPlay = true;
      await c.play();
      _poke();
    }
  }

  void _onValue() {
    final c = _c;
    if (c == null || !mounted) return;
    final v = c.value;
    if (v.hasError) {
      _failedOnce(_gen, v.errorDescription);
      return;
    }
    // While a player loads it reports 0:00 (buffering, then ready) until it has been moved to where it starts: the
    // clock keeps the playhead it had, so leaving now reports no false place and a reload starts there.
    if (_dragging == null && !_loading && v.isInitialized) {
      _clock.observe(v.position.inMilliseconds / 1000, playing: v.isPlaying);
    }
    if (v.isPlaying != _wasPlaying) {
      _wasPlaying = v.isPlaying;
      if (v.isPlaying) {
        _poke();
      } else if (!_atEnd(v)) {
        _emitIfNews();
      }
    }
    if (!_ended && v.isInitialized && _atEnd(v)) _finished();
    _changed();
  }

  bool _atEnd(VideoPlayerValue v) =>
      v.isCompleted || (v.duration > Duration.zero && v.position >= v.duration && !v.isPlaying);

  void _finished() {
    _ended = true;
    _wantPlay = false;
    _seekTimer?.cancel();
    _emit(ended: true);
    // Up Next is drawn on the page, so a video that ends in full screen leaves it first.
    final full = _fullRoute;
    if (full != null && full.isCurrent) full.navigator?.pop();
    widget.onEnded?.call();
  }

  /// A failed player: try a fresh pass once (the likeliest cause is one that ran out), else say so.
  void _failedOnce(int gen, String? description) {
    if (_failedGen == gen) return;
    _failedGen = gen;
    unawaited(_failed(description));
  }

  Future<void> _failed(String? description) async {
    final ok = await _renew(reload: true);
    if (ok || !mounted) return;
    final at = _stream?.expiresAt;
    final expired = at != null && _now().isAfter(at.subtract(const Duration(seconds: 5)));
    _changed(() {
      _loading = false;
      _error = _unsupported(description)
          ? _VideoError.unsupported
          : (expired ? _VideoError.expired : _VideoError.failed);
    });
  }

  static bool _unsupported(String? description) {
    final d = (description ?? '').toLowerCase();
    return d.contains('decoder') || d.contains('unrecognizedinputformat') || d.contains('mediacodec');
  }

  // ---- The pass -----------------------------------------------------------

  void _scheduleRenew() {
    _renewTimer?.cancel();
    final at = _stream?.expiresAt;
    if (at == null || widget.renew == null) return;
    final wait = at.difference(_now()) - _renewAhead;
    if (wait <= Duration.zero || wait.inMilliseconds > 0x7fffffff) return;
    _renewTimer = Timer(wait, () => unawaited(_renew()));
  }

  /// Asks for a new pass and carries on with it: a new address or new cookies (or [reload]) load again at the
  /// playhead, playing if it was; the same address with the same cookies keeps the player. Never twice within ten
  /// seconds.
  Future<bool> _renew({bool reload = false, bool? play}) {
    final running = _renewing;
    if (running != null) return running;
    final ask = widget.renew;
    final last = _lastRenewAt;
    if (ask == null || (last != null && _now().difference(last) < const Duration(seconds: 10))) {
      return Future.value(false);
    }
    _lastRenewAt = _now();
    final shouldPlay = play ?? _wantPlay;
    Future<bool> run() async {
      LessonPlayback? next;
      try {
        next = await ask();
      } catch (_) {
        next = null;
      }
      final stream = next?.stream;
      if (!mounted || stream == null) return false;
      final was = _stream;
      _stream = stream;
      _scheduleRenew();
      // The app's player sends the pass's cookies itself, fixed when it is made: new cookies are a new address.
      final same =
          was != null &&
          was.url == stream.url &&
          was.format == stream.format &&
          cookieHeader(was.cookies) == cookieHeader(stream.cookies);
      if (!same || reload) unawaited(_load(_clock.position, play: shouldPlay));
      return true;
    }

    final future = run().whenComplete(() => _renewing = null);
    _renewing = future;
    return future;
  }

  void _retry() {
    _lastRenewAt = null;
    _wantPlay = true;
    _changed(() {
      _error = null;
      _loading = true;
    });
    if (widget.renew == null) {
      unawaited(_load(_clock.position, play: true));
      return;
    }
    unawaited(
      _renew(reload: true, play: true).then((ok) {
        if (!ok && mounted) {
          _changed(() {
            _error = _VideoError.expired;
            _loading = false;
          });
        }
      }),
    );
  }

  // ---- Reports ------------------------------------------------------------

  void _emit({bool ended = false}) {
    final report = widget.onBeat;
    if (report == null) return;
    report(_clock.take(ended: ended));
  }

  void _emitIfNews() {
    if (_clock.hasNews) _emit();
  }

  // ---- Controls -----------------------------------------------------------

  void _poke() {
    _idle?.cancel();
    _changed(() => _controlsUp = true);
    _idle = Timer(_controlsIdle, () => _changed(() => _controlsUp = false));
  }

  void _tapPicture() {
    final playing = _c?.value.isPlaying ?? false;
    if (_controlsUp && playing) {
      _idle?.cancel();
      _changed(() => _controlsUp = false);
    } else {
      _poke();
    }
  }

  void _togglePlay() {
    final c = _c;
    if (c == null || !c.value.isInitialized) return;
    if (_ended) {
      _ended = false;
      _seekTo(0, report: false);
      _wantPlay = true;
      unawaited(c.play());
    } else if (c.value.isPlaying) {
      _wantPlay = false;
      unawaited(c.pause());
      _clock.observe(c.value.position.inMilliseconds / 1000, playing: true);
      _emitIfNews();
    } else {
      _wantPlay = true;
      unawaited(c.play());
    }
    _poke();
  }

  void _seekTo(double sec, {bool report = true}) {
    final c = _c;
    if (c == null) return;
    final len = _length;
    final to = sec.clamp(0, len > 0 ? len : math.max(sec, 0)).toDouble();
    _clock.moved(to);
    _ended = false;
    unawaited(c.seekTo(Duration(milliseconds: (to * 1000).round())));
    if (report) {
      _seekTimer?.cancel();
      _seekTimer = Timer(const Duration(seconds: 1), _emitIfNews);
    }
    _changed();
  }

  void _nudge(int by) {
    _seekTo(_position + by);
    _poke();
  }

  void _setRate(double rate) {
    LessonVideoPrefs.rate = rate;
    unawaited(_c?.setPlaybackSpeed(rate));
    _changed();
  }

  Future<void> _applyCaption(VideoPlayerController c) async {
    final track = _p.captions.where((t) => t.language == _caption).firstOrNull;
    await c.setClosedCaptionFile(track == null ? null : Future.value(WebVTTCaptionFile(track.vtt)));
  }

  void _setCaption(String? language) {
    _caption = language;
    LessonVideoPrefs.captions = language;
    final c = _c;
    if (c != null) unawaited(_applyCaption(c));
    _changed();
  }

  Future<void> _openFullscreen() async {
    _changed(() => _fullscreen = true);
    await FullscreenVideo.open(
      context,
      listenable: _tick,
      builder: (ctx) => _frame(ctx, fullscreen: true),
      onPushed: (route) => _fullRoute = route,
    );
    _fullRoute = null;
    if (mounted) _changed(() => _fullscreen = false);
  }

  Future<void> _choose<T>(
    BuildContext context, {
    required String title,
    required List<(T, String, String)> options,
    required T? selected,
    required void Function(T value) onPick,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheet) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(sheet).height * 0.7),
          child: ListView(
            shrinkWrap: true,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Text(title, style: AppText.workSans(16, FontWeight.w700, AppColors.onSurface)),
              ),
              for (final (value, label, key) in options)
                ListTile(
                  key: ValueKey(key),
                  title: Text(label, style: AppText.plexSans(14, FontWeight.w500, AppColors.onSurface)),
                  trailing: value == selected ? const Icon(Icons.check, color: AppColors.primary) : null,
                  selected: value == selected,
                  onTap: () {
                    Navigator.of(sheet).pop();
                    onPick(value);
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  void _speedSheet(BuildContext context) => _choose<double>(
    context,
    title: LessonWords.playbackSpeed,
    options: [for (final r in videoPlaybackRates) (r, LessonWords.speedLabel(r), 'speed-$r')],
    selected: LessonVideoPrefs.rate,
    onPick: _setRate,
  );

  void _captionsSheet(BuildContext context) => _choose<String?>(
    context,
    title: LessonWords.captions,
    options: [
      (null, LessonWords.captionsOff, 'caption-off'),
      for (final c in _p.captions) (c.language, c.label, 'caption-${c.language}'),
    ],
    selected: _caption,
    onPick: _setCaption,
  );

  void _chaptersSheet(BuildContext context) => _choose<int>(
    context,
    title: LessonWords.chapters,
    options: [for (final c in _p.chapters) (c.atSec, '${videoClock(c.atSec)}  ${c.title}', 'chapter-${c.atSec}')],
    selected: chapterAt(_p.chapters, _position)?.atSec,
    onPick: (at) => _seekTo(at.toDouble()),
  );

  // ---- Drawing ------------------------------------------------------------

  @override
  Widget build(BuildContext context) => _frame(context, fullscreen: false);

  Widget _poster() {
    final url = AppConfig.absoluteUrl(_p.posterUrl, apiBase: widget.apiBase);
    if (url == null) return const SizedBox.expand();
    return Image.network(url, fit: BoxFit.cover, errorBuilder: (_, _, _) => const SizedBox.expand());
  }

  Widget _frame(BuildContext context, {required bool fullscreen}) {
    final c = _c;
    final v = c?.value;
    final ready = v?.isInitialized ?? false;
    final playing = v?.isPlaying ?? false;
    if (_fullscreen && !fullscreen) {
      return AspectRatio(
        aspectRatio: 16 / 9,
        child: ColoredBox(color: Colors.black, child: _poster()),
      );
    }
    final controls = _controlsUp || !playing || _loading || _error != null;
    final watermark = _p.watermark;
    return Semantics(
      key: ValueKey(fullscreen ? 'lesson-video-full' : 'lesson-video'),
      label: LessonWords.player,
      container: true,
      child: AspectRatio(
        aspectRatio: 16 / 9,
        child: ColoredBox(
          color: Colors.black,
          child: LayoutBuilder(
            builder: (context, box) => Stack(
              clipBehavior: Clip.hardEdge,
              children: [
                Positioned.fill(
                  child: ready
                      ? Center(
                          child: AspectRatio(
                            aspectRatio: v!.aspectRatio > 0 ? v.aspectRatio : 16 / 9,
                            child: VideoPlayer(c!),
                          ),
                        )
                      : _poster(),
                ),
                if (ready && v!.caption.text.isNotEmpty)
                  Positioned.fill(
                    bottom: controls ? 64 : 0,
                    child: ClosedCaption(
                      key: const ValueKey('lesson-video-caption'),
                      text: v.caption.text,
                      textStyle: AppText.plexSans(14, FontWeight.w500, Colors.white),
                    ),
                  ),
                Positioned.fill(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: _tapPicture,
                    onDoubleTapDown: (d) => _doubleTapX = d.localPosition.dx,
                    onDoubleTap: () => _nudge(_doubleTapX < box.maxWidth / 2 ? -10 : 10),
                  ),
                ),
                if (watermark != null)
                  AnimatedPositioned(
                    key: const ValueKey('lesson-video-watermark'),
                    duration: const Duration(milliseconds: 2500),
                    curve: Curves.easeInOut,
                    left: box.maxWidth * _wm.dx,
                    top: box.maxHeight * _wm.dy,
                    child: IgnorePointer(
                      child: ExcludeSemantics(
                        child: ConstrainedBox(
                          constraints: BoxConstraints(maxWidth: box.maxWidth * 0.6),
                          child: Text(
                            watermark,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppText.plexSans(
                              12,
                              FontWeight.w600,
                              const Color(0x57FFFFFF),
                            ).copyWith(shadows: const [Shadow(color: Color(0x8C000000), blurRadius: 2)]),
                          ),
                        ),
                      ),
                    ),
                  ),
                if (_error != null)
                  Positioned.fill(child: _errorPane())
                else if (_loading)
                  Center(
                    child: Semantics(
                      label: LessonWords.loadingVideo,
                      child: const CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5),
                    ),
                  )
                else if (!playing)
                  Center(
                    child: _RoundButton(
                      key: const ValueKey('lesson-video-big-play'),
                      icon: _ended ? Icons.replay : Icons.play_arrow,
                      label: _ended ? LessonWords.playAgain : LessonWords.play,
                      onTap: _togglePlay,
                    ),
                  ),
                if (controls && _error == null)
                  Positioned(left: 0, right: 0, bottom: 0, child: _controls(context, fullscreen: fullscreen)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _errorPane() {
    final error = _error!;
    final text = switch (error) {
      _VideoError.unsupported => LessonWords.videoUnsupported,
      _VideoError.expired => LessonWords.videoExpired,
      _VideoError.failed => LessonWords.videoFailed,
    };
    return Container(
      key: const ValueKey('lesson-video-error'),
      color: const Color(0xB8000000),
      padding: const EdgeInsets.all(16),
      alignment: Alignment.center,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, color: Colors.white, size: 30),
            const SizedBox(height: 8),
            Text(
              text,
              textAlign: TextAlign.center,
              style: AppText.plexSans(14, FontWeight.w500, Colors.white, lineHeight: 20),
            ),
            if (error != _VideoError.unsupported) ...[
              const SizedBox(height: 10),
              OutlinedButton(
                key: const ValueKey('lesson-video-retry'),
                onPressed: _retry,
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  side: const BorderSide(color: Color(0x99FFFFFF)),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                child: Text(LessonWords.tryAgain, style: AppText.plexSans(14, FontWeight.w600, Colors.white)),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _controls(BuildContext context, {required bool fullscreen}) {
    final playing = _c?.value.isPlaying ?? false;
    final length = _length;
    final position = _position.clamp(0, length > 0 ? length : _position).toDouble();
    final clock = AppText.plexSans(12, FontWeight.w600, Colors.white);
    return Container(
      key: const ValueKey('lesson-video-controls'),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.bottomCenter,
          end: Alignment.topCenter,
          colors: [Color(0xA6000000), Color(0x00000000)],
        ),
      ),
      padding: const EdgeInsets.fromLTRB(6, 14, 6, 0),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              const SizedBox(width: 6),
              Text(videoClock(position), key: const ValueKey('lesson-video-position'), style: clock),
              Expanded(
                child: _SeekBar(
                  position: position,
                  length: length,
                  ticks: [for (final c in _p.chapters) c.atSec.toDouble()],
                  onDrag: (s) => _changed(() => _dragging = s),
                  onDragEnd: () {
                    final to = _dragging;
                    _dragging = null;
                    if (to != null) _seekTo(to);
                    _poke();
                  },
                  onSeek: (s) {
                    _seekTo(s);
                    _poke();
                  },
                  onNudge: _nudge,
                ),
              ),
              Text(videoClock(length), key: const ValueKey('lesson-video-length'), style: clock),
              const SizedBox(width: 6),
            ],
          ),
          Row(
            children: [
              _ControlButton(
                key: const ValueKey('lesson-video-play'),
                icon: _ended ? Icons.replay : (playing ? Icons.pause : Icons.play_arrow),
                label: _ended ? LessonWords.playAgain : (playing ? LessonWords.pause : LessonWords.play),
                onTap: _togglePlay,
              ),
              _ControlButton(
                key: const ValueKey('lesson-video-back10'),
                icon: Icons.replay_10,
                label: LessonWords.back10,
                onTap: () => _nudge(-10),
              ),
              _ControlButton(
                key: const ValueKey('lesson-video-forward10'),
                icon: Icons.forward_10,
                label: LessonWords.forward10,
                onTap: () => _nudge(10),
              ),
              const Spacer(),
              _ControlButton(
                key: const ValueKey('lesson-video-speed'),
                icon: Icons.speed,
                label: LessonWords.playbackSpeed,
                onTap: () => _speedSheet(context),
              ),
              if (_p.captions.isNotEmpty)
                _ControlButton(
                  key: const ValueKey('lesson-video-captions'),
                  icon: _caption == null ? Icons.closed_caption_off_outlined : Icons.closed_caption,
                  label: LessonWords.captions,
                  onTap: () => _captionsSheet(context),
                ),
              if (_p.chapters.isNotEmpty)
                _ControlButton(
                  key: const ValueKey('lesson-video-chapters'),
                  icon: Icons.format_list_bulleted,
                  label: LessonWords.chapters,
                  onTap: () => _chaptersSheet(context),
                ),
              _ControlButton(
                key: const ValueKey('lesson-video-fullscreen'),
                icon: fullscreen ? Icons.fullscreen_exit : Icons.fullscreen,
                label: fullscreen ? LessonWords.exitFullScreen : LessonWords.fullScreen,
                onTap: fullscreen ? () => Navigator.of(context).maybePop() : _openFullscreen,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ControlButton extends StatelessWidget {
  const _ControlButton({super.key, required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    excludeSemantics: true,
    child: InkResponse(
      onTap: onTap,
      radius: 22,
      child: SizedBox(width: 40, height: 40, child: Icon(icon, color: Colors.white, size: 22)),
    ),
  );
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({super.key, required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    excludeSemantics: true,
    child: Material(
      color: const Color(0x8C000000),
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(width: 56, height: 56, child: Icon(icon, color: Colors.white, size: 34)),
      ),
    ),
  );
}

/// The seek bar: played in white over a faint track, a tick at each chapter, drag or tap to move the playhead.
class _SeekBar extends StatelessWidget {
  const _SeekBar({
    required this.position,
    required this.length,
    required this.ticks,
    required this.onDrag,
    required this.onDragEnd,
    required this.onSeek,
    required this.onNudge,
  });

  final double position;
  final double length;
  final List<double> ticks;
  final ValueChanged<double> onDrag;
  final VoidCallback onDragEnd;
  final ValueChanged<double> onSeek;
  final void Function(int by) onNudge;

  static const _inset = 10.0;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final track = math.max(1.0, box.maxWidth - _inset * 2);
        double at(double dx) => length <= 0 ? 0 : ((dx - _inset) / track).clamp(0.0, 1.0) * length;
        return Semantics(
          key: const ValueKey('lesson-video-seek'),
          slider: true,
          label: LessonWords.seek,
          value: videoClock(position),
          increasedValue: videoClock(length > 0 ? math.min(length, position + 10) : position + 10),
          decreasedValue: videoClock(math.max(0, position - 10)),
          onIncrease: () => onNudge(10),
          onDecrease: () => onNudge(-10),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onHorizontalDragUpdate: (d) => onDrag(at(d.localPosition.dx)),
            onHorizontalDragEnd: (_) => onDragEnd(),
            onTapUp: (d) => onSeek(at(d.localPosition.dx)),
            child: SizedBox(
              height: 28,
              child: CustomPaint(
                painter: _SeekPainter(
                  fraction: length <= 0 ? 0 : (position / length).clamp(0.0, 1.0),
                  ticks: [
                    if (length > 0)
                      for (final t in ticks)
                        if (t > 0 && t < length) t / length,
                  ],
                  inset: _inset,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _SeekPainter extends CustomPainter {
  _SeekPainter({required this.fraction, required this.ticks, required this.inset});

  final double fraction;
  final List<double> ticks;
  final double inset;

  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height / 2;
    final width = size.width - inset * 2;
    final track = Paint()
      ..color = const Color(0x59FFFFFF)
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    final played = Paint()
      ..color = Colors.white
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(inset, y), Offset(inset + width, y), track);
    canvas.drawLine(Offset(inset, y), Offset(inset + width * fraction, y), played);
    final tick = Paint()..color = const Color(0xCC000000);
    for (final t in ticks) {
      canvas.drawRect(Rect.fromCenter(center: Offset(inset + width * t, y), width: 2, height: 3), tick);
    }
    canvas.drawCircle(Offset(inset + width * fraction, y), 6, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(_SeekPainter old) => old.fraction != fraction || old.ticks.length != ticks.length;
}
