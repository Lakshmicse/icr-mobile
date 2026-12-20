import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/api/api_error.dart';
import 'package:icr_mobile/core/theme/app_theme.dart';
import 'package:icr_mobile/features/account/members/block_events.dart';
import 'package:icr_mobile/features/forum/follow_events.dart';
import 'package:icr_mobile/features/network/connections/api_connections_repository.dart';
import 'package:icr_mobile/features/network/connections/connection_models.dart';
import 'package:icr_mobile/features/network/connections/connection_words.dart';
import 'package:icr_mobile/features/network/connections/demo_connections_repository.dart';
import 'package:icr_mobile/features/network/my_network/connections/my_connections_controller.dart';
import 'package:icr_mobile/features/network/my_network/connections/my_connections_screen.dart';
import 'package:icr_mobile/features/network/my_network/connections/my_connections_words.dart';
import 'package:icr_mobile/features/network/my_network/look/mn_kit.dart';
import 'package:icr_mobile/features/network/my_network/mn_toolbar_title.dart';
import 'package:icr_mobile/features/network/my_network/my_network_controller.dart';
import 'package:icr_mobile/features/timeline/look/li_look.dart' show LiLook;
import 'package:icr_mobile/features/network/network_events.dart';
import 'package:provider/provider.dart';

import 'helpers/account_harness.dart';
import 'helpers/li_phone.dart';

/// A recorded API answer (`test/fixtures/network/<name>.json`, the local API's seeded test personas): its body.
Object? fixture(String name) =>
    (jsonDecode(File('test/fixtures/network/$name.json').readAsStringSync()) as Map<String, dynamic>)['body'];

/// The demo's clock and the page's: Priya Menon was connected a day before it, the generated people 3, 8, 13… days.
final _now = DateTime(2026, 12, 15, 10);

const _list = ValueKey('mn-connections-list');
ValueKey<String> _row(String id) => ValueKey('mn-connection:$id');

