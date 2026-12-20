import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/api/api_client.dart';
import 'package:icr_mobile/core/theme/app_theme.dart';
import 'package:icr_mobile/features/mentorship_my/mentee_side/mentee_purchases.dart'
    show awaitsReview, waitingForReviewLine;
import 'package:icr_mobile/features/mentorship_my/sessions/sides.dart';
import 'package:icr_mobile/features/mentorship_my/widgets/kit.dart';
import 'package:provider/provider.dart';

import 'helpers/fonts.dart';
import 'helpers/mentee_side_world.dart';
import 'helpers/mentor_side_world.dart' show MentorWorld, pumpEngagements;

/// R2-2 (second device check, 10 Dec 2026): on Mentoring Sessions › Past, a member whose only closed purchases are held
/// 1:1 calls she has not reviewed read "Past Purchases · Newest First" and "Nothing you bought has finished yet."
/// right under those calls, marked Completed. The calls are hers: they wait under Mentors › Action Needed for her
/// review (decision C8), so Past Purchases leaves them out. While any wait there, the list says where they are, in the
/// words the page shows (the Mentors pill, the Action Needed heading); "Newest First" sorts only a list with rows. The
/// mentor's twin list, Past Engagements, drops its "Newest First" on an empty list the same way.
void main() {
  setUpAll(loadAppFonts);
  useDesignClock();

  Future<void> pump(WidgetTester tester, MenteeSideWorld w, {MenteeTab tab = MenteeTab.past}) async {
    final api = w.api();
    tester.view.physicalSize = const Size(822, 6000);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      Provider<ApiClient>.value(
        value: api.client(),
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildAppTheme(),
          home: menteeSessionsPage(api, LinkRecorder(), tab: tab),
        ),
      ),
    );
    await settle(tester);
    await settle(tester);
  }

  /// A 1:1 held on [day] November that the member has not reviewed: it waits under Mentors › Action Needed.
  Map<String, Object?> heldCall(String id, int day) => boughtJson(
    id,
    title: 'Soft Services KPI Review',
    mentor: Cast.vivek,
    status: 'FULFILLED',
    createdAt: designDay(day - 2, 9, 0, 11),
    paidAt: designDay(day - 2, 9, 0, 11),
    fulfilledAt: designDay(day, 19, 0, 11),
    booking: bookingJson(id: 'bk-$id', at: designDay(day, 18, 0, 11), status: 'COMPLETED'),
  );

  /// The design's world with nothing closed but [calls] held calls waiting for a review (the device's case: three).
  MenteeSideWorld onlyWaiting(int calls) {
    final w = MenteeSideWorld();
    w.purchases.removeWhere((p) => !MenteeSideWorld.isOpen(p) && !MenteeSideWorld.isRequest(p));
    w.purchases.addAll([for (var i = 0; i < calls; i++) heldCall('p-held-$i', 20 - i)]);
    return w;
  }

  String? noteOf(WidgetTester tester, String title) =>
      tester.widget<SectionTitle>(find.widgetWithText(SectionTitle, title)).note;

  const nothingYet = 'Nothing you bought has finished yet.';
  const threeWaiting = '3 calls waiting for your review are under Mentors, in Action Needed.';
  const oneWaiting = '1 call waiting for your review is under Mentors, in Action Needed.';

  group('Mentoring Sessions › Past › Past Purchases', () {
    testWidgets('three held calls waiting for a review and nothing else closed: the list says where they are, and '
        'sorts nothing', (tester) async {
      await pump(tester, onlyWaiting(3));
      expect(find.text('Past Purchases'), findsOneWidget);
      expect(find.text(nothingYet), findsNothing, reason: 'the calls above did happen');
      expect(find.text(threeWaiting), findsOneWidget);
      expect(noteOf(tester, 'Past Purchases'), isNull, reason: '"Newest First" sorts an empty list');
      for (var i = 0; i < 3; i++) {
        expect(find.byKey(ValueKey('closed-p-held-$i')), findsNothing, reason: 'C8: they wait under Action Needed');
      }
    });

    testWidgets('the place it names is where the page shows them: the Mentors pill, under Action Needed', (
      tester,
    ) async {
      await pump(tester, onlyWaiting(3));
      final pill = find.descendant(of: find.byType(SegmentTabs), matching: find.text('Mentors'));
      expect(pill, findsOneWidget);
      await tester.tap(pill);
      await settle(tester);
      await settle(tester);
      final heading = find.widgetWithText(SectionTitle, 'Action Needed');
      expect(heading, findsOneWidget);
      for (var i = 0; i < 3; i++) {
        final row = find.byKey(ValueKey('purchase-p-held-$i'));
        expect(row, findsOneWidget);
        expect(tester.getTopLeft(row).dy, greaterThan(tester.getTopLeft(heading).dy));
        expect(find.descendant(of: row, matching: find.text('Leave a Review')), findsOneWidget);
      }
    });

    testWidgets('one call waiting: "1 call … is"', (tester) async {
      await pump(tester, onlyWaiting(1));
      expect(find.text(oneWaiting), findsOneWidget);
      expect(find.text(nothingYet), findsNothing);
      expect(noteOf(tester, 'Past Purchases'), isNull);
    });

    testWidgets('calls waiting beside purchases that closed: the line first, then the rows, newest first', (
      tester,
    ) async {
      final w = MenteeSideWorld()..purchases.addAll([heldCall('p-held-a', 26), heldCall('p-held-b', 24)]);
      await pump(tester, w);
      final line = find.text('2 calls waiting for your review are under Mentors, in Action Needed.');
      expect(line, findsOneWidget);
      expect(noteOf(tester, 'Past Purchases'), 'Newest First');
      final firstRow = find.byKey(const ValueKey('closed-p-tracker'));
      expect(firstRow, findsOneWidget);
      expect(tester.getTopLeft(line).dy, lessThan(tester.getTopLeft(firstRow).dy));
      expect(
        tester.getTopLeft(line).dy,
        greaterThan(tester.getTopLeft(find.text('Past Purchases')).dy),
        reason: 'under the heading',
      );
      expect(find.text(nothingYet), findsNothing);
    });

    testWidgets('nothing closed and nothing waiting: nothing has finished yet, and nothing to sort', (tester) async {
      await pump(tester, onlyWaiting(0));
      expect(find.text(nothingYet), findsOneWidget);
      expect(find.textContaining('waiting for your review'), findsNothing);
      expect(noteOf(tester, 'Past Purchases'), isNull);
    });

    testWidgets('purchases that closed and nothing waiting: the rows newest first, no line', (tester) async {
      await pump(tester, MenteeSideWorld());
      expect(noteOf(tester, 'Past Purchases'), 'Newest First');
      expect(find.byKey(const ValueKey('closed-p-tracker')), findsOneWidget);
      expect(find.textContaining('waiting for your review'), findsNothing);
      expect(find.text(nothingYet), findsNothing);
    });

    testWidgets('a failed read of what closed: Try Again, and nothing to sort', (tester) async {
      final w = MenteeSideWorld();
      final api = w.api(
        extra: {
          'GET /mentor-services/purchases/mine': (o) => o.queryParameters['scope'] == 'closed'
              ? refuse('Purchases are unavailable.', status: 503)
              : w.purchasesPage(o.queryParameters),
        },
      );
      tester.view.physicalSize = const Size(822, 6000);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        Provider<ApiClient>.value(
          value: api.client(),
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: buildAppTheme(),
            home: menteeSessionsPage(api, LinkRecorder(), tab: MenteeTab.past),
          ),
        ),
      );
      await settle(tester);
      await settle(tester);
      expect(find.text('Unable to Load My Past Purchases'), findsOneWidget);
      expect(noteOf(tester, 'Past Purchases'), isNull);
    });
  });

  group('Mentor Engagements › Past › Past Engagements, the twin list', () {
    testWidgets('nothing closed: nothing has finished yet, and nothing to sort', (tester) async {
      await pumpEngagements(tester, world: MentorWorld()..closed = [], tab: MentorTab.past);
      expect(find.text('Nothing has finished yet.'), findsOneWidget);
      expect(noteOf(tester, 'Past Engagements'), isNull);
    });

    testWidgets('sales that closed: newest first', (tester) async {
      await pumpEngagements(tester, tab: MentorTab.past, height: 3600);
      expect(noteOf(tester, 'Past Engagements'), 'Newest First');
      expect(find.byKey(const ValueKey('closed-p-scorecard')), findsOneWidget);
    });
  });

  group('the line\'s words', () {
    test('none waiting: no line; one: "1 call … is"; more: "n calls … are"', () {
      expect(waitingForReviewLine(0), isNull);
      expect(waitingForReviewLine(1), oneWaiting);
      expect(waitingForReviewLine(3), threeWaiting);
    });

    test('it counts the held 1:1 calls not reviewed, and only those (C8)', () {
      final held = boughtOf(heldCall('p-held', 20));
      final reviewed = boughtOf({...heldCall('p-done', 19), 'hasReview': true});
      final file = boughtOf(
        boughtJson(
          'p-file',
          type: 'RESOURCE',
          title: 'Portfolio Lease Tracker Template',
          mentor: Cast.chetan,
          status: 'FULFILLED',
          fulfilledAt: designDay(18, 9, 0, 11),
        ),
      );
      expect(
        [
          for (final p in [held, reviewed, file]) awaitsReview(p),
        ],
        [true, false, false],
      );
    });
  });
}
