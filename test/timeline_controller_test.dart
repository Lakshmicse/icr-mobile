// The Home timeline's controller (HOME_TIMELINE.md §1.6–§1.15): paging with asOf, de-duplication and late answers;
// the panels that take a card's place; optimistic reactions; reposts; polls; signals; the server probe; batched
// relations; the new-posts check; blocks and follows made elsewhere; comments; the rows between posts.
import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart' show RequestOptions;
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/features/account/members/block_events.dart';
import 'package:icr_mobile/features/feed/feed_models.dart';
import 'package:icr_mobile/features/forum/follow_events.dart';
import 'package:icr_mobile/features/forum/forum_models.dart' show ForumAttachment, ReportReason;
import 'package:icr_mobile/features/timeline/data/timeline_models.dart';
import 'package:icr_mobile/features/timeline/timeline_controller.dart';

import 'helpers/feed_fixtures.dart';

/// Timers the test ticks by hand: the 5 s signals flush and the 60 s new-posts check. The 10 ms relations window
/// stays a real timer.
class ManualTimers extends TimelineTimers {
  ManualTimers();

  final List<ManualTimer> made = [];

  @override
  Timer periodic(Duration every, void Function() tick) {
    final timer = ManualTimer(every, tick);
    made.add(timer);
    return timer;
  }

  /// Runs every live timer of [every] once.
  void tick(Duration every) {
    for (final t in [...made]) {
      if (t.every == every && t.isActive) t.callback();
    }
  }

  bool running(Duration every) => made.any((t) => t.every == every && t.isActive);
}

class ManualTimer implements Timer {
  ManualTimer(this.every, this.callback);

  final Duration every;
  final void Function() callback;
  bool _active = true;

  @override
  void cancel() => _active = false;

  @override
  bool get isActive => _active;

  @override
  int get tick => 0;
}

