import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/api/api_error.dart';
import 'package:icr_mobile/core/theme/app_theme.dart';
import 'package:icr_mobile/features/account/account_models.dart' show FollowState;
import 'package:icr_mobile/features/account/members/block_events.dart';
import 'package:icr_mobile/features/forum/follow_events.dart';
import 'package:icr_mobile/features/network/connections/api_connections_repository.dart';
import 'package:icr_mobile/features/network/connections/connection_models.dart';
import 'package:icr_mobile/features/network/connections/demo_connections_repository.dart';
import 'package:icr_mobile/features/network/my_network/connections/my_connections_screen.dart';
import 'package:icr_mobile/features/network/my_network/follow/my_follow_controller.dart';
import 'package:icr_mobile/features/network/my_network/follow/my_follow_screen.dart';
import 'package:icr_mobile/features/network/my_network/follow/my_follow_words.dart';
import 'package:icr_mobile/features/network/my_network/my_network_controller.dart';
import 'package:icr_mobile/features/network/network_events.dart';
import 'package:provider/provider.dart';

import 'helpers/account_harness.dart';
import 'helpers/fonts.dart';

/// A recorded API answer (`test/fixtures/network/<name>.json`, names redacted): its body.
Object? fixture(String name) =>
    (jsonDecode(File('test/fixtures/network/$name.json').readAsStringSync()) as Map<String, dynamic>)['body'];

