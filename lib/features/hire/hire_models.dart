/// What the Hire area reads from the API: who is looking, the interview panels they sit on, and the hiring report.
/// Copied from the website's types (`InterviewDto` as `/interviews/mine` sends it, `RecruiterReportDto`,
/// `PlanLockDto`, `MyCompanyDto`).
library;

/// Who may open My Interviews and an interview's page: the roles a panel is drawn from (the website's
/// `INTERVIEW_PAGE_ROLES`, `features/jobs/interviewRoutes.ts`). The Hire workspace is open to the same roles
/// (`lib/personas.ts`).
const interviewPageRoles = {'HIRING_MANAGER', 'RECRUITER', 'BRANCH_ADMIN', 'COMPANY_ADMIN', 'SUPER_ADMIN'};

/// The roles that get the hire board on the Hire dashboard; a hiring manager gets the interviewer dashboard instead
/// (`HireDashboard.tsx`).
const hireBoardRoles = {'SUPER_ADMIN', 'COMPANY_ADMIN', 'BRANCH_ADMIN', 'RECRUITER'};

/// One company the person belongs to (`GET /me/companies`), with the role they hold there.
class HeldCompany {
  const HeldCompany({required this.companyId, required this.name, required this.role, this.active = false});

  factory HeldCompany.fromJson(Map<String, dynamic> j) => HeldCompany(
    companyId: '${j['companyId'] ?? j['id'] ?? ''}',
    name: j['name'] as String? ?? '',
    role: j['role'] as String? ?? '',
    active: j['active'] == true,
  );

  final String companyId;
  final String name;
  final String role;

  /// The company they are acting for right now.
  final bool active;
}

/// The signed-in person as the Hire screens need them: their role and the company they act for (`GET /auth/me`),
/// that company's name and the other companies they belong to (`GET /me/companies`), and, for a company admin,
/// whether the company is verified (`GET /employer-verification/gate`).
class HireViewer {
  const HireViewer({
    required this.userId,
    required this.role,
    this.firstName,
    this.companyId,
    this.companyName,
    this.verified,
    this.companies = const [],
  });

  final String userId;
  final String role;
  final String? firstName;
  final String? companyId;

  /// The name of the company they act for; null when it could not be read.
  final String? companyName;

  /// The employer check's answer, read for a company admin only; null when not read.
  final bool? verified;
  final List<HeldCompany> companies;

  bool get hasCompany => companyId != null;

  /// No company to sit on a panel for (the website's `lacksCompany`): a Super Admin works across companies and has
  /// none of its own, so never lacks one.
  bool get lacksCompany => companyId == null && role != 'SUPER_ADMIN';

  bool get isHiringManager => role == 'HIRING_MANAGER';
  bool get isCompanyAdmin => role == 'COMPANY_ADMIN';

  /// The companies, other than the one they act for, where they hold one of [roles] (the website's `NoAccess`).
  List<HeldCompany> elsewhere(Set<String> roles) => [
    for (final c in companies)
      if (!c.active && roles.contains(c.role)) c,
  ];
}

/// The application a panel interview belongs to, as `/interviews/mine` sends it.
class PanelApplication {
  const PanelApplication({
    required this.id,
    this.stage,
    this.applicantId,
    this.firstName,
    this.lastName,
    this.hasApplicant = false,
    this.headline,
    this.experienceYears,
    this.resumeUrl,
    this.jobId,
    this.jobTitle,
  });

  factory PanelApplication.fromJson(Map<String, dynamic> j) {
    final applicant = _map(j['applicant']);
    final resume = _map(j['resume']);
    final job = _map(j['job']);
    // The file sent with the application first, the profile résumé second, as the website reads it.
    final url = _text(j['resumeFileUrl']) ?? _text(resume['fileUrl']);
    return PanelApplication(
      id: '${j['id'] ?? ''}',
      stage: j['stage'] as String?,
      applicantId: applicant['id'] as String?,
      firstName: applicant['firstName'] as String?,
      lastName: applicant['lastName'] as String?,
      hasApplicant: j['applicant'] is Map,
      headline: _text(resume['headline']),
      experienceYears: resume['experienceYears'] as num?,
      resumeUrl: url,
      jobId: job['id'] as String?,
      jobTitle: job['title'] as String?,
    );
  }

  final String id;
  final String? stage;
  final String? applicantId;
  final String? firstName;
  final String? lastName;
  final bool hasApplicant;
  final String? headline;
  final num? experienceYears;

  /// The résumé to show: `resumeFileUrl` (sent with the application), else the profile résumé's file.
  final String? resumeUrl;
  final String? jobId;
  final String? jobTitle;

  /// "Asha Menon"; empty when the API sent no name.
  String get candidateName => '${firstName ?? ''} ${lastName ?? ''}'.trim();
}

/// One round the signed-in person sits on the panel of (`GET /interviews/mine`).
class PanelInterview {
  const PanelInterview({
    required this.id,
    required this.round,
    required this.scheduledAt,
    required this.mode,
    required this.status,
    this.title,
    this.durationMins = 45,
    this.location,
    this.meetingLink,
    this.mapLink,
    this.feedbackGiven = false,
    this.application,
  });

