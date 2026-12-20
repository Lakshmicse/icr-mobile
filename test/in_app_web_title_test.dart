import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/features/web/in_app_web_screen.dart';
import 'package:icr_mobile/features/web/web_session.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_platform_interface/webview_flutter_platform_interface.dart';

/// The web view's bar when a page fails to load. Offline on the emulator (18 Dec 2026) the bar read the Android
/// WebView's own error page title, "Webpage not available", above the app's "Unable to Load This Page": a failed
/// page now keeps the app's own title, and a page that loads names itself again. Signed in, the session is carried
/// through a static page of the site first: when that page is the one that fails, the session waits for Try Again.
void main() {
  final site = Uri.parse('https://dev.icr.org.in');
  final page = Uri.parse('https://dev.icr.org.in/events/icr');
  final priming = site.resolve('/robots.txt').toString();
  late _FakeController web;

  setUp(() => WebViewPlatform.instance = _FakeWebPlatform());

  Future<void> open(WidgetTester tester, {String? title = 'Events', Future<String?> Function()? accessToken}) async {
    final controller = WebViewController();
    web = controller.platform as _FakeController;
    await tester.pumpWidget(
      MaterialApp(
        home: InAppWebScreen(
          uri: page,
          title: title,
          accessToken: accessToken,
          controller: controller,
          site: site,
          launchExternal: (_) async => true,
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    await tester.pump();
    expect(web.loaded, [if (accessToken == null) page.toString() else priming]);
  }

  /// What the Android WebView sends for a page it cannot reach: the page starts, fails, and "finishes" as the web
  /// view's own error page, whose title is Chromium's.
  Future<void> fail(WidgetTester tester, String url, {bool mainFrame = true}) async {
    web.delegate.onPageStarted!(url);
    web.delegate.onWebResourceError!(
      WebResourceError(errorCode: -2, description: 'net::ERR_INTERNET_DISCONNECTED', isForMainFrame: mainFrame),
    );
    web.title = 'Webpage not available';
    web.delegate.onPageFinished!(url);
    await tester.pump();
    await tester.pump();
  }

  Future<void> load(WidgetTester tester, String url, String title) async {
    web.delegate.onPageStarted!(url);
    web.title = title;
    web.delegate.onPageFinished!(url);
    await tester.pump();
    await tester.pump();
  }

  testWidgets("a page that fails to load keeps the app's own title, not the web view's error page's", (tester) async {
    await open(tester);
    await fail(tester, page.toString());

    expect(find.text('Unable to Load This Page'), findsOneWidget);
    expect(find.text('Events'), findsOneWidget);
    expect(find.text('Webpage not available'), findsNothing);
  });

  testWidgets("with no title of its own, a failed page's bar names the site", (tester) async {
    await open(tester, title: null);
    await fail(tester, page.toString());

    expect(find.text('Unable to Load This Page'), findsOneWidget);
    expect(find.text('dev.icr.org.in'), findsOneWidget);
    expect(find.text('Webpage not available'), findsNothing);
  });

  testWidgets('a later page that fails shows the title the app opened with, not the page before it', (tester) async {
    await open(tester);
    await load(tester, page.toString(), 'ICR Events | ICR');
    expect(find.text('ICR Events | ICR'), findsOneWidget);

    await fail(tester, 'https://dev.icr.org.in/events/partners');

    expect(find.text('Unable to Load This Page'), findsOneWidget);
    expect(find.text('Events'), findsOneWidget);
    expect(find.text('ICR Events | ICR'), findsNothing);
    expect(find.text('Webpage not available'), findsNothing);
  });

  testWidgets('Try Again that loads the page names it in the bar again', (tester) async {
    await open(tester);
    await fail(tester, page.toString());
    await tester.tap(find.byKey(const Key('web.retry')));
    expect(web.reloaded, 1);

    await load(tester, page.toString(), 'ICR Events | ICR');

    expect(find.text('ICR Events | ICR'), findsOneWidget);
    expect(find.text('Unable to Load This Page'), findsNothing);
    expect(find.text('Webpage not available'), findsNothing);
  });

  testWidgets("an error in a frame inside the page (a video, a map) leaves the page's own title", (tester) async {
    await open(tester);
    web.delegate.onPageStarted!(page.toString());
    web.delegate.onWebResourceError!(
      WebResourceError(errorCode: -2, description: 'net::ERR_INTERNET_DISCONNECTED', isForMainFrame: false),
    );
    web.title = 'ICR Events | ICR';
    web.delegate.onPageFinished!(page.toString());
    await tester.pump();
    await tester.pump();

    expect(find.text('ICR Events | ICR'), findsOneWidget);
    expect(find.text('Unable to Load This Page'), findsNothing);
  });

  testWidgets('signed in, a static page that fails offline is given no session, and Try Again carries it across', (
    tester,
  ) async {
    await open(tester, title: null, accessToken: () async => 'tok.en.value');
    await fail(tester, priming);

    expect(find.text('Unable to Load This Page'), findsOneWidget);
    expect(find.text('dev.icr.org.in'), findsOneWidget);
    expect(
      web.scripts,
      isEmpty,
      reason: "nothing is written into the web view's own error page, and the page is not opened from it",
    );
    await tester.pump(const Duration(minutes: 10));
    expect(web.scripts, isEmpty, reason: 'no session is renewed into a page that never had one');

    await tester.tap(find.byKey(const Key('web.retry')));
    await tester.pump();
    await tester.pump();
    expect(web.reloaded, 1);

    // Online again: the reload brings the static page back, which takes the session and opens the page.
    web.delegate.onPageStarted!(priming);
    web.delegate.onPageFinished!(priming);
    await tester.pump();
    await tester.pump();
    expect(web.scripts, [WebSessionBridge.script('tok.en.value'), WebSessionBridge.replaceWith(page)]);
    expect(find.byKey(const Key('web.loading')), findsOneWidget, reason: 'the static page itself is never shown');

    await load(tester, page.toString(), 'ICR Events | ICR');
    expect(find.byKey(const Key('web.loading')), findsNothing);
    expect(find.text('ICR Events | ICR'), findsOneWidget);
    expect(find.text('Unable to Load This Page'), findsNothing);
    expect(find.byType(InAppWebScreen), findsOneWidget);
  });

  testWidgets('Try Again asks for the token again, since the one asked for at the start may have run out offline', (
    tester,
  ) async {
    var asked = 0;
    await open(tester, accessToken: () async => 'tok.${++asked}');
    await fail(tester, priming);

    await tester.tap(find.byKey(const Key('web.retry'))); // still offline
    await tester.pump();
    await tester.pump();
    await fail(tester, priming);
    expect(find.text('Unable to Load This Page'), findsOneWidget);
    expect(web.scripts, isEmpty);

    await tester.tap(find.byKey(const Key('web.retry'))); // online
    await tester.pump();
    await tester.pump();
    expect(web.reloaded, 2);
    web.delegate.onPageStarted!(priming);
    web.delegate.onPageFinished!(priming);
    await tester.pump();
    await tester.pump();

    expect(asked, 3);
    expect(web.scripts, [WebSessionBridge.script('tok.3'), WebSessionBridge.replaceWith(page)]);
  });

  testWidgets('Try Again waits for a new token at most 5 seconds, then reloads with the one it has', (tester) async {
    var asked = 0;
    final never = Completer<String?>();
    await open(tester, accessToken: () => ++asked == 1 ? Future.value('tok.first') : never.future);
    await fail(tester, priming);

    await tester.tap(find.byKey(const Key('web.retry')));
    await tester.pump(const Duration(seconds: 4));
    expect(web.reloaded, 0, reason: 'a renewal on its way is waited for');
    await tester.pump(const Duration(seconds: 2));
    expect(web.reloaded, 1, reason: 'but never longer than 5 seconds');

    web.delegate.onPageStarted!(priming);
    web.delegate.onPageFinished!(priming);
    await tester.pump();
    await tester.pump();
    expect(web.scripts, [WebSessionBridge.script('tok.first'), WebSessionBridge.replaceWith(page)]);
  });
}

// ── A web view that draws nothing and remembers what it was asked (as in test/web_test.dart) ──────────────────

class _FakeWebPlatform extends WebViewPlatform {
  @override
  PlatformWebViewController createPlatformWebViewController(PlatformWebViewControllerCreationParams params) =>
      _FakeController(params);

  @override
  PlatformNavigationDelegate createPlatformNavigationDelegate(PlatformNavigationDelegateCreationParams params) =>
      _FakeDelegate(params);

  @override
  PlatformWebViewWidget createPlatformWebViewWidget(PlatformWebViewWidgetCreationParams params) => _FakeWidget(params);
}

class _FakeController extends PlatformWebViewController {
  _FakeController(super.params) : super.implementation();

  final loaded = <String>[];
  final scripts = <String>[];
  String? title;
  int reloaded = 0;
  late _FakeDelegate delegate;

  @override
  Future<void> setJavaScriptMode(JavaScriptMode javaScriptMode) async {}

  @override
  Future<void> setBackgroundColor(Color color) async {}

  @override
  Future<void> clearCache() async {}

  @override
  Future<void> setPlatformNavigationDelegate(PlatformNavigationDelegate handler) async =>
      delegate = handler as _FakeDelegate;

  @override
  Future<void> loadRequest(LoadRequestParams params) async => loaded.add(params.uri.toString());

  @override
  Future<void> runJavaScript(String javaScript) async => scripts.add(javaScript);

  @override
  Future<String?> getTitle() async => title;

  @override
  Future<bool> canGoBack() async => false;

  @override
  Future<void> goBack() async {}

  @override
  Future<void> reload() async => reloaded++;
}

class _FakeDelegate extends PlatformNavigationDelegate {
  _FakeDelegate(super.params) : super.implementation();

  NavigationRequestCallback? onNavigationRequest;
  PageEventCallback? onPageFinished;
  PageEventCallback? onPageStarted;
  ProgressCallback? onProgress;
  WebResourceErrorCallback? onWebResourceError;
  UrlChangeCallback? onUrlChange;

  @override
  Future<void> setOnNavigationRequest(NavigationRequestCallback onNavigationRequest) async =>
      this.onNavigationRequest = onNavigationRequest;

  @override
  Future<void> setOnPageStarted(PageEventCallback onPageStarted) async => this.onPageStarted = onPageStarted;

  @override
  Future<void> setOnPageFinished(PageEventCallback onPageFinished) async => this.onPageFinished = onPageFinished;

  @override
  Future<void> setOnProgress(ProgressCallback onProgress) async => this.onProgress = onProgress;

  @override
  Future<void> setOnWebResourceError(WebResourceErrorCallback onWebResourceError) async =>
      this.onWebResourceError = onWebResourceError;

  @override
  Future<void> setOnUrlChange(UrlChangeCallback onUrlChange) async => this.onUrlChange = onUrlChange;
}

class _FakeWidget extends PlatformWebViewWidget {
  _FakeWidget(super.params) : super.implementation();

  @override
  Widget build(BuildContext context) => const SizedBox.expand(key: Key('web.fake'));
}