/// My Network's Connections page (NETWORK.md D7): the website's list (`GET /network/connections`) as LinkedIn's
/// Connections page (n02): the count line, search and sort, the rows with "Connected … ago", Message, ⋮ → Remove
/// connection asked first, paging that skips nobody, what other screens change, and the empty, failed and loading
/// states. The people are the demo's and the fixtures' (fictional, or the seeded test personas).
void main() {
  setUp(() => MnConnectionsController.visitSort = MnConnectionSort.recent);
  tearDown(() => MnConnectionsController.visitSort = MnConnectionSort.recent);

  group('the controller on the API', () {
    test(
      'asks what the website asks: the page, 20 to a page, the order, and the words only when there are some',
      () async {
        final h = AccountHarness(
          routes: {
            'GET /network/connections': (call) => call.query['sort'] == 'lastName'
                ? fixture('connections-sort-lastName-vendor')
                : fixture('connections-vendor'),
          },
        );
        final c = MnConnectionsController(repository: ApiConnectionsRepository(api: h.client));
        addTearDown(c.dispose);

        await c.load();
        expect(h.api.last('GET /network/connections').query, {'page': 1, 'limit': 20, 'sort': 'recent'});
        expect(c.rows.map((p) => p.fullName), ['Bhavna Buyer', 'Bharat Buyer']);
        expect([c.total, c.hasNext, c.loaded], [2, false, true]);
        expect(c.rows.last.connectedAt, DateTime.parse('2026-11-24T08:18:15.545Z'));

        c.setSort(MnConnectionSort.lastName);
        expect(c.reloading, isTrue, reason: 'the old rows stay, dimmed, until the answer');
        await _settle();
        expect(h.api.last('GET /network/connections').query, {'page': 1, 'limit': 20, 'sort': 'lastName'});
        expect(c.rows.map((p) => p.fullName), ['Bharat Buyer', 'Bhavna Buyer']);
        expect(MnConnectionsController.visitSort, MnConnectionSort.lastName, reason: 'kept for the visit');

        c.setSearch('  bha ');
        await _settle();
        expect(h.api.last('GET /network/connections').query, {
          'page': 1,
          'limit': 20,
          'sort': 'lastName',
          'search': 'bha',
        });
        expect(c.search, 'bha');

        c.setSearch('');
        await _settle();
        expect(h.api.last('GET /network/connections').query.containsKey('search'), isFalse);
        expect(h.api.count('GET /network/connections'), 4);

        final next = MnConnectionsController(repository: ApiConnectionsRepository(api: h.client));
        addTearDown(next.dispose);
        expect(next.sort, MnConnectionSort.lastName, reason: 'the next open lists in the order last chosen');
      },
    );

    test('Remove connection: DELETE, the row leaves, NetworkEvents and FollowEvents are told once', () async {
      final network = <NetworkChange>[];
      final follows = <FollowChange>[];
      final subs = [NetworkEvents.stream.listen(network.add), FollowEvents.stream.listen(follows.add)];
      addTearDown(() async {
        for (final s in subs) {
          await s.cancel();
        }
      });
      const bhavna = 'cmuwohhij000hmyas5lcsccm4';
      final h = AccountHarness(
        routes: {
          'GET /network/connections': (_) => fixture('connections-vendor'),
          'DELETE /network/connections/$bhavna': (_) => {'ok': true},
        },
      );
      final c = MnConnectionsController(repository: ApiConnectionsRepository(api: h.client));
      addTearDown(c.dispose);
      await c.load();

      final removing = c.remove(c.rows.first);
      expect(c.isRemoving(bhavna), isTrue);
      expect(await removing, isNull);
      expect(h.api.count('DELETE /network/connections/$bhavna'), 1);
      expect(c.rows.map((p) => p.fullName), ['Bharat Buyer']);
      expect(c.total, 1);
      expect(c.isRemoving(bhavna), isFalse);
      expect([for (final n in network) '${n.kind.name}:${n.userId}'], ['removed:$bhavna']);
      expect(follows, [(memberId: bhavna, follows: false)]);
    });

    test(
      'a refusal keeps the row and says why; a 404 (no longer connected) takes it away and reads the figures',
      () async {
        const bhavna = 'cmuwohhij000hmyas5lcsccm4';
        const bharat = 'cmupai6id01ehmyzc9q8b4d7c';
        final h = AccountHarness(
          routes: {
            'GET /network/connections': (_) => fixture('connections-vendor'),
            'GET /network/summary': (_) => fixture('summary-vendor'),
            'DELETE /network/connections/$bhavna': (_) => ApiReply.refusal(500, 'The network is busy. Try again.'),
            'DELETE /network/connections/$bharat': (_) =>
                ApiReply.refusal(404, 'You are not connected to this member.', code: 'NETWORK.NOT_CONNECTED'),
          },
        );
        final repository = ApiConnectionsRepository(api: h.client);
        final summary = MyNetworkController(repository: repository);
        addTearDown(summary.dispose);
        final c = MnConnectionsController(repository: repository, network: summary);
        addTearDown(c.dispose);
        await c.load();

        expect(await c.remove(c.rows.first), 'The network is busy. Try again.');
        expect(c.rows, hasLength(2));
        expect(c.total, 2);

        expect(await c.remove(c.rows.last), 'You are not connected to this member.');
        await _settle();
        expect(c.rows.map((p) => p.id), [bhavna]);
        expect(c.total, 1);
        expect(h.api.count('GET /network/summary'), 1, reason: 'the figures are read again');
      },
    );
  });

  group('the controller on the demo', () {
    test('pages of 20 as the list scrolls; a removal re-reads the page so nobody is skipped or drawn twice', () async {
      final demo = DemoConnectionsRepository(now: _now);
      final c = MnConnectionsController(repository: demo);
      addTearDown(c.dispose);

      await c.load();
      expect(c.rows, hasLength(20));
      expect([c.total, c.hasNext], [24, true]);

      // Two leave while page 1 is drawn: the API's page 2 now starts two people later.
      await c.remove(c.rows.first);
      await c.remove(c.rows[5]);
      expect(c.rows, hasLength(18));
      expect(c.total, 22);

      await c.loadMore();
      expect(demo.calls.where((call) => call.startsWith('myConnections:')), [
        'myConnections:recent::1',
        'myConnections:recent::1',
      ]);
      await c.loadMore();
      expect(demo.calls.last, 'myConnections:recent::2');
      expect(c.hasNext, isFalse);

      final all = (await demo.myConnections(page: 1)).rows + (await demo.myConnections(page: 2)).rows;
      expect(c.rows.map((p) => p.id), all.map((p) => p.id), reason: 'everyone, once, in the API’s order');
      expect(c.rows, hasLength(22));
    });

    test('a next page that fails says so and is asked again; a first page that fails clears the rows', () async {
      final demo = DemoConnectionsRepository(now: _now);
      final c = MnConnectionsController(repository: demo);
      addTearDown(c.dispose);
      await c.load();

      demo.failLists = true;
      await c.loadMore();
      expect([c.moreFailed, c.rows.length], [true, 20]);

      demo.failLists = false;
      await c.loadMore();
      expect([c.moreFailed, c.rows.length, c.hasNext], [false, 24, false]);

      demo.failLists = true;
      expect(await c.refresh(), 'That did not work. Try again.', reason: 'a failed refresh keeps the rows');
      expect([c.failed, c.rows.length], [false, 24]);

      c.setSort(MnConnectionSort.name);
      await _settle();
      expect([c.failed, c.rows.length, c.total], [true, 0, null], reason: 'the rows drawn were another order');

      demo.failLists = false;
      await c.load();
      expect(c.rows.first.firstName, 'Aarav', reason: 'first names A to Z');
    });

    test('what other screens change: removed elsewhere, a block, a connection accepted on My Network', () async {
      final demo = DemoConnectionsRepository(now: _now);
      final network = MyNetworkController(repository: demo, clock: () => _now);
      addTearDown(network.dispose);
      final later = _now.add(const Duration(minutes: 5));
      final c = MnConnectionsController(repository: demo, network: network, clock: () => later);
      addTearDown(c.dispose);
      await c.load();
      await network.load();

      NetworkEvents.removed('u-conn-2', source: 'a profile');
      expect(c.rows.any((p) => p.id == 'u-conn-2'), isFalse);
      expect(c.total, 23);

      NetworkEvents.removed('u-conn-21', source: 'a profile');
      expect([c.rows.length, c.total], [19, 22], reason: 'someone on a page not read yet: only the count');

      BlockEvents.note('u-conn-4', blocked: true);
      expect([c.rows.any((p) => p.id == 'u-conn-4'), c.total], [false, 21]);

      final meera = network.invitationsPreview.firstWhere((i) => i.person.firstName == 'Meera');
      expect(await network.accept(meera.id), isNull);
      expect(c.rows.first.id, meera.person.id, reason: 'recently added: at the top');
      expect(c.rows.first.connectedAt, later);
      expect(c.total, 22);

      c.setSearch('Priya');
      await _settle();
      NetworkEvents.removed('u-conn-7', source: 'a profile');
      expect(c.total, 1, reason: 'a search may not hold them: the count stays');
    });
  });

  group('the demo keeps the name of someone who just connected', () {
    // Meera Iyer is known to the demo only through her invitation, which leaves the inbox once answered.
    Future<void> expectNamed(DemoConnectionsRepository demo) async {
      final connections = (await demo.myConnections()).rows;
      expect(connections.firstWhere((p) => p.id == 'u-meera').fullName, 'Meera Iyer', reason: 'not "ICR member"');
      final found = (await demo.searchPeople('Meera')).rows;
      expect(found.map((r) => r.person.id), contains('u-meera'), reason: 'people search finds her by name');
    }

    test('her invitation accepted: Connections names her and people search finds her', () async {
      final demo = DemoConnectionsRepository(now: _now);
      await demo.accept(demo.received.firstWhere((i) => i.person.id == 'u-meera').id);
      await expectNamed(demo);
    });

    test('the reader invites her back, which connects the two: the same', () async {
      final demo = DemoConnectionsRepository(now: _now);
      final result = await demo.invite('u-meera');
      expect(result.outcome, InviteOutcome.connected);
      await expectNamed(demo);
    });
  });

  group('the page', () {
    testWidgets('"Connections", the count line, and each row: photo, name, headline, "Connected … ago", Message, ⋮', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final demo = DemoConnectionsRepository(now: _now);
      await _pump(tester, demo);

      expect(find.text(mnConnectionsTitle), findsOneWidget);
      // LinkedIn's grey title on n02 (#666666, its baseline 91 px under the bar), the Invitation manager's too.
      expect(find.byType(MnToolbarTitle), findsOneWidget);
      expect(tester.widget<Text>(find.text(mnConnectionsTitle)).style?.color, LiLook.secondary);
      expect(
        find.ancestor(
          of: find.text(mnConnectionsTitle),
          matching: find.byWidgetPredicate((w) => w is Semantics && w.properties.header == true),
        ),
        findsOneWidget,
      );
      expect(find.text(connectionsCount(24)), findsOneWidget);
      expect(demo.calls, ['myConnections:recent::1']);

      final priya = find.byKey(_row('u-priya'));
      expect(find.descendant(of: priya, matching: find.text('Priya Menon')), findsOneWidget);
      expect(
        find.descendant(of: priya, matching: find.text('Workplace Experience Lead · Bluebell Estates')),
        findsOneWidget,
      );
      expect(find.descendant(of: priya, matching: find.text('Connected 1 day ago')), findsOneWidget);
      expect(
        find.descendant(of: find.byKey(_row('u-conn-1')), matching: find.text('Connected 1 week ago')),
        findsOneWidget,
      );
      expect(find.bySemanticsLabel('Message Priya Menon'), findsOneWidget);
      expect(find.bySemanticsLabel('More actions for Priya Menon'), findsOneWidget);
      expect(find.bySemanticsLabel(mnSearchConnections), findsOneWidget);
      expect(find.bySemanticsLabel('Sort by, Recently added'), findsOneWidget);
      semantics.dispose();
    });

    testWidgets('the count line reads the summary while the first page is on its way', (tester) async {
      final demo = DemoConnectionsRepository(now: _now);
      final network = MyNetworkController(repository: demo, clock: () => _now);
      addTearDown(network.dispose);
      unawaited(network.refreshSummary());
      await tester.pump(Duration.zero);
      demo.gate = Completer<void>();
      await _pump(tester, demo, network: network);

      expect(find.byKey(const ValueKey('mn-loading')), findsOneWidget);
      expect(find.text(connectionsCount(24)), findsOneWidget);
      demo.gate!.complete();
      demo.gate = null;
      await _answer(tester);
      expect(find.byKey(const ValueKey('mn-loading')), findsNothing);
      expect(find.byKey(_row('u-priya')), findsOneWidget);
    });

    testWidgets('Sort by: three orders, the one in use chosen; a choice reads page 1 in it and is kept', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final demo = DemoConnectionsRepository(now: _now);
      await _pump(tester, demo);

      await tester.tap(find.bySemanticsLabel('Sort by, Recently added'));
      await tester.pumpAndSettle();
      expect(find.text(mnSortBy), findsOneWidget);
      expect(find.text('Recently added'), findsOneWidget);
      expect(find.text('First name'), findsOneWidget);
      expect(find.text('Last name'), findsOneWidget);
      expect(
        tester.getSemantics(find.byKey(const ValueKey('mn-sort:recent'))),
        isSemantics(label: 'Recently added', isInMutuallyExclusiveGroup: true, isChecked: true, hasTapAction: true),
      );
      expect(
        tester.getSemantics(find.byKey(const ValueKey('mn-sort:name'))),
        isSemantics(label: 'First name', isChecked: false),
      );

      await tester.tap(find.byKey(const ValueKey('mn-sort:lastName')));
      await tester.pumpAndSettle();
      expect(demo.calls.last, 'myConnections:lastName::1');
      expect(MnConnectionsController.visitSort, MnConnectionSort.lastName);
      expect(find.bySemanticsLabel('Sort by, Last name'), findsOneWidget);
      final first = tester.widget<MnPersonRow>(find.byType(MnPersonRow).first);
      expect(first.name, 'Rohan Bhat', reason: 'last names A to Z');
      semantics.dispose();
    });

    testWidgets('the old rows are dimmed while a new order is on its way', (tester) async {
      final semantics = tester.ensureSemantics();
      final demo = DemoConnectionsRepository(now: _now);
      await _pump(tester, demo);
      demo.gate = Completer<void>();
      await tester.tap(find.bySemanticsLabel('Sort by, Recently added'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('mn-sort:name')));
      await tester.pumpAndSettle();
      expect(demo.calls.last, 'myConnections:name::1');
      expect(
        find.ancestor(of: find.byKey(_row('u-priya')), matching: find.byWidgetPredicate(_dimmedTo(0.6))),
        findsOneWidget,
      );
      demo.gate!.complete();
      demo.gate = null;
      await _answer(tester);
      expect(find.byWidgetPredicate(_dimmedTo(0.6)), findsNothing);
      expect(tester.widget<MnPersonRow>(find.byType(MnPersonRow).first).name, startsWith('Aarav '));
      semantics.dispose();
    });

    testWidgets('search: the magnifier opens the field; the words settle 300 ms; none found says so; X closes it', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final demo = DemoConnectionsRepository(now: _now);
      final page = await _pump(tester, demo);

      await tester.tap(find.bySemanticsLabel(mnSearchConnections));
      await tester.pump();
      expect(find.byKey(const ValueKey('mn-connections-search')), findsOneWidget);
      expect(find.text(mnSearchByName), findsOneWidget);

      await tester.enterText(find.byKey(const ValueKey('mn-connections-search')), 'pri');
      await tester.pump(const Duration(milliseconds: 100));
      await tester.enterText(find.byKey(const ValueKey('mn-connections-search')), 'priya');
      await tester.pump(const Duration(milliseconds: 299));
      expect(demo.calls, ['myConnections:recent::1'], reason: 'not before the words settle');
      await tester.pump(const Duration(milliseconds: 1));
      await _answer(tester);
      expect(demo.calls.last, 'myConnections:recent:priya:1');
      expect(find.byType(MnPersonRow), findsOneWidget);
      expect(find.byKey(_row('u-priya')), findsOneWidget);

      await tester.enterText(find.byKey(const ValueKey('mn-connections-search')), 'nobody here');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await _answer(tester);
      expect(find.byKey(const ValueKey('mn-connections-none-found')), findsOneWidget);
      expect(find.text(mnNoneFound('nobody here')), findsOneWidget);
      expect(find.byKey(const ValueKey('mn-empty')), findsNothing, reason: 'not the empty network');

      // Back closes the search first, not the page.
      await tester.tap(find.byKey(const ValueKey('li-toolbar-back')));
      await tester.pump();
      await _answer(tester);
      expect(page.back, 0);
      expect(find.byKey(const ValueKey('mn-connections-search')), findsNothing);
      expect(find.text(connectionsCount(24)), findsOneWidget);
      expect(demo.calls.last, 'myConnections:recent::1');
      expect(find.byType(MnPersonRow), findsWidgets);

      await tester.tap(find.byKey(const ValueKey('li-toolbar-back')));
      await tester.pump();
      expect(page.back, 1);
      semantics.dispose();
    });

    testWidgets('paging: the next 20 as the list nears its end, until the API has no more', (tester) async {
      final demo = DemoConnectionsRepository(now: _now);
      await _pump(tester, demo);
      expect(find.byKey(_row('u-conn-22')), findsNothing);

      await tester.fling(find.byKey(_list), const Offset(0, -4000), 4000);
      await _answer(tester);
      await tester.pumpAndSettle();
      expect(demo.calls, ['myConnections:recent::1', 'myConnections:recent::2']);
      await tester.dragUntilVisible(find.byKey(_row('u-conn-22')), find.byKey(_list), const Offset(0, -300));
      expect(find.byKey(_row('u-conn-22')), findsOneWidget);

      await tester.fling(find.byKey(_list), const Offset(0, -4000), 4000);
      await tester.pumpAndSettle();
      expect(demo.calls.where((c) => c.startsWith('myConnections:')), hasLength(2), reason: 'no page 3');
    });

    testWidgets('a next page that fails: Try again under the rows', (tester) async {
      final demo = DemoConnectionsRepository(now: _now);
      await _pump(tester, demo);
      demo.failLists = true;
      await tester.fling(find.byKey(_list), const Offset(0, -4000), 4000);
      await _answer(tester);
      await tester.pumpAndSettle();
      expect(find.text(mnCouldNotLoadConnections), findsOneWidget);

      demo.failLists = false;
      await tester.tap(find.byKey(const ValueKey('mn-error-retry')));
      await _answer(tester);
      await tester.pumpAndSettle();
      expect(find.text(mnCouldNotLoadConnections), findsNothing);
      expect(demo.calls.last, 'myConnections:recent::2');
      await tester.dragUntilVisible(find.byKey(_row('u-conn-22')), find.byKey(_list), const Offset(0, -300));
      expect(find.byKey(_row('u-conn-22')), findsOneWidget);
    });

    testWidgets('the first page fails: say so, Try again reads it', (tester) async {
      final demo = DemoConnectionsRepository(now: _now)..failLists = true;
      await _pump(tester, demo);
      expect(find.byKey(const ValueKey('mn-error')), findsOneWidget);
      expect(find.text(mnCouldNotLoadConnections), findsOneWidget);
      expect(find.byType(MnPersonRow), findsNothing);

      demo.failLists = false;
      await tester.tap(find.byKey(const ValueKey('mn-error-retry')));
      await _answer(tester);
      expect(find.byKey(const ValueKey('mn-error')), findsNothing);
      expect(find.byKey(_row('u-priya')), findsOneWidget);
    });

    testWidgets('no connections: why, and People you may know', (tester) async {
      final demo = DemoConnectionsRepository(now: _now, connectionCount: 1)..removed.add('u-priya');
      final page = await _pump(tester, demo);
      expect(find.text(connectionsCount(0)), findsOneWidget);
      expect(find.text(mnNoConnectionsYet), findsOneWidget);
      expect(find.text(mnNoConnectionsBody), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('mn-empty-action')));
      expect(page.findPeople, 1);
    });

    testWidgets('a row opens the member; Message opens the conversation', (tester) async {
      final demo = DemoConnectionsRepository(now: _now);
      final page = await _pump(tester, demo);
      await tester.tap(find.byKey(const ValueKey('mn-connection-message:u-priya')));
      await tester.tap(find.text('Priya Menon'));
      expect(page.messaged, ['u-priya']);
      expect(page.opened, ['u-priya']);
    });

    testWidgets('⋮ → Remove connection, asked first: the row leaves once the API agrees, the counts follow', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final changes = <NetworkChange>[];
      final follows = <FollowChange>[];
      final subs = [NetworkEvents.stream.listen(changes.add), FollowEvents.stream.listen(follows.add)];
      addTearDown(() async {
        for (final s in subs) {
          await s.cancel();
        }
      });
      final demo = DemoConnectionsRepository(now: _now);
      final network = MyNetworkController(repository: demo, clock: () => _now);
      addTearDown(network.dispose);
      unawaited(network.refreshSummary());
      await tester.pump(Duration.zero);
      await _pump(tester, demo, network: network);
      expect(network.summary?.connections, 24);

      await tester.tap(find.bySemanticsLabel('More actions for Priya Menon'));
      await tester.pumpAndSettle();
      expect(find.text(mnRemoveConnection), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('mn-remove-connection')));
      await tester.pumpAndSettle();
      final dialog = find.byKey(const ValueKey('li-dialog'));
      expect(find.descendant(of: dialog, matching: find.text(mnRemoveTitle('Priya Menon'))), findsOneWidget);
      expect(find.descendant(of: dialog, matching: find.text(removeBody('Priya'))), findsOneWidget);

      demo.gate = Completer<void>();
      await tester.tap(find.descendant(of: dialog, matching: find.text(mnRemove)));
      await tester.pumpAndSettle();
      expect(demo.calls.last, 'remove:u-priya');
      expect(find.byKey(_row('u-priya')), findsOneWidget, reason: 'not before the API agrees');
      expect(
        find.ancestor(of: find.byKey(_row('u-priya')), matching: find.byWidgetPredicate(_dimmedTo(MnLook.busyOpacity))),
        findsOneWidget,
      );
      expect(changes, isEmpty);

      demo.gate!.complete();
      demo.gate = null;
      await _answer(tester);
      expect(find.byKey(_row('u-priya')), findsNothing);
      expect(find.text(connectionsCount(23)), findsOneWidget);
      expect(network.summary?.connections, 23);
      expect([for (final n in changes) '${n.kind.name}:${n.userId}'], ['removed:u-priya']);
      expect(follows, [(memberId: 'u-priya', follows: false)]);
      expect(find.text(mnRemovedToast('Priya Menon')), findsOneWidget);
      await _toastGone(tester);
      semantics.dispose();
    });

    testWidgets('Cancel keeps the row; a refusal says the API’s sentence and keeps it; a 404 takes it away', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final demo = DemoConnectionsRepository(now: _now);
      await _pump(tester, demo);

      Future<void> askToRemove(String name) async {
        await tester.tap(find.bySemanticsLabel('More actions for $name'));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('mn-remove-connection')));
        await tester.pumpAndSettle();
      }

      await askToRemove('Priya Menon');
      await tester.tap(find.descendant(of: find.byKey(const ValueKey('li-dialog')), matching: find.text('Cancel')));
      await tester.pumpAndSettle();
      expect(demo.calls.where((c) => c.startsWith('remove:')), isEmpty);
      expect(find.byKey(_row('u-priya')), findsOneWidget);

      demo
        ..failActions = true
        ..refuseWith = ApiError('The network is busy. Try again.', statusCode: 503);
      await askToRemove('Priya Menon');
      await tester.tap(find.descendant(of: find.byKey(const ValueKey('li-dialog')), matching: find.text(mnRemove)));
      await _answer(tester);
      await tester.pumpAndSettle();
      expect(find.text('The network is busy. Try again.'), findsOneWidget);
      expect(find.byKey(_row('u-priya')), findsOneWidget);
      expect(find.text(connectionsCount(24)), findsOneWidget);
      await _toastGone(tester);

      demo.refuseWith = ApiError('You are not connected to this member.', statusCode: 404);
      await askToRemove('Priya Menon');
      await tester.tap(find.descendant(of: find.byKey(const ValueKey('li-dialog')), matching: find.text(mnRemove)));
      await _answer(tester);
      await tester.pumpAndSettle();
      expect(find.byKey(_row('u-priya')), findsNothing);
      expect(find.text(connectionsCount(23)), findsOneWidget);
      await _toastGone(tester);
      semantics.dispose();
    });

    testWidgets('removed on a profile, or blocked: the row leaves at once', (tester) async {
      final demo = DemoConnectionsRepository(now: _now);
      await _pump(tester, demo);
      NetworkEvents.removed('u-priya', source: 'a profile');
      BlockEvents.note('u-conn-0', blocked: true);
      await tester.pump();
      expect(find.byKey(_row('u-priya')), findsNothing);
      expect(find.byKey(_row('u-conn-0')), findsNothing);
      expect(find.text(connectionsCount(22)), findsOneWidget);
    });

    testWidgets('pull to refresh reads the list and the figures again', (tester) async {
      final demo = DemoConnectionsRepository(now: _now);
      final network = MyNetworkController(repository: demo, clock: () => _now);
      addTearDown(network.dispose);
      await _pump(tester, demo, network: network);
      await tester.fling(find.byKey(_list), const Offset(0, 400), 1000);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await _answer(tester);
      await tester.pumpAndSettle();
      expect(demo.calls.where((c) => c == 'myConnections:recent::1'), hasLength(2));
      expect(demo.calls, contains('summary:me'));
    });

    testWidgets('with no session above it, the page says it could not load', (tester) async {
      useLinkedInPhone(tester);
      await tester.pumpWidget(MaterialApp(theme: buildAppTheme(), home: const MyConnectionsScreen()));
      await tester.pump();
      expect(find.text(mnCouldNotLoadConnections), findsOneWidget);
      expect(find.byKey(const ValueKey('mn-error-retry')), findsOneWidget);
    });
  });

  group('"Connected … ago"', () {
    test('as LinkedIn says it, from now', () {
      String? ago(Duration d) => mnConnectedAgo(_now.subtract(d), now: _now);
      expect(mnConnectedAgo(null, now: _now), isNull);
      expect(ago(const Duration(seconds: 20)), 'Connected just now');
      expect(ago(const Duration(minutes: 1)), 'Connected 1 minute ago');
      expect(ago(const Duration(minutes: 59)), 'Connected 59 minutes ago');
      expect(ago(const Duration(hours: 5)), 'Connected 5 hours ago');
      expect(ago(const Duration(days: 1)), 'Connected 1 day ago');
      expect(ago(const Duration(days: 6)), 'Connected 6 days ago');
      expect(ago(const Duration(days: 14)), 'Connected 2 weeks ago');
      expect(ago(const Duration(days: 29)), 'Connected 4 weeks ago');
      expect(ago(const Duration(days: 30)), 'Connected 1 month ago');
      expect(ago(const Duration(days: 200)), 'Connected 6 months ago');
      expect(ago(const Duration(days: 365)), 'Connected 1 year ago');
      expect(ago(const Duration(days: 800)), 'Connected 2 years ago');
    });
  });
}

