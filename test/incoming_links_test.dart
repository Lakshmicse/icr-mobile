import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/app_screens.dart' show inAppSiteRoute;
import 'package:icr_mobile/core/api/api_client.dart';
import 'package:icr_mobile/core/config.dart';
import 'package:icr_mobile/core/links/incoming_link_host.dart';
import 'package:icr_mobile/core/links/incoming_link_notice.dart';
import 'package:icr_mobile/core/links/incoming_links.dart';
import 'package:icr_mobile/core/theme/app_theme.dart';
import 'package:icr_mobile/core/util/links.dart';
import 'package:icr_mobile/core/util/site_policy.dart';
import 'package:icr_mobile/features/chapters/chapter_screen.dart' show ChapterScreen;
import 'package:icr_mobile/features/feed/demo_feed_repository.dart';
import 'package:provider/provider.dart';
import 'package:xml/xml.dart';

import 'helpers/community_fakes.dart' show TableApi;
import 'helpers/fonts.dart';

/// Pages of the website opened from outside the app (owner, 14 Dec 2026: a chapter's link opened the website signed
/// out, offering Join Chapter to a member of it): the build's own site alone (the other ICR site's pages go to the
/// browser, never onto this build's site), held while signed out or while a sign-up step is still on screen, opened
/// through the app's site routes over Home, the web view for a page with no screen (the website's own lists of events
/// among them, which the router no longer reads as records), never url_launcher, a repeat in one burst opened once;
/// signed out, the browser is offered for a waiting page; the chapter page reads a member's chapter as theirs; and the
/// manifest claims only what the app's router draws, on the build's own host.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const channel = MethodChannel(IncomingLinks.channelName);
  const launcher = MethodChannel('plugins.flutter.io/url_launcher');

  const android = 'http://schemas.android.com/apk/res/android';
  final manifest = XmlDocument.parse(File('android/app/src/main/AndroidManifest.xml').readAsStringSync());

  String? attr(XmlElement e, String name) => e.getAttribute(name, namespaceUri: android);

  /// The path prefixes of the App Links filter, on `LinkActivity` (none while the manifest has no such activity).
  final prefixes = [
    for (final a in manifest.findAllElements('activity'))
      if (attr(a, 'name') == '.LinkActivity')
        for (final d in a.findAllElements('data')) ?attr(d, 'pathPrefix'),
  ];

  /// The site the tests' build reaches (no `--dart-define`: production's).
  final site = AppConfig.siteUrl;
  String page(String path) => '$site$path';

  /// What the phone's side holds for `listen`: handed over once.
  late List<String> waiting;

  /// What reached the phone's browser (url_launcher): never anything, for an incoming link.
  late List<MethodCall> browser;

  /// What the intake handed back to the phone's browser through its own channel (`browse`, a page that is not this
  /// build's to open).
  late List<String> browsed;

  setUp(() {
    waiting = [];
    browser = [];
    browsed = [];
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'browse') {
        browsed.add(call.arguments as String);
        return true;
      }
      if (call.method != 'listen') return null;
      final now = List.of(waiting);
      waiting.clear();
      return now;
    });
    messenger.setMockMethodCallHandler(launcher, (call) async {
      browser.add(call);
      return true;
    });
  });

  tearDown(() {
    messenger.setMockMethodCallHandler(channel, null);
    messenger.setMockMethodCallHandler(launcher, null);
    SiteRoutes.resolver = null;
    SiteRoutes.webView = null;
  });

  /// A link the phone sends while the app runs (`onNewIntent`).
  Future<void> fromPhone(String url) => messenger.handlePlatformMessage(
    IncomingLinks.channelName,
    const StandardMethodCodec().encodeMethodCall(MethodCall('link', url)),
    (_) {},
  );

  group('which links are taken', () {
    test('a page of the site the build reaches is kept as it is', () {
      expect(
        appLinkTarget(Uri.parse('https://icr.org.in/chapters/bengaluru?tab=events#top'), site: 'https://icr.org.in'),
        Uri.parse('https://icr.org.in/chapters/bengaluru?tab=events#top'),
      );
      expect(
        appLinkTarget(Uri.parse('https://dev.icr.org.in/jobs/42'), site: 'https://dev.icr.org.in'),
        Uri.parse('https://dev.icr.org.in/jobs/42'),
      );
      expect(
        appLinkTarget(Uri.parse('https://ICR.org.in/community/fm-trends'), site: 'https://icr.org.in'),
        Uri.parse('https://icr.org.in/community/fm-trends'),
      );
      // A build with no site of its own reaches production (`AppConfig.siteUrl`).
      expect(appLinkTarget(Uri.parse(page('/events/fm-summit'))), AppConfig.sitePage('/events/fm-summit'));
    });

    test('the other ICR site is not this build’s: its page is never moved onto this build’s site', () {
      // A production record made since 13 Nov does not exist on dev, and dev's archive is not production's.
      expect(appLinkTarget(Uri.parse('https://icr.org.in/jobs/42'), site: 'https://dev.icr.org.in'), isNull);
      expect(appLinkTarget(Uri.parse('https://dev.icr.org.in/jobs/42'), site: 'https://icr.org.in'), isNull);
    });

    test('a page of the other ICR site goes to the phone’s browser through the intake’s own channel', () async {
      final links = IncomingLinks(site: 'https://dev.icr.org.in');
      final opened = <Uri>[];
      links.attach((uri) async => opened.add(uri));
      await links.start();
      await fromPhone('https://icr.org.in/jobs/42');
      expect(opened, isEmpty, reason: 'a dev build must not open production’s job on dev');
      expect(links.pending, isNull);
      expect(browsed, ['https://icr.org.in/jobs/42']);
      expect(browser, isEmpty, reason: 'url_launcher would hand it to the app again');
    });

    test('anything else is dropped: another site, http, www, a port, the sign-in return', () {
      for (final url in [
        'https://example.com/chapters/bengaluru',
        'https://icr.org.in.example.com/chapters/bengaluru',
        'https://www.icr.org.in/chapters/bengaluru',
        'http://icr.org.in/chapters/bengaluru',
        'https://icr.org.in:8443/chapters/bengaluru',
        'in.org.icr://auth?code=abc',
        'mailto:asha.rao@example.com',
      ]) {
        expect(appLinkTarget(Uri.parse(url), site: 'https://icr.org.in'), isNull, reason: url);
      }
    });

    test('the host a build claims: its own site’s when that site can be verified, else production’s', () {
      expect(appLinkHostFor('https://dev.icr.org.in'), 'dev.icr.org.in');
      expect(appLinkHostFor('https://icr.org.in'), 'icr.org.in');
      expect(appLinkHostFor('https://ICR.org.in/'), 'icr.org.in');
      expect(appLinkHostFor('https://staging.example.com'), 'icr.org.in');
      expect(appLinkHostFor('https://www.icr.org.in'), 'icr.org.in');
    });

    test('the phone hands over the launch link once, and the intake keeps only its own site', () async {
      waiting = ['https://example.com/jobs/1', page('/jobs/42')];
      final links = IncomingLinks();
      final opened = <Uri>[];
      links.attach((uri) async => opened.add(uri));
      await links.start();
      expect(opened, [AppConfig.sitePage('/jobs/42')]);
      expect(waiting, isEmpty, reason: 'the phone forgets what it handed over');

      await fromPhone('https://www.icr.org.in/jobs/7');
      await fromPhone(page('/groups/fm-leaders'));
      expect(opened.last, AppConfig.sitePage('/groups/fm-leaders'));
      expect(opened, hasLength(2));
      expect(browser, isEmpty);
    });

    test('off Android (no phone side) starting takes nothing and does not fail', () async {
      messenger.setMockMethodCallHandler(channel, null);
      final links = IncomingLinks();
      await links.start();
      expect(links.pending, isNull);
    });
  });

  group('when a link opens', () {
    test('signed out it waits, the latest one only, and opens once the signed-in app is there', () async {
      waiting = [page('/chapters/bengaluru')];
      final links = IncomingLinks();
      await links.start();
      expect(links.pending, AppConfig.sitePage('/chapters/bengaluru'));
      expect(links.waiting.value, AppConfig.sitePage('/chapters/bengaluru'));
      await fromPhone(page('/councils/workplace'));
      expect(links.pending, AppConfig.sitePage('/councils/workplace'));

      final opened = <Uri>[];
      links.attach((uri) async => opened.add(uri));
      expect(opened, [AppConfig.sitePage('/councils/workplace')]);
      expect(links.pending, isNull);
      expect(links.waiting.value, isNull);
    });

    test('the same link handed over twice in one burst opens once', () async {
      var now = DateTime(2026, 12, 15, 11);
      waiting = [page('/chapters/bengaluru')];
      final links = IncomingLinks(clock: () => now);
      final opened = <Uri>[];
      links.attach((uri) async => opened.add(uri));
      await links.start();
      await fromPhone(page('/chapters/bengaluru'));
      expect(opened, hasLength(1));

      // Twice while it waits for the sign-in is one link too.
      final later = IncomingLinks(clock: () => now);
      later.receive(page('/jobs/42'));
      later.receive(page('/jobs/42'));
      final second = <Uri>[];
      later.attach((uri) async => second.add(uri));
      expect(second, hasLength(1));
    });

    test('tapped again a second later (open, Back, tap the same link) it opens again', () async {
      var now = DateTime(2026, 12, 15, 11);
      final links = IncomingLinks(clock: () => now);
      final opened = <Uri>[];
      links.attach((uri) async => opened.add(uri));
      links.receive(page('/chapters/bengaluru'));
      now = now.add(const Duration(seconds: 1));
      links.receive(page('/chapters/bengaluru'));
      expect(opened, hasLength(2), reason: 'the phone hands each tap over once; a re-tap is a new visit');
    });

    test('signed out again, a link waits for the next sign-in', () async {
      final links = IncomingLinks();
      final opened = <Uri>[];
      Future<void> open(Uri uri) async => opened.add(uri);
      links.attach(open);
      links.detach(open);
      links.signedOut();
      links.receive(page('/events/fm-summit'));
      expect(opened, isEmpty);
      links.attach(open);
      expect(opened, [AppConfig.sitePage('/events/fm-summit')]);
    });

    test('handed to the browser from the sign-in screen, a waiting link is gone', () async {
      final links = IncomingLinks();
      links.receive(page('/learning/verify/ICR-2026-0042'));
      expect(await links.browse(links.pending!), isTrue);
      expect(browsed, [page('/learning/verify/ICR-2026-0042')]);
      expect(links.pending, isNull);
      expect(browser, isEmpty);
    });
  });

  group('what a link opens', () {
    /// The app as a link finds it: [home] under the host, on the app's one navigator.
    Future<IncomingLinks> pumpApp(WidgetTester tester, {Widget home = const Text('Home')}) async {
      final links = IncomingLinks();
      await tester.pumpWidget(
        MaterialApp(
          home: IncomingLinkHost(
            links: links,
            child: Scaffold(body: home),
          ),
        ),
      );
      await links.start();
      return links;
    }

    testWidgets('a page the app draws opens through the site routes, over Home, and Back leaves it for Home', (
      tester,
    ) async {
      final asked = <Uri>[];
      SiteRoutes.resolver = (uri) {
        asked.add(uri);
        if (uri.path != '/chapters/bengaluru') return null;
        return (ctx) => Navigator.of(ctx).push(MaterialPageRoute<void>(builder: (_) => const Text('Bengaluru page')));
      };
      SiteRoutes.webView = (ctx, uri) async => fail('the web view opened $uri');
      await pumpApp(tester);
      await fromPhone(page('/chapters/bengaluru?tab=members'));
      await tester.pumpAndSettle();

      expect(asked, [AppConfig.sitePage('/chapters/bengaluru?tab=members')]);
      expect(find.text('Bengaluru page'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Home'), findsOneWidget);
      expect(browser, isEmpty);
    });

    testWidgets('a page with no screen of its own opens the web view, never the browser', (tester) async {
      final web = <Uri>[];
      SiteRoutes.resolver = (_) => null;
      SiteRoutes.webView = (ctx, uri) async {
        web.add(uri);
        await Navigator.of(ctx).push(MaterialPageRoute<void>(builder: (_) => const Text('Web view')));
      };
      await pumpApp(tester);
      await fromPhone(page('/chapters/apply'));
      await tester.pumpAndSettle();

      expect(web, [AppConfig.sitePage('/chapters/apply')]);
      expect(find.text('Web view'), findsOneWidget);
      expect(browser, isEmpty);
    });

    testWidgets('the website’s own pages under an event’s or a group session’s address open what the app’s router '
        'names for them, never a record named "icr" or "new"', (tester) async {
      final native = <String>[];
      final web = <Uri>[];
      // The app's own router (`inAppSiteRoute`), noting what it would open as the app's screen without opening it.
      SiteRoutes.resolver = (uri) {
        final open = inAppSiteRoute(uri, viewer: DemoFeedRepository.me);
        return open == null ? null : (ctx) async => native.add(uri.path);
      };
      SiteRoutes.webView = (ctx, uri) async => web.add(uri);
      await pumpApp(tester);
      for (final path in [
        '/events/icr',
        '/events/partners',
        '/events/mine',
        '/mentorship/groups/new',
        '/events/fm-summit',
      ]) {
        await fromPhone(page(path));
        await tester.pumpAndSettle();
      }

      expect(web.map((u) => u.path), [
        '/events/icr',
        '/events/partners',
        '/events/mine',
      ], reason: 'the website’s lists of events, which the app’s events board does not have');
      expect(native, [
        '/mentorship/groups/new',
        '/events/fm-summit',
      ], reason: 'the app’s group-session composer, and a real event still opens the app’s own event');
      expect(browser, isEmpty);
    });

    testWidgets('a page the app must not show (a payment, a file) goes to the browser by name, never url_launcher', (
      tester,
    ) async {
      SiteRoutes.resolver = (_) => null;
      SiteRoutes.webView = (ctx, uri) async => fail('the web view opened $uri');
      await pumpApp(tester);
      await fromPhone(page('/payments/status?txn=1'));
      await fromPhone(page('/documents/fm-handbook.pdf'));
      await tester.pumpAndSettle();

      expect(find.text('Home'), findsOneWidget);
      expect(browsed, [page('/payments/status?txn=1'), page('/documents/fm-handbook.pdf')]);
      expect(browser, isEmpty, reason: 'url_launcher would hand it to the app again');
    });

    /// As `_SessionGate` in lib/app.dart: the sign-in screen (which tells the intake it is signed out), or the
    /// signed-in app inside the host, keyed on [company] as the real one is.
    Widget gate(
      IncomingLinks links,
      ValueNotifier<bool> signedIn, {
      GlobalKey<NavigatorState>? navigator,
      String? company,
    }) => MaterialApp(
      navigatorKey: navigator,
      home: ValueListenableBuilder<bool>(
        valueListenable: signedIn,
        builder: (context, inside, _) {
          if (!inside) links.signedOut();
          return inside
              ? IncomingLinkHost(
                  key: ValueKey('links-$company'),
                  links: links,
                  child: const Scaffold(body: Text('Home')),
                )
              : const Scaffold(body: Text('Sign in'));
        },
      ),
    );

    /// `/jobs/<n>` as the page "Job <n>".
    SiteRouteOpener? jobs(Uri uri) => uri.pathSegments.length == 2 && uri.pathSegments.first == 'jobs'
        ? (ctx) => Navigator.of(ctx).push(MaterialPageRoute<void>(builder: (_) => Text('Job ${uri.pathSegments[1]}')))
        : null;

    testWidgets('signed out the link waits; once signed in it opens over Home', (tester) async {
      final signedIn = ValueNotifier(false);
      addTearDown(signedIn.dispose);
      SiteRoutes.resolver = jobs;
      final links = IncomingLinks();
      await tester.pumpWidget(gate(links, signedIn));
      waiting = [page('/jobs/42')];
      await links.start();
      await tester.pumpAndSettle();
      expect(find.text('Sign in'), findsOneWidget);
      expect(find.text('Job 42'), findsNothing);

      signedIn.value = true;
      await tester.pumpAndSettle();
      expect(find.text('Job 42'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Home'), findsOneWidget);
      expect(browser, isEmpty);
    });

    testWidgets('signed in by sign-up with its last step still on screen, the link waits for the step to close', (
      tester,
    ) async {
      final signedIn = ValueNotifier(false);
      addTearDown(signedIn.dispose);
      final navigator = GlobalKey<NavigatorState>();
      final opened = <Uri>[];
      SiteRoutes.resolver = (uri) {
        if (uri.path != '/jobs/42') return null;
        return (ctx) async {
          opened.add(uri);
          // A tab-level link goes back to the shell first (`AppShell.goToTab`), which would take the step away.
          Navigator.of(ctx).popUntil((route) => route.isFirst);
          await Navigator.of(ctx).push(MaterialPageRoute<void>(builder: (_) => const Text('Job 42')));
        };
      };
      final links = IncomingLinks();
      await tester.pumpWidget(gate(links, signedIn, navigator: navigator));
      waiting = [page('/jobs/42')];
      await links.start();
      // Join, then About You: the account is made and signed in there, with Your Work still to ask.
      unawaited(navigator.currentState!.push(MaterialPageRoute<void>(builder: (_) => const Text('Your Work'))));
      await tester.pumpAndSettle();
      signedIn.value = true;
      await tester.pumpAndSettle();
      expect(find.text('Your Work'), findsOneWidget, reason: 'the last sign-up step is still asked');
      expect(opened, isEmpty);
      expect(links.pending, AppConfig.sitePage('/jobs/42'));

      navigator.currentState!.pop();
      await tester.pumpAndSettle();
      expect(find.text('Job 42'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Home'), findsOneWidget);
    });

    testWidgets('once the app has been up, a link that comes while a page is open opens over it at once', (
      tester,
    ) async {
      final signedIn = ValueNotifier(true);
      addTearDown(signedIn.dispose);
      final navigator = GlobalKey<NavigatorState>();
      SiteRoutes.resolver = jobs;
      final links = IncomingLinks();
      await tester.pumpWidget(gate(links, signedIn, navigator: navigator, company: 'c1'));
      await links.start();
      unawaited(navigator.currentState!.push(MaterialPageRoute<void>(builder: (_) => const Text('My Companies'))));
      await tester.pumpAndSettle();
      await fromPhone(page('/jobs/42'));
      await tester.pumpAndSettle();
      expect(find.text('Job 42'), findsOneWidget);

      // Switching company there builds the app again (a new host): a link still opens at once.
      navigator.currentState!.pop();
      await tester.pumpAndSettle();
      expect(find.text('My Companies'), findsOneWidget);
      await tester.pumpWidget(gate(links, signedIn, navigator: navigator, company: 'c2'));
      await tester.pumpAndSettle();
      await fromPhone(page('/jobs/43'));
      await tester.pumpAndSettle();
      expect(find.text('Job 43'), findsOneWidget);
    });
  });

  group('signed out, a waiting page', () {
    testWidgets('the sign-in screen says it opens after the sign-in, and offers the browser', (tester) async {
      final links = IncomingLinks();
      await tester.pumpWidget(
        MaterialApp(
          home: IncomingLinkNotice(
            links: links,
            child: const Scaffold(body: TextField(key: ValueKey('email'))),
          ),
        ),
      );
      expect(find.text('Sign in to open this page.'), findsNothing);
      await tester.enterText(find.byKey(const ValueKey('email')), 'asha.rao@example.com');

      links.receive(page('/learning/verify/ICR-2026-0042'));
      await tester.pumpAndSettle();
      expect(find.text('Sign in to open this page.'), findsOneWidget);
      expect(find.text('asha.rao@example.com'), findsOneWidget, reason: 'what was typed stays');

      await tester.tap(find.text('Open in Browser'));
      await tester.pumpAndSettle();
      expect(browsed, [page('/learning/verify/ICR-2026-0042')]);
      expect(links.pending, isNull);
      expect(find.text('Sign in to open this page.'), findsNothing);
      expect(find.text('asha.rao@example.com'), findsOneWidget);
      expect(browser, isEmpty, reason: 'url_launcher would hand it to the app again');
    });
  });

  group('a chapter link, for a member of the chapter', () {
    // The app's own fonts, as on a phone: the test font draws the bottom bar's words too wide for it.
    setUpAll(loadAppFonts);

    const detail = {
      'id': 'c1',
      'name': 'ICR Bengaluru Chapter',
      'slug': 'bengaluru',
      'city': 'Bengaluru',
      'country': 'India',
      'region': 'Karnataka',
      'description': 'The chapter for Bengaluru.',
      'stats': {'memberCount': 9, 'leadershipCount': 1, 'upcomingEventCount': 0, 'pastEventCount': 0},
    };

    /// Opens the build's `/chapters/bengaluru` as a link from outside, through the app's own routes, with
    /// the API saying the member holds [role] in it (none: not a member).
    Future<void> openChapterLink(WidgetTester tester, {String? role}) async {
      tester.view.physicalSize = const Size(822, 1828);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      final api = TableApi({
        'GET /chapters/bengaluru': (_) => detail,
        'GET /chapters/memberships/mine': (_) => [
          if (role != null)
            {
              'chapterId': 'c1',
              'role': role,
              'joinedAt': '2026-10-23T02:54:32.790Z',
              'chapter': {'id': 'c1', 'name': 'ICR Bengaluru Chapter', 'slug': 'bengaluru', 'city': 'Bengaluru'},
            },
        ],
        'GET /events/rsvps/mine': (_) => const [],
      });
      final links = IncomingLinks();
      late BuildContext shell;
      await tester.pumpWidget(
        Provider<ApiClient>.value(
          value: api.client(),
          child: MaterialApp(
            theme: buildAppTheme(),
            home: IncomingLinkHost(
              links: links,
              child: Builder(
                builder: (ctx) {
                  shell = ctx;
                  return const Scaffold(body: Text('Home'));
                },
              ),
            ),
          ),
        ),
      );
      SiteRoutes.resolver = (uri) => inAppSiteRoute(uri, viewer: DemoFeedRepository.me, shell: shell);
      SiteRoutes.webView = (ctx, uri) async => fail('the web view opened $uri');
      waiting = [page('/chapters/bengaluru')];
      await links.start();
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 120));
      }
      expect(find.byType(ChapterScreen), findsOneWidget, reason: 'the app’s own chapter page, not the website');
      expect(api.calls, contains('GET /chapters/memberships/mine'));
      expect(browser, isEmpty);
    }

    Future<void> close(WidgetTester tester) async {
      await tester.pumpWidget(const SizedBox());
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 120));
      }
    }

    testWidgets('a member’s chapter reads as theirs: Joined and Leave, no Join Chapter', (tester) async {
      await openChapterLink(tester, role: 'MEMBER');
      expect(find.text('ICR Bengaluru Chapter'), findsWidgets);
      expect(find.text('Joined'), findsOneWidget);
      expect(find.text('Leave'), findsOneWidget);
      expect(find.text('Join Chapter'), findsNothing);
      await close(tester);
    });

    testWidgets('its lead reads Chapter Lead, with no Leave and no Join Chapter', (tester) async {
      await openChapterLink(tester, role: 'LEAD');
      expect(find.text('Chapter Lead'), findsOneWidget);
      expect(find.text('Leave'), findsNothing);
      expect(find.text('Join Chapter'), findsNothing);
      await close(tester);
    });

    testWidgets('someone who is not a member is offered Join Chapter', (tester) async {
      await openChapterLink(tester);
      expect(find.text('Join Chapter'), findsOneWidget);
      expect(find.text('Joined'), findsNothing);
      await close(tester);
    });
  });

  group('AndroidManifest.xml', () {
    XmlElement activity(String name) => manifest.findAllElements('activity').firstWhere((a) => attr(a, 'name') == name);
    bool views(XmlElement f) => f.findElements('action').any((a) => attr(a, 'name') == 'android.intent.action.VIEW');
    final main = activity('.MainActivity');
    final link = activity('.LinkActivity');
    final filter = link.findElements('intent-filter').singleWhere(views);
    final data = filter.findElements('data').toList();

    test('a link activity of its own claims https pages of the build’s site, verified, as a browser link', () {
      expect(attr(filter, 'autoVerify'), 'true');
      expect(filter.findElements('category').map((c) => attr(c, 'name')).toSet(), {
        'android.intent.category.DEFAULT',
        'android.intent.category.BROWSABLE',
      });
      expect({for (final d in data) ?attr(d, 'scheme')}, {'https'});
      // One host, the build's own (B-R1, B-R3): a dev build never takes production's links, and a production build's
      // verification never hangs on dev's assetlinks.json (Android 6–11 verify every claimed host or none).
      expect({for (final d in data) ?attr(d, 'host')}, {r'${appLinkHost}'});
      expect(prefixes, isNotEmpty);
    });

    test('the host follows the build: build.gradle.kts reads the same --dart-define values AppConfig does', () {
      final gradle = File('android/app/build.gradle.kts').readAsStringSync();
      expect(gradle, contains('manifestPlaceholders["appLinkHost"]'));
      expect(gradle, contains('"SITE_URL"'));
      expect(gradle, contains('"API_BASE_URL"'));
      final known = RegExp(r'val appLinkHosts = setOf\(([^)]*)\)').firstMatch(gradle);
      expect(known, isNotNull, reason: 'build.gradle.kts names the hosts that can be verified');
      expect(RegExp(r'"([^"]+)"').allMatches(known!.group(1)!).map((m) => m.group(1)).toSet(), appLinkHosts);
    });

    test(
      'MainActivity takes no web link itself: a link sent without NEW_TASK would start a second copy of the app',
      () {
        expect(main.findElements('intent-filter').where(views), isEmpty);
        expect(attr(link, 'exported'), 'true');
        expect(attr(link, 'noHistory'), 'true');
        expect(attr(link, 'excludeFromRecents'), 'true');
        expect(attr(link, 'taskAffinity'), '');
        expect(attr(link, 'theme'), '@android:style/Theme.NoDisplay');
        final kotlin = File('android/app/src/main/kotlin/org/icr/icr_mobile/LinkActivity.kt').readAsStringSync();
        for (final flag in ['FLAG_ACTIVITY_NEW_TASK', 'FLAG_ACTIVITY_CLEAR_TOP', 'FLAG_ACTIVITY_SINGLE_TOP']) {
          expect(kotlin, contains(flag), reason: 'the page reaches the one MainActivity in the app’s own task');
        }
      },
    );

    test('Flutter’s own deep linking is off: it would push the path as a route the app does not have', () {
      final flag = main.findElements('meta-data').singleWhere((m) => attr(m, 'name') == 'flutter_deeplinking_enabled');
      expect(attr(flag, 'value'), 'false');
    });

    test('only path prefixes, never the whole site, /auth or a page the phone must keep', () {
      for (final d in data) {
        for (final other in const ['path', 'pathPattern', 'pathAdvancedPattern', 'pathSuffix']) {
          expect(attr(d, other), isNull, reason: 'only pathPrefix, never android:$other');
        }
      }
      for (final p in prefixes) {
        expect(p.startsWith('/') && p.length > 1, isTrue, reason: '$p is a page, not the site');
        for (final kept in const ['/auth', '/api', '/uploads', '/payments', '/pricing', '/meet', '/.well-known']) {
          expect(p.startsWith(kept) || kept.startsWith(p), isFalse, reason: '$p must not claim $kept');
        }
        expect(SitePolicy.staysExternal(AppConfig.sitePage(p)), isFalse, reason: p);
      }
      // The sign-in return stays the CallbackActivity's alone.
      expect(prefixes.where('/auth/callback'.startsWith), isEmpty);
      final callback = activity('com.linusu.flutter_web_auth_2.CallbackActivity');
      expect(callback.findAllElements('data').map((d) => attr(d, 'pathPrefix')).whereType<String>(), [
        '/auth/callback',
      ]);
    });

    testWidgets('every path prefix is a page the app draws itself, so the list cannot drift from the router', (
      tester,
    ) async {
      await tester.pumpWidget(const SizedBox());
      final shell = tester.element(find.byType(SizedBox));
      for (final p in prefixes) {
        // A prefix ending in `/` stands for the records under it (`/members/<id>`).
        final page = AppConfig.sitePage(p.endsWith('/') ? '${p}asha-rao' : p);
        expect(
          inAppSiteRoute(page, viewer: DemoFeedRepository.me, shell: shell),
          isNotNull,
          reason: '$page',
        );
      }
    });
  });

  group('the website’s own pages under a claimed prefix', () {
    /// Every page of the website without a record's id in its address, under a prefix the app claims: irc-portal
    /// `origin/main`, 15 Dec 2026 (`git ls-tree -r --name-only origin/main -- frontend/src/app`, the `page.tsx`
    /// folders, route groups dropped). Refresh it when the website adds a page under one of them.
    const websitePages = [
      '/account/companies',
      '/account/companies/new',
      '/become-a-mentor',
      '/blogs',
      '/career',
      '/career/alerts',
      '/career/applications',
      '/career/invitations',
      '/career/plans',
      '/career/saved',
      '/categories',
      '/chapters',
      '/chapters/apply',
      '/community',
      '/community/new',
      '/companies',
      '/company',
      '/contact',
      '/councils',
      '/councils/propose',
      '/dashboard',
      '/documents',
      '/events',
      '/events/icr',
      '/events/mine',
      '/events/partners',
      '/get-involved',
      '/groups',
      '/jobs',
      '/learning',
      '/learning/assessment',
      '/learning/attempts',
      '/learning/calendar',
      '/learning/certificates',
      '/learning/courses',
      '/learning/enrolling',
      '/learning/flash-cards',
      '/learning/formulas',
      '/learning/mock-tests',
      '/learning/partners',
      '/learning/partners/apply',
      '/learning/professional-development',
      '/learning/teaching',
      '/learning/verify',
      '/manage/bids',
      '/manage/certifications',
      '/manage/interviews',
      '/manage/jobs',
      '/manage/jobs/new',
      '/manage/products',
      '/manage/projects',
      '/manage/requirements',
      '/manage/services',
      '/manage/team',
      '/membership',
      '/membership/benefits',
      '/membership/credits',
      '/membership/history',
      '/mentorship',
      '/mentorship/become-a-mentor',
      '/mentorship/certificates',
      '/mentorship/cpd',
      '/mentorship/groups',
      '/mentorship/groups/new',
      '/mentorship/mentor',
      '/mentorship/mentor/mentoring/new',
      '/mentorship/mentor/programmes/new',
      '/mentorship/mentors',
      '/mentorship/my',
      '/mentorship/my/sessions',
      '/mentorship/programmes',
      '/messaging',
      '/network',
      '/notifications',
      '/products',
      '/profile',
      '/refer',
      '/refer/credits',
      '/reviews',
      '/rfq',
      '/rfq/new',
      '/support',
      '/talent',
      '/timeline',
      '/timeline/article',
      '/timeline/article/mine',
      '/vendors',
      '/vendors/mine',
      '/vendors/new',
    ];

    /// Pages that sit where the router reads a record's id but that it names itself, ahead of the record (read in
    /// `lib/app_screens.dart` and `lib/app_site_pages.dart`, 15 Dec 2026; the group-session composer 17 Dec 2026).
    const namedByTheRouter = {
      '/community/new', // the forum's composer
      '/manage/jobs/new', // the job composer
      '/mentorship/groups/new', // the group-session composer
      '/mentorship/mentor/programmes/new', // a new cohort
      '/mentorship/my/sessions', // My Mentoring on Mentoring Sessions
      '/rfq/new', // the requirement form
      '/vendors/mine', // the company workspace
      '/vendors/new', // the company workspace
    };

    testWidgets('a page where the router reads a record’s id is named by the router or left to the web view, never '
        'opened as a record', (tester) async {
      await tester.pumpWidget(const SizedBox());
      final shell = tester.element(find.byType(SizedBox));
      bool native(String path) =>
          inAppSiteRoute(AppConfig.sitePage(path), viewer: DemoFeedRepository.me, shell: shell) != null;
      final claimed = [
        for (final p in websitePages)
          if (prefixes.any(p.startsWith)) p,
      ];
      expect(claimed, isNotEmpty);
      final readAsRecords = <String>{};
      for (final p in claimed) {
        final parts = p.split('/');
        // A made-up record in the same place: when the router opens it, the router reads that segment as an id.
        final record = [...parts.take(parts.length - 1), 'zz-record-7f3'].join('/');
        // A page the router leaves alone while it opens the record beside it (`/chapters/apply`, `/events/mine`) is
        // named by the router already: it opens the web view.
        if (native(p) && native(record)) readAsRecords.add(p);
      }
      for (final p in readAsRecords) {
        expect(
          namedByTheRouter,
          contains(p),
          reason:
              '$p sits where the router reads a record’s id: the router must name it (namedByTheRouter here) or leave '
              'it to the web view, as `/events/mine` (`_inAppRecord` in lib/app_screens.dart)',
        );
      }
      expect(
        readAsRecords,
        containsAll(namedByTheRouter),
        reason: 'each entry still sits where the router reads an id',
      );
      for (final p in ['/events/icr', '/events/partners', '/events/mine']) {
        expect(native(p), isFalse, reason: '$p is the website’s list, for the web view');
        expect(native(p.replaceFirst(RegExp(r'[^/]+$'), 'zz-record-7f3')), isTrue, reason: 'an event beside $p');
      }
    });
  });
}
