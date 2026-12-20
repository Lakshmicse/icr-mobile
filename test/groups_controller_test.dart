// GROUPS.md §4.1: the session's GroupsController over the real repository on a fake API. The Groups page's lists
// (My groups split from Requested and paged, invitations, Discover's search with late answers dropped and its next
// page, suggestions kept five minutes), one group's page (read fresh, not found, glance, faces), the memberships (join
// with the welcome note read once, leave, the bell, a pin adopted by the timeline), the welcome card's 14 days and the
// tips closed, create/edit/delete, every manage action and its quiet re-read, the post box's places, and GroupEvents
// both ways.
import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/util/screen_trail.dart' show SitePlace;
import 'package:icr_mobile/features/feed/feed_models.dart';
import 'package:icr_mobile/features/feed/forum_json.dart';
import 'package:icr_mobile/features/groups/data/group_json.dart';
import 'package:icr_mobile/features/groups/data/group_models.dart';
import 'package:icr_mobile/features/groups/data/post_places.dart';
import 'package:icr_mobile/features/groups/group_events.dart';
import 'package:icr_mobile/features/groups/group_tips_store.dart';
import 'package:icr_mobile/features/groups/groups_controller.dart';
import 'package:icr_mobile/features/groups/groups_nav.dart';
import 'package:icr_mobile/features/groups/groups_scope.dart';
import 'package:icr_mobile/features/timeline/card/group_card_context.dart';
import 'package:icr_mobile/features/timeline/card/li_post_card.dart' show LiPostCard, PostCardLook;
import 'package:icr_mobile/features/timeline/data/timeline_models.dart' show GroupJoinState, GroupSuggestion;
import 'package:icr_mobile/features/timeline/timeline_controller.dart';
import 'package:icr_mobile/features/timeline/timeline_nav.dart';
import 'package:provider/provider.dart';

import 'helpers/account_harness.dart';
import 'helpers/groups_harness.dart';
import 'helpers/paged_rows.dart';

const _fh = facilityHeadsSlug;
const _json = GroupJson(apiBase: 'http://api.test/api/v1');

/// Facility Heads as its owner, with [patch] laid over it.
Map<String, dynamic> _ownerPage([Map<String, Object?> patch = const {}]) => {
  ...groupsMap('group-owner-private.json'),
  ...patch,
};

