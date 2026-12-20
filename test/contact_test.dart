import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/api/api_client.dart';
import 'package:icr_mobile/core/api/api_error.dart';
import 'package:icr_mobile/core/auth/token_store.dart';
import 'package:icr_mobile/core/theme/app_theme.dart';
import 'package:icr_mobile/core/widgets/chips.dart';
import 'package:icr_mobile/features/contact/api_contact_repository.dart';
import 'package:icr_mobile/features/contact/contact_controller.dart';
import 'package:icr_mobile/features/contact/contact_models.dart';
import 'package:icr_mobile/features/contact/contact_screen.dart';
import 'package:icr_mobile/features/contact/demo_contact_repository.dart';
import 'package:provider/provider.dart';

import 'helpers/fonts.dart';

// ---------------------------------------------------------------------------
// The fake API
// ---------------------------------------------------------------------------

class _MemoryTokens extends TokenStore {
  String? access;
  String? refresh;

  @override
  Future<String?> accessToken() async => access;
  @override
  Future<String?> refreshToken() async => refresh;
  @override
  Future<void> save({required String accessToken, required String refreshToken}) async {
    access = accessToken;
    refresh = refreshToken;
  }

  @override
  Future<void> clear() async => access = refresh = null;
}

typedef _Handler = FutureOr<Object> Function(Map<String, dynamic>? body);

/// A handler's answer for "the phone has no network".
class _Offline {
  const _Offline();
}

/// Answers each request from a table and records it with its body. A handler may
/// answer later (a Future it holds open), with `(status, rawBody)`, or `_Offline`.
class _Api implements HttpClientAdapter {
  _Api(this.routes);

  final Map<String, _Handler> routes;
  final List<(String, Map<String, dynamic>?)> calls = [];

  int count(String key) => calls.where((c) => c.$1 == key).length;
  Map<String, dynamic>? lastBody(String key) => calls.lastWhere((c) => c.$1 == key).$2;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final body = options.data is Map ? (options.data as Map).cast<String, dynamic>() : null;
    final key = '${options.method} ${options.path}';
    calls.add((key, body));
    final handler = routes[key];
    if (handler == null) return ResponseBody.fromString('{"message":"Not found"}', 404, headers: _json);
    final result = await handler(body);
    if (result is _Offline) throw DioException.connectionError(requestOptions: options, reason: 'no network');
    if (result is (int, String)) return ResponseBody.fromString(result.$2, result.$1, headers: _json);
    return ResponseBody.fromString(jsonEncode(result), 200, headers: _json);
  }

  static final _json = {
    Headers.contentTypeHeader: [Headers.jsonContentType],
  };

  @override
  void close({bool force = false}) {}
}

const _me = {
  'id': 'u1',
  'email': 'buyer@icr.dev',
  'firstName': 'Bharat',
  'lastName': 'Buyer',
  'role': 'BUYER',
  'phone': '+919879879898',
};
const _unauthorized = (401, '{"statusCode":401,"message":"Unauthorized"}');
const _serverError = (500, '{"statusCode":500,"message":"Internal server error"}');

/// What the API answers a refused body with: Nest's 400 and its list of reasons.
final _badRequest = (
  400,
  jsonEncode({
    'statusCode': 400,
    'message': ['email must be an email', 'message must be shorter than or equal to 4000 characters'],
    'path': '/api/v1/contact',
    'timestamp': '2026-10-25T09:00:00.000Z',
  }),
);
const _throttled = (429, '{"statusCode":429,"message":"ThrottlerException: Too Many Requests"}');

class _H {
  _H(this.api, this.client, this.controller);

  final _Api api;
  final ApiClient client;
  final ContactController controller;
}

_H _harness({Map<String, _Handler> routes = const {}, bool signedIn = true, String? subject, ContactTopic? topic}) {
  final api = _Api({
    'GET /auth/me': (_) => signedIn ? _me : _unauthorized,
    'GET /notifications/unread-count': (_) => signedIn ? {'unread': 2} : _unauthorized,
    'POST /contact': (_) => {'id': 'lead-1'},
    ...routes,
  });
  final tokens = _MemoryTokens()
    ..access = signedIn ? 'a1' : null
    ..refresh = signedIn ? 'r1' : null;
  final client = ApiClient(tokens: tokens, baseUrl: 'http://api.test/api/v1');
  client.dio.httpClientAdapter = api;
  return _H(
    api,
    client,
    ContactController(
      ApiContactRepository(api: client),
      subject: subject,
      topic: topic,
    ),
  );
}

// ---------------------------------------------------------------------------
// Driving the screen
// ---------------------------------------------------------------------------

const _phone = Size(390, 844);
const _small = Size(320, 568);

Future<void> _pump(
  WidgetTester tester,
  _H h, {
  Size size = _phone,
  double keyboard = 0,
  double textScale = 1,
  bool settle = true,
  VoidCallback? onBack,
  VoidCallback? onBell,
  VoidCallback? onRaise,
  VoidCallback? onQuote,
  Future<void> Function(BuildContext, Uri)? opener,
  String? subject,
}) async {
  tester.view.physicalSize = Size(size.width * 2, size.height * 2);
  tester.view.devicePixelRatio = 2;
  if (keyboard > 0) tester.view.viewInsets = FakeViewPadding(bottom: keyboard * 2);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(const SizedBox()); // a second screen in one test starts afresh
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      builder: textScale == 1
          ? null
          : (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)),
              child: child!,
            ),
      home: ChangeNotifierProvider<ContactController>.value(
        value: h.controller,
        child: ContactScreen(
          subject: subject,
          onBack: onBack,
          onBell: onBell,
          onRaiseRequest: onRaise,
          onRequestQuote: onQuote,
          opener: opener ?? (_, _) async {},
        ),
      ),
    ),
  );
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

Finder _key(String k) => find.byKey(ValueKey(k));

/// Scrolls [finder] into view and lets the frame settle (a tap reads the new position).
Future<void> _see(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pump();
}

Future<void> _type(WidgetTester tester, String field, String text) async {
  await _see(tester, _key('contact-$field'));
  await tester.enterText(_key('contact-$field'), text);
  await tester.pump();
}

Future<void> _topic(WidgetTester tester, ContactTopic t) async {
  await _see(tester, _key('topic-${t.api}'));
  await tester.tap(_key('topic-${t.api}'));
  await tester.pump();
}

/// Settles before the tap: a field just typed in may still be scrolling its caret into view, and a list that is
/// moving takes no taps. When Send is already in view, `_see` does not scroll, so nothing stops that animation.
Future<void> _tapSend(WidgetTester tester) async {
  await _see(tester, _key('contact-send'));
  await tester.pumpAndSettle();
  await tester.tap(_key('contact-send'));
  await tester.pump();
}

