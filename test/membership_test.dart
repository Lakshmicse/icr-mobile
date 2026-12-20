import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/api/api_client.dart';
import 'package:icr_mobile/features/payments/payment_screen.dart';
import 'package:icr_mobile/core/api/api_error.dart';
import 'package:icr_mobile/core/auth/token_store.dart';
import 'package:icr_mobile/core/theme/app_theme.dart';
import 'package:icr_mobile/core/widgets/buttons.dart';
import 'package:icr_mobile/core/widgets/chips.dart';
import 'package:icr_mobile/features/contact/contact_screen.dart';
import 'package:icr_mobile/features/membership/api_membership_repository.dart';
import 'package:icr_mobile/features/membership/demo_membership_repository.dart';
import 'package:icr_mobile/features/membership/membership_controller.dart';
import 'package:icr_mobile/features/membership/membership_format.dart';
import 'package:icr_mobile/features/membership/membership_models.dart';
import 'package:icr_mobile/features/membership/membership_repository.dart';
import 'package:icr_mobile/features/membership/membership_screen.dart';
import 'package:provider/provider.dart';

import 'helpers/fonts.dart';

/// Plans and a held plan under the test's control, recording every checkout.
class _Plans implements MembershipRepository {
  _Plans({
    this.held,
    this.canBuy = true,
    this.reason,
    this.refusal,
    this.gateway = false,
    this.plansError,
    this.tabs = const [
      MembershipAudience.seeker,
      MembershipAudience.mentor,
      MembershipAudience.supplier,
      MembershipAudience.company,
      MembershipAudience.institution,
    ],
    this.tabsError = false,
    this.nothingOnSale = const {},
  });

  MySubscription? held;
  bool canBuy;
  String? reason;

  /// The ladders the member has a chip for, as the repository names them.
  List<MembershipAudience> tabs;

  /// Make reading the ladders fail.
  bool tabsError;

  /// Ladders with no plan on sale: their catalogue answers with nothing.
  Set<MembershipAudience> nothingOnSale;

  /// The API's refusal of a checkout, when set.
  String? refusal;

  /// Answer a checkout with a gateway form instead of activating.
  bool gateway;
  String? plansError;
  final checkouts = <String>[];
  int planReads = 0;
  int mineReads = 0;
  int tabReads = 0;

  static const _silverPrice = PlanPrice(id: 'price-silver', months: 12, pricePaisa: 499900);
  static const _goldPrice = PlanPrice(id: 'price-gold', months: 12, pricePaisa: 1299900, compareAtPaisa: 1499900);

  List<MembershipPlan> ladder(MembershipAudience a) => [
    MembershipPlan(
      id: 'free',
      name: 'Free',
      tier: 'FREE',
      audience: a,
      prices: const [PlanPrice(id: 'price-free', months: 12, pricePaisa: 0)],
      benefits: const [PlanBenefit(key: 'profile', text: 'A public profile')],
    ),
    MembershipPlan(
      id: 'silver',
      name: 'Silver',
      tier: 'SILVER',
      audience: a,
      description: 'For the active.',
      prices: const [_silverPrice],
      benefits: const [
        PlanBenefit(key: 'apply', text: '30 applications a month'),
        PlanBenefit(key: 'hidden', text: 'Nothing here', shown: false),
      ],
    ),
    MembershipPlan(
      id: 'gold',
      name: 'Gold',
      tier: 'GOLD',
      audience: a,
      prices: const [_goldPrice],
      benefits: const [
        PlanBenefit(key: 'apply', text: 'Unlimited applications'),
        PlanBenefit(key: 'manager', text: 'A named account manager', term: true),
      ],
    ),
    MembershipPlan(id: 'enterprise', name: 'Enterprise', tier: 'ENTERPRISE', audience: a, contactSales: true),
  ];

  @override
  Future<List<MembershipAudience>> audiences() async {
    tabReads++;
    if (tabsError) throw ApiError('The ladders could not be read.', statusCode: 500);
    return tabs;
  }

