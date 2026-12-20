// The groups review's wiring fixes (round C):
// * state-1: a group's card keeps what only its list knows once the post is read by its slug (GROUPS.md decision 5,
//   §2.3.6, §2.3.7), drawn through the real "Edit post" and its whole read;
// * wiring-1: "Search all of ICR" on a group's search page (§2.8, decision 16) hands the words to a global search whose
//   hits and places open, although the page sits above the tabs' controllers; and the places the search opens, from
//   there and from Home's header, carry the bell's counts (`app.dart` binds the search under the bell's host,
//   `ShellInboxHost`);
// * api-3: the demo keeps what the reader writes in a group (§3.4), but not a post scheduled for later;
// * api-2: the demo's welcome notes: one moment for Pune Site Heads' old note in every session, a new one per join.
// The API is faked (`FakeApi`); every assertion names what the reader sees or the request that was sent.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/app_screens.dart' show inAppSiteRoute;
import 'package:icr_mobile/app_search.dart' show ShellInboxHost, appSearchEnvironment;
import 'package:icr_mobile/core/api/api_client.dart';
import 'package:icr_mobile/core/api/api_error.dart';
import 'package:icr_mobile/core/theme/app_theme.dart';
import 'package:icr_mobile/core/util/app_actions.dart';
import 'package:icr_mobile/core/util/links.dart' show SiteRoutes;
import 'package:icr_mobile/features/career/saved_jobs_screen.dart' show SavedJobsScreen;
import 'package:icr_mobile/features/feed/api_feed_repository.dart';
import 'package:icr_mobile/features/feed/feed_controller.dart';
import 'package:icr_mobile/features/feed/feed_models.dart';
import 'package:icr_mobile/features/feed/forum_json.dart';
import 'package:icr_mobile/features/forum/thread_screen.dart' show ThreadScreen;
import 'package:icr_mobile/features/groups/data/demo_groups_repository.dart';
import 'package:icr_mobile/features/groups/data/group_json.dart';
import 'package:icr_mobile/features/groups/data/group_models.dart';
import 'package:icr_mobile/features/groups/data/post_places.dart';
import 'package:icr_mobile/features/groups/group_tips_store.dart';
import 'package:icr_mobile/features/groups/groups_controller.dart';
import 'package:icr_mobile/features/groups/groups_nav.dart';
import 'package:icr_mobile/features/jobs/api_jobs_repository.dart';
import 'package:icr_mobile/features/jobs/job_detail_sheet.dart' show JobSheetBody;
import 'package:icr_mobile/features/jobs/jobs_controller.dart';
import 'package:icr_mobile/features/marketplace/api_marketplace_repository.dart';
import 'package:icr_mobile/features/marketplace/marketplace_controller.dart';
import 'package:icr_mobile/features/mentorship/api_mentorship_repository.dart';
import 'package:icr_mobile/features/mentorship/find_mentors_screen.dart' show FindMentorsScreen;
import 'package:icr_mobile/features/mentorship/mentorship_controller.dart';
import 'package:icr_mobile/features/messaging/inbox_screen.dart' show InboxScreen;
import 'package:icr_mobile/features/notifications/notifications_screen.dart' show NotificationsScreen;
import 'package:icr_mobile/features/notifications/unread_counts.dart';
import 'package:icr_mobile/features/search/search_screen.dart' show SearchEnvironment, SearchScreen;
import 'package:icr_mobile/features/timeline/card/group_card_context.dart';
import 'package:icr_mobile/features/timeline/card/group_comment_preview.dart';
import 'package:icr_mobile/features/timeline/card/li_post_card.dart';
import 'package:icr_mobile/features/timeline/composer/post_composer.dart' show PostComposerScreen;
import 'package:icr_mobile/features/timeline/data/demo_timeline_repository.dart';
import 'package:icr_mobile/features/timeline/data/timeline_models.dart';
import 'package:icr_mobile/features/timeline/timeline_controller.dart';
import 'package:icr_mobile/features/timeline/timeline_nav.dart';
import 'package:icr_mobile/features/timeline/timeline_scope.dart';
import 'package:provider/provider.dart';

