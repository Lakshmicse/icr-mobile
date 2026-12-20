import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/theme/app_theme.dart';
import 'package:icr_mobile/features/hire/demo_hire_repository.dart';
import 'package:icr_mobile/features/hire/hire_models.dart';
import 'package:icr_mobile/features/jobs/job_links.dart';
import 'package:icr_mobile/features/jobs/jobs_navigation.dart';

/// The moment the Hire tests run at (26 Oct 2026, 09:00, as the employer tests'), so "in 3 hours" never drifts.
/// The Hire tests keep their own fakes, so they compile while the employer screens' fakes change under them.
final hireNow = DateTime(2026, 10, 26, 9);

DateTime hireClock() => hireNow;

/// Where a tap would have left the app.
class HireLinks extends JobLinks {
  final opened = <Uri>[];

  /// The paths (and queries) of the opened site pages, the host dropped.
  List<String> get paths => [for (final u in opened) '${u.path}${u.hasQuery ? '?${u.query}' : ''}'];

  @override
  Future<bool> open(Uri uri) async {
    opened.add(uri);
    return true;
  }

  @override
  Future<void> share({required String text, String? subject}) async {}
}

/// A [JobsNavigation] that writes down where each hand-over went.
class HireNavigation {
  final calls = <String>[];

  late final JobsNavigation navigation = JobsNavigation(
    onBell: () => calls.add('bell'),
    onCreateCompany: () => calls.add('create-company'),
    onSwitchCompany: () => calls.add('switch-company'),
    onVerifyCompany: () => calls.add('verify-company'),
  );
}

