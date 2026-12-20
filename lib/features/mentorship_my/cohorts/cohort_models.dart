/// What the cohort organiser's pages read and send (the website's `MentorshipProgramDetailDto`,
/// `ProgramEnrolmentDto`, `ProgramMatchSuggestionDto` and `UpsertProgramDto`): the cohort with everything its edit form
/// and its status changes send back, the applications on each side, and the ranked mentors for one mentee.
library;

import '../mentoring_clock.dart';
import '../mentoring_models.dart';
import '../widgets/kit.dart' show PillTone;

/// How many cohorts a mentor may have in flight at once (the website's `MENTOR_MAX_ACTIVE_PROGRAMS`).
const cohortMaxLive = 3;

/// The website's page for a new cohort, and for one the member runs.
const newCohortPath = '/mentorship/mentor/programmes/new';
String cohortManagePath(String slug) => '/mentorship/mentor/programmes/$slug';

/// `MentorshipProgramStatus`.
enum CohortStatus {
  draft('DRAFT'),
  open('OPEN'),
  running('RUNNING'),
  completed('COMPLETED'),
  cancelled('CANCELLED');

  const CohortStatus(this.api);
  final String api;

  static CohortStatus fromApi(Object? v) => values.firstWhere((s) => s.api == v, orElse: () => draft);
}

/// One cohort as its organiser sees it (`GET /mentorship/programmes/:slug`).
class CohortDetail {
  const CohortDetail({
    required this.id,
    required this.slug,
    required this.name,
    required this.status,
    this.summary,
    this.detailHtml,
    this.coverUrl,
    this.chapterId,
    this.councilId,
    this.applicationsOpenAt,
    this.applicationsCloseAt,
    this.startsAt,
    this.endsAt,
    this.menteeCapacity,
    this.mentorCapacity,
    this.focusAreas = const [],
    this.competencies = const [],
    this.enrolmentCount = 0,
    this.mentorshipCount = 0,
    this.canOrganise = false,
  });

  final String id;
  final String slug;
  final String name;
  final CohortStatus status;
  final String? summary;
  final String? detailHtml;

  /// The stored path (`/uploads/...`), sent back as it came: no screen of the app sets a cover.
  final String? coverUrl;
  final String? chapterId;
  final String? councilId;
  final DateTime? applicationsOpenAt;
  final DateTime? applicationsCloseAt;
  final DateTime? startsAt;
  final DateTime? endsAt;
  final int? menteeCapacity;
  final int? mentorCapacity;
  final List<String> focusAreas;
  final List<String> competencies;
  final int enrolmentCount;
  final int mentorshipCount;

  /// The viewer runs this cohort (or is ICR staff): the page's actions are theirs.
  final bool canOrganise;

  static CohortDetail fromJson(Map<String, dynamic> j) {
    String? idOf(Object? v) => v is Map ? v['id'] as String? : null;
    String? text(Object? v) => v is String && v.trim().isNotEmpty ? v : null;
    return CohortDetail(
      id: j['id'] as String? ?? '',
      slug: j['slug'] as String? ?? j['id'] as String? ?? '',
      name: j['name'] as String? ?? '',
      status: CohortStatus.fromApi(j['status']),
      summary: text(j['summary']),
      detailHtml: text(j['detailHtml']),
      coverUrl: text(j['coverUrl']),
      chapterId: idOf(j['chapter']),
      councilId: idOf(j['council']),
      applicationsOpenAt: parseDate(j['applicationsOpenAt']),
      applicationsCloseAt: parseDate(j['applicationsCloseAt']),
      startsAt: parseDate(j['startsAt']),
      endsAt: parseDate(j['endsAt']),
      menteeCapacity: (j['menteeCapacity'] as num?)?.toInt(),
      mentorCapacity: (j['mentorCapacity'] as num?)?.toInt(),
      focusAreas: asStrings(j['focusAreas']),
      competencies: asStrings(j['competencies']),
      enrolmentCount: asInt(j['enrolmentCount']),
      mentorshipCount: asInt(j['mentorshipCount']),
      canOrganise: j['canOrganise'] == true,
    );
  }

  /// Open, and its closing day (if any) still ahead: the API takes applications.
  bool get takingApplications =>
      status == CohortStatus.open && (applicationsCloseAt == null || applicationsCloseAt!.isAfter(mentoringNow()));

  /// The app's words for the state, as every other cohort pill words it (`Programme.statusLabel`).
  String get statusLabel => switch (status) {
    CohortStatus.open => takingApplications ? 'Applications Open' : 'Applications Closed',
    CohortStatus.running => 'In Progress',
    CohortStatus.completed => 'Completed',
    CohortStatus.cancelled => 'Cancelled',
    CohortStatus.draft => 'Draft',
  };

  PillTone get tone => switch (status) {
    CohortStatus.open => takingApplications ? PillTone.mint : PillTone.grey,
    CohortStatus.running => PillTone.blue,
    CohortStatus.cancelled => PillTone.amber,
    _ => PillTone.grey,
  };

