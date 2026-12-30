import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/api/api_client.dart';
import 'package:icr_mobile/core/api/api_error.dart';
import 'package:icr_mobile/core/auth/token_store.dart';
import 'package:icr_mobile/core/theme/app_colors.dart';
import 'package:icr_mobile/core/theme/app_theme.dart';
import 'package:icr_mobile/core/util/links.dart' show SiteRoutes;
import 'package:icr_mobile/core/widgets/detail_sheet.dart';
import 'package:icr_mobile/features/account/widgets/account_kit.dart' show CoverBand;
import 'package:icr_mobile/features/mentor_profile/api_mentor_profile_repository.dart';
import 'package:icr_mobile/features/mentor_profile/demo_mentor_profile_repository.dart';
import 'package:icr_mobile/features/mentor_profile/mentor_profile_controller.dart';
import 'package:icr_mobile/features/mentor_profile/mentor_profile_links.dart';
import 'package:icr_mobile/features/mentor_profile/mentor_profile_models.dart';
import 'package:icr_mobile/features/mentor_profile/mentor_profile_navigation.dart';
import 'package:icr_mobile/features/mentor_profile/mentor_profile_screen.dart';
import 'package:icr_mobile/features/mentor_profile/offering_sheet.dart';
import 'package:icr_mobile/features/mentor_profile/widgets/profile_bottom_bar.dart';
import 'package:icr_mobile/features/mentor_profile/widgets/profile_hero.dart';
import 'package:icr_mobile/features/payments/payment_screen.dart' show PaymentOutcome, PaymentServices;
import 'package:icr_mobile/features/support/ticket_screen.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import 'helpers/fonts.dart';

/// The mentor's page as the website draws it (P03, 11 Dec 2026): the hero's one free ask and the note under it,
/// `?request=1`, Share / Copy Link / Save, Credentials, Similar Mentors and the report link, the photo and cover full
/// size, and no ongoing plan.

class _NoTokens extends TokenStore {
  @override
  Future<String?> accessToken() async => 'token';
  @override
  Future<String?> refreshToken() async => null;
}

/// Answers each route from a table and records the calls and their bodies.
class _Api implements HttpClientAdapter {
  _Api(this.routes);

  final Map<String, Object Function(RequestOptions options)> routes;
  final List<String> calls = [];
  final Map<String, Object?> bodies = {};

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final key = '${options.method} ${options.path}';
    calls.add(key);
    bodies[key] = options.data;
    final handler = routes[key];
    if (handler == null) return ResponseBody.fromString('{"message":"Not found"}', 404, headers: _json);
    final result = handler(options);
    if (result is (int, String)) return ResponseBody.fromString(result.$2, result.$1, headers: _json);
    return ResponseBody.fromString(jsonEncode(result), 200, headers: _json);
  }

  static final _json = {
    Headers.contentTypeHeader: [Headers.jsonContentType],
  };

  @override
  void close({bool force = false}) {}
}

ApiClient _client(_Api api) {
  final client = ApiClient(tokens: _NoTokens(), baseUrl: 'http://api.test/api/v1');
  client.dio.httpClientAdapter = api;
  return client;
}

const _name = 'Srikanth Sriramagiri';

/// The mentor, with no network pictures (a widget test cannot fetch them), two credentials and two claimed codes.
Map<String, Object?> _mentor([Map<String, Object?> extra = const {}]) => {
  'id': 'm1',
  'user': {'id': 'u1', 'firstName': 'Srikanth', 'lastName': 'Sriramagiri', 'avatarUrl': null},
  'coverImage': null,
  'headline': 'Ex-Tata Aerospace • BITS Pilani',
  'bioHtml': '<p>Result-oriented professional.</p>',
  'yearsExperience': 15,
  'city': 'Hyderabad',
  'preferredModes': ['VIDEO', 'IN_PERSON'],
  'languages': ['English', 'Telugu'],
  'competencies': ['Supply Chain Optimization'],
  'topics': ['SAP S/4HANA ERP'],
  'rating': 4.96,
  'ratingCount': 42,
  'sessionsCompleted': 26,
  'menteesHelped': 12,
  'status': 'APPROVED',
  'career': {
    'currentRole': {'title': 'Supply Chain Leader', 'organisation': 'Microsoft'},
  },
  'experience': [],
  'education': [
    {'institution': 'IIT Kharagpur', 'degree': 'MBA', 'startYear': 2009, 'endYear': 2011},
  ],
  'availabilityBlocks': [],
  'timezone': 'Asia/Kolkata',
  'viewer': {'isOwner': false, 'canRequest': true},
  'credentials': [
    {
      'id': 'c1',
      'name': 'Certified Supply Chain Professional',
      'code': 'CSCP',
      'issuer': 'ASCM',
      'issuedAt': '2019-06-01T00:00:00.000Z',
      'status': 'VERIFIED',
    },
    {'id': 'c2', 'name': 'Lean Six Sigma Black Belt', 'issuer': 'IASSC', 'status': 'PENDING'},
    {'id': 'c3', 'name': 'Facility Management Professional', 'issuedAt': '2015-03-01T00:00:00.000Z'},
  ],
  // "cscp" is the evidenced CSCP in another case: only PMP is self-declared.
  'certifications': ['cscp', 'PMP'],
  ...extra,
};

Map<String, Object?> _similarJson(String id, String first, String last, {String? avatar, String? headline}) => {
  'id': id,
  'user': {'id': 'u-$id', 'firstName': first, 'lastName': last, 'avatarUrl': avatar},
  'headline': headline,
};