import 'helpers/account_harness.dart' show ApiHandler, FakeApi;
import 'helpers/feed_fixtures.dart' show member, timelineCard;
import 'helpers/fonts.dart';
import 'helpers/groups_harness.dart';
import 'helpers/li_phone.dart';
import 'helpers/timeline_harness.dart' show HandTimers, NavSpy;

const _me = groupsViewerId;
const _viewer = FeedAuthor(id: _me, name: 'Bharat Buyer');
const _forum = ForumJson(apiBase: 'http://api.test/api/v1', viewerId: _me);
const _place = {'kind': 'GROUP', 'id': 'g1', 'name': 'Group', 'slug': 'group-1', 'private': false};

Finder _key(String key) => find.byKey(ValueKey(key));

/// Lets the fake API's answers (on the real event loop) arrive, then draws.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 3; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
    await tester.pumpAndSettle();
  }
}

/// A sample with every person's photo taken out (a widget test has no network to fetch one).
Map<String, dynamic> _offline(Map<String, dynamic> json) {
  Object? strip(Object? value) {
    if (value is Map) {
      return {for (final e in value.entries) e.key as String: e.key == 'avatarUrl' ? null : strip(e.value)};
    }
    if (value is List) return [for (final v in value) strip(v)];
    return value;
  }

  return (strip(json) as Map).cast<String, dynamic>();
}

/// The bell's two counts as the API answers them (the host is handed them, so nothing reads them on a timer).
class _Unread implements UnreadSource {
  @override
  Future<int> notifications() async => 3;

  @override
  Future<int> messages() async => 1;
}

/// A job on the board, as `GET /jobs` lists one.
const _job = {
  'id': 'j1',
  'title': 'Chiller Plant Supervisor',
  'city': 'Pune',
  'state': 'Maharashtra',
  'country': 'India',
  'workMode': 'ONSITE',
  'employmentType': 'FULL_TIME',
  'salaryVisible': false,
  'publishedAt': '2026-11-30T08:00:00.000Z',
  'applyMethod': 'ON_PLATFORM',
  'skills': ['HVAC'],
  'company': {'id': 'c1', 'name': 'Northgate Campus', 'logoUrl': null, 'verificationLevel': 'VERIFIED'},
};

