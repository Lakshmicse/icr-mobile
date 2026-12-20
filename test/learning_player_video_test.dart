import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/features/learning_player/lesson_models.dart';
import 'package:icr_mobile/features/learning_player/lesson_player_screen.dart';
import 'package:icr_mobile/features/learning_player/widgets/fullscreen_video.dart';
import 'package:icr_mobile/features/learning_player/widgets/lesson_video.dart';
import 'package:video_player/video_player.dart';

import 'helpers/community_fakes.dart' show FakePdfEngine;
import 'helpers/fonts.dart';
import 'learning_player_fakes.dart';

final log = <String>[];
final made = <FakeLessonVideo>[];

/// Addresses whose player fails to load, and how.
final failing = <String, Object>{};

/// Addresses whose player reports buffering at 0:00 while it prepares (the Android plugin does), and those whose
/// loading a test holds.
final buffering = <String>{};
final loadGates = <String, Completer<void>>{};
final orientations = <List<DeviceOrientation>>[];
final uiModes = <SystemUiMode>[];

final t0 = DateTime.utc(2026, 12, 11, 10);
var now = t0;

LessonPlayback playbackWith({
  int position = 30,
  int duration = 600,
  String url = 'https://d1.cloudfront.net/v/a/master.m3u8',
  String format = 'hls',
  DateTime? expiresAt,
  Map<String, String>? cookies,
  String? watermark = learnerName,
  int heartbeat = 15,
}) => LessonPlayback.fromJson(
  videoPlaybackJson(
    position: position,
    duration: duration,
    url: url,
    format: format,
    expiresAt: expiresAt?.toIso8601String(),
    cookies: cookies,
    watermark: watermark,
    heartbeat: heartbeat,
  ),
);

class VideoStage {
  final beats = <ProgressBeat>[];
  int ended = 0;
  int flushed = 0;
  int renewals = 0;
  final handle = LessonVideoHandle();
}

