import 'dart:typed_data';

import '../../core/api/api_error.dart';
import '../learning/learning_models.dart' show CourseReview, CourseReviews;
import 'lesson_models.dart';
import 'lesson_repository.dart';

/// The lesson player's sample course for `FEED_SOURCE=demo`: the website's seeded recorded course (code `FMOMS`,
/// `backend/prisma/seed-icr-course.ts`) cut to two sections. Notes written as text, a quiz marked here with the
/// website's rule (`gradeLessonQuiz`), and a video lesson that is not ready (there is no video in the demo, nor in
/// the seeded course). Progress is kept in memory.
class DemoLessonRepository implements LessonRepository {
  DemoLessonRepository();

  static const code = 'FMOMS';
  static const notesId = 'demo-notes';
  static const quizId = 'demo-quiz';
  static const videoId = 'demo-video';

  final _done = <String>{};
  final _best = <String, int>{};
  final _attempts = <String, int>{};
  bool _passed = false;

  static const _quizPass = 60;
  static const _questions = [
    (
      id: 'q1',
      multiple: false,
      prompt: 'Which of these does an occupant notice first?',
      options: ['The asset register', 'A broken lift', 'The maintenance budget'],
      correct: [1],
      explanation: 'Occupants judge a building by what fails in front of them.',
    ),
    (
      id: 'q2',
      multiple: true,
      prompt: 'Which belong in a service level?',
      options: ['A response time', 'A fix time', 'The supplier’s logo'],
      correct: [0, 1],
      explanation: 'A service level says how fast a request is answered and put right.',
    ),
  ];

  int get _total => 3;

  WorkspaceLesson _lesson(String id) {
    final done = _done.contains(id) ? '2026-12-01T10:00:00.000Z' : null;
    return switch (id) {
      notesId => WorkspaceLesson(
        id: notesId,
        moduleId: 'demo-m1',
        kind: LessonKind.article,
        title: 'What "running well" actually means',
        summary: 'The four things an occupant notices, and the four an auditor does.',
        isPreview: true,
        completedAt: done,
      ),
      quizId => WorkspaceLesson(
        id: quizId,
        moduleId: 'demo-m1',
        kind: LessonKind.quiz,
        title: 'Check yourself: running the facility',
        questionCount: _questions.length,
        sortOrder: 1,
        completedAt: done,
      ),
      _ => const WorkspaceLesson(
        id: videoId,
        moduleId: 'demo-m2',
        kind: LessonKind.video,
        title: 'Reactive, planned, predictive',
        summary: 'Which asset classes earn which treatment, and how to show the difference in money.',
        durationSec: 2400,
        locked: LessonLockReason.notReady,
      ),
    };
  }

  @override
  Future<LessonWorkspace> workspace(String code) async {
    final done = _done.length;
    return LessonWorkspace(
      course: const LessonCourse(
        id: 'demo-course',
        code: DemoLessonRepository.code,
        title: 'Facility Management: Operations, Maintenance & Services',
        cpdCredits: 12,
        certificateEnabled: true,
      ),
      enrollment: const LessonEnrollment(id: 'demo-place', status: 'CONFIRMED'),
      delivery: 'RECORDED',
      lessonsTotal: _total,
      lessonsDone: done,
      percent: (done * 100 / _total).round(),
      resume: LessonResume(lessonId: _done.contains(notesId) ? quizId : notesId),
      modules: [
        LessonSection(
          id: 'demo-m1',
          title: 'Operating the facility day to day',
          lessons: [_lesson(notesId), _lesson(quizId)],
        ),
        LessonSection(id: 'demo-m2', title: 'Maintenance strategy', sortOrder: 1, lessons: [_lesson(videoId)]),
      ],
    );
  }

  @override
  Future<LessonPlayback> playback(String lessonId) async => _playback(lessonId, PlaybackAccess.learner);

  @override
  Future<LessonPlayback> preview(String code, String lessonId) async {
    if (lessonId != notesId) {
      throw const LessonLocked(LessonLockReason.notEnrolled, courseCode: DemoLessonRepository.code);
    }
    return _playback(lessonId, PlaybackAccess.preview);
  }

