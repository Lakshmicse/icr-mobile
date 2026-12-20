// GROUPS.md §4.3 and decision 5: the timeline's controller keeps the posts a group's list read (`adopt`), so there
// is one copy of each post. A fresh read replaces Home's copy (keeping Home's reason and its whole words), every
// action patches the adopted copies, the post page answers them, a deletion, a block, an undone repost and a new photo
// reach them, and Home never draws them. Memberships go both ways through GroupEvents, and a follow takes the group
// repost box's "+ Follow" away.
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/features/account/members/block_events.dart';
import 'package:icr_mobile/features/feed/feed_models.dart';
import 'package:icr_mobile/features/feed/forum_json.dart';
import 'package:icr_mobile/features/forum/follow_events.dart';
import 'package:icr_mobile/features/groups/data/group_models.dart';
import 'package:icr_mobile/features/groups/group_events.dart';
import 'package:icr_mobile/features/timeline/data/timeline_models.dart';
import 'package:icr_mobile/features/timeline/timeline_controller.dart';

import 'helpers/account_harness.dart';
import 'helpers/feed_fixtures.dart' show member, timelineCard, timelinePage;
import 'helpers/groups_harness.dart';

const _me = groupsViewerId;
const _forum = ForumJson(apiBase: 'http://api.test/api/v1', viewerId: _me);

/// A group's card of post [id] as the group's list sends it (no `timeline` reason).
FeedPost _groupCopy(String id, {int likes = 0, String kind = 'POST', Map<String, Object?> extra = const {}}) =>
    _forum.post(
      timelineCard(
        id,
        kind: kind,
        likes: likes,
        reactions: likes > 0 ? {'LIKE': likes} : const {},
        extra: {
          'timeline': null,
          'group': {'kind': 'GROUP', 'id': 'g1', 'name': 'Group', 'slug': 'group-1', 'private': false},
          ...extra,
        },
      ).cast<String, dynamic>(),
    );

