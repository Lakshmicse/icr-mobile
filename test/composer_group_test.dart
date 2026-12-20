// The post box and where a post goes (GROUPS.md §2.21): a box fixed to a place (a group page's compose button), the
// words a group's "Share in a post" opens it with, and "Post to … Group" in Home's box. Over the real timeline
// controller and the real groups controller (the places and a group's logo), with only the API faked: every
// assertion names the request the box sent.
import 'package:dio/dio.dart' show RequestOptions;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/theme/app_theme.dart';
import 'package:icr_mobile/features/feed/feed_models.dart';
import 'package:icr_mobile/features/groups/data/api_groups_repository.dart';
import 'package:icr_mobile/features/groups/data/post_places.dart';
import 'package:icr_mobile/features/groups/group_tips_store.dart';
import 'package:icr_mobile/features/groups/groups_controller.dart';
import 'package:icr_mobile/features/groups/groups_nav.dart' show GroupsNav;
import 'package:icr_mobile/features/timeline/composer/composer_environment.dart';
import 'package:icr_mobile/features/timeline/composer/composer_sheets.dart' show ComposeSheetRow;
import 'package:icr_mobile/features/timeline/composer/post_composer.dart';
import 'package:icr_mobile/features/timeline/data/timeline_models.dart';
import 'package:icr_mobile/features/timeline/look/li_group_art.dart';
import 'package:icr_mobile/features/timeline/timeline_controller.dart';
import 'package:icr_mobile/features/timeline/timeline_nav.dart';
import 'package:icr_mobile/features/timeline/timeline_scope.dart';
import 'package:provider/provider.dart';

import 'helpers/feed_fixtures.dart';
import 'helpers/fonts.dart';
import 'helpers/groups_harness.dart' show groupDetailJson, groupsFixture;
import 'helpers/li_phone.dart';
import 'helpers/timeline_harness.dart' show HandTimers;

/// The day the tests are written on, on the phone's clock.
final _now = DateTime(2026, 12, 1, 9, 5);

const _me = FeedAuthor(id: timelineViewerId, name: 'Vivek Vendor');

Finder _key(String key) => find.byKey(ValueKey(key));

/// The group a group page's compose button fixes the box to, with its logo (a bundled picture: no network here).
const _pune = FeedGroupRef(
  id: 'g-pune',
  slug: 'pune-site-heads',
  name: 'Pune Site Heads',
  logo: FeedPicture.asset('assets/images/demo/jobs/logo_green.png'),
);

const _chapter = FeedGroupRef(id: 'c-blr', slug: 'bengaluru', name: 'Bengaluru Chapter', kind: FeedGroupKind.chapter);
const _council = FeedGroupRef(
  id: 'k-sus',
  slug: 'sustainability',
  name: 'Sustainability Council',
  kind: FeedGroupKind.council,
);

/// The places of `forum-groups-mine.json` (the buyer: two chapters, eight councils, then two member groups).
const _facilityHeads = 'cmwswohec0001myt0j0l1o8nn';
const _facilityHeadsSlug = 'facility-heads-check-mwswohea';
const _punePreview = 'cmwuf3m0m004smygkpjcy1pc5';
const _chennai = 'cmvkdmj9a0001myzo02ls99ek';

/// What the forum stored for a post the box sent: the card's fields with its words, its audience and its place.
Map<String, Object?> _stored(RequestOptions o, {bool held = false}) {
  final body = (o.data as Map).cast<String, Object?>();
  final html = body['bodyHtml'] as String? ?? '';
  final placeId = body['groupId'] ?? body['chapterId'] ?? body['councilId'];
  final kind = body['groupId'] != null ? 'GROUP' : (body['chapterId'] != null ? 'CHAPTER' : 'COUNCIL');
  return {
    ...timelineCard('new', author: member(timelineViewerId, 'Vivek Vendor'), words: 'x')..remove('timeline'),
    'postHtml': html,
    'bodyHtml': html,
    'audience': body['audience'] ?? 'ANYONE',
    if (placeId != null) 'group': {'kind': kind, 'id': placeId, 'name': 'The place', 'slug': 'the-place'},
    if (held) 'heldForGroup': true,
  };
}

