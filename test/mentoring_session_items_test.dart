import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/features/mentorship_my/mentoring_models.dart';
import 'package:icr_mobile/features/mentorship_my/sessions/session_items.dart';
import 'package:icr_mobile/features/mentorship_my/sessions/sides.dart';
import 'package:icr_mobile/features/mentorship_my/widgets/kit.dart' show PillTone;

import 'helpers/mentoring_cast.dart';

/// The rows of both sides' sessions lists (contract §2.3): which rows each side keeps, held times, group days, the
/// states and their words, payment, programme steps, the meta line, order, buckets and periods. The design's clock
/// (Mon 7 Dec 2026, 10:30) and cast throughout.
void main() {
  useDesignClock();
  final repo = repoOf(FakeApi({}));

  PairingSession session(Map<String, Object?> json) => repo.sessionFrom(json);
  RangeBooking booking(Map<String, Object?> json) => repo.rangeBookingFrom(json);
  ServicePurchase purchase(Map<String, Object?> json) => repo.purchaseFrom(json);
  PlanTerm term(Map<String, Object?> json) => repo.planTermFrom(json);
  GroupSession hosted(Map<String, Object?> json) => repo.groupFrom(json);

  List<SessionItem> build(
    MentoringSide side, {
    List<PairingSession> sessions = const [],
    List<RangeBooking> bookings = const [],
    SessionSources sources = const SessionSources(),
    SessionPeriod period = SessionPeriod.upcoming,
    DateTime? month,
  }) {
    final range = periodRange(period, now: designNow, month: month);
    return buildSessionItems(
      side: side,
      sessions: sessions,
      bookings: bookings,
      sources: sources,
      from: range.from,
      to: range.to,
      newestFirst: range.newestFirst,
      now: designNow,
    );
  }

  group('which rows each side keeps', () {
    test('each side keeps only its own sessions and calls; a row with no side belongs to neither', () {
      final sessions = [
        session(rangeSessionJson('s-mentor', at: designDay(7, 18), side: 'MENTOR')),
        session(rangeSessionJson('s-mentee', at: designDay(7, 19, 30), side: 'MENTEE', counterpart: Cast.chetan)),
        session(rangeSessionJson('s-none', at: designDay(8, 9), side: null)),
      ];
      final bookings = [
        booking(rangeBookingJson('b-mentor', purchaseId: 'p1', at: designDay(9, 16), side: 'MENTOR')),
        booking(rangeBookingJson('b-mentee', purchaseId: 'p2', at: designDay(9, 17), side: 'MENTEE')),
      ];
      expect(build(MentoringSide.mentor, sessions: sessions, bookings: bookings).map((i) => i.id), [
        'session-s-mentor',
        'call-b-mentor',
      ]);
      expect(build(MentoringSide.mentee, sessions: sessions, bookings: bookings).map((i) => i.id), [
        'session-s-mentee',
        'call-b-mentee',
      ]);
    });

    test('a row outside the window is left out (to is exclusive)', () {
      final sessions = [
        session(rangeSessionJson('in', at: designDay(7, 0))),
        session(rangeSessionJson('out', at: DateTime(2027, 2, 5))),
        session(rangeSessionJson('before', at: designDay(6, 23))),
      ];
      expect(build(MentoringSide.mentor, sessions: sessions).map((i) => i.id), ['session-in']);
    });
  });

  group('held times (C4)', () {
    final held = purchase(
      purchaseJson(
        'p-held',
        status: 'ACCEPTED',
        buyer: Cast.vivek,
        mentor: Cast.aarav,
        request: sessionRequestJson(scheduledAt: designDay(10, 19), minutes: 45, listPricePaisa: 149900),
      ),
    );

    test('on the mentor side: the mentee, the list price, Awaiting Mentee', () {
      final item = build(MentoringSide.mentor, sources: SessionSources(purchases: [held])).single;
      expect(item.id, 'held-p-held');
      expect(item.kind, SessionKind.call);
      expect(item.held, isTrue);
      expect(item.person?.name, 'Vivek Vendor');
      expect(item.payment, SessionPayment.price);
      expect(item.pricePaisa, 149900);
      expect(item.state, SessionState.awaitingOther);
      expect(item.statusWord, 'Awaiting Mentee');
      expect(item.statusTone, PillTone.grey);
      expect(item.metaLine(designNow), 'Thu · 7:00 PM · 45 min · Video Call · ₹1,499');
      expect(item.purchase?.id, 'p-held');
      expect(item.purchaseId, 'p-held');
    });

    test('on the mentee side: the mentor, Awaiting My Reply; a time paid for and waiting too', () {
      final bought = purchase(
        purchaseJson(
          'p-bhavna',
          status: 'PENDING_PAYMENT',
          side: 'BUYER',
          title: 'Contract Renewal Negotiation Basics',
          mentor: Cast.bhavna,
          buyer: Cast.pooja,
          request: sessionRequestJson(scheduledAt: designDay(10, 18, 30), minutes: 30, listPricePaisa: 99900),
        ),
      );
      final item = build(MentoringSide.mentee, sources: SessionSources(purchases: [bought])).single;
      expect(item.person?.name, 'Bhavna Buyer');
      expect(item.state, SessionState.awaitingYou);
      expect(item.statusWord, 'Awaiting My Reply');
      expect(item.statusTone, PillTone.amber);
      expect(item.metaLine(designNow), 'Thu · 6:30 PM · 30 min · Video Call · ₹999');
    });

    test('a request with no time, a booked one and one outside the window are not held rows', () {
      final asked = purchase(purchaseJson('p-asked', status: 'REQUESTED', request: sessionRequestJson()));
      final booked = purchase(
        purchaseJson(
          'p-booked',
          status: 'ACCEPTED',
          booking: bookingJson(at: designDay(11, 10)),
          request: sessionRequestJson(scheduledAt: designDay(11, 10)),
        ),
      );
      final far = purchase(
        purchaseJson(
          'p-far',
          status: 'ACCEPTED',
          request: sessionRequestJson(scheduledAt: DateTime(2027, 3, 1, 10)),
        ),
      );
      final resource = purchase(
        purchaseJson(
          'p-res',
          type: 'RESOURCE',
          status: 'ACCEPTED',
          request: sessionRequestJson(scheduledAt: designDay(9, 9)),
        ),
      );
      expect(
        build(
          MentoringSide.mentor,
          sources: SessionSources(purchases: [asked, booked, far, resource, held]),
        ).map((i) => i.id),
        ['held-p-held'],
      );
    });
  });

  group('group dates (C6)', () {
    final series = hosted(
      hostedGroupJson(
        'g-energy',
        occurrences: [
          occurrenceJson('o1', seq: 1, at: designDay(5, 10), status: 'COMPLETED'),
          occurrenceJson('o2', seq: 2, at: designDay(12, 10)),
        ],
      ),
    );
    final single = hosted(
      hostedGroupJson(
        'g-space',
        title: 'Space Utilisation Basics',
        capacity: null,
        seatsTaken: 9,
        occurrences: [occurrenceJson('o3', seq: 1, at: designDay(14, 11), minutes: 90)],
      ),
    );
    final draft = hosted(
      hostedGroupJson(
        'g-draft',
        status: 'DRAFT',
        occurrences: [occurrenceJson('o4', seq: 1, at: designDay(9, 10))],
      ),
    );

    test('one row per day in the window, with "Day k of n" and the seats', () {
      final upcoming = build(MentoringSide.mentor, sources: SessionSources(groups: [series, single, draft]));
      expect(upcoming.map((i) => i.id), ['group-g-energy-2', 'group-g-space-1']);
      expect(upcoming[0].groupLine, 'Day 2 of 2 · 14 of 20 registered');
      expect(upcoming[0].personLine, 'Day 2 of 2 · 14 of 20 registered');
      expect(upcoming[0].person, isNull);
      expect(upcoming[0].payment, isNull);
      expect(upcoming[0].kindLabel, 'Group Session');
      expect(upcoming[0].metaLine(designNow), 'Sat · 10:00 AM · 2 hr · Video Call');
      expect(upcoming[0].state, SessionState.scheduled);
      expect(upcoming[0].groupSessionId, 'g-energy');
      expect(upcoming[1].groupLine, '9 registered');

      final past = build(
        MentoringSide.mentor,
        sources: SessionSources(groups: [series]),
        period: SessionPeriod.past60,
      );
      expect(past.single.id, 'group-g-energy-1');
      expect(past.single.groupLine, 'Day 1 of 2 · 14 of 20 registered');
      expect(past.single.state, SessionState.completed);
      expect(past.single.statusWord, 'Completed');
    });

    test('a mentee never gets group rows (R6 not taken); a cancelled series cancels its days', () {
      expect(build(MentoringSide.mentee, sources: SessionSources(groups: [series])), isEmpty);
      final cancelled = hosted(
        hostedGroupJson(
          'g-off',
          status: 'CANCELLED',
          occurrences: [occurrenceJson('o9', seq: 1, at: designDay(9, 10))],
        ),
      );
      expect(build(MentoringSide.mentor, sources: SessionSources(groups: [cancelled])).single.statusWord, 'Cancelled');
    });
  });

  group('states and their words', () {
    // A window wide enough for every case: October to February.
    SessionItem mentoring(MentoringSide side, Map<String, Object?> json) => buildSessionItems(
      side: side,
      sessions: [session(json)],
      bookings: const [],
      sources: const SessionSources(),
      from: DateTime(2026, 10),
      to: DateTime(2027, 3),
      newestFirst: false,
      now: designNow,
    ).single;

    test('a mentoring session on each side: scheduled, in progress, asks, held, cancelled, missed', () {
      for (final side in MentoringSide.values) {
        final api = side == MentoringSide.mentor ? 'MENTOR' : 'MENTEE';
        final other = side == MentoringSide.mentor ? 'Awaiting Mentee' : 'Awaiting Mentor';
        final scheduled = mentoring(side, rangeSessionJson('a', at: designDay(7, 18), side: api));
        expect((scheduled.statusWord, scheduled.statusTone), ('Scheduled', PillTone.mint));
        final running = mentoring(side, rangeSessionJson('b', at: designDay(7, 10), side: api));
        expect(
          (running.state, running.statusWord, running.statusTone),
          (SessionState.inProgress, 'In Progress', PillTone.mint),
        );
        final onMe = mentoring(
          side,
          rangeSessionJson('c', at: designDay(9, 9), side: api, status: 'REQUESTED', awaiting: api),
        );
        expect(
          (onMe.state, onMe.statusWord, onMe.statusTone),
          (SessionState.awaitingYou, 'Awaiting My Reply', PillTone.amber),
        );
        final onThem = mentoring(
          side,
          rangeSessionJson(
            'd',
            at: designDay(9, 9),
            side: api,
            status: 'REQUESTED',
            awaiting: side == MentoringSide.mentor ? 'MENTEE' : 'MENTOR',
          ),
        );
        expect(
          (onThem.state, onThem.statusWord, onThem.statusTone),
          (SessionState.awaitingOther, other, PillTone.grey),
        );
        final held = mentoring(side, rangeSessionJson('e', at: designDay(3, 18), side: api, status: 'COMPLETED'));
        expect((held.statusWord, held.statusTone), ('Completed', PillTone.blue));
        final off = mentoring(side, rangeSessionJson('f', at: designDay(3, 18), side: api, status: 'CANCELLED'));
        expect((off.statusWord, off.statusTone), ('Cancelled', PillTone.grey));
        final missed = mentoring(side, rangeSessionJson('g', at: designDay(3, 18), side: api, status: 'NO_SHOW'));
        expect((missed.statusWord, missed.statusTone), ('No-Show', PillTone.grey));
      }
    });

    test('a paid call: a move waits on whoever did not ask for it; one whose asker is unknown says so', () {
      ServicePurchase withMove(String id, String side, String by) => purchase(
        purchaseJson(
          id,
          side: side,
          booking: bookingJson(at: designDay(9, 16), proposedAt: designDay(11, 17), proposedBy: by),
        ),
      );
      SessionItem call(MentoringSide side, ServicePurchase? p) => build(
        side,
        bookings: [
          booking(
            rangeBookingJson(
              'bk',
              purchaseId: p?.id ?? 'p-unknown',
              at: designDay(9, 16),
              side: side == MentoringSide.mentor ? 'MENTOR' : 'MENTEE',
              proposedAt: designDay(11, 17),
            ),
          ),
        ],
        sources: SessionSources(purchases: [?p]),
      ).single;

      final buyerAsked = call(MentoringSide.mentor, withMove('p1', 'SELLER', 'BUYER'));
      expect(buyerAsked.state, SessionState.newTimeProposed);
      expect(buyerAsked.proposedBy, 'BUYER');
      expect(buyerAsked.moveWaitsOnMe, isTrue);
      expect((buyerAsked.statusWord, buyerAsked.statusTone), ('Awaiting My Reply', PillTone.amber));
      final mentorAsked = call(MentoringSide.mentor, withMove('p2', 'SELLER', 'MENTOR'));
      expect((mentorAsked.statusWord, mentorAsked.statusTone), ('Awaiting Mentee', PillTone.grey));
      final mentorAskedMe = call(MentoringSide.mentee, withMove('p3', 'BUYER', 'MENTOR'));
      expect((mentorAskedMe.statusWord, mentorAskedMe.statusTone), ('Awaiting My Reply', PillTone.amber));
      final iAsked = call(MentoringSide.mentee, withMove('p4', 'BUYER', 'BUYER'));
      expect((iAsked.statusWord, iAsked.statusTone), ('Awaiting Mentor', PillTone.grey));
      final unknown = call(MentoringSide.mentor, null);
      expect((unknown.statusWord, unknown.statusTone), ('New Time Proposed', PillTone.amber));
    });

    test('a paid call: booked, under way, held, cancelled and missed', () {
      SessionItem call(String status, DateTime at) => build(
        MentoringSide.mentor,
        bookings: [booking(rangeBookingJson('bk-$status', purchaseId: 'p', at: at, status: status))],
        period: at.isBefore(designNow) ? SessionPeriod.past60 : SessionPeriod.upcoming,
      ).single;
      expect(call('SCHEDULED', designDay(9, 16)).statusWord, 'Scheduled');
      expect(call('SCHEDULED', designDay(7, 10, 15)).statusWord, 'In Progress');
      expect(call('COMPLETED', designDay(3, 16)).statusWord, 'Completed');
      expect(call('CANCELLED', designDay(3, 16)).statusWord, 'Cancelled');
      expect(call('NO_SHOW', designDay(3, 16)).statusWord, 'No-Show');
    });
  });

  group('payment', () {
    test('Plan from a paid term, Free otherwise; a term not paid yet does not count', () {
      final terms = [
        term(termJson('t-bina', kind: 'RECURRING', mentorshipId: 'pair-bina', status: 'ACTIVE')),
        term(termJson('t-ended', mentorshipId: 'pair-ended', status: 'EXPIRED')),
        term(termJson('t-unpaid', mentorshipId: 'pair-unpaid', status: 'PENDING_PAYMENT')),
      ];
      expect(planMentorshipIds(terms), {'pair-bina', 'pair-ended'});
      final rows = build(
        MentoringSide.mentor,
        sessions: [
          session(rangeSessionJson('s1', at: designDay(15, 18), mentorshipId: 'pair-bina', counterpart: Cast.bina)),
          session(rangeSessionJson('s2', at: designDay(16, 18), mentorshipId: 'pair-unpaid')),
        ],
        sources: SessionSources(terms: terms),
      );
      expect(rows.map((i) => i.paymentWord), ['Plan', 'Free']);
      expect(rows.first.metaLine(designNow), 'Tue · 6:00 PM · 1 hr · Video Call · Plan');
    });

    test('a call: Payment Due while CONFIRMED (its price on the line), Free at ₹0, Paid when paid, and nothing when '
        'its sale is not among the sources', () {
      final due = purchase(
        purchaseJson(
          'p-due',
          side: 'BUYER',
          status: 'CONFIRMED',
          pricePaisa: 99900,
          title: 'Lease Abstract Review',
          mentor: Cast.chetan,
          booking: bookingJson(at: designDay(11, 17), minutes: 30),
          request: sessionRequestJson(scheduledAt: designDay(11, 17), minutes: 30, listPricePaisa: 99900),
        ),
      );
      final trial = purchase(purchaseJson('p-free', side: 'BUYER', pricePaisa: 0));
      final paid = purchase(purchaseJson('p-paid', side: 'BUYER'));
      final rows = build(
        MentoringSide.mentee,
        bookings: [
          booking(rangeBookingJson('b-due', purchaseId: 'p-due', at: designDay(11, 17), side: 'MENTEE', minutes: 30)),
          booking(rangeBookingJson('b-free', purchaseId: 'p-free', at: designDay(12, 17), side: 'MENTEE')),
          booking(rangeBookingJson('b-paid', purchaseId: 'p-paid', at: designDay(13, 17), side: 'MENTEE')),
          booking(rangeBookingJson('b-gone', purchaseId: 'p-gone', at: designDay(14, 17), side: 'MENTEE')),
        ],
        sources: SessionSources(purchases: [due, trial, paid]),
      );
      expect(rows.map((i) => i.payment), [SessionPayment.due, SessionPayment.free, SessionPayment.paid, null]);
      expect(rows[0].statusWord, 'Payment Due');
      expect(rows[0].statusTone, PillTone.amber);
      expect(rows[0].metaLine(designNow), 'Fri · 5:00 PM · 30 min · Video Call · ₹999');
      expect(rows[1].paymentWord, 'Free');
      expect(rows[2].paymentWord, 'Paid');
      expect(rows[2].statusWord, 'Scheduled');
      // A sale the sources do not hold is not guessed as paid (the device check of 8 Dec 2026).
      expect(rows[3].paymentWord, isNull);
      expect(rows[3].metaLine(designNow), 'Mon · 5:00 PM · 45 min · Video Call');
    });
  });

  group('titles, lines and words', () {
    test('a programme session reads its step, counted by position; any other mentoring session its kind', () {
      final programme = term(
        termJson(
          't-vivek',
          mentorshipId: 'pair-vivek',
          steps: [
            stepJson('st3', position: 3, title: 'Cooling Tower Maintenance', sessionId: 's-old'),
            stepJson('st1', position: 1, title: 'Plant Baseline'),
            stepJson('st4', position: 4, title: 'Condenser Water Treatment', sessionId: 's-next'),
            stepJson('st2', position: 2, title: 'Chiller Sequencing'),
            stepJson('st5', position: 5, title: 'Tube Cleaning'),
            stepJson('st6', position: 6, title: 'Annual Review'),
          ],
        ),
      );
      expect(programmeStepTitle('s-next', [programme]), 'Step 4 of 6 · Condenser Water Treatment');
      expect(programmeStepTitle('s-old', [programme]), 'Step 3 of 6 · Cooling Tower Maintenance');
      expect(programmeStepTitle('s-free', [programme]), isNull);
      final rows = build(
        MentoringSide.mentor,
        sessions: [
          session(
            rangeSessionJson('s-next', at: designDay(17, 18, 30), mentorshipId: 'pair-vivek', counterpart: Cast.vivek),
          ),
          session(rangeSessionJson('s-free', at: designDay(7, 18))),
        ],
        sources: SessionSources(terms: [programme]),
      );
      expect(rows.map((i) => i.title), ['Mentoring Session', 'Step 4 of 6 · Condenser Water Treatment']);
    });

    test('the meta line names the year only for another year; the person line is "Name · Role"', () {
      final rows = build(
        MentoringSide.mentee,
        sessions: [
          session(
            rangeSessionJson(
              'jan',
              at: DateTime(2027, 1, 4, 19, 30),
              side: 'MENTEE',
              status: 'REQUESTED',
              awaiting: 'MENTOR',
              counterpart: Cast.chetan,
            ),
          ),
          session(rangeSessionJson('dec', at: designDay(7, 19, 30), side: 'MENTEE', counterpart: Cast.chetan)),
        ],
      );
      expect(rows[0].metaLine(designNow), 'Mon · 7:30 PM · 1 hr · Video Call · Free');
      expect(rows[1].metaLine(designNow), 'Mon · 4 Jan 2027 · 7:30 PM · 1 hr · Video Call · Free');
      expect(rows[1].statusWord, 'Awaiting Mentor');
      expect(rows[0].personLine, 'Chetan CompanyAdmin · Director, Portfolio Operations');
      expect(rows[0].kindLabel, 'Mentoring');
    });

    test('a held session with no notes needs notes; one with notes does not', () {
      final rows = build(
        MentoringSide.mentor,
        period: SessionPeriod.past60,
        sessions: [
          session(rangeSessionJson('bare', at: designDay(3, 18), status: 'COMPLETED', notes: '  ')),
          session(
            rangeSessionJson('noted', at: designDay(2, 18), status: 'COMPLETED', notes: 'Agreed the audit plan.'),
          ),
          session(rangeSessionJson('off', at: designDay(1, 18), status: 'CANCELLED')),
        ],
      );
      expect(rows.map((i) => (i.id, i.needsNotes)), [
        ('session-bare', true),
        ('session-noted', false),
        ('session-off', false),
      ]);
    });

    test('a row has ended once its hour is over', () {
      final rows = build(
        MentoringSide.mentor,
        sessions: [
          session(rangeSessionJson('early', at: designDay(7, 9, 30))),
          session(rangeSessionJson('now', at: designDay(7, 10))),
        ],
      );
      expect(rows.map((i) => i.ended(designNow)), [true, false]);
    });
  });

  group('order, buckets and periods', () {
    test('oldest first for Upcoming and newest first for Past, ties by id', () {
      final sessions = [
        session(rangeSessionJson('b', at: designDay(9, 9))),
        session(rangeSessionJson('a', at: designDay(9, 9))),
        session(rangeSessionJson('c', at: designDay(8, 9))),
        session(rangeSessionJson('p1', at: designDay(3, 9))),
        session(rangeSessionJson('p2', at: designDay(5, 9))),
      ];
      expect(build(MentoringSide.mentor, sessions: sessions).map((i) => i.id), ['session-c', 'session-a', 'session-b']);
      expect(build(MentoringSide.mentor, sessions: sessions, period: SessionPeriod.past60).map((i) => i.id), [
        'session-p2',
        'session-p1',
      ]);
    });

    test('Today, the next seven days (Tue 8 to Mon 14) and later (from Tue 15)', () {
      expect(upcomingBucketOf(designDay(7, 0, 30), designNow), UpcomingBucket.today);
      expect(upcomingBucketOf(designDay(7, 23), designNow), UpcomingBucket.today);
      expect(upcomingBucketOf(designDay(8, 9), designNow), UpcomingBucket.nextSevenDays);
      expect(upcomingBucketOf(designDay(14, 23, 30), designNow), UpcomingBucket.nextSevenDays);
      expect(upcomingBucketOf(designDay(15, 0, 30), designNow), UpcomingBucket.later);
      expect(upcomingBucketOf(DateTime(2027, 1, 4, 19, 30), designNow), UpcomingBucket.later);
    });

    test('periodRange: Upcoming, the last 60 days and a month, never past now', () {
      final up = periodRange(SessionPeriod.upcoming, now: designNow);
      expect((up.from, up.to, up.newestFirst), (DateTime(2026, 12, 7), DateTime(2027, 2, 5), false));
      final past = periodRange(SessionPeriod.past60, now: designNow);
      expect((past.from, past.to, past.newestFirst), (DateTime(2026, 10, 8), designNow, true));
      final november = periodRange(SessionPeriod.month, now: designNow, month: DateTime(2026, 11, 20));
      expect((november.from, november.to, november.newestFirst), (DateTime(2026, 11), DateTime(2026, 12), true));
      final december = periodRange(SessionPeriod.month, now: designNow, month: DateTime(2026, 12));
      expect((december.from, december.to), (DateTime(2026, 12), designNow));
      final thisMonth = periodRange(SessionPeriod.month, now: designNow);
      expect(thisMonth.from, DateTime(2026, 12));
      expect(sessionPeriodDays, 60);
    });
  });
}