/// The four fields a send needs (the phone included, since it is required — owner, 12 Nov 2026).
Future<void> _fill(
  WidgetTester tester, {
  String name = 'Sam Rao',
  String email = 'sam@acme.com',
  String phone = '+91 98765 43210',
  String? message,
}) async {
  await _type(tester, 'name', name);
  await _type(tester, 'email', email);
  await _type(tester, 'phone', phone);
  await _type(tester, 'message', message ?? 'We would like to know more about chapter membership.');
}

String _text(WidgetTester tester, String field) => tester.widget<TextField>(_key('contact-$field')).controller!.text;

ChipTone _tone(WidgetTester tester, ContactTopic t) => tester.widget<IcrChip>(_key('topic-${t.api}')).tone;

String _error(WidgetTester tester) => tester.widget<Text>(_key('contact-error')).data!;

Future<void> _shot(WidgetTester tester, String name) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.ancestor(of: find.byType(ContactScreen), matching: find.byType(RepaintBoundary)).first,
  );
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 2);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    Directory('build/screens').createSync(recursive: true);
    File('build/screens/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
  });
}

// ---------------------------------------------------------------------------
// What `class-validator`'s `@IsEmail()` answered in the portal (node, 25 Oct
// 2026, class-validator 0.14.4 / validator 13.15), recorded verbatim.
// ---------------------------------------------------------------------------

String _a(int n) => 'a' * n;

final _recorded = <(String, bool)>[
  ('sam@acme.com', true),
  ('sam.rao@acme.co.in', true),
  ('sam+tag@acme.com', true),
  ('o\'brien@acme.com', true),
  ('a@b.co', true),
  ('x_y@acme.io', true),
  ('sam@acme', false),
  ('sam@', false),
  ('@acme.com', false),
  ('sam', false),
  ('', false),
  ('sam acme@acme.com', false),
  ('sam@acme .com', false),
  ('sam@@acme.com', false),
  ('.sam@acme.com', false),
  ('sam.@acme.com', false),
  ('sa..m@acme.com', false),
  ('sam@acme..com', false),
  ('sam@-acme.com', false),
  ('sam@acme-.com', false),
  ('sam@acme.c', false),
  ('sam@acme.123', false),
  ('sam@acme.com.', false),
  ('sam@sub.acme.com', true),
  ('sam@ac_me.com', false),
  ('Sam@ACME.COM', true),
  ('sam@acme.co.uk', true),
  ('sam@xn--bcher-kva.de', true),
  ('jos\u{e9}@acme.com', true),
  ('sam@b\u{fc}cher.de', true),
  ('"sam rao"@acme.com', true),
  ('"sam@acme.com', false),
  ('sam@[127.0.0.1]', false),
  ('sam@127.0.0.1', false),
  ('sam@acme.com ', false),
  (' sam@acme.com', false),
  ('sam@acme.c0m', false),
  ('sam@acme.com\n', false),
  ('sam,rao@acme.com', false),
  ('sam(rao)@acme.com', false),
  ('sam@acme.technology', true),
  ('sam@acme.photography', true),
  ('\u{ff53}am@acme.com', true),
  ('\u{65e5}\u{672c}@acme.com', true),
  ('sam@\u{65e5}\u{672c}.jp', true),
  ('sam@acme.\u{65e5}\u{672c}', true),
  ('!#\$%&\'*+-/=?^_`{|}~@acme.com', true),
  ('sam<rao>@acme.com', false),
  ('Sam Rao <sam@acme.com>', false),
  ('sam@a.b', false),
  ('sam@a-b.co', true),
  ('sam@1acme.com', true),
  ('sam@acme.com@acme.com', false),
  ('${_a(64)}@acme.com', true),
  ('${_a(65)}@acme.com', false),
  ('sam@${_a(63)}.com', true),
  ('sam@${_a(64)}.com', false),
  ('a@${_a(60)}.${_a(60)}.${_a(60)}.${_a(60)}.com', true),
  ('a@${_a(60)}.${_a(60)}.${_a(60)}.${_a(60)}.${_a(10)}.com', false),
];

