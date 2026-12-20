/// What the groups feature's tests share (GROUPS.md §8.1, §9.1): the live and hand-written samples, JSON builders for
/// every groups DTO, a fake API answering quietly whatever a test is not about, one client both repositories share,
/// a recording `GroupsNav`, and the app's scopes around a screen.
///
/// Every test runs the real controllers over the real repositories on one [FakeApi], so it asserts on the route, the
/// query and the body a screen sent (`api.last('POST /groups/<slug>/join').body`). No test talks to a database or a
/// running API (settlement S5).
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/api/api_client.dart';
import 'package:icr_mobile/core/theme/app_theme.dart';
import 'package:icr_mobile/features/feed/feed_models.dart';
import 'package:icr_mobile/features/groups/data/api_groups_repository.dart';
import 'package:icr_mobile/features/groups/data/group_models.dart';
import 'package:icr_mobile/features/groups/data/post_places.dart';
import 'package:icr_mobile/features/groups/group_tips_store.dart';
import 'package:icr_mobile/features/groups/groups_controller.dart';
import 'package:icr_mobile/features/groups/groups_nav.dart';
import 'package:icr_mobile/features/groups/groups_scope.dart';
import 'package:icr_mobile/features/timeline/data/api_timeline_repository.dart';
import 'package:icr_mobile/features/timeline/timeline_controller.dart';
import 'package:icr_mobile/features/timeline/timeline_nav.dart';
import 'package:icr_mobile/features/timeline/timeline_scope.dart';

import 'account_harness.dart';
import 'feed_fixtures.dart' show SignedIn;
import 'timeline_harness.dart' show HandTimers, NavSpy;

// --- the samples ---------------------------------------------------------------------------------------------------

/// A sample file whole (`{ _request, body }`): [file] under `test/fixtures/groups/` (`written/x.json` for a
/// hand-written one).
Map<String, dynamic> groupsSample(String file) =>
    jsonDecode(File('test/fixtures/groups/$file').readAsStringSync()) as Map<String, dynamic>;

/// The body of a live sample (`test/fixtures/groups/<file>`, captured from the local API, GET only).
Object? groupsFixture(String file) => groupsSample(file)['body'];

/// The HTTP status the sample [file] was answered with (`_request.status`); [file] may be `written/x.json`.
int groupsStatus(String file) => (groupsSample(file)['_request'] as Map)['status'] as int;

/// The body of a hand-written sample (`test/fixtures/groups/written/<file>`, decision 67).
Object? groupsWritten(String file) => groupsSample('written/$file')['body'];

/// A sample's body as the JSON object it is.
Map<String, dynamic> groupsMap(String file) => groupsFixture(file) as Map<String, dynamic>;

/// The personas the samples were read as (`_meta.json`), by e-mail.
const groupsPersonas = {
  'branchadmin@icr.test': 'cmuwohh9p000emyasx14j5xth',
  'vendor@icr.test': 'cmuwohhe7000gmyasu76joi1p',
  'buyer@icr.test': 'cmuwohhij000hmyas5lcsccm4',
  'recruiter@icr.test': 'cmuwohhr2000kmyasfd7mdiss',
  'professional@icr.test': 'cmuwohhms000imyasn604jbhh',
  'hiringmanager@icr.test': 'cmuwohhv7000mmyasu7m55q7p',
  'companyadmin@icr.test': 'cmuwohh48000cmyas7c9xsqb9',
  'superadmin@icr.test': 'cmuwohgyr000amyasksjoih2t',
};

/// The reader a test reads as unless it says otherwise: the buyer, a member of both standing groups.
const groupsViewerId = 'cmuwohhij000hmyas5lcsccm4';

/// The two standing groups of the samples.
const facilityHeadsSlug = 'facility-heads-check-mwswohea';
const puneSlug = 'pune-site-heads-preview-49f38b';

// --- JSON builders ---------------------------------------------------------------------------------------------------