void main() {
  late List<GroupStandingChange> events;
  late StreamSubscription<GroupStandingChange> listening;

  setUp(() {
    events = [];
    listening = GroupEvents.stream.listen(events.add);
  });

  tearDown(() => listening.cancel());

  /// A started timeline whose page 1 holds [rows] (and its "Groups you may like", [groups]).
  Future<(TimelineController, FakeApi)> started(
    List<Map<String, Object?>> rows, {
    List<Map<String, Object?>> groups = const [],
    Map<String, ApiHandler> routes = const {},
  }) async {
    final api = groupsApi({
      'GET /timeline': (_) => timelinePage(rows),
      'GET /groups/suggestions': (_) => groups,
      ...routes,
    });
    final timeline = groupsTimelineController(api);
    await timeline.start();
    await settleGroupsAsync();
    return (timeline, api);
  }

  test("a group's posts: answered by postById, never drawn by Home; adopt notifies once", () async {
    final (timeline, _) = await started([timelineCard('home-1')]);
    var told = 0;
    timeline.addListener(() => told++);
    timeline.adopt([_groupCopy('g-1'), _groupCopy('g-2')]);
    expect(told, 1);
    expect(timeline.postById('g-1')?.group?.slug, 'group-1');
    expect(timeline.postById('g-2'), isNotNull);
    expect([for (final p in timeline.posts) p.id], ['home-1']);
    expect([for (final e in timeline.entries.whereType<TimelinePostEntry>()) e.post.id], ['home-1']);
    timeline.adopt(const []);
    expect(told, 1);
  });

  test("one copy: a fresh read replaces Home's, keeping its reason; a Like on either is the other's", () async {
    final (timeline, api) = await started(
      [
        timelineCard('shared', likes: 1, reactions: {'LIKE': 1}, source: 'CONNECTION'),
      ],
      routes: {
        'POST /forum/threads/shared/vote': (_) => {'value': 1, 'reaction': 'LIKE', 'changed': 1},
        'GET /timeline/updates': (_) => {'newPosts': 0},
      },
    );
    expect(timeline.posts.single.reactions, 1);
    timeline.adopt([_groupCopy('shared', likes: 5)]);
    final home = timeline.posts.single;
    expect(home.reactions, 5);
    expect(home.reason?.source, TimelineSource.connection);
    expect(home.group?.slug, 'group-1');
    // A Like given on the group's card (the same id) shows on Home's at once.
    expect(await timeline.toggleLike(_groupCopy('shared')), isNull);
    expect(timeline.posts.single.myReaction, ReactionKind.like);
    expect(timeline.posts.single.reactions, 6);
    // Home reads page 1 again without it: the group's copy kept the Like.
    api.routes['GET /timeline'] = (_) => timelinePage([timelineCard('other')]);
    await timeline.refresh();
    expect(timeline.posts.single.id, 'other');
    final kept = timeline.postById('shared');
    expect(kept?.myReaction, ReactionKind.like);
    expect(kept?.reactions, 6);
    // The group copy took Home's ranking with it; the group's look draws no line above a post anyway.
    expect(kept?.reason?.source, TimelineSource.connection);
  });

  test('a read holding only the excerpt keeps the whole words the controller already had', () async {
    final (timeline, _) = await started(
      const [],
      routes: {
        'GET /forum/threads/slug-d1': (_) => {
          ...timelineCard('d1', kind: 'DISCUSSION', extra: const {'timeline': null}),
          'bodyHtml': '<p>The whole words of the discussion.</p>',
        },
      },
    );
    timeline.adopt([_groupCopy('d1', kind: 'DISCUSSION')]);
    expect(timeline.postById('d1')?.hasWholeText, isFalse);
    expect(await timeline.loadWholeText(timeline.postById('d1')!), isNull);
    expect(timeline.postById('d1')?.bodyHtml, '<p>The whole words of the discussion.</p>');
    timeline.adopt([_groupCopy('d1', kind: 'DISCUSSION', likes: 3)]);
    final again = timeline.postById('d1')!;
    expect(again.reactions, 3);
    expect(again.bodyHtml, '<p>The whole words of the discussion.</p>');
    expect(again.body, 'The whole words of the discussion.');
  });

  test('a deleted post leaves, and a later read of it is not kept', () async {
    final (timeline, _) = await started(
      const [],
      routes: {
        'DELETE /forum/threads/mine': (_) => {'success': true},
      },
    );
    timeline.adopt([
      _groupCopy('mine', extra: {'author': member(_me, 'Bhavna Buyer')}),
    ]);
    expect(await timeline.deletePost(timeline.postById('mine')!), isNull);
    expect(timeline.postById('mine'), isNull);
    timeline.adopt([_groupCopy('mine')]);
    expect(timeline.postById('mine'), isNull);
  });

  test("a block takes the member's posts away; a wordless repost of theirs says it is gone", () async {
    final (timeline, _) = await started(const []);
    final original = timelineCard('orig', author: member('troll', 'Tro Ll'), extra: const {'timeline': null});
    timeline.adopt([
      _groupCopy('by-troll', extra: {'author': member('troll', 'Tro Ll')}),
      _groupCopy('repost', extra: {'author': member('friend', 'Fri End'), 'original': original}),
      _groupCopy('fine', extra: {'author': member('friend', 'Fri End')}),
    ]);
    expect(timeline.postById('orig'), isNotNull);
    BlockEvents.note('troll', blocked: true);
    expect(timeline.postById('by-troll'), isNull);
    expect(timeline.postById('orig'), isNull);
    final repost = timeline.postById('repost')!;
    expect(repost.original, isNull);
    expect(repost.repostGone, isTrue);
    expect(timeline.postById('fine'), isNotNull);
  });

  test("Undo repost takes the reader's own wordless repost away", () async {
    final (timeline, api) = await started(
      const [],
      routes: {
        'DELETE /forum/threads/my-repost': (_) => {'success': true},
      },
    );
    timeline.adopt([
      _groupCopy(
        'my-repost',
        extra: {
          'author': member(_me, 'Bhavna Buyer'),
          'original': timelineCard('first', extra: const {'timeline': null, 'myRepostId': 'my-repost'}),
        },
      ),
    ]);
    expect(timeline.postById('first')?.myRepostId, 'my-repost');
    expect(await timeline.undoRepost(timeline.postById('my-repost')!), isNull);
    expect(api.count('DELETE /forum/threads/my-repost'), 1);
    expect(timeline.postById('my-repost'), isNull);
  });

  test("a wordless repost's original is a fresh copy of that post too", () async {
    final (timeline, _) = await started([
      timelineCard(
        'w',
        source: 'FOLLOWING',
        author: member('friend', 'Fri End'),
        extra: {
          'original': timelineCard('o', likes: 1, reactions: {'LIKE': 1}, extra: const {'timeline': null}),
        },
      ),
    ]);
    expect(timeline.posts.single.original?.reactions, 1);
    timeline.adopt([_groupCopy('o', likes: 7)]);
    final home = timeline.posts.single;
    expect(home.original?.reactions, 7);
    expect(home.reason?.source, TimelineSource.following);
    expect(timeline.postById('o')?.reactions, 7);
  });

  group("a group's post read by its slug keeps what only the group's list knows (decision 5, §2.3.6, §2.3.7)", () {
    const comment = {
      'id': 'c1',
      'author': {'id': 'u-c', 'firstName': 'Com', 'lastName': 'Menter', 'avatarUrl': null, 'reputation': 0},
      'excerpt': 'The newest comment.',
      'createdAt': '2026-12-03T05:00:00.000Z',
    };

    /// The group's list copy of the reader's own post [id] (not on Home): the reader's Like and save, the newest comment
    /// previewed, the reader's instant repost and its impressions. A discussion holds only the list's excerpt.
    FeedPost listed(String id, {String kind = 'POST'}) => _groupCopy(
      id,
      kind: kind,
      likes: 2,
      extra: {
        'author': member(_me, 'Bhavna Buyer'),
        'myVote': 1,
        'myReaction': 'LIKE',
        'saved': true,
        'latestReply': comment,
        'myRepostId': 'r1',
        'impressions': 7,
      },
    );

    /// [id] as its own page (`GET /forum/threads/:slug`, `toForumThread`) sends it, the words whole: none of the list's
    /// `latestReply`, `myRepostId` and `impressions` (thread_sarah.json has none either). An edit's answer (`PATCH`)
    /// also lacks the reader's own state: no reaction, not saved, every reaction counted as a Like.
    Map<String, Object?> thread(
      String id, {
      String kind = 'POST',
      String words = 'The whole words.',
      bool edit = false,
    }) {
      final card = {
        ...timelineCard(
          id,
          kind: kind,
          words: words,
          likes: 2,
          reactions: edit ? const {'LIKE': 2} : const {'LIKE': 1, 'INSIGHTFUL': 1},
          myReaction: edit ? null : 'LIKE',
          author: member(_me, 'Bhavna Buyer'),
        ),
        'saved': !edit,
        'group': {'kind': 'GROUP', 'id': 'g1', 'name': 'Group', 'slug': 'group-1', 'private': false},
        'bodyHtml': '<p>$words</p>',
        'canEdit': true,
      }..removeWhere((key, _) => const {'latestReply', 'myRepostId', 'impressions', 'timeline'}.contains(key));
      return card;
    }

    void expectListFacts(TimelineController timeline, String id, {required String words, required String why}) {
      final post = timeline.postById(id)!;
      expect(post.bodyHtml, '<p>$words</p>', reason: "$why: the read's whole words");
      expect(post.latestReply?.id, 'c1', reason: '$why: the previewed comment');
      expect(post.latestReply?.excerpt, 'The newest comment.', reason: why);
      expect(post.myRepostId, 'r1', reason: '$why: "Undo repost"');
      expect(post.impressions, 7, reason: '$why: "7 impressions"');
    }

    test('"… more" on its excerpt, then its page read afresh: the card keeps them', () async {
      final (timeline, api) = await started(
        const [],
        routes: {'GET /forum/threads/slug-d': (_) => thread('d', kind: 'DISCUSSION')},
      );
      timeline.adopt([listed('d', kind: 'DISCUSSION')]);
      expect(timeline.postById('d')?.hasWholeText, isFalse);
      expect(await timeline.loadWholeText(timeline.postById('d')!), isNull);
      expectListFacts(timeline, 'd', words: 'The whole words.', why: '"… more"');
      expect(await timeline.postBySlug('slug-d', fresh: true), isNotNull);
      expect(api.count('GET /forum/threads/slug-d'), 2);
      expectListFacts(timeline, 'd', words: 'The whole words.', why: 'the post page read it again');
      // What the read knows stays the read's: the reader's reaction, the counts by kind.
      final read = timeline.postById('d')!;
      expect(read.myReaction, ReactionKind.like);
      expect(read.reactionCounts, {ReactionKind.like: 1, ReactionKind.insightful: 1});
      // The copy the post page opens on is the same one.
      expect((await timeline.postBySlug('slug-d'))?.impressions, 7);
    });

    test("Edit post's whole read (`fullPost`), then a cancel: the card keeps them", () async {
      final (timeline, _) = await started(
        const [],
        routes: {'GET /forum/threads/slug-p': (_) => thread('p', words: 'A post of a few words.')},
      );
      timeline.adopt([listed('p')]);
      expect(await timeline.fullPost(timeline.postById('p')!), isNotNull);
      expectListFacts(timeline, 'p', words: 'A post of a few words.', why: 'the composer read it whole');
    });

    test('an edit saved, its whole read first: the card keeps them, with the new words', () async {
      final (timeline, _) = await started(
        const [],
        routes: {
          'GET /forum/threads/slug-p': (_) => thread('p', words: 'A post of a few words.'),
          'PATCH /forum/threads/p': (_) => thread('p', words: 'Edited words.', edit: true),
        },
      );
      timeline.adopt([listed('p')]);
      await timeline.fullPost(timeline.postById('p')!);
      final saved = await timeline.updatePost(
        timeline.postById('p')!,
        const PostDraft(bodyHtml: '<p>Edited words.</p>'),
      );
      expect(saved.error, isNull);
      expectListFacts(timeline, 'p', words: 'Edited words.', why: 'the edit saved');
      expect(timeline.postById('p')?.myReaction, ReactionKind.like);
    });

    test(
      "an edit saved on a post never read whole: the card keeps them, and the reader's own reaction and save",
      () async {
        final (timeline, api) = await started(
          const [],
          routes: {'PATCH /forum/threads/p': (_) => thread('p', words: 'Edited words.', edit: true)},
        );
        timeline.adopt([listed('p')]);
        final saved = await timeline.updatePost(
          timeline.postById('p')!,
          const PostDraft(bodyHtml: '<p>Edited words.</p>'),
        );
        expect(saved.error, isNull);
        expectListFacts(timeline, 'p', words: 'Edited words.', why: 'the edit saved');
        final p = timeline.postById('p')!;
        expect(p.myReaction, ReactionKind.like, reason: "the answer has no reaction of the reader's");
        expect(p.saved, isTrue, reason: 'the answer says nothing is saved');
        expect(p.reactionCounts, {ReactionKind.like: 2});
        // Its "… more" and a link to it need no read: the copy kept holds the words whole.
        expect((await timeline.postBySlug('slug-p'))?.bodyHtml, '<p>Edited words.</p>');
        expect(api.count('GET /forum/threads/slug-p'), 0);
      },
    );

    test("a post with nothing previewed gets nothing invented; Home's own copy is still answered first", () async {
      final (timeline, _) = await started(
        [timelineCard('h', source: 'CONNECTION')],
        routes: {'GET /forum/threads/slug-q': (_) => thread('q'), 'GET /forum/threads/slug-h': (_) => thread('h')},
      );
      timeline.adopt([_groupCopy('q')]);
      await timeline.postBySlug('slug-q', fresh: true);
      final q = timeline.postById('q')!;
      expect(q.latestReply, isNull);
      expect(q.myRepostId, isNull);
      expect(q.impressions, isNull);
      await timeline.postBySlug('slug-h', fresh: true);
      expect(identical(timeline.postById('h'), timeline.posts.single), isTrue);
      expect((await timeline.postBySlug('slug-h'))?.reason?.source, TimelineSource.connection);
    });
  });

  test("the reader's new photo and name reach the group's copies", () async {
    final (timeline, _) = await started(const []);
    timeline.adopt([
      _groupCopy('mine', extra: {'author': member(_me, 'Bhavna Buyer')}),
    ]);
    timeline.restampViewer(const FeedAuthor(id: _me, name: 'Bhavna B.', photo: FeedPicture.asset('a.jpg')));
    final mine = timeline.postById('mine')!;
    expect(mine.author.name, 'Bhavna B.');
    expect(mine.author.photo?.asset, 'a.jpg');
  });

  group('GroupEvents (§4.3 items 7, 8)', () {
    final row = {
      ...groupCardJson('g9', 'Ninth', slug: 'ninth-9'),
      'score': 5,
      'reason': {'signal': 'POPULAR'},
    };

    test("a change in the groups feature sets Home's row; the timeline's own is skipped", () async {
      final (timeline, _) = await started(const [], groups: [row]);
      var told = 0;
      timeline.addListener(() => told++);
      GroupEvents.changed(
        const GroupStandingChange(slug: 'ninth-9', standing: GroupStanding.active, source: GroupEventSource.groups),
      );
      expect(timeline.groups.single.state, GroupJoinState.joined);
      expect(told, 1);
      GroupEvents.changed(
        const GroupStandingChange(slug: 'ninth-9', standing: GroupStanding.requested, source: GroupEventSource.groups),
      );
      expect(timeline.groups.single.state, GroupJoinState.requested);
      GroupEvents.changed(const GroupStandingChange(slug: 'ninth-9', source: GroupEventSource.timeline));
      expect(timeline.groups.single.state, GroupJoinState.requested);
      GroupEvents.changed(
        const GroupStandingChange(slug: 'ninth-9', standing: GroupStanding.invited, source: GroupEventSource.groups),
      );
      expect(timeline.groups.single.state, GroupJoinState.none);
      // Another group's change, or the same state again, tells nobody.
      final before = told;
      GroupEvents.changed(
        const GroupStandingChange(slug: 'other', standing: GroupStanding.active, source: GroupEventSource.groups),
      );
      GroupEvents.changed(const GroupStandingChange(slug: 'ninth-9', source: GroupEventSource.groups));
      expect(told, before);
    });

    test("Home's Join and Leave tell the groups feature; a refusal tells nobody", () async {
      var outcome = 'JOINED';
      var refuse = false;
      final (timeline, _) = await started(
        const [],
        groups: [row],
        routes: {
          'POST /groups/ninth-9/join': (_) => refuse
              ? ApiReply.refusal(409, 'Already a member of this group.', code: 'GROUP.ALREADY_MEMBER')
              : {'outcome': outcome},
          'POST /groups/ninth-9/leave': (_) => groupsWritten('leave.json'),
        },
      );
      expect(await timeline.joinGroup(timeline.groups.single), isNull);
      expect(events.single.standing, GroupStanding.active);
      expect(events.single.role, GroupRole.member);
      expect(events.single.source, GroupEventSource.timeline);
      expect(await timeline.leaveGroup(timeline.groups.single), isNull);
      expect(events.last.standing, isNull);
      expect(events.last.slug, 'ninth-9');
      outcome = 'REQUESTED';
      expect(await timeline.joinGroup(timeline.groups.single), isNull);
      expect(events.last.standing, GroupStanding.requested);
      expect(events.last.role, isNull);
      refuse = true;
      final count = events.length;
      expect(await timeline.joinGroup(timeline.groups.single), 'Already a member of this group.');
      expect(events, hasLength(count));
    });
  });

  group("the repost box's + Follow (§4.3 item 9)", () {
    Map<String, Object?> boxed(String id, {String by = 'author-x'}) => timelineCard(
      id,
      source: 'CONNECTION',
      extra: {
        'repostOf': {
          'id': 'orig-$id',
          'slug': 'orig-$id',
          'title': 'Original',
          'excerpt': 'The original.',
          'kind': 'POST',
          'createdAt': '2026-11-20T10:00:00.000Z',
          'author': member(by, 'Aut Hor'),
        },
      },
    );

    test('a follow anywhere takes it away, on a repost and inside a wordless repost of one', () async {
      final (timeline, api) = await started(
        [
          boxed('r1'),
          timelineCard(
            'w1',
            source: 'FOLLOWING',
            author: member('friend', 'Fri End'),
            extra: {
              'original': {...boxed('r2'), 'timeline': null},
            },
          ),
        ],
        routes: {
          'POST /members/author-x/follow': (_) => {'following': true},
        },
      );
      expect(timeline.posts[0].repostOf?.showFollow, isTrue);
      expect(timeline.posts[1].original?.repostOf?.showFollow, isTrue);
      expect(await timeline.setFollowing(timeline.posts[0].repostOf!.author, true), isNull);
      expect(api.count('POST /members/author-x/follow'), 1);
      expect(timeline.posts[0].repostOf?.showFollow, isFalse);
      expect(timeline.posts[1].original?.repostOf?.showFollow, isFalse);
      // An unfollow made elsewhere brings it back; the boxed post keeps everything else.
      FollowEvents.note('author-x', follows: false);
      expect(timeline.posts[0].repostOf?.showFollow, isTrue);
      expect(timeline.posts[0].repostOf?.title, 'Original');
    });
  });
}
