import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/app_screens.dart' show inAppSiteRoute;
import 'package:icr_mobile/core/api/api_client.dart';
import 'package:icr_mobile/core/auth/auth_controller.dart';
import 'package:icr_mobile/core/theme/app_theme.dart';
import 'package:icr_mobile/core/util/links.dart' show SiteRoutes;
import 'package:icr_mobile/features/assistant/assistant_controller.dart';
import 'package:icr_mobile/features/assistant/assistant_models.dart';
import 'package:icr_mobile/features/assistant/assistant_screen.dart';
import 'package:icr_mobile/features/assistant/demo_assistant_repository.dart';
import 'package:icr_mobile/features/feed/demo_feed_repository.dart';
import 'package:icr_mobile/features/mentorship_my/group_sessions_screen.dart' show GroupSessionsScreen;
import 'package:provider/provider.dart';

import 'helpers/fonts.dart';
import 'live/live.dart' show MemoryTokens;
import 'mentoring_fakes.dart' show FakeApi, launches;

/// Saathi's chips on a mentorship page as the phone draws them (device check, 8 Dec 2026). With the app's own routes
/// set, as `app.dart` sets them, a page chip shows only when the app has a screen for its page. The mentorship module
/// has three chips (the website's `MODULE_SUGGESTIONS.mentorship`): Group Sessions was dropped because the bare
/// `/mentorship/groups` had no route, although the app has the screen. Only ICR's local test personas.
void main() {
  setUpAll(loadAppFonts);
  tearDown(() => SiteRoutes.resolver = null);

  final viewer = DemoFeedRepository.me;
  const shellKey = ValueKey('shell');
  const pooja = <String, dynamic>{
    'id': 'u-pooja',
    'email': 'professional@icr.test',
    'firstName': 'Pooja',
    'lastName': 'Professional',
    'role': 'PROFESSIONAL',
    'mentorStatus': 'APPROVED',
  };

  /// The app as far as Saathi needs it: the session's member, the API, and the app's routes with the shell, as
  /// `app.dart` sets them once a member is signed in. Then Saathi, opened from Find Mentors.
  Future<void> openSaathiOnFindMentors(WidgetTester tester) async {
    tester.view.physicalSize = const Size(822, 1828);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final api = FakeApi({});
    final auth = AuthController(api: api.client(), tokens: MemoryTokens());
    await tester.runAsync(() => auth.adoptSession(accessToken: 'a', refreshToken: 'r', user: pooja));
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<ApiClient>.value(value: api.client()),
          ChangeNotifierProvider<AuthController>.value(value: auth),
        ],
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildAppTheme(),
          home: const Scaffold(body: SizedBox(key: shellKey)),
        ),
      ),
    );
    final shell = tester.element(find.byKey(shellKey));
    SiteRoutes.resolver = (uri) => inAppSiteRoute(uri, viewer: viewer, shell: shell);
    // Opened before the screen builds, as the app's controller has long greeted by the time Saathi is tapped.
    final controller = AssistantController(DemoAssistantRepository(delay: Duration.zero))..open();
    addTearDown(controller.dispose);
    Navigator.of(shell).push(
      MaterialPageRoute<void>(
        builder: (_) => AssistantScreen(
          controller: controller,
          context: const AssistantContext(path: '/mentorship/mentors', signedIn: true, hasCompany: false, mentor: true),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets("on Find Mentors, Saathi offers all three of the module's chips", (tester) async {
    await openSaathiOnFindMentors(tester);
    for (final label in ['Find a Mentor', 'Group Sessions', 'Become a Mentor']) {
      expect(find.byKey(ValueKey('suggestion-$label')), findsOneWidget, reason: label);
    }
  });

  testWidgets("Group Sessions opens the app's own group sessions, never the website", (tester) async {
    final browser = launches(tester);
    await openSaathiOnFindMentors(tester);
    await tester.tap(find.byKey(const ValueKey('suggestion-Group Sessions')));
    await tester.pumpAndSettle();
    expect(find.byType(GroupSessionsScreen), findsOneWidget);
    expect(browser, isEmpty);
  });

  test("the bare group sessions page is the app's own screen, with or without the shell", () {
    expect(inAppSiteRoute(Uri.parse('https://icr.org.in/mentorship/groups'), viewer: viewer), isNotNull);
  });
}