/// The routes a box reads quietly, the post's write, the reader's places and a member group's page (its logo).
Map<String, Handler> _routes() => {
  ...timelineQuietRoutes(),
  'GET /timeline': (_) => timelinePage(const []),
  'GET /forum/me': (_) => {'reputation': 0, 'level': 'NEW', 'requiresApproval': false, 'canModerate': false},
  'POST /forum/threads': (o) => _stored(o),
  'GET /forum/scheduled-posts': (_) => const <Object>[],
  'GET /forum/groups/mine': (_) => groupsFixture('forum-groups-mine.json'),
  'GET /groups/$_facilityHeadsSlug': (_) => groupDetailJson(
    _facilityHeads,
    'Facility Heads Bengaluru',
    slug: _facilityHeadsSlug,
    visibility: 'PRIVATE',
    status: 'ACTIVE',
    role: 'OWNER',
  ),
};

/// A source of places answered by the test: the places, and the logo every member group shows.
class _Places implements PostPlaces {
  _Places(this.places, {this.logo});

  final List<FeedGroupRef> places;
  final FeedPicture? logo;
  final asked = <String>[];

  @override
  Future<List<FeedGroupRef>> load() async => places;

  @override
  Future<FeedPicture?> logoOf(FeedGroupRef place) async {
    asked.add(place.slug);
    return logo;
  }
}

/// An opened box and what it answered.
class _Box {
  _Box(this.api, this.controller);

  final FakeForum api;
  final TimelineController controller;
  FeedPost? result;
  bool closed = false;

  Map<String, Object?> sent() => (api.to('POST', '/forum/threads').last.data as Map).cast();
}

