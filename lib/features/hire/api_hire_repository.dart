import 'package:dio/dio.dart' show Options;

import '../../core/api/api_client.dart';
import '../../core/api/api_error.dart';
import 'hire_models.dart';
import 'hire_repository.dart';

/// The Hire screens from the API, signed in as the person looking.
class ApiHireRepository implements HireRepository {
  ApiHireRepository({required this.api});

  final ApiClient api;

  @override
  Future<HireViewer> viewer() async {
    final me = await _map('GET', '/auth/me');
    final user = me['user'] is Map ? Map<String, dynamic>.from(me['user'] as Map) : me;
    final role = user['role'] as String? ?? 'PROFESSIONAL';
    final companyId = user['companyId'] as String?;
    var companies = const <HeldCompany>[];
    try {
      final mine = await _map('GET', '/me/companies');
      companies = [
        for (final c in (mine['companies'] as List? ?? const []).whereType<Map>())
          HeldCompany.fromJson(Map<String, dynamic>.from(c)),
      ];
    } catch (_) {
      // Told nothing: the name and the other companies stay unknown.
    }
    HeldCompany? acting;
    for (final c in companies) {
      if (c.active || (companyId != null && c.companyId == companyId)) {
        acting = c;
        break;
      }
    }
    bool? verified;
    // The gate is read for a company admin only, as the website's dashboard reads it.
    if (role == 'COMPANY_ADMIN' && companyId != null) {
      try {
        final gate = await _map('GET', '/employer-verification/gate');
        final v = gate['verified'];
        if (v is bool) verified = v;
      } catch (_) {
        // The nudge is left out rather than shown on a guess.
      }
    }
    return HireViewer(
      userId: '${user['id'] ?? ''}',
      role: role,
      firstName: user['firstName'] as String?,
      companyId: companyId,
      companyName: _blankToNull(acting?.name),
      verified: verified,
      companies: companies,
    );
  }

  @override
  Future<List<PanelInterview>> myInterviews() async {
    final res = await _send('GET', '/interviews/mine');
    final rows = res is List ? res : (res is Map ? res['data'] as List? : null) ?? const [];
    return [for (final r in rows.whereType<Map>()) PanelInterview.fromJson(Map<String, dynamic>.from(r))];
  }

  @override
  Future<RecruiterReport> recruiterReport({int days = 30}) async =>
      RecruiterReport.fromJson(await _map('GET', '/analytics/recruiter', {'days': days}));

  @override
  Future<int> applicationsAt(String stage) async =>
      _total(await _map('GET', '/applications', {'stage': stage, 'limit': 1}));

  @override
  Future<int> openJobs(String companyId) async =>
      _total(await _map('GET', '/jobs', {'companyId': companyId, 'status': 'OPEN', 'limit': 1}));

  // --- transport ------------------------------------------------------------------

  static String? _blankToNull(String? s) => s == null || s.trim().isEmpty ? null : s.trim();

  static int _total(Map<String, dynamic> page) {
    final meta = page['meta'];
    return meta is Map ? (meta['total'] as num?)?.toInt() ?? 0 : 0;
  }

  Future<Map<String, dynamic>> _map(String method, String path, [Map<String, dynamic>? query]) async {
    final res = await _send(method, path, query);
    return res is Map ? Map<String, dynamic>.from(res) : <String, dynamic>{};
  }

  Future<dynamic> _send(String method, String path, [Map<String, dynamic>? query]) async {
    try {
      final res = await api.dio.request<dynamic>(
        path,
        queryParameters: query,
        options: Options(method: method),
      );
      return res.data;
    } catch (e) {
      throw ApiError.from(e);
    }
  }
}
