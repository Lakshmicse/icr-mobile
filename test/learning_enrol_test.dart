// LEARN-4 (P11, 11 Dec 2026): a place on a course is taken as the website's enrolment panel takes it
// (`components/learning/course/EnrollPanel.tsx`): the quote, the price line, the button's words, the "Added to Cart"
// sheet, the enrol sheet with its plan place, price lines, discount code and test-mode line, and the checkout.
import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/api/api_client.dart';
import 'package:icr_mobile/core/auth/token_store.dart';
import 'package:icr_mobile/core/store_rules.dart';
import 'package:icr_mobile/core/theme/app_theme.dart';
import 'package:icr_mobile/core/widgets/detail_sheet.dart';
import 'package:icr_mobile/features/contact/contact_controller.dart';
import 'package:icr_mobile/features/contact/contact_models.dart';
import 'package:icr_mobile/features/contact/demo_contact_repository.dart';
import 'package:icr_mobile/features/learning/api_learning_repository.dart';
import 'package:icr_mobile/features/learning/course_sheet.dart';
import 'package:icr_mobile/features/learning/course_sheet_controller.dart';
import 'package:icr_mobile/features/learning/enrol/course_offer.dart';
import 'package:icr_mobile/features/learning/enrol/course_sales.dart';
import 'package:icr_mobile/features/learning/enrol/enrol_flow.dart';
import 'package:icr_mobile/features/learning/learning_controller.dart';
import 'package:icr_mobile/features/learning/learning_format.dart';
import 'package:icr_mobile/features/learning/learning_models.dart';
import 'package:icr_mobile/features/learning/learning_repository.dart';
import 'package:icr_mobile/features/learning/widgets/course_bottom_bar.dart';
import 'package:icr_mobile/features/notifications/demo_notifications_repository.dart';
import 'package:icr_mobile/features/notifications/notifications_repository.dart';
import 'package:icr_mobile/features/payments/checkout_start.dart';
import 'package:icr_mobile/features/payments/payment_screen.dart';
import 'package:provider/provider.dart';

import 'helpers/fonts.dart';
import 'learning_enrol_fakes.dart';

const _provider = CourseProvider(id: 'p1', name: 'Vinfraa Institute', slug: 'vinfraa', verified: true);

/// Before the offer's last day (12 Dec 2026), in India.
final _now = DateTime.utc(2026, 12, 10, 6);

/// A course with one virtual run (from 12 January 2027) at [price] paise, with a [percent] offer ending [ends].
Course _course({
  String code = 'PAID',
  int? price = 1180000,
  num? percent = 10,
  String? ends = '2026-12-12',
  bool full = false,
  bool waitlist = true,
  bool open = true,
  DateTime? closes,
  String? access,
  CourseProvider? provider = _provider,
  MyEnrolment? enrolment,
  bool runs = true,
  bool recorded = false,
}) => Course(
  id: 'c-$code',
  code: code,
  title: 'Course $code',
  provider: provider,
  priceAmount: price,
  access: access ?? (price == null ? 'FREE' : 'PAID'),
  durationLabel: '5 days · 35 hours',
  enrollmentOpen: open,
  enrolment: enrolment,
  recorded: recorded,
  runs: [
    if (runs)
      CourseRun(
        id: 'r1',
        courseId: 'c-$code',
        code: '$code-1',
        title: 'January cohort',
        mode: DeliveryMode.virtual,
        apiMode: 'VIRTUAL',
        startsAt: DateTime(2027, 1, 12, 12),
        endsAt: DateTime(2027, 1, 16, 12),
        enrollmentClosesAt: closes,
        location: 'Live online',
        seatsCapacity: 20,
        seatsRemaining: full ? 0 : 5,
        full: full,
        waitlistEnabled: waitlist,
        priceAmount: price,
        discountPercent: percent,
        discountEndsOn: ends,
      ),
    if (runs)
      CourseRun(
        id: 'r2',
        courseId: 'c-$code',
        code: '$code-2',
        title: 'February cohort',
        mode: DeliveryMode.virtual,
        apiMode: 'VIRTUAL',
        startsAt: DateTime(2027, 2, 9, 12),
        location: 'Live online',
        priceAmount: price,
      ),
  ],
  detailLoaded: true,
);

/// A source that holds the courses but sells nothing (no `CourseSales`): the website with payments not configured.
class _NotSelling implements LearningRepository {
  _NotSelling(this.inner);

  final SellingFake inner;

  @override
  Future<List<Course>> courses() => inner.courses();
  @override
  Future<Course> detail(Course course) => inner.detail(course);
  @override
  Future<List<MyEnrolment>> myEnrolments() => inner.myEnrolments();
  @override
  Future<CourseReviews> reviews(Course course) => inner.reviews(course);
  @override
  Future<MyEnrolment> enrol(Course course, {CourseRun? run}) => inner.enrol(course, run: run);
  @override
  Future<void> withdraw(Course course) => inner.withdraw(course);
  @override
  Future<void> enquire(
    Course course, {
    required String message,
    EnquiryKind kind = EnquiryKind.question,
    String? company,
    int? headcount,
  }) => inner.enquire(course, message: message, kind: kind, company: company, headcount: headcount);
  @override
  Future<BrochureLead> brochureContact() => inner.brochureContact();
  @override
  Future<void> requestBrochure(Course course, BrochureLead lead, {required BrochureIntent intent}) =>
      inner.requestBrochure(course, lead, intent: intent);
  @override
  Future<List<int>> brochureBytes(Course course) => inner.brochureBytes(course);
  @override
  Future<int> unreadNotifications() => inner.unreadNotifications();
  @override
  Uri link(Course course) => inner.link(course);
  @override
  Uri checkoutLink(Course course, CourseRun? run) => inner.checkoutLink(course, run);
}

