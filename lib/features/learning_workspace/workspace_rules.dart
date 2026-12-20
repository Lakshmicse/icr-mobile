/// The rules of the learner's course page and class calendar, as pure functions: where a place opens, which tab a
/// link names, the progress and finished lines, an assignment's state, when a class may be joined, and how the
/// calendar's month and tabs are worked out. Each is the website's, named where it comes from.
library;

import '../../core/util/join_window.dart';
import '../learning/learning_models.dart' show EnrolmentStatus;
import 'workspace_format.dart';
import 'workspace_models.dart';

// --- where a place opens -------------------------------------------------------------------------------------------

/// Where a member's own course opens from My Courses.
enum LearnerTarget {
  /// The learner's course page (Syllabus, Assignments, Schedule).
  workspace,

  /// The course's own page (the app's course sheet).
  courseSheet,
}

/// The website's `learnerCourseHref` (`features/learning/learnerCourseHref.ts`): a confirmed or finished place on a
/// course that is not recorded opens the learner's course page; anything else (no place, pending, waitlisted,
/// cancelled, any recorded course) the course's own page. [recorded] null is "not known": the course page then
/// hands a recorded course to its player itself.
LearnerTarget learnerCourseTarget({required EnrolmentStatus? status, bool? recorded}) {
  final open = status == EnrolmentStatus.confirmed || status == EnrolmentStatus.completed;
  return open && recorded != true ? LearnerTarget.workspace : LearnerTarget.courseSheet;
}

/// The tab a `?tab=` names (`tabFromQuery`, `CourseWorkspacePage.tsx`): the Syllabus when none or an unknown one;
/// the old `attendance` is the Schedule, which absorbed it in Nov 2026.
WorkspaceTab workspaceTabFromQuery(String? tab) => switch (tab) {
  'assignments' => WorkspaceTab.assignments,
  'schedule' || 'attendance' => WorkspaceTab.schedule,
  _ => WorkspaceTab.syllabus,
};

/// Where a member with no place is sent (`notEnrolledCoursePath`, `courseRefusals.ts`): the API's `coursePath` when
/// it is an address inside Learning, else the course's Professional Development page.
String notEnrolledPath(String? courseCode, String? coursePath) {
  final path = coursePath?.trim() ?? '';
  if (RegExp(r'^/learning/[A-Za-z0-9]').hasMatch(path)) return path;
  return '/learning/professional-development/${Uri.encodeComponent((courseCode ?? '').trim())}';
}

/// The first lesson of the first module that has one (`firstLessonId`, `features/learning/lessons.ts`).
String? firstLessonId(List<WorkspaceModule> modules) {
  for (final m in modules) {
    if (m.lessons.isNotEmpty) return m.lessons.first.id;
  }
  return null;
}

/// The player's address for a lesson (`lessonHref`).
String lessonPath(String code, String lessonId) =>
    '/learning/courses/${Uri.encodeComponent(code)}/learn/${Uri.encodeComponent(lessonId)}';

/// The course certificate's address (`courseCertificateHref`).
String certificatePath(String code) => '/learning/courses/${Uri.encodeComponent(code)}/certificate';

/// The member's My Courses (the website's `/learning/courses`), where the page's My Courses button goes.
const myCoursesPath = '/learning/courses';

// --- progress -----------------------------------------------------------------------------------------------------

/// The bar's share, 0 to 100: none of nothing is 0.
int progressPercent(int done, int total) => total <= 0 ? 0 : ((done / total) * 100).round().clamp(0, 100);

/// Every module ticked off, of a syllabus that has any.
bool isFinished(int done, int total) => total > 0 && done >= total;

/// The finished callout's sentence (`finishedCertificate`, `finishedCpd`, `finished`), without the website's dash.
String finishedLine({required bool hasCertificate, required int cpdCredits}) {
  if (hasCertificate) return 'Course finished. Your certificate is ready.';
  if (cpdCredits > 0) return 'Course finished. $cpdCredits CPD credits were added to your record.';
  return 'Course finished.';
}

// --- assignments --------------------------------------------------------------------------------------------------

/// The colour of an assignment's chip.
enum AssignmentChipKind { graded, handedIn, sentBack, overdue, notHandedIn }

/// An assignment's chip: its kind and its words.
typedef AssignmentChip = ({AssignmentChipKind kind, String label});