/// Puts [screen] on a route above a plain home page and opens it, on a phone of [size] (tall by default, so every
/// section is built) and at [textScale]. With [settle] false it only waits out the route's slide, for a page whose
/// spinner keeps turning.
Future<HireLinks> openHire(
  WidgetTester tester,
  Widget Function(HireLinks links) screen, {
  Size size = const Size(390, 3200),
  double textScale = 1,
  bool settle = true,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final links = HireLinks();
  await tester.pumpWidget(
    MaterialApp(
      theme: buildAppTheme(),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: ElevatedButton(
              key: const ValueKey('open-screen'),
              onPressed: () => Navigator.of(context).push<void>(MaterialPageRoute(builder: (_) => screen(links))),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.byKey(const ValueKey('open-screen')));
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
  }
  return links;
}

/// The demo Hire source that writes down what it is asked (`calls`, from the demo) and can be told to refuse or to
/// answer otherwise: `failures['myInterviews'] = ApiError(...)` makes those calls throw until the entry is removed.
/// `holds['applicationsAt APPLIED'] = Completer()` keeps that call's answer back until the completer completes.
class SpyHire extends DemoHireRepository {
  SpyHire({DateTime? now, super.viewer}) : super(now: now ?? hireNow);

  final Map<String, Object> failures = {};
  final Map<String, Completer<void>> holds = {};

  /// Answers in place of the demo's.
  HireViewer? viewerAnswer;
  List<PanelInterview>? interviewsAnswer;
  RecruiterReport? reportAnswer;
  Map<String, int>? countsAnswer;
  int? openJobsAnswer;

  void _check(String method) {
    final e = failures[method];
    if (e != null) throw e;
  }

  Future<void> _held(String method) async => holds[method]?.future;

  @override
  Future<HireViewer> viewer() async {
    _check('viewer');
    final v = await super.viewer();
    return viewerAnswer ?? v;
  }

  @override
  Future<List<PanelInterview>> myInterviews() async {
    final rows = await super.myInterviews();
    _check('myInterviews');
    return interviewsAnswer ?? rows;
  }

  @override
  Future<RecruiterReport> recruiterReport({int days = 30}) async {
    final r = await super.recruiterReport(days: days);
    _check('recruiterReport');
    return reportAnswer ?? r;
  }

  @override
  Future<int> applicationsAt(String stage) async {
    final n = await super.applicationsAt(stage);
    await _held('applicationsAt $stage');
    _check('applicationsAt');
    _check('applicationsAt $stage');
    return countsAnswer?[stage] ?? n;
  }

  @override
  Future<int> openJobs(String companyId) async {
    final n = await super.openJobs(companyId);
    _check('openJobs');
    return openJobsAnswer ?? n;
  }
}

/// A viewer in [role], acting for Northwind Facilities unless [companyId] is null.
HireViewer viewerAs(
  String role, {
  String? companyId = 'northwind',
  String? companyName = 'Northwind Facilities',
  bool? verified,
  List<HeldCompany> companies = const [],
  String firstName = 'Meera',
}) => HireViewer(
  userId: 'me',
  role: role,
  firstName: firstName,
  companyId: companyId,
  companyName: companyId == null ? null : companyName,
  verified: verified,
  companies: companies,
);

/// A round as [PanelInterview] holds it.
PanelInterview panel(
  String id, {
  required DateTime at,
  String mode = 'VIDEO',
  String status = 'SCHEDULED',
  bool feedback = false,
  String? title,
  String? link,
  String? location,
  String? mapLink,
  String first = 'Asha',
  String last = 'Menon',
  String job = 'Facilities Operations Lead',
  String? headline = 'Facilities head',
  num? years = 9,
  String? resume = '/uploads/resume.pdf',
  int round = 1,
}) => PanelInterview(
  id: id,
  round: round,
  title: title,
  scheduledAt: at,
  mode: mode,
  status: status,
  meetingLink: link,
  location: location,
  mapLink: mapLink,
  feedbackGiven: feedback,
  application: PanelApplication(
    id: 'app-$id',
    stage: 'INTERVIEW',
    firstName: first,
    lastName: last,
    hasApplicant: true,
    headline: headline,
    experienceYears: years,
    resumeUrl: resume,
    jobId: 'job-$id',
    jobTitle: job,
  ),
);

/// A `/interviews/mine` row as the API sends it (`interviews.service.ts` `mine`).
Map<String, dynamic> mineRowJson({
  String id = 'iv-1',
  String scheduledAt = '2026-10-26T10:00:00.000Z',
  List<Object> feedback = const [],
  String? resumeFileUrl = '/uploads/private/sent.pdf',
  String? profileResume = '/uploads/private/profile.docx',
}) => {
  'id': id,
  'applicationId': 'app-1',
  'round': 2,
  'title': 'Operations panel',
  'scheduledAt': scheduledAt,
  'durationMins': 45,
  'mode': 'IN_PERSON',
  'location': '  Tower B, 4th floor\nBaner, Pune  ',
  'meetingLink': null,
  'mapLink': null,
  'status': 'SCHEDULED',
  'interviewers': [
    {'id': 'me', 'firstName': 'Meera', 'lastName': 'Iyer'},
  ],
  'feedback': feedback,
  'application': {
    'id': 'app-1',
    'stage': 'INTERVIEW',
    'resumeFileUrl': resumeFileUrl,
    'applicant': {'id': 'p1', 'firstName': 'Asha', 'lastName': 'Menon'},
    'resume': {
      'headline': 'Facilities head',
      'skills': ['CAFM'],
      'experienceYears': 9,
      'fileUrl': profileResume,
    },
    'job': {'id': 'j1', 'title': 'Facilities Operations Lead'},
  },
};

/// A recruiter report as the API sends it (`RecruiterReportDto`), with a plan lock when [locked].
Map<String, dynamic> reportJson({bool locked = false}) => {
  'range': {'from': '2026-09-26', 'to': '2026-10-26'},
  'totals': {
    'jobsPosted': 6,
    'jobsWithApplications': 3,
    'openJobs': 5,
    'applications': 42,
    'interviews': 9,
    'offers': 3,
    'hires': 1,
    'autoArchived': 2,
  },
  'funnel': locked
      ? []
      : [
          {'stage': 'APPLIED', 'count': 42},
          {'stage': 'SCREENING', 'count': 18},
          {'stage': 'INTERVIEW', 'count': 9},
          {'stage': 'OFFER', 'count': 3},
          {'stage': 'HIRED', 'count': 1},
        ],
  'medianTimeToHireDays': null,
  'medianTimeToFirstTouchDays': 2,
  'sources': [],
  'topJobs': locked
      ? []
      : [
          {
            'jobId': 'j1',
            'title': 'Facilities Operations Lead',
            'applications': 21,
            'hires': 1,
            'openedAt': '2026-10-02T06:30:00.000Z',
            'closedAt': null,
          },
          {'jobId': 'j2', 'title': 'Soft Services Manager', 'applications': 1, 'hires': 0, 'openedAt': null},
        ],
  'interviewLoad': [],
  'lock': locked
      ? {
          'key': 'jobs.recruiterAnalytics',
          'message': 'Recruitment analytics comes with Job Portal Gold.',
          'plan': 'Job Portal Gold',
          'pricingSlug': 'corporate',
        }
      : null,
};
