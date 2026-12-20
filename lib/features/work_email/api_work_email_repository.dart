import 'package:dio/dio.dart';

import '../../core/api/api_client.dart';
import '../../core/api/api_error.dart';
import 'work_email_repository.dart';

/// [WorkEmailRepository] on the ICR API.
class ApiWorkEmailRepository implements WorkEmailRepository {
  ApiWorkEmailRepository({required this.api});

  final ApiClient api;

  @override
  Future<SenderProfile> sender() async {
    final Map<String, dynamic> user;
    try {
      final res = await api.dio.get<dynamic>('/auth/me');
      final me = _map(res.data);
      user = me['user'] is Map ? _map(me['user']) : me;
    } catch (e) {
      throw ApiError.from(e);
    }
    final companyId = _text(user['companyId']);
    String? companyName;
    if (companyId != null) {
      // The active company's name fills "Requested for Company"; a failed read leaves it for the person to type.
      try {
        final res = await api.dio.get<dynamic>('/me/companies');
        final companies = _map(res.data)['companies'];
        if (companies is List) {
          final rows = [
            for (final c in companies)
              if (c is Map) _map(c),
          ];
          final active =
              rows.where((c) => c['active'] == true).firstOrNull ??
              rows.where((c) => _text(c['companyId']) == companyId).firstOrNull;
          companyName = active == null ? null : _text(active['name']);
        }
      } catch (_) {
        companyName = null;
      }
    }
    return SenderProfile(
      role: _text(user['role']),
      companyId: companyId,
      companyName: companyName,
      firstName: _text(user['firstName']) ?? '',
      lastName: _text(user['lastName']) ?? '',
      phone: _text(user['phone']),
      workEmail: _text(user['workEmail']),
      workEmailVerified: user['workEmailVerified'] == true,
    );
  }

  @override
  Future<String?> sendCode(String email) async {
    try {
      final res = await api.dio.post<dynamic>('/users/me/work-email/send-code', data: {'email': email});
      return _text(_map(res.data)['code']);
    } catch (e) {
      throw ApiError.from(e);
    }
  }

  @override
  Future<String> verifyCode(String email, String code) async {
    try {
      // A wrong code is a 401. Marked as already retried, it is not taken for an expired session: the client would
      // otherwise refresh and send the same wrong code again (two of the five attempts), or sign the person out.
      final res = await api.dio.post<dynamic>(
        '/users/me/work-email/verify-code',
        data: {'email': email, 'code': code},
        options: Options(extra: {'retried': true}),
      );
      return _text(_map(res.data)['workEmail']) ?? email;
    } catch (e) {
      throw ApiError.from(e);
    }
  }

  static Map<String, dynamic> _map(Object? v) => v is Map ? v.map((k, v) => MapEntry('$k', v)) : <String, dynamic>{};

  static String? _text(Object? v) {
    if (v is! String) return null;
    final t = v.trim();
    return t.isEmpty ? null : t;
  }
}
