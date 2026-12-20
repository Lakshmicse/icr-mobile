// The global search's Groups (GROUPS.md §2.20, decision 76): the kind and its chip, the paged source over the
// directory (`GET /groups?search=`), the row's Join pill running the groups feature's flows from the context the
// search was opened from, a hit and the "Groups" place opening through the site router, and the catalogue's entry.
// The API is faked (`FakeApi`); every assertion names the request that was sent.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/app_search.dart' show appSearchEnvironment, groupJoinAction;
import 'package:icr_mobile/core/config.dart';
import 'package:icr_mobile/core/util/links.dart' show SiteRoutes;
import 'package:icr_mobile/features/feed/feed_models.dart';
import 'package:icr_mobile/features/groups/data/group_models.dart';
import 'package:icr_mobile/features/search/feature_catalogue.dart';
import 'package:icr_mobile/features/search/repository_sources.dart';
import 'package:icr_mobile/features/search/search_models.dart';
import 'package:icr_mobile/features/search/search_screen.dart';
import 'package:icr_mobile/features/search/search_widgets.dart' show HitRow;

import 'helpers/account_harness.dart' show ApiHandler, FakeApi, throwOffline;
import 'helpers/fonts.dart';
import 'helpers/groups_harness.dart';

const _viewer = FeedAuthor(id: groupsViewerId, name: 'Bharat Buyer');

/// The directory answering a search, with the reader in each standing (no standing, asked, a member, invited).
Map<String, Object?> _directory({bool more = false, int page = 1}) => groupsPageJson(
  [
    groupCardJson('g1', 'Chiller Plant Operators', members: 1204),
    groupCardJson(
      'g2',
      'Net-Zero Buildings',
      visibility: 'PRIVATE',
      members: 86,
      status: 'REQUESTED',
      joinApproval: 'ADMIN',
    ),
    groupCardJson('g3', 'Pune Site Heads', members: 214, status: 'ACTIVE', role: 'MEMBER'),
    groupCardJson(
      'g4',
      'IFM Contracts Forum',
      visibility: 'PRIVATE',
      members: 41,
      status: 'INVITED',
      joinApproval: 'ADMIN',
    ),
  ],
  page: page,
  limit: 10,
  total: more ? 14 : 4,
  hasNext: more,
);