  @override
  Future<List<MembershipPlan>> plans(MembershipAudience audience) async {
    planReads++;
    if (plansError != null) throw ApiError(plansError!, statusCode: 500);
    return nothingOnSale.contains(audience) ? const [] : ladder(audience);
  }

  @override
  Future<MyPlan> mine(MembershipAudience audience) async {
    mineReads++;
    return MyPlan(
      audience: audience,
      tier: held?.tier ?? 'FREE',
      subscription: held,
      renewal: held == null ? null : const RenewalQuote(priceId: 'price-silver', totalPaisa: 589882),
      canBuy: canBuy,
      reason: reason,
    );
  }

  @override
  Future<MembershipHistory> history(MembershipAudience audience) async => MembershipHistory(
    audience: audience,
    terms: [
      MembershipTerm(
        id: 't1',
        planName: 'Silver',
        tier: 'SILVER',
        status: 'ACTIVE',
        startsAt: DateTime(2026, 3, 12),
        endsAt: DateTime(2027, 3, 11),
        totalPaisa: 589882,
      ),
      MembershipTerm(
        id: 't0',
        planName: 'Free',
        tier: 'FREE',
        status: 'EXPIRED',
        startsAt: DateTime(2025, 1, 1),
        endsAt: DateTime(2026, 3, 11),
        end: 'CHANGED_PLAN',
      ),
    ],
  );

  @override
  Future<CheckoutOutcome> checkout(String priceId) async {
    checkouts.add(priceId);
    if (refusal != null) throw ApiError(refusal!, statusCode: 409);
    if (gateway) {
      return const CheckoutOutcome(
        subscriptionId: 's2',
        gatewayAction: 'https://test.payu.in/_payment',
        fields: {'key': 'k'},
      );
    }
    final plan = ladder(MembershipAudience.seeker).firstWhere((p) => p.prices.any((x) => x.id == priceId));
    held = MySubscription(id: 's1', planId: plan.id, planName: plan.name, tier: plan.tier, status: 'ACTIVE');
    return const CheckoutOutcome(subscriptionId: 's1', devActivated: true);
  }
}

class _NoTokens extends TokenStore {
  @override
  Future<String?> accessToken() async => 'token';
  @override
  Future<String?> refreshToken() async => null;
}

/// Answers the two reads that decide the chips, as the API does: `/subscriptions/catalogue`
/// (a plan on sale for each audience named) and `/subscriptions/me/all` (what the member
/// holds and may buy on every ladder).
class _MembershipApi implements HttpClientAdapter {
  _MembershipApi({required this.onSale, required this.memberships, this.catalogueFails = false, this.meFails = false});

  /// The API keys of the audiences with a plan on sale.
  final List<String> onSale;
  final List<Map<String, Object?>> memberships;
  final bool catalogueFails;
  final bool meFails;

  static final _json = {
    Headers.contentTypeHeader: [Headers.jsonContentType],
  };

  /// What `/me/all` says about one ladder: held when [held], else free to buy or not.
  static Map<String, Object?> ladder(String audience, {bool canBuy = true, bool held = false}) => {
    'audience': audience,
    'canBuy': canBuy,
    'reason': canBuy ? null : 'Not sold to your kind of account.',
    'subscription': held ? {'id': 's1', 'planId': 'p1', 'tier': 'SILVER', 'status': 'ACTIVE'} : null,
    'tier': held ? 'SILVER' : 'FREE',
  };

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    switch (options.path) {
      case '/subscriptions/catalogue':
        if (catalogueFails) return ResponseBody.fromString('{"message":"down"}', 500, headers: _json);
        return ResponseBody.fromString(
          jsonEncode({
            'plans': [
              for (final a in onSale) {'id': 'plan-$a', 'audience': a, 'name': 'Free', 'tier': 'FREE'},
            ],
          }),
          200,
          headers: _json,
        );
      case '/subscriptions/me/all':
        if (meFails) return ResponseBody.fromString('{"message":"down"}', 500, headers: _json);
        return ResponseBody.fromString(jsonEncode({'memberships': memberships}), 200, headers: _json);
    }
    return ResponseBody.fromString('{"message":"Not found"}', 404, headers: _json);
  }

  @override
  void close({bool force = false}) {}
}

