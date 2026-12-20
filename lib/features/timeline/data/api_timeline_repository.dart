import 'package:dio/dio.dart' show Options;

import '../../../core/api/api_client.dart';
import '../../../core/api/api_error.dart';
import '../../feed/feed_models.dart';
import '../../feed/forum_json.dart';
import '../../forum/api_forum_repository.dart';
import '../../forum/forum_models.dart' show ForumAttachment, ForumReactor, ReportReason, ReportReasonApi;
import '../../forum/forum_repository.dart';
import 'timeline_models.dart';
import 'timeline_repository.dart';

/// The Home timeline from the API the website's timeline uses (`docs/timeline/api_contract.md`), as the signed-in
/// reader: `/timeline/*` for the feed, `/network/*` and `/groups/*` for the rows between posts and the degrees, and
/// `/forum/*` for what a card does.
///
/// Posts and reasons are read by [ForumJson], the one mapping the Forums tab and the discussion page share. Who the
/// reader follows comes from the forum repository ([forum]; pass the app's, `FeedController.repository.forum`), whose
/// list the rest of the app keeps current (`FollowEvents`), so a follow made on a profile is the timeline's too.
class ApiTimelineRepository implements TimelineRepository {
  ApiTimelineRepository({required this.api, required this.viewerId, ForumRepository? forum})
    : forum = forum ?? ApiForumRepository(api: api, viewerId: viewerId);

  final ApiClient api;
  @override
  final String? viewerId;

  @override
  final ForumRepository forum;

  ForumJson get _json => ForumJson(apiBase: api.dio.options.baseUrl, viewerId: viewerId);

  // --- the feed --------------------------------------------------------------------------------------------------

  @override
  Future<TimelinePage> page({
    int page = 1,
    int limit = 10,
    TimelineSort sort = TimelineSort.top,
    DateTime? asOf,
  }) async {
    final following = viewerId == null ? <String>{} : await followingIds();
    final res = await _get('/timeline', {
      'sort': sort.name,
      'page': page,
      'limit': limit,
      // Page 1 fixes the moment; every later page names it, so it is a slice of the same ranking (§2.1).
      if (page > 1 && asOf != null) 'asOf': asOf.toUtc().toIso8601String(),
    });
    final meta = res['meta'] as Map<String, dynamic>? ?? const {};
    final rows = (res['data'] as List? ?? const []).cast<Map<String, dynamic>>();
    return TimelinePage(
      posts: [for (final row in rows) _json.post(row, following: following)],
      page: (meta['page'] as num?)?.toInt() ?? page,
      hasNext: meta['hasNext'] == true,
      total: (meta['total'] as num?)?.toInt() ?? rows.length,
      asOf: DateTime.tryParse(res['asOf'] as String? ?? '') ?? asOf,
    );
  }

  @override
  Future<int> updates(DateTime since) async {
    final res = await _get('/timeline/updates', {'since': since.toUtc().toIso8601String()});
    return (res['newPosts'] as num?)?.toInt() ?? 0;
  }

  @override
  Future<List<RailRow>> rails() async {
    final rows = await _getList('/timeline/rails');
    final out = <RailRow>[];
    for (final row in rows.whereType<Map<String, dynamic>>()) {
      final kind = railKindFromApi(row['kind']);
      if (kind == null) continue;
      final items = [
        for (final item in (row['items'] as List? ?? const []).whereType<Map<String, dynamic>>())
          ?_railItem(kind, item),
      ];
      if (items.isNotEmpty) out.add(RailRow(kind: kind, items: items));
    }
    return out;
  }

