import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/api/api_error.dart';
import 'package:icr_mobile/features/messaging/messaging_repository.dart';
import 'package:icr_mobile/features/mentorship_my/mentoring_format.dart' show moneyLabel;
import 'package:icr_mobile/features/mentorship_my/mentoring_models.dart';
import 'package:icr_mobile/features/mentorship_my/pairing_screen.dart';
import 'package:icr_mobile/features/mentorship_my/sessions/side_rows.dart';
import 'package:icr_mobile/features/mentorship_my/sessions/sides.dart';
import 'package:icr_mobile/features/mentorship_my/widgets/kit.dart';
import 'package:provider/provider.dart';

import 'helpers/fonts.dart';
import 'helpers/mentor_side_world.dart';
import 'messaging_fakes.dart' show FakeMessagingRepository;

/// DC1-3 (device check 1, 10 Dec 2026): the mentor's closed plans. Under My Mentees the website has a "Past plans"
/// fold (`WorkWorkspace.tsx`: `closedTerms = w.terms.filter(isClosedTerm)`, COMPLETED, EXPIRED, REFUND_DUE, REFUNDED,
/// CANCELLED and DECLINED), each plan with whom, how it ended, Open pairing and Message, and Refund this term on a paid
/// one that ended; a link naming a closed plan opens the fold on it. The app had nothing of it. Only ICR's test personas
/// and invented content.
void main() {
  setUpAll(loadAppFonts);
  useDesignClock();
  final repo = repoOf(FakeApi({}));

  Finder inRow(String key, Finder what) => find.descendant(of: find.byKey(ValueKey(key)), matching: what);
  Finder textIn(String key, String text) => inRow(key, find.text(text));
  final pastFold = find.byKey(const ValueKey('fold-Past Plans'));

  Future<void> openPastPlans(WidgetTester tester) async {
    await tester.ensureVisible(pastFold);
    await tester.pumpAndSettle();
    await tester.tap(pastFold);
    await tester.pumpAndSettle();
  }

  /// A plan Bhavna asked of Aarav that closed before anyone paid: no pairing, nothing sold.
  Map<String, Object?> lapsed(String id, String reason, DateTime createdAt) => termJson(
    id,
    title: 'Facility Audit Programme',
    status: 'CANCELLED',
    totalPaisa: 58882,
    counterpart: Cast.bhavna,
    allowance: 2,
    cancelReason: reason,
    createdAt: createdAt,
  );

  /// Meera's case on the device: nobody mentored now, nobody mentored before, two plans that lapsed before payment
  /// (newest first, as the API sends them).
  MentorWorld lapsedOnly() => MentorWorld()
    ..roster = []
    ..terms = [
      lapsed('t-lapsed-2', 'Changed roles.', designDay(3, 10)),
      lapsed('t-lapsed-1', 'The payment window closed.', designDay(1, 10)),
    ];
  final onlyOwnPairing = <String, Reply>{
    'GET /mentorship/mine': (_) =>
        pageOf([pairingJson2('pair-aarav-own', side: 'MENTEE', mentor: Cast.bhavna, mentee: Cast.aarav)], limit: 50),
  };

  /// The design world with a plan in every closed state beside its open ones (Chetan's plan EXPIRED already).
  MentorWorld everyState() => MentorWorld()
    ..terms.addAll([
      termJson(
        't-done',
        title: 'Energy Audit Programme',
        status: 'COMPLETED',
        totalPaisa: 1200000,
        counterpart: Cast.pooja,
        mentorshipId: 'pair-pooja-old',
        createdAt: designDay(2, 10, 0, 3),
      ),
      termJson('t-due', status: 'REFUND_DUE', counterpart: Cast.hema, createdAt: designDay(2, 10, 0, 6)),
      termJson(
        't-refunded',
        status: 'REFUNDED',
        counterpart: Cast.rahul,
        cancelReason: 'Sessions could not be held.',
        createdAt: designDay(2, 10, 0, 5),
      ),
      termJson(
        't-withdrawn',
        status: 'CANCELLED',
        counterpart: Cast.bina,
        cancelReason: 'Changed roles.',
        createdAt: designDay(2, 10, 0, 4),
      ),
      termJson(
        't-declined',
        status: 'DECLINED',
        counterpart: Cast.vivek,
        declineReason: 'No openings this quarter.',
        createdAt: designDay(2, 10, 0, 2),
      ),
    ]);

  group('closedTerm on the mentor\'s side', () {
    test('a plan never paid for (cancelled or declined) shows no amount; a paid one shows its total', () {
      PlanTerm t(String status) => repo.planTermFrom(termJson('t', status: status, totalPaisa: 58882));
      for (final status in ['CANCELLED', 'DECLINED']) {
        expect(closedTerm(t(status), MentoringSide.mentor).amountPaisa, isNull, reason: '$status: nothing was sold');
        expect(
          closedTerm(t(status), MentoringSide.mentee).amountPaisa,
          58882,
          reason: '$status: the member\'s side as before',
        );
      }
      for (final status in ['COMPLETED', 'EXPIRED', 'REFUND_DUE', 'REFUNDED']) {
        expect(closedTerm(t(status), MentoringSide.mentor).amountPaisa, 58882, reason: status);
      }
    });
  });

  group('Past Plans under Mentees', () {
    testWidgets('nobody mentored, two plans lapsed before payment: No Mentees Yet, then Past Plans (2) folded; opened, '
        'each plan with whom and how it ended, Message, no amount, nothing to open or refund', (tester) async {
      await pumpEngagements(tester, world: lapsedOnly(), tab: MentorTab.mentees, extra: onlyOwnPairing);
      expect(find.text('No Mentees Yet'), findsOneWidget);
      expect(find.byKey(const ValueKey('fold-Finished')), findsNothing);
      expect(find.text('Past Plans (2)'), findsOneWidget);
      expect(find.byKey(const ValueKey('closed-t-lapsed-1')), findsNothing, reason: 'folded until opened');
      expect(
        tester.getTopLeft(pastFold).dy,
        greaterThan(tester.getTopLeft(find.text('No Mentees Yet')).dy),
        reason: 'under the empty list, as on the website',
      );

      await openPastPlans(tester);
      expect(inRow('fold-Past Plans', find.text('Hide')), findsOneWidget);
      final ys = [
        for (final id in ['t-lapsed-2', 't-lapsed-1']) tester.getTopLeft(find.byKey(ValueKey('closed-$id'))).dy,
      ];
      expect(ys.first, lessThan(ys.last), reason: 'newest first, as the API sends them');
      expect(textIn('closed-t-lapsed-1', 'Facility Audit Programme'), findsOneWidget);
      expect(textIn('closed-t-lapsed-1', 'Programme · Bhavna Buyer'), findsOneWidget);
      expect(textIn('closed-t-lapsed-1', 'Cancelled · Reason: The payment window closed.'), findsOneWidget);
      expect(textIn('closed-t-lapsed-2', 'Cancelled · Reason: Changed roles.'), findsOneWidget);
      expect(inRow('closed-t-lapsed-1', find.textContaining('₹')), findsNothing, reason: 'nothing was sold');
      expect(textIn('closed-t-lapsed-1', 'Message'), findsOneWidget);
      expect(textIn('closed-t-lapsed-1', 'Open'), findsNothing, reason: 'no pairing to open');
      expect(find.byKey(const ValueKey('closed-more-t-lapsed-1')), findsNothing, reason: 'nothing to refund');
    });

    testWidgets('it holds the website\'s six closed states and nothing open, after Finished; a paid plan with its '
        'amount', (tester) async {
      await pumpEngagements(tester, world: everyState(), tab: MentorTab.mentees, height: 4800);
      expect(find.text('Past Plans (6)'), findsOneWidget);
      expect(
        tester.getTopLeft(pastFold).dy,
        greaterThan(tester.getTopLeft(find.byKey(const ValueKey('fold-Finished'))).dy),
        reason: 'after the list and its Finished fold',
      );
      await openPastPlans(tester);
      for (final id in ['t-chetan', 't-done', 't-due', 't-refunded', 't-withdrawn', 't-declined']) {
        expect(find.byKey(ValueKey('closed-$id')), findsOneWidget, reason: id);
      }
      for (final id in ['t-fasttrack', 't-bina', 't-vivek']) {
        expect(find.byKey(ValueKey('closed-$id')), findsNothing, reason: '$id is not closed');
      }
      expect(textIn('closed-t-chetan', 'Monthly Mentoring Plan'), findsOneWidget);
      expect(textIn('closed-t-chetan', 'Ongoing Plan · Chetan CompanyAdmin'), findsOneWidget);
      expect(textIn('closed-t-chetan', 'Expired'), findsOneWidget);
      expect(textIn('closed-t-chetan', moneyLabel(250000)), findsOneWidget);
      expect(textIn('closed-t-done', 'Completed'), findsOneWidget);
      expect(textIn('closed-t-done', moneyLabel(1200000)), findsOneWidget);
      expect(textIn('closed-t-due', 'Refund due'), findsOneWidget);
      expect(textIn('closed-t-refunded', 'Refunded · Reason: Sessions could not be held.'), findsOneWidget);
      expect(textIn('closed-t-withdrawn', 'Cancelled · Reason: Changed roles.'), findsOneWidget);
      expect(textIn('closed-t-declined', 'Declined · Reason: No openings this quarter.'), findsOneWidget);
      for (final id in ['t-withdrawn', 't-declined']) {
        expect(inRow('closed-$id', find.textContaining('₹')), findsNothing, reason: '$id was never paid for');
      }
    });

    testWidgets('a paid plan that ended: Open shows its pairing, Message the pair\'s thread, and ⋯ Refund This Term; '
        'only a completed or expired plan can be refunded', (tester) async {
      final (api, rec) = await pumpEngagements(
        tester,
        world: everyState(),
        tab: MentorTab.mentees,
        height: 4800,
        extra: {
          'GET /mentorship/pair-chetan-plan': (_) => pairingJson2(
            'pair-chetan-plan',
            mentee: Cast.chetan,
            status: 'ENDED_EARLY',
            startedAt: DateTime(2026, 8, 1, 10),
            completedAt: DateTime(2026, 8, 31, 10),
          ),
          'GET /mentorship/pair-chetan-plan/sessions': (_) => const <Object>[],
          'GET /mentorship/pair-chetan-plan/goals': (_) => const <Object>[],
          'GET /mentorship/pair-chetan-plan/tasks': (_) => const <Object>[],
          'POST /mentorship/pair-chetan-plan/conversation': (_) => {'conversationId': 'conv-chetan'},
          'POST /mentor-plans/subscriptions/t-chetan/refund': (_) => const <String, Object?>{},
        },
      );
      await openPastPlans(tester);
      for (final id in ['t-due', 't-refunded', 't-withdrawn', 't-declined']) {
        expect(find.byKey(ValueKey('closed-more-$id')), findsNothing, reason: '$id cannot be refunded');
      }
      expect(find.byKey(const ValueKey('closed-more-t-done')), findsOneWidget);

      await tester.ensureVisible(textIn('closed-t-chetan', 'Message'));
      await tester.tap(textIn('closed-t-chetan', 'Message'));
      await settle(tester);
      expect(api.calls, contains('POST /mentorship/pair-chetan-plan/conversation'));
      expect(rec.opened, contains('conversation:conv-chetan'));

      await tester.ensureVisible(find.byKey(const ValueKey('closed-more-t-chetan')));
      await tester.tap(find.byKey(const ValueKey('closed-more-t-chetan')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Refund This Term').last);
      await settle(tester);
      expect(find.text('Refund Term'), findsOneWidget, reason: 'the sheet that asks first');
      await tester.tap(find.text('Refund Term'));
      await settle(tester);
      expect(api.calls, contains('POST /mentor-plans/subscriptions/t-chetan/refund'));

      await tester.ensureVisible(textIn('closed-t-chetan', 'Open'));
      await tester.tap(textIn('closed-t-chetan', 'Open'));
      await settle(tester);
      expect(find.byType(PairingScreen), findsOneWidget);
    });

    testWidgets('Message on a plan with no pairing opens a thread with the member', (tester) async {
      final messages = FakeMessagingRepository()
        ..errors['startWithPerson'] = ApiError('Messages are not available right now.');
      await pumpEngagements(
        tester,
        world: lapsedOnly(),
        tab: MentorTab.mentees,
        extra: onlyOwnPairing,
        providers: [Provider<MessagingRepository>.value(value: messages)],
      );
      await openPastPlans(tester);
      await tester.ensureVisible(textIn('closed-t-lapsed-1', 'Message'));
      await tester.tap(textIn('closed-t-lapsed-1', 'Message'));
      await settle(tester);
      expect(messages.calls, contains('startWithPerson ${Cast.bhavna.id} message=null'));
    });

    testWidgets('a link naming a closed plan opens Mentees with Past Plans open and its row ringed', (tester) async {
      await pumpEngagements(tester, world: lapsedOnly(), focusId: 't-lapsed-1', extra: onlyOwnPairing);
      expect(tester.widget<SegmentTabs>(find.byType(SegmentTabs)).selected, MentorTab.mentees.index);
      expect(inRow('fold-Past Plans', find.text('Hide')), findsOneWidget);
      expect(tester.widget<ClosedRow>(find.byKey(const ValueKey('closed-t-lapsed-1'))).focused, isTrue);
      expect(tester.widget<ClosedRow>(find.byKey(const ValueKey('closed-t-lapsed-2'))).focused, isFalse);
    });

    testWidgets('a closed plan on a pairing that ended is ringed in Past Plans, not as its pairing in Finished', (
      tester,
    ) async {
      await pumpEngagements(tester, focusId: 't-chetan', height: 4800);
      expect(tester.widget<SegmentTabs>(find.byType(SegmentTabs)).selected, MentorTab.mentees.index);
      expect(tester.widget<ClosedRow>(find.byKey(const ValueKey('closed-t-chetan'))).focused, isTrue);
      expect(find.byKey(const ValueKey('mentee-pair-chetan-plan')), findsNothing, reason: 'Finished stays folded');
      expect(
        tester.widget<MentoringCard>(inRow('closed-t-chetan', find.byType(MentoringCard))).tint,
        MentoringColors.focus,
      );
    });
  });
}