Map<String, Object Function(RequestOptions)> _routes({
  Map<String, Object?>? profile,
  List<Object?>? similar,
  List<String> savedIds = const [],
}) => {
  'GET /mentorship/mentors/m1': (_) => profile ?? _mentor(),
  'GET /mentor-services/mentors/m1': (_) => {
    'live': true,
    'services': [
      // A free 1:1 session: the hero used to sell it as "Book Trial (₹0)".
      {'id': 's1', 'type': 'ONE_ON_ONE', 'title': 'Discovery Call', 'durationMin': 15, 'pricePaisa': 0},
    ],
  },
  'GET /mentor-plans/by-mentor/m1': (_) => [
    {
      'id': 'pro',
      'kind': 'RECURRING',
      'title': 'Pro Mentorship Tier',
      'pricePaisa': 1250000,
      'billingPeriodMonths': 1,
      'sessionsPerMonth': 2,
      'perMonthPaisa': 1250000,
      'inclusions': ['Two calls a month'],
      'modules': [],
    },
    {
      'id': 'pl2',
      'kind': 'CURRICULUM',
      'title': 'Career Reset',
      'pricePaisa': 0,
      'billingPeriodMonths': 3,
      'accessMonths': 3,
      'totalSessions': 2,
      'modules': [
        {'title': 'Diagnose'},
        {'title': 'Plan'},
      ],
    },
  ],
  'GET /mentorship/group-sessions': (_) => {'data': [], 'meta': {}},
  'GET /mentorship/testimonials': (_) => [],
  'GET /mentorship/mentors/m1/feedback': (_) => [],
  'GET /notifications/unread-count': (_) => {'unread': 0},
  'GET /auth/me': (_) => {
    'user': {'phone': '+919800000000'},
  },
  'GET /mentorship/mentors/m1/similar': (_) =>
      similar ??
      [
        _similarJson('m2', 'Arjun', 'Mehta', headline: 'Procurement Director'),
        _similarJson('m3', 'Meera', 'Pillai', headline: 'Property Manager'),
      ],
  'GET /mentorship/mentors/saved/ids': (_) => {'ids': savedIds},
  'POST /mentorship/mentors/m1/save': (_) => {'status': 'SAVED'},
  'DELETE /mentorship/mentors/m1/save': (_) => {'status': 'NONE'},
};

/// Records where the page hands over to the rest of the app, instead of opening the app's screens.
class _Hops {
  final events = <String>[];
  final shared = <Uri>[];

  /// What the Share sheet's "Send in a private message" would have left waiting in the message box.
  final messages = <String>[];

  MentorProfileNavigation get navigation => MentorProfileNavigation(
    onGoals: (c) => events.add('goals'),
    onPurchases: (c) => events.add('purchases'),
    onPairing: (c, id) => events.add('pairing:$id'),
    onConversation: (c, id) => events.add('conversation:$id'),
    onNotifications: (c) => events.add('notifications'),
    onEditMentorProfile: (c) => events.add('editMentorProfile'),
    onMyRequests: (c) => events.add('myRequests'),
    onMentor: (c, id) => events.add('mentor:$id'),
    onDirectory: (c) => events.add('directory'),
    onReportProblem: (c, p) => events.add('reportProblem:${p.id}:${p.name}'),
    onShare: (c, title, link) {
      events.add('share:$title');
      shared.add(link);
    },
    onSendInMessage: (c, text) => messages.add(text),
  );
}

/// Records the addresses the app hands to the browser (the website's pages).
List<String> _launches(WidgetTester tester) {
  const channel = MethodChannel('plugins.flutter.io/url_launcher');
  final urls = <String>[];
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
    if (call.method == 'launch') urls.add((call.arguments as Map)['url'] as String);
    return true;
  });
  addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, null));
  return urls;
}

Map<String, Object?> _viewer(Map<String, Object?> viewer) => _mentor({'viewer': viewer});

