import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/app.dart';
import 'package:icr_mobile/core/api/api_client.dart';
import 'package:icr_mobile/core/auth/auth_controller.dart';
import 'package:icr_mobile/core/widgets/title_bar.dart' show BellButton;
import 'package:icr_mobile/features/account/members/member_profile_screen.dart' show MemberProfileScreen;
import 'package:icr_mobile/features/auth/sign_in_screen.dart';
import 'package:icr_mobile/features/career/company_insights_screen.dart' show CompanyInsightsScreen;
import 'package:icr_mobile/features/company_page/company_page_screen.dart' show CompanyPageScreen;
import 'package:icr_mobile/features/events/events_screen.dart' show EventsScreen;
import 'package:icr_mobile/features/forum/forums_screen.dart' show ForumsScreen;
import 'package:icr_mobile/features/forum/thread_screen.dart' show ThreadScreen;
import 'package:icr_mobile/features/jobs/jobs_screen.dart' show JobsScreen;
import 'package:icr_mobile/features/learning_hub/learning_hub_screen.dart' show LearningHubScreen;
import 'package:icr_mobile/features/marketplace/marketplace_screen.dart' show MarketplaceScreen;
import 'package:icr_mobile/features/network/connections/manage_invitations_screen.dart' show ManageInvitationsScreen;
import 'package:icr_mobile/features/network/my_network/my_network_nav.dart' show MyNetworkNav;
import 'package:icr_mobile/features/notifications/notification_router.dart' show NotificationRouter;
import 'package:icr_mobile/features/notifications/notifications_controller.dart' show NotificationsTab;
import 'package:icr_mobile/features/notifications/notifications_screen.dart' show NotificationsScreen;
import 'package:icr_mobile/features/notifications/unread_counts.dart' show UnreadCounts;
import 'package:icr_mobile/features/shell/app_shell.dart' show AppShell;
import 'package:icr_mobile/features/shell/icr_bottom_nav.dart' show AppTab, IcrBottomNav;
import 'package:icr_mobile/features/shell/shell_page.dart' show ShellPage;
import 'package:icr_mobile/features/timeline/timeline_screen.dart' show TimelineScreen;
import 'package:provider/provider.dart';

import 'helpers/feed_fixtures.dart' show FakeForum, page, threadCard;
import 'helpers/fonts.dart';
import 'live/live.dart' show MemoryTokens;
import 'marketplace_fakes.dart' show fixture;