/// What the reader may do (`GroupViewerDto`); every flag false unless set.
Map<String, Object?> groupViewerJson({
  String? role,
  String? status,
  bool canReadPosts = false,
  bool canPost = false,
  bool canSeeMembers = false,
  bool canInvite = false,
  bool canManage = false,
  bool canAdminister = false,
  bool postsHeld = false,
  bool postNotices = false,
}) => {
  'role': role,
  'status': status,
  'canReadPosts': canReadPosts,
  'canPost': canPost,
  'canSeeMembers': canSeeMembers,
  'canInvite': canInvite,
  'canManage': canManage,
  'canAdminister': canAdminister,
  'postsHeld': postsHeld,
  'postNotices': postNotices,
};

/// The viewer of an ACTIVE member with [role] (OWNER and MANAGER run the group); [postApproval]: the group reviews posts.
Map<String, Object?> groupMemberViewerJson({String role = 'MEMBER', bool postApproval = false}) {
  final runs = role == 'OWNER' || role == 'MANAGER';
  return groupViewerJson(
    role: role,
    status: 'ACTIVE',
    canReadPosts: true,
    canPost: true,
    canSeeMembers: true,
    canInvite: true,
    canManage: runs,
    canAdminister: role == 'OWNER',
    postsHeld: postApproval && role == 'MEMBER',
    postNotices: true,
  );
}

/// A group card (`GroupCardDto`), slug `slug-<id>` unless given.
Map<String, Object?> groupCardJson(
  String id,
  String name, {
  String? slug,
  String? description,
  String visibility = 'PUBLIC',
  bool listed = true,
  int members = 12,
  String joinApproval = 'ANYONE',
  String? role,
  String? status,
  String? logoUrl,
  String? coverUrl,
  List<String> topics = const [],
  List<String> industries = const [],
  String? location,
}) => {
  'id': id,
  'slug': slug ?? 'slug-$id',
  'name': name,
  'description': description ?? 'About $name.',
  'logoUrl': logoUrl,
  'coverUrl': coverUrl,
  'visibility': visibility,
  'listed': listed,
  'topics': topics,
  'industries': industries,
  'location': location,
  'memberCount': members,
  'joinApproval': joinApproval,
  'viewerRole': role,
  'viewerStatus': status,
};

/// A group's page (`GroupDto`): the card's fields and the rest; [viewer] defaults to an outsider's (posts readable in a
/// public group).
Map<String, Object?> groupDetailJson(
  String id,
  String name, {
  String? slug,
  String? description,
  String visibility = 'PUBLIC',
  bool listed = true,
  int members = 12,
  String joinApproval = 'ANYONE',
  String? role,
  String? status,
  String? logoUrl,
  String? coverUrl,
  List<String> topics = const [],
  List<String> industries = const [],
  String? location,
  String? rules,
  bool postApproval = false,
  bool memberInvites = true,
  String createdAt = '2026-11-03T06:49:47.794Z',
  Map<String, Object?>? owner,
  List<Map<String, Object?>> admins = const [],
  Map<String, Object?>? viewer,
  Map<String, Object?>? waiting,
  Map<String, Object?> connections = const {'count': 0, 'people': <Object>[]},
  Map<String, Object?>? joinRules,
  String? welcomeNote,
  Map<String, Object?>? activity,
}) => {
  ...groupCardJson(
    id,
    name,
    slug: slug,
    description: description,
    visibility: visibility,
    listed: listed,
    members: members,
    joinApproval: joinApproval,
    role: role,
    status: status,
    logoUrl: logoUrl,
    coverUrl: coverUrl,
    topics: topics,
    industries: industries,
    location: location,
  ),
  'rules': rules,
  'postApproval': postApproval,
  'memberInvites': memberInvites,
  'createdAt': createdAt,
  'owner': owner,
  'admins': admins,
  'viewer': viewer ?? groupViewerJson(canReadPosts: visibility == 'PUBLIC'),
  'waiting': waiting,
  'connections': connections,
  'joinRules': joinRules,
  'welcomeNote': welcomeNote,
  'activity':
      activity ??
      const {'earned': false, 'posts': 0, 'contributors': 0, 'days': 30, 'targetPosts': 5, 'targetContributors': 3},
};

