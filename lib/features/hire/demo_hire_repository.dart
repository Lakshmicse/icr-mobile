import 'hire_models.dart';
import 'hire_repository.dart';

/// Sample content for the Hire screens: a recruiter at Northwind Facilities with five rounds around [now] (one in
/// three hours with a call link, one tomorrow at the office, one yesterday still owing a scorecard, one last week
/// with it, one cancelled), a month's report and the counts.
class DemoHireRepository implements HireRepository {
  DemoHireRepository({DateTime? now, HireViewer? viewer})
    : now = now ?? DateTime.now(),
      _viewer = viewer ?? demoHireViewer;

  final DateTime now;
  final HireViewer _viewer;

  /// What the calls were, for a test to read.
  final calls = <String>[];

  static const demoHireViewer = HireViewer(
    userId: 'me',
    role: 'RECRUITER',
    firstName: 'Meera',
    companyId: 'northwind',
    companyName: 'Northwind Facilities',
    companies: [HeldCompany(companyId: 'northwind', name: 'Northwind Facilities', role: 'RECRUITER', active: true)],
  );

  @override
  Future<HireViewer> viewer() async {
    calls.add('viewer');
    return _viewer;
  }

  @override
  Future<List<PanelInterview>> myInterviews() async {
    calls.add('myInterviews');
    return sampleInterviews(now);
  }

  /// The five sample rounds, oldest first (the API's order).
  static List<PanelInterview> sampleInterviews(DateTime now) {
    PanelApplication app(String id, String first, String last, String job, {String? headline, num? years}) =>
        PanelApplication(
          id: 'app-$id',
          stage: 'INTERVIEW',
          applicantId: 'person-$id',
          firstName: first,
          lastName: last,
          hasApplicant: true,
          headline: headline,
          experienceYears: years,
          resumeUrl: '/uploads/resume-$id.pdf',
          jobId: 'job-$job',
          jobTitle: switch (job) {
            'ops' => 'Facilities Operations Lead',
            'soft' => 'Soft Services Manager',
            _ => 'Workplace Experience Manager',
          },
        );
    final day = DateTime(now.year, now.month, now.day);
    return [
      PanelInterview(
        id: 'iv-week',
        round: 1,
        scheduledAt: DateTime(day.year, day.month, day.day - 6, 11),
        mode: 'VIDEO',
        status: 'COMPLETED',
        feedbackGiven: true,
        application: app('1', 'Rohan', 'Kulkarni', 'soft', headline: 'Soft services lead', years: 7),
      ),
      PanelInterview(
        id: 'iv-yesterday',
        round: 2,
        title: 'Operations panel',
        scheduledAt: DateTime(day.year, day.month, day.day - 1, 15),
        mode: 'PHONE',
        status: 'SCHEDULED',
        application: app('2', 'Asha', 'Menon', 'ops', headline: 'Facilities head', years: 9),
      ),
      PanelInterview(
        id: 'iv-soon',
        round: 1,
        scheduledAt: now.add(const Duration(hours: 3)),
        mode: 'VIDEO',
        status: 'SCHEDULED',
        meetingLink: 'https://meet.google.com/abc-defg-hij',
        application: app('3', 'Kavya', 'Rao', 'workplace', headline: 'Workplace coordinator', years: 4),
      ),
      PanelInterview(
        id: 'iv-tomorrow',
        round: 2,
        title: 'Site walk',
        scheduledAt: DateTime(day.year, day.month, day.day + 1, 10, 30),
        mode: 'IN_PERSON',
        status: 'SCHEDULED',
        location: 'Northwind Facilities\nTower B, 4th floor, Baner, Pune',
        application: app('4', 'Imran', 'Shaikh', 'ops', years: 12),
      ),
      PanelInterview(
        id: 'iv-cancelled',
        round: 1,
        scheduledAt: DateTime(day.year, day.month, day.day + 2, 14),
        mode: 'VIDEO',
        status: 'CANCELLED',
        meetingLink: 'https://meet.google.com/xyz-abcd-efg',
        application: app('5', 'Neha', 'Joshi', 'soft', headline: 'Housekeeping supervisor'),
      ),
    ];
  }

  @override
  Future<RecruiterReport> recruiterReport({int days = 30}) async {
    calls.add('recruiterReport $days');
    return RecruiterReport(
      applications: 42,
      hires: 1,
      funnel: const [
        FunnelStep(stage: 'APPLIED', count: 42),
        FunnelStep(stage: 'SCREENING', count: 18),
        FunnelStep(stage: 'INTERVIEW', count: 9),
        FunnelStep(stage: 'OFFER', count: 3),
        FunnelStep(stage: 'HIRED', count: 1),
      ],
      topJobs: [
        TopJob(
          jobId: 'job-ops',
          title: 'Facilities Operations Lead',
          applications: 21,
          hires: 1,
          openedAt: now.subtract(const Duration(days: 24)),
        ),
        TopJob(
          jobId: 'job-soft',
          title: 'Soft Services Manager',
          applications: 13,
          openedAt: now.subtract(const Duration(days: 18)),
        ),
        TopJob(
          jobId: 'job-workplace',
          title: 'Workplace Experience Manager',
          applications: 8,
          openedAt: now.subtract(const Duration(days: 9)),
        ),
      ],
    );
  }

  @override
  Future<int> applicationsAt(String stage) async {
    calls.add('applicationsAt $stage');
    return switch (stage) {
      'APPLIED' => 7,
      'INTERVIEW' => 4,
      _ => 0,
    };
  }

  @override
  Future<int> openJobs(String companyId) async {
    calls.add('openJobs $companyId');
    return 5;
  }
}
