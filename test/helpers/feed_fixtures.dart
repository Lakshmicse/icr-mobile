import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:icr_mobile/core/api/api_client.dart';
import 'package:icr_mobile/core/auth/token_store.dart';
import 'package:icr_mobile/features/feed/api_feed_repository.dart';
import 'package:icr_mobile/features/timeline/data/api_timeline_repository.dart';

/// The Home tests' stand-in for the portal's forum: an adapter that answers each route from a table, records
/// every call, and a small world (threads, replies, a poll, who the reader follows) the table is built from.
class SignedIn extends TokenStore {
  @override
  Future<String?> accessToken() async => 'token';
  @override
  Future<String?> refreshToken() async => null;
}

typedef Handler = Object? Function(RequestOptions options);

class FakeForum implements HttpClientAdapter {
  FakeForum(this.routes);

  final Map<String, Handler> routes;
  final List<RequestOptions> seen = [];

  /// `GET /forum/threads`, `POST /forum/threads/t1/vote`...
  List<String> get calls => [for (final o in seen) '${o.method} ${o.path}'];

  /// The calls to one route, in order.
  List<RequestOptions> to(String method, String path) => [
    for (final o in seen)
      if (o.method == method && o.path == path) o,
  ];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    seen.add(options);
    final handler = routes['${options.method} ${options.path}'];
    if (handler == null) {
      return ResponseBody.fromString('{"statusCode":404,"message":"Not found"}', 404, headers: _json);
    }
    var body = handler(options);
    // A handler may answer later (a Future), so a test can hold an answer back while another read overtakes it.
    if (body is Future) body = await body;
    if (body is (int, String)) return ResponseBody.fromString(body.$2, body.$1, headers: _json);
    return ResponseBody.fromString(body == null ? '{}' : jsonEncode(body), 200, headers: _json);
  }

  static final _json = {
    Headers.contentTypeHeader: [Headers.jsonContentType],
  };

  @override
  void close({bool force = false}) {}
}

ApiClient clientOn(FakeForum api) {
  final client = ApiClient(tokens: SignedIn(), baseUrl: 'http://api.test/api/v1');
  client.dio.httpClientAdapter = api;
  return client;
}

ApiFeedRepository repositoryOn(FakeForum api, {String viewerId = 'me'}) =>
    ApiFeedRepository(api: clientOn(api), viewerId: viewerId);

// --- JSON the forum answers with ---------------------------------------------------------------------------

Map<String, Object?> member(String id, String name, {String? headline}) {
  final parts = name.split(' ');
  return {
    'id': id,
    'firstName': parts.first,
    'lastName': parts.skip(1).join(' '),
    // No picture: a widget test cannot fetch one, and the avatar then draws the person's initials.
    'avatarUrl': null,
    'headline': headline,
    'reputation': 0,
  };
}

/// One clock for every card a test builds: cards of the same age must carry the same moment, or the feed's
/// newest-first sort puts the card built a millisecond later on top and a test flakes under load (9 Nov 2026).
final DateTime fixtureNow = DateTime.now().toUtc();

/// A thread as `GET /forum/threads` lists it.
Map<String, Object?> threadCard(
  String id, {
  String? title,
  String excerpt = 'A short excerpt of the discussion.',
  String kind = 'DISCUSSION',
  List<String> tags = const [],
  String categoryKey = 'TECHNOLOGY_INNOVATION',
  String categoryName = 'Technology',
  String? subName,
  Map<String, Object?>? author,
  int replyCount = 0,
  int likes = 0,
  int views = 0,
  Map<String, Object?> reactions = const {},
  String? myReaction,
  bool saved = false,
  Map<String, Object?>? poll,
  Duration age = const Duration(hours: 2),
  String status = 'OPEN',
}) => {
  'id': id,
  'slug': 'slug-$id',
  'title': title ?? 'Discussion $id',
  'excerpt': excerpt,
  'kind': kind,
  'status': status,
  'moderation': 'APPROVED',
  'pinned': false,
  'tags': tags,
  'category': {'id': 'c-$categoryKey', 'key': categoryKey, 'name': categoryName, 'slug': 'c'},
  'subcategory': subName == null ? null : {'id': 's-$id', 'key': 'S_$id', 'name': subName, 'slug': 's'},
  'author': author ?? member('u-$id', 'Author $id'),
  'replyCount': replyCount,
  'viewCount': views,
  'score': likes,
  'likes': likes,
  'hasAcceptedAnswer': false,
  'lastActivityAt': fixtureNow.subtract(age).toIso8601String(),
  'createdAt': fixtureNow.subtract(age).toIso8601String(),
  'myVote': myReaction == null ? null : 1,
  'myReaction': myReaction,
  'reactions': reactions,
  'poll': poll,
  'saved': saved,
  'latestReply': null,
};

