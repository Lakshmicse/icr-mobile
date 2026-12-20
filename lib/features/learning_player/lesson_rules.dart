import 'lesson_models.dart';
import 'lesson_words.dart';

/// The lesson player's rules, all pure, each from the website's player (`LessonPlayerPage.tsx`,
/// `CurriculumSidebar.tsx`, `LessonTabs.tsx`, `ResourceViewer.tsx`, `useResourceDownload.ts`, `transcript.ts`,
/// `QuizPanel.tsx`, `features/learning/lessons.ts`) or the shared contract (`learning-video.ts`).

// ---------------------------------------------------------------------------
// Paths of the website the player links to
// ---------------------------------------------------------------------------

/// `/learning/courses/FMOMS/learn/<lessonId>`: the player on one lesson.
String lessonPath(String code, String lessonId) =>
    '/learning/courses/${Uri.encodeComponent(code)}/learn/${Uri.encodeComponent(lessonId)}';

/// The course's public page (`certificationHref`).
String coursePagePath(String code) => '/learning/professional-development/$code';

/// The learner's course (`/learning/courses/<code>`).
String courseWorkspacePath(String code) => '/learning/courses/${Uri.encodeComponent(code)}';

/// The course certificate (`courseCertificateHref`).
String courseCertificatePath(String code) => '/learning/courses/${Uri.encodeComponent(code)}/certificate';

/// My Courses (the website's My Enrolments).
const myCoursesPath = '/learning/courses';

/// The support desk.
const supportPath = '/support';

// ---------------------------------------------------------------------------
// The course and where the learner is in it
// ---------------------------------------------------------------------------

/// `h:mm:ss` or `m:ss`, the same in every language (`videoClock`).
String videoClock(num? totalSec) {
  final s = (totalSec ?? 0).round().clamp(0, 1 << 31);
  final h = s ~/ 3600;
  final m = (s % 3600) ~/ 60;
  final sec = s % 60;
  String two(int n) => n.toString().padLeft(2, '0');
  return h > 0 ? '$h:${two(m)}:${two(sec)}' : '$m:${two(sec)}';
}

/// Every module's lessons, in order.
List<WorkspaceLesson> flatLessons(LessonWorkspace workspace) => workspace.flatLessons;

/// The lesson to continue: the server's resume, else the first lesson, else null (a course with none).
String? resumeLessonId(LessonWorkspace workspace) {
  final resume = workspace.resume?.lessonId;
  if (resume != null && resume.isNotEmpty) return resume;
  final lessons = workspace.flatLessons;
  return lessons.isEmpty ? null : lessons.first.id;
}

/// The lesson after [index]: the server's own "next in order" once a progress answer has come, else the list's.
WorkspaceLesson? nextLessonOf(List<WorkspaceLesson> lessons, int index, {ProgressResult? result}) {
  final named = result?.nextLessonId;
  if (named != null) {
    for (final l in lessons) {
      if (l.id == named) return l;
    }
  }
  return index >= 0 && index < lessons.length - 1 ? lessons[index + 1] : null;
}

/// The lesson before [index], or null on the first.
WorkspaceLesson? previousLessonOf(List<WorkspaceLesson> lessons, int index) => index > 0 ? lessons[index - 1] : null;

/// Why the next lesson is still closed, or null when it opens. A course watched in order opens the next lesson
/// the moment this one is finished, before the workspace is read again.
LessonLockReason? nextLockAfter(WorkspaceLesson? next, {required bool lessonDone}) {
  final locked = next?.locked;
  if (locked == null) return null;
  if (locked == LessonLockReason.sequential && lessonDone) return null;
  return locked;
}

/// Whether this lesson is finished: by the workspace, the last progress answer, or the playback.
bool lessonIsDone(WorkspaceLesson lesson, {ProgressResult? result, LessonPlayback? playback}) =>
    lesson.done || (result?.lessonId == lesson.id && result!.completed) || (playback?.completed ?? false);

/// Whether the course is finished: the last answer says so, the place is COMPLETED, or every lesson is done.
bool courseFinished(LessonWorkspace workspace, {ProgressResult? result}) =>
    (result?.courseCompleted ?? false) ||
    workspace.enrollment.completed ||
    (workspace.lessonsTotal > 0 && workspace.lessonsDone >= workspace.lessonsTotal);

/// The learner card's button: Watch Again on a finished place, Continue Learning once begun, else Start Learning.
String continueLabel(String status, int done, int percent) {
  if (status == 'COMPLETED') return LessonWords.watchAgain;
  if (done > 0 || percent > 0) return LessonWords.continueLearning;
  return LessonWords.startLearning;
}

