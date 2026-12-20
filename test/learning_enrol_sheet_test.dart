// B5 (tester report, 11 Dec 2026): on Skystar's paid batch, ENROL NOW in the course sheet and Enrol Now in its pinned
// bar seemed to do nothing. Dev takes no online payment, so the checkout was refused, and the sentence was drawn on the
// page under the modal sheet. The website asks the quote first (`GET /learning/courses/:code/quote`) and, while a place
// cannot be paid online, requests it (`POST …/enroll`, a PENDING place the institute confirms).
//
// Built on the app's real structure, not a bare screen: the Learning Partner page is pushed by `AppShell.push` inside
// `ShellPage`, over a shell Scaffold, inside `TabletFrame`, and its card opens the real modal sheet (`showCourseSheet`)
// on `ApiLearningRepository`, through an `ApiClient` whose Dio answers from a table as dev does. A page mounted as
// `home` would hide where a message really lands.
//
// P11 (11 Dec 2026) put the website's enrolment path in front of it: the quote is asked as the sheet opens (so the
// button says what it does: ENROL NOW, or ADD TO CART for a place bought here), and the button opens the cart ("Added
// to Cart"), whose Checkout opens the enrol sheet (Confirm Enrolment, or Pay). Each case below keeps what B5 fixed and
// reaches it through those two sheets; a refusal of the place or the payment is said in the enrol sheet, where the
// member is looking, and a refused quote is still said on the course sheet with nothing posted.
import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/api/api_client.dart';
import 'package:icr_mobile/core/auth/token_store.dart';
import 'package:icr_mobile/core/theme/app_colors.dart';
import 'package:icr_mobile/core/theme/app_theme.dart';
import 'package:icr_mobile/core/widgets/buttons.dart';
import 'package:icr_mobile/core/widgets/detail_sheet.dart';
import 'package:icr_mobile/core/widgets/tablet_frame.dart';
import 'package:icr_mobile/features/learning/api_learning_repository.dart';
import 'package:icr_mobile/features/learning/course_sheet.dart';
import 'package:icr_mobile/features/learning/course_sheet_controller.dart';
import 'package:icr_mobile/features/learning/learning_controller.dart';
import 'package:icr_mobile/features/learning/widgets/course_bottom_bar.dart';
import 'package:icr_mobile/features/learning/widgets/course_card.dart';
import 'package:icr_mobile/features/learning_hub/hub_controller.dart';
import 'package:icr_mobile/features/learning_hub/hub_models.dart';
import 'package:icr_mobile/features/learning_hub/hub_repository.dart';
import 'package:icr_mobile/features/learning_hub/partner_screen.dart';
import 'package:icr_mobile/features/notifications/demo_notifications_repository.dart';
import 'package:icr_mobile/features/notifications/notifications_repository.dart';
import 'package:icr_mobile/features/payments/payment_screen.dart';
import 'package:icr_mobile/features/shell/app_shell.dart';
import 'package:icr_mobile/features/shell/icr_bottom_nav.dart';
import 'package:icr_mobile/features/shell/shell_page.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:provider/provider.dart';

import 'helpers/fonts.dart';

const _title = 'Facility Management Fundamentals';

// What the member is told: the website's words for a partner course (`youArePendingPartner`), the app's own otherwise.
const _requested = 'Place requested. Skystar will confirm it.';
const _pendingLine = 'You are pending on FMF, Dec 12 - 24, 2026. Skystar will confirm your place.';
const _confirmedLine = 'You are confirmed on FMF, Dec 12 - 24, 2026.';
const _paid = 'Payment received. Your place is confirmed.';

// What the API refuses with (origin/main, `course-checkout.service.ts`, `enrollment.service.ts`, the RolesGuard).
const _noPayment = 'Online payment is not available yet. Request a place and the ICR team will confirm it.';
const _noRole = 'Insufficient role permissions';
const _closed = 'Enrolment for this batch has closed.';