  RailItem? _railItem(RailKind kind, Map<String, dynamic> json) {
    final id = json['id'] as String?;
    final href = json['href'] as String?;
    if (id == null || href == null) return null;
    final stat = json['stat'] as Map<String, dynamic>?;
    final statKind = switch (stat?['kind']) {
      'applicants' => RailStatKind.applicants,
      'learners' => RailStatKind.learners,
      'saves' => RailStatKind.saves,
      'followers' => RailStatKind.followers,
      'rating' => RailStatKind.rating,
      _ => null,
    };
    final reason = json['reason'] as Map<String, dynamic>?;
    return RailItem(
      id: id,
      kind: kind,
      title: json['title'] as String? ?? '',
      subtitle: json['subtitle'] as String?,
      meta: json['meta'] as String?,
      picture: _json.picture(json['imageUrl'] as String?),
      href: href,
      stat: statKind == null || stat?['value'] is! num ? null : RailStat(kind: statKind, value: stat!['value'] as num),
      reason: RailReason(
        signal: switch (reason?['signal']) {
          'NETWORK' => RailSignal.network,
          'INTEREST' => RailSignal.interest,
          'FOLLOWERS' => RailSignal.followers,
          'NEW' => RailSignal.isNew,
          _ => RailSignal.popular,
        },
        count: (reason?['count'] as num?)?.toInt(),
        topic: reason?['topic'] as String?,
      ),
    );
  }

  @override
  Future<void> signals(List<TimelineSignal> batch) async {
    if (batch.isEmpty) return;
    await _send('POST', '/timeline/signals', {
      'signals': [for (final s in batch) s.toJson()],
    });
  }

  @override
  Future<void> hide(String threadId) => _send('POST', '/timeline/hides', {'threadId': threadId});

  @override
  Future<void> unhide(String threadId) => _send('DELETE', '/timeline/hides/${Uri.encodeComponent(threadId)}');

  @override
  Future<void> mute(String authorId) => _send('POST', '/timeline/mutes', {'authorId': authorId});

  @override
  Future<void> unmute(String authorId) => _send('DELETE', '/timeline/mutes/${Uri.encodeComponent(authorId)}');

  @override
  Future<Set<String>> followingIds() async {
    final source = forum;
    if (source is ApiForumRepository) return source.followingIds();
    // A forum source that keeps no list: the first hundred, as the website reads them (`FollowAuthorButton`).
    try {
      final res = await _get('/members/me/following', {'page': 1, 'limit': 100});
      return {
        for (final m in (res['data'] as List? ?? const []).whereType<Map<String, dynamic>>())
          if (m['id'] is String) m['id'] as String,
      };
    } on ApiError {
      // Without the list every author reads as not followed until the next read.
      return {};
    }
  }

  @override
  Future<void> setFollowing(String memberId, bool follow) => forum.setFollowing(memberId, follow);

  @override
  Future<int> unreadNotifications() async {
    if (viewerId == null) return 0;
    final res = await _get('/notifications/unread-count');
    return (res['unread'] as num?)?.toInt() ?? 0;
  }

  // --- the network ----------------------------------------------------------------------------------------------

  @override
  Future<Map<String, Relation?>> relations(List<String> ids) async {
    if (ids.isEmpty) return const {};
    final res = await _get('/network/relations', {'ids': ids.join(',')});
    final map = res['relations'] as Map<String, dynamic>? ?? const {};
    return {
      for (final id in ids) id: map[id] is Map<String, dynamic> ? _relation(map[id] as Map<String, dynamic>) : null,
    };
  }

  @override
  Future<Relation?> relation(String userId) async {
    try {
      return _relation(await _get('/network/relation/${Uri.encodeComponent(userId)}'));
    } on ApiError catch (e) {
      if (e.statusCode == 404) return null;
      rethrow;
    }
  }

  Relation _relation(Map<String, dynamic> json) => Relation(
    state: relationStateFromApi(json['state']),
    degree: (json['degree'] as num?)?.toInt(),
    mutualCount: (json['mutualCount'] as num?)?.toInt() ?? 0,
    mutuals: [
      for (final m in (json['mutuals'] as List? ?? const []).whereType<Map<String, dynamic>>())
        if (m['id'] is String) _json.author(m),
    ],
    invitationId: json['invitationId'] as String?,
    connections: (json['connections'] as num?)?.toInt() ?? 0,
  );