  factory PanelInterview.fromJson(Map<String, dynamic> j) => PanelInterview(
    id: '${j['id'] ?? ''}',
    round: (j['round'] as num?)?.toInt() ?? 1,
    title: _text(j['title']),
    scheduledAt: (DateTime.tryParse('${j['scheduledAt']}') ?? DateTime.fromMillisecondsSinceEpoch(0)).toLocal(),
    durationMins: (j['durationMins'] as num?)?.toInt() ?? 45,
    mode: j['mode'] as String? ?? 'VIDEO',
    location: j['location'] as String?,
    meetingLink: _text(j['meetingLink']),
    mapLink: j['mapLink'] as String?,
    status: j['status'] as String? ?? 'SCHEDULED',
    // The API sends only the caller's own receipt: `[{id}]` once they have submitted their scorecard, else `[]`.
    feedbackGiven: (j['feedback'] as List?)?.isNotEmpty ?? false,
    application: j['application'] is Map ? PanelApplication.fromJson(_map(j['application'])) : null,
  );

  final String id;
  final int round;
  final String? title;

  /// When it starts, on the phone's clock.
  final DateTime scheduledAt;
  final int durationMins;

  /// VIDEO, IN_PERSON or PHONE.
  final String mode;
  final String? location;
  final String? meetingLink;
  final String? mapLink;

  /// SCHEDULED, RESCHEDULED, COMPLETED, CANCELLED or NO_SHOW.
  final String status;

  /// The person's own scorecard is in.
  final bool feedbackGiven;
  final PanelApplication? application;

  bool get cancelled => status == 'CANCELLED';
}

/// One stage of "How far candidates got" (`FunnelStageDto`).
class FunnelStep {
  const FunnelStep({required this.stage, required this.count});

  factory FunnelStep.fromJson(Map<String, dynamic> j) =>
      FunnelStep(stage: j['stage'] as String? ?? '', count: (j['count'] as num?)?.toInt() ?? 0);

  final String stage;
  final int count;
}

/// One of the busiest jobs (`RecruiterReportDto.topJobs`).
class TopJob {
  const TopJob({required this.jobId, required this.title, this.applications = 0, this.hires = 0, this.openedAt});

  factory TopJob.fromJson(Map<String, dynamic> j) => TopJob(
    jobId: '${j['jobId'] ?? ''}',
    title: j['title'] as String? ?? '',
    applications: (j['applications'] as num?)?.toInt() ?? 0,
    hires: (j['hires'] as num?)?.toInt() ?? 0,
    openedAt: DateTime.tryParse('${j['openedAt']}')?.toLocal(),
  );

  final String jobId;
  final String title;
  final int applications;
  final int hires;
  final DateTime? openedAt;
}

/// What the viewer's plans leave out of the report (`PlanLockDto`): the server's sentence, and whose plans page
/// to link (`/pricing/<pricingSlug>`).
class HireLock {
  const HireLock({required this.message, required this.pricingSlug, this.key = '', this.plan});

  factory HireLock.fromJson(Map<String, dynamic> j) => HireLock(
    key: j['key'] as String? ?? '',
    message: j['message'] as String? ?? 'Your plan does not include this.',
    plan: j['plan'] as String?,
    pricingSlug: j['pricingSlug'] as String? ?? 'professional',
  );

  final String key;
  final String message;
  final String? plan;
  final String pricingSlug;
}

/// The recruiter's report over the last days (`GET /analytics/recruiter`): only what the Hire dashboard shows.
class RecruiterReport {
  const RecruiterReport({
    this.applications = 0,
    this.hires = 0,
    this.funnel = const [],
    this.topJobs = const [],
    this.lock,
  });

  factory RecruiterReport.fromJson(Map<String, dynamic> j) {
    final totals = _map(j['totals']);
    return RecruiterReport(
      applications: (totals['applications'] as num?)?.toInt() ?? 0,
      hires: (totals['hires'] as num?)?.toInt() ?? 0,
      funnel: [for (final f in _maps(j['funnel'])) FunnelStep.fromJson(f)],
      topJobs: [for (final t in _maps(j['topJobs'])) TopJob.fromJson(t)],
      lock: j['lock'] is Map ? HireLock.fromJson(_map(j['lock'])) : null,
    );
  }

  final int applications;
  final int hires;

  /// APPLIED, SCREENING, INTERVIEW, OFFER, HIRED, in the API's order; empty while [lock] is set.
  final List<FunnelStep> funnel;

  /// By applications, most first; empty while [lock] is set.
  final List<TopJob> topJobs;

  /// Set when the plan leaves out recruitment analytics: the totals stay, the funnel and the jobs are blanked.
  final HireLock? lock;
}

Map<String, dynamic> _map(Object? v) => v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};

List<Map<String, dynamic>> _maps(Object? v) =>
    (v as List? ?? const []).whereType<Map>().map((m) => Map<String, dynamic>.from(m)).toList();

String? _text(Object? v) {
  final s = v is String ? v.trim() : null;
  return s == null || s.isEmpty ? null : s;
}
