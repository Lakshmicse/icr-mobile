/// The recorded course a learner watches, as `GET /learning/me/courses/:code` and the lesson calls answer it
/// (website contract: `packages/shared/src/learning-video.ts` and `learning-quiz.ts`). Every `fromJson` reads what
/// is there and leaves out what is not, as the other features' models do.
library;

/// What a lesson is. The stored ARTICLE is called "Notes" on every screen.
enum LessonKind {
  video,
  article,
  quiz;

  static LessonKind fromApi(Object? raw) => switch (raw) {
    'ARTICLE' => LessonKind.article,
    'QUIZ' => LessonKind.quiz,
    _ => LessonKind.video,
  };
}

/// Why a lesson does not open (`lesson-access.rules.ts`), in the server's order.
enum LessonLockReason {
  notEnrolled('NOT_ENROLLED'),
  accessEnded('ACCESS_ENDED'),
  notReady('NOT_READY'),
  blocked('BLOCKED'),
  sequential('SEQUENTIAL');

  const LessonLockReason(this.api);

  final String api;

  /// A reason the app does not know counts as NOT_ENROLLED, as the website reads it (`lessonLockOf`).
  static LessonLockReason fromApi(Object? raw) =>
      LessonLockReason.values.firstWhere((r) => r.api == raw, orElse: () => LessonLockReason.notEnrolled);

  /// A lesson row's padlock: null when it opens.
  static LessonLockReason? maybe(Object? raw) => raw is String && raw.isNotEmpty ? fromApi(raw) : null;
}

/// A resource's kind (`LessonResourceDto.kind`): a stored file, a link, or a video link.
enum ResourceKind {
  file,
  link,
  video;

  static ResourceKind fromApi(Object? raw) => switch (raw) {
    'LINK' => ResourceKind.link,
    'VIDEO' => ResourceKind.video,
    _ => ResourceKind.file,
  };
}

String _str(Object? v) => v is String ? v : (v == null ? '' : '$v');
String? _text(Object? v) => v is String && v.trim().isNotEmpty ? v : null;
int _int(Object? v) => v is num ? v.toInt() : (v is String ? int.tryParse(v) ?? 0 : 0);
int? _intOrNull(Object? v) => v is num ? v.toInt() : null;
bool _bool(Object? v) => v == true;
DateTime? _date(Object? v) => v is String ? DateTime.tryParse(v) : null;
Map<String, dynamic> _map(Object? v) => v is Map ? v.cast<String, dynamic>() : const {};
List<Map<String, dynamic>> _maps(Object? v) => [
  if (v is List)
    for (final e in v)
      if (e is Map) e.cast<String, dynamic>(),
];

/// A file or link that goes with a lesson.
class LessonResource {
  const LessonResource({
    required this.id,
    required this.kind,
    required this.title,
    required this.url,
    this.description,
    this.fileSize,
    this.mimeType,
  });

  factory LessonResource.fromJson(Map<String, dynamic> j) => LessonResource(
    id: _str(j['id']),
    kind: ResourceKind.fromApi(j['kind']),
    title: _str(j['title']),
    description: _text(j['description']),
    url: _str(j['url']),
    fileSize: _intOrNull(j['fileSize']),
    mimeType: _text(j['mimeType']),
  );

  final String id;
  final ResourceKind kind;
  final String title;
  final String? description;

  /// `/uploads/<file>` for a stored file, else where the link points.
  final String url;
  final int? fileSize;
  final String? mimeType;
}

/// One lesson with this learner's progress on it (`WorkspaceLessonDto`).
class WorkspaceLesson {
  const WorkspaceLesson({
    required this.id,
    required this.moduleId,
    required this.kind,
    required this.title,
    this.summary,
    this.durationSec = 0,
    this.questionCount = 0,
    this.isPreview = false,
    this.sortOrder = 0,
    this.positionSec = 0,
    this.playedSec = 0,
    this.completedAt,
    this.locked,
    this.resources = const [],
  });

