/// Finding and choosing My Mentoring's tabs (owner, 10 Dec 2026: one page, one row of tabs) in a widget test.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/features/mentorship_my/hub/hub_model.dart';
import 'package:icr_mobile/features/mentorship_my/hub/hub_tab_row.dart';

/// My Mentoring's tab row.
final hubRow = find.byKey(const ValueKey('hub-tabs'));

/// One tab of the row.
Finder hubTabFinder(HubTab tab) => find.byKey(ValueKey('hub-tab-${tab.key}'));

/// The open tab.
HubTab openHubTabOf(WidgetTester tester) => tester.widget<HubTabRow>(hubRow).selected;

/// The tabs the row shows, in order.
List<HubTab> hubTabsOf(WidgetTester tester) => tester.widget<HubTabRow>(hubRow).tabs;

/// Taps [tab], first bringing it into view along the row as a member's swipe would (the row is wider than a phone).
Future<void> openHubTab(WidgetTester tester, HubTab tab) async {
  final target = hubTabFinder(tab);
  final toTheLeft = tester.getCenter(target).dx < tester.getTopLeft(hubRow).dx;
  await tester.dragUntilVisible(target, hubRow, Offset(toTheLeft ? 120 : -120, 0));
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
  await tester.pumpAndSettle();
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
  await tester.pumpAndSettle();
}

/// The open tab's own list: the first scrollable that runs down the page under the row (the side tabs' pills run
/// across).
Finder hubBodyList() => find
    .descendant(
      of: find.byWidgetPredicate(
        (w) =>
            w is KeyedSubtree &&
            w.key is ValueKey<String> &&
            (w.key! as ValueKey<String>).value.startsWith('hub-body-'),
      ),
      matching: find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down),
    )
    .first;
