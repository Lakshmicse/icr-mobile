import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/api/api_client.dart';
import 'package:icr_mobile/core/theme/app_theme.dart';
import 'package:icr_mobile/features/mentorship_my/sessions/side_rows.dart' show closedPurchase, closedTerm;
import 'package:icr_mobile/features/mentorship_my/sessions/sides.dart';
import 'package:icr_mobile/features/mentorship_my/widgets/kit.dart';
import 'package:provider/provider.dart';

import 'helpers/fonts.dart';
import 'helpers/mentee_side_world.dart' show MenteeSideWorld, menteeSessionsPage;
import 'helpers/mentor_side_world.dart';

/// R2-6 (second device check, 10 Dec 2026): Mentor Engagements › Mentees › Past Plans listed the mentor's closed plans
/// with whom and how each ended, but without the mentee's picture, which the website's "Past plans" rows have
/// (`TermRow` in `WorkWorkspace.tsx`, the person's photo at the left, linked to their profile) and so do the app's own
/// Mentees rows above the fold. Each Past Plans row now leads with the mentee's face, which opens their profile; the
/// member's own closed purchases (Mentoring Sessions › Past) stay as they were.
void main() {
  setUpAll(loadAppFonts);
  useDesignClock();

  Finder inRow(String key, Finder what) => find.descendant(of: find.byKey(ValueKey(key)), matching: what);
  final pastFold = find.byKey(const ValueKey('fold-Past Plans'));

  Future<void> openPastPlans(WidgetTester tester) async {
    await tester.ensureVisible(pastFold);
    await tester.pumpAndSettle();
    await tester.tap(pastFold);
    await tester.pumpAndSettle();
  }

  /// Meera's case on the device: nobody mentored now or before, two plans Bhavna asked for that lapsed before payment.
  MentorWorld lapsedOnly() => MentorWorld()
    ..roster = []
    ..terms = [
      for (final (id, reason, day) in [
        ('t-lapsed-2', 'Changed roles.', 3),
        ('t-lapsed-1', 'The payment window closed.', 1),
      ])
        termJson(
          id,
          title: 'Facility Audit Programme',
          status: 'CANCELLED',
          totalPaisa: 58882,
          counterpart: Cast.bhavna,
          allowance: 2,
          cancelReason: reason,
          createdAt: designDay(day, 10),
        ),
    ];
  final onlyOwnPairing = <String, Reply>{
    'GET /mentorship/mine': (_) =>
        pageOf([pairingJson2('pair-aarav-own', side: 'MENTEE', mentor: Cast.bhavna, mentee: Cast.aarav)], limit: 50),
  };

  group('whose face a closed row carries', () {
    final repo = repoOf(FakeApi({}));

    test('a closed plan on the mentor\'s side: the mentee\'s; on the member\'s side: none', () {
      final t = repo.planTermFrom(termJson('t-1', status: 'COMPLETED', counterpart: Cast.bhavna));
      expect(closedTerm(t, MentoringSide.mentor).person?.id, Cast.bhavna.id);
      expect(closedTerm(t, MentoringSide.mentee).person, isNull);
      final nobody = repo.planTermFrom(termJson('t-2', status: 'EXPIRED', counterpart: null));
      expect(closedTerm(nobody, MentoringSide.mentor).person, isNull, reason: 'no one to show');
    });

    test('a closed sale or purchase, on either side: none (the approved design, 05 and 09)', () {
      final p = repo.purchaseFrom(
        purchaseJson('p-1', status: 'FULFILLED', buyer: Cast.rahul, mentor: Cast.aarav, side: 'SELLER'),
      );
      expect(closedPurchase(p, MentoringSide.mentor).person, isNull);
      expect(closedPurchase(p, MentoringSide.mentee).person, isNull);
    });
  });

  group('Past Plans: the mentee\'s face, as on the website and on the Mentees rows', () {
    testWidgets('each row leads with the mentee\'s picture (initials here), the size of a Mentees row\'s', (
      tester,
    ) async {
      await pumpEngagements(tester, world: lapsedOnly(), tab: MentorTab.mentees, extra: onlyOwnPairing);
      await openPastPlans(tester);
      for (final id in ['t-lapsed-1', 't-lapsed-2']) {
        final face = inRow('closed-$id', find.byType(PersonAvatar));
        expect(face, findsOneWidget, reason: id);
        final avatar = tester.widget<PersonAvatar>(face);
        expect(avatar.person.name, 'Bhavna Buyer');
        expect(avatar.size, 48, reason: 'as the Mentees rows draw theirs');
        expect(inRow('closed-$id', find.text('BB')), findsOneWidget, reason: 'no photo: her initials');
        expect(
          tester.getTopLeft(face).dx,
          lessThan(tester.getTopLeft(inRow('closed-$id', find.text('Facility Audit Programme'))).dx),
          reason: 'at the left of the title',
        );
      }
      // The rows keep their words.
      expect(inRow('closed-t-lapsed-1', find.text('Programme · Bhavna Buyer')), findsOneWidget);
      expect(inRow('closed-t-lapsed-1', find.text('Cancelled · Reason: The payment window closed.')), findsOneWidget);
      expect(inRow('closed-t-lapsed-1', find.text('Message')), findsOneWidget);
    });

    testWidgets('the face opens the mentee\'s profile, as a Mentees row\'s does', (tester) async {
      final (_, rec) = await pumpEngagements(
        tester,
        world: lapsedOnly(),
        tab: MentorTab.mentees,
        extra: onlyOwnPairing,
      );
      await openPastPlans(tester);
      final face = inRow('closed-t-lapsed-1', find.byType(PersonAvatar));
      await tester.ensureVisible(face);
      await tester.pumpAndSettle();
      await tester.tap(face);
      await settle(tester);
      expect(rec.sites, ['/members/${Cast.bhavna.id}']);
    });

    testWidgets('a paid plan that ended on a pairing: its mentee\'s face too', (tester) async {
      await pumpEngagements(tester, focusId: 't-chetan', height: 4800);
      final face = inRow('closed-t-chetan', find.byType(PersonAvatar));
      expect(face, findsOneWidget);
      expect(tester.widget<PersonAvatar>(face).person.name, 'Chetan CompanyAdmin');
    });
  });

  group('the member\'s own closed purchases keep no face (the approved design, 09)', () {
    testWidgets('Mentoring Sessions › Past › Past Purchases: a plan that ended and a purchase that closed, no face', (
      tester,
    ) async {
      final w = MenteeSideWorld()
        ..terms.add(
          termJson('t-done', title: 'Lease Strategy Programme', status: 'COMPLETED', counterpart: Cast.chetan),
        );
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
            home: menteeSessionsPage(api, LinkRecorder(), tab: MenteeTab.past),
          ),
        ),
      );
      await settle(tester);
      await settle(tester);
      for (final id in ['t-done', 'p-tracker', 'p-handover']) {
        expect(find.byKey(ValueKey('closed-$id')), findsOneWidget, reason: id);
        expect(inRow('closed-$id', find.byType(PersonAvatar)), findsNothing, reason: id);
      }
    });
  });
}