ApiMembershipRepository _apiRepository(_MembershipApi api) {
  final client = ApiClient(tokens: _NoTokens(), baseUrl: 'http://api.test/api/v1');
  client.dio.httpClientAdapter = api;
  return ApiMembershipRepository(api: client);
}

/// What the contact form reads and sends, for a plan's Contact Us: the signed-in member (`GET /auth/me`), the
/// bell, and every message posted (`POST /contact`).
class _ContactApi implements HttpClientAdapter {
  final posted = <Map<String, dynamic>>[];

  static final _json = {
    Headers.contentTypeHeader: [Headers.jsonContentType],
  };

  ApiClient client() {
    final client = ApiClient(tokens: _NoTokens(), baseUrl: 'http://api.test/api/v1');
    client.dio.httpClientAdapter = this;
    return client;
  }

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    switch ('${options.method} ${options.path}') {
      case 'GET /auth/me':
        return ResponseBody.fromString(
          jsonEncode({
            'id': 'u1',
            'email': 'buyer@icr.dev',
            'firstName': 'Bharat',
            'lastName': 'Buyer',
            'role': 'PROFESSIONAL',
            'phone': '+919879879898',
          }),
          200,
          headers: _json,
        );
      case 'GET /notifications/unread-count':
        return ResponseBody.fromString('{"unread":0}', 200, headers: _json);
      case 'POST /contact':
        posted.add((options.data as Map).cast<String, dynamic>());
        return ResponseBody.fromString('{"id":"lead-1"}', 201, headers: _json);
    }
    return ResponseBody.fromString('{"message":"Not found"}', 404, headers: _json);
  }

  @override
  void close({bool force = false}) {}
}

/// Records what the app hands to the browser.
class _Launches {
  final urls = <String>[];

  void install() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/url_launcher'),
      (call) async {
        if (call.method == 'launch') urls.add((call.arguments as Map)['url'] as String);
        return true;
      },
    );
  }

  void remove() => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
    const MethodChannel('plugins.flutter.io/url_launcher'),
    null,
  );
}