/// The chip beside an assignment's title (`AssignmentCard`): graded "8/10", "Handed In", "Sent Back", or with
/// nothing handed in "Overdue" past the due time, else "Not Handed In".
AssignmentChip assignmentChip(MyAssignment a, DateTime now) {
  final sub = a.submission;
  if (sub != null) {
    return switch (sub.status) {
      SubmissionStatus.graded => (
        kind: AssignmentChipKind.graded,
        label: '${scoreLabel(sub.score)}/${scoreLabel(a.maxScore)}',
      ),
      SubmissionStatus.returned => (kind: AssignmentChipKind.sentBack, label: 'Sent Back'),
      SubmissionStatus.submitted => (kind: AssignmentChipKind.handedIn, label: 'Handed In'),
    };
  }
  final due = a.dueAt;
  if (due != null && due.isBefore(now)) return (kind: AssignmentChipKind.overdue, label: 'Overdue');
  return (kind: AssignmentChipKind.notHandedIn, label: 'Not Handed In');
}

/// Whether work may be handed in (again): nothing yet, handed in and not graded, or sent back. Graded work is final.
bool canHandIn(AssignmentSubmission? sub) => sub == null || sub.status != SubmissionStatus.graded;

/// The words of the button that opens the hand-in, or null when there is none (graded).
String? handInAction(AssignmentSubmission? sub) {
  if (sub == null) return 'Hand In';
  return switch (sub.status) {
    SubmissionStatus.returned => 'Hand In Again',
    SubmissionStatus.submitted => 'Change My Answer',
    SubmissionStatus.graded => null,
  };
}

/// The API's limit on an answer (`SubmitAssignmentDto.text`).
const answerMaxChars = 50000;

/// The API's limit on any upload.
const workMaxBytes = 10 * 1024 * 1024;

/// What the `learning-assignment` upload takes: PDF, PNG, JPEG and WebP only (`upload-types.ts`).
const workExtensions = ['pdf', 'png', 'jpg', 'jpeg', 'webp'];

/// Why a hand-in cannot be sent as it is; null when it can. [html] is the answer as it would be sent.
String? handInProblem(String html, {required bool hasFile}) {
  final words = html.replaceAll(RegExp(r'<[^>]+>'), '').replaceAll('&nbsp;', ' ').trim();
  if (words.isEmpty && !hasFile) return 'Write an answer or attach a file.';
  if (html.length > answerMaxChars) return 'Your answer is too long. Shorten it, or attach a file.';
  return null;
}

/// Why a picked file cannot be handed in; null when it can.
String? workFileProblem(String name, int size) {
  final dot = name.lastIndexOf('.');
  final ext = dot < 0 ? '' : name.substring(dot + 1).toLowerCase();
  if (!workExtensions.contains(ext)) return 'Choose a PDF or a picture (PNG, JPEG or WebP).';
  if (size > workMaxBytes) return 'The file must be 10 MB or smaller. Choose a smaller one.';
  return null;
}

// --- classes ------------------------------------------------------------------------------------------------------

/// What a class with no finish time is taken to run (`DEFAULT_CLASS_MINUTES`).
const defaultClassMinutes = 60;

/// A class's length in minutes (`classDurationMin`, `learning-classes.ts`): 60 with no end or one not after the start.
int classDurationMin(DateTime startsAt, DateTime? endsAt) {
  if (endsAt == null) return defaultClassMinutes;
  final mins = (endsAt.difference(startsAt).inSeconds / 60).round();
  return mins > 0 ? mins : defaultClassMinutes;
}

/// The class's room window: the app's one join rule (`join_window.dart`), 15 minutes before to 30 after the end.
JoinWindow classWindow(CourseClass c) =>
    JoinWindow(c.startsAt, c.durationMin > 0 ? c.durationMin : classDurationMin(c.startsAt, c.endsAt));

/// Where the class stands against its window.
JoinState classState(CourseClass c, DateTime now) => classWindow(c).stateAt(now);

/// Whether Join opens something now: a link, inside the window (`canJoinClass`).
bool classJoinable(CourseClass c, DateTime now) =>
    normaliseJoinLink(c.joinLink) != null && classState(c, now) == JoinState.open;

/// The first class whose window has not closed.
CourseClass? nextClass(List<CourseClass> classes, DateTime now) {
  for (final c in classes) {
    if (classState(c, now) != JoinState.closed) return c;
  }
  return null;
}