void main() {
  setUpAll(loadAppFonts);

  group("state-1: a group's card after its post was read by its slug", () {
    /// The reader's own post `p` as the group's list sends it: the newest comment previewed, its impressions and the
    /// reader's instant repost, which `GET /forum/threads/:slug` never sends.
    FeedPost listed() => _forum.post(
      timelineCard(
        'p',
        author: member(_me, 'Bhavna Buyer'),
        extra: {
          'timeline': null,
          'group': _place,
          'latestReply': {
            'id': 'c1',
            'author': member('u-c', 'Com Menter'),
            'excerpt': 'The newest comment.',
            'createdAt': '2026-12-03T05:00:00.000Z',
          },
          'myRepostId': 'r1',
          'impressions': 7,
        },
      ).cast<String, dynamic>(),
    );

    /// `p` as its own page sends it (`toForumThread`): the words whole, no list facts.
    Map<String, Object?> thread() => {
      ...timelineCard('p', author: member(_me, 'Bhavna Buyer')),
      'group': _place,
      'bodyHtml': '<p>A post of a few words.</p>',
      'canEdit': true,
    }..removeWhere((key, _) => const {'latestReply', 'myRepostId', 'impressions', 'timeline'}.contains(key));

    /// The group's card of `p` on a page of its own, the timeline's controller holding the group's copy. Pumped again,
    /// it is drawn again, as any later change on the page draws it.
    Future<(FakeApi, TimelineController, Future<void> Function())> pumpCard(WidgetTester tester) async {
      useLinkedInPhone(tester);
      final api = FakeApi({
        ...groupsQuietRoutes(),
        'GET /forum/threads/slug-p': (_) => thread(),
        'PATCH /forum/threads/p': (_) => {
          ...thread(),
          'postHtml': '<p>Edited words.</p>',
          'bodyHtml': '<p>Edited words.</p>',
          // An edit's answer carries none of the reader's own state (`toForumThread(row, {canEdit: true})`).
          'myReaction': null,
          'saved': false,
        },
      });
      final timeline = TimelineController(groupsTimelineOn(api), timers: HandTimers(), seen: SeenPosts());
      addTearDown(timeline.dispose);
      final post = listed();
      timeline.adopt([post]);
      Future<void> draw() async {
        await tester.pumpWidget(
          MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: buildAppTheme(),
            home: Scaffold(
              body: TimelineScope(
                controller: timeline,
                nav: NavSpy().nav,
                observeLifecycle: false,
                child: GroupCardContext(
                  groupId: 'g1',
                  slug: 'group-1',
                  member: true,
                  manager: false,
                  privateGroup: false,
                  isAdminAuthor: (_) => false,
                  child: ListView(
                    children: [LiPostCard(post: post, look: PostCardLook.group)],
                  ),
                ),
              ),
            ),
          ),
        );
        await _settle(tester);
      }

      await draw();
      expect(_key('li-impressions:p'), findsOneWidget);
      expect(find.byType(GroupCommentPreview), findsOneWidget);
      return (api, timeline, draw);
    }

    /// "Edit post" from the card's ⋮: the post box, which first reads the post whole.
    Future<void> openEdit(WidgetTester tester, FakeApi api) async {
      await tester.tap(_key('li-more:p'));
      await tester.pumpAndSettle();
      await tester.tap(_key('menu:edit'));
      await _settle(tester);
      expect(find.byType(PostComposerScreen), findsOneWidget);
      expect(api.count('GET /forum/threads/slug-p'), 1, reason: "the composer's whole read");
    }

    void expectListFacts(TimelineController timeline, {required String why}) {
      expect(_key('li-impressions:p'), findsOneWidget, reason: '$why: "7 impressions" under the reader\'s own post');
      expect(find.text('7 impressions'), findsOneWidget, reason: why);
      expect(find.byType(GroupCommentPreview), findsOneWidget, reason: '$why: the newest comment, previewed');
      expect(find.text('The newest comment.'), findsOneWidget, reason: why);
      expect(timeline.postById('p')?.myRepostId, 'r1', reason: '$why: the repost sheet offers "Undo repost"');
    }

    testWidgets('"Edit post" read it whole and was closed: drawn again, the card keeps them', (tester) async {
      final (api, timeline, draw) = await pumpCard(tester);
      await openEdit(tester, api);
      await tester.tap(_key('composer-close'));
      await _settle(tester);
      expect(find.byType(PostComposerScreen), findsNothing);
      await draw();
      expectListFacts(timeline, why: 'after the cancel');
    });

    testWidgets('"Edit post" saved: the card shows the new words and keeps them', (tester) async {
      final (api, timeline, _) = await pumpCard(tester);
      await openEdit(tester, api);
      await tester.enterText(_key('composer-field'), 'Edited words.');
      await tester.pumpAndSettle();
      await tester.tap(_key('composer-post'));
      await _settle(tester);
      expect(api.count('PATCH /forum/threads/p'), 1);
      expect(find.byType(PostComposerScreen), findsNothing);
      expect(find.textContaining('Edited words.'), findsOneWidget);
      expectListFacts(timeline, why: 'after the save');
    });
  });

  group('wiring-1: the app\'s search, from Home\'s header and from a group\'s "Search all of ICR"', () {
    tearDown(() {
      SiteRoutes.resolver = null;
      SearchEnvironment.current = null;
      AppActions.openSearch = null;
    });

    /// The signed-in app as `app.dart` builds it: inside the navigator's first page (`_SessionGate`'s `_Home`), the
    /// session's providers (the tabs' controllers, the timeline's, the groups' with the app's own nav), the timeline's
    /// scope and the shell's context under them, which binds the site router and the search's environment; then the
    /// bell's host with the app's search bound under it (`ShellInboxHost`, holding [counts] as the bell's unread
    /// counts), and the shell. Here the shell is one page with Home's header search (`AppActions.openSearch` with the
    /// tab's own context, as `TimelineNav` and `HomeHeader` call it) and a way to a group's search page, opened from the
    /// shell's context as the site router opens a group's pages: pushed on the app's one navigator, so above the
    /// session's providers and the bell's, with only the groups' and the timeline's scopes put back.
    Future<FakeApi> pumpApp(
      WidgetTester tester,
      UnreadCounts counts, {
      Map<String, ApiHandler> routes = const {},
    }) async {
      useLinkedInPhone(tester);
      final api = groupsApi({
        'GET /jobs': (_) => {
          'data': [_job],
          'meta': {'total': 1, 'hasNext': false},
        },
        'GET /forum/threads': (_) => groupsPageJson([
          timelineCard(
            'd1',
            kind: 'DISCUSSION',
            words: 'Chiller plant sequencing for a mixed-use campus.',
            author: member('u-asha', 'Asha Menon'),
            extra: const {'timeline': null},
          ),
        ], limit: 20),
        ...routes,
      });
      final client = groupsClientOn(api);
      final timeline = groupsTimelineController(api);
      final groups = groupsControllerOn(api, timeline: timeline);
      final group = const GroupJson(
        apiBase: 'http://api.test/api/v1',
      ).detail(_offline(groupsMap('group-member-public.json')));
      await tester.pumpWidget(
        // `IcrApp`'s own provider, above the navigator.
        Provider<ApiClient>.value(
          value: client,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: buildAppTheme(),
            home: MultiProvider(
              providers: [
                ChangeNotifierProvider<FeedController>(
                  create: (_) => FeedController(ApiFeedRepository(api: client, viewerId: _me)),
                ),
                ChangeNotifierProvider<GroupsController>.value(value: groups),
                Provider<PostPlaces>.value(value: GroupPostPlaces(groups)),
                Provider<GroupsNav>.value(value: GroupsNav.app()),
                ChangeNotifierProvider<MentorshipController>(
                  create: (_) => MentorshipController(ApiMentorshipRepository(api: client)),
                ),
                ChangeNotifierProvider<JobsController>(create: (_) => JobsController(ApiJobsRepository(api: client))),
                ChangeNotifierProvider<MarketplaceController>(
                  create: (_) => MarketplaceController(ApiMarketplaceRepository(api: client)),
                ),
              ],
              child: TimelineScope(
                controller: timeline,
                nav: TimelineNav.app(),
                observeLifecycle: false,
                child: Builder(
                  builder: (shell) {
                    SiteRoutes.resolver = (uri) => inAppSiteRoute(uri, viewer: _viewer, shell: shell);
                    SearchEnvironment.current = appSearchEnvironment(viewer: _viewer);
                    return ShellInboxHost(
                      api: client,
                      counts: counts,
                      child: Scaffold(
                        body: Builder(
                          builder: (tab) => Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              TextButton(
                                key: const ValueKey('header-search'),
                                onPressed: () => AppActions.openSearch?.call(tab),
                                child: const Text('Search'),
                              ),
                              TextButton(
                                key: const ValueKey('open-group-search'),
                                onPressed: () => shell.read<GroupsNav>().openSearch(shell, group),
                                child: const Text('Search in the group'),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      );
      return api;
    }

    /// [words] typed in the global search, its first answers in (it runs a moment after its words: the debounce).
    Future<void> search(WidgetTester tester, String words) async {
      await tester.enterText(find.byKey(const Key('search.field')), words);
      await tester.pump(const Duration(milliseconds: 350));
      await _settle(tester);
    }

    /// Home's header search pressed, then [words] typed in it.
    Future<void> searchFromHeader(WidgetTester tester, String words) async {
      await tester.tap(_key('header-search'));
      await _settle(tester);
      expect(find.byType(SearchScreen), findsOneWidget);
      await search(tester, words);
    }

    /// A group's search page opened, [words] typed in it and "Search all of ICR" pressed: the global search with them,
    /// its first answers in.
    Future<void> searchAllFromGroup(WidgetTester tester, String words) async {
      await tester.tap(_key('open-group-search'));
      await _settle(tester);
      await tester.enterText(_key('group-search-input'), words);
      await tester.pumpAndSettle();
      await tester.tap(_key('group-search-all'));
      await tester.pumpAndSettle();
      expect(find.byType(SearchScreen), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 350));
      await _settle(tester);
    }

    /// Back from what the search opened, to the search.
    Future<void> back(WidgetTester tester, Finder from) async {
      Navigator.of(tester.element(from)).pop();
      await _settle(tester);
      expect(find.byType(SearchScreen), findsOneWidget);
    }

    /// The search's Notifications place, then (back on the search) its Messages place: each page reads the bell's
    /// unread counts the host holds (`NotificationScope.of` lays them over a pushed page), so reading notices moves the
    /// header's bell and coming back from a thread reads the Messages badge again.
    Future<void> expectPlacesCarryTheBell(WidgetTester tester, UnreadCounts counts) async {
      expect(_key('feature:notifications'), findsOneWidget, reason: 'the words typed find the place');
      await tester.tap(_key('feature:notifications'));
      await _settle(tester);
      expect(tester.takeException(), isNull);
      final notifications = find.byType(NotificationsScreen);
      expect(notifications, findsOneWidget);
      expect(
        Provider.of<UnreadCounts?>(tester.element(notifications), listen: false),
        same(counts),
        reason: "Notifications reads the bell's counts: a notice read there moves the header's bell",
      );
      await back(tester, notifications);

      await search(tester, 'messages');
      await tester.tap(_key('feature:messages'));
      await _settle(tester);
      expect(tester.takeException(), isNull);
      final messages = find.byType(InboxScreen);
      expect(messages, findsOneWidget);
      expect(
        Provider.of<UnreadCounts?>(tester.element(messages), listen: false),
        same(counts),
        reason: "Messages reads the bell's counts: back from a thread, its badge is read again",
      );
    }

    testWidgets("from Home's header search, Notifications and Messages carry the bell's counts", (tester) async {
      final counts = UnreadCounts(_Unread());
      await pumpApp(tester, counts);
      await searchFromHeader(tester, 'notifications');
      await expectPlacesCarryTheBell(tester, counts);
    });

    testWidgets('from a group\'s "Search all of ICR", Notifications and Messages carry the bell\'s counts', (
      tester,
    ) async {
      final counts = UnreadCounts(_Unread());
      await pumpApp(tester, counts);
      await searchAllFromGroup(tester, 'notifications');
      await expectPlacesCarryTheBell(tester, counts);
    });

    testWidgets('it hands the words on; a job, a discussion, Saved jobs and Find mentors open from its results', (
      tester,
    ) async {
      final api = await pumpApp(tester, UnreadCounts(_Unread()));
      await searchAllFromGroup(tester, 'chiller');
      expect(api.last('GET /jobs').query['search'], 'chiller');
      expect(api.last('GET /forum/threads').query['search'], 'chiller');

      await tester.tap(_key('job:j1'));
      await _settle(tester);
      expect(tester.takeException(), isNull);
      expect(find.byType(JobSheetBody), findsOneWidget, reason: "the job's sheet over the search");
      await back(tester, find.byType(JobSheetBody));

      await tester.tap(_key('discussion:d1'));
      await _settle(tester);
      expect(tester.takeException(), isNull);
      expect(find.byType(ThreadScreen), findsOneWidget, reason: "the discussion's page");
      await back(tester, find.byType(ThreadScreen));

      await tester.enterText(find.byKey(const Key('search.field')), 'saved jobs');
      await tester.pump(const Duration(milliseconds: 350));
      await _settle(tester);
      await tester.tap(_key('feature:saved_jobs'));
      await _settle(tester);
      expect(tester.takeException(), isNull);
      expect(find.byType(SavedJobsScreen), findsOneWidget, reason: 'the Saved jobs page');
      await back(tester, find.byType(SavedJobsScreen));

      await tester.enterText(find.byKey(const Key('search.field')), 'find mentors');
      await tester.pump(const Duration(milliseconds: 350));
      await _settle(tester);
      await tester.tap(_key('feature:find_mentors'));
      await _settle(tester);
      expect(tester.takeException(), isNull);
      expect(find.byType(FindMentorsScreen), findsOneWidget, reason: 'the mentors, which read the Mentorship tab\'s');
    });
  });

  group('api-3: the demo keeps what the reader writes in a group (FEED_SOURCE=demo, §3.4)', () {
    const heads = 'facility-heads-bengaluru';

    /// The two samples as `app.dart` makes them in demo mode: the groups' told of what the timeline's writes.
    (DemoTimelineRepository, DemoGroupsRepository) demo() {
      final timeline = DemoTimelineRepository();
      return (timeline, DemoGroupsRepository(timeline: timeline));
    }

    test('a post written in a group leads its list, read again, and its owner pins it', () async {
      final (timeline, groups) = demo();
      final place = (await groups.group(heads)).asPlace;
      final written = await timeline.createPost(
        PostDraft(place: place, bodyHtml: '<p>Chiller rounds moved to 2 a.m.</p>'),
        linkedinPass: true,
      );
      var listed = (await groups.posts(heads)).items;
      expect(listed.first.id, written.id, reason: 'nothing is pinned, so the newest leads');
      expect(listed.first.bodyHtml, '<p>Chiller rounds moved to 2 a.m.</p>');
      expect(listed.first.group?.id, place.id);
      expect(await groups.setPinned(heads, written.id, true), isTrue);
      listed = (await groups.posts(heads)).items;
      expect(listed.first.id, written.id);
      expect(listed.first.groupPinned, isTrue);
      expect(listed.where((p) => p.groupPinned), hasLength(1));
      // Only its own group holds it, and a post to no group stays off every group's list.
      expect((await groups.posts('pune-site-heads')).items.map((p) => p.id), isNot(contains(written.id)));
      final home = await timeline.createPost(const PostDraft(bodyHtml: '<p>On my timeline.</p>'), linkedinPass: true);
      for (final slug in [heads, 'pune-site-heads']) {
        expect((await groups.posts(slug)).items.map((p) => p.id), isNot(contains(home.id)), reason: slug);
      }
    });

    test('an edit of it stays in the list, keeping its pin and its time', () async {
      final (timeline, groups) = demo();
      final place = (await groups.group(heads)).asPlace;
      final written = await timeline.createPost(
        PostDraft(place: place, bodyHtml: '<p>Chiller rounds moved to 2 a.m.</p>'),
        linkedinPass: true,
      );
      await groups.setPinned(heads, written.id, true);
      await timeline.updatePost(
        written.id,
        PostDraft(place: place, bodyHtml: '<p>Chiller rounds moved to 3 a.m.</p>'),
        linkedinPass: true,
      );
      final listed = (await groups.posts(heads)).items.first;
      expect(listed.id, written.id);
      expect(listed.bodyHtml, '<p>Chiller rounds moved to 3 a.m.</p>');
      expect(listed.groupPinned, isTrue);
      expect(listed.createdAt, written.createdAt);
    });

    test('a post scheduled for later is in no group list until its time, so nobody pins it early', () async {
      final (timeline, groups) = demo();
      final place = (await groups.group(heads)).asPlace;
      final scheduled = await timeline.createPost(
        PostDraft(place: place, bodyHtml: '<p>Goes up tomorrow.</p>', scheduledFor: DateTime.utc(2026, 12, 5, 3, 30)),
        linkedinPass: true,
      );
      expect(
        (await groups.posts(heads)).items.map((p) => p.id),
        isNot(contains(scheduled.id)),
        reason: 'as the API lists it: in no list until `publishDue` puts it up',
      );
      await expectLater(groups.setPinned(heads, scheduled.id, true), throwsA(isA<ApiError>()));
      // A post that goes up at once is still listed.
      final up = await timeline.createPost(PostDraft(place: place, bodyHtml: '<p>Up now.</p>'), linkedinPass: true);
      expect((await groups.posts(heads)).items.first.id, up.id);
    });

    test("from a member of a group whose managers review posts, it waits for them and is not listed as up", () async {
      final (timeline, groups) = demo();
      await groups.setRole(heads, DemoTimelineRepository.asha.id, GroupRole.owner);
      await groups.setRole(heads, DemoTimelineRepository.me.id, GroupRole.member);
      final group = await groups.group(heads);
      expect(group.viewer.postsHeld, isTrue);
      final written = await timeline.createPost(
        PostDraft(place: group.asPlace, bodyHtml: '<p>Is anyone on the new BMS?</p>'),
        linkedinPass: true,
      );
      expect((await groups.posts(heads)).items.map((p) => p.id), isNot(contains(written.id)));
    });

    test(
      "wired as `app.dart` wires them, the group page's post box (the timeline's controller) reaches the list",
      () async {
        final timeline = TimelineController(DemoTimelineRepository(), timers: HandTimers(), seen: SeenPosts());
        addTearDown(timeline.dispose);
        final groups = DemoGroupsRepository(timeline: timeline.repository);
        final place = (await groups.group(heads)).asPlace;
        final made = await timeline.createPost(PostDraft(place: place, bodyHtml: '<p>Written on the page.</p>'));
        expect(made.error, isNull);
        // What a pull to refresh (or the re-read after a pin) reads.
        expect((await groups.posts(heads)).items.first.id, made.post!.id);
        expect(await groups.setPinned(heads, made.post!.id, true), isTrue);
      },
    );
  });

  group("api-2: the demo's welcome notes (FEED_SOURCE=demo, §3.4, decision 39)", () {
    const pune = 'pune-site-heads';
    const chiller = 'chiller-plant-operators';

    /// One signed-in session of the demo as `app.dart` makes it: the groups' sample, and the phone's store seeded from
    /// `DemoGroupsRepository.tips`.
    GroupsController session() {
      final api = groupsApi(const {});
      final groups = GroupsController(
        DemoGroupsRepository(),
        timeline: groupsTimelineController(api),
        tips: MemoryGroupTipsStore(DemoGroupsRepository.tips),
      );
      addTearDown(groups.dispose);
      return groups;
    }

    /// The reader leaves [slug] from its page and joins it again: the join's answer.
    Future<GroupJoinAnswer> leaveAndJoin(GroupsController groups, String slug) async {
      await groups.loadGroup(slug);
      final left = await groups.leave(groups.viewOf(slug).group!);
      return groups.join(left.group!);
    }

    test(
      'a later session of the same run (a company switch, signing in again): leaving Pune Site Heads and joining again '
      'never shows its note from two days ago as just received',
      () async {
        expect((await leaveAndJoin(session(), pune)).welcome, isNull, reason: 'the first session');
        // The next session starts a moment later, with a new sample and the phone's store seeded again.
        await Future<void>.delayed(const Duration(milliseconds: 5));
        final again = await leaveAndJoin(session(), pune);
        expect(again.outcome, GroupJoinOutcome.joined);
        expect(again.welcome, isNull, reason: 'the note the phone already holds is not a new one');
      },
    );

    test('re-joining Chiller Plant Operators shows its welcome note again, as the new row of a new join', () async {
      final groups = session();
      await groups.loadGroup(chiller);
      final first = await groups.join(groups.viewOf(chiller).group!);
      expect(first.welcome?.note, DemoGroupsRepository.chillerWelcome);
      await groups.leave(groups.viewOf(chiller).group!);
      final again = await groups.join(groups.viewOf(chiller).group!);
      expect(again.outcome, GroupJoinOutcome.joined);
      expect(again.welcome?.note, DemoGroupsRepository.chillerWelcome, reason: 'the welcome screen opens again');
    });

    test(
      "with the sample's clock fixed, a join's note is stamped from it, a later join's later; Pune's note is the moment "
      "the phone's store holds",
      () async {
        final at = DateTime(2026, 12, 3, 12);
        final demo = DemoGroupsRepository(now: at);
        expect(
          (await demo.welcomeNotice(pune))?.receivedAt,
          DemoGroupsRepository.tips.of(pune).welcome?.receivedAt,
          reason: 'one moment, whichever session reads it',
        );
        await demo.join(chiller);
        final first = (await demo.welcomeNotice(chiller))!.receivedAt;
        await demo.leave(chiller);
        await demo.join(chiller);
        final second = (await demo.welcomeNotice(chiller))!.receivedAt;
        expect(second.isAfter(first), isTrue, reason: "a later join's note is newer");
        for (final stamp in [first, second]) {
          expect(stamp.isBefore(at), isFalse, reason: 'a join happens at the sample\'s now');
          expect(stamp.difference(at), lessThan(const Duration(minutes: 1)), reason: 'never the wall clock');
        }
      },
    );
  });
}