  factory WorkspaceLesson.fromJson(Map<String, dynamic> j, {String? moduleId}) => WorkspaceLesson(
    id: _str(j['id']),
    moduleId: _text(j['moduleId']) ?? moduleId ?? '',
    kind: LessonKind.fromApi(j['kind']),
    title: _str(j['title']),
    summary: _text(j['summary']),
    durationSec: _int(j['durationSec']),
    questionCount: _int(j['questionCount']),
    isPreview: _bool(j['isPreview']),
    sortOrder: _int(j['sortOrder']),
    positionSec: _int(j['positionSec']),
    playedSec: _int(j['playedSec']),
    completedAt: _text(j['completedAt']),
    locked: LessonLockReason.maybe(j['locked']),
    resources: [for (final r in _maps(j['resources'])) LessonResource.fromJson(r)],
  );

  final String id;
  final String moduleId;
  final LessonKind kind;
  final String title;
  final String? summary;
  final int durationSec;

  /// A quiz's size; 0 for any other lesson.
  final int questionCount;
  final bool isPreview;
  final int sortOrder;
  final int positionSec;
  final int playedSec;

  /// When it was finished (ISO); null while it is not.
  final String? completedAt;

  /// Why it does not open; null when it does. Drawn as the server says, never worked out in the app.
  final LessonLockReason? locked;
  final List<LessonResource> resources;

  bool get done => completedAt != null;

  WorkspaceLesson copyWith({int? positionSec, int? playedSec, String? completedAt}) => WorkspaceLesson(
    id: id,
    moduleId: moduleId,
    kind: kind,
    title: title,
    summary: summary,
    durationSec: durationSec,
    questionCount: questionCount,
    isPreview: isPreview,
    sortOrder: sortOrder,
    positionSec: positionSec ?? this.positionSec,
    playedSec: playedSec ?? this.playedSec,
    completedAt: completedAt ?? this.completedAt,
    locked: locked,
    resources: resources,
  );
}

/// A section of the course: one of its modules, with its lessons.
class LessonSection {
  const LessonSection({
    required this.id,
    required this.title,
    this.summary,
    this.sortOrder = 0,
    this.completedAt,
    this.lessons = const [],
  });

  factory LessonSection.fromJson(Map<String, dynamic> j) {
    final id = _str(j['id']);
    return LessonSection(
      id: id,
      title: _str(j['title']),
      summary: _text(j['summary']),
      sortOrder: _int(j['sortOrder']),
      completedAt: _text(j['completedAt']),
      lessons: [for (final l in _maps(j['lessons'])) WorkspaceLesson.fromJson(l, moduleId: id)],
    );
  }

  final String id;
  final String title;
  final String? summary;
  final int sortOrder;
  final String? completedAt;
  final List<WorkspaceLesson> lessons;

  LessonSection copyWith({String? completedAt, List<WorkspaceLesson>? lessons}) => LessonSection(
    id: id,
    title: title,
    summary: summary,
    sortOrder: sortOrder,
    completedAt: completedAt ?? this.completedAt,
    lessons: lessons ?? this.lessons,
  );
}

/// The course's header in the workspace.
class LessonCourse {
  const LessonCourse({
    required this.id,
    required this.code,
    required this.title,
    this.slug,
    this.level,
    this.cpdCredits = 0,
    this.certificateEnabled = false,
  });

  factory LessonCourse.fromJson(Map<String, dynamic> j) => LessonCourse(
    id: _str(j['id']),
    code: _str(j['code']),
    title: _str(j['title']),
    slug: _text(j['slug']),
    level: _text(j['level']),
    cpdCredits: _int(j['cpdCredits']),
    certificateEnabled: _bool(j['certificateEnabled']),
  );

  final String id;
  final String code;
  final String title;
  final String? slug;
  final String? level;
  final int cpdCredits;
  final bool certificateEnabled;
}

/// The learner's place: CONFIRMED or COMPLETED (the workspace refuses any other).
class LessonEnrollment {
  const LessonEnrollment({required this.id, required this.status, this.completedAt});

  factory LessonEnrollment.fromJson(Map<String, dynamic> j) =>
      LessonEnrollment(id: _str(j['id']), status: _str(j['status']), completedAt: _text(j['completedAt']));

  final String id;
  final String status;
  final String? completedAt;

  bool get completed => status == 'COMPLETED';
}

/// The course certificate, once issued.
class LessonCertificate {
  const LessonCertificate({required this.certificateId, this.issuedAt, this.revokedAt});

  factory LessonCertificate.fromJson(Map<String, dynamic> j) => LessonCertificate(
    certificateId: _str(j['certificateId']),
    issuedAt: _text(j['issuedAt']),
    revokedAt: _text(j['revokedAt']),
  );

