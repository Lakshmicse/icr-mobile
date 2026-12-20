import 'dart:convert';

import 'package:dio/dio.dart';
import '../forum/follow_events.dart';

import '../../core/api/api_client.dart';
import '../../core/api/api_error.dart';
import '../../core/config.dart';
import 'account_labels.dart';
import 'account_models.dart';
import 'account_repository.dart';
import 'members/block_events.dart';

/// The account screens against the ICR API, through the signed-in client.
/// Every failure comes out as an [ApiError] carrying the API's own sentence.
class ApiAccountRepository implements AccountRepository {
  ApiAccountRepository({required this.api});

  final ApiClient api;

  Future<T> _call<T>(Future<T> Function(Dio dio) body) async {
    try {
      return await body(api.dio);
    } catch (e) {
      throw ApiError.from(e);
    }
  }

  Future<Map<String, dynamic>> _getMap(String path, [Map<String, dynamic>? query]) =>
      _call((dio) async => (await dio.get<Map<String, dynamic>>(path, queryParameters: query)).data ?? const {});

  Future<List<Map<String, dynamic>>> _getList(String path, [Map<String, dynamic>? query]) => _call((dio) async {
    final data = (await dio.get<dynamic>(path, queryParameters: query)).data;
    final rows = data is List ? data : (data is Map ? data['data'] as List? : null) ?? const [];
    return [
      for (final r in rows)
        if (r is Map) r.cast<String, dynamic>(),
    ];
  });

  // --- lookups -----------------------------------------------------------------------------------------------

  @override
  Future<List<String>> jobTitles() async => [
    for (final t in await _getList('/job-titles'))
      if (t['active'] != false && t['name'] is String) t['name'] as String,
  ];

  @override
  Future<List<CompanyHit>> searchCompanies(String query) async =>
      (await _getList('/companies', {'search': query.trim(), 'limit': 8})).map(CompanyHit.fromJson).toList();

  @override
  Future<List<CityOption>> cities() async => (await _getList('/locations/cities')).map(CityOption.fromJson).toList();

  // --- my profile --------------------------------------------------------------------------------------------

  @override
  Future<MyProfile> myProfile() async => MyProfile.fromJson(await _getMap('/users/me/profile'));

  @override
  Future<List<Experience>> experience() async =>
      (await _getList('/profile/experience')).map(Experience.fromJson).toList();

  @override
  Future<List<Education>> education() async => (await _getList('/profile/education')).map(Education.fromJson).toList();

  @override
  Future<List<CareerBreak>> careerBreaks() async =>
      (await _getList('/profile/career-breaks')).map(CareerBreak.fromJson).toList();

  @override
  Future<ProfileLinks> links() async => ProfileLinks.fromJson(await _getMap('/profile/links'));

  @override
  Future<List<Credential>> credentials() async {
    final json = await _getMap('/credentials/me');
    return [
      for (final c in (json['credentials'] as List? ?? const []))
        if (c is Map) Credential.fromJson(c.cast<String, dynamic>()),
    ];
  }

  @override
  Future<MyProfile> updateMe(Map<String, Object?> patch) =>
      _call((dio) async => MyProfile.fromJson((await dio.patch<Map<String, dynamic>>('/users/me', data: patch)).data!));

  @override
  Future<MyProfile> updateResume(Map<String, Object?> patch) => _call(
    (dio) async => MyProfile.fromJson((await dio.patch<Map<String, dynamic>>('/users/me/resume', data: patch)).data!),
  );

  Future<List<Map<String, dynamic>>> _put(String path, List<Map<String, dynamic>> rows) => _call((dio) async {
    final data = (await dio.put<List<dynamic>>(path, data: {'rows': rows})).data ?? const [];
    return [
      for (final r in data)
        if (r is Map) r.cast<String, dynamic>(),
    ];
  });

