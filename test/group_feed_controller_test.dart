// GROUPS.md §4.2 and decisions 5, 32, 65: one group's list of posts. It reads `GET /forum/threads?groupSlug=` (All =
// newest, Recommended = top, the words of a search), hands every post to the session's one timeline controller
// (adopt), keeps only the ids in the API's order, drops late answers, pages with a 10 s pause after a failure, puts
// the reader's own post first after the pinned one, drops a post that left, and keeps the "★ Admin" marks its reads
// made (a Home read of the same post cannot take them away).
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/features/account/members/block_events.dart';
import 'package:icr_mobile/features/feed/feed_models.dart';
import 'package:icr_mobile/features/feed/forum_json.dart';
import 'package:icr_mobile/features/groups/data/group_models.dart';
import 'package:icr_mobile/features/groups/group_feed_controller.dart';
import 'package:icr_mobile/features/timeline/timeline_controller.dart';

import 'helpers/account_harness.dart';
import 'helpers/feed_fixtures.dart' show timelineCard;
import 'helpers/groups_harness.dart';
import 'helpers/paged_rows.dart';

const _fh = facilityHeadsSlug;
const _vivek = 'cmuwohhe7000gmyasu76joi1p';
const _forum = ForumJson(apiBase: 'http://api.test/api/v1', viewerId: groupsViewerId);

/// The group's first page as the buyer reads it (three posts, Vivek's marked admin).
List<Map<String, dynamic>> _rows() =>
    (groupsMap('forum-threads-group.json')['data'] as List).cast<Map<String, dynamic>>();

/// A group card with [id] in the group's list (kind POST).
Map<String, Object?> _card(String id, {bool pinned = false, bool? admin, String? authorId, String words = 'Words.'}) =>
    timelineCard(
      id,
      words: words,
      author: authorId == null ? null : {'id': authorId, 'firstName': 'A', 'lastName': 'B', 'avatarUrl': null},
      extra: {
        'timeline': null,
        'group': {
          'kind': 'GROUP',
          'id': 'cmwswohec0001myt0j0l1o8nn',
          'name': 'Facility Heads Bengaluru',
          'slug': _fh,
          'private': true,
          'authorIsAdmin': ?admin,
        },
        if (pinned) 'groupPinned': true,
      },
    );