/// A progress answer laid over the workspace (`patchWorkspace`): the counts, where to continue, and the lesson's
/// own position, seconds and tick (its section's tick too when the answer finished it).
LessonWorkspace applyProgress(LessonWorkspace workspace, ProgressResult result, {DateTime? now}) {
  final stamp = (now ?? DateTime.now()).toUtc().toIso8601String();
  return workspace.copyWith(
    lessonsDone: result.lessonsDone,
    lessonsTotal: result.lessonsTotal,
    percent: result.percent,
    resume: LessonResume(lessonId: result.lessonId, positionSec: result.completed ? 0 : result.positionSec),
    modules: [
      for (final m in workspace.modules)
        if (!m.lessons.any((l) => l.id == result.lessonId))
          m
        else
          m.copyWith(
            completedAt: result.moduleCompleted ? (m.completedAt ?? stamp) : m.completedAt,
            lessons: [
              for (final l in m.lessons)
                if (l.id != result.lessonId)
                  l
                else
                  l.copyWith(
                    positionSec: result.positionSec,
                    playedSec: result.playedSec,
                    completedAt: result.completed ? (l.completedAt ?? stamp) : l.completedAt,
                  ),
            ],
          ),
    ],
  );
}

/// What a lock notice's one button does: a website page to open ([path]), or the lesson before to open
/// ([lessonId]).
class LockAction {
  const LockAction(this.label, {this.path, this.lessonId});

  final String label;
  final String? path;
  final String? lessonId;
}

/// The lock notice's button for [reason] (`LessonLockNotice`). SEQUENTIAL opens the lesson before when one is
/// known (the refusal's, else the list's), else goes back to the course.
LockAction lockAction(LessonLockReason reason, {required String courseCode, String? previousLessonId}) =>
    switch (reason) {
      LessonLockReason.sequential =>
        previousLessonId != null
            ? LockAction(LessonWords.openPreviousLesson, lessonId: previousLessonId)
            : LockAction(LessonWords.backToCourse, path: courseWorkspacePath(courseCode)),
      LessonLockReason.notReady => const LockAction(LessonWords.myCourses, path: myCoursesPath),
      LessonLockReason.blocked => const LockAction(LessonWords.contactSupport, path: supportPath),
      LessonLockReason.notEnrolled ||
      LessonLockReason.accessEnded => LockAction(LessonWords.goToCourse, path: coursePagePath(courseCode)),
    };

// ---------------------------------------------------------------------------
// Resources
// ---------------------------------------------------------------------------

/// A file stored on ICR, as opposed to a link that points somewhere else.
bool isOwnFile(String url) => url.startsWith('/uploads/');

const _imageTypes = ['image/png', 'image/jpeg', 'image/webp'];
const _byExtension = {
  'pdf': 'application/pdf',
  'png': 'image/png',
  'jpg': 'image/jpeg',
  'jpeg': 'image/jpeg',
  'webp': 'image/webp',
};

/// What a resource is when the app can show it (a PDF or a picture), by its type, else by its extension; null for
/// anything else (a spreadsheet, slides), which is only saved.
String? viewableTypeOf(String url, String? mimeType) {
  final named = (mimeType ?? '').toLowerCase();
  if (named == 'application/pdf' || _imageTypes.contains(named)) return named;
  return _byExtension[_extensionOf(url)];
}

/// "2.4 MB" or "512 KB"; null with no size.
String? sizeLabel(int? bytes) {
  if (bytes == null || bytes <= 0) return null;
  if (bytes < 1024 * 1024) {
    final kb = (bytes / 1024).round();
    return '${kb < 1 ? 1 : kb} KB';
  }
  return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
}

/// "drive.google.com": where a link goes.
String hostOf(String url) {
  final uri = Uri.tryParse(url);
  if (uri == null || uri.host.isEmpty) return url;
  return uri.hasPort && uri.port != 80 && uri.port != 443 ? '${uri.host}:${uri.port}' : uri.host;
}

String _extensionOf(String name) {
  final path = name.split('?').first.split('#').first;
  final last = path.split('/').last;
  final dot = last.lastIndexOf('.');
  return dot < 0 ? '' : last.substring(dot + 1).toLowerCase();
}

/// The name a file is saved under: [name] with the stored file's extension (`downloadName`). A name carrying
/// another file's extension takes this one's; a title like "CV v1.2" keeps its ".2".
String downloadNameFor(String? name, String fileUrl) {
  final ext = _extensionOf(fileUrl);
  final trimmed = (name ?? '').trim();
  final base = trimmed.isNotEmpty
      ? trimmed
      : (fileUrl.split('?').first.split('/').last.isNotEmpty ? fileUrl.split('?').first.split('/').last : 'download');
  if (ext.isEmpty || _extensionOf(base) == ext) return base;
  final own = _extensionOf(base);
  final stem = RegExp(r'^[a-z]{2,5}$').hasMatch(own) ? base.substring(0, base.lastIndexOf('.')) : base;
  return '$stem.$ext';
}

// ---------------------------------------------------------------------------
// Transcript and chapters
// ---------------------------------------------------------------------------

