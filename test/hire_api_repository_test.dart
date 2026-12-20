import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/api/api_client.dart';
import 'package:icr_mobile/core/api/api_error.dart';
import 'package:icr_mobile/core/auth/token_store.dart';
import 'package:icr_mobile/features/hire/api_hire_repository.dart';
import 'package:icr_mobile/features/hire/demo_hire_repository.dart';
import 'package:icr_mobile/features/hire/hire_repository.dart';
import 'package:icr_mobile/features/jobs/employer/api_hiring_repository.dart';
import 'package:icr_mobile/features/jobs/employer/demo_hiring_repository.dart';

import 'hire_fakes.dart';

class _Token extends TokenStore {
  @override
  Future<String?> accessToken() async => 'token';
  @override
  Future<String?> refreshToken() async => null;
}

/// Answers each `METHOD /path` from a table (a value as JSON, a `(status, body)` record as it is) and records the
/// requests.
class _Api implements HttpClientAdapter {
  _Api(this.routes);

  final Map<String, Object? Function(RequestOptions o)> routes;
  final requests = <RequestOptions>[];

  List<String> get calls => [for (final r in requests) '${r.method} ${r.path}'];

  RequestOptions last(String route) => requests.lastWhere((o) => '${o.method} ${o.path}' == route);

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<List<int>>? requestStream, Future<void>? cancel) async {
    requests.add(options);
    final handler = routes['${options.method} ${options.path}'];
    final json = {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    };
    if (handler == null) return ResponseBody.fromString('{"message":"Not found"}', 404, headers: json);
    final result = handler(options);
    if (result is (int, String)) return ResponseBody.fromString(result.$2, result.$1, headers: json);
    return ResponseBody.fromString(jsonEncode(result), 200, headers: json);
  }

  @override
  void close({bool force = false}) {}
}

ApiClient _client(_Api api) {
  final client = ApiClient(tokens: _Token(), baseUrl: 'http://api.test/api/v1');
  client.dio.httpClientAdapter = api;
  return client;
}

Map<String, dynamic> _me(String role, {String? companyId = 'c1'}) => {
  'user': {'id': 'u1', 'firstName': 'Meera', 'role': role, 'companyId': companyId},
};

Map<String, dynamic> get _mine => {
  'personalRole': 'PROFESSIONAL',
  'canJoinCompanies': true,
  'companies': [
    {'companyId': 'c1', 'name': 'Northwind Facilities', 'role': 'COMPANY_ADMIN', 'active': true},
    {'companyId': 'c2', 'name': 'Contoso Estates', 'role': 'RECRUITER', 'active': false},
  ],
  'requests': [],
  'invitations': [],
};

void main() {
  group('viewer()', () {
    test('reads who is looking, their companies, and the gate for a company admin', () async {
      final api = _Api({
        'GET /auth/me': (_) => _me('COMPANY_ADMIN'),
        'GET /me/companies': (_) => _mine,
        'GET /employer-verification/gate': (_) => {'verified': false, 'canPublishJobs': false},
      });
      final v = await ApiHireRepository(api: _client(api)).viewer();
      expect(v.userId, 'u1');
      expect(v.firstName, 'Meera');
      expect(v.role, 'COMPANY_ADMIN');
      expect(v.companyId, 'c1');
      expect(v.companyName, 'Northwind Facilities');
      expect(v.verified, isFalse);
      expect(v.companies.map((c) => c.name), ['Northwind Facilities', 'Contoso Estates']);
      expect(v.elsewhere({'RECRUITER'}).single.companyId, 'c2');
      expect(api.calls, ['GET /auth/me', 'GET /me/companies', 'GET /employer-verification/gate']);
    });

    test('asks no gate of anyone but a company admin', () async {
      final api = _Api({'GET /auth/me': (_) => _me('RECRUITER'), 'GET /me/companies': (_) => _mine});
      final v = await ApiHireRepository(api: _client(api)).viewer();
      expect(v.verified, isNull);
      expect(api.calls, isNot(contains('GET /employer-verification/gate')));
    });

    test('survives a refused /me/companies and gate: the name and the answer stay unknown', () async {
      final api = _Api({
        'GET /auth/me': (_) => {'id': 'u1', 'role': 'COMPANY_ADMIN', 'companyId': 'c1'},
        'GET /me/companies': (_) => (500, '{"message":"Down"}'),
        'GET /employer-verification/gate': (_) => (500, '{"message":"Down"}'),
      });
      final v = await ApiHireRepository(api: _client(api)).viewer();
      expect(v.role, 'COMPANY_ADMIN');
      expect(v.companyName, isNull);
      expect(v.companies, isEmpty);
      expect(v.verified, isNull);
    });

    test('a person acting as themselves: no company, no gate', () async {
      final api = _Api({
        'GET /auth/me': (_) => _me('COMPANY_ADMIN', companyId: null),
        'GET /me/companies': (_) => _mine,
      });
      final v = await ApiHireRepository(api: _client(api)).viewer();
      expect(v.companyId, isNull);
      expect(v.lacksCompany, isTrue);
      expect(api.calls, isNot(contains('GET /employer-verification/gate')));
    });
  });

  test('myInterviews() reads the bare array /interviews/mine sends', () async {
    final api = _Api({
      'GET /interviews/mine': (_) => [mineRowJson(id: 'a'), mineRowJson(id: 'b')],
    });
    final rows = await ApiHireRepository(api: _client(api)).myInterviews();
    expect(rows.map((r) => r.id), ['a', 'b']);
  });

  test('recruiterReport() asks for the last 30 days', () async {
    final api = _Api({'GET /analytics/recruiter': (_) => reportJson()});
    final r = await ApiHireRepository(api: _client(api)).recruiterReport();
    expect(r.applications, 42);
    expect(api.last('GET /analytics/recruiter').queryParameters, {'days': 30});
  });

  test('applicationsAt() and openJobs() read meta.total of a one-row page', () async {
    final api = _Api({
      'GET /applications': (o) => {
        'data': [],
        'meta': {'total': o.queryParameters['stage'] == 'APPLIED' ? 7 : 4, 'page': 1, 'limit': 1},
      },
      'GET /jobs': (_) => {
        'data': [],
        'meta': {'total': 5},
      },
    });
    final repo = ApiHireRepository(api: _client(api));
    expect(await repo.applicationsAt('APPLIED'), 7);
    expect(api.last('GET /applications').queryParameters, {'stage': 'APPLIED', 'limit': 1});
    expect(await repo.applicationsAt('INTERVIEW'), 4);
    expect(await repo.openJobs('c1'), 5);
    expect(api.last('GET /jobs').queryParameters, {'companyId': 'c1', 'status': 'OPEN', 'limit': 1});
  });

  test('a refusal becomes an ApiError with the server\'s sentence and status', () async {
    final api = _Api({'GET /interviews/mine': (_) => (403, '{"statusCode":403,"message":"Forbidden resource"}')});
    await expectLater(
      ApiHireRepository(api: _client(api)).myInterviews(),
      throwsA(
        isA<ApiError>()
            .having((e) => e.statusCode, 'status', 403)
            .having((e) => e.message, 'message', 'Forbidden resource'),
      ),
    );
  });

  test('hireRepositoryFor: the API\'s beside the API\'s employer source, the demo beside the demo\'s', () {
    final client = _client(_Api({}));
    final api = hireRepositoryFor(ApiHiringRepository(api: client));
    expect(api, isA<ApiHireRepository>());
    expect((api as ApiHireRepository).api, same(client));
    expect(hireRepositoryFor(DemoHiringRepository()), isA<DemoHireRepository>());
  });
}
