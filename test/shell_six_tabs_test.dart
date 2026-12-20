import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/theme/app_theme.dart';
import 'package:icr_mobile/features/shell/app_shell.dart';
import 'package:icr_mobile/features/shell/icr_bottom_nav.dart';
import 'package:icr_mobile/features/shell/shell_page.dart';

/// The shell after the owner's 15 Dec 2026 call: "Remove the Marketplace from the Bottom Navigation bar and Replce it
/// with the My Network ." The bar is Home, Learning, Mentorship, My Network, Jobs, Discover; Marketplace stays a tab of
/// the shell with no slot, as Forums is, opened by `AppShell.goToTab` from the website's `/vendors` links, the app's
/// search, Home's rails and the drawer.
Widget _app({ValueNotifier<int>? badge, String? restorationId}) => MaterialApp(
  theme: buildAppTheme(),
  restorationScopeId: restorationId == null ? null : 'icr',
  home: AppShell(
    restorationId: restorationId,
    networkBadge: badge,
    home: Scaffold(
      body: Builder(
        builder: (ctx) => Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Text('the feed'),
            TextButton(onPressed: () => AppShell.goToTab(ctx, AppTab.marketplace), child: const Text('open the mart')),
            TextButton(
              onPressed: () => AppShell.push<void>(
                ctx,
                (c) => Scaffold(
                  body: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Text('a pushed page'),
                      TextButton(
                        onPressed: () => AppShell.goToTab(c, AppTab.marketplace),
                        child: const Text('the mart from here'),
                      ),
                    ],
                  ),
                ),
              ),
              child: const Text('push a page'),
            ),
          ],
        ),
      ),
    ),
    network: const Scaffold(body: Center(child: Text('my network page'))),
    marketplace: const Scaffold(body: Center(child: Text('the mart'))),
    jobs: const Scaffold(body: Center(child: Text('the jobs board'))),
  ),
);

AppTab _tab(WidgetTester tester) => tester.widget<IcrBottomNav>(find.byType(IcrBottomNav).first).current;

/// The bar items a screen reader hears as selected.
List<String> _lit(WidgetTester tester) => [
  for (final tab in IcrBottomNav.tabs)
    if (tester
            .getSemantics(find.bySemanticsLabel(RegExp('^${RegExp.escape(tab.label)}')).first)
            .flagsCollection
            .isSelected ==
        ui.Tristate.isTrue)
      tab.label,
];

void main() {
  testWidgets('the bar is six tabs, and its fourth, My Network, opens the network page with the count on it', (
    tester,
  ) async {
    final badge = ValueNotifier<int>(2);
    addTearDown(badge.dispose);
    await tester.pumpWidget(_app(badge: badge));
    final bar = find.byType(IcrBottomNav);
    for (final word in ['Home', 'Learning', 'Mentorship', 'My Network', 'Jobs', 'Discover']) {
      expect(
        find.descendant(of: bar, matching: find.text(word)),
        findsOneWidget,
        reason: word,
      );
    }
    expect(find.descendant(of: bar, matching: find.text('Marketplace')), findsNothing);
    expect(find.bySemanticsLabel('My Network, 2 new invitations'), findsOneWidget);

    await tester.tap(find.descendant(of: bar, matching: find.text('My Network')));
    await tester.pumpAndSettle();
    expect(_tab(tester), AppTab.network);
    expect(find.text('my network page'), findsOneWidget);
    expect(_lit(tester), ['My Network']);

    // Back from a tab goes Home, as from every other.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(_tab(tester), AppTab.home);
  });

  testWidgets('Marketplace opens through goToTab with no bar item lit, and Back from it goes Home', (tester) async {
    await tester.pumpWidget(_app());
    expect(find.text('the mart'), findsNothing, reason: 'a tab is built the first time it shows');

    await tester.tap(find.text('open the mart'));
    await tester.pumpAndSettle();
    expect(_tab(tester), AppTab.marketplace);
    expect(find.text('the mart'), findsOneWidget);
    expect(_lit(tester), isEmpty);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(_tab(tester), AppTab.home);
    expect(_lit(tester), ['Home']);
  });

  testWidgets('from a page pushed over the shell, goToTab leaves the page and shows the Mart', (tester) async {
    await tester.pumpWidget(_app());
    await tester.tap(find.text('push a page'));
    await tester.pumpAndSettle();
    expect(find.text('a pushed page'), findsOneWidget);

    await tester.tap(find.text('the mart from here'));
    await tester.pumpAndSettle();
    expect(find.text('a pushed page'), findsNothing);
    expect(_tab(tester), AppTab.marketplace);
    expect(find.text('the mart'), findsOneWidget);
  });

  for (final tab in [AppTab.marketplace, AppTab.network]) {
    testWidgets('the app comes back on ${tab.label} after Android ended it, by the tab\'s name', (tester) async {
      await tester.pumpWidget(_app(restorationId: 'shell-u1-c1'));
      if (tab == AppTab.marketplace) {
        await tester.tap(find.text('open the mart'));
      } else {
        await tester.tap(find.descendant(of: find.byType(IcrBottomNav), matching: find.text('My Network')));
      }
      await tester.pumpAndSettle();
      expect(_tab(tester), tab);

      await tester.restartAndRestore();
      expect(_tab(tester), tab);
      expect(find.text(tab == AppTab.marketplace ? 'the mart' : 'my network page'), findsOneWidget);
    });
  }

  testWidgets('a page pushed with the bar under it draws the shell\'s count on My Network', (tester) async {
    final badge = ValueNotifier<int>(4);
    addTearDown(badge.dispose);
    await tester.pumpWidget(_app(badge: badge));
    final shell = tester.element(find.text('the feed'));
    AppShell.push<void>(
      shell,
      (c) => const ShellPage(
        tab: AppTab.home,
        child: Center(child: Text('an events page')),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('an events page'), findsOneWidget);
    expect(find.text('4'), findsOneWidget, reason: "the pushed page's bar, the shell's own is under the page");

    badge.value = 0;
    await tester.pump();
    expect(find.byType(NavBadge), findsNothing);
  });
}
