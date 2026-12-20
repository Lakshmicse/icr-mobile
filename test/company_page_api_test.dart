import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/api/api_error.dart';
import 'package:icr_mobile/features/account/account_models.dart' show PickedPhoto;
import 'package:icr_mobile/features/company_page/company_page_repository.dart';

import 'career_fakes.dart';

/// The company page's own calls (`/companies/:id/careers`, `/people`, a join request, the listing's extra facts and
/// the logo and banner), each on the path and with the body the website sends.

ApiCompanyPageRepository repoOf(FakeApi api) => ApiCompanyPageRepository(api: fakeClient(api));

void main() {
  test('8. careers reads the public profile of that company', () async {
    final api = FakeApi({
      'GET /companies/c1/careers': (_) => {
        'id': 'c1',
        'name': 'Global Infra Solutions',
        'peopleCount': 3,
        'jobs': [
          {'id': 'j1'},
          {'id': 'j2'},
        ],
        'supplierListingId': null,
      },
    });
    final profile = await repoOf(api).careers('c1');
    expect(api.calls, ['GET /companies/c1/careers']);
    expect(
      (profile.name, profile.peopleCount, profile.jobsCount, profile.sells),
      ('Global Infra Solutions', 3, 2, false),
    );
  });

  test('8b. a company that cannot be read throws the API\'s sentence', () async {
    final api = FakeApi({'GET /companies/gone/careers': (_) => (404, '{"message":"Company not found"}')});
    await expectLater(
      repoOf(api).careers('gone'),
      throwsA(isA<ApiError>().having((e) => e.message, 'message', 'Company not found')),
    );
  });

  test('9. people sends page, a limit of 24 and the search, and floors the years', () async {
    final api = FakeApi({
      'GET /companies/c1/people': (_) => {
        'data': [
          {
            'id': 'u1',
            'firstName': 'Asha',
            'lastName': 'Rao',
            'headline': 'Facility Manager',
            'avatarUrl': null,
            'yearsExperience': 6.7,
          },
        ],
        'meta': {'total': 30, 'page': 2, 'totalPages': 2},
      },
    });
    final page = await repoOf(api).people('c1', page: 2, search: ' an ');
    expect(api.last('GET /companies/c1/people').queryParameters, {'page': 2, 'limit': 24, 'search': 'an'});
    final person = page.people.single;
    expect((person.id, person.name, person.headline, person.years), ('u1', 'Asha Rao', 'Facility Manager', 6));
    expect(page.total, 30);
    expect(page.hasMore, isFalse, reason: 'page 2 of 2');
  });

  test('9b. with no search the parameter is left out, and a first page of 30 has more', () async {
    final api = FakeApi({
      'GET /companies/c1/people': (_) => {
        'data': const [],
        'meta': {'total': 30},
      },
    });
    final page = await repoOf(api).people('c1');
    expect(api.last('GET /companies/c1/people').queryParameters, {'page': 1, 'limit': 24});
    expect(page.hasMore, isTrue);
  });

  test('10. a join request posts the note to the company\'s join requests', () async {
    final api = FakeApi({
      'POST /team/companies/c1/join-requests': (_) => {'ok': true},
    });
    await repoOf(api).requestToJoin('c1', note: '  I run the Pune site.  ');
    expect(api.last('POST /team/companies/c1/join-requests').data, {'note': 'I run the Pune site.'});
  });

  test('10b. a refused join request throws the API\'s sentence; the rate limiter\'s own 429 the app\'s', () async {
    final api = FakeApi({
      'POST /team/companies/c1/join-requests': (_) =>
          (400, '{"message":"You already have a pending request to join this company."}'),
      'POST /team/companies/c2/join-requests': (_) => (429, '{"message":"ThrottlerException: Too Many Requests"}'),
    });
    final repo = repoOf(api);
    await expectLater(
      repo.requestToJoin('c1', note: 'x'),
      throwsA(
        isA<ApiError>().having((e) => e.message, 'message', 'You already have a pending request to join this company.'),
      ),
    );
    await expectLater(
      repo.requestToJoin('c2', note: 'x'),
      throwsA(
        isA<ApiError>()
            .having((e) => e.message, 'message', 'Too many requests. Wait a minute and try again.')
            .having((e) => e.statusCode, 'statusCode', 429),
      ),
    );
  });

  test('11. the listing\'s extra facts are read without counting a view', () async {
    final api = FakeApi({
      'GET /vendors/v1': (_) => {
        'id': 'v1',
        'verticals': ['CORPORATE_OFFICES', 'DATA_CENTERS'],
        'createdAt': '2026-03-04T10:00:00.000Z',
        'company': {
          'industry': 'FACILITY_MANAGEMENT',
          'branches': [
            {'isHeadOffice': false, 'city': 'Pune'},
            {'isHeadOffice': true, 'city': 'Bengaluru', 'addressLine': '12 MG Road', 'phone': '+918012345678'},
          ],
        },
      },
    });
    final extras = await repoOf(api).vendorExtras('v1');
    expect(api.last('GET /vendors/v1').queryParameters, {'countView': 'false'});
    expect(extras.verticals, ['CORPORATE_OFFICES', 'DATA_CENTERS']);
    expect(extras.createdAt, DateTime.utc(2026, 3, 4, 10));
    expect(
      (extras.headOffice?.city, extras.headOffice?.addressLine, extras.headOffice?.phone),
      ('Bengaluru', '12 MG Road', '+918012345678'),
    );
  });

  test('11b. a listing whose facts fail gives no facts, and no error', () async {
    final api = FakeApi({'GET /vendors/v1': (_) => (500, '{"message":"Server error"}')});
    final extras = await repoOf(api).vendorExtras('v1');
    expect(extras.verticals, isEmpty);
    expect(extras.headOffice, isNull);
    expect(extras.createdAt, isNull);
  });

  test('12. the banner and logo are saved where the website saves them, and null removes them', () async {
    final api = FakeApi({
      'PATCH /companies/me/banner': (_) => {'ok': true},
      'PATCH /companies/me': (_) => {'id': 'c1'},
    });
    final repo = repoOf(api);
    await repo.setBanner('/uploads/b.jpg');
    expect(api.last('PATCH /companies/me/banner').data, {'url': '/uploads/b.jpg'});
    await repo.setBanner(null);
    expect(api.last('PATCH /companies/me/banner').data, {'url': null});
    await repo.setLogo('/uploads/l.png');
    expect(api.last('PATCH /companies/me').data, {'logoUrl': '/uploads/l.png'});
  });

  test('12b. an image is posted as a file under its purpose, and the stored path comes back', () async {
    final api = FakeApi({
      'POST /uploads': (_) => {'url': '/uploads/abc.jpg'},
    });
    final url = await repoOf(api).upload(
      const PickedPhoto(bytes: [1, 2, 3], name: 'banner.jpg', mimeType: 'image/jpeg'),
      purpose: 'company-banner',
    );
    final sent = api.last('POST /uploads');
    expect(sent.queryParameters, {'purpose': 'company-banner'});
    expect(sent.data, isA<FormData>());
    final file = (sent.data as FormData).files.single;
    expect((file.key, file.value.filename, file.value.contentType.toString()), ('file', 'banner.jpg', 'image/jpeg'));
    expect(url, '/uploads/abc.jpg');
  });

  test('the empty source reads nothing and refuses every write', () async {
    final repo = EmptyCompanyPageRepository();
    expect(repo.reads, isFalse);
    expect((await repo.people('c1')).people, isEmpty);
    expect(await repo.myCompanies(), isNull);
    await expectLater(repo.careers('c1'), throwsA(isA<ApiError>()));
    await expectLater(repo.setBanner(null), throwsA(isA<ApiError>()));
  });
}