Future<CourseSheetController> _sheet(LearningRepository repo, Course course, {DateTime? at}) async {
  final sheet = CourseSheetController(repository: repo, seed: course, now: () => at ?? _now);
  await sheet.load();
  return sheet;
}

// --- the API, for the repository's own tests ---------------------------------------------------------------------

class _Tokens extends TokenStore {
  @override
  Future<String?> accessToken() async => 'token';
  @override
  Future<String?> refreshToken() async => null;
}

class _Api implements HttpClientAdapter {
  _Api(this.routes);

  final Map<String, Object Function(RequestOptions options)> routes;
  final calls = <String>[];
  final bodies = <Object?>[];
  final queries = <Map<String, dynamic>>[];

  int count(String route) => calls.where((c) => c == route).length;

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<List<int>>? requestStream, Future<void>? cancel) async {
    final route = '${options.method} ${options.path}';
    calls.add(route);
    bodies.add(options.data);
    queries.add(Map.of(options.queryParameters));
    final answer = routes[route];
    if (answer == null) return ResponseBody.fromString('{"statusCode":404,"message":"Not found"}', 404, headers: _json);
    final result = answer(options);
    if (result is (int, String)) return ResponseBody.fromString(result.$2, result.$1, headers: _json);
    return ResponseBody.fromString(jsonEncode(result), 200, headers: _json);
  }

  static final _json = {
    Headers.contentTypeHeader: [Headers.jsonContentType],
  };

  @override
  void close({bool force = false}) {}
}

ApiLearningRepository _repo(_Api api) {
  final client = ApiClient(tokens: _Tokens(), baseUrl: 'http://api.test/api/v1');
  client.dio.httpClientAdapter = api;
  return ApiLearningRepository(api: client);
}

const _courseJson = <String, Object?>{
  'id': 'c1',
  'kind': 'DEVELOPMENT',
  'code': 'PAID',
  'title': 'Course PAID',
  'access': 'PAID',
  'priceAmount': 1180000,
  'delivery': 'COHORT',
  'formats': ['LIVE_VIRTUAL', 'CASE_STUDY'],
  'domains': ['LEADERSHIP', 'SUSTAINABILITY'],
  'competencies': ['Stakeholder management'],
  'rating': {'average': 4.6, 'count': 12},
  'enrollmentClosesAt': '2027-01-05T12:00:00.000Z',
  'batches': [
    {
      'id': 'b1',
      'courseId': 'c1',
      'code': 'PAID-1',
      'mode': 'HYBRID',
      'status': 'OPEN',
      'startsAt': '2027-01-12T12:00:00.000Z',
      'priceAmount': 1180000,
      'discountPercent': 12.5,
      'discountEndsOn': '2026-12-12',
    },
  ],
};

// --- the sheet, for the widget flows -----------------------------------------------------------------------------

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