  @override
  Future<ConnectResult> invite(String userId, {String? note}) async {
    final res = await _send('POST', '/network/invitations', {
      'userId': userId,
      if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
    });
    final json = res is Map<String, dynamic> ? res : const <String, dynamic>{};
    final relation = json['relation'];
    return ConnectResult(
      outcome: json['outcome'] == 'CONNECTED' ? ConnectOutcome.connected : ConnectOutcome.sent,
      relation: relation is Map<String, dynamic> ? _relation(relation) : null,
    );
  }

  @override
  Future<void> withdrawInvitation(String invitationId) =>
      _send('DELETE', '/network/invitations/${Uri.encodeComponent(invitationId)}');

  @override
  Future<List<PersonSuggestion>> suggestions({int limit = 8, int page = 1}) async {
    final rows = await _getList('/network/suggestions', {'limit': limit, if (page > 1) 'page': page});
    return [
      for (final row in rows.whereType<Map<String, dynamic>>())
        if (row['id'] is String) _suggestion(row),
    ];
  }

  PersonSuggestion _suggestion(Map<String, dynamic> json) {
    final reason = json['reason'] as Map<String, dynamic>?;
    return PersonSuggestion(
      person: _json.author(json),
      profileSlug: json['profileSlug'] as String?,
      company: json['company'] as String?,
      cover: _json.picture(json['coverImage'] as String?),
      score: (json['score'] as num?)?.toInt() ?? 0,
      mutualCount: (json['mutualCount'] as num?)?.toInt() ?? 0,
      mutuals: [
        for (final m in (json['mutuals'] as List? ?? const []).whereType<Map<String, dynamic>>())
          if (m['id'] is String) _json.author(m),
      ],
      reason: SuggestionReason(
        signal: suggestionSignalFromApi(reason?['signal']),
        count: (reason?['count'] as num?)?.toInt(),
        name: reason?['name'] as String?,
        image: _json.picture(reason?['imageUrl'] as String?),
      ),
    );
  }

  @override
  Future<void> dismissSuggestion(String userId) =>
      _send('POST', '/network/suggestions/${Uri.encodeComponent(userId)}/dismiss');

  @override
  Future<ConnectionsPage> connections({String? search, int page = 1, int limit = 20}) async {
    final res = await _get('/network/connections', {
      'page': page,
      'limit': limit,
      'sort': 'recent',
      if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
    });
    final meta = res['meta'] as Map<String, dynamic>? ?? const {};
    return ConnectionsPage(
      people: [
        for (final row in (res['data'] as List? ?? const []).whereType<Map<String, dynamic>>())
          if (row['id'] is String) _json.author(row),
      ],
      page: (meta['page'] as num?)?.toInt() ?? page,
      total: (meta['total'] as num?)?.toInt() ?? 0,
      hasMore: meta['hasNext'] == true,
    );
  }

  @override
  Future<List<GroupSuggestion>> groupSuggestions({int limit = 3}) async {
    final rows = await _getList('/groups/suggestions', {'limit': limit});
    return [
      for (final row in rows.whereType<Map<String, dynamic>>())
        if (row['id'] is String && row['slug'] is String) _group(row),
    ];
  }