const _quoteRoute = 'GET /learning/courses/FMF/quote';
const _enrolRoute = 'POST /learning/courses/FMF/enroll';
const _checkoutRoute = 'POST /learning/courses/FMF/checkout';
const _placesRoute = 'GET /learning/me/enrollments';
const _detailRoute = 'GET /learning/courses/FMF';

class _Tokens extends TokenStore {
  @override
  Future<String?> accessToken() async => 'token';
  @override
  Future<String?> refreshToken() async => null;
}

typedef _Answer = FutureOr<Object> Function(RequestOptions options);

/// Answers each route from a table (a `(status, body)` record is a refusal) and records what was asked.
class _Api implements HttpClientAdapter {
  _Api(this.routes);

  final Map<String, _Answer> routes;
  final List<String> calls = [];
  final List<Object?> bodies = [];
  final List<Map<String, dynamic>> queries = [];

  int count(String route) => calls.where((c) => c == route).length;
  Object? bodyOf(String route) => bodies[calls.indexOf(route)];
  Map<String, dynamic> queryOf(String route) => queries[calls.indexOf(route)];

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<List<int>>? requestStream, Future<void>? cancel) async {
    final route = '${options.method} ${options.path}';
    calls.add(route);
    bodies.add(options.data);
    queries.add(Map.of(options.queryParameters));
    final answer = routes[route];
    if (answer == null) return ResponseBody.fromString('{"statusCode":404,"message":"Not found"}', 404, headers: _json);
    final result = await answer(options);
    if (result is (int, String)) return ResponseBody.fromString(result.$2, result.$1, headers: _json);
    return ResponseBody.fromString(jsonEncode(result), 200, headers: _json);
  }

  static final _json = {
    Headers.contentTypeHeader: [Headers.jsonContentType],
  };

  @override
  void close({bool force = false}) {}
}

(int, String) _refusal(int status, String message) => (status, jsonEncode({'statusCode': status, 'message': message}));

/// dev's batch (`GET /learning/courses/FMF`, 11 Dec 2026), people left out: ₹1 a place, no seat limit. Its dates are
/// at noon UTC so the day reads the same in every time zone (dev's are at 00:00Z), and it has no closing time: dev's
/// closed at 10:30Z on 11 Dec, which would tie this file to the day it runs.
const _batch = <String, Object?>{
  'id': 'b-fmf',
  'courseId': 'c-fmf',
  'code': 'FMF-202612',
  'title': 'FMF',
  'mode': 'VIRTUAL',
  'status': 'OPEN',
  'startsAt': '2026-12-12T12:00:00.000Z',
  'endsAt': '2026-12-24T12:00:00.000Z',
  'enrollmentClosesAt': null,
  'priceAmount': 100,
  'priceCurrency': 'INR',
  'seatsCapacity': null,
  'seatsRemaining': null,
  'seatsTaken': 0,
  'full': false,
  'waitlistEnabled': true,
  'discountPercent': 0,
};

/// dev's course: paid on its batch only, run by Skystar, with no brochure unless one is given.
Map<String, Object?> _course({String? brochureUrl}) => {
  'id': 'c-fmf',
  'kind': 'DEVELOPMENT',
  'code': 'FMF',
  'slug': 'facility-management-fundamentals',
  'title': _title,
  'level': 'FOUNDATION',
  'access': 'PAID',
  'priceAmount': null,
  'priceCurrency': 'INR',
  'delivery': 'COHORT',
  'enrollmentOpen': true,
  'status': 'PUBLISHED',
  'full': false,
  'waitlistEnabled': true,
  'certificateEnabled': false,
  'cpdCredits': 0,
  'brochureUrl': brochureUrl,
  'learningOutcomes': ['Know the basics.'],
  'modules': [
    {
      'id': 'm1',
      'title': 'Foundations',
      'topics': ['What FM is'],
    },
  ],
  'provider': {'id': 'p-sky', 'name': 'Skystar', 'slug': 'skystar', 'verified': true},
  'batches': [_batch],
};

