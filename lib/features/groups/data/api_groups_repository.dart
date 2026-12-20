import 'dart:typed_data';

import 'package:dio/dio.dart' show DioMediaType, FormData, MultipartFile, Options;

import '../../../core/api/api_client.dart';
import '../../../core/api/api_error.dart';
import '../../account/account_models.dart' show CityOption;
import '../../feed/feed_models.dart';
import '../../feed/forum_json.dart';
import 'group_json.dart';
import 'group_models.dart';
import 'groups_repository.dart';

/// The groups feature on the portal's groups API (`docs/groups/api_contract.md`), as the signed-in reader.
///
/// A group's posts are the forum's cards, read by [ForumJson] (the one mapping Home, the Forums tab and the post page
/// share); [following] is the timeline's list of whom the reader follows (`TimelineRepository.followingIds`, the
/// forum's one list), so a card's "+ Follow" reads as Home's does.
class ApiGroupsRepository implements GroupsRepository {
  ApiGroupsRepository({required this.api, required this.viewerId, Future<Set<String>> Function()? following})
    : _following = following;

  final ApiClient api;

  @override
  final String? viewerId;

  final Future<Set<String>> Function()? _following;

  String get _apiBase => api.dio.options.baseUrl;
  GroupJson get _json => GroupJson(apiBase: _apiBase);
  ForumJson get _forum => ForumJson(apiBase: _apiBase, viewerId: viewerId);

  static String _seg(String value) => Uri.encodeComponent(value);
  static String _group(String slug) => '/groups/${_seg(slug)}';

  // --- finding groups ----------------------------------------------------------------------------------------------

  @override
  Future<GroupListPage<GroupSummary>> directory({String search = '', int page = 1, int limit = 12}) async {
    final res = await _get('/groups', {
      'page': page,
      'limit': limit,
      if (search.trim().isNotEmpty) 'search': search.trim(),
    });
    return _json.page(res, _json.summary, asked: page);
  }

  @override
  Future<GroupListPage<GroupSummary>> mine({int page = 1, int limit = 100}) async {
    final res = await _get('/groups/mine', {'page': page, 'limit': limit});
    return _json.page(res, _json.summary, asked: page);
  }

  @override
  Future<List<GroupInvitation>> invitations() async => [
    for (final row in GroupJson.maps(await _getList('/groups/invitations'))) _json.invitation(row),
  ];

  @override
  Future<List<SuggestedGroup>> suggestions({int limit = 6}) async => [
    for (final row in GroupJson.maps(await _getList('/groups/suggestions', {'limit': limit})))
      if (row['slug'] is String) _json.suggestion(row),
  ];

  // --- one group -----------------------------------------------------------------------------------------------------

  @override
  Future<GroupDetail> group(String slug) async {
    try {
      return _json.detail(await _get(_group(slug)));
    } on ApiError catch (e) {
      // The API names the refusal; a 404 that does not (a proxy's) is the same not-found page.
      if (e.statusCode == 404 && e.code == null) throw ApiError(e.message, statusCode: 404, code: 'GROUP.NOT_FOUND');
      rethrow;
    }
  }

  @override
  Future<GroupGlance> glance(String slug) async {
    try {
      return _json.glance(await _get('${_group(slug)}/glance'));
    } on ApiError catch (e) {
      // A group the reader may not open (or that is gone) has nothing to show at a glance (the website's rule).
      if (e.statusCode == 404) return GroupGlance.empty;
      rethrow;
    }
  }

  @override
  Future<GroupListPage<FeedPost>> posts(
    String slug, {
    GroupFeedSort sort = GroupFeedSort.all,
    int page = 1,
    int limit = 10,
    String search = '',
  }) async {
    final following = await _followed();
    final res = await _get('/forum/threads', {
      'groupSlug': slug,
      'sort': sort.api,
      'page': page,
      'limit': limit,
      if (search.trim().isNotEmpty) 'search': search.trim(),
    });
    return _json.page(res, (row) => _forum.post(row, following: following), asked: page);
  }

  /// Whom the reader follows; nobody when the list cannot be read (every author then reads as not followed).
  Future<Set<String>> _followed() async {
    final read = _following;
    if (viewerId == null || read == null) return const {};
    try {
      return await read();
    } catch (_) {
      return const {};
    }
  }

