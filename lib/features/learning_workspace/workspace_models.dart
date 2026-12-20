/// The learner's own course page and class calendar: what the API answers, as the app reads it.
///
/// `GET /learning/me/courses/:codeOrId` ([CourseWorkspace]), `…/assignments` ([MyAssignment]), `…/attendance`
/// ([CourseSchedule]) and `GET /learning/me/classes` ([ClassEvent]). Every enum reads an unknown value as its
/// quietest member, so a value the API adds later never stops the page.
library;

import 'dart:typed_data';

import '../learning/delivery_mode_words.dart';

/// The three tabs of the course page, in the website's order.
enum WorkspaceTab {
  syllabus('Syllabus'),
  assignments('Assignments'),
  schedule('Schedule');

  const WorkspaceTab(this.label);
  final String label;
}

/// What a handout is: a stored file, a web address, or a video address.
enum MaterialKind {
  file,
  link,
  video;

  static MaterialKind fromApi(String? v) => switch (v) {
    'LINK' => link,
    'VIDEO' => video,
    _ => file,
  };
}

/// A handout: course-wide, or under one module.
class WorkspaceMaterial {
  const WorkspaceMaterial({
    required this.id,
    required this.kind,
    required this.title,
    required this.url,
    this.description,
    this.fileSize,
    this.mimeType,
  });

  final String id;
  final MaterialKind kind;
  final String title;

  /// A stored file (`/uploads/<name>`) or a web address.
  final String url;
  final String? description;
  final int? fileSize;
  final String? mimeType;

  factory WorkspaceMaterial.fromJson(Map<String, dynamic> j) => WorkspaceMaterial(
    id: '${j['id']}',
    kind: MaterialKind.fromApi(j['kind'] as String?),
    title: (j['title'] as String?) ?? '',
    url: (j['url'] as String?) ?? '',
    description: _blank(j['description']),
    fileSize: (j['fileSize'] as num?)?.toInt(),
    mimeType: _blank(j['mimeType']),
  );
}

/// A recorded lesson's kind: a video, an article (shown as "Notes"), or a quiz.
enum LessonKind {
  video,
  article,
  quiz;

  static LessonKind fromApi(String? v) => switch (v) {
    'ARTICLE' => article,
    'QUIZ' => quiz,
    _ => video,
  };
}

/// One lesson under its module, with this learner's progress. Taught courses have none today; a recorded course's
/// page is the player, which the workspace hands over to.
class WorkspaceLesson {
  const WorkspaceLesson({
    required this.id,
    required this.kind,
    required this.title,
    this.durationSec = 0,
    this.completedAt,
    this.locked,
  });

  final String id;
  final LessonKind kind;
  final String title;
  final int durationSec;
  final DateTime? completedAt;

  /// Why it does not open (`NOT_ENROLLED`, `SEQUENTIAL`, `ACCESS_ENDED`, `NOT_READY`…); null when it opens.
  final String? locked;

  bool get done => completedAt != null;

  factory WorkspaceLesson.fromJson(Map<String, dynamic> j) => WorkspaceLesson(
    id: '${j['id']}',
    kind: LessonKind.fromApi(j['kind'] as String?),
    title: (j['title'] as String?) ?? '',
    durationSec: (j['durationSec'] as num?)?.toInt() ?? 0,
    completedAt: _date(j['completedAt']),
    locked: _blank(j['locked']),
  );
}

/// A module of the syllabus.
class WorkspaceModule {
  const WorkspaceModule({
    required this.id,
    required this.title,
    this.summary,
    this.durationMin,
    this.topics = const [],
    this.materials = const [],
    this.lessons = const [],
    this.completedAt,
  });

  final String id;
  final String title;
  final String? summary;
  final int? durationMin;
  final List<String> topics;
  final List<WorkspaceMaterial> materials;
  final List<WorkspaceLesson> lessons;
  final DateTime? completedAt;

  bool get done => completedAt != null;

  /// A module with lessons is finished by finishing them: the API refuses a tick.
  bool get hasLessons => lessons.isNotEmpty;