Map<String, Object?> pollJson({String? mine, List<(String, String, int)>? options}) {
  final rows =
      options ?? const [('o1', 'IBM TRIRIGA', 53), ('o2', 'Planon', 27), ('o3', 'Archibus', 87), ('o4', 'Other', 23)];
  return {
    'id': 'poll-1',
    'totalVotes': rows.fold<int>(0, (n, o) => n + o.$3),
    'myOptionId': mine,
    'options': [
      for (final o in rows) {'id': o.$1, 'label': o.$2, 'votes': o.$3},
    ],
  };
}

/// A reply as the replies endpoint nests it.
Map<String, Object?> replyJson(
  String id, {
  String by = 'Arvind Swamy',
  String authorId = 'u-arvind',
  String? headline = 'General Counsel at Brookfield Properties',
  String body = 'Spot on Priya.',
  Duration age = const Duration(minutes: 42),
  int likes = 0,
  bool liked = false,
  List<Map<String, Object?>> children = const [],
}) => {
  'id': id,
  'threadId': 't',
  'parentId': null,
  'bodyHtml': '<p>$body</p>',
  'moderation': 'APPROVED',
  'author': member(authorId, by, headline: headline),
  'score': likes,
  'likes': likes,
  'accepted': false,
  'attachment': null,
  'myVote': liked ? 1 : null,
  'myReaction': liked ? 'LIKE' : null,
  'reactions': likes > 0 ? {'LIKE': likes} : {},
  'canEdit': false,
  'createdAt': DateTime.now().toUtc().subtract(age).toIso8601String(),
  'updatedAt': DateTime.now().toUtc().subtract(age).toIso8601String(),
  'children': children,
};

Map<String, Object?> page(List<Map<String, Object?>> rows, {bool hasNext = false, int? total}) => {
  'data': rows,
  'meta': {
    'page': 1,
    'limit': 20,
    'total': total ?? rows.length,
    'totalPages': 1,
    'hasNext': hasNext,
    'hasPrev': false,
  },
};

