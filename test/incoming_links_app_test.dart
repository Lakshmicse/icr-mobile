import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/app.dart';
import 'package:icr_mobile/core/auth/auth_controller.dart';
import 'package:icr_mobile/core/config.dart';
import 'package:icr_mobile/core/links/incoming_links.dart';
import 'package:icr_mobile/features/auth/sign_in_screen.dart';
import 'package:icr_mobile/features/auth/sign_up_screen.dart';
import 'package:icr_mobile/features/chapters/chapter_screen.dart' show ChapterScreen;
import 'package:icr_mobile/features/timeline/timeline_screen.dart' show TimelineScreen;
import 'package:provider/provider.dart';

import 'helpers/fonts.dart';
import 'live/live.dart' show MemoryTokens;

/// The whole app, as the owner met it (14 Dec 2026): opened by a chapter's link while signed out. The link waits on
/// the sign-in screen, which says so and offers the browser instead; it opens the app's own chapter page over Home once
/// the member is signed in (after the last sign-up step, for someone who has just joined), and Back leaves it for
/// Home. No API answers here (every read fails), so the page shows its own error, never the website.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadAppFonts);

  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const channel = MethodChannel(IncomingLinks.channelName);
  const launcher = MethodChannel('plugins.flutter.io/url_launcher');
  final chapter = AppConfig.sitePage('/chapters/bengaluru').toString();
  const asha = {
    'id': 'u-asha',
    'email': 'asha.rao@example.com',
    'firstName': 'Asha',
    'lastName': 'Rao',
    'role': 'PROFESSIONAL',
  };

  late List<MethodCall> browser;
  late List<String> browsed;

  /// The app, signed out, opened by the chapter's link.
  Future<void> openSignedOut(WidgetTester tester) async {
    tester.view.physicalSize = const Size(822, 1828);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    browser = [];
    browsed = [];
    var waiting = [chapter];
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'browse') {
        browsed.add(call.arguments as String);
        return true;
      }
      final now = waiting;
      waiting = [];
      return call.method == 'listen' ? now : null;
    });
    messenger.setMockMethodCallHandler(launcher, (call) async {
      browser.add(call);
      return true;
    });
    addTearDown(() {
      messenger.setMockMethodCallHandler(channel, null);
      messenger.setMockMethodCallHandler(launcher, null);
      IncomingLinks.instance.reset();
    });
    // `main()` starts the intake before the app.
    await IncomingLinks.instance.start();
    await tester.pumpWidget(IcrApp(tokens: MemoryTokens()));
    await frames(tester);
    expect(find.byType(SignInScreen), findsOneWidget);
    expect(find.byType(ChapterScreen), findsNothing);
    expect(IncomingLinks.instance.pending?.path, '/chapters/bengaluru');
  }

  Future<void> signIn(WidgetTester tester) {
    final auth = Provider.of<AuthController>(
      tester.element(find.byType(SignInScreen, skipOffstage: false)),
      listen: false,
    );
    return tester.runAsync(() => auth.adoptSession(accessToken: 'a', refreshToken: 'r', user: asha));
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await frames(tester);
  }

  testWidgets('a link that opened the app signed out opens over Home right after the sign-in', (tester) async {
    await openSignedOut(tester);
    await signIn(tester);
    await frames(tester, 16);
    expect(find.byType(ChapterScreen), findsOneWidget);
    expect(IncomingLinks.instance.pending, isNull);

    await tester.binding.handlePopRoute();
    await frames(tester);
    expect(find.byType(ChapterScreen), findsNothing);
    expect(find.byType(TimelineScreen), findsOneWidget, reason: 'Back leaves the chapter for Home');
    expect(browser, isEmpty);
    expect(browsed, isEmpty);
    await close(tester);
  });

  testWidgets('someone who has just joined is asked the last sign-up step first; the link opens once it closes', (
    tester,
  ) async {
    await openSignedOut(tester);
    // Join Now: the sign-up screens, on the app's navigator over the sign-in screen. "About You" makes the account and
    // signs it in, with "Your Work" still to ask on the same screen.
    final navigator = Navigator.of(tester.element(find.byType(SignInScreen)));
    navigator.push(MaterialPageRoute<void>(builder: (_) => const SignUpScreen()));
    await frames(tester);
    await signIn(tester);
    await frames(tester, 16);
    expect(find.byType(SignUpScreen), findsOneWidget, reason: 'the sign-up screen is not taken away');
    expect(find.byType(ChapterScreen), findsNothing);
    expect(IncomingLinks.instance.pending?.path, '/chapters/bengaluru');

    // Done: sign-up closes back to the app (`_finish`), and the chapter opens over Home.
    navigator.popUntil((route) => route.isFirst);
    await frames(tester, 16);
    expect(find.byType(ChapterScreen), findsOneWidget);
    await tester.binding.handlePopRoute();
    await frames(tester);
    expect(find.byType(TimelineScreen), findsOneWidget);
    expect(browser, isEmpty);
    await close(tester);
  });

  testWidgets('signed out, the sign-in screen says a page waits for the sign-in and offers the browser', (
    tester,
  ) async {
    await openSignedOut(tester);
    expect(find.text('Sign in to open this page.'), findsOneWidget);
    await tester.tap(find.text('Open in Browser'));
    await frames(tester);
    expect(browsed, [chapter], reason: 'the browser, through the app’s own hand-off that Android cannot send back');
    expect(browser, isEmpty);
    expect(IncomingLinks.instance.pending, isNull);
    expect(find.text('Sign in to open this page.'), findsNothing);
    expect(find.byType(SignInScreen), findsOneWidget);

    // Signed in now, nothing opens: the member chose the browser.
    await signIn(tester);
    await frames(tester, 16);
    expect(find.byType(ChapterScreen), findsNothing);
    await close(tester);
  });
}

Future<void> frames(WidgetTester tester, [int n = 10]) async {
  for (var i = 0; i < n; i++) {
    await tester.pump(const Duration(milliseconds: 120));
  }
}