/// What the page's callbacks were handed.
class _Taps {
  final opened = <String>[];
  final messaged = <String>[];
  var findPeople = 0;
  var back = 0;
}

/// The page on LinkedIn's reference phone over [demo] (and [network] above it), its first answer drawn.
Future<_Taps> _pump(WidgetTester tester, DemoConnectionsRepository demo, {MyNetworkController? network}) async {
  useLinkedInPhone(tester);
  final taps = _Taps();
  final screen = MyConnectionsScreen(
    repository: demo,
    clock: () => _now,
    onOpenMember: (p) => taps.opened.add(p.id),
    onMessage: (p) => taps.messaged.add(p.id),
    onFindPeople: () => taps.findPeople++,
    onBack: () => taps.back++,
  );
  await tester.pumpWidget(
    MaterialApp(
      theme: buildAppTheme(),
      home: network == null ? screen : ChangeNotifierProvider<MyNetworkController>.value(value: network, child: screen),
    ),
  );
  await _answer(tester);
  return taps;
}

/// Lets the demo's answers land: its zero delay, then the frames they ask for.
Future<void> _answer(WidgetTester tester) async {
  for (var i = 0; i < 3; i++) {
    await tester.pump(Duration.zero);
  }
}

/// The toast's four seconds and its fade.
Future<void> _toastGone(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 5));
  await tester.pumpAndSettle();
}

bool Function(Widget) _dimmedTo(double opacity) =>
    (w) => w is Opacity && w.opacity == opacity;

/// Lets the API stack's answers land (a plain test's microtasks and the adapter's turns).
Future<void> _settle() => pumpEventQueue(times: 50);
