import 'dart:async';

import 'lesson_models.dart';

/// Counts the content seconds a learner actually played (the website's `onTimeUpdate`): time that flowed counts,
/// a jump (a seek, a chapter) adds nothing. A step is credited when it moves forward by no more than the wall
/// clock allows at the fastest speed (2x) plus a second of slack, the rule the API applies itself
/// (`creditablePlayedSeconds`, learning-video.ts).
class PlayedClock {
  PlayedClock({double startAt = 0, DateTime Function()? now})
    : _now = now ?? DateTime.now,
      _last = startAt,
      _reportedAt = startAt {
    _lastAt = _now();
  }

  final DateTime Function() _now;

  /// Content seconds played and not yet reported (the fraction carries to the next report).
  double _played = 0;

  /// The playhead as last seen, and when.
  double _last;
  late DateTime _lastAt;
  double _reportedAt;

  /// The playhead as last seen.
  double get position => _last;

  /// Seconds played and not yet reported.
  double get played => _played;

  /// One look at the player: [positionSec] now, and whether it is playing.
  void observe(double positionSec, {required bool playing}) {
    final now = _now();
    final delta = positionSec - _last;
    final wall = now.difference(_lastAt).inMicroseconds / 1e6;
    if (playing && delta > 0 && delta <= wall * 2 + 1) _played += delta;
    _last = positionSec;
    _lastAt = now;
  }

  /// The playhead was moved on purpose (a seek): nothing is credited for the jump.
  void moved(double positionSec) {
    _last = positionSec;
    _lastAt = _now();
  }

  /// Whether anything has happened since the last report: a second played, or the playhead moved a second.
  bool get hasNews => _played >= 1 || (_last - _reportedAt).abs() >= 1;

  /// The report to send now; the whole seconds leave the count, the fraction stays.
  ProgressBeat take({bool ended = false}) {
    final whole = _played.floor();
    _played -= whole;
    _reportedAt = _last;
    return ProgressBeat(positionSec: _last < 0 ? 0 : _last.floor(), playedDeltaSec: whole, ended: ended);
  }
}

/// Makes a timer; a test hands in its own.
typedef BeatTimer = Timer Function(Duration wait, void Function() run);

/// Carries the player's reports to the API at a pace it accepts (`useLessonProgressReporter`): never two sends
/// within [gap]; a report inside the gap is folded into the one waiting (the newest position, the played seconds
/// added together, `ended` kept) and sent when the gap ends. [flush] sends what waits at once (leaving the lesson,
/// the app going to the background). A failed send is dropped: the next one carries on.
class BeatFolder {
  BeatFolder({required this.send, DateTime Function()? now, BeatTimer? timer, this.gap = const Duration(seconds: 5)})
    : _now = now ?? DateTime.now,
      _timer = timer ?? Timer.new;

  final Future<void> Function(ProgressBeat beat) send;
  final Duration gap;
  final DateTime Function() _now;
  final BeatTimer _timer;

  ProgressBeat? _pending;
  DateTime? _lastSentAt;
  Timer? _wait;

  /// The report folded and waiting, if any.
  ProgressBeat? get pending => _pending;

  void report(ProgressBeat beat) {
    final waiting = _pending;
    _pending = ProgressBeat(
      positionSec: beat.positionSec,
      playedDeltaSec: (waiting?.playedDeltaSec ?? 0) + beat.playedDeltaSec,
      ended: beat.ended || (waiting?.ended ?? false),
    );
    final last = _lastSentAt;
    final left = last == null ? Duration.zero : gap - _now().difference(last);
    if (left <= Duration.zero) {
      _go();
    } else {
      _wait ??= _timer(left, _go);
    }
  }

  /// Sends what is waiting now.
  void flush() => _go();

  void _go() {
    _wait?.cancel();
    _wait = null;
    final beat = _pending;
    if (beat == null) return;
    _pending = null;
    _lastSentAt = _now();
    unawaited(_safeSend(beat));
  }

  Future<void> _safeSend(ProgressBeat beat) async {
    try {
      await send(beat);
    } catch (_) {
      // A refused or lost beat is not worth interrupting a lesson for; the next one carries on.
    }
  }

  /// Stops the wait; what is pending is dropped unless [flush] was called first.
  void dispose() {
    _wait?.cancel();
    _wait = null;
  }
}
