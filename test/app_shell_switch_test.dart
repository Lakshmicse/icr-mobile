import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/features/shell/app_shell.dart';
import 'package:icr_mobile/features/shell/icr_bottom_nav.dart';

/// A company switch made while a page is open over the tabs: on the website (the app reads the session again when the
/// menu opens or the app comes back to the front), or in My Companies, which stays open saying "Now acting for …".
/// `_SessionGate` (`lib/app.dart`) then builds the app again for the new company under the page, in an
/// [AnimatedSwitcher] keyed on the company, and closes no page. The shell the page was opened from stays mounted under
/// it, frozen as it fades out, until the page is left. Until 18 Dec 2026 a tab or the menu opened from the page went to
/// that shell, which then left: the member landed on the new company's Home with the menu closed.
void main() {
  /// The signed-in app as `_SessionGate` builds it: one shell per company, swapped by an [AnimatedSwitcher] keyed on
  /// the company. Each shell names its company on its Home and Jobs tabs and in its menu.
  Widget signedIn(ValueNotifier<String> company) => MaterialApp(
    home: ValueListenableBuilder<String>(
      valueListenable: company,
      builder: (context, id, _) => AnimatedSwitcher(
        duration: const Duration(milliseconds: 250),
        child: AppShell(
          key: ValueKey('shell-$id'),
          home: Scaffold(body: Center(child: Text('home of $id'))),
          jobs: Scaffold(body: Center(child: Text('jobs of $id'))),
          drawer: Drawer(child: Text('menu of $id')),
        ),
      ),
    ),
  );

  /// Acting for co-a with a page pushed over its Home, then switched to co-b. Returns a context on the page.
  Future<BuildContext> switchUnderPage(WidgetTester tester) async {
    final company = ValueNotifier('co-a');
    addTearDown(company.dispose);
    await tester.pumpWidget(signedIn(company));
    late BuildContext page;
    unawaited(
      AppShell.push<void>(tester.element(find.text('home of co-a')), (context) {
        page = context;
        return const Scaffold(body: Center(child: Text('a page')));
      }),
    );
    await tester.pumpAndSettle();
    expect(find.text('a page'), findsOneWidget);

    company.value = 'co-b';
    await tester.pumpAndSettle();
    expect(find.text('a page'), findsOneWidget, reason: 'the switch closes no page');
    // Under the page: the shell it was opened from, frozen as it fades out, and the one built for co-b.
    expect(find.text('home of co-a', skipOffstage: false), findsOneWidget);
    expect(find.text('home of co-b', skipOffstage: false), findsOneWidget);
    return page;
  }

  testWidgets("a tab opened from a page left open across a company switch opens in the new company's shell", (
    tester,
  ) async {
    final page = await switchUnderPage(tester);

    AppShell.goToTab(page, AppTab.jobs);
    await tester.pumpAndSettle();
    expect(find.text('a page'), findsNothing, reason: 'a tab leaves the page, as it always has');
    expect(find.text('jobs of co-b'), findsOneWidget);
    expect(find.text('home of co-a', skipOffstage: false), findsNothing, reason: 'the old shell has left');
  });

  testWidgets("the menu opened from such a page is the new company's", (tester) async {
    final page = await switchUnderPage(tester);

    AppShell.openDrawer(page);
    await tester.pumpAndSettle();
    expect(find.text('a page'), findsNothing, reason: 'the menu leaves the page, as it always has');
    expect(find.text('menu of co-b'), findsOneWidget);
    expect(find.text('menu of co-a', skipOffstage: false), findsNothing);
  });
}