  @override
  Future<List<Experience>> saveExperience(List<Experience> rows) async => (await _put('/profile/experience', [
    for (final r in rows)
      if (r.title.trim().isNotEmpty && r.organisation.trim().isNotEmpty) r.toRow(),
  ])).map(Experience.fromJson).toList();

  @override
  Future<List<Education>> saveEducation(List<Education> rows) async => (await _put('/profile/education', [
    for (final r in rows)
      if (r.institution.trim().isNotEmpty) r.toRow(),
  ])).map(Education.fromJson).toList();

  @override
  Future<List<CareerBreak>> saveCareerBreaks(List<CareerBreak> rows) async =>
      (await _put('/profile/career-breaks', [for (final r in rows) r.toRow()])).map(CareerBreak.fromJson).toList();

  @override
  Future<ProfileLinks> saveLinks(Map<String, String> links) => _call(
    (dio) async => ProfileLinks.fromJson((await dio.patch<Map<String, dynamic>>('/profile/links', data: links)).data!),
  );

  @override
  Future<UploadedFile> upload(PickedPhoto file, {String? purpose}) => _call((dio) async {
    final form = FormData.fromMap({
      'file': MultipartFile.fromBytes(
        file.bytes,
        filename: file.name,
        contentType: DioMediaType.parse(file.contentType),
      ),
    });
    final res = await dio.post<Map<String, dynamic>>('/uploads', data: form, queryParameters: {'purpose': ?purpose});
    final data = res.data!;
    return UploadedFile(url: data['url'] as String, name: data['name'] as String? ?? file.name);
  });

  @override
  Future<String?> sendPhoneCode(String phone) => _call(
    (dio) async =>
        (await dio.post<Map<String, dynamic>>('/users/me/phone/send-otp', data: {'phone': phone})).data?['code']
            as String?,
  );

  @override
  Future<void> verifyPhoneCode(String phone, String code) =>
      _call((dio) => dio.post<void>('/users/me/phone/verify-otp', data: {'phone': phone, 'code': code}));

  @override
  Future<void> addCredential(CredentialDraft draft) =>
      _call((dio) => dio.post<void>('/credentials/me', data: draft.toJson()));

  @override
  Future<void> updateCredential(String id, CredentialDraft draft) =>
      _call((dio) => dio.patch<void>('/credentials/me/$id', data: draft.toJson()));

  @override
  Future<String?> deleteCredential(String id) => _call(
    (dio) async =>
        (await dio.delete<Map<String, dynamic>>('/credentials/me/$id')).data?['removedFromMentorProfile'] as String?,
  );

  // --- the person's own cards --------------------------------------------------------------------------------

  @override
  Future<List<ResumeSummary>> libraryResumes() async =>
      (await _getList('/users/me/resumes')).map(ResumeSummary.fromJson).toList();

  Future<ResumeSummary> _resume(Future<Response<Map<String, dynamic>>> Function(Dio dio) send) =>
      _call((dio) async => ResumeSummary.fromJson((await send(dio)).data ?? const {}));

  @override
  Future<ResumeSummary> addLibraryResume(String title, String fileUrl) =>
      _resume((dio) => dio.post<Map<String, dynamic>>('/users/me/resumes', data: {'title': title, 'fileUrl': fileUrl}));

  @override
  Future<ResumeSummary> saveLibraryResume(String id, {required String title, String? fileUrl}) => _resume(
    (dio) => dio.patch<Map<String, dynamic>>('/users/me/resumes/$id', data: {'title': title, 'fileUrl': ?fileUrl}),
  );

  @override
  Future<ResumeSummary> makeDefaultResume(String id) =>
      _resume((dio) => dio.post<Map<String, dynamic>>('/users/me/resumes/$id/default'));

  @override
  Future<void> deleteLibraryResume(String id) => _call((dio) => dio.delete<void>('/users/me/resumes/$id'));

