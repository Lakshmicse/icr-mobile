import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/app.dart';
import 'package:icr_mobile/core/auth/auth_controller.dart';
import 'package:icr_mobile/core/config.dart';
import 'package:icr_mobile/core/util/links.dart' show SiteRoutes;
import 'package:icr_mobile/core/widgets/title_bar.dart' show BellButton;
import 'package:icr_mobile/features/auth/sign_in_screen.dart';
import 'package:icr_mobile/features/career/company_insights_screen.dart' show CompanyInsightsScreen;
import 'package:icr_mobile/features/career/my_applications_screen.dart' show MyApplicationsScreen;
import 'package:icr_mobile/features/hire/hire_dashboard_screen.dart';
import 'package:icr_mobile/features/jobs/jobs_controller.dart';
import 'package:icr_mobile/features/jobs/jobs_screen.dart' show JobsScreen;
import 'package:icr_mobile/features/learning_hub/learning_hub_screen.dart' show LearningHubScreen;
import 'package:icr_mobile/features/notifications/notification_router.dart' show NotificationRouter;
import 'package:icr_mobile/features/notifications/notifications_screen.dart' show NotificationsScreen;
import 'package:icr_mobile/features/shell/app_shell.dart' show AppShell;
import 'package:icr_mobile/features/shell/icr_bottom_nav.dart' show AppTab;
import 'package:icr_mobile/features/timeline/timeline_screen.dart' show TimelineScreen;
import 'package:provider/provider.dart';

import 'helpers/fonts.dart';
import 'live/live.dart' show MemoryTokens;