void main() {
  late DateTime now;
  late List<GroupStandingChange> events;
  late StreamSubscription<GroupStandingChange> listening;

  setUp(() {
    now = DateTime.utc(2026, 12, 3, 8);
    events = [];
    listening = GroupEvents.stream.listen(events.add);
  });

  tearDown(() => listening.cancel());

  /// A controller over [api] as [viewerId], on the test's clock.
  GroupsController controllerOn(FakeApi api, {String viewerId = groupsViewerId, GroupTipsStore? tips}) {
    final timeline = groupsTimelineController(api, viewerId: viewerId);
    return groupsControllerOn(api, timeline: timeline, viewerId: viewerId, tips: tips, clock: () => now);
  }

  group('the Groups page', () {
    test('My groups and Requested come from one read, page after page; kept until a refresh', () async {
      final api = groupsApi({
        'GET /groups/mine': (call) {
          final mine = (groupsMap('groups-mine.json')['data'] as List);
          return call.query['page'] == 1
              ? groupsPageJson([mine[0]], limit: 100, total: 2, hasNext: true)
              : groupsPageJson([mine[1]], page: 2, limit: 100, total: 2, hasNext: false);
        },
      });
      final groups = controllerOn(api);
      final reading = groups.loadMine();
      expect(groups.mineLoading, isTrue);
      expect(groups.mineLoaded, isFalse);
      await reading;
      expect(
        [for (final c in api.where('GET /groups/mine')) c.query],
        [
          {'page': 1, 'limit': 100},
          {'page': 2, 'limit': 100},
        ],
      );
      expect([for (final g in groups.mine) g.slug], [_fh]);
      expect([for (final g in groups.requested) g.slug], [puneSlug]);
      expect(groups.mineLoaded, isTrue);
      expect(groups.mineLoading, isFalse);
      await groups.loadMine();
      expect(api.count('GET /groups/mine'), 2);
      await groups.loadMine(refresh: true);
      expect(api.count('GET /groups/mine'), 4);
    });

    test("a failed first read is the API's sentence", () async {
      final api = groupsApi({'GET /groups/mine': (_) => ApiReply.refusal(500, 'The server is busy.')});
      final groups = controllerOn(api);
      await groups.loadMine();
      expect(groups.mineError, 'The server is busy.');
      expect(groups.mineLoaded, isFalse);
    });

    test('invitations, and the one for a group', () async {
      final api = groupsApi({'GET /groups/invitations': (_) => groupsWritten('invitations-two.json')});
      final groups = controllerOn(api);
      await groups.loadInvitations();
      expect(groups.invitationsLoaded, isTrue);
      expect(groups.invitations, hasLength(2));
      expect(groups.invitationFor(puneSlug)?.needsApproval, isTrue);
      expect(groups.invitationFor('nope'), isNull);
      await groups.loadInvitations();
      expect(api.count('GET /groups/invitations'), 1);
    });

    test("Discover: an older search's answer is dropped; the next page; a failed page waits 10 s", () async {
      final first = Completer<void>();
      var failNext = false;
      final api = groupsApi({
        'GET /groups': (call) async {
          if (call.query['search'] == 'old') await first.future;
          if (call.query['page'] == 2) {
            if (failNext) return ApiReply.refusal(500, 'Busy.');
            return groupsPageJson([groupCardJson('g3', 'Third')], page: 2, limit: 12, total: 3, hasNext: false);
          }
          final words = call.query['search'] as String? ?? '';
          return groupsPageJson(
            [groupCardJson('g1', 'First $words'), groupCardJson('g2', 'Second')],
            limit: 12,
            total: 3,
            hasNext: true,
          );
        },
      });
      final groups = controllerOn(api);
      final old = groups.searchDirectory('old');
      final fresh = groups.searchDirectory('new');
      await fresh;
      first.complete();
      await old;
      expect(groups.discoverSearch, 'new');
      expect(groups.discover.first.name, 'First new');
      expect(groups.discoverTotal, 3);
      expect(groups.discoverHasMore, isTrue);
      expect(groups.discoverLoaded, isTrue);
      failNext = true;
      await groups.loadMoreDirectory();
      expect(groups.discover, hasLength(2));
      await groups.loadMoreDirectory();
      expect(api.where('GET /groups').where((c) => c.query['page'] == 2), hasLength(1));
      now = now.add(const Duration(seconds: 11));
      failNext = false;
      await groups.loadMoreDirectory();
      expect([for (final g in groups.discover) g.slug], ['slug-g1', 'slug-g2', 'slug-g3']);
      expect(api.last('GET /groups').query, {'page': 2, 'limit': 12, 'search': 'new'});
      expect(groups.discoverHasMore, isFalse);
    });

    group('Discover after a group was taken out (the review\'s api-1)', () {
      /// [count] groups, as the directory lists them now (`GET /groups` pages them by offset).
      PagedRows directoryOf(int count) =>
          PagedRows([for (var i = 1; i <= count; i++) groupCardJson('g$i', 'Group $i')]);

      /// What `GET /groups/<slug>` answers once [slug] is deleted: the not-found refusal (it leaves every list).
      ApiReply gone(PagedRows server, String id) {
        server.remove(id);
        return ApiReply.refusal(404, 'Group not found', code: 'GROUP.NOT_FOUND');
      }

      /// Reads the next pages while more follow (at most [pages]).
      Future<void> readOn(GroupsController groups, {int pages = 5}) async {
        for (var i = 0; i < pages && groups.discoverHasMore; i++) {
          await groups.loadMoreDirectory();
        }
      }

      List<String> slugs(GroupsController groups) => [for (final g in groups.discover) g.slug];
      List<String> expected(int count, {required int without}) => [
        for (var i = 1; i <= count; i++)
          if (i != without) 'slug-g$i',
      ];

      test('the next page starts at the first group not read: none skipped, none twice', () async {
        // The API pages the directory by offset over the groups listed now, so a group deleted (or no longer found by
        // the reader) moved every later one up a place.
        final server = directoryOf(26);
        final api = groupsApi({'GET /groups': server.page, 'GET /groups/slug-g3': (_) => gone(server, 'g3')});
        final groups = controllerOn(api);
        await groups.searchDirectory('');
        expect(slugs(groups), hasLength(12));
        await groups.loadGroup('slug-g3');
        expect(slugs(groups), isNot(contains('slug-g3')));
        await readOn(groups);
        expect(slugs(groups), expected(26, without: 3));
        expect(groups.discoverTotal, 25);
      });

      test('a next page on its way when a group is taken out is set aside and asked again', () async {
        final server = directoryOf(20);
        Completer<void>? gate;
        final api = groupsApi({
          'GET /groups': (call) async {
            final waiting = gate;
            if (waiting != null && call.query['page'] != 1) await waiting.future;
            return server.page(call);
          },
          'GET /groups/slug-g5': (_) => gone(server, 'g5'),
        });
        final groups = controllerOn(api);
        await groups.searchDirectory('');
        gate = Completer<void>();
        final more = groups.loadMoreDirectory();
        await settleGroupsAsync();
        await groups.loadGroup('slug-g5');
        gate.complete();
        gate = null;
        await more;
        expect(groups.discoverLoadingMore, isFalse);
        await readOn(groups);
        expect(slugs(groups), expected(20, without: 5));
      });

      test('a group taken out while page 1 was on its way is left out of it', () async {
        final server = directoryOf(14);
        Completer<void>? gate;
        final api = groupsApi({
          'GET /groups': (call) async {
            // What the directory held when the read was served: the answer only arrives later.
            final answer = server.page(call);
            final waiting = gate;
            if (waiting != null) await waiting.future;
            return answer;
          },
          'GET /groups/slug-g2': (_) => gone(server, 'g2'),
        });
        final groups = controllerOn(api);
        gate = Completer<void>();
        final reading = groups.searchDirectory('');
        await settleGroupsAsync();
        await groups.loadGroup('slug-g2');
        gate.complete();
        gate = null;
        await reading;
        expect(slugs(groups), isNot(contains('slug-g2')));
        expect(groups.discoverTotal, 13);
        await readOn(groups);
        expect(slugs(groups), expected(14, without: 2));
      });
    });

    test('suggestions: kept five minutes; up to five without the group in view', () async {
      final api = groupsApi({
        'GET /groups/suggestions': (_) => [
          for (var i = 1; i <= 6; i++)
            {
              ...groupCardJson('s$i', 'Suggested $i'),
              'score': 10,
              'reason': {'signal': 'POPULAR'},
            },
        ],
      });
      final groups = controllerOn(api);
      await groups.loadSuggestions();
      expect(api.last('GET /groups/suggestions').query, {'limit': 6});
      expect(
        [for (final s in groups.suggestionsExcept('slug-s2')) s.slug],
        ['slug-s1', 'slug-s3', 'slug-s4', 'slug-s5', 'slug-s6'],
      );
      expect(groups.suggestionsExcept('nope'), hasLength(5));
      await groups.loadSuggestions();
      expect(api.count('GET /groups/suggestions'), 1);
      now = now.add(const Duration(minutes: 6));
      await groups.loadSuggestions();
      expect(api.count('GET /groups/suggestions'), 2);
    });
  });

  group('one group', () {
    test('the seed draws until the page is read; the read is kept and every card of it follows', () async {
      final api = groupsApi({
        'GET /groups/$_fh': (_) => _ownerPage({'memberCount': 6}),
        'GET /groups': (_) => groupsFixture('groups-directory-member.json'),
      });
      final groups = controllerOn(api);
      await groups.searchDirectory('');
      final card = groups.discover.firstWhere((g) => g.slug == _fh);
      groups.seed(card);
      expect(groups.viewOf(_fh).shown?.name, 'Facility Heads Bengaluru');
      expect(groups.viewOf(_fh).group, isNull);
      final reading = groups.loadGroup(_fh);
      expect(groups.viewOf(_fh).loading, isTrue);
      await reading;
      final view = groups.viewOf(_fh);
      expect(view.loading, isFalse);
      expect(view.group?.viewer.canAdminister, isTrue);
      expect(view.shown, same(view.group));
      expect(groups.discover.firstWhere((g) => g.slug == _fh).memberCount, 6);
      // Every open reads it again (decision 30).
      await groups.loadGroup(_fh);
      expect(api.count('GET /groups/$_fh'), 2);
    });

    test('not found: the not-found state, and the group leaves every list', () async {
      final api = groupsApi({
        'GET /groups/mine': (_) => groupsFixture('groups-mine.json'),
        'GET /groups/invitations': (_) => groupsWritten('invitations-two.json'),
        'GET /groups': (_) => groupsFixture('groups-directory-member.json'),
        'GET /groups/$_fh': (_) => ApiReply(404, groupsFixture('group-not-found-404.json')),
      });
      final groups = controllerOn(api);
      await Future.wait([groups.loadMine(), groups.loadInvitations(), groups.searchDirectory('')]);
      expect(groups.mine.map((g) => g.slug), contains(_fh));
      await groups.loadGroup(_fh);
      expect(groups.viewOf(_fh).notFound, isTrue);
      expect(groups.viewOf(_fh).group, isNull);
      expect(groups.mine.map((g) => g.slug), isNot(contains(_fh)));
      expect(groups.discover.map((g) => g.slug), isNot(contains(_fh)));
      expect(groups.invitationFor(_fh), isNull);
    });

    test("another failure is the API's sentence; a quiet re-read keeps the page", () async {
      var fail = false;
      final api = groupsApi({
        'GET /groups/$_fh': (_) => fail ? ApiReply.refusal(500, 'Busy.') : groupsFixture('group-owner-private.json'),
      });
      final groups = controllerOn(api);
      await groups.loadGroup(_fh);
      fail = true;
      await groups.loadGroup(_fh, quietly: true);
      expect(groups.viewOf(_fh).group, isNotNull);
      expect(groups.viewOf(_fh).error, isNull);
      await groups.loadGroup(_fh);
      expect(groups.viewOf(_fh).error, 'Busy.');
    });

    test("a list's card that says another standing than the page held: the page is read again quietly", () async {
      // A manager let the reader in on the website (or turned the request down, removed them, invited them): the
      // page the session holds is old, the lists' cards are not. Each list read settles it with the server.
      const ai = 'ai-development-group-61d439';
      Map<String, Object?> aiPage({String? status}) => groupDetailJson(
        'g-ai',
        'AI Development Group',
        slug: ai,
        role: status == 'ACTIVE' ? 'MEMBER' : null,
        status: status,
        viewer: status == 'ACTIVE' ? groupMemberViewerJson() : groupViewerJson(status: status, canReadPosts: true),
      );
      Map<String, Object?> aiCard({String? status}) =>
          groupCardJson('g-ai', 'AI Development Group', slug: ai, status: status);
      final pages = <String, Object? Function()>{
        _fh: () => groupsFixture('group-requested-private.json'),
        puneSlug: () => groupsFixture('group-outsider-public.json'),
        ai: () => aiPage(status: 'ACTIVE'),
      };
      String? discoverAi;
      final api = groupsApi({
        for (final slug in [_fh, puneSlug, ai]) 'GET /groups/$slug': (_) => pages[slug]!(),
        'GET /groups/mine': (_) => groupsPageJson([
          for (final g in groupsMap('groups-mine.json')['data'] as List)
            if ((g as Map)['slug'] == _fh) g,
        ], limit: 100),
        'GET /groups/invitations': (_) => [
          invitationJson(groupCardJson('g-pune', 'Pune Site Heads (preview)', slug: puneSlug)),
        ],
        'GET /groups/suggestions': (_) => [
          {...aiCard(), 'score': 1, 'reason': <String, Object?>{}},
        ],
        'GET /groups': (call) => call.query['page'] == 2
            ? groupsPageJson([aiCard(status: discoverAi)], page: 2, limit: 12, total: 2)
            : groupsPageJson([groupCardJson('g1', 'Other')], limit: 12, total: 2, hasNext: true),
      });
      final groups = controllerOn(api);
      await Future.wait([
        for (final slug in [_fh, puneSlug, ai]) groups.loadGroup(slug),
      ]);
      expect(groups.viewOf(_fh).group?.viewerStatus, GroupStanding.requested);
      // The server moved on: Facility Heads let the reader in, Pune invited them, AI removed them.
      pages[_fh] = () => groupsFixture('group-member-private-postsheld.json');
      pages[puneSlug] = () => {
        ...groupsMap('group-outsider-public.json'),
        'viewerStatus': 'INVITED',
        'viewer': groupViewerJson(status: 'INVITED', canReadPosts: true),
      };
      pages[ai] = () => aiPage();
      // My groups says Facility Heads is the reader's.
      await groups.loadMine();
      await settleGroupsAsync();
      expect(api.count('GET /groups/$_fh'), 2);
      expect(groups.viewOf(_fh).group?.viewerStatus, GroupStanding.active);
      // The invitations say Pune invited them.
      await groups.loadInvitations();
      await settleGroupsAsync();
      expect(api.count('GET /groups/$puneSlug'), 2);
      expect(groups.viewOf(puneSlug).group?.viewerStatus, GroupStanding.invited);
      // The suggestions say AI has no place for them.
      await groups.loadSuggestions();
      await settleGroupsAsync();
      expect(api.count('GET /groups/$ai'), 2);
      expect(groups.viewOf(ai).group?.viewerStatus, isNull);
      // Discover's next page says AI invited them since.
      discoverAi = 'INVITED';
      pages[ai] = () => aiPage(status: 'INVITED');
      await groups.searchDirectory('');
      await groups.loadMoreDirectory();
      await settleGroupsAsync();
      expect(api.count('GET /groups/$ai'), 3);
      expect(groups.viewOf(ai).group?.viewerStatus, GroupStanding.invited);
      // Settled: the pages and the cards agree, and reading the lists again reads no page.
      await Future.wait([groups.loadMine(refresh: true), groups.loadInvitations(refresh: true)]);
      await groups.searchDirectory('');
      await groups.loadMoreDirectory();
      await settleGroupsAsync();
      expect(api.count('GET /groups/$_fh'), 2);
      expect(api.count('GET /groups/$puneSlug'), 2);
      expect(api.count('GET /groups/$ai'), 3);
    });

    test('a list and a page that keep disagreeing are read once per standing, never in a loop', () async {
      // An inconsistent server: the lists say the reader is in, the page says the request still waits.
      final api = groupsApi({
        'GET /groups/$puneSlug': (_) => groupsFixture('group-requested-public.json'),
        'GET /groups/mine': (_) => groupsPageJson([
          groupCardJson('g-pune', 'Pune Site Heads (preview)', slug: puneSlug, role: 'MEMBER', status: 'ACTIVE'),
        ], limit: 100),
        'GET /groups': (_) => groupsPageJson([
          groupCardJson('g-pune', 'Pune Site Heads (preview)', slug: puneSlug, role: 'MEMBER', status: 'ACTIVE'),
        ], limit: 12),
        'POST /groups/$puneSlug/leave': (_) => groupsWritten('leave.json'),
        'POST /groups/$puneSlug/join': (_) => groupsWritten('join-requested.json'),
      });
      final groups = controllerOn(api);
      await groups.loadGroup(puneSlug);
      await groups.loadMine();
      await settleGroupsAsync();
      expect(api.count('GET /groups/$puneSlug'), 2);
      for (var i = 0; i < 3; i++) {
        await groups.searchDirectory('');
        await groups.loadMine(refresh: true);
        await settleGroupsAsync();
      }
      expect(api.count('GET /groups/$puneSlug'), 2, reason: 'the same standing is settled once');
      expect(groups.viewOf(puneSlug).group?.viewerStatus, GroupStanding.requested, reason: "the page's word");
      // The reader's own next change forgets what was settled: a card that still disagrees after it is read again,
      // once.
      final before = api.count('GET /groups/$puneSlug');
      await groups.join(_json.summary(groupsMap('group-outsider-public.json')));
      await settleGroupsAsync();
      expect(api.count('GET /groups/$puneSlug'), before + 1);
      await groups.searchDirectory('');
      await settleGroupsAsync();
      expect(api.count('GET /groups/$puneSlug'), before + 1);
    });

    test('a read of the page that failed is asked again by the next list read', () async {
      // A manager let the reader in on the website; the read of the page that My groups' card set off fails (a 500, a
      // timeout). One failure must not leave the old standing (and its Withdraw, which would leave) for the session.
      var fail = false;
      var page = 'group-requested-public.json';
      final api = groupsApi({
        'GET /groups/$puneSlug': (_) => fail ? ApiReply.refusal(500, 'Busy.') : groupsFixture(page),
        'GET /groups/mine': (_) => groupsPageJson([
          groupCardJson('g-pune', 'Pune Site Heads (preview)', slug: puneSlug, role: 'MEMBER', status: 'ACTIVE'),
        ], limit: 100),
      });
      final groups = controllerOn(api);
      await groups.loadGroup(puneSlug);
      page = 'group-member-public.json';
      fail = true;
      await groups.loadMine();
      await settleGroupsAsync();
      expect(api.count('GET /groups/$puneSlug'), 2);
      expect(groups.viewOf(puneSlug).group?.viewerStatus, GroupStanding.requested, reason: 'the page held is kept');
      expect(groups.viewOf(puneSlug).error, isNull);
      fail = false;
      await groups.loadMine(refresh: true);
      await settleGroupsAsync();
      expect(api.count('GET /groups/$puneSlug'), 3, reason: 'asked again');
      expect(groups.viewOf(puneSlug).group?.viewerStatus, GroupStanding.active);
      await groups.loadMine(refresh: true);
      await settleGroupsAsync();
      expect(api.count('GET /groups/$puneSlug'), 3, reason: 'the card and the page agree: nothing read');
    });

    test('a standing others change, change back and change again is read each time it changes', () async {
      // Invited, the invitation taken back, invited again, all by others: each list read that brings a standing the
      // page held does not give has the page read once more; a card that agrees with it never reads.
      var invited = false;
      Map<String, Object?> page() => {
        ...groupsMap('group-outsider-public.json'),
        if (invited) ...{'viewerStatus': 'INVITED', 'viewer': groupViewerJson(status: 'INVITED', canReadPosts: true)},
      };
      Map<String, Object?> card() =>
          groupCardJson('g-pune', 'Pune Site Heads (preview)', slug: puneSlug, status: invited ? 'INVITED' : null);
      final api = groupsApi({
        'GET /groups/$puneSlug': (_) => page(),
        'GET /groups/invitations': (_) => [if (invited) invitationJson(card())],
        'GET /groups': (_) => groupsPageJson([card()], limit: 12),
      });
      final groups = controllerOn(api);
      await groups.loadGroup(puneSlug);
      Future<GroupStanding?> readLists() async {
        await groups.loadInvitations(refresh: true);
        await groups.searchDirectory('');
        await settleGroupsAsync();
        return groups.viewOf(puneSlug).group?.viewerStatus;
      }

      invited = true;
      expect(await readLists(), GroupStanding.invited);
      expect(api.count('GET /groups/$puneSlug'), 2);
      invited = false;
      expect(await readLists(), isNull);
      expect(api.count('GET /groups/$puneSlug'), 3);
      invited = true;
      expect(await readLists(), GroupStanding.invited, reason: 'invited again: read again');
      expect(api.count('GET /groups/$puneSlug'), 4);
      expect(await readLists(), GroupStanding.invited);
      expect(api.count('GET /groups/$puneSlug'), 4, reason: 'the cards agree with the page: nothing read');
    });

    test('a standing asked about before is asked again once the page held was read again since', () async {
      // The invitation (the page read once for it), taken back (the page's own read says so), sent again: the card gives
      // the standing asked about before, but the page held is no longer the one that read kept.
      var invited = false;
      final api = groupsApi({
        'GET /groups/$puneSlug': (_) => {
          ...groupsMap('group-outsider-public.json'),
          if (invited) ...{'viewerStatus': 'INVITED', 'viewer': groupViewerJson(status: 'INVITED', canReadPosts: true)},
        },
        'GET /groups/invitations': (_) => [
          if (invited)
            invitationJson(groupCardJson('g-pune', 'Pune Site Heads (preview)', slug: puneSlug, status: 'INVITED')),
        ],
      });
      final groups = controllerOn(api);
      await groups.loadGroup(puneSlug);
      invited = true;
      await groups.loadInvitations(refresh: true);
      await settleGroupsAsync();
      expect(api.count('GET /groups/$puneSlug'), 2);
      invited = false;
      await groups.loadGroup(puneSlug);
      expect(groups.viewOf(puneSlug).group?.viewerStatus, isNull);
      invited = true;
      await groups.loadInvitations(refresh: true);
      await settleGroupsAsync();
      expect(api.count('GET /groups/$puneSlug'), 4);
      expect(groups.viewOf(puneSlug).group?.viewerStatus, GroupStanding.invited);
    });

    test(
      "a page opened from a list's card that disagrees draws the card until it is read; one that agrees keeps it",
      () async {
        final api = groupsApi({'GET /groups/$_fh': (_) => groupsFixture('group-requested-private.json')});
        final groups = controllerOn(api);
        await groups.loadGroup(_fh);
        final requested = groups.viewOf(_fh).group!;
        groups.seed(requested.summary);
        expect(groups.viewOf(_fh).group, same(requested), reason: 'the card agrees: the page stays');
        final member = _json.summary(
          (groupsMap('groups-mine.json')['data'] as List).cast<Map<String, dynamic>>().firstWhere(
            (g) => g['slug'] == _fh,
          ),
        );
        expect(member.viewerStatus, GroupStanding.active);
        groups.seed(member);
        expect(groups.viewOf(_fh).group, isNull, reason: 'its buttons were the old standing');
        expect(groups.viewOf(_fh).shown?.viewerStatus, GroupStanding.active);
      },
    );

    test('the glance (kept five minutes; a 404 is empty) and the faces (three)', () async {
      final api = groupsApi({
        'GET /groups/$_fh/glance': (_) => groupsFixture('glance-outsider-private.json'),
        'GET /groups/gone/glance': (_) => ApiReply.refusal(404, 'Group not found', code: 'GROUP.NOT_FOUND'),
        'GET /groups/$_fh/members': (_) =>
            groupsPageJson((groupsMap('members.json')['data'] as List).take(3).toList(), limit: 3, total: 5),
      });
      final groups = controllerOn(api);
      await groups.loadGlance(_fh);
      await groups.loadGlance(_fh);
      expect(api.count('GET /groups/$_fh/glance'), 1);
      expect(groups.glanceOf(_fh)?.highlights, hasLength(3));
      await groups.loadGlance('gone');
      expect(groups.glanceOf('gone')?.highlights, isEmpty);
      await groups.loadFaces(_fh);
      expect(api.last('GET /groups/$_fh/members').query, {'status': 'ACTIVE', 'page': 1, 'limit': 3});
      expect(groups.facesOf(_fh), hasLength(3));
    });
  });

  group('memberships', () {
    test('join (JOINED): the welcome note is read once and kept; lists, places and Home hear of it', () async {
      final tips = MemoryGroupTipsStore();
      final api = groupsApi({
        'POST /groups/$_fh/join': (_) => groupsWritten('join-joined.json'),
        'GET /notifications': (_) => groupsWritten('notifications-welcome.json'),
        'GET /groups/mine': (_) => groupsFixture('groups-mine.json'),
        'GET /groups/invitations': (_) => groupsWritten('invitations-two.json'),
        'GET /forum/groups/mine': (_) => groupsFixture('forum-groups-mine.json'),
      });
      final groups = controllerOn(api, viewerId: groupsPersonas['companyadmin@icr.test']!, tips: tips);
      await Future.wait([groups.loadMine(), groups.loadInvitations(), groups.places()]);
      final invitation = groups.invitationFor(_fh)!;
      final joining = groups.join(invitation.group);
      expect(groups.busy(_fh), isTrue);
      final answer = await joining;
      expect(groups.busy(_fh), isFalse);
      expect(answer.error, isNull);
      expect(answer.outcome, GroupJoinOutcome.joined);
      expect(answer.group?.viewer.status, GroupStanding.active);
      expect(answer.welcome?.note, startsWith('Welcome to Facility Heads Bengaluru!'));
      expect(api.last('GET /notifications').query, {'page': 1, 'limit': 20});
      expect(groups.viewOf(_fh).group?.memberCount, 6);
      // The invitation is answered, and kept on the phone: the note and that it was looked for.
      expect(groups.invitationFor(_fh), isNull);
      expect(tips.saved.of(_fh).welcome?.note, answer.welcome?.note);
      expect(tips.saved.of(_fh).welcomeChecked, isTrue);
      expect(events.single.slug, _fh);
      expect(events.single.standing, GroupStanding.active);
      expect(events.single.role, GroupRole.member);
      expect(events.single.source, GroupEventSource.groups);
      await settleGroupsAsync();
      // My groups and the invitations are read again quietly; the places are dropped.
      expect(api.count('GET /groups/mine'), 2);
      expect(api.count('GET /groups/invitations'), 2);
      await groups.places();
      expect(api.count('GET /forum/groups/mine'), 2);
    });

    test(
      'a join that finds the note the phone already holds (one who left and came back) brings no new welcome',
      () async {
        // Decision 39: the newest group_welcome row may be last week's, from the first join; the managers may have taken
        // the note away since, or the member's Community notices may be off. Only a note newer than the one kept is new.
        const body = 'Welcome to Facility Heads Bengaluru! Say hello and tell us which campus you look after.';
        final kept = GroupWelcome(note: body, receivedAt: DateTime.utc(2026, 12, 3, 5, 59, 58));
        final tips = MemoryGroupTipsStore(GroupTips(bySlug: {_fh: GroupTipState(welcome: kept, welcomeChecked: true)}));
        var createdAt = '2026-12-03T05:59:58.000Z';
        final api = groupsApi({
          'POST /groups/$_fh/join': (_) => groupsWritten('join-joined.json'),
          'GET /notifications': (_) {
            final page = groupsWritten('notifications-welcome.json')! as Map<String, dynamic>;
            return {
              ...page,
              'data': [
                for (final row in page['data'] as List)
                  {...row as Map, if (row['type'] == 'group_welcome') 'createdAt': createdAt},
              ],
            };
          },
        });
        final groups = controllerOn(api, viewerId: groupsPersonas['companyadmin@icr.test']!, tips: tips);
        final invited = _json.invitation(
          (groupsWritten('invitations-two.json')! as List).first as Map<String, dynamic>,
        );
        final again = await groups.join(invited.group);
        expect(again.outcome, GroupJoinOutcome.joined);
        expect(api.count('GET /notifications'), 1);
        expect(again.welcome, isNull, reason: 'the note held is no welcome just sent');
        expect(tips.saved.of(_fh).welcome?.receivedAt, kept.receivedAt);
        expect(tips.saved.of(_fh).welcome?.note, body);
        // A note the managers sent since this one is.
        createdAt = '2026-12-03T06:00:58.000Z';
        final fresh = await groups.join(invited.group);
        expect(fresh.welcome?.note, body);
        expect(fresh.welcome?.receivedAt, DateTime.utc(2026, 12, 3, 6, 0, 58));
        expect(tips.saved.of(_fh).welcome?.receivedAt, DateTime.utc(2026, 12, 3, 6, 0, 58));
      },
    );

    test(
      "a read of the group on its way when a write answers cannot undo it: join, the bell, the review switch",
      () async {
        const ai = 'ai-development-group-61d439';
        Completer<void>? gate;
        final readNow = <String, Object? Function()>{
          ai: () => groupDetailJson('g-ai', 'AI Development Group', slug: ai),
          puneSlug: () => groupsFixture('group-member-public.json'),
          _fh: () => groupsFixture('group-owner-private.json'),
        };
        final api = groupsApi({
          for (final slug in [ai, puneSlug, _fh])
            'GET /groups/$slug': (_) async {
              final waiting = gate;
              // What the server held when the read was sent: the answer only arrives later.
              final answer = readNow[slug]!();
              if (waiting != null) await waiting.future;
              return answer;
            },
          'GET /groups': (_) => groupsPageJson([groupCardJson('g-ai', 'AI Development Group', slug: ai)], limit: 12),
          'POST /groups/$ai/join': (_) => {
            'outcome': 'JOINED',
            'group': groupDetailJson(
              'g-ai',
              'AI Development Group',
              slug: ai,
              members: 13,
              role: 'MEMBER',
              status: 'ACTIVE',
              viewer: groupMemberViewerJson(),
            ),
          },
          'PUT /groups/$puneSlug/notifications': (_) => groupsWritten('bell-off.json'),
          'PATCH /groups/$_fh': (call) => _ownerPage({'postApproval': call.json['postApproval']}),
        });
        final groups = controllerOn(api, viewerId: groupsPersonas['branchadmin@icr.test']!);
        await Future.wait([
          groups.searchDirectory(''),
          for (final slug in [ai, puneSlug, _fh]) groups.loadGroup(slug),
        ]);

        Future<void> raced(String slug, Future<Object?> Function() write) async {
          gate = Completer<void>();
          final reading = groups.loadGroup(slug, quietly: true);
          await settleGroupsAsync();
          await write();
          gate!.complete();
          gate = null;
          await reading;
          await settleGroupsAsync();
        }

        // Join: the outsider's page read before the join must not turn the reader back into an outsider.
        await raced(ai, () => groups.join(groups.viewOf(ai).group!));
        expect(groups.viewOf(ai).group?.viewerStatus, GroupStanding.active);
        expect(groups.discover.single.viewerStatus, GroupStanding.active);
        // The bell: Off stays off.
        expect(groups.viewOf(puneSlug).group?.viewer.postNotices, isTrue);
        await raced(puneSlug, () => groups.setPostNotices(groups.viewOf(puneSlug).group!, false));
        expect(groups.viewOf(puneSlug).group?.viewer.postNotices, isFalse);
        // "Review new posts": Off stays off.
        expect(groups.viewOf(_fh).group?.postApproval, isTrue);
        await raced(_fh, () => groups.setPostApproval(groups.viewOf(_fh).group!, false));
        expect(groups.viewOf(_fh).group?.postApproval, isFalse);
      },
    );

    test('join (REQUESTED) with a note: no welcome read, and the event says requested', () async {
      final api = groupsApi({'POST /groups/$puneSlug/join': (_) => groupsWritten('join-requested.json')});
      final groups = controllerOn(api);
      final answer = await groups.join(_json.summary(groupsMap('group-outsider-public.json')), note: ' Two sites. ');
      expect(api.last('POST /groups/$puneSlug/join').json, {'note': 'Two sites.'});
      expect(answer.outcome, GroupJoinOutcome.requested);
      expect(answer.welcome, isNull);
      expect(api.count('GET /notifications'), 0);
      expect(events.single.standing, GroupStanding.requested);
      expect(events.single.role, isNull);
    });

    test("a refusal is the API's sentence; GROUP.NOT_FOUND is the not-found state", () async {
      final api = groupsApi({
        'POST /groups/$puneSlug/join': (_) =>
            ApiReply(groupsStatus('written/join-limit-409.json'), groupsWritten('join-limit-409.json')),
        'POST /groups/gone/join': (_) => ApiReply.refusal(404, 'Group not found', code: 'GROUP.NOT_FOUND'),
      });
      final groups = controllerOn(api);
      final limit = await groups.join(_json.summary(groupsMap('group-outsider-public.json')));
      expect(limit.error, 'You belong to 100 groups, the most allowed. Leave one to join another.');
      expect(limit.outcome, isNull);
      final gone = await groups.join(const GroupSummary(id: 'x', slug: 'gone', name: 'Gone'));
      expect(gone.error, 'Group not found');
      expect(groups.viewOf('gone').notFound, isTrue);
      expect(events, isEmpty);
      expect(groups.busy(puneSlug), isFalse);
    });

    test('leave: the row leaves My groups at once; the last owner is refused', () async {
      final api = groupsApi({
        'GET /groups/mine': (_) => groupsFixture('groups-mine.json'),
        'POST /groups/$puneSlug/leave': (_) => groupsWritten('leave.json'),
        'POST /groups/$_fh/leave': (_) =>
            ApiReply(groupsStatus('written/last-owner-409.json'), groupsWritten('last-owner-409.json')),
      });
      final groups = controllerOn(api, viewerId: groupsPersonas['recruiter@icr.test']!);
      await groups.loadMine();
      final requested = groups.requested.single;
      final left = await groups.leave(requested);
      expect(left.error, isNull);
      expect(left.group?.viewer.status, isNull);
      expect(groups.requested, isEmpty);
      expect(groups.viewOf(puneSlug).group?.viewerStatus, isNull);
      expect(events.single.standing, isNull);
      expect(events.single.slug, puneSlug);
      final owner = await groups.leave(groups.mine.single);
      expect(owner.error, startsWith('This group would be left with no owner.'));
      expect(groups.mine, hasLength(1));
    });

    test('the bell: the page follows the answer', () async {
      final api = groupsApi({
        'GET /groups/$_fh': (_) => groupsFixture('group-member-private-postsheld.json'),
        'PUT /groups/$_fh/notifications': (call) =>
            groupsWritten(call.json['posts'] == true ? 'bell-on.json' : 'bell-off.json'),
      });
      final groups = controllerOn(api);
      await groups.loadGroup(_fh);
      final page = groups.viewOf(_fh).group!;
      expect(page.viewer.postNotices, isTrue);
      expect(await groups.setPostNotices(page, false), isNull);
      expect(api.last('PUT /groups/$_fh/notifications').json, {'posts': false});
      expect(groups.viewOf(_fh).group?.viewer.postNotices, isFalse);
      expect(groups.viewOf(_fh).group?.viewer.canPost, isTrue);
    });

    test('a pin: the answer is on every card at once (the timeline adopts it)', () async {
      final api = groupsApi({
        'POST /groups/$puneSlug/posts/cmwuf3mcm005emygkb53mjnw5/pin': (_) => groupsWritten('pin.json'),
        'POST /groups/$puneSlug/posts/missing/pin': (_) =>
            ApiReply(404, {'statusCode': 404, 'message': 'This post is not in this group.'}),
      });
      final groups = controllerOn(api, viewerId: groupsPersonas['vendor@icr.test']!);
      final rows = (groupsMap('forum-threads-group-public-owner.json')['data'] as List).cast<Map<String, dynamic>>();
      final forum = ForumJson(apiBase: 'http://api.test/api/v1', viewerId: groupsPersonas['vendor@icr.test']);
      final poll = forum.post(rows[1]);
      groups.timeline.adopt([poll]);
      final page = _json.detail(groupsMap('group-owner-public.json'));
      expect(await groups.setPinned(page, poll, pinned: true), isNull);
      expect(groups.timeline.postById(poll.id)?.groupPinned, isTrue);
      final missing = poll.copyWith();
      final refused = await groups.setPinned(
        page,
        FeedPost(
          id: 'missing',
          slug: 'missing',
          author: missing.author,
          createdAt: missing.createdAt,
          title: '',
          body: '',
        ),
        pinned: true,
      );
      expect(refused, 'This post is not in this group.');
      expect(groups.lastRefusalCode, isNull);
      expect(groups.viewOf(puneSlug).notFound, isFalse);
    });
  });

  group('the welcome note and the setup tips (decision 39)', () {
    test('the card shows for 14 days after the note came, until it is closed', () async {
      final tips = MemoryGroupTipsStore(
        GroupTips(
          bySlug: {
            _fh: GroupTipState(
              welcome: GroupWelcome(note: 'Hello', receivedAt: DateTime.utc(2026, 11, 25)),
              welcomeChecked: true,
            ),
          },
        ),
      );
      final groups = controllerOn(GroupsTestApi.quiet(), tips: tips);
      await groups.loadTips();
      expect(groups.welcomeOf(_fh)?.note, 'Hello');
      now = DateTime.utc(2026, 12, 9, 1);
      expect(groups.welcomeOf(_fh), isNull);
      now = DateTime.utc(2026, 12, 3);
      await groups.dismissTip(_fh, GroupsController.welcomeTip);
      expect(groups.welcomeOf(_fh), isNull);
      expect(groups.dismissedTips(_fh), {'welcome'});
      expect(tips.saved.of(_fh).dismissed, {'welcome'});
      expect(tips.saved.of(_fh).welcome?.note, 'Hello');
    });

    test('a member looks once per group on the device, found or not; never a manager', () async {
      final tips = MemoryGroupTipsStore();
      final api = groupsApi({'GET /notifications': (_) => groupsPageJson(const [])});
      final groups = controllerOn(api, tips: tips);
      final member = _json.detail(groupsMap('group-member-private-postsheld.json'));
      await groups.checkWelcome(member);
      await groups.checkWelcome(member);
      expect(api.count('GET /notifications'), 1);
      expect(tips.saved.of(_fh).welcomeChecked, isTrue);
      expect(groups.welcomeOf(_fh), isNull);
      await groups.checkWelcome(_json.detail(groupsMap('group-manager-private.json')));
      await groups.checkWelcome(_json.detail(groupsMap('group-outsider-public.json')));
      expect(api.count('GET /notifications'), 1);
      // A note found is kept, and its card shows.
      final found = groupsApi({'GET /notifications': (_) => groupsWritten('notifications-welcome.json')});
      final other = controllerOn(found, tips: MemoryGroupTipsStore());
      now = DateTime.utc(2026, 12, 3, 8);
      await other.checkWelcome(member);
      expect(other.welcomeOf(_fh)?.note, startsWith('Welcome to Facility Heads Bengaluru!'));
    });

    test('setup tips closed are kept per group', () async {
      final tips = MemoryGroupTipsStore();
      final groups = controllerOn(GroupsTestApi.quiet(), tips: tips);
      await groups.dismissTip(_fh, 'cover');
      await groups.dismissTip(_fh, 'rules');
      await groups.dismissTip(_fh, 'rules');
      expect(groups.dismissedTips(_fh), {'cover', 'rules'});
      expect(groups.dismissedTips(puneSlug), isEmpty);
      expect(GroupTips.fromJson(tips.saved.toJson()).of(_fh).dismissed, {'cover', 'rules'});
    });
  });

  group('create, edit, delete', () {
    test('create: the body, the page kept, My groups read again, the event', () async {
      final api = groupsApi({
        'POST /groups': (_) => ApiReply(201, groupsWritten('create.json')),
        'GET /groups/mine': (_) => groupsFixture('groups-mine.json'),
      });
      final groups = controllerOn(api, viewerId: groupsPersonas['companyadmin@icr.test']!);
      await groups.loadMine();
      final made = await groups.create(
        const GroupDraft(name: 'Chennai Facility Leads', description: 'Facility leads.'),
      );
      expect(made.error, isNull);
      expect(made.group?.slug, 'chennai-facility-leads-5d2e9a');
      expect(groups.viewOf('chennai-facility-leads-5d2e9a').group?.viewer.canAdminister, isTrue);
      expect(api.last('POST /groups').json['name'], 'Chennai Facility Leads');
      expect(events.single.standing, GroupStanding.active);
      expect(events.single.role, GroupRole.owner);
      await settleGroupsAsync();
      expect(api.count('GET /groups/mine'), 2);
    });

    test('update: only the changes are sent; the answer replaces the page and the cards', () async {
      final api = groupsApi({
        'GET /groups/$_fh': (_) => groupsFixture('group-owner-private.json'),
        'GET /groups': (_) => groupsFixture('groups-directory-member.json'),
        'PATCH /groups/$_fh': (_) => {...groupsWritten('update.json') as Map<String, dynamic>, 'name': 'Renamed'},
      });
      final groups = controllerOn(api, viewerId: groupsPersonas['branchadmin@icr.test']!);
      await Future.wait([groups.loadGroup(_fh), groups.searchDirectory('')]);
      final page = groups.viewOf(_fh).group!;
      final saved = await groups.update(page, {'location': 'Bengaluru, Karnataka'});
      expect(api.last('PATCH /groups/$_fh').json, {'location': 'Bengaluru, Karnataka'});
      expect(saved.group?.name, 'Renamed');
      expect(groups.viewOf(_fh).group?.location, 'Bengaluru, Karnataka');
      expect(groups.discover.firstWhere((g) => g.slug == _fh).name, 'Renamed');
    });

    test('delete: the page is marked deleted and the group leaves every list', () async {
      final api = groupsApi({
        'GET /groups/mine': (_) => groupsFixture('groups-mine-owner-manager.json'),
        'GET /groups/$_fh': (_) => groupsFixture('group-owner-private.json'),
        'DELETE /groups/$_fh': (_) => groupsWritten('delete.json'),
      });
      final groups = controllerOn(api, viewerId: groupsPersonas['branchadmin@icr.test']!);
      await Future.wait([groups.loadMine(), groups.loadGroup(_fh)]);
      expect(groups.mine.map((g) => g.slug), contains(_fh));
      expect(await groups.delete(groups.viewOf(_fh).group!), isNull);
      expect(groups.viewOf(_fh).deleted, isTrue);
      expect(groups.mine.map((g) => g.slug), isNot(contains(_fh)));
      expect(events.single.standing, isNull);
    });

    test('a picture upload answers its stored path, or the sentence', () async {
      var fail = false;
      final api = groupsApi({
        'POST /uploads': (_) => fail
            ? ApiReply.refusal(400, 'image/gif is not an accepted file type for this upload.')
            : ApiReply(201, groupsWritten('upload.json')),
      });
      final groups = controllerOn(api);
      final png = Uint8List.fromList([137, 80, 78, 71]);
      final up = await groups.uploadPicture(png, 'cover.png', GroupPicturePurpose.cover);
      expect(up.path, '/uploads/3f0a9c2b7d1e4a5b9c8d7e6f.png');
      expect(api.last('POST /uploads').query, {'purpose': 'group-cover'});
      fail = true;
      final refused = await groups.uploadPicture(png, 'cover.png', GroupPicturePurpose.cover);
      expect(refused.path, isNull);
      expect(refused.error, 'image/gif is not an accepted file type for this upload.');
    });
  });

  group('managing', () {
    GroupMember person(String id) => GroupMember(id: id, firstName: 'Hema', lastName: 'HiringManager');

    test('each action re-reads the group quietly; remove, a role and release mark the feed stale', () async {
      var waitingRequests = 1;
      final api = groupsApi({
        'GET /groups/$_fh': (_) => _ownerPage({
          'waiting': {'requests': waitingRequests, 'heldPosts': 0},
        }),
        'POST /groups/$_fh/requests/u1/approve': (_) {
          waitingRequests = 0;
          return groupsWritten('approve.json');
        },
        'POST /groups/$_fh/requests/u1/decline': (_) =>
            ApiReply.refusal(404, 'This member has no request to join waiting.', code: 'GROUP.NO_REQUEST'),
        'DELETE /groups/$_fh/members/u1': (_) => groupsWritten('remove.json'),
        'POST /groups/$_fh/members/u1/unblock': (_) => groupsWritten('unblock.json'),
        'PATCH /groups/$_fh/members/u1/role': (_) => groupsWritten('role.json'),
        'POST /groups/$_fh/held-posts/h1/release': (_) => groupsWritten('release.json'),
        'POST /groups/$_fh/held-posts/h1/reject': (_) => groupsWritten('reject.json'),
      });
      final groups = controllerOn(api, viewerId: groupsPersonas['branchadmin@icr.test']!);
      await groups.loadGroup(_fh);
      expect(groups.viewOf(_fh).group?.waiting?.requests, 1);
      expect(await groups.approve(_fh, person('u1')), isNull);
      await settleGroupsAsync();
      expect(api.count('GET /groups/$_fh'), 2);
      expect(groups.viewOf(_fh).group?.waiting?.requests, 0);
      expect(groups.feedStale(_fh), isFalse);
      expect(await groups.decline(_fh, person('u1')), 'This member has no request to join waiting.');
      expect(groups.lastRefusalCode, 'GROUP.NO_REQUEST');
      expect(await groups.remove(_fh, person('u1'), block: true), isNull);
      expect(api.last('DELETE /groups/$_fh/members/u1').query, {'block': 'true'});
      expect(groups.lastRefusalCode, isNull);
      expect(groups.feedStale(_fh), isTrue);
      groups.clearFeedStale(_fh);
      expect(await groups.unblock(_fh, person('u1')), isNull);
      expect(await groups.setRole(_fh, person('u1'), GroupRole.manager), isNull);
      expect(api.last('PATCH /groups/$_fh/members/u1/role').json, {'role': 'MANAGER'});
      // A role changed: who carries "★ Admin" on the page's posts is the server's again (the feed is read again).
      expect(groups.feedStale(_fh), isTrue);
      groups.clearFeedStale(_fh);
      final held = GroupHeldPost(id: 'h1', slug: 'h1', createdAt: DateTime(2026, 12, 3));
      expect(await groups.reject(_fh, held), isNull);
      expect(groups.feedStale(_fh), isFalse);
      expect(await groups.release(_fh, held), isNull);
      expect(groups.feedStale(_fh), isTrue);
      await settleGroupsAsync();
      // One quiet read after each of the seven actions (the refused one too), on top of the first.
      expect(api.count('GET /groups/$_fh'), 8);
      expect(groups.viewOf(_fh).loading, isFalse);
    });

    test('invite: the outcome; an ADMITTED person re-reads the group; the limit carries its code', () async {
      var answer = 'invite-invited.json';
      final api = groupsApi({
        'GET /groups/$_fh': (_) => groupsFixture('group-owner-private.json'),
        'POST /groups/$_fh/invitations': (_) => answer.endsWith('409.json')
            ? ApiReply(groupsStatus('written/$answer'), groupsWritten(answer))
            : groupsWritten(answer),
      });
      final groups = controllerOn(api, viewerId: groupsPersonas['branchadmin@icr.test']!);
      final invited = await groups.invite(_fh, 'u1');
      expect(invited.outcome, GroupInviteOutcome.invited);
      expect([invited.error, invited.code], [null, null]);
      await settleGroupsAsync();
      expect(api.count('GET /groups/$_fh'), 0);
      answer = 'invite-admitted.json';
      expect((await groups.invite(_fh, 'u1')).outcome, GroupInviteOutcome.admitted);
      await settleGroupsAsync();
      expect(api.count('GET /groups/$_fh'), 1);
      answer = 'invite-limit-409.json';
      final limit = await groups.invite(_fh, 'u1');
      expect(limit.code, 'GROUP.INVITE_LIMIT');
      expect(limit.error, startsWith('You have sent 100 invitations'));
      expect(limit.outcome, isNull);
    });

    test('join rules, the welcome note and the review switch', () async {
      final api = groupsApi({
        'GET /groups/$_fh': (_) => groupsFixture('group-owner-private.json'),
        'PUT /groups/$_fh/join-rules': (call) => (call.json['industries'] as List? ?? const []).isEmpty
            ? ApiReply(groupsStatus('written/no-criteria-400.json'), groupsWritten('no-criteria-400.json'))
            : groupsWritten('join-rules-criteria.json'),
        'PATCH /groups/$_fh': (call) => _ownerPage({
          if (call.json.containsKey('welcomeNote'))
            'welcomeNote': (call.json['welcomeNote'] as String).isEmpty ? null : call.json['welcomeNote'],
          if (call.json.containsKey('postApproval')) 'postApproval': call.json['postApproval'],
        }),
      });
      final groups = controllerOn(api, viewerId: groupsPersonas['branchadmin@icr.test']!);
      await groups.loadGroup(_fh);
      final page = groups.viewOf(_fh).group!;
      final refused = await groups.setJoinRules(page, const GroupJoinRules(approval: GroupJoinApproval.criteria));
      expect(refused.error, startsWith('Add at least one industry'));
      expect(groups.lastRefusalCode, 'GROUP.NO_CRITERIA');
      final saved = await groups.setJoinRules(
        page,
        const GroupJoinRules(approval: GroupJoinApproval.criteria, industries: ['FM_SERVICES']),
      );
      expect(saved.group?.joinApproval, GroupJoinApproval.criteria);
      expect(groups.viewOf(_fh).group?.joinRules?.approval, GroupJoinApproval.criteria);
      expect(await groups.setWelcomeNote(page, 'Say hello.'), isNull);
      expect(api.last('PATCH /groups/$_fh').json, {'welcomeNote': 'Say hello.'});
      expect(groups.viewOf(_fh).group?.welcomeNote, 'Say hello.');
      expect(await groups.setWelcomeNote(page, ''), isNull);
      expect(api.last('PATCH /groups/$_fh').json, {'welcomeNote': ''});
      expect(groups.viewOf(_fh).group?.welcomeNote, isNull);
      expect(groups.feedStale(_fh), isFalse);
      expect(await groups.setPostApproval(page, false), isNull);
      expect(api.last('PATCH /groups/$_fh').json, {'postApproval': false});
      expect(groups.viewOf(_fh).group?.postApproval, isFalse);
      expect(groups.feedStale(_fh), isTrue);
    });
  });

  group('around', () {
    test("the post box's places: kept five minutes, dropped on a membership change; a group's logo", () async {
      final api = groupsApi({
        'GET /forum/groups/mine': (_) => groupsFixture('forum-groups-mine.json'),
        'GET /groups/$_fh': (_) => _ownerPage({'logoUrl': '/uploads/heads-logo.png'}),
        'POST /groups/$puneSlug/leave': (_) => groupsWritten('leave.json'),
      });
      final groups = controllerOn(api);
      final places = GroupPostPlaces(groups);
      final read = await places.load();
      expect(read.where((p) => p.kind == FeedGroupKind.group), hasLength(2));
      await places.load();
      expect(api.count('GET /forum/groups/mine'), 1);
      now = now.add(const Duration(minutes: 6));
      await places.load();
      expect(api.count('GET /forum/groups/mine'), 2);
      await groups.leave(_json.summary(groupsMap('group-requested-public.json')));
      await places.load();
      expect(api.count('GET /forum/groups/mine'), 3);
      final heads = read.firstWhere((p) => p.slug == _fh);
      expect((await places.logoOf(heads))?.url, 'http://api.test/uploads/heads-logo.png');
      expect(await places.logoOf(read.first), isNull);
      expect(await places.logoOf(heads), isNotNull);
      expect(api.count('GET /groups/$_fh'), 1);
    });

    test('job titles and cities are read once a session', () async {
      final api = groupsApi({
        'GET /job-titles': (_) => [
          {'name': 'Facility Manager', 'active': true},
        ],
        'GET /locations/cities': (_) => [
          {
            'id': 'c1',
            'name': 'Pune',
            'state': {'name': 'Maharashtra'},
          },
        ],
      });
      final groups = controllerOn(api);
      expect(await groups.jobTitles(), ['Facility Manager']);
      expect(await groups.jobTitles(), ['Facility Manager']);
      expect((await groups.cities()).single.label, 'Pune, Maharashtra');
      await groups.cities();
      expect(api.count('GET /job-titles'), 1);
      expect(api.count('GET /locations/cities'), 1);
    });

    test("Home's module joins: the groups' cards and lists follow (GroupEvents from the timeline)", () async {
      final api = groupsApi({
        'GET /groups': (_) => groupsFixture('groups-directory-member.json'),
        'GET /groups/mine': (_) => groupsFixture('groups-mine.json'),
        'GET /groups/suggestions': (_) => [
          {
            ...groupCardJson('g-ai', 'AI Development Group', slug: 'ai-development-group-61d439'),
            'score': 0,
            'reason': {},
          },
        ],
        'POST /groups/ai-development-group-61d439/join': (_) => {'outcome': 'JOINED', 'group': null},
      });
      final groups = controllerOn(api);
      await Future.wait([groups.searchDirectory(''), groups.loadMine()]);
      await groups.timeline.start();
      await settleGroupsAsync();
      final suggestion = groups.timeline.groups.single;
      expect(await groups.timeline.joinGroup(suggestion), isNull);
      expect(events.single.source, GroupEventSource.timeline);
      expect(events.single.standing, GroupStanding.active);
      final ai = groups.discover.firstWhere((g) => g.slug == 'ai-development-group-61d439');
      expect(ai.viewerStatus, GroupStanding.active);
      expect(ai.viewerRole, GroupRole.member);
      await settleGroupsAsync();
      expect(api.count('GET /groups/mine'), 2);
    });

    test("a join here turns Home's row (GroupEvents from the groups)", () async {
      final api = groupsApi({
        'GET /groups/suggestions': (_) => [
          {
            ...groupCardJson('g-ai', 'AI Development Group', slug: 'ai-development-group-61d439'),
            'score': 0,
            'reason': {},
          },
        ],
        'POST /groups/ai-development-group-61d439/join': (_) => {'outcome': 'JOINED', 'group': null},
      });
      final groups = controllerOn(api);
      await groups.timeline.start();
      await settleGroupsAsync();
      final GroupSuggestion row = groups.timeline.groups.single;
      final answer = await groups.join(GroupSummary.fromSuggestion(row));
      expect(answer.outcome, GroupJoinOutcome.joined);
      expect(groups.timeline.groups.single.state, GroupJoinState.joined);
    });

    group("a read that finds the reader's standing changed by someone else tells Home's row", () {
      /// The reader asked to join Pune from Home's "Groups you may like" (the groups feature's join, settlement S2);
      /// [approved]: a manager has let them in on the website since.
      Future<(GroupsController, GroupJoinState Function())> asked(bool Function() approved) async {
        final api = groupsApi({
          'GET /groups/suggestions': (_) => groupsFixture('suggestions.json'),
          'POST /groups/$puneSlug/join': (_) => groupsWritten('join-requested.json'),
          'GET /groups/$puneSlug': (_) =>
              groupsFixture(approved() ? 'group-member-public.json' : 'group-requested-public.json'),
          'GET /groups/mine': (_) => groupsPageJson([
            groupCardJson(
              'g-pune',
              'Pune Site Heads (preview)',
              slug: puneSlug,
              role: approved() ? 'MEMBER' : null,
              status: approved() ? 'ACTIVE' : 'REQUESTED',
            ),
          ], limit: 100),
        });
        final groups = controllerOn(api);
        await groups.timeline.start();
        await settleGroupsAsync();
        GroupJoinState home() => groups.timeline.groups.firstWhere((g) => g.slug == puneSlug).state;
        final row = groups.timeline.groups.firstWhere((g) => g.slug == puneSlug);
        expect((await groups.join(GroupSummary.fromSuggestion(row))).outcome, GroupJoinOutcome.requested);
        await settleGroupsAsync();
        expect(home(), GroupJoinState.requested);
        events.clear();
        return (groups, home);
      }

      test("My groups' card has the page read again: Home's row says Joined, not Requested", () async {
        // Home's "Requested" offers Withdraw, which would leave the group the reader was let into.
        var approved = false;
        final (groups, home) = await asked(() => approved);
        approved = true;
        await groups.loadMine(refresh: true);
        await settleGroupsAsync();
        expect(groups.viewOf(puneSlug).group?.viewerStatus, GroupStanding.active);
        expect(home(), GroupJoinState.joined);
        expect(
          [for (final e in events) (e.slug, e.standing, e.role, e.source)],
          [(puneSlug, GroupStanding.active, GroupRole.member, GroupEventSource.groups)],
        );
        // Read again with nothing changed: nothing more is told.
        await groups.loadGroup(puneSlug);
        expect(events, hasLength(1));
      });

      test("the page read after a list's fresher card put the old one aside tells it too", () async {
        // The reader opened Pune from My groups' card (which says ACTIVE) before any read of it answered: the page held
        // was put aside (seed), so the page's own read has no page to compare with; what Home was told (Requested) is.
        var approved = false;
        final (groups, home) = await asked(() => approved);
        approved = true;
        groups.seed(
          _json.summary(
            groupCardJson('g-pune', 'Pune Site Heads (preview)', slug: puneSlug, role: 'MEMBER', status: 'ACTIVE'),
          ),
        );
        expect(groups.viewOf(puneSlug).group, isNull);
        await groups.loadGroup(puneSlug);
        expect(home(), GroupJoinState.joined);
        expect(events.single.standing, GroupStanding.active);
      });

      test("the post box's first read of the group (its logo) tells it too", () async {
        // Home's own join (`TimelineController.joinGroup`) keeps no page of the group: the first read of it is held to
        // what that join told.
        var approved = false;
        final api = groupsApi({
          'GET /groups/suggestions': (_) => groupsFixture('suggestions.json'),
          'POST /groups/$puneSlug/join': (_) => groupsWritten('join-requested.json'),
          'GET /groups/$puneSlug': (_) =>
              groupsFixture(approved ? 'group-member-public.json' : 'group-requested-public.json'),
        });
        final groups = controllerOn(api);
        await groups.timeline.start();
        await settleGroupsAsync();
        GroupSuggestion row() => groups.timeline.groups.firstWhere((g) => g.slug == puneSlug);
        expect(await groups.timeline.joinGroup(row()), isNull);
        expect(row().state, GroupJoinState.requested);
        expect(groups.viewOf(puneSlug).group, isNull);
        events.clear();
        approved = true;
        await groups.logoOf(puneSlug);
        expect(row().state, GroupJoinState.joined);
        expect(events.single.standing, GroupStanding.active);
      });

      test("a logo read answered after the reader's own join and withdrawal gives the logo only", () async {
        // Probe PF: an answer older than the reader's own changes puts no page back and tells Home's row nothing (its
        // "Requested" would offer Withdraw on a request already withdrawn).
        Completer<void>? gate;
        final api = groupsApi({
          'GET /groups/$puneSlug': (_) async {
            final answer = {...groupsMap('group-requested-public.json'), 'logoUrl': '/uploads/pune-logo.png'};
            final waiting = gate;
            if (waiting != null) await waiting.future;
            return answer;
          },
          'POST /groups/$puneSlug/join': (_) => groupsWritten('join-requested.json'),
          'POST /groups/$puneSlug/leave': (_) => groupsWritten('leave.json'),
        });
        final groups = controllerOn(api);
        gate = Completer<void>();
        final logo = groups.logoOf(puneSlug);
        await settleGroupsAsync();
        await groups.join(_json.summary(groupsMap('group-outsider-public.json')));
        await groups.leave(groups.viewOf(puneSlug).group!);
        gate.complete();
        gate = null;
        expect((await logo)?.url, 'http://api.test/uploads/pune-logo.png');
        await settleGroupsAsync();
        expect([for (final e in events) e.standing], [GroupStanding.requested, null]);
        expect(groups.viewOf(puneSlug).group?.viewerStatus, isNull);
      });

      test("a logo read answered after Home's own join, which keeps no page, keeps and tells nothing", () async {
        Completer<void>? gate;
        final api = groupsApi({
          'GET /groups/suggestions': (_) => groupsFixture('suggestions.json'),
          'POST /groups/$puneSlug/join': (_) => groupsWritten('join-requested.json'),
          'GET /groups/$puneSlug': (_) async {
            // Served before the join: the reader outside.
            final answer = groupsFixture('group-outsider-public.json');
            final waiting = gate;
            if (waiting != null) await waiting.future;
            return answer;
          },
        });
        final groups = controllerOn(api);
        await groups.timeline.start();
        await settleGroupsAsync();
        GroupSuggestion row() => groups.timeline.groups.firstWhere((g) => g.slug == puneSlug);
        gate = Completer<void>();
        final logo = groups.logoOf(puneSlug);
        await settleGroupsAsync();
        expect(await groups.timeline.joinGroup(row()), isNull);
        expect(row().state, GroupJoinState.requested);
        events.clear();
        gate.complete();
        gate = null;
        await logo;
        await settleGroupsAsync();
        expect(row().state, GroupJoinState.requested);
        expect(events, isEmpty);
        expect(groups.viewOf(puneSlug).group, isNull);
      });

      test("a logo read never sets the page's own read aside, even when it fails", () async {
        // The page opened from a link (no card to draw) waits for its read; the post box asks the logo meanwhile.
        final gate = Completer<void>();
        var reads = 0;
        final api = groupsApi({
          'GET /groups/$puneSlug': (_) async {
            reads += 1;
            if (reads > 1) return ApiReply.refusal(500, 'Busy.');
            await gate.future;
            return groupsFixture('group-member-public.json');
          },
        });
        final groups = controllerOn(api);
        final page = groups.loadGroup(puneSlug);
        await settleGroupsAsync();
        expect(groups.viewOf(puneSlug).loading, isTrue);
        expect(await groups.logoOf(puneSlug), isNull);
        gate.complete();
        await page;
        expect(groups.viewOf(puneSlug).loading, isFalse);
        expect(groups.viewOf(puneSlug).group?.viewerStatus, GroupStanding.active);
      });
    });
  });

  group('the scopes (GROUPS.md §5.2, §5.3)', () {
    /// What a page pushed through the scopes can read, written on it.
    Widget reader(String name) => Builder(
      builder: (context) {
        final groups = context.read<GroupsController>();
        final nav = context.read<GroupsNav>();
        final places = context.read<PostPlaces>();
        final timeline = context.read<TimelineController>();
        final timelineNav = context.read<TimelineNav>();
        // Each read throws when its provider is missing: reaching the text means all five are there.
        final read = [groups, nav, places, timeline, timelineNav].length;
        return Text('$name ${groups.viewerId} ${timeline.viewerId} $read', textDirection: TextDirection.ltr);
      },
    );

    testWidgets('a pushed page and a sheet read every scope; the page carries its website path; replace', (
      tester,
    ) async {
      final api = groupsApi(const {});
      final timeline = groupsTimelineController(api);
      final groups = groupsControllerOn(api, timeline: timeline);
      final spy = GroupsNavSpy();
      late BuildContext home;
      await tester.pumpWidget(
        groupsApp(
          timeline,
          groups,
          Builder(
            builder: (context) {
              home = context;
              return const SizedBox.expand();
            },
          ),
          nav: spy.nav,
        ),
      );
      unawaited(GroupsScope.push<void>(home, (_) => reader('first'), place: '/groups/$_fh'));
      await tester.pumpAndSettle();
      expect(find.text('first $groupsViewerId $groupsViewerId 5'), findsOneWidget);
      expect(tester.widget<SitePlace>(find.byType(SitePlace)).path, '/groups/$_fh');
      final firstPage = tester.element(find.textContaining('first'));
      unawaited(GroupsScope.push<void>(firstPage, (_) => reader('second'), place: '/groups', replace: true));
      await tester.pumpAndSettle();
      expect(find.textContaining('first'), findsNothing);
      expect(find.textContaining('second'), findsOneWidget);
      // The groups' own nav is the one handed in, from the pushed page too.
      final second = tester.element(find.textContaining('second'));
      expect(identical(second.read<GroupsNav>(), spy.nav), isTrue);
      unawaited(
        showModalBottomSheet<void>(context: second, builder: (sheet) => GroupsScope.wrap(second, reader('sheet'))),
      );
      await tester.pumpAndSettle();
      expect(find.text('sheet $groupsViewerId $groupsViewerId 5'), findsOneWidget);
    });

    testWidgets("the card's window on the group, and the card taking the group look", (tester) async {
      final api = groupsApi(const {});
      final timeline = groupsTimelineController(api);
      final groups = groupsControllerOn(api, timeline: timeline);
      GroupCardContext? seen;
      Widget window({required bool manager}) => GroupCardContext(
        groupId: 'g1',
        slug: _fh,
        member: true,
        manager: manager,
        privateGroup: true,
        isAdminAuthor: (id) => id == 'boss',
        offerPinPostId: 'p1',
        child: Builder(
          builder: (context) {
            seen = GroupCardContext.of(context);
            return const SizedBox();
          },
        ),
      );
      await tester.pumpWidget(groupsApp(timeline, groups, window(manager: false)));
      expect(seen?.slug, _fh);
      expect(seen?.manager, isFalse);
      expect(seen?.isAdminAuthor('boss'), isTrue);
      expect(seen?.offerPinPostId, 'p1');
      expect(seen?.pinning, isFalse);
      await tester.pumpWidget(groupsApp(timeline, groups, window(manager: true)));
      expect(seen?.manager, isTrue);
      final outside = GlobalKey();
      await tester.pumpWidget(groupsApp(timeline, groups, SizedBox(key: outside)));
      expect(GroupCardContext.of(outside.currentContext!), isNull);
      // The card takes the look (drawn as Home's until the group look is built).
      final card = LiPostCard(post: _anyPost, look: PostCardLook.group);
      expect(card.look, PostCardLook.group);
      expect(LiPostCard(post: _anyPost).look, PostCardLook.home);
    });

    test("the app's ways out are wired (GroupsNav.app)", () {
      final nav = GroupsNav.app();
      expect(nav.openGroups, isNotNull);
      expect(nav.composeInGroup, isNotNull);
      expect(GroupsNav.heldHint, 'Posts in this group are reviewed by its managers before the group sees them.');
      final spy = GroupsNavSpy();
      final replaced = GroupsNav.app(openGroup: spy.nav.openGroup);
      expect(identical(replaced.openGroup, spy.nav.openGroup), isTrue);
    });
  });
}

final _anyPost = FeedPost(
  id: 'p',
  slug: 'p',
  author: const FeedAuthor(id: 'a', name: 'A'),
  createdAt: DateTime.utc(2026, 12, 3),
  title: '',
  body: '',
);

/// A fake API that answers only the quiet routes.
abstract final class GroupsTestApi {
  static FakeApi quiet() => groupsApi(const {});
}