  final String certificateId;
  final String? issuedAt;
  final String? revokedAt;
}

/// Where to continue: the last lesson opened, else the first unfinished one.
class LessonResume {
  const LessonResume({required this.lessonId, this.positionSec = 0});

  final String lessonId;
  final int positionSec;
}

/// The learner's workspace for a recorded course: the lesson half of `GET /learning/me/courses/:code`, with the
/// course header. Its taught-course half (materials, topics) is not read here.
class LessonWorkspace {
  const LessonWorkspace({
    required this.course,
    required this.enrollment,
    this.modules = const [],
    this.certificate,
    this.delivery = 'RECORDED',
    this.sequential = false,
    this.lessonsTotal = 0,
    this.lessonsDone = 0,
    this.percent = 0,
    this.resume,
    this.accessEndsAt,
    this.accessExpired = false,
  });

  factory LessonWorkspace.fromJson(Map<String, dynamic> j) {
    final resume = _map(j['resume']);
    final cert = j['certificate'];
    return LessonWorkspace(
      course: LessonCourse.fromJson(_map(j['course'])),
      enrollment: LessonEnrollment.fromJson(_map(j['enrollment'])),
      modules: [for (final m in _maps(j['modules'])) LessonSection.fromJson(m)],
      certificate: cert is Map ? LessonCertificate.fromJson(cert.cast<String, dynamic>()) : null,
      delivery: _text(j['delivery']) ?? 'COHORT',
      sequential: _bool(j['sequential']),
      lessonsTotal: _int(j['lessonsTotal']),
      lessonsDone: _int(j['lessonsDone']),
      percent: _int(j['percent']),
      resume: _text(resume['lessonId']) == null
          ? null
          : LessonResume(lessonId: _str(resume['lessonId']), positionSec: _int(resume['positionSec'])),
      accessEndsAt: _date(j['accessEndsAt']),
      accessExpired: _bool(j['accessExpired']),
    );
  }

  final LessonCourse course;
  final LessonEnrollment enrollment;
  final List<LessonSection> modules;
  final LessonCertificate? certificate;

  /// COHORT or RECORDED.
  final String delivery;
  final bool sequential;
  final int lessonsTotal;
  final int lessonsDone;
  final int percent;
  final LessonResume? resume;
  final DateTime? accessEndsAt;
  final bool accessExpired;

  bool get recorded => delivery == 'RECORDED';

  /// Every module's lessons, in order.
  List<WorkspaceLesson> get flatLessons => [for (final m in modules) ...m.lessons];

  /// The modules with at least one lesson: the course list's sections.
  List<LessonSection> get sections => [
    for (final m in modules)
      if (m.lessons.isNotEmpty) m,
  ];

  LessonWorkspace copyWith({
    List<LessonSection>? modules,
    int? lessonsTotal,
    int? lessonsDone,
    int? percent,
    LessonResume? resume,
  }) => LessonWorkspace(
    course: course,
    enrollment: enrollment,
    modules: modules ?? this.modules,
    certificate: certificate,
    delivery: delivery,
    sequential: sequential,
    lessonsTotal: lessonsTotal ?? this.lessonsTotal,
    lessonsDone: lessonsDone ?? this.lessonsDone,
    percent: percent ?? this.percent,
    resume: resume ?? this.resume,
    accessEndsAt: accessEndsAt,
    accessExpired: accessExpired,
  );
}

/// What to play (`PlaybackStreamDto`).
class PlaybackStream {
  const PlaybackStream({
    required this.format,
    required this.url,
    this.mimeType,
    this.withCredentials = false,
    this.expiresAt,
    this.cookies,
  });

  factory PlaybackStream.fromJson(Map<String, dynamic> j) {
    final cookies = j['cookies'];
    return PlaybackStream(
      format: _text(j['format']) ?? 'file',
      url: _str(j['url']),
      mimeType: _text(j['mimeType']),
      withCredentials: _bool(j['withCredentials']),
      expiresAt: _date(j['expiresAt']),
      cookies: cookies is Map ? {for (final e in cookies.entries) '${e.key}': '${e.value}'} : null,
    );
  }