/// The forum as the Home tests need it. Everything can be changed before [routes] is read.
class FeedWorld {
  FeedWorld() {
    final iot = threadCard(
      'iot',
      title: 'Implementing IoT sensors for HVAC efficiency: Best practices?',
      excerpt: 'We are currently looking to retrofit a 15- year-old commercial building with modern IoT sensors…',
      kind: 'QUESTION',
      tags: ['HVAC', 'PropTech', 'SmartBMS'],
      categoryKey: 'SUSTAINABILITY_ESG',
      categoryName: 'ESG & Sustainability',
      subName: 'Sustainability',
      author: member('u-sarah', 'Sarah Jenkins', headline: 'Senior Facilities Manager at Google'),
      replyCount: 12,
      likes: 184,
      views: 4210,
      reactions: {'LIKE': 104, 'INSIGHTFUL': 50, 'CELEBRATE': 30},
    );
    threads = [
      iot,
      threadCard(
        'photo',
        title: 'The impact of AI on preliminary site feasibility analysis',
        categoryName: 'Technology',
        subName: 'Real Estate Tech',
        author: member('u-david', 'David Chen', headline: 'Project Director at BuildCo'),
        replyCount: 5,
        likes: 20,
        views: 1200,
        reactions: {'LIKE': 20},
        age: const Duration(hours: 5),
      ),
      threadCard(
        'poll',
        title: 'What is your primary FM Software in 2026?',
        excerpt: 'Select the ecosystem your team relies on for facility workflows.',
        author: member('u-marcus', 'Marcus Reed', headline: 'Lead Architect at DesignCo'),
        likes: 12,
        views: 800,
        reactions: {'LIKE': 12},
        poll: pollJson(mine: 'o3'),
        age: const Duration(hours: 10),
      ),
      threadCard(
        'audit',
        title: 'Site Audit: Implementing Sustainable Net-Zero Solutions',
        categoryKey: 'SUSTAINABILITY_ESG',
        categoryName: 'ESG & Sustainability',
        subName: 'Site Audit',
        author: member('u-elena', 'Elena Rostova', headline: 'Civil & Sustainability Engineer'),
        replyCount: 2,
        likes: 9,
        views: 300,
        reactions: {'LIKE': 9},
        age: const Duration(hours: 8),
      ),
      threadCard(
        'mine',
        title: 'Shortlisting a BMS retrofit partner',
        kind: 'QUESTION',
        author: member('me', 'Bharat Buyer', headline: 'Lead Operations Manager at TechCorp'),
        views: 640,
        age: const Duration(days: 3),
      ),
      threadCard(
        'unanswered',
        title: 'What does a fair AMC escalation clause look like?',
        kind: 'QUESTION',
        tags: ['AMC'],
        author: member('u-followed', 'Fatima Sheikh', headline: 'ESG and net-zero for buildings'),
        age: const Duration(days: 5),
      ),
    ];

    final inThread = [
      replyJson(
        'r2',
        body: 'Spot on Priya.',
        likes: 3,
        children: [
          replyJson(
            'r3',
            by: 'Priya Nambiar',
            authorId: 'u-priya',
            headline: 'Facilities Lead at Infosys',
            body: 'Thanks Arvind.',
            age: const Duration(minutes: 33),
          ),
        ],
      ),
      for (var i = 0; i < 6; i++)
        replyJson(
          'x$i',
          by: 'Member $i',
          authorId: 'u-m$i',
          headline: null,
          body: 'Answer $i',
          age: Duration(minutes: 30 - i * 4),
        ),
      // The newest reply in the whole thread: the reply box continues it.
      replyJson(
        'r10',
        by: 'Priya Nambiar',
        authorId: 'u-priya',
        headline: 'Facilities Lead at Infosys',
        body: 'Great tips everyone.',
        age: const Duration(minutes: 3),
      ),
    ];
    replies = {
      'slug-iot': [
        replyJson(
          'r1',
          body: 'Spot on Priya. Niagara framework BACnet/IP telemetry cut vendor lock-in.',
          likes: 3,
          children: inThread,
        ),
        replyJson(
          'o1',
          by: 'Anita Raghavan',
          authorId: 'u-anita',
          headline: 'Campus FM leader',
          body: 'Pilot on one floor first.',
          age: const Duration(minutes: 70),
          likes: 1,
        ),
        replyJson(
          'o2',
          by: 'Karthik S',
          authorId: 'u-karthik',
          headline: null,
          body: 'Check the BACnet PICS.',
          age: const Duration(minutes: 20),
        ),
      ],
      'slug-photo': [replyJson('p1', body: 'The data gap is real.')],
      'slug-poll': const [],
      'slug-audit': [
        replyJson('a1', body: 'What was the payback?'),
        replyJson(
          'a2',
          by: 'Bharat Buyer',
          authorId: 'me',
          headline: null,
          body: 'Great photos.',
          age: const Duration(minutes: 5),
        ),
      ],
    };

    details = {
      'slug-iot': {
        'bodyHtml':
            '<p>We are currently looking to retrofit a 15- year-old commercial building with modern IoT sensors to better manage our HVAC load. Has anyone integrated with legacy BMS?</p>',
        'attachment': null,
      },
      'slug-photo': {
        'bodyHtml': '<p>I have been experimenting with several new AI tools.</p>',
        'attachment': {'uploadId': 'control-room.jpg', 'fileName': 'BIM Feasibility Lab.jpg', 'fileSize': 76886},
      },
      'slug-audit': {
        'bodyHtml':
            '<p>Just wrapped up an incredible site visit.</p><img src="/uploads/rooftop.jpg" alt="x"><img src="/uploads/a.jpg"><img src="/uploads/b.jpg"><img src="/uploads/c.jpg">',
        'attachment': {'uploadId': 'green-tower.jpg', 'fileName': 'Green tower.jpg', 'fileSize': 50076},
      },
    };
    following = ['u-followed'];
  }

