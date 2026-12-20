import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/api/api_client.dart';
import 'package:icr_mobile/core/api/api_error.dart';
import 'package:icr_mobile/core/auth/auth_controller.dart';
import 'package:icr_mobile/core/theme/app_theme.dart';
import 'package:icr_mobile/features/account/account_models.dart';
import 'package:icr_mobile/features/account/account_repository.dart';
import 'package:icr_mobile/features/account/companies/my_companies_screen.dart';
import 'package:icr_mobile/features/account/demo_account_repository.dart';
import 'package:icr_mobile/features/account/widgets/account_kit.dart' show CoverBand;
import 'package:icr_mobile/features/profile/profile_drawer.dart';
import 'package:icr_mobile/features/profile/profile_drawer_data.dart';
import 'package:icr_mobile/features/shell/app_shell.dart' show AppShell;
import 'package:icr_mobile/features/workspaces/role_workspaces.dart' show accountMenuFor, startDoorsFor, workspacesFor;
import 'package:material_symbols_icons/symbols.dart';
import 'package:provider/provider.dart';

import 'helpers/feed_fixtures.dart';
import 'helpers/fonts.dart';
import 'live/live.dart' show MemoryTokens;

/// Every control of the profile menu, pressed on the real drawer, with only the portal faked
/// (`helpers/feed_fixtures.dart`'s adapter) and the browser's channel listened to. What the portal answers,
/// and a sign-out that really revokes the session, is proved by `test/live/profile_menu_live_test.dart`.
void main() {
  setUpAll(loadAppFonts);

  final launched = <Uri>[];

  setUp(() {
    launched.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/url_launcher'),
      (call) async {
        if (call.method == 'launch') launched.add(Uri.parse((call.arguments as Map)['url'] as String));
        return call.method == 'launch' || call.method == 'canLaunch';
      },
    );
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/url_launcher'),
      null,
    );
  });

  /// The drawer over a page, opened. [api] answers the drawer's reads (the demo member when null).
  Future<({AuthController auth, MemoryTokens tokens})> pumpDrawer(
    WidgetTester tester, {
    FakeForum? api,
    Map<String, WidgetBuilder> screens = const {},
    ProfileDrawerData? seed,
    AccountRepository? companies,
    void Function(BuildContext, String)? onOpenCompany,
    bool withApiClient = false,
    MyCompanies? cachedCompanies,
  }) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);

    final tokens = MemoryTokens()
      ..access = 'access'
      ..refresh = 'refresh';
    // The session's own client talks to the same fake, so what Sign Out asks of the API can be read back.
    final authApi = ApiClient(tokens: tokens, baseUrl: 'http://api.test/api/v1')
      ..dio.httpClientAdapter = api ?? FakeForum({});
    final auth = AuthController(api: authApi, tokens: tokens);
    final controller = api == null
        ? ProfileDrawerController.demo()
        : ProfileDrawerController.live(
            api: clientOn(api),
            userId: 'me',
            seed: seed ?? const ProfileDrawerData(name: 'Bharat Buyer', verified: true),
          );
    controller.cachedCompanies = cachedCompanies;
    if (api != null) await tester.runAsync(controller.refresh);
    final scaffold = GlobalKey<ScaffoldState>();
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: auth),
          ChangeNotifierProvider.value(value: controller),
          if (withApiClient) Provider<ApiClient>.value(value: authApi),
        ],
        child: MaterialApp(
          theme: buildAppTheme(),
          home: Scaffold(
            key: scaffold,
            drawer: ProfileDrawer(screens: screens, companiesRepository: companies, onOpenCompany: onOpenCompany),
            body: const Center(child: Text('the page')),
          ),
        ),
      ),
    );
    scaffold.currentState!.openDrawer();
    await tester.pumpAndSettle();
    return (auth: auth, tokens: tokens);
  }

  Future<void> tapRow(WidgetTester tester, String label) async {
    await tester.tap(find.text(label));
    await tester.pumpAndSettle();
  }

  group('the rows', () {
    testWidgets('a row the app has a screen for opens it, and the others still open the website', (tester) async {
      await pumpDrawer(tester, screens: {'/councils': (_) => const Scaffold(body: Text('the councils screen'))});
      expect(find.text('Working Councils'), findsOneWidget);

      await tapRow(tester, 'Working Councils');
      expect(find.text('the councils screen'), findsOneWidget);
      expect(launched, isEmpty);
    });

    testWidgets('there is no View Full Profile button; the photo and the name open the app\'s own profile screen', (
      tester,
    ) async {
      // A signed-in member's profile path is the website's `/members/<slug>`; the app maps only `/profile`.
      await pumpDrawer(tester, screens: {'/profile': (_) => const Scaffold(body: Text('my profile screen'))});
      expect(find.text('View Full Profile'), findsNothing);
      expect(find.bySemanticsLabel(RegExp('Open your profile')), findsOneWidget);

      await tester.tap(find.text('Nikhil Majjagi'));
      await tester.pumpAndSettle();
      expect(find.text('my profile screen'), findsOneWidget);
      expect(launched, isEmpty);
      expect(find.byType(ProfileDrawer), findsNothing, reason: 'the menu closes behind it');
    });

    // The place line's connections are a link to My Network's Connections (NETWORK.md D16,
    // `my_network_wiring_test.dart`); its place, at the start of the line, opens the profile with the rest.
    for (final text in ['Lead Operations Manager at TechCorp', 'Bengaluru, Karnataka · 500+ Connections']) {
      testWidgets('the line "$text" under the name opens the profile too', (tester) async {
        await pumpDrawer(tester, screens: {'/profile': (_) => const Scaffold(body: Text('my profile screen'))});
        await tester.tapAt(tester.getTopLeft(find.text(text)) + const Offset(12, 6));
        await tester.pumpAndSettle();
        expect(find.text('my profile screen'), findsOneWidget);
        expect(find.byType(ProfileDrawer), findsNothing);
      });
    }

    testWidgets('the photo opens the profile too', (tester) async {
      await pumpDrawer(tester, screens: {'/profile': (_) => const Scaffold(body: Text('my profile screen'))});
      // The oval the avatar is clipped to.
      await tester.tap(find.byType(ClipOval).first);
      await tester.pumpAndSettle();
      expect(find.text('my profile screen'), findsOneWidget);
      expect(find.byType(ProfileDrawer), findsNothing);
    });

    testWidgets('the two counts under the name are plain: they do not open anything', (tester) async {
      await pumpDrawer(tester, screens: {'/profile': (_) => const Scaffold(body: Text('my profile screen'))});
      await tester.tap(find.text('Profile Views'));
      await tester.pumpAndSettle();
      expect(find.text('my profile screen'), findsNothing);
      expect(find.byType(ProfileDrawer), findsOneWidget);
    });

    testWidgets('each row opens its page on the website and the menu closes behind it', (tester) async {
      const rows = {
        'Chapters': '/chapters',
        'Working Councils': '/councils',
        'Get Involved & Volunteer': '/get-involved',
        'Saved Jobs': '/career/saved',
        // Everything posted on ICR, not only the member's own (owner, 3 Nov 2026).
        'Requirements': '/rfq',
        "Enquiries and RFQ's": '/manage/bids',
        'Certificates & Badges': '/learning/certificates',
        'Settings': '/profile?tab=security',
        'Nikhil Majjagi': '/members/nikhil-majjagi',
      };
      for (final entry in rows.entries) {
        launched.clear();
        await pumpDrawer(tester);
        await tapRow(tester, entry.key);
        expect(launched.single.toString(), 'https://icr.org.in${entry.value}', reason: entry.key);
        expect(find.byType(ProfileDrawer), findsNothing, reason: '${entry.key} closes the menu');
        expect(find.text('the page'), findsOneWidget);
      }
    });

    testWidgets('Back closes the menu and nothing else happens', (tester) async {
      await pumpDrawer(tester);
      expect(find.byType(ProfileDrawer), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(ProfileDrawer), findsNothing);
      expect(find.text('the page'), findsOneWidget);
      expect(launched, isEmpty);
    });

    testWidgets('Sign Out ends the session: the saved tokens go and the API is told to revoke the refresh token', (
      tester,
    ) async {
      final api = FakeForum({
        ..._memberRoutes(),
        'POST /auth/logout': (_) => {'success': true},
      });
      final session = await pumpDrawer(tester, api: api);

      await tester.tap(find.text('Sign Out'));
      await tester.pumpAndSettle();
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
      await tester.pumpAndSettle();

      expect(session.auth.status, SessionStatus.signedOut);
      expect(await session.tokens.refreshToken(), isNull);
      expect(await session.tokens.accessToken(), isNull);
      expect(find.byType(ProfileDrawer), findsNothing, reason: 'the menu closes first');
      // The API is asked to revoke exactly the token that was saved; that it does is proved live.
      expect(api.to('POST', '/auth/logout').single.data, {'refreshToken': 'refresh'});
    });
  });

  group('what the menu shows', () {
    testWidgets('the member\'s lines are the API\'s, worded as the design words them', (tester) async {
      await pumpDrawer(tester, api: FakeForum(_memberRoutes()));
      expect(find.text('Bharat Buyer'), findsOneWidget);
      expect(find.text('Lead Operations Manager at TechCorp'), findsOneWidget);
      // The connections are My Network's count (its summary, NETWORK.md D16), never the follows the member read gives.
      expect(find.text('Bengaluru, Karnataka'), findsOneWidget);
      expect(find.textContaining('Connections'), findsNothing);
      expect(find.text('42'), findsOneWidget);
      expect(find.text('Profile Views'), findsOneWidget);
      expect(find.text('1,204'), findsOneWidget);
      expect(find.text('Post Impressions'), findsOneWidget);
      // The chapters by their cities, the first one's code, the first council and how many more, the CPD.
      expect(find.text('Bengaluru, Pune, New Jersey'), findsOneWidget);
      expect(find.text('BLR'), findsOneWidget);
      expect(find.text('Sustainability, ESG & Net-Zero +2'), findsOneWidget);
      expect(find.text('+12 CPD'), findsOneWidget);
      // With the design's own pill the title fits as it is: it is not scaled down (at the app's 14 sp the
      // text is a quarter of a pixel wider than its box, a scale of 0.998, which is no scaling a reader sees).
      final title = find.text('Get Involved & Volunteer');
      expect(title, findsOneWidget);
      final box = tester.getSize(find.ancestor(of: title, matching: find.byType(FittedBox))).width;
      expect(tester.getSize(title).width, closeTo(box, box * 0.02));
    });

    testWidgets('a member with nothing yet reads the design\'s own words and dashes, never zeros that mislead', (
      tester,
    ) async {
      await pumpDrawer(tester, api: FakeForum({}));
      // Every read failed: no headline, no line under the name, a dash for each count, the design's words.
      expect(find.text('Bharat Buyer'), findsOneWidget);
      expect(find.text('—'), findsNWidgets(2));
      expect(find.text('Bengaluru, Mumbai, Delhi & more'), findsOneWidget);
      expect(find.text('Sustainability, ESG & Smart PropTech'), findsOneWidget);
      expect(find.textContaining('CPD'), findsOneWidget, reason: 'only the row\'s own "Earn certified CPD credits"');
    });

    // Device, 8 Dec 2026: with no place saved, "📍 6 Connections" read as a place. The pin leads a place (design 01:
    // "Pune, Maharashtra · 312 Connections"), and the count alone stands without it, in line with the name.
    testWidgets('the pin leads a place only: with no place saved, the connections stand alone', (tester) async {
      await pumpDrawer(
        tester,
        api: FakeForum({}),
        seed: const ProfileDrawerData(name: 'Pooja Professional', connections: 6),
      );
      expect(find.text('6 Connections'), findsOneWidget);
      expect(find.byIcon(Symbols.location_on), findsNothing);
      final name = tester.getTopLeft(find.text('Pooja Professional')).dx;
      expect(tester.getTopLeft(find.text('6 Connections')).dx, name, reason: 'in line with the name above it');
    });

    testWidgets('a place keeps its pin, with the connections after it', (tester) async {
      await pumpDrawer(
        tester,
        api: FakeForum({}),
        seed: const ProfileDrawerData(name: 'Pooja Professional', location: 'Pune, Maharashtra', connections: 6),
      );
      expect(find.text('Pune, Maharashtra · 6 Connections'), findsOneWidget);
      expect(find.byIcon(Symbols.location_on), findsOneWidget);
    });

    testWidgets('each read fails on its own: the rest of the menu still fills in', (tester) async {
      final routes = _memberRoutes();
      routes['GET /members/me'] = (_) => (500, '{"message":"down"}');
      routes['GET /mentorship/cpd/summary'] = (_) => (500, '{"message":"down"}');
      await pumpDrawer(tester, api: FakeForum(routes));
      expect(find.text('Lead Operations Manager at TechCorp'), findsOneWidget, reason: 'from the profile read');
      expect(find.text('42'), findsOneWidget);
      expect(find.text('1,204'), findsOneWidget);
      expect(find.textContaining('Connections'), findsNothing);
      expect(find.text('+12 CPD'), findsNothing);
    });

    testWidgets('the banner is the one the person set on their profile: a ready-made cover or their own picture', (
      tester,
    ) async {
      // Owner, 14 Nov 2026: the banner set on the profile showed on the profile only. A ready-made cover's name
      // ("skyline") was read as a web address, so the menu fell back to its default gradient.
      CoverBand.loadArt = false;
      addTearDown(() => CoverBand.loadArt = true);
      FakeForum withCover(Object? cover) {
        final routes = _memberRoutes();
        final profile = routes['GET /users/me/profile']!;
        routes['GET /users/me/profile'] = (o) {
          final body = profile(o) as Map<String, Object?>;
          return {
            ...body,
            'user': {...body['user']! as Map<String, Object?>, 'coverImage': cover},
          };
        };
        return FakeForum(routes);
      }

      Future<String?> coverRead(Object? cover) async {
        final controller = ProfileDrawerController.live(
          api: clientOn(withCover(cover)),
          userId: 'me',
          seed: const ProfileDrawerData(name: 'Bharat Buyer'),
        );
        addTearDown(controller.dispose);
        await tester.runAsync(controller.refresh);
        return controller.data.cover;
      }

      // Drawn: a ready-made cover goes through the profile's own band.
      await pumpDrawer(tester, api: withCover('skyline'));
      expect(tester.widget<CoverBand>(find.byType(CoverBand)).cover, 'skyline');

      // Read (an uploaded picture is fetched from the network, which a test has not): each value as the menu keeps it.
      expect(await coverRead('skyline'), 'skyline');
      expect(await coverRead('/uploads/c0ffee.jpg'), '/uploads/c0ffee.jpg');
      expect(await coverRead(null), isNull, reason: "no banner set: the menu's own default band");
      expect(await coverRead('https://elsewhere.example/a.jpg'), isNull, reason: 'never an outside address');
      expect(await coverRead('sunset'), isNull, reason: 'a cover the site no longer has');
    });

    testWidgets('a wider pill does not cut the row\'s title short', (tester) async {
      final routes = _memberRoutes();
      routes['GET /mentorship/cpd/summary'] = (_) => {'totalHours': 108.5, 'hoursThisYear': 8.5};
      await pumpDrawer(tester, api: FakeForum(routes));
      expect(find.text('+108.5 CPD'), findsOneWidget);
      // The title is whole: laid out at its own width and scaled down to the room it has, not ellipsised.
      final title = find.text('Get Involved & Volunteer');
      expect(title, findsOneWidget);
      final room = tester.getSize(find.ancestor(of: title, matching: find.byType(FittedBox)));
      expect(tester.getSize(title).width, greaterThan(room.width));
      expect(tester.takeException(), isNull);
    });
  });

  group('My companies', () {
    const mine = MyCompany(companyId: 'co-mine', name: 'My Own Co', role: 'COMPANY_ADMIN', active: true);
    const north = MyCompany(companyId: 'co-north', name: 'Northwind Facilities', role: 'PROFESSIONAL');
    const tech = MyCompany(companyId: 'co-tech', name: 'TechCorp', role: 'RECRUITER');
    const globe = MyCompany(companyId: 'co-globe', name: 'Global Infra Solutions', role: 'VENDOR');
    const harbor = MyCompany(companyId: 'co-harbor', name: 'Harbor Soft Services', role: 'BUYER');

    DemoAccountRepository repoWith(List<MyCompany> list) => DemoAccountRepository(
      companies: MyCompanies(personalRole: 'PROFESSIONAL', companies: list),
    );

    testWidgets('three of five, the one acted for first and marked Active, and See all for the rest', (tester) async {
      final repo = repoWith(const [north, tech, globe, harbor, mine]);
      await pumpDrawer(tester, companies: repo);
      expect(find.text('MY COMPANIES'), findsOneWidget);
      // The company being acted for leads the list whatever its place in the API's answer.
      expect(find.text('My Own Co'), findsOneWidget);
      expect(find.text('Northwind Facilities'), findsOneWidget);
      expect(find.text('TechCorp'), findsOneWidget);
      expect(find.text('Global Infra Solutions'), findsNothing);
      expect(find.text('Harbor Soft Services'), findsNothing);
      expect(find.text('Company Admin'), findsOneWidget, reason: 'the role under the name');
      expect(find.text('Professional'), findsOneWidget);
      expect(find.text('Active'), findsOneWidget);
      expect(find.byKey(const ValueKey('drawer-company-active:co-mine')), findsOneWidget);
      expect(find.byKey(const ValueKey('drawer-company-active:co-north')), findsNothing);
      // The first row is the active one.
      expect(
        tester.getTopLeft(find.byKey(const ValueKey('drawer-company:co-mine'))).dy,
        lessThan(tester.getTopLeft(find.byKey(const ValueKey('drawer-company:co-north'))).dy),
      );

      await tester.tap(find.byKey(const ValueKey('drawer-companies-all')));
      await tester.pumpAndSettle();
      expect(find.byType(MyCompaniesScreen), findsOneWidget);
      expect(find.byType(ProfileDrawer), findsNothing, reason: 'the menu closes behind See all');
      expect(find.text('Global Infra Solutions'), findsOneWidget, reason: 'My companies lists them all');
    });

    testWidgets('three or fewer: no See all, and nothing is offered to create', (tester) async {
      await pumpDrawer(tester, companies: repoWith(const [mine, north]));
      expect(find.text('My Own Co'), findsOneWidget);
      expect(find.text('Northwind Facilities'), findsOneWidget);
      expect(find.byKey(const ValueKey('drawer-companies-all')), findsNothing);
      expect(find.byKey(const ValueKey('drawer-company-create')), findsNothing);
    });

    testWidgets('a tap on the company being acted for opens its page, and switches nothing', (tester) async {
      final repo = repoWith(const [north, mine]);
      final opened = <String>[];
      await pumpDrawer(tester, companies: repo, onOpenCompany: (_, id) => opened.add(id));
      await tester.tap(find.byKey(const ValueKey('drawer-company:co-mine')));
      await tester.pumpAndSettle();
      expect(opened, ['co-mine']);
      expect(repo.calls.where((c) => c.startsWith('switchCompany')), isEmpty);
      expect(find.byType(ProfileDrawer), findsNothing);
      expect(launched, isEmpty, reason: 'the page is the app\'s, not the website\'s');
    });

    testWidgets('with no opener the page is the website\'s, through the app\'s own routing', (tester) async {
      await pumpDrawer(tester, companies: repoWith(const [mine]));
      await tester.tap(find.byKey(const ValueKey('drawer-company:co-mine')));
      await tester.pumpAndSettle();
      expect(launched.single.toString(), 'https://icr.org.in/companies/co-mine');
    });

    testWidgets('a tap on another company makes it the one acted for, hands over the fresh session and says so', (
      tester,
    ) async {
      final repo = repoWith(const [mine, north]);
      final opened = <String>[];
      final session = await pumpDrawer(tester, companies: repo, onOpenCompany: (_, id) => opened.add(id));
      final before = await session.tokens.accessToken();

      await tester.tap(find.byKey(const ValueKey('drawer-company:co-north')));
      await tester.pumpAndSettle();

      expect(repo.calls, contains('switchCompany:co-north'));
      expect(await session.tokens.accessToken(), isNot(before), reason: 'the fresh token pair is adopted');
      expect(opened, isEmpty, reason: 'a switch does not also open the page');
      expect(find.byType(ProfileDrawer), findsNothing, reason: 'the menu closes behind it');
      expect(find.text('Now working as Northwind Facilities.'), findsOneWidget);
    });

    testWidgets('a refused switch shows the API\'s sentence and keeps the menu open', (tester) async {
      final repo = repoWith(const [mine, north])
        ..failures['switchCompany'] = ApiError('That company is suspended.', statusCode: 403);
      await pumpDrawer(tester, companies: repo);
      await tester.tap(find.byKey(const ValueKey('drawer-company:co-north')));
      await tester.pumpAndSettle();
      expect(find.text('That company is suspended.'), findsOneWidget);
      expect(find.byType(ProfileDrawer), findsOneWidget);
      expect(find.byKey(const ValueKey('drawer-company-active:co-mine')), findsOneWidget, reason: 'nothing changed');
    });

    testWidgets('with no company there is no block at all: no heading, no "Create a company" row', (tester) async {
      await pumpDrawer(tester, companies: repoWith(const []), withApiClient: true);
      expect(find.text('MY COMPANIES'), findsNothing);
      expect(find.text('Create a Company'), findsNothing);
      expect(find.byKey(const ValueKey('drawer-company-create')), findsNothing);
      expect(find.byKey(const ValueKey('drawer-companies-all')), findsNothing);
      expect(find.text('Chapters'), findsOneWidget, reason: 'the rest of the menu is untouched');
    });

    testWidgets('while it reads, two grey rows; a failed read draws nothing and never an error', (tester) async {
      final gate = Completer<void>();
      final slow = repoWith(const [mine])..gate = gate.future;
      await pumpDrawer(tester, companies: slow);
      expect(find.text('MY COMPANIES'), findsOneWidget, reason: 'the heading and the grey rows wait for the read');
      expect(find.text('My Own Co'), findsNothing);
      gate.complete();
      await tester.pumpAndSettle();
      expect(find.text('My Own Co'), findsOneWidget);

      final failing = repoWith(const [mine])
        ..failures['myCompanies'] = ApiError('The server is busy.', statusCode: 503);
      await pumpDrawer(tester, companies: failing);
      expect(find.text('MY COMPANIES'), findsNothing);
      expect(find.text('The server is busy.'), findsNothing);
      expect(find.text('Chapters'), findsOneWidget, reason: 'the rest of the menu is untouched');
    });

    testWidgets('a menu opened again shows the last list at once, with no grey rows, while it reads it again', (
      tester,
    ) async {
      final gate = Completer<void>();
      final repo = repoWith(const [mine, north])..gate = gate.future;
      await pumpDrawer(
        tester,
        companies: repo,
        cachedCompanies: const MyCompanies(personalRole: 'PROFESSIONAL', companies: [mine, north]),
      );
      // The read is held, yet the rows are there.
      expect(find.text('My Own Co'), findsOneWidget);
      expect(find.text('Northwind Facilities'), findsOneWidget);
      gate.complete();
      await tester.pumpAndSettle();
      expect(find.text('My Own Co'), findsOneWidget);
      expect(repo.count('myCompanies'), 1, reason: 'and it was read again');
    });

    testWidgets('an ICR staff account is personal: no companies block at all', (tester) async {
      final staff = DemoAccountRepository(
        companies: const MyCompanies(personalRole: 'SUPER_ADMIN', canJoinCompanies: false),
      );
      await pumpDrawer(tester, companies: staff);
      expect(find.text('MY COMPANIES'), findsNothing);
      expect(find.text('Create a Company'), findsNothing);
    });

    testWidgets('without an account repository (no API client above the menu) there is no block', (tester) async {
      await pumpDrawer(tester);
      expect(find.text('MY COMPANIES'), findsNothing);
    });

    testWidgets('the menu scrolls at the phone\'s width with large text, with nothing overflowing', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await pumpDrawer(tester, companies: repoWith(const [mine, north, tech, globe]));
      expect(tester.takeException(), isNull);
      await tester.scrollUntilVisible(
        find.text('Certificates & Badges'),
        120,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Certificates & Badges'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('the data', () {
    test('connections read "500+" from five hundred, and the one-connection sentence', () {
      expect(const ProfileDrawerData(name: 'A B', connections: 267).connectionsLabel, '267 Connections');
      expect(const ProfileDrawerData(name: 'A B', connections: 500).connectionsLabel, '500+ Connections');
      expect(const ProfileDrawerData(name: 'A B', connections: 1).connectionsLabel, '1 Connection');
      expect(const ProfileDrawerData(name: 'A B', connections: 0).connectionsLabel, '0 Connections');
      expect(const ProfileDrawerData(name: 'A B').connectionsLabel, isNull);
      expect(
        const ProfileDrawerData(name: 'A B', location: 'Bengaluru, Karnataka', connections: 12).locationLine,
        'Bengaluru, Karnataka · 12 Connections',
      );
      expect(const ProfileDrawerData(name: 'A B', location: 'Pune').locationLine, 'Pune');
      // A blank place is no place: no pin, and no " · " before the connections.
      const blank = ProfileDrawerData(name: 'A B', location: ' ', connections: 6);
      expect(blank.hasPlace, isFalse);
      expect(blank.locationLine, '6 Connections');
      expect(const ProfileDrawerData(name: 'A B', location: 'Pune').hasPlace, isTrue);
    });

    test('the chapters line is the cities, three at most and "& more" after; no chapter, no line', () {
      String? line(List<String> cities) => ProfileDrawerData(name: 'A B', chapterCities: cities).chaptersLine;
      expect(line([]), isNull);
      expect(line(['Bengaluru']), 'Bengaluru');
      expect(line(['Bengaluru', 'Pune', 'New Jersey']), 'Bengaluru, Pune, New Jersey');
      expect(line(['Bengaluru', 'Mumbai', 'Delhi', 'Hyderabad']), 'Bengaluru, Mumbai, Delhi & more');
      expect(line(['Bengaluru', 'Bengaluru', 'Pune']), 'Bengaluru, Pune', reason: 'a city once');
    });

    test('the councils line is the first council by its short name and how many more', () {
      String? line(List<String> names) => ProfileDrawerData(name: 'A B', councilNames: names).councilsLine;
      expect(line([]), isNull);
      expect(line(['Sustainability, ESG & Net-Zero Council']), 'Sustainability, ESG & Net-Zero');
      expect(line(['CXO Workplace Strategy & FM Leadership']), 'CXO Workplace Strategy & FM Leadership');
      expect(
        line(['Sustainability, ESG & Net-Zero Council', 'CXO Workplace Strategy & FM Leadership', 'Workplace Council']),
        'Sustainability, ESG & Net-Zero +2',
      );
    });

    test('the CPD pill reads whole hours plainly and tenths with one decimal; none, no pill', () {
      String? pill(double? hours) => ProfileDrawerData(name: 'A B', cpdHours: hours).cpdLabel;
      expect(pill(12), '+12 CPD');
      expect(pill(8.5), '+8.5 CPD');
      expect(pill(0), isNull);
      expect(pill(null), isNull);
    });

    test('a chapter badge is the city\'s airport-style code, or its first three letters', () {
      expect(chapterCodeFor('Bengaluru'), 'BLR');
      expect(chapterCodeFor('  new delhi '), 'DEL');
      expect(chapterCodeFor('New Jersey'), 'NEW');
      expect(chapterCodeFor('Pune'), 'PNQ');
      expect(chapterCodeFor('Ab'), 'AB');
    });

    test('the initials come from the first and last word of the name', () {
      expect(const ProfileDrawerData(name: 'Bharat Buyer').initials, 'BB');
      expect(const ProfileDrawerData(name: 'Madonna').initials, 'M');
      expect(const ProfileDrawerData(name: '  ').initials, '?');
    });
  });

  // The owner, 15 Dec 2026, on the menu of members whose mentor profiles were listed: "even though the few profiles
  // are mentor ... not showing the Mentor Engagements". The session was read at the start and after a few actions only,
  // so the Mentorship row kept what the member was until a restart. The menu now asks the session to read the person
  // again each time it opens (`AuthController.freshen`, at most every 30 seconds), and the open menu follows what it
  // finds. The rows are built here as the app builds them: `_SessionGate` watches the session and builds the shell
  // again, whose drawer takes its rows from `workspacesFor(user)` and its pill from `mentorStatus` (`lib/app.dart`).
  // The menu sits in the real `AppShell`'s drawer slot and opens the way the header photo opens it
  // (`AppShell.openDrawer`), so the shell's part is tested too: it hands the menu built again to the open drawer.
  group('the session, read again each time the menu opens', () {
    late DateTime now;
    late FakeForum api;
    late AuthController auth;
    late ProfileDrawerController menu;
    late Map<String, dynamic> me;
    Completer<Object?>? held;

    /// A place inside the shell's Home tab, where the header photo opens the menu from.
    late BuildContext inShell;

    /// Sam, a test persona acting for a company, whose mentor profile is in [mentorStatus] (none when null).
    Map<String, dynamic> sam({String? mentorStatus}) => {
      'id': 'me',
      'email': 'sam@icr.test',
      'firstName': 'Sam',
      'lastName': 'Rao',
      'role': 'PROFESSIONAL',
      'companyId': 'c-greenleaf',
      'mentorStatus': mentorStatus,
    };

    /// The shell with the menu in its drawer slot, signed in as [user] a moment ago, on the test's clock.
    /// `GET /auth/me` answers [me], or waits for [held] while one is set; every other read of the menu finds nothing.
    /// [width] is the phone's in physical pixels (1080 is 393 dp at the test phone's 2.75).
    Future<void> pumpSession(WidgetTester tester, Map<String, dynamic> user, {double width = 1080}) async {
      // Tall enough to hold the open Mentorship row whole.
      tester.view.physicalSize = Size(width, 3850);
      tester.view.devicePixelRatio = 2.75;
      addTearDown(tester.view.reset);
      now = DateTime(2026, 12, 15, 14, 19);
      me = user;
      held = null;
      api = FakeForum({'GET /auth/me': (_) => held?.future ?? me});
      final tokens = MemoryTokens()
        ..access = 'access'
        ..refresh = 'refresh';
      final client = ApiClient(tokens: tokens, baseUrl: 'http://api.test/api/v1')..dio.httpClientAdapter = api;
      auth = AuthController(api: client, tokens: tokens, clock: () => now);
      await tester.runAsync(() => auth.adoptSession(accessToken: 'access', refreshToken: 'refresh', user: me));
      menu = ProfileDrawerController.forSession(api: clientOn(api), auth: auth);
      addTearDown(menu.dispose);
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthController>.value(value: auth),
            ChangeNotifierProvider<ProfileDrawerController>.value(value: menu),
          ],
          child: MaterialApp(
            theme: buildAppTheme(),
            home: Builder(
              builder: (context) {
                final user = context.watch<AuthController>().user!;
                // As `_Home` does: a new menu for the session as it is now, handed to the same shell.
                return AppShell(
                  home: Builder(
                    builder: (tab) {
                      inShell = tab;
                      return const Center(child: Text('the page'));
                    },
                  ),
                  drawer: ProfileDrawer(
                    workspaces: workspacesFor(user, opens: (_) => true),
                    account: accountMenuFor(user),
                    doors: startDoorsFor(user),
                    mentorStatus: user.mentorStatus,
                    onOpenSection: (_, _) {},
                  ),
                );
              },
            ),
          ),
        ),
      );
    }

    /// How many times the person was read (`GET /auth/me`).
    int reads() => api.to('GET', '/auth/me').length;

    /// Lets the fake API's answers arrive, then draws.
    Future<void> settleMenu(WidgetTester tester) async {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
      await tester.pumpAndSettle();
    }

    /// Opens the menu as the header photo does.
    Future<void> openMenu(WidgetTester tester) async {
      AppShell.openDrawer(inShell);
      await settleMenu(tester);
      expect(
        find.descendant(of: find.byType(AppShell), matching: find.byType(ProfileDrawer)),
        findsOneWidget,
        reason: 'the menu is the shell\'s own drawer',
      );
    }

    /// Closes the menu with Back, which the shell turns into closing its drawer.
    Future<void> closeMenu(WidgetTester tester) async {
      await tester.binding.handlePopRoute();
      await settleMenu(tester);
      expect(find.byType(ProfileDrawer), findsNothing);
    }

    /// Opens the menu with the Mentorship row dropped down.
    Future<void> openMentorship(WidgetTester tester) async {
      await openMenu(tester);
      await tester.tap(find.byKey(const ValueKey('workspace-mentorship')));
      await settleMenu(tester);
    }

    /// The pages the Mentorship row lists, in order.
    List<String> mentorshipPages(WidgetTester tester) => [
      for (var j = 0; j < 6; j++)
        if (find.byKey(ValueKey('workspace-mentorship-$j')).evaluate().isNotEmpty)
          tester
              .widget<Text>(
                find.descendant(of: find.byKey(ValueKey('workspace-mentorship-$j')), matching: find.byType(Text)).first,
              )
              .data!,
    ];

    /// [text] beside the Mentorship row's name (the listing's pill).
    Finder besideMentorship(String text) =>
        find.descendant(of: find.byKey(const ValueKey('workspace-mentorship')), matching: find.text(text));

    testWidgets('opening the menu reads the session again, at most every 30 seconds', (tester) async {
      await pumpSession(tester, sam());
      // Signed in a moment ago: the session is fresh.
      await openMenu(tester);
      expect(reads(), 0);
      await closeMenu(tester);

      now = now.add(const Duration(seconds: 31));
      await openMenu(tester);
      expect(reads(), 1);
      await closeMenu(tester);

      // Opened again at once: the person was read a moment ago.
      await openMenu(tester);
      expect(reads(), 1);
      await closeMenu(tester);

      now = now.add(const Duration(seconds: 31));
      await openMenu(tester);
      expect(reads(), 2);
    });

    testWidgets('a profile listed while the menu is open: My Mentor Engagements and Available, read as a mentor\'s', (
      tester,
    ) async {
      await pumpSession(tester, sam(mentorStatus: 'DRAFT'));
      held = Completer<Object?>();
      now = now.add(const Duration(seconds: 31));
      await openMentorship(tester);
      expect(reads(), 1, reason: 'asked as the menu opened; the answer is on its way');
      expect(mentorshipPages(tester), ['My Mentoring', 'My Mentoring Sessions', 'My Mentor Profile']);
      expect(besideMentorship('Available'), findsNothing);
      expect(menu.data.mentorAsks, isNull);

      // Submitted on the website, and listed at once (since 30 Nov 2026).
      held!.complete(sam(mentorStatus: 'APPROVED'));
      await settleMenu(tester);
      expect(mentorshipPages(tester), ['My Mentoring', 'My Mentor Engagements', 'My Mentoring Sessions']);
      expect(besideMentorship('Available'), findsOneWidget);
      // The menu read what it shows again, now with what waits on a mentor (My Mentor Engagements' count).
      expect(menu.data.mentorAsks, isNotNull);
    });

    testWidgets('a mentor who pauses: the pill reads Paused, and the mentor\'s pages stay', (tester) async {
      await pumpSession(tester, sam(mentorStatus: 'APPROVED'));
      held = Completer<Object?>();
      now = now.add(const Duration(seconds: 31));
      await openMentorship(tester);
      expect(besideMentorship('Available'), findsOneWidget);

      held!.complete(sam(mentorStatus: 'PAUSED'));
      await settleMenu(tester);
      expect(besideMentorship('Paused'), findsOneWidget);
      expect(besideMentorship('Available'), findsNothing);
      expect(mentorshipPages(tester), ['My Mentoring', 'My Mentor Engagements', 'My Mentoring Sessions']);
    });

    testWidgets('the pill\'s word is 12 sp, and its row still fits a 360 dp phone with text at 1.3', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      // 360 dp at the test phone's 2.75. "Available" is the wider of the pill's two words.
      await pumpSession(tester, sam(mentorStatus: 'APPROVED'), width: 990);
      await openMenu(tester);

      final pill = besideMentorship('Available');
      // The design's 11 is drawn at the app's smallest step, 12 (`AppText.sp`; a 12 there would draw 13).
      expect(tester.widget<Text>(pill).style!.fontSize, 12, reason: 'nothing in the app under 12 sp (owner)');
      expect(tester.takeException(), isNull, reason: 'the row does not overflow');
      // The row's name stays whole beside the pill: it would be cut short (ellipsised) before the row overflowed.
      final name = find.descendant(
        of: find.byKey(const ValueKey('workspace-mentorship')),
        matching: find.text('Mentorship'),
      );
      expect(tester.renderObject<RenderParagraph>(name).didExceedMaxLines, isFalse);
      expect(tester.getRect(pill).right, lessThanOrEqualTo(tester.getRect(find.byType(ProfileDrawer)).right));
    });

    testWidgets('a profile withdrawn: My Mentor Engagements and the pill go, and My Mentor Profile is back', (
      tester,
    ) async {
      await pumpSession(tester, sam(mentorStatus: 'APPROVED'));
      held = Completer<Object?>();
      now = now.add(const Duration(seconds: 31));
      await openMentorship(tester);
      expect(mentorshipPages(tester), ['My Mentoring', 'My Mentor Engagements', 'My Mentoring Sessions']);
      expect(menu.data.mentorAsks, isNotNull);

      held!.complete(sam(mentorStatus: 'DRAFT'));
      await settleMenu(tester);
      expect(mentorshipPages(tester), ['My Mentoring', 'My Mentoring Sessions', 'My Mentor Profile']);
      expect(besideMentorship('Available'), findsNothing);
      expect(menu.data.mentorAsks, isNull);
    });

    testWidgets('an application started since (DRAFT): My Mentor Profile in place of Become a Mentor', (tester) async {
      await pumpSession(tester, sam());
      held = Completer<Object?>();
      now = now.add(const Duration(seconds: 31));
      await openMentorship(tester);
      expect(mentorshipPages(tester), ['My Mentoring', 'My Mentoring Sessions', 'Become a Mentor']);

      held!.complete(sam(mentorStatus: 'DRAFT'));
      await settleMenu(tester);
      expect(mentorshipPages(tester), ['My Mentoring', 'My Mentoring Sessions', 'My Mentor Profile']);
    });

    testWidgets('the same person read again, or a read that fails: nothing changes and the menu is not read again', (
      tester,
    ) async {
      await pumpSession(tester, sam(mentorStatus: 'APPROVED'));
      now = now.add(const Duration(seconds: 31));
      await openMentorship(tester);
      expect(reads(), 1);
      expect(api.to('GET', '/users/me/profile'), hasLength(1), reason: 'the first open reads the menu, once');
      final pages = mentorshipPages(tester);
      expect(pages, ['My Mentoring', 'My Mentor Engagements', 'My Mentoring Sessions']);
      await closeMenu(tester);

      api.routes['GET /auth/me'] = (_) => (503, '{"statusCode":503,"message":"Busy"}');
      now = now.add(const Duration(seconds: 31));
      await openMentorship(tester);
      expect(reads(), 2);
      expect(mentorshipPages(tester), pages);
      expect(besideMentorship('Available'), findsOneWidget);
      expect(api.to('GET', '/users/me/profile'), hasLength(1), reason: 'nothing changed, so nothing is read again');
      expect(tester.takeException(), isNull);
    });

    test(
      'a session read anew while the menu is being read: the menu reads again once that read ends, as it is now',
      () async {
        final profile = Completer<Object?>();
        var member = sam(mentorStatus: 'DRAFT');
        final server = FakeForum({
          'GET /auth/me': (_) => member,
          // The menu's first read of the profile waits; later ones find nothing.
          'GET /users/me/profile': (_) =>
              profile.isCompleted ? (404, '{"statusCode":404,"message":"Not found"}') : profile.future,
        });
        final tokens = MemoryTokens()
          ..access = 'access'
          ..refresh = 'refresh';
        final client = ApiClient(tokens: tokens, baseUrl: 'http://api.test/api/v1')..dio.httpClientAdapter = server;
        final session = AuthController(api: client, tokens: tokens);
        addTearDown(session.dispose);
        await session.adoptSession(accessToken: 'access', refreshToken: 'refresh', user: member);
        final drawer = ProfileDrawerController.forSession(api: clientOn(server), auth: session);
        addTearDown(drawer.dispose);

        // The menu's first read, as an applicant: nothing is read for a mentor.
        final reading = drawer.refresh();
        for (var i = 0; i < 100 && server.to('GET', '/users/me/profile').isEmpty; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 10));
        }
        // Meanwhile the person is read again and found listed (as the menu's own `freshen`, or Become a Mentor, finds).
        member = sam(mentorStatus: 'APPROVED');
        await session.refreshUser();
        expect(drawer.data.mentorAsks, isNull, reason: 'the read under way asked as an applicant');

        profile.complete(null);
        await reading;
        expect(server.to('GET', '/users/me/profile'), hasLength(2), reason: 'read again once the first read ended');
        expect(drawer.data.mentorAsks, isNotNull, reason: 'the second read asked as a mentor');
      },
    );
  });
}