Future<VideoStage> pumpVideo(
  WidgetTester tester,
  LessonPlayback playback, {
  bool learner = true,
  bool autoPlay = false,
  List<LessonPlayback?> renewals = const [],
  String apiBase = 'http://10.0.2.2:3001/api/v1',
  Key? key,
}) async {
  tester.view.physicalSize = const Size(390 * 3, 844 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  final stage = VideoStage();
  final answers = [...renewals];
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Center(
          child: LessonVideo(
            key: key ?? UniqueKey(),
            playback: playback,
            autoPlay: autoPlay,
            apiBase: apiBase,
            now: () => now,
            handle: stage.handle,
            onBeat: learner ? stage.beats.add : null,
            onEnded: () => stage.ended++,
            onFlush: () => stage.flushed++,
            renew: () async {
              stage.renewals++;
              return answers.isEmpty ? null : answers.removeAt(0);
            },
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump();
  return stage;
}

/// [seconds] of play, a second at a time, as the platform reports it.
Future<void> play(WidgetTester tester, FakeLessonVideo video, int seconds) async {
  for (var i = 0; i < seconds; i++) {
    now = now.add(const Duration(seconds: 1));
    video.at(video.value.position.inMilliseconds / 1000 + 1, playing: true);
    await tester.pump(const Duration(seconds: 1));
  }
}

/// Brings the controls back (a tap on the picture waits out the double tap first).
Future<void> showControls(WidgetTester tester) async {
  await tester.tapAt(tester.getCenter(find.byKey(const ValueKey('lesson-video'))));
  await tester.pump(const Duration(milliseconds: 400));
}

void main() {
  setUpAll(loadAppFonts);

  setUp(() {
    log.clear();
    made.clear();
    failing.clear();
    buffering.clear();
    loadGates.clear();
    orientations.clear();
    uiModes.clear();
    now = t0;
    LessonVideo.create = (url, {httpHeaders = const {}, formatHint}) {
      final video = FakeLessonVideo(
        url,
        log,
        httpHeaders: httpHeaders,
        formatHint: formatHint,
        fail: failing[url.toString()],
        bufferFirst: buffering.contains(url.toString()),
        initGate: loadGates[url.toString()],
      );
      made.add(video);
      return video;
    };
    LessonVideo.random = Random(7);
    FullscreenVideo.orient = (o) async => orientations.add(o);
    FullscreenVideo.uiMode = (m) async => uiModes.add(m);
  });

  tearDown(() {
    LessonVideo.reset();
    FullscreenVideo.reset();
  });

  group('the stage', () {
    testWidgets('opens paused where the learner stopped; from the start within 3 s of the end', (tester) async {
      await pumpVideo(tester, playbackWith(position: 30));
      expect(log, ['init https://d1.cloudfront.net/v/a/master.m3u8', 'seek 30']);
      expect(find.byKey(const ValueKey('lesson-video-big-play')), findsOneWidget);
      expect(find.bySemanticsLabel('Play'), findsWidgets);

      log.clear();
      await pumpVideo(tester, playbackWith(position: 598));
      expect(log.where((e) => e.startsWith('seek')), isEmpty);
    });

    testWidgets('sends the pass\'s cookies, says it is HLS, and points a local stream at the app\'s API', (
      tester,
    ) async {
      await pumpVideo(tester, playbackWith(cookies: const {'CloudFront-Policy': 'p', 'CloudFront-Signature': 's'}));
      expect(made.single.httpHeaders, {'Cookie': 'CloudFront-Policy=p; CloudFront-Signature=s'});
      expect(made.single.formatHint, VideoFormat.hls);

      await pumpVideo(tester, playbackWith(url: localStream, format: 'file'));
      expect(made.last.dataSource, 'http://10.0.2.2:3001/api/v1/learning/video/local/asset-1/stream?pass=p1');
      expect(made.last.httpHeaders, isEmpty);
      expect(made.last.formatHint, isNull);
    });

    testWidgets('Play, Pause, back and forward ten seconds', (tester) async {
      await pumpVideo(tester, playbackWith());
      await tester.tap(find.byKey(const ValueKey('lesson-video-big-play')));
      await tester.pump();
      expect(log.last, 'play');
      // The controls stay up for three seconds after Play.
      await tester.tap(find.byKey(const ValueKey('lesson-video-play')));
      await tester.pump();
      expect(log.last, 'pause');
      expect(find.bySemanticsLabel('Back 10 Seconds'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('lesson-video-back10')));
      await tester.pump();
      expect(log.last, 'seek 20');
      await tester.tap(find.byKey(const ValueKey('lesson-video-forward10')));
      await tester.pump();
      expect(log.last, 'seek 30');
      expect(find.text('0:30'), findsOneWidget);
      expect(find.text('10:00'), findsOneWidget);
    });

    testWidgets('the controls hide three seconds after play and come back with a tap', (tester) async {
      await pumpVideo(tester, playbackWith());
      await tester.tap(find.byKey(const ValueKey('lesson-video-big-play')));
      await tester.pump();
      expect(find.byKey(const ValueKey('lesson-video-controls')), findsOneWidget);
      await tester.pump(const Duration(seconds: 3));
      expect(find.byKey(const ValueKey('lesson-video-controls')), findsNothing);
      await showControls(tester);
      expect(find.byKey(const ValueKey('lesson-video-controls')), findsOneWidget);
    });

    testWidgets('the speed chosen is kept for the next lesson', (tester) async {
      await pumpVideo(tester, playbackWith());
      await tester.tap(find.byKey(const ValueKey('lesson-video-speed')));
      await tester.pumpAndSettle();
      expect(find.text('Playback Speed'), findsOneWidget);
      expect(find.text('Normal'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('speed-1.5')));
      await tester.pumpAndSettle();
      expect(log.last, 'speed 1.5');
      expect(LessonVideoPrefs.rate, 1.5);

      log.clear();
      await pumpVideo(tester, playbackWith());
      expect(log, contains('speed 1.5'));
    });

    testWidgets('captions are set and cleared, and the caption is drawn', (tester) async {
      await pumpVideo(tester, playbackWith());
      await tester.tap(find.byKey(const ValueKey('lesson-video-captions')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('caption-en')));
      await tester.pumpAndSettle();
      expect(log.last, startsWith('captions '));
      expect(log.last, isNot('captions off'));
      made.single.say('Welcome to the course.');
      await tester.pump();
      expect(find.text('Welcome to the course.'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('lesson-video-captions')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('caption-off')));
      await tester.pumpAndSettle();
      expect(log.last, 'captions off');
      expect(LessonVideoPrefs.captions, isNull);
    });

    testWidgets('a chapter moves the video, from the sheet or from the page', (tester) async {
      final stage = await pumpVideo(tester, playbackWith());
      await tester.tap(find.byKey(const ValueKey('lesson-video-chapters')));
      await tester.pumpAndSettle();
      expect(find.text('2:00  The plant room'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('chapter-120')));
      await tester.pumpAndSettle();
      expect(log.last, 'seek 120');
      stage.handle.seekTo(65);
      await tester.pump();
      expect(log.last, 'seek 65');
    });

    testWidgets('the viewer\'s name is drawn over the picture and moves every 20 seconds; none on a preview', (
      tester,
    ) async {
      await pumpVideo(tester, playbackWith());
      final mark = find.byKey(const ValueKey('lesson-video-watermark'));
      expect(find.descendant(of: mark, matching: find.text(learnerName)), findsOneWidget);
      final before = tester.widget<AnimatedPositioned>(mark);
      await tester.pump(const Duration(seconds: 20));
      await tester.pump(const Duration(seconds: 3));
      final after = tester.widget<AnimatedPositioned>(mark);
      expect((after.left, after.top), isNot((before.left, before.top)));

      await pumpVideo(tester, playbackWith(watermark: null));
      expect(find.byKey(const ValueKey('lesson-video-watermark')), findsNothing);
    });

    testWidgets('full screen turns the phone sideways and puts it back on leaving', (tester) async {
      await pumpVideo(tester, playbackWith());
      await tester.tap(find.byKey(const ValueKey('lesson-video-fullscreen')));
      await tester.pumpAndSettle();
      expect(orientations, [
        [DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight],
      ]);
      expect(uiModes, [SystemUiMode.immersiveSticky]);
      expect(find.byKey(const ValueKey('lesson-video-fullscreen-page')), findsOneWidget);
      expect(find.byKey(const ValueKey('lesson-video-full')), findsOneWidget);
      expect(find.bySemanticsLabel('Exit Full Screen'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('lesson-video-fullscreen')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('lesson-video-fullscreen-page')), findsNothing);
      expect(orientations.last, isEmpty);
      expect(uiModes.last, SystemUiMode.edgeToEdge);
      expect(find.byKey(const ValueKey('lesson-video')), findsOneWidget);
    });

    testWidgets('a video that ends in full screen leaves it, so Up Next is shown on the page', (tester) async {
      final stage = await pumpVideo(tester, playbackWith());
      await tester.tap(find.byKey(const ValueKey('lesson-video-fullscreen')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('lesson-video-fullscreen-page')), findsOneWidget);
      made.single.end();
      await tester.pumpAndSettle();
      expect(stage.ended, 1);
      expect(find.byKey(const ValueKey('lesson-video-fullscreen-page')), findsNothing);
      expect(orientations.last, isEmpty);
      expect(uiModes.last, SystemUiMode.edgeToEdge);
      expect(find.byKey(const ValueKey('lesson-video')), findsOneWidget);
    });

    testWidgets('a player taken away while in full screen takes the full-screen page with it', (tester) async {
      final shown = ValueNotifier(true);
      addTearDown(shown.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ValueListenableBuilder<bool>(
              valueListenable: shown,
              builder: (context, on, _) =>
                  on ? LessonVideo(playback: playbackWith(), now: () => now) : const Text('Another lesson'),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('lesson-video-fullscreen')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('lesson-video-fullscreen-page')), findsOneWidget);
      shown.value = false;
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('lesson-video-fullscreen-page')), findsNothing);
      expect(find.text('Another lesson'), findsOneWidget);
      expect(orientations.last, isEmpty);
      expect(uiModes.last, SystemUiMode.edgeToEdge);
      expect(tester.takeException(), isNull);
    });
  });

  group('progress', () {
    testWidgets('a heartbeat after 15 s of play, one on pause, one with ended at the end', (tester) async {
      final stage = await pumpVideo(tester, playbackWith());
      await tester.tap(find.byKey(const ValueKey('lesson-video-big-play')));
      await tester.pump();
      await play(tester, made.single, 15);
      expect(stage.beats, hasLength(1));
      expect(stage.beats.single.positionSec, 45);
      expect(stage.beats.single.playedDeltaSec, 15);
      expect(stage.beats.single.ended, isFalse);

      await play(tester, made.single, 4);
      await showControls(tester);
      await tester.tap(find.byKey(const ValueKey('lesson-video-play')));
      await tester.pump();
      expect(stage.beats, hasLength(2));
      expect(stage.beats.last.playedDeltaSec, 4);

      await tester.tap(find.byKey(const ValueKey('lesson-video-big-play')));
      await tester.pump();
      made.single.end();
      await tester.pump();
      expect(stage.beats.last.ended, isTrue);
      expect(stage.beats.last.positionSec, 600);
      expect(stage.ended, 1);
      expect(find.bySemanticsLabel('Play Again'), findsWidgets);
    });

    testWidgets('a move of the playhead is reported a second later, and the app leaving sends what waits', (
      tester,
    ) async {
      final stage = await pumpVideo(tester, playbackWith());
      await tester.tap(find.byKey(const ValueKey('lesson-video-forward10')));
      await tester.pump();
      expect(stage.beats, isEmpty);
      await tester.pump(const Duration(seconds: 1));
      expect(stage.beats.single.positionSec, 40);
      expect(stage.beats.single.playedDeltaSec, 0);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump();
      expect(stage.flushed, 1);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    });

    testWidgets('nothing is reported for someone who is not a learner', (tester) async {
      final stage = await pumpVideo(tester, playbackWith(), learner: false);
      await tester.tap(find.byKey(const ValueKey('lesson-video-big-play')));
      await tester.pump();
      await play(tester, made.single, 16);
      made.single.end();
      await tester.pump();
      expect(stage.beats, isEmpty);
      expect(stage.ended, 1);
    });
    testWidgets('a player still loading reports nothing: leaving or the app going away keeps the saved place', (
      tester,
    ) async {
      const a = 'https://d1.cloudfront.net/v/a/master.m3u8';
      buffering.add(a);
      loadGates[a] = Completer<void>();
      final stage = await pumpVideo(tester, playbackWith(position: 30));
      expect(made.single.value.isBuffering, isTrue, reason: 'the platform has spoken while preparing');
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      expect(stage.beats, isEmpty, reason: 'nothing was played and the playhead never moved');

      // Leaving the lesson before the video has loaded.
      await tester.pumpWidget(const MaterialApp(home: Text('Another lesson')));
      await tester.pump();
      expect(stage.beats.where((b) => b.positionSec == 0), isEmpty);
      expect(stage.beats, isEmpty);
    });
  });

  group('the pass', () {
    testWidgets('a new pass a minute before this one runs out: the same address keeps the player', (tester) async {
      final stage = await pumpVideo(
        tester,
        playbackWith(expiresAt: t0.add(const Duration(minutes: 2))),
        renewals: [playbackWith(expiresAt: t0.add(const Duration(minutes: 4)))],
      );
      await tester.pump(const Duration(seconds: 59));
      expect(stage.renewals, 0);
      await tester.pump(const Duration(seconds: 2));
      expect(stage.renewals, 1);
      await tester.pump();
      expect(made, hasLength(1));
    });

    testWidgets('a new address loads again at the playhead', (tester) async {
      final stage = await pumpVideo(
        tester,
        playbackWith(expiresAt: t0.add(const Duration(minutes: 2))),
        renewals: [playbackWith(url: 'https://d1.cloudfront.net/v/b/master.m3u8')],
      );
      await tester.pump(const Duration(seconds: 61));
      await tester.pump();
      await tester.pump();
      expect(stage.renewals, 1);
      expect(made, hasLength(2));
      expect(made.first.disposed, isTrue);
      expect(log.skip(2), [
        'dispose https://d1.cloudfront.net/v/a/master.m3u8',
        'init https://d1.cloudfront.net/v/b/master.m3u8',
        'seek 30',
      ]);
    });

    testWidgets('a new pass with the same address and new cookies loads again at the playhead with them', (
      tester,
    ) async {
      final stage = await pumpVideo(
        tester,
        playbackWith(
          expiresAt: t0.add(const Duration(minutes: 2)),
          cookies: const {'CloudFront-Policy': 'p1', 'CloudFront-Signature': 's1'},
        ),
        renewals: [
          playbackWith(
            expiresAt: t0.add(const Duration(minutes: 4)),
            cookies: const {'CloudFront-Policy': 'p2', 'CloudFront-Signature': 's2'},
          ),
        ],
      );
      await tester.pump(const Duration(seconds: 61));
      await tester.pump();
      await tester.pump();
      expect(stage.renewals, 1);
      expect(made, hasLength(2), reason: 'the player sends its cookies itself, fixed when it is made');
      expect(made.first.disposed, isTrue);
      expect(made.last.dataSource, made.first.dataSource);
      expect(made.last.httpHeaders, {'Cookie': 'CloudFront-Policy=p2; CloudFront-Signature=s2'});
      expect(log.skip(2), [
        'dispose https://d1.cloudfront.net/v/a/master.m3u8',
        'init https://d1.cloudfront.net/v/a/master.m3u8',
        'seek 30',
      ]);
    });

    testWidgets('a reload that fails while loading leaves the playhead, so Try Again carries on from there', (
      tester,
    ) async {
      const b = 'https://d1.cloudfront.net/v/b/master.m3u8';
      const c = 'https://d1.cloudfront.net/v/c/master.m3u8';
      failing[b] = PlatformException(code: 'VideoError', message: 'Source error');
      buffering.add(b);
      final stage = await pumpVideo(
        tester,
        playbackWith(position: 30),
        renewals: [
          playbackWith(url: b),
          playbackWith(url: c),
        ],
      );
      await tester.tap(find.byKey(const ValueKey('lesson-video-big-play')));
      await tester.pump();
      await play(tester, made.single, 15);
      expect(stage.beats.last.positionSec, 45);

      // The stream fails; the new pass's player reports 0:00 while preparing, then fails too.
      made.single.error('Source error');
      await tester.pump();
      await tester.pump();
      await tester.pump();
      expect(stage.renewals, 1);
      expect(made, hasLength(2));
      expect(find.text('This video could not be played.'), findsOneWidget);

      log.clear();
      await tester.tap(find.byKey(const ValueKey('lesson-video-retry')));
      await tester.pump();
      await tester.pump();
      await tester.pump();
      expect(stage.renewals, 2);
      expect(log, containsAllInOrder(['init $c', 'seek 45', 'play']));
      expect(stage.beats.where((b) => b.positionSec == 0), isEmpty);
    });

    testWidgets('a player that fails asks for a new pass once, then says the session ended, and Try Again recovers', (
      tester,
    ) async {
      failing['https://d1.cloudfront.net/v/a/master.m3u8'] = PlatformException(
        code: 'VideoError',
        message: 'Source error',
      );
      final stage = await pumpVideo(
        tester,
        playbackWith(expiresAt: t0.subtract(const Duration(minutes: 1))),
        renewals: [
          null,
          playbackWith(url: 'https://d1.cloudfront.net/v/b/master.m3u8'),
        ],
      );
      await tester.pump();
      expect(stage.renewals, 1);
      expect(
        find.text('Your viewing session has ended. Try again to carry on from where you stopped.'),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('lesson-video-retry')));
      await tester.pump();
      await tester.pump();
      await tester.pump();
      expect(stage.renewals, 2);
      expect(log, containsAllInOrder(['init https://d1.cloudfront.net/v/b/master.m3u8', 'play']));
      expect(find.byKey(const ValueKey('lesson-video-error')), findsNothing);
    });

    testWidgets(
      'a failure with a live pass says the video could not be played; a phone that cannot decode it says so',
      (tester) async {
        failing['https://d1.cloudfront.net/v/a/master.m3u8'] = PlatformException(code: 'VideoError');
        await pumpVideo(tester, playbackWith());
        await tester.pump();
        expect(find.text('This video could not be played.'), findsOneWidget);
        expect(find.byKey(const ValueKey('lesson-video-retry')), findsOneWidget);

        failing.clear();
        await pumpVideo(tester, playbackWith());
        made.last.error('MediaCodecVideoRenderer error, index=0, format=Format(1, null, video/hevc)');
        await tester.pump();
        await tester.pump();
        expect(find.text('This video could not be played on this phone.'), findsOneWidget);
        expect(find.byKey(const ValueKey('lesson-video-retry')), findsNothing);
      },
    );
  });

  group('Up Next, on the page', () {
    Future<FakeLessons> pumpPage(WidgetTester tester, {LessonWorkspace? workspace}) async {
      tester.view.physicalSize = const Size(390 * 3, 844 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final lessons = FakeLessons(workspace: workspace);
      await tester.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          home: LessonPlayerScreen(
            code: courseCode,
            lessonId: 'l2',
            onBack: () {},
            repository: lessons,
            pdf: () => FakePdfEngine(),
            device: RecordingDevice(),
            open: (_, _) async {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      return lessons;
    }

    testWidgets('counts down from 5 and opens the next lesson; the ended report goes at once', (tester) async {
      final lessons = await pumpPage(tester);
      made.last.end();
      await tester.pump();
      await tester.pump();
      expect(find.byKey(const ValueKey('next-lesson-card')), findsOneWidget);
      expect(find.text('Up Next'), findsOneWidget);
      expect(find.text('The maintenance plan'), findsWidgets);
      expect(find.text('Starts in 5 seconds'), findsOneWidget);
      expect(lessons.beats.last.$1, 'l2');
      expect(lessons.beats.last.$2.ended, isTrue);
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Starts in 4 seconds'), findsOneWidget);
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
      expect(lessons.log, contains('playback l3'));
      expect(find.byKey(const ValueKey('lesson-article')), findsOneWidget);
    });

    testWidgets('Cancel stops the count; Stay on This Lesson closes the card', (tester) async {
      final lessons = await pumpPage(tester);
      made.last.end();
      await tester.pump();
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('next-lesson-cancel')));
      await tester.pump();
      expect(find.text('Stay on This Lesson'), findsOneWidget);
      expect(find.text('Play Now'), findsOneWidget);
      await tester.pump(const Duration(seconds: 6));
      expect(lessons.log, isNot(contains('playback l3')));
      await tester.tap(find.byKey(const ValueKey('next-lesson-cancel')));
      await tester.pump();
      expect(find.byKey(const ValueKey('next-lesson-card')), findsNothing);
    });

    testWidgets('no card when the next lesson is closed', (tester) async {
      final mods = [
        for (final m in jsonDecode(jsonEncode(workspaceJson()['modules'])) as List) (m as Map).cast<String, dynamic>(),
      ];
      ((mods[1]['lessons'] as List).first as Map)['locked'] = 'NOT_READY';
      await pumpPage(tester, workspace: makeWorkspace(modules: mods));
      made.last.end();
      await tester.pump();
      await tester.pump();
      expect(find.byKey(const ValueKey('next-lesson-card')), findsNothing);
      expect(find.text('This lesson is not ready yet.'), findsOneWidget, reason: 'the sentence under Next Lesson');
    });
  });
}
