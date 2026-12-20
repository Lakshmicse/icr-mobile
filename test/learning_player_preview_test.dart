import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/config.dart';
import 'package:icr_mobile/features/learning_player/lesson_models.dart';
import 'package:icr_mobile/features/learning_player/lesson_preview_sheet.dart';
import 'package:icr_mobile/features/learning_player/widgets/lesson_video.dart';
import 'package:icr_mobile/features/site/html_view.dart';

import 'helpers/community_fakes.dart' show FakePdfEngine;
import 'helpers/fonts.dart';
import 'learning_player_fakes.dart';

final videoLog = <String>[];
final opened = <String>[];
late FakePdfEngine pdf;

LessonPlayback videoPreview() =>
    LessonPlayback.fromJson(videoPlaybackJson(access: 'PREVIEW', position: 0, watermark: null, completed: false));

LessonPlayback notesPreview({bool document = true}) =>
    LessonPlayback.fromJson(notesPlaybackJson(access: 'PREVIEW', document: document));

/// The course page with one outline row that opens the preview, as P21's course page will.
Future<FakeLessons> pumpCourse(
  WidgetTester tester, {
  required List<Object> answers,
  String lessonId = 'l2',
  String title = 'Walking the building',
  String? enrolLabel,
  VoidCallback? onEnrol,
  FakeLessons? lessons,
}) async {
  tester.view.physicalSize = const Size(390 * 3, 844 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  final source = (lessons ?? FakeLessons())..previews[lessonId] = answers;
  await tester.pumpWidget(
    MaterialApp(
      key: UniqueKey(),
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            key: const ValueKey('outline-row'),
            onPressed: () => showLessonPreview(
              context,
              code: courseCode,
              lessonId: lessonId,
              title: title,
              enrolLabel: enrolLabel,
              onEnrol: onEnrol,
              repository: source,
              pdf: () => pdf,
              open: (context, uri) async => opened.add(uri.toString()),
            ),
            child: const Text('Preview'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.byKey(const ValueKey('outline-row')));
  // The page slides up, the preview is read, the player loads.
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  return source;
}

void main() {
  setUpAll(loadAppFonts);

  setUp(() {
    videoLog.clear();
    opened.clear();
    pdf = FakePdfEngine(pages: 2);
    LessonVideo.create = (url, {httpHeaders = const {}, formatHint}) =>
        FakeLessonVideo(url, videoLog, httpHeaders: httpHeaders, formatHint: formatHint);
  });

  tearDown(LessonVideo.reset);

  testWidgets(
    'a video preview names itself, asks for the pass only once open, and plays at once with nothing recorded',
    (tester) async {
      final lessons = await pumpCourse(tester, answers: [videoPreview()]);
      expect(find.byKey(const ValueKey('lesson-preview')), findsOneWidget);
      expect(find.text('Free Preview'), findsOneWidget);
      expect(find.text('Walking the building'), findsOneWidget);
      expect(lessons.log, ['preview FMOMS l2'], reason: 'the open preview route, never the learner playback');

      expect(find.byKey(const ValueKey('preview-video-l2')), findsOneWidget);
      expect(videoLog, contains('play'), reason: 'a preview starts by itself');
      expect(find.byKey(const ValueKey('lesson-video-watermark')), findsNothing, reason: 'no viewer name on a preview');
      expect(find.text(learnerName), findsNothing);

      // A minute of watching writes nothing.
      for (var i = 0; i < 40; i++) {
        await tester.pump(const Duration(seconds: 1));
      }
      expect(lessons.beats, isEmpty);
      expect(lessons.log.where((l) => l.startsWith('progress')), isEmpty);
      expect(find.byKey(const ValueKey('preview-enrol')), findsNothing, reason: 'no button without one handed in');

      await tester.tap(find.byKey(const ValueKey('preview-close')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('lesson-preview')), findsNothing);
      expect(videoLog.where((l) => l.startsWith('dispose')), hasLength(1), reason: 'closing the sheet stops the video');
    },
  );

  testWidgets('a notes preview draws its PDF in the reader with no viewer name', (tester) async {
    final lessons = await pumpCourse(tester, lessonId: 'l3', title: 'The maintenance plan', answers: [notesPreview()]);
    await tester.pumpAndSettle();
    expect(lessons.log, ['preview FMOMS l3', 'document $documentUrl']);
    expect(pdf.opened, hasLength(1));
    expect(find.byKey(const ValueKey('lesson-pdf-page-pill')), findsOneWidget);
    expect(find.text(learnerName), findsNothing);
    expect(find.byKey(const ValueKey('lesson-video')), findsNothing);
  });

  testWidgets('a notes PDF that will not load asks for the preview again and tries once more', (tester) async {
    final lessons = FakeLessons()
      ..documentAnswers = [
        Exception('expired'),
        Uint8List.fromList(const [37, 80, 68, 70]),
      ];
    await pumpCourse(
      tester,
      lessons: lessons,
      lessonId: 'l3',
      title: 'The maintenance plan',
      answers: [notesPreview()],
    );
    await tester.pumpAndSettle();
    expect(lessons.log, ['preview FMOMS l3', 'document $documentUrl', 'preview FMOMS l3', 'document $documentUrl']);
    expect(pdf.opened, hasLength(1));
  });

  testWidgets('a notes PDF that fails twice offers Try Again, which opens the preview afresh', (tester) async {
    final lessons = FakeLessons()..documentAnswers = [Exception('expired'), Exception('expired'), Uint8List(4)];
    await pumpCourse(
      tester,
      lessons: lessons,
      lessonId: 'l3',
      title: 'The maintenance plan',
      answers: [notesPreview()],
    );
    await tester.pumpAndSettle();
    expect(pdf.opened, isEmpty);
    expect(find.text('Try Again'), findsOneWidget);
    await tester.tap(find.text('Try Again'));
    await tester.pumpAndSettle();
    expect(lessons.log.where((l) => l.startsWith('preview')), hasLength(3));
    expect(pdf.opened, hasLength(1));
  });

  testWidgets('notes with no PDF are drawn as the page, and their links open', (tester) async {
    await pumpCourse(tester, lessonId: 'l3', title: 'The maintenance plan', answers: [notesPreview(document: false)]);
    await tester.pumpAndSettle();
    expect(find.byType(HtmlView), findsOneWidget);
    expect(pdf.opened, isEmpty);
    tester.widget<HtmlView>(find.byType(HtmlView)).onLink!('/learning/courses');
    expect(opened, [AppConfig.sitePage('/learning/courses').toString()]);
  });

  testWidgets('too many previews says so with no button', (tester) async {
    await pumpCourse(tester, answers: [const PreviewRateLimited()]);
    await tester.pumpAndSettle();
    expect(find.text('Too many previews in a short time. Please try again in a minute.'), findsOneWidget);
    expect(find.text('Try Again'), findsNothing);
    expect(find.byKey(const ValueKey('lesson-video')), findsNothing);
  });

  testWidgets('a preview that will not open offers Try Again, which reads it again', (tester) async {
    final lessons = await pumpCourse(tester, answers: [Exception('offline'), videoPreview()]);
    await tester.pumpAndSettle();
    expect(find.text('This preview is not available right now.'), findsOneWidget);
    await tester.tap(find.text('Try Again'));
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(lessons.log, ['preview FMOMS l2', 'preview FMOMS l2']);
    expect(find.byKey(const ValueKey('preview-video-l2')), findsOneWidget);
    expect(find.byKey(const ValueKey('preview-failed')), findsNothing);
  });

  testWidgets('a quiz is never a free preview', (tester) async {
    await pumpCourse(
      tester,
      lessonId: 'l4',
      title: 'Check what you know',
      answers: [LessonPlayback.fromJson(quizPlaybackJson(access: 'PREVIEW'))],
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('preview-failed')), findsOneWidget);
    expect(find.byKey(const ValueKey('quiz-start')), findsNothing);
    expect(find.byKey(const ValueKey('quiz-submit')), findsNothing);
  });

  testWidgets("the course page's own button sits under the preview, and closes it before it runs", (tester) async {
    var enrolled = 0;
    var openWhenCalled = true;
    await pumpCourse(tester, answers: [videoPreview()], enrolLabel: 'Enrol Now', onEnrol: () => enrolled++);
    expect(find.text('Like what you see? The rest of the course is waiting.'), findsOneWidget);
    expect(find.text('Enrol Now'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('preview-enrol')));
    openWhenCalled = find.byKey(const ValueKey('lesson-preview')).evaluate().isNotEmpty;
    await tester.pumpAndSettle();
    expect(enrolled, 1);
    expect(openWhenCalled, isTrue, reason: 'the route is popped, then the callback runs; the page leaves after');
    expect(find.byKey(const ValueKey('lesson-preview')), findsNothing);
  });
}