void main() {
  setUpAll(loadAppFonts);
  tearDown(ComposerDrafts.clearAll);

  /// The timeline's scope, the session's places above the opener when [places] (the real groups controller's, or
  /// [fake]), and the box opened from the opener's context with the post box's ways in.
  Future<_Box> open(
    WidgetTester tester, {
    Map<String, Handler> routes = const {},
    bool places = false,
    PostPlaces? fake,
    FeedGroupRef? place,
    String? placeNotice,
    String? initialText,
    FeedPost? repostOf,
    ComposerEnvironment? environment,
  }) async {
    useLinkedInPhone(tester);
    // A box opened again in one test starts from a fresh app (the last box may still be open).
    await tester.pumpWidget(const SizedBox());
    final api = FakeForum({..._routes(), ...routes});
    final controller = TimelineController(timelineRepositoryOn(api), timers: HandTimers(), clock: () => _now);
    addTearDown(controller.dispose);
    // The fake API answers through Dio, which needs real time; a widget test's clock is fake.
    await tester.runAsync(controller.start);
    PostPlaces? source = fake;
    if (places && source == null) {
      final groups = GroupsController(
        ApiGroupsRepository(api: clientOn(api), viewerId: timelineViewerId),
        timeline: controller,
        tips: MemoryGroupTipsStore(),
        clock: () => _now,
      );
      addTearDown(groups.dispose);
      source = GroupPostPlaces(groups);
    }
    final box = _Box(api, controller);
    Widget opener = Builder(
      builder: (context) => Scaffold(
        body: Center(
          child: TextButton(
            key: const ValueKey('open'),
            onPressed: () async {
              box.closed = false;
              box.result = await openPostComposer(
                context,
                repostOf: repostOf,
                place: place,
                placeNotice: placeNotice,
                initialText: initialText,
              );
              box.closed = true;
            },
            child: const Text('open'),
          ),
        ),
      ),
    );
    if (source != null) opener = Provider<PostPlaces>.value(value: source, child: opener);
    await tester.pumpWidget(
      Provider<ComposerEnvironment>.value(
        value: environment ?? ComposerEnvironment(viewer: _me, now: () => _now),
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildAppTheme(),
          home: TimelineScope(controller: controller, nav: TimelineNav.app(), observeLifecycle: false, child: opener),
        ),
      ),
    );
    await tester.tap(_key('open'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
    await tester.pumpAndSettle();
    return box;
  }

  Future<void> type(WidgetTester tester, String words) async {
    await tester.enterText(_key('composer-field'), words);
    await tester.pumpAndSettle();
  }

  Future<void> post(WidgetTester tester) async {
    await tester.tap(_key('composer-post'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
    await tester.pumpAndSettle();
  }

  Future<void> tapKey(WidgetTester tester, String key) async {
    await tester.tap(_key(key));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
    await tester.pumpAndSettle();
  }

  String fieldText(WidgetTester tester) => tester.widget<TextField>(_key('composer-field')).controller!.text;

  Finder inHead(String text) => find.descendant(of: _key('composer-audience'), matching: find.text(text));

  bool selected(WidgetTester tester, String key) => tester.widget<ComposeSheetRow>(_key(key)).selected ?? false;

  // --- the draft's body ----------------------------------------------------------------------------------------------

  group('what the box sends for a place', () {
    test('a place is sent by its kind with the audience Anyone; none leaves the audience chosen; an edit never', () {
      for (final (place, key) in [(_pune, 'groupId'), (_chapter, 'chapterId'), (_council, 'councilId')]) {
        final draft = PostDraft(bodyHtml: '<p>Notes</p>', audience: PostAudience.followers, place: place);
        final json = draft.toCreateJson(linkedinPass: true);
        expect(json[key], place.id, reason: key);
        expect(json['audience'], 'ANYONE', reason: 'a placed post is read by its place');
        for (final other in ['groupId', 'chapterId', 'councilId']) {
          if (other != key) expect(json.containsKey(other), isFalse, reason: '$key alone');
        }
        expect(draft.toUpdateJson(linkedinPass: true).keys, isNot(contains(key)), reason: "a post's place is fixed");
      }
      final timeline = const PostDraft(
        bodyHtml: '<p>Notes</p>',
        audience: PostAudience.followers,
      ).toCreateJson(linkedinPass: true);
      expect(timeline['audience'], 'FOLLOWERS');
      expect(timeline.keys.where((k) => k.endsWith('Id') && k != 'repostOfId'), isEmpty);
      expect(PostDraft.placeKey(FeedGroupKind.group), 'groupId');
    });

    test("drafts are kept per member and place, Home's under the member's id as before", () {
      expect(ComposerDrafts.keyOf('u1'), 'u1');
      expect(ComposerDrafts.keyOf('u1', placeId: 'g1'), 'u1@g1');
      ComposerDrafts.write('u1', const ComposerDraft(text: 'home'));
      ComposerDrafts.write('u1', const ComposerDraft(text: 'group'), placeId: 'g1');
      expect(ComposerDrafts.read('u1')?.text, 'home');
      expect(ComposerDrafts.read('u1', placeId: 'g1')?.text, 'group');
      ComposerDrafts.clear('u1', placeId: 'g1');
      expect(ComposerDrafts.read('u1', placeId: 'g1'), isNull);
      expect(ComposerDrafts.read('u1')?.text, 'home');
    });
  });

  // --- a box fixed to a place ------------------------------------------------------------------------------------------

  group('a box fixed to a place (a group page\'s compose button)', () {
    testWidgets("it names the group, puts the group's logo on the photo, asks the website's question and says how "
        'its posts are treated; its settings offer only who may comment', (tester) async {
      final box = await open(tester, places: true, place: _pune, placeNotice: GroupsNav.heldHint);
      expect(inHead('Pune Site Heads'), findsOneWidget);
      expect(_key('composer-place-badge'), findsOneWidget);
      final photo = tester.getRect(_key('composer-photo'));
      final badge = tester.getRect(_key('composer-place-badge'));
      expect(photo.size, const Size(40, 40));
      expect(badge.width, closeTo(17.9, 0.001));
      expect(badge.height, closeTo(17.9, 0.001));
      expect(badge.right - photo.right, closeTo(2.3, 0.001), reason: 'LI-MEM §9.1: it overhangs 2.3 dp right');
      expect(badge.bottom - photo.bottom, closeTo(3.8, 0.001), reason: 'and 3.8 dp down');
      final art = tester.widget<GroupLogoArt>(
        find.descendant(of: _key('composer-place-badge'), matching: find.byType(GroupLogoArt)),
      );
      expect(art.logo, _pune.logo);
      expect(find.text('What do you want to talk about?'), findsOneWidget);
      expect(find.text('Share your thoughts ...'), findsNothing);
      final notice = tester.widget<Text>(_key('composer-place-notice'));
      expect(notice.data, 'Posts in this group are reviewed by its managers before the group sees them.');
      expect(notice.style!.fontSize, 12);
      expect(notice.style!.color, const Color(0xFF666666));
      expect(tester.getRect(_key('composer-place-notice')).top, greaterThanOrEqualTo(photo.bottom));

      await tapKey(tester, 'composer-settings-open');
      expect(find.text('Who can see your post?'), findsNothing);
      expect(_key('composer-audience:group'), findsNothing);
      expect(find.text('Who can comment?'), findsOneWidget);
      expect(box.api.to('GET', '/forum/groups/mine'), isEmpty, reason: 'a box fixed to a place offers no other');
    });

    testWidgets('posting sends groupId and the audience Anyone; the box says nothing and answers the post', (
      tester,
    ) async {
      final box = await open(tester, places: true, place: _pune);
      await type(tester, 'Shift handover notes for the week.');
      await post(tester);
      final sent = box.sent();
      expect(sent['groupId'], 'g-pune');
      expect(sent['audience'], 'ANYONE');
      expect(sent.containsKey('chapterId'), isFalse);
      expect(sent.containsKey('councilId'), isFalse);
      expect(box.closed, isTrue);
      expect(box.result?.group?.id, 'g-pune', reason: 'the page puts it first in its list');
      expect(_key('composer-done'), findsNothing, reason: 'the group page says where it went');
    });

    testWidgets('a chapter fixes the box too, with no logo on the photo; it sends chapterId', (tester) async {
      final box = await open(tester, places: true, place: _chapter);
      expect(inHead('Bengaluru Chapter'), findsOneWidget);
      expect(_key('composer-place-badge'), findsNothing);
      expect(find.text('What do you want to talk about?'), findsOneWidget);
      await type(tester, 'Chapter meet on Friday.');
      await post(tester);
      expect(box.sent()['chapterId'], 'c-blr');
      expect(box.sent()['audience'], 'ANYONE');
    });

    testWidgets("the draft is kept for the place, apart from Home's, and comes back in that place's box", (
      tester,
    ) async {
      await open(tester, place: _pune);
      await type(tester, 'Draft for Pune');
      await tapKey(tester, 'composer-close');
      expect(find.text('Save this post as a draft?'), findsOneWidget);
      await tapKey(tester, 'composer-save-draft');
      expect(ComposerDrafts.read(timelineViewerId, placeId: 'g-pune')?.text, 'Draft for Pune');
      expect(ComposerDrafts.read(timelineViewerId), isNull, reason: "Home's draft is its own");

      await open(tester, place: _pune);
      expect(fieldText(tester), 'Draft for Pune');
      await open(tester);
      expect(fieldText(tester), isEmpty, reason: "Home's box reads Home's draft");
    });

    testWidgets('a post scheduled there answers nothing (it is in no list until its time) and the box says when', (
      tester,
    ) async {
      final env = ComposerEnvironment(
        viewer: _me,
        now: () => _now,
        pickDate: (context, {required initial, required first, required last}) async => DateTime(2026, 12, 3),
        pickTime: (context, {required initial}) async => const TimeOfDay(hour: 15, minute: 15),
      );
      final box = await open(tester, places: true, place: _pune, environment: env);
      await type(tester, 'Our audit results are out.');
      await tapKey(tester, 'composer-schedule');
      await tapKey(tester, 'composer-schedule-date');
      await tapKey(tester, 'composer-schedule-time');
      await tapKey(tester, 'composer-schedule-confirm');
      await post(tester);
      final sent = box.sent();
      expect(sent['groupId'], 'g-pune');
      expect(sent['scheduledFor'], DateTime(2026, 12, 3, 15, 15).toUtc().toIso8601String());
      expect(box.closed, isTrue);
      expect(box.result, isNull, reason: 'the group page puts nothing in its list');
      expect(find.text('Your post is scheduled for Thu, 3 Dec, 3:15 pm.'), findsOneWidget);
    });
  });

  // --- the words "Share in a post" hands the box ------------------------------------------------------------------

  group('words handed to the box (a group\'s "Share in a post")', () {
    const words = 'Pune Site Heads\nhttps://icr.org.in/groups/pune-site-heads';

    testWidgets('the box opens on them as an ordinary timeline post; no draft is read for them', (tester) async {
      ComposerDrafts.write(timelineViewerId, const ComposerDraft(text: 'An older draft'));
      final box = await open(tester, initialText: words);
      expect(fieldText(tester), words);
      final field = tester.widget<TextField>(_key('composer-field'));
      expect(field.decoration!.hintText, 'Share your thoughts ...', reason: "Home's box, not a group's");
      await post(tester);
      final sent = box.sent();
      expect(sent['bodyHtml'], contains('Pune Site Heads'));
      expect(sent['audience'], 'ANYONE');
      expect(sent.keys.where((k) => k == 'groupId' || k == 'chapterId' || k == 'councilId'), isEmpty);
      expect(ComposerDrafts.read(timelineViewerId)?.text, 'An older draft', reason: 'never touched');
    });

    testWidgets('closing as it opened asks nothing; changed, it asks to discard and keeps no draft', (tester) async {
      ComposerDrafts.write(timelineViewerId, const ComposerDraft(text: 'An older draft'));
      final box = await open(tester, initialText: words);
      await tapKey(tester, 'composer-close');
      expect(box.closed, isTrue);
      expect(_key('composer-leave'), findsNothing);

      final again = await open(tester, initialText: words);
      await type(tester, '$words\nWorth a look.');
      await tapKey(tester, 'composer-close');
      expect(find.text('Discard this post?'), findsOneWidget);
      expect(_key('composer-save-draft'), findsNothing);
      await tapKey(tester, 'composer-discard');
      expect(again.closed, isTrue);
      expect(ComposerDrafts.read(timelineViewerId)?.text, 'An older draft');
    });
  });

  // --- "Post to … Group" in Home's box ------------------------------------------------------------------------------

  group('"Post to … Group" in Home\'s box', () {
    testWidgets("the places are read from the opener's context when the box opens; the Group row shows once there are "
        'some, and not at all with none or with no places in reach', (tester) async {
      final box = await open(tester, places: true);
      expect(box.api.to('GET', '/forum/groups/mine'), hasLength(1), reason: 'read before the push, by the session');
      await tapKey(tester, 'composer-settings-open');
      expect(_key('composer-audience:group'), findsOneWidget);
      expect(find.descendant(of: _key('composer-audience:group'), matching: find.text('Group')), findsOneWidget);
      expect(_key('composer-audience:group-hint'), findsNothing, reason: 'no place chosen yet');
      // Under "Who can see your post?": after Followers, before the line and "Who can comment?".
      final followers = tester.getRect(_key('composer-audience:followers'));
      final row = tester.getRect(_key('composer-audience:group'));
      expect(row.top, closeTo(followers.bottom, 0.01));
      expect(tester.getRect(find.text('Who can comment?')).top, greaterThan(row.bottom));

      await open(tester, places: true, routes: {'GET /forum/groups/mine': (_) => const <Object>[]});
      await tapKey(tester, 'composer-settings-open');
      expect(_key('composer-audience:group'), findsNothing);
      expect(find.text('Who can see your post?'), findsOneWidget);

      await open(tester);
      await tapKey(tester, 'composer-settings-open');
      expect(_key('composer-audience:group'), findsNothing, reason: 'no places in reach (a test, outside the session)');
    });

    testWidgets('a repost goes to no place: no Group row, and the places are not read', (tester) async {
      final original = FeedPost(
        id: 'orig',
        slug: 'slug-orig',
        author: const FeedAuthor(id: 'u9', name: 'Asha Menon'),
        createdAt: _now,
        title: 'Plant room checks',
        body: 'Plant room checks',
        kind: ThreadKind.post,
      );
      final box = await open(tester, places: true, repostOf: original);
      await tapKey(tester, 'composer-settings-open');
      expect(_key('composer-audience:group'), findsNothing);
      expect(box.api.to('GET', '/forum/groups/mine'), isEmpty);
    });

    testWidgets('the panel: a back arrow and "Post to a group"; My groups, My chapters and My councils in that order, '
        "the API's order under each; a private group says who will see the post", (tester) async {
      await open(tester, places: true);
      await tapKey(tester, 'composer-settings-open');
      await tapKey(tester, 'composer-audience:group');
      expect(_key('composer-places'), findsOneWidget);
      expect(find.text('Post to a group'), findsOneWidget);
      expect(_key('composer-places-back'), findsOneWidget);
      final groups = tester.getRect(find.text('My groups')).top;
      final chapters = tester.getRect(find.text('My chapters')).top;
      final councils = tester.getRect(find.text('My councils')).top;
      expect(groups, lessThan(chapters));
      expect(chapters, lessThan(councils));
      double top(String id) => tester.getRect(_key('composer-place:$id')).top;
      expect(top(_facilityHeads), allOf(greaterThan(groups), lessThan(top(_punePreview))));
      expect(top(_punePreview), lessThan(chapters));
      expect(top(_chennai), allOf(greaterThan(chapters), lessThan(councils)));
      expect(
        find.descendant(
          of: _key('composer-place:$_facilityHeads'),
          matching: find.text('Private group: only its members will see it'),
        ),
        findsOneWidget,
      );
      expect(tester.widget<ComposeSheetRow>(_key('composer-place:$_punePreview')).hint, isNull);
      expect(tester.widget<ComposeSheetRow>(_key('composer-place:$_chennai')).hint, isNull);

      await tapKey(tester, 'composer-places-back');
      expect(_key('composer-places'), findsNothing);
      expect(_key('composer-settings'), findsOneWidget);
    });

    testWidgets("choosing a group: the head names it, the photo carries its logo (read from the group's page), the "
        'post goes there with the audience Anyone, and the line says "Posted to the group."', (tester) async {
      final box = await open(tester, places: true);
      await tapKey(tester, 'composer-settings-open');
      await tapKey(tester, 'composer-audience:group');
      await tapKey(tester, 'composer-place:$_facilityHeads');
      expect(_key('composer-settings'), findsOneWidget, reason: 'back on the settings');
      expect(tester.widget<Text>(_key('composer-audience:group-hint')).data, 'Facility Heads Bengaluru');
      for (final key in ['anyone', 'connections', 'followers']) {
        expect(selected(tester, 'composer-audience:$key'), isFalse, reason: 'the group is who sees it');
      }
      await tapKey(tester, 'composer-settings-done');
      expect(inHead('Facility Heads Bengaluru'), findsOneWidget);
      expect(_key('composer-place-badge'), findsOneWidget);
      expect(box.api.to('GET', '/groups/$_facilityHeadsSlug'), hasLength(1), reason: "the logo, from the group's page");
      expect(find.text('Share your thoughts ...'), findsOneWidget, reason: "Home's box keeps its own question");

      await type(tester, 'Night shift checklist attached.');
      await post(tester);
      final sent = box.sent();
      expect(sent['groupId'], _facilityHeads);
      expect(sent['audience'], 'ANYONE');
      expect(box.result?.group?.id, _facilityHeads);
      expect(find.text('Posted to the group.'), findsOneWidget);
    });

    testWidgets("the logo the session's places give is the badge's picture", (tester) async {
      const logo = FeedPicture.asset('assets/images/demo/jobs/logo_bluedot.png');
      final places = _Places(const [
        FeedGroupRef(id: 'g7', slug: 'g7', name: 'Lift Engineers'),
        FeedGroupRef(id: 'c7', slug: 'c7', name: 'Delhi Chapter', kind: FeedGroupKind.chapter),
      ], logo: logo);
      await open(tester, fake: places);
      await tapKey(tester, 'composer-settings-open');
      await tapKey(tester, 'composer-audience:group');
      await tapKey(tester, 'composer-place:g7');
      await tapKey(tester, 'composer-settings-done');
      final art = tester.widget<GroupLogoArt>(
        find.descendant(of: _key('composer-place-badge'), matching: find.byType(GroupLogoArt)),
      );
      expect(art.logo, logo);
      expect(places.asked, ['g7']);
    });

    testWidgets("a post held for the group's managers says so", (tester) async {
      await open(tester, places: true, routes: {'POST /forum/threads': (o) => _stored(o, held: true)});
      await tapKey(tester, 'composer-settings-open');
      await tapKey(tester, 'composer-audience:group');
      await tapKey(tester, 'composer-place:$_facilityHeads');
      await tapKey(tester, 'composer-settings-done');
      await type(tester, 'Waiting for review.');
      await post(tester);
      expect(
        find.text("Your post is waiting for the group's managers. You will be told when it is visible."),
        findsOneWidget,
      );
    });

    testWidgets("a chapter sends chapterId, draws no logo and keeps Home's line", (tester) async {
      final box = await open(tester, places: true);
      await tapKey(tester, 'composer-settings-open');
      await tapKey(tester, 'composer-audience:group');
      await tapKey(tester, 'composer-place:$_chennai');
      await tapKey(tester, 'composer-settings-done');
      expect(inHead('ICR Chennai Chapter'), findsOneWidget);
      expect(_key('composer-place-badge'), findsNothing);
      await type(tester, 'Chennai meet notes.');
      await post(tester);
      expect(box.sent()['chapterId'], _chennai);
      expect(box.sent()['audience'], 'ANYONE');
      expect(find.text('Your post is on the timeline.'), findsOneWidget);
    });

    testWidgets('choosing who may see takes the place back: the timeline again, no logo, no place sent', (
      tester,
    ) async {
      final box = await open(tester, places: true);
      await tapKey(tester, 'composer-settings-open');
      await tapKey(tester, 'composer-audience:group');
      await tapKey(tester, 'composer-place:$_punePreview');
      expect(tester.widget<Text>(_key('composer-audience:group-hint')).data, 'Pune Site Heads (preview)');
      await tapKey(tester, 'composer-audience:followers');
      expect(_key('composer-audience:group-hint'), findsNothing);
      expect(selected(tester, 'composer-audience:followers'), isTrue);
      await tapKey(tester, 'composer-settings-done');
      expect(inHead('Followers'), findsOneWidget);
      expect(_key('composer-place-badge'), findsNothing);
      await type(tester, 'Back to my followers.');
      await post(tester);
      final sent = box.sent();
      expect(sent.keys.where((k) => k == 'groupId' || k == 'chapterId' || k == 'councilId'), isEmpty);
      expect(sent['audience'], 'FOLLOWERS');
      expect(find.text('Your post is on the timeline.'), findsOneWidget);
    });

    testWidgets("Home's draft keeps the place it chose, and the box opens on it again", (tester) async {
      await open(tester, places: true);
      await tapKey(tester, 'composer-settings-open');
      await tapKey(tester, 'composer-audience:group');
      await tapKey(tester, 'composer-place:$_facilityHeads');
      await tapKey(tester, 'composer-settings-done');
      await type(tester, 'For the heads');
      await tapKey(tester, 'composer-close');
      await tapKey(tester, 'composer-save-draft');
      expect(ComposerDrafts.read(timelineViewerId)?.place?.id, _facilityHeads);

      final box = await open(tester, places: true);
      expect(fieldText(tester), 'For the heads');
      expect(inHead('Facility Heads Bengaluru'), findsOneWidget);
      expect(_key('composer-place-badge'), findsOneWidget);
      await post(tester);
      expect(box.sent()['groupId'], _facilityHeads);
    });
  });
}
