import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/features/mentor_desk/mentor_desk_models.dart';
import 'package:icr_mobile/features/mentor_desk/mentor_desk_repository.dart';
import 'package:icr_mobile/features/mentorship_my/mentor_side/mentor_asks.dart';
import 'package:icr_mobile/features/mentorship_my/mentor_side/mentor_mentees_tab.dart';
import 'package:icr_mobile/features/mentorship_my/mentoring_models.dart';
import 'package:icr_mobile/features/mentorship_my/sessions/session_items.dart';
import 'package:icr_mobile/features/mentorship_my/sessions/sides.dart';
import 'package:icr_mobile/features/mentorship_my/widgets/kit.dart' show PillTone;
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'helpers/mentor_side_world.dart';

/// What waits on the mentor and where a named record lives (contract §3.2, §3.6), and the mentees' rows (§3.3): pure,
/// over the design's world (SCR §02 to §06) and a few rows of its own.
void main() {
  useDesignClock();
  final desk = MentorDeskRepository(api: FakeApi({}).client());
  final repo = desk.mentoring;

  SoldRow sold(Map<String, Object?> json) => desk.soldFrom(json);
  MentoringRequest request(Map<String, Object?> json) => repo.requestFrom(json);
  PlanTerm term(Map<String, Object?> json) => repo.planTermFrom(json);
  GroupSession hostedGroup(Map<String, Object?> json) => repo.groupFrom(json);
  Pairing pairing(Map<String, Object?> json) => repo.pairingFrom(json);

  MentorRequestsModel build({
    List<Map<String, Object?>> incoming = const [],
    List<Map<String, Object?>> sales = const [],
    List<Map<String, Object?>> terms = const [],
    List<Map<String, Object?>> hosted = const [],
    DateTime? now,
    String? viewerId,
  }) => buildMentorRequests(
    incoming: [for (final r in incoming) request(r)],
    sold: [for (final s in sales) sold(s)],
    terms: [for (final t in terms) term(t)],
    hosted: [for (final g in hosted) hostedGroup(g)],
    now: now ?? designNow,
    viewerId: viewerId,
  );

  MentorEngagementsSnapshot snapshotOf(MentorWorld w, {List<Map<String, Object?>> extraSales = const []}) =>
      MentorEngagementsSnapshot(
        incoming: [for (final r in w.incoming) request(r)],
        sold: [
          for (final s in [...w.sold, ...extraSales]) sold(s),
        ],
        terms: [for (final t in w.terms) term(t)],
        hosted: [for (final g in w.hosted) hostedGroup(g)],
        roster: [for (final p in w.roster) pairing(p)],
        pairings: [for (final p in w.pairings) pairing(p)],
        now: designNow,
        viewerId: Cast.aarav.id,
      );

  group('Requests in the design world', () {
    test('three things wait (the badge), two wait on others, three were answered', () {
      final w = MentorWorld();
      final m = build(incoming: w.incoming, sales: w.sold, terms: w.terms, hosted: w.hosted);
      expect(m.count, 3);
      expect(m.actionNeeded.map((a) => a.key), ['move:p-roster', 'sreq:p-lease', 'preq:req-pooja']);
      expect(m.actionNeeded.map((a) => a.kindLabel), ['Move Requested', 'Session Request', 'Mentoring Request']);
      expect(m.actionNeeded.map((a) => a.person?.name), [
        'Hema HiringManager',
        'Bina BranchAdmin',
        'Pooja Professional',
      ]);
      expect(m.awaiting.map((w) => w.key), ['held:p-chiller', 'unpaid:t-fasttrack']);
      expect(m.awaiting.map((w) => w.kindLabel), ['Session Request', 'Programme Request']);
      expect(m.awaiting.map((w) => w.pillLabel), ['Awaiting Answer', 'Payment Due']);
      expect(m.recentlyAnswered.map((r) => r.id), ['req-chetan', 'req-hema', 'req-rahul']);
    });
  });

  group('each kind, from its own source and from no other', () {
    test('a request to be mentored: pending only, its expiry the clock', () {
      final m = build(
        incoming: [
          incomingRequestJson('r-1', expiresAt: designDay(26, 10)),
          incomingRequestJson('r-2', status: 'ACCEPTED', mentee: Cast.rahul),
          incomingRequestJson('r-3', status: 'EXPIRED', mentee: Cast.hema),
        ],
      );
      expect(m.actionNeeded.single.kind, MentorAskKind.mentoringRequest);
      expect(m.actionNeeded.single.key, 'preq:r-1');
      expect(m.actionNeeded.single.recordId, 'r-1');
      expect(m.actionNeeded.single.deadline?.toLocal(), designDay(26, 10));
      expect(m.awaiting, isEmpty);
    });

    test('a 1:1 asked for: seven days from the ask, or from the time the mentee sent back', () {
      final m = build(
        sales: [
          purchaseJson('s-1', status: 'REQUESTED', createdAt: designDay(6, 13), request: sessionRequestJson()),
          purchaseJson(
            's-2',
            status: 'REQUESTED',
            buyer: Cast.rahul,
            createdAt: designDay(1, 13),
            request: sessionRequestJson(timeDeclinedAt: designDay(5, 10), timeDeclineNote: 'Evenings suit me better.'),
          ),
          // Not a 1:1, and a request already answered: neither waits on the mentor.
          purchaseJson('s-3', type: 'RESOURCE', status: 'REQUESTED', request: sessionRequestJson()),
          purchaseJson('s-4', status: 'DECLINED', request: sessionRequestJson()),
        ],
      );
      expect(m.actionNeeded.map((a) => a.key), ['sreq:s-2', 'sreq:s-1']);
      expect(m.actionNeeded.first.deadline?.toLocal(), designDay(12, 10));
      expect(m.actionNeeded.last.deadline?.toLocal(), designDay(13, 13));
      expect(m.actionNeeded.every((a) => a.kind == MentorAskKind.sessionRequest), isTrue);
    });

    test('a programme or plan request: twenty-one days from the ask; an active term is not one', () {
      final m = build(
        terms: [
          termJson('t-1', status: 'PENDING_MENTOR', createdAt: designDay(1, 10)),
          termJson(
            't-2',
            status: 'PENDING_MENTOR',
            kind: 'RECURRING',
            counterpart: Cast.bina,
            createdAt: designDay(2, 10),
          ),
          termJson('t-3', counterpart: Cast.rahul),
        ],
      );
      expect(m.actionNeeded.map((a) => a.key), ['req:t-1', 'req:t-2']);
      expect(m.actionNeeded.first.deadline?.toLocal(), designDay(22, 10));
      expect(m.actionNeeded.map((a) => a.kindLabel), ['Programme Request', 'Plan Request']);
    });

    test('a move the mentee asked for, while the call is ahead; the mentor\'s own is a wait', () {
      final m = build(
        sales: [
          purchaseJson(
            'p-1',
            booking: bookingJson(at: designDay(9, 16), proposedAt: designDay(11, 17), proposedBy: 'BUYER'),
          ),
          purchaseJson(
            'p-2',
            buyer: Cast.rahul,
            booking: bookingJson(at: designDay(10, 16), proposedAt: designDay(12, 17), proposedBy: 'MENTOR'),
          ),
          // Asked to move a call that is over: it is a call to close.
          purchaseJson(
            'p-3',
            buyer: Cast.hema,
            booking: bookingJson(at: designDay(7, 9), proposedAt: designDay(14, 9), proposedBy: 'BUYER'),
          ),
        ],
      );
      expect(m.actionNeeded.map((a) => a.key), ['call:p-3', 'move:p-1']);
      expect(m.actionNeeded.last.deadline?.toLocal(), designDay(9, 16));
      expect(m.awaiting.single.key, 'offer:p-2');
    });

    test('a problem reported and not resolved: urgent, with no clock', () {
      final m = build(
        sales: [
          {...purchaseJson('p-1', issueNote: 'The link did not work.', issueReportedAt: designDay(6, 10))},
          {
            ...purchaseJson('p-2', buyer: Cast.rahul, issueNote: 'Late start.', issueReportedAt: designDay(5, 10)),
            'issueResolvedAt': iso(designDay(6, 10)),
          },
        ],
      );
      final a = m.actionNeeded.single;
      expect(a.kind, MentorAskKind.problemReported);
      expect(a.key, 'issue:p-1');
      expect(a.urgent, isTrue);
      expect(a.deadline, isNull);
    });

    test('a call whose end has passed: settles six hours after it', () {
      final m = build(
        sales: [
          purchaseJson('p-1', booking: bookingJson(at: designDay(7, 9), minutes: 45)),
          purchaseJson(
            'p-2',
            buyer: Cast.rahul,
            booking: bookingJson(at: designDay(7, 10), minutes: 60),
          ),
          purchaseJson(
            'p-3',
            buyer: Cast.hema,
            booking: bookingJson(at: designDay(6, 9), status: 'COMPLETED'),
          ),
        ],
      );
      final a = m.actionNeeded.single;
      expect(a.key, 'call:p-1');
      expect(a.deadline?.toLocal(), designDay(7, 15, 45));
    });

    test('a paid group date over with its attendance not recorded; not a free one, a recorded day or a cancelled '
        'series', () {
      List<Map<String, Object?>> days({String first = 'SCHEDULED'}) => [
        occurrenceJson('o1', seq: 1, at: designDay(5, 10), status: first),
        occurrenceJson('o2', seq: 2, at: designDay(12, 10)),
      ];
      final m = build(
        hosted: [
          hostedGroupJson('g-1', pricePaisa: 49900, occurrences: days()),
          hostedGroupJson('g-free', occurrences: days()),
          hostedGroupJson('g-recorded', pricePaisa: 49900, occurrences: days(first: 'COMPLETED')),
          hostedGroupJson('g-cancelled', status: 'CANCELLED', pricePaisa: 49900, occurrences: days()),
        ],
      );
      final a = m.actionNeeded.single;
      expect(a.kind, MentorAskKind.attendanceToRecord);
      expect(a.key, 'grp:g-1');
      expect(a.recordId, 'g-1');
      expect(a.person, isNull);
      expect(a.deadline?.toLocal(), designDay(5, 18));
    });

    test('a missed session reported against the mentor: urgent, answered within 48 hours', () {
      final m = build(
        sales: [
          purchaseJson(
            'p-1',
            booking: bookingJson(
              at: designDay(6, 17),
              status: 'NO_SHOW',
              noShowBy: 'MENTOR',
              noShowReportedById: Cast.vivek.id,
              noShowNote: 'I waited 20 minutes.',
              noShowReportedAt: designDay(6, 18),
            ),
          ),
        ],
        viewerId: Cast.aarav.id,
      );
      final a = m.actionNeeded.single;
      expect(a.kind, MentorAskKind.missedSessionReported);
      expect(a.key, 'noshow:p-1');
      expect(a.urgent, isTrue);
      expect(a.deadline?.toLocal(), designDay(8, 18));
    });
  });

  test('urgent first, then the soonest deadline, then those without one', () {
    final m = build(
      incoming: [incomingRequestJson('r-late', expiresAt: designDay(26, 10))],
      sales: [
        purchaseJson('p-req', status: 'REQUESTED', createdAt: designDay(6, 13), request: sessionRequestJson()),
        purchaseJson(
          'p-move',
          buyer: Cast.hema,
          booking: bookingJson(at: designDay(9, 16), proposedAt: designDay(11, 17), proposedBy: 'BUYER'),
        ),
        {
          ...purchaseJson('p-issue', buyer: Cast.rahul, issueReportedAt: designDay(6, 10)),
          'issueNote': 'The recording is missing.',
        },
        purchaseJson(
          'p-noshow',
          buyer: Cast.chetan,
          booking: bookingJson(
            at: designDay(6, 17),
            status: 'NO_SHOW',
            noShowBy: 'MENTOR',
            noShowReportedAt: designDay(6, 18),
          ),
        ),
      ],
      hosted: [
        // A date over with no clock drawn, ordered by its own: the end of its day and six hours.
        hostedGroupJson(
          'g-1',
          pricePaisa: 49900,
          occurrences: [occurrenceJson('o1', seq: 1, at: designDay(7, 6), minutes: 60)],
        ),
      ],
    );
    expect(m.actionNeeded.map((a) => a.key), [
      'noshow:p-noshow', // urgent, with a clock
      'issue:p-issue', // urgent, none
      'grp:g-1', // 7 Dec 1:00 PM
      'move:p-move', // 9 Dec 4:00 PM
      'sreq:p-req', // 13 Dec
      'preq:r-late', // 26 Dec
    ]);
  });

  test('the deadline words, each as the row\'s last fact; none where the design draws none', () {
    final m = build(
      incoming: [incomingRequestJson('r-1', expiresAt: designDay(26, 10))],
      sales: [
        purchaseJson('p-req', status: 'REQUESTED', createdAt: designDay(6, 13), request: sessionRequestJson()),
        purchaseJson(
          'p-call',
          buyer: Cast.rahul,
          booking: bookingJson(at: designDay(7, 9), minutes: 45),
        ),
        purchaseJson(
          'p-noshow',
          buyer: Cast.hema,
          booking: bookingJson(
            at: designDay(6, 17),
            status: 'NO_SHOW',
            noShowBy: 'MENTOR',
            noShowReportedAt: designDay(6, 18),
          ),
        ),
        purchaseJson(
          'p-move',
          buyer: Cast.chetan,
          booking: bookingJson(at: designDay(9, 16), proposedAt: designDay(11, 17), proposedBy: 'BUYER'),
        ),
      ],
      terms: [termJson('t-1', status: 'PENDING_MENTOR', createdAt: DateTime(2026, 12, 14, 10))],
    );
    String? line(String key) => m.actionNeeded.firstWhere((a) => a.key == key).deadlineLine(designNow);
    expect(line('preq:r-1'), 'Expires Sat 26 Dec if not answered');
    expect(line('sreq:p-req'), 'Expires Sun 13 Dec if not answered');
    expect(line('call:p-call'), 'Settles Mon 7 Dec, 3:45 PM');
    expect(line('noshow:p-noshow'), 'Answer by Tue 8 Dec, 6:00 PM');
    expect(line('move:p-move'), isNull);
    // A day in another year carries it.
    expect(line('req:t-1'), 'Expires Mon 4 Jan 2027 if not answered');
  });

  group('Awaiting Their Reply', () {
    test('a time set, a new time offered, a held call unpaid and an accepted programme unpaid, soonest first', () {
      final m = build(
        sales: [
          purchaseJson(
            'p-held',
            status: 'ACCEPTED',
            request: sessionRequestJson(scheduledAt: designDay(10, 19), payBy: designDay(9, 9)),
          ),
          purchaseJson(
            'p-paying',
            status: 'PENDING_PAYMENT',
            buyer: Cast.rahul,
            request: sessionRequestJson(scheduledAt: designDay(12, 19), payBy: designDay(11, 9)),
          ),
          purchaseJson(
            'p-offer',
            buyer: Cast.hema,
            booking: bookingJson(at: designDay(8, 16), proposedAt: designDay(14, 16), proposedBy: 'MENTOR'),
          ),
          purchaseJson(
            'p-due',
            status: 'CONFIRMED',
            buyer: Cast.chetan,
            booking: bookingJson(at: designDay(4, 17), status: 'COMPLETED'),
          ),
          // Booked with the payment due, not held yet: on Upcoming, not a wait.
          purchaseJson(
            'p-booked-unpaid',
            status: 'CONFIRMED',
            buyer: Cast.pooja,
            booking: bookingJson(at: designDay(11, 17)),
          ),
        ],
        terms: [
          termJson('t-unpaid', status: 'PENDING_PAYMENT', counterpart: Cast.rahul, decidedAt: designDay(4, 11)),
          termJson(
            't-plan',
            status: 'PENDING_PAYMENT',
            kind: 'RECURRING',
            counterpart: Cast.bina,
            createdAt: designDay(6, 11),
          ),
        ],
      );
      expect(m.actionNeeded, isEmpty);
      expect(m.awaiting.map((w) => w.key), [
        'due:p-due', // held 4 Dec
        'offer:p-offer', // booked 8 Dec
        'held:p-held', // answer by 9 Dec
        'held:p-paying', // pay by 11 Dec, 9 AM
        'unpaid:t-unpaid', // 4 Dec + 7 days, 11 AM
        'unpaid:t-plan', // 6 Dec + 7 days
      ]);
      MentorWait wait(String key) => m.awaiting.firstWhere((w) => w.key == key);
      expect(wait('held:p-held').kind, MentorWaitKind.heldTime);
      expect(wait('held:p-held').pillLabel, 'Awaiting Answer');
      expect(wait('held:p-held').deadlineLine(designNow), 'They answer by Wed 9 Dec, 9:00 AM');
      expect(wait('held:p-paying').pillLabel, 'Payment Pending');
      expect(wait('held:p-paying').deadlineLine(designNow), 'They pay by Fri 11 Dec, 9:00 AM');
      expect(wait('offer:p-offer').kind, MentorWaitKind.movedByMe);
      expect(wait('offer:p-offer').pillLabel, 'New Time Requested');
      expect(wait('offer:p-offer').pillTone, PillTone.grey);
      expect(wait('offer:p-offer').deadlineLine(designNow), isNull);
      expect(wait('due:p-due').kind, MentorWaitKind.paymentDue);
      expect(wait('due:p-due').pillLabel, 'Payment Due');
      expect(wait('due:p-due').pillTone, PillTone.amber);
      expect(wait('unpaid:t-unpaid').at.toLocal(), designDay(11, 11));
      expect(wait('unpaid:t-unpaid').deadlineLine(designNow), 'Expires if not paid by Fri 11 Dec');
      expect(wait('unpaid:t-unpaid').kindLabel, 'Programme Request');
      expect(wait('unpaid:t-plan').kindLabel, 'Plan Request');
      expect(wait('unpaid:t-plan').at.toLocal(), designDay(13, 11));
    });
  });

  test('the last five answered requests to be mentored, newest first', () {
    final m = build(
      incoming: [
        for (var i = 1; i <= 7; i++)
          incomingRequestJson(
            'r-$i',
            status: i.isEven ? 'DECLINED' : 'ACCEPTED',
            createdAt: DateTime(2026, 11, i, 9),
            respondedAt: DateTime(2026, 11, i, 12),
          ),
        incomingRequestJson('r-pending'),
      ],
    );
    expect(m.recentlyAnswered.map((r) => r.id), ['r-7', 'r-6', 'r-5', 'r-4', 'r-3']);
    expect(m.count, 1);
  });

  group('a missed session is the mentor\'s to answer only when it is against them', () {
    PurchaseBooking booking({
      String status = 'NO_SHOW',
      String? by = 'MENTOR',
      String? reporter,
      DateTime? reportedAt,
      DateTime? objectedAt,
      DateTime? resolvedAt,
    }) => sold(
      purchaseJson(
        'p',
        booking: bookingJson(
          at: designDay(6, 17),
          status: status,
          noShowBy: by,
          noShowReportedById: reporter,
          noShowReportedAt: reportedAt ?? designDay(6, 18),
          noShowObjectedAt: objectedAt,
          noShowResolvedAt: resolvedAt,
        ),
      ),
    ).purchase.booking!;

    bool answerable(PurchaseBooking b, {DateTime? now}) =>
        canAnswerNoShow(b, viewerId: Cast.aarav.id, now: now ?? designNow);

    test('said of the mentor', () => expect(answerable(booking()), isTrue));
    test('said of the mentee', () => expect(answerable(booking(by: 'MENTEE')), isFalse));
    test('both missed it, reported by the other person', () {
      expect(answerable(booking(by: 'BOTH', reporter: Cast.vivek.id)), isTrue);
    });
    test('both missed it, reported by the mentor', () {
      expect(answerable(booking(by: 'BOTH', reporter: Cast.aarav.id)), isFalse);
    });
    test('48 hours after the report, and no longer', () {
      expect(answerable(booking(), now: designDay(8, 18)), isTrue);
      expect(answerable(booking(), now: designDay(8, 18, 1)), isFalse);
    });
    test('answered already, or settled by ICR', () {
      expect(answerable(booking(objectedAt: designDay(7, 9))), isFalse);
      expect(answerable(booking(resolvedAt: designDay(7, 9))), isFalse);
    });
    test('a booking not marked missed', () => expect(answerable(booking(status: 'SCHEDULED')), isFalse));
  });

  group('where a named record lives (mentorTabFor)', () {
    final world = MentorWorld();
    final s = snapshotOf(
      world,
      extraSales: [
        purchaseJson(
          'p-booked',
          buyer: Cast.rahul,
          booking: bookingJson(at: designDay(10, 16)),
        ),
        purchaseJson('p-resource', type: 'RESOURCE', buyer: Cast.rahul),
      ],
    );

    void at(String id, MentorTab tab, {MentorFold? fold, bool found = true}) {
      final f = mentorFocusOf(id, s);
      expect(f.tab, tab, reason: id);
      expect(f.fold, fold, reason: id);
      expect(f.found, found, reason: id);
      expect(mentorTabFor(id, s), tab, reason: id);
    }

    test('a request to be mentored: pending on Requests, answered with Earlier opened', () {
      at('req-pooja', MentorTab.requests);
      at('req-hema', MentorTab.requests, fold: MentorFold.recentlyAnswered);
    });

    test('a sale in Action Needed or Awaiting Their Reply, by its id or an ask\'s own key', () {
      at('p-roster', MentorTab.requests);
      at('move:p-roster', MentorTab.requests);
      at('p-lease', MentorTab.requests);
      at('p-chiller', MentorTab.requests);
    });

    test('a booked call is on Upcoming', () => at('p-booked', MentorTab.upcoming));

    test('a term: asked for or unpaid on Requests, running on Mentees, ended under Finished', () {
      final pending = snapshotOf(MentorWorld()..terms.add(termJson('t-new', status: 'PENDING_MENTOR')));
      expect(mentorFocusOf('t-new', pending).tab, MentorTab.requests);
      at('t-fasttrack', MentorTab.requests);
      at('t-bina', MentorTab.mentees);
      at('t-chetan', MentorTab.mentees, fold: MentorFold.finished);
    });

    test('a pairing: live on Mentees, finished under Finished; one where the member is the mentee is not here', () {
      at('pair-rahul', MentorTab.mentees);
      at('pair-chetan-free', MentorTab.mentees, fold: MentorFold.finished);
      at('pair-aarav-own', MentorTab.requests, found: false);
    });

    test('a hosted group session: on Requests while its attendance waits, else on Upcoming', () {
      at('g-energy', MentorTab.upcoming);
      final w = MentorWorld()
        ..hosted = [
          hostedGroupJson(
            'g-energy',
            pricePaisa: 49900,
            occurrences: [
              occurrenceJson('o1', seq: 1, at: designDay(5, 10)),
              occurrenceJson('o2', seq: 2, at: designDay(12, 10)),
            ],
          ),
        ];
      expect(mentorFocusOf('g-energy', snapshotOf(w)).tab, MentorTab.requests);
    });

    test('anything else is not found, on the default tab: Requests while something waits, else Mentees', () {
      at('p-scorecard', MentorTab.requests, found: false);
      at('p-resource', MentorTab.requests, found: false);
      final quiet = MentorWorld()
        ..incoming = []
        ..sold = []
        ..terms = [];
      expect(mentorFocusOf('p-scorecard', snapshotOf(quiet)).tab, MentorTab.mentees);
      expect(defaultMentorTab(snapshotOf(quiet).requests), MentorTab.mentees);
    });

    test('a closed sale is one Past Engagements lists; a request turned down before payment is not', () {
      expect(isClosedSale(repo.purchaseFrom(world.closed.first)), isTrue);
      expect(isClosedSale(repo.purchaseFrom(world.sold.first)), isFalse);
      expect(
        isClosedSale(repo.purchaseFrom(purchaseJson('p-declined', status: 'DECLINED', request: sessionRequestJson()))),
        isFalse,
      );
    });
  });

  group('the mentees\' rows', () {
    final w = MentorWorld();
    final sources = SessionSources(
      purchases: [for (final p in w.sold) repo.purchaseFrom(p)],
      terms: [for (final t in w.terms) term(t)],
      groups: [for (final g in w.hosted) hostedGroup(g)],
    );
    final range = periodRange(SessionPeriod.upcoming, now: designNow);
    final upcoming = buildSessionItems(
      side: MentoringSide.mentor,
      sessions: [for (final s in w.sessions) repo.sessionFrom(s)],
      bookings: [for (final b in w.bookings) repo.rangeBookingFrom(b)],
      sources: sources,
      from: range.from,
      to: range.to,
      newestFirst: false,
      now: designNow,
    );
    SessionItem? nextOf(String id) => upcoming
        .where((i) => i.mentorshipId == id && (i.state == SessionState.scheduled || i.state == SessionState.inProgress))
        .firstOrNull;
    MenteeRows rows() => buildMenteeRows(
      roster: [for (final p in w.roster) pairing(p)],
      pairings: [for (final p in w.pairings) pairing(p)],
      terms: [for (final t in w.terms) term(t)],
      nextOf: nextOf,
      now: designNow,
    );

    test('the soonest session first, none last; then the finished, most recently ended first', () {
      final r = rows();
      expect(r.live.map((m) => m.person.name), [
        'Rahul Recruiter',
        'Bina BranchAdmin',
        'Vivek Vendor',
        'Hema HiringManager',
      ]);
      expect(r.countLine, '3 Active · 1 Paused');
      expect(r.finished.map((m) => m.pairing.id), ['pair-chetan-free', 'pair-chetan-plan', 'pair-pooja-old']);
      expect(r.finished.every((m) => m.finished), isTrue);
    });

    test('a free mentorship\'s words', () {
      final rahul = rows().live.first;
      expect(rahul.statusLabel, 'Active');
      expect(rahul.statusTone, PillTone.mint);
      expect(rahul.kindLine, 'Free Mentorship · Every Two Weeks · Since 14 Sep');
      expect(rahul.kindIcon, LucideIcons.handshake);
      expect(rahul.allowance, isNull);
      expect(rahul.allowanceText, isNull);
      expect(rahul.nextStep, isNull);
      expect(rahul.nextLine, 'Next: Mon 7 Dec, 6:00 PM (today)');
      expect(rahul.heldLine, '5 sessions held · 5 hr');
    });

    test('an ongoing plan\'s words', () {
      final bina = rows().live[1];
      expect(bina.kindLine, 'Monthly Mentoring Plan · Ongoing Plan · ₹2,500/month');
      expect(bina.kindIcon, LucideIcons.repeat);
      expect(bina.allowance, 2);
      expect(bina.allowanceUsed, 1);
      expect(bina.allowanceText, '1 of 2 sessions left · ends 31 Dec');
      expect(bina.nextStep, isNull);
      expect(bina.nextLine, 'Next: Tue 15 Dec, 6:00 PM (in 8 days)');
      expect(bina.heldLine, isNull, reason: 'a plan says what was held in its allowance');
    });

    test('a programme\'s words: its next step is the first one not yet held', () {
      final vivek = rows().live[2];
      expect(vivek.kindLine, 'Chiller Plant Reliability Programme · Programme · 6 sessions in order');
      expect(vivek.kindIcon, LucideIcons.layers);
      expect(vivek.allowanceText, '3 of 6 sessions left · ends 15 Feb 2027');
      expect(vivek.nextStep, 'Next step: Step 4 of 6 · Condenser Water Treatment');
      expect(vivek.nextLine, 'Next: Thu 17 Dec, 6:30 PM (in 10 days)');
    });

    test('a paused mentorship with no session booked', () {
      final hema = rows().live.last;
      expect(hema.statusLabel, 'Paused');
      expect(hema.statusTone, PillTone.amber);
      expect(hema.kindLine, 'Free Mentorship · Monthly · Since 2 Oct');
      expect(hema.nextLine, isNull);
      expect(hema.heldLine, '2 sessions held · 1 hr 30 min');
    });

    test('a finished row: its pill, its latest term, nothing ahead', () {
      final r = rows();
      final plan = r.finished[1];
      expect(plan.statusLabel, 'Ended');
      expect(plan.statusTone, PillTone.grey);
      expect(plan.term?.id, 't-chetan');
      expect(plan.kindLine, 'Monthly Mentoring Plan · Ongoing Plan · ₹2,500/month');
      expect(plan.nextLine, isNull);
      expect(plan.nextStep, isNull);
      final free = r.finished.first;
      expect(free.statusLabel, 'Completed');
      expect(free.statusTone, PillTone.blue);
      expect(free.heldLine, '6 sessions held · 6 hr');
    });

    test('the edges: none held yet, a longer billing period, no term end, every step held', () {
      final none = MenteeRowData(
        pairing: pairing(pairingJson2('p-new', mentee: Cast.pooja, sessions: 0, minutes: 0)),
        now: designNow,
      );
      expect(none.heldLine, 'No sessions held yet');
      final quarterly = MenteeRowData(
        pairing: pairing(pairingJson2('p-q', mentee: Cast.bina)),
        term: term(
          termJson('t-q', kind: 'RECURRING', title: 'Quarterly Plan', totalPaisa: 600000, billingPeriodMonths: 3),
        ),
        now: designNow,
      );
      expect(quarterly.kindLine, 'Quarterly Plan · Ongoing Plan · ₹6,000/3 months');
      expect(quarterly.allowanceText, '6 of 6 sessions left');
      final done = MenteeRowData(
        pairing: pairing(pairingJson2('p-d', mentee: Cast.vivek)),
        term: term(
          termJson(
            't-d',
            allowance: 1,
            used: 1,
            steps: [stepJson('s1', position: 1, title: 'Walkdown', sessionId: 'x', completedAt: designDay(1, 10))],
          ),
        ),
        now: designNow,
      );
      expect(done.kindLine, 'Chiller Plant Reliability Programme · Programme · 1 session in order');
      expect(done.nextStep, isNull);
      expect(MenteeRows(live: [none]).countLine, '1 Active');
      expect(const MenteeRows().countLine, isNull);
    });
  });

  group('the words a sale and a term share', () {
    test('a sale\'s price: paid, free, or still to pay', () {
      expect(soldPriceWords(repo.purchaseFrom(purchaseJson('p'))), '₹1,499 Paid');
      expect(soldPriceWords(repo.purchaseFrom(purchaseJson('p', pricePaisa: 0))), 'Free');
      expect(
        soldPriceWords(
          repo.purchaseFrom(purchaseJson('p', status: 'CONFIRMED', request: sessionRequestJson(listPricePaisa: 99900))),
        ),
        '₹999',
      );
    });

    test('review B1: a sale a session credit paid reads the price the credit stood in for, never "₹0 Paid"', () {
      Map<String, Object?> credit({Map<String, Object?>? request, int net = 40000}) =>
          purchaseJson('p', pricePaisa: 0, netPaisa: net, request: request);
      final list = sessionRequestJson(listPricePaisa: 50000);
      expect(soldPriceWords(repo.purchaseFrom(credit(request: list))), '₹500 Paid');
      // The sale does not carry the price: paid, with no amount guessed.
      expect(soldPriceWords(repo.purchaseFrom(credit())), 'Paid');
      // A code that took the price to nothing leaves the mentor nothing: free.
      expect(soldPriceWords(repo.purchaseFrom(credit(request: list, net: 0))), 'Free');
    });

    test('a term\'s price: a programme\'s whole, a plan\'s per period', () {
      expect(planPriceWords(term(termJson('t'))), '₹14,999');
      expect(planPriceWords(term(termJson('t', kind: 'RECURRING', totalPaisa: 250000))), '₹2,500/month');
    });
  });
}