  GroupSuggestion _group(Map<String, dynamic> json) {
    final reason = json['reason'] as Map<String, dynamic>?;
    return GroupSuggestion(
      id: json['id'] as String,
      slug: json['slug'] as String,
      name: json['name'] as String? ?? '',
      description: json['description'] as String?,
      logo: _json.picture(json['logoUrl'] as String?),
      cover: _json.picture(json['coverUrl'] as String?),
      isPrivate: json['visibility'] == 'PRIVATE',
      memberCount: (json['memberCount'] as num?)?.toInt() ?? 0,
      location: json['location'] as String?,
      joinApproval: switch (json['joinApproval']) {
        'ADMIN' => GroupJoinApproval.admin,
        'CRITERIA' => GroupJoinApproval.criteria,
        // Absent on portal `main`, where a private group's managers decide and a public one admits anyone.
        null => json['visibility'] == 'PRIVATE' ? GroupJoinApproval.admin : GroupJoinApproval.anyone,
        _ => GroupJoinApproval.anyone,
      },
      signal: switch (reason?['signal']) {
        'CONNECTIONS' => GroupSignal.connections,
        'TOPIC' => GroupSignal.topic,
        'POPULAR' => GroupSignal.popular,
        _ => GroupSignal.unknown,
      },
      reasonCount: (reason?['count'] as num?)?.toInt(),
      reasonName: reason?['name'] as String?,
      state: switch (json['viewerStatus']) {
        'ACTIVE' => GroupJoinState.joined,
        'REQUESTED' => GroupJoinState.requested,
        _ => GroupJoinState.none,
      },
    );
  }

  @override
  Future<GroupJoinOutcome> joinGroup(String slug, {String? note}) async {
    final res = await _send('POST', '/groups/${Uri.encodeComponent(slug)}/join', {
      if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
    });
    final outcome = res is Map<String, dynamic> ? res['outcome'] : null;
    return outcome == 'REQUESTED' ? GroupJoinOutcome.requested : GroupJoinOutcome.joined;
  }

  @override
  Future<void> leaveGroup(String slug) => _send('POST', '/groups/${Uri.encodeComponent(slug)}/leave');

  // --- a post ---------------------------------------------------------------------------------------------------

  @override
  Future<FeedPost> post(String slug) async => _whole(await _get('/forum/threads/${Uri.encodeComponent(slug)}'));

  /// A post as its own page (`ForumThreadDto`) carries it, the words whole.
  Future<FeedPost> _whole(Map<String, dynamic> json) async {
    final following = viewerId == null ? <String>{} : await followingIds();
    final card = _json.post(json, following: following);
    final html = json['bodyHtml'] as String? ?? '';
    // The page carries the whole body: its words without the pictures and videos set in it, which join the card's
    // own lists (a discussion keeps its older inline pictures there), as the discussion page reads them.
    final photos = [for (final path in ForumJson.photoPaths(json)) ?_json.picture(path)];
    final videos = <String>{
      ...card.videos,
      for (final src in ForumJson.videoSources(html)) ?_json.upload(src),
    }.toList();
    return card.copyWith(
      bodyHtml: card.bodyHtml ?? ForumJson.withoutInlineMedia(html),
      body: card.bodyHtml != null ? null : ForumJson.plainText(html),
      mentions: ForumJson.mentionsIn(html),
      images: photos.isEmpty ? null : photos,
      videos: videos,
      detailLoaded: true,
    );
  }

  @override
  Future<void> recordView(String threadId) => _send('POST', '/forum/threads/$threadId/view');

  @override
  Future<void> react(String threadId, ReactionKind? kind) => kind == null
      ? _send('DELETE', '/forum/threads/$threadId/vote')
      : _send('POST', '/forum/threads/$threadId/vote', {'value': 1, 'reaction': reactionKindToApi(kind)});

  @override
  Future<void> setSaved(String threadId, bool saved) =>
      _send(saved ? 'POST' : 'DELETE', '/forum/threads/$threadId/save');

  @override
  Future<FeedPoll> vote(String threadId, List<String> optionIds, {required bool open}) async {
    final res = await _send('POST', '/forum/threads/$threadId/poll/vote', {'optionIds': optionIds});
    return _json.poll(res as Map<String, dynamic>, open: open);
  }