  /// "5 enrolled · 1 paired": the rest of the website's subtitle after its status.
  String get countsLine => '$enrolmentCount enrolled · $mentorshipCount paired';

  /// The whole cohort as `PATCH /mentorship/programmes/:id` takes it, with [status] when it changes. The API writes
  /// every field of the body and clears what is left out, so a status change sends everything back.
  Map<String, dynamic> body({CohortStatus? status}) => cohortBody(
    name: name,
    summary: summary,
    detailHtml: detailHtml,
    coverUrl: coverUrl,
    chapterId: chapterId,
    councilId: councilId,
    applicationsOpenAt: applicationsOpenAt,
    applicationsCloseAt: applicationsCloseAt,
    startsAt: startsAt,
    endsAt: endsAt,
    menteeCapacity: menteeCapacity,
    mentorCapacity: mentorCapacity,
    focusAreas: focusAreas,
    competencies: competencies,
    status: status,
  );
}

/// The body of `POST`/`PATCH /mentorship/programmes` (`UpsertProgramDto`), as the website's form sends it: the name
/// trimmed, an empty text or a blank place left out, a moment in ISO, the two lists always.
Map<String, dynamic> cohortBody({
  required String name,
  String? summary,
  String? detailHtml,
  String? coverUrl,
  String? chapterId,
  String? councilId,
  DateTime? applicationsOpenAt,
  DateTime? applicationsCloseAt,
  DateTime? startsAt,
  DateTime? endsAt,
  int? menteeCapacity,
  int? mentorCapacity,
  List<String> focusAreas = const [],
  List<String> competencies = const [],
  CohortStatus? status,
}) {
  String? text(String? v) => v == null || v.trim().isEmpty ? null : v.trim();
  String? at(DateTime? d) => d?.toUtc().toIso8601String();
  return {
    'name': name.trim(),
    'summary': ?text(summary),
    'detailHtml': ?text(detailHtml),
    'coverUrl': ?text(coverUrl),
    'chapterId': ?chapterId,
    'councilId': ?councilId,
    'applicationsOpenAt': ?at(applicationsOpenAt),
    'applicationsCloseAt': ?at(applicationsCloseAt),
    'startsAt': ?at(startsAt),
    'endsAt': ?at(endsAt),
    'menteeCapacity': ?menteeCapacity,
    'mentorCapacity': ?mentorCapacity,
    'focusAreas': focusAreas,
    'competencies': competencies,
    'status': ?status?.api,
  };
}

/// A day picked on the form, as the moment the website sends for it: that day's midnight on the phone's clock
/// (`new Date('<day>T00:00:00')`).
DateTime cohortDay(DateTime d) => DateTime(d.year, d.month, d.day);

/// `MentorshipEnrolmentStatus`, in the words the applicant's own pages use.
enum CohortEnrolmentStatus {
  applied('APPLIED', 'Applied'),
  accepted('ACCEPTED', 'Accepted'),
  matched('MATCHED', 'Matched'),
  withdrawn('WITHDRAWN', 'Withdrawn'),
  rejected('REJECTED', 'Not Selected');

  const CohortEnrolmentStatus(this.api, this.label);
  final String api;
  final String label;

  static CohortEnrolmentStatus fromApi(Object? v) => values.firstWhere((s) => s.api == v, orElse: () => applied);

  /// The website's chip colours: matched green, accepted blue, not selected red, the rest grey.
  PillTone get tone => switch (this) {
    matched => PillTone.mint,
    accepted => PillTone.blue,
    rejected => PillTone.red,
    _ => PillTone.grey,
  };
}

/// One application to the cohort, on either side (`GET /mentorship/programmes/:id/enrolments`, organisers only).
class CohortEnrolment {
  const CohortEnrolment({
    required this.id,
    required this.role,
    required this.status,
    required this.person,
    this.motivation,
    this.decisionNote,
    this.goalSummary,
  });

  final String id;
  final ProgrammeRole role;
  final CohortEnrolmentStatus status;

  /// Who applied, with the website's line under the name: their headline, else their career stage, else their
  /// company.
  final Person person;

  /// Why they applied, for the organisers.
  final String? motivation;

  /// The reason given with a decision (the applicant is shown it).
  final String? decisionNote;

  /// What a mentee wants from it, shown when they are paired.
  final String? goalSummary;
}

/// One ranked mentor for a mentee (`GET /mentorship/programmes/:id/suggest/:menteeEnrolmentId`).
class MatchSuggestion {
  const MatchSuggestion({required this.mentorEnrolmentId, this.matchScore, this.signals = const []});

  final String mentorEnrolmentId;

  /// 0 to 100; null when the matching engine could not score the pair.
  final double? matchScore;
  final List<MatchSignal> signals;

  /// "87%".
  String? get scoreLabel => matchScore == null ? null : '${matchScore!.round()}%';
}

/// Why a mentor ranks where they do ("Same City": "Both in Bengaluru").
class MatchSignal {
  const MatchSignal({required this.label, this.detail});

  final String label;
  final String? detail;
}