  LessonPlayback _playback(String lessonId, PlaybackAccess access) {
    final lesson = _lesson(lessonId);
    if (lesson.locked != null) throw LessonLocked(lesson.locked!, courseCode: code);
    final learner = access == PlaybackAccess.learner;
    return LessonPlayback(
      lessonId: lesson.id,
      moduleId: lesson.moduleId,
      courseCode: code,
      title: lesson.title,
      summary: lesson.summary,
      kind: lesson.kind,
      completed: learner && lesson.done,
      access: access,
      watermark: learner ? 'Demo Learner' : null,
      bodyHtml: lesson.kind == LessonKind.article
          ? '<p>A facility runs well when the people in it stop noticing it.</p>'
                '<h3>What an occupant notices</h3><ul><li>Temperature</li><li>Cleanliness</li><li>Lifts</li>'
                '<li>How fast a complaint is answered</li></ul>'
          : null,
      quiz: lesson.kind == LessonKind.quiz
          ? LessonQuiz(
              passPercent: _quizPass,
              questions: [
                for (final q in _questions)
                  QuizQuestion(id: q.id, multiple: q.multiple, prompt: q.prompt, options: q.options),
              ],
              standing: learner && (_attempts[lessonId] ?? 0) > 0
                  ? QuizStanding(attempts: _attempts[lessonId]!, bestPercent: _best[lessonId] ?? 0, passed: _passed)
                  : null,
            )
          : null,
    );
  }

  ProgressResult _finish(String lessonId) {
    final just = _done.add(lessonId);
    final done = _done.length;
    return ProgressResult(
      lessonId: lessonId,
      completed: true,
      justCompleted: just,
      moduleCompleted: _done.containsAll({notesId, quizId}),
      lessonsDone: done,
      lessonsTotal: _total,
      percent: (done * 100 / _total).round(),
      nextLessonId: lessonId == notesId ? quizId : (lessonId == quizId ? videoId : null),
    );
  }

  @override
  Future<ProgressResult> saveProgress(String lessonId, ProgressBeat beat) async => ProgressResult(
    lessonId: lessonId,
    positionSec: beat.positionSec,
    lessonsDone: _done.length,
    lessonsTotal: _total,
    percent: (_done.length * 100 / _total).round(),
  );

  @override
  Future<ProgressResult> complete(String lessonId) async {
    if (lessonId != notesId) throw ApiError('Only notes are marked done this way.', statusCode: 400);
    return _finish(lessonId);
  }

  @override
  Future<QuizResult> submitQuiz(String lessonId, Map<String, List<int>> answers) async {
    final marks = [
      for (final q in _questions)
        () {
          final chosen = {...?answers[q.id]};
          return chosen.length == q.correct.length && q.correct.every(chosen.contains);
        }(),
    ];
    final right = marks.where((m) => m).length;
    final score = (right * 100 / _questions.length).round();
    final passed = score >= _quizPass;
    _attempts[lessonId] = (_attempts[lessonId] ?? 0) + 1;
    _best[lessonId] = score > (_best[lessonId] ?? 0) ? score : (_best[lessonId] ?? 0);
    _passed = _passed || passed;
    final progress = passed
        ? _finish(lessonId)
        : ProgressResult(
            lessonId: lessonId,
            lessonsDone: _done.length,
            lessonsTotal: _total,
            percent: (_done.length * 100 / _total).round(),
          );
    return QuizResult(
      correctCount: right,
      total: _questions.length,
      scorePercent: score,
      passPercent: _quizPass,
      passed: passed,
      review: [
        for (var i = 0; i < _questions.length; i++)
          QuizReview(
            questionId: _questions[i].id,
            correct: marks[i],
            correctIndexes: marks[i] || passed ? _questions[i].correct : null,
            explanation: marks[i] || passed ? _questions[i].explanation : null,
          ),
      ],
      attempts: _attempts[lessonId]!,
      bestPercent: _best[lessonId]!,
      progress: progress,
    );
  }

  @override
  Future<Uint8List> documentBytes(LessonDocument doc) async => Uint8List(0);

  @override
  Future<Uint8List> resourceBytes(LessonResource resource) async => Uint8List(0);

  @override
  Future<CourseReviews> reviews(String code) async => const CourseReviews(
    total: 2,
    items: [
      CourseReview(
        id: 'demo-r1',
        body: 'Practical, not theoretical. The maintenance section paid for the course.',
        author: 'ICR learner',
        role: 'Facility Manager',
        rating: 5,
      ),
      CourseReview(
        id: 'demo-r2',
        body: 'Strong on contracts and service levels.',
        author: 'ICR learner',
        role: 'Operations Lead',
        rating: 4,
      ),
    ],
  );
}