/// A person (`GroupPersonDto`).
Map<String, Object?> groupPersonJson(String id, String name, {String? headline, String? company, String? avatarUrl}) {
  final parts = name.split(' ');
  return {
    'id': id,
    'profileSlug': id,
    'firstName': parts.first,
    'lastName': parts.skip(1).join(' '),
    'avatarUrl': avatarUrl,
    'headline': headline,
    'company': company,
  };
}

/// A row of a people list (`GroupMemberDto`).
Map<String, Object?> memberJson(
  String id,
  String name, {
  String role = 'MEMBER',
  String status = 'ACTIVE',
  String? headline,
  String? company,
  String? note,
  String since = '2026-11-20T06:49:47.794Z',
  String? avatarUrl,
}) => {
  ...groupPersonJson(id, name, headline: headline, company: company, avatarUrl: avatarUrl),
  'role': role,
  'status': status,
  'note': note,
  'since': since,
};

/// An invitation waiting for the reader (`GroupInvitationDto`); [group] a card (its `viewerStatus` INVITED).
Map<String, Object?> invitationJson(
  Map<String, Object?> group, {
  Map<String, Object?>? invitedBy,
  String invitedAt = '2026-12-02T11:20:00.000Z',
  bool needsApproval = false,
}) => {
  'group': {...group, 'viewerRole': null, 'viewerStatus': 'INVITED'},
  'invitedBy': invitedBy,
  'invitedAt': invitedAt,
  'needsApproval': needsApproval,
};

/// Someone the invite page offers (`GroupInviteCandidateDto`).
Map<String, Object?> candidateJson(
  String id,
  String name, {
  bool connected = false,
  String standing = 'NONE',
  String? headline,
  String? company,
}) => {
  ...groupPersonJson(id, name, headline: headline, company: company),
  'connected': connected,
  'standing': standing,
};

/// A post waiting for a manager (`GroupHeldPostDto`).
Map<String, Object?> heldPostJson(
  String id, {
  String title = 'A held post',
  String excerpt = 'A held post, waiting for the managers.',
  Map<String, Object?>? author,
  String bodyHtml = '<p>A held post, waiting for the managers.</p>',
  List<String> imageUrls = const [],
  String? fileName,
  Map<String, Object?>? poll,
  String createdAt = '2026-12-03T03:40:00.000Z',
}) => {
  'id': id,
  'slug': 'slug-$id',
  'title': title,
  'excerpt': excerpt,
  'author': author,
  'createdAt': createdAt,
  'bodyHtml': bodyHtml,
  'imageUrls': imageUrls,
  'fileName': fileName,
  'poll': poll,
};

/// A period's analytics (`GroupAnalyticsDto`): [days] days ending [last], each with the figures [day] gives it.
Map<String, Object?> analyticsJson({
  int days = 15,
  String timeZone = 'Asia/Kolkata',
  DateTime? last,
  Map<String, int> Function(int index)? day,
}) {
  final end = last ?? DateTime.utc(2026, 12, 3);
  final series = [
    for (var i = 0; i < days; i++)
      {
        'day': end.subtract(Duration(days: days - 1 - i)).toIso8601String().substring(0, 10),
        ...(day?.call(i) ?? const {'activeMembers': 0, 'newMembers': 0, 'posts': 0, 'postViews': 0}),
      },
  ];
  int total(String key) => series.fold(0, (n, d) => n + (d[key] as int? ?? 0));
  return {
    'days': days,
    'timeZone': timeZone,
    'totals': {
      'activeMembers': total('activeMembers'),
      'newMembers': total('newMembers'),
      'posts': total('posts'),
      'postViews': total('postViews'),
    },
    'series': series,
  };
}