/// My Network's Following and followers (NETWORK.md D8): the two lists, their counts, Follow at once and Following
/// asked first, what other screens change, paging that skips nobody, and the empty, failed and loading states.
void main() {
  setUpAll(loadAppFonts);

  group('the controller', () {
    test('asks what the website asks and reads the API’s answers', () async {
      final h = AccountHarness(
        routes: {
          'GET /members/me/following': (_) => fixture('following-outside-professional'),
          'GET /members/u-me/followers': (_) => fixture('followers-vendor'),
        },
      );
      final c = MyFollowController(
        repository: ApiConnectionsRepository(api: h.client),
        viewerId: 'u-me',
      );
      addTearDown(c.dispose);

      c.show(MnFollowTab.following);
      await _settle();
      expect(h.api.last('GET /members/me/following').query, {'page': 1, 'limit': 20, 'outside': 'connections'});
      final following = c.listOf(MnFollowTab.following);
      expect(following.rows.map((p) => p.fullName), ['Member P114', 'Member P111', 'Member P115', 'Super Admin']);
      expect(following.rows.every((p) => p.viewerFollows), isTrue, reason: 'everyone on Following is followed');
      expect([following.total, following.hasNext], [4, false]);
      expect(h.api.count('GET /members/u-me/followers'), 0, reason: 'Followers is read when its tab opens');

      c.show(MnFollowTab.followers);
      await _settle();
      expect(h.api.last('GET /members/u-me/followers').query, {'page': 1, 'limit': 20});
      expect(c.listOf(MnFollowTab.followers).rows.map((p) => p.fullName), ['Bhavna Buyer', 'Bharat Buyer']);
      expect(c.listOf(MnFollowTab.followers).total, 2);

      c.show(MnFollowTab.following);
      await _settle();
      expect(h.api.count('GET /members/me/following'), 1, reason: 'a tab keeps its rows');
    });

    test('unfollow and follow: the row stays, the count follows, FollowEvents is told once', () async {
      final heard = <FollowChange>[];
      final sub = FollowEvents.stream.listen(heard.add);
      addTearDown(sub.cancel);
      final id = 'cmvar8d2r0007mymkx6nyyq5j';
      final h = AccountHarness(
        routes: {
          'GET /members/me/following': (_) => fixture('following-outside-professional'),
          'DELETE /members/$id/follow': (_) => {'followers': 3, 'following': 1, 'viewerFollows': false},
          'POST /members/$id/follow': (_) => {'followers': 4, 'following': 1, 'viewerFollows': true},
        },
      );
      final c = MyFollowController(
        repository: ApiConnectionsRepository(api: h.client),
        viewerId: 'u-me',
      );
      addTearDown(c.dispose);
      c.show(MnFollowTab.following);
      await _settle();

      expect(await c.unfollow(id), isNull);
      final list = c.listOf(MnFollowTab.following);
      expect(list.rows.first.viewerFollows, isFalse);
      expect(list.rows, hasLength(4), reason: 'the row stays, offering Follow');
      expect(list.total, 3);
      expect(heard, [(memberId: id, follows: false)]);

      expect(await c.follow(id), isNull);
      expect(list.rows.first.viewerFollows, isTrue);
      expect(list.total, 4);
      expect(heard, hasLength(2));
      expect(h.api.count('GET /members/me/following'), 1, reason: 'nothing is read again');
    });

    test('a 404 (gone private, or blocked) takes the row away; a refusal puts it back with the API’s words', () async {
      final server = _Server(followers: 4, followedBack: const {});
      final c = MyFollowController(repository: server, viewerId: 'u-me');
      addTearDown(c.dispose);
      c.show(MnFollowTab.followers);
      await _settle();

      server.privateIds.add('fr-1');
      expect(await c.follow('fr-1'), isNull);
      final list = c.listOf(MnFollowTab.followers);
      expect(list.rows.map((p) => p.id), ['fr-0', 'fr-2', 'fr-3']);
      expect(list.total, 3);

      server.refuse = ApiError('You cannot follow this member right now.', statusCode: 409);
      expect(await c.follow('fr-2'), 'You cannot follow this member right now.');
      expect(list.rows.firstWhere((p) => p.id == 'fr-2').viewerFollows, isFalse);
      expect(list.total, 3);
      expect(c.isBusy('fr-2'), isFalse);
    });

    test('paging asks where the API’s list now continues, so unfollowing above skips nobody', () async {
      final server = _Server(following: 45);
      final c = MyFollowController(repository: server, viewerId: 'u-me');
      addTearDown(c.dispose);
      c.show(MnFollowTab.following);
      await _settle();
      final list = c.listOf(MnFollowTab.following);
      expect([list.rows.length, list.total, list.hasNext], [20, 45, true]);

      await c.unfollow('fo-2');
      await c.unfollow('fo-5');
      expect(list.total, 43);
      while (list.hasNext) {
        await c.loadMore(MnFollowTab.following);
      }
      final ids = list.rows.map((p) => p.id).toList();
      expect(ids.toSet(), {for (var i = 0; i < 45; i++) 'fo-$i'}, reason: 'everyone, once');
      expect(ids, hasLength(45));
      expect(server.calls.where((c) => c.startsWith('myFollowing')), [
        'myFollowing:outside:1',
        'myFollowing:outside:1', // the two who left moved two people onto page 1
        'myFollowing:outside:2',
        'myFollowing:outside:3',
      ]);
      expect(list.total, 43);

      final plain = _Server(following: 45);
      final d = MyFollowController(repository: plain, viewerId: 'u-me');
      addTearDown(d.dispose);
      d.show(MnFollowTab.following);
      await _settle();
      while (d.listOf(MnFollowTab.following).hasNext) {
        await d.loadMore(MnFollowTab.following);
      }
      expect(plain.calls.where((c) => c.startsWith('myFollowing')), [
        'myFollowing:outside:1',
        'myFollowing:outside:2',
        'myFollowing:outside:3',
      ]);
    });

    test('one next page at a time; a failed one waits for Try again', () async {
      final server = _Server(following: 45)..failFollowingPages.add(2);
      final c = MyFollowController(repository: server, viewerId: 'u-me');
      addTearDown(c.dispose);
      c.show(MnFollowTab.following);
      await _settle();
      final list = c.listOf(MnFollowTab.following);

      final first = c.loadMore(MnFollowTab.following);
      final second = c.loadMore(MnFollowTab.following);
      await Future.wait([first, second]);
      expect(server.calls.where((c) => c == 'myFollowing:outside:2'), hasLength(1));
      expect([list.moreFailed, list.rows.length], [true, 20]);

      await c.loadMore(MnFollowTab.following);
      expect(server.calls.where((c) => c == 'myFollowing:outside:2'), hasLength(1), reason: 'not until asked again');

      server.failFollowingPages.clear();
      c.retryMore(MnFollowTab.following);
      await c.loadMore(MnFollowTab.following);
      expect([list.moreFailed, list.rows.length], [false, 40]);
    });

    test('a change heard while the first page is on its way holds when it lands', () async {
      final server = _Server(following: 3)..gate = Completer<void>();
      final c = MyFollowController(repository: server, viewerId: 'u-me');
      addTearDown(c.dispose);
      c.show(MnFollowTab.following);
      await _settle();
      expect(c.listOf(MnFollowTab.following).loading, isTrue);

      // Unfollowed on another screen after the page was asked for; the answer was made before.
      FollowEvents.note('fo-1', follows: false);
      server.gate!.complete();
      await _settle();
      final list = c.listOf(MnFollowTab.following);
      expect(list.rows.map((p) => p.viewerFollows), [true, false, true]);
      expect(list.total, 2, reason: 'the API counted them before the change');
    });

    test('other screens: a follow, a new connection, a removed one, a block', () async {
      final server = _Server(following: 5, followers: 6);
      final c = MyFollowController(repository: server, viewerId: 'u-me');
      addTearDown(c.dispose);
      c.show(MnFollowTab.following);
      c.show(MnFollowTab.followers);
      await _settle();
      final following = c.listOf(MnFollowTab.following);
      final followers = c.listOf(MnFollowTab.followers);
      expect([following.total, followers.total], [5, 6]);

      FollowEvents.note('fo-0', follows: false);
      expect([following.rows.first.viewerFollows, following.total], [false, 4]);
      FollowEvents.note('fo-0', follows: false);
      expect(following.total, 4, reason: 'told twice, counted once');

      FollowEvents.note('fr-1', follows: true);
      expect(followers.rows[1].viewerFollows, isTrue);
      expect(followers.total, 6, reason: 'following a follower does not move Followers');

      // Connected with someone followed outside connections: they are inside now.
      NetworkEvents.accepted('fo-1');
      expect([following.total, following.rows[1].viewerFollows], [3, true]);

      // A connection removed: they stop following the reader, and the reader them.
      NetworkEvents.removed('fr-2');
      expect([followers.total, followers.rows[2].viewerFollows], [5, false]);

      BlockEvents.note('fo-3', blocked: true);
      expect(following.rows.map((p) => p.id), isNot(contains('fo-3')));
      expect(following.total, 2);

      expect(server.calls.where((c) => c.startsWith('my')), hasLength(2), reason: 'nothing read again');
    });

    test('no reader id: Followers cannot be read and says so; no repository: both fail', () async {
      final c = MyFollowController(repository: _Server(), viewerId: null);
      addTearDown(c.dispose);
      c.show(MnFollowTab.followers);
      await _settle();
      expect(c.listOf(MnFollowTab.followers).failed, isTrue);

      final none = MyFollowController(repository: null, viewerId: 'u-me');
      addTearDown(none.dispose);
      none.show(MnFollowTab.following);
      await _settle();
      expect(none.listOf(MnFollowTab.following).failed, isTrue);
      expect(await none.follow('x'), isNotNull);
    });
  });

  group('the words', () {
    test('LinkedIn’s and the website’s, in sentence case', () {
      expect(mnFollowTitle('Asha'), "Asha's Network");
      expect(mnFollowTitle('  '), 'Network');
      expect(mnFollowTitle(null), 'Network');
      expect(mnFollowingCount(1), 'You are following 1 person out of your network');
      expect(mnFollowingCount(1204), 'You are following 1,204 people out of your network');
      expect(mnFollowersCount(1), '1 person follows you');
      expect(mnFollowersCount(12), '12 people follow you');
      expect(mnUnfollowTitle('Member P01'), 'Unfollow Member P01?');
      expect(mnUnfollowBody('Asha'), "You will stop seeing Asha's posts on your timeline. Asha will not be told.");
    });
  });

  group('the page', () {
    late _Server server;
    late List<String> opened;

    setUp(() {
      server = _Server();
      opened = [];
    });

    Future<void> pump(WidgetTester tester, {bool followers = false, double width = 390}) async {
      usePhone(tester, width: width);
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(),
          home: MyFollowScreen(
            followers: followers,
            repository: server,
            viewerId: 'u-me',
            viewerFirstName: 'Asha',
            onOpenMember: opened.add,
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    Finder pill(String tab, String id) => find.byKey(Key('mn-follow-pill-$tab-$id'));
    Finder row(String tab, String id) => find.byKey(Key('mn-follow-row-$tab-$id'));

    testWidgets('opens on Following: the title names neither tab, the count, Following pills', (tester) async {
      await pump(tester);
      expect(find.text("Asha's Network"), findsOneWidget);
      expect(
        find.descendant(of: find.byKey(const Key('mn-follow-tab-following')), matching: find.text(mnFollowingTab)),
        findsOneWidget,
      );
      expect(
        find.descendant(of: find.byKey(const Key('mn-follow-tab-followers')), matching: find.text(mnFollowersTab)),
        findsOneWidget,
      );
      expect(find.text('You are following 8 people out of your network'), findsOneWidget);
      expect(row('following', 'fo-0'), findsOneWidget);
      expect(find.descendant(of: pill('following', 'fo-0'), matching: find.text('Following')), findsOneWidget);
      expect(find.bySemanticsLabel('Following Member P01. Unfollow'), findsOneWidget);
      expect(server.calls.where((c) => c.startsWith('my')), ['myFollowing:outside:1']);

      await tester.tap(row('following', 'fo-0'));
      expect(opened, ['fo-0']);
    });

    testWidgets('Followers is read when its tab opens; each tab keeps its rows and place', (tester) async {
      await pump(tester);
      await tester.tap(find.byKey(const Key('mn-follow-tab-followers')));
      await tester.pumpAndSettle();
      expect(server.calls.where((c) => c.startsWith('my')), ['myFollowing:outside:1', 'myFollowers:u-me:1']);
      expect(find.text('12 people follow you'), findsOneWidget);
      expect(find.descendant(of: pill('followers', 'fr-0'), matching: find.text('Following')), findsOneWidget);
      expect(find.descendant(of: pill('followers', 'fr-1'), matching: find.text('Follow')), findsOneWidget);

      await tester.tap(find.byKey(const Key('mn-follow-tab-following')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('mn-follow-tab-followers')));
      await tester.pumpAndSettle();
      expect(server.calls.where((c) => c.startsWith('my')), hasLength(2));
    });

    testWidgets('followers: true opens on Followers', (tester) async {
      await pump(tester, followers: true);
      expect(find.text('12 people follow you'), findsOneWidget);
      expect(server.calls.where((c) => c.startsWith('my')), ['myFollowers:u-me:1']);
    });

    testWidgets('Following asks first; the row stays offering Follow, which follows again at once', (tester) async {
      final heard = <FollowChange>[];
      final sub = FollowEvents.stream.listen(heard.add);
      addTearDown(sub.cancel);
      await pump(tester);

      await tester.tap(pill('following', 'fo-0'));
      await tester.pumpAndSettle();
      expect(find.text('Unfollow Member P01?'), findsOneWidget);
      expect(
        find.text("You will stop seeing Member's posts on your timeline. Member will not be told."),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('li-dialog-cancel')));
      await tester.pumpAndSettle();
      expect(server.calls, isNot(contains('unfollow:fo-0')));
      expect(find.descendant(of: pill('following', 'fo-0'), matching: find.text('Following')), findsOneWidget);

      await tester.tap(pill('following', 'fo-0'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('li-dialog-confirm')));
      await tester.pumpAndSettle();
      expect(server.calls, contains('unfollow:fo-0'));
      expect(row('following', 'fo-0'), findsOneWidget);
      expect(find.descendant(of: pill('following', 'fo-0'), matching: find.text('Follow')), findsOneWidget);
      expect(find.text('You are following 7 people out of your network'), findsOneWidget);
      expect(heard, [(memberId: 'fo-0', follows: false)]);

      await tester.tap(pill('following', 'fo-0'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('li-dialog')), findsNothing, reason: 'Follow asks nothing');
      expect(server.calls, contains('follow:fo-0'));
      expect(find.text('You are following 8 people out of your network'), findsOneWidget);
      expect(heard.last, (memberId: 'fo-0', follows: true));
    });

    testWidgets('Follow on Followers sends at once; a refusal puts it back with the API’s words', (tester) async {
      await pump(tester, followers: true);
      await tester.tap(pill('followers', 'fr-1'));
      await tester.pumpAndSettle();
      expect(server.calls, contains('follow:fr-1'));
      expect(find.descendant(of: pill('followers', 'fr-1'), matching: find.text('Following')), findsOneWidget);
      expect(find.text('12 people follow you'), findsOneWidget);

      server.refuse = ApiError('You cannot follow this member right now.', statusCode: 409);
      await tester.tap(pill('followers', 'fr-2'));
      await tester.pumpAndSettle();
      expect(find.text('You cannot follow this member right now.'), findsOneWidget);
      expect(find.descendant(of: pill('followers', 'fr-2'), matching: find.text('Follow')), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
    });

    testWidgets('a change made on another screen shows here without a read', (tester) async {
      await pump(tester);
      FollowEvents.note('fo-1', follows: false);
      BlockEvents.note('fo-2', blocked: true);
      await tester.pump();
      expect(find.descendant(of: pill('following', 'fo-1'), matching: find.text('Follow')), findsOneWidget);
      expect(row('following', 'fo-2'), findsNothing);
      expect(find.text('You are following 6 people out of your network'), findsOneWidget);
      expect(server.calls.where((c) => c.startsWith('my')), hasLength(1));
    });

    testWidgets('empty lists: a sentence true of each list under the picture, and no count line', (tester) async {
      server = _Server(following: 0, followers: 0);
      await pump(tester);
      // The tab lists people followed outside one's connections: a member following only connections follows people.
      expect(mnNoneFollowing, 'You are not following anyone outside your connections.');
      expect(find.text(mnNoneFollowing), findsOneWidget);
      expect(find.text('Looks like you are not following anyone.'), findsNothing);
      expect(find.byKey(const ValueKey('mn-empty')), findsOneWidget);
      expect(find.byKey(const Key('mn-follow-count-following')), findsNothing);

      await tester.tap(find.byKey(const Key('mn-follow-tab-followers')));
      await tester.pumpAndSettle();
      expect(find.text(mnNoneFollowers), findsOneWidget);
      // With no summary read (no My Network above), nothing is said of connections.
      expect(find.byKey(const Key('mn-follow-see-connections')), findsNothing);
    });

    testWidgets('an empty Following for a reader with connections says why they are not in it, and opens them', (
      tester,
    ) async {
      // A tester's report (22 Dec 2026): each connection's profile said "Following" while this tab was empty.
      server = _Server(following: 0, followers: 0);
      final network = MyNetworkController(repository: server);
      addTearDown(network.dispose);
      await tester.runAsync(() => network.refreshSummary(force: true));
      expect(network.summary!.connections, greaterThan(0));
      usePhone(tester);
      await tester.pumpWidget(
        ChangeNotifierProvider<MyNetworkController>.value(
          value: network,
          child: MaterialApp(
            theme: buildAppTheme(),
            home: MyFollowScreen(repository: server, viewerId: 'u-me', viewerFirstName: 'Asha'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        mnNoneFollowingConnected,
        'You are not following anyone outside your connections. When you connect with someone, you follow each '
        'other, and they are listed in Connections.',
      );
      expect(find.text(mnNoneFollowingConnected), findsOneWidget);
      expect(find.text(mnNoneFollowing), findsNothing);
      expect(find.text(mnSeeConnections), findsOneWidget);

      // Followers says nothing of it: connections are in that list.
      await tester.tap(find.byKey(const Key('mn-follow-tab-followers')));
      await tester.pumpAndSettle();
      expect(find.text(mnNoneFollowers), findsOneWidget);
      expect(find.byKey(const Key('mn-follow-see-connections')), findsNothing);

      await tester.tap(find.byKey(const Key('mn-follow-tab-following')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('mn-follow-see-connections')));
      await tester.pumpAndSettle();
      expect(find.byType(MyConnectionsScreen), findsOneWidget);
    });

    testWidgets('a first page on its way, then failed, then Try again', (tester) async {
      server
        ..gate = Completer<void>()
        ..failFollowingPages.add(1);
      usePhone(tester);
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(),
          home: MyFollowScreen(repository: server, viewerId: 'u-me', viewerFirstName: 'Asha'),
        ),
      );
      await tester.pump();
      expect(find.byKey(const ValueKey('mn-loading')), findsOneWidget);

      server.gate!.complete();
      server.gate = null;
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('mn-error')), findsOneWidget);

      server.failFollowingPages.clear();
      await tester.tap(find.byKey(const ValueKey('mn-error-retry')));
      await tester.pumpAndSettle();
      expect(find.text('You are following 8 people out of your network'), findsOneWidget);
    });

    testWidgets('the next page as the foot nears; a failed one says Try again at the foot', (tester) async {
      server = _Server(following: 45)..failFollowingPages.add(3);
      await pump(tester);
      expect(server.calls.where((c) => c.startsWith('myFollowing')), ['myFollowing:outside:1']);

      await tester.drag(find.byKey(const Key('mn-follow-list-following')), const Offset(0, -1500));
      await tester.pumpAndSettle();
      expect(server.calls, contains('myFollowing:outside:2'));

      await tester.drag(find.byKey(const Key('mn-follow-list-following')), const Offset(0, -2500));
      await tester.pumpAndSettle();
      expect(server.calls, contains('myFollowing:outside:3'));
      await tester.drag(find.byKey(const Key('mn-follow-list-following')), const Offset(0, -2500));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('mn-error')), findsOneWidget);
      expect(
        server.calls.where((c) => c == 'myFollowing:outside:3'),
        hasLength(2),
        reason: 'a drag of the list tries a failed page again, as P08’s lists do',
      );

      server.failFollowingPages.clear();
      await tester.tap(find.byKey(const ValueKey('mn-error-retry')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('mn-error')), findsNothing);
      expect(server.calls.where((c) => c == 'myFollowing:outside:3'), hasLength(3));
      await tester.drag(find.byKey(const Key('mn-follow-list-following')), const Offset(0, -3000));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('mn-follow-row-following-fo-44')), findsOneWidget, reason: 'the last of 45');
    });

    testWidgets('pull to refresh reads the first page afresh', (tester) async {
      await pump(tester);
      await tester.fling(find.byKey(const Key('mn-follow-list-following')), const Offset(0, 500), 1500);
      await tester.pumpAndSettle();
      expect(server.calls.where((c) => c == 'myFollowing:outside:1'), hasLength(2));
    });

    testWidgets('360 dp at text scale 1.3: the count wraps, nothing overflows', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await pump(tester, width: 360);
      expect(tester.takeException(), isNull);
      final count = tester.getSize(find.byKey(const Key('mn-follow-count-following')));
      expect(count.height, greaterThan(51), reason: 'two lines');
    });
  });
}

