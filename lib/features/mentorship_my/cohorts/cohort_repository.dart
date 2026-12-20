import 'dart:typed_data';

import 'package:dio/dio.dart' show DioException, DioMediaType, FormData, MultipartFile, Options;

import '../../../core/api/api_client.dart';
import '../../../core/api/api_error.dart';
import '../mentoring_clock.dart';
import '../mentoring_models.dart';
import '../mentoring_repository.dart';
import 'cohort_models.dart';

/// The cohort organiser's reads and writes (the website's `useProgram`, `useSaveProgramme`,
/// `useProgrammeEnrolments`, `useDecideEnrolment`, `useSuggestMentors`, `usePairEnrolments` and the resource shelf
/// with a `programId`). People, pictures, file downloads and removing a resource are the mentoring repository's own.
class CohortOrganiserRepository {
  CohortOrganiserRepository({required this.api}) : mentoring = MentoringRepository(api: api);

  final ApiClient api;
  final MentoringRepository mentoring;

  /// One cohort by its slug.
  Future<CohortDetail> cohort(String slug) async => CohortDetail.fromJson(await _get('/mentorship/programmes/$slug'));

  /// Opens a cohort as a draft; resolves its slug, the address of its page.
  Future<String> create(Map<String, dynamic> body) async {
    final saved = await _send('POST', '/mentorship/programmes', body);
    return saved is Map ? (saved['slug'] as String? ?? saved['id'] as String? ?? '') : '';
  }

  /// Saves the whole cohort (`body` from `cohortBody`).
  Future<void> update(String id, Map<String, dynamic> body) => _send('PATCH', '/mentorship/programmes/$id', body);

  /// The applications on one side, or only those in one state; the API's order (state, then oldest first).
  Future<List<CohortEnrolment>> enrolments(String programId, {ProgrammeRole? role, String? status}) async => [
    for (final e in await _getList('/mentorship/programmes/$programId/enrolments', {
      'role': ?role?.api,
      'status': ?status,
    }))
      enrolmentFrom(e),
  ];

  /// Accepts an application, or declines it with the reason the applicant is shown.
  Future<void> decide(String enrolmentId, {required bool accept, String? note}) => _send(
    'POST',
    '/mentorship/programmes/enrolments/$enrolmentId/decide',
    {'status': accept ? 'ACCEPTED' : 'REJECTED', if (!accept) 'note': note?.trim()},
  );

  /// The cohort's accepted mentors ranked for one mentee.
  Future<List<MatchSuggestion>> suggest(String programId, String menteeEnrolmentId) async => [
    for (final s in await _getList('/mentorship/programmes/$programId/suggest/$menteeEnrolmentId'))
      MatchSuggestion(
        mentorEnrolmentId: s['mentorEnrolmentId'] as String? ?? '',
        matchScore: (s['matchScore'] as num?)?.toDouble(),
        signals: [
          for (final g in asMaps(s['matchSignals']))
            MatchSignal(label: g['label'] as String? ?? '', detail: g['detail'] as String?),
        ],
      ),
  ];

  /// Pairs an accepted mentee with an accepted mentor: an ordinary mentorship starts between them.
  Future<void> pair(String programId, {required String mentorEnrolmentId, required String menteeEnrolmentId}) => _send(
    'POST',
    '/mentorship/programmes/$programId/pair',
    {'mentorEnrolmentId': mentorEnrolmentId, 'menteeEnrolmentId': menteeEnrolmentId},
  );

  /// The cohort library: what its organisers and members shared.
  Future<List<SharedResource>> resources(String programId) async => [
    for (final r in await _getList('/mentorship/resources', {'programId': programId}))
      SharedResource(
        id: r['id'] as String? ?? '',
        title: r['title'] as String? ?? '',
        kind: r['kind'] as String? ?? 'OTHER',
        addedByName: switch (r['addedBy']) {
          final Map<String, dynamic> a => '${a['firstName'] ?? ''} ${a['lastName'] ?? ''}'.trim(),
          _ => '',
        },
        createdAt: parseDate(r['createdAt']) ?? mentoringNow(),
        note: _text(r['note']),
        url: _text(r['url']),
        fileName: _text(r['fileName']),
        fileSize: (r['fileSize'] as num?)?.toInt(),
        canRemove: r['canRemove'] == true,
      ),
  ];