/// A page of any list (`{ data, meta }`).
Map<String, Object?> groupsPageJson(List<Object?> rows, {int page = 1, int limit = 20, int? total, bool? hasNext}) {
  final count = total ?? rows.length;
  return {
    'data': rows,
    'meta': {
      'page': page,
      'limit': limit,
      'total': count,
      'totalPages': count == 0 ? 1 : (count / limit).ceil(),
      'hasNext': hasNext ?? page * limit < count,
      'hasPrev': page > 1,
    },
  };
}

// --- the fake API ----------------------------------------------------------------------------------------------------

/// What every groups test's reads beside its own answer, quietly: nobody followed, every relation a stranger's, the
/// bell at zero, an empty timeline with no rows, no suggestions, no invitations, no notifications, no places. A test
/// overrides the ones it is about.
Map<String, ApiHandler> groupsQuietRoutes() => {
  'GET /members/me/following': (_) => groupsPageJson(const []),
  'GET /network/relations': (call) => {
    'relations': {
      for (final id in (call.query['ids'] as String).split(','))
        id: {
          'state': 'NONE',
          'degree': null,
          'mutualCount': 0,
          'mutuals': const <Object>[],
          'invitationId': null,
          'connections': 0,
        },
    },
  },
  'GET /notifications/unread-count': (_) => {'unread': 0},
  'GET /timeline': (_) => {...groupsPageJson(const [], limit: 10), 'asOf': '2026-12-03T06:00:00.000Z'},
  'GET /timeline/rails': (_) => const <Object>[],
  'GET /network/suggestions': (_) => const <Object>[],
  'GET /groups/suggestions': (_) => const <Object>[],
  'GET /timeline/updates': (_) => {'newPosts': 0},
  'POST /timeline/signals': (call) => {'recorded': (call.json['signals'] as List? ?? const []).length},
  'GET /groups/invitations': (_) => const <Object>[],
  'GET /notifications': (_) => groupsPageJson(const []),
  'GET /forum/groups/mine': (_) => const <Object>[],
};

/// A [FakeApi] answering [routes], and [groupsQuietRoutes] for everything else.
FakeApi groupsApi(Map<String, ApiHandler> routes) => FakeApi({...groupsQuietRoutes(), ...routes});

final _clients = Expando<ApiClient>('groups client');
final _timelines = Expando<Map<String?, ApiTimelineRepository>>('groups timelines');

/// The one client every repository of a test shares over [api] (as the app's one `ApiClient`).
ApiClient groupsClientOn(FakeApi api) => _clients[api] ??= () {
  final client = ApiClient(tokens: SignedIn(), baseUrl: 'http://api.test/api/v1');
  client.dio.httpClientAdapter = api;
  return client;
}();

/// The timeline's source over [api] as [viewerId] (one per reader: the groups repository shares its list of whom
/// the reader follows).
ApiTimelineRepository groupsTimelineOn(FakeApi api, {String? viewerId = groupsViewerId}) =>
    (_timelines[api] ??= {})[viewerId] ??= ApiTimelineRepository(api: groupsClientOn(api), viewerId: viewerId);

/// The groups' source over [api] as [viewerId], following as the timeline's source does (`app.dart`'s wiring).
ApiGroupsRepository groupsRepositoryOn(FakeApi api, {String? viewerId = groupsViewerId}) => ApiGroupsRepository(
  api: groupsClientOn(api),
  viewerId: viewerId,
  following: groupsTimelineOn(api, viewerId: viewerId).followingIds,
);

/// A timeline controller over [api] that is never started (its timers ticked by hand), disposed at tear-down.
TimelineController groupsTimelineController(FakeApi api, {String? viewerId = groupsViewerId}) {
  final controller = TimelineController(
    groupsTimelineOn(api, viewerId: viewerId),
    timers: HandTimers(),
    seen: SeenPosts(),
  );
  addTearDown(controller.dispose);
  return controller;
}

/// A groups controller over [api] and [timeline], its tips in memory, disposed at tear-down.
GroupsController groupsControllerOn(
  FakeApi api, {
  required TimelineController timeline,
  String? viewerId = groupsViewerId,
  GroupTipsStore? tips,
  DateTime Function()? clock,
}) {
  final controller = GroupsController(
    groupsRepositoryOn(api, viewerId: viewerId),
    timeline: timeline,
    tips: tips ?? MemoryGroupTipsStore(),
    clock: clock,
  );
  addTearDown(controller.dispose);
  return controller;
}

