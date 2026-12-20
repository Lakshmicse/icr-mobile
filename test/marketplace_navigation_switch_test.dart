import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/app.dart';
import 'package:icr_mobile/core/api/api_client.dart';
import 'package:icr_mobile/core/auth/auth_controller.dart';
import 'package:icr_mobile/features/auth/sign_in_screen.dart';
import 'package:icr_mobile/features/company_page/company_page_screen.dart' show CompanyPageScreen;
import 'package:icr_mobile/features/marketplace/marketplace_navigation.dart' show MarketplaceScope;
import 'package:icr_mobile/features/marketplace/marketplace_screen.dart' show MarketplaceScreen;
import 'package:icr_mobile/features/messaging/conversation_screen.dart' show ConversationScreen;
import 'package:icr_mobile/features/notifications/notification_router.dart' show NotificationRouter;
import 'package:icr_mobile/features/rfq/my_rfqs_screen.dart' show MyRfqsScreen;
import 'package:icr_mobile/features/rfq/rfq_detail_screen.dart' show RfqDetailScreen;
import 'package:icr_mobile/features/shell/app_shell.dart' show AppShell;
import 'package:icr_mobile/features/shell/icr_bottom_nav.dart' show AppTab;
import 'package:icr_mobile/features/timeline/timeline_screen.dart' show TimelineScreen;
import 'package:provider/provider.dart';

import 'helpers/feed_fixtures.dart' show FakeForum, page, threadCard;
import 'helpers/fonts.dart';
import 'live/live.dart' show MemoryTokens;
import 'marketplace_fakes.dart' show fixture;

/// The Marketplace tab's requirement hand-overs (`appRfqHooks`, `appMarketplaceNavigation` in `lib/app_screens.dart`)
/// from a page that stays open while the member switches company. The tab makes them from its own context, and a page
/// it opens carries them: My RFQ's carries the requirement hooks, a supplier's page the Marketplace's navigation (its
/// "View My Request" opens a requirement with them). A switch builds the signed-in app again for the new company under
/// the page, and the previous app stays mounted under it until it closes, with the previous company's notifications;
/// what a hand-over opens must still reach the app built for the new company. The whole app, as in
/// `tabs_navigation_switch_test.dart`: the Marketplace's suppliers answer, every other read fails.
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

  /// Signed in as a recruiter acting for co-a, on the Marketplace tab. Returns the session.
  Future<AuthController> onMarketplaceTab(WidgetTester tester) async {
    tester.view.physicalSize = const Size(822, 1828);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(IcrApp(tokens: MemoryTokens()));
    await frames(tester);
    final signIn = tester.element(find.byType(SignInScreen));
    Provider.of<ApiClient>(signIn, listen: false).dio.httpClientAdapter = FakeForum({
      'GET /forum/threads': (_) => page([threadCard('t1', title: 'Chiller plant retrofit')]),
      'GET /vendors': (_) => fixture('vendors_page.json'),
    });
    final auth = Provider.of<AuthController>(signIn, listen: false);
    await tester.runAsync(() => auth.adoptSession(accessToken: 'a', refreshToken: 'r', user: recruiterAt('co-a')));
    await frames(tester, 16);
    AppShell.goToTab(tester.element(find.byType(TimelineScreen)), AppTab.marketplace);
    await frames(tester, 16);
    expect(find.byType(MarketplaceScreen), findsOneWidget);
    return auth;
  }

  /// The switch as the notifications list makes it for a notice about another company: the account's fresh session,
  /// acting for co-b, adopted. That is what builds the app again.
  Future<void> switchCompany(WidgetTester tester, AuthController auth, {required Type page}) async {
    await tester.runAsync(() => auth.adoptSession(accessToken: 'b', refreshToken: 'r2', user: recruiterAt('co-b')));
    await frames(tester, 16);
    expect(find.byType(page), findsOneWidget, reason: 'the page stays, opening as that company');
  }

  /// A conversation is open, and a notice tapped from it opens through the router built for co-b, with that
  /// company's controllers.
  void expectConversationOfTheAppOnScreen(WidgetTester tester) {
    expect(find.byType(ConversationScreen), findsOneWidget);
    expect(NotificationRouter.of(tester.element(find.byType(ConversationScreen))), same(NotificationRouter.current));
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await frames(tester);
  }

  group('a requirement page the Marketplace tab opened, before the member switched company', () {
    testWidgets("My RFQ's opens a conversation in the app on screen", (tester) async {
      final auth = await onMarketplaceTab(tester);
      tester.widget<MarketplaceScreen>(find.byType(MarketplaceScreen)).onMyRfqs!();
      await frames(tester, 16);
      expect(find.byType(MyRfqsScreen), findsOneWidget);
      await switchCompany(tester, auth, page: MyRfqsScreen);

      tester.widget<MyRfqsScreen>(find.byType(MyRfqsScreen)).onOpenConversation!('c1');
      await frames(tester);
      expectConversationOfTheAppOnScreen(tester);
      await close(tester);
    });

    testWidgets("a supplier's View My Request opens a requirement whose conversation is the app on screen's", (
      tester,
    ) async {
      final auth = await onMarketplaceTab(tester);
      await tester.tap(find.byKey(const ValueKey('supplier-design-mkt-v-bluedot')));
      await frames(tester, 16);
      expect(find.byType(CompanyPageScreen), findsOneWidget);
      await switchCompany(tester, auth, page: CompanyPageScreen);

      // What the request-quote sheet's "View My Request" calls (`MarketplaceNavigation.openRfq`): the page's scope.
      final scope = find.descendant(of: find.byType(CompanyPageScreen), matching: find.byType(MarketplaceScope));
      tester.widget<MarketplaceScope>(scope.first).navigation.onOpenRfq!('r1');
      await frames(tester);
      expect(find.byType(RfqDetailScreen), findsOneWidget);
      tester.widget<RfqDetailScreen>(find.byType(RfqDetailScreen)).onOpenConversation!('c1');
      await frames(tester);
      expectConversationOfTheAppOnScreen(tester);
      await close(tester);
    });
  });
}