/// The member's place on the batch, as `GET /learning/me/enrollments` lists it.
Map<String, Object?> _place(String status) => {
  'id': 'e1',
  'courseId': 'c-fmf',
  'batchId': 'b-fmf',
  'status': status,
  'batch': {'id': 'b-fmf', 'startsAt': _batch['startsAt'], 'endsAt': _batch['endsAt']},
};

/// What `POST …/enroll` answers.
Map<String, Object?> _enrolled(String status) => {
  'enrollment': _place(status),
  'seats': {'capacity': null, 'taken': 1, 'remaining': null, 'full': false, 'waitlisted': 0},
};

/// `GET …/quote` (`CourseQuoteDto`). [payable] is false while the server takes no online payment and no plan place
/// covers the course, as on dev.
Map<String, Object?> _quote({required bool payable}) => {
  'payable': payable,
  'courseId': 'c-fmf',
  'batchId': 'b-fmf',
  'currency': 'INR',
  'listPaisa': 100,
  'offerPercent': 0,
  'offerPaisa': 0,
  'offerEndsOn': null,
  'discountPaisa': 0,
  'discountSource': null,
  'place': null,
  'coveredByPlace': false,
  'couponCode': null,
  'couponError': null,
  'notice': null,
  'memberDiscountBps': 0,
  'taxBps': payable ? 1800 : 0,
  'taxPaisa': payable ? 18 : 0,
  'totalPaisa': payable ? 118 : 0,
};

/// The member's places as the server holds them; a handler adds to it to say what a request or a payment did.
final _server = <Map<String, Object?>>[];

_Api _api(Map<String, _Answer> extra, {String? brochureUrl}) => _Api({
  _placesRoute: (_) => List<Object>.of(_server),
  'GET /learning/courses': (_) => [_course(brochureUrl: brochureUrl)],
  _detailRoute: (_) => _course(brochureUrl: brochureUrl),
  'GET /learning/courses/FMF/reviews': (_) => {
    'data': <Object>[],
    'meta': {'total': 0},
  },
  'GET /notifications/unread-count': (_) => {'unread': 0},
  ...extra,
});

const _skystar = Institute(id: 'p-sky', name: 'Skystar', slug: 'skystar', verified: true, courseCount: 1);

class _Hub implements LearningHubRepository {
  @override
  Future<List<Institute>> institutes() async => const [_skystar];
  @override
  Future<MyLearning> myLearning() async => const MyLearning();
  @override
  Future<void> enquireInstitute(Institute institute, {required String message}) async {}
}

/// The app around the Learning Partner page: a shell Scaffold with a bottom bar, and the page pushed over it by
/// `AppShell.push` inside a `ShellPage`, as `pushLearningPage` does, all inside `TabletFrame` as `IcrApp` builds it.
Future<void> _pumpPartnerPage(WidgetTester tester, Size size, _Api api) async {
  tester.view.physicalSize = size * 2;
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  final client = ApiClient(tokens: _Tokens(), baseUrl: 'http://api.test/api/v1');
  client.dio.httpClientAdapter = api;
  final hub = LearningHubController(
    repository: _Hub(),
    learning: LearningController(ApiLearningRepository(api: client)),
  );
  addTearDown(hub.dispose);
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        Provider<ApiClient>.value(value: client),
        Provider<NotificationsRepository>.value(value: DemoNotificationsRepository()),
      ],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildAppTheme(),
        builder: (context, child) => TabletFrame(child: child!),
        home: Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: TextButton(
                onPressed: () => AppShell.push<void>(
                  context,
                  (_) => ShellPage(
                    tab: AppTab.learning,
                    child: PartnerScreen(institute: _skystar, onBack: () {}, hub: hub),
                  ),
                ),
                child: const Text('Open Skystar'),
              ),
            ),
          ),
          bottomNavigationBar: const SizedBox(height: 52),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.text('Open Skystar'));
  await tester.pumpAndSettle();
  expect(find.text('Learning Partner'), findsOneWidget);
}

