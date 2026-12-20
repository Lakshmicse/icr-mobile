import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/api/api_client.dart';
import 'package:icr_mobile/core/api/api_error.dart';
import 'package:icr_mobile/core/auth/token_store.dart';
import 'package:icr_mobile/features/work_email/api_work_email_repository.dart';
import 'package:icr_mobile/features/work_email/demo_work_email_repository.dart';
import 'package:icr_mobile/features/work_email/work_email_repository.dart';
import 'package:icr_mobile/features/work_email/work_email_scope.dart';
import 'package:provider/provider.dart';

import 'work_email_fakes.dart';

/// The work-email source on the API: who is sending (`GET /auth/me`, then `GET /me/companies` for the active company's
/// name), the code mailed (`POST /users/me/work-email/send-code`) and the code checked (`…/verify-code`), whose 401 for
/// a wrong code must never be taken for an expired session.
void main() {
  late _Api api;
  late ApiClient client;
  late ApiWorkEmailRepository repo;
  var expired = 0;

  setUp(() {
    api = _Api();
    expired = 0;
    client = ApiClient(tokens: _Tokens(), baseUrl: 'http://api.test/api/v1')..onSessionExpired = () => expired++;
    client.dio.httpClientAdapter = api;
    repo = ApiWorkEmailRepository(api: client);
  });

  Map<String, Object?> me({String? companyId, String? workEmail, bool verified = false}) => {
    'id': 'u1',
    'email': 'pooja@icr.test',
    'firstName': 'Pooja',
    'lastName': 'Professional',
    'phone': '+919800000001',
    'role': companyId == null ? 'PROFESSIONAL' : 'BUYER',
    'companyId': companyId,
    'workEmail': workEmail,
    'workEmailVerified': verified,
  };

  group('sender()', () {
    test('someone acting as themselves: the account only, no company read', () async {
      api.routes['GET /auth/me'] = (_) => (200, me(workEmail: 'pooja@zenith.in'));
      final s = await repo.sender();
      expect(api.calls, ['GET /auth/me']);
      expect(s.name, 'Pooja Professional');
      expect(s.phone, '+919800000001');
      expect(s.role, 'PROFESSIONAL');
      expect(s.companyId, isNull);
      expect(s.companyName, isNull);
      expect(s.workEmail, 'pooja@zenith.in');
      expect(s.workEmailVerified, isFalse);
      expect(s.needsWorkEmail, isTrue);
    });

    test('acting for a company: its name is the active membership\'s', () async {
      api.routes['GET /auth/me'] = (_) => (200, me(companyId: 'co-2', workEmail: 'p@acme.in', verified: true));
      api.routes['GET /me/companies'] = (_) => (
        200,
        {
          'companies': [
            {'companyId': 'co-1', 'name': 'Old Co', 'active': false},
            {'companyId': 'co-2', 'name': 'Acme Facilities', 'active': true},
          ],
        },
      );
      final s = await repo.sender();
      expect(api.calls, ['GET /auth/me', 'GET /me/companies']);
      expect(s.companyId, 'co-2');
      expect(s.companyName, 'Acme Facilities');
      expect(s.workEmailVerified, isTrue);
      expect(s.needsWorkEmail, isFalse);
    });

    test('no membership marked active: the one whose id is the account\'s company', () async {
      api.routes['GET /auth/me'] = (_) => (200, me(companyId: 'co-2'));
      api.routes['GET /me/companies'] = (_) => (
        200,
        {
          'companies': [
            {'companyId': 'co-1', 'name': 'Old Co'},
            {'companyId': 'co-2', 'name': 'Acme Facilities'},
          ],
        },
      );
      expect((await repo.sender()).companyName, 'Acme Facilities');
    });

    test('a companies read that fails still answers the sender, with no company name', () async {
      api.routes['GET /auth/me'] = (_) => (200, me(companyId: 'co-2'));
      api.routes['GET /me/companies'] = (_) => (500, {'message': 'Internal server error'});
      final s = await repo.sender();
      expect(s.name, 'Pooja Professional');
      expect(s.companyId, 'co-2');
      expect(s.companyName, isNull);
    });

    test('an account that cannot be read is an ApiError with the API\'s sentence', () async {
      api.routes['GET /auth/me'] = (_) => (503, {'message': 'Service unavailable'});
      await expectLater(
        repo.sender(),
        throwsA(isA<ApiError>().having((e) => e.message, 'message', 'Service unavailable')),
      );
    });

    test('ICR staff acting for no company need no work email', () {
      expect(const SenderProfile(role: 'SUPER_ADMIN').needsWorkEmail, isFalse);
      expect(const SenderProfile(role: 'BUYER').needsWorkEmail, isTrue);
    });
  });

  group('sendCode()', () {
    test('posts the address and answers the code an on-screen API shows', () async {
      api.routes['POST /users/me/work-email/send-code'] = (_) => (200, {'sent': true, 'code': '482913'});
      expect(await repo.sendCode('pooja@zenith.in'), '482913');
      expect(api.bodyOf('POST /users/me/work-email/send-code'), {'email': 'pooja@zenith.in'});
    });

    test('null when the code is only mailed', () async {
      api.routes['POST /users/me/work-email/send-code'] = (_) => (200, {'sent': true});
      expect(await repo.sendCode('pooja@zenith.in'), isNull);
    });

    test('a refusal is the API\'s sentence', () async {
      api.routes['POST /users/me/work-email/send-code'] = (_) =>
          (400, {'message': 'Please wait 42s before requesting another OTP.'});
      await expectLater(
        repo.sendCode('pooja@zenith.in'),
        throwsA(
          isA<ApiError>()
              .having((e) => e.statusCode, 'statusCode', 400)
              .having((e) => e.message, 'message', 'Please wait 42s before requesting another OTP.'),
        ),
      );
    });
  });

  group('verifyCode()', () {
    test('posts the address and the code, marked so a 401 is not a session, and answers the saved address', () async {
      api.routes['POST /users/me/work-email/verify-code'] = (_) => (200, {'workEmail': 'pooja@zenith.in'});
      expect(await repo.verifyCode('pooja@zenith.in', '123456'), 'pooja@zenith.in');
      final request = api.requests.single;
      expect(request.data, {'email': 'pooja@zenith.in', 'code': '123456'});
      expect(request.extra['retried'], isTrue);
    });

    test('a wrong code is one request and an ApiError 401, never a refresh or a sign-out', () async {
      api.routes['POST /users/me/work-email/verify-code'] = (_) =>
          (401, {'message': 'The OTP is incorrect. Please check your email and try again.'});
      await expectLater(
        repo.verifyCode('pooja@zenith.in', '000000'),
        throwsA(
          isA<ApiError>()
              .having((e) => e.statusCode, 'statusCode', 401)
              .having((e) => e.message, 'message', 'The OTP is incorrect. Please check your email and try again.'),
        ),
      );
      expect(api.calls, ['POST /users/me/work-email/verify-code'], reason: 'the same code is not sent twice');
      expect(expired, 0, reason: 'the person stays signed in');
    });
  });

  group('the demo and the scope', () {
    test('the demo: a buyer with a verified address; only its code verifies; a free provider is refused', () async {
      final demo = DemoWorkEmailRepository();
      final s = await demo.sender();
      expect(s.role, 'BUYER');
      expect(s.workEmailVerified, isTrue);
      expect(await demo.sendCode('a@acme.in'), DemoWorkEmailRepository.code);
      await expectLater(demo.sendCode('a@gmail.com'), throwsA(isA<ApiError>()));
      await expectLater(
        demo.verifyCode('a@acme.in', '000000'),
        throwsA(isA<ApiError>().having((e) => e.statusCode, 'statusCode', 401)),
      );
      expect(await demo.verifyCode('a@acme.in', DemoWorkEmailRepository.code), 'a@acme.in');
      expect((await demo.sender()).workEmail, 'a@acme.in');
    });

    testWidgets('one provided above wins; else one per API client; else a fresh demo', (tester) async {
      final fake = FakeWorkEmailRepository();
      late WorkEmailRepository provided;
      late WorkEmailRepository viaClient;
      late WorkEmailRepository viaClientAgain;
      late WorkEmailRepository bare;
      await tester.pumpWidget(
        Provider<WorkEmailRepository?>.value(
          value: fake,
          child: Builder(
            builder: (context) {
              provided = workEmailRepositoryOf(context);
              return const SizedBox();
            },
          ),
        ),
      );
      await tester.pumpWidget(
        Provider<ApiClient?>.value(
          value: client,
          child: Builder(
            builder: (context) {
              viaClient = workEmailRepositoryOf(context);
              viaClientAgain = workEmailRepositoryOf(context);
              return const SizedBox();
            },
          ),
        ),
      );
      await tester.pumpWidget(
        Builder(
          builder: (context) {
            bare = workEmailRepositoryOf(context);
            return const SizedBox();
          },
        ),
      );
      expect(provided, same(fake));
      expect(viaClient, isA<ApiWorkEmailRepository>());
      expect(viaClientAgain, same(viaClient), reason: 'one per client');
      expect(bare, isA<DemoWorkEmailRepository>());
    });
  });
}

/// Signed in, with a refresh token: an unmarked 401 would make the client try to refresh.
class _Tokens extends TokenStore {
  @override
  Future<String?> accessToken() async => 'token';
  @override
  Future<String?> refreshToken() async => 'refresh';
  @override
  Future<void> save({required String accessToken, required String refreshToken}) async {}
  @override
  Future<void> clear() async {}
}

/// Answers each route from a table, as (status, body), and records the calls.
class _Api implements HttpClientAdapter {
  final routes = <String, (int, Object) Function(RequestOptions options)>{};
  final requests = <RequestOptions>[];

  List<String> get calls => [for (final o in requests) '${o.method} ${o.path}'];

  Object? bodyOf(String route) => requests.lastWhere((o) => '${o.method} ${o.path}' == route).data;

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<List<int>>? requestStream, Future<void>? cancel) async {
    requests.add(options);
    final handler = routes['${options.method} ${options.path}'];
    final (status, body) = handler == null ? (404, {'message': 'Not found'}) : handler(options);
    return ResponseBody.fromString(
      jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}