  WorkspaceModule copyWith({DateTime? completedAt, bool clearCompleted = false}) => WorkspaceModule(
    id: id,
    title: title,
    summary: summary,
    durationMin: durationMin,
    topics: topics,
    materials: materials,
    lessons: lessons,
    completedAt: clearCompleted ? null : (completedAt ?? this.completedAt),
  );

  factory WorkspaceModule.fromJson(Map<String, dynamic> j) => WorkspaceModule(
    id: '${j['id']}',
    title: (j['title'] as String?) ?? '',
    summary: _blank(j['summary']),
    durationMin: (j['durationMin'] as num?)?.toInt(),
    topics: [for (final t in (j['topics'] as List? ?? const [])) '$t'],
    materials: [for (final m in _maps(j['materials'])) WorkspaceMaterial.fromJson(m)],
    lessons: [for (final l in _maps(j['lessons'])) WorkspaceLesson.fromJson(l)],
    completedAt: _date(j['completedAt']),
  );
}

/// The learner's certificate for the course, while it stands.
class WorkspaceCertificate {
  const WorkspaceCertificate({required this.certificateId, this.issuedAt});

  final String certificateId;
  final DateTime? issuedAt;
}

/// The learner's place, as the workspace answers it.
enum WorkspacePlace {
  pending,
  confirmed,
  waitlisted,
  cancelled,
  completed;

  static WorkspacePlace fromApi(String? v) => switch (v) {
    'CONFIRMED' => confirmed,
    'WAITLISTED' => waitlisted,
    'CANCELLED' => cancelled,
    'COMPLETED' => completed,
    _ => pending,
  };
}

/// `GET /learning/me/courses/:codeOrId`.
class CourseWorkspace {
  const CourseWorkspace({
    required this.courseId,
    required this.code,
    required this.title,
    this.slug,
    this.cpdCredits = 0,
    this.certificateEnabled = false,
    this.place = WorkspacePlace.confirmed,
    this.completedAt,
    this.modules = const [],
    this.handouts = const [],
    required this.modulesTotal,
    required this.modulesDone,
    this.certificate,
    this.recorded = false,
    this.resumeLessonId,
  });

  final String courseId;
  final String code;
  final String title;
  final String? slug;
  final int cpdCredits;
  final bool certificateEnabled;
  final WorkspacePlace place;

  /// When the place was finished; null while it runs.
  final DateTime? completedAt;
  final List<WorkspaceModule> modules;

  /// The course-wide handouts, which belong to no module.
  final List<WorkspaceMaterial> handouts;
  final int modulesTotal;
  final int modulesDone;
  final WorkspaceCertificate? certificate;

  /// A recorded video course: its page is the lesson player, never this one.
  final bool recorded;

  /// The lesson to continue on a recorded course; null with no lessons.
  final String? resumeLessonId;

  CourseWorkspace copyWith({List<WorkspaceModule>? modules, int? modulesTotal, int? modulesDone}) => CourseWorkspace(
    courseId: courseId,
    code: code,
    title: title,
    slug: slug,
    cpdCredits: cpdCredits,
    certificateEnabled: certificateEnabled,
    place: place,
    completedAt: completedAt,
    modules: modules ?? this.modules,
    handouts: handouts,
    modulesTotal: modulesTotal ?? this.modulesTotal,
    modulesDone: modulesDone ?? this.modulesDone,
    certificate: certificate,
    recorded: recorded,
    resumeLessonId: resumeLessonId,
  );