/// Taps the course's card on the partner page: the course sheet opens over it, its button saying [label] (ENROL NOW,
/// or ADD TO CART once the quote says the place is bought here).
Future<void> _openSheet(WidgetTester tester, {String label = 'ENROL NOW'}) async {
  await tester.tap(find.byType(CourseCard));
  await tester.pumpAndSettle();
  expect(find.byType(DetailSheetFrame), findsOneWidget);
  expect(find.text(label), findsOneWidget);
}

/// The cart's Checkout: on to the enrol sheet.
Future<void> _checkout(WidgetTester tester) async {
  expect(find.text('Added to Cart'), findsOneWidget);
  await tester.tap(find.byKey(const ValueKey('cart-checkout')));
  await tester.pumpAndSettle();
}

/// The enrol sheet's own button: Confirm Enrolment for a requested place, Pay for one bought here.
Finder _submit() => find.byKey(const ValueKey('enrol-submit'));
Finder _pay() => find.byKey(const ValueKey('enrol-pay'));

/// [text] is said in the enrol sheet, where the member is looking, and nothing covers it.
void _expectInEnrolSheet(String text) {
  final said = find.byKey(const ValueKey('enrol-error'));
  expect(said, findsOneWidget, reason: 'the enrol sheet says it itself');
  expect(find.descendant(of: said, matching: find.text(text), matchRoot: true).hitTestable(), findsOneWidget);
}

Finder _inSheet(Finder finder) => find.descendant(of: find.byType(DetailSheetFrame), matching: finder);

/// [text] is said on the sheet, where the member is looking: a SnackBar inside the sheet's own frame (never on the page
/// under the scrim), that a finger can reach, floating above the pinned bar.
void _expectOnSheet(WidgetTester tester, String text) {
  final bar = _inSheet(find.byType(SnackBar));
  expect(bar, findsOneWidget, reason: 'the sheet says it itself, not the page under its scrim');
  expect(find.descendant(of: bar, matching: find.text(text)), findsOneWidget);
  expect(find.text(text).hitTestable(), findsOneWidget, reason: 'nothing covers it');
  expect(
    tester.getRect(bar).bottom,
    lessThanOrEqualTo(tester.getRect(find.byType(CourseBottomBar)).top + 0.01),
    reason: 'it floats above the pinned bar',
  );
}

/// The body's button ([label]) is drawn at half strength and the bar's is switched off: the sheet is busy.
void _expectBothFaded(WidgetTester tester, {String label = 'ENROL NOW'}) {
  final body = tester.widget<Material>(find.ancestor(of: find.text(label), matching: find.byType(Material)).first);
  expect(body.color, AppColors.primary.withValues(alpha: 0.5), reason: "the body's $label is faded while busy");
  expect(tester.widget<CourseBottomBar>(find.byType(CourseBottomBar)).enabled, isFalse, reason: "and so is the bar's");
}

/// The place the server confirmed is on the sheet, on its bar and on the list's card under it.
void _expectConfirmed(WidgetTester tester) {
  expect(_inSheet(find.text(_confirmedLine)), findsOneWidget, reason: 'the sheet shows the confirmed place');
  expect(find.text('ENROL NOW'), findsNothing);
  expect(find.descendant(of: find.byType(CourseBottomBar), matching: find.text('Enrolled')), findsOneWidget);
  expect(
    find.descendant(of: find.byType(CourseCard), matching: find.text('Enrolled')),
    findsOneWidget,
    reason: "the list's card is told",
  );
}