/// Lets queued answers and microtasks run.
Future<void> settle() async {
  for (var i = 0; i < 20; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

/// Past the 10 ms window that gathers relation asks.
Future<void> afterRelationWindow() => Future<void>.delayed(const Duration(milliseconds: 40));

(int, String) refusal(int status, String message, {String? code}) =>
    (status, jsonEncode({'statusCode': status, 'message': message, 'code': ?code}));

void main() {
  late DateTime now;
  late ManualTimers timers;
  final controllers = <TimelineController>[];

  setUp(() {
    now = DateTime.utc(2026, 12, 1, 8);
    timers = ManualTimers();
  });

  tearDown(() {
    for (final c in controllers) {
      c.dispose();
    }
    controllers.clear();
  });

  TimelineController controllerOn(FakeForum api, {String viewerId = timelineViewerId, SeenPosts? seen}) {
    final c = TimelineController(
      timelineRepositoryOn(api, viewerId: viewerId),
      clock: () => now,
      timers: timers,
      seen: seen ?? SeenPosts(),
    );
    controllers.add(c);
    return c;
  }

  Map<String, Handler> feed(List<Map<String, Object?>> page1, {bool hasNext = false}) => {
    ...timelineQuietRoutes(),
    'GET /timeline': (_) => timelinePage(page1, hasNext: hasNext),
  };

  group('paging', () {
    test('page 1 fixes asOf; the next page sends it back and repeats are dropped', () async {
      final api = FakeForum({
        ...timelineQuietRoutes(),
        'GET /timeline': (o) => switch (o.queryParameters['page']) {
          1 => timelinePage([timelineCard('a'), timelineCard('b')], hasNext: true),
          2 => timelinePage([timelineCard('b'), timelineCard('c')], page: 2, hasNext: false),
          _ => timelinePage(const []),
        },
      });
      final c = controllerOn(api);
      await c.start();
      expect(c.posts.map((p) => p.id), ['a', 'b']);
      expect(c.asOf, DateTime.parse('2026-12-01T07:29:49.376Z'));
      expect(c.hasMore, isTrue);
      await c.loadMore();
      expect(c.posts.map((p) => p.id), ['a', 'b', 'c'], reason: 'b came twice and is kept once, where it was');
      expect(c.hasMore, isFalse);
      final second = api.to('GET', '/timeline').last.queryParameters;
      expect(second['page'], 2);
      expect(second['limit'], 10);
      expect(second['asOf'], '2026-12-01T07:29:49.376Z');
      await c.loadMore();
      expect(api.to('GET', '/timeline'), hasLength(2), reason: 'nothing more to read');
    });

    test('an answer that arrives after a newer read began is dropped', () async {
      final slow = Completer<Object?>();
      var reads = 0;
      final api = FakeForum({
        ...timelineQuietRoutes(),
        'GET /timeline': (_) => ++reads == 1 ? slow.future : timelinePage([timelineCard('fresh')]),
      });
      final c = controllerOn(api);
      final first = c.refresh();
      await settle();
      await c.refresh();
      expect(c.posts.map((p) => p.id), ['fresh']);
      slow.complete(timelinePage([timelineCard('stale')]));
      await first;
      expect(c.posts.map((p) => p.id), ['fresh']);
      expect(c.loading, isFalse);
    });

    test('an error with nothing on screen is the error state; an empty feed is the empty state', () async {
      final failing = controllerOn(
        FakeForum({...timelineQuietRoutes(), 'GET /timeline': (_) => refusal(500, 'The timeline is resting.')}),
      );
      await failing.start();
      expect(failing.error, 'The timeline is resting.');
      expect(failing.isEmpty, isFalse);
      final empty = controllerOn(FakeForum(feed(const [])));
      await empty.start();
      expect(empty.error, isNull);
      expect(empty.isEmpty, isTrue);
    });

    test('a failed next page waits before the scroll may ask again', () async {
      var failing = true;
      final api = FakeForum({
        ...timelineQuietRoutes(),
        'GET /timeline': (o) => o.queryParameters['page'] == 1
            ? timelinePage([timelineCard('a')], hasNext: true)
            : failing
            ? refusal(500, 'No.')
            : timelinePage([timelineCard('b')], page: 2),
      });
      final c = controllerOn(api);
      await c.start();
      await c.loadMore();
      await c.loadMore();
      expect(api.to('GET', '/timeline'), hasLength(2), reason: 'the second ask waits out the pause');
      failing = false;
      now = now.add(TimelineController.loadMoreRetryAfter);
      await c.loadMore();
      expect(c.posts.map((p) => p.id), ['a', 'b']);
    });
  });

  group('the rows between posts', () {
    test('each sits after its post, only with something in it', () async {
      final api = FakeForum({
        ...feed([for (var i = 0; i < 15; i++) timelineCard('p$i')]),
        'GET /timeline/rails': (_) => timelineFixture('timeline-rails.json'),
        'GET /network/suggestions': (_) => timelineFixture('network-suggestions.json'),
        'GET /groups/suggestions': (_) => const <Object>[],
      });
      final c = controllerOn(api);
      await c.start();
      await settle();
      final shape = [
        for (final e in c.entries)
          switch (e) {
            TimelinePostEntry(:final index) => '$index',
            TimelineModuleEntry(:final kind) => kind.name,
          },
      ];
      expect(shape, [
        '0', 'jobs', '1', '2', 'people', '3', '4', 'learning', '5', '6', '7', '8', '9', 'marketplace', //
        '10', '11', '12', '13', 'mentors', '14',
      ]);
      expect(c.people, hasLength(5));
      expect(api.to('GET', '/network/suggestions').single.queryParameters, {'limit': 8});
      expect(api.to('GET', '/groups/suggestions').single.queryParameters, {'limit': 3});
    });

    test('a row that fails is left out; the feed is not held up', () async {
      final api = FakeForum({
        ...feed([for (var i = 0; i < 3; i++) timelineCard('p$i')]),
        'GET /timeline/rails': (_) => refusal(500, 'No rails.'),
      });
      final c = controllerOn(api);
      await c.start();
      await settle();
      expect(c.rails, isEmpty);
      expect(c.entries.whereType<TimelineModuleEntry>(), isEmpty);
      expect(c.error, isNull);
    });

    test('connect reads Pending at once; an invitation already out counts as sent', () async {
      final api = FakeForum({
        ...feed(const []),
        'GET /network/suggestions': (_) => timelineFixture('network-suggestions.json'),
        'POST /network/invitations': (o) => (o.data as Map)['userId'] == 'cmuwohiby000rmyaswygfl99c'
            ? refusal(409, 'You have already invited this member.', code: 'NETWORK.ALREADY_INVITED')
            : {
                'outcome': 'SENT',
                'relation': {'state': 'INVITED_BY_ME', 'degree': null, 'invitationId': 'inv-1'},
              },
      });
      final c = controllerOn(api);
      await c.start();
      await settle();
      final first = c.people.first;
      final pending = c.connect(first.id);
      expect(c.people.first.state, ConnectState.pending, reason: 'shown before the API answers');
      expect(await pending, isNull);
      expect(c.people.first.state, ConnectState.pending);
      expect(c.people.first.invitationId, 'inv-1');
      expect(c.relationOf(first.id)?.state, RelationState.invitedByMe);
      expect(await c.connect('cmuwohiby000rmyaswygfl99c'), isNull);
      expect(c.people[1].state, ConnectState.pending);
    });

    test('join: Joined at once, Requested where the managers decide', () async {
      final api = FakeForum({
        ...feed(const []),
        'GET /groups/suggestions': (_) => timelineFixture('groups-suggestions.json'),
        'POST /groups/ai-development-group-61d439/join': (_) => {'outcome': 'REQUESTED', 'group': {}},
      });
      final c = controllerOn(api);
      await c.start();
      await settle();
      final joining = c.joinGroup(c.groups.single);
      expect(c.groups.single.state, GroupJoinState.joined);
      expect(await joining, isNull);
      expect(c.groups.single.state, GroupJoinState.requested, reason: "the API's outcome settles it");
    });
  });

  group('panels in place of a card', () {
    test('the X: a panel at once, Undo brings the card back', () async {
      final api = FakeForum({
        ...feed([timelineCard('a'), timelineCard('b')]),
        'POST /timeline/hides': (_) => {'hidden': true},
        'DELETE /timeline/hides/a': (_) => {'hidden': false},
      });
      final c = controllerOn(api);
      await c.start();
      final a = c.posts.first;
      final hiding = c.hide(a);
      expect(c.panelOf(a), PostPanel.hidden);
      expect(c.panelBusy(a), isTrue);
      expect(await hiding, isNull);
      expect(c.panelBusy(a), isFalse);
      expect(api.to('POST', '/timeline/hides').single.data, {'threadId': 'a'});
      expect(c.posts.map((p) => p.id), ['a', 'b'], reason: 'the panel keeps the card\'s place');
      expect(await c.undoHide(a), isNull);
      expect(c.panelOf(a), isNull);
      expect(api.to('DELETE', '/timeline/hides/a'), hasLength(1));
    });

    test('a failed hide brings the card back and says so', () async {
      final api = FakeForum({
        ...feed([timelineCard('a')]),
        'POST /timeline/hides': (_) => refusal(404, 'Gone.'),
      });
      final c = controllerOn(api);
      await c.start();
      expect(await c.notInterested(c.posts.first), TimelineController.hideFailed);
      expect(c.panelOf(c.posts.first), isNull);
    });

    test("never on the reader's own post", () async {
      final api = FakeForum(feed([timelineCard('mine', author: member(timelineViewerId, 'Vivek Vendor'))]));
      final c = controllerOn(api);
      await c.start();
      expect(await c.hide(c.posts.single), isNull);
      expect(c.panelOf(c.posts.single), isNull);
      expect(api.to('POST', '/timeline/hides'), isEmpty);
    });

    test('Hide posts by: every card by the author, and their posts on later pages', () async {
      final asha = member('u-asha', 'Asha Menon');
      final api = FakeForum({
        ...timelineQuietRoutes(),
        'GET /timeline': (o) => o.queryParameters['page'] == 1
            ? timelinePage([
                timelineCard('a1', author: asha),
                timelineCard('x'),
                timelineCard('a2', author: asha),
              ], hasNext: true)
            : timelinePage([timelineCard('a3', author: asha), timelineCard('y')], page: 2),
        'POST /timeline/mutes': (_) => {'muted': true},
        'DELETE /timeline/mutes/u-asha': (_) => {'muted': false},
      });
      final c = controllerOn(api);
      await c.start();
      expect(await c.mute(c.posts.first), isNull);
      expect(api.to('POST', '/timeline/mutes').single.data, {'authorId': 'u-asha'});
      expect([for (final p in c.posts) c.panelOf(p)], [PostPanel.muted, null, PostPanel.muted]);
      expect(c.mutedAuthorOf(c.posts.first)?.name, 'Asha Menon');
      await c.loadMore();
      expect(c.posts.map((p) => p.id), ['a1', 'x', 'a2', 'y'], reason: "a later page's post by them is left out");
      expect(await c.undoMute(c.posts.last), isNull, reason: 'Undo on a card not by them does nothing');
      expect(await c.undoMute(c.posts.first), isNull);
      expect([for (final p in c.posts) c.panelOf(p)], everyElement(isNull));
    });

    test('a report: the reported panel, sent as the original on a wordless repost', () async {
      final original = timelineCard('orig', author: member('u-o', 'Kiran Rao'))..remove('timeline');
      final api = FakeForum({
        ...feed([
          timelineCard('rp', words: '', extra: {'original': original}),
        ]),
        'POST /forum/reports': (_) => {'id': 'r1', 'status': 'PENDING'},
      });
      final c = controllerOn(api);
      await c.start();
      final item = c.posts.single;
      expect(await c.reportPost(item, ReportReason.abuse, note: 'Rude.'), isNull);
      expect(api.to('POST', '/forum/reports').single.data, {'threadId': 'orig', 'reason': 'ABUSE', 'note': 'Rude.'});
      expect(c.panelOf(item), PostPanel.reported);
    });
  });

  group('reactions', () {
    test('shown at once with LinkedIn counts, put back on a refusal with its sentence', () async {
      var refuse = false;
      final api = FakeForum({
        ...feed([
          timelineCard('a', likes: 3, reactions: {'LIKE': 3}),
        ]),
        'POST /forum/threads/a/vote': (_) =>
            refuse ? refusal(400, 'reaction must be one of the following values') : {'value': 1, 'reaction': 'LOVE'},
        'DELETE /forum/threads/a/vote': (_) => {'value': 0, 'reaction': null},
      });
      final c = controllerOn(api);
      await c.start();
      final reacting = c.react(c.posts.single, ReactionKind.love);
      expect(c.posts.single.myReaction, ReactionKind.love);
      expect(c.posts.single.reactions, 4);
      expect(c.posts.single.reactionCounts, {ReactionKind.like: 3, ReactionKind.love: 1});
      expect(await reacting, isNull);
      expect(api.to('POST', '/forum/threads/a/vote').single.data, {'value': 1, 'reaction': 'LOVE'});

      refuse = true;
      final changing = c.react(c.posts.single, ReactionKind.funny);
      expect(c.posts.single.reactions, 4, reason: 'changing kind keeps the total');
      expect(c.posts.single.reactionCounts, {ReactionKind.like: 3, ReactionKind.funny: 1});
      expect(await changing, 'reaction must be one of the following values');
      expect(c.posts.single.myReaction, ReactionKind.love, reason: 'put back');
      expect(c.posts.single.reactionCounts, {ReactionKind.like: 3, ReactionKind.love: 1});

      expect(await c.toggleLike(c.posts.single), isNull, reason: 'a tap with a reaction takes it back');
      expect(c.posts.single.myReaction, isNull);
      expect(c.posts.single.reactions, 3);
    });

    test('a wordless repost reacts on the original, wherever the original shows', () async {
      final original = timelineCard('orig', likes: 1, reactions: {'LIKE': 1});
      final api = FakeForum({
        ...feed([
          timelineCard('rp', words: '', extra: {'original': original..remove('timeline')}),
          timelineCard('orig', likes: 1, reactions: {'LIKE': 1}),
        ]),
        'POST /forum/threads/orig/vote': (_) => {'value': 1, 'reaction': 'LIKE'},
      });
      final c = controllerOn(api);
      await c.start();
      expect(await c.toggleLike(c.posts.first), isNull);
      expect(api.to('POST', '/forum/threads/orig/vote'), hasLength(1));
      expect(c.posts.first.original!.myReaction, ReactionKind.like);
      expect(c.posts.last.myReaction, ReactionKind.like);
      expect(c.posts.last.reactions, 2);
    });

    test("the reader's own post awaiting review takes no reaction yet", () async {
      final api = FakeForum(
        feed([
          timelineCard('p', extra: {'moderation': 'PENDING'}),
        ]),
      );
      final c = controllerOn(api);
      await c.start();
      expect(await c.toggleLike(c.posts.single), TimelineController.reactionsOpenAfterApproval);
      expect(api.calls.where((call) => call.contains('/vote')), isEmpty);
    });
  });

  group('reposts and polls', () {
    test('Repost instantly marks the original; Undo deletes the repost and its card', () async {
      final api = FakeForum({
        ...feed([timelineCard('a', repostCount: 2)]),
        'POST /forum/threads': (_) => timelineCard('my-repost', words: '')..['postHtml'] = '',
        'DELETE /forum/threads/my-repost': (_) => {'success': true},
      });
      final c = controllerOn(api);
      await c.start();
      expect(await c.repostInstantly(c.posts.single), isNull);
      expect((api.to('POST', '/forum/threads').single.data as Map)['repostOfId'], 'a');
      expect(c.posts.single.myRepostId, 'my-repost');
      expect(c.posts.single.shares, 3);
      c.insertOwnPost(
        FeedPost(
          id: 'my-repost',
          slug: 's',
          author: const FeedAuthor(id: timelineViewerId, name: 'Vivek Vendor'),
          createdAt: now,
          title: 'Shared a post',
          body: '',
          original: c.posts.single,
        ),
      );
      expect(c.posts.first.reason?.source, TimelineSource.own);
      expect(await c.undoRepost(c.posts.last), isNull);
      expect(api.to('DELETE', '/forum/threads/my-repost'), hasLength(1));
      expect(c.posts.map((p) => p.id), ['a'], reason: "the reader's own repost leaves the feed");
      expect(c.posts.single.myRepostId, isNull);
      expect(c.posts.single.shares, 2);
    });

    test('a post that may not be reposted is not sent', () async {
      final api = FakeForum(feed([timelineCard('c', audience: 'CONNECTIONS')]));
      final c = controllerOn(api);
      await c.start();
      expect(await c.repostInstantly(c.posts.single), TimelineController.repostFailed);
      expect(api.to('POST', '/forum/threads'), isEmpty);
    });

    test('a vote takes the server poll; Undo takes the vote back', () async {
      Map<String, Object?> poll(List<String> mine) => {
        'id': 'poll-1',
        'question': 'Which?',
        'totalVotes': mine.isEmpty ? 0 : 1,
        'options': [
          {'id': 'o1', 'label': 'One', 'votes': mine.contains('o1') ? 1 : 0},
          {'id': 'o2', 'label': 'Two', 'votes': 0},
        ],
        'myOptionId': mine.isEmpty ? null : mine.first,
        'myOptionIds': mine,
        'allowMultiple': false,
        'closesAt': '2026-12-08T08:00:00.000Z',
        'closed': false,
        'anonymous': false,
        'resultsVisibility': 'AFTER_VOTE',
        'resultsHidden': false,
      };
      final api = FakeForum({
        ...feed([
          timelineCard('p', extra: {'poll': poll(const [])}),
        ]),
        'POST /forum/threads/p/poll/vote': (_) => poll(['o1']),
        'DELETE /forum/threads/p/poll/vote': (_) => poll(const []),
      });
      final c = controllerOn(api);
      await c.start();
      expect(await c.undoVote(c.posts.single), isNull, reason: 'nothing to take back yet');
      expect(api.to('DELETE', '/forum/threads/p/poll/vote'), isEmpty);
      expect(await c.vote(c.posts.single, ['o1']), isNull);
      expect(c.posts.single.poll!.myOptionIds, ['o1']);
      expect(c.posts.single.poll!.options.first.votes, 1);
      expect(await c.undoVote(c.posts.single), isNull);
      expect(c.posts.single.poll!.voted, isFalse);
      expect(c.posts.single.poll!.totalVotes, 0);
    });

    test('a deleted post leaves; reposts of it say it is gone', () async {
      final mine = member(timelineViewerId, 'Vivek Vendor');
      final api = FakeForum({
        ...feed([
          timelineCard('mine', author: mine),
          timelineCard(
            'rp',
            words: '',
            extra: {'original': timelineCard('mine', author: mine)..remove('timeline')},
          ),
        ]),
        'DELETE /forum/threads/mine': (_) => {'success': true},
      });
      final c = controllerOn(api);
      await c.start();
      expect(await c.deletePost(c.posts.first), isNull);
      expect(c.posts.map((p) => p.id), ['rp']);
      expect(c.posts.single.original, isNull);
      expect(c.posts.single.repostGone, isTrue);
    });
  });

  // A notification, a `/community/<slug>` link, search or a repost's box opens the post page on the copy read by its
  // slug; the loaded feed pages need not hold it, and its card must follow every action all the same.
  group('a post read by its slug that the feed does not hold', () {
    Map<String, Object?> poll(List<String> mine) => {
      'id': 'poll-9',
      'question': 'Which?',
      'totalVotes': mine.length,
      'options': [
        {'id': 'o1', 'label': 'One', 'votes': mine.contains('o1') ? 1 : 0},
        {'id': 'o2', 'label': 'Two', 'votes': 0},
      ],
      'myOptionId': mine.isEmpty ? null : mine.first,
      'myOptionIds': mine,
      'allowMultiple': false,
      'closesAt': '2026-12-08T08:00:00.000Z',
      'closed': false,
      'anonymous': false,
      'resultsHidden': false,
    };

    /// `GET /forum/threads/slug-p9`: the post's own page, its words whole.
    Map<String, Object?> read(Map<String, Object?> card, String words) => {
      ...card..remove('timeline'),
      'bodyHtml': '<p>$words</p>',
    };

    test('every action changes the copy its page draws, a refusal puts it back, and it opens again as it is', () async {
      var refuse = false;
      final api = FakeForum({
        ...feed([timelineCard('a')]),
        'GET /forum/threads/slug-p9': (_) =>
            read(timelineCard('p9', repostCount: 1, extra: {'poll': poll(const [])}), 'Read by its slug.'),
        'POST /forum/threads/p9/vote': (_) => {'value': 1, 'reaction': 'LIKE', 'changed': 1},
        'DELETE /forum/threads/p9/vote': (_) => {'value': 0, 'reaction': null, 'changed': -1},
        'POST /forum/threads/p9/save': (_) => {'saved': true},
        'DELETE /forum/threads/p9/save': (_) => refuse ? refusal(404, 'Discussion not found') : {'saved': false},
        'POST /forum/threads/p9/poll/vote': (_) => poll(['o1']),
        'POST /forum/threads': (_) => timelineCard('my-repost', words: '')..['postHtml'] = '',
        'POST /members/u-p9/follow': (_) => {'following': true},
        'GET /forum/threads/slug-p9/replies': (_) => page(const []),
        'POST /forum/threads/p9/replies': (_) => replyJson('mine', body: 'From the page.'),
      });
      final c = controllerOn(api);
      await c.start();
      final opened = (await c.postBySlug('slug-p9'))!;
      expect(c.posts.map((p) => p.id), ['a'], reason: 'the feed does not hold it');
      expect(c.postById('p9'), isNotNull, reason: "the page's card draws the controller's copy");
      var told = 0;
      c.addListener(() => told++);

      expect(await c.toggleLike(opened), isNull);
      expect(told, greaterThan(0), reason: 'the page is told to draw it');
      expect(c.postById('p9')!.myReaction, ReactionKind.like);
      expect(c.postById('p9')!.reactions, 1);
      expect(await c.toggleLike(opened), isNull);
      expect(api.to('POST', '/forum/threads/p9/vote'), hasLength(1));
      expect(api.to('DELETE', '/forum/threads/p9/vote'), hasLength(1), reason: 'the second tap takes the Like back');
      expect(c.postById('p9')!.myReaction, isNull);

      expect(await c.toggleSave(opened), isNull);
      expect(c.postById('p9')!.saved, isTrue);
      refuse = true;
      expect(await c.toggleSave(opened), 'Discussion not found');
      expect(c.postById('p9')!.saved, isTrue, reason: 'the refused unsave is put back');

      expect(await c.vote(opened, ['o1']), isNull);
      expect(c.postById('p9')!.poll!.myOptionIds, ['o1']);
      expect(await c.repostInstantly(opened), isNull);
      expect(c.postById('p9')!.myRepostId, 'my-repost', reason: 'the repost sheet offers Undo repost');
      expect(c.postById('p9')!.shares, 2);
      expect(await c.follow(opened), isNull);
      expect(c.postById('p9')!.showFollow, isFalse, reason: 'its menu says Unfollow');
      await c.loadReplies(opened);
      expect(await c.sendReply(opened, 'From the page.'), isNull);
      expect(c.repliesOf(opened).replies.map((r) => r.id), ['mine']);
      expect(c.postById('p9')!.comments, 1);

      // Opened again (the same notification, another link): the copy as it is now, not as it was first read.
      final again = (await c.postBySlug('slug-p9'))!;
      expect(api.to('GET', '/forum/threads/slug-p9'), hasLength(1));
      expect(again.saved, isTrue);
      expect(again.poll!.myOptionIds, ['o1']);
      expect(again.myRepostId, 'my-repost');
      expect(again.comments, 1);
    });

    test("an edit on its page changes the words and keeps the reader's own reaction", () async {
      final mine = member(timelineViewerId, 'Vivek Vendor');
      final api = FakeForum({
        ...feed([timelineCard('a')]),
        'GET /forum/threads/slug-p9': (_) => read(
          timelineCard('p9', author: mine, likes: 1, reactions: {'CELEBRATE': 1}, myReaction: 'CELEBRATE'),
          'First words.',
        ),
        // The answer carries no reader's state (`toForumThread` over no votes).
        'PATCH /forum/threads/p9': (_) => read(timelineCard('p9', author: mine, words: 'Edited.'), 'Edited.'),
      });
      final c = controllerOn(api);
      await c.start();
      final opened = (await c.postBySlug('slug-p9'))!;
      final saved = await c.updatePost(opened, const PostDraft(bodyHtml: '<p>Edited.</p>'));
      expect(saved.error, isNull);
      expect(c.postById('p9')!.bodyHtml, '<p>Edited.</p>');
      expect(c.postById('p9')!.myReaction, ReactionKind.celebrate);
      expect((await c.postBySlug('slug-p9'))!.myReaction, ReactionKind.celebrate);
    });

    test('deleted from its page it is gone: a later link reads it again', () async {
      final mine = member(timelineViewerId, 'Vivek Vendor');
      var gone = false;
      final api = FakeForum({
        ...feed([timelineCard('a')]),
        'GET /forum/threads/slug-p9': (_) =>
            gone ? refusal(404, 'Discussion not found') : read(timelineCard('p9', author: mine), 'Mine.'),
        'DELETE /forum/threads/p9': (_) => {'success': true},
      });
      final c = controllerOn(api);
      await c.start();
      final opened = (await c.postBySlug('slug-p9'))!;
      expect(await c.deletePost(opened), isNull);
      gone = true;
      expect(c.postById('p9'), isNull);
      expect(await c.postBySlug('slug-p9'), isNull, reason: 'read again, and not found');
      expect(api.to('GET', '/forum/threads/slug-p9'), hasLength(2));
    });

    test('a page opening reads it afresh: what others did since shows; a failed read answers the kept copy', () async {
      var comments = 2;
      var likes = 0;
      var down = false;
      final api = FakeForum({
        ...feed([timelineCard('a')]),
        'GET /forum/threads/slug-p9': (_) => down
            ? refusal(503, 'Service unavailable')
            : read(timelineCard('p9', likes: likes, extra: {'replyCount': comments}), 'Read by its slug.'),
      });
      final c = controllerOn(api);
      await c.start();
      expect((await c.postBySlug('slug-p9'))!.comments, 2);
      comments = 5;
      likes = 3;
      // Verification of R30 (2 Dec 2026): the copy read first was kept for the whole session.
      final again = (await c.postBySlug('slug-p9', fresh: true))!;
      expect(again.comments, 5);
      expect(again.reactions, 3);
      expect(c.postById('p9')!.comments, 5, reason: "the page's card draws the fresh copy");
      down = true;
      final kept = await c.postBySlug('slug-p9', fresh: true);
      expect(kept?.comments, 5, reason: 'a failed read keeps what the page had');
      expect(api.to('GET', '/forum/threads/slug-p9'), hasLength(3));
    });

    test('a read still on its way when the reader deletes the post keeps nothing', () async {
      final mine = member(timelineViewerId, 'Vivek Vendor');
      final held = Completer<Object?>();
      var reads = 0;
      final api = FakeForum({
        ...feed([timelineCard('a')]),
        'GET /forum/threads/slug-p9': (_) {
          reads++;
          final card = read(timelineCard('p9', author: mine), 'Mine.');
          return reads == 1 ? card : held.future.then((_) => card);
        },
        'DELETE /forum/threads/p9': (_) => {'success': true},
      });
      final c = controllerOn(api);
      await c.start();
      final opened = (await c.postBySlug('slug-p9'))!;
      final late = c.postBySlug('slug-p9', fresh: true);
      expect(await c.deletePost(opened), isNull);
      held.complete(null);
      expect(await late, isNull, reason: 'the deleted post is not cached again');
      expect(c.postById('p9'), isNull);
    });
  });

  group('signals', () {
    test('seen once per session, flushed every 5 s, never for own posts, at most 50 a request', () async {
      final cards = [for (var i = 0; i < 120; i++) timelineCard('s$i')];
      final mine = timelineCard('mine', author: member(timelineViewerId, 'Vivek Vendor'));
      final api = FakeForum(feed([...cards, mine]));
      final seen = SeenPosts();
      final c = controllerOn(api, seen: seen);
      await c.start();
      expect(timers.running(TimelineController.signalFlushEvery), isTrue);
      for (final p in c.posts) {
        c.noteOnScreen(p);
      }
      c.noteExpanded(c.posts.last);
      timers.tick(TimelineController.signalFlushEvery);
      await settle();
      final batches = [
        for (final o in api.to('POST', '/timeline/signals')) ((o.data as Map)['signals'] as List).cast<Map>(),
      ];
      expect(batches.map((b) => b.length), [50, 50, 20]);
      final sent = [for (final b in batches) ...b];
      expect(sent.map((s) => s['threadId']), isNot(contains('mine')));
      expect(sent.first, {'threadId': 's0', 'seen': true, 'dwellMs': 0});

      // The same posts seen again in this session are not "seen" again.
      for (final p in c.posts) {
        c.noteOffScreen(p);
        c.noteOnScreen(p);
      }
      timers.tick(TimelineController.signalFlushEvery);
      await settle();
      expect(api.to('POST', '/timeline/signals'), hasLength(3));

      final otherApi = FakeForum(feed(cards));
      final again = controllerOn(otherApi, seen: seen);
      await again.start();
      again.noteOnScreen(again.posts.first);
      await again.flushSignals();
      expect(otherApi.to('POST', '/timeline/signals'), isEmpty, reason: 'seen once per session, whichever screen');
    });

    test('dwell adds up while on screen, a stretch at most 30 s, sent from 3 s', () async {
      final api = FakeForum(feed([timelineCard('a'), timelineCard('b')]));
      final c = controllerOn(api);
      await c.start();
      final a = c.posts.first;
      c.noteOnScreen(a);
      await c.flushSignals();
      expect(api.to('POST', '/timeline/signals').single.data, {
        'signals': [
          {'threadId': 'a', 'seen': true, 'dwellMs': 0},
        ],
      });
      now = now.add(const Duration(seconds: 2));
      await c.flushSignals();
      expect(api.to('POST', '/timeline/signals'), hasLength(1), reason: 'two seconds is not worth sending yet');
      now = now.add(const Duration(seconds: 2));
      c.notePhotoOpened(a);
      await c.flushSignals();
      expect(api.to('POST', '/timeline/signals').last.data, {
        'signals': [
          {'threadId': 'a', 'dwellMs': 4000, 'photoOpened': true},
        ],
      });
      now = now.add(const Duration(minutes: 5));
      c.noteOffScreen(a);
      await c.flushSignals();
      expect(((api.to('POST', '/timeline/signals').last.data as Map)['signals'] as List).single, {
        'threadId': 'a',
        'dwellMs': TimelineController.stretchCapMs,
      });
    });

    test('leaving Home sends what is pending and stops counting', () async {
      final api = FakeForum(feed([timelineCard('a')]));
      final c = controllerOn(api);
      await c.start();
      c.noteOnScreen(c.posts.single);
      c.setVisible(false);
      await settle();
      expect(api.to('POST', '/timeline/signals'), hasLength(1));
      expect(timers.running(TimelineController.signalFlushEvery), isFalse);
      now = now.add(const Duration(minutes: 1));
      c.setVisible(true);
      expect(timers.running(TimelineController.signalFlushEvery), isTrue);
      now = now.add(const Duration(seconds: 4));
      await c.flushSignals();
      expect(
        ((api.to('POST', '/timeline/signals').last.data as Map)['signals'] as List).single,
        {'threadId': 'a', 'dwellMs': 4000},
        reason: 'the minute away does not count',
      );
    });
  });

  group('the server and the degrees', () {
    test('portal main (no batch route): no degrees, nothing asked', () async {
      final routes = feed([timelineCard('a')])..remove('GET /network/relations');
      final api = FakeForum(routes);
      final c = controllerOn(api);
      await c.start();
      expect(c.capabilities.probed, isTrue);
      expect(c.capabilities.linkedinPass, isFalse);
      expect(c.relationOf('u-a'), isNull);
      await afterRelationWindow();
      expect(api.to('GET', '/network/relations'), hasLength(1), reason: 'only the probe');
      expect(await c.setCommentScope(c.posts.single, CommentScope.connections), isNotNull);
    });

    test('the LinkedIn pass: relations batched in one window, at most 50 ids, then kept', () async {
      final api = FakeForum(feed([timelineCard('a')]));
      final c = controllerOn(api);
      await c.start();
      expect(c.capabilities.linkedinPass, isTrue);
      final asks = api.to('GET', '/network/relations').length;
      for (var i = 0; i < 60; i++) {
        expect(c.relationOf('u$i'), isNull);
      }
      expect(c.relationOf(timelineViewerId), isNull, reason: 'never asked for the reader');
      await afterRelationWindow();
      await settle();
      final batches = api.to('GET', '/network/relations').skip(asks).toList();
      expect([for (final b in batches) (b.queryParameters['ids'] as String).split(',').length], [50, 10]);
      expect(c.degreeLabelOf('u7'), '3rd+');
      for (var i = 0; i < 60; i++) {
        c.relationOf('u$i');
      }
      await afterRelationWindow();
      expect(api.to('GET', '/network/relations').length, asks + 2, reason: 'kept once read');
    });

    test('a relation on its way is not asked again by a rebuilt card', () async {
      final hold = Completer<Object?>();
      var probe = true;
      final api = FakeForum({
        ...feed([timelineCard('a')]),
        'GET /network/relations': (_) => probe
            ? {
                'relations': {timelineViewerId: null},
              }
            : hold.future,
      });
      final c = controllerOn(api);
      await c.start();
      probe = false;
      c.relationOf('u1');
      await afterRelationWindow();
      expect(c.relationOf('u1'), isNull, reason: 'still on its way');
      await afterRelationWindow();
      expect(api.to('GET', '/network/relations'), hasLength(2), reason: 'the probe, then one ask');
      hold.complete({
        'relations': {
          'u1': {'state': 'CONNECTED', 'degree': 1, 'mutualCount': 0, 'mutuals': [], 'connections': 3},
        },
      });
      await settle();
      expect(c.degreeLabelOf('u1'), '1st');
      expect((await c.loadRelation('u1'))?.isConnected, isTrue);
    });

    test('a batch that 404s turns the degrees off', () async {
      var probe = true;
      final api = FakeForum({
        ...feed([timelineCard('a')]),
        'GET /network/relations': (o) => probe
            ? {
                'relations': {timelineViewerId: null},
              }
            : refusal(404, 'Cannot GET /network/relations'),
      });
      final c = controllerOn(api);
      await c.start();
      expect(c.capabilities.linkedinPass, isTrue);
      probe = false;
      c.relationOf('u1');
      await afterRelationWindow();
      await settle();
      expect(c.capabilities.linkedinPass, isFalse);
      expect(c.relationOf('u2'), isNull);
    });

    test('portal main draws no degree, even for a relation a Connect or a comment menu put in the cache', () async {
      Map<String, Object?> relation(String state, int degree, {String? invitationId}) => {
        'state': state,
        'degree': degree,
        'mutualCount': 0,
        'mutuals': const <Object>[],
        'invitationId': invitationId,
        'connections': 4,
      };
      final api = FakeForum({
        ...feed([timelineCard('a')])..remove('GET /network/relations'),
        'GET /network/relation/u-x': (_) => relation('NONE', 2),
        'POST /network/invitations': (_) => {
          'outcome': 'SENT',
          'relation': relation('INVITED_BY_ME', 3, invitationId: 'inv-1'),
        },
      });
      final c = controllerOn(api);
      await c.start();
      expect(c.capabilities.linkedinPass, isFalse);
      expect((await c.loadRelation('u-x'))?.degree, 2);
      expect(await c.connect('u-y'), isNull);
      expect(c.relationOf('u-x')?.degree, 2, reason: "kept for the comment menu's Connect");
      expect(c.relationOf('u-y')?.invitationId, 'inv-1', reason: 'kept for Withdraw');
      expect(c.degreeLabelOf('u-x'), isNull);
      expect(c.degreeLabelOf('u-y'), isNull);
    });

    test('a relation read that fails is not asked again by a rebuild; a one-off question waits its turn', () async {
      var down = true;
      final api = FakeForum({
        ...feed([timelineCard('a')]),
        'GET /network/relations': (o) {
          final ids = (o.queryParameters['ids'] as String).split(',');
          if (down && !ids.contains(timelineViewerId)) return refusal(503, 'Service Unavailable');
          return {
            'relations': {
              for (final id in ids)
                id: {
                  'state': id == timelineViewerId ? 'SELF' : 'CONNECTED',
                  'degree': id == timelineViewerId ? null : 1,
                  'mutualCount': 0,
                  'mutuals': const <Object>[],
                  'connections': 3,
                },
            },
          };
        },
      });
      final c = controllerOn(api);
      await c.start();
      final asks = api.to('GET', '/network/relations').length;
      expect(c.relationOf('u-x'), isNull);
      expect(c.relationPending('u-x'), isTrue);
      await afterRelationWindow();
      await settle();
      expect(c.relationFailed('u-x'), isTrue);
      expect(c.relationPending('u-x'), isFalse);

      // What a card's degree and the comment box ask on every rebuild: nothing more is sent.
      for (var i = 0; i < 5; i++) {
        expect(c.relationOf('u-x'), isNull);
        expect(await c.loadRelation('u-x'), isNull);
        await afterRelationWindow();
      }
      expect(api.to('GET', '/network/relations'), hasLength(asks + 1));

      // Once its wait is over a one-off question asks again; failing again, it waits twice as long.
      now = now.add(TimelineController.relationRetryAfter);
      expect(await c.loadRelation('u-x'), isNull);
      expect(api.to('GET', '/network/relations'), hasLength(asks + 2));
      now = now.add(TimelineController.relationRetryAfter);
      expect(await c.loadRelation('u-x'), isNull);
      expect(api.to('GET', '/network/relations'), hasLength(asks + 2), reason: 'the second wait is a minute');

      // A pull to refresh forgets the failures: the server is back.
      down = false;
      await c.pullToRefresh();
      expect(c.relationOf('u-x'), isNull);
      await afterRelationWindow();
      await settle();
      expect(c.relationOf('u-x')?.isConnected, isTrue);
      expect(c.relationFailed('u-x'), isFalse);
    });

    test("Connections only: the comment box stands until the author's relation is known to be another", () async {
      final held = Completer<Object?>();
      Map<String, Object?> relation(String state, int degree) => {
        'state': state,
        'degree': degree,
        'mutualCount': 0,
        'mutuals': const <Object>[],
        'connections': 3,
      };
      Map<String, Object?> connectionsOnly(String id, {Map<String, Object?>? author}) =>
          timelineCard(id, author: author, extra: {'commentScope': 'CONNECTIONS'});
      final api = FakeForum({
        ...feed([
          for (final id in ['wait', 'fail', 'hidden', 'none', 'conn']) connectionsOnly(id),
          connectionsOnly('mine', author: member(timelineViewerId, 'Vivek Vendor')),
        ]),
        'GET /network/relations': (o) {
          final id = (o.queryParameters['ids'] as String).split(',').single;
          return switch (id) {
            'u-wait' => held.future,
            'u-fail' => refusal(503, 'Service Unavailable'),
            // A profile that is not public is answered with nothing, even to a connection.
            'u-hidden' => {
              'relations': {id: null},
            },
            'u-none' => {
              'relations': {id: relation('NONE', 2)},
            },
            _ => {
              'relations': {id: relation(id == timelineViewerId ? 'SELF' : 'CONNECTED', 1)},
            },
          };
        },
      });
      final c = controllerOn(api);
      await c.start();
      FeedPost by(String id) => c.posts.firstWhere((p) => p.id == id);
      for (final id in ['wait', 'fail', 'hidden', 'none', 'conn']) {
        c.canComment(by(id));
        await afterRelationWindow();
        await settle();
      }
      expect(c.relationPending('u-wait'), isTrue);
      expect(c.canComment(by('wait')), isTrue, reason: 'still on its way: the box, and the API decides');
      expect(c.relationFailed('u-fail'), isTrue);
      expect(c.canComment(by('fail')), isTrue, reason: 'could not be had');
      expect(c.canComment(by('hidden')), isTrue, reason: 'answered with nothing');
      expect(c.canComment(by('none')), isFalse, reason: "known not to be a connection: LinkedIn's sentence");
      expect(c.canComment(by('conn')), isTrue);
      expect(c.canComment(by('mine')), isTrue);
      held.complete({
        'relations': {'u-wait': relation('NONE', 3)},
      });
      await settle();
      expect(c.canComment(by('wait')), isFalse);
      final failed = api.to('GET', '/network/relations').where((o) => o.queryParameters['ids'] == 'u-fail');
      expect(failed, hasLength(1), reason: 'never asked again from a build');
    });

    test('new posts are checked every minute on screen; a 404 stops the checks', () async {
      var count = 3;
      var missing = false;
      final api = FakeForum({
        ...feed([timelineCard('a')]),
        'GET /timeline/updates': (_) => missing ? refusal(404, 'Cannot GET') : {'newPosts': count},
      });
      final c = controllerOn(api);
      await c.start();
      expect(timers.running(TimelineController.updatesEvery), isTrue);
      timers.tick(TimelineController.updatesEvery);
      await settle();
      expect(c.newPostsCount, 3);
      expect(api.to('GET', '/timeline/updates').single.queryParameters, {'since': '2026-12-01T07:29:49.376Z'});
      count = 5;
      c.setVisible(false);
      expect(timers.running(TimelineController.updatesEvery), isFalse, reason: 'only while Home shows');
      c.setVisible(true);
      timers.tick(TimelineController.updatesEvery);
      await settle();
      expect(c.newPostsCount, 5);
      missing = true;
      timers.tick(TimelineController.updatesEvery);
      await settle();
      expect(c.capabilities.updates, isFalse);
      expect(timers.running(TimelineController.updatesEvery), isFalse);
      await c.showNewPosts();
      expect(c.newPostsCount, 0);
      expect(timers.running(TimelineController.updatesEvery), isFalse, reason: 'no route: no pill this session');
    });
  });

  group('the rest of the app', () {
    test('a block drops the member: their posts, a repost of theirs, their suggestion', () async {
      final blocked = member('u-blocked', 'Blocked Member');
      final api = FakeForum({
        ...feed([
          timelineCard('theirs', author: blocked),
          timelineCard(
            'repost',
            words: '',
            extra: {'original': timelineCard('o', author: blocked)..remove('timeline')},
          ),
          timelineCard('other'),
        ]),
      });
      final c = controllerOn(api);
      await c.start();
      BlockEvents.note('u-blocked', blocked: true);
      expect(c.posts.map((p) => p.id), ['repost', 'other']);
      expect(c.posts.first.original, isNull);
      expect(c.posts.first.repostGone, isTrue);
    });

    test('a follow made elsewhere shows on every card by that member', () async {
      final api = FakeForum(
        feed([
          timelineCard('a1', author: member('u-a', 'Asha Menon')),
          timelineCard('a2', author: member('u-a', 'Asha Menon')),
        ]),
      );
      final c = controllerOn(api);
      await c.start();
      expect(c.posts.every((p) => p.showFollow), isTrue);
      FollowEvents.note('u-a', follows: true);
      expect(c.posts.every((p) => !p.showFollow), isTrue);
    });
  });

  group('comments', () {
    RequestOptions? lastReplies(FakeForum api, String slug) => api.to('GET', '/forum/threads/$slug/replies').lastOrNull;

    test('the LinkedIn pass sorts on the server; portal main is sorted here', () async {
      final older = replyJson('r-old', body: 'Older, liked.', likes: 5, age: const Duration(hours: 3));
      final newer = replyJson('r-new', body: 'Newer.', age: const Duration(minutes: 5));
      final api = FakeForum({
        ...feed([timelineCard('a', replyCount: 2)]),
        'GET /forum/threads/slug-a/replies': (_) => page([older, newer]),
      });
      final c = controllerOn(api);
      await c.start();
      await c.loadReplies(c.posts.single, sort: ReplySort.recent);
      expect(lastReplies(api, 'slug-a')!.queryParameters, {'page': 1, 'limit': 10, 'sort': 'recent'});
      expect(c.repliesOf(c.posts.single).replies.map((r) => r.id), ['r-old', 'r-new'], reason: "the server's order");

      final main = FakeForum({
        ...feed([timelineCard('a', replyCount: 2)])..remove('GET /network/relations'),
        'GET /forum/threads/slug-a/replies': (_) => page([older, newer]),
      });
      final m = controllerOn(main);
      await m.start();
      await m.loadReplies(m.posts.single, sort: ReplySort.recent);
      expect(lastReplies(main, 'slug-a')!.queryParameters, {'page': 1, 'limit': 100});
      expect(m.repliesOf(m.posts.single).replies.map((r) => r.id), ['r-new', 'r-old']);
      await m.loadReplies(m.posts.single, sort: ReplySort.relevant);
      expect(m.repliesOf(m.posts.single).replies.map((r) => r.id), ['r-old', 'r-new']);
    });

    test('a comment hidden before is left out; one hidden now folds, with Undo', () async {
      final api = FakeForum({
        ...feed([timelineCard('a', replyCount: 2)]),
        'GET /forum/threads/slug-a/replies': (_) => page([
          replyJson('keep'),
          {...replyJson('gone'), 'hiddenByMe': true},
        ]),
        'POST /forum/replies/keep/hide': (_) => {'hidden': true},
        'DELETE /forum/replies/keep/hide': (_) => {'hidden': false},
      });
      final c = controllerOn(api);
      await c.start();
      final post = c.posts.single;
      await c.loadReplies(post);
      expect(c.repliesOf(post).replies.map((r) => r.id), ['keep']);
      expect(await c.hideReply(post, c.repliesOf(post).replies.single), isNull);
      expect(c.repliesOf(post).replies.single.hiddenByMe, isTrue);
      expect(await c.hideReply(post, c.repliesOf(post).replies.single, hidden: false), isNull);
      expect(c.repliesOf(post).replies.single.hiddenByMe, isFalse);
    });

    test('a new comment is drawn first and counted; a 403 settles who may comment', () async {
      var off = false;
      final api = FakeForum({
        ...feed([timelineCard('a', replyCount: 1)]),
        'GET /forum/threads/slug-a/replies': (_) => page([replyJson('r1')]),
        'POST /forum/threads/a/replies': (o) => off
            ? refusal(403, 'Comments are turned off for this post.', code: 'FORUM.COMMENTS_OFF')
            : replyJson('mine', body: (o.data as Map)['bodyHtml'] as String),
      });
      final c = controllerOn(api);
      await c.start();
      await c.loadReplies(c.posts.single);
      expect(await c.sendReply(c.posts.single, 'Good point.'), isNull);
      expect(api.to('POST', '/forum/threads/a/replies').single.data, {'bodyHtml': '<p>Good point.</p>'});
      expect(c.repliesOf(c.posts.single).replies.map((r) => r.id), ['mine', 'r1']);
      expect(c.posts.single.comments, 2);
      off = true;
      expect(await c.sendReply(c.posts.single, 'Another.'), 'Comments are turned off for this post.');
      expect(c.posts.single.commentScope, CommentScope.nobody);
      expect(c.canComment(c.posts.single), isFalse);
    });

    test("a post's author may delete anyone's comment on it", () async {
      final mine = member(timelineViewerId, 'Vivek Vendor');
      final api = FakeForum({
        ...feed([timelineCard('a', author: mine, replyCount: 1)]),
        'GET /forum/threads/slug-a/replies': (_) => page([replyJson('theirs')]),
        'DELETE /forum/replies/theirs': (_) => {'success': true},
      });
      final c = controllerOn(api);
      await c.start();
      final post = c.posts.single;
      await c.loadReplies(post);
      final theirs = c.repliesOf(post).replies.single;
      expect(theirs.canEdit, isFalse);
      expect(c.canDeleteReply(post, theirs), isTrue);
      expect(await c.deleteReply(post, theirs), isNull);
      expect(c.repliesOf(post).replies, isEmpty);
      expect(c.posts.single.comments, 0);
    });

    test('a page of comments that arrives late, or fails, keeps what was done meanwhile', () async {
      var answer = Completer<Object?>();
      final api = FakeForum({
        ...feed([timelineCard('a', replyCount: 12)]),
        'GET /forum/threads/slug-a/replies': (o) => o.queryParameters['page'] == 1
            ? page([for (var i = 0; i < 10; i++) replyJson('r$i')], hasNext: true, total: 12)
            : answer.future,
        'POST /forum/threads/a/replies': (_) => replyJson('mine', body: 'Sent meanwhile.'),
        'POST /forum/replies/r0/vote': (_) => {'value': 1, 'reaction': 'LIKE', 'changed': 1},
        'POST /forum/replies/r1/hide': (_) => {'hidden': true},
      });
      final c = controllerOn(api);
      await c.start();
      final post = c.posts.single;
      await c.loadReplies(post);
      FeedReply reply(String id) => c.repliesOf(post).replies.firstWhere((r) => r.id == id);

      // Page 2 fails while a comment is sent: the comment stays.
      var more = c.loadMoreReplies(post);
      await settle();
      expect(await c.sendReply(post, 'Sent meanwhile.'), isNull);
      answer.complete(refusal(503, 'Service Unavailable'));
      await more;
      expect(c.repliesOf(post).replies.first.id, 'mine');
      expect(c.repliesOf(post).loadingMore, isFalse);
      expect(c.repliesOf(post).error, 'Service Unavailable');

      // Page 2 again, late: a like and a hide made meanwhile stay, and a comment it repeats is drawn once.
      answer = Completer<Object?>();
      more = c.loadMoreReplies(post);
      await settle();
      expect(await c.likeReply(post, reply('r0'), ReactionKind.like), isNull);
      expect(await c.hideReply(post, reply('r1')), isNull);
      answer.complete(page([replyJson('r9'), replyJson('r10'), replyJson('r11')], total: 12));
      await more;
      expect(c.repliesOf(post).replies.map((r) => r.id), ['mine', for (var i = 0; i < 12; i++) 'r$i']);
      expect(reply('r0').myReaction, ReactionKind.like);
      expect(reply('r1').hiddenByMe, isTrue);
      expect(c.repliesOf(post).page, 2);
    });

    test("an edit changes the comment's words and keeps its reactions", () async {
      final mine = replyJson('r1', authorId: timelineViewerId, by: 'Vivek Vendor', likes: 3);
      final api = FakeForum({
        ...feed([timelineCard('a', replyCount: 1)]),
        'GET /forum/threads/slug-a/replies': (_) => page([
          {
            ...mine,
            'canEdit': true,
            'myVote': 1,
            'myReaction': 'CELEBRATE',
            'reactions': {'CELEBRATE': 2, 'INSIGHTFUL': 1},
          },
        ]),
        // The API builds its answer over no votes: no reaction of the reader's, every kind counted as Like.
        'PATCH /forum/replies/r1': (_) => {
          ...replyJson('r1', authorId: timelineViewerId, by: 'Vivek Vendor', body: 'Better words.', likes: 3),
          'canEdit': true,
          'editedAt': '2026-12-01T08:00:00.000Z',
        },
      });
      final c = controllerOn(api);
      await c.start();
      final post = c.posts.single;
      await c.loadReplies(post);
      expect(await c.editReply(post, c.repliesOf(post).replies.single, 'Better words.'), isNull);
      final edited = c.repliesOf(post).replies.single;
      expect(edited.body, 'Better words.');
      expect(edited.edited, isTrue);
      expect(edited.editedAt, DateTime.parse('2026-12-01T08:00:00.000Z'));
      expect(edited.myReaction, ReactionKind.celebrate);
      expect(edited.reactionCounts, {ReactionKind.celebrate: 2, ReactionKind.insightful: 1});
      expect(edited.likes, 3);
    });
  });

  group('portal main', () {
    test('what only the LinkedIn pass takes is refused before any request, and offered only there', () async {
      final mine = member(timelineViewerId, 'Vivek Vendor');
      final voted = {
        'id': 'poll-1',
        'question': null,
        'totalVotes': 1,
        'options': [
          {'id': 'o1', 'label': 'One', 'votes': 1},
          {'id': 'o2', 'label': 'Two', 'votes': 0},
        ],
        'myOptionId': 'o1',
        'myOptionIds': ['o1'],
        'allowMultiple': true,
        'closesAt': '2026-12-08T08:00:00.000Z',
        'closed': false,
        'anonymous': false,
        'resultsHidden': false,
      };
      Map<String, Handler> routes({required bool linkedinPass}) => {
        ...feed([
          timelineCard('mine', author: mine, replyCount: 1),
          timelineCard('poll', extra: {'poll': voted}),
        ]),
        'GET /forum/threads/slug-mine/replies': (_) => page([replyJson('theirs')]),
      }..removeWhere((route, _) => !linkedinPass && route == 'GET /network/relations');

      final api = FakeForum(routes(linkedinPass: false));
      final c = controllerOn(api);
      await c.start();
      expect(c.capabilities.linkedinPass, isFalse);
      final post = c.posts.first;
      final poll = c.posts.last;
      await c.loadReplies(post);
      final theirs = c.repliesOf(post).replies.single;

      expect(c.canDeleteReply(post, theirs), isFalse, reason: "main lets only a comment's writer delete it");
      expect(await c.deleteReply(post, theirs), TimelineController.deleteOwnCommentsOnly);
      expect(c.canUndoVote(poll), isFalse);
      expect(await c.undoVote(poll), TimelineController.voteUndoUnavailable);
      expect(c.offersPictureOnlyComments, isFalse);
      const picture = ForumAttachment(uploadId: 'pic.jpg', fileName: 'pic.jpg');
      expect(await c.sendReply(post, ' ', photo: picture), TimelineController.writeSomething);
      expect(await c.hideReply(post, theirs), TimelineController.commentHidingUnavailable);
      expect(await c.mute(poll), TimelineController.mutingUnavailable);
      expect(await c.react(poll, ReactionKind.love), TimelineController.reactionUnavailable);
      expect(await c.likeReply(post, theirs, ReactionKind.funny), TimelineController.reactionUnavailable);
      expect(api.calls.where((call) => !call.startsWith('GET ')), isEmpty, reason: 'nothing was sent');
      expect(c.repliesOf(post).replies.single.hiddenByMe, isFalse);
      expect(c.panelOf(poll), isNull);
      expect(c.posts.last.myReaction, isNull);

      // With the LinkedIn pass the post's author may delete the comment, and Undo and a picture alone are offered.
      final lp = controllerOn(FakeForum(routes(linkedinPass: true)));
      await lp.start();
      await lp.loadReplies(lp.posts.first);
      expect(lp.canDeleteReply(lp.posts.first, lp.repliesOf(lp.posts.first).replies.single), isTrue);
      expect(lp.canUndoVote(lp.posts.last), isTrue);
      expect(lp.offersPictureOnlyComments, isTrue);
    });
  });

  group('the post box', () {
    // The answer is the post's own page (`ForumThreadDto`): the card's fields and the body, and no timeline reason.
    Map<String, Object?> written(RequestOptions o) => {
      ...timelineCard('new', author: member(timelineViewerId, 'Vivek Vendor'), words: 'Mine.')..remove('timeline'),
      'bodyHtml': (o.data as Map)['bodyHtml'],
    };

    test('a new post leads the feed at once; a repost with thoughts counts on its original', () async {
      final api = FakeForum({
        ...feed([timelineCard('a', repostCount: 1)]),
        'POST /forum/threads': written,
      });
      final c = controllerOn(api);
      await c.start();
      final made = await c.createPost(const PostDraft(bodyHtml: '<p>Mine.</p>', repostOfId: 'a'));
      expect(made.error, isNull);
      expect(c.posts.map((p) => p.id), ['new', 'a']);
      expect(c.posts.first.reason?.source, TimelineSource.own);
      expect(c.posts.last.shares, 2);
      expect((api.to('POST', '/forum/threads').single.data as Map)['commentScope'], 'ANYONE');
    });

    test('scheduling on portal main is refused before anything is sent', () async {
      final api = FakeForum({...feed(const [])..remove('GET /network/relations'), 'POST /forum/threads': written});
      final c = controllerOn(api);
      await c.start();
      final made = await c.createPost(
        PostDraft(bodyHtml: '<p>Later.</p>', scheduledFor: now.add(const Duration(days: 1))),
      );
      expect(made.error, TimelineController.scheduleUnavailable);
      expect(api.to('POST', '/forum/threads'), isEmpty);
      final now0 = await c.createPost(const PostDraft(bodyHtml: '<p>Now.</p>'));
      expect(now0.post?.id, 'new');
      expect((api.to('POST', '/forum/threads').single.data as Map).containsKey('commentScope'), isFalse);
    });

    test('an edit changes the card and keeps what only the feed knows', () async {
      final mine = member(timelineViewerId, 'Vivek Vendor');
      final api = FakeForum({
        ...feed([
          timelineCard('mine', author: mine, extra: {'impressions': 58}),
        ]),
        'PATCH /forum/threads/mine': (o) => {
          ...timelineCard('mine', author: mine, words: 'Edited words.'),
          'bodyHtml': '<p>Edited words.</p>',
        },
      });
      final c = controllerOn(api);
      await c.start();
      final saved = await c.updatePost(c.posts.single, const PostDraft(bodyHtml: '<p>Edited words.</p>'));
      expect(saved.error, isNull);
      expect(c.posts.single.bodyHtml, '<p>Edited words.</p>');
      expect(c.posts.single.body, 'Edited words.');
      expect(c.posts.single.impressions, 58, reason: 'the edit answer has no impressions; the feed keeps them');
      expect(c.posts.single.reason?.source, TimelineSource.connection);
    });
  });

  group('sending', () {
    test('one message a person: the note, then the plain address', () async {
      final api = FakeForum({
        ...feed([timelineCard('a')]),
        'POST /messaging/conversations': (o) => ((o.data as Map)['participantIds'] as List).single == 'u-2'
            ? refusal(403, "You can't message this member.")
            : {'id': 'conv-1'},
      });
      final c = controllerOn(api);
      await c.start();
      final result = await c.send(c.posts.single, ['u-1', 'u-2'], note: ' Worth a read ');
      expect(result.sent, ['u-1']);
      expect(result.failed, ['u-2']);
      expect(result.error, "You can't message this member.");
      final body = api.to('POST', '/messaging/conversations').first.data as Map;
      expect(body['participantIds'], ['u-1']);
      expect(body['message'], 'Worth a read\nhttps://icr.org.in/community/slug-a');
    });
  });
}