  /// `hls` (an adaptive playlist) or `file` (one plain file, the local store).
  final String format;
  final String url;
  final String? mimeType;
  final bool withCredentials;
  final DateTime? expiresAt;

  /// The CloudFront cookies the app's player must send itself (only for `client: 'app'`).
  final Map<String, String>? cookies;

  bool get isHls => format == 'hls';
}

/// A notes lesson's PDF: an address that carries a ten-minute pass.
class LessonDocument {
  const LessonDocument({required this.url, this.name, this.sizeBytes, this.expiresAt});

  factory LessonDocument.fromJson(Map<String, dynamic> j) => LessonDocument(
    url: _str(j['url']),
    name: _text(j['name']),
    sizeBytes: _intOrNull(j['sizeBytes']),
    expiresAt: _date(j['expiresAt']),
  );

  /// Root-relative to the API's origin: `/api/v1/learning/lesson-documents/<id>?pass=…`.
  final String url;
  final String? name;
  final int? sizeBytes;
  final DateTime? expiresAt;
}

/// One language's captions, as WebVTT text.
class CaptionTrack {
  const CaptionTrack({required this.language, required this.label, required this.vtt});

  factory CaptionTrack.fromJson(Map<String, dynamic> j) =>
      CaptionTrack(language: _str(j['language']), label: _str(j['label']), vtt: _str(j['vtt']));

  final String language;
  final String label;
  final String vtt;
}

/// A named point in the video.
class LessonChapter {
  const LessonChapter({required this.atSec, required this.title});

  factory LessonChapter.fromJson(Map<String, dynamic> j) =>
      LessonChapter(atSec: _int(j['atSec']), title: _str(j['title']));

  final int atSec;
  final String title;
}

/// As what the viewer watches: only a LEARNER saves progress.
enum PlaybackAccess {
  learner,
  preview,
  staff;

  static PlaybackAccess fromApi(Object? raw) => switch (raw) {
    'LEARNER' => PlaybackAccess.learner,
    'STAFF' => PlaybackAccess.staff,
    _ => PlaybackAccess.preview,
  };
}

/// Everything the player needs for one lesson (`LessonPlaybackDto`).
class LessonPlayback {
  const LessonPlayback({
    required this.lessonId,
    required this.kind,
    required this.title,
    this.moduleId = '',
    this.courseId = '',
    this.courseCode = '',
    this.summary,
    this.bodyHtml,
    this.document,
    this.quiz,
    this.durationSec = 0,
    this.stream,
    this.posterUrl,
    this.captions = const [],
    this.chapters = const [],
    this.positionSec = 0,
    this.completed = false,
    this.completePercent = 0,
    this.watermark,
    this.access = PlaybackAccess.preview,
    this.heartbeatSeconds = 15,
  });

  factory LessonPlayback.fromJson(Map<String, dynamic> j) {
    final stream = j['stream'];
    final document = j['document'];
    final quiz = j['quiz'];
    return LessonPlayback(
      lessonId: _str(j['lessonId']),
      moduleId: _str(j['moduleId']),
      courseId: _str(j['courseId']),
      courseCode: _str(j['courseCode']),
      title: _str(j['title']),
      summary: _text(j['summary']),
      kind: LessonKind.fromApi(j['kind']),
      bodyHtml: _text(j['bodyHtml']),
      document: document is Map ? LessonDocument.fromJson(document.cast<String, dynamic>()) : null,
      quiz: quiz is Map ? LessonQuiz.fromJson(quiz.cast<String, dynamic>()) : null,
      durationSec: _int(j['durationSec']),
      stream: stream is Map ? PlaybackStream.fromJson(stream.cast<String, dynamic>()) : null,
      posterUrl: _text(j['posterUrl']),
      captions: [for (final c in _maps(j['captions'])) CaptionTrack.fromJson(c)],
      chapters: [for (final c in _maps(j['chapters'])) LessonChapter.fromJson(c)],
      positionSec: _int(j['positionSec']),
      completed: _bool(j['completed']),
      completePercent: _int(j['completePercent']),
      watermark: _text(j['watermark']),
      access: PlaybackAccess.fromApi(j['access']),
      heartbeatSeconds: _int(j['heartbeatSeconds']) == 0 ? 15 : _int(j['heartbeatSeconds']),
    );
  }

  final String lessonId;
  final String moduleId;
  final String courseId;
  final String courseCode;
  final String title;
  final String? summary;
  final LessonKind kind;

