import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/api/api_error.dart';
import 'package:icr_mobile/core/widgets/title_bar.dart' show BellButton;
import 'package:icr_mobile/features/hire/hire_models.dart';
import 'package:icr_mobile/features/hire/my_interviews_screen.dart';
import 'package:icr_mobile/features/jobs/employer/demo_hiring_repository.dart';
import 'package:icr_mobile/features/jobs/employer/interview_brief_screen.dart';

import 'helpers/fonts.dart';
import 'helpers/layout_audit.dart';
import 'hire_fakes.dart';

/// My Interviews (JOBS-3), the website's `/manage/interviews`: every panel the person sits on, for every role a
/// panel is drawn from. The demo source holds five rounds around 26 Oct 2026, 09:00: one six days ago with the
/// scorecard in, one yesterday owing it, one in three hours with a call link, one tomorrow at the office, one
/// cancelled.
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

  Future<HireLinks> open(WidgetTester tester, {Size size = const Size(390, 3200), double textScale = 1}) => openHire(
    tester,
    (links) => MyInterviewsScreen(
      repository: hire,
      hiring: hiring,
      links: links,
      navigation: nav.navigation,
      clock: hireClock,
      switchTo: switchTo,
    ),
    size: size,
    textScale: textScale,
  );

  Finder key(String k) => find.byKey(ValueKey(k));
  int asked(String call) => hire.calls.where((c) => c == call).length;

  testWidgets('each row: who and the job, the facts, the round line', (tester) async {
    await open(tester);
    expect(find.text('My Interviews'), findsOneWidget);
    expect(find.text("Interview panels you're assigned to. Submit your scorecard after each round."), findsOneWidget);
    expect(find.text('Kavya Rao — Workplace Experience Manager'), findsOneWidget);
    expect(find.text('Workplace coordinator · 4 years of experience'), findsOneWidget);
    expect(find.text('Round 1 · 26 Oct 2026, 12:00 PM · Video'), findsOneWidget);
    expect(find.text('Round 2 · Operations panel · 25 Oct 2026, 3:00 PM · Phone'), findsOneWidget);
    expect(find.text('12 years of experience'), findsOneWidget);
    expect(find.text('Round 2 · Site walk · 27 Oct 2026, 10:30 AM · In Person'), findsOneWidget);
    // In the API's order: oldest first.
    final top = [
      for (final id in ['iv-week', 'iv-yesterday', 'iv-soon', 'iv-tomorrow', 'iv-cancelled'])
        tester.getTopLeft(key('panel-$id')).dy,
    ];
    expect([...top]..sort(), top);
  });

  testWidgets('the status, the scorecard state and the buttons appear only in their cases', (tester) async {
    await open(tester);
    // Six days ago, scorecard in.
    expect(find.descendant(of: key('panel-status-iv-week'), matching: find.text('Completed')), findsOneWidget);
    expect(key('panel-feedback-submitted-iv-week'), findsOneWidget);
    expect(key('panel-give-feedback-iv-week'), findsNothing);
    // Yesterday, scorecard owed: Give Feedback; the call and the map have passed.
    expect(key('panel-give-feedback-iv-yesterday'), findsOneWidget);
    expect(key('panel-scorecard-opens-iv-yesterday'), findsNothing);
    // In three hours, on video.
    expect(find.descendant(of: key('panel-status-iv-soon'), matching: find.text('Scheduled')), findsOneWidget);
    expect(
      find.descendant(
        of: key('panel-scorecard-opens-iv-soon'),
        matching: find.text('Scorecard Opens After the Interview'),
      ),
      findsOneWidget,
    );
    expect(key('panel-join-iv-soon'), findsOneWidget);
    expect(key('panel-maps-iv-soon'), findsNothing);
    expect(key('panel-address-iv-soon'), findsNothing);
    // Tomorrow, at the office.
    expect(key('panel-maps-iv-tomorrow'), findsOneWidget);
    expect(key('panel-join-iv-tomorrow'), findsNothing);
    expect(
      tester.widget<Text>(key('panel-address-iv-tomorrow')).data,
      'Northwind Facilities\nTower B, 4th floor, Baner, Pune',
    );
    // Cancelled: no scorecard state, no call even with a link.
    expect(find.descendant(of: key('panel-status-iv-cancelled'), matching: find.text('Cancelled')), findsOneWidget);
    expect(key('panel-scorecard-opens-iv-cancelled'), findsNothing);
    expect(key('panel-give-feedback-iv-cancelled'), findsNothing);
    expect(key('panel-join-iv-cancelled'), findsNothing);
    // Every row opens its interview and shows its résumé.
    for (final id in ['iv-week', 'iv-yesterday', 'iv-soon', 'iv-tomorrow', 'iv-cancelled']) {
      expect(key('panel-open-$id'), findsOneWidget);
      expect(key('panel-resume-$id'), findsOneWidget);
    }
  });

  testWidgets('Give Feedback and Open Interview open the interview\'s page; the list reads again on return', (
    tester,
  ) async {
    await open(tester);
    expect(hire.calls.where((c) => c == 'myInterviews'), hasLength(1));
    await tester.tap(key('panel-give-feedback-iv-yesterday'));
    await tester.pumpAndSettle();
    expect(find.byType(InterviewBriefScreen), findsOneWidget);
    expect(hiring.calls, contains('interviewBrief iv-yesterday'));
    tester.state<NavigatorState>(find.byType(Navigator).first).pop();
    await tester.pumpAndSettle();
    expect(find.byType(MyInterviewsScreen), findsOneWidget);
    expect(hire.calls.where((c) => c == 'myInterviews'), hasLength(2));

    await tester.tap(key('panel-open-iv-soon'));
    await tester.pumpAndSettle();
    expect(hiring.calls, contains('interviewBrief iv-soon'));
  });

  testWidgets('Join Meeting, Open in Google Maps and View Résumé leave for their addresses', (tester) async {
    final links = await open(tester);
    await tester.tap(key('panel-join-iv-soon'));
    await tester.pumpAndSettle();
    expect(links.opened.last.toString(), 'https://meet.google.com/abc-defg-hij');

    await tester.tap(key('panel-maps-iv-tomorrow'));
    await tester.pumpAndSettle();
    expect(
      links.opened.last.toString(),
      'https://www.google.com/maps/search/?api=1&query=Northwind%20Facilities%0ATower%20B%2C%204th%20floor%2C%20Baner%2C%20Pune',
    );

    // The sample résumés are not files: the demo source hands the link on as it is.
    await tester.tap(key('panel-resume-iv-soon'));
    await tester.pumpAndSettle();
    expect(hiring.calls, contains('fileBytes /uploads/resume-3.pdf'));
    expect(links.opened.last.toString(), '/uploads/resume-3.pdf');
  });

  testWidgets('no rounds: "No Interviews Assigned"', (tester) async {
    hire.interviewsAnswer = const [];
    await open(tester);
    expect(key('interviews-empty'), findsOneWidget);
    expect(find.text('No Interviews Assigned'), findsOneWidget);
    expect(find.text('When a recruiter adds you to an interview panel, it will appear here.'), findsOneWidget);
  });

  testWidgets('no rounds and no company, while holding companies: Switch Company', (tester) async {
    hire = SpyHire(
      viewer: viewerAs(
        'RECRUITER',
        companyId: null,
        companies: const [HeldCompany(companyId: 'c2', name: 'Contoso Estates', role: 'RECRUITER')],
      ),
    )..interviewsAnswer = const [];
    await open(tester);
    expect(key('interviews-no-company'), findsOneWidget);
    expect(find.text('You Are Using Your Personal Account'), findsOneWidget);
    expect(
      find.text(
        "Interview panels are made up of a company's team. Switch to one of your companies to work on its behalf.",
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('Switch Company'));
    await tester.pumpAndSettle();
    expect(nav.calls, ['switch-company']);
  });

  testWidgets('no rounds and no company at all: invite or create', (tester) async {
    hire = SpyHire(viewer: viewerAs('RECRUITER', companyId: null))..interviewsAnswer = const [];
    final links = await open(tester);
    expect(find.text("Your Account Isn't Linked to a Company"), findsOneWidget);
    expect(
      find.text(
        "Interview panels are made up of a company's team. If your company is already on ICR, ask its admin to "
        "invite this email address: accepting the invite links your account. If it isn't on ICR yet, create it: "
        'you become its admin.',
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('Create a Company'));
    await tester.pumpAndSettle();
    expect(nav.calls, ['create-company']);
    await tester.tap(find.text('Contact Support'));
    await tester.pumpAndSettle();
    expect(links.paths, ['/support']);
  });

  testWidgets('a Super Admin with no rounds is never told to find a company', (tester) async {
    hire = SpyHire(viewer: viewerAs('SUPER_ADMIN', companyId: null))..interviewsAnswer = const [];
    await open(tester);
    expect(key('interviews-empty'), findsOneWidget);
  });

  testWidgets('a role outside the panel roles: switch to a company where it is one', (tester) async {
    hire = SpyHire(
      viewer: viewerAs(
        'PROFESSIONAL',
        companyId: null,
        companies: const [
          HeldCompany(companyId: 'c2', name: 'Contoso Estates', role: 'RECRUITER'),
          HeldCompany(companyId: 'c3', name: 'Fabrikam', role: 'VENDOR'),
        ],
      ),
    );
    await open(tester);
    expect(key('interviews-no-access'), findsOneWidget);
    expect(find.text('Switch Company to Open This Page'), findsOneWidget);
    expect(find.text('This page is for your work at a company. You can open it as:'), findsOneWidget);
    expect(find.text('Contoso Estates · Recruiter'), findsOneWidget);
    expect(find.textContaining('Fabrikam'), findsNothing);
    await tester.tap(find.text('Contoso Estates · Recruiter'));
    await tester.pumpAndSettle();
    // With no switch of its own, My Companies; the page reads again on the way back.
    expect(nav.calls, ['switch-company']);
    expect(asked('viewer'), 2);
  });

  testWidgets('the switch from the refusal happens in place, and the list opens as that company', (tester) async {
    final switched = <String>[];
    switchTo = (id) async {
      switched.add(id);
      hire.viewerAnswer = viewerAs('RECRUITER', companyId: 'c2', companyName: 'Contoso Estates');
    };
    hire = SpyHire(
      viewer: viewerAs(
        'PROFESSIONAL',
        companyId: null,
        companies: const [HeldCompany(companyId: 'c2', name: 'Contoso Estates', role: 'RECRUITER')],
      ),
    );
    await open(tester);
    await tester.tap(find.text('Contoso Estates · Recruiter'));
    await tester.pumpAndSettle();
    expect(switched, ['c2']);
    expect(nav.calls, isEmpty);
    expect(key('interviews-no-access'), findsNothing);
    expect(key('panel-iv-soon'), findsOneWidget);
  });

  testWidgets('Switch Company on the no-company notice opens My Companies, and the list reads again', (tester) async {
    hire = SpyHire(
      viewer: viewerAs(
        'RECRUITER',
        companyId: null,
        companies: const [HeldCompany(companyId: 'c2', name: 'Contoso Estates', role: 'RECRUITER')],
      ),
    )..interviewsAnswer = const [];
    await open(tester);
    expect(asked('myInterviews'), 1);
    await tester.tap(find.text('Switch Company'));
    await tester.pumpAndSettle();
    expect(nav.calls, ['switch-company']);
    expect(asked('myInterviews'), 2);
  });

  testWidgets('a pull to refresh that fails keeps the rows and says why', (tester) async {
    await open(tester);
    hire.failures['myInterviews'] = ApiError('ICR is down for a moment.', statusCode: 503);
    await tester.fling(key('my-interviews'), const Offset(0, 1200), 1000);
    await tester.pumpAndSettle();
    expect(asked('myInterviews'), 2);
    expect(key('panel-iv-soon'), findsOneWidget);
    expect(key('interviews-error'), findsNothing);
    expect(
      find.descendant(of: find.byType(SnackBar), matching: find.text('ICR is down for a moment.')),
      findsOneWidget,
    );
  });

  testWidgets('back from an interview\'s page, a failed reading again keeps the rows and says why', (tester) async {
    await open(tester);
    await tester.tap(key('panel-open-iv-soon'));
    await tester.pumpAndSettle();
    hire.failures['myInterviews'] = ApiError('ICR is down for a moment.', statusCode: 503);
    tester.state<NavigatorState>(find.byType(Navigator).first).pop();
    await tester.pumpAndSettle();
    expect(key('panel-iv-soon'), findsOneWidget);
    expect(
      find.descendant(of: find.byType(SnackBar), matching: find.text('ICR is down for a moment.')),
      findsOneWidget,
    );
  });

  testWidgets('a role outside the panel roles, with nowhere to switch: Access Denied, and back', (tester) async {
    hire = SpyHire(viewer: viewerAs('BUYER'));
    await open(tester);
    expect(find.text('Access Denied'), findsOneWidget);
    expect(
      find.text("You don't have access to this page. If you think this is a mistake, contact your administrator."),
      findsOneWidget,
    );
    await tester.tap(find.text('Back to Dashboard'));
    await tester.pumpAndSettle();
    expect(find.byType(MyInterviewsScreen), findsNothing);
  });

  testWidgets('the API refusing the list (403) is the same refusal', (tester) async {
    hire = SpyHire()
      ..failures['viewer'] = ApiError('Down', statusCode: 500)
      ..failures['myInterviews'] = ApiError('Forbidden resource', statusCode: 403);
    await open(tester);
    expect(key('interviews-no-access'), findsOneWidget);
    expect(find.text('Access Denied'), findsOneWidget);
  });

  testWidgets('a failure says so with the API\'s sentence, and Try Again reads again', (tester) async {
    hire.failures['myInterviews'] = ApiError('ICR is down for a moment.', statusCode: 503);
    await open(tester);
    expect(key('interviews-error'), findsOneWidget);
    expect(find.text('Unable to Load My Interviews'), findsOneWidget);
    expect(find.text('ICR is down for a moment.'), findsOneWidget);
    hire.failures.remove('myInterviews');
    await tester.tap(find.text('Try Again'));
    await tester.pumpAndSettle();
    expect(key('panel-iv-soon'), findsOneWidget);
  });

  testWidgets('the bell opens the notifications', (tester) async {
    await open(tester);
    await tester.tap(find.byType(BellButton));
    await tester.pumpAndSettle();
    expect(nav.calls, ['bell']);
  });

  for (final scale in [1.0, 1.3]) {
    testWidgets('nothing clipped or crooked on a 360 dp phone at text scale $scale', (tester) async {
      await open(tester, size: const Size(360, 800), textScale: scale);
      expect(layoutProblems(), isEmpty);
      await tester.drag(find.byKey(const ValueKey('my-interviews')), const Offset(0, -700));
      await tester.pumpAndSettle();
      expect(layoutProblems(), isEmpty);
    });
  }
}
