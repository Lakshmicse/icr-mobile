@Tags(['golden'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/features/account/widgets/account_kit.dart' show CoverBand;
import 'package:icr_mobile/features/network/connections/demo_connections_repository.dart';
import 'package:icr_mobile/features/network/my_network/connections/my_connections_controller.dart';
import 'package:icr_mobile/features/network/my_network/connections/my_connections_screen.dart';
import 'package:icr_mobile/features/network/my_network/manage/manage_my_network_screen.dart';
import 'package:icr_mobile/features/network/my_network/my_network_controller.dart';
import 'package:icr_mobile/features/network/connections/connection_models.dart' show MnConnectionSort;
import 'package:provider/provider.dart';

import '../helpers/fonts.dart';
import 'groups_kit_golden_test.dart' show pumpScreen, shadowedGolden, shot;

/// My Network's two lists pages (docs/network/NETWORK.md D7, D9) on LinkedIn's reference phone (1080 x 2400 px at
/// 2.625 px per dp, a 24 dp status bar and a 24 dp gesture bar), drawn from the demo's invented people on a fixed day,
/// so each golden lies over the capture it was measured on: `n02-connections.png` for the Connections page (its
/// toolbar, the count line with search and sort, the white under the list and the warm ground below it) and
/// `n18-more-tab.png` for Manage my network's rows. The sort sheet, the ⋮ sheet and the remove dialog are the groups'
/// sheet and dialog (m-captures). Nothing of the captures' people is used.
/// Refresh with `flutter test --no-pub --update-goldens test/golden/my_network_lists_golden_test.dart`.
void main() {
  setUpAll(loadAppFonts);
  setUp(() {
    CoverBand.loadArt = false;
    MnConnectionsController.visitSort = MnConnectionSort.recent;
  });
  tearDown(() {
    CoverBand.loadArt = true;
    MnConnectionsController.visitSort = MnConnectionSort.recent;
  });

  shadowedGolden('Connections: the toolbar, "24 connections" with search and sort, the rows (n02)', (tester) async {
    await pumpScreen(tester, _connections(DemoConnectionsRepository(now: _now)));
    await expectLater(await shot(tester), matchesGoldenFile('goldens/my_network_connections.png'));
  });

  shadowedGolden('Connections, a short list: 40 dp of white under the last row, then the warm ground (n02)', (
    tester,
  ) async {
    await pumpScreen(tester, _connections(DemoConnectionsRepository(now: _now, connectionCount: 3)));
    await expectLater(await shot(tester), matchesGoldenFile('goldens/my_network_connections_short.png'));
  });

  shadowedGolden('Connections: Sort by, Recently added chosen', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpScreen(tester, _connections(DemoConnectionsRepository(now: _now)));
    await tester.tap(find.bySemanticsLabel('Sort by, Recently added'));
    await tester.pumpAndSettle();
    await expectLater(await shot(tester), matchesGoldenFile('goldens/my_network_connections_sort.png'));
    semantics.dispose();
  });

  shadowedGolden('Connections: a row’s ⋮ sheet, then the remove dialog', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpScreen(tester, _connections(DemoConnectionsRepository(now: _now)));
    await tester.tap(find.bySemanticsLabel('More actions for Priya Menon'));
    await tester.pumpAndSettle();
    await expectLater(await shot(tester), matchesGoldenFile('goldens/my_network_connections_more.png'));
    await tester.tap(find.byKey(const ValueKey('mn-remove-connection')));
    await tester.pumpAndSettle();
    await expectLater(await shot(tester), matchesGoldenFile('goldens/my_network_connections_remove.png'));
    semantics.dispose();
  });

  shadowedGolden('Connections: the search field and what it found', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpScreen(tester, _connections(DemoConnectionsRepository(now: _now)));
    await tester.tap(find.bySemanticsLabel('Search connections'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('mn-connections-search')), 'menon');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    // The caret's blink is not drawn: the field keeps focus but the shot is the same every run.
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    await expectLater(await shot(tester), matchesGoldenFile('goldens/my_network_connections_search.png'));
    semantics.dispose();
  });

  shadowedGolden('Connections, none yet: why, and People you may know', (tester) async {
    final demo = DemoConnectionsRepository(now: _now, connectionCount: 1)..removed.add('u-priya');
    await pumpScreen(tester, _connections(demo));
    await expectLater(await shot(tester), matchesGoldenFile('goldens/my_network_connections_empty.png'));
  });

  shadowedGolden('Manage my network: a row for each list and place with its figure (n18)', (tester) async {
    final network = MyNetworkController(
      repository: DemoConnectionsRepository(now: _now),
      clock: () => _now,
    );
    addTearDown(network.dispose);
    await pumpScreen(
      tester,
      const ManageMyNetworkScreen(),
      around: (app) => ChangeNotifierProvider<MyNetworkController>.value(value: network, child: app),
    );
    await expectLater(await shot(tester), matchesGoldenFile('goldens/my_network_manage.png'));
  });
}

/// The demo's day.
final _now = DateTime(2026, 12, 15, 10);

Widget _connections(DemoConnectionsRepository demo) => MyConnectionsScreen(repository: demo, clock: () => _now);
