/// What a job's pipeline reads beside its rows: the counts (`GET /jobs/:id/applications/summary`), the job's own title
/// (`GET /jobs/:id`), and a rejection's reason and message (`PATCH /applications/:id/stage`). The website's
/// `packages/shared/src/pipeline.ts` and `enums.ts` (`ApplicationRejectionReason`) are the source of each.
library;

/// How many applicants one page of the pipeline holds (the website's `PIPELINE_PAGE_SIZE`; the API takes up to 100).
const pipelinePageSize = 50;

/// Why an application was rejected (`ApplicationRejectionReason`), in the website's order.
enum RejectionReason {
  mustHaves('MUST_HAVES', "Doesn't meet must-haves", "Doesn't Meet Must-Haves"),
  experience('EXPERIENCE', 'Not enough experience', 'Not Enough Experience'),
  salary('SALARY', 'Salary expectation too high', 'Salary Expectation Too High'),
  location('LOCATION', "Location doesn't suit", "Location Doesn't Suit"),
  positionFilled('POSITION_FILLED', 'Position filled', 'Position Filled'),
  other('OTHER', 'Other', 'Other');

  const RejectionReason(this.api, this.label, this.chip);

  /// The value the API stores.
  final String api;

  /// The website's words (`APPLICATION_REJECTION_REASON_LABELS`), for a line of text.
  final String label;

  /// The same words in Title Case, for the reject sheet's chips.
  final String chip;

  /// The reason the API sent, or null for none or one the app does not know.
  static RejectionReason? fromApi(String? value) {
    for (final r in values) {
      if (r.api == value) return r;
    }
    return null;
  }
}

/// A rejection as the team decided it: the reason, and the message the candidate gets (null sends the bell notice
/// alone). `{first name}` in the message is filled in by the API.
class RejectDecision {
  const RejectDecision(this.reason, {this.message});

  final RejectionReason reason;
  final String? message;

  @override
  bool operator ==(Object other) => other is RejectDecision && other.reason == reason && other.message == message;

  @override
  int get hashCode => Object.hash(reason, message);

  @override
  String toString() => 'RejectDecision(${reason.api}, $message)';
}

/// The message a rejection offers to send (the website's `RejectDialog.defaultMessage`), naming [job] ("this job" when
/// it is not known). `{first name}` stays as it is: the API puts each candidate's name there.
String rejectionMessageFor(String? job) {
  final title = job == null || job.trim().isEmpty ? 'this job' : job.trim();
  return 'Hi {first name},\n\n'
      'Thank you for applying for $title. We’ve decided to move forward with other candidates for this role.\n\n'
      'We wish you the best, and we hope you’ll apply for our future openings.';
}

/// One skill across a job's applicants, with how many hold it.
class PipelineSkill {
  const PipelineSkill(this.skill, this.count);

  final String skill;
  final int count;
}

/// Everything around a job's list of applicants, none of its rows (`PipelineSummaryDto`). Asked with the list's own
/// filters, so the tabs count what the list would hold.
class PipelineSummary {
  const PipelineSummary({
    this.stageCounts = const {},
    this.reachedCounts = const {},
    this.views = const {},
    this.rejectionReasons = const {},
    this.rejectedWithoutReason = 0,
    this.averageMatch,
    this.qualified = 0,
    this.screened = 0,
    this.unviewed = 0,
    this.skills = const [],
  });

  factory PipelineSummary.fromJson(Map<String, dynamic> json) {
    Map<String, int> counts(Object? v) => {
      for (final e in ((v as Map?) ?? const {}).entries)
        if (e.value is num) '${e.key}': (e.value as num).toInt(),
    };
    int whole(Object? v) => v is num ? v.toInt() : 0;
    return PipelineSummary(
      stageCounts: counts(json['stageCounts']),
      reachedCounts: counts(json['reachedCounts']),
      views: counts(json['views']),
      rejectionReasons: counts(json['rejectionReasons']),
      rejectedWithoutReason: whole(json['rejectedWithoutReason']),
      averageMatch: (json['averageMatch'] as num?)?.round(),
      qualified: whole(json['qualified']),
      screened: whole(json['screened']),
      unviewed: whole(json['unviewed']),
      skills: [
        for (final s in (json['skills'] as List? ?? const []).whereType<Map>())
          PipelineSkill('${s['skill'] ?? ''}', whole(s['count'])),
      ],
    );
  }

  /// Where people sit now, by stage: the tabs. Withdrawn is never here.
  final Map<String, int> stageCounts;

  /// How many ever reached each step of the funnel, whatever became of them since.
  final Map<String, int> reachedCounts;

  /// Per quick view (`all`, `unreviewed`, `top`, `must`, `new`), within the asked stage.
  final Map<String, int> views;

  /// The Rejected stage by reason (`MUST_HAVES`…); a rejection from before reasons existed has none.
  final Map<String, int> rejectionReasons;
  final int rejectedWithoutReason;

  /// The mean match score of the scored applicants, or null when none is scored.
  final int? averageMatch;

  /// Met every must-have question.
  final int qualified;

  /// Were asked must-have questions, so [qualified] has a denominator.
  final int screened;

  /// Nobody on the hiring team has opened these, at any stage.
  final int unviewed;

  /// The commonest skills across the applicants.
  final List<PipelineSkill> skills;

  /// Everyone on the pipeline (every stage but Withdrawn).
  int get total => stageCounts.entries.where((e) => e.key != 'WITHDRAWN').fold(0, (n, e) => n + e.value);

  /// How many sit at [stage] now; 0 for a stage nobody is at.
  int count(String stage) => stageCounts[stage] ?? 0;

  /// The counts as they will be once one application has moved from [from] to [to]: the guess the screen shows until
  /// the next summary answers.
  PipelineSummary moved(String from, String to) {
    final next = {...stageCounts};
    next[from] = ((next[from] ?? 1) - 1).clamp(0, 1 << 30);
    next[to] = (next[to] ?? 0) + 1;
    return PipelineSummary(
      stageCounts: next,
      reachedCounts: reachedCounts,
      views: views,
      rejectionReasons: rejectionReasons,
      rejectedWithoutReason: rejectedWithoutReason,
      averageMatch: averageMatch,
      qualified: qualified,
      screened: screened,
      unviewed: unviewed,
      skills: skills,
    );
  }
}

/// The job a pipeline belongs to, as its header names it (`GET /jobs/:id`).
class PipelineJob {
  const PipelineJob({required this.id, required this.title, this.status});

  factory PipelineJob.fromJson(Map<String, dynamic> json) =>
      PipelineJob(id: '${json['id'] ?? ''}', title: '${json['title'] ?? ''}'.trim(), status: json['status'] as String?);

  final String id;
  final String title;

  /// DRAFT, IN_REVIEW, OPEN, PAUSED, CLOSED…
  final String? status;
}
