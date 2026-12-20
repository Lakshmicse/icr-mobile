import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/api/api_client.dart';
import 'package:icr_mobile/core/theme/app_theme.dart';
import 'package:icr_mobile/features/mentorship_my/mentee_side/mentee_purchases.dart';
import 'package:icr_mobile/features/mentorship_my/mentee_side/mentee_sessions_tabs.dart' show menteeClosedPurchase;
import 'package:icr_mobile/features/mentorship_my/mentoring_models.dart' show PlanTerm;
import 'package:icr_mobile/features/mentorship_my/sessions/sides.dart';
import 'package:provider/provider.dart';

import 'helpers/fonts.dart';
import 'helpers/mentee_side_world.dart';

/// My Mentoring › Mentoring Sessions against the website, from the first device check (10 Dec 2026): a held 1:1 reads
/// the day of the call, not the day it was marked held (DC1-1), and the member's side lists the ended plan terms the
/// website lists (completed, expired, refund due, refunded, declined), never one cancelled before it was paid (DC1-2),
/// and the line under a mentor's name is the website's role line, their company in practice (DC1-6).
void main() {
  setUpAll(loadAppFonts);
  useDesignClock();
  final repo = repoOf(FakeApi({}));

  Future<void> pump(WidgetTester tester, MenteeSideWorld w, {MenteeTab? tab}) async {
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

  Finder inRow(String key, String text) => find.descendant(of: find.byKey(ValueKey(key)), matching: find.text(text));

  /// A 1:1 held on Fri 20 Nov at 6:00 PM that the mentor marked held two days later, on 22 Nov.
  Map<String, Object?> heldCall(String id, {bool reviewed = false, bool booked = true}) => boughtJson(
    id,
    title: 'Soft Services KPI Review',
    mentor: Cast.vivek,
    status: 'FULFILLED',
    hasReview: reviewed,
    createdAt: designDay(18, 8, 0, 11),
    paidAt: designDay(18, 8, 0, 11),
    fulfilledAt: designDay(22, 10, 0, 11),
    booking: booked ? bookingJson(id: 'bk-$id', at: designDay(20, 18, 0, 11), status: 'COMPLETED') : null,
  );

  group('DC1-1: a held 1:1 reads the day of the call', () {
    test('"Held 20 Nov": the day it was booked for, not the day it was marked held', () {
      expect(heldOnLine(repo.purchaseFrom(heldCall('p-kpi'))), 'Held 20 Nov');
    });

    test('a held 1:1 with no booking falls back to the day it was marked held', () {
      expect(heldOnLine(repo.purchaseFrom(heldCall('p-kpi', booked: false))), 'Held 22 Nov');
    });

    test('Past Purchases says the same of a reviewed call; a file and a seat keep the day they were delivered', () {
      final call = repo.purchaseFrom(heldCall('p-kpi', reviewed: true));
      expect(menteeClosedPurchase(call).outcome, 'Held 20 Nov');
      final file = repo.purchaseFrom(
        boughtJson(
          'p-file',
          type: 'RESOURCE',
          title: 'Portfolio Lease Tracker Template',
          mentor: Cast.chetan,
          status: 'FULFILLED',
          paidAt: designDay(18, 9, 0, 11),
          fulfilledAt: designDay(18, 9, 0, 11),
        ),
      );
      expect(menteeClosedPurchase(file).outcome, 'Delivered 18 Nov');
      final seat = repo.purchaseFrom(
        boughtJson(
          'p-seat',
          type: 'GROUP_SESSION',
          title: 'Space Utilisation Basics',
          mentor: Cast.aarav,
          status: 'FULFILLED',
          paidAt: designDay(10, 9, 0, 11),
          fulfilledAt: designDay(14, 12, 0, 11),
        ),
      );
      expect(menteeClosedPurchase(seat).outcome, 'Held 14 Nov');
    });

    testWidgets('Action Needed: a held call waiting for a review reads the day it took place', (tester) async {
      await pump(tester, MenteeSideWorld()..purchases.add(heldCall('p-kpi')));
      expect(inRow('purchase-p-kpi', 'Leave a Review'), findsOneWidget);
      expect(inRow('purchase-p-kpi', 'Held 20 Nov'), findsOneWidget);
      expect(inRow('purchase-p-kpi', 'Held 22 Nov'), findsNothing);
    });

    testWidgets('Past Purchases: a reviewed call reads the day it took place', (tester) async {
      await pump(tester, MenteeSideWorld()..purchases.add(heldCall('p-kpi', reviewed: true)), tab: MenteeTab.past);
      expect(inRow('closed-p-kpi', 'Held 20 Nov'), findsOneWidget);
      expect(inRow('closed-p-kpi', 'Held 22 Nov'), findsNothing);
      // A file keeps the day it was delivered.
      expect(inRow('closed-p-tracker', 'Delivered 18 Nov'), findsOneWidget);
    });
  });

  group('DC1-2: Past Purchases holds the ended terms the website lists, never a cancelled one', () {
    PlanTerm term(String status) => repo.planTermFrom(termJson('t-$status', status: status));

    /// Two programmes asked for and cancelled before anything was paid: the payment window closed on one, the
    /// member withdrew the other while it waited on the mentor.
    List<Map<String, Object?>> cancelled() => [
      termJson(
        't-window',
        title: 'Chiller Plant Reliability Programme',
        status: 'CANCELLED',
        counterpart: Cast.vivek,
        cancelReason: 'The payment window closed.',
      ),
      termJson(
        't-withdrawn',
        title: 'Energy Audit Programme',
        status: 'CANCELLED',
        counterpart: Cast.aarav,
        totalPaisa: 0,
        cancelReason: 'Withdrawn before the mentor answered.',
      ),
    ];

    test('a term to pay for waits on the member; one waiting on the mentor or running is active', () {
      expect(termHomeOf(term('PENDING_PAYMENT')), MenteeHome.needs);
      expect(termHomeOf(term('PENDING_MENTOR')), MenteeHome.active);
      expect(termHomeOf(term('ACTIVE')), MenteeHome.active);
    });

    test('completed, expired, refund due, refunded and declined are past, as the website\'s usePlanTerms().past', () {
      for (final s in ['COMPLETED', 'EXPIRED', 'REFUND_DUE', 'REFUNDED', 'DECLINED']) {
        expect(termHomeOf(term(s)), MenteeHome.past, reason: s);
      }
    });

    test('a cancelled term was never paid and has no home; nor has a status the website does not list', () {
      expect(termHomeOf(term('CANCELLED')), isNull);
      expect(termHomeOf(term('SOMETHING_NEW')), isNull);
    });

    testWidgets('Past Purchases leaves out the cancelled programmes and keeps the ended ones', (tester) async {
      final w = MenteeSideWorld()
        ..terms.addAll([
          ...cancelled(),
          termJson('t-done', title: 'Lease Strategy Programme', status: 'COMPLETED', counterpart: Cast.chetan),
          termJson(
            't-no',
            title: 'Vendor Scorecard Programme',
            status: 'DECLINED',
            counterpart: Cast.hema,
            declineReason: 'Fully booked until March.',
          ),
          termJson(
            't-back',
            title: 'Space Planning Plan',
            status: 'REFUNDED',
            kind: 'RECURRING',
            counterpart: Cast.bina,
          ),
        ]);
      await pump(tester, w, tab: MenteeTab.past);
      expect(find.text('Past Purchases'), findsOneWidget);
      expect(find.byKey(const ValueKey('closed-t-window')), findsNothing);
      expect(find.byKey(const ValueKey('closed-t-withdrawn')), findsNothing);
      expect(find.text('Chiller Plant Reliability Programme'), findsNothing);
      expect(find.textContaining('The payment window closed.'), findsNothing);
      expect(find.text('Energy Audit Programme'), findsNothing);
      expect(inRow('closed-t-done', 'Lease Strategy Programme'), findsOneWidget);
      expect(inRow('closed-t-no', 'Declined · Reason: Fully booked until March.'), findsOneWidget);
      expect(inRow('closed-t-back', 'Space Planning Plan'), findsOneWidget);
      // What was bought and closed is still listed after the terms.
      expect(find.byKey(const ValueKey('closed-p-tracker')), findsOneWidget);
    });

    testWidgets('with only cancelled programmes behind them, Past Purchases says nothing has finished', (tester) async {
      final w = MenteeSideWorld()..terms.addAll(cancelled());
      w.purchases.removeWhere((p) => !MenteeSideWorld.isOpen(p) && !MenteeSideWorld.isRequest(p));
      await pump(tester, w, tab: MenteeTab.past);
      expect(find.text('Nothing you bought has finished yet.'), findsOneWidget);
      expect(find.text('Chiller Plant Reliability Programme'), findsNothing);
    });

    testWidgets('Mentors: a cancelled programme is neither waiting on the member nor active', (tester) async {
      await pump(tester, MenteeSideWorld()..terms.addAll(cancelled()));
      expect(find.byKey(const ValueKey('term-t-window')), findsNothing);
      expect(find.byKey(const ValueKey('term-t-withdrawn')), findsNothing);
      expect(find.text('Chiller Plant Reliability Programme'), findsNothing);
    });

    testWidgets('a finished mentor whose programme was cancelled before it began reads as the free mentorship it was', (
      tester,
    ) async {
      final w = MenteeSideWorld()
        ..terms.add(
          termJson(
            't-never',
            title: 'Chiller Plant Reliability Programme',
            status: 'CANCELLED',
            counterpart: Cast.vivek,
            mentorshipId: 'pair-vivek-done',
            createdAt: designDay(20, 10, 0, 9),
            cancelReason: 'The payment window closed.',
          ),
        );
      await pump(tester, w);
      await tester.tap(find.byKey(const ValueKey('fold-Finished')));
      await tester.pumpAndSettle();
      expect(inRow('mentor-pair-vivek-done', 'Free Mentorship · Monthly · Since 2 Jun'), findsOneWidget);
      expect(find.textContaining('Chiller Plant Reliability Programme'), findsNothing);
    });
  });

  group('DC1-6: the line under a mentor\'s name is their company, as the website\'s My mentors row', () {
    const headline = 'Director, Portfolio Operations · Silverline Corporate Realty';

    test('their company, when the API sends no title (a pairing\'s mentor never has one)', () {
      expect(mentorRoleLine(company: 'Silverline Corporate Realty', headline: headline), 'Silverline Corporate Realty');
    });

    test('their title at their company, or the title alone (the website\'s useRoleLine)', () {
      expect(
        mentorRoleLine(title: 'Director, Portfolio Operations', company: 'Silverline Corporate Realty'),
        'Director, Portfolio Operations at Silverline Corporate Realty',
      );
      expect(
        mentorRoleLine(title: 'Director, Portfolio Operations', headline: headline),
        'Director, Portfolio Operations',
      );
    });

    test('their headline when they name neither; no line when there is nothing to say', () {
      expect(mentorRoleLine(headline: headline), headline);
      expect(
        mentorRoleLine(title: ' ', company: '', headline: headline),
        headline,
        reason: 'blanks are nothing',
      );
      expect(mentorRoleLine(), isNull);
    });

    testWidgets('My Mentors: the company under the name, not the headline', (tester) async {
      final w = MenteeSideWorld();
      // A pairing's mentor as the API sends one (`toPerson`, no title): the company and the headline, nothing else.
      final pairing = w.pairings.firstWhere((p) => p['id'] == 'pair-chetan');
      pairing['mentor'] = {
        ...(pairing['mentor']! as Map<String, Object?>),
        'title': null,
        'designation': null,
        'companyName': null,
        'company': {'name': Cast.chetan.company, 'logoUrl': null},
      };
      await pump(tester, w);
      expect(inRow('mentor-pair-chetan', 'Silverline Corporate Realty'), findsOneWidget);
      expect(inRow('mentor-pair-chetan', Cast.chetan.headline), findsNothing);
    });
  });
}