  // --- the reader's own place ----------------------------------------------------------------------------------------

  @override
  Future<GroupJoinAnswer> join(String slug, {String? note}) async {
    final words = note?.trim() ?? '';
    final res = GroupJson.map(await _send('POST', '${_group(slug)}/join', {if (words.isNotEmpty) 'note': words}));
    final group = GroupJson.map(res?['group']);
    return GroupJoinAnswer(
      outcome: groupJoinOutcomeFromApi(res?['outcome']),
      group: group == null ? null : _json.detail(group),
    );
  }

  @override
  Future<GroupDetail> leave(String slug) async =>
      _json.detail(GroupJson.map(await _send('POST', '${_group(slug)}/leave')) ?? const {});

  @override
  Future<bool> setPostNotices(String slug, bool on) async {
    final res = GroupJson.map(await _send('PUT', '${_group(slug)}/notifications', {'posts': on}));
    final posts = res?['posts'];
    return posts is bool ? posts : on;
  }

  @override
  Future<bool> setPinned(String slug, String threadId, bool pinned) async {
    final res = GroupJson.map(await _send(pinned ? 'POST' : 'DELETE', '${_group(slug)}/posts/${_seg(threadId)}/pin'));
    final answered = res?['pinned'];
    return answered is bool ? answered : pinned;
  }

  // --- people --------------------------------------------------------------------------------------------------------

  @override
  Future<GroupListPage<GroupMember>> people(String slug, GroupPeopleQuery query, {int page = 1, int limit = 20}) async {
    final res = await _get('${_group(slug)}/members', query.toQuery(page: page, limit: limit));
    return _json.page(res, _json.member, asked: page);
  }

  @override
  Future<GroupFacets> facets(String slug, {GroupPeopleList list = GroupPeopleList.members}) async => _json.facets(
    await _get('${_group(slug)}/members/facets', {
      'status': list.status,
      if (list == GroupPeopleList.admins) 'admins': 'true',
    }),
  );

  @override
  Future<GroupListPage<GroupInviteCandidate>> inviteCandidates(
    String slug, {
    String search = '',
    Map<GroupPeopleFilter, List<String>> filters = const {},
    int page = 1,
    int limit = 20,
  }) async {
    final res = await _get('${_group(slug)}/invite-candidates', {
      'page': page,
      'limit': limit,
      if (search.trim().isNotEmpty) 'search': search.trim(),
      for (final e in filters.entries)
        if (e.value.isNotEmpty) e.key.key: [...e.value],
    });
    return _json.page(res, _json.candidate, asked: page);
  }

  @override
  Future<GroupFacets> inviteFacets(String slug) async =>
      _json.facets(await _get('${_group(slug)}/invite-candidates/facets'));

  @override
  Future<GroupInviteOutcome> invite(String slug, String userId) async {
    final res = GroupJson.map(await _send('POST', '${_group(slug)}/invitations', {'userId': userId}));
    return GroupInviteOutcome.fromApi(res?['outcome']) ?? GroupInviteOutcome.invited;
  }

  @override
  Future<void> approve(String slug, String userId) => _send('POST', '${_group(slug)}/requests/${_seg(userId)}/approve');

  @override
  Future<void> decline(String slug, String userId) => _send('POST', '${_group(slug)}/requests/${_seg(userId)}/decline');

  @override
  Future<void> remove(String slug, String userId, {bool block = false}) =>
      _send('DELETE', '${_group(slug)}/members/${_seg(userId)}', null, block ? const {'block': 'true'} : null);

  @override
  Future<void> unblock(String slug, String userId) => _send('POST', '${_group(slug)}/members/${_seg(userId)}/unblock');

  @override
  Future<GroupRole> setRole(String slug, String userId, GroupRole role) async {
    final res = GroupJson.map(await _send('PATCH', '${_group(slug)}/members/${_seg(userId)}/role', {'role': role.api}));
    return GroupRole.fromApi(res?['role']) ?? role;
  }

  // --- managing ------------------------------------------------------------------------------------------------------

