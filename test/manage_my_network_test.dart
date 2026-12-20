import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/theme/app_theme.dart';
import 'package:icr_mobile/core/util/links.dart';
import 'package:icr_mobile/features/network/connections/connection_models.dart' show InvitationDirection;
import 'package:icr_mobile/features/network/connections/demo_connections_repository.dart';
import 'package:icr_mobile/features/network/connections/manage_invitations_screen.dart';
import 'package:icr_mobile/features/network/my_network/connections/my_connections_screen.dart';
import 'package:icr_mobile/features/network/my_network/look/mn_kit.dart';
import 'package:icr_mobile/features/network/my_network/manage/manage_my_network_screen.dart';
import 'package:icr_mobile/features/network/my_network/manage/mn_place_glyphs.dart';
import 'package:icr_mobile/features/network/my_network/my_network_controller.dart';
import 'package:icr_mobile/features/network/my_network/my_network_words.dart' show mnManageMyNetwork;
import 'package:provider/provider.dart';

import 'helpers/li_phone.dart';

final _now = DateTime(2026, 12, 15, 10);

ValueKey<String> _row(MnManageRow row) => ValueKey('mn-manage:${row.name}');

/// Manage my network (NETWORK.md D9): LinkedIn's rows (n18) with the website's overview figures
/// (`GET /network/summary`): Connections, Following & followers, Invites sent, Groups, Events, Chapters and Councils,
/// each with its figure and opening its page; a figure the API does not send leaves its row out; no count tiles; a
/// screen reader hears what a row shows.
void main() {
  tearDown(() => SiteRoutes.resolver = null);

  testWidgets('"Manage my network", a row for each list and place with its figure, read when the page opens', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final demo = DemoConnectionsRepository(now: _now);
    final network = _network(demo);
    await _pump(tester, network);

    expect(find.text(mnManageMyNetwork), findsOneWidget);
    expect(demo.calls, ['summary:me']);
    final rows = tester.widgetList<MnNavRow>(find.byType(MnNavRow)).toList();
    expect(
      [for (final r in rows) '${r.label} ${r.count}'],
      [
        'Connections 24',
        'Following & followers 8',
        'Invites sent 2',
        'Groups 3',
        'Events 2',
        'Chapters 2',
        'Councils 4',
      ],
    );
    expect(find.descendant(of: find.byKey(_row(MnManageRow.connections)), matching: find.text('24')), findsOneWidget);
    expect(rows.last.divider, isFalse, reason: 'no hairline under the last row');
    expect(rows.first.divider, isTrue);
    expect(find.bySemanticsLabel('Connections, 24'), findsOneWidget);
    // What the row shows, and what its one figure counts; the followers' figure is the Followers tab's to show.
    expect(find.bySemanticsLabel('Following & followers, 8 following'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('followers, .*12')), findsNothing, reason: 'never heard without being seen');
    expect(find.bySemanticsLabel('Invites sent, 2'), findsOneWidget);
    expect(find.descendant(of: find.byKey(_row(MnManageRow.invitesSent)), matching: find.text('2')), findsOneWidget);
    expect(find.bySemanticsLabel('Councils, 4'), findsOneWidget);
    expect(find.byType(MnPlaceIcon), findsNWidgets(3), reason: 'the calendar, the chapter and the council');
    semantics.dispose();
  });

  testWidgets('a figure the API does not send leaves its row out; 0 is drawn', (tester) async {
    final demo = DemoConnectionsRepository(now: _now)
      ..groups = null
      ..events = null
      ..chapters = 0;
    await _pump(tester, _network(demo));
    expect(find.byKey(_row(MnManageRow.groups)), findsNothing);
    expect(find.byKey(_row(MnManageRow.events)), findsNothing);
    expect(find.descendant(of: find.byKey(_row(MnManageRow.chapters)), matching: find.text('0')), findsOneWidget);
    expect(find.byType(MnNavRow), findsNWidgets(5));
  });

  testWidgets('before the figures: the three lists over a spinner; a failure says so, and Try again reads them', (
    tester,
  ) async {
    final demo = DemoConnectionsRepository(now: _now)
      ..gate = Completer<void>()
      // The read already on its way will fail (the demo decides when it is asked).
      ..failSummary = true;
    await _pump(tester, _network(demo));
    expect(
      [for (final r in tester.widgetList<MnNavRow>(find.byType(MnNavRow))) '${r.label} ${r.count}'],
      ['Connections null', 'Following & followers null', 'Invites sent null'],
    );
    expect(find.byKey(const ValueKey('mn-loading')), findsOneWidget);

    demo.gate!.complete();
    demo.gate = null;
    await _answer(tester);
    expect(find.byKey(const ValueKey('mn-loading')), findsNothing);
    expect(find.text(mnCouldNotLoadNetwork), findsOneWidget);
    expect(find.byType(MnNavRow), findsNWidgets(3));

    demo.failSummary = false;
    await tester.tap(find.byKey(const ValueKey('mn-error-retry')));
    await _answer(tester);
    expect(find.text(mnCouldNotLoadNetwork), findsNothing);
    expect(find.byType(MnNavRow), findsNWidgets(7));
    expect(demo.calls, ['summary:me', 'summary:me']);
  });

  testWidgets('figures read less than a minute ago are not read again; a pull reads them', (tester) async {
    final demo = DemoConnectionsRepository(now: _now);
    final network = _network(demo);
    unawaited(network.refreshSummary());
    await tester.pump(Duration.zero);
    await _pump(tester, network);
    expect(demo.calls, ['summary:me'], reason: 'the tab read them a moment ago');
    expect(find.byType(MnNavRow), findsNWidgets(7));

    demo.groups = 5;
    await tester.fling(find.byType(ListView), const Offset(0, 400), 1000);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await _answer(tester);
    await tester.pumpAndSettle();
    expect(demo.calls, ['summary:me', 'summary:me']);
    expect(find.descendant(of: find.byKey(_row(MnManageRow.groups)), matching: find.text('5')), findsOneWidget);
  });

  testWidgets('each row opens its page', (tester) async {
    final opened = <MnManageRow>[];
    final demo = DemoConnectionsRepository(now: _now);
    await _pump(tester, _network(demo), onOpen: (_, row) => opened.add(row));
    for (final row in MnManageRow.values) {
      await tester.tap(find.byKey(_row(row)));
    }
    expect(opened, MnManageRow.values);
    expect(
      [for (final r in MnManageRow.values) r.path],
      [null, null, null, '/groups', '/events', '/chapters', '/councils'],
    );
  });

  testWidgets('by default Connections opens the Connections page, Invites sent the Invitation manager on Sent, and a '
      'place the app’s own screen for it', (tester) async {
    final sitePages = <String>[];
    SiteRoutes.resolver = (uri) =>
        (context) async => sitePages.add(uri.path);
    final demo = DemoConnectionsRepository(now: _now);
    await _pump(tester, _network(demo));

    await tester.tap(find.byKey(_row(MnManageRow.groups)));
    await tester.tap(find.byKey(_row(MnManageRow.councils)));
    await tester.pump();
    expect(sitePages, ['/groups', '/councils']);

    await tester.tap(find.byKey(_row(MnManageRow.connections)));
    await tester.pumpAndSettle();
    expect(find.byType(MyConnectionsScreen), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('li-toolbar-back')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(_row(MnManageRow.invitesSent)));
    await tester.pumpAndSettle();
    final manager = tester.widget<ManageInvitationsScreen>(find.byType(ManageInvitationsScreen));
    expect(manager.direction, InvitationDirection.sent, reason: 'Invites sent opens the Invitation manager on Sent');
  });

  testWidgets('with no session above it: the three lists, no figures, no spinner', (tester) async {
    useLinkedInPhone(tester);
    await tester.pumpWidget(MaterialApp(theme: buildAppTheme(), home: const ManageMyNetworkScreen()));
    await tester.pump();
    expect(find.byType(MnNavRow), findsNWidgets(3));
    expect(find.byKey(const ValueKey('mn-loading')), findsNothing);
    expect(find.byKey(const ValueKey('mn-error')), findsNothing);
  });

  testWidgets('back', (tester) async {
    var back = 0;
    await _pump(tester, _network(DemoConnectionsRepository(now: _now)), onBack: () => back++);
    await tester.tap(find.byKey(const ValueKey('li-toolbar-back')));
    expect(back, 1);
  });
}

/// The session's controller over [demo], disposed after the test.
MyNetworkController _network(DemoConnectionsRepository demo) {
  final network = MyNetworkController(repository: demo, clock: () => _now);
  addTearDown(network.dispose);
  return network;
}

Future<void> _pump(
  WidgetTester tester,
  MyNetworkController network, {
  void Function(BuildContext context, MnManageRow row)? onOpen,
  VoidCallback? onBack,
}) async {
  useLinkedInPhone(tester);
  await tester.pumpWidget(
    MaterialApp(
      theme: buildAppTheme(),
      home: ChangeNotifierProvider<MyNetworkController>.value(
        value: network,
        child: ManageMyNetworkScreen(onOpen: onOpen, onBack: onBack),
      ),
    ),
  );
  await _answer(tester);
}

/// Lets the demo's answers land: its zero delay, then the frames they ask for.
Future<void> _answer(WidgetTester tester) async {
  for (var i = 0; i < 3; i++) {
    await tester.pump(Duration.zero);
  }
}
