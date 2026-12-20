import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/features/hire/hire_dashboard_screen.dart';
import 'package:icr_mobile/features/hire/my_interviews_screen.dart';
import 'package:icr_mobile/features/jobs/employer/demo_hiring_repository.dart';

import 'helpers/fonts.dart';
import 'helpers/layout_audit.dart';
import 'hire_fakes.dart';

/// The Hire dashboard for a hiring manager (JOBS-12): the website's `HiringManagerDashboard`, their panels and
/// scorecards over a period, never the hiring team's board. 26 Oct 2026, 09:00.
void main() {
  setUpAll(loadAppFonts);

  late SpyHire hire;
  late DemoHiringRepository hiring;
  late HireNavigation nav;
  DateTimeRange? picked;

  final rows = [
    panel('2-days', at: hireNow.subtract(const Duration(days: 2)), feedback: true),
    panel('10-days', at: hireNow.subtract(const Duration(days: 10))),
    panel('60-days', at: hireNow.subtract(const Duration(days: 60)), feedback: true),
    panel('cancelled', at: hireNow.subtract(const Duration(days: 1)), status: 'CANCELLED'),
    panel('tomorrow', at: hireNow.add(const Duration(days: 1)), link: 'https://meet.google.com/abc', round: 2),
  ];

  setUp(() {
    hire = SpyHire(viewer: viewerAs('HIRING_MANAGER'))..interviewsAnswer = rows;
    hiring = DemoHiringRepository(now: hireNow);
    nav = HireNavigation();
    picked = null;
  });

  Future<HireLinks> open(WidgetTester tester, {Size size = const Size(390, 3200), double textScale = 1}) => openHire(
    tester,
    (links) => HireDashboardScreen(
      repository: hire,
      hiring: hiring,
      links: links,
      navigation: nav.navigation,
      clock: hireClock,
      pickRange: (context, initial, lastDay) async => picked,
    ),
    size: size,
    textScale: textScale,
  );

  Finder key(String k) => find.byKey(ValueKey(k));
  String text(WidgetTester tester, String k) => tester.widget<Text>(key(k)).data!;
  List<String> figures(WidgetTester tester) => [
    for (final s in ['stat-upcoming', 'stat-held', 'stat-feedback-given', 'stat-awaiting']) text(tester, '$s-value'),
  ];

  Future<void> choose(WidgetTester tester, String label) async {
    await tester.tap(key('period-picker'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(label).last);
    await tester.pumpAndSettle();
  }

  testWidgets('a hiring manager gets the interviewer dashboard, and none of the board\'s reads', (tester) async {
    await open(tester);
    expect(key('interviewer-dashboard'), findsOneWidget);
    expect(key('needs-you'), findsNothing);
    expect(find.text('Hire Dashboard'), findsOneWidget);
    expect(text(tester, 'interviewer-welcome'), 'Welcome Back, Meera 👋');
    expect(find.text('Interviewer Dashboard'), findsOneWidget);
    expect(hire.calls, ['viewer', 'myInterviews']);
    expect(find.byTooltip('Post a Job'), findsNothing);
  });

  testWidgets('the four figures for the last 7 days, then 30 and 90', (tester) async {
    await open(tester);
    expect(text(tester, 'period-label'), 'Last 7 Days');
    for (final label in ['Upcoming Interviews', 'Interviews Held', 'Feedback Submitted', 'Awaiting My Feedback']) {
      expect(find.text(label), findsOneWidget);
    }
    // The list under the figures is headed as the board's, never a second "Upcoming Interviews".
    expect(find.text('My Upcoming Interviews'), findsOneWidget);
    expect(figures(tester), ['1', '1', '1', '1']);
    await choose(tester, 'Last 30 Days');
    expect(text(tester, 'period-label'), 'Last 30 Days');
    expect(figures(tester), ['1', '2', '1', '1']);
    await choose(tester, 'Last 90 Days');
    expect(figures(tester), ['1', '3', '2', '1']);
  });

  testWidgets('a custom period: its label, and the figures held to it', (tester) async {
    await open(tester);
    picked = DateTimeRange(start: DateTime(2026, 10, 15), end: DateTime(2026, 10, 16));
    await choose(tester, 'Custom…');
    expect(text(tester, 'period-label'), '15 Oct 2026 – 16 Oct 2026');
    expect(figures(tester), ['1', '1', '0', '1']);
  });

  testWidgets('a custom period over three years is refused, and the period stays', (tester) async {
    await open(tester);
    picked = DateTimeRange(start: DateTime(2022, 1, 1), end: DateTime(2026, 10, 1));
    await choose(tester, 'Custom…');
    expect(find.text('Pick a period of three years or less.'), findsOneWidget);
    expect(text(tester, 'period-label'), 'Last 7 Days');
  });

  testWidgets('the rounds to come: at most six, the round, the candidate and the job, when, mode and status', (
    tester,
  ) async {
    hire.interviewsAnswer = [
      for (var i = 0; i < 8; i++)
        panel(
          'up-$i',
          at: hireNow.add(Duration(hours: 2 + i)),
          title: i == 0 ? 'Site walk' : null,
          round: 2,
          link: i == 0 ? 'https://meet.google.com/abc' : null,
          first: i == 1 ? '' : 'Asha',
          last: i == 1 ? '' : 'Menon',
        ),
    ];
    final links = await open(tester);
    expect(
      find.byWidgetPredicate((w) => w.key is ValueKey && '${(w.key as ValueKey).value}'.startsWith('interviewer-row-')),
      findsNWidgets(6),
    );
    expect(key('interviewer-row-up-6'), findsNothing);
    expect(find.descendant(of: key('interviewer-row-up-0'), matching: find.text('Site walk')), findsOneWidget);
    expect(find.descendant(of: key('interviewer-row-up-1'), matching: find.text('Round 2')), findsOneWidget);
    expect(find.descendant(of: key('interviewer-row-up-1'), matching: find.text('—')), findsOneWidget);
    expect(
      find.descendant(of: key('interviewer-row-up-0'), matching: find.text('26 Oct 2026, 11:00 AM')),
      findsOneWidget,
    );
    expect(find.descendant(of: key('interviewer-row-up-0'), matching: find.text('Video')), findsOneWidget);
    expect(find.descendant(of: key('interviewer-row-up-0'), matching: find.text('Scheduled')), findsOneWidget);

    await tester.tap(key('interviewer-job-up-0'));
    await tester.pumpAndSettle();
    expect(links.paths, ['/jobs/job-up-0']);

    await tester.tap(key('interviewer-mode-up-0'));
    await tester.pumpAndSettle();
    expect(links.opened.last.toString(), 'https://meet.google.com/abc');

    expect(hire.calls.where((c) => c == 'myInterviews'), hasLength(1));
    await tester.tap(key('interviewer-open-up-1'));
    await tester.pumpAndSettle();
    expect(hiring.calls, contains('interviewBrief up-1'));
    // Back on the dashboard, the panels are read again.
    tester.state<NavigatorState>(find.byType(Navigator).first).pop();
    await tester.pumpAndSettle();
    expect(hire.calls.where((c) => c == 'myInterviews'), hasLength(2));
  });

  testWidgets('quick actions: My Interviews and Messages', (tester) async {
    final links = await open(tester);
    await tester.tap(key('quick-messages'));
    await tester.pumpAndSettle();
    expect(links.paths, ['/messaging']);
    await tester.tap(key('quick-my-interviews'));
    await tester.pumpAndSettle();
    expect(find.byType(MyInterviewsScreen), findsOneWidget);
    // The dashboard's reading and My Interviews' own; back on the dashboard, one more.
    expect(hire.calls.where((c) => c == 'myInterviews'), hasLength(2));
    tester.state<NavigatorState>(find.byType(Navigator).first).pop();
    await tester.pumpAndSettle();
    expect(hire.calls.where((c) => c == 'myInterviews'), hasLength(3));
  });

  testWidgets('nothing to come: "No Scheduled Interviews"', (tester) async {
    hire.interviewsAnswer = [rows.first];
    await open(tester);
    expect(key('interviewer-empty'), findsOneWidget);
    expect(find.text('No Scheduled Interviews'), findsOneWidget);
    expect(find.text('You will be notified when an interview is assigned to you.'), findsOneWidget);
  });

  for (final scale in [1.0, 1.3]) {
    testWidgets('nothing clipped or crooked on a 360 dp phone at text scale $scale', (tester) async {
      await open(tester, size: const Size(360, 800), textScale: scale);
      expect(layoutProblems(), isEmpty);
      await tester.drag(key('workspace-dashboard-hire'), const Offset(0, -600));
      await tester.pumpAndSettle();
      expect(layoutProblems(), isEmpty);
    });
  }
}