/// The Jobs area's hand-overs (`appJobsNavigation`) from a page that stays open while the member switches company.
/// A switch builds the signed-in app again for the new company (`_SessionGate` keys it
/// on the company) under the page: the Hire dashboard and My Interviews offer "Switch" on their refusal and then open
/// as that company, as the website's `NoAccess` does, and a notification for another company switches from the
/// notifications list. The previous app stays mounted under the page until the page closes, so the page's [shell] is
/// never a dead context; what it hands over must still reach the app built for the new company. The Jobs tab's own
/// hand-overs ride on every page the tab opens (My Jobs' My Applications, Saved Jobs, the career hub), so they must too.
/// The whole app, as the member meets it. No API answers here (every read fails), so each page shows its own error
/// under its title bar.
void main() {
  setUpAll(loadAppFonts);

  Map<String, Object?> recruiterAt(String companyId) => {
    'id': 'u-meera',
    'email': 'meera@icr.test',
    'firstName': 'Meera',
    'lastName': 'Iyer',
    'role': 'RECRUITER',
    'companyId': companyId,
  };

  Future<void> frames(WidgetTester tester, [int n = 10]) async {
    for (var i = 0; i < n; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }
  }

  /// Signed in as a recruiter acting for co-a, on Home. Returns the session.
  Future<AuthController> signIn(WidgetTester tester) async {
    tester.view.physicalSize = const Size(822, 1828);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(IcrApp(tokens: MemoryTokens()));
    await frames(tester);
    final auth = Provider.of<AuthController>(tester.element(find.byType(SignInScreen)), listen: false);
    await tester.runAsync(() => auth.adoptSession(accessToken: 'a', refreshToken: 'r', user: recruiterAt('co-a')));
    await frames(tester, 16);
    return auth;
  }

  /// Signed in as a recruiter acting for co-a, with [path] opened over Home the way a link, a notice or a drawer row
  /// opens it. Returns the session.
  Future<AuthController> openOverHome(WidgetTester tester, String path) async {
    final auth = await signIn(tester);
    final open = SiteRoutes.inApp(AppConfig.sitePage(path));
    expect(open, isNotNull, reason: 'the app has its own page for $path');
    open!(tester.element(find.byType(TimelineScreen)));
    await frames(tester);
    return auth;
  }

  /// The switch as the page's own "Switch" ends it (`_switchInPlace`), and the notifications list's: the account's
  /// fresh session, acting for co-b, adopted. That is what builds the app again; the API call before it only fetches
  /// the session.
  Future<void> switchCompany(WidgetTester tester, AuthController auth, {required Type page}) async {
    await tester.runAsync(() => auth.adoptSession(accessToken: 'b', refreshToken: 'r2', user: recruiterAt('co-b')));
    await frames(tester, 16);
    expect(find.byType(page), findsOneWidget, reason: 'the page stays, opening as that company');
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await frames(tester);
  }

  group('a Hire page the member switched company on', () {
    testWidgets('its bell still opens the notifications', (tester) async {
      final auth = await openOverHome(tester, '/dashboard/hire');
      await switchCompany(tester, auth, page: HireDashboardScreen);

      await tester.tap(find.descendant(of: find.byType(HireDashboardScreen), matching: find.byType(BellButton)));
      await frames(tester);
      expect(find.byType(NotificationsScreen), findsOneWidget);
      await close(tester);
    });

    testWidgets('a company it opens opens in the app', (tester) async {
      final auth = await openOverHome(tester, '/dashboard/hire');
      await switchCompany(tester, auth, page: HireDashboardScreen);

      final page = tester.widget<HireDashboardScreen>(find.byType(HireDashboardScreen));
      await page.navigation.openCompany(tester.element(find.byType(HireDashboardScreen)), page.links, 'co-z');
      await frames(tester);
      expect(find.byType(CompanyInsightsScreen), findsOneWidget);
      await close(tester);
    });
  });

  testWidgets('Find Similar Jobs from My Applications after a switch searches the Jobs tab the member lands on', (
    tester,
  ) async {
    final auth = await openOverHome(tester, '/career/applications');
    expect(find.byType(MyApplicationsScreen), findsOneWidget);
    await switchCompany(tester, auth, page: MyApplicationsScreen);

    // What a Not Selected row's "Find Similar Jobs" does with its job's title.
    final page = tester.widget<MyApplicationsScreen>(find.byType(MyApplicationsScreen));
    await page.navigation.findJobs(
      tester.element(find.byType(MyApplicationsScreen)),
      page.links,
      query: 'Facilities Manager',
    );
    await frames(tester, 16);
    expect(find.byType(MyApplicationsScreen), findsNothing, reason: 'the Jobs tab, over nothing');
    expect(find.byType(JobsScreen), findsOneWidget);
    final jobs = Provider.of<JobsController>(tester.element(find.byType(JobsScreen)), listen: false);
    expect(jobs.filters.search, 'Facilities Manager', reason: 'the search reaches the Jobs tab on screen');
    await close(tester);
  });

  group("a page the Jobs tab opened, before the member switched company", () {
    /// The Jobs tab, its My Jobs, then "View All Applications": My Applications, carrying the tab's own hand-overs
    /// (`JobsNavigationScope`), open while the switch builds the app again under it.
    Future<void> openFromJobsTab(WidgetTester tester) async {
      final auth = await signIn(tester);
      AppShell.goToTab(tester.element(find.byType(TimelineScreen)), AppTab.jobs);
      await frames(tester, 16);
      expect(find.byType(JobsScreen), findsOneWidget);
      await tester.tap(find.text('My Jobs'));
      await frames(tester);
      await tester.tap(find.byKey(const ValueKey('my-jobs-see-all')));
      await frames(tester, 16);
      expect(find.byType(MyApplicationsScreen), findsOneWidget);
      await switchCompany(tester, auth, page: MyApplicationsScreen);
    }

    MyApplicationsScreen page(WidgetTester tester) =>
        tester.widget<MyApplicationsScreen>(find.byType(MyApplicationsScreen));
    BuildContext on(WidgetTester tester) => tester.element(find.byType(MyApplicationsScreen));

    testWidgets('Find Similar Jobs searches the Jobs tab the member lands on', (tester) async {
      await openFromJobsTab(tester);
      await page(tester).navigation.findJobs(on(tester), page(tester).links, query: 'Facilities Manager');
      await frames(tester, 16);
      expect(find.byType(MyApplicationsScreen), findsNothing);
      expect(find.byType(JobsScreen), findsOneWidget, reason: 'the Jobs tab of the app built for co-b');
      final jobs = Provider.of<JobsController>(tester.element(find.byType(JobsScreen)), listen: false);
      expect(jobs.filters.search, 'Facilities Manager', reason: 'the search reaches the Jobs tab on screen');
      await close(tester);
    });

    testWidgets('Demonstrate Skills opens the Learning tab of the app on screen', (tester) async {
      await openFromJobsTab(tester);
      await page(tester).navigation.demonstrateSkills(on(tester), page(tester).links);
      await frames(tester, 16);
      expect(find.byType(MyApplicationsScreen), findsNothing);
      expect(find.byType(LearningHubScreen), findsOneWidget, reason: 'not the tab of the app that faded out');
      await close(tester);
    });

    testWidgets('its bell opens the notifications of the app on screen', (tester) async {
      await openFromJobsTab(tester);
      await page(tester).navigation.openNotifications(on(tester), page(tester).links);
      await frames(tester);
      expect(find.byType(NotificationsScreen), findsOneWidget);
      // A notice tapped there opens through the router built for co-b, with that company's controllers.
      expect(NotificationRouter.of(tester.element(find.byType(NotificationsScreen))), same(NotificationRouter.current));
      await close(tester);
    });
  });
}