  @override
  Future<GroupDetail> setJoinRules(String slug, GroupJoinRules rules) async =>
      _json.detail(GroupJson.map(await _send('PUT', '${_group(slug)}/join-rules', rules.toJson())) ?? const {});

  @override
  Future<GroupListPage<GroupHeldPost>> heldPosts(String slug, {int page = 1, int limit = 50}) async {
    final res = await _get('${_group(slug)}/held-posts', {'page': page, 'limit': limit});
    return _json.page(res, _json.heldPost, asked: page);
  }

  @override
  Future<void> release(String slug, String threadId) =>
      _send('POST', '${_group(slug)}/held-posts/${_seg(threadId)}/release');

  @override
  Future<void> reject(String slug, String threadId) =>
      _send('POST', '${_group(slug)}/held-posts/${_seg(threadId)}/reject');

  @override
  Future<GroupAnalytics> analytics(String slug, {int days = 15, String? timeZone}) async =>
      _json.analytics(await _get('${_group(slug)}/analytics', {'days': days, 'tz': ?timeZone}));

  @override
  Future<GroupDetail> create(GroupDraft draft) async =>
      _json.detail(GroupJson.map(await _send('POST', '/groups', draft.toCreateJson())) ?? const {});

  @override
  Future<GroupDetail> update(String slug, Map<String, Object> changes) async =>
      _json.detail(GroupJson.map(await _send('PATCH', _group(slug), changes)) ?? const {});

  @override
  Future<void> delete(String slug) => _send('DELETE', _group(slug));

  @override
  Future<String> uploadPicture(Uint8List bytes, String fileName, GroupPicturePurpose purpose) async {
    final form = FormData.fromMap({
      'file': MultipartFile.fromBytes(bytes, filename: fileName, contentType: DioMediaType('image', 'png')),
    });
    final res = GroupJson.map(await _send('POST', '/uploads', form, {'purpose': purpose.purpose}));
    final url = res?['url'];
    if (url is! String || url.isEmpty) throw ApiError('The picture could not be uploaded. Try again.');
    return url;
  }

  // --- around --------------------------------------------------------------------------------------------------------

  @override
  Future<List<FeedGroupRef>> places() async => [
    for (final row in GroupJson.maps(await _getList('/forum/groups/mine'))) ?_json.place(row),
  ];

  @override
  Future<List<String>> jobTitles() async => [
    for (final t in GroupJson.maps(await _getRows('/job-titles')))
      if (t['active'] != false && t['name'] is String) t['name'] as String,
  ];

  @override
  Future<List<CityOption>> cities() async => [
    for (final c in GroupJson.maps(await _getRows('/locations/cities')))
      if (c['id'] is String) CityOption.fromJson(c),
  ];

  @override
  Future<GroupWelcome?> welcomeNotice(String slug) async =>
      _json.welcomeIn(await _get('/notifications', {'page': 1, 'limit': 20}), slug);

  // --- transport -----------------------------------------------------------------------------------------------------

  Future<Map<String, dynamic>> _get(String path, [Map<String, dynamic>? query]) async {
    try {
      final res = await api.dio.get<Map<String, dynamic>>(path, queryParameters: query);
      return res.data ?? const {};
    } catch (e) {
      throw ApiError.from(e);
    }
  }

  Future<List<dynamic>> _getList(String path, [Map<String, dynamic>? query]) async {
    try {
      final res = await api.dio.get<List<dynamic>>(path, queryParameters: query);
      return res.data ?? const [];
    } catch (e) {
      throw ApiError.from(e);
    }
  }

  /// A list the API sends bare or inside `{ data }`.
  Future<List<dynamic>> _getRows(String path) async {
    try {
      final res = await api.dio.get<dynamic>(path);
      final data = res.data;
      if (data is List) return data;
      if (data is Map && data['data'] is List) return data['data'] as List;
      return const [];
    } catch (e) {
      throw ApiError.from(e);
    }
  }

  Future<dynamic> _send(String method, String path, [Object? body, Map<String, dynamic>? query]) async {
    try {
      final res = await api.dio.request<dynamic>(
        path,
        data: body,
        queryParameters: query,
        options: Options(method: method),
      );
      return res.data;
    } catch (e) {
      throw ApiError.from(e);
    }
  }
}