/// The Forums, Marketplace and Learning tabs' hand-overs from a page that stays open while the member switches company
/// (the Jobs tab's are in `jobs_navigation_switch_test.dart`). Each tab makes its hand-overs in `lib/app.dart` from
/// its own context, and a page the tab opens carries them: a discussion carries the Forums tab's bell, member and
/// company; a supplier's page carries the Marketplace tab's bell. A switch builds the signed-in app again for the new
/// company under the page (`_SessionGate` keys it on the company): the notifications list switches for a notice about
/// another company, and the page stays. The previous app stays mounted under the page until the page closes, so a
/// hand-over made in the previous app's tab still finds its context; what it opens must still reach the app built for
/// the new company. The whole app, as the member meets it: the forum's list and the Marketplace's suppliers answer, so
/// a discussion and a supplier open from their tabs as a member opens them; every other read fails, and each page
/// shows its own error under its title bar. Last, the same list opened by the Invitation manager's gear, from a page
/// pushed outside the bell's host, with no switch.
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

  Map<String, Object?> notice(String id) => {
    'id': id,
    'title': 'Notice $id',
    'body': 'Body $id',
    'type': 'info',
    'link': null,
    'readAt': null,
    'createdAt': '2026-12-18T05:00:00.000Z',
  };

  /// Signed in as a recruiter acting for co-a, on Home. Returns the session. With [notices], three unread
  /// notifications wait, and the bell's count says so.
  Future<AuthController> signIn(WidgetTester tester, {bool notices = false}) async {
    tester.view.physicalSize = const Size(822, 1828);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(IcrApp(tokens: MemoryTokens()));
    await frames(tester);
    final signIn = tester.element(find.byType(SignInScreen));
    Provider.of<ApiClient>(signIn, listen: false).dio.httpClientAdapter = FakeForum({
      'GET /forum/threads': (_) => page([threadCard('t1', title: 'Chiller plant retrofit')]),
      'GET /vendors': (_) => fixture('vendors_page.json'),
      if (notices) ...{
        'GET /notifications/unread-count': (_) => {'unread': 3},
        'GET /notifications': (_) => {
          'data': [notice('n1'), notice('n2'), notice('n3')],
          'meta': {'total': 3, 'hasNext': false},
        },
        'PATCH /notifications/read-all': (_) => {'updated': 3},
      },
    });
    final auth = Provider.of<AuthController>(signIn, listen: false);
    await tester.runAsync(() => auth.adoptSession(accessToken: 'a', refreshToken: 'r', user: recruiterAt('co-a')));
    await frames(tester, 16);
    return auth;
  }

  /// Signed in, on [tab]: the tab's screen ([screen]) is on show.
  Future<AuthController> onTab(WidgetTester tester, AppTab tab, Type screen) async {
    final auth = await signIn(tester);
    AppShell.goToTab(tester.element(find.byType(TimelineScreen)), tab);
    await frames(tester, 16);
    expect(find.byType(screen), findsOneWidget);
    return auth;
  }

  /// The switch as the notifications list makes it for a notice about another company: the account's fresh session,
  /// acting for co-b, adopted. That is what builds the app again; the API call before it only fetches the session.
  Future<void> switchCompany(WidgetTester tester, AuthController auth, {required Type page}) async {
    await tester.runAsync(() => auth.adoptSession(accessToken: 'b', refreshToken: 'r2', user: recruiterAt('co-b')));
    await frames(tester, 16);
    expect(find.byType(page), findsOneWidget, reason: 'the page stays, opening as that company');
  }

  /// The notifications list is open, and it is the app on screen's: a notice tapped there opens through the router built
  /// for co-b, with that company's controllers, and the list holds that app's bell counts, so a notice read there moves
  /// every bell and the list follows the bell. Each is asked of what the list was given: `NotificationRouter.of` alone
  /// would answer the app's router through its fallback even for a list given nothing.
  void expectNotificationsOfTheAppOnScreen(WidgetTester tester) {
    expect(find.byType(NotificationsScreen), findsOneWidget);
    final list = tester.element(find.byType(NotificationsScreen));
    expect(NotificationRouter.of(list), same(NotificationRouter.current));
    expect(Provider.of<NotificationRouter?>(list, listen: false), same(NotificationRouter.current));
    expect(UnreadCounts.current, isNotNull);
    expect(Provider.of<UnreadCounts?>(list, listen: false), same(UnreadCounts.current));
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await frames(tester);
  }

  group('a discussion the Forums tab opened, before the member switched company', () {
    /// The Forums tab, then a discussion from its list, open while the switch builds the app again under it.
    Future<void> openFromForumsTab(WidgetTester tester) async {
      final auth = await onTab(tester, AppTab.forums, ForumsScreen);
      await tester.tap(find.text('Chiller plant retrofit'));
      await frames(tester, 16);
      expect(find.byType(ThreadScreen), findsOneWidget);
      await switchCompany(tester, auth, page: ThreadScreen);
    }

    ThreadScreen discussion(WidgetTester tester) => tester.widget<ThreadScreen>(find.byType(ThreadScreen));

    testWidgets('its bell opens the notifications of the app on screen', (tester) async {
      await openFromForumsTab(tester);
      await tester.tap(find.descendant(of: find.byType(ThreadScreen), matching: find.byType(BellButton)));
      await frames(tester);
      expectNotificationsOfTheAppOnScreen(tester);
      await close(tester);
    });

    // This guards the shell's own lookup, not the Forums tab's hand-over: a pushed page reaches the shell on screen
    // whatever context opened it (`AppShell._of` falls back on the shell on screen since 18 Dec 2026), and
    // `openMemberProfile` uses its context only to find the app's one navigator. So it passes with `onOpenMember`
    // opening from the tab's own context too; the `appOnScreen` around it in `lib/app.dart` changes nothing a test can
    // see, and is kept so the tab's three hand-overs read alike. The bell tests do rest on that hand-over.
    testWidgets('a member it opens reaches the shell on screen, through the shell’s own lookup', (tester) async {
      await openFromForumsTab(tester);
      discussion(tester).callbacks.onOpenMember!('u-t1');
      await frames(tester);
      expect(find.byType(MemberProfileScreen), findsOneWidget);
      // The shell a pushed page reaches (its menu, its tabs): the one built for co-b, on Home, not the previous app's,
      // left on Forums and gone once the pages close.
      expect(AppShell.currentTab(tester.element(find.byType(MemberProfileScreen))), AppTab.home);
      await close(tester);
    });

    testWidgets('a company it opens opens in the app', (tester) async {
      await openFromForumsTab(tester);
      discussion(tester).callbacks.onOpenCompany!('co-z');
      await frames(tester);
      expect(find.byType(CompanyInsightsScreen), findsOneWidget);
      await close(tester);
    });
  });

  group('a supplier the Marketplace tab opened, before the member switched company', () {
    testWidgets('its bell opens the notifications of the app on screen', (tester) async {
      final auth = await onTab(tester, AppTab.marketplace, MarketplaceScreen);
      await tester.tap(find.byKey(const ValueKey('supplier-design-mkt-v-bluedot')));
      await frames(tester, 16);
      expect(find.byType(CompanyPageScreen), findsOneWidget);
      await switchCompany(tester, auth, page: CompanyPageScreen);

      await tester.tap(find.descendant(of: find.byType(CompanyPageScreen), matching: find.byType(BellButton)));
      await frames(tester);
      expectNotificationsOfTheAppOnScreen(tester);
      await close(tester);
    });
  });

  // The Learning tab's own hand-overs (Know more, the header's photo, Back) serve only its hub and ride on no page it
  // opens, so none can act after a switch: the hub under a page is the previous app's until the page closes, and then
  // the hub on screen is the new app's, with hand-overs of its own.
  testWidgets('Know more after a switch made under the Events page it opened opens Events over the app on screen', (
    tester,
  ) async {
    final auth = await onTab(tester, AppTab.learning, LearningHubScreen);
    tester.widget<LearningHubScreen>(find.byType(LearningHubScreen)).onMasterclasses!();
    await frames(tester);
    await switchCompany(tester, auth, page: EventsScreen);
    Navigator.of(tester.element(find.byType(EventsScreen))).pop();
    await frames(tester, 16);
    expect(find.byType(LearningHubScreen), findsNothing, reason: 'the app built for co-b opens on Home');

    AppShell.goToTab(tester.element(find.byType(TimelineScreen)), AppTab.learning);
    await frames(tester, 16);
    tester.widget<LearningHubScreen>(find.byType(LearningHubScreen)).onMasterclasses!();
    await frames(tester);
    expect(find.byType(EventsScreen), findsOneWidget);
    // The bar under Events reaches the shell on screen: Jobs opens there.
    final bar = find.descendant(
      of: find.ancestor(of: find.byType(EventsScreen), matching: find.byType(ShellPage)),
      matching: find.byType(IcrBottomNav),
    );
    await tester.tap(find.descendant(of: bar, matching: find.text('Jobs')));
    await frames(tester, 16);
    expect(find.byType(EventsScreen), findsNothing);
    expect(find.byType(JobsScreen), findsOneWidget);
    await close(tester);
  });

  // The Invitation manager is pushed over the app, outside the bell's host, and gives its gear no settings of its own
  // in the app: the gear opens Notifications itself, and the list must still hold the bell's counts.
  testWidgets('the Invitation manager’s gear opens Notifications on Preferences, and Mark All Read there clears the '
      'bell', (tester) async {
    await signIn(tester, notices: true);
    unawaited(MyNetworkNav.openInvitationManager(tester.element(find.byType(TimelineScreen))));
    await frames(tester, 16);
    expect(find.byType(ManageInvitationsScreen), findsOneWidget);
    expect(UnreadCounts.current?.notifications, 3);

    await tester.tap(find.byKey(const Key('invitations.settings')));
    await frames(tester);
    expectNotificationsOfTheAppOnScreen(tester);
    expect(
      tester.widget<NotificationsScreen>(find.byType(NotificationsScreen)).initialTab,
      NotificationsTab.preferences,
    );
    // The list's own gear goes back to All, where Mark All Read is.
    await tester.tap(find.byKey(const ValueKey('tab-preferences')));
    await frames(tester);
    await tester.tap(find.byKey(const ValueKey('mark-all-read')));
    await frames(tester);
    expect(UnreadCounts.current?.notifications, 0, reason: 'every bell follows the list');
    await close(tester);
  });
}
