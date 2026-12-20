import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/app_screens.dart';
import 'package:icr_mobile/core/api/api_client.dart';
import 'package:icr_mobile/core/auth/auth_controller.dart';
import 'package:icr_mobile/core/auth/token_store.dart';
import 'package:icr_mobile/core/theme/app_theme.dart';
import 'package:icr_mobile/features/discover/discover_sheet.dart';
import 'package:icr_mobile/features/feed/demo_feed_repository.dart';
import 'package:icr_mobile/features/profile/profile_drawer.dart';
import 'package:icr_mobile/features/profile/profile_drawer_data.dart';
import 'package:icr_mobile/features/shell/app_shell.dart';
import 'package:provider/provider.dart';

import 'helpers/fonts.dart';

class _NoTokens extends TokenStore {
  @override
  Future<String?> accessToken() async => null;
  @override
  Future<String?> refreshToken() async => null;
}

/// The shell as the app builds it, with the screens it really opens, on the
/// design's sample content.
Future<void> _pumpShell(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 2.75;
  addTearDown(tester.view.reset);

  final tokens = _NoTokens();
  final auth = AuthController(
    api: ApiClient(tokens: tokens),
    tokens: tokens,
  );
  final screens = inAppScreens(viewer: DemoFeedRepository.me, demo: true);
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: auth),
        ChangeNotifierProvider(create: (_) => ProfileDrawerController.demo()),
      ],
      child: MaterialApp(
        theme: buildAppTheme(),
        home: AppShell(
          drawer: ProfileDrawer(screens: screens),
          home: Builder(
            builder: (ctx) => Scaffold(
              body: Center(
                child: TextButton(onPressed: () => AppShell.openDrawer(ctx), child: const Text('open menu')),
              ),
            ),
          ),
          doors: screens,
        ),
      ),
    ),
  );
}

/// A few frames, not `pumpAndSettle`: a spinner never settles.
Future<void> _frames(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 250));
  }
}

void main() {
  setUpAll(loadAppFonts);

  test('every Discover door is taken by the app; Groups needs the shell', () {
    final me = DemoFeedRepository.me;
    bool native(String path) => inAppSiteRoute(Uri.parse('https://icr.org.in$path'), viewer: me, shell: null) != null;
    // The owner's eight doors (15 Dec 2026). Marketplace is the Supplier Mart (`/vendors`, the Marketplace tab, which
    // left the bottom bar that day) and Forums the Forums tab (`/community`); which tab or page each door opens, with
    // the shell, is discover_test's "in the app Marketplace opens the Supplier Mart, Forums the forum and Groups the
    // Groups page".
    final doors = DiscoverSheet.doors.toList();
    expect(doors.map((d) => d.sitePath), [
      '/vendors',
      '/community',
      '/groups',
      '/events',
      '/chapters',
      '/councils',
      '/rfq/new',
      '/documents',
    ]);
    // `/groups` is the groups feature's own page, opened through its nav on the shell's providers, so it needs a shell
    // (site_pages_test and groups_wiring_test prove it with one); every other door is the app's own without one.
    for (final d in doors.where((d) => d.sitePath != '/groups')) {
      expect(native(d.sitePath), isTrue, reason: d.label);
    }
  });

  test('Saathi\'s mentoring links open the Mentor Dashboard and the two sides; the chapter and council forms are not a '
      'chapter or a council', () {
    final me = DemoFeedRepository.me;
    bool native(String path) => inAppSiteRoute(Uri.parse('https://icr.org.in$path'), viewer: me, shell: null) != null;
    for (final path in [
      '/mentorship/my',
      '/mentorship/my?tab=services',
      '/mentorship/my?tab=sales',
      '/mentorship/my?tab=settings&section=availability',
      '/mentorship/mentor?tab=services',
      '/mentorship/mentor',
      '/mentorship/my?tab=work',
      '/mentorship/my?tab=purchases',
      '/chapters/bengaluru',
      '/councils/workplace',
    ]) {
      expect(native(path), isTrue, reason: path);
    }
    // The website's application forms, which the app has no screen for: Saathi hides a link it cannot open.
    expect(native('/chapters/apply'), isFalse);
    expect(native('/councils/propose'), isFalse);
  });

  testWidgets('Working Councils opens from the profile menu without a framework error', (tester) async {
    await _pumpShell(tester);
    await tester.tap(find.text('open menu'));
    await _frames(tester);
    await tester.tap(find.text('Working Councils'));
    await _frames(tester);

    expect(tester.takeException(), isNull);
    expect(find.text('Your Joined Councils'), findsOneWidget);
  });

  testWidgets('Councils opens from the Discover sheet without a framework error', (tester) async {
    await _pumpShell(tester);
    await tester.tap(find.text('Discover'));
    await _frames(tester);
    await tester.tap(find.text('Councils'));
    await _frames(tester);

    expect(tester.takeException(), isNull);
    expect(find.text('Your Joined Councils'), findsOneWidget);
  });

  testWidgets('Events opens from the Discover sheet without a framework error, with the bar under it', (tester) async {
    await _pumpShell(tester);
    await tester.tap(find.text('Discover'));
    await _frames(tester);
    await tester.tap(find.text('Events'));
    await _frames(tester);

    expect(tester.takeException(), isNull);
    expect(find.text('Explore by Category'), findsOneWidget);
    expect(find.text('Mentorship').hitTestable(), findsOneWidget);
  });
}