  @override
  Future<List<int>> fileBytes(String url) async {
    try {
      final res = await api.dio.get<List<int>>(
        AppConfig.absoluteUrl(url, apiBase: api.dio.options.baseUrl)!,
        options: Options(responseType: ResponseType.bytes),
      );
      return res.data ?? const [];
    } on DioException catch (e) {
      throw _errorOfBytes(e);
    } catch (e) {
      throw ApiError.from(e);
    }
  }

  /// A refusal to a bytes download arrives as bytes: the API's JSON sentence is read out of them.
  ApiError _errorOfBytes(DioException e) {
    final data = e.response?.data;
    if (data is List<int>) {
      try {
        return ApiError.from(
          DioException(
            requestOptions: e.requestOptions,
            type: e.type,
            response: Response<dynamic>(
              requestOptions: e.requestOptions,
              statusCode: e.response?.statusCode,
              data: jsonDecode(utf8.decode(data)),
            ),
          ),
        );
      } catch (_) {
        // Not JSON: the generic sentence will do.
      }
    }
    return ApiError.from(e);
  }

  @override
  Future<ProfileStats> profilePerformance() async =>
      ProfileStats.fromJson(await _getMap('/users/me/profile-performance'));

  @override
  Future<bool> resumeInsightsAllowed() async {
    final caps = (await _getMap('/applications/quota'))['capabilities'];
    return caps is Map && caps['aiInsights'] == true;
  }

  @override
  Future<ResumeTips> resumeInsights() async => ResumeTips.fromJson(await _getMap('/users/me/resume/insights'));

  @override
  Future<List<ProfileMentor>> profileMentors() async {
    var matched = false;
    try {
      final caps = (await _getMap('/mentorship/mentees/me/access'))['capabilities'];
      matched = caps is Map && caps['mentorshipSmartMatch'] == true;
    } catch (_) {
      // No access read: the directory's first.
    }
    if (matched) {
      try {
        final rows = await _getList('/mentorship/mentors/recommended');
        if (rows.isNotEmpty) return rows.take(3).map(ProfileMentor.fromJson).toList();
      } catch (_) {
        // Refused (the plan) or failed: the directory's first.
      }
    }
    return (await _getList('/mentorship/mentors', {'limit': 3})).take(3).map(ProfileMentor.fromJson).toList();
  }

  @override
  Future<PreferenceMasters> masters() async {
    Map<String, dynamic> json;
    try {
      json = await _getMap('/masters');
    } catch (_) {
      json = const {};
    }
    return PreferenceMasters.fromJson(json, fallbackIndustries: industries, fallbackFunctions: jobFunctions);
  }

  // --- other members -----------------------------------------------------------------------------------------

  @override
  Future<MemberProfile> member(String idOrSlug) async =>
      MemberProfile.fromJson(await _getMap('/members/${Uri.encodeComponent(idOrSlug)}'));

  @override
  Future<FollowState> follow(String memberId) async {
    final state = await _call(
      (dio) async => FollowState.fromJson((await dio.post<Map<String, dynamic>>('/members/$memberId/follow')).data),
    );
    // The feed's cards mark this author as followed at once (bug sheet #5, 9 Nov 2026).
    FollowEvents.note(memberId, follows: true);
    return state;
  }

  @override
  Future<void> block(String memberId) async {
    await _call((dio) => dio.post<void>('/members/$memberId/block'));
    // A block ends any follow between the two, and their posts leave every list on screen.
    FollowEvents.note(memberId, follows: false);
    BlockEvents.note(memberId, blocked: true);
  }

  @override
  Future<void> unblock(String memberId) async {
    await _call((dio) => dio.delete<void>('/members/$memberId/block'));
    BlockEvents.note(memberId, blocked: false);
  }

  @override
  Future<List<BlockedMember>> blockedMembers() async =>
      (await _getList('/members/me/blocked')).map(BlockedMember.fromJson).toList();

  @override
  Future<FollowState> unfollow(String memberId) async {
    final state = await _call(
      (dio) async => FollowState.fromJson((await dio.delete<Map<String, dynamic>>('/members/$memberId/follow')).data),
    );
    FollowEvents.note(memberId, follows: false);
    return state;
  }