void main() {
  setUpAll(loadAppFonts);

  // -------------------------------------------------------------------------
  group('the API\'s rules (CreateContactDto)', () {
    test('the email check answers exactly what the API\'s @IsEmail() answered, case by case', () {
      final wrong = [
        for (final (value, accepted) in _recorded)
          if (isApiEmail(value) != accepted)
            '"${value.length > 40 ? '${value.substring(0, 40)}...' : value}" ($accepted)',
      ];
      expect(wrong, isEmpty);
      expect(_recorded.length, greaterThan(55));
    });

    test('the form words every refusal, and only refuses what the API refuses', () {
      expect(ContactRules.name(''), 'Enter your name.');
      expect(ContactRules.name('   '), 'Enter your name.');
      expect(ContactRules.name('a' * 120), isNull);
      expect(ContactRules.name('a' * 121), 'Use 120 characters or fewer for your name.');
      expect(ContactRules.name('  ${'a' * 120}  '), isNull, reason: 'it is sent trimmed');

      expect(ContactRules.email(''), 'Enter your email address.');
      expect(ContactRules.email('sam'), 'Enter a valid email address.');
      expect(ContactRules.email('sam@acme'), 'Enter a valid email address.');
      expect(ContactRules.email('  sam@acme.com  '), isNull, reason: 'it is sent trimmed');

      expect(
        ContactRules.phone(''),
        'Enter your mobile number.',
        reason: 'the form requires a phone (owner, 12 Nov 2026), as the API has since 9 Nov 2026',
      );
      expect(
        ContactRules.phone('not a number but short'),
        isNull,
        reason: 'the form checks only the length; the API\'s @IsPhone checks the shape, and its sentence is shown',
      );
      expect(ContactRules.phone('1' * 30), isNull);
      expect(ContactRules.phone('1' * 31), 'Use 30 characters or fewer for the mobile number.');

      expect(ContactRules.message(''), 'Enter your message.');
      expect(ContactRules.message(' \n '), 'Enter your message.');
      expect(ContactRules.message('a' * 4000), isNull);
      expect(ContactRules.message('a' * 4001), 'Use 4,000 characters or fewer for your message.');
    });

    test('the limits are the DTO\'s', () {
      expect(ContactLimits.name, 120);
      expect(ContactLimits.phone, 30);
      expect(ContactLimits.message, 4000);
    });

    test('the topics are the website\'s ten, in its order, with the modules\' names', () {
      expect(
        [for (final t in ContactTopic.values) (t.api, t.label)],
        [
          ('MENTORSHIP', 'Mentorship'),
          ('JOBS', 'Jobs'),
          ('SUPPLIER_MART', 'Market Place'),
          ('FORUM', 'Discussion Forum'),
          ('LIBRARY', 'Digital Library'),
          ('LEARNING', 'Learning'),
          ('CHAPTERS_COUNCILS', 'Chapters & Councils'),
          ('EVENTS', 'Events'),
          ('GET_INVOLVED', 'Get Involved'),
          ('OTHER', 'Something Else'),
        ],
      );
      expect(ContactTopic.fromApi('PRESS'), isNull, reason: 'a topic from before 9 Nov 2026, which the API refuses');
      for (final old in ['MEMBERSHIP', 'VENDOR', 'VOLUNTEER', 'PARTNERSHIP', 'SUPPORT', 'CERTIFICATION']) {
        expect(ContactTopic.fromApi(old), isNull, reason: old);
      }
      expect(ContactTopic.fromApi('GET_INVOLVED'), ContactTopic.getInvolved);
      expect(ContactTopic.fromApi('SUPPLIER_MART'), ContactTopic.marketPlace);
      expect(ContactTopic.fromApi(null), isNull);
    });

    test('every topic the app sends is one the API accepts, and the app offers every one of them', () {
      // `CreateContactDto.topic` is `@IsIn(CONTACT_TOPICS)`: the nine `IcrModule` keys, then OTHER (the portal's
      // packages/shared/src/contact.ts since 9 Nov 2026; the same list in dev's /api/docs-json on 11 Dec 2026).
      const accepted = [
        'MENTORSHIP',
        'JOBS',
        'SUPPLIER_MART',
        'FORUM',
        'LIBRARY',
        'LEARNING',
        'CHAPTERS_COUNCILS',
        'EVENTS',
        'GET_INVOLVED',
        'OTHER',
      ];
      expect(
        [
          for (final t in ContactTopic.values)
            if (!accepted.contains(t.api)) t.api,
        ],
        isEmpty,
        reason: 'the API answers these with a 400, and each refused try counts against its 5 a minute',
      );
      expect(
        [
          for (final key in accepted)
            if (ContactTopic.fromApi(key) == null) key,
        ],
        isEmpty,
        reason: 'topics the website offers and the app does not',
      );
    });

    test('the body is the DTO\'s fields and nothing else: no empty phone, never the honeypot', () {
      const withPhone = ContactMessage(
        name: 'Sam Rao',
        email: 'sam@acme.com',
        phone: '+91 98765 43210',
        topic: ContactTopic.other,
        message: 'Hello',
      );
      expect(withPhone.toJson(), {
        'name': 'Sam Rao',
        'email': 'sam@acme.com',
        'phone': '+91 98765 43210',
        'topic': 'OTHER',
        'message': 'Hello',
      });
      const noPhone = ContactMessage(
        name: 'S',
        email: 'sam@acme.com',
        phone: '',
        topic: ContactTopic.other,
        message: 'm',
      );
      expect(noPhone.toJson().containsKey('phone'), isFalse);
      expect(noPhone.toJson().containsKey('website'), isFalse);
    });

    test('a subject picks the topic the website files it under (LEGACY_CONTACT_TOPICS)', () {
      // What is sent: the API key of the topic picked.
      String guess(String? subject) => ContactTopic.guess(subject).api;
      expect(guess(null), 'OTHER', reason: 'the website\'s select starts empty; the app starts on Something Else');
      expect(guess('  '), 'OTHER');
      expect(
        guess('Partner Institution Enterprise / University plan'),
        'OTHER',
        reason: 'B6: a plan\'s Contact Us; the website files its "Talk to us" (MEMBERSHIP) under OTHER',
      );
      expect(guess('I\'d like to talk about the Supplier Enterprise plan.'), 'OTHER', reason: 'the plan, not selling');
      expect(guess('Host or propose an event'), 'OTHER', reason: 'PARTNERSHIP is filed under OTHER');
      expect(guess('Sponsor the summit'), 'OTHER');
      expect(guess('Volunteer for a committee'), 'GET_INVOLVED', reason: 'VOLUNTEER is filed under GET_INVOLVED');
      expect(guess('Join a chapter'), 'CHAPTERS_COUNCILS');
      expect(guess('Become a supplier'), 'SUPPLIER_MART', reason: 'VENDOR is filed under SUPPLIER_MART');
      expect(guess('Press enquiry'), 'OTHER', reason: 'PRESS is filed under OTHER');
      expect(guess('I cannot log in'), 'OTHER', reason: 'SUPPORT is filed under OTHER');
      expect(guess('Express delivery'), 'OTHER', reason: 'nothing in it names a topic');
      expect(guess('Date and location request: Facility Management (FM101)'), 'OTHER');
    });
  });

  // -------------------------------------------------------------------------
  group('the API repository', () {
    test('a signed-in member is read from /auth/me, phone included', () async {
      final h = _harness();
      final sender = await ApiContactRepository(api: h.client).sender();
      expect(sender!.name, 'Bharat Buyer');
      expect(sender.email, 'buyer@icr.dev');
      expect(sender.phone, '+919879879898');
    });

    test('a visitor (401) is nobody, not a failure; a 500 or no network is a failure', () async {
      expect(await ApiContactRepository(api: _harness(signedIn: false).client).sender(), isNull);

      final broken = _harness(routes: {'GET /auth/me': (_) => _serverError});
      await expectLater(
        ApiContactRepository(api: broken.client).sender(),
        throwsA(isA<ApiError>().having((e) => e.statusCode, 'status', 500)),
      );

      final offline = _harness(routes: {'GET /auth/me': (_) => const _Offline()});
      await expectLater(
        ApiContactRepository(api: offline.client).sender(),
        throwsA(isA<ApiError>().having((e) => e.isOffline, 'offline', isTrue)),
      );
    });

    test('send posts the body to /contact and answers the API\'s id', () async {
      final h = _harness(
        routes: {
          'POST /contact': (_) => {'id': 'lead-9'},
        },
      );
      final id = await ApiContactRepository(
        api: h.client,
      ).send(const ContactMessage(name: 'Sam', email: 'sam@acme.com', topic: ContactTopic.marketPlace, message: 'Hi'));
      expect(id, 'lead-9');
      expect(h.api.lastBody('POST /contact'), {
        'name': 'Sam',
        'email': 'sam@acme.com',
        'topic': 'SUPPLIER_MART',
        'message': 'Hi',
      });
    });

    test('a refusal arrives as the API\'s own sentences', () async {
      final h = _harness(routes: {'POST /contact': (_) => _badRequest});
      await expectLater(
        ApiContactRepository(
          api: h.client,
        ).send(const ContactMessage(name: 'Sam', email: 'x', topic: ContactTopic.marketPlace, message: 'Hi')),
        throwsA(
          isA<ApiError>()
              .having((e) => e.statusCode, 'status', 400)
              .having(
                (e) => e.message,
                'message',
                'email must be an email\nmessage must be shorter than or equal to 4000 characters',
              ),
        ),
      );
    });

    test('the bell is 0 for a visitor, and for an API that does not answer', () async {
      expect(await ApiContactRepository(api: _harness(signedIn: false).client).unreadNotifications(), 0);
      final broken = _harness(routes: {'GET /notifications/unread-count': (_) => _serverError});
      expect(await ApiContactRepository(api: broken.client).unreadNotifications(), 0);
      expect(await ApiContactRepository(api: _harness().client).unreadNotifications(), 2);
    });
  });

  // -------------------------------------------------------------------------
  group('an anonymous visitor', () {
    testWidgets('gets an empty form that works: nothing prefilled, no support-request note', (tester) async {
      final h = _harness(signedIn: false);
      await _pump(tester, h, onRaise: () {});

      expect(h.api.count('GET /auth/me'), 1);
      expect(_text(tester, 'name'), '');
      expect(_text(tester, 'email'), '');
      expect(_text(tester, 'phone'), '');
      expect(_text(tester, 'message'), '');
      expect(_key('contact-raise'), findsNothing, reason: 'only a signed-in member is pointed to a support request');
      expect(_key('contact-identity-failed'), findsNothing, reason: 'a 401 is "nobody is signed in", not a failure');
      expect(_key('contact-checking'), findsNothing);
      expect(find.text('Talk to the ICR team'), findsNothing, reason: 'the heading went (owner, 12 Nov 2026)');
      expect(find.text('Send'), findsOneWidget);
    });

    testWidgets('sends the DTO\'s body: trimmed, no website, phone only when typed', (tester) async {
      final h = _harness(signedIn: false);
      await _pump(tester, h);

      await _type(tester, 'name', '  Sam Rao  ');
      await _type(tester, 'email', '  sam@acme.com ');
      await _type(tester, 'phone', '  +91 98765 43210 ');
      await _topic(tester, ContactTopic.other);
      await _type(tester, 'message', '  Hello team \n');
      await _tapSend(tester);
      await tester.pumpAndSettle();

      expect(h.api.count('POST /contact'), 1);
      expect(h.api.lastBody('POST /contact'), {
        'name': 'Sam Rao',
        'email': 'sam@acme.com',
        'phone': '+91 98765 43210',
        'topic': 'OTHER',
        'message': 'Hello team',
      });
      expect(h.api.lastBody('POST /contact')!.containsKey('website'), isFalse);
    });

    testWidgets('refuses a send with no phone (owner, 12 Nov 2026), and the topic starts on Something Else', (
      tester,
    ) async {
      final h = _harness(signedIn: false);
      await _pump(tester, h);
      expect(_tone(tester, ContactTopic.other), ChipTone.primary);

      await _fill(tester, phone: '');
      await _tapSend(tester);
      await tester.pumpAndSettle();
      expect(find.text('Enter your mobile number.'), findsOneWidget);
      expect(h.api.count('POST /contact'), 0);

      await _type(tester, 'phone', '+91 98765 43210');
      await _tapSend(tester);
      await tester.pumpAndSettle();
      expect(h.api.lastBody('POST /contact'), {
        'name': 'Sam Rao',
        'email': 'sam@acme.com',
        'phone': '+91 98765 43210',
        'topic': 'OTHER',
        'message': 'We would like to know more about chapter membership.',
      });
    });
  });

  // -------------------------------------------------------------------------
  group('a signed-in member', () {
    testWidgets('has name, email and phone filled in from /auth/me, and the bell count', (tester) async {
      final handle = tester.ensureSemantics();
      final h = _harness();
      await _pump(tester, h);

      expect(_text(tester, 'name'), 'Bharat Buyer');
      expect(_text(tester, 'email'), 'buyer@icr.dev');
      expect(_text(tester, 'phone'), '+919879879898');
      expect(_text(tester, 'message'), '');
      expect(find.bySemanticsLabel('Notifications, 2 unread'), findsOneWidget);
      expect(h.controller.signedIn, isTrue);
      handle.dispose();
    });

    testWidgets('can still change what was filled in, and what is sent is what the form says', (tester) async {
      final h = _harness();
      await _pump(tester, h);

      await _type(tester, 'name', 'B. Buyer');
      await _type(tester, 'phone', '+91 99999 00000');
      await _type(tester, 'message', 'A question');
      await _tapSend(tester);
      await tester.pumpAndSettle();

      expect(h.api.lastBody('POST /contact'), {
        'name': 'B. Buyer',
        'email': 'buyer@icr.dev',
        'phone': '+91 99999 00000',
        'topic': 'OTHER',
        'message': 'A question',
      });
    });

    testWidgets('is told a support request serves them better, and the button calls the lead\'s callback', (
      tester,
    ) async {
      var raised = 0;
      final h = _harness();
      await _pump(tester, h, onRaise: () => raised++);

      expect(find.textContaining('A support request gives you a reference number'), findsOneWidget);
      await _see(tester, _key('contact-raise'));
      await tester.tap(_key('contact-raise'));
      expect(raised, 1);
    });

    testWidgets('is not pointed anywhere when the lead gave no callback, and not after the message is sent', (
      tester,
    ) async {
      final h = _harness();
      await _pump(tester, h);
      expect(_key('contact-raise'), findsNothing);

      var raised = 0;
      final again = _harness();
      await _pump(tester, again, onRaise: () => raised++);
      expect(_key('contact-raise'), findsOneWidget);
      await _type(tester, 'message', 'Hello');
      await _tapSend(tester);
      await tester.pumpAndSettle();
      expect(_key('contact-sent'), findsOneWidget);
      expect(_key('contact-raise'), findsNothing);
      expect(raised, 0);
    });
  });

  // -------------------------------------------------------------------------
  group('reading who is signed in', () {
    testWidgets('shows a loading line while it is asked, and the form is usable at once', (tester) async {
      final gate = Completer<void>();
      final h = _harness(
        routes: {
          'GET /auth/me': (_) async {
            await gate.future;
            return _me;
          },
        },
      );
      await _pump(tester, h, settle: false);

      expect(_key('contact-checking'), findsOneWidget);
      expect(find.text('Checking whether you are signed in…'), findsOneWidget);
      await _type(tester, 'name', 'Early Bird');

      gate.complete();
      await tester.pumpAndSettle();
      expect(_key('contact-checking'), findsNothing);
      expect(_text(tester, 'name'), 'Early Bird', reason: 'what the person typed is never overwritten');
      expect(_text(tester, 'email'), 'buyer@icr.dev', reason: 'the empty fields are filled in');
      expect(_text(tester, 'phone'), '+919879879898');
    });

    testWidgets('a failed read says so with a Retry, the form still sends, and Retry fills it in', (tester) async {
      var asked = 0;
      final h = _harness(routes: {'GET /auth/me': (_) => ++asked == 1 ? _serverError : _me});
      await _pump(tester, h);

      expect(_key('contact-identity-failed'), findsOneWidget);
      expect(find.textContaining('Unable to check whether you are signed in'), findsOneWidget);
      expect(_text(tester, 'name'), '');
      expect(h.controller.signedIn, isFalse);

      await tester.tap(_key('contact-identity-retry'));
      await tester.pumpAndSettle();
      expect(asked, 2);
      expect(_key('contact-identity-failed'), findsNothing);
      expect(_text(tester, 'name'), 'Bharat Buyer');
      expect(h.controller.signedIn, isTrue);
    });

    testWidgets('with no network the visitor can still write, and the send then says what is wrong', (tester) async {
      final h = _harness(
        routes: {
          'GET /auth/me': (_) => const _Offline(),
          'GET /notifications/unread-count': (_) => const _Offline(),
          'POST /contact': (_) => const _Offline(),
        },
      );
      await _pump(tester, h);
      expect(_key('contact-identity-failed'), findsOneWidget);

      await _fill(tester);
      await _tapSend(tester);
      await tester.pumpAndSettle();
      expect(_error(tester), "Can't reach ICR right now. Check your connection and try again.");
      expect(_text(tester, 'message'), 'We would like to know more about chapter membership.');
    });
  });

  // -------------------------------------------------------------------------
  group('a subject handed in by another screen', () {
    testWidgets('opens the message, picks the topic and puts the cursor after it', (tester) async {
      final h = _harness(signedIn: false, subject: 'Become a supplier');
      await _pump(tester, h);

      expect(_text(tester, 'message'), 'Become a supplier\n\n');
      expect(h.controller.message.selection, const TextSelection.collapsed(offset: 19));
      expect(_tone(tester, ContactTopic.marketPlace), ChipTone.primary);
      expect(_tone(tester, ContactTopic.other), ChipTone.outlined);
    });

    testWidgets('a topic named outright wins over the guess; the person can still change it', (tester) async {
      final h = _harness(signedIn: false, subject: 'Host or propose an event', topic: ContactTopic.events);
      await _pump(tester, h);
      expect(_tone(tester, ContactTopic.events), ChipTone.primary);
      expect(_tone(tester, ContactTopic.other), ChipTone.outlined, reason: 'what the subject alone would pick');

      await _topic(tester, ContactTopic.marketPlace);
      expect(_tone(tester, ContactTopic.marketPlace), ChipTone.primary);
      expect(_tone(tester, ContactTopic.events), ChipTone.outlined);
    });

    testWidgets('the screen hands its own subject to a controller built without one, once', (tester) async {
      final h = _harness(signedIn: false);
      await _pump(tester, h, subject: 'Volunteer for a committee');

      expect(_text(tester, 'message'), 'Volunteer for a committee\n\n');
      expect(_tone(tester, ContactTopic.getInvolved), ChipTone.primary);
    });

    testWidgets('never writes over a message the person has begun', (tester) async {
      final h = _harness(signedIn: false);
      h.controller.message.text = 'Already typing';
      h.controller.applySubject('Become a supplier');
      expect(h.controller.message.text, 'Already typing');
      expect(
        h.controller.topic,
        ContactTopic.other,
        reason: 'the subject was not applied, so the topic is not guessed',
      );
      await _pump(tester, h);
      expect(_text(tester, 'message'), 'Already typing');
    });

    testWidgets('the subject goes out as the first line of the message', (tester) async {
      final h = _harness(signedIn: false, subject: 'Host or propose an event');
      await _pump(tester, h);
      await _type(tester, 'name', 'Sam');
      await _type(tester, 'email', 'sam@acme.com');
      await _type(tester, 'phone', '+91 98765 43210');
      await _type(tester, 'message', 'Host or propose an event\n\nA summit in Pune in March.');
      await _tapSend(tester);
      await tester.pumpAndSettle();

      final body = h.api.lastBody('POST /contact')!;
      expect(body['topic'], 'OTHER');
      expect(body['message'], 'Host or propose an event\n\nA summit in Pune in March.');
    });
  });

  // -------------------------------------------------------------------------
  group('the topic chips', () {
    testWidgets('show all ten in the website\'s words, one selected at a time', (tester) async {
      final h = _harness(signedIn: false);
      await _pump(tester, h);

      expect(ContactTopic.values, hasLength(10));
      for (final t in ContactTopic.values) {
        expect(find.text(t.label), findsOneWidget);
      }
      expect(ContactTopic.values.where((t) => _tone(tester, t) == ChipTone.primary), [ContactTopic.other]);

      await _topic(tester, ContactTopic.events);
      expect(ContactTopic.values.where((t) => _tone(tester, t) == ChipTone.primary), [ContactTopic.events]);
    });

    for (final t in ContactTopic.values) {
      testWidgets('${t.label} is sent as ${t.api}', (tester) async {
        final h = _harness(signedIn: false);
        await _pump(tester, h);
        await _fill(tester);
        await _topic(tester, t);
        await _tapSend(tester);
        await tester.pumpAndSettle();

        expect(h.api.lastBody('POST /contact')!['topic'], t.api);
      });
    }
  });

  // -------------------------------------------------------------------------
  group('validation', () {
    testWidgets('shows nothing until a send is tried, then names every field that is wrong, and sends nothing', (
      tester,
    ) async {
      final h = _harness(signedIn: false);
      await _pump(tester, h);
      expect(find.text('Enter your name.'), findsNothing);

      await _tapSend(tester);
      await tester.pumpAndSettle();

      expect(find.text('Enter your name.'), findsOneWidget);
      expect(find.text('Enter your email address.'), findsOneWidget);
      expect(find.text('Enter your message.'), findsOneWidget);
      expect(h.api.count('POST /contact'), 0);
    });

    testWidgets('then follows the typing: the reason changes, and goes when the field is right', (tester) async {
      final h = _harness(signedIn: false);
      await _pump(tester, h);
      await _tapSend(tester);
      await tester.pumpAndSettle();

      await _type(tester, 'email', 'sam');
      expect(find.text('Enter your email address.'), findsNothing);
      expect(find.text('Enter a valid email address.'), findsOneWidget);
      await _type(tester, 'email', 'sam@acme');
      expect(find.text('Enter a valid email address.'), findsOneWidget);
      await _type(tester, 'email', 'sam@acme.com');
      expect(find.text('Enter a valid email address.'), findsNothing);

      await _type(tester, 'name', 'Sam');
      expect(find.text('Enter your name.'), findsNothing);
      expect(find.text('Enter your message.'), findsOneWidget, reason: 'the fields not touched keep their reason');

      await _type(tester, 'message', 'Hello');
      expect(find.text('Enter your message.'), findsNothing);
      expect(h.api.count('POST /contact'), 0, reason: 'fixing the fields does not send by itself');
    });

    testWidgets('refuses an email the API\'s @IsEmail() refuses', (tester) async {
      final h = _harness(signedIn: false);
      await _pump(tester, h);
      await _fill(tester, email: 'sam@acme..com');
      await _tapSend(tester);
      await tester.pumpAndSettle();

      expect(find.text('Enter a valid email address.'), findsOneWidget);
      expect(h.api.count('POST /contact'), 0);
    });

    testWidgets('a name over 120 characters and a phone over 30 are refused before the API', (tester) async {
      final h = _harness(signedIn: false);
      await _pump(tester, h);
      await _fill(tester, name: 'n' * 121);
      await _type(tester, 'phone', '9' * 31);
      await _tapSend(tester);
      await tester.pumpAndSettle();

      expect(find.text('Use 120 characters or fewer for your name.'), findsOneWidget);
      expect(find.text('Use 30 characters or fewer for the mobile number.'), findsOneWidget);
      expect(h.api.count('POST /contact'), 0);

      await _type(tester, 'name', 'n' * 120);
      await _type(tester, 'phone', '9' * 30);
      await _tapSend(tester);
      await tester.pumpAndSettle();
      expect(h.api.count('POST /contact'), 1, reason: 'exactly at the limits is accepted');
    });

    testWidgets('the message box stops at 4000 characters, and a longer one set from code is still refused', (
      tester,
    ) async {
      final h = _harness(signedIn: false);
      await _pump(tester, h);
      await _fill(tester);
      await _type(tester, 'message', 'a' * 4100);
      expect(_text(tester, 'message').length, 4000);

      h.controller.message.text = 'a' * 4001;
      await _tapSend(tester);
      await tester.pumpAndSettle();
      expect(find.text('Use 4,000 characters or fewer for your message.'), findsOneWidget);
      expect(h.api.count('POST /contact'), 0);
    });

    testWidgets('a message of only spaces is not a message', (tester) async {
      final h = _harness(signedIn: false);
      await _pump(tester, h);
      await _fill(tester, message: '   \n  ');
      await _tapSend(tester);
      await tester.pumpAndSettle();
      expect(find.text('Enter your message.'), findsOneWidget);
      expect(h.api.count('POST /contact'), 0);
    });
  });

  // -------------------------------------------------------------------------
  group('when the API refuses', () {
    testWidgets('a 400 with a list of reasons is shown line by line, and everything typed stays', (tester) async {
      final h = _harness(signedIn: false, routes: {'POST /contact': (_) => _badRequest});
      await _pump(tester, h);
      await _fill(tester);
      await _type(tester, 'phone', '+91 98765 43210');
      await _topic(tester, ContactTopic.marketPlace);
      await _tapSend(tester);
      await tester.pumpAndSettle();

      expect(_error(tester), 'email must be an email\nmessage must be shorter than or equal to 4000 characters');
      expect(_text(tester, 'name'), 'Sam Rao');
      expect(_text(tester, 'email'), 'sam@acme.com');
      expect(_text(tester, 'phone'), '+91 98765 43210');
      expect(_text(tester, 'message'), 'We would like to know more about chapter membership.');
      expect(_tone(tester, ContactTopic.marketPlace), ChipTone.primary);
      expect(_key('contact-sent'), findsNothing);
      // The button is usable again.
      expect(find.text('Send'), findsOneWidget);
      expect(h.controller.sending, isFalse);
    });

    testWidgets('a 429 reads as the website\'s "could not send", with a minute\'s wait and everything kept', (
      tester,
    ) async {
      // B6: the limit is 5 tries a minute per network address, refused tries included, so the sentence never says
      // the person sent too many.
      var answers = 0;
      final h = _harness(signedIn: false, routes: {'POST /contact': (_) => ++answers == 1 ? _throttled : _badRequest});
      await _pump(tester, h);
      await _fill(tester);
      await _tapSend(tester);
      await tester.pumpAndSettle();

      expect(
        _error(tester),
        'Could not send your message right now. Wait a minute, then send again. Your message is kept.',
      );
      expect(_text(tester, 'name'), 'Sam Rao');
      expect(_text(tester, 'email'), 'sam@acme.com');
      expect(_text(tester, 'phone'), '+91 98765 43210');
      expect(_text(tester, 'message'), 'We would like to know more about chapter membership.');
      expect(_key('contact-sent'), findsNothing);

      await _type(tester, 'message', 'We would like to know more about chapter membership. Thanks.');
      expect(_key('contact-error'), findsNothing, reason: 'the person is answering it');

      // Only a 429 is worded by the app: any other refusal is still the API's own sentences.
      await _tapSend(tester);
      await tester.pumpAndSettle();
      expect(_error(tester), 'email must be an email\nmessage must be shorter than or equal to 4000 characters');
    });

    testWidgets('with no network the message says so in words, and keeps everything', (tester) async {
      final h = _harness(signedIn: false, routes: {'POST /contact': (_) => const _Offline()});
      await _pump(tester, h);
      await _fill(tester);
      await _tapSend(tester);
      await tester.pumpAndSettle();

      expect(_error(tester), "Can't reach ICR right now. Check your connection and try again.");
      expect(_text(tester, 'name'), 'Sam Rao');
      expect(_text(tester, 'message'), 'We would like to know more about chapter membership.');
    });

    testWidgets('a 500 shows the API\'s sentence', (tester) async {
      final h = _harness(signedIn: false, routes: {'POST /contact': (_) => _serverError});
      await _pump(tester, h);
      await _fill(tester);
      await _tapSend(tester);
      await tester.pumpAndSettle();
      expect(_error(tester), 'Internal server error');
    });

    testWidgets('after a refusal the same text can be sent again, and goes through', (tester) async {
      var answers = 0;
      final h = _harness(
        signedIn: false,
        routes: {
          'POST /contact': (_) => ++answers == 1 ? _badRequest : {'id': 'lead-2'},
        },
      );
      await _pump(tester, h);
      await _fill(tester);
      await _tapSend(tester);
      await tester.pumpAndSettle();
      expect(_key('contact-error'), findsOneWidget);

      await _tapSend(tester);
      await tester.pumpAndSettle();
      expect(h.api.count('POST /contact'), 2);
      expect(
        h.api.calls.where((c) => c.$1 == 'POST /contact').map((c) => jsonEncode(c.$2)).toSet().length,
        1,
        reason: 'the very same body',
      );
      expect(_key('contact-sent'), findsOneWidget);
      expect(h.controller.sentId, 'lead-2');
    });
  });

  // -------------------------------------------------------------------------
  group('sending', () {
    testWidgets('blocks a double send: one request however often the button is hit', (tester) async {
      final gate = Completer<void>();
      final h = _harness(
        signedIn: false,
        routes: {
          'POST /contact': (_) async {
            await gate.future;
            return {'id': 'lead-1'};
          },
        },
      );
      await _pump(tester, h);
      await _fill(tester);

      await _tapSend(tester);
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.text('Sending…'), findsOneWidget);
      await tester.tap(_key('contact-send'), warnIfMissed: false);
      await tester.pump();
      await tester.tap(_key('contact-send'), warnIfMissed: false);
      await tester.pump();
      expect(await h.controller.send(), isFalse, reason: 'the controller refuses too, whatever the button does');
      expect(h.api.count('POST /contact'), 1);

      // The form is held still while it goes: no editing, no topic change.
      expect(tester.widget<TextField>(_key('contact-name')).enabled, isFalse);
      await tester.tap(_key('topic-EVENTS'), warnIfMissed: false);
      await tester.pump();
      expect(h.controller.topic, ContactTopic.other);

      gate.complete();
      await tester.pumpAndSettle();
      expect(h.api.count('POST /contact'), 1);
      expect(_key('contact-sent'), findsOneWidget);
    });

    testWidgets('a sent message shows Message sent, who the reply goes to, and hides the form', (tester) async {
      final h = _harness(signedIn: false);
      await _pump(tester, h);
      await _fill(tester);
      await _tapSend(tester);
      await tester.pumpAndSettle();

      expect(find.text('Message Sent'), findsOneWidget);
      expect(find.textContaining('We have received your message'), findsOneWidget);
      expect(find.text('We will reply to sam@acme.com.'), findsOneWidget);
      expect(find.text('Send Another'), findsOneWidget);
      expect(find.text('Done'), findsOneWidget);
      expect(_key('contact-send'), findsNothing);
      expect(h.controller.sentId, 'lead-1');
    });

    testWidgets('Send another brings the form back: sender and topic kept, the message gone, and it sends again', (
      tester,
    ) async {
      final h = _harness();
      await _pump(tester, h);
      await _topic(tester, ContactTopic.events);
      await _type(tester, 'message', 'First message');
      await _tapSend(tester);
      await tester.pumpAndSettle();
      expect(h.api.count('POST /contact'), 1);

      await tester.tap(_key('contact-another'));
      await tester.pumpAndSettle();
      expect(_key('contact-sent'), findsNothing);
      expect(_text(tester, 'name'), 'Bharat Buyer');
      expect(_text(tester, 'email'), 'buyer@icr.dev');
      expect(_text(tester, 'message'), '');
      expect(_tone(tester, ContactTopic.events), ChipTone.primary);
      expect(find.text('Enter your message.'), findsNothing, reason: 'a fresh form does not scold');

      await _type(tester, 'message', 'Second message');
      await _tapSend(tester);
      await tester.pumpAndSettle();
      expect(h.api.count('POST /contact'), 2);
      expect(h.api.lastBody('POST /contact')!['message'], 'Second message');
      expect(h.api.lastBody('POST /contact')!['topic'], 'EVENTS');
    });

    testWidgets('Done leaves the screen through the lead\'s onBack', (tester) async {
      var left = 0;
      final h = _harness(signedIn: false);
      await _pump(tester, h, onBack: () => left++);
      await _fill(tester);
      await _tapSend(tester);
      await tester.pumpAndSettle();

      await tester.tap(_key('contact-done'));
      expect(left, 1);
    });
  });

  // -------------------------------------------------------------------------
  group('pull to refresh', () {
    testWidgets('asks who is signed in and the bell again, and never touches what was typed', (tester) async {
      final handle = tester.ensureSemantics();
      var bell = 0;
      final h = _harness(
        routes: {
          'GET /notifications/unread-count': (_) => {'unread': ++bell == 1 ? 2 : 5},
        },
      );
      await _pump(tester, h);
      await _type(tester, 'message', 'A draft that must survive');
      await _type(tester, 'name', 'Changed Name');
      expect(find.bySemanticsLabel('Notifications, 2 unread'), findsOneWidget);

      // Back at the very top, without a pull (the form is short enough to sit at the top already, where a
      // drag would refresh): a pull only refreshes when the gesture starts at offset 0. The pull starts on the
      // Topic label: the list's middle is the message box, whose own scrolling would take the gesture.
      tester
          .state<ScrollableState>(
            find.descendant(of: find.byType(ListView).first, matching: find.byType(Scrollable)).first,
          )
          .position
          .jumpTo(0);
      await tester.pumpAndSettle();
      await tester.fling(find.text('Topic'), const Offset(0, 400), 1000);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();

      expect(h.api.count('GET /auth/me'), 2);
      expect(h.api.count('GET /notifications/unread-count'), 2);
      expect(find.bySemanticsLabel('Notifications, 5 unread'), findsOneWidget);
      expect(_text(tester, 'message'), 'A draft that must survive');
      expect(_text(tester, 'name'), 'Changed Name');
      handle.dispose();
    });

    testWidgets('works on a short page too, and recovers a failed sign-in read', (tester) async {
      var asked = 0;
      final h = _harness(routes: {'GET /auth/me': (_) => ++asked == 1 ? _serverError : _me});
      await _pump(tester, h);
      expect(_key('contact-identity-failed'), findsOneWidget);

      await tester.fling(find.text('Topic'), const Offset(0, 400), 1000);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();

      expect(_key('contact-identity-failed'), findsNothing);
      expect(_text(tester, 'name'), 'Bharat Buyer');
    });
  });

  // -------------------------------------------------------------------------
  group('reaching the team directly', () {
    testWidgets('has no card any more: no address, no hours, no quote line, even when the lead wires one', (
      tester,
    ) async {
      // The website's "Reach us directly" card was removed (owner, 12 Nov 2026).
      var quotes = 0;
      final h = _harness(signedIn: false);
      await _pump(tester, h, onQuote: () => quotes++);
      expect(find.text('Reach us directly'), findsNothing);
      expect(find.text('hello@icr.network'), findsNothing);
      expect(find.text('Mon–Fri, 9:30–18:30 IST'), findsNothing);
      expect(_key('contact-mail'), findsNothing);
      expect(_key('contact-copy'), findsNothing);
      expect(_key('contact-quote'), findsNothing);
      expect(quotes, 0);
    });
  });

  // -------------------------------------------------------------------------
  group('the title bar', () {
    testWidgets('Back calls onBack; the bell calls onBell, or opens the website\'s notifications by default', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      var back = 0;
      var bell = 0;
      final h = _harness(signedIn: false);
      await _pump(tester, h, onBack: () => back++, onBell: () => bell++);
      await tester.tap(find.bySemanticsLabel('Back'));
      await tester.tap(find.bySemanticsLabel('Notifications'));
      expect(back, 1);
      expect(bell, 1);

      final opened = <Uri>[];
      final plain = _harness(signedIn: false);
      await _pump(tester, plain, opener: (_, uri) async => opened.add(uri));
      await tester.tap(find.bySemanticsLabel('Notifications'));
      await tester.pump();
      expect(opened.map((u) => u.toString()), ['https://icr.org.in/notifications']);
      handle.dispose();
    });
  });

  // -------------------------------------------------------------------------
  group('as a route (contactRoute)', () {
    Future<void> openRoute(
      WidgetTester tester,
      _H h, {
      String? subject,
      ContactTopic? topic,
      VoidCallback? onRaise,
      bool demo = false,
    }) async {
      tester.view.physicalSize = const Size(780, 1688);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        Provider<ApiClient>.value(
          value: h.client,
          child: MaterialApp(
            theme: buildAppTheme(),
            home: Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (c) =>
                          contactRoute(c, subject: subject, topic: topic, onRaiseRequest: onRaise, demo: demo),
                    ),
                  ),
                  child: const Text('open contact'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open contact'));
      await tester.pumpAndSettle();
    }

    testWidgets('builds its own controller on the API, applies the subject, and Back pops it', (tester) async {
      final handle = tester.ensureSemantics();
      var raised = 0;
      final h = _harness();
      await openRoute(tester, h, subject: 'Become a supplier', onRaise: () => raised++);

      expect(find.text('Contact Us'), findsOneWidget);
      expect(_text(tester, 'name'), 'Bharat Buyer');
      expect(_text(tester, 'message'), 'Become a supplier\n\n');
      expect(_tone(tester, ContactTopic.marketPlace), ChipTone.primary);
      await tester.tap(_key('contact-raise'));
      expect(raised, 1);

      await tester.tap(find.bySemanticsLabel('Back'));
      await tester.pumpAndSettle();
      expect(find.text('open contact'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('sends through the API client it was given, and Done pops it', (tester) async {
      final h = _harness();
      await openRoute(tester, h, topic: ContactTopic.getInvolved);
      await _type(tester, 'message', 'I can help');
      await _tapSend(tester);
      await tester.pumpAndSettle();

      expect(h.api.lastBody('POST /contact'), {
        'name': 'Bharat Buyer',
        'email': 'buyer@icr.dev',
        'phone': '+919879879898',
        'topic': 'GET_INVOLVED',
        'message': 'I can help',
      });
      await tester.tap(_key('contact-done'));
      await tester.pumpAndSettle();
      expect(find.text('open contact'), findsOneWidget);
    });

    testWidgets('the sample source works without the API (FEED_SOURCE=demo)', (tester) async {
      final h = _harness();
      await openRoute(tester, h, demo: true);
      expect(_text(tester, 'name'), 'Bharat Buyer');
      expect(h.api.calls, isEmpty, reason: 'the sample source never calls the API');
      await _type(tester, 'message', 'Hello');
      await _tapSend(tester);
      await tester.pumpAndSettle();
      expect(_key('contact-sent'), findsOneWidget);
      expect(h.api.calls, isEmpty);
    });

    test('the sample repository keeps what it is sent', () async {
      final demo = DemoContactRepository();
      final id = await demo.send(
        const ContactMessage(name: 'S', email: 'sam@acme.com', topic: ContactTopic.other, message: 'm'),
      );
      expect(id, 'demo-1');
      expect(demo.sent.single.message, 'm');
    });
  });

  // -------------------------------------------------------------------------
  group('on a small phone', () {
    testWidgets('320 × 568 with the keyboard up scrolls instead of overflowing, and reaches Send', (tester) async {
      final h = _harness();
      await _pump(tester, h, size: _small, keyboard: 260, onRaise: () {}, onQuote: () {});
      expect(tester.takeException(), isNull);

      await _see(tester, _key('contact-send'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(tester.getRect(_key('contact-send')).bottom, lessThanOrEqualTo(568 - 260 + 1));
    });

    testWidgets('a send that is refused brings the first problem into view', (tester) async {
      final h = _harness(signedIn: false);
      await _pump(tester, h, size: _small, keyboard: 260);
      await _see(tester, _key('contact-send'));
      await tester.pumpAndSettle();
      expect(tester.getRect(_key('contact-name')).top, lessThan(56), reason: 'the name is scrolled off the top');

      await tester.tap(_key('contact-send'));
      await tester.pumpAndSettle();
      final name = tester.getRect(_key('contact-name'));
      expect(name.top, greaterThanOrEqualTo(56));
      expect(name.bottom, lessThanOrEqualTo(568 - 260 + 1));
      expect(find.text('Enter your name.'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the API\'s refusal is brought into view too', (tester) async {
      final h = _harness(signedIn: false, routes: {'POST /contact': (_) => _badRequest});
      await _pump(tester, h, size: _small, keyboard: 260);
      await _fill(tester);
      await _tapSend(tester);
      await tester.pumpAndSettle();

      final error = tester.getRect(_key('contact-error'));
      expect(error.top, greaterThanOrEqualTo(56));
      expect(error.bottom, lessThanOrEqualTo(568 - 260 + 1));
    });

    testWidgets('the sent card fits 320 wide, and the page returns to the top', (tester) async {
      final h = _harness(signedIn: false);
      await _pump(tester, h, size: _small);
      await _fill(tester);
      await _tapSend(tester);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(tester.getRect(_key('contact-sent')).top, lessThan(568));
      expect(tester.getRect(_key('contact-sent')).right, lessThanOrEqualTo(320));
    });

    testWidgets('a large text size still fits 320 wide with no overflow', (tester) async {
      final h = _harness(signedIn: false);
      await _pump(tester, h, size: _small, textScale: 1.6, onQuote: () {});
      expect(tester.takeException(), isNull);
    });

    testWidgets('a tablet keeps the form to a readable column', (tester) async {
      final h = _harness(signedIn: false);
      await _pump(tester, h, size: const Size(820, 1180));
      expect(tester.getSize(_key('contact-name')).width, lessThan(560));
      expect(tester.takeException(), isNull);
    });
  });

  // -------------------------------------------------------------------------
  // Pictures of the screen, for a look (build/screens/contact_*.png). They assert only that it draws.
  group('draws', () {
    testWidgets('the form, its reasons, a refusal and the sent card', (tester) async {
      final h = _harness(routes: {'POST /contact': (_) => _badRequest});
      await _pump(tester, h, size: const Size(390, 1250), onRaise: () {}, onQuote: () {});
      await _shot(tester, 'contact_form');

      await _type(tester, 'name', '');
      await _type(tester, 'email', 'bharat@');
      await _tapSend(tester);
      await tester.pumpAndSettle();
      await _shot(tester, 'contact_reasons');

      await _type(tester, 'name', 'Bharat Buyer');
      await _type(tester, 'email', 'buyer@icr.dev');
      await _type(tester, 'message', 'We would like to know more about chapter membership.');
      await _topic(tester, ContactTopic.chaptersCouncils);
      await _tapSend(tester);
      await tester.pumpAndSettle();
      await _shot(tester, 'contact_refused');

      h.api.routes['POST /contact'] = (_) => {'id': 'lead-1'};
      await _tapSend(tester);
      await tester.pumpAndSettle();
      await _shot(tester, 'contact_sent');
      expect(_key('contact-sent'), findsOneWidget);
    });

    testWidgets('a small phone with the keyboard up', (tester) async {
      final h = _harness(signedIn: false);
      await _pump(tester, h, size: _small, keyboard: 260);
      await _shot(tester, 'contact_small');
      expect(tester.takeException(), isNull);
    });
  });
}