void main() {
  late DateTime now;

  setUp(() => now = DateTime.utc(2026, 12, 3, 8));

  GroupFeedController feedOn(FakeApi api, TimelineController timeline, {String search = ''}) {
    final feed = GroupFeedController(
      repository: groupsRepositoryOn(api),
      timeline: timeline,
      slug: _fh,
      search: search,
      clock: () => now,
    );
    addTearDown(feed.dispose);
    return feed;
  }

  test('page 1: the route, the order, the posts held by the timeline, the admin marks', () async {
    final api = groupsApi({'GET /forum/threads': (_) => groupsFixture('forum-threads-group.json')});
    final timeline = groupsTimelineController(api);
    final feed = feedOn(api, timeline);
    expect(feed.loadedOnce, isFalse);
    final reading = feed.start();
    expect(feed.loading, isTrue);
    await reading;
    await feed.start();
    expect(api.count('GET /forum/threads'), 1);
    expect(api.last('GET /forum/threads').query, {'groupSlug': _fh, 'sort': 'newest', 'page': 1, 'limit': 10});
    expect([for (final p in feed.posts) p.id], [for (final r in _rows()) r['id']]);
    expect(feed.loading, isFalse);
    expect(feed.loadedOnce, isTrue);
    expect(feed.hasMore, isFalse);
    expect(feed.isEmpty, isFalse);
    expect(feed.pinned, isNull);
    // One copy of each post: the timeline answers them, and Home's own list does not hold them.
    for (final r in _rows()) {
      expect(timeline.postById(r['id'] as String), isNotNull);
    }
    expect(timeline.posts, isEmpty);
    expect(feed.isAdminAuthor(_vivek), isTrue);
    final others = _rows().map((r) => (r['author'] as Map)['id'] as String).where((id) => id != _vivek);
    expect(others.any(feed.isAdminAuthor), isFalse);
  });

  test('the pinned post first and the next page; a failed next page waits 10 s', () async {
    var failNext = false;
    final api = groupsApi({
      'GET /forum/threads': (call) {
        if (call.query['page'] == 2) {
          if (failNext) return ApiReply.refusal(500, 'Busy.');
          return groupsPageJson([_card('p2'), _card('p1')], page: 2, limit: 2, total: 4, hasNext: false);
        }
        return groupsPageJson([_card('p0', pinned: true), _card('p1')], limit: 2, total: 4, hasNext: true);
      },
    });
    final timeline = groupsTimelineController(api);
    final feed = GroupFeedController(
      repository: groupsRepositoryOn(api),
      timeline: timeline,
      slug: _fh,
      pageSize: 2,
      clock: () => now,
    );
    addTearDown(feed.dispose);
    await feed.start();
    expect(feed.pinned?.id, 'p0');
    expect(feed.hasMore, isTrue);
    failNext = true;
    await feed.loadMore();
    await feed.loadMore();
    expect(api.where('GET /forum/threads').where((c) => c.query['page'] == 2), hasLength(1));
    expect(feed.loadingMore, isFalse);
    now = now.add(GroupFeedController.loadMoreRetryAfter + const Duration(seconds: 1));
    failNext = false;
    await feed.loadMore();
    expect(api.last('GET /forum/threads').query, {'groupSlug': _fh, 'sort': 'newest', 'page': 2, 'limit': 2});
    // A post a later page repeats is listed once.
    expect([for (final p in feed.posts) p.id], ['p0', 'p1', 'p2']);
    expect(feed.hasMore, isFalse);
    await feed.loadMore();
    expect(api.where('GET /forum/threads').where((c) => c.query['page'] == 2), hasLength(2));
  });

  test(
    "Recommended reads page 1 in `top`; what is on screen stays until the answer; a late answer is dropped",
    () async {
      final held = Completer<void>();
      final api = groupsApi({
        'GET /forum/threads': (call) async {
          if (call.query['sort'] == 'top') {
            await held.future;
            return groupsPageJson([_card('top-1')], limit: 10);
          }
          return groupsPageJson([_card('new-1'), _card('new-2')], limit: 10);
        },
      });
      final timeline = groupsTimelineController(api);
      final feed = feedOn(api, timeline);
      await feed.start();
      final sorting = feed.setSort(GroupFeedSort.recommended);
      expect(feed.sort, GroupFeedSort.recommended);
      expect(feed.loading, isTrue);
      expect([for (final p in feed.posts) p.id], ['new-1', 'new-2']);
      // A newer read (back to All) overtakes it: the Recommended answer, when it comes, is dropped.
      final back = feed.setSort(GroupFeedSort.all);
      await back;
      held.complete();
      await sorting;
      expect(feed.sort, GroupFeedSort.all);
      expect([for (final p in feed.posts) p.id], ['new-1', 'new-2']);
      expect(api.where('GET /forum/threads').map((c) => c.query['sort']), ['newest', 'top', 'newest']);
      expect(feed.loading, isFalse);
    },
  );

  test('a search in the group sends its words; nothing found is the empty state; a failure the sentence', () async {
    var fail = false;
    final api = groupsApi({
      'GET /forum/threads': (call) => fail
          ? ApiReply.refusal(500, 'The server is busy.')
          : call.query['search'] == 'chiller'
          ? groupsFixture('forum-threads-group-search.json')
          : groupsPageJson(const [], limit: 10),
    });
    final timeline = groupsTimelineController(api);
    final search = feedOn(api, timeline, search: 'chiller');
    await search.start();
    expect(api.last('GET /forum/threads').query, {
      'groupSlug': _fh,
      'sort': 'newest',
      'page': 1,
      'limit': 10,
      'search': 'chiller',
    });
    expect(search.posts, hasLength(1));
    final none = feedOn(api, timeline, search: 'nothing here');
    await none.start();
    expect(none.isEmpty, isTrue);
    fail = true;
    final broken = feedOn(api, timeline);
    await broken.start();
    expect(broken.error, 'The server is busy.');
    expect(broken.isEmpty, isFalse);
    fail = false;
    await broken.refresh();
    expect(broken.error, isNull);
  });

  test("the reader's own post goes first after the pinned one", () async {
    final api = groupsApi({
      'GET /forum/threads': (_) => groupsPageJson([_card('pin', pinned: true), _card('old')], limit: 10),
    });
    final timeline = groupsTimelineController(api);
    final feed = feedOn(api, timeline);
    await feed.start();
    final mine = _forum.post(_card('mine', authorId: groupsViewerId).cast<String, dynamic>());
    feed.insertOwn(mine);
    expect([for (final p in feed.posts) p.id], ['pin', 'mine', 'old']);
    expect(timeline.postById('mine'), isNotNull);
    // Without a pinned post it leads.
    final plain = groupsApi({
      'GET /forum/threads': (_) => groupsPageJson([_card('a')], limit: 10),
    });
    final other = feedOn(plain, groupsTimelineController(plain));
    await other.start();
    other.insertOwn(mine);
    expect([for (final p in other.posts) p.id], ['mine', 'a']);
  });

  test('a post that leaves (deleted, its author blocked) leaves the list; a Like shows at once', () async {
    final api = groupsApi({
      'GET /forum/threads': (_) => groupsPageJson([
        _card('keep', authorId: 'someone'),
        _card('gone', authorId: groupsViewerId),
        _card('blocked', authorId: 'troll'),
      ], limit: 10),
      'DELETE /forum/threads/gone': (_) => {'success': true},
      'POST /forum/threads/keep/vote': (_) => {'value': 1, 'reaction': 'LIKE', 'changed': 1},
    });
    final timeline = groupsTimelineController(api);
    final feed = feedOn(api, timeline);
    await feed.start();
    var told = 0;
    feed.addListener(() => told++);
    expect(await timeline.deletePost(timeline.postById('gone')!), isNull);
    expect([for (final p in feed.posts) p.id], ['keep', 'blocked']);
    BlockEvents.note('troll', blocked: true);
    expect([for (final p in feed.posts) p.id], ['keep']);
    expect(told, 2);
    expect(await timeline.toggleLike(feed.posts.single), isNull);
    expect(feed.posts.single.myReaction, ReactionKind.like);
    expect(feed.posts.single.reactions, 1);
  });

  test('the admin marks: a Home read cannot take them away; the page notes the admins and the reader', () async {
    final api = groupsApi({'GET /forum/threads': (_) => groupsFixture('forum-threads-group.json')});
    final timeline = groupsTimelineController(api);
    final feed = feedOn(api, timeline);
    await feed.start();
    final vivekPost = feed.posts.firstWhere((p) => p.author.id == _vivek);
    // Home reads the same post: its card carries no authorIsAdmin.
    final row = _rows().firstWhere((r) => (r['author'] as Map)['id'] == _vivek);
    final group = Map<String, dynamic>.of(row['group'] as Map<String, dynamic>)..remove('authorIsAdmin');
    final homeCopy = _forum.post({...row, 'group': group});
    expect(homeCopy.group?.slug, _fh);
    expect(homeCopy.group?.authorIsAdmin, isNull);
    timeline.adopt([homeCopy]);
    expect(timeline.postById(vivekPost.id)?.group?.authorIsAdmin, isNull);
    expect(feed.isAdminAuthor(_vivek), isTrue);
    expect(feed.isAdminAuthor('someone-new'), isFalse);
    var told = 0;
    feed.addListener(() => told++);
    feed.noteAdmins(['someone-new', groupsViewerId, '']);
    expect(feed.isAdminAuthor('someone-new'), isTrue);
    expect(feed.isAdminAuthor(groupsViewerId), isTrue);
    expect(told, 1);
    // The page passes the whole set each time: what it no longer names is no longer noted.
    feed.noteAdmins([groupsViewerId]);
    expect(told, 2);
    expect(feed.isAdminAuthor('someone-new'), isFalse);
    expect(feed.isAdminAuthor(groupsViewerId), isTrue);
    feed.noteAdmins([groupsViewerId, '']);
    expect(told, 2, reason: 'the same set tells nobody');
    // A read's own mark stays whatever the page notes.
    feed.noteAdmins(const []);
    expect(feed.isAdminAuthor(_vivek), isTrue);
  });

  test(
    'an admin made a member, or the reader who stopped running the group, loses the mark at the next read',
    () async {
      var admin = true;
      final api = groupsApi({
        'GET /forum/threads': (_) => groupsPageJson([_card('x', authorId: 'boss', admin: admin)], limit: 10),
      });
      final timeline = groupsTimelineController(api);
      final feed = feedOn(api, timeline);
      feed.noteAdmins(['boss', groupsViewerId]);
      await feed.start();
      expect(feed.isAdminAuthor('boss'), isTrue);
      expect(feed.isAdminAuthor(groupsViewerId), isTrue);
      // The group read again: its admins no longer hold either (an owner made them members).
      feed.noteAdmins(const []);
      admin = false;
      await feed.refresh();
      expect(feed.isAdminAuthor('boss'), isFalse);
      expect(feed.isAdminAuthor(groupsViewerId), isFalse, reason: 'no read marked their own posts');
    },
  );

  test('a read that marks an author not an admin takes the mark away', () async {
    var admin = true;
    final api = groupsApi({
      'GET /forum/threads': (_) => groupsPageJson([_card('x', authorId: 'boss', admin: admin)], limit: 10),
    });
    final timeline = groupsTimelineController(api);
    final feed = feedOn(api, timeline);
    await feed.start();
    expect(feed.isAdminAuthor('boss'), isTrue);
    admin = false;
    await feed.refresh();
    expect(feed.isAdminAuthor('boss'), isFalse);
  });

  group("the next page after posts left the list (the review's api-1)", () {
    // The API pages the group's list by offset over the posts listed now (the forum's `skip`), so a post that left it
    // (deleted, its author blocked) moved every later post one place up: the next page is the one that now holds the
    // first post not read. Nothing is skipped, nothing is drawn twice.

    /// A list read [pageSize] posts a page.
    GroupFeedController pagedOn(FakeApi api, TimelineController timeline, {int pageSize = 3}) {
      final feed = GroupFeedController(
        repository: groupsRepositoryOn(api),
        timeline: timeline,
        slug: _fh,
        pageSize: pageSize,
        clock: () => now,
      );
      addTearDown(feed.dispose);
      return feed;
    }

    List<String> ids(GroupFeedController feed) => [for (final p in feed.posts) p.id];

    Future<void> readOn(GroupFeedController feed, {int pages = 6}) async {
      for (var i = 0; i < pages && feed.hasMore; i++) {
        await feed.loadMore();
      }
    }

    test('a post deleted and an author blocked: none skipped, none twice', () async {
      final server = PagedRows([
        for (var i = 1; i <= 9; i++)
          _card(
            'p$i',
            authorId: switch (i) {
              2 => groupsViewerId,
              3 || 7 => 'troll',
              _ => 'someone',
            },
          ),
      ]);
      final api = groupsApi({
        'GET /forum/threads': server.page,
        'DELETE /forum/threads/p2': (_) {
          server.remove('p2');
          return {'success': true};
        },
      });
      final timeline = groupsTimelineController(api);
      final feed = pagedOn(api, timeline);
      await feed.start();
      expect(ids(feed), ['p1', 'p2', 'p3']);
      expect(await timeline.deletePost(timeline.postById('p2')!), isNull);
      // The reader blocks troll: their posts leave the reader's list on the server too (p7 not read yet).
      server.remove('p3');
      server.remove('p7');
      BlockEvents.note('troll', blocked: true);
      expect(ids(feed), ['p1']);
      await readOn(feed);
      expect(ids(feed), ['p1', 'p4', 'p5', 'p6', 'p8', 'p9']);
    });

    test('a next page on its way when a post leaves is set aside and asked again', () async {
      final server = PagedRows([for (var i = 1; i <= 6; i++) _card('p$i', authorId: groupsViewerId)]);
      Completer<void>? gate;
      final api = groupsApi({
        'GET /forum/threads': (call) async {
          final waiting = gate;
          if (waiting != null && call.query['page'] != 1) await waiting.future;
          return server.page(call);
        },
        'DELETE /forum/threads/p1': (_) {
          server.remove('p1');
          return {'success': true};
        },
      });
      final timeline = groupsTimelineController(api);
      final feed = pagedOn(api, timeline);
      await feed.start();
      gate = Completer<void>();
      final more = feed.loadMore();
      await settleGroupsAsync();
      expect(await timeline.deletePost(timeline.postById('p1')!), isNull);
      gate.complete();
      gate = null;
      await more;
      expect(feed.loadingMore, isFalse);
      await readOn(feed);
      expect(ids(feed), ['p2', 'p3', 'p4', 'p5', 'p6']);
    });

    test('a post deleted while page 1 was on its way: left out, and the next page starts right', () async {
      final server = PagedRows([for (var i = 1; i <= 7; i++) _card('p$i', authorId: groupsViewerId)]);
      Completer<void>? gate;
      final api = groupsApi({
        'GET /forum/threads': (call) async {
          // What the list held when the read was served: the answer only arrives later.
          final answer = server.page(call);
          final waiting = gate;
          if (waiting != null) await waiting.future;
          return answer;
        },
        'DELETE /forum/threads/p2': (_) {
          server.remove('p2');
          return {'success': true};
        },
      });
      final timeline = groupsTimelineController(api);
      final feed = pagedOn(api, timeline);
      await feed.start();
      gate = Completer<void>();
      final reading = feed.refresh();
      await settleGroupsAsync();
      expect(await timeline.deletePost(timeline.postById('p2')!), isNull);
      gate.complete();
      gate = null;
      await reading;
      expect(ids(feed), ['p1', 'p3']);
      await readOn(feed);
      expect(ids(feed), ['p1', 'p3', 'p4', 'p5', 'p6', 'p7']);
    });

    List<Object?> pages(FakeApi api) => [for (final c in api.where('GET /forum/threads')) c.query['page']];

    test("a moderator's list keeps a blocked author's posts: they stay out however the next page is read", () async {
      // The forum's moderator view (SUPER_ADMIN, forum:moderate) has no block clause: the server keeps listing them.
      // The block still counts as a post that left (for any other reader it did), so the next page reads the end of
      // the list again; the blocked author's post must not come back with it, nor with a read from the top. (Probe PG.)
      final server = PagedRows([for (var i = 1; i <= 6; i++) _card('p$i', authorId: i == 3 ? 'troll' : 'someone')]);
      final api = groupsApi({'GET /forum/threads': server.page});
      final timeline = groupsTimelineController(api);
      final feed = pagedOn(api, timeline);
      await feed.start();
      BlockEvents.note('troll', blocked: true);
      expect(ids(feed), ['p1', 'p2']);
      await readOn(feed);
      expect(ids(feed), ['p1', 'p2', 'p4', 'p5', 'p6']);
      expect(timeline.postById('p3'), isNull);
      await feed.refresh();
      await readOn(feed);
      expect(ids(feed), ['p1', 'p2', 'p4', 'p5', 'p6']);
      expect(timeline.postById('p3'), isNull);
      // A post of someone blocked before its page was asked for keeps its place on the server: no page is read twice
      // for it.
      expect(pages(api), [1, 1, 2, 1, 2]);
    });

    test("in a moderator's list a repost of a blocked author's post and their previewed comment stay as the block "
        'left them', () async {
      final troll = {'id': 'troll', 'firstName': 'A', 'lastName': 'B', 'avatarUrl': null};
      final server = PagedRows([
        {
          ..._card('p1', authorId: 'someone'),
          'latestReply': {
            'id': 'r1',
            'author': troll,
            'excerpt': 'A comment.',
            'createdAt': '2026-12-03T07:00:00.000Z',
          },
        },
        {
          ..._card('p2', authorId: 'someone', words: ''),
          'original': timelineCard('o', author: troll, extra: const {'timeline': null}),
        },
        _card('p3', authorId: 'troll'),
        for (var i = 4; i <= 6; i++) _card('p$i', authorId: 'someone'),
      ]);
      final api = groupsApi({'GET /forum/threads': server.page});
      final timeline = groupsTimelineController(api);
      final feed = pagedOn(api, timeline);
      await feed.start();
      expect(feed.posts.first.latestReply, isNotNull);
      expect(feed.posts[1].original?.id, 'o');
      BlockEvents.note('troll', blocked: true);
      // As on Home's cards: their post leaves, the repost says its post is gone, their comment is not previewed.
      void blockedLeftOut() {
        expect(feed.posts.first.latestReply, isNull);
        expect(feed.posts[1].original, isNull);
        expect(feed.posts[1].repostGone, isTrue);
        expect(timeline.postById('o'), isNull);
      }

      expect(ids(feed), ['p1', 'p2']);
      blockedLeftOut();
      // The next page reads the end of the list again (the block counted as a post that left): the same.
      await readOn(feed);
      expect(ids(feed), ['p1', 'p2', 'p4', 'p5', 'p6']);
      blockedLeftOut();
    });

    for (final moderator in [false, true]) {
      test('a block while the next page is on its way: their post on it stays out, and the next page starts right '
          "(${moderator ? "a moderator's list, which keeps it" : "a member's list, which drops it"})", () async {
        final server = PagedRows([for (var i = 1; i <= 9; i++) _card('p$i', authorId: i == 5 ? 'troll' : 'someone')]);
        Completer<void>? gate;
        final api = groupsApi({
          'GET /forum/threads': (call) async {
            // What the list held when the read was served: the answer only arrives later.
            final answer = server.page(call);
            final waiting = gate;
            if (waiting != null) await waiting.future;
            return answer;
          },
        });
        final timeline = groupsTimelineController(api);
        final feed = pagedOn(api, timeline);
        await feed.start();
        gate = Completer<void>();
        final more = feed.loadMore();
        await settleGroupsAsync();
        // Page 2 was served before the block, and nothing of troll's is held yet.
        if (!moderator) server.remove('p5');
        BlockEvents.note('troll', blocked: true);
        gate.complete();
        gate = null;
        await more;
        expect(ids(feed), ['p1', 'p2', 'p3', 'p4', 'p6']);
        await readOn(feed);
        expect(ids(feed), ['p1', 'p2', 'p3', 'p4', 'p6', 'p7', 'p8', 'p9']);
        expect(timeline.postById('p5'), isNull);
        // Page 2 is read once more (for a member the list moved up), and never again for a post still listed.
        expect(pages(api), [1, 2, 2, 3]);
      });
    }

    test('an unblock lets the member back: their posts come with the next read', () async {
      final server = PagedRows([for (var i = 1; i <= 3; i++) _card('p$i', authorId: i == 2 ? 'troll' : 'someone')]);
      final api = groupsApi({'GET /forum/threads': server.page});
      final timeline = groupsTimelineController(api);
      final feed = pagedOn(api, timeline);
      await feed.start();
      BlockEvents.note('troll', blocked: true);
      expect(ids(feed), ['p1', 'p3']);
      BlockEvents.note('troll', blocked: false);
      await feed.refresh();
      expect(ids(feed), ['p1', 'p2', 'p3']);
    });
  });

  test('a disposed list hears the timeline no more', () async {
    final api = groupsApi({
      'GET /forum/threads': (_) => groupsPageJson([_card('a', authorId: 'x')], limit: 10),
    });
    final timeline = groupsTimelineController(api);
    final feed = GroupFeedController(repository: groupsRepositoryOn(api), timeline: timeline, slug: _fh);
    await feed.start();
    feed.dispose();
    // The timeline's next change must not reach it.
    BlockEvents.note('x', blocked: true);
    expect(timeline.postById('a'), isNull);
  });
}