/// Lets the repositories' answers land: a few turns of the event loop (the fake HTTP stack takes several).
Future<void> _settle() async {
  for (var i = 0; i < 20; i++) {
    await Future<void>.delayed(const Duration(milliseconds: 1));
  }
}

/// The API's two lists as a test drives them: Following holds the people the reader follows outside their
/// connections, newest follow first, and shrinks on an unfollow as the API's does (a follow puts them first again);
/// Followers holds everyone following the reader. Twenty to a page. Follow and unfollow tell [FollowEvents] once
/// they succeed, as the real repositories do. Fictional people only ("Member Pnn").
class _Server extends DemoConnectionsRepository {
  _Server({int following = 8, int followers = 12, Set<String>? followedBack}) {
    for (var i = 0; i < following; i++) {
      followed.add(_person('fo-$i', i));
      readerFollows.add('fo-$i');
    }
    for (var i = 0; i < followers; i++) {
      followerList.add(_person('fr-$i', 40 + i));
    }
    readerFollows.addAll(followedBack ?? {for (var i = 0; i < followers; i += 3) 'fr-$i'});
  }

  /// Everyone ever followed outside connections, in the API's order (newest follow first).
  final List<FollowListPerson> followed = [];
  final List<FollowListPerson> followerList = [];
  final Set<String> readerFollows = {};