/// What the portal answers Bharat's menu with: the profile (headline, photo, cover), the public member (city,
/// follows, chapters, councils), the profile's views, his discussions' views and his CPD ledger.
Map<String, Handler> _memberRoutes() => {
  'GET /users/me/profile': (_) => {
    'user': {
      'id': 'me',
      'firstName': 'Bharat',
      'lastName': 'Buyer',
      'profileSlug': 'bharat-buyer',
      'designation': 'Lead Operations Manager at TechCorp',
      'avatarUrl': null,
      'coverImage': null,
    },
    'company': null,
    'resume': {'location': null},
  },
  'GET /members/me': (_) => {
    'id': 'me',
    'profileSlug': 'bharat-buyer',
    'headline': 'Lead Operations Manager · TechCorp',
    'city': 'Bengaluru, Karnataka',
    'follow': {'followers': 255, 'following': 12, 'viewerFollows': false},
    'chapters': [
      {'slug': 'bengaluru', 'name': 'ICR Bengaluru Chapter', 'city': 'Bengaluru'},
      {'slug': 'pune', 'name': 'ICR Pune Chapter', 'city': 'Pune'},
      {'slug': 'new-jersey', 'name': 'ICR New Jersey Chapter', 'city': 'New Jersey'},
    ],
    'councils': [
      {'slug': 'sustainability', 'name': 'Sustainability, ESG & Net-Zero Council'},
      {'slug': 'cxo', 'name': 'CXO Workplace Strategy & FM Leadership'},
      {'slug': 'workplace', 'name': 'Workplace & Employee Experience Council'},
    ],
  },
  'GET /users/me/profile-performance': (_) => {'profileViewsTotal': 42, 'profileViews30d': 42},
  'GET /forum/threads': (_) =>
      page([threadCard('a', views: 640), threadCard('b', views: 410), threadCard('c', views: 154)]),
  'GET /mentorship/cpd/summary': (_) => {'totalHours': 12, 'hoursThisYear': 8.5},
};