  @override
  Future<FeedPoll> unvote(String threadId, {required bool open}) async {
    final res = await _send('DELETE', '/forum/threads/$threadId/poll/vote');
    return _json.poll(res as Map<String, dynamic>, open: open);
  }

  @override
  Future<FeedPost> repost(FeedPost card) async {
    final category = card.categoryKey;
    final res = await _send('POST', '/forum/threads', {
      // A repost is a timeline post with no words of its own, under the original's topic when it has one (the
      // website's `useRepost`); a repost of a repost names the first post.
      'kind': 'POST',
      'bodyHtml': '',
      'repostOfId': card.repostOf?.id ?? card.id,
      if (category != null) ...{'topicCategory': category, 'topicSubcategory': card.subcategoryKey},
      'tags': [for (final t in card.tags) t.startsWith('#') ? t.substring(1) : t],
    });
    final following = viewerId == null ? <String>{} : await followingIds();
    return _json.post(res as Map<String, dynamic>, following: following);
  }

  @override
  Future<void> deleteThread(String threadId) => _send('DELETE', '/forum/threads/$threadId');

  @override
  Future<void> setCommentScope(String threadId, CommentScope scope, {required bool linkedinPass}) =>
      _send('PATCH', '/forum/threads/$threadId', {
        // Portal `main` strips an unknown field and keeps `commentsOff`; the LinkedIn pass reads `commentScope` first.
        if (linkedinPass) 'commentScope': commentScopeToApi(scope),
        'commentsOff': scope == CommentScope.nobody,
      });

  @override
  Future<void> report({String? threadId, String? replyId, required ReportReason reason, String? note}) =>
      _send('POST', '/forum/reports', {
        'threadId': ?threadId,
        'replyId': ?replyId,
        'reason': reason.api,
        if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
      });

  @override
  Future<ReactorsPage> reactors(String threadId, {ReactionKind? kind, int page = 1, int limit = 20}) =>
      _reactors('/forum/threads/$threadId/reactions', kind: kind, page: page, limit: limit);

  @override
  Future<ReactorsPage> replyReactors(String replyId, {ReactionKind? kind, int page = 1, int limit = 20}) =>
      _reactors('/forum/replies/$replyId/reactions', kind: kind, page: page, limit: limit);

  Future<ReactorsPage> _reactors(String path, {ReactionKind? kind, required int page, required int limit}) async {
    final res = await _get(path, {'page': page, 'limit': limit, if (kind != null) 'reaction': reactionKindToApi(kind)});
    final meta = res['meta'] as Map<String, dynamic>? ?? const {};
    return ReactorsPage(
      reactors: [
        for (final r in (res['data'] as List? ?? const []).whereType<Map<String, dynamic>>())
          if (r['user'] is Map<String, dynamic>)
            ForumReactor(
              person: _json.author(r['user'] as Map<String, dynamic>),
              reaction: reactionKindFromApi(r['reaction'] as String?) ?? ReactionKind.like,
              at: DateTime.tryParse(r['reactedAt'] as String? ?? '') ?? DateTime.now(),
            ),
      ],
      page: (meta['page'] as num?)?.toInt() ?? page,
      total: (meta['total'] as num?)?.toInt() ?? 0,
      hasMore: meta['hasNext'] == true,
    );
  }

  // --- comments -------------------------------------------------------------------------------------------------

  @override
  Future<ReplyPage> replies(String slug, {ReplySort? sort, int page = 1, int limit = 10}) async {
    final res = await _get('/forum/threads/${Uri.encodeComponent(slug)}/replies', {
      'page': page,
      'limit': limit,
      if (sort != null) 'sort': sort.name,
    });
    final meta = res['meta'] as Map<String, dynamic>? ?? const {};
    return ReplyPage(
      replies: [for (final r in (res['data'] as List? ?? const []).whereType<Map<String, dynamic>>()) _json.reply(r)],
      page: (meta['page'] as num?)?.toInt() ?? page,
      total: (meta['total'] as num?)?.toInt() ?? 0,
      hasMore: meta['hasNext'] == true,
    );
  }