  factory CourseWorkspace.fromJson(Map<String, dynamic> j) {
    final course = (j['course'] as Map?)?.cast<String, dynamic>() ?? const {};
    final enrollment = (j['enrollment'] as Map?)?.cast<String, dynamic>() ?? const {};
    final modules = [for (final m in _maps(j['modules'])) WorkspaceModule.fromJson(m)];
    final cert = (j['certificate'] as Map?)?.cast<String, dynamic>();
    final resume = (j['resume'] as Map?)?.cast<String, dynamic>();
    return CourseWorkspace(
      courseId: '${course['id'] ?? ''}',
      code: (course['code'] as String?) ?? (course['slug'] as String?) ?? '${course['id'] ?? ''}',
      title: (course['title'] as String?) ?? '',
      slug: _blank(course['slug']),
      cpdCredits: (course['cpdCredits'] as num?)?.toInt() ?? 0,
      certificateEnabled: course['certificateEnabled'] == true,
      place: WorkspacePlace.fromApi(enrollment['status'] as String?),
      completedAt: _date(enrollment['completedAt']),
      modules: modules,
      handouts: [for (final m in _maps(j['materials'])) WorkspaceMaterial.fromJson(m)],
      modulesTotal: (j['modulesTotal'] as num?)?.toInt() ?? modules.length,
      modulesDone: (j['modulesDone'] as num?)?.toInt() ?? modules.where((m) => m.done).length,
      certificate: cert == null || cert['certificateId'] == null || cert['revokedAt'] != null
          ? null
          : WorkspaceCertificate(certificateId: '${cert['certificateId']}', issuedAt: _date(cert['issuedAt'])),
      recorded: j['delivery'] == 'RECORDED',
      resumeLessonId: resume == null ? null : _blank(resume['lessonId']),
    );
  }
}

/// Where a piece of work stands once something was handed in.
enum SubmissionStatus {
  submitted,
  graded,
  returned;

  static SubmissionStatus fromApi(String? v) => switch (v) {
    'GRADED' => graded,
    'RETURNED' => returned,
    _ => submitted,
  };
}

/// What the learner handed in for one assignment.
class AssignmentSubmission {
  const AssignmentSubmission({
    required this.id,
    required this.status,
    this.text,
    this.uploadId,
    this.fileName,
    this.fileSize,
    this.submittedAt,
    this.attempt = 1,
    this.score,
    this.feedback,
  });

  final String id;
  final SubmissionStatus status;

  /// The answer as the website's rich text (HTML).
  final String? text;

  /// The stored file's name (not a URL); `/uploads/<uploadId>` reads it.
  final String? uploadId;
  final String? fileName;
  final int? fileSize;
  final DateTime? submittedAt;
  final int attempt;
  final num? score;
  final String? feedback;

  factory AssignmentSubmission.fromJson(Map<String, dynamic> j) => AssignmentSubmission(
    id: '${j['id']}',
    status: SubmissionStatus.fromApi(j['status'] as String?),
    text: _blank(j['text']),
    uploadId: _blank(j['uploadId']),
    fileName: _blank(j['fileName']),
    fileSize: (j['fileSize'] as num?)?.toInt(),
    submittedAt: _date(j['submittedAt']),
    attempt: (j['attempt'] as num?)?.toInt() ?? 1,
    score: j['score'] as num?,
    feedback: _blank(j['feedback']),
  );
}

/// A piece of work set on the course, with the learner's hand-in.
class MyAssignment {
  const MyAssignment({
    required this.id,
    required this.title,
    this.brief = '',
    this.dueAt,
    this.maxScore = 100,
    this.submission,
  });

  final String id;
  final String title;

  /// The brief, rich text (HTML).
  final String brief;
  final DateTime? dueAt;
  final num maxScore;
  final AssignmentSubmission? submission;

  factory MyAssignment.fromJson(Map<String, dynamic> j) {
    final sub = (j['submission'] as Map?)?.cast<String, dynamic>();
    return MyAssignment(
      id: '${j['id']}',
      title: (j['title'] as String?) ?? '',
      brief: (j['brief'] as String?) ?? '',
      dueAt: _date(j['dueAt']),
      maxScore: (j['maxScore'] as num?) ?? 100,
      submission: sub == null ? null : AssignmentSubmission.fromJson(sub),
    );
  }
}

/// How a cohort meets (the shared `LearningDeliveryMode`), by the key the API stores.
enum ClassMode {
  virtual('VIRTUAL'),
  online('ONLINE'),
  inPerson('IN_PERSON'),
  hybrid('HYBRID');

