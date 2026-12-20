import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/features/learning_player/lesson_models.dart';
import 'package:icr_mobile/features/learning_player/lesson_rules.dart';
import 'package:icr_mobile/features/learning_player/lesson_words.dart';

import 'learning_player_fakes.dart';

void main() {
  group('the course', () {
    test('videoClock reads m:ss and h:mm:ss', () {
      expect(videoClock(0), '0:00');
      expect(videoClock(250), '4:10');
      expect(videoClock(3850), '1:04:10');
      expect(videoClock(null), '0:00');
    });

    test('flatLessons keeps every section in order, and sections leave out an empty one', () {
      final w = makeWorkspace(
        modules: [
          ...List<Map<String, dynamic>>.from(workspaceJson()['modules'] as List),
          {'id': 'm3', 'title': 'Nothing yet', 'lessons': []},
        ],
      );
      expect([for (final l in flatLessons(w)) l.id], ['l1', 'l2', 'l3', 'l4', 'l5']);
      expect([for (final s in w.sections) s.id], ['m1', 'm2']);
      expect(w.flatLessons.firstWhere((l) => l.id == 'l3').moduleId, 'm2');
    });

    test('resumeLessonId is the server\'s resume, else the first lesson, else null', () {
      expect(resumeLessonId(makeWorkspace(resume: 'l3')), 'l3');
      expect(resumeLessonId(makeWorkspace(resume: null)), 'l1');
      expect(resumeLessonId(makeWorkspace(resume: null, modules: const [])), isNull);
    });

    test('nextLessonOf prefers the server\'s next lesson once it has answered', () {
      final lessons = makeWorkspace().flatLessons;
      expect(nextLessonOf(lessons, 1)?.id, 'l3');
      expect(nextLessonOf(lessons, 1, result: progress(nextLessonId: 'l5'))?.id, 'l5');
      expect(nextLessonOf(lessons, 4), isNull);
      expect(previousLessonOf(lessons, 0), isNull);
      expect(previousLessonOf(lessons, 2)?.id, 'l2');
    });

    test('nextLockAfter opens a lesson kept in order once this one is done, never one that is not ready', () {
      final lessons = makeWorkspace().flatLessons;
      final quiz = lessons[3];
      expect(nextLockAfter(quiz, lessonDone: false), LessonLockReason.sequential);
      expect(nextLockAfter(quiz, lessonDone: true), isNull);
      const notReady = WorkspaceLesson(
        id: 'x',
        moduleId: 'm',
        kind: LessonKind.video,
        title: 'x',
        locked: LessonLockReason.notReady,
      );
      expect(nextLockAfter(notReady, lessonDone: true), LessonLockReason.notReady);
      expect(nextLockAfter(null, lessonDone: false), isNull);
    });

    test('lessonIsDone reads the course, the last answer and the pass', () {
      final lessons = makeWorkspace().flatLessons;
      expect(lessonIsDone(lessons[0]), isTrue);
      expect(lessonIsDone(lessons[1]), isFalse);
      expect(lessonIsDone(lessons[1], result: progress(completed: true)), isTrue);
      expect(lessonIsDone(lessons[1], result: progress(lessonId: 'l3', completed: true)), isFalse);
      expect(lessonIsDone(lessons[1], playback: LessonPlayback.fromJson(videoPlaybackJson(completed: true))), isTrue);
    });

    test('courseFinished: the last answer, a finished place, or every lesson done', () {
      expect(courseFinished(makeWorkspace()), isFalse);
      expect(courseFinished(makeWorkspace(), result: progress(courseCompleted: true)), isTrue);
      expect(courseFinished(makeWorkspace(status: 'COMPLETED')), isTrue);
      expect(courseFinished(makeWorkspace(done: 5, total: 5)), isTrue);
      expect(courseFinished(makeWorkspace(done: 0, total: 0)), isFalse);
    });

    test('continueLabel: Watch Again, Continue Learning, Start Learning', () {
      expect(continueLabel('COMPLETED', 5, 100), 'Watch Again');
      expect(continueLabel('CONFIRMED', 1, 20), 'Continue Learning');
      expect(continueLabel('CONFIRMED', 0, 5), 'Continue Learning');
      expect(continueLabel('CONFIRMED', 0, 0), 'Start Learning');
    });

    test('applyProgress ticks the lesson and its section, moves the counts and where to continue', () {
      final now = DateTime.utc(2026, 12, 11, 10);
      final w = applyProgress(
        makeWorkspace(),
        progress(completed: true, justCompleted: true, moduleCompleted: true, done: 2, percent: 40),
        now: now,
      );
      final l2 = w.flatLessons[1];
      expect(l2.done, isTrue);
      expect(l2.completedAt, now.toIso8601String());
      expect(l2.positionSec, 45);
      expect(w.modules.first.completedAt, now.toIso8601String());
      expect(w.modules.last.completedAt, isNull);
      expect(w.lessonsDone, 2);
      expect(w.percent, 40);
      expect(w.resume?.lessonId, 'l2');
      expect(w.resume?.positionSec, 0, reason: 'a finished lesson starts again from the beginning');

      final halfway = applyProgress(makeWorkspace(), progress(position: 90));
      expect(halfway.resume?.positionSec, 90);
      expect(halfway.flatLessons[1].done, isFalse);
      expect(halfway.flatLessons[0].completedAt, '2026-12-01T09:00:00Z', reason: 'other lessons are untouched');
    });
  });

  group('locks', () {
    test('each reason has its button and where it goes', () {
      final notEnrolled = lockAction(LessonLockReason.notEnrolled, courseCode: 'FMOMS');
      expect(notEnrolled.label, 'Go to the Course Page');
      expect(notEnrolled.path, '/learning/professional-development/FMOMS');
      expect(lockAction(LessonLockReason.accessEnded, courseCode: 'FMOMS').path, coursePagePath('FMOMS'));
      final notReady = lockAction(LessonLockReason.notReady, courseCode: 'FMOMS');
      expect((notReady.label, notReady.path), ('My Courses', '/learning/courses'));
      final blocked = lockAction(LessonLockReason.blocked, courseCode: 'FMOMS');
      expect((blocked.label, blocked.path), ('Contact Support', '/support'));
      final previous = lockAction(LessonLockReason.sequential, courseCode: 'FMOMS', previousLessonId: 'l3');
      expect((previous.label, previous.lessonId, previous.path), ('Open the Lesson Before It', 'l3', null));
      final back = lockAction(LessonLockReason.sequential, courseCode: 'FMOMS');
      expect((back.label, back.path), ('Back to the Course', '/learning/courses/FMOMS'));
    });

    test('an unknown reason counts as not enrolled', () {
      expect(LessonLockReason.fromApi('SOMETHING_NEW'), LessonLockReason.notEnrolled);
      expect(LessonLockReason.fromApi('ACCESS_ENDED'), LessonLockReason.accessEnded);
      expect(LessonLockReason.maybe(null), isNull);
    });

    test('lock headings never say "Your" in Title Case', () {
      for (final r in LessonLockReason.values) {
        expect(LessonWords.lockTitle(r), isNot(contains('Your')));
      }
      expect(LessonWords.lockTitle(LessonLockReason.accessEnded), 'Access to This Course Has Ended');
      expect(
        LessonWords.lockBody(LessonLockReason.accessEnded, accessEndsAt: DateTime(2026, 12, 11, 12)),
        'Your access ended on 11 December 2026. Your progress and any certificate are kept. Enrol again to carry on '
        'watching.',
      );
    });
  });

  group('resources', () {
    test('isOwnFile and viewableTypeOf: the type first, then the extension; Office files only save', () {
      expect(isOwnFile('/uploads/a.pdf'), isTrue);
      expect(isOwnFile('https://drive.google.com/x'), isFalse);
      expect(viewableTypeOf('/uploads/a.bin', 'application/pdf'), 'application/pdf');
      expect(viewableTypeOf('/uploads/a.JPG', null), 'image/jpeg');
      expect(viewableTypeOf('/uploads/a.webp?w=1', ''), 'image/webp');
      expect(viewableTypeOf('/uploads/a.xlsx', 'application/vnd.ms-excel'), isNull);
      expect(viewableTypeOf('/uploads/a.docx', null), isNull);
    });

    test('sizeLabel and hostOf', () {
      expect(sizeLabel(524288), '512 KB');
      expect(sizeLabel(2516582), '2.4 MB');
      expect(sizeLabel(100), '1 KB');
      expect(sizeLabel(null), isNull);
      expect(sizeLabel(0), isNull);
      expect(hostOf('https://drive.google.com/drive/folders/abc'), 'drive.google.com');
      expect(hostOf('http://localhost:8080/x'), 'localhost:8080');
    });

    test('downloadNameFor keeps the stored file\'s extension', () {
      expect(downloadNameFor('Checklist', '/uploads/abc.pdf'), 'Checklist.pdf');
      expect(downloadNameFor('Checklist.pdf', '/uploads/abc.pdf'), 'Checklist.pdf');
      expect(downloadNameFor('Budget.doc', '/uploads/abc.xlsx'), 'Budget.xlsx');
      expect(downloadNameFor('CV v1.2', '/uploads/abc.pdf'), 'CV v1.2.pdf');
      expect(downloadNameFor(null, '/uploads/abc.pdf'), 'abc.pdf');
      expect(downloadNameFor('Notes', '/uploads/noext'), 'Notes');
    });
  });

  group('transcript and chapters', () {
    test('parseVttCues drops markup, decodes entities, reads hours, skips notes and empty cues', () {
      const text = '''WEBVTT

NOTE a note --> with an arrow-like word

00:00:01.000 --> 00:00:04.000
<v Trainer>Welcome&nbsp;in.</v>

00:00:05.000 --> 00:00:06.000
<b></b>

1:02:03.000 --> 1:02:05.000
Fish &amp; chips &lt;here&gt;
second line
''';
      expect(parseVttCues(text), const [
        TranscriptCue(1, 'Welcome in.'),
        TranscriptCue(3723, 'Fish & chips <here> second line'),
      ]);
      expect(parseVttCues(vtt).map((c) => c.atSec), [1, 65]);
    });

    test('transcriptCaption: the exact language, else its base, else the first', () {
      const en = CaptionTrack(language: 'en', label: 'English', vtt: '');
      const hi = CaptionTrack(language: 'hi-IN', label: 'Hindi', vtt: '');
      expect(transcriptCaption(const [hi, en], 'en'), en);
      expect(transcriptCaption(const [hi], 'hi'), hi);
      expect(transcriptCaption(const [hi], 'kn'), hi);
      expect(transcriptCaption(const [], 'en'), isNull);
    });

    test('chapterAt is the last chapter started', () {
      const chapters = [LessonChapter(atSec: 0, title: 'A'), LessonChapter(atSec: 120, title: 'B')];
      expect(chapterAt(chapters, 30)?.title, 'A');
      expect(chapterAt(chapters, 120)?.title, 'B');
      expect(chapterAt(const [LessonChapter(atSec: 10, title: 'C')], 5), isNull);
    });
  });

  group('the stream', () {
    test('streamUrlFor sends a local stream to the app\'s local API, and leaves anything else alone', () {
      expect(
        streamUrlFor(localStream, 'http://10.0.2.2:3001/api/v1'),
        'http://10.0.2.2:3001/api/v1/learning/video/local/asset-1/stream?pass=p1',
      );
      expect(streamUrlFor(localStream, 'https://dev.icr.org.in/api/v1'), localStream);
      const cloud = 'https://d1.cloudfront.net/v/a/master.m3u8';
      expect(streamUrlFor(cloud, 'http://10.0.2.2:3001/api/v1'), cloud);
      expect(streamUrlFor(localStream, 'http://localhost:3001/api/v1'), localStream);
    });

    test('cookieHeader joins the pass\'s cookies', () {
      expect(cookieHeader(null), isNull);
      expect(cookieHeader(const {}), isNull);
      expect(
        cookieHeader(const {'CloudFront-Policy': 'p', 'CloudFront-Signature': 's'}),
        'CloudFront-Policy=p; CloudFront-Signature=s',
      );
    });

    test('startPositionFor starts again within 3 s of the end', () {
      expect(startPositionFor(30, 600), 30);
      expect(startPositionFor(598, 600), 0);
      expect(startPositionFor(-4, 600), 0);
      expect(startPositionFor(40, 0), 40);
    });
  });

  group('quiz', () {
    test('toggleAnswer: one answer replaces the other, several toggle and stay sorted', () {
      expect(toggleAnswer(const [0], 2, multiple: false), [2]);
      expect(toggleAnswer(const [2], 0, multiple: true), [0, 2]);
      expect(toggleAnswer(const [0, 2], 2, multiple: true), [0]);
    });

    test('keepRightAnswers keeps only the questions marked right', () {
      final result = QuizResult.fromJson(quizResultJson(passed: false));
      expect(
        keepRightAnswers({
          'q1': [1],
          'q2': [2],
        }, result.review),
        {
          'q1': [1],
        },
      );
    });
  });

  group('words', () {
    test('plurals', () {
      expect(LessonWords.lessonsDoneOf(1, 1), '1 of 1 lesson done');
      expect(LessonWords.lessonsDoneOf(2, 5), '2 of 5 lessons done');
      expect(LessonWords.questionsTitle(1), '1 Question');
      expect(LessonWords.questionsTitle(5), '5 Questions');
      expect(LessonWords.startsIn(1), 'Starts in 1 second');
      expect(LessonWords.startsIn(4), 'Starts in 4 seconds');
      expect(LessonWords.quizIntro(2, 60), '2 questions. Get 60% right to finish this lesson.');
      expect(LessonWords.quizIntro(1, 0), '1 question. Answer them to finish this lesson.');
      expect(LessonWords.quizStanding(50, 1), 'Best score 50% in 1 attempt.');
      expect(LessonWords.speedLabel(1), 'Normal');
      expect(LessonWords.speedLabel(1.5), '1.5x');
      expect(LessonWords.speedLabel(2), '2x');
    });
  });
}