void main() {
  setUpAll(loadAppFonts);
  tearDown(() {
    SiteRoutes.resolver = null;
    SearchEnvironment.current = null;
  });

  group('the kind', () {
    test('"Groups" on its chip and heading, "Group" at a row\'s end, after Events among the chips', () {
      expect(SearchKind.group.plural, 'Groups');
      expect(SearchKind.group.singular, 'Group');
      expect(SearchKind.group.icon, Icons.groups_outlined);
      expect(SearchKind.chips, [
        SearchKind.person,
        SearchKind.job,
        SearchKind.course,
        SearchKind.mentor,
        SearchKind.supplier,
        SearchKind.event,
        SearchKind.group,
        SearchKind.discussion,
        SearchKind.document,
        SearchKind.feature,
      ]);
      expect(const SearchHit(kind: SearchKind.group, id: 'g1', title: 'x').key, 'group:g1');
    });
  });

  group('the source (GET /groups?search=)', () {
    test("a hit is the group's name, its type and members, the slug it opens by and the group itself", () async {
      final api = groupsApi({'GET /groups': (_) => groupsFixture('groups-directory-search.json')});
      final source = GroupsSource(groupsRepositoryOn(api));
      expect(source.kind, SearchKind.group);
      expect(source.pages, isTrue);
      final page = await source.search('chiller ');
      expect(api.last('GET /groups').query, {'page': 1, 'limit': 10, 'search': 'chiller'});
      expect([for (final h in page.hits) h.title], ['Facility Heads Bengaluru', 'Pune Site Heads (preview)']);
      final first = page.hits.first;
      expect(first.kind, SearchKind.group);
      expect(first.id, 'cmwswohec0001myt0j0l1o8nn');
      expect(first.slug, facilityHeadsSlug);
      expect(first.subtitle, 'Private group · 5 members');
      expect(first.imageUrl, isNull, reason: 'no logo: the row draws the groups glyph');
      expect(first.payload, isA<GroupSummary>());
      expect((first.payload! as GroupSummary).slug, facilityHeadsSlug);
      expect(page.hits[1].subtitle, startsWith('Public group · '));
      expect(page.hasMore, isFalse);
    });

    test("a logo is asked at the row's size; the next page is the directory's next", () async {
      final api = groupsApi({
        'GET /groups': (call) => groupsPageJson(
          [groupCardJson('g9', 'Lift Engineers', members: 1, logoUrl: '/uploads/lift.png')],
          page: call.query['page'] as int,
          limit: 10,
          total: 11,
          hasNext: call.query['page'] == 1,
        ),
      });
      final source = GroupsSource(groupsRepositoryOn(api));
      final first = await source.search('lift');
      final hit = first.hits.single;
      expect(hit.subtitle, 'Public group · 1 member');
      final logo = (hit.payload! as GroupSummary).logo!.url!;
      expect(hit.imageUrl, AppConfig.sizedUpload(logo, GroupsSource.logoPixels));
      expect(first.hasMore, isTrue);
      final second = await source.search('lift', page: 2);
      expect(api.last('GET /groups').query, {'page': 2, 'limit': 10, 'search': 'lift'});
      expect(second.hasMore, isFalse);
    });

    test('a refusal reaches the search as a failure (its group then says so)', () async {
      final api = groupsApi({'GET /groups': (_) => throwOffline()});
      await expectLater(GroupsSource(groupsRepositoryOn(api)).search('x'), throwsA(anything));
    });
  });

  group("a row's end", () {
    testWidgets("a row draws its own action in place of the kind's word", (tester) async {
      const hit = SearchHit(kind: SearchKind.group, id: 'g1', title: 'Chiller Plant Operators', subtitle: 'Public');
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                HitRow(key: const ValueKey('plain'), hit: hit, onTap: () {}),
                HitRow(key: const ValueKey('acting'), hit: hit, onTap: () {}, trailing: const Text('the pill')),
              ],
            ),
          ),
        ),
      );
      expect(find.descendant(of: find.byKey(const ValueKey('plain')), matching: find.text('Group')), findsOneWidget);
      expect(find.descendant(of: find.byKey(const ValueKey('acting')), matching: find.text('Group')), findsNothing);
      expect(
        find.descendant(of: find.byKey(const ValueKey('acting')), matching: find.text('the pill')),
        findsOneWidget,
      );
    });

    testWidgets('without the groups feature in reach a group hit has no pill: the row keeps its word', (tester) async {
      late BuildContext bare;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) {
              bare = context;
              return const SizedBox();
            },
          ),
        ),
      );
      final hit = SearchHit(
        kind: SearchKind.group,
        id: 'g1',
        title: 'Chiller',
        payload: const GroupSummary(id: 'g1', slug: 'slug-g1', name: 'Chiller'),
      );
      expect(groupJoinAction(bare, hit), isNull);
      expect(groupJoinAction(bare, const SearchHit(kind: SearchKind.group, id: 'g1', title: 'No group')), isNull);
    });
  });

  group("the Groups chip's rows, as the app opens the search", () {
    /// The search opened from a page inside the groups' scope and the timeline's (as Home's header opens it), with the
    /// groups source and the app's own row action.
    Future<(FakeApi, List<String?>)> openSearch(
      WidgetTester tester, {
      Map<String, ApiHandler> routes = const {},
    }) async {
      tester.view.physicalSize = const Size(411 * 2.625, 914 * 2.625);
      tester.view.devicePixelRatio = 2.625;
      addTearDown(tester.view.reset);
      final api = groupsApi({'GET /groups': (_) => _directory(), ...routes});
      final timeline = groupsTimelineController(api);
      final groups = groupsControllerOn(api, timeline: timeline);
      final opened = <String?>[];
      SearchEnvironment.current = SearchEnvironment(
        sources: (ctx) => [GroupsSource(groupsRepositoryOn(api))],
        openers: {SearchKind.group: (ctx, hit) async => opened.add(hit.slug)},
        features: const {},
        rowActions: const {SearchKind.group: groupJoinAction},
      );
      await tester.pumpWidget(
        groupsApp(
          timeline,
          groups,
          Builder(
            builder: (context) => Center(
              child: TextButton(
                key: const ValueKey('search'),
                onPressed: () => openGlobalSearch(context),
                child: const Text('search'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.byKey(const ValueKey('search')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('search.field')), 'facilities');
      await tester.pump(const Duration(milliseconds: 350));
      await settleGroups(tester);
      await tester.tap(find.byKey(const Key('search.chip.group')));
      await settleGroups(tester);
      return (api, opened);
    }

    Finder pill(String slug) => find.byKey(Key('search.join.$slug'));
    Finder pillWords(String slug, String words) => find.descendant(of: pill(slug), matching: find.text(words));

    testWidgets("each row ends with its pill in the reader's standing: Join, Requested, Joined, Accept", (
      tester,
    ) async {
      final (api, _) = await openSearch(tester);
      expect(api.last('GET /groups').query, {'page': 1, 'limit': 10, 'search': 'facilities'});
      expect(find.byKey(const Key('search.chip.group')), findsOneWidget);
      expect(find.text('Chiller Plant Operators'), findsOneWidget);
      expect(find.text('Public group · 1,204 members'), findsOneWidget);
      expect(pillWords('slug-g1', 'Join'), findsOneWidget);
      expect(pillWords('slug-g2', 'Requested'), findsOneWidget);
      expect(pillWords('slug-g3', 'Joined'), findsOneWidget);
      expect(pillWords('slug-g4', 'Accept'), findsOneWidget);
      expect(find.byKey(const ValueKey('group-pill:slug-g1')), findsOneWidget, reason: "the pill's own key beside it");
    });

    testWidgets('Join runs the join flow from the row: POST …/join, then "Joined" and the toast', (tester) async {
      final (api, _) = await openSearch(
        tester,
        routes: {
          'POST /groups/slug-g1/join': (_) => {
            'outcome': 'JOINED',
            'group': groupDetailJson(
              'g1',
              'Chiller Plant Operators',
              members: 1205,
              status: 'ACTIVE',
              role: 'MEMBER',
              viewer: groupMemberViewerJson(),
            ),
          },
        },
      );
      await tester.tap(pill('slug-g1'));
      await settleGroups(tester);
      expect(api.count('POST /groups/slug-g1/join'), 1);
      expect(api.last('POST /groups/slug-g1/join').json, isEmpty);
      // The hit was drawn before the join, so the page the join answered is the fresher: no read of the group follows
      // (`GroupsController.settle`).
      expect(api.count('GET /groups/slug-g1'), 0);
      expect(pillWords('slug-g1', 'Joined'), findsOneWidget);
      expect(
        find.descendant(of: find.byKey(const ValueKey('li-toast')), matching: find.text('Group successfully joined.')),
        findsOneWidget,
      );
      expect(find.text('Chiller Plant Operators'), findsOneWidget, reason: 'the search stays where it was');
    });

    testWidgets("a tap on the row (not its pill) opens the group by its slug, and sends no join", (tester) async {
      final (api, opened) = await openSearch(tester);
      await tester.tap(find.text('Pune Site Heads'));
      await tester.pumpAndSettle();
      expect(opened, ['slug-g3']);
      expect(api.calls.where((c) => c.method == 'POST'), isEmpty);
    });
  });

  group("the app's opener and its Groups place", () {
    testWidgets("a hit opens /groups/<slug>, and the Groups place /groups, through the site router", (tester) async {
      final asked = <Uri>[];
      SiteRoutes.resolver = (uri) {
        asked.add(uri);
        return (context) async {};
      };
      late BuildContext context;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (c) {
              context = c;
              return const SizedBox();
            },
          ),
        ),
      );
      final env = appSearchEnvironment(viewer: _viewer);
      // A person's network pill sits beside the group's Join pill (NETWORK.md D3).
      expect(env.rowActions.keys, unorderedEquals([SearchKind.group, SearchKind.person]));
      const hit = SearchHit(kind: SearchKind.group, id: 'g1', slug: 'chiller-plant-operators', title: 'Chiller');
      await env.openers[SearchKind.group]!(context, hit);
      await env.features['groups']!(context);
      expect([for (final u in asked) u.path], ['/groups/chiller-plant-operators', '/groups']);
    });

    test('the catalogue names the Groups page among the community places, found by its words', () {
      final entry = featureCatalogue.singleWhere((f) => f.id == 'groups');
      expect(entry.title, 'Groups');
      expect(entry.group, 'Community');
      expect(entry.icon, Icons.groups_outlined);
      expect(matchFeatures('groups').first.feature.id, 'groups');
      expect(matchFeatures('communities').map((m) => m.feature.id), contains('groups'));
      expect(matchFeatures('member groups').first.feature.id, 'groups');
      expect(matchFeatures('group').map((m) => m.feature.id), containsAll(['groups', 'group_sessions']));
      expect(featureOfferedTo('groups', null), isTrue);
    });
  });
}
