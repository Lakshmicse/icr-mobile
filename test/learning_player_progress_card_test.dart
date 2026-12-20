import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/config.dart';
import 'package:icr_mobile/features/learning_player/lesson_entry.dart';
import 'package:icr_mobile/features/learning_player/lesson_models.dart';
import 'package:icr_mobile/features/learning_player/lesson_player_screen.dart';
import 'package:icr_mobile/features/learning_player/recorded_progress_card.dart';
import 'package:icr_mobile/features/learning_player/widgets/lesson_video.dart';

import 'helpers/fonts.dart';
import 'learning_player_fakes.dart';

final opened = <(String, LessonWorkspace)>[];
final videoLog = <String>[];
final now = DateTime.utc(2026, 12, 11, 10);

/// A course page holding the learner's card.
Future<FakeLessons> pumpCard(
  WidgetTester tester,
  Object answer, {
  bool viaPlayer = false,
  List<Object> later = const [],
  Future<void> Function()? openWaits,
}) async {
  tester.view.physicalSize = const Size(390 * 3, 844 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  final lessons = FakeLessons()..workspaceAnswers = [answer, ...later];
  await tester.pumpWidget(
    MaterialApp(
      key: UniqueKey(),
      home: Scaffold(
        body: ListView(
          children: [
            const Text('Course page'),
            RecordedProgressCard(
              code: courseCode,
              repository: lessons,
              now: () => now,
              onOpenLesson: viaPlayer
                  ? null
                  : (context, id, w) {
                      opened.add((id, w));
                      return openWaits?.call();
                    },
            ),
          ],
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return lessons;
}

LinearProgressIndicator bar(WidgetTester tester) =>
    tester.widget<LinearProgressIndicator>(find.byKey(const ValueKey('recorded-progress-bar')));

void main() {
  setUpAll(loadAppFonts);

  setUp(() {
    opened.clear();
    videoLog.clear();
    LessonVideo.create = (url, {httpHeaders = const {}, formatHint}) =>
        FakeLessonVideo(url, videoLog, httpHeaders: httpHeaders, formatHint: formatHint);
  });

  tearDown(LessonVideo.reset);

  group('the learner\'s card', () {
    testWidgets('My Progress, the lessons done and a bar, then Continue Learning and how long access lasts', (
      tester,
    ) async {
      final lessons = await pumpCard(
        tester,
        makeWorkspace(done: 3, total: 10, percent: 30, accessEndsAt: '2027-03-11T12:00:00Z'),
      );
      expect(lessons.log, ['workspace FMOMS']);
      expect(find.text('My Progress'), findsOneWidget);
      expect(find.text('3 of 10 lessons'), findsOneWidget);
      expect(bar(tester).value, closeTo(0.3, 0.001));
      expect(bar(tester).minHeight, 6);
      expect(find.text('Continue Learning'), findsOneWidget);
      expect(find.text('You have access until 11 March 2027.'), findsOneWidget);
      expect(find.byKey(const ValueKey('recorded-access-ended')), findsNothing);
    });

    testWidgets('Start Learning before anything is done, with no access line when access never ends', (tester) async {
      await pumpCard(tester, makeWorkspace(done: 0, percent: 0, resume: null));
      expect(find.text('Start Learning'), findsOneWidget);
      expect(find.text('0 of 5 lessons'), findsOneWidget);
      expect(find.byKey(const ValueKey('recorded-access-until')), findsNothing);
    });

    testWidgets('Watch Again once the course is finished, the bar in green', (tester) async {
      await pumpCard(tester, makeWorkspace(status: 'COMPLETED', done: 5, percent: 100));
      expect(find.text('Watch Again'), findsOneWidget);
      expect(find.text('5 of 5 lessons'), findsOneWidget);
      expect(bar(tester).value, 1);
      expect(bar(tester).color, isNot(bar(tester).backgroundColor));
      final green = bar(tester).color;
      await pumpCard(tester, makeWorkspace(done: 4, percent: 80));
      expect(bar(tester).color, isNot(green), reason: 'green only at 100%');
    });

    testWidgets('one lesson is "1 of 1 lesson"', (tester) async {
      await pumpCard(
        tester,
        makeWorkspace(
          done: 1,
          total: 1,
          percent: 100,
          modules: [
            {
              'id': 'm1',
              'title': 'Getting Started',
              'sortOrder': 0,
              'completedAt': null,
              'lessons': [lessonJson('l1', 'VIDEO', 'Welcome', duration: 60)],
            },
          ],
        ),
      );
      expect(find.text('1 of 1 lesson'), findsOneWidget);
    });

    testWidgets('once access has ended it says when, keeps the progress and offers no button', (tester) async {
      await pumpCard(tester, makeWorkspace(done: 2, percent: 40, accessEndsAt: '2026-12-01T12:00:00Z'));
      expect(find.text('2 of 5 lessons'), findsOneWidget);
      expect(
        find.text('Your access to this course ended on 1 December 2026. Your progress and any certificate are kept.'),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('recorded-continue')), findsNothing);
      expect(find.byKey(const ValueKey('recorded-access-until')), findsNothing);

      // The server's own word for it, with no date.
      await pumpCard(tester, makeWorkspace(done: 2, percent: 40, accessExpired: true));
      expect(
        find.text('Your access to this course has ended. Your progress and any certificate are kept.'),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('recorded-continue')), findsNothing);
    });

    testWidgets('nothing at all without a confirmed place', (tester) async {
      await pumpCard(tester, const CourseNotEnrolled(courseCode));
      expect(find.byKey(const ValueKey('recorded-progress')), findsNothing);
      expect(find.text('Course page'), findsOneWidget);

      await pumpCard(tester, Exception('offline'));
      expect(find.byKey(const ValueKey('recorded-progress')), findsNothing);

      await pumpCard(tester, makeWorkspace(status: 'PENDING', done: 0, percent: 0));
      expect(find.byKey(const ValueKey('recorded-progress')), findsNothing);
    });

    testWidgets('the button opens the lesson to continue, else the first', (tester) async {
      await pumpCard(tester, makeWorkspace(resume: 'l2'));
      await tester.tap(find.byKey(const ValueKey('recorded-continue')));
      expect(opened.single.$1, 'l2');
      expect(opened.single.$2.course.code, courseCode, reason: 'the course already read goes with it');

      opened.clear();
      await pumpCard(tester, makeWorkspace(done: 0, percent: 0, resume: null));
      await tester.tap(find.byKey(const ValueKey('recorded-continue')));
      expect(opened.single.$1, 'l1');
    });

    testWidgets('with no lessons the button says so and opens nothing', (tester) async {
      await pumpCard(tester, makeWorkspace(done: 0, total: 0, percent: 0, resume: null, modules: const []));
      expect(find.byKey(const ValueKey('recorded-progress-bar')), findsNothing, reason: 'no count of nothing');
      await tester.tap(find.byKey(const ValueKey('recorded-continue')));
      await tester.pump();
      expect(find.text('This course has no lessons yet. Please check back soon.'), findsOneWidget);
      expect(opened, isEmpty);
    });

    testWidgets('on its own the button opens the player on that lesson, the course not read twice', (tester) async {
      final lessons = await pumpCard(tester, makeWorkspace(resume: 'l2'), viaPlayer: true);
      await tester.tap(find.byKey(const ValueKey('recorded-continue')));
      await tester.pumpAndSettle();
      expect(find.byType(LessonPlayerScreen), findsOneWidget);
      expect(find.byKey(const ValueKey('lesson-title')), findsOneWidget);
      expect(lessons.log, ['workspace FMOMS', 'playback l2']);
    });
  });

  group('the card after watching', () {
    testWidgets('back from the player, the card reads the course again: the count, the bar and the button move on', (
      tester,
    ) async {
      final lessons = await pumpCard(
        tester,
        makeWorkspace(done: 0, percent: 0, resume: null),
        viaPlayer: true,
        later: [makeWorkspace(done: 2, percent: 40, resume: 'l2')],
      );
      expect(find.text('0 of 5 lessons'), findsOneWidget);
      expect(find.text('Start Learning'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('recorded-continue')));
      await tester.pumpAndSettle();
      expect(tester.widget<LessonPlayerScreen>(find.byType(LessonPlayerScreen)).lessonId, 'l1');

      Navigator.of(tester.element(find.byType(LessonPlayerScreen))).pop();
      await tester.pumpAndSettle();
      expect(lessons.log.where((e) => e == 'workspace FMOMS'), hasLength(2));
      expect(find.text('2 of 5 lessons'), findsOneWidget);
      expect(bar(tester).value, closeTo(0.4, 0.001));
      expect(find.text('Continue Learning'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('recorded-continue')));
      await tester.pumpAndSettle();
      expect(
        tester.widget<LessonPlayerScreen>(find.byType(LessonPlayerScreen)).lessonId,
        'l2',
        reason: 'the lesson to continue now',
      );
    });

    testWidgets('a page opened by the caller: read again once it closes, the card kept while it reads', (tester) async {
      final closed = Completer<void>();
      final lessons = await pumpCard(
        tester,
        makeWorkspace(done: 1, percent: 20),
        later: [makeWorkspace(status: 'COMPLETED', done: 5, percent: 100)],
        openWaits: () => closed.future,
      );
      await tester.tap(find.byKey(const ValueKey('recorded-continue')));
      await tester.pumpAndSettle();
      expect(opened.single.$1, 'l2');
      expect(lessons.log, ['workspace FMOMS'], reason: 'not read again while the lesson is open');

      closed.complete();
      await tester.pump();
      expect(find.text('1 of 5 lessons'), findsOneWidget, reason: 'the card stays while it reads');
      await tester.pumpAndSettle();
      expect(lessons.log, ['workspace FMOMS', 'workspace FMOMS']);
      expect(find.text('5 of 5 lessons'), findsOneWidget);
      expect(find.text('Watch Again'), findsOneWidget);
    });

    testWidgets('a read that fails afterwards keeps the card as it was', (tester) async {
      final lessons = await pumpCard(tester, makeWorkspace(done: 1, percent: 20), later: [Exception('offline')]);
      await tester.tap(find.byKey(const ValueKey('recorded-continue')));
      await tester.pumpAndSettle();
      expect(lessons.log, ['workspace FMOMS', 'workspace FMOMS']);
      expect(find.text('1 of 5 lessons'), findsOneWidget);
      expect(find.text('Continue Learning'), findsOneWidget);
    });
  });

  group('a recorded course\'s door', () {
    Future<(FakeLessons, List<String>)> pumpDoor(WidgetTester tester, Object answer, {bool replace = false}) async {
      tester.view.physicalSize = const Size(390 * 3, 844 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final lessons = FakeLessons()..workspaceAnswers = [answer];
      final pages = <String>[];
      await tester.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                key: const ValueKey('door'),
                onPressed: () => openRecordedCourse(
                  context,
                  courseCode,
                  repository: lessons,
                  replace: replace,
                  open: (context, uri) async => pages.add(uri.toString()),
                ),
                child: const Text('My course'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.byKey(const ValueKey('door')));
      await tester.pumpAndSettle();
      return (lessons, pages);
    }

    testWidgets('opens the lesson to continue with the course it read', (tester) async {
      final (lessons, pages) = await pumpDoor(tester, makeWorkspace(resume: 'l2'));
      expect(find.byType(LessonPlayerScreen), findsOneWidget);
      expect(tester.widget<LessonPlayerScreen>(find.byType(LessonPlayerScreen)).lessonId, 'l2');
      expect(lessons.log, ['workspace FMOMS', 'playback l2']);
      expect(pages, isEmpty);

      // Back returns to the page it was opened from.
      Navigator.of(tester.element(find.byType(LessonPlayerScreen))).pop();
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('door')), findsOneWidget);
    });

    testWidgets('the first lesson when there is nothing to continue', (tester) async {
      await pumpDoor(tester, makeWorkspace(done: 0, percent: 0, resume: null));
      expect(tester.widget<LessonPlayerScreen>(find.byType(LessonPlayerScreen)).lessonId, 'l1');
    });

    testWidgets('a member with no place is sent to the course page', (tester) async {
      final (_, pages) = await pumpDoor(tester, const CourseNotEnrolled(courseCode));
      expect(pages, [AppConfig.sitePage('/learning/professional-development/FMOMS').toString()]);
      expect(find.byType(LessonPlayerScreen), findsNothing);
    });

    testWidgets('a course with no lessons, or one that will not open, says so', (tester) async {
      await pumpDoor(tester, makeWorkspace(done: 0, total: 0, percent: 0, resume: null, modules: const []));
      expect(find.text('This course has no lessons yet. Please check back soon.'), findsOneWidget);
      expect(find.byType(LessonPlayerScreen), findsNothing);

      await pumpDoor(tester, Exception('offline'));
      expect(find.text('We could not open this course.'), findsOneWidget);
      expect(find.byType(LessonPlayerScreen), findsNothing);
    });
  });
}
