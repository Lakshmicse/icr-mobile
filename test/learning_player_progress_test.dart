import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/features/learning_player/lesson_models.dart';
import 'package:icr_mobile/features/learning_player/progress_reporter.dart';

/// A clock a test moves by hand.
class _Clock {
  DateTime t = DateTime.utc(2026, 12, 11, 10);
  DateTime now() => t;
  void add(double seconds) => t = t.add(Duration(milliseconds: (seconds * 1000).round()));
}

/// A timer that runs only when the test says so.
class _Timers {
  final waiting = <(Duration, void Function())>[];
  final cancelled = <int>[];

  Timer make(Duration wait, void Function() run) {
    waiting.add((wait, run));
    return _FakeTimer(this, waiting.length - 1);
  }

  void fireAll() {
    final run = [
      for (final (i, w) in waiting.indexed)
        if (!cancelled.contains(i)) w.$2,
    ];
    cancelled.addAll(List.generate(waiting.length, (i) => i));
    for (final r in run) {
      r();
    }
  }
}

class _FakeTimer implements Timer {
  _FakeTimer(this._timers, this._index);

  final _Timers _timers;
  final int _index;

  @override
  void cancel() => _timers.cancelled.add(_index);

  @override
  bool get isActive => !_timers.cancelled.contains(_index);

  @override
  int get tick => 0;
}

void main() {
  group('PlayedClock', () {
    test('steady play credits the seconds played', () {
      final clock = _Clock();
      final played = PlayedClock(startAt: 30, now: clock.now);
      for (var i = 1; i <= 15; i++) {
        clock.add(1);
        played.observe(30.0 + i, playing: true);
      }
      expect(played.hasNews, isTrue);
      final beat = played.take();
      expect(beat.positionSec, 45);
      expect(beat.playedDeltaSec, 15);
      expect(played.hasNews, isFalse);
    });

    test('a jump forward earns nothing, and a moved playhead is news', () {
      final clock = _Clock();
      final played = PlayedClock(now: clock.now);
      clock.add(1);
      played.observe(200, playing: true);
      expect(played.played, 0);
      expect(played.hasNews, isTrue, reason: 'the playhead moved');
      expect(played.take().playedDeltaSec, 0);
      played.moved(10);
      clock.add(1);
      played.observe(11, playing: true);
      expect(played.played, 1);
    });

    test('2x play credits twice the wall clock, and nothing while paused', () {
      final clock = _Clock();
      final played = PlayedClock(now: clock.now);
      for (var i = 1; i <= 5; i++) {
        clock.add(1);
        played.observe(i * 2.0, playing: true);
      }
      expect(played.played, 10);
      clock.add(1);
      played.observe(11, playing: false);
      expect(played.played, 10);
    });

    test('a fraction carries to the next report', () {
      final clock = _Clock();
      final played = PlayedClock(now: clock.now);
      clock.add(1.5);
      played.observe(1.5, playing: true);
      expect(played.take().playedDeltaSec, 1);
      clock.add(0.5);
      played.observe(2, playing: true);
      expect(played.played, 1.0);
      expect(played.take(ended: true), isA<ProgressBeat>().having((b) => b.ended, 'ended', isTrue));
    });
  });

  group('BeatFolder', () {
    test('two reports inside 5 s make one send with the seconds added and the newest position', () async {
      final clock = _Clock();
      final timers = _Timers();
      final sent = <ProgressBeat>[];
      final folder = BeatFolder(now: clock.now, timer: timers.make, send: (b) async => sent.add(b));
      folder.report(const ProgressBeat(positionSec: 15, playedDeltaSec: 15));
      expect(sent, hasLength(1), reason: 'the first goes at once');
      clock.add(2);
      folder.report(const ProgressBeat(positionSec: 18, playedDeltaSec: 3));
      clock.add(1);
      folder.report(const ProgressBeat(positionSec: 20, playedDeltaSec: 2, ended: true));
      clock.add(1);
      folder.report(const ProgressBeat(positionSec: 21, playedDeltaSec: 1));
      expect(sent, hasLength(1));
      expect(timers.waiting.single.$1, const Duration(seconds: 3));
      expect(folder.pending?.playedDeltaSec, 6);
      clock.add(1);
      timers.fireAll();
      await pumpEventQueue();
      expect(sent, hasLength(2));
      expect(sent.last.positionSec, 21);
      expect(sent.last.playedDeltaSec, 6);
      expect(sent.last.ended, isTrue, reason: 'ended survives folding');
      expect(sent.last.toJson(), {'positionSec': 21, 'playedDeltaSec': 6, 'ended': true});
      expect(sent.first.toJson(), {'positionSec': 15, 'playedDeltaSec': 15});
    });

    test('flush sends what waits at once', () async {
      final clock = _Clock();
      final timers = _Timers();
      final sent = <ProgressBeat>[];
      final folder = BeatFolder(now: clock.now, timer: timers.make, send: (b) async => sent.add(b));
      folder.report(const ProgressBeat(positionSec: 5, playedDeltaSec: 5));
      folder.report(const ProgressBeat(positionSec: 6, playedDeltaSec: 1));
      expect(sent, hasLength(1));
      folder.flush();
      expect(sent, hasLength(2));
      expect(folder.pending, isNull);
      folder.flush();
      expect(sent, hasLength(2), reason: 'nothing waits');
    });

    test('a failed send is dropped and the next one goes', () async {
      final clock = _Clock();
      final sent = <ProgressBeat>[];
      var fail = true;
      final folder = BeatFolder(
        now: clock.now,
        timer: _Timers().make,
        send: (b) async {
          if (fail) throw Exception('offline');
          sent.add(b);
        },
      );
      folder.report(const ProgressBeat(positionSec: 5, playedDeltaSec: 5));
      await pumpEventQueue();
      fail = false;
      clock.add(6);
      folder.report(const ProgressBeat(positionSec: 11, playedDeltaSec: 6));
      await pumpEventQueue();
      expect(sent.single.playedDeltaSec, 6, reason: 'the lost beat is not carried on');
    });
  });
}