/// One spoken line of a lesson, with the second it starts at.
class TranscriptCue {
  const TranscriptCue(this.atSec, this.text);

  final int atSec;
  final String text;

  @override
  bool operator ==(Object other) => other is TranscriptCue && other.atSec == atSec && other.text == text;

  @override
  int get hashCode => Object.hash(atSec, text);

  @override
  String toString() => 'cue($atSec, $text)';
}

final _cueTime = RegExp(r'(?:(\d{1,3}):)?(\d{1,2}):(\d{2})(?:[.,]\d{1,3})?');

/// A lesson's captions as a transcript (`parseVttCues`): each cue's start and its words, the markup a cue may
/// carry removed, notes and styles skipped, a cue with no words left out.
List<TranscriptCue> parseVttCues(String vtt) {
  final cues = <TranscriptCue>[];
  for (final block in vtt.replaceAll('\r', '').split(RegExp(r'\n{2,}'))) {
    final lines = [
      for (final line in block.split('\n'))
        if (line.trim().isNotEmpty) line.trim(),
    ];
    final timing = lines.indexWhere((line) => line.contains('-->'));
    if (timing < 0) continue;
    final start = _cueTime.firstMatch(lines[timing].split('-->').first);
    if (start == null) continue;
    final text = lines
        .sublist(timing + 1)
        .join(' ')
        .replaceAll(RegExp(r'<[^>]*>'), '')
        .replaceAll('&nbsp;', ' ')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&amp;', '&')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (text.isEmpty) continue;
    final at = int.parse(start.group(1) ?? '0') * 3600 + int.parse(start.group(2)!) * 60 + int.parse(start.group(3)!);
    cues.add(TranscriptCue(at, text));
  }
  return cues;
}

/// The captions read as the transcript: the reader's language when the lesson has it, else its base language,
/// else the first; null with none.
CaptionTrack? transcriptCaption(List<CaptionTrack> captions, String locale) {
  if (captions.isEmpty) return null;
  final want = locale.toLowerCase();
  for (final c in captions) {
    if (c.language.toLowerCase() == want) return c;
  }
  final base = want.split('-').first;
  for (final c in captions) {
    if (c.language.toLowerCase().split('-').first == base) return c;
  }
  return captions.first;
}

/// The chapter the playhead is in: the last one starting at or before [sec]; null before the first.
LessonChapter? chapterAt(List<LessonChapter> chapters, num sec) {
  LessonChapter? found;
  for (final c in chapters) {
    if (c.atSec <= sec && (found == null || c.atSec >= found.atSec)) found = c;
  }
  return found;
}

// ---------------------------------------------------------------------------
// The stream
// ---------------------------------------------------------------------------

const _loopbacks = {'localhost', '127.0.0.1'};

/// The address the app's player loads. The local video store (laptops, a local API) builds its address from the
/// API's own public origin, `http://localhost:3001`, which on the emulator is the emulator itself: when the app
/// talks to a local (http) API, a loopback stream origin is replaced by the app's own API origin. Anything else
/// (a CloudFront address) is played as it is.
String streamUrlFor(String url, String apiBase) {
  final stream = Uri.tryParse(url);
  final api = Uri.tryParse(apiBase);
  if (stream == null || api == null) return url;
  if (!_loopbacks.contains(stream.host) || api.scheme != 'http' || api.host.isEmpty) return url;
  if (stream.host == api.host && stream.port == api.port) return url;
  return stream.replace(scheme: api.scheme, host: api.host, port: api.port).toString();
}

/// The `Cookie` header for the CloudFront cookies an app pass carries; null with none.
String? cookieHeader(Map<String, String>? cookies) {
  if (cookies == null || cookies.isEmpty) return null;
  return [for (final e in cookies.entries) '${e.key}=${e.value}'].join('; ');
}

/// Where a video starts: where the viewer stopped, or the beginning when that is within 3 s of the end.
int startPositionFor(int positionSec, int durationSec) =>
    durationSec > 0 && positionSec > durationSec - 3 ? 0 : (positionSec < 0 ? 0 : positionSec);

// ---------------------------------------------------------------------------
// Quiz
// ---------------------------------------------------------------------------

/// A tap on option [index]: one answer replaces the other, several are toggled and kept in order.
List<int> toggleAnswer(List<int> now, int index, {required bool multiple}) {
  if (!multiple) return [index];
  final next = now.contains(index) ? [...now.where((i) => i != index)] : [...now, index];
  return next..sort();
}

/// Try Again: keep the answers to the questions marked right, clear the rest.
Map<String, List<int>> keepRightAnswers(Map<String, List<int>> picked, List<QuizReview> review) {
  final right = {
    for (final r in review)
      if (r.correct) r.questionId,
  };
  return {
    for (final e in picked.entries)
      if (right.contains(e.key)) e.key: e.value,
  };
}
