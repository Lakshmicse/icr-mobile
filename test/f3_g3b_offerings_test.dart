import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/features/mentor_desk/mentor_desk_controller.dart' show DeskTab;
import 'package:icr_mobile/features/mentor_desk/offerings/offerings_panel.dart';
import 'package:icr_mobile/features/mentorship_my/mentoring_clock.dart';

import 'helpers/fonts.dart';
import 'helpers/my_mentoring_hub.dart';
import 'mentor_desk_fakes.dart';
import 'mentor_offerings_fakes.dart';

/// Offerings on My Mentoring after device check 1 (10 Dec 2026). DC1-5: 1:1 Mentoring lists the programmes first,
/// then the single sessions, each under its own heading with its count, as the website's `OfferingsWorkspace.tsx`
/// does ("Programmes · 1", then "Single sessions · 4"). DC1-7: the panel's three tabs (owner, 7 Nov 2026) stay pinned
/// under the page's row of tabs while the list scrolls, as the two sides' sub-tabs do. Only invented content.
void main() {
  setUpAll(loadAppFonts);
  setUp(() => mentoringNow = () => offeringsNow);
  tearDown(() => mentoringNow = DateTime.now);

  double top(WidgetTester tester, Finder f) => tester.getTopLeft(f).dy;
  final pills = find.byKey(const ValueKey('offerings-tabs'));

  /// Four single sessions and one programme of two sessions, beside an ongoing plan.
  OfferingsWorld mixed() => OfferingsWorld(
    services: [
      serviceJson('svc-site', title: 'Site walk-through'),
      serviceJson('svc-career', title: 'Career clarity call'),
      serviceJson('svc-chat', title: 'Quick discussion'),
      serviceJson('svc-paid', title: 'Quick discussion (paid)', price: 50000),
    ],
    plans: [
      planJson(
        'plan-programme',
        kind: 'CURRICULUM',
        title: 'Chiller Plant Reliability Programme',
        price: 49900,
        modules: [moduleJson(1, 'Chiller Plant Walkdown'), moduleJson(2, 'Refrigerant and Oil Analysis')],
      ),
      planJson('plan-coaching'),
    ],
  );

  group('1:1 Mentoring (DC1-5)', () {
    testWidgets('the programmes first, then the single sessions, each under its heading with its count', (
      tester,
    ) async {
      await pumpOfferings(tester, mixed());
      // A small heading in capitals, as the app's other groups and the website's subheads are drawn.
      final programmes = find.text('PROGRAMMES · 1');
      final singles = find.text('SINGLE SESSIONS · 4');
      expect(programmes, findsOneWidget);
      expect(singles, findsOneWidget);
      final programme = find.byKey(const ValueKey('plan-plan-programme'));
      final order = [
        top(tester, find.byKey(const ValueKey('add-mentoring'))),
        top(tester, programmes),
        top(tester, programme),
        top(tester, singles),
        for (final id in ['svc-site', 'svc-career', 'svc-chat', 'svc-paid'])
          top(tester, find.byKey(ValueKey('service-$id'))),
        top(tester, find.text('Ongoing Plans')),
        top(tester, find.byKey(const ValueKey('plan-plan-coaching'))),
      ];
      expect(order, orderedEquals([...order]..sort()), reason: 'heading, programmes, heading, sessions, then plans');
      expect(find.byKey(const ValueKey('add-mentoring-count')), findsOneWidget);
      expect(
        find.descendant(of: find.byKey(const ValueKey('add-mentoring-count')), matching: find.text('5')),
        findsOneWidget,
        reason: 'the section still counts both kinds',
      );
    });

    testWidgets('a heading only over a kind that has a row, and none over an empty section', (tester) async {
      await pumpOfferings(tester, OfferingsWorld(plans: []));
      expect(find.text('SINGLE SESSIONS · 2'), findsOneWidget);
      expect(find.textContaining('PROGRAMMES'), findsNothing);

      await tester.pumpWidget(const SizedBox());
      await pumpOfferings(
        tester,
        OfferingsWorld(
          services: [],
          plans: [
            planJson(
              'plan-programme',
              kind: 'CURRICULUM',
              title: 'Chiller Plant Reliability Programme',
              modules: [moduleJson(1, 'Walkdown'), moduleJson(2, 'Analysis')],
            ),
          ],
        ),
      );
      expect(find.text('PROGRAMMES · 1'), findsOneWidget);
      expect(find.textContaining('SINGLE SESSIONS'), findsNothing);

      await tester.pumpWidget(const SizedBox());
      await pumpOfferings(tester, OfferingsWorld(services: [], plans: []));
      expect(find.textContaining('PROGRAMMES'), findsNothing);
      expect(find.textContaining('SINGLE SESSIONS'), findsNothing);
      expect(
        find.text('No 1:1 mentoring offerings yet. Offer a single session or a programme of up to 24 sessions.'),
        findsOneWidget,
      );
    });
  });

  group('the panel\'s tabs stay pinned (DC1-7)', () {
    /// Enough single sessions to scroll on a phone.
    OfferingsWorld long() => OfferingsWorld(
      services: [
        for (var i = 1; i <= 8; i++) serviceJson('svc-$i', title: 'Site walk-through $i', price: 99900, duration: 45),
      ],
    );

    testWidgets('scrolling the list leaves the three tabs where they are; another tab opens at its top', (
      tester,
    ) async {
      await pumpOfferings(tester, long(), height: 800);
      final before = top(tester, pills);
      final list = find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down).first;
      await tester.drag(list, const Offset(0, -600));
      await tester.pumpAndSettle();
      expect(tester.state<ScrollableState>(list).position.pixels, greaterThan(300), reason: 'the list did scroll');
      expect(pills.hitTestable(), findsOneWidget, reason: 'the tabs are still on the screen');
      expect(top(tester, pills), before, reason: 'where they were');
      await tester.tap(find.text('Resources'));
      await tester.pumpAndSettle();
      expect(find.text('Guides and templates mentees download after paying.'), findsOneWidget);
      expect(tester.state<ScrollableState>(list).position.pixels, 0, reason: 'Resources from its top');
    });

    testWidgets('on My Mentoring, the tabs stay under the page\'s row of tabs once the header card has gone, as the '
        'sides\' sub-tabs do', (tester) async {
      final offerings = OfferingsWorld(
        services: [
          for (var i = 1; i <= 8; i++) serviceJson('svc-$i', title: 'Site walk-through $i', price: 99900, duration: 45),
        ],
      );
      await pumpDesk(tester, DeskWorld(), tab: DeskTab.offerings, height: 900, extra: offerings.routes());
      expect(find.byType(OfferingsPanel), findsOneWidget);
      expect(pills.hitTestable(), findsOneWidget);
      await tester.drag(hubBodyList(), const Offset(0, -500));
      await tester.pumpAndSettle();
      await tester.drag(hubBodyList(), const Offset(0, -500));
      await tester.pumpAndSettle();
      final rowBottom = tester.getBottomLeft(hubRow).dy;
      expect(top(tester, hubRow), lessThan(120), reason: 'the header card scrolled away');
      expect(pills.hitTestable(), findsOneWidget, reason: 'the tabs are still on the screen');
      expect(top(tester, pills), inInclusiveRange(rowBottom, rowBottom + 16), reason: 'right under the row of tabs');
      expect(
        tester.state<ScrollableState>(hubBodyList()).position.pixels,
        greaterThan(0),
        reason: 'the list scrolled on under them',
      );
    });
  });
}
