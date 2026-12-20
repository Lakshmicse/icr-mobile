import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/api/api_error.dart';
import 'package:icr_mobile/features/hire/hire_dashboard_screen.dart';
import 'package:icr_mobile/features/hire/hire_models.dart';
import 'package:icr_mobile/features/hire/my_interviews_screen.dart';
import 'package:icr_mobile/features/jobs/employer/applicants_screen.dart';
import 'package:icr_mobile/features/jobs/employer/demo_hiring_repository.dart';
import 'package:icr_mobile/features/jobs/employer/employer_jobs_screen.dart';
import 'package:icr_mobile/features/jobs/employer/interview_brief_screen.dart';
import 'package:icr_mobile/features/jobs/employer/post_job_screen.dart';

import 'helpers/fonts.dart';
import 'helpers/layout_audit.dart';
import 'hire_fakes.dart';

/// The Hire dashboard's board (JOBS-12), the website's `/dashboard/hire` for the hiring team: what is waiting, the
/// four figures, how far candidates got, the busiest jobs, quick actions and the rounds to come. The demo source is
/// a recruiter at Northwind Facilities on 26 Oct 2026, 09:00, with 7 new applications, a round in three hours, one
/// yesterday owing its scorecard, a funnel of 42/18/9/3/1 and three busy jobs.
void main() {
  setUpAll(loadAppFonts);

  late SpyHire hire;
  late DemoHiringRepository hiring;
  late HireNavigation nav;
  Future<void> Function(String companyId)? switchTo;

  setUp(() {
    hire = SpyHire();
    hiring = DemoHiringRepository(now: hireNow);
    nav = HireNavigation();
    switchTo = null;
  });

  Future<HireLinks> open(
    WidgetTester tester, {
    Size size = const Size(390, 3200),
    double textScale = 1,
    bool settle = true,
  }) => openHire(
    tester,
    (links) => HireDashboardScreen(
      repository: hire,
      hiring: hiring,
      links: links,
      navigation: nav.navigation,
      clock: hireClock,
      switchTo: switchTo,
    ),
    size: size,
    textScale: textScale,
    settle: settle,
  );

  int asked(String call) => hire.calls.where((c) => c == call).length;

  Future<void> back(WidgetTester tester) async {
    tester.state<NavigatorState>(find.byType(Navigator).first).pop();
    await tester.pumpAndSettle();
  }

  Finder key(String k) => find.byKey(ValueKey(k));
  String text(WidgetTester tester, String k) => tester.widget<Text>(key(k)).data!;

  Future<void> tapKey(WidgetTester tester, String k) async {
    await tester.ensureVisible(key(k));
    await tester.tap(key(k));
    await tester.pumpAndSettle();
  }

  testWidgets('the board for a recruiter: the company and the window, Needs You in order', (tester) async {
    await open(tester);
    expect(find.text('Hire Dashboard'), findsOneWidget);
    expect(key('workspace-dashboard-hire'), findsOneWidget);
    expect(text(tester, 'hire-subtitle'), 'Northwind Facilities · hiring, last 30 days');
    expect(find.text('Needs You'), findsOneWidget);
    expect(find.text('3 items'), findsOneWidget);
    final needs = ['need-new-applications', 'need-interviews-today', 'need-feedback-due'];
    for (final n in needs) {
      expect(key(n), findsOneWidget);
    }
    final tops = [for (final n in needs) tester.getTopLeft(key(n)).dy];
    expect([...tops]..sort(), tops);
    expect(find.text('7 new applications are waiting for review'), findsOneWidget);
    expect(find.text('You have 1 interview in the next 24 hours'), findsOneWidget);
    expect(find.text('First at 12:00 PM'), findsOneWidget);
    expect(find.text('1 interview is awaiting your feedback'), findsOneWidget);
    expect(key('need-verify-company'), findsNothing);
    // The first row's button is the filled one.
    final first = tester.widget<Material>(
      find.descendant(of: key('need-action-new-applications'), matching: find.byType(Material)).first,
    );
    final second = tester.widget<Material>(
      find.descendant(of: key('need-action-interviews-today'), matching: find.byType(Material)).first,
    );
    expect(first.color, isNot(Colors.white));
    expect(second.color, Colors.white);
  });

  testWidgets('Review opens my jobs, Open my interviews, Give Feedback the round owing it', (tester) async {
    await open(tester);
    await tapKey(tester, 'need-action-new-applications');
    expect(find.byType(EmployerJobsScreen), findsOneWidget);
    tester.state<NavigatorState>(find.byType(Navigator).first).pop();
    await tester.pumpAndSettle();

    await tapKey(tester, 'need-action-interviews-today');
    expect(find.byType(MyInterviewsScreen), findsOneWidget);
    tester.state<NavigatorState>(find.byType(Navigator).first).pop();
    await tester.pumpAndSettle();

    await tapKey(tester, 'need-action-feedback-due');
    expect(find.byType(InterviewBriefScreen), findsOneWidget);
    expect(hiring.calls, contains('interviewBrief iv-yesterday'));
  });

  testWidgets('Review: on the way back every count is read again, and the board shows the new numbers', (tester) async {
    await open(tester);
    expect(asked('applicationsAt APPLIED'), 1);
    await tapKey(tester, 'need-action-new-applications');
    expect(find.byType(EmployerJobsScreen), findsOneWidget);
    // The recruiter works through the new applications in My Jobs.
    hire.countsAnswer = {'APPLIED': 0, 'INTERVIEW': 6};
    await back(tester);
    expect(asked('applicationsAt APPLIED'), 2);
    expect(asked('applicationsAt INTERVIEW'), 2);
    expect(asked('recruiterReport 30'), 2);
    expect(asked('openJobs northwind'), 2);
    expect(key('need-new-applications'), findsNothing);
    expect(text(tester, 'figure-in-interview-value'), '6');
  });

  testWidgets('every page opened from the board reads the counts again on the way back', (tester) async {
    await open(tester);
    Future<void> openAndBack(Future<void> Function() tap, Type page) async {
      final before = asked('openJobs northwind');
      await tap();
      expect(find.byType(page), findsOneWidget);
      await back(tester);
      expect(asked('openJobs northwind'), before + 1, reason: '$page');
    }

    await openAndBack(() => tapKey(tester, 'figure-open-jobs'), EmployerJobsScreen);
    await openAndBack(() => tapKey(tester, 'figure-applications'), EmployerJobsScreen);
    await openAndBack(() => tapKey(tester, 'top-jobs-all'), EmployerJobsScreen);
    await openAndBack(() => tapKey(tester, 'top-job-job-ops'), ApplicantsScreen);
    await openAndBack(() => tapKey(tester, 'quick-post-job'), PostJobScreen);
    await openAndBack(() async {
      await tester.tap(find.byTooltip('Post a Job'));
      await tester.pumpAndSettle();
    }, PostJobScreen);
  });

  testWidgets('back from an interview\'s page or My Interviews, the panels are read again', (tester) async {
    await open(tester);
    expect(asked('myInterviews'), 1);
    await tapKey(tester, 'need-action-feedback-due');
    expect(find.byType(InterviewBriefScreen), findsOneWidget);
    await back(tester);
    expect(asked('myInterviews'), 2);

    await tapKey(tester, 'need-action-interviews-today');
    expect(find.byType(MyInterviewsScreen), findsOneWidget);
    // My Interviews reads them for itself.
    expect(asked('myInterviews'), 3);
    await back(tester);
    expect(asked('myInterviews'), 4);

    await tapKey(tester, 'upcoming-iv-soon');
    expect(find.byType(InterviewBriefScreen), findsOneWidget);
    await back(tester);
    expect(asked('myInterviews'), 5);
  });

  testWidgets('Needs You shows a spinner while its counts are on their way and nothing is listed yet', (tester) async {
    final applied = Completer<void>();
    hire
      ..interviewsAnswer = const []
      ..holds['applicationsAt APPLIED'] = applied;
    await open(tester, settle: false);
    expect(find.descendant(of: key('needs-you'), matching: find.byType(CircularProgressIndicator)), findsOneWidget);
    expect(key('needs-all-caught-up'), findsNothing);
    applied.complete();
    await tester.pumpAndSettle();
    expect(find.descendant(of: key('needs-you'), matching: find.byType(CircularProgressIndicator)), findsNothing);
    expect(find.text('7 new applications are waiting for review'), findsOneWidget);
  });

  testWidgets('a pull to refresh that fails keeps the figures and says why', (tester) async {
    await open(tester);
    expect(text(tester, 'figure-in-interview-value'), '4');
    hire.failures['applicationsAt INTERVIEW'] = ApiError('ICR is down for a moment.', statusCode: 503);
    await tester.fling(key('workspace-dashboard-hire'), const Offset(0, 1200), 1000);
    await tester.pumpAndSettle();
    expect(asked('applicationsAt INTERVIEW'), 2);
    expect(text(tester, 'figure-in-interview-value'), '4');
    expect(
      find.descendant(of: find.byType(SnackBar), matching: find.text('ICR is down for a moment.')),
      findsOneWidget,
    );
  });

  testWidgets('a company admin of an unverified company is asked to verify it, and the board reads again', (
    tester,
  ) async {
    hire = SpyHire(viewer: viewerAs('COMPANY_ADMIN', verified: false));
    await open(tester);
    expect(find.text('Verify Northwind Facilities to publish jobs'), findsOneWidget);
    hire.viewerAnswer = viewerAs('COMPANY_ADMIN', verified: true);
    await tapKey(tester, 'need-action-verify-company');
    expect(nav.calls, ['verify-company']);
    expect(asked('viewer'), 2);
    expect(key('need-verify-company'), findsNothing);
  });

  testWidgets('a recruiter is never asked to verify, whatever the gate', (tester) async {
    hire = SpyHire(viewer: viewerAs('RECRUITER', verified: false));
    await open(tester);
    expect(key('need-verify-company'), findsNothing);
  });

  testWidgets('nothing waiting: "You\'re up to date"', (tester) async {
    hire
      ..interviewsAnswer = const []
      ..countsAnswer = {'APPLIED': 0, 'INTERVIEW': 0};
    await open(tester);
    expect(key('needs-all-caught-up'), findsOneWidget);
    expect(find.text("You're up to date. Nothing needs you here right now."), findsOneWidget);
    expect(find.textContaining('item'), findsNothing);
  });

  testWidgets('the four figures, and where each leads', (tester) async {
    final links = await open(tester);
    expect(text(tester, 'figure-open-jobs-value'), '5');
    expect(text(tester, 'figure-applications-value'), '42');
    expect(text(tester, 'figure-in-interview-value'), '4');
    expect(text(tester, 'figure-hires-value'), '1');
    expect(find.text('Open Jobs'), findsOneWidget);
    expect(find.text('In Interview'), findsOneWidget);
    expect(find.text('Last 30 days'), findsNWidgets(2));
    expect(
      hire.calls,
      containsAll(['recruiterReport 30', 'applicationsAt APPLIED', 'applicationsAt INTERVIEW', 'openJobs northwind']),
    );

    await tapKey(tester, 'figure-hires');
    expect(links.paths, ['/manage/reports']);
    await tapKey(tester, 'figure-in-interview');
    expect(find.byType(MyInterviewsScreen), findsOneWidget);
  });

  testWidgets('a figure whose source fails reads "–", never 0', (tester) async {
    hire
      ..failures['recruiterReport'] = ApiError('Down', statusCode: 500)
      ..failures['openJobs'] = ApiError('Down', statusCode: 500)
      ..failures['applicationsAt INTERVIEW'] = ApiError('Down', statusCode: 500);
    await open(tester);
    for (final f in ['open-jobs', 'applications', 'in-interview', 'hires']) {
      expect(text(tester, 'figure-$f-value'), '–', reason: f);
    }
    // The rest of the board still works.
    expect(find.text('7 new applications are waiting for review'), findsOneWidget);
    expect(key('funnel-APPLIED'), findsNothing);
    expect(find.text('No job has received an application in this period.'), findsOneWidget);
  });

  testWidgets('acting for no company (a Super Admin): nothing company-wide is asked, open jobs are 0', (tester) async {
    hire = SpyHire(viewer: viewerAs('SUPER_ADMIN', companyId: null));
    await open(tester);
    expect(hire.calls, ['viewer', 'myInterviews']);
    expect(text(tester, 'figure-open-jobs-value'), '0');
    expect(text(tester, 'figure-applications-value'), '–');
    expect(key('hire-subtitle'), findsNothing);
  });

  testWidgets('How Far Candidates Got: a bar per stage, in the API\'s order', (tester) async {
    await open(tester);
    expect(find.text('How Far Candidates Got'), findsOneWidget);
    expect(find.text('Everyone who applied in the last 30 days, by the furthest stage they reached'), findsOneWidget);
    final stages = ['APPLIED', 'SCREENING', 'INTERVIEW', 'OFFER', 'HIRED'];
    final tops = [for (final s in stages) tester.getTopLeft(key('funnel-$s')).dy];
    expect([...tops]..sort(), tops);
    expect([for (final s in stages) text(tester, 'funnel-$s-value')], ['42', '18', '9', '3', '1']);
    expect(find.descendant(of: key('funnel-SCREENING'), matching: find.text('Screening')), findsOneWidget);
    expect(key('plan-lock'), findsNothing);
  });

  testWidgets('a plan without recruitment analytics: the server\'s sentence and its plans', (tester) async {
    hire.reportAnswer = RecruiterReport.fromJson(reportJson(locked: true));
    final links = await open(tester);
    expect(key('plan-lock'), findsOneWidget);
    expect(text(tester, 'plan-lock-message'), 'Recruitment analytics comes with Job Portal Gold.');
    expect(find.text('See Job Portal Plans'), findsOneWidget);
    expect(key('funnel-APPLIED'), findsNothing);
    // The totals stay.
    expect(text(tester, 'figure-applications-value'), '42');
    await tapKey(tester, 'plan-lock-plans');
    expect(links.paths, ['/pricing/corporate']);
  });

  testWidgets('an audience the app does not know: "See Plans"', (tester) async {
    hire.reportAnswer = const RecruiterReport(
      lock: HireLock(message: 'Not on your plan.', pricingSlug: 'galaxy'),
    );
    await open(tester);
    expect(find.text('See Plans'), findsOneWidget);
  });

  testWidgets('Busiest Jobs: at most five, each opening its applicants', (tester) async {
    hire.reportAnswer = RecruiterReport(
      applications: 70,
      topJobs: [
        for (var i = 1; i <= 7; i++)
          TopJob(
            jobId: 'j$i',
            title: 'Job $i',
            applications: 20 - i,
            hires: i == 1 ? 1 : 0,
            openedAt: DateTime(2026, 10, i),
          ),
      ],
    );
    await open(tester);
    expect(find.text('Busiest Jobs'), findsOneWidget);
    expect(
      find.byWidgetPredicate((w) => w.key is ValueKey && '${(w.key as ValueKey).value}'.startsWith('top-job-')),
      findsNWidgets(5),
    );
    expect(find.text('19 Applications · 1 Hired · Opened 1 Oct 2026'), findsOneWidget);
    expect(key('top-job-j6'), findsNothing);
    await tapKey(tester, 'top-job-j2');
    expect(find.byType(ApplicantsScreen), findsOneWidget);
  });

  testWidgets('All My Jobs opens my jobs', (tester) async {
    await open(tester);
    await tapKey(tester, 'top-jobs-all');
    expect(find.byType(EmployerJobsScreen), findsOneWidget);
  });

  testWidgets('quick actions: talent search, reports, interviews, and Post a Job', (tester) async {
    final links = await open(tester);
    expect(find.text('Quick Actions'), findsOneWidget);
    await tapKey(tester, 'quick-source');
    await tapKey(tester, 'quick-reports');
    expect(links.paths, ['/talent', '/manage/reports']);
    await tapKey(tester, 'quick-interviews');
    expect(find.byType(MyInterviewsScreen), findsOneWidget);
    tester.state<NavigatorState>(find.byType(Navigator).first).pop();
    await tester.pumpAndSettle();
    await tapKey(tester, 'quick-post-job');
    expect(find.byType(PostJobScreen), findsOneWidget);
  });

  testWidgets('Post a Job in the title bar', (tester) async {
    await open(tester);
    await tester.tap(find.byTooltip('Post a Job'));
    await tester.pumpAndSettle();
    expect(find.byType(PostJobScreen), findsOneWidget);
  });

  testWidgets('My Upcoming Interviews: at most four, the candidate, else the title, else "Interview"', (tester) async {
    final at = hireNow.add(const Duration(hours: 3));
    hire.interviewsAnswer = [
      panel('past', at: hireNow.subtract(const Duration(hours: 2)), feedback: true),
      panel('a', at: at),
      panel('b', at: at.add(const Duration(hours: 1)), first: '', last: '', title: 'Panel B'),
      panel('c', at: at.add(const Duration(hours: 2)), first: '', last: ''),
      panel('cancelled', at: at.add(const Duration(hours: 3)), status: 'CANCELLED'),
      panel('d', at: at.add(const Duration(days: 2))),
      panel('e', at: at.add(const Duration(days: 3))),
    ];
    await open(tester);
    expect(find.text('My Upcoming Interviews'), findsOneWidget);
    for (final id in ['a', 'b', 'c', 'd']) {
      expect(key('upcoming-$id'), findsOneWidget);
    }
    expect(key('upcoming-e'), findsNothing);
    expect(key('upcoming-past'), findsNothing);
    expect(key('upcoming-cancelled'), findsNothing);
    expect(find.descendant(of: key('upcoming-a'), matching: find.text('Asha Menon')), findsOneWidget);
    expect(find.descendant(of: key('upcoming-a'), matching: find.text('26 Oct, 12:00 PM')), findsOneWidget);
    expect(find.descendant(of: key('upcoming-a'), matching: find.text('Facilities Operations Lead')), findsOneWidget);
    expect(find.descendant(of: key('upcoming-b'), matching: find.text('Panel B')), findsOneWidget);
    expect(find.descendant(of: key('upcoming-c'), matching: find.text('Interview')), findsOneWidget);
    await tapKey(tester, 'upcoming-c');
    expect(hiring.calls, contains('interviewBrief c'));
  });

  testWidgets('nothing to come: the empty sentence, and All Interviews', (tester) async {
    hire.interviewsAnswer = const [];
    await open(tester);
    expect(find.text('You are on no interview panel in the days ahead.'), findsOneWidget);
    await tapKey(tester, 'upcoming-all');
    expect(find.byType(MyInterviewsScreen), findsOneWidget);
  });

  testWidgets('who is looking cannot be read: the sentence and Try Again', (tester) async {
    hire.failures['viewer'] = ApiError('ICR is down for a moment.', statusCode: 503);
    await open(tester);
    expect(find.text('Unable to Load the Hire Dashboard'), findsOneWidget);
    expect(find.text('ICR is down for a moment.'), findsOneWidget);
    hire.failures.remove('viewer');
    await tester.tap(find.text('Try Again'));
    await tester.pumpAndSettle();
    expect(key('needs-you'), findsOneWidget);
  });

  testWidgets('a role the Hire workspace is not for: Access Denied, and no Post a Job', (tester) async {
    hire = SpyHire(viewer: viewerAs('PROFESSIONAL', companyId: null));
    await open(tester);
    expect(key('hire-no-access'), findsOneWidget);
    expect(find.text('Access Denied'), findsOneWidget);
    expect(find.byTooltip('Post a Job'), findsNothing);
    expect(hire.calls, ['viewer']);
  });

  testWidgets('a role the Hire workspace is not for, holding one elsewhere: the switch', (tester) async {
    hire = SpyHire(
      viewer: viewerAs(
        'VENDOR',
        companies: const [
          HeldCompany(companyId: 'northwind', name: 'Northwind Facilities', role: 'VENDOR', active: true),
          HeldCompany(companyId: 'c2', name: 'Contoso Estates', role: 'COMPANY_ADMIN'),
        ],
      ),
    );
    await open(tester);
    expect(find.text('Switch Company to Open This Page'), findsOneWidget);
    await tester.tap(find.text('Contoso Estates · Company Admin'));
    await tester.pumpAndSettle();
    // With no switch of its own, My Companies; the page reads who is looking again on the way back.
    expect(nav.calls, ['switch-company']);
    expect(asked('viewer'), 2);
  });

  testWidgets('the switch from the refusal happens in place, and the page opens as that company', (tester) async {
    final switched = <String>[];
    switchTo = (id) async {
      switched.add(id);
      hire.viewerAnswer = viewerAs('COMPANY_ADMIN', companyId: 'c2', companyName: 'Contoso Estates');
    };
    hire = SpyHire(
      viewer: viewerAs(
        'VENDOR',
        companies: const [
          HeldCompany(companyId: 'northwind', name: 'Northwind Facilities', role: 'VENDOR', active: true),
          HeldCompany(companyId: 'c2', name: 'Contoso Estates', role: 'COMPANY_ADMIN'),
        ],
      ),
    );
    await open(tester);
    await tester.tap(find.text('Contoso Estates · Company Admin'));
    await tester.pumpAndSettle();
    expect(switched, ['c2']);
    expect(nav.calls, isEmpty);
    expect(key('hire-no-access'), findsNothing);
    expect(text(tester, 'hire-subtitle'), 'Contoso Estates · hiring, last 30 days');
    expect(asked('openJobs c2'), 1);
  });

  testWidgets('a switch that is refused says why, and the refusal stays', (tester) async {
    switchTo = (id) async => throw ApiError('You are no longer on that team.', statusCode: 403);
    hire = SpyHire(
      viewer: viewerAs(
        'VENDOR',
        companies: const [HeldCompany(companyId: 'c2', name: 'Contoso Estates', role: 'RECRUITER')],
      ),
    );
    await open(tester);
    await tester.tap(find.text('Contoso Estates · Recruiter'));
    await tester.pumpAndSettle();
    expect(find.text('You are no longer on that team.'), findsOneWidget);
    expect(key('hire-no-access'), findsOneWidget);
  });

  for (final scale in [1.0, 1.3]) {
    testWidgets('nothing clipped or crooked on a 360 dp phone at text scale $scale', (tester) async {
      hire = SpyHire(viewer: viewerAs('COMPANY_ADMIN', verified: false));
      await open(tester, size: const Size(360, 800), textScale: scale);
      for (var i = 0; i < 6; i++) {
        expect(layoutProblems(), isEmpty, reason: 'screen $i');
        await tester.drag(key('workspace-dashboard-hire'), const Offset(0, -600));
        await tester.pumpAndSettle();
      }
    });
  }
}
