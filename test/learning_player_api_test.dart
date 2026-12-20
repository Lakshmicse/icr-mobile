import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/api/api_error.dart';
import 'package:icr_mobile/features/learning_player/api_lesson_repository.dart';
import 'package:icr_mobile/features/learning_player/lesson_models.dart';

import 'learning_player_fakes.dart';

void main() {
  ApiLessonRepository repo(FakeLessonApi api) => ApiLessonRepository(api: fakeLessonClient(api));

  test('the workspace is read at an encoded address, sections, lessons and resources included', () async {
    final api = FakeLessonApi({
      'GET /learning/me/courses/FM%20OMS': (_) => workspaceJson(accessEndsAt: '2027-01-31T00:00:00Z'),
    });
    final w = await repo(api).workspace('FM OMS');
    expect(w.course.title, courseTitle);
    expect(w.recorded, isTrue);
    expect(w.sequential, isTrue);
    expect(w.enrollment.status, 'CONFIRMED');
    expect(w.flatLessons.map((l) => l.kind), [
      LessonKind.video,
      LessonKind.video,
      LessonKind.article,
      LessonKind.quiz,
      LessonKind.video,
    ]);
    final l2 = w.flatLessons[1];
    expect(l2.moduleId, 'm1');
    expect(l2.resources.map((r) => r.kind), [ResourceKind.file, ResourceKind.link, ResourceKind.file]);
    expect(l2.resources.first.fileSize, 2516582);
    expect(w.flatLessons[3].locked, LessonLockReason.sequential);
    expect(w.resume?.lessonId, 'l2');
    expect(w.accessEndsAt, DateTime.utc(2027, 1, 31));
  });

  test('a refused workspace (no place, or a place still waiting) is CourseNotEnrolled; a 404 an ApiError', () async {
    final api = FakeLessonApi({
      'GET /learning/me/courses/A': (_) =>
          (403, {'code': 'COURSE_NOT_ENROLLED', 'courseCode': 'A', 'coursePath': '/x'}),
      'GET /learning/me/courses/B': (_) => (403, {'message': 'Your place is pending.'}),
      'GET /learning/me/courses/C': (_) => (404, {'message': 'Course not found.'}),
    });
    final r = repo(api);
    await expectLater(r.workspace('A'), throwsA(isA<CourseNotEnrolled>().having((e) => e.courseCode, 'code', 'A')));
    await expectLater(r.workspace('B'), throwsA(isA<CourseNotEnrolled>()));
    await expectLater(r.workspace('C'), throwsA(isA<ApiError>().having((e) => e.statusCode, 'status', 404)));
  });

  test('a lesson\'s pass is asked for in the app\'s mode, and each kind is read', () async {
    final api = FakeLessonApi({
      'POST /learning/me/lessons/l2/playback': (_) => videoPlaybackJson(
        format: 'hls',
        expiresAt: '2026-12-11T12:00:00Z',
        cookies: const {'CloudFront-Policy': 'p'},
      ),
      'POST /learning/me/lessons/l3/playback': (_) => notesPlaybackJson(),
      'POST /learning/me/lessons/l4/playback': (_) => quizPlaybackJson(),
    });
    final r = repo(api);
    final video = await r.playback('l2');
    expect(api.last('POST /learning/me/lessons/l2/playback').data, {'client': 'app'});
    expect(video.kind, LessonKind.video);
    expect(video.stream?.isHls, isTrue);
    expect(video.stream?.cookies, {'CloudFront-Policy': 'p'});
    expect(video.stream?.expiresAt, DateTime.utc(2026, 12, 11, 12));
    expect(video.captions.single.label, 'English');
    expect(video.chapters.map((c) => c.atSec), [0, 120]);
    expect(video.positionSec, 30);
    expect(video.isLearner, isTrue);
    expect(video.heartbeatSeconds, 15);

    final notes = await r.playback('l3');
    expect(notes.kind, LessonKind.article);
    expect(notes.document?.url, documentUrl);
    expect(notes.document?.name, 'Maintenance plan');

    final quiz = await r.playback('l4');
    expect(quiz.quiz?.passPercent, 60);
    expect(quiz.quiz?.questions.map((q) => q.multiple), [false, true]);
    expect(quiz.quiz?.standing?.attempts, 2);
  });

  test(
    'LESSON_LOCKED is a LessonLocked with its reason, course and the lesson before; an unknown reason is NOT_ENROLLED',
    () async {
      final api = FakeLessonApi({
        'POST /learning/me/lessons/l5/playback': (_) =>
            (403, lockedBody('SEQUENTIAL', previousLessonId: 'l4', previousLessonTitle: 'Check what you know')),
        'POST /learning/me/lessons/l6/playback': (_) => (403, lockedBody('SOMETHING_NEW')),
        'POST /learning/me/lessons/l7/playback': (_) => (500, {'message': 'Boom'}),
      });
      final r = repo(api);
      await expectLater(
        r.playback('l5'),
        throwsA(
          isA<LessonLocked>()
              .having((e) => e.reason, 'reason', LessonLockReason.sequential)
              .having((e) => e.courseCode, 'course', courseCode)
              .having((e) => e.previousLessonId, 'previous', 'l4')
              .having((e) => e.previousLessonTitle, 'title', 'Check what you know'),
        ),
      );
      await expectLater(
        r.playback('l6'),
        throwsA(isA<LessonLocked>().having((e) => e.reason, 'reason', LessonLockReason.notEnrolled)),
      );
      await expectLater(r.playback('l7'), throwsA(isA<ApiError>()));
    },
  );

  test('a free preview is asked for at the course\'s address; 429 is PreviewRateLimited', () async {
    final api = FakeLessonApi({
      'POST /learning/courses/FMOMS/lessons/l3/preview': (_) => notesPlaybackJson(access: 'PREVIEW'),
      'POST /learning/courses/FMOMS/lessons/l1/preview': (_) => (429, {'message': 'ThrottlerException'}),
    });
    final r = repo(api);
    final p = await r.preview('FMOMS', 'l3');
    expect(api.last('POST /learning/courses/FMOMS/lessons/l3/preview').data, {'client': 'app'});
    expect(p.access, PlaybackAccess.preview);
    expect(p.watermark, isNull);
    await expectLater(r.preview('FMOMS', 'l1'), throwsA(isA<PreviewRateLimited>()));
  });

  test('progress, done and a quiz attempt send their bodies and read their answers', () async {
    final api = FakeLessonApi({
      'PUT /learning/me/lessons/l2/progress': (_) => progressJson(position: 45, nextLessonId: 'l3'),
      'POST /learning/me/lessons/l3/complete': (_) =>
          progressJson(lessonId: 'l3', completed: true, justCompleted: true),
      'POST /learning/me/lessons/l4/quiz': (_) => quizResultJson(passed: true),
    });
    final r = repo(api);
    final beat = await r.saveProgress('l2', const ProgressBeat(positionSec: 45, playedDeltaSec: 15));
    expect(api.last('PUT /learning/me/lessons/l2/progress').data, {'positionSec': 45, 'playedDeltaSec': 15});
    expect(beat.nextLessonId, 'l3');
    await r.saveProgress('l2', const ProgressBeat(positionSec: 600, playedDeltaSec: 3, ended: true));
    expect(api.last('PUT /learning/me/lessons/l2/progress').data, {
      'positionSec': 600,
      'playedDeltaSec': 3,
      'ended': true,
    });

    final done = await r.complete('l3');
    expect(done.completed && done.justCompleted, isTrue);

    final quiz = await r.submitQuiz('l4', {
      'q1': [1],
      'q2': [0, 1],
    });
    expect(api.last('POST /learning/me/lessons/l4/quiz').data, {
      'answers': [
        {
          'questionId': 'q1',
          'selected': [1],
        },
        {
          'questionId': 'q2',
          'selected': [0, 1],
        },
      ],
    });
    expect(quiz.passed, isTrue);
    expect(quiz.review.first.correctIndexes, [1]);
    expect(quiz.progress.lessonId, 'l4');
  });

  test('a document and a resource are fetched as bytes on the API\'s origin', () async {
    final pdf = Uint8List.fromList(const [37, 80, 68, 70]);
    final api = FakeLessonApi({
      'GET http://api.test/api/v1/learning/lesson-documents/l3?pass=doc-pass': (_) => pdf,
      'GET http://api.test/uploads/checklist-1.pdf': (_) => pdf,
      'GET http://api.test/uploads/gone.pdf': (_) => (403, {'message': 'The pass has run out.'}),
    });
    final r = repo(api);
    expect(await r.documentBytes(const LessonDocument(url: documentUrl)), pdf);
    expect(
      await r.resourceBytes(
        const LessonResource(id: 'r1', kind: ResourceKind.file, title: 'Checklist', url: '/uploads/checklist-1.pdf'),
      ),
      pdf,
    );
    await expectLater(
      r.documentBytes(const LessonDocument(url: '/uploads/gone.pdf')),
      throwsA(isA<ApiError>().having((e) => e.statusCode, 'status', 403)),
    );
  });

  test('reviews are read twenty at a time', () async {
    final api = FakeLessonApi({'GET /learning/courses/FMOMS/reviews': (_) => reviewsJson(count: 2)});
    final reviews = await repo(api).reviews('FMOMS');
    expect(api.last('GET /learning/courses/FMOMS/reviews').queryParameters, {'page': 1, 'limit': 20});
    expect(reviews.total, 2);
    expect(reviews.items.first.author, 'Reviewer 0');
    expect(reviews.items.first.role, 'Facility manager');
    expect(reviews.items.first.rating, 5);
  });
}