  late List<Map<String, Object?>> threads;
  late Map<String, List<Map<String, Object?>>> replies;
  late Map<String, Map<String, Object?>> details;
  late List<String> following;
  int unread = 3;

  /// The routes a feed runs against. `GET /forum/threads` reads the query the way the forum does: `sort`
  /// (`unanswered` keeps open questions with no reply), `tag`, `search`, `page`, `limit`.
  Map<String, Handler> routes() => {
    'GET /forum/threads': (o) {
      final q = o.queryParameters;
      var rows = threads.where((t) {
        final tag = q['tag'] as String?;
        if (tag != null && !(t['tags'] as List).contains(tag)) return false;
        final search = (q['search'] as String?)?.toLowerCase();
        if (search != null && !('${t['title']} ${t['excerpt']}'.toLowerCase().contains(search))) return false;
        if (q['sort'] == 'unanswered' && !(t['kind'] == 'QUESTION' && t['replyCount'] == 0)) return false;
        return true;
      }).toList();
      if (q['sort'] == 'top') rows = [...rows]..sort((a, b) => (b['likes'] as int).compareTo(a['likes'] as int));
      final limit = (q['limit'] as int?) ?? 20;
      final pageNo = (q['page'] as int?) ?? 1;
      final slice = rows.skip((pageNo - 1) * limit).take(limit).toList();
      return page(slice, hasNext: rows.length > pageNo * limit, total: rows.length);
    },
    'GET /members/me/following': (_) => page([for (final id in following) member(id, 'Followed $id')]),
    'GET /notifications/unread-count': (_) => {'unread': unread},
    for (final t in threads) ...{
      'GET /forum/threads/${t['slug']}': (_) => {
        ...t,
        'bodyHtml': details[t['slug']]?['bodyHtml'] ?? '<p>${t['excerpt']}</p>',
        'attachment': details[t['slug']]?['attachment'],
      },
      'GET /forum/threads/${t['slug']}/replies': (_) => page(replies[t['slug']] ?? const []),
      'POST /forum/threads/${t['id']}/vote': (_) => {'value': 1, 'reaction': 'LIKE', 'changed': 1},
      'DELETE /forum/threads/${t['id']}/vote': (_) => {'value': 0, 'reaction': null, 'changed': -1},
      'POST /forum/threads/${t['id']}/save': (_) => {'saved': true},
      'DELETE /forum/threads/${t['id']}/save': (_) => {'saved': false},
      'POST /forum/threads/${t['id']}/replies': (_) => replyJson('new'),
      'POST /forum/threads/${t['id']}/poll/vote': (o) {
        final id = (o.data as Map)['optionId'] as String;
        return pollJson(
          mine: id,
          options: [
            for (final row in const [
              ('o1', 'IBM TRIRIGA', 53),
              ('o2', 'Planon', 27),
              ('o3', 'Archibus', 87),
              ('o4', 'Other', 23),
            ])
              (row.$1, row.$2, row.$3 + (row.$1 == id ? 1 : 0) - (row.$1 == 'o3' ? 1 : 0)),
          ],
        );
      },
    },
    'POST /members/u-sarah/follow': (_) => {'followers': 1, 'following': 0, 'viewerFollows': true},
    'POST /members/u-david/follow': (_) => {'followers': 1, 'following': 0, 'viewerFollows': true},
    for (final id in const ['r1', 'r2', 'r3', 'o1', 'x0', 'p1', 'a1']) ...{
      'POST /forum/replies/$id/vote': (_) => {'value': 1, 'reaction': 'LIKE', 'changed': 1},
      'DELETE /forum/replies/$id/vote': (_) => {'value': 0, 'reaction': null, 'changed': -1},
    },
    'DELETE /forum/replies/a2': (_) => {'success': true},
  };
}

// --- the Home timeline (`GET /timeline` and what its rows, degrees and cards call) -------------------------------

/// The live samples captured from the local API on 1 Dec 2026 (`test/fixtures/timeline/`, signed in as the seeded
/// vendor, [timelineViewerId]).
Object? timelineFixture(String file) => jsonDecode(File('test/fixtures/timeline/$file').readAsStringSync());

/// The member the samples were read as.
const timelineViewerId = 'cmuwohhe7000gmyasu76joi1p';