  /// Notes written before notes were PDFs: the sanitised text.
  final String? bodyHtml;
  final LessonDocument? document;
  final LessonQuiz? quiz;
  final int durationSec;
  final PlaybackStream? stream;
  final String? posterUrl;
  final List<CaptionTrack> captions;
  final List<LessonChapter> chapters;

  /// Where this viewer stopped; 0 for a preview, a first play or a finished lesson.
  final int positionSec;
  final bool completed;
  final int completePercent;

  /// The viewer's name, drawn over the picture and the pages; null for a preview.
  final String? watermark;
  final PlaybackAccess access;
  final int heartbeatSeconds;

  bool get isLearner => access == PlaybackAccess.learner;

  /// The same lesson with a fresh pass (a renewal): only the stream and the document change.
  LessonPlayback withPass(LessonPlayback fresh) => LessonPlayback(
    lessonId: lessonId,
    moduleId: moduleId,
    courseId: courseId,
    courseCode: courseCode,
    title: title,
    summary: summary,
    kind: kind,
    bodyHtml: bodyHtml,
    document: fresh.document ?? document,
    quiz: quiz,
    durationSec: durationSec,
    stream: fresh.stream ?? stream,
    posterUrl: posterUrl,
    captions: captions,
    chapters: chapters,
    positionSec: positionSec,
    completed: completed,
    completePercent: completePercent,
    watermark: watermark,
    access: access,
    heartbeatSeconds: heartbeatSeconds,
  );
}

/// The player's heartbeat (`LessonProgressRequest`).
class ProgressBeat {
  const ProgressBeat({required this.positionSec, required this.playedDeltaSec, this.ended = false});

  final int positionSec;

  /// Content seconds actually played since the last beat.
  final int playedDeltaSec;
  final bool ended;

  Map<String, dynamic> toJson() => {
    'positionSec': positionSec,
    'playedDeltaSec': playedDeltaSec,
    if (ended) 'ended': true,
  };

  @override
  String toString() => 'beat($positionSec, +$playedDeltaSec${ended ? ', ended' : ''})';
}

/// The answer to a heartbeat, a Mark as Done, or a quiz's progress (`LessonProgressResultDto`).
class ProgressResult {
  const ProgressResult({
    required this.lessonId,
    this.positionSec = 0,
    this.playedSec = 0,
    this.completed = false,
    this.justCompleted = false,
    this.moduleCompleted = false,
    this.lessonsDone = 0,
    this.lessonsTotal = 0,
    this.percent = 0,
    this.courseCompleted = false,
    this.nextLessonId,
  });

  factory ProgressResult.fromJson(Map<String, dynamic> j) => ProgressResult(
    lessonId: _str(j['lessonId']),
    positionSec: _int(j['positionSec']),
    playedSec: _int(j['playedSec']),
    completed: _bool(j['completed']),
    justCompleted: _bool(j['justCompleted']),
    moduleCompleted: _bool(j['moduleCompleted']),
    lessonsDone: _int(j['lessonsDone']),
    lessonsTotal: _int(j['lessonsTotal']),
    percent: _int(j['percent']),
    courseCompleted: _bool(j['courseCompleted']),
    nextLessonId: _text(j['nextLessonId']),
  );

  final String lessonId;
  final int positionSec;
  final int playedSec;
  final bool completed;
  final bool justCompleted;
  final bool moduleCompleted;
  final int lessonsDone;
  final int lessonsTotal;
  final int percent;
  final bool courseCompleted;
  final String? nextLessonId;
}

/// A quiz question as the learner gets it: never its answer.
class QuizQuestion {
  const QuizQuestion({required this.id, required this.multiple, required this.prompt, required this.options});

  factory QuizQuestion.fromJson(Map<String, dynamic> j) => QuizQuestion(
    id: _str(j['id']),
    multiple: j['type'] == 'MULTIPLE',
    prompt: _str(j['prompt']),
    options: [for (final o in (j['options'] is List ? j['options'] as List : const [])) '$o'],
  );

  final String id;

  /// MULTIPLE (every answer that applies); else SINGLE (one answer).
  final bool multiple;
  final String prompt;
  final List<String> options;
}