void main() {
  setUpAll(loadAppFonts);

  group('the API source', () {
    test('maps the credentials and the claimed codes; a claimed code a credential carries is not repeated', () async {
      final api = _Api(_routes());
      final profile = await ApiMentorProfileRepository(api: _client(api)).profile('m1');
      expect(profile.credentials.map((c) => c.title), [
        'Certified Supply Chain Professional (CSCP)',
        'Lean Six Sigma Black Belt',
        'Facility Management Professional',
      ]);
      final cscp = profile.credentials.first;
      expect(cscp.code, 'CSCP');
      expect(cscp.issuer, 'ASCM');
      expect(cscp.status, 'VERIFIED');
      expect(cscp.issuedLine, 'ASCM · 2019');
      // Either part alone when the other is missing.
      expect(profile.credentials[1].issuedLine, 'IASSC');
      expect(profile.credentials[2].issuedLine, '2015');
      expect(profile.claimedCodes, ['cscp', 'PMP']);
      // "cscp" is CSCP in another case: compared upper-case, as the website does.
      expect(profile.selfDeclaredCodes, ['PMP']);
      expect(profile.hasCredentials, isTrue);

      final bare = await ApiMentorProfileRepository(
        api: _client(_Api(_routes(profile: _mentor({'credentials': null, 'certifications': null})))),
      ).profile('m1');
      expect(bare.credentials, isEmpty);
      expect(bare.selfDeclaredCodes, isEmpty);
      expect(bare.hasCredentials, isFalse);
      // A copy keeps them.
      expect(profile.copyWith(viewer: const MentorViewer()).selfDeclaredCodes, ['PMP']);
    });

    test('similar mentors: the four the API ranks first, with name, headline and photo; a failure is none', () async {
      final api = _Api(
        _routes(
          similar: [
            _similarJson('m2', 'Arjun', 'Mehta', avatar: '/uploads/a.jpg', headline: ' Procurement Director '),
            _similarJson('m3', 'Meera', 'Pillai'),
            _similarJson('m4', 'Sameer', 'Joshi'),
            _similarJson('m5', 'Nadia', 'Qureshi'),
            _similarJson('m6', 'Farah', 'Iqbal'),
          ],
        ),
      );
      final repo = ApiMentorProfileRepository(api: _client(api));
      final mentor = await repo.profile('m1');
      final similar = await repo.similar(mentor);
      expect(api.calls, contains('GET /mentorship/mentors/m1/similar'));
      expect(similar.map((m) => m.id), ['m2', 'm3', 'm4', 'm5']);
      expect(similar.first.name, 'Arjun Mehta');
      expect(similar.first.headline, 'Procurement Director');
      expect(similar.first.photo?.url, 'http://api.test/uploads/a.jpg');
      expect(similar[1].headline, isNull);
      expect(similar[1].photo, isNull);

      final failing = _routes()..['GET /mentorship/mentors/m1/similar'] = ((_) => (500, '{"message":"Down"}'));
      final quiet = ApiMentorProfileRepository(api: _client(_Api(failing)));
      expect(await quiet.similar(mentor), isEmpty);
    });

    test('the save: read from the saved ids, sent as POST or DELETE, a refusal thrown', () async {
      final api = _Api(_routes(savedIds: ['m9', 'm1']));
      final repo = ApiMentorProfileRepository(api: _client(api));
      final mentor = await repo.profile('m1');
      expect(await repo.isSaved(mentor), isTrue);
      expect(api.calls, contains('GET /mentorship/mentors/saved/ids'));
      expect(await ApiMentorProfileRepository(api: _client(_Api(_routes()))).isSaved(mentor), isFalse);
      // Signed out (or any failure): not saved, never an error on the page.
      final signedOut = _routes()..['GET /mentorship/mentors/saved/ids'] = ((_) => (401, '{"message":"No"}'));
      expect(await ApiMentorProfileRepository(api: _client(_Api(signedOut))).isSaved(mentor), isFalse);

      await repo.setSaved(mentor, true);
      expect(api.calls.last, 'POST /mentorship/mentors/m1/save');
      await repo.setSaved(mentor, false);
      expect(api.calls.last, 'DELETE /mentorship/mentors/m1/save');

      final refusing = _routes()..['POST /mentorship/mentors/m1/save'] = ((_) => (403, '{"message":"Members only."}'));
      final refused = ApiMentorProfileRepository(api: _client(_Api(refusing)));
      await expectLater(
        refused.setSaved(mentor, true),
        throwsA(isA<ApiError>().having((e) => e.message, 'message', 'Members only.')),
      );
    });

    test('an ongoing (RECURRING) plan is never offered; programmes still are', () async {
      final repo = ApiMentorProfileRepository(api: _client(_Api(_routes())));
      final offerings = await repo.offerings(await repo.profile('m1'));
      expect(offerings.map((o) => o.id), ['pl2', 's1']);
      expect(offerings.where((o) => o.kind == OfferingKind.plan), isEmpty);
      expect(offerings.where((o) => o.kicker == 'ONGOING PLAN'), isEmpty);
    });

    test('a shared address carries the three tags, replaces earlier ones and keeps the rest of its query', () {
      expect(
        mentorShareLink(Uri.parse('https://icr.org.in/mentorship/mentors/m1'), 'native').toString(),
        'https://icr.org.in/mentorship/mentors/m1?utm_source=share_via&utm_medium=native&utm_content=mentor',
      );
      final again = mentorShareLink(
        Uri.parse(
          'https://icr.org.in/mentorship/mentors/m1?request=1&utm_source=x&utm_medium=whatsapp'
          '&utm_content=profile&utm_campaign=autumn',
        ),
        'copy_link',
      );
      expect(again.path, '/mentorship/mentors/m1');
      expect(again.queryParametersAll, {
        'request': ['1'],
        'utm_campaign': ['autumn'],
        'utm_source': ['share_via'],
        'utm_medium': ['copy_link'],
        'utm_content': ['mentor'],
      });
    });

    test("the demo's address names the mentor", () async {
      final repo = DemoMentorProfileRepository();
      expect(repo.link(DemoMentorProfileRepository.mentor).path, '/mentorship/mentors/demo-srikanth');
    });
  });

  group('the controller', () {
    MentorProfileController controllerOn(Map<String, Object Function(RequestOptions)> routes) =>
        MentorProfileController(
          repository: ApiMentorProfileRepository(api: _client(_Api(routes))),
          mentorId: 'm1',
        );

    test('Save turns at once, turns back on a refusal and returns its sentence', () async {
      final c = controllerOn(_routes());
      await c.load();
      expect(c.saved, isFalse);
      final saving = c.toggleSave();
      expect(c.saved, isTrue, reason: 'at once, before the API answers');
      expect(await saving, isNull);
      expect(c.saved, isTrue);
      expect(await c.toggleSave(), isNull);
      expect(c.saved, isFalse);

      final refusing = controllerOn(
        _routes()..['POST /mentorship/mentors/m1/save'] = ((_) => (403, '{"message":"Members only."}')),
      );
      await refusing.load();
      final refused = refusing.toggleSave();
      expect(refusing.saved, isTrue);
      expect(await refused, 'Members only.');
      expect(refusing.saved, isFalse);
    });

    test('the save and Similar Mentors are read with the page; their failures never blank it', () async {
      final c = controllerOn(_routes(savedIds: ['m1']));
      await c.load();
      expect(c.saved, isTrue);
      expect(c.similar.map((m) => m.name), ['Arjun Mehta', 'Meera Pillai']);

      final failing = controllerOn(
        _routes()
          ..['GET /mentorship/mentors/m1/similar'] = ((_) => (500, '{"message":"Down"}'))
          ..['GET /mentorship/mentors/saved/ids'] = ((_) => (500, '{"message":"Down"}')),
      );
      await failing.load();
      expect(failing.error, isNull);
      expect(failing.profile, isNotNull);
      expect(failing.similar, isEmpty);
      expect(failing.saved, isFalse);
    });

    test('a link asking for the request opens it only for a viewer who may ask and has nothing in play', () async {
      Future<bool> arrives(Map<String, Object?> viewer) async {
        final c = controllerOn(_routes(profile: _viewer(viewer)));
        expect(c.opensRequestOnArrival, isFalse, reason: 'nothing before the profile loads');
        await c.load();
        return c.opensRequestOnArrival;
      }

      expect(await arrives({'isOwner': false, 'canRequest': true}), isTrue);
      expect(await arrives({'isOwner': true, 'canRequest': true}), isFalse);
      expect(await arrives({'canRequest': true, 'mentorshipId': 'ms1'}), isFalse);
      expect(await arrives({'canRequest': true, 'pendingRequestId': 'r1'}), isFalse);
      expect(await arrives({'canRequest': false, 'blocker': 'PLAN_LIMIT'}), isFalse);
      // Signed out: no viewer, no request.
      final signedOut = controllerOn(_routes(profile: _mentor({'viewer': null})));
      await signedOut.load();
      expect(signedOut.opensRequestOnArrival, isFalse);
    });

    test('the rows hold everything the mentor offers: there is no featured plan to set apart', () async {
      final c = MentorProfileController(repository: DemoMentorProfileRepository(), mentorId: 'demo-srikanth');
      await c.load();
      expect(c.offerings.map((o) => o.id), [
        'demo-discovery',
        'demo-interview',
        'demo-linkedin',
        'demo-prompts',
        'demo-sop',
        'demo-mba',
      ]);
      expect(c.rows.map((o) => o.id), c.offerings.map((o) => o.id));
      expect(c.offerings.where((o) => o.kind == OfferingKind.plan), isEmpty);
      expect(c.similar, hasLength(3));
    });
  });

  group('the screen', () {
    Future<MentorProfileController> pumpApi(
      WidgetTester tester,
      Map<String, Object Function(RequestOptions)> routes, {
      ProfileTab tab = ProfileTab.overview,
      _Api? api,
      MentorProfileNavigation? navigation,
      bool openRequest = false,
      Size size = const Size(390, 3400),
    }) async {
      // A fresh tree each time: a page (and any sheet it opened) is never carried into the next pump.
      await tester.pumpWidget(const SizedBox.shrink());
      tester.view.physicalSize = size * 2;
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      final client = _client(api ?? _Api(routes));
      final controller = MentorProfileController(
        repository: ApiMentorProfileRepository(api: client),
        mentorId: 'm1',
        navigation: navigation ?? const MentorProfileNavigation(),
      );
      await tester.runAsync(controller.load);
      controller.selectTab(tab);
      await tester.pumpWidget(
        // The app's client above the page, as the signed-in app has it: the default hand-overs (another mentor's
        // profile, a support request) read it.
        Provider<ApiClient>.value(
          value: client,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: buildAppTheme(),
            home: ChangeNotifierProvider.value(
              value: controller,
              child: MentorProfileScreen(mentorId: 'm1', onBack: () {}, openRequest: openRequest),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      return controller;
    }

    Future<MentorProfileController> pumpDemo(WidgetTester tester, {MentorProfileNavigation? navigation}) async {
      tester.view.physicalSize = const Size(780, 6800);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      final controller = MentorProfileController(
        repository: DemoMentorProfileRepository(),
        mentorId: 'demo-srikanth',
        navigation: navigation ?? const MentorProfileNavigation(),
      );
      await tester.runAsync(controller.load);
      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildAppTheme(),
          home: ChangeNotifierProvider.value(
            value: controller,
            child: MentorProfileScreen(mentorId: controller.mentorId, onBack: () {}),
          ),
        ),
      );
      await tester.pumpAndSettle();
      return controller;
    }

    Finder inHero(Finder f) => find.descendant(of: find.byType(ProfileHero), matching: f);
    Finder inBar(Finder f) => find.descendant(of: find.byType(ProfileBottomBar), matching: f);

    Future<void> tapText(WidgetTester tester, Finder f) async {
      await tester.ensureVisible(f);
      await tester.pumpAndSettle();
      await tester.tap(f);
      await tester.pumpAndSettle();
    }

    testWidgets('a mentor who sells a free 1:1 session: the hero and the bar still ask for free mentoring', (
      tester,
    ) async {
      await pumpApi(tester, _routes());
      expect(inHero(find.text('Request Mentoring')), findsOneWidget);
      expect(inBar(find.text('Request Mentoring')), findsOneWidget);
      expect(find.text('Book Trial (₹0)'), findsNothing);
      expect(find.text('Book Free Trial'), findsNothing);
      expect(find.text('Trial Requested'), findsNothing);

      await tester.tap(inHero(find.text('Request Mentoring')));
      await tester.pumpAndSettle();
      expect(find.text('Ask Srikanth to Mentor You'), findsOneWidget);
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();

      await tester.tap(inBar(find.text('Request Mentoring')));
      await tester.pumpAndSettle();
      expect(find.text('Ask Srikanth to Mentor You'), findsOneWidget);
    });

    testWidgets('Request Pending is a way to My Requests, not a dead button', (tester) async {
      final hops = _Hops();
      await pumpApi(
        tester,
        _routes(
          profile: _viewer({
            'canRequest': false,
            'blocker': 'REQUEST_PENDING',
            'blockedReason': 'Your request is with this mentor, awaiting a reply.',
            'pendingRequestId': 'r1',
          }),
        ),
        navigation: hops.navigation,
      );
      await tester.tap(inHero(find.text('Request Pending')));
      await tester.pumpAndSettle();
      expect(hops.events, ['myRequests']);
      await tester.tap(inBar(find.text('Request Pending')));
      await tester.pumpAndSettle();
      expect(hops.events, ['myRequests', 'myRequests']);
    });

    testWidgets('where the viewer stands decides the button, a pairing first; a viewer who may not ask is greyed', (
      tester,
    ) async {
      final urls = _launches(tester);
      final hops = _Hops();
      Future<void> expectButton(Map<String, Object?> viewer, String label, {String? hop, String? opens}) async {
        hops.events.clear();
        urls.clear();
        await pumpApi(tester, _routes(profile: _viewer(viewer)), navigation: hops.navigation);
        expect(inHero(find.text(label)), findsOneWidget, reason: label);
        expect(inBar(find.text(label)), findsOneWidget, reason: label);
        await tester.tap(inHero(find.text(label)));
        await tester.pumpAndSettle();
        expect(hops.events, hop == null ? isEmpty : [hop], reason: label);
        expect(urls, opens == null ? isEmpty : ['https://icr.org.in$opens'], reason: label);
      }

      // The mentor sells a free session, and the pairing still wins.
      await expectButton({'canRequest': false, 'mentorshipId': 'ms1'}, 'Open Our Mentorship', hop: 'pairing:ms1');
      await expectButton({'canRequest': false, 'blocker': 'NO_MENTEE_PROFILE'}, 'Set My Goals First', hop: 'goals');
      await expectButton({'canRequest': false, 'blocker': 'PLAN_LIMIT'}, 'View Plans', opens: '/career/plans');

      // AT_CAPACITY is retired (never sent now), and a bare refusal: Request Mentoring, greyed, opening nothing.
      for (final viewer in [
        {'canRequest': false, 'blocker': 'AT_CAPACITY'},
        {'canRequest': false},
      ]) {
        await expectButton(viewer, 'Request Mentoring');
        expect(find.text('At Capacity'), findsNothing);
        expect(find.text('Ask Srikanth to Mentor You'), findsNothing);
        await tester.tap(inBar(find.text('Request Mentoring')));
        await tester.pumpAndSettle();
        expect(find.text('Ask Srikanth to Mentor You'), findsNothing);
      }
    });

    testWidgets("the API's reason sits under the buttons, never on the owner's page; Send Message waits with it", (
      tester,
    ) async {
      const reason = 'You have reached the free plan limit for mentoring requests.';
      await pumpApi(
        tester,
        _routes(profile: _viewer({'canRequest': false, 'blocker': 'PLAN_LIMIT', 'blockedReason': reason})),
      );
      expect(inHero(find.text(reason)), findsOneWidget);
      expect(
        tester.getTopLeft(inHero(find.text(reason))).dy,
        greaterThan(tester.getBottomLeft(inHero(find.text('Send Message'))).dy),
        reason: 'under the buttons',
      );

      // No pairing and no right to ask: Send Message and the bar's chat glyph are greyed and open nothing.
      await tester.tap(inHero(find.text('Send Message')));
      await tester.pumpAndSettle();
      expect(find.text('Ask Srikanth to Mentor You'), findsNothing);
      expect(find.text(reason), findsOneWidget, reason: 'no note pops up either: the sentence is already on the page');
      await tester.tap(inBar(find.byIcon(LucideIcons.messageSquare)));
      await tester.pumpAndSettle();
      expect(find.text('Ask Srikanth to Mentor You'), findsNothing);

      // A viewer who may ask messages as before.
      await pumpApi(tester, _routes());
      expect(find.byIcon(LucideIcons.info), findsNothing, reason: 'no note without a reason');
      await tester.tap(inBar(find.byIcon(LucideIcons.messageSquare)));
      await tester.pumpAndSettle();
      expect(find.text('Ask Srikanth to Mentor You'), findsOneWidget);

      // The owner: no note, even with a reason.
      await pumpApi(
        tester,
        _routes(
          profile: _viewer({'isOwner': true, 'canRequest': false, 'blocker': 'OWNER', 'blockedReason': 'Yours.'}),
        ),
      );
      expect(find.text('Yours.'), findsNothing);
      expect(find.text('Edit My Profile'), findsOneWidget);
    });

    testWidgets('?request=1 opens the request on arrival for a viewer who may ask, and for no one else', (
      tester,
    ) async {
      await pumpApi(tester, _routes(), openRequest: true);
      expect(find.text('Ask Srikanth to Mentor You'), findsOneWidget);

      for (final viewer in [
        {'canRequest': false, 'pendingRequestId': 'r1'},
        {'canRequest': false, 'mentorshipId': 'ms1'},
        {'isOwner': true, 'canRequest': false},
      ]) {
        await pumpApi(tester, _routes(profile: _viewer(viewer)), openRequest: true);
        expect(find.text('Ask Srikanth to Mentor You'), findsNothing, reason: '$viewer');
      }

      await pumpApi(tester, _routes());
      expect(find.text('Ask Srikanth to Mentor You'), findsNothing, reason: 'not asked for');
    });

    testWidgets('?request=1 through the route: the request opens once the profile has loaded', (tester) async {
      tester.view.physicalSize = const Size(780, 3400);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        Provider<ApiClient>.value(
          value: _client(_Api(_routes())),
          child: MaterialApp(
            theme: buildAppTheme(),
            home: Builder(builder: (context) => mentorProfileRoute(context, 'm1', openRequest: true)),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Ask Srikanth to Mentor You'), findsOneWidget);
      // Once only: closing it leaves the page.
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      expect(find.text('Ask Srikanth to Mentor You'), findsNothing);
      expect(find.text(_name), findsOneWidget);
    });

    testWidgets("Save: the cards' heart saves, fills, and removes the save", (tester) async {
      final api = _Api(_routes());
      await pumpApi(tester, const {}, api: api);
      IconData heart() => tester
          .widget<Icon>(find.descendant(of: find.byKey(const ValueKey('mentor-save')), matching: find.byType(Icon)))
          .icon!;
      expect(find.bySemanticsLabel('Save Mentor'), findsOneWidget);
      expect(heart(), Icons.favorite_border);

      await tester.tap(find.bySemanticsLabel('Save Mentor'));
      await tester.pumpAndSettle();
      expect(api.calls, contains('POST /mentorship/mentors/m1/save'));
      expect(find.bySemanticsLabel('Remove Saved Mentor'), findsOneWidget);
      expect(heart(), Icons.favorite);
      expect(find.byType(SnackBar), findsNothing, reason: 'nothing is said on success, as on the website');

      await tester.tap(find.bySemanticsLabel('Remove Saved Mentor'));
      await tester.pumpAndSettle();
      expect(api.calls, contains('DELETE /mentorship/mentors/m1/save'));
      expect(find.bySemanticsLabel('Save Mentor'), findsOneWidget);
    });

    testWidgets("a refused save turns the heart back and says the API's sentence", (tester) async {
      await pumpApi(
        tester,
        _routes()..['POST /mentorship/mentors/m1/save'] = ((_) => (403, '{"message":"Members only."}')),
      );
      await tester.tap(find.bySemanticsLabel('Save Mentor'));
      await tester.pumpAndSettle();
      expect(find.text('Members only.'), findsOneWidget);
      expect(find.bySemanticsLabel('Save Mentor'), findsOneWidget);
    });

    testWidgets(
      'Share opens the Share sheet: a private message, the phone\'s share sheet or the link; Copy Link copies',
      (tester) async {
        final copied = <String>[];
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') copied.add((call.arguments as Map)['text'] as String);
          return null;
        });
        addTearDown(
          () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null),
        );
        final hops = _Hops();
        await pumpApi(tester, _routes(), navigation: hops.navigation);

        Future<void> shareBy(String way) async {
          await tester.tap(find.bySemanticsLabel('Share'));
          await tester.pumpAndSettle();
          expect(find.text('Send in a private message'), findsOneWidget);
          expect(find.text('Share via…'), findsOneWidget);
          expect(find.text('Copy link'), findsOneWidget);
          await tester.tap(find.byKey(ValueKey('mentorship-share:$way')));
          await tester.pumpAndSettle();
          expect(find.byKey(const ValueKey('mentorship-share-sheet')), findsNothing);
        }

        // Anyone on ICR, the page's link alone: the thread draws it as the mentor's card.
        await shareBy('message');
        expect(hops.messages, ['https://icr.org.in/mentorship/mentors/m1']);
        expect(hops.events, isEmpty);

        await shareBy('via');
        expect(hops.events, ['share:$_name']);
        expect(
          hops.shared.single.toString(),
          'https://icr.org.in/mentorship/mentors/m1?utm_source=share_via&utm_medium=native&utm_content=mentor',
        );

        await shareBy('copy');
        expect(copied, [
          'https://icr.org.in/mentorship/mentors/m1?utm_source=share_via&utm_medium=copy_link&utm_content=mentor',
        ]);
        expect(find.text('Link copied.'), findsOneWidget);

        // The hero's own Copy Link, beside Share, as on the website.
        await tester.tap(find.bySemanticsLabel('Copy Link'));
        await tester.pumpAndSettle();
        expect(copied, hasLength(2));
        expect(copied.last, copied.first);
        expect(find.text('Link copied.'), findsOneWidget);
      },
    );

    testWidgets("an offering's Share, on its photo: \"<offering> by <mentor>\" with the mentor's page", (tester) async {
      final hops = _Hops();
      await pumpApi(tester, _routes(), navigation: hops.navigation, tab: ProfileTab.offerings);
      await tester.tap(find.text('Career Reset').first);
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('Share Offering'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('offering-share')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('mentorship-share:message')));
      await tester.pumpAndSettle();
      expect(hops.messages, ['Career Reset by $_name\nhttps://icr.org.in/mentorship/mentors/m1']);
      expect(find.byType(OfferingSheetBar), findsOneWidget, reason: 'the offering stays open under the message');

      await tester.tap(find.byKey(const ValueKey('offering-share')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('mentorship-share:via')));
      await tester.pumpAndSettle();
      expect(hops.events, ['share:Career Reset by $_name']);
      expect(
        hops.shared.single.toString(),
        'https://icr.org.in/mentorship/mentors/m1?utm_source=share_via&utm_medium=native&utm_content=mentor',
      );
    });

    testWidgets("a group session's Share sends the session's own page, named with its host", (tester) async {
      final hops = _Hops();
      final soon = DateTime.now().add(const Duration(days: 10)).toUtc().toIso8601String();
      await pumpApi(
        tester,
        _routes()
          ..['GET /mentorship/group-sessions'] = ((_) => {
            'data': [
              {
                'id': 'g-clinic',
                'title': 'An open clinic',
                'summary': 'An hour on framing a case.',
                'status': 'SCHEDULED',
                'scheduledAt': soon,
                'durationMin': 60,
                'seatsLeft': 12,
                'pricePaisa': 0,
                'coverUrl': null,
              },
            ],
            'meta': {},
          }),
        navigation: hops.navigation,
        tab: ProfileTab.offerings,
      );
      await tester.tap(find.text('An open clinic').first);
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('offering-share')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('mentorship-share:message')));
      await tester.pumpAndSettle();
      expect(hops.messages, ['An open clinic by $_name\nhttps://icr.org.in/mentorship/groups/g-clinic']);

      await tester.tap(find.byKey(const ValueKey('offering-share')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('mentorship-share:via')));
      await tester.pumpAndSettle();
      expect(hops.events, ['share:An open clinic by $_name']);
      expect(
        hops.shared.single.toString(),
        'https://icr.org.in/mentorship/groups/g-clinic?utm_source=share_via&utm_medium=native&utm_content=group_session',
      );
    });

    testWidgets('Credentials: each evidenced row with its issuer and year, then the codes no row carries', (
      tester,
    ) async {
      await pumpApi(tester, _routes());
      expect(find.text('Credentials'), findsOneWidget);
      expect(find.text('Certified Supply Chain Professional (CSCP)'), findsOneWidget);
      expect(find.text('ASCM · 2019'), findsOneWidget);
      expect(find.text('Lean Six Sigma Black Belt'), findsOneWidget);
      expect(find.text('IASSC'), findsOneWidget);
      expect(find.text('2015'), findsOneWidget);
      expect(find.text('PMP'), findsOneWidget);
      expect(find.text('CSCP'), findsNothing);
      expect(find.text('cscp'), findsNothing);
      // One check for every row: nothing is graded.
      expect(find.byIcon(LucideIcons.circleCheck), findsNWidgets(3));
      // After Education, before the skills.
      double top(String text) => tester.getTopLeft(find.text(text)).dy;
      expect(top('Credentials'), greaterThan(top('Education')));
      expect(top('Credentials'), lessThan(top('Technical Mastery & Tools')));

      await pumpApi(tester, _routes(profile: _mentor({'credentials': [], 'certifications': []})));
      expect(find.text('Credentials'), findsNothing);
      // Only self-declared codes: the section with chips alone.
      await pumpApi(
        tester,
        _routes(
          profile: _mentor({
            'credentials': [],
            'certifications': ['PMP'],
          }),
        ),
      );
      expect(find.text('Credentials'), findsOneWidget);
      expect(find.text('PMP'), findsOneWidget);
    });

    testWidgets('Similar Mentors: up to four, each opening its mentor; Explore All opens Find Mentors', (tester) async {
      final hops = _Hops();
      await pumpApi(
        tester,
        _routes(
          similar: [
            _similarJson('m2', 'Arjun', 'Mehta', headline: 'Procurement Director'),
            _similarJson('m3', 'Meera', 'Pillai'),
            _similarJson('m4', 'Sameer', 'Joshi'),
            _similarJson('m5', 'Nadia', 'Qureshi'),
            _similarJson('m6', 'Farah', 'Iqbal'),
          ],
        ),
        navigation: hops.navigation,
      );
      expect(find.text('Similar Mentors'), findsOneWidget);
      expect(find.text('Arjun Mehta'), findsOneWidget);
      expect(find.text('Procurement Director'), findsOneWidget);
      expect(find.text('View'), findsNWidgets(4));
      expect(find.text('Farah Iqbal'), findsNothing);
      // The first initial where there is no photo, as the website's avatar.
      expect(find.text('A'), findsOneWidget);

      await tapText(tester, find.text('View').at(1));
      expect(hops.events, ['mentor:m3']);
      await tapText(tester, find.text('Explore All'));
      expect(hops.events, ['mentor:m3', 'directory']);
    });

    testWidgets('Similar Mentors and the report link are at the foot of every tab', (tester) async {
      for (final tab in ProfileTab.values) {
        await pumpApi(tester, _routes(), tab: tab);
        expect(find.text('Similar Mentors'), findsOneWidget, reason: tab.name);
        expect(find.text('Report a Problem with This Mentor'), findsOneWidget, reason: tab.name);
      }
    });

    testWidgets('no Similar Mentors when there are none or they cannot be read; the report link stays', (tester) async {
      await pumpApi(tester, _routes(similar: []));
      expect(find.text('Similar Mentors'), findsNothing);
      expect(find.text('Report a Problem with This Mentor'), findsOneWidget);
      await pumpApi(tester, _routes()..['GET /mentorship/mentors/m1/similar'] = ((_) => (500, '{"message":"x"}')));
      expect(find.text('Similar Mentors'), findsNothing);
      expect(find.text('Explore All'), findsNothing);
    });

    testWidgets('Report a Problem with This Mentor raises a request about this profile, for every viewer', (
      tester,
    ) async {
      final hops = _Hops();
      await pumpApi(tester, _routes(), navigation: hops.navigation);
      await tapText(tester, find.text('Report a Problem with This Mentor'));
      expect(hops.events, ['reportProblem:m1:$_name']);

      hops.events.clear();
      await pumpApi(
        tester,
        _routes(profile: _viewer({'isOwner': true, 'canRequest': false})),
        navigation: hops.navigation,
      );
      await tapText(tester, find.text('Report a Problem with This Mentor'));
      expect(hops.events, ['reportProblem:m1:$_name'], reason: 'the website shows it to the owner too');
    });

    testWidgets('the photo opens full size; with no photo the ring is no button', (tester) async {
      await pumpDemo(tester);
      final open = find.bySemanticsLabel("View $_name's photo");
      expect(open, findsOneWidget);
      await tester.tap(open);
      await tester.pumpAndSettle();
      expect(find.byTooltip('Close'), findsOneWidget);
      expect(find.bySemanticsLabel("$_name's photo"), findsOneWidget);
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Close'), findsNothing);
      expect(find.text(_name), findsOneWidget);

      // The phone's Back closes it too.
      await tester.tap(open);
      await tester.pumpAndSettle();
      await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
        SystemChannels.navigation.name,
        SystemChannels.navigation.codec.encodeMethodCall(const MethodCall('popRoute')),
        (_) {},
      );
      await tester.pumpAndSettle();
      expect(find.byTooltip('Close'), findsNothing);

      await pumpApi(tester, _routes());
      expect(find.bySemanticsLabel("View $_name's photo"), findsNothing, reason: 'initials are not a photo');
    });

    testWidgets("a cover the mentor chose opens full size, the navy band does not, and the pill keeps its note", (
      tester,
    ) async {
      CoverBand.loadArt = false;
      addTearDown(() => CoverBand.loadArt = true);
      await pumpApi(tester, _routes(profile: _mentor({'coverImage': 'skyline'})));
      final open = find.bySemanticsLabel("View $_name's cover image");
      expect(open, findsOneWidget);

      // The ICR Mentor pill sits over the cover and still says what it means.
      await tester.tap(find.text('ICR Mentor'));
      await tester.pump();
      expect(find.textContaining('ICR Mentor: Srikanth is listed'), findsOneWidget);
      expect(find.byTooltip('Close'), findsNothing);

      await tester.tap(open);
      await tester.pumpAndSettle();
      expect(find.byTooltip('Close'), findsOneWidget);
      expect(find.bySemanticsLabel("$_name's cover image"), findsOneWidget);
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();

      await pumpApi(tester, _routes());
      expect(find.bySemanticsLabel("View $_name's cover image"), findsNothing);
    });

    testWidgets('no ongoing plan anywhere: not on the page, not as a row, not in a session sheet', (tester) async {
      await pumpDemo(tester);
      for (final text in [
        'ONGOING PLAN',
        'FLAGSHIP COHORT',
        'Apply for Pro Mentorship',
        'Pro Mentorship Tier',
        'Plans',
      ]) {
        expect(find.text(text), findsNothing, reason: text);
      }
      await tester.tap(find.text('Offerings'));
      await tester.pumpAndSettle();
      for (final text in ['ONGOING PLAN', 'Apply for Pro Mentorship', 'Pro Mentorship Tier', 'Subscribe', 'Plans']) {
        expect(find.text(text), findsNothing, reason: text);
      }
      await tester.tap(find.text('"What\'s going wrong?" Discovery Call'));
      await tester.pumpAndSettle();
      Finder sheetBar(String text) => find.descendant(of: find.byType(OfferingSheetBar), matching: find.text(text));
      expect(sheetBar('Plans'), findsNothing);
      expect(sheetBar('Starts at '), findsNothing);
      // A free session's bar: its own price.
      expect(sheetBar('Price '), findsOneWidget);
      expect(sheetBar('Free'), findsOneWidget);
      expect(sheetBar('Trial: ₹0'), findsOneWidget);
      expect(sheetBar('The mentor sets the time'), findsOneWidget);
      expect(sheetBar('Book Trial (₹0)'), findsOneWidget, reason: 'the free session is booked from its sheet');
    });

    testWidgets('demo: Similar Mentors on the bundled photos, the credentials, and Request Mentoring', (tester) async {
      final hops = _Hops();
      await pumpDemo(tester, navigation: hops.navigation);
      expect(find.text('Arjun Mehta'), findsOneWidget);
      expect(find.text('Certified Supply Chain Professional (CSCP)'), findsOneWidget);
      expect(find.text('ASCM · 2019'), findsOneWidget);
      expect(find.text('PMP'), findsOneWidget);
      expect(find.text('CSCP'), findsNothing);
      expect(inHero(find.text('Request Mentoring')), findsOneWidget);
    });

    testWidgets(
      "an offering sheet's refusal is drawn on the sheet; a sent request's note outlives it; nothing is paid",
      (tester) async {
        final paid = <String>[];
        PaymentServices.pay = (context, {required action, required fields, String title = ''}) async {
          paid.add(action);
          return PaymentOutcome.failure;
        };
        addTearDown(PaymentServices.reset);
        Finder inSheet(Finder f) => find.descendant(of: find.byType(DetailSheetFrame), matching: f);
        Future<void> openAndPress() async {
          await tester.tap(find.text('Career Reset').first);
          await tester.pumpAndSettle();
          expect(find.byType(OfferingSheetBar), findsOneWidget);
          await tester.tap(find.descendant(of: find.byType(OfferingSheetBar), matching: find.byType(InkWell)));
          await tester.pumpAndSettle();
        }

        const refusal = 'You have already asked for this programme.';
        final refusing = _Api(_routes()..['POST /mentor-plans/pl2/request'] = ((_) => (400, '{"message":"$refusal"}')));
        await pumpApi(tester, const {}, api: refusing, tab: ProfileTab.offerings);
        await openAndPress();
        expect(refusing.calls, contains('POST /mentor-plans/pl2/request'));
        // Where the member is looking: on the sheet, which stays open, never on the page under its scrim.
        expect(find.byType(OfferingSheetBar), findsOneWidget);
        expect(inSheet(find.text(refusal)), findsOneWidget);
        expect(find.text(refusal), findsOneWidget);

        // A sent request closes the sheet; its note is on the page, which outlives it.
        final accepting = _Api(
          _routes()
            ..['POST /mentor-plans/pl2/request'] = ((_) => {
              'ok': true,
              'subscriptionId': 'sub1',
              'status': 'PENDING_MENTOR',
            }),
        );
        await pumpApi(tester, const {}, api: accepting, tab: ProfileTab.offerings);
        await openAndPress();
        expect(find.byType(OfferingSheetBar), findsNothing);
        expect(find.text('Request sent. Once Srikanth accepts, you pay from My Mentoring Sessions.'), findsOneWidget);
        expect(paid, isEmpty);
      },
    );

    testWidgets('the default hand-overs: Report raises a Mentorship request about this profile and opens it; View '
        'opens that mentor in the app; Explore All opens the app\'s Find Mentors', (tester) async {
      final urls = _launches(tester);
      final pages = <Uri>[];
      SiteRoutes.resolver = (uri) =>
          (context) async => pages.add(uri);
      addTearDown(() => SiteRoutes.resolver = null);
      final api = _Api(
        _routes()
          ..['GET /mentorship/mentors/m2'] = ((_) => _mentor({
            'id': 'm2',
            'user': {'id': 'u-m2', 'firstName': 'Arjun', 'lastName': 'Mehta', 'avatarUrl': null},
          }))
          ..['POST /support/tickets'] = ((_) => {'id': 't9', 'reference': 90}),
      );
      await pumpApi(tester, const {}, api: api);

      await tapText(tester, find.text('Report a Problem with This Mentor'));
      expect(find.text('Get Help from ICR'), findsOneWidget);
      await tester.enterText(find.byKey(const Key('raise.subject')), 'Profile looks wrong');
      await tester.enterText(find.byKey(const Key('raise.body')), 'The listed sessions do not match the bio.');
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('sheet.save')));
      await tester.pumpAndSettle();
      expect(api.bodies['POST /support/tickets'], {
        'subject': 'Profile looks wrong',
        'category': 'MENTORSHIP',
        'body': 'The listed sessions do not match the bio.',
        'contextType': 'MENTOR',
        'contextId': 'm1',
      });
      expect(find.byType(TicketScreen), findsOneWidget, reason: 'the new request opens, as on the website');
      expect(api.calls, contains('GET /support/tickets/t9'));

      await pumpApi(tester, const {}, api: api);
      await tapText(tester, find.text('View').first);
      expect(api.calls, contains('GET /mentorship/mentors/m2'));
      expect(find.byType(MentorProfileScreen, skipOffstage: false), findsNWidgets(2));
      expect(find.text('Arjun Mehta'), findsWidgets);

      await pumpApi(tester, const {}, api: api);
      await tapText(tester, find.text('Explore All'));
      expect(pages.map((u) => u.path), ['/mentorship/mentors'], reason: "the app's own screen for the directory");
      expect(urls, isEmpty, reason: 'never the browser');
    });

    testWidgets('?request=1 survives a failed first load: Try Again loads the profile and the request opens', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(780, 3400);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      var reads = 0;
      final routes = _routes()
        ..['GET /mentorship/mentors/m1'] = ((_) =>
            ++reads == 1 ? (500, '{"message":"Down for a moment."}') : _mentor());
      await tester.pumpWidget(
        Provider<ApiClient>.value(
          value: _client(_Api(routes)),
          child: MaterialApp(
            theme: buildAppTheme(),
            home: Builder(builder: (context) => mentorProfileRoute(context, 'm1', openRequest: true)),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Unable to Load This Mentor'), findsOneWidget);
      expect(find.text('Ask Srikanth to Mentor You'), findsNothing);

      await tester.tap(find.text('Try Again'));
      await tester.pumpAndSettle();
      expect(reads, 2);
      expect(find.text('Ask Srikanth to Mentor You'), findsOneWidget);
      // Still once only: a refresh after it is closed opens nothing.
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      expect(find.text('Ask Srikanth to Mentor You'), findsNothing);
    });

    testWidgets('Request Pending is the quiet button with no glyph, as the website draws it; only Request Mentoring '
        'carries the calendar', (tester) async {
      Color fillOf(Finder label) =>
          tester.widget<Material>(find.ancestor(of: label, matching: find.byType(Material)).first).color!;
      await pumpApi(
        tester,
        _routes(profile: _viewer({'canRequest': false, 'blocker': 'REQUEST_PENDING', 'pendingRequestId': 'r1'})),
      );
      for (final where in [inHero, inBar]) {
        final label = where(find.text('Request Pending'));
        expect(label, findsOneWidget);
        expect(fillOf(label), Colors.white, reason: 'quiet, not the filled ask');
        expect(where(find.byIcon(LucideIcons.calendar)), findsNothing);
        expect(tester.widget<Text>(label).style?.color, isNot(Colors.white));
      }

      await pumpApi(tester, _routes());
      for (final where in [inHero, inBar]) {
        final label = where(find.text('Request Mentoring'));
        expect(fillOf(label), AppColors.primary);
        expect(where(find.byIcon(LucideIcons.calendar)), findsOneWidget);
      }

      for (final (viewer, text) in [
        ({'canRequest': false, 'mentorshipId': 'ms1'}, 'Open Our Mentorship'),
        ({'canRequest': false, 'blocker': 'NO_MENTEE_PROFILE'}, 'Set My Goals First'),
        ({'canRequest': false, 'blocker': 'PLAN_LIMIT'}, 'View Plans'),
      ]) {
        await pumpApi(tester, _routes(profile: _viewer(viewer)));
        for (final where in [inHero, inBar]) {
          expect(fillOf(where(find.text(text))), AppColors.primary, reason: text);
          expect(where(find.byIcon(LucideIcons.calendar)), findsNothing, reason: text);
        }
      }
    });
  });
}