  final Set<int> failFollowingPages = {};
  final Set<String> privateIds = {};
  ApiError? refuse;

  static FollowListPerson _person(String id, int i) => FollowListPerson(
    id: id,
    firstName: 'Member',
    lastName: 'P${(i + 1).toString().padLeft(2, '0')}',
    designation: i.isEven ? 'Facility manager' : null,
    companyName: 'Facility Partners Ltd',
  );

  Future<void> _wait(String call) async {
    calls.add(call);
    await Future<void>.delayed(Duration.zero);
    final held = gate;
    if (held != null) await held.future;
  }

  static PeoplePage<FollowListPerson> _pageOf(List<FollowListPerson> all, int page) {
    final from = (page - 1) * 20;
    final rows = all.skip(from).take(20).toList();
    return PeoplePage(rows: rows, total: all.length, page: page, hasNext: from + rows.length < all.length);
  }

  @override
  Future<PeoplePage<FollowListPerson>> myFollowing({bool outsideConnections = true, int page = 1}) async {
    await _wait('myFollowing:${outsideConnections ? 'outside' : 'all'}:$page');
    if (failFollowingPages.contains(page)) throw ApiError('The server is down.', statusCode: 500);
    return _pageOf([
      for (final p in followed)
        if (readerFollows.contains(p.id)) p.withFollows(true),
    ], page);
  }

  @override
  Future<PeoplePage<FollowListPerson>> myFollowers(String myId, {int page = 1}) async {
    await _wait('myFollowers:$myId:$page');
    return _pageOf([for (final p in followerList) p.withFollows(readerFollows.contains(p.id))], page);
  }

  Future<FollowState> _toggle(String userId, bool follows) async {
    await _wait('${follows ? 'follow' : 'unfollow'}:$userId');
    if (privateIds.contains(userId)) throw ApiError('Member not found', statusCode: 404);
    final refused = refuse;
    if (refused != null) throw refused;
    if (follows) {
      readerFollows.add(userId);
      final at = followed.indexWhere((p) => p.id == userId);
      if (at > 0) followed.insert(0, followed.removeAt(at));
    } else {
      readerFollows.remove(userId);
    }
    FollowEvents.note(userId, follows: follows);
    return FollowState(followers: 1, following: 1, viewerFollows: follows);
  }

  @override
  Future<FollowState> follow(String userId) => _toggle(userId, true);

  @override
  Future<FollowState> unfollow(String userId) => _toggle(userId, false);
}