  @override
  Future<FeedReply> reply(
    String threadId, {
    required String bodyHtml,
    String? parentId,
    ForumAttachment? attachment,
  }) async {
    final res = await _send('POST', '/forum/threads/$threadId/replies', {
      'bodyHtml': bodyHtml,
      'parentId': ?parentId,
      'uploadId': ?attachment?.uploadId,
      'fileName': ?attachment?.fileName,
      'fileSize': ?attachment?.fileSize,
    });
    return _json.reply(res as Map<String, dynamic>);
  }

  @override
  Future<FeedReply> editReply(String replyId, String bodyHtml) async {
    final res = await _send('PATCH', '/forum/replies/$replyId', {'bodyHtml': bodyHtml});
    return _json.reply(res as Map<String, dynamic>);
  }

  @override
  Future<void> deleteReply(String replyId) => _send('DELETE', '/forum/replies/$replyId');

  @override
  Future<void> reactToReply(String replyId, ReactionKind? kind) => kind == null
      ? _send('DELETE', '/forum/replies/$replyId/vote')
      : _send('POST', '/forum/replies/$replyId/vote', {'value': 1, 'reaction': reactionKindToApi(kind)});

  @override
  Future<void> setReplyHidden(String replyId, bool hidden) =>
      _send(hidden ? 'POST' : 'DELETE', '/forum/replies/$replyId/hide');

  // --- the post box ---------------------------------------------------------------------------------------------

  @override
  Future<FeedPost> createPost(PostDraft draft, {required bool linkedinPass}) async {
    final res = await _send('POST', '/forum/threads', draft.toCreateJson(linkedinPass: linkedinPass));
    return _whole(res as Map<String, dynamic>);
  }

  @override
  Future<FeedPost> updatePost(
    String threadId,
    PostDraft draft, {
    required bool linkedinPass,
    bool removeDocument = false,
  }) async {
    final res = await _send(
      'PATCH',
      '/forum/threads/$threadId',
      draft.toUpdateJson(linkedinPass: linkedinPass, removeDocument: removeDocument),
    );
    return _whole(res as Map<String, dynamic>);
  }

  @override
  Future<List<ScheduledPost>> scheduledPosts() async {
    final rows = await _getList('/forum/scheduled-posts');
    final out = <ScheduledPost>[];
    for (final row in rows.whereType<Map<String, dynamic>>()) {
      final at = DateTime.tryParse(row['scheduledFor'] as String? ?? '');
      if (at != null) out.add(ScheduledPost(post: await _whole(row), at: at));
    }
    return out;
  }

  @override
  Future<void> reschedule(String threadId, DateTime? at) =>
      _send('PATCH', '/forum/scheduled-posts/$threadId', {'scheduledFor': at?.toUtc().toIso8601String()});

  @override
  Future<TimelineHashtags> hashtags() async {
    final res = await _get('/timeline/hashtags');
    return TimelineHashtags(
      following: [
        for (final t in res['following'] as List? ?? const [])
          if (t is String) t,
      ],
      trending: [
        for (final t in (res['trending'] as List? ?? const []).whereType<Map<String, dynamic>>())
          if (t['tag'] is String)
            TrendingHashtag(
              tag: t['tag'] as String,
              posts: (t['posts'] as num?)?.toInt() ?? 0,
              following: t['following'] == true,
            ),
      ],
    );
  }

  // --- sending --------------------------------------------------------------------------------------------------

  @override
  Future<String> sendMessage(String personId, String message) async {
    final res = await _send('POST', '/messaging/conversations', {
      'participantIds': [personId],
      'message': message,
    });
    final id = res is Map<String, dynamic> ? res['id'] : null;
    return id is String ? id : '';
  }

  // --- transport ------------------------------------------------------------------------------------------------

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
