import 'package:dio/dio.dart';

import '../../core/api/api_client.dart';
import '../../core/api/api_error.dart';
import '../../core/config.dart';
import '../account/account_models.dart' show MyCompanies, PickedPhoto;
import '../career/insights_models.dart' show CompanyPerson;
import '../feed/feed_models.dart' show FeedPicture;
import 'company_page_models.dart';

/// What the company page reads and writes beyond the career and Marketplace sources: the public careers profile,
/// the people listed at the company, the viewer's own companies, a request to join, the listing's few extra facts, and
/// the logo and banner.
abstract class CompanyPageRepository {
  /// Whether this source reads anything at all ([EmptyCompanyPageRepository] does not).
  bool get reads => true;

  /// `GET /companies/:id/careers`: the company as its public page shows it.
  Future<CompanyProfile> careers(String companyId);

  /// `GET /companies/:id/people`, 24 a page.
  Future<CompanyPeoplePage> people(String companyId, {int page = 1, String? search});

  /// `GET /me/companies`: null when signed out or on a failure.
  Future<MyCompanies?> myCompanies();

  /// `POST /team/companies/:id/join-requests`.
  Future<void> requestToJoin(String companyId, {String? note});

  /// `GET /vendors/:id?countView=false`, for the facts `Supplier` lacks. Quiet: nothing on a failure.
  Future<VendorExtras> vendorExtras(String vendorId);

  /// `POST /uploads?purpose=`: the stored file's `/uploads/...` path.
  Future<String> upload(PickedPhoto file, {required String purpose});

  /// `PATCH /companies/me {logoUrl}`; null removes the logo.
  Future<void> setLogo(String? url);

  /// `PATCH /companies/me/banner {url}`; null removes the banner.
  Future<void> setBanner(String? url);
}

/// The API's.
class ApiCompanyPageRepository extends CompanyPageRepository {
  ApiCompanyPageRepository({required this.api});

  final ApiClient api;

  Future<T> _call<T>(Future<T> Function(Dio dio) run) async {
    try {
      return await run(api.dio);
    } catch (e) {
      throw ApiError.from(e);
    }
  }

  String? _absolute(String? path) => AppConfig.absoluteUrl(path, apiBase: api.dio.options.baseUrl);

  @override
  Future<CompanyProfile> careers(String companyId) => _call((dio) async {
    final res = await dio.get<dynamic>('/companies/${Uri.encodeComponent(companyId)}/careers');
    return CompanyProfile.fromJson(_map(res.data), absolute: _absolute);
  });

  @override
  Future<CompanyPeoplePage> people(String companyId, {int page = 1, String? search}) => _call((dio) async {
    final words = search?.trim() ?? '';
    final res = await dio.get<dynamic>(
      '/companies/${Uri.encodeComponent(companyId)}/people',
      queryParameters: {'page': page, 'limit': companyPeoplePage, if (words.isNotEmpty) 'search': words},
    );
    final body = _map(res.data);
    final meta = body['meta'] is Map ? (body['meta'] as Map).cast<String, dynamic>() : const <String, dynamic>{};
    final people = [
      for (final r in _rows(body['data']))
        CompanyPerson(
          id: '${r['id']}',
          name: '${r['firstName'] ?? ''} ${r['lastName'] ?? ''}'.trim(),
          headline: (r['headline'] as String?)?.trim(),
          photo: switch (_absolute(r['avatarUrl'] as String?)) {
            final String url => FeedPicture.network(url),
            null => null,
          },
          years: (r['yearsExperience'] as num?)?.floor(),
        ),
    ];
    final total = (meta['total'] as num?)?.toInt() ?? people.length;
    final pages = (meta['totalPages'] as num?)?.toInt();
    final hasMore = meta['hasNext'] == true || (pages != null ? page < pages : page * companyPeoplePage < total);
    return CompanyPeoplePage(people: people, total: total, hasMore: hasMore);
  });

  @override
  Future<MyCompanies?> myCompanies() async {
    try {
      final res = await api.dio.get<dynamic>('/me/companies');
      return MyCompanies.fromJson(_map(res.data));
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> requestToJoin(String companyId, {String? note}) => _call((dio) async {
    final words = note?.trim() ?? '';
    await dio.post<dynamic>(
      '/team/companies/${Uri.encodeComponent(companyId)}/join-requests',
      data: {if (words.isNotEmpty) 'note': words},
    );
  });

  @override
  Future<VendorExtras> vendorExtras(String vendorId) async {
    try {
      final res = await api.dio.get<dynamic>(
        '/vendors/${Uri.encodeComponent(vendorId)}',
        queryParameters: {'countView': 'false'},
      );
      return VendorExtras.fromJson(_map(res.data));
    } catch (_) {
      return VendorExtras.none;
    }
  }

  @override
  Future<String> upload(PickedPhoto file, {required String purpose}) => _call((dio) async {
    final form = FormData.fromMap({
      'file': MultipartFile.fromBytes(
        file.bytes,
        filename: file.name,
        contentType: DioMediaType.parse(file.contentType),
      ),
    });
    final res = await dio.post<dynamic>('/uploads', data: form, queryParameters: {'purpose': purpose});
    return '${_map(res.data)['url']}';
  });

  @override
  Future<void> setLogo(String? url) => _call((dio) => dio.patch<dynamic>('/companies/me', data: {'logoUrl': url}));

  @override
  Future<void> setBanner(String? url) => _call((dio) => dio.patch<dynamic>('/companies/me/banner', data: {'url': url}));

  static Map<String, dynamic> _map(Object? data) =>
      data is Map ? data.cast<String, dynamic>() : const <String, dynamic>{};

  static List<Map<String, dynamic>> _rows(Object? data) => [
    if (data is List)
      for (final r in data)
        if (r is Map) r.cast<String, dynamic>(),
  ];
}

/// Nothing to read from (no server above the page, as in the Marketplace's own tests): the page draws what it was
/// handed and every other part says it has nothing.
class EmptyCompanyPageRepository extends CompanyPageRepository {
  @override
  bool get reads => false;

  @override
  Future<CompanyProfile> careers(String companyId) async => throw ApiError('Company not found', statusCode: 404);

  @override
  Future<CompanyPeoplePage> people(String companyId, {int page = 1, String? search}) async => CompanyPeoplePage.empty;

  @override
  Future<MyCompanies?> myCompanies() async => null;

  @override
  Future<void> requestToJoin(String companyId, {String? note}) async => throw ApiError('Could not send your request.');

  @override
  Future<VendorExtras> vendorExtras(String vendorId) async => VendorExtras.none;

  @override
  Future<String> upload(PickedPhoto file, {required String purpose}) async =>
      throw ApiError('Could not save the image. Try again.');

  @override
  Future<void> setLogo(String? url) async => throw ApiError('Could not save the image. Try again.');

  @override
  Future<void> setBanner(String? url) async => throw ApiError('Could not save the image. Try again.');
}