void main() {
  setUpAll(loadAppFonts);

  late _Launches launches;
  setUp(() => launches = _Launches()..install());
  tearDown(() => launches.remove());

  group('the models', () {
    test('a page of the website names its ladder', () {
      MembershipAudience? of(String s) => MembershipAudience.fromSitePath(Uri.parse('https://icr.org.in$s'));
      expect(of('/pricing/supplier'), MembershipAudience.supplier);
      expect(of('/pricing/corporate'), MembershipAudience.company);
      expect(of('/career/plans'), MembershipAudience.seeker);
      expect(of('/membership/history?audience=MENTOR'), MembershipAudience.mentor);
      expect(of('/pricing'), isNull);
      expect(of('/pricing/nothing'), isNull);
    });

    test('rupees group the Indian way and keep paise only when there are some', () {
      expect(rupees(499900), '₹4,999');
      expect(rupees(10000000), '₹1,00,000');
      expect(rupees(589882), '₹5,898.82');
      expect(rupees(0), '₹0');
    });

    test('a plan leads with its annual term, else the shortest; one with no price has none', () {
      const plan = MembershipPlan(
        id: 'p',
        name: 'P',
        tier: 'GOLD',
        audience: MembershipAudience.seeker,
        prices: [
          PlanPrice(id: 'm6', months: 6, pricePaisa: 100),
          PlanPrice(id: 'y', months: 12, pricePaisa: 150),
          PlanPrice(id: 'm1', months: 1, pricePaisa: 20),
        ],
      );
      expect(plan.headlineTerm?.id, 'y');
      const noYear = MembershipPlan(
        id: 'p',
        name: 'P',
        tier: 'GOLD',
        audience: MembershipAudience.seeker,
        prices: [
          PlanPrice(id: 'm6', months: 6, pricePaisa: 100),
          PlanPrice(id: 'm1', months: 1, pricePaisa: 20),
        ],
      );
      expect(noYear.headlineTerm?.id, 'm1');
      expect(const MembershipPlan(id: 'p', name: 'P', tier: 'GOLD', audience: null).headlineTerm, isNull);
    });

    test('the catalogue and the member\'s plan parse from the API\'s shapes', () {
      final plan = MembershipPlan.fromJson({
        'id': 'p1',
        'name': 'Standard',
        'tier': 'SILVER',
        'audience': 'SUPPLIER',
        'contactSales': false,
        'prices': [
          {'id': 'pr1', 'billingPeriodMonths': 12, 'pricePaisa': 499900, 'active': true},
        ],
        'benefits': [
          {'key': 'rfq.bids', 'text': '20 bids a month', 'shown': true, 'style': 'benefit', 'headline': true},
          {'key': 'am', 'text': 'Account manager', 'shown': true, 'style': 'term', 'headline': false},
        ],
      });
      expect(plan.audience, MembershipAudience.supplier);
      expect(plan.features.map((b) => b.text), ['20 bids a month']);
      expect(plan.terms.map((b) => b.text), ['Account manager']);
      final mine = MyPlan.fromJson({
        'subscription': {
          'id': 's',
          'planId': 'p1',
          'status': 'ACTIVE',
          'currentPeriodEnd': '2027-03-11T18:29:59.000Z',
          'cancelAtPeriodEnd': false,
          'autoRenew': false,
          'plan': {'id': 'p1', 'name': 'Standard', 'tier': 'SILVER', 'audience': 'SUPPLIER'},
        },
        'tier': 'SILVER',
        'audience': 'SUPPLIER',
        'renewal': {'priceId': 'pr1', 'totalPaisa': 589882, 'priceChanged': true},
        'canBuy': false,
        'reason': 'Create a company first.',
      }, fallback: MembershipAudience.seeker);
      expect(mine.subscription?.planName, 'Standard');
      expect(mine.renewal?.totalPaisa, 589882);
      expect(mine.canBuy, isFalse);
      expect(mine.reason, 'Create a company first.');
    });
  });

  group('the controller', () {
    test('reads the ladder and the plan held; switching the ladder reads again', () async {
      final repo = _Plans();
      final c = MembershipController(repo, audience: MembershipAudience.supplier);
      await c.start();
      expect(c.plans.map((p) => p.name), ['Free', 'Silver', 'Gold', 'Enterprise']);
      expect(c.mine?.audience, MembershipAudience.supplier);
      expect(c.isCurrent(c.plans.first), isTrue, reason: 'nothing held: the free rung is the current one');
      c.setAudience(MembershipAudience.mentor);
      await Future<void>.delayed(Duration.zero);
      expect(c.audience, MembershipAudience.mentor);
      expect(repo.planReads, 2);
    });

    test('the chips are the ladders the member has, plus the one they opened on; never Learning', () async {
      final c = MembershipController(
        _Plans(tabs: const [MembershipAudience.seeker, MembershipAudience.institution]),
        audience: MembershipAudience.seeker,
      );
      expect(c.tabs, [MembershipAudience.seeker], reason: 'until they are read: only the ladder the screen opened on');
      await c.start();
      expect(c.tabs, [MembershipAudience.seeker, MembershipAudience.institution]);
      expect(c.tabs, isNot(contains(MembershipAudience.learning)));
    });

    test(
      'a ladder with plans on sale stays on show when a link opens it, even if it is not one of the member\'s',
      () async {
        final c = MembershipController(
          _Plans(tabs: const [MembershipAudience.seeker]),
          audience: MembershipAudience.supplier,
        );
        await c.start();
        expect(c.audience, MembershipAudience.supplier);
        expect(c.tabs, [MembershipAudience.seeker, MembershipAudience.supplier]);
      },
    );

    test(
      'opened on a ladder with nothing on sale that is not theirs (a link to Learning), it moves to their first',
      () async {
        final repo = _Plans(
          tabs: const [MembershipAudience.seeker, MembershipAudience.company],
          nothingOnSale: {MembershipAudience.learning},
        );
        final c = MembershipController(repo, audience: MembershipAudience.learning);
        await c.start();
        expect(c.audience, MembershipAudience.seeker);
        expect(c.tabs, [MembershipAudience.seeker, MembershipAudience.company]);
        expect(c.plans, isNotEmpty);
        expect(c.mine?.audience, MembershipAudience.seeker);
        expect(c.loading, isFalse);
      },
    );

    test('when the ladders cannot be read the chips stay at the one opened on and the plans still show', () async {
      final c = MembershipController(_Plans(tabsError: true), audience: MembershipAudience.supplier);
      await c.start();
      expect(c.tabs, [MembershipAudience.supplier]);
      expect(c.plans, isNotEmpty);
      expect(c.error, isNull);
    });

    test('switching ladder does not read the member\'s ladders again; a refresh does', () async {
      final repo = _Plans();
      final c = MembershipController(repo);
      await c.start();
      expect(repo.tabReads, 1);
      c.setAudience(MembershipAudience.mentor);
      await Future<void>.delayed(Duration.zero);
      expect(repo.tabReads, 1);
      await c.refresh();
      expect(repo.tabReads, 2);
    });

    test('choosing a plan sends its annual price; the API activating it marks it current', () async {
      final repo = _Plans();
      final c = MembershipController(repo);
      await c.start();
      await c.choose(c.plans[2]);
      expect(repo.checkouts, ['price-gold']);
      expect(c.message, "You're on Gold.");
      expect(c.isCurrent(c.plans[2]), isTrue);
      expect(c.busyPriceId, isNull);
    });

    test('a refusal is shown in the API\'s words; a gateway form hands over to the website', () async {
      final repo = _Plans(refusal: 'Your next term on Gold is already paid for.');
      final c = MembershipController(repo);
      await c.start();
      await c.choose(c.plans[1]);
      expect(c.message, 'Your next term on Gold is already paid for.');
      repo
        ..refusal = null
        ..gateway = true;
      await c.choose(c.plans[1]);
      expect(c.gateway?.gatewayAction, 'https://test.payu.in/_payment');
      expect(c.message, 'Complete the payment to start Silver.');
    });

    test('the free rung, the plan held and a plan with no price are never bought', () async {
      final repo = _Plans(
        held: const MySubscription(id: 's', planId: 'silver', planName: 'Silver', tier: 'SILVER', status: 'ACTIVE'),
      );
      final c = MembershipController(repo);
      await c.start();
      await c.choose(c.plans[0]);
      await c.choose(c.plans[1]);
      await c.choose(c.plans[3]);
      expect(repo.checkouts, isEmpty);
      await c.renew();
      expect(repo.checkouts, ['price-silver']);
    });
  });

  group('which ladders get a chip (the API repository)', () {
    test('one the member holds, or may buy on and has a plan on sale; in the website\'s order', () async {
      final repo = _apiRepository(
        _MembershipApi(
          onSale: const ['SEEKER', 'SUPPLIER', 'COMPANY', 'INSTITUTION'],
          memberships: [
            _MembershipApi.ladder('SEEKER'),
            // May buy, but no plan is on sale.
            _MembershipApi.ladder('MENTOR'),
            // On sale, but not sold to this member.
            _MembershipApi.ladder('SUPPLIER', canBuy: false),
            _MembershipApi.ladder('COMPANY', canBuy: false),
            // Nothing on sale, but they still hold a plan on it.
            _MembershipApi.ladder('LEARNING', canBuy: false, held: true),
            _MembershipApi.ladder('INSTITUTION'),
          ],
        ),
      );
      expect(await repo.audiences(), [
        MembershipAudience.seeker,
        MembershipAudience.learning,
        MembershipAudience.institution,
      ]);
    });

    test('Learning is not shown to someone who may buy there when nothing is on sale', () async {
      final repo = _apiRepository(
        _MembershipApi(
          onSale: const ['SEEKER'],
          memberships: [_MembershipApi.ladder('SEEKER'), _MembershipApi.ladder('LEARNING')],
        ),
      );
      expect(await repo.audiences(), [MembershipAudience.seeker]);
    });

    test('when the catalogue cannot be read nothing they may buy on is hidden for want of it', () async {
      final repo = _apiRepository(
        _MembershipApi(
          onSale: const [],
          catalogueFails: true,
          memberships: [
            _MembershipApi.ladder('SEEKER'),
            _MembershipApi.ladder('MENTOR'),
            _MembershipApi.ladder('SUPPLIER', canBuy: false),
          ],
        ),
      );
      expect(await repo.audiences(), [MembershipAudience.seeker, MembershipAudience.mentor]);
    });

    test('when the member\'s own ladders cannot be read it says so, and the screen keeps to its own ladder', () async {
      final repo = _apiRepository(_MembershipApi(onSale: const ['SEEKER'], memberships: const [], meFails: true));
      await expectLater(repo.audiences(), throwsA(isA<ApiError>()));
    });
  });

  group('the screen', () {
    Future<_Plans> pump(
      WidgetTester tester, {
      _Plans? repo,
      MembershipAudience audience = MembershipAudience.seeker,
      ApiClient? api,
    }) async {
      tester.view.physicalSize = const Size(780, 4000);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      final plans = repo ?? _Plans();
      // The API client sits above the app, so a pushed route (the contact form) finds it.
      await tester.pumpWidget(
        Provider<ApiClient>.value(
          value: api ?? ApiClient(tokens: _NoTokens(), baseUrl: 'http://api.test/api/v1'),
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: buildAppTheme(),
            home: MembershipScreen(audience: audience, repository: plans, onBack: () {}),
          ),
        ),
      );
      await tester.pumpAndSettle();
      return plans;
    }

    testWidgets('shows the ladder\'s chips, the tagline, Your plan and a card per plan with what it includes', (
      tester,
    ) async {
      await pump(tester, audience: MembershipAudience.supplier);
      expect(find.text('Membership'), findsOneWidget);
      expect(find.byKey(const ValueKey('audience-professional')), findsOneWidget);
      expect(find.byKey(const ValueKey('audience-supplier')), findsOneWidget);
      // The row scrolls: the last ladder is off the edge until it is dragged in.
      await tester.drag(find.byKey(const ValueKey('audience-professional')), const Offset(-600, 0));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('audience-institution')), findsOneWidget);
      expect(find.text('Showcase. Connect. Grow.'), findsOneWidget);
      expect(find.byKey(const ValueKey('membership-your-plan')), findsOneWidget);
      expect(find.text('YOUR MARKETPLACE PLAN'), findsOneWidget);
      expect(find.text('₹4,999'), findsOneWidget);
      expect(find.text('/year + GST'), findsNWidgets(2));
      expect(find.text('₹14,999'), findsOneWidget, reason: 'the compare-at price, struck through');
      expect(find.text('30 applications a month'), findsOneWidget);
      expect(find.text('Nothing here'), findsNothing, reason: 'a value the API does not show');
      expect(find.text('SERVICE TERMS'), findsOneWidget);
      expect(find.text('Custom Pricing'), findsOneWidget);
      expect(find.text('Contact Us'), findsOneWidget);
      expect(find.text('YOURS'), findsOneWidget, reason: 'the free rung, with nothing held');
      expect(find.text('Select Silver'), findsOneWidget);
      expect(find.text('Select Gold'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a chip switches the ladder', (tester) async {
      final repo = await pump(tester);
      await tester.tap(find.byKey(const ValueKey('audience-mentor')));
      await tester.pumpAndSettle();
      expect(find.text('Guide. Influence. Lead.'), findsOneWidget);
      expect(repo.planReads, 2);
    });

    testWidgets('has no chip for a ladder that is not sold or that the member cannot buy on', (tester) async {
      await pump(tester, repo: _Plans(tabs: const [MembershipAudience.seeker]));
      expect(find.byKey(const ValueKey('audience-professional')), findsOneWidget);
      for (final slug in ['learning', 'institution', 'supplier', 'corporate', 'mentor']) {
        expect(find.byKey(ValueKey('audience-$slug')), findsNothing, reason: slug);
      }
      expect(find.text('Learning'), findsNothing);
      expect(find.text('Partner Institution'), findsNothing);
      expect(find.text('No Plans on Sale Yet'), findsNothing);
    });

    testWidgets('a link to Learning opens the member\'s first ladder, with no Learning chip', (tester) async {
      await pump(
        tester,
        repo: _Plans(
          tabs: const [MembershipAudience.seeker, MembershipAudience.company],
          nothingOnSale: {MembershipAudience.learning},
        ),
        audience: MembershipAudience.learning,
      );
      expect(find.byKey(const ValueKey('audience-learning')), findsNothing);
      expect(find.text('Learn. Connect. Grow.'), findsOneWidget, reason: 'the Professional ladder');
      expect(find.text('Assess. Learn. Certify.'), findsNothing);
      expect(find.text('No Plans on Sale Yet'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Choose starts the checkout and, activated on the spot, says so and marks the plan', (tester) async {
      final repo = await pump(tester);
      await tester.tap(find.byKey(const ValueKey('plan-choose-gold')));
      await tester.pumpAndSettle();
      expect(repo.checkouts, ['price-gold']);
      expect(find.text("You're on Gold."), findsOneWidget);
      expect(
        find.descendant(of: find.byKey(const ValueKey('plan-gold')), matching: find.text('YOURS')),
        findsOneWidget,
      );
      expect(find.text('Current Plan'), findsOneWidget);
      await tester.tap(find.byTooltip('Dismiss'));
      await tester.pumpAndSettle();
      expect(find.text("You're on Gold."), findsNothing);
    });

    testWidgets('a refusal shows the API\'s sentence and keeps the card as it was', (tester) async {
      final repo = await pump(tester, repo: _Plans(refusal: 'Gold would replace a plan you have already paid for.'));
      await tester.tap(find.byKey(const ValueKey('plan-choose-gold')));
      await tester.pumpAndSettle();
      expect(find.text('Gold would replace a plan you have already paid for.'), findsOneWidget);
      expect(find.text('Select Gold'), findsOneWidget);
      expect(repo.checkouts, ['price-gold']);
    });

    testWidgets("a gateway checkout is paid in the app's own payment view, never on the website", (tester) async {
      final paid = <String>[];
      PaymentServices.pay = (_, {required action, required fields, title = 'Payment'}) async {
        paid.add('$title → $action');
        return PaymentOutcome.success;
      };
      addTearDown(PaymentServices.reset);
      await pump(tester, repo: _Plans(gateway: true));
      await tester.tap(find.byKey(const ValueKey('plan-choose-silver')));
      await tester.pumpAndSettle();
      expect(paid, ['Pay for Your Plan → https://test.payu.in/_payment']);
      expect(launches.urls, isEmpty, reason: 'the payment never leaves the app');
      expect(find.text('Payment received. Your plan is open.'), findsOneWidget);
    });

    testWidgets('a member who cannot buy here reads why, with no buttons', (tester) async {
      await pump(tester, repo: _Plans(canBuy: false, reason: 'These plans are bought by a company.'));
      expect(find.byKey(const ValueKey('membership-eligibility')), findsOneWidget);
      expect(find.text('These plans are bought by a company.'), findsOneWidget);
      expect(find.byKey(const ValueKey('membership-your-plan')), findsNothing);
      expect(find.byKey(const ValueKey('plan-choose-gold')), findsNothing);
      expect(find.text('Contact Us'), findsOneWidget, reason: 'a conversation is always open');
    });

    testWidgets('a held plan shows its end, renews at today\'s price and opens its history', (tester) async {
      final repo = await pump(
        tester,
        repo: _Plans(
          held: MySubscription(
            id: 's',
            planId: 'silver',
            planName: 'Silver',
            tier: 'SILVER',
            status: 'ACTIVE',
            currentPeriodEnd: DateTime(2027, 3, 11),
          ),
        ),
      );
      expect(find.text('Ends 11 Mar 2027'), findsOneWidget);
      expect(find.widgetWithText(PrimaryButton, 'Renew for ₹5,898.82'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('membership-renew')));
      await tester.pumpAndSettle();
      expect(repo.checkouts, ['price-silver']);
      await tester.tap(find.byKey(const ValueKey('membership-history')));
      await tester.pumpAndSettle();
      expect(find.byType(MembershipHistoryScreen), findsOneWidget);
      expect(find.text('Running · 12 Mar 2026 – 11 Mar 2027'), findsOneWidget);
      expect(find.text('Changed Plan · 1 Jan 2025 – 11 Mar 2026'), findsOneWidget);
      expect(find.text('₹5,898.82'), findsOneWidget);
      expect(find.text('Free'), findsWidgets);
    });

    testWidgets('Contact Us opens the contact form naming the plan, on Something Else, and it sends topic OTHER', (
      tester,
    ) async {
      // B6: the app sent MEMBERSHIP, which the API has refused since 9 Nov 2026. The website's "Talk to us"
      // (`/contact?topic=MEMBERSHIP&plan=`) lands on OTHER (`contactTopicFor`).
      final contact = _ContactApi();
      await pump(tester, api: contact.client());
      await tester.tap(find.byKey(const ValueKey('plan-choose-enterprise')));
      await tester.pumpAndSettle();
      expect(find.byType(ContactScreen), findsOneWidget);
      expect(find.textContaining('Professional Enterprise plan'), findsWidgets);
      final selected = [
        for (final chip in tester.widgetList<IcrChip>(
          find.descendant(of: find.byType(ContactScreen), matching: find.byType(IcrChip)),
        ))
          if (chip.tone == ChipTone.primary) chip.label,
      ];
      expect(selected, ['Something Else']);

      await tester.ensureVisible(find.byKey(const ValueKey('contact-send')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('contact-send')));
      await tester.pumpAndSettle();
      expect(contact.posted, hasLength(1));
      expect(contact.posted.single['topic'], 'OTHER');
      expect(contact.posted.single['message'], 'Professional Enterprise plan');
      expect(find.byKey(const ValueKey('contact-sent')), findsOneWidget);
    });

    testWidgets('a failed read says why and Try again reads again; the sample content draws without overflow', (
      tester,
    ) async {
      final repo = await pump(tester, repo: _Plans(plansError: 'Plans are down'));
      expect(find.text('Plans are down'), findsOneWidget);
      repo.plansError = null;
      await tester.tap(find.text('Try Again'));
      await tester.pumpAndSettle();
      expect(find.text('Select Gold'), findsOneWidget);

      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(),
          home: MembershipScreen(
            repository: DemoMembershipRepository(clock: () => DateTime(2026, 10, 27)),
            onBack: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Silver'), findsWidgets);
      expect(tester.takeException(), isNull);
    });
  });
}