/// The address a Join opens (`meetingHref`): a link stored without its scheme gets `https://`, and anything that is
/// not http(s) after that is never offered.
Uri? normaliseJoinLink(String? raw) {
  final trimmed = raw?.trim() ?? '';
  if (trimmed.isEmpty) return null;
  final href = RegExp(r'^[a-z][a-z0-9+.-]*://', caseSensitive: false).hasMatch(trimmed) ? trimmed : 'https://$trimmed';
  final uri = Uri.tryParse(href);
  if (uri == null || (uri.scheme != 'https' && uri.scheme != 'http') || uri.host.isEmpty) return null;
  return uri;
}

// --- the calendar -------------------------------------------------------------------------------------------------

/// The calendar's two tabs. HYBRID is in both.
enum ClassWhere {
  inPerson('In Person'),
  virtual('Virtual');

  const ClassWhere(this.label);
  final String label;
}

/// Whether a class of [mode] shows under [where] (`meetsAs`, `LearningCalendar.tsx`).
bool meetsAs(ClassMode mode, ClassWhere where) => switch (where) {
  ClassWhere.inPerson => mode == ClassMode.inPerson || mode == ClassMode.hybrid,
  ClassWhere.virtual => mode == ClassMode.virtual || mode == ClassMode.online || mode == ClassMode.hybrid,
};

bool _inMonth(DateTime d, DateTime month) => d.year == month.year && d.month == month.month;

/// The classes of [month] (its own days, never the grid's leading and trailing weeks), soonest first.
List<ClassEvent> monthEvents(List<ClassEvent> events, DateTime month) =>
    events.where((e) => _inMonth(e.startsAt, month)).toList()..sort((a, b) => a.startsAt.compareTo(b.startsAt));

/// The month's count under each tab.
({int inPerson, int virtual}) whereCounts(List<ClassEvent> events, DateTime month) {
  final mine = monthEvents(events, month);
  return (
    inPerson: mine.where((e) => meetsAs(e.mode, ClassWhere.inPerson)).length,
    virtual: mine.where((e) => meetsAs(e.mode, ClassWhere.virtual)).length,
  );
}

/// The tab to open on while the member has picked none (`autoWhere`): the half holding the soonest class of the
/// month still not over (a hybrid one counts as virtual), else virtual if it has any, else in person if it has any,
/// else virtual.
ClassWhere autoWhere(List<ClassEvent> events, DateTime month, DateTime now) {
  final mine = monthEvents(events, month);
  for (final e in mine) {
    if (classState(e.lesson, now) != JoinState.closed) {
      return meetsAs(e.mode, ClassWhere.virtual) ? ClassWhere.virtual : ClassWhere.inPerson;
    }
  }
  if (mine.any((e) => meetsAs(e.mode, ClassWhere.virtual))) return ClassWhere.virtual;
  if (mine.any((e) => meetsAs(e.mode, ClassWhere.inPerson))) return ClassWhere.inPerson;
  return ClassWhere.virtual;
}

/// The 42 days a month grid shows: six Monday-started weeks around [month] (`monthGridDays`, `lib/datetime.ts`), so
/// the grid never changes height as months turn.
List<DateTime> monthGridDays(int year, int month) {
  final first = DateTime(year, month);
  final lead = first.weekday - DateTime.monday; // Monday 0 … Sunday 6
  return [for (var i = 0; i < 42; i++) DateTime(year, month, 1 - lead + i)];
}

/// The span the calendar asks the API for: the grid's first day at midnight to the day after its last.
({DateTime from, DateTime to}) gridSpan(int year, int month) {
  final days = monthGridDays(year, month);
  final last = days.last;
  return (from: days.first, to: DateTime(last.year, last.month, last.day + 1));
}

/// What the agenda lists: the month's classes not yet over, or, for a month with none left (a past month), all of
/// them. [upcoming] says which, for its heading.
({bool upcoming, List<ClassEvent> events}) upcomingOrAll(List<ClassEvent> ofMonth, DateTime now) {
  final ahead = ofMonth.where((e) => classState(e.lesson, now) != JoinState.closed).toList();
  return ahead.isNotEmpty ? (upcoming: true, events: ahead) : (upcoming: false, events: ofMonth);
}

/// The agenda's rows under a heading per day, in order.
List<({DateTime day, List<ClassEvent> events})> groupByDay(List<ClassEvent> events) {
  final out = <({DateTime day, List<ClassEvent> events})>[];
  for (final e in events) {
    final d = DateTime(e.startsAt.year, e.startsAt.month, e.startsAt.day);
    if (out.isNotEmpty && sameDay(out.last.day, d)) {
      out.last.events.add(e);
    } else {
      out.add((day: d, events: [e]));
    }
  }
  return out;
}

/// The same calendar day.
bool sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;