  @override
  Future<List<ForumPost>> memberPosts(String userId, {int limit = 5}) async => (await _getList('/forum/threads', {
    'authorId': userId,
    'limit': limit,
    'sort': 'latest',
  })).map(ForumPost.fromJson).toList();

  @override
  Future<String> startConversation(String userId) => _call(
    (dio) async =>
        (await dio.post<Map<String, dynamic>>(
              '/messaging/conversations',
              data: {
                'participantIds': [userId],
              },
            )).data!['id']
            as String,
  );

  // --- companies ---------------------------------------------------------------------------------------------

  @override
  Future<MyCompanies> myCompanies() async => MyCompanies.fromJson(await _getMap('/me/companies'));

  Future<SessionTokens> _tokens(Future<Response<Map<String, dynamic>>> Function(Dio dio) send) =>
      _call((dio) async => SessionTokens.fromJson((await send(dio)).data!));

  @override
  Future<SessionTokens> switchCompany(String? companyId) =>
      _tokens((dio) => dio.post<Map<String, dynamic>>('/me/companies/switch', data: {'companyId': companyId}));

  @override
  Future<SessionTokens> leaveCompany(String companyId) =>
      _tokens((dio) => dio.post<Map<String, dynamic>>('/me/companies/$companyId/leave'));

  @override
  Future<MyCompanies> withdrawRequest(String companyId) => _call(
    (dio) async =>
        MyCompanies.fromJson((await dio.delete<Map<String, dynamic>>('/me/companies/requests/$companyId')).data!),
  );

  @override
  Future<SessionTokens> acceptInvitation(String companyId) =>
      _tokens((dio) => dio.post<Map<String, dynamic>>('/me/companies/invitations/$companyId/accept'));

  @override
  Future<MyCompanies> declineInvitation(String companyId) => _call(
    (dio) async => MyCompanies.fromJson(
      (await dio.post<Map<String, dynamic>>('/me/companies/invitations/$companyId/decline')).data!,
    ),
  );

  @override
  Future<SessionTokens> createCompany(CompanyDraft draft) =>
      _tokens((dio) => dio.post<Map<String, dynamic>>('/me/companies', data: draft.toJson()));

  @override
  Future<List<CompanyLookalike>> lookalikes({String? name, String? website}) async =>
      (await _getList('/me/companies/lookalikes', {
        if (name != null && name.trim().isNotEmpty) 'name': name.trim(),
        if (website != null && website.trim().isNotEmpty) 'website': website.trim(),
      })).map(CompanyLookalike.fromJson).toList();

  @override
  Future<void> requestToJoin(String companyId, {String? note}) => _call(
    (dio) => dio.post<void>(
      '/team/companies/$companyId/join-requests',
      data: {if (note != null && note.trim().isNotEmpty) 'note': note.trim()},
    ),
  );

  // --- settings ----------------------------------------------------------------------------------------------

  @override
  Future<String?> accountLocale() async => (await _getMap('/auth/me'))['locale'] as String?;

  @override
  Future<List<NotificationPreference>> notificationPreferences() async =>
      (await _getList('/notifications/preferences')).map(NotificationPreference.fromJson).toList();

  @override
  Future<List<NotificationPreference>> saveNotificationPreferences(List<NotificationPreference> rows) =>
      _call((dio) async {
        final data =
            (await dio.put<List<dynamic>>(
              '/notifications/preferences',
              data: {
                'preferences': [
                  for (final r in rows) {'category': r.category, 'inApp': r.inApp, 'email': r.email},
                ],
              },
            )).data ??
            const [];
        return [
          for (final r in data)
            if (r is Map) NotificationPreference.fromJson(r.cast<String, dynamic>()),
        ];
      });

  @override
  Future<Map<String, dynamic>> exportData() => _getMap('/users/me/export');

  @override
  Future<void> deleteAccount() => _call((dio) => dio.delete<void>('/users/me'));
}