/// Pumps until [api] has been asked [route], at most a second of frames.
Future<void> _pumpUntilAsked(WidgetTester tester, _Api api, String route) async {
  for (var i = 0; i < 60 && api.count(route) == 0; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
  expect(api.count(route), 1, reason: '$route is on its way');
}

/// The sheet's two ways to ask for a place: the body's big button and the pinned bar's, which says the same in Title
/// Case: ENROL NOW / Enrol Now for a requested place, ADD TO CART / Add to Cart for one bought here.
enum _Button {
  body('ENROL NOW', 'ADD TO CART'),
  bar('Enrol Now', 'Add to Cart');

  const _Button(this.label, this.cartLabel);
  final String label;
  final String cartLabel;
}

const _sizes = {
  'phone 411x891': Size(411, 891),
  'tablet 1280x800': Size(1280, 800),
  'tablet 800x1280': Size(800, 1280),
};

void main() {
  setUpAll(loadAppFonts);
  setUp(_server.clear);
  tearDown(PaymentServices.reset);

  group('(1) a paid run the server cannot take payment for (dev): the place is requested', () {
    for (final MapEntry(key: sizeName, value: size) in _sizes.entries) {
      for (final button in _Button.values) {
        testWidgets('$sizeName, ${button.label}: one quote, then POST /enroll, and the sheet says so', (tester) async {
          final api = _api({
            _quoteRoute: (_) => _quote(payable: false),
            _enrolRoute: (_) {
              _server.add(_place('PENDING'));
              return _enrolled('PENDING');
            },
          });
          await _pumpPartnerPage(tester, size, api);
          await _openSheet(tester);
          await tester.tap(find.text(button.label));
          await tester.pumpAndSettle();
          await _checkout(tester);
          expect(_pay(), findsNothing, reason: 'nothing to pay while the server takes no payment');
          await tester.tap(_submit());
          await tester.pumpAndSettle();

          expect(api.count(_checkoutRoute), 0, reason: 'nothing is paid while the server takes no payment');
          expect(api.count(_quoteRoute), 1, reason: 'asked first, as the website does');
          expect(api.queryOf(_quoteRoute), {'batchId': 'b-fmf'});
          expect(api.count(_enrolRoute), 1);
          expect(api.bodyOf(_enrolRoute), {'batchId': 'b-fmf'});
          expect(api.calls.indexOf(_quoteRoute), lessThan(api.calls.indexOf(_enrolRoute)));
          expect(_inSheet(find.text(_pendingLine)), findsOneWidget, reason: 'the sheet shows the pending place');
          expect(find.text('Place Requested'), findsOneWidget, reason: 'the pinned bar says where the place stands');
          _expectOnSheet(tester, _requested);
        });
      }
    }
  });

  testWidgets('(2) a payable run: the checkout runs as before, through the gateway in the app; /enroll is not sent', (
    tester,
  ) async {
    final gateway = <String>[];
    PaymentServices.pay = (context, {required action, required fields, String title = ''}) async {
      gateway.add(action);
      return PaymentOutcome.failure;
    };
    final api = _api({
      _quoteRoute: (_) => _quote(payable: true),
      _checkoutRoute: (_) => {
        'action': 'https://test.payu.in/_payment',
        'fields': {'txnid': 't1'},
      },
      _enrolRoute: (_) => _enrolled('PENDING'),
    });
    await _pumpPartnerPage(tester, const Size(411, 891), api);
    await _openSheet(tester, label: 'ADD TO CART');
    await tester.tap(find.text('ADD TO CART'));
    await tester.pumpAndSettle();
    await _checkout(tester);
    expect(find.text('Pay ₹1.18'), findsOneWidget, reason: "the quote's total, GST included");
    await tester.tap(_pay());
    await tester.pumpAndSettle();

    expect(api.count(_checkoutRoute), 1);
    expect(api.bodyOf(_checkoutRoute), {'batchId': 'b-fmf', 'usePlace': true}, reason: 'on the chosen batch');
    expect(gateway, ['https://test.payu.in/_payment'], reason: "the gateway's form, in the app's payment view");
    expect(api.count(_enrolRoute), 0, reason: 'a place that can be paid is bought, not requested');
  });

  group('(3) a paid place the server confirms: the places are read again', () {
    Future<void> payAndCheck(WidgetTester tester, _Api api) async {
      await _pumpPartnerPage(tester, const Size(411, 891), api);
      await _openSheet(tester, label: 'ADD TO CART');
      final before = api.calls.length;
      await tester.tap(find.text('ADD TO CART'));
      await tester.pumpAndSettle();
      await _checkout(tester);
      await tester.tap(_pay());
      await tester.pumpAndSettle();

      final after = api.calls.sublist(before);
      expect(after.where((c) => c == _checkoutRoute), hasLength(1));
      expect(after, contains(_placesRoute), reason: "the member's places are read again, not taken from a cache");
      expect(after.indexOf(_checkoutRoute), lessThan(after.indexOf(_placesRoute)));
      expect(after.indexOf(_placesRoute), lessThan(after.lastIndexOf(_detailRoute)), reason: 'then the course');
      _expectConfirmed(tester);
      _expectOnSheet(tester, _paid);
    }

    testWidgets('test mode (devActivated)', (tester) async {
      await payAndCheck(
        tester,
        _api({
          _quoteRoute: (_) => _quote(payable: true),
          _checkoutRoute: (_) {
            _server.add(_place('CONFIRMED'));
            return {'devActivated': true};
          },
        }),
      );
    });

    testWidgets("the gateway's success, through PaymentServices.pay", (tester) async {
      final gateway = <String>[];
      PaymentServices.pay = (context, {required action, required fields, String title = ''}) async {
        gateway.add(action);
        // The gateway's callback has reached the API before the member is sent back: the place is confirmed.
        _server.add(_place('CONFIRMED'));
        return PaymentOutcome.success;
      };
      await payAndCheck(
        tester,
        _api({
          _quoteRoute: (_) => _quote(payable: true),
          _checkoutRoute: (_) => {
            'action': 'https://test.payu.in/_payment',
            'fields': {'txnid': 't1'},
          },
        }),
      );
      expect(gateway, ['https://test.payu.in/_payment']);
    });
  });

  group('(4) two quick taps send one request', () {
    testWidgets('while the quote is out: both buttons faded and taps send nothing; then one POST /enroll', (
      tester,
    ) async {
      final gate = Completer<void>();
      addTearDown(() => gate.isCompleted ? null : gate.complete());
      final api = _api({
        _quoteRoute: (_) async {
          await gate.future;
          return _quote(payable: false);
        },
        _enrolRoute: (_) {
          _server.add(_place('PENDING'));
          return _enrolled('PENDING');
        },
      });
      await _pumpPartnerPage(tester, const Size(411, 891), api);
      // The quote is asked as the sheet opens; until it answers the button cannot say what it does.
      await _openSheet(tester);
      _expectBothFaded(tester);
      await tester.tap(find.text('ENROL NOW'));
      await tester.tap(find.text('Enrol Now'));
      await tester.pumpAndSettle();
      expect(find.text('Added to Cart'), findsNothing, reason: 'a tap while the quote is out opens nothing');
      gate.complete();
      await tester.pumpAndSettle();
      await tester.tap(find.text('ENROL NOW'));
      await tester.pumpAndSettle();
      await _checkout(tester);
      await tester.tap(_submit());
      await tester.tap(_submit(), warnIfMissed: false);
      await tester.pumpAndSettle();

      expect(api.count(_quoteRoute), 1);
      expect(api.count(_enrolRoute), 1, reason: 'a second tap on Confirm Enrolment sends nothing');
      expect(api.count(_checkoutRoute), 0);
      _expectOnSheet(tester, _requested);
    });

    testWidgets('while the checkout is out: one quote and one checkout; both buttons faded meanwhile', (tester) async {
      final gate = Completer<void>();
      addTearDown(() => gate.isCompleted ? null : gate.complete());
      final api = _api({
        _quoteRoute: (_) => _quote(payable: true),
        _checkoutRoute: (_) async {
          await gate.future;
          _server.add(_place('CONFIRMED'));
          return {'devActivated': true};
        },
      });
      await _pumpPartnerPage(tester, const Size(411, 891), api);
      await _openSheet(tester, label: 'ADD TO CART');
      await tester.tap(find.text('ADD TO CART'));
      await tester.pumpAndSettle();
      await _checkout(tester);
      await tester.tap(_pay());
      await _pumpUntilAsked(tester, api, _checkoutRoute);
      _expectBothFaded(tester, label: 'ADD TO CART');
      expect(find.text('Starting Payment…'), findsOneWidget);
      expect(tester.widget<PrimaryButton>(_pay()).onPressed, isNull, reason: 'Pay is off while the checkout is out');
      await tester.tap(_pay());
      await tester.pump();
      gate.complete();
      await tester.pumpAndSettle();

      expect(api.count(_quoteRoute), 1);
      expect(api.count(_checkoutRoute), 1);
      expect(api.count(_enrolRoute), 0);
      _expectConfirmed(tester);
    });
  });

  group('(5) a refused checkout is said in the enrol sheet, the quote is asked again, and Pay stays live', () {
    for (final MapEntry(key: sizeName, value: size) in _sizes.entries) {
      for (final button in _Button.values) {
        testWidgets('$sizeName, ${button.cartLabel}', (tester) async {
          final api = _api({
            _quoteRoute: (_) => _quote(payable: true),
            _checkoutRoute: (_) => _refusal(400, _noPayment),
          });
          await _pumpPartnerPage(tester, size, api);
          await _openSheet(tester, label: 'ADD TO CART');
          await tester.tap(find.text(button.cartLabel));
          await tester.pumpAndSettle();
          await _checkout(tester);
          await tester.tap(_pay());
          await tester.pumpAndSettle();

          expect(api.count(_checkoutRoute), 1);
          _expectInEnrolSheet(_noPayment);
          expect(api.count(_quoteRoute), 2, reason: 'the price is asked again, as the website does');
          expect(_pay().hitTestable(), findsOneWidget, reason: 'the sentence leaves Pay uncovered');
          await tester.tap(_pay());
          await tester.pumpAndSettle();
          expect(api.count(_checkoutRoute), 2, reason: 'and Pay still answers');
        });
      }
    }
  });

  testWidgets('(6) a refused quote (403) is said on the sheet, and nothing is posted', (tester) async {
    final api = _api({
      _quoteRoute: (_) => _refusal(403, _noRole),
      _checkoutRoute: (_) => _refusal(403, _noRole),
      _enrolRoute: (_) => _refusal(403, _noRole),
    });
    await _pumpPartnerPage(tester, const Size(1280, 800), api);
    await _openSheet(tester);
    expect(api.count(_quoteRoute), 1, reason: 'asked as the sheet opened');
    await tester.tap(find.text('ENROL NOW'));
    await tester.pumpAndSettle();

    expect(find.text('Added to Cart'), findsNothing, reason: 'no cart for a place whose price was refused');
    expect(api.count(_checkoutRoute), 0, reason: 'a refused quote posts nothing');
    expect(api.count(_enrolRoute), 0);
    expect(api.count(_quoteRoute), 2, reason: 'the tap asks once more, and says the refusal when it comes again');
    _expectOnSheet(tester, _noRole);
    expect(find.text('ENROL NOW'), findsOneWidget);
  });

  testWidgets("(7) /enroll refused ('Enrolment for this batch has closed.'): said in the enrol sheet, ENROL NOW comes "
      'back', (tester) async {
    final api = _api({_quoteRoute: (_) => _quote(payable: false), _enrolRoute: (_) => _refusal(400, _closed)});
    await _pumpPartnerPage(tester, const Size(800, 1280), api);
    await _openSheet(tester);
    await tester.tap(find.text('ENROL NOW'));
    await tester.pumpAndSettle();
    await _checkout(tester);
    await tester.tap(_submit());
    await tester.pumpAndSettle();

    expect(api.count(_enrolRoute), 1);
    _expectInEnrolSheet(_closed);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('ENROL NOW'), findsOneWidget, reason: 'the place is put back');
    expect(find.byKey(const ValueKey('place-status')), findsNothing);
    expect(find.text('Enrol Now').hitTestable(), findsOneWidget);
    expect(tester.widget<CourseBottomBar>(find.byType(CourseBottomBar)).enabled, isTrue);
  });

  group("(8) the bar's brochure glyph", () {
    Finder glyph() => find.descendant(of: find.byType(CourseBottomBar), matching: find.byIcon(Symbols.download));

    testWidgets('a course with no brochure has none, as the body offers none', (tester) async {
      await _pumpPartnerPage(tester, const Size(411, 891), _api({}));
      await _openSheet(tester);
      expect(find.text('DOWNLOAD BROCHURE'), findsNothing);
      expect(glyph(), findsNothing);
      expect(find.bySemanticsLabel('Download brochure'), findsNothing);
      expect(find.text('Enrol Now'), findsOneWidget, reason: 'the rest of the bar stands');
    });

    testWidgets('a course with a brochure has it, and it opens the brochure form as before', (tester) async {
      await _pumpPartnerPage(tester, const Size(411, 891), _api({}, brochureUrl: '/uploads/fmf-brochure.pdf'));
      await _openSheet(tester);
      expect(glyph(), findsOneWidget);
      await tester.tap(glyph());
      await tester.pumpAndSettle();
      expect(find.text('Get the Brochure'), findsOneWidget);
    });
  });

  group('(9) a sheet that keeps its own messages draws the bar, ENROL NOW and the title where they were', () {
    for (final MapEntry(key: sizeName, value: size) in _sizes.entries) {
      testWidgets(sizeName, (tester) async {
        await _pumpPartnerPage(tester, size, _api({}));
        List<Rect> rects() => [
          tester.getRect(_inSheet(find.byType(CourseBottomBar))),
          tester.getRect(_inSheet(find.text('ENROL NOW'))),
          tester.getRect(_inSheet(find.text(_title))),
        ];

        // The course sheet as the card opens it (with its own messages, which (1) and (5) show)…
        await _openSheet(tester);
        final own = rects();
        Navigator.of(tester.element(find.byType(CourseSheetBody))).pop();
        await tester.pumpAndSettle();

        // … and the same sheet in a frame with no messenger of its own, as every other detail sheet is built.
        final ctx = tester.element(find.byType(CourseCard));
        final learning = ctx.read<LearningController>();
        final course = learning.courses.single;
        final controller = CourseSheetController(
          repository: learning.repository,
          seed: course,
          onChanged: learning.update,
        );
        addTearDown(controller.dispose);
        unawaited(controller.load());
        unawaited(
          showDetailSheet<void>(
            ctx,
            place: courseSitePath(course),
            body: (_) => ChangeNotifierProvider.value(value: controller, child: const CourseSheetBody()),
            bottomBar: (_) => ChangeNotifierProvider.value(value: controller, child: const CourseSheetBar()),
          ),
        );
        await tester.pumpAndSettle();
        expect(rects(), own);
      });
    }
  });

  // P11: Accredited By's View Courses opens the institute's own page in the app, over the course sheet, with the real
  // `openInstitute` (`pushLearningPage` → `PartnerScreen`), and its Back comes back to the course sheet.
  testWidgets("(10) View Courses opens the institute's page over the course sheet; Back returns to the sheet", (
    tester,
  ) async {
    await _pumpPartnerPage(tester, const Size(411, 891), _api({}));
    await _openSheet(tester);
    final viewCourses = _inSheet(find.text('View Courses'));
    await tester.ensureVisible(viewCourses);
    await tester.pumpAndSettle();
    await tester.tap(viewCourses);
    await tester.pumpAndSettle();
    // The sheet's route covers the page that opened it, so that page is offstage; count both.
    final pages = find.byType(PartnerScreen, skipOffstage: false);
    expect(pages, findsNWidgets(2), reason: "Skystar's page, over the sheet");
    expect(find.byType(PartnerScreen), findsOneWidget, reason: 'the new page is the one on screen');
    expect(find.byType(CourseSheetBody), findsNothing, reason: 'the sheet is under it');

    await tester.tap(find.bySemanticsLabel('Back').hitTestable().last);
    await tester.pumpAndSettle();
    expect(pages, findsOneWidget, reason: 'the page View Courses opened is closed; the one under the sheet stays');
    expect(find.byType(CourseSheetBody), findsOneWidget, reason: 'back on the course sheet');
    expect(_inSheet(find.text('View Courses')).hitTestable(), findsOneWidget);
  });
}