/// The timeline's source over [api], as [viewerId].
ApiTimelineRepository timelineRepositoryOn(FakeForum api, {String viewerId = timelineViewerId}) =>
    ApiTimelineRepository(api: clientOn(api), viewerId: viewerId);

/// A timeline item as `GET /timeline` sends it: a forum card (kind POST by default, its words in `postHtml`) with
/// the reason it was ranked. [extra] adds or replaces any field (`original`, `repostOf`, `commentScope`…).
Map<String, Object?> timelineCard(
  String id, {
  String kind = 'POST',
  String words = 'A post of a few words.',
  Map<String, Object?>? author,
  String source = 'CONNECTION',
  Map<String, Object?>? reason,
  List<String> images = const [],
  List<String> videos = const [],
  int likes = 0,
  Map<String, Object?> reactions = const {},
  String? myReaction,
  int replyCount = 0,
  int repostCount = 0,
  String audience = 'ANYONE',
  Duration age = const Duration(hours: 1),
  Map<String, Object?> extra = const {},
}) => {
  'id': id,
  'slug': 'slug-$id',
  'title': kind == 'POST' ? words.split('.').first : 'Discussion $id',
  'excerpt': words,
  'kind': kind,
  'status': 'OPEN',
  'moderation': 'APPROVED',
  'pinned': false,
  'tags': const <String>[],
  'category': null,
  'subcategory': null,
  'author': author ?? member('u-$id', 'Author $id'),
  'replyCount': replyCount,
  'viewCount': 0,
  'score': likes,
  'likes': likes,
  'hasAcceptedAnswer': false,
  'lastActivityAt': fixtureNow.subtract(age).toIso8601String(),
  'createdAt': fixtureNow.subtract(age).toIso8601String(),
  'myVote': myReaction == null ? null : 1,
  'myReaction': myReaction,
  'reactions': reactions,
  'poll': null,
  'saved': false,
  'achievement': null,
  'article': null,
  'videos': videos,
  if (kind == 'POST') 'postHtml': '<p>$words</p>',
  'images': images,
  'audience': audience,
  'group': null,
  'repostOf': null,
  'repostGone': false,
  'repostCount': repostCount,
  'latestReply': null,
  'myRepostId': null,
  'timeline':
      reason ??
      {
        'source': source,
        'actor': null,
        'action': null,
        'topic': null,
        'group': null,
        'inGroup': false,
        'degree': null,
        'mutualCount': 0,
        'reaction': null,
        'followedBy': null,
      },
  ...extra,
};

/// A page of `GET /timeline` (`TimelinePageDto`).
Map<String, Object?> timelinePage(
  List<Map<String, Object?>> rows, {
  int page = 1,
  int limit = 10,
  bool hasNext = false,
  int? total,
  String asOf = '2026-12-01T07:29:49.376Z',
}) => {
  'data': rows,
  'meta': {
    'page': page,
    'limit': limit,
    'total': total ?? rows.length,
    'totalPages': 1,
    'hasNext': hasNext,
    'hasPrev': page > 1,
  },
  'asOf': asOf,
};

/// What every timeline read beside the feed answers, quietly: no rows, no suggestions, nobody followed, the bell at
/// zero, the batch relations route (the LinkedIn pass) answering each id as a stranger, and no new posts. A test
/// overrides the ones it is about.
Map<String, Handler> timelineQuietRoutes() => {
  'GET /timeline/rails': (_) => const <Object>[],
  'GET /network/suggestions': (_) => const <Object>[],
  'GET /groups/suggestions': (_) => const <Object>[],
  'GET /members/me/following': (_) => page(const []),
  'GET /notifications/unread-count': (_) => {'unread': 0},
  'GET /timeline/updates': (_) => {'newPosts': 0},
  'POST /timeline/signals': (o) => {'recorded': ((o.data as Map)['signals'] as List).length},
  'GET /network/relations': (o) => {
    'relations': {
      for (final id in (o.queryParameters['ids'] as String).split(','))
        id: {
          'state': id == timelineViewerId ? 'SELF' : 'NONE',
          'degree': null,
          'mutualCount': 0,
          'mutuals': const <Object>[],
          'invitationId': null,
          'connections': 0,
        },
    },
  },
};
