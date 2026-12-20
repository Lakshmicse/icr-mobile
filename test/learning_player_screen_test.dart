import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/api/api_error.dart';
import 'package:icr_mobile/core/config.dart';
import 'package:icr_mobile/features/learning_player/lesson_models.dart';
import 'package:icr_mobile/features/learning_player/lesson_player_screen.dart';
import 'package:icr_mobile/features/learning_player/resource_viewer_screen.dart';
import 'package:icr_mobile/features/learning_player/widgets/fullscreen_video.dart';
import 'package:icr_mobile/features/learning_player/widgets/lesson_styles.dart';
import 'package:icr_mobile/features/learning_player/widgets/lesson_video.dart';
import 'package:icr_mobile/features/site/html_view.dart';

import 'helpers/community_fakes.dart' show FakePdfEngine;
import 'helpers/fonts.dart';
import 'helpers/layout_audit.dart';
import 'learning_player_fakes.dart';

/// What the page opened, as full addresses.
final opened = <String>[];
final videoLog = <String>[];

/// Every player the page made, and whether the next ones fail to load.
final videos = <FakeLessonVideo>[];
var videosFail = false;
late RecordingDevice device;
late FakePdfEngine pdf;

String site(String path) => AppConfig.sitePage(path).toString();

/// The course's sections with each lesson edited.
List<Map<String, dynamic>> modulesWhere(void Function(Map<String, dynamic> lesson) edit) {
  final mods = [
    for (final m in jsonDecode(jsonEncode(workspaceJson()['modules'])) as List) (m as Map).cast<String, dynamic>(),
  ];
  for (final m in mods) {
    for (final l in m['lessons'] as List) {
      edit((l as Map).cast<String, dynamic>());
    }
  }
  return mods;
}

Future<FakeLessons> pumpPlayer(
  WidgetTester tester, {
  FakeLessons? lessons,
  String lessonId = 'l2',
  Size size = const Size(390, 844),
  double textScale = 1,
  ReviewsBuilder? reviewsBuilder,
  bool settle = true,
}) async {
  tester.view.physicalSize = size * 3;
  tester.view.devicePixelRatio = 3;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  final source = lessons ?? FakeLessons();
  await tester.pumpWidget(
    MaterialApp(
      // A new page each time, not the last one handed new settings.
      key: UniqueKey(),
      home: LessonPlayerScreen(
        code: courseCode,
        lessonId: lessonId,
        onBack: () => opened.add('back'),
        repository: source,
        device: device,
        pdf: () => pdf,
        reviewsBuilder: reviewsBuilder,
        open: (context, uri) async => opened.add(uri.toString()),
      ),
    ),
  );
  if (settle) await tester.pumpAndSettle();
  return source;
}

Finder inCurriculum(Finder f) => find.descendant(of: find.byKey(const ValueKey('lesson-curriculum')), matching: f);

Future<void> openContent(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('lesson-curriculum-toggle')));
  await tester.pumpAndSettle();
}

Future<void> tapVisible(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await tester.pumpAndSettle();
}

/// Every string drawn as a Text.
List<String> drawnWords(WidgetTester tester) => [
  for (final t in tester.widgetList<Text>(find.byType(Text))) t.data ?? t.textSpan?.toPlainText() ?? '',
];

bool buttonEnabled(WidgetTester tester, Key key) {
  final button = tester.widget<LessonButton>(find.byKey(key));
  return button.onPressed != null;
}