  const ClassMode(this.key);

  /// The key the API stores.
  final String key;

  /// The website's words for the mode (`learningDeliveryModeLabels`, which the course pages and the partner console
  /// read too): "Virtual — live online". The mode chip sets them in Title Case.
  String get label => learningDeliveryModeLabels[key] ?? key;

  static ClassMode fromApi(String? v) => switch (v) {
    'ONLINE' => online,
    'IN_PERSON' => inPerson,
    'HYBRID' => hybrid,
    _ => virtual,
  };
}

/// The learner's own mark on a class, once the register is taken.
enum AttendanceMark {
  present('Present'),
  absent('Absent'),
  late('Late'),
  excused('Excused');

  const AttendanceMark(this.label);
  final String label;

  static AttendanceMark? fromApi(String? v) => switch (v) {
    'PRESENT' => present,
    'ABSENT' => absent,
    'LATE' => late,
    'EXCUSED' => excused,
    _ => null,
  };
}

/// One class of the learner's cohort: Day 1, Day 2 … in the order it meets.
class CourseClass {
  const CourseClass({
    required this.id,
    required this.day,
    required this.title,
    required this.startsAt,
    this.endsAt,
    this.durationMin = 60,
    this.location,
    this.mode = ClassMode.virtual,
    this.joinLink,
    this.icrMeet = false,
    this.registerTakenAt,
    this.mark,
  });

  final String id;

  /// Its place in the batch's timetable, 1-based.
  final int day;
  final String title;
  final DateTime startsAt;
  final DateTime? endsAt;

  /// From the API (`classDurationMin`); 60 for a class with no end.
  final int durationMin;

  /// The class's own venue, else the batch's.
  final String? location;
  final ClassMode mode;

  /// Where Join goes, decided by the API; null when there is nothing to join.
  final String? joinLink;

  /// The link is the class's ICR Meet room.
  final bool icrMeet;
  final DateTime? registerTakenAt;
  final AttendanceMark? mark;

  /// When the class ends: its own end, else its start and length.
  DateTime get endsAtOrLength => endsAt ?? startsAt.add(Duration(minutes: durationMin));

  factory CourseClass.fromJson(Map<String, dynamic> j) {
    final starts = _date(j['startsAt']) ?? DateTime.fromMillisecondsSinceEpoch(0);
    final ends = _date(j['endsAt']);
    final duration = (j['durationMin'] as num?)?.toInt();
    return CourseClass(
      id: '${j['id']}',
      day: (j['day'] as num?)?.toInt() ?? 1,
      title: (j['title'] as String?) ?? '',
      startsAt: starts,
      endsAt: ends,
      durationMin: duration != null && duration > 0 ? duration : _minutesBetween(starts, ends),
      location: _blank(j['location']),
      mode: ClassMode.fromApi(j['mode'] as String?),
      joinLink: _blank(j['joinLink']),
      icrMeet: j['icrMeet'] == true,
      registerTakenAt: _date(j['registerTakenAt']),
      mark: AttendanceMark.fromApi(j['status'] as String?),
    );
  }
}

/// `GET /learning/me/courses/:codeOrId/attendance`: the timetable and how the learner has done on it.
class CourseSchedule {
  const CourseSchedule({
    this.sessionsHeld = 0,
    this.attended = 0,
    this.rate,
    this.batchLocation,
    this.classes = const [],
  });

  final int sessionsHeld;
  final int attended;

  /// Percent attended of the sessions held; null before any was held.
  final int? rate;
  final String? batchLocation;
  final List<CourseClass> classes;

  factory CourseSchedule.fromJson(Map<String, dynamic> j) => CourseSchedule(
    sessionsHeld: (j['sessionsHeld'] as num?)?.toInt() ?? 0,
    attended: (j['attended'] as num?)?.toInt() ?? 0,
    rate: (j['rate'] as num?)?.round(),
    batchLocation: _blank(j['batchLocation']),
    classes: [for (final c in _maps(j['classes'])) CourseClass.fromJson(c)],
  );
}