  /// Shares a link with the cohort.
  Future<void> addResourceLink(
    String programId, {
    required String title,
    required String url,
    String kind = 'OTHER',
    String? note,
  }) => _send('POST', '/mentorship/resources', {
    'programId': programId,
    'title': title.trim(),
    'kind': kind,
    'url': url.trim(),
    if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
  });

  /// Uploads a file (`POST /uploads?purpose=mentorship-resource`: a PDF or an image, 10 MB) and shares it with the
  /// cohort. The API keeps the stored file's name, the last part of the address the upload answers with.
  Future<void> addResourceFile(
    String programId, {
    required Uint8List bytes,
    required String name,
    String? mimeType,
    required String title,
    String kind = 'OTHER',
    String? note,
  }) async {
    try {
      final form = FormData.fromMap({
        'file': MultipartFile.fromBytes(
          bytes,
          filename: name,
          contentType: mimeType == null ? null : DioMediaType.parse(mimeType),
        ),
      });
      final res = await api.dio.post<Map<String, dynamic>>(
        '/uploads',
        data: form,
        queryParameters: {'purpose': 'mentorship-resource'},
      );
      final d = res.data ?? const {};
      final url = d['url'] as String? ?? '';
      await _send('POST', '/mentorship/resources', {
        'programId': programId,
        'title': title.trim(),
        'kind': kind,
        'uploadId': url.split('/').last,
        'fileName': d['name'] as String? ?? name,
        'fileSize': (d['size'] as num?)?.toInt() ?? bytes.length,
        if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
      });
    } on DioException catch (e) {
      throw ApiError.from(e);
    }
  }

  Future<void> removeResource(String id) => mentoring.removeResource(id);

  /// A shared file's bytes, read with the session's token.
  Future<Uint8List> downloadBytes(String url) => mentoring.downloadBytes(url);

  // --- mapping -------------------------------------------------------------------

  CohortEnrolment enrolmentFrom(Map<String, dynamic> e) {
    final user = e['user'] as Map<String, dynamic>? ?? const {};
    final stage = _text(user['careerStage']);
    return CohortEnrolment(
      id: e['id'] as String? ?? '',
      role: ProgrammeRole.fromApi(e['role'] as String?),
      status: CohortEnrolmentStatus.fromApi(e['status']),
      // The website's line: headline, else career stage, else company.
      person: mentoring.personFrom(
        user,
        subline:
            _text(user['headline']) ??
            (stage == null ? null : careerStages[stage] ?? stage) ??
            _text(user['companyName']),
      ),
      motivation: _text(e['motivation']),
      decisionNote: _text(e['decisionNote']),
      goalSummary: _text(user['goalSummary']),
    );
  }

  static String? _text(Object? v) => v is String && v.trim().isNotEmpty ? v.trim() : null;

  // --- transport -------------------------------------------------------------------

  Future<Map<String, dynamic>> _get(String path) async {
    try {
      final res = await api.dio.get<dynamic>(path);
      final data = res.data;
      return data is Map<String, dynamic> ? data : const {};
    } catch (e) {
      throw ApiError.from(e);
    }
  }

  Future<List<Map<String, dynamic>>> _getList(String path, [Map<String, dynamic>? query]) async {
    try {
      final res = await api.dio.get<dynamic>(path, queryParameters: query);
      final data = res.data;
      if (data is List) return data.whereType<Map<String, dynamic>>().toList();
      if (data is Map && data['data'] is List) return asMaps(data['data']);
      return const [];
    } catch (e) {
      throw ApiError.from(e);
    }
  }

  Future<dynamic> _send(String method, String path, [Map<String, dynamic>? body]) async {
    try {
      final res = await api.dio.request<dynamic>(
        path,
        data: body,
        options: Options(method: method),
      );
      return res.data;
    } catch (e) {
      throw ApiError.from(e);
    }
  }
}