void main() {
  setUpAll(loadAppFonts);

  setUp(() {
    opened.clear();
    videoLog.clear();
    videos.clear();
    videosFail = false;
    device = RecordingDevice();
    pdf = FakePdfEngine(pages: 2);
    LessonVideo.create = (url, {httpHeaders = const {}, formatHint}) {
      final video = FakeLessonVideo(
        url,
        videoLog,
        httpHeaders: httpHeaders,
        formatHint: formatHint,
        fail: videosFail ? Exception('Source error') : null,
      );
      videos.add(video);
      return video;
    };
    FullscreenVideo.orient = (_) async {};
    FullscreenVideo.uiMode = (_) async {};
  });

  tearDown(() {
    LessonVideo.reset();
    FullscreenVideo.reset();
  });

  group('the page', () {
    testWidgets('the bar names the course and opens its page; a video lesson opens paused where it stopped', (
      tester,
    ) async {
      final lessons = await pumpPlayer(tester);
      expect(lessons.log, ['workspace FMOMS', 'playback l2']);
      expect(find.text(courseTitle), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('lesson-course-title')));
      expect(opened, [site('/learning/professional-development/FMOMS')]);

      expect(find.text('Section 1: Getting Started · Lesson 2 of 5'), findsOneWidget);
      expect(find.byKey(const ValueKey('lesson-title')), findsOneWidget);
      expect(find.text('Walking the building'), findsWidgets);
      expect(find.text('10:00'), findsWidgets);
      expect(find.byKey(const ValueKey('lesson-video')), findsOneWidget);
      expect(videoLog.first, startsWith('init http://localhost:3001/api/v1/learning/video/local/asset-1'));
      expect(videoLog, contains('seek 30'));
      expect(videoLog, isNot(contains('play')), reason: 'nothing starts by itself');
      expect(find.byKey(const ValueKey('lesson-video-big-play')), findsOneWidget);
    });

    testWidgets('chips: Notes and Free Preview, Quiz with its questions, a done video\'s length and Completed', (
      tester,
    ) async {
      await pumpPlayer(tester, lessonId: 'l3');
      Finder chip(String label) =>
          find.descendant(of: find.byKey(const ValueKey('lesson-chips')), matching: find.text(label));
      expect(chip('Notes'), findsOneWidget);
      expect(chip('Free Preview'), findsOneWidget);
      expect(chip('Completed'), findsNothing);
      expect(find.text('Section 2: Running the Building · Lesson 3 of 5'), findsOneWidget);

      await pumpPlayer(tester, lessonId: 'l4');
      expect(chip('Quiz · 2 Questions'), findsOneWidget);

      await pumpPlayer(tester, lessonId: 'l1');
      expect(chip('4:10'), findsOneWidget);
      expect(chip('Completed'), findsOneWidget);
    });

    testWidgets('Previous and Next Lesson move in place; a lesson kept in order opens once this one is done', (
      tester,
    ) async {
      final done = makeWorkspace(
        done: 2,
        percent: 40,
        modules: modulesWhere((l) {
          if (l['id'] == 'l3') l['completedAt'] = '2026-12-11T10:00:00Z';
          if (l['id'] == 'l4') l['locked'] = null;
        }),
      );
      final lessons = FakeLessons()..workspaceAnswers.add(done);
      await pumpPlayer(tester, lessons: lessons);
      await tapVisible(tester, find.byKey(const ValueKey('lesson-previous')));
      expect(lessons.log.last, 'playback l1');
      expect(find.text('Section 1: Getting Started · Lesson 1 of 5'), findsOneWidget);
      expect(find.byKey(const ValueKey('lesson-previous')), findsNothing, reason: 'the first lesson has none');

      await tapVisible(tester, find.byKey(const ValueKey('lesson-next')));
      await tapVisible(tester, find.byKey(const ValueKey('lesson-next')));
      expect(lessons.log, contains('playback l3'));
      expect(find.byKey(const ValueKey('lesson-article')), findsOneWidget);

      // The quiz after the notes is kept closed until the notes are done.
      expect(buttonEnabled(tester, const ValueKey('lesson-next')), isFalse);
      expect(find.text('Finish the lesson before this one to open it.'), findsOneWidget);

      lessons.completeGate = Completer<void>();
      await tapVisible(tester, find.byKey(const ValueKey('lesson-mark-done')));
      expect(find.text('Saving…'), findsOneWidget);
      lessons.completeGate!.complete();
      await tester.pumpAndSettle();
      expect(lessons.log, contains('complete l3'));
      expect(find.byKey(const ValueKey('lesson-done')), findsOneWidget);
      expect(find.text('Lesson Done'), findsOneWidget);
      expect(buttonEnabled(tester, const ValueKey('lesson-next')), isTrue);
      expect(find.byKey(const ValueKey('lesson-next-lock')), findsNothing);
      expect(
        lessons.log.where((e) => e == 'workspace FMOMS'),
        hasLength(2),
        reason: 'read again once a lesson is done',
      );

      await openContent(tester);
      final notesRow = find
          .ancestor(of: inCurriculum(find.text('The maintenance plan')), matching: find.byType(Row))
          .first;
      expect(find.descendant(of: notesRow, matching: find.byIcon(Icons.check_circle)), findsOneWidget);
      expect(find.text('2 of 5 lessons done'), findsOneWidget);
    });
  });

  group('course content', () {
    testWidgets('the row counts, opens, marks the current, done and closed lessons, and opens what it may', (
      tester,
    ) async {
      final lessons = await pumpPlayer(tester);
      expect(find.text('Course Content'), findsOneWidget);
      expect(find.text('1 of 5 lessons done'), findsOneWidget);
      expect(find.text('20%'), findsOneWidget);
      expect(find.text('Section 1: Getting Started'), findsNothing);
      await openContent(tester);
      expect(find.text('Section 1: Getting Started'), findsOneWidget);
      expect(find.text('Section 2: Running the Building'), findsOneWidget);

      final current = tester.widget<Material>(
        find.ancestor(of: inCurriculum(find.text('Walking the building')), matching: find.byType(Material)).first,
      );
      expect(current.color, LessonStyle.currentTint);
      expect(inCurriculum(find.byIcon(Icons.check_circle)), findsOneWidget);
      expect(
        inCurriculum(find.byIcon(Icons.lock_outline)),
        findsNWidgets(3),
        reason: 'two lessons and the certificate',
      );
      expect(find.text('Video · 4:10'), findsOneWidget);
      expect(find.text('Quiz · 2 questions'), findsOneWidget);
      expect(find.text('Video · 1:04:10'), findsOneWidget);

      await tapVisible(tester, inCurriculum(find.text('Planned maintenance')));
      expect(find.text('Finish the lesson before this one to open it.'), findsOneWidget);
      expect(lessons.log.where((e) => e.startsWith('playback')), [
        'playback l2',
      ], reason: 'a closed lesson does not open');

      await tapVisible(tester, find.byKey(const ValueKey('lesson-row-resources-l2')));
      expect(find.bySemanticsLabel('Resources for Walking the building'), findsOneWidget);
      expect(find.byKey(const ValueKey('lesson-row-resource-r1')), findsOneWidget);
      expect(find.text('Opens outside the app'), findsOneWidget);
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();

      await tapVisible(tester, inCurriculum(find.text('The maintenance plan')));
      expect(lessons.log, contains('playback l3'));
      expect(find.text('Section 2: Running the Building · Lesson 3 of 5'), findsOneWidget);
    });

    testWidgets('the certificate line: the lessons left, or View Certificate', (tester) async {
      await pumpPlayer(tester);
      await openContent(tester);
      expect(find.byKey(const ValueKey('lesson-certificate-progress')), findsOneWidget);
      expect(find.text('1/5 lessons'), findsOneWidget);

      await pumpPlayer(
        tester,
        lessons: FakeLessons(workspace: makeWorkspace(certificate: {'certificateId': 'cert-1', 'issuedAt': null})),
      );
      await openContent(tester);
      await tapVisible(tester, find.byKey(const ValueKey('lesson-certificate-link')));
      expect(opened.last, site('/learning/courses/FMOMS/certificate'));
    });
  });

  group('course content, moving on', () {
    testWidgets('Next into a section that was closed: the list opens on the lesson now being watched', (tester) async {
      Map<String, dynamic> section(String id, String title, List<Map<String, dynamic>> lessons) => {
        'id': id,
        'title': title,
        'sortOrder': 0,
        'completedAt': null,
        'lessons': lessons,
      };
      final lessons = FakeLessons(
        workspace: makeWorkspace(
          modules: [
            section('m1', 'Getting Started', [
              lessonJson('l1', 'VIDEO', 'Welcome to the course', duration: 250, completedAt: '2026-12-01T09:00:00Z'),
              lessonJson('l2', 'VIDEO', 'Walking the building', duration: 600),
            ]),
            section('m2', 'Running the Building', [lessonJson('l3', 'ARTICLE', 'The maintenance plan')]),
            section('m3', 'Checking the Work', [lessonJson('l4', 'QUIZ', 'Check what you know', questions: 2)]),
            section('m4', 'Planning Ahead', [lessonJson('l5', 'VIDEO', 'Planned maintenance', duration: 3850)]),
          ],
        ),
      );
      await pumpPlayer(tester, lessons: lessons, lessonId: 'l3');
      await openContent(tester);
      expect(inCurriculum(find.text('The maintenance plan')), findsOneWidget);
      expect(
        inCurriculum(find.text('Check what you know')),
        findsNothing,
        reason: 'a long course opens only on the section being read',
      );

      await tapVisible(tester, find.byKey(const ValueKey('lesson-next')));
      expect(lessons.log.last, 'playback l4');
      if (inCurriculum(find.text('Section 3: Checking the Work')).evaluate().isEmpty) await openContent(tester);
      final row = inCurriculum(find.text('Check what you know'));
      expect(row, findsOneWidget, reason: 'the section holding the lesson is open');
      final current = tester.widget<Material>(find.ancestor(of: row, matching: find.byType(Material)).first);
      expect(current.color, LessonStyle.currentTint);
      expect(tester.getRect(row).bottom, lessThanOrEqualTo(844), reason: 'scrolled into view');
    });
  });

  group('a finished course', () {
    testWidgets('the band offers the certificate and a review, which opens the Reviews tab', (tester) async {
      final lessons = FakeLessons(
        workspace: makeWorkspace(status: 'COMPLETED', done: 5, percent: 100, certificate: {'certificateId': 'c'}),
      )..reviewAnswers = [twoReviews];
      await pumpPlayer(tester, lessons: lessons);
      expect(find.text('You Have Finished This Course'), findsOneWidget);
      expect(find.text('Course finished. Your certificate is ready.'), findsOneWidget);
      await tapVisible(tester, find.byKey(const ValueKey('finished-certificate')));
      expect(opened.last, site('/learning/courses/FMOMS/certificate'));

      await tapVisible(tester, find.byKey(const ValueKey('finished-review')));
      expect(lessons.log.last, 'reviews FMOMS');
      expect(find.textContaining('Clear and practical.', findRichText: true), findsOneWidget);
      await tapVisible(tester, find.byKey(const ValueKey('lesson-write-review')));
      expect(opened.last, site('/learning/professional-development/FMOMS'));
    });

    testWidgets('without a certificate the band says what CPD was added; an unfinished course has no band', (
      tester,
    ) async {
      await pumpPlayer(tester, lessons: FakeLessons(workspace: makeWorkspace(done: 5, total: 5, percent: 100)));
      expect(find.text('Course finished. 4 CPD credits were added to your record.'), findsOneWidget);
      await pumpPlayer(tester);
      expect(find.byKey(const ValueKey('course-finished')), findsNothing);
    });
  });

  group('notes', () {
    testWidgets('the PDF is drawn with the reader\'s name over each page, and Download PDF saves it', (tester) async {
      final lessons = await pumpPlayer(tester, lessonId: 'l3');
      expect(lessons.log, contains('document $documentUrl'));
      expect(pdf.opened, hasLength(1));
      final names = tester.widgetList(find.text(learnerName)).length;
      expect(names, greaterThanOrEqualTo(3));
      expect(names % 3, 0, reason: 'three lines on every page drawn');
      expect(find.text('Page 1 of 2'), findsOneWidget);
      expect(
        find.textContaining('cannot be downloaded'),
        findsNothing,
        reason: 'the website\'s view-only line is left out',
      );

      await tapVisible(tester, find.byKey(const ValueKey('lesson-article-download')));
      expect(device.saved.single.fileName, 'Maintenance plan.pdf');
      expect(device.saved.single.mimeType, 'application/pdf');
      expect(device.saved.single.bytes, Uint8List.fromList(const [37, 80, 68, 70]));
      expect(find.text('Saved Maintenance plan.pdf.'), findsOneWidget);
    });

    testWidgets('a pass that ran out is renewed once; a second failure says so', (tester) async {
      final refused = ApiError('The pass has run out.', statusCode: 403);
      final once = FakeLessons()
        ..documentAnswers = [
          refused,
          Uint8List.fromList(const [1]),
        ];
      await pumpPlayer(tester, lessons: once, lessonId: 'l3');
      expect(once.log.where((e) => e == 'playback l3'), hasLength(2));
      expect(once.log.where((e) => e.startsWith('document')), hasLength(2));
      expect(pdf.opened, hasLength(1));

      final twice = FakeLessons()..documentAnswers = [refused];
      await pumpPlayer(tester, lessons: twice, lessonId: 'l3');
      expect(find.text('This document could not be opened.'), findsOneWidget);
      await tapVisible(tester, find.byKey(const ValueKey('lesson-article-download')));
      expect(find.text('We could not download this PDF. Try again.'), findsOneWidget);
      expect(device.saved, isEmpty);
    });

    testWidgets('notes written as text are drawn as text; a failed Mark as Done says so', (tester) async {
      final lessons = FakeLessons()
        ..playbacks['l3'] = [LessonPlayback.fromJson(notesPlaybackJson(document: false))]
        ..completeAnswers = [ApiError('Something broke on our side.', statusCode: 500)];
      await pumpPlayer(tester, lessons: lessons, lessonId: 'l3');
      expect(find.byType(HtmlView), findsOneWidget);
      expect(find.textContaining('Plan the work, then work the plan.', findRichText: true), findsOneWidget);
      expect(find.byKey(const ValueKey('lesson-article-download')), findsNothing);
      await tapVisible(tester, find.byKey(const ValueKey('lesson-mark-done')));
      expect(find.text('We could not save that. Try again.'), findsOneWidget);
      expect(find.text('Something broke on our side.'), findsNothing);
    });

    testWidgets('a Mark as Done the API refuses shows the API\'s own sentence', (tester) async {
      final lessons = FakeLessons()
        ..completeAnswers = [ApiError('Access to this course ended on 1 December 2026.', statusCode: 403)];
      await pumpPlayer(tester, lessons: lessons, lessonId: 'l3');
      await tapVisible(tester, find.byKey(const ValueKey('lesson-mark-done')));
      expect(find.text('Access to this course ended on 1 December 2026.'), findsOneWidget);
      expect(find.text('We could not save that. Try again.'), findsNothing);
      expect(find.byKey(const ValueKey('lesson-mark-done')), findsOneWidget, reason: 'it can be tried again');
    });

    testWidgets('the failed download line can be closed', (tester) async {
      final lessons = FakeLessons()..documentAnswers = [ApiError('The pass has run out.', statusCode: 403)];
      await pumpPlayer(tester, lessons: lessons, lessonId: 'l3');
      await tapVisible(tester, find.byKey(const ValueKey('lesson-article-download')));
      expect(find.text('We could not download this PDF. Try again.'), findsOneWidget);
      await tapVisible(tester, find.byKey(const ValueKey('lesson-download-error-close')));
      expect(find.text('We could not download this PDF. Try again.'), findsNothing);
      expect(find.byKey(const ValueKey('lesson-article-download')), findsOneWidget);
    });
  });

  group('quiz', () {
    testWidgets('start, answer, check, try again keeping the right answers, pass', (tester) async {
      final lessons = FakeLessons()
        ..quizAnswers = [
          QuizResult.fromJson(quizResultJson(passed: false)),
          QuizResult.fromJson(quizResultJson(passed: true)),
        ];
      await pumpPlayer(tester, lessons: lessons, lessonId: 'l4');
      expect(find.text('2 questions. Get 60% right to finish this lesson.'), findsOneWidget);
      expect(find.text('Best score 50% in 2 attempts.'), findsOneWidget);
      expect(find.byKey(const ValueKey('quiz-question-q1')), findsNothing, reason: 'nothing begins by itself');
      expect(find.text('Take the Quiz Again'), findsOneWidget);
      await tapVisible(tester, find.byKey(const ValueKey('quiz-start')));

      expect(find.text('Question 1 of 2'), findsOneWidget);
      expect(find.text('Choose one answer.'), findsOneWidget);
      expect(find.text('Choose every answer that applies.'), findsOneWidget);
      expect(buttonEnabled(tester, const ValueKey('quiz-submit')), isFalse);
      await tapVisible(tester, find.byKey(const ValueKey('quiz-option-q1-1')));
      await tapVisible(tester, find.byKey(const ValueKey('quiz-option-q2-2')));
      expect(find.text('2 of 2 answered'), findsOneWidget);

      lessons.quizGate = Completer<void>();
      await tapVisible(tester, find.byKey(const ValueKey('quiz-submit')));
      expect(find.text('Checking…'), findsOneWidget);
      lessons.quizGate!.complete();
      await tester.pumpAndSettle();
      expect(lessons.log, contains('quiz l4 {q1: [1], q2: [2]}'));
      expect(find.text('You scored 50% (1 of 2 right). You need 60% to pass.'), findsOneWidget);
      expect(find.byKey(const ValueKey('quiz-correct-q1')), findsOneWidget);
      expect(find.byKey(const ValueKey('quiz-wrong-q2')), findsOneWidget);
      expect(find.text('Correct'), findsOneWidget);
      expect(find.text('Not Quite'), findsOneWidget);
      expect(find.byKey(const ValueKey('quiz-explanation-q1')), findsOneWidget);
      expect(find.byKey(const ValueKey('quiz-explanation-q2')), findsNothing);

      await tapVisible(tester, find.byKey(const ValueKey('quiz-try-again')));
      expect(find.text('1 of 2 answered'), findsOneWidget, reason: 'the right answer is kept, the wrong one cleared');
      await tapVisible(tester, find.byKey(const ValueKey('quiz-option-q2-0')));
      await tapVisible(tester, find.byKey(const ValueKey('quiz-option-q2-1')));
      await tapVisible(tester, find.byKey(const ValueKey('quiz-submit')));
      expect(lessons.log, contains('quiz l4 {q1: [1], q2: [0, 1]}'));
      expect(find.text('You passed with 100% (2 of 2 right).'), findsOneWidget);
      expect(
        find.descendant(of: find.byKey(const ValueKey('lesson-chips')), matching: find.text('Completed')),
        findsOneWidget,
      );
      expect(lessons.log.where((e) => e == 'workspace FMOMS'), hasLength(2));
    });

    testWidgets('a quiz seen as staff cannot be sent', (tester) async {
      final lessons = FakeLessons()
        ..playbacks['l4'] = [LessonPlayback.fromJson(quizPlaybackJson(access: 'STAFF', standing: null))];
      await pumpPlayer(tester, lessons: lessons, lessonId: 'l4');
      await tapVisible(tester, find.text('Start Quiz'));
      expect(find.text('Answers are checked only for learners on this course.'), findsOneWidget);
      await tapVisible(tester, find.byKey(const ValueKey('quiz-option-q1-0')));
      await tapVisible(tester, find.byKey(const ValueKey('quiz-option-q2-0')));
      expect(buttonEnabled(tester, const ValueKey('quiz-submit')), isFalse);
    });
  });

  group('locks', () {
    const where = {
      'NOT_ENROLLED': (
        'This Lesson Is Part of the Course',
        'Go to the Course Page',
        '/learning/professional-development/FMOMS',
      ),
      'ACCESS_ENDED': (
        'Access to This Course Has Ended',
        'Go to the Course Page',
        '/learning/professional-development/FMOMS',
      ),
      'NOT_READY': ('This Lesson Is Not Ready Yet', 'My Courses', '/learning/courses'),
      'BLOCKED': ('This Lesson Is Unavailable', 'Contact Support', '/support'),
    };
    for (final MapEntry(key: reason, value: (heading, button, path)) in where.entries) {
      testWidgets('$reason: its notice and where its button goes', (tester) async {
        final lessons = FakeLessons(workspace: makeWorkspace(accessEndsAt: '2026-12-01T00:00:00Z'))
          ..playbacks['l2'] = [LessonLocked.fromBody(lockedBody(reason))];
        await pumpPlayer(tester, lessons: lessons);
        expect(find.byKey(ValueKey('lesson-locked-$reason')), findsOneWidget);
        expect(find.text(heading), findsOneWidget);
        if (reason == 'ACCESS_ENDED') {
          expect(find.textContaining('Your access ended on 1 December 2026.'), findsOneWidget);
        }
        expect(find.text(button), findsOneWidget);
        await tapVisible(tester, find.byKey(const ValueKey('lesson-lock-action')));
        expect(opened.last, site(path));
      });
    }

    testWidgets('SEQUENTIAL opens the lesson before it in place', (tester) async {
      final lessons = await pumpPlayer(tester, lessonId: 'l5');
      expect(find.text('Finish the Lesson Before This One First'), findsOneWidget);
      expect(find.text('Open the Lesson Before It'), findsOneWidget);
      await tapVisible(tester, find.byKey(const ValueKey('lesson-lock-action')));
      expect(lessons.log.last, 'playback l4');
      expect(find.byKey(const ValueKey('lesson-quiz')), findsOneWidget);
    });

    testWidgets('a course the learner has no place on shows NOT_ENROLLED; one that fails says so with My Courses', (
      tester,
    ) async {
      await pumpPlayer(tester, lessons: FakeLessons()..workspaceAnswers = [const CourseNotEnrolled('FMOMS')]);
      expect(find.byKey(const ValueKey('lesson-locked-NOT_ENROLLED')), findsOneWidget);
      await tapVisible(tester, find.byKey(const ValueKey('lesson-lock-action')));
      expect(opened.last, site('/learning/professional-development/FMOMS'));

      await pumpPlayer(tester, lessons: FakeLessons()..workspaceAnswers = [ApiError('Boom', statusCode: 500)]);
      expect(find.text('We could not open this course.'), findsOneWidget);
      await tapVisible(tester, find.text('My Courses'));
      expect(opened.last, site('/learning/courses'));
    });

    testWidgets('a lesson that is not in the course offers the learner\'s own lesson', (tester) async {
      final lessons = await pumpPlayer(tester, lessonId: 'gone');
      expect(find.text('This lesson is not part of this course any more.'), findsOneWidget);
      await tapVisible(tester, find.text('Go to My Lesson'));
      expect(lessons.log.last, 'playback l2');
      expect(find.text('Section 1: Getting Started · Lesson 2 of 5'), findsOneWidget);
    });

    testWidgets('a lesson that will not open for another reason says the API\'s sentence and tries again', (
      tester,
    ) async {
      final lessons = FakeLessons()
        ..playbacks['l2'] = [
          ApiError('This lesson is being moved.', statusCode: 409),
          LessonPlayback.fromJson(videoPlaybackJson()),
        ];
      await pumpPlayer(tester, lessons: lessons);
      expect(find.text('This lesson is being moved.'), findsOneWidget);
      await tapVisible(tester, find.text('Try Again'));
      expect(find.byKey(const ValueKey('lesson-video')), findsOneWidget);
    });
  });

  group('tabs', () {
    testWidgets('Overview: the summary and the chapters, which move the video', (tester) async {
      await pumpPlayer(tester);
      expect(find.text('Overview'), findsOneWidget);
      expect(find.text('Transcript'), findsOneWidget);
      expect(find.text('Resources (3)'), findsOneWidget);
      expect(find.text('Reviews'), findsOneWidget);
      expect(find.text('What to look at first.\nAnd what to write down.'), findsOneWidget);
      expect(find.text('The plant room'), findsOneWidget);
      await tapVisible(tester, find.byKey(const ValueKey('lesson-chapter-120')));
      expect(videoLog.last, 'seek 120');
    });

    testWidgets('Transcript: the captions as lines that move the video', (tester) async {
      await pumpPlayer(tester);
      await tapVisible(tester, find.byKey(const ValueKey('lesson-tab-transcript')));
      expect(find.text('Welcome to the course.'), findsOneWidget);
      expect(find.text('Look at the <asset register> first.'), findsOneWidget);
      expect(find.text('1:05'), findsOneWidget);
      await tapVisible(tester, find.byKey(const ValueKey('lesson-cue-1')));
      expect(videoLog.last, 'seek 65');
    });

    testWidgets('Resources: View for a PDF, Download for a file, Open Link for a link', (tester) async {
      await pumpPlayer(tester);
      await tapVisible(tester, find.byKey(const ValueKey('lesson-tab-resources')));
      expect(find.text('2.4 MB'), findsOneWidget);
      expect(find.text('512 KB'), findsOneWidget);
      expect(find.text('drive.google.com'), findsOneWidget);
      expect(find.byKey(const ValueKey('lesson-resource-view-r1')), findsOneWidget);
      expect(find.byKey(const ValueKey('lesson-resource-view-r3')), findsNothing);

      await tapVisible(tester, find.byKey(const ValueKey('lesson-resource-download-r3')));
      expect(device.saved.single.fileName, 'Budget sheet.xlsx');
      await tapVisible(tester, find.byKey(const ValueKey('lesson-resource-link-r2')));
      expect(opened.last, 'https://drive.google.com/drive/folders/abc');

      await tapVisible(tester, find.byKey(const ValueKey('lesson-resource-view-r1')));
      expect(find.byType(ResourceViewerScreen), findsOneWidget);
      expect(pdf.opened, hasLength(1));
      // A lesson's resource carries the reader's name over its pages (a course page's handout does not).
      expect(find.byKey(const ValueKey('lesson-pdf-watermark-0')), findsWidgets);
      expect(find.byTooltip('Share'), findsNothing);
      await tester.tap(find.byKey(const ValueKey('resource-viewer-close')));
      await tester.pumpAndSettle();
      expect(find.byType(ResourceViewerScreen), findsNothing);
    });

    testWidgets('the viewer\'s Download says so when the file could not be saved', (tester) async {
      device = RecordingDevice(fail: true);
      await pumpPlayer(tester);
      await tapVisible(tester, find.byKey(const ValueKey('lesson-tab-resources')));
      await tapVisible(tester, find.byKey(const ValueKey('lesson-resource-view-r1')));
      expect(find.byType(ResourceViewerScreen), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('resource-viewer-download')));
      await tester.pump();
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(find.text('We could not download this file. Try again.'), findsOneWidget);
      expect(find.byType(ResourceViewerScreen), findsOneWidget);
    });

    testWidgets('in the Resources sheet a second tap on a file being saved starts nothing more', (tester) async {
      final lessons = FakeLessons()..resourceGate = Completer<void>();
      await pumpPlayer(tester, lessons: lessons);
      await openContent(tester);
      await tapVisible(tester, find.byKey(const ValueKey('lesson-row-resources-l2')));
      await tester.tap(find.byKey(const ValueKey('lesson-row-resource-r3')));
      await tester.pump();
      expect(find.text('Downloading…'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('lesson-row-resource-r3')));
      await tester.pump();
      expect(lessons.log.where((e) => e == 'resource r3'), hasLength(1));
      lessons.resourceGate!.complete();
      await tester.pumpAndSettle();
      expect(device.saved, hasLength(1));
      expect(device.saved.single.fileName, 'Budget sheet.xlsx');
    });

    testWidgets('a lesson with no captions, summary or resources says so, with no Transcript tab', (tester) async {
      final lessons = FakeLessons(workspace: makeWorkspace(modules: modulesWhere((l) => l['resources'] = [])));
      await pumpPlayer(tester, lessons: lessons, lessonId: 'l3');
      expect(find.text('Transcript'), findsNothing);
      expect(find.text('This lesson has no description.'), findsOneWidget);
      await tapVisible(tester, find.byKey(const ValueKey('lesson-tab-resources')));
      expect(find.text('Resources'), findsWidgets);
      expect(find.text('This lesson has no resources.'), findsOneWidget);
    });

    testWidgets('Reviews: the list, the empty sentence, or the block the route hands in', (tester) async {
      final lessons = FakeLessons()..reviewAnswers = [twoReviews];
      await pumpPlayer(tester, lessons: lessons);
      await tapVisible(tester, find.byKey(const ValueKey('lesson-tab-reviews')));
      expect(find.textContaining('Clear and practical.', findRichText: true), findsOneWidget);
      expect(find.byKey(const ValueKey('lesson-write-review')), findsNothing, reason: 'the course is not finished');

      await pumpPlayer(tester);
      await tapVisible(tester, find.byKey(const ValueKey('lesson-tab-reviews')));
      expect(find.text('No reviews yet. Finish the course and be the first to write one.'), findsOneWidget);

      final third = FakeLessons();
      await pumpPlayer(
        tester,
        lessons: third,
        reviewsBuilder: (context, code) => Text('Reviews block for $code', key: const ValueKey('p21-reviews')),
      );
      await tapVisible(tester, find.byKey(const ValueKey('lesson-tab-reviews')));
      expect(find.text('Reviews block for FMOMS'), findsOneWidget);
      expect(third.log, isNot(contains('reviews FMOMS')));
    });
  });

  group('words and layout', () {
    testWidgets('no label says "Your" in Title Case', (tester) async {
      final lessons = FakeLessons(
        workspace: makeWorkspace(status: 'COMPLETED', done: 5, percent: 100, certificate: {'certificateId': 'c'}),
      );
      await pumpPlayer(tester, lessons: lessons);
      await openContent(tester);
      final titleYour = RegExp(r'\bYour [A-Z]');
      expect(drawnWords(tester).where(titleYour.hasMatch), isEmpty);
      await pumpPlayer(
        tester,
        lessons: FakeLessons()..playbacks['l2'] = [LessonLocked.fromBody(lockedBody('ACCESS_ENDED'))],
      );
      expect(drawnWords(tester).where(titleYour.hasMatch), isEmpty);
    });

    for (final (size, scale) in [
      (const Size(360, 800), 1.0),
      (const Size(390, 844), 1.3),
      (const Size(360, 800), 1.3),
    ]) {
      testWidgets('nothing is cut off or crooked at ${size.width.toInt()} dp, text ×$scale', (tester) async {
        await pumpPlayer(tester, size: size, textScale: scale);
        await openContent(tester);
        expect(layoutProblems(), isEmpty);
        await tapVisible(tester, find.byKey(const ValueKey('lesson-tab-resources')));
        expect(layoutProblems(), isEmpty);

        // The video's end, with Up Next over the picture.
        await tester.ensureVisible(find.byKey(const ValueKey('lesson-video')));
        await tester.pumpAndSettle();
        videos.last.end();
        await tester.pump();
        await tester.pump();
        expect(find.byKey(const ValueKey('next-lesson-card')), findsOneWidget);
        expect(layoutProblems(), isEmpty);
        await tester.tap(find.byKey(const ValueKey('next-lesson-cancel')));
        await tester.pump();
        expect(find.text('Stay on This Lesson'), findsOneWidget);
        expect(layoutProblems(), isEmpty);

        // A video that will not play: the message and Try Again over the picture.
        videosFail = true;
        await pumpPlayer(tester, size: size, textScale: scale);
        expect(find.byKey(const ValueKey('lesson-video-error')), findsOneWidget);
        expect(layoutProblems(), isEmpty);
        videosFail = false;

        await pumpPlayer(tester, lessonId: 'l4', size: size, textScale: scale);
        await tapVisible(tester, find.byKey(const ValueKey('quiz-start')));
        expect(layoutProblems(), isEmpty);

        await pumpPlayer(tester, lessonId: 'l3', size: size, textScale: scale);
        expect(layoutProblems(), isEmpty);
        await pumpPlayer(
          tester,
          size: size,
          textScale: scale,
          lessons: FakeLessons()..playbacks['l2'] = [LessonLocked.fromBody(lockedBody('ACCESS_ENDED'))],
        );
        expect(layoutProblems(), isEmpty);
      });
    }
  });
}