/// One class on the calendar: a [CourseClass] told which course and cohort it belongs to.
class ClassEvent {
  const ClassEvent({required this.lesson, required this.courseCode, required this.courseTitle, this.batchTitle});

  /// The class itself (its Day number is its place in its own batch, the same in any month).
  final CourseClass lesson;
  final String courseCode;
  final String courseTitle;
  final String? batchTitle;

  String get id => lesson.id;
  DateTime get startsAt => lesson.startsAt;
  ClassMode get mode => lesson.mode;

  factory ClassEvent.fromJson(Map<String, dynamic> j) => ClassEvent(
    lesson: CourseClass.fromJson(j),
    courseCode: (j['courseCode'] as String?) ?? '',
    courseTitle: (j['courseTitle'] as String?) ?? '',
    batchTitle: _blank(j['batchTitle']),
  );
}

/// `PUT /learning/me/courses/:codeOrId/modules/:moduleId`'s answer.
class ModuleTally {
  const ModuleTally({required this.modulesTotal, required this.modulesDone, this.completed = false});

  final int modulesTotal;
  final int modulesDone;

  /// The place finished with this tick.
  final bool completed;

  factory ModuleTally.fromJson(Map<String, dynamic> j) => ModuleTally(
    modulesTotal: (j['modulesTotal'] as num?)?.toInt() ?? 0,
    modulesDone: (j['modulesDone'] as num?)?.toInt() ?? 0,
    completed: j['completed'] == true,
  );
}

/// A file the learner picked for a hand-in, before it is uploaded.
class PickedWork {
  const PickedWork({required this.bytes, required this.name});

  final Uint8List bytes;
  final String name;

  int get size => bytes.length;
}

/// A file uploaded for a hand-in (`POST /uploads?purpose=learning-assignment`).
class UploadedWork {
  const UploadedWork({required this.uploadId, required this.name, required this.size, this.mimeType});

  /// The stored file's name: the last part of the `/uploads/<name>` address, which is what the hand-in stores.
  final String uploadId;
  final String name;
  final int size;
  final String? mimeType;
}

/// Why the workspace did not open: the API's two 403s.
sealed class WorkspaceRefusal implements Exception {
  const WorkspaceRefusal();

  /// No place on the course, or a cancelled one: the course's own page, where the member enrols.
  const factory WorkspaceRefusal.notEnrolled(String coursePath) = WorkspaceNotEnrolled;

  /// A place still pending or waitlisted; [message] is the API's sentence, in the reader's language.
  const factory WorkspaceRefusal.notConfirmed(String message) = WorkspaceNotConfirmed;
}

class WorkspaceNotEnrolled extends WorkspaceRefusal {
  const WorkspaceNotEnrolled(this.coursePath);

  final String coursePath;

  @override
  bool operator ==(Object other) => other is WorkspaceNotEnrolled && other.coursePath == coursePath;

  @override
  int get hashCode => coursePath.hashCode;

  @override
  String toString() => 'WorkspaceRefusal.notEnrolled($coursePath)';
}

class WorkspaceNotConfirmed extends WorkspaceRefusal {
  const WorkspaceNotConfirmed(this.message);

  final String message;

  @override
  bool operator ==(Object other) => other is WorkspaceNotConfirmed && other.message == message;

  @override
  int get hashCode => message.hashCode;

  @override
  String toString() => message;
}

// --- reading the API's JSON --------------------------------------------------------------------------------------

String? _blank(Object? v) {
  if (v == null) return null;
  final s = '$v'.trim();
  return s.isEmpty ? null : s;
}

DateTime? _date(Object? v) => v is String && v.isNotEmpty ? DateTime.tryParse(v)?.toLocal() : null;

Iterable<Map<String, dynamic>> _maps(Object? v) =>
    (v as List? ?? const []).whereType<Map>().map((m) => m.cast<String, dynamic>());

int _minutesBetween(DateTime start, DateTime? end) {
  if (end == null) return 60;
  final m = end.difference(start).inMinutes;
  return m > 0 ? m : 60;
}