/// Lets answers queued on the real event loop (the fake API's) and their microtasks run, outside a widget test.
Future<void> settleGroupsAsync() async {
  for (var i = 0; i < 20; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

// --- navigation and the scopes ----------------------------------------------------------------------------------------

/// Every way the groups feature opens something, recorded: `(what, argument)` in the order asked. The editors answer
/// [edited] and the compose button [composed] (null unless a test sets them).
class GroupsNavSpy {
  final calls = <(String, Object?)>[];

  /// What an editor (create, edit, join rules, welcome note) answers.
  GroupDetail? edited;

  /// What the compose button answers.
  FeedPost? composed;

  /// The arguments of one kind of call (`'group'`, `'manage'`, `'searchAll'`…).
  List<Object?> of(String what) => [
    for (final c in calls)
      if (c.$1 == what) c.$2,
  ];

  late final GroupsNav nav = GroupsNav(
    openGroups: (context, {tab = GroupsTab.mine, search, showInvitations = false, replace = false}) async =>
        calls.add(('groups', (tab: tab, search: search, showInvitations: showInvitations, replace: replace))),
    openGroup: (context, slug, {seed, tab, replace = false}) async =>
        calls.add(('group', (slug: slug, seed: seed, tab: tab, replace: replace))),
    openAbout: (context, group) async => calls.add(('about', group.slug)),
    openPeople: (context, slug, {list = GroupPeopleList.members}) async =>
        calls.add(('people', (slug: slug, list: list))),
    openInvite: (context, group) async => calls.add(('invite', group.slug)),
    openManage: (context, slug, {section}) async => calls.add(('manage', (slug: slug, section: section))),
    openPendingPosts: (context, slug) async => calls.add(('pending', slug)),
    openJoinRules: (context, group) async {
      calls.add(('joinRules', group.slug));
      return edited;
    },
    openWelcomeEditor: (context, group) async {
      calls.add(('welcomeEditor', group.slug));
      return edited;
    },
    openCreate: (context) async {
      calls.add(('create', null));
      return edited;
    },
    openEdit: (context, group) async {
      calls.add(('edit', group.slug));
      return edited;
    },
    openSearch: (context, group) async => calls.add(('search', group.slug)),
    openWelcome: (context, group, welcome, {justJoined = false, openGroupAfter = false}) async => calls.add((
      'welcome',
      (slug: group.slug, note: welcome.note, justJoined: justJoined, openGroupAfter: openGroupAfter),
    )),
    searchAll: (context, words) async => calls.add(('searchAll', words)),
    sendInMessage: (context, address) async => calls.add(('message', address.toString())),
    shareInPost: (context, words) async => calls.add(('shareInPost', words)),
    composeInGroup: (context, group) async {
      calls.add(('compose', group.slug));
      return composed;
    },
  );
}

/// [child] under the groups' scope and the timeline's, in the app's theme, inside a white page: as `app.dart` provides
/// them above the shell.
Widget groupsApp(
  TimelineController timeline,
  GroupsController groups,
  Widget child, {
  GroupsNav? nav,
  TimelineNav? timelineNav,
  Color background = Colors.white,
}) => MaterialApp(
  debugShowCheckedModeBanner: false,
  theme: buildAppTheme(),
  home: GroupsScope(
    groups: groups,
    nav: nav ?? GroupsNavSpy().nav,
    places: GroupPostPlaces(groups),
    child: TimelineScope(
      controller: timeline,
      nav: timelineNav ?? NavSpy().nav,
      observeLifecycle: false,
      child: Scaffold(backgroundColor: background, body: child),
    ),
  ),
);

/// Lets answers that wait on the real event loop (the fake API's) arrive, then draws.
Future<void> settleGroups(WidgetTester tester) async {
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
  await tester.pumpAndSettle();
}
