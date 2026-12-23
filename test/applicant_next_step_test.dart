import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/theme/app_theme.dart';
import 'package:icr_mobile/features/jobs/employer/applicant_detail_screen.dart';
import 'package:icr_mobile/features/jobs/employer/applicant_next_step.dart';
import 'package:icr_mobile/features/jobs/employer/applicants_screen.dart';
import 'package:icr_mobile/features/jobs/employer/hiring_models.dart';

import 'hiring_fakes.dart';
import 'helpers/fonts.dart';

/// The applicant page's one next step (the owner's call of 14 Dec 2026, from Build 46: "after clicking move to
/// interview … the next option should be 'schedule interview'"). The website still fills the next stage; the app fills
/// what the hiring team does next: book a round, make an offer, mark as hired. The pipeline's row menu and its move
/// snack follow the same rule, so a move made from the list leads where the page does.

Key _k(String key) => ValueKey(key);

/// A made-up panelist's scorecard.
const _scorecard = InterviewFeedbackRow(interviewer: 'Ravi Iyer', rating: 4, recommendation: 'YES');

TeamInterview _round(String status, {String id = 'iv-1', int days = 2, bool scored = false}) => TeamInterview(
  id: id,
  round: 1,
  scheduledAt: hiringNow.add(Duration(days: days)),
  mode: 'VIDEO',
  status: status,
  feedback: scored ? const [_scorecard] : const [],
);

TeamOffer _offer(String status, {String id = 'offer-1'}) => TeamOffer(id: id, status: status, amount: 1800000);

/// The timeline's stage change into [to], [days] from [hiringNow].
ActivityEvent _moved({String from = 'SCREENING', String to = 'INTERVIEW', int days = 0}) => ActivityEvent(
  type: 'STAGE_CHANGE',
  at: hiringNow.add(Duration(days: days)),
  fromStage: from,
  toStage: to,
);

/// A made-up applicant at [stage], with what a pipeline row carries about rounds and offers.
Applicant _asha(String stage, {DateTime? nextInterviewAt, String? offerStatus}) => Applicant(
  id: 'app-asha',
  jobId: 'job-open',
  userId: 'u-asha',
  name: 'Asha Rao',
  stage: stage,
  appliedAt: hiringNow.subtract(const Duration(days: 5)),
  nextInterviewAt: nextInterviewAt,
  offerStatus: offerStatus,
);

/// Opens Asha's page at [stage]. With [interviews] or [offers] the page reads those; without, the demo's own state
/// (which follows moves, bookings and offers made from the page). [clock] is the page's (the demo's own stays at
/// [hiringNow]).
Future<SpyHiring> _open(
  WidgetTester tester,
  String stage, {
  List<TeamInterview>? interviews,
  List<TeamOffer>? offers,
  SpyHiring? repo,
  DateTime Function()? clock,
}) async {
  // A second page in one test starts from a fresh app, not over the first one's routes.
  await tester.pumpWidget(const SizedBox.shrink());
  final seed = _asha(stage);
  final hiring = repo ?? SpyHiring(applicants: [seed]);
  if (interviews != null || offers != null) {
    hiring.applicantAnswer = (id) async => ApplicantDetail(
      applicant: seed,
      jobTitle: 'Facilities Operations Lead',
      interviews: interviews ?? const [],
      offers: offers ?? const [],
    );
  }
  await openOnPhone(
    tester,
    (context, links) => ApplicantDetailScreen(
      repository: hiring,
      applicant: seed,
      jobTitle: 'Facilities Operations Lead',
      links: links,
      clock: clock ?? hiringClock,
    ),
    size: const Size(390, 4200),
  );
  return hiring;
}

/// Opens the job's pipeline: the demo's six applicants, or [repo]'s.
Future<SpyHiring> _openList(WidgetTester tester, {SpyHiring? repo}) async {
  await tester.pumpWidget(const SizedBox.shrink());
  final hiring = repo ?? SpyHiring();
  await openOnPhone(
    tester,
    (context, links) => ApplicantsScreen(
      repository: hiring,
      jobId: 'job-open',
      jobTitle: 'Facilities Operations Lead',
      links: links,
      clock: hiringClock,
    ),
    size: const Size(390, 2600),
  );
  return hiring;
}

/// The Next Step card's buttons, in the order they stand.
List<String> _buttons(WidgetTester tester) => [
  for (final w in tester.widgetList<ButtonStyleButton>(
    find.descendant(
      of: find.byKey(_k('detail-actions')),
      matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
    ),
  ))
    (w.key! as ValueKey<String>).value,
];

/// The card's filled buttons: one at most.
List<String> _filled(WidgetTester tester) => [
  for (final w in tester.widgetList<ButtonStyleButton>(
    find.descendant(of: find.byKey(_k('detail-actions')), matching: find.byWidgetPredicate((w) => w is FilledButton)),
  ))
    (w.key! as ValueKey<String>).value,
];

bool _isFilled(WidgetTester tester, String key) => tester.widget(find.byKey(_k(key))) is FilledButton;

Future<void> _tap(WidgetTester tester, String key) async {
  await tester.ensureVisible(find.byKey(_k(key)));
  await tester.tap(find.byKey(_k(key)));
  await tester.pumpAndSettle();
}

/// Opens a row's ⋮ and reads its entries, in order.
Future<List<String>> _menu(WidgetTester tester, String id) async {
  await tester.ensureVisible(find.byKey(_k('applicant-menu-$id')));
  await tester.tap(find.byKey(_k('applicant-menu-$id')));
  await tester.pumpAndSettle();
  return [
    for (final w in tester.widgetList<Widget>(find.byWidgetPredicate((w) => w is PopupMenuItem<String>)))
      (w.key! as ValueKey<String>).value,
  ];
}