/// How the learner has done on a quiz before.
class QuizStanding {
  const QuizStanding({this.attempts = 0, this.bestPercent = 0, this.passed = false});

  factory QuizStanding.fromJson(Map<String, dynamic> j) =>
      QuizStanding(attempts: _int(j['attempts']), bestPercent: _int(j['bestPercent']), passed: _bool(j['passed']));

  final int attempts;
  final int bestPercent;
  final bool passed;
}

/// The quiz on a playback answer.
class LessonQuiz {
  const LessonQuiz({this.passPercent = 0, this.questions = const [], this.standing});

  factory LessonQuiz.fromJson(Map<String, dynamic> j) {
    final standing = j['standing'];
    return LessonQuiz(
      passPercent: _int(j['passPercent']),
      questions: [for (final q in _maps(j['questions'])) QuizQuestion.fromJson(q)],
      standing: standing is Map ? QuizStanding.fromJson(standing.cast<String, dynamic>()) : null,
    );
  }

  final int passPercent;
  final List<QuizQuestion> questions;
  final QuizStanding? standing;
}

/// How one question went.
class QuizReview {
  const QuizReview({required this.questionId, required this.correct, this.correctIndexes, this.explanation});

  factory QuizReview.fromJson(Map<String, dynamic> j) => QuizReview(
    questionId: _str(j['questionId']),
    correct: _bool(j['correct']),
    correctIndexes: j['correctIndexes'] is List ? [for (final i in j['correctIndexes'] as List) _int(i)] : null,
    explanation: _text(j['explanation']),
  );

  final String questionId;
  final bool correct;

  /// The right answers: only for a question answered right, or for all once the quiz is passed.
  final List<int>? correctIndexes;
  final String? explanation;
}

/// The answer to a quiz attempt (`LessonQuizResultDto`).
class QuizResult {
  const QuizResult({
    required this.correctCount,
    required this.total,
    required this.scorePercent,
    required this.passPercent,
    required this.passed,
    required this.review,
    required this.attempts,
    required this.bestPercent,
    required this.progress,
  });

  factory QuizResult.fromJson(Map<String, dynamic> j) => QuizResult(
    correctCount: _int(j['correctCount']),
    total: _int(j['total']),
    scorePercent: _int(j['scorePercent']),
    passPercent: _int(j['passPercent']),
    passed: _bool(j['passed']),
    review: [for (final r in _maps(j['review'])) QuizReview.fromJson(r)],
    attempts: _int(j['attempts']),
    bestPercent: _int(j['bestPercent']),
    progress: ProgressResult.fromJson(_map(j['progress'])),
  );

  final int correctCount;
  final int total;
  final int scorePercent;
  final int passPercent;
  final bool passed;
  final List<QuizReview> review;
  final int attempts;
  final int bestPercent;
  final ProgressResult progress;
}

// ---------------------------------------------------------------------------
// Refusals
// ---------------------------------------------------------------------------

/// A lesson that will not open (`code: 'LESSON_LOCKED'`), read from the refusal's `reason`, never its words.
class LessonLocked implements Exception {
  const LessonLocked(this.reason, {this.courseCode, this.previousLessonId, this.previousLessonTitle, this.message});

  factory LessonLocked.fromBody(Map<String, dynamic> body) {
    final raw = body['message'];
    return LessonLocked(
      LessonLockReason.fromApi(body['reason']),
      courseCode: _text(body['courseCode']),
      previousLessonId: _text(body['previousLessonId']),
      previousLessonTitle: _text(body['previousLessonTitle']),
      message: raw is String ? raw : (raw is List && raw.isNotEmpty ? '${raw.first}' : null),
    );
  }

  final LessonLockReason reason;
  final String? courseCode;

  /// SEQUENTIAL: the lesson to finish first, when the server names it.
  final String? previousLessonId;
  final String? previousLessonTitle;

  /// The server's own sentence.
  final String? message;

  @override
  String toString() => 'LessonLocked(${reason.api})';
}

/// The learner holds no confirmed place on the course: the workspace answered 403.
class CourseNotEnrolled implements Exception {
  const CourseNotEnrolled([this.courseCode]);

  final String? courseCode;

  @override
  String toString() => 'CourseNotEnrolled($courseCode)';
}

/// Too many free previews from this address in a minute (429).
class PreviewRateLimited implements Exception {
  const PreviewRateLimited();
}
