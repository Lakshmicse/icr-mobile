import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/features/mentorship_my/mentee_side/mentee_purchases.dart';
import 'package:icr_mobile/features/mentorship_my/mentoring_models.dart';
import 'package:icr_mobile/features/mentorship_my/sessions/side_rows.dart' show goalsSummaryLine;
import 'package:icr_mobile/features/mentorship_my/widgets/kit.dart' show PillTone;

import 'helpers/mentee_side_world.dart';

/// Where everything the member bought or asked for lives on My Mentoring Sessions, and the words its rows read
/// (contract §4.2–§4.7, the approved design 07–11). Pure.
void main() {
  useDesignClock();
  final repo = repoOf(FakeApi({}));

  ServicePurchase bought(
    String status, {
    String type = 'ONE_ON_ONE',
    Map<String, Object?>? booking,
    Map<String, Object?>? request,
    DateTime? paidAt,
    bool hasReview = false,
    DateTime? createdAt,
    CastMember mentor = Cast.vivek,
    int pricePaisa = 99900,
    String title = 'Chiller Plant Basics for New FM Leads',
  }) => repo.purchaseFrom(
    boughtJson(
      'p-$status-$type',
      title: title,
      mentor: mentor,
      type: type,
      status: status,
      booking: booking,
      request: request,
      paidAt: paidAt,
      hasReview: hasReview,
      createdAt: createdAt,
      pricePaisa: pricePaisa,
    ),
  );

  PlanTerm term(String status, {String kind = 'CURRICULUM', Map<String, Object?> extra = const {}}) =>
      repo.planTermFrom({...termJson('t-$status', status: status, kind: kind), ...extra});

  final asked = sessionRequestJson(topic: 'Interviews for an integrated FM role.');
  final timeSet = sessionRequestJson(scheduledAt: designDay(10, 18, 30), payBy: designDay(9, 9), minutes: 30);
  final booked = bookingJson(at: designDay(9, 17));

  group('where a purchase lives', () {
    test('a 1:1 asked for and not booked is a request, in every state', () {
      for (final status in ['REQUESTED', 'ACCEPTED', 'PENDING_PAYMENT', 'DECLINED', 'CANCELLED']) {
        final p = bought(status, request: status == 'REQUESTED' ? asked : timeSet);
        expect(isSessionRequest(p), isTrue, reason: status);
        expect(menteeHomeOf(p), MenteeHome.requests, reason: status);
      }
    });

    test('a booking to pay for, a move the mentor asked for and a held 1:1 not reviewed wait on the member', () {
      final confirmed = bought('CONFIRMED', booking: booked, request: timeSet);
      final moved = bought(
        'PAID',
        paidAt: designDay(2, 10),
        booking: bookingJson(at: designDay(9, 17), proposedAt: designDay(11, 18), proposedBy: 'MENTOR'),
      );
      final held = bought(
        'FULFILLED',
        paidAt: designDay(1, 10),
        booking: bookingJson(at: designDay(3, 10)),
      );
      for (final p in [confirmed, moved, held]) {
        expect(menteeHomeOf(p), MenteeHome.needs, reason: '${p.status}');
      }
      expect(awaitsReview(held), isTrue);
    });

    test('what is paid or being paid runs under Active', () {
      final call = bought('PAID', paidAt: designDay(2, 10), booking: booked);
      final myMove = bought(
        'PAID',
        paidAt: designDay(2, 10),
        booking: bookingJson(at: designDay(9, 17), proposedAt: designDay(11, 18), proposedBy: 'BUYER'),
      );
      final file = bought('PAID', type: 'RESOURCE', paidAt: designDay(2, 10));
      final seat = bought('PAID', type: 'GROUP_SESSION', paidAt: designDay(2, 10));
      final checkout = bought('PENDING_PAYMENT', type: 'GROUP_SESSION');
      for (final p in [call, myMove, file, seat, checkout]) {
        expect(menteeHomeOf(p), MenteeHome.active, reason: '${p.type} ${p.status}');
      }
    });

    test('the rest is past: reviewed, delivered, refunded, cancelled after paying, expired', () {
      final reviewed = bought('FULFILLED', paidAt: designDay(1, 10), hasReview: true, booking: booked);
      final file = bought('FULFILLED', type: 'RESOURCE', paidAt: designDay(1, 10));
      final refunded = bought('REFUNDED', paidAt: designDay(1, 10), booking: booked);
      final cancelled = bought('CANCELLED', paidAt: designDay(1, 10), booking: booked);
      final expired = bought('EXPIRED');
      final refundDue = bought('REFUND_DUE', paidAt: designDay(1, 10), booking: booked);
      for (final p in [reviewed, file, refunded, cancelled, expired, refundDue]) {
        expect(menteeHomeOf(p), MenteeHome.past, reason: '${p.type} ${p.status}');
      }
      expect(awaitsReview(reviewed), isFalse);
      expect(awaitsReview(file), isFalse, reason: 'only a 1:1 asks for its review');
    });

    test('a consultation answered after its deadline waits on the member until they decide', () {
      final late = repo.purchaseFrom(MenteeSideWorld.lateAnswerJson('p-cooling'));
      expect(late.lateAnswerPending, isTrue);
      expect(menteeHomeOf(late), MenteeHome.needs);
      final kept = repo.purchaseFrom(MenteeSideWorld.lateAnswerJson('p-cooling', decision: 'REFUND'));
      expect(kept.lateAnswerPending, isFalse, reason: 'the member kept the refund: nothing is left to decide');
      expect(menteeHomeOf(kept), MenteeHome.past);
      final lapsed = bought('REFUND_DUE', type: 'QUERY', paidAt: designDay(1, 10));
      expect(lapsed.lateAnswerPending, isFalse, reason: 'no answer came, so there is nothing to accept');
    });

    test('the late-answer and report lines read as the website words them', () {
      final late = repo.purchaseFrom(MenteeSideWorld.lateAnswerJson('p-cooling'));
      expect(
        lateAnswerLine(late),
        'Vivek answered after the deadline (Sat 5 Dec, 6:00 PM). If you accept the answer, the refund is cancelled. '
        'If you keep the refund, you can still read the answer. Decide by Thu 10 Dec. If you do nothing, the refund '
        'stands.',
      );
      Map<String, Object?> file(Map<String, Object?> issue) => {
        ...boughtJson('p-file', title: 'Lease Tracker Template', mentor: Cast.chetan, type: 'RESOURCE'),
        'status': 'FULFILLED',
        ...issue,
      };
      final reported = repo.purchaseFrom(
        file({
          'issueReportedAt': iso(designDay(6, 12)),
          'issueNote': 'The template has no formulas.',
          'issueResponseNote': 'I have sent a corrected file by message.',
        }),
      );
      expect(reported.issueOpen, isTrue);
      expect(issueLine(reported), 'Problem reported on 6 Dec. The ICR team is reviewing it.');
      expect(issueReplyLine(reported), 'Chetan replied: “I have sent a corrected file by message.”');
      expect(menteeSheetNotes(reported), [
        'Problem reported on 6 Dec. The ICR team is reviewing it.',
        'Chetan replied: “I have sent a corrected file by message.”',
      ]);
      final settled = repo.purchaseFrom(
        file({
          'issueReportedAt': iso(designDay(6, 12)),
          'issueResolvedAt': iso(designDay(7, 9)),
          'issueResponseNote': 'I have sent a corrected file by message.',
        }),
      );
      expect(settled.issueOpen, isFalse);
      expect(issueReplyLine(settled), isNull, reason: 'a closed report says nothing more on the row');
      expect(menteeSheetNotes(settled), isEmpty);
    });

    test('a problem may be reported on what is paid for or delivered, one report at a time', () {
      expect(canReportProblem(bought('PAID', paidAt: designDay(2, 10), booking: booked)), isTrue);
      expect(canReportProblem(bought('PAID', type: 'QUERY', paidAt: designDay(2, 10))), isTrue);
      expect(canReportProblem(bought('FULFILLED', type: 'RESOURCE', paidAt: designDay(1, 10))), isTrue);
      for (final s in ['CONFIRMED', 'PENDING_PAYMENT', 'EXPIRED', 'REFUNDED', 'REFUND_DUE', 'CANCELLED']) {
        expect(
          canReportProblem(bought(s, booking: booked, request: timeSet)),
          isFalse,
          reason: s,
        );
      }
      final open = repo.purchaseFrom({
        ...boughtJson('p-call', title: 'Chiller Plant Basics', mentor: Cast.vivek, booking: booked),
        'issueReportedAt': iso(designDay(6, 12)),
      });
      expect(canReportProblem(open), isFalse, reason: 'a report already open is withdrawn or answered first');
    });

    test('a term the mentor accepted waits on the member; one waiting on the mentor or running is active', () {
      expect(termHomeOf(term('PENDING_PAYMENT')), MenteeHome.needs);
      expect(termHomeOf(term('PENDING_MENTOR')), MenteeHome.active);
      expect(termHomeOf(term('ACTIVE')), MenteeHome.active);
      for (final s in ['COMPLETED', 'EXPIRED', 'DECLINED', 'REFUND_DUE', 'REFUNDED']) {
        expect(termHomeOf(term(s)), MenteeHome.past, reason: s);
      }
      // Cancelled before anything was paid: shown nowhere on the member's side, as on the website (DC1-2).
      expect(termHomeOf(term('CANCELLED')), isNull);
    });

    test('a move is on the member when the mentor asked, on the mentor when the member did', () {
      final mentorAsked = bought(
        'PAID',
        booking: bookingJson(at: designDay(9, 17), proposedAt: designDay(11, 18), proposedBy: 'MENTOR'),
      );
      final memberAsked = bought(
        'PAID',
        booking: bookingJson(at: designDay(9, 17), proposedAt: designDay(11, 18), proposedBy: 'BUYER'),
      );
      final over = bought(
        'PAID',
        booking: bookingJson(
          at: designDay(9, 17),
          status: 'COMPLETED',
          proposedAt: designDay(11, 18),
          proposedBy: 'MENTOR',
        ),
      );
      expect(movePendingOnMe(mentorAsked), isTrue);
      expect(movePendingOnThem(mentorAsked), isFalse);
      expect(movePendingOnThem(memberAsked), isTrue);
      expect(movePendingOnMe(memberAsked), isFalse);
      expect(movePendingOnMe(over), isFalse, reason: 'a call no longer booked has no move to answer');
      expect(movePendingOnMe(bought('PAID', booking: booked)), isFalse);
    });
  });

  group('the Requests badge', () {
    test('counts the times mentors set (to accept or to pay for), not the requests waiting on mentors', () {
      final world = MenteeSideWorld();
      final rows = [
        for (final p in world.purchases)
          if (MenteeSideWorld.isRequest(p)) repo.purchaseFrom(p),
      ];
      expect(rows.map((p) => p.title), [
        'Contract Renewal Negotiation Basics',
        'Interview Preparation for FM Roles',
        'Vendor Audit Walkthrough',
      ]);
      expect(menteeRequestsBadge(rows), 1, reason: 'the design: "Requests 1", the time Bhavna set');
      final paying = bought('PENDING_PAYMENT', request: timeSet);
      expect(menteeRequestsBadge([...rows, paying]), 2);
      expect(
        menteeRequestsBadge([bought('CONFIRMED', booking: booked, request: timeSet)]),
        0,
        reason: 'booked',
      );
      expect(menteeRequestsBadge(const []), 0);
    });
  });

  group('My Session Requests', () {
    test('times set first (soonest reply-by), then waiting (newest), then the rest under Earlier (newest)', () {
      final later = repo.purchaseFrom(
        boughtJson(
          'p-later',
          title: 'Later Reply',
          mentor: Cast.hema,
          status: 'ACCEPTED',
          request: sessionRequestJson(scheduledAt: designDay(20, 18), payBy: designDay(19, 9)),
          createdAt: designDay(6, 10),
        ),
      );
      final world = MenteeSideWorld();
      final rows = [
        for (final p in world.purchases)
          if (MenteeSideWorld.isRequest(p)) repo.purchaseFrom(p),
        later,
        repo.purchaseFrom(
          boughtJson(
            'p-old-ask',
            title: 'Older Ask',
            mentor: Cast.rahul,
            status: 'REQUESTED',
            request: sessionRequestJson(),
            createdAt: designDay(1, 10),
          ),
        ),
        repo.purchaseFrom(
          boughtJson(
            'p-withdrawn',
            title: 'Withdrawn Ask',
            mentor: Cast.rahul,
            status: 'CANCELLED',
            request: sessionRequestJson(),
            createdAt: designDay(28, 10, 0, 11),
          ),
        ),
      ];
      final g = groupSessionRequests(rows);
      expect(g.timeSet.map((p) => p.title), ['Contract Renewal Negotiation Basics', 'Later Reply']);
      expect(g.waiting.map((p) => p.title), ['Interview Preparation for FM Roles', 'Older Ask']);
      expect(g.earlier.map((p) => p.title), ['Withdrawn Ask', 'Vendor Audit Walkthrough']);
      expect(g.note, '2 to answer · 2 waiting');
      expect(groupSessionRequests([g.waiting.first]).note, '1 waiting', reason: 'a part with nothing is left out');
      expect(groupSessionRequests([g.earlier.first]).note, isNull);
      expect(groupSessionRequests(const []).isEmpty, isTrue);
    });

    test('the pills and lines, in the design\'s words', () {
      final world = MenteeSideWorld();
      ServicePurchase row(String id) => repo.purchaseFrom(world.purchase(id));
      final contract = row('p-contract');
      final interview = row('p-interview');
      final audit = row('p-audit');
      expect(sessionRequestPill(contract), 'Time Proposed');
      expect(sessionRequestPill(interview), 'Requested');
      expect(sessionRequestPill(audit), 'Declined');
      expect(sessionRequestPill(bought('CANCELLED', request: asked)), 'Withdrawn');
      expect(sessionRequestPill(bought('PENDING_PAYMENT', request: timeSet)), 'Payment Pending');
      expect(sessionRequestLine(contract), '1:1 Call with Bhavna Buyer · 30 min · Video Call · ₹999');
      expect(sessionRequestLine(interview), '1:1 Call with Hema HiringManager · 45 min · Video Call · ₹1,299');
      expect(
        timeSetLine(contract),
        'Bhavna set a time: Thu 10 Dec, 6:30 PM · 30 min · Video Call. Reply by Wed 9 Dec, 9:00 AM.',
      );
      expect(waitingLine(interview), 'Waiting for Hema to reply. A reply sets the time.');
      expect(declinedLine(audit), 'Vivek is unable to take it: Fully booked until January.');
    });
  });

  group('words on a purchase', () {
    test('one kind, one name: "1:1 Call", "Resource", "Group Session", "Written Consultation"', () {
      expect(purchaseKind(ServiceType.oneOnOne), '1:1 Call');
      expect(purchaseKind(ServiceType.resource), 'Resource');
      expect(purchaseKind(ServiceType.groupSession), 'Group Session');
      expect(purchaseKind(ServiceType.query), 'Written Consultation');
    });

    test('the lines of the Mentors tab\'s rows', () {
      final world = MenteeSideWorld();
      ServicePurchase row(String id) => repo.purchaseFrom(world.purchase(id));
      final chiller = row('p-chiller');
      final lease = row('p-lease');
      expect(purchaseLine(chiller), '1:1 Call with Vivek Vendor · ₹1,499');
      expect(purchaseLine(lease), '1:1 Call with Chetan CompanyAdmin · ₹999');
      expect(purchaseLine(row('p-tracker')), 'Resource from Chetan CompanyAdmin · ₹499');
      expect(purchaseLine(row('p-energy-seat')), 'Group Session · Hosted by Aarav Khanna');
      expect(bookedLine(chiller.booking!, now: designNow), 'Wed 9 Dec, 5:00 PM (in 2 days) · 45 min · Video Call');
      expect(
        moveOnMeLine(chiller),
        'Vivek asks to move this to Fri 11 Dec, 6:00 PM. “A plant shutdown moved to Wednesday.”',
      );
      expect(paymentDueLine(lease), 'Booked for Fri 11 Dec, 5:00 PM. Payment of ₹999 is due to confirm it.');
      final mine = bought(
        'PAID',
        booking: bookingJson(at: designDay(9, 17), proposedAt: designDay(11, 18), proposedBy: 'BUYER'),
      );
      expect(moveOnThemLine(mine), 'You asked to move this to Fri 11 Dec, 6:00 PM. Waiting for Vivek.');
      final held = repo.purchaseFrom(
        boughtJson('p-held', title: 'Held', mentor: Cast.vivek, status: 'FULFILLED', fulfilledAt: designDay(4, 18)),
      );
      expect(heldOnLine(held), 'Held 4 Dec');
      expect(purchasePrice(bought('PAID', pricePaisa: 0)), 'Free');
    });

    test('a term\'s line, callout, allowance and next step', () {
      final world = MenteeSideWorld();
      final bhavna = repo.planTermFrom(world.term('t-bhavna'));
      final portfolio = repo.planTermFrom(world.term('t-portfolio'));
      expect(termLine(portfolio), 'Programme with Chetan CompanyAdmin · 4 sessions · ₹9,999');
      expect(termCallout(portfolio), 'Waiting for Chetan to accept. You pay only after they do.');
      expect(termTone(portfolio), PillTone.grey, reason: 'the design draws "Awaiting Mentor" grey');
      final accepted = repo.planTermFrom({...world.term('t-portfolio'), 'status': 'PENDING_PAYMENT'});
      expect(termCallout(accepted), 'Chetan accepted. Payment of ₹9,999 starts it.');
      expect(termTone(accepted), PillTone.amber);
      expect(termTone(bhavna), PillTone.mint);
      expect(termCallout(bhavna), isNull);
      expect(termAllowanceLine(bhavna), '2 of 4 sessions left · ends 31 Jan 2027');
      // Step 3's session is booked but not held: it is still the next step, as the design reads it.
      expect(nextStepLine(bhavna), 'Next step: Step 3 of 4 · Writing an SLA Schedule');
      final plan = term('ACTIVE', kind: 'RECURRING', extra: {'titleSnapshot': 'Monthly Mentoring Plan'});
      expect(termLine(plan), startsWith('Ongoing Plan with Vivek Vendor · 6 sessions'));
    });
  });

  group('a mentor\'s row', () {
    final world = MenteeSideWorld();
    Pairing pairing(String id) => repo.pairingFrom(world.pairings.firstWhere((p) => p['id'] == id));

    test('the kind line of a free mentorship, a programme and an ongoing plan', () {
      final chetan = pairing('pair-chetan');
      expect(mentorKindLine(chetan, null), 'Free Mentorship · Monthly · Since 6 Oct');
      final bhavna = pairing('pair-bhavna');
      final programme = repo.planTermFrom(world.term('t-bhavna'));
      expect(mentorKindLine(bhavna, programme), 'FM Procurement Essentials · Programme · 4 sessions in order');
      final monthly = term(
        'ACTIVE',
        kind: 'RECURRING',
        extra: {'titleSnapshot': 'Monthly Mentoring Plan', 'totalPaisa': 250000, 'billingPeriodMonths': 1},
      );
      expect(mentorKindLine(bhavna, monthly), 'Monthly Mentoring Plan · Ongoing Plan · ₹2,500/month');
      final quarterly = term(
        'ACTIVE',
        kind: 'RECURRING',
        extra: {'titleSnapshot': 'Quarterly Plan', 'totalPaisa': 700000, 'billingPeriodMonths': 3},
      );
      expect(mentorKindLine(bhavna, quarterly), 'Quarterly Plan · Ongoing Plan · ₹7,000/3 months');
      final noCadence = repo.pairingFrom({...world.pairings.first, 'cadence': null});
      expect(mentorKindLine(noCadence, null), 'Free Mentorship · Since 6 Oct');
    });

    test('what was held, the next session, and the soonest first', () {
      expect(heldLine(pairing('pair-chetan')), '2 sessions held · 2 hr');
      expect(heldLine(repo.pairingFrom({...world.pairings.first, 'sessionsCount': 0})), 'No sessions held yet');
      expect(nextSessionLine(designDay(7, 19, 30), now: designNow), 'Next: Mon 7 Dec, 7:30 PM (today)');
      expect(nextSessionLine(designDay(15, 18, 30), now: designNow), 'Next: Tue 15 Dec, 6:30 PM (in 8 days)');
      final rows = [pairing('pair-bhavna'), pairing('pair-vivek-done'), pairing('pair-chetan')];
      final next = {'pair-chetan': designDay(7, 19, 30), 'pair-bhavna': designDay(15, 18, 30)};
      expect(soonestFirst(rows, (p) => next[p.id]).map((p) => p.id), ['pair-chetan', 'pair-bhavna', 'pair-vivek-done']);
    });
  });

  group('a group seat', () {
    test('its host, length and mode, then its next day ("Day 2: …"), or its time for one day', () {
      final world = MenteeSideWorld();
      final seat = repo.groupFrom(world.seats.single);
      expect(seatLine(seat), 'Group Session · Hosted by Aarav Khanna · 2 hr · Video Call');
      expect(seatWhenLine(seat, now: designNow), 'Day 2: Sat 12 Dec, 10:00 AM');
      final oneDay = repo.groupFrom(
        hostedGroupJson('g-one', occurrences: [occurrenceJson('o1', seq: 1, at: designDay(19, 10))]),
      );
      expect(seatWhenLine(oneDay, now: designNow), 'Sat 19 Dec, 10:00 AM');
    });
  });

  group('goals', () {
    final world = MenteeSideWorld();
    final goals = [for (final g in world.goals) repo.goalFrom(g)];

    test('open by target date, then achieved (newest first) and dropped; the summary line', () {
      expect(openGoals(goals).map((g) => g.id), ['g-sla', 'g-lease', 'g-mentor-side']);
      final dropped = repo.goalFrom(goalJson2('g-dropped', status: 'DROPPED', title: 'Dropped'));
      expect(finishedGoals([...goals, dropped]).map((g) => g.id), ['g-spend', 'g-dropped']);
      final mine = goals.where((g) => g.id != 'g-mentor-side');
      expect(goalsSummaryLine(mine), '2 open · 1 achieved · 60% average progress');
      expect(goalsSummaryLine([dropped]), isNull, reason: 'a dropped goal counts for neither');
      expect(goalsSummaryLine(const []), isNull);
    });
  });

  group('the matching profile', () {
    test('six criteria with their values; the design\'s member misses only the target certification', () {
      const mine = MenteeIntent(
        careerStage: 'MID_CAREER',
        focusAreas: ['Facility Management', 'Energy Management', 'Vendor Management'],
        goalSummary: 'Move into an integrated FM role.',
        cadence: 'MONTHLY',
      );
      final criteria = matchingCriteria(mine, const MatchingFacts(hasPhone: true));
      expect(criteria.map((c) => c.label), [
        'Career Stage',
        'Mentoring Goals',
        'Target Certification',
        'Meeting Frequency',
        'My Objective',
        'Mobile Number',
      ]);
      expect(criteria.map((c) => c.value), ['Mid Career', '3 areas', 'Not Added', 'Monthly', 'Added', 'Added']);
      expect(criteria.where((c) => !c.met).map((c) => c.label), ['Target Certification']);
      final none = matchingCriteria(null, null);
      expect(none.every((c) => !c.met && c.value == 'Not Added'), isTrue);
      final certified = matchingCriteria(mine, const MatchingFacts(targetCertification: 'CFM', hasPhone: false));
      expect(certified[2].value, 'CFM');
      expect(certified.where((c) => !c.met).map((c) => c.label), ['Mobile Number']);
    });
  });
}