Future<CourseSheetController> _pump(WidgetTester tester, LearningRepository repo, Course seed) async {
  tester.view.physicalSize = const Size(780, 3600);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  final learning = LearningController(repo);
  final controller = CourseSheetController(repository: repo, seed: seed, onChanged: learning.update, now: () => _now);
  await tester.runAsync(controller.load);
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      home: Provider<NotificationsRepository>.value(
        value: DemoNotificationsRepository(),
        child: ChangeNotifierProvider<LearningController>.value(
          value: learning,
          child: ChangeNotifierProvider.value(
            value: controller,
            child: const Scaffold(
              body: DetailSheetFrame(topInset: 0, body: CourseSheetBody(), bottomBar: CourseSheetBar()),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return controller;
}

Finder _inPrice(String text) =>
    find.descendant(of: find.byKey(const ValueKey('course-price')), matching: find.text(text));
Finder _inCart(String text) => find.descendant(of: find.byKey(const ValueKey('cart-price')), matching: find.text(text));
Finder _inBreakdown(String text) =>
    find.descendant(of: find.byKey(const ValueKey('course-price-breakdown')), matching: find.text(text));

Future<void> _tapAndSettle(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// The big button, then the cart's Checkout: the enrol sheet is open.
Future<void> _toEnrolSheet(WidgetTester tester, String label) async {
  await _tapAndSettle(tester, find.text(label));
  expect(find.text('Added to Cart'), findsOneWidget);
  await _tapAndSettle(tester, find.byKey(const ValueKey('cart-checkout')));
}

void main() {
  setUpAll(loadAppFonts);

  group('(1) the quote', () {
    test('reads every field of the website\'s CourseQuoteDto', () {
      final quote = CourseQuote.fromJson({
        'payable': true,
        'courseId': 'c1',
        'batchId': 'b1',
        'currency': 'INR',
        'listPaisa': 1180000,
        'offerPercent': 10,
        'offerPaisa': 118000,
        'offerEndsOn': '2026-12-12',
        'discountPaisa': 50000.4,
        'discountSource': 'CREDIT',
        'place': {
          'key': 'learning.icrCoursePlaces',
          'kind': 'PARTNER',
          'perPeriod': 3,
          'remaining': 1,
          'planName': 'Gold',
          'resetsAt': '2027-04-01T00:00:00.000Z',
        },
        'coveredByPlace': true,
        'couponCode': 'SAVE10',
        'couponError': 'This code has expired.',
        'notice': 'A notice.',
        'memberDiscountBps': 1250,
        'taxBps': 1800,
        'taxPaisa': 182160,
        'totalPaisa': 1194160,
      });
      expect(quote.payable, isTrue);
      expect(quote.courseId, 'c1');
      expect(quote.batchId, 'b1');
      expect(quote.listPaisa, 1180000);
      expect(quote.offerPercent, 10);
      expect(quote.offerPaisa, 118000);
      expect(quote.offerEndsOn, '2026-12-12');
      expect(quote.discountPaisa, 50000, reason: 'a figure is rounded to the paisa');
      expect(quote.discountSource, CourseDiscountSource.credit);
      expect(quote.place!.partner, isTrue);
      expect(quote.place!.perPeriod, 3);
      expect(quote.place!.remaining, 1);
      expect(quote.place!.planName, 'Gold');
      expect(quote.place!.resetsAt!.isAtSameMomentAs(DateTime.utc(2027, 4, 1)), isTrue);
      expect(quote.coveredByPlace, isTrue);
      expect(quote.couponCode, 'SAVE10');
      expect(quote.couponError, 'This code has expired.');
      expect(quote.notice, 'A notice.');
      expect(quote.memberDiscountBps, 1250);
      expect(quote.taxBps, 1800);
      expect(quote.taxPaisa, 182160);
      expect(quote.totalPaisa, 1194160);
    });

    test('a quote with no plan place, and each discount source', () {
      expect(CourseQuote.fromJson({'place': null}).place, isNull);
      expect(CourseQuote.fromJson({'discountSource': 'COUPON'}).discountSource, CourseDiscountSource.coupon);
      expect(CourseQuote.fromJson({'discountSource': 'MEMBER'}).discountSource, CourseDiscountSource.member);
      expect(CourseQuote.fromJson({'discountSource': null}).discountSource, isNull);
      expect(CourseQuote.fromJson(const {}).payable, isFalse);
    });
  });

  group('(2) a run\'s offer, by the rule checkout prices by', () {
    CourseRun run(num? percent, String? ends) => CourseRun(
      id: 'r',
      courseId: 'c',
      code: 'R',
      mode: DeliveryMode.virtual,
      startsAt: DateTime(2027, 1, 12),
      discountPercent: percent,
      discountEndsOn: ends,
    );

    test('runs through its last day in India, and not a minute after', () {
      expect(runOffer(run(10, '2026-12-11'), now: _now)?.percent, 10, reason: 'ending tomorrow');
      expect(runOffer(run(10, '2026-12-09'), now: _now), isNull, reason: 'ended yesterday');
      // 23:30 IST on 12 Dec is 18:00 UTC; 00:10 IST on 13 Dec is 18:40 UTC on 12 Dec.
      expect(runOffer(run(10, '2026-12-12'), now: DateTime.utc(2026, 12, 12, 18))?.percent, 10);
      expect(runOffer(run(10, '2026-12-12'), now: DateTime.utc(2026, 12, 12, 18, 40)), isNull);
    });

    test('an end that is not a date runs with no end; the percent is rounded and held to 90', () {
      final soon = runOffer(run(10, 'soon'), now: _now);
      expect(soon?.percent, 10);
      expect(soon?.endsOn, isNull);
      expect(runOffer(run(95, null), now: _now)?.percent, 90);
      expect(runOffer(run(12.5, null), now: _now)?.percent, 13);
      expect(runOffer(run(0, null), now: _now), isNull);
      expect(runOffer(run(-5, null), now: _now), isNull);
      expect(runOffer(null, now: _now), isNull);
    });

    test('what an offer takes off, to the paisa', () {
      expect(offerPaisa(1180000, 10), 118000);
      expect(offerPaisa(99999, 15), 15000, reason: '14,999.85 rounds up');
      expect(offerPaisa(-100, 10), 0);
      expect(offerEndDay('2026-12-12'), '12 Dec 2026');
      expect(courseRupees(1062000), '₹10,620');
      expect(courseRupees(1253160), '₹12,531.60');
    });
  });

  group('(3) the price on the sheet', () {
    test('from the quote when it has a list price', () async {
      final fake = SellingFake(
        catalogue: [_course()],
        quote: (_) => paidQuote(list: 2000000, percent: 20, offerEndsOn: '2027-01-01'),
      );
      final sheet = await _sheet(fake, _course());
      final shown = sheet.shownPrice;
      expect(shown.listPaisa, 2000000);
      expect(shown.offerPaisa, 400000);
      expect(shown.percent, 20);
      expect(shown.endsOn, '2027-01-01');
      expect(shown.salePaisa, 1600000);
    });

    test("else from the run's price and its offer", () async {
      final sheet = await _sheet(_NotSelling(SellingFake(catalogue: [_course()])), _course());
      final shown = sheet.shownPrice;
      expect(shown.listPaisa, 1180000);
      expect(shown.offerPaisa, 118000);
      expect(shown.percent, 10);
      expect(shown.endsOn, '2026-12-12');
    });

    test('a free course has no price', () async {
      final free = _course(code: 'FREE', price: null);
      final sheet = await _sheet(SellingFake(catalogue: [free]), free);
      expect(sheet.shownPrice.listPaisa, 0);
      final freeAccess = _course(access: 'FREE');
      final open = await _sheet(SellingFake(catalogue: [freeAccess]), freeAccess);
      expect(open.priced, isFalse, reason: 'a course open to all costs nothing, whatever its runs say');
      expect(open.shownPrice.listPaisa, 0);
    });
  });

  group('(4) what the button says, and whether it answers', () {
    test('free: ENROL NOW, and no quote is asked', () async {
      final free = _course(price: null);
      final fake = SellingFake(catalogue: [free]);
      final sheet = await _sheet(fake, free);
      expect(sheet.ctaLabel, 'ENROL NOW');
      expect(sheet.canAct, isTrue);
      expect(fake.quotes, isEmpty);
    });

    test('a place bought here: ADD TO CART (in an App Store build, not sold)', () async {
      final fake = SellingFake(catalogue: [_course()], quote: (_) => paidQuote());
      final sheet = await _sheet(fake, _course());
      expect(sheet.payable, isTrue);
      if (StoreRules.sellsDigitalGoods) {
        expect(sheet.ctaLabel, 'ADD TO CART');
        expect(sheet.canAct, isTrue);
      } else {
        expect(sheet.ctaLabel, CourseSheetController.notSoldLabel);
        expect(sheet.canAct, isFalse);
      }
    });

    test('a place the plan covers: BOOK WITH MY PLAN, in either build', () async {
      final fake = SellingFake(
        catalogue: [_course()],
        quote: (_) => paidQuote(covered: true, discount: 1062000, source: CourseDiscountSource.credit),
      );
      final sheet = await _sheet(fake, _course());
      expect(sheet.covered, isTrue);
      expect(sheet.ctaLabel, 'BOOK WITH MY PLAN');
      expect(sheet.canAct, isTrue);
    });

    test('payments off (the quote is not payable): ENROL NOW, a place requested', () async {
      final fake = SellingFake(catalogue: [_course()], quote: (_) => paidQuote(payable: false));
      final sheet = await _sheet(fake, _course());
      expect(sheet.ctaLabel, 'ENROL NOW');
      expect(sheet.payable, isFalse);
      expect(fake.quotes, hasLength(1));
    });

    test('a source that sells nothing: ENROL NOW, and no quote is asked', () async {
      final fake = SellingFake(catalogue: [_course()], quote: (_) => paidQuote());
      final sheet = await _sheet(_NotSelling(fake), _course());
      expect(sheet.sales, isNull);
      expect(sheet.ctaLabel, 'ENROL NOW');
      expect(fake.quotes, isEmpty);
    });

    test('a full run: JOIN THE WAITLIST, or FULL with no waitlist (which does nothing)', () async {
      final full = _course(full: true);
      final fake = SellingFake(catalogue: [full], quote: (_) => paidQuote());
      final sheet = await _sheet(fake, full);
      expect(sheet.ctaLabel, 'JOIN THE WAITLIST');
      expect(sheet.canAct, isTrue);
      expect(fake.quotes, isEmpty, reason: 'a waitlist place is free');
      final shut = _course(full: true, waitlist: false);
      final none = await _sheet(SellingFake(catalogue: [shut]), shut);
      expect(none.ctaLabel, 'FULL');
      expect(none.canAct, isFalse);
    });

    test('enrolment closed on the course, or past the run\'s closing time: REGISTER INTEREST', () async {
      final closed = _course(open: false);
      final fake = SellingFake(catalogue: [closed], quote: (_) => paidQuote());
      final sheet = await _sheet(fake, closed);
      expect(sheet.ctaLabel, 'REGISTER INTEREST');
      expect(sheet.canAct, isTrue);
      expect(fake.quotes, isEmpty);
      final past = _course(closes: _now.subtract(const Duration(minutes: 1)));
      final late = await _sheet(SellingFake(catalogue: [past], quote: (_) => paidQuote()), past);
      expect(late.ctaLabel, 'REGISTER INTEREST');
      final nothing = _course(runs: false);
      expect((await _sheet(SellingFake(catalogue: [nothing]), nothing)).closed, isTrue, reason: 'nothing to join');
    });

    test('a recorded course with no runs is enrolled on as a whole, never closed for want of a run', () async {
      final recorded = _course(runs: false, recorded: true, price: null);
      final sheet = await _sheet(SellingFake(catalogue: [recorded]), recorded);
      expect(sheet.closed, isFalse);
      expect(sheet.ctaLabel, 'ENROL NOW');
    });

    test('a place held: its status, and nothing to take', () async {
      final held = _course(
        enrolment: const MyEnrolment(id: 'e', courseId: 'c-PAID', runId: 'r1', status: EnrolmentStatus.pending),
      );
      final fake = SellingFake(catalogue: [held], quote: (_) => paidQuote());
      final sheet = await _sheet(fake, held);
      expect(sheet.ctaLabel, 'PLACE REQUESTED');
      expect(sheet.canAct, isFalse);
      expect(fake.quotes, isEmpty);
    });
  });

  group('(5) the quote is asked when what it prices changes', () {
    test('once on opening, then on another run, a code, no code and the plan place', () async {
      final fake = SellingFake(catalogue: [_course()], quote: (_) => paidQuote());
      final sheet = await _sheet(fake, _course());
      expect(fake.quotes, [(code: 'PAID', batchId: 'r1', couponCode: null, usePlace: true)]);
      sheet.selectRun(sheet.course.runs[1]);
      await pumpEventQueue();
      expect(fake.quotes.last.batchId, 'r2');
      sheet.selectRun(sheet.course.runs[1]);
      await pumpEventQueue();
      expect(fake.quotes, hasLength(2), reason: 'the same run again asks nothing');
      await sheet.applyCode(' save10 ');
      expect(fake.quotes.last.couponCode, 'SAVE10', reason: 'trimmed and upper case');
      expect(sheet.couponCode, 'SAVE10');
      await sheet.removeCode();
      expect(fake.quotes.last.couponCode, isNull);
      await sheet.setUsePlace(false);
      expect(fake.quotes.last.usePlace, isFalse);
      expect(fake.quotes, hasLength(5));
      expect(fake.modeReads, 1, reason: 'the payments mode is read once, with the first quote');
    });

    test('a sheet that opens on a full run reads the payments mode with the first quote it asks later', () async {
      final fake = SellingFake(catalogue: [_course(full: true)], quote: (_) => paidQuote(), simulated: true);
      final sheet = await _sheet(fake, _course(full: true));
      expect(fake.quotes, isEmpty, reason: 'a full run asks no quote');
      expect(fake.modeReads, 0);
      expect(sheet.simulated, isFalse);
      sheet.selectRun(sheet.course.runs[1]);
      await pumpEventQueue();
      expect(fake.quotes, hasLength(1));
      expect(fake.modeReads, 1, reason: 'asked with the first quote, wherever that quote is asked from');
      expect(sheet.simulated, isTrue, reason: 'so the enrol sheet says no real payment will be taken');
      sheet.selectRun(sheet.course.runs[0]);
      await pumpEventQueue();
      sheet.selectRun(sheet.course.runs[1]);
      await pumpEventQueue();
      expect(fake.quotes, hasLength(2));
      expect(fake.modeReads, 1, reason: 'and only once');
    });

    test('never for a free, held, closed or full course', () async {
      for (final course in [
        _course(price: null),
        _course(
          enrolment: const MyEnrolment(id: 'e', courseId: 'c-PAID', runId: 'r1', status: EnrolmentStatus.confirmed),
        ),
        _course(open: false),
        _course(full: true),
      ]) {
        final fake = SellingFake(catalogue: [course], quote: (_) => paidQuote());
        await _sheet(fake, course);
        expect(fake.quotes, isEmpty, reason: course.toString());
      }
    });

    test('the old quote stays while the next is out, and a late answer to an older question is dropped', () async {
      final first = paidQuote(list: 100000, percent: 0);
      final second = paidQuote(list: 200000, percent: 0);
      final third = paidQuote(list: 300000, percent: 0);
      final held = Completer<CourseQuote>();
      var n = 0;
      final fake = SellingFake(
        catalogue: [_course()],
        quote: (_) => switch (n++) {
          0 => Future.value(first),
          1 => held.future,
          _ => Future.value(third),
        },
      );
      final sheet = await _sheet(fake, _course());
      expect(sheet.quote?.listPaisa, 100000);
      sheet.selectRun(sheet.course.runs[1]);
      await pumpEventQueue();
      expect(sheet.quoting, isTrue);
      expect(sheet.quote?.listPaisa, 100000, reason: 'the old one stays on screen');
      sheet.selectRun(sheet.course.runs[0]);
      await pumpEventQueue();
      expect(sheet.quote?.listPaisa, 300000);
      held.complete(second);
      await pumpEventQueue();
      expect(sheet.quote?.listPaisa, 300000, reason: 'the answer to the older question is dropped');
      expect(sheet.quoting, isFalse);
    });

    test('a covered place is bought with no code', () async {
      final fake = SellingFake(
        catalogue: [_course()],
        quote: (ask) => ask.couponCode == null
            ? paidQuote()
            : paidQuote(covered: true, discount: 1062000, source: CourseDiscountSource.credit),
      );
      final sheet = await _sheet(fake, _course());
      await sheet.applyCode('save10');
      expect(sheet.covered, isTrue);
      await sheet.startCheckout();
      expect(fake.checkouts.single.couponCode, isNull);
      expect(fake.checkouts.single.usePlace, isTrue);
    });
  });

  group('(6) the API source', () {
    test('the quote: its path and query, the code and the plan place only when they are asked', () async {
      final api = _Api({
        'GET /learning/courses/PAID/quote': (_) => {'payable': true, 'listPaisa': 100},
      });
      final repo = _repo(api);
      final course = _course();
      expect((await repo.quote(course, run: course.runs.first)).payable, isTrue);
      expect(api.queries.last, {'batchId': 'r1'});
      await repo.quote(course, run: course.runs.first, couponCode: ' SAVE10 ', usePlace: false);
      expect(api.queries.last, {'batchId': 'r1', 'couponCode': 'SAVE10', 'usePlace': 'false'});
      await repo.quote(course, couponCode: '  ');
      expect(api.queries.last, isEmpty);
    });

    test('the checkout: its body; the next course read reads the member\'s places again', () async {
      final api = _Api({
        'POST /learning/courses/PAID/checkout': (_) => {
          'action': 'https://test.payu.in/_payment',
          'fields': {'txnid': 't1'},
        },
        'GET /learning/me/enrollments': (_) => <Object>[],
        'GET /learning/courses/PAID': (_) => _courseJson,
      });
      final repo = _repo(api);
      final course = _course();
      await repo.detail(course);
      expect(api.count('GET /learning/me/enrollments'), 1);
      await repo.detail(course);
      expect(api.count('GET /learning/me/enrollments'), 1, reason: 'the places are kept between reads');
      final start = await repo.checkout(course, run: course.runs.first);
      expect(start.action, 'https://test.payu.in/_payment');
      expect(api.bodies.last, {'batchId': 'r1', 'usePlace': true});
      await repo.checkout(course, run: course.runs.first, couponCode: 'SAVE10', usePlace: false);
      expect(api.bodies.last, {'batchId': 'r1', 'couponCode': 'SAVE10', 'usePlace': false});
      await repo.detail(course);
      expect(api.count('GET /learning/me/enrollments'), 2, reason: 'a payment may have confirmed a place');
    });

    test('a requested place carries its note only when there is one', () async {
      final api = _Api({
        'POST /learning/courses/PAID/enroll': (_) => {
          'enrollment': {'id': 'e1', 'courseId': 'c-PAID', 'batchId': 'r1', 'status': 'PENDING'},
        },
      });
      final repo = _repo(api);
      final course = _course();
      await repo.enrolWithNote(course, run: course.runs.first, note: '  Sponsored by my employer.  ');
      expect(api.bodies.last, {'batchId': 'r1', 'note': 'Sponsored by my employer.'});
      await repo.enrolWithNote(course, run: course.runs.first, note: '   ');
      expect(api.bodies.last, {'batchId': 'r1'});
      await repo.enrol(course, run: course.runs.first);
      expect(api.bodies.last, {'batchId': 'r1'});
    });

    test('the payments mode: simulated, live, or false when it cannot be read', () async {
      expect(
        await _repo(
          _Api({
            'GET /payments/mode': (_) => {'mode': 'simulated'},
          }),
        ).paymentsSimulated(),
        isTrue,
      );
      expect(
        await _repo(
          _Api({
            'GET /payments/mode': (_) => {'mode': 'live'},
          }),
        ).paymentsSimulated(),
        isFalse,
      );
      expect(
        await _repo(_Api({'GET /payments/mode': (_) => (500, '{"message":"Down"}')})).paymentsSimulated(),
        isFalse,
      );
    });

    test('a course in full carries what the sheet needs from the website', () async {
      final api = _Api({
        'GET /learning/me/enrollments': (_) => <Object>[],
        'GET /learning/courses/PAID': (_) => _courseJson,
      });
      final course = await _repo(api).detail(_course());
      expect(course.access, 'PAID');
      expect(course.paidAccess, isTrue);
      expect(course.recorded, isFalse);
      expect(course.formats, ['LIVE_VIRTUAL', 'CASE_STUDY']);
      expect(course.domains, ['LEADERSHIP', 'SUSTAINABILITY']);
      expect(course.competencies, ['Stakeholder management']);
      expect(course.ratingAverage, 4.6);
      expect(course.ratingCount, 12);
      expect(course.enrollmentClosesAt!.isAtSameMomentAs(DateTime.utc(2027, 1, 5, 12)), isTrue);
      final run = course.runs.single;
      expect(run.discountPercent, 12.5);
      expect(run.discountEndsOn, '2026-12-12');
      expect(run.apiMode, 'HYBRID');
    });
  });

  group('(7) the enrolment path on the sheet', () {
    late _Launches launches;

    setUp(() => launches = _Launches()..install());
    tearDown(() {
      launches.remove();
      PaymentServices.reset();
    });

    testWidgets('free: the cart, then the enrol sheet with its note, and the place requested', (tester) async {
      final free = _course(code: 'FREE', price: null, provider: null);
      final fake = SellingFake(catalogue: [free]);
      await _pump(tester, fake, free);
      expect(find.byKey(const ValueKey('course-price')), findsNothing, reason: 'no price for a free place');
      await _tapAndSettle(tester, find.text('ENROL NOW'));
      expect(find.text('Added to Cart'), findsOneWidget);
      expect(_inCart('Free'), findsOneWidget);
      expect(find.byKey(const ValueKey('cart-save-badge')), findsNothing);
      expect(find.text('Keep Browsing'), findsOneWidget);
      await _tapAndSettle(tester, find.byKey(const ValueKey('cart-checkout')));

      expect(find.text('Enrol — Course FREE'), findsOneWidget);
      expect(
        find.text('Your place is reserved once the ICR team confirms it. You will be contacted with joining details.'),
        findsOneWidget,
      );
      for (final chip in ['FREE', 'January cohort', '12 January 2027', '5 days · 35 hours', 'Virtual — Live Online']) {
        expect(find.text(chip), findsWidgets, reason: chip);
      }
      expect(find.text('Anything We Should Know? (Optional)'), findsOneWidget);
      await tester.enterText(find.byKey(const ValueKey('enrol-note')), 'Sponsored by my employer.');
      await _tapAndSettle(tester, find.text('Confirm Enrolment'));

      expect(fake.enrols, [('FREE', 'r1', 'Sponsored by my employer.')]);
      expect(find.text('Confirm Enrolment'), findsNothing, reason: 'the enrol sheet has closed');
      expect(find.byKey(const ValueKey('place-status')), findsOneWidget);
      expect(find.text('Place requested. ICR will confirm it by email.'), findsOneWidget);
    });

    group('paid', () {
      Future<SellingFake> openPaid(WidgetTester tester, {PaymentOutcome? outcome}) async {
        final fake = SellingFake(
          catalogue: [_course()],
          quote: (ask) => switch (ask.couponCode) {
            'SAVE10' => paidQuote(
              batchId: ask.batchId,
              discount: 100000,
              source: CourseDiscountSource.coupon,
              couponCode: 'SAVE10',
            ),
            'BAD' => paidQuote(batchId: ask.batchId, couponCode: 'BAD', couponError: 'This code has expired.'),
            _ => paidQuote(batchId: ask.batchId),
          },
          start: const CheckoutStart(action: 'https://test.payu.in/_payment', fields: {'txnid': 't1'}),
        );
        await _pump(tester, fake, _course());
        return fake;
      }

      testWidgets('the price line, the cart and the price line by line, with a code applied and removed', (
        tester,
      ) async {
        final fake = await openPaid(tester);
        expect(_inPrice('₹10,620'), findsOneWidget);
        expect(_inPrice('₹11,800'), findsOneWidget);
        expect(_inPrice('10% Off'), findsOneWidget);
        expect(_inPrice('+ GST'), findsOneWidget);
        expect(_inPrice('Offer valid till 12 Dec 2026'), findsOneWidget);
        expect(find.text('Add to Cart'), findsOneWidget, reason: 'the pinned bar, in Title Case');

        await _tapAndSettle(tester, find.text('ADD TO CART'));
        expect(
          find.descendant(of: find.byKey(const ValueKey('cart-save-badge')), matching: find.text('10%')),
          findsOneWidget,
        );
        expect(_inCart('₹10,620'), findsOneWidget);
        expect(_inCart('₹11,800'), findsOneWidget);
        expect(_inCart('+ GST'), findsOneWidget);
        await _tapAndSettle(tester, find.byKey(const ValueKey('cart-checkout')));

        expect(find.text('Enrol — Course PAID'), findsOneWidget);
        expect(
          find.text(
            'Your place is confirmed as soon as the payment goes through. You will be contacted with joining '
            'details.',
          ),
          findsOneWidget,
        );
        final labels = ['Course fee', 'Offer (10% off, till 12 Dec 2026)', 'GST (18%)', 'You pay'];
        final tops = [for (final l in labels) tester.getTopLeft(_inBreakdown(l)).dy];
        expect([...tops]..sort(), tops, reason: 'the lines in the website\'s order');
        expect(_inBreakdown('− ₹1,180'), findsOneWidget);
        expect(_inBreakdown('₹1,911.60'), findsOneWidget);
        expect(_inBreakdown('₹12,531.60'), findsOneWidget);
        expect(find.text('Pay ₹12,531.60'), findsOneWidget);
        expect(find.byKey(const ValueKey('enrol-note')), findsNothing, reason: 'a place bought here takes no note');

        await tester.enterText(find.byKey(const ValueKey('discount-code')), 'save10');
        await _tapAndSettle(tester, find.text('Apply'));
        expect(fake.quotes.last.couponCode, 'SAVE10');
        expect(_inBreakdown('Code SAVE10'), findsOneWidget);
        expect(_inBreakdown('− ₹1,000'), findsOneWidget);
        expect(find.text('Remove Code SAVE10'), findsOneWidget);
        await _tapAndSettle(tester, find.text('Remove Code SAVE10'));
        expect(fake.quotes.last.couponCode, isNull);
        expect(_inBreakdown('Code SAVE10'), findsNothing);

        await tester.enterText(find.byKey(const ValueKey('discount-code')), 'bad');
        await _tapAndSettle(tester, find.text('Apply'));
        expect(find.text('This code has expired.'), findsOneWidget, reason: 'a code the server refused warns');
        await _tapAndSettle(tester, find.bySemanticsLabel('Remove Code BAD'));
        expect(fake.quotes.last.couponCode, isNull, reason: "the warning's close removes the code");
        expect(find.text('This code has expired.'), findsNothing);
      });

      for (final (outcome, said) in [
        (PaymentOutcome.success, 'Payment received. Your place is confirmed.'),
        (PaymentOutcome.failure, 'The payment did not go through, so you are not enrolled. You can try again.'),
        (
          PaymentOutcome.cancelled,
          'The payment was not completed. If you paid, your place will be confirmed within a minute.',
        ),
      ]) {
        testWidgets('Pay posts the checkout and runs the gateway in the app: ${outcome.name}', (tester) async {
          final actions = <String>[];
          PaymentServices.pay = (context, {required action, required fields, String title = ''}) async {
            actions.add(action);
            return outcome;
          };
          final fake = await openPaid(tester);
          fake.checkoutConfirms = outcome == PaymentOutcome.success;
          await _toEnrolSheet(tester, 'ADD TO CART');
          await tester.enterText(find.byKey(const ValueKey('discount-code')), 'save10');
          await _tapAndSettle(tester, find.text('Apply'));
          await _tapAndSettle(tester, find.text('Pay ₹11,351.60'));
          expect(fake.checkouts, [(code: 'PAID', batchId: 'r1', couponCode: 'SAVE10', usePlace: true)]);
          expect(actions, ['https://test.payu.in/_payment']);
          expect(fake.placeReads, greaterThan(0), reason: "the member's places are read again");
          expect(find.text(said), findsOneWidget);
          expect(launches.urls, isEmpty, reason: 'never the website');
          expect(fake.enrols, isEmpty);
          if (outcome == PaymentOutcome.success) {
            expect(find.byKey(const ValueKey('place-status')), findsOneWidget);
          } else {
            expect(find.text('ADD TO CART'), findsOneWidget);
          }
        });
      }

      testWidgets('a refused checkout (409) is said in the enrol sheet, and the price is asked again', (tester) async {
        final fake = await openPaid(tester);
        fake.checkoutRefusal = 'Your plan place was used meanwhile.';
        await _toEnrolSheet(tester, 'ADD TO CART');
        final asked = fake.quotes.length;
        await _tapAndSettle(tester, find.byKey(const ValueKey('enrol-pay')));
        expect(find.byKey(const ValueKey('enrol-error')), findsOneWidget);
        expect(find.text('Your plan place was used meanwhile.'), findsOneWidget);
        expect(fake.quotes.length, asked + 1);
        expect(find.text('Pay ₹12,531.60'), findsOneWidget, reason: 'the sheet stays open to try again');
      });

      testWidgets('the test-mode line shows while payments are simulated, not when live', (tester) async {
        final fake = SellingFake(catalogue: [_course()], quote: (_) => paidQuote(), simulated: true);
        await _pump(tester, fake, _course());
        await _toEnrolSheet(tester, 'ADD TO CART');
        expect(
          find.text('Test mode: no real payment will be taken — this item is activated immediately.'),
          findsOneWidget,
        );
      });

      testWidgets('no test-mode line on a live server', (tester) async {
        await openPaid(tester);
        await _toEnrolSheet(tester, 'ADD TO CART');
        expect(find.byKey(const ValueKey('test-mode')), findsNothing);
      });
    });

    group('covered by a plan place', () {
      const gold = CoursePlaceAllowance(key: 'learning.coursePlaces', perPeriod: 3, remaining: 2, planName: 'Gold');

      SellingFake fakeFor({CoursePlaceAllowance place = gold}) => SellingFake(
        catalogue: [_course()],
        quote: (ask) => ask.usePlace && place.remaining > 0
            ? paidQuote(covered: true, discount: 1062000, source: CourseDiscountSource.credit, place: place)
            : paidQuote(place: place),
      );

      testWidgets('BOOK WITH MY PLAN, the price struck, and Confirm My Place', (tester) async {
        final fake = fakeFor();
        await _pump(tester, fake, _course());
        expect(find.text('BOOK WITH MY PLAN'), findsOneWidget);
        expect(find.text('Book with My Plan'), findsOneWidget);
        expect(_inPrice('₹10,620'), findsOneWidget);
        expect(_inPrice('₹0'), findsOneWidget);
        expect(_inPrice('included in your plan'), findsOneWidget);
        await _toEnrolSheet(tester, 'BOOK WITH MY PLAN');
        expect(find.text('Use a course place from your Gold plan'), findsOneWidget);
        expect(find.text('2 of 3 ICR course places left this term'), findsOneWidget);
        expect(tester.widget<Switch>(find.byType(Switch)).value, isTrue);
        expect(_inBreakdown('ICR course place, included in your plan'), findsOneWidget);
        expect(find.byKey(const ValueKey('discount-code')), findsNothing, reason: 'a covered place takes no code');
        await _tapAndSettle(tester, find.text('Confirm My Place'));
        expect(fake.checkouts.single.usePlace, isTrue);
        expect(find.text('Your place is confirmed, included in your plan.'), findsOneWidget);
      });

      testWidgets('the switch off: asked again without the place, and Pay appears', (tester) async {
        final fake = fakeFor();
        await _pump(tester, fake, _course());
        await _toEnrolSheet(tester, 'BOOK WITH MY PLAN');
        await _tapAndSettle(tester, find.byType(Switch));
        expect(fake.quotes.last.usePlace, isFalse);
        expect(find.text('Pay ₹12,531.60'), findsOneWidget);
        expect(find.text('Confirm My Place'), findsNothing);
      });

      testWidgets('every place used: says so, and when they come back', (tester) async {
        final used = CoursePlaceAllowance(
          key: 'learning.coursePlaces',
          perPeriod: 3,
          remaining: 0,
          resetsAt: DateTime(2027, 4, 1, 12),
        );
        await _pump(tester, fakeFor(place: used), _course());
        await _toEnrolSheet(tester, 'ADD TO CART');
        expect(
          find.text(
            'You have used all 3 ICR course places your plan includes this term. They come back when your plan '
            'renews on 1 April 2027.',
          ),
          findsOneWidget,
        );
        expect(find.byType(Switch), findsNothing);
      });
    });

    testWidgets('full: JOIN THE WAITLIST opens the enrol sheet at once', (tester) async {
      final full = _course(full: true);
      final fake = SellingFake(catalogue: [full]);
      await _pump(tester, fake, full);
      await _tapAndSettle(tester, find.text('JOIN THE WAITLIST'));
      expect(find.text('Added to Cart'), findsNothing, reason: 'no cart for a waitlist place');
      expect(find.text('Join the Waitlist — Course PAID'), findsOneWidget);
      expect(find.text('This batch is full. We will contact you in order if a seat frees up.'), findsOneWidget);
      await _tapAndSettle(tester, find.text('Join Waitlist'));
      expect(fake.enrols, [('PAID', 'r1', null)]);
      expect(fake.checkouts, isEmpty);
      expect(find.text('You are on the waitlist for Course PAID.'), findsOneWidget);
    });

    testWidgets('closed: the callout, and REGISTER INTEREST opens the contact page about this course', (tester) async {
      final closed = _course(open: false);
      final fake = SellingFake(catalogue: [closed], quote: (_) => paidQuote());
      await _pump(tester, fake, closed);
      expect(
        find.text(
          'Enrolment is closed and no batch is open. Register your interest and we will tell you when the next '
          'one opens.',
        ),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('course-price')), findsNothing);
      await _tapAndSettle(tester, find.text('REGISTER INTEREST'));
      expect(launches.urls, [
        'https://icr.org.in/contact?topic=LEARNING&subject=Register+interest%3A+Course+PAID+%28PAID%29',
      ]);
      expect(
        registerInterestPath(closed),
        '/contact?topic=LEARNING&subject=Register+interest%3A+Course+PAID+%28PAID%29',
      );
      expect(fake.enrols, isEmpty);
    });

    test(
      'Register Interest names the Learning topic, so the contact form opens on Learning whatever the title says',
      () {
        // The website links to `/contact?topic=CERTIFICATION`, which its contact page files under LEARNING
        // (`LEGACY_CONTACT_TOPICS`); the app names today's key, which its contact screen reads as it is.
        final vendor = Course(id: 'c-VM', code: 'VM', title: 'Vendor Management', enrollmentOpen: false);
        final query = Uri.parse(registerInterestPath(vendor)).queryParameters;
        expect(query['topic'], 'LEARNING');
        expect(query['subject'], 'Register interest: Vendor Management (VM)');
        final topic = ContactTopic.fromApi(query['topic']);
        expect(topic, ContactTopic.learning);
        // The subject alone would guess the Market Place from "Vendor"; the named topic wins over the guess.
        expect(ContactTopic.guess(query['subject']), ContactTopic.marketPlace);
        final contact = ContactController(DemoContactRepository(), subject: query['subject'], topic: topic);
        addTearDown(contact.dispose);
        expect(contact.topic, ContactTopic.learning);
        expect(contact.message.text, startsWith('Register interest: Vendor Management (VM)'));
      },
    );

    testWidgets('payments off: ENROL NOW on a priced course requests a place, with its note', (tester) async {
      final fake = SellingFake(catalogue: [_course()], quote: (_) => paidQuote(payable: false));
      await _pump(tester, fake, _course());
      expect(_inPrice('₹10,620'), findsOneWidget, reason: 'the price is still shown');
      await _toEnrolSheet(tester, 'ENROL NOW');
      expect(find.byKey(const ValueKey('course-price-breakdown')), findsNothing);
      await tester.enterText(find.byKey(const ValueKey('enrol-note')), 'Two of us from Pune.');
      await _tapAndSettle(tester, find.text('Confirm Enrolment'));
      expect(fake.enrols, [('PAID', 'r1', 'Two of us from Pune.')]);
      expect(fake.checkouts, isEmpty);
      expect(find.text('Place requested. Vinfraa Institute will confirm it.'), findsOneWidget);
    });

    testWidgets("the pinned bar's button reads the big button's words in Title Case", (tester) async {
      await _pump(tester, SellingFake(catalogue: [_course(full: true)]), _course(full: true));
      expect(
        find.descendant(of: find.byType(CourseBottomBar), matching: find.text('Join the Waitlist')),
        findsOneWidget,
      );
    });
  });

  test('the sentence for each way a payment ends', () {
    expect(
      coursePaymentMessage(PaymentOutcome.success, covered: true),
      'Your place is confirmed, included in your plan.',
    );
    expect(coursePaymentMessage(PaymentOutcome.success, covered: false), 'Payment received. Your place is confirmed.');
  });
}