Future<void> _closeMenu(WidgetTester tester) async {
  await tester.tapAt(const Offset(5, 5));
  await tester.pumpAndSettle();
}

/// At Interview once a round is booked or held: the website's filled button (the owner, 22 Dec 2026).
const toOffer = ApplicantNextStep.move('OFFER');

void main() {
  setUpAll(loadAppFonts);

  group('applicantNextStepOf', () {
    const none = <TeamInterview>[];
    const noOffers = <TeamOffer>[];

    test('Applied moves to Screening and Screening to Interview, read or not', () {
      expect(applicantNextStepOf('APPLIED', none, noOffers), const ApplicantNextStep.move('SCREENING'));
      expect(applicantNextStepOf('SCREENING', none, noOffers), const ApplicantNextStep.move('INTERVIEW'));
      expect(applicantNextStepOf('APPLIED', null, null), const ApplicantNextStep.move('SCREENING'));
      expect(applicantNextStepOf('SCREENING', null, null), const ApplicantNextStep.move('INTERVIEW'));
      // A round booked early does not change the move: those stages lead with it.
      expect(
        applicantNextStepOf('SCREENING', [_round('SCHEDULED')], noOffers),
        const ApplicantNextStep.move('INTERVIEW'),
      );
    });

    test('Applied or Screening with a drafted offer: nothing is filled, the offer card carries Send Offer', () {
      // Sending the draft moves the application straight to Offer, so a filled stage move would be the wrong lead,
      // and a second filled button beside the offer card's Send Offer (review, 15 Dec 2026).
      expect(applicantNextStepOf('SCREENING', [_round('SCHEDULED')], [_offer('DRAFT')]), ApplicantNextStep.none);
      expect(applicantNextStepOf('APPLIED', none, [_offer('DRAFT')]), ApplicantNextStep.none);
      // An offer that ended leaves the move as it was.
      expect(applicantNextStepOf('APPLIED', none, [_offer('WITHDRAWN')]), const ApplicantNextStep.move('SCREENING'));
    });

    test('Interview with no round booked and none held: Schedule Interview (owner, 14 Dec 2026)', () {
      expect(applicantNextStepOf('INTERVIEW', none, noOffers), ApplicantNextStep.schedule);
    });

    test('a cancelled or no-show round counts as not booked', () {
      expect(applicantNextStepOf('INTERVIEW', [_round('CANCELLED')], noOffers), ApplicantNextStep.schedule);
      expect(applicantNextStepOf('INTERVIEW', [_round('NO_SHOW')], noOffers), ApplicantNextStep.schedule);
      expect(
        applicantNextStepOf('INTERVIEW', [_round('CANCELLED'), _round('NO_SHOW', id: 'iv-2')], noOffers),
        ApplicantNextStep.schedule,
      );
    });

    test('Interview with a round booked and not yet held: Move to Offer, as on the website (owner, 22 Dec 2026)', () {
      expect(applicantNextStepOf('INTERVIEW', [_round('SCHEDULED')], noOffers), toOffer);
      expect(applicantNextStepOf('INTERVIEW', [_round('RESCHEDULED')], noOffers), toOffer);
      // A booked round whose time has passed, with no scorecard in, is still a round booked.
      expect(applicantNextStepOf('INTERVIEW', [_round('SCHEDULED', days: -1)], noOffers), toOffer);
    });

    test('Interview with a round held and none booked: Move to Offer', () {
      expect(applicantNextStepOf('INTERVIEW', [_round('COMPLETED', days: -2)], noOffers), toOffer);
      expect(
        applicantNextStepOf('INTERVIEW', [_round('COMPLETED', days: -2), _round('CANCELLED', id: 'iv-2')], noOffers),
        toOffer,
      );
      // An offer that ended (declined, withdrawn, expired) leaves the move as it was.
      expect(applicantNextStepOf('INTERVIEW', [_round('COMPLETED', days: -2)], [_offer('DECLINED')]), toOffer);
    });

    test('a SCHEDULED round with a scorecard in was held, as the Hire screens read it (review, 15 Dec 2026)', () {
      // The API never marks a round done by itself: a scorecard leaves it SCHEDULED, and one opens only once the round
      // has started. `shownStatus` (hire_rules.dart) and the website's interviews page read it as Completed.
      final scored = _round('SCHEDULED', days: -1, scored: true);
      expect(roundHeld(scored), isTrue);
      expect(roundBooked(scored), isFalse);
      expect(applicantNextStepOf('INTERVIEW', [scored], noOffers), toOffer);
      // Only SCHEDULED, as there: a RESCHEDULED round with an older scorecard is booked again.
      final again = _round('RESCHEDULED', scored: true);
      expect(roundHeld(again), isFalse);
      expect(roundBooked(again), isTrue);
      expect(applicantNextStepOf('INTERVIEW', [again], noOffers), toOffer);
      // A scored round and another booked: still Move to Offer.
      expect(applicantNextStepOf('INTERVIEW', [scored, _round('SCHEDULED', id: 'iv-2')], noOffers), toOffer);
      expect(roundHeld(_round('COMPLETED', days: -2)), isTrue);
      expect(roundHeld(_round('NO_SHOW', days: -2, scored: true)), isFalse);
      expect(roundBooked(_round('CANCELLED')), isFalse);
    });

    test('a round held before the move into Interview was that stage\'s: Schedule Interview (review, 18 Dec 2026)', () {
      final moved = _moved();
      final heldBefore = _round('COMPLETED', days: -2);
      final scoredBefore = _round('SCHEDULED', id: 'iv-2', days: -1, scored: true);
      expect(applicantNextStepOf('INTERVIEW', [heldBefore], noOffers, events: [moved]), ApplicantNextStep.schedule);
      expect(applicantNextStepOf('INTERVIEW', [scoredBefore], noOffers, events: [moved]), ApplicantNextStep.schedule);
      expect(roundHeldAtInterview(heldBefore, moved.at), isFalse);
      expect(roundHeld(heldBefore), isTrue, reason: 'still held: only the Interview stage leaves it out');

      // Booked at Screening for a time after the move, then held: the Interview stage's round.
      final heldAfter = _round('COMPLETED', id: 'iv-3', days: 1);
      expect(applicantNextStepOf('INTERVIEW', [heldAfter], noOffers, events: [moved]), toOffer);
      expect(applicantNextStepOf('INTERVIEW', [heldBefore, heldAfter], noOffers, events: [moved]), toOffer);
      // A round set for the moment of the move is in the stage.
      final atTheMove = TeamInterview(id: 'iv-4', round: 1, scheduledAt: moved.at, mode: 'VIDEO', status: 'COMPLETED');
      expect(roundHeldAtInterview(atTheMove, moved.at), isTrue);

      // A round booked at Screening and never marked stays booked: a round booked, so Move to Offer.
      expect(applicantNextStepOf('INTERVIEW', [_round('SCHEDULED', days: -1)], noOffers, events: [moved]), toOffer);
    });

    test('with no move into Interview read, every held round counts', () {
      final held = _round('COMPLETED', days: -2);
      expect(applicantNextStepOf('INTERVIEW', [held], noOffers), toOffer);
      expect(applicantNextStepOf('INTERVIEW', [held], noOffers, events: const []), toOffer);
      // Moves into other stages do not say when Interview began.
      expect(
        applicantNextStepOf(
          'INTERVIEW',
          [held],
          noOffers,
          events: [
            _moved(from: 'APPLIED', to: 'SCREENING', days: -1),
            ActivityEvent(type: 'NOTE', at: hiringNow, note: 'Strong on vendor governance'),
          ],
        ),
        toOffer,
      );
      expect(roundHeldAtInterview(held, null), isTrue);
    });

    test('interviewStageSince: the latest stage change into Interview, in any order', () {
      expect(interviewStageSince(const []), isNull);
      expect(interviewStageSince([_moved(from: 'APPLIED', to: 'SCREENING')]), isNull);
      // A note or a round's own event naming no stage change does not count, even at Interview.
      expect(
        interviewStageSince([ActivityEvent(type: 'INTERVIEW_SCHEDULED', at: hiringNow, toStage: 'INTERVIEW')]),
        isNull,
      );
      final early = _moved(days: -3);
      final late = _moved(from: 'APPLIED', days: -1);
      expect(interviewStageSince([early, late]), late.at);
      expect(interviewStageSince([late, early]), late.at, reason: 'the API reads newest first, the demo oldest last');
    });

    test('Interview with a round held and another booked: Move to Offer', () {
      expect(
        applicantNextStepOf('INTERVIEW', [_round('COMPLETED', days: -2), _round('SCHEDULED', id: 'iv-2')], noOffers),
        toOffer,
      );
    });

    test('Interview with a draft offer: nothing is filled, the offer card carries Send Offer', () {
      expect(
        applicantNextStepOf('INTERVIEW', [_round('COMPLETED', days: -2)], [_offer('DRAFT')]),
        ApplicantNextStep.none,
      );
      expect(applicantNextStepOf('INTERVIEW', none, [_offer('DRAFT')]), ApplicantNextStep.none);
    });

    test('Offer with no live offer: Make an Offer', () {
      expect(applicantNextStepOf('OFFER', none, noOffers), ApplicantNextStep.offer);
      for (final ended in ['DECLINED', 'WITHDRAWN', 'EXPIRED']) {
        expect(applicantNextStepOf('OFFER', none, [_offer(ended)]), ApplicantNextStep.offer, reason: ended);
      }
    });

    test('Offer with an accepted offer: Mark as Hired', () {
      expect(applicantNextStepOf('OFFER', none, [_offer('ACCEPTED')]), ApplicantNextStep.hire);
      expect(ApplicantNextStep.hire.stage, 'HIRED');
      expect(
        applicantNextStepOf('OFFER', none, [_offer('ACCEPTED'), _offer('DECLINED', id: 'offer-0')]),
        ApplicantNextStep.hire,
      );
    });

    test('Offer with a draft or sent offer: nothing is filled', () {
      expect(applicantNextStepOf('OFFER', none, [_offer('DRAFT')]), ApplicantNextStep.none);
      expect(applicantNextStepOf('OFFER', none, [_offer('SENT')]), ApplicantNextStep.none);
    });

    test('Rejected, Hired and Withdrawn have no next step', () {
      for (final stage in ['REJECTED', 'HIRED', 'WITHDRAWN']) {
        expect(applicantNextStepOf(stage, none, noOffers), ApplicantNextStep.none, reason: stage);
        expect(applicantNextStepOf(stage, null, null), ApplicantNextStep.none, reason: stage);
        expect(
          applicantNextStepOf(stage, [_round('COMPLETED', days: -2)], [_offer('ACCEPTED')]),
          ApplicantNextStep.none,
          reason: stage,
        );
      }
    });

    test('before the page is read there is no offer step, and nothing at Interview or Offer is filled', () {
      expect(applicantNextStepOf('INTERVIEW', null, null), ApplicantNextStep.none);
      expect(applicantNextStepOf('OFFER', null, null), ApplicantNextStep.none);
      expect(applicantNextStepOf('OFFER', const [], null), isNot(ApplicantNextStep.offer));
    });

    test('one live offer at a time: drafted, sent or accepted', () {
      expect(liveOfferStatuses, {'DRAFT', 'SENT', 'ACCEPTED'});
      expect(hasLiveOffer(const []), isFalse);
      expect(hasLiveOffer([_offer('DECLINED'), _offer('EXPIRED', id: 'o2')]), isFalse);
      expect(hasLiveOffer([_offer('WITHDRAWN'), _offer('SENT', id: 'o2')]), isTrue);
    });

    test('a step compares by what it does', () {
      expect(const ApplicantNextStep.move('SCREENING'), const ApplicantNextStep.move('SCREENING'));
      expect(const ApplicantNextStep.move('SCREENING'), isNot(const ApplicantNextStep.move('INTERVIEW')));
      expect(ApplicantNextStep.schedule, isNot(ApplicantNextStep.offer));
      expect(ApplicantNextStep.hire.kind, ApplicantNextStepKind.hire);
      expect(const ApplicantNextStep.move('INTERVIEW').toString(), 'ApplicantNextStep.move(INTERVIEW)');
      expect(ApplicantNextStep.none.toString(), 'ApplicantNextStep.none');
    });
  });

  group('applicantRowNextStep: what a pipeline row knows', () {
    final soon = hiringNow.add(const Duration(days: 2));

    test('Interview: Schedule Interview with no round to come, Move to Offer with one booked', () {
      expect(applicantRowNextStep(_asha('INTERVIEW')), ApplicantNextStep.schedule);
      expect(applicantRowNextStep(_asha('INTERVIEW', nextInterviewAt: soon)), toOffer);
      expect(applicantRowNextStep(_asha('INTERVIEW', offerStatus: 'DRAFT')), ApplicantNextStep.none);
      expect(applicantRowNextStep(_asha('INTERVIEW', offerStatus: 'DECLINED')), ApplicantNextStep.schedule);
    });

    test('Offer: by the latest offer', () {
      expect(applicantRowNextStep(_asha('OFFER')), ApplicantNextStep.offer);
      expect(applicantRowNextStep(_asha('OFFER', offerStatus: 'ACCEPTED')), ApplicantNextStep.hire);
      expect(applicantRowNextStep(_asha('OFFER', offerStatus: 'SENT')), ApplicantNextStep.none);
      expect(applicantRowNextStep(_asha('OFFER', offerStatus: 'EXPIRED')), ApplicantNextStep.offer);
    });

    test('Applied and Screening move on; a drafted offer, a rejection or a hire leaves nothing', () {
      expect(applicantRowNextStep(_asha('APPLIED')), const ApplicantNextStep.move('SCREENING'));
      expect(
        applicantRowNextStep(_asha('SCREENING', nextInterviewAt: soon)),
        const ApplicantNextStep.move('INTERVIEW'),
      );
      expect(applicantRowNextStep(_asha('SCREENING', offerStatus: 'DRAFT')), ApplicantNextStep.none);
      for (final stage in ['REJECTED', 'HIRED', 'WITHDRAWN']) {
        expect(applicantRowNextStep(_asha(stage)), ApplicantNextStep.none, reason: stage);
      }
    });
  });

  group('applicantNextStepButtons: one order for the card and the row\'s menu', () {
    test('the one next step first, then the other moves forward, Schedule Interview and Make an Offer', () {
      final applied = applicantNextStepButtons(
        'APPLIED',
        const ApplicantNextStep.move('SCREENING'),
        canSchedule: true,
        canOffer: true,
      );
      expect(applied.order, ['SCREENING', 'INTERVIEW', scheduleSheetAction, offerSheetAction]);
      expect(applied.filled, 'SCREENING');

      final interview = applicantNextStepButtons(
        'INTERVIEW',
        ApplicantNextStep.schedule,
        canSchedule: true,
        canOffer: true,
      );
      expect(interview.order, [scheduleSheetAction, 'OFFER', offerSheetAction]);
      expect(interview.filled, scheduleSheetAction);

      // A round booked or held: the website's bar, Move to Offer filled, then Interview and Offer.
      final booked = applicantNextStepButtons('INTERVIEW', toOffer, canSchedule: true, canOffer: true);
      expect(booked.order, ['OFFER', scheduleSheetAction, offerSheetAction]);
      expect(booked.filled, 'OFFER');

      final offerStep = applicantNextStepButtons('OFFER', ApplicantNextStep.offer, canSchedule: true, canOffer: true);
      expect(offerStep.order, [offerSheetAction, 'HIRED', scheduleSheetAction]);
      expect(offerStep.filled, offerSheetAction);

      final accepted = applicantNextStepButtons('OFFER', ApplicantNextStep.hire, canSchedule: true, canOffer: false);
      expect(accepted.order, ['HIRED', scheduleSheetAction]);
      expect(accepted.filled, 'HIRED');
    });

    test('at Interview with nothing filled (a drafted offer, or before the page is read): the website\'s order', () {
      final drafted = applicantNextStepButtons('INTERVIEW', ApplicantNextStep.none, canSchedule: true, canOffer: false);
      expect(drafted.order, ['OFFER', scheduleSheetAction]);
      expect(drafted.filled, isNull);
    });

    test('a step the screen does not offer fills nothing (the row\'s menu has no Make an Offer)', () {
      final row = applicantNextStepButtons('OFFER', ApplicantNextStep.offer, canSchedule: true, canOffer: false);
      expect(row.order, ['HIRED', scheduleSheetAction]);
      expect(row.filled, isNull);
      expect(
        applicantNextStepButtons('REJECTED', ApplicantNextStep.none, canSchedule: false, canOffer: false).order,
        isEmpty,
      );
    });
  });

  group('the Next Step card', () {
    testWidgets('Applied and Screening still lead with the next stage', (tester) async {
      await _open(tester, 'APPLIED');
      expect(_buttons(tester), [
        'detail-move-SCREENING',
        'detail-move-INTERVIEW',
        'detail-schedule',
        'detail-offer',
        'detail-message',
        'detail-reject',
      ]);
      expect(_filled(tester), ['detail-move-SCREENING']);

      await _open(tester, 'SCREENING');
      expect(_buttons(tester).first, 'detail-move-INTERVIEW');
      expect(_filled(tester), ['detail-move-INTERVIEW']);
    });

    testWidgets('Screening with a drafted offer: the move stays first but nothing is filled', (tester) async {
      await _open(tester, 'SCREENING', offers: [_offer('DRAFT')]);
      expect(_buttons(tester), ['detail-move-INTERVIEW', 'detail-schedule', 'detail-message', 'detail-reject']);
      expect(_filled(tester), isEmpty, reason: 'Send Offer on the offer card is the one filled button');
      expect(find.byKey(_k('offer-send-draft-offer-1')), findsOneWidget);
    });

    testWidgets('Interview with no round: Schedule Interview is filled first, Move to Offer follows outlined', (
      tester,
    ) async {
      await _open(tester, 'INTERVIEW', interviews: const []);
      expect(_buttons(tester), [
        'detail-schedule',
        'detail-move-OFFER',
        'detail-offer',
        'detail-message',
        'detail-reject',
      ]);
      expect(_filled(tester), ['detail-schedule']);
      expect(_isFilled(tester, 'detail-move-OFFER'), isFalse, reason: 'Build 46 filled Move to Offer here');
      expect(
        find.descendant(of: find.byKey(_k('detail-actions')), matching: find.text('Schedule Interview')),
        findsOneWidget,
      );
      // The Interviews card has the website's "+ Schedule interview" too, and no count with no round.
      expect(find.byKey(_k('interviews-schedule')), findsOneWidget);
      expect(find.text('Interviews'), findsOneWidget);

      await _tap(tester, 'detail-schedule');
      expect(find.text('Schedule an Interview'), findsOneWidget, reason: 'the same sheet as before');
    });

    testWidgets('Interview with a cancelled round only: Schedule Interview is filled', (tester) async {
      await _open(tester, 'INTERVIEW', interviews: [_round('CANCELLED')]);
      expect(_filled(tester), ['detail-schedule']);
    });

    testWidgets(
      'Interview with a booked round: Move to Offer is filled first, as on the website (owner, 22 Dec 2026)',
      (tester) async {
        await _open(tester, 'INTERVIEW', interviews: [_round('RESCHEDULED')]);
        expect(_buttons(tester).first, 'detail-move-OFFER');
        expect(_filled(tester), ['detail-move-OFFER']);

        await _open(tester, 'INTERVIEW', interviews: [_round('SCHEDULED')]);
        // The website's bar: Move to offer, Interview, Offer, Message, Reject.
        expect(_buttons(tester), [
          'detail-move-OFFER',
          'detail-schedule',
          'detail-offer',
          'detail-message',
          'detail-reject',
        ]);
        expect(_filled(tester), ['detail-move-OFFER']);

        // Another round is booked from the Interviews card's "+ Schedule Interview", under the website's heading.
        expect(find.text('Interviews · 1 Round'), findsOneWidget);
        await _tap(tester, 'interviews-schedule');
        expect(find.text('Schedule an Interview'), findsOneWidget, reason: 'the same sheet as the Next Step button');
      },
    );

    testWidgets('the Interviews heading keeps its button on its line on a wide phone, under it on a narrow one', (
      tester,
    ) async {
      Future<void> openAt(double width) async {
        await tester.pumpWidget(const SizedBox.shrink());
        final seed = _asha('INTERVIEW');
        final hiring = SpyHiring(applicants: [seed])
          ..applicantAnswer = (id) async => ApplicantDetail(
            applicant: seed,
            jobTitle: 'Facilities Operations Lead',
            interviews: [
              _round('SCHEDULED'),
              _round('COMPLETED', id: 'iv-2', days: -2),
            ],
          );
        await openOnPhone(
          tester,
          (context, links) => ApplicantDetailScreen(repository: hiring, applicant: seed, clock: hiringClock),
          size: Size(width, 4200),
        );
      }

      double centreOf(Finder f) => tester.getCenter(f).dy;
      final title = find.text('Interviews · 2 Rounds');
      final button = find.byKey(_k('interviews-schedule'));

      await openAt(412);
      expect(tester.takeException(), isNull);
      expect((centreOf(button) - centreOf(title)).abs(), lessThan(2), reason: 'one line on a 412 dp phone');

      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      for (final scale in [1.3, 2.0]) {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        await openAt(360);
        expect(tester.takeException(), isNull, reason: 'nothing overflows at $scale');
        expect(tester.getTopLeft(button).dy, greaterThan(tester.getBottomLeft(title).dy), reason: 'under the title');
        expect(tester.getSize(title).height, lessThan(30 * scale), reason: 'the title is whole on one line');
        expect(
          tester.getRect(button).right,
          lessThanOrEqualTo(tester.getRect(find.byKey(_k('section-interviews'))).right),
        );
      }
    });

    testWidgets('Interview with a held round: Move to Offer is filled first; Make an Offer stays beside it', (
      tester,
    ) async {
      await _open(tester, 'INTERVIEW', interviews: [_round('COMPLETED', days: -2)]);
      expect(_buttons(tester), [
        'detail-move-OFFER',
        'detail-schedule',
        'detail-offer',
        'detail-message',
        'detail-reject',
      ]);
      expect(_filled(tester), ['detail-move-OFFER']);

      expect(find.byKey(_k('offer-amount')), findsNothing);
      await _tap(tester, 'detail-offer');
      expect(find.byKey(_k('offer-amount')), findsOneWidget, reason: 'the offer sheet opened');
    });

    testWidgets('Interview with a round scored but never marked done: Move to Offer is filled', (tester) async {
      await _open(tester, 'INTERVIEW', interviews: [_round('SCHEDULED', days: -1, scored: true)]);
      expect(_buttons(tester).first, 'detail-move-OFFER');
      expect(_filled(tester), ['detail-move-OFFER']);
    });

    testWidgets('Interview with a draft offer: nothing is filled and no second offer is offered', (tester) async {
      await _open(tester, 'INTERVIEW', interviews: [_round('COMPLETED', days: -2)], offers: [_offer('DRAFT')]);
      expect(_buttons(tester), ['detail-move-OFFER', 'detail-schedule', 'detail-message', 'detail-reject']);
      expect(_filled(tester), isEmpty, reason: 'Send Offer is on the offer card, not in Next Step');
      expect(find.byKey(_k('offer-send-draft-offer-1')), findsOneWidget);
    });

    testWidgets('Offer with no offer: Make an Offer is filled first, then Mark as Hired outlined', (tester) async {
      await _open(tester, 'OFFER', offers: const []);
      expect(_buttons(tester), [
        'detail-offer',
        'detail-move-HIRED',
        'detail-schedule',
        'detail-message',
        'detail-reject',
      ]);
      expect(_filled(tester), ['detail-offer']);
    });

    testWidgets('Offer with a declined offer: Make an Offer is filled again', (tester) async {
      await _open(tester, 'OFFER', offers: [_offer('DECLINED')]);
      expect(_filled(tester), ['detail-offer']);
    });

    testWidgets('Offer with an accepted offer: Mark as Hired is filled', (tester) async {
      await _open(tester, 'OFFER', offers: [_offer('ACCEPTED')]);
      expect(_buttons(tester), ['detail-move-HIRED', 'detail-schedule', 'detail-message', 'detail-reject']);
      expect(_filled(tester), ['detail-move-HIRED']);
      expect(find.byKey(_k('detail-offer')), findsNothing, reason: 'one live offer at a time');
    });

    testWidgets('Offer with a sent or draft offer: nothing is filled', (tester) async {
      await _open(tester, 'OFFER', offers: [_offer('SENT')]);
      expect(_buttons(tester), ['detail-move-HIRED', 'detail-schedule', 'detail-message', 'detail-reject']);
      expect(_filled(tester), isEmpty);

      await _open(tester, 'OFFER', offers: [_offer('DRAFT')]);
      expect(_filled(tester), isEmpty);
    });

    testWidgets('Rejected and Hired have nothing filled', (tester) async {
      await _open(tester, 'REJECTED');
      expect(_buttons(tester), ['detail-message']);
      await _open(tester, 'HIRED');
      expect(_buttons(tester), ['detail-message']);
      expect(_filled(tester), isEmpty);
    });

    testWidgets('before the page is read at Interview nothing is filled and no offer is offered', (tester) async {
      tester.view.physicalSize = const Size(390, 4200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final seed = _asha('INTERVIEW');
      final repo = SpyHiring(applicants: [seed]);
      final read = Completer<ApplicantDetail>();
      repo.applicantAnswer = (id) => read.future;
      // Opened straight, not through openOnPhone: its settle would wait on the loading spinner.
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(),
          home: ApplicantDetailScreen(repository: repo, applicant: seed, clock: hiringClock),
        ),
      );
      await tester.pump();
      expect(_buttons(tester), ['detail-move-OFFER', 'detail-schedule', 'detail-message', 'detail-reject']);
      expect(_filled(tester), isEmpty);

      read.complete(ApplicantDetail(applicant: seed));
      await tester.pumpAndSettle();
      expect(_filled(tester), ['detail-schedule'], reason: 'read: no round booked');
      expect(find.byKey(_k('detail-offer')), findsOneWidget);
    });
  });

  group('the owner\'s path: Screening → Move to Interview → Schedule Interview', () {
    testWidgets('after Move to Interview the card fills Schedule Interview, and the snack offers Schedule', (
      tester,
    ) async {
      final repo = await _open(tester, 'SCREENING');
      expect(_filled(tester), ['detail-move-INTERVIEW']);

      await _tap(tester, 'detail-move-INTERVIEW');
      expect(repo.moves.single, (id: 'app-asha', stage: 'INTERVIEW', note: null));
      expect(find.text('Asha Rao moved to interview.'), findsOneWidget);
      expect(_filled(tester), ['detail-schedule'], reason: 'Build 46 filled Move to Offer here');
      expect(_buttons(tester).take(2), ['detail-schedule', 'detail-move-OFFER']);

      final snack = tester.widget<SnackBar>(find.byType(SnackBar));
      expect(snack.persist, isFalse, reason: 'it goes away by itself');
      expect(find.byKey(_k('detail-moved-schedule')), findsOneWidget);
      expect(find.text('Schedule'), findsOneWidget);

      await tester.tap(find.byKey(_k('detail-moved-schedule')));
      await tester.pumpAndSettle();
      expect(find.text('Schedule an Interview'), findsOneWidget, reason: 'the same sheet as the button');
    });

    testWidgets('the snack\'s Schedule goes with the page: none left over the list after back', (tester) async {
      await _open(tester, 'SCREENING');
      await _tap(tester, 'detail-move-INTERVIEW');
      expect(find.byKey(_k('detail-moved-schedule')), findsOneWidget);

      Navigator.of(tester.element(find.byType(ApplicantDetailScreen))).pop();
      await tester.pumpAndSettle();
      expect(find.byType(ApplicantDetailScreen), findsNothing);
      expect(find.byKey(_k('detail-moved-schedule')), findsNothing, reason: 'its Schedule would do nothing there');
      expect(find.text('Asha Rao moved to interview.'), findsNothing);
    });

    testWidgets('the snack\'s Schedule goes when a page opens over this one', (tester) async {
      await _open(tester, 'SCREENING');
      await _tap(tester, 'detail-move-INTERVIEW');
      expect(find.byKey(_k('detail-moved-schedule')), findsOneWidget);

      unawaited(
        Navigator.of(
          tester.element(find.byType(ApplicantDetailScreen)),
        ).push(MaterialPageRoute<void>(builder: (_) => const Scaffold(body: Text('A conversation')))),
      );
      await tester.pumpAndSettle();
      expect(find.text('A conversation'), findsOneWidget);
      expect(find.byKey(_k('detail-moved-schedule')), findsNothing, reason: 'it would open the sheet over that page');
      expect(find.text('Schedule an Interview'), findsNothing);
    });

    testWidgets('the whole app going with the snack up leaves nothing to close', (tester) async {
      await _open(tester, 'SCREENING');
      await _tap(tester, 'detail-move-INTERVIEW');
      expect(find.byKey(_k('detail-moved-schedule')), findsOneWidget);

      // The page and the messenger go in one frame (a sign-out, a test's end): the snack goes with the messenger.
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('a round booked, then held: Move to Offer is filled throughout (owner, 22 Dec 2026)', (tester) async {
      final repo = SpyHiring(applicants: [_asha('INTERVIEW')]);
      await repo.scheduleInterview(
        'app-asha',
        InterviewDraft(scheduledAt: hiringNow.subtract(const Duration(hours: 2)), interviewerIds: const ['me']),
      );
      await _open(tester, 'INTERVIEW', repo: repo);
      expect(_filled(tester), ['detail-move-OFFER'], reason: 'a round is booked');
      expect(_buttons(tester).first, 'detail-move-OFFER');

      await _tap(tester, 'interview-done-iv-100');
      expect(find.text('Round 1 is marked done.'), findsOneWidget);
      expect(_filled(tester), ['detail-move-OFFER']);
      expect(_buttons(tester).first, 'detail-move-OFFER');
    });

    testWidgets('moved to Interview with a round already booked: no Schedule on the snack', (tester) async {
      final repo = SpyHiring(applicants: [_asha('SCREENING')]);
      await repo.scheduleInterview(
        'app-asha',
        InterviewDraft(scheduledAt: hiringNow.add(const Duration(days: 2)), interviewerIds: const ['me']),
      );
      await _open(tester, 'SCREENING', repo: repo);
      await _tap(tester, 'detail-move-INTERVIEW');
      expect(find.text('Asha Rao moved to interview.'), findsOneWidget);
      expect(find.byKey(_k('detail-moved-schedule')), findsNothing, reason: 'it would not agree with the card');
      expect(_filled(tester), ['detail-move-OFFER']);
      expect(_buttons(tester).first, 'detail-move-OFFER');
    });

    testWidgets(
      'a round held at Screening, then Move to Interview: Schedule Interview is filled and the snack offers it '
      '(review, 18 Dec 2026)',
      (tester) async {
        // The API books a round at any schedulable stage and never moves the stage for it: this one was booked and held
        // while Asha was at Screening, so it was that stage's round, not the Interview stage's.
        final repo = SpyHiring(applicants: [_asha('SCREENING')]);
        await repo.scheduleInterview(
          'app-asha',
          InterviewDraft(scheduledAt: hiringNow.subtract(const Duration(hours: 2)), interviewerIds: const ['me']),
        );
        await _open(tester, 'SCREENING', repo: repo);
        await _tap(tester, 'interview-done-iv-100');
        expect(find.text('Round 1 is marked done.'), findsOneWidget);
        expect(_filled(tester), ['detail-move-INTERVIEW']);

        await _tap(tester, 'detail-move-INTERVIEW');
        expect(repo.moves.single, (id: 'app-asha', stage: 'INTERVIEW', note: null));
        expect(find.text('Asha Rao moved to interview.'), findsOneWidget);
        expect(find.byKey(_k('detail-moved-schedule')), findsOneWidget, reason: 'as the same move from the list does');
        expect(_filled(tester), ['detail-schedule'], reason: 'not Make an Offer for the Screening round');
        expect(_buttons(tester).take(3), ['detail-schedule', 'detail-move-OFFER', 'detail-offer']);

        await tester.tap(find.byKey(_k('detail-moved-schedule')));
        await tester.pumpAndSettle();
        expect(find.text('Schedule an Interview'), findsOneWidget);
      },
    );

    testWidgets('a round booked at Screening and held after the move: Move to Offer stays filled', (tester) async {
      final repo = SpyHiring(applicants: [_asha('SCREENING')]);
      // Booked at Screening for an hour after the move below (the demo moves at its own clock, hiringNow).
      await repo.scheduleInterview(
        'app-asha',
        InterviewDraft(scheduledAt: hiringNow.add(const Duration(hours: 1)), interviewerIds: const ['me']),
      );
      await repo.moveStage('app-asha', 'INTERVIEW');
      // Three hours on, the round has been held: its card offers Mark as Done.
      await _open(tester, 'INTERVIEW', repo: repo, clock: () => hiringNow.add(const Duration(hours: 3)));
      expect(_filled(tester), ['detail-move-OFFER'], reason: 'a round is booked');

      await _tap(tester, 'interview-done-iv-100');
      expect(find.text('Round 1 is marked done.'), findsOneWidget);
      // Held in the Interview stage, so not Schedule Interview as for a round held at Screening.
      expect(_filled(tester), ['detail-move-OFFER'], reason: 'held in the Interview stage');
      expect(_buttons(tester).first, 'detail-move-OFFER');
    });

    testWidgets('a move the API refuses shows its sentence with no Schedule', (tester) async {
      final repo = SpyHiring(applicants: [_asha('SCREENING')]);
      await _open(tester, 'SCREENING', repo: repo);
      repo.failures['moveStage'] = Exception('refused');
      await _tap(tester, 'detail-move-INTERVIEW');
      expect(find.byKey(_k('detail-moved-schedule')), findsNothing);
      expect(_filled(tester), ['detail-move-INTERVIEW']);
    });
  });

  group('the pipeline\'s row agrees with the page (review, 15 Dec 2026)', () {
    testWidgets('at Interview the row\'s ⋮ leads as the page does and ends with Reject', (tester) async {
      await _openList(tester);
      // Sanjana has a round booked: the page fills Move to Offer (owner, 22 Dec 2026); the menu leads with it.
      expect(await _menu(tester, 'app-sanjana'), [
        'move-app-sanjana-OFFER',
        'schedule-app-sanjana',
        'move-app-sanjana-REJECTED',
      ]);
      await _closeMenu(tester);

      // Asha has none: the page fills Schedule Interview; the menu leads with it the same way.
      await _openList(tester, repo: SpyHiring(applicants: [_asha('INTERVIEW')]));
      expect(await _menu(tester, 'app-asha'), ['schedule-app-asha', 'move-app-asha-OFFER', 'move-app-asha-REJECTED']);
    });

    testWidgets('at every other stage the menu reads as the card does, Reject last', (tester) async {
      await _openList(tester);
      expect(await _menu(tester, 'app-aarav'), [
        'move-app-aarav-SCREENING',
        'move-app-aarav-INTERVIEW',
        'schedule-app-aarav',
        'move-app-aarav-REJECTED',
      ]);
      await _closeMenu(tester);
      expect(await _menu(tester, 'app-nisha'), [
        'move-app-nisha-INTERVIEW',
        'schedule-app-nisha',
        'move-app-nisha-REJECTED',
      ]);
      await _closeMenu(tester);
      expect(await _menu(tester, 'app-ishita'), [
        'move-app-ishita-HIRED',
        'schedule-app-ishita',
        'move-app-ishita-REJECTED',
      ]);
    });

    testWidgets('a move to Interview from the list offers Schedule, which opens the interview sheet', (tester) async {
      final repo = await _openList(tester);
      await _menu(tester, 'app-nisha');
      await tester.tap(find.byKey(_k('move-app-nisha-INTERVIEW')));
      await tester.pumpAndSettle();
      expect(repo.moves.single, (id: 'app-nisha', stage: 'INTERVIEW', note: null));
      expect(find.text('Nisha Rao moved to interview.'), findsOneWidget);
      final snack = tester.widget<SnackBar>(find.byType(SnackBar));
      expect(snack.persist, isFalse, reason: 'it goes away by itself');
      expect(find.byKey(_k('moved-schedule-app-nisha')), findsOneWidget);

      await tester.tap(find.byKey(_k('moved-schedule-app-nisha')));
      await tester.pumpAndSettle();
      expect(find.text('Schedule an Interview'), findsOneWidget, reason: 'the sheet the row\'s Schedule opens');
    });

    testWidgets('moved from the list with a round already booked: no Schedule on the snack', (tester) async {
      final repo = SpyHiring();
      await repo.scheduleInterview(
        'app-nisha',
        InterviewDraft(scheduledAt: hiringNow.add(const Duration(days: 2)), interviewerIds: const ['me']),
      );
      await _openList(tester, repo: repo);
      await _menu(tester, 'app-nisha');
      await tester.tap(find.byKey(_k('move-app-nisha-INTERVIEW')));
      await tester.pumpAndSettle();
      expect(find.text('Nisha Rao moved to interview.'), findsOneWidget);
      expect(find.byKey(_k('moved-schedule-app-nisha')), findsNothing);
    });

    testWidgets('other moves from the list keep their plain snack', (tester) async {
      await _openList(tester);
      await _menu(tester, 'app-aarav');
      await tester.tap(find.byKey(_k('move-app-aarav-SCREENING')));
      await tester.pumpAndSettle();
      expect(find.text('Aarav Khanna moved to screening.'), findsOneWidget);
      expect(tester.widget<SnackBar>(find.byType(SnackBar)).action, isNull);
    });

    testWidgets('the list\'s Schedule goes when an applicant\'s page opens over it', (tester) async {
      await _openList(tester);
      await _menu(tester, 'app-nisha');
      await tester.tap(find.byKey(_k('move-app-nisha-INTERVIEW')));
      await tester.pumpAndSettle();
      expect(find.byKey(_k('moved-schedule-app-nisha')), findsOneWidget);

      await tester.tap(find.byKey(_k('applicant-app-aarav')));
      await tester.pumpAndSettle();
      expect(find.byType(ApplicantDetailScreen), findsOneWidget);
      expect(find.byKey(_k('moved-schedule-app-nisha')), findsNothing, reason: 'Nisha\'s Schedule over Aarav\'s page');
    });
  });
}
