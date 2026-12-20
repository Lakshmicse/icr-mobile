// The rules behind My Mentoring's Overview (`hub/overview_model.dart`): how both sides' "Needs You" rows and diaries
// interleave, the month's totals and the four figures, each as the website's Overview works them out.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/features/mentor_desk/mentor_desk_models.dart' show SoldRow;
import 'package:icr_mobile/features/mentorship_my/hub/overview_mentee_cards.dart' show matchingStrength;
import 'package:icr_mobile/features/mentorship_my/hub/overview_model.dart';
import 'package:icr_mobile/features/mentorship_my/mentee_side/mentee_purchases.dart' show MatchingCriterion;
import 'package:icr_mobile/features/mentorship_my/mentor_side/mentor_asks.dart';
import 'package:icr_mobile/features/mentorship_my/mentoring_models.dart';
import 'package:icr_mobile/features/mentorship_my/my_mentoring_controller.dart' show MentoringSide;

import 'helpers/mentoring_cast.dart';

final _repo = repoOf(FakeApi({}));

/// The JSON as the API's answer arrives: through an encode and a decode, so the parsers see `Map<String, dynamic>`.
Map<String, dynamic> _j(Object json) => jsonDecode(jsonEncode(json)) as Map<String, dynamic>;

PairingSession _session(
  String id, {
  required DateTime at,
  String side = 'MENTOR',
  String status = 'SCHEDULED',
  String mentorshipId = 'pair-1',
  CastMember counterpart = Cast.rahul,
  String? notes,
  int minutes = 60,
  String? link = 'https://meet.google.com/icr-mentoring',
  String? agenda,
}) => _repo.sessionFrom(
  _j(
    rangeSessionJson(
      id,
      at: at,
      side: side,
      status: status,
      mentorshipId: mentorshipId,
      counterpart: counterpart,
      notes: notes,
      minutes: minutes,
      link: link,
      agenda: agenda,
    ),
  ),
);

/// A purchase Pooja made from [mentor].
ServicePurchase _bought(
  String id, {
  String status = 'PAID',
  Map<String, Object?>? booking,
  Map<String, Object?>? request,
  CastMember mentor = Cast.aarav,
}) => _repo.purchaseFrom(
  _j(
    purchaseJson(
      id,
      side: 'BUYER',
      status: status,
      buyer: Cast.pooja,
      mentor: mentor,
      booking: booking,
      request: request,
    ),
  ),
);

/// A sale of Aarav's to Vivek.
SoldRow _sold(String id, {String title = 'Chiller Plant Efficiency Review', String type = 'ONE_ON_ONE'}) => SoldRow(
  purchase: _repo.purchaseFrom(_j(purchaseJson(id, type: type, title: title, status: 'FULFILLED', buyer: Cast.vivek))),
);

PlanTerm _term(
  String id, {
  String status = 'ACTIVE',
  String? mentorshipId = 'pair-1',
  int allowance = 6,
  int used = 2,
  DateTime? end,
}) => _repo.planTermFrom(
  _j(
    termJson(
      id,
      title: 'Vendor Governance Programme',
      status: status,
      mentorshipId: mentorshipId,
      allowance: allowance,
      used: used,
      currentPeriodEnd: end,
      counterpart: Cast.aarav,
    ),
  ),
);

MentoringRequest _request(
  String id, {
  String status = 'PENDING',
  CastMember mentee = Cast.pooja,
  CastMember mentor = Cast.aarav,
  DateTime? createdAt,
}) => _repo.requestFrom(
  _j(incomingRequestJson(id, status: status, mentee: mentee, mentor: mentor, createdAt: createdAt)),
);

/// A pairing of Aarav mentoring Pooja, from Pooja's side unless [side] says otherwise.
Pairing _pairing(String id, {String side = 'MENTEE', String status = 'ACTIVE', int sessions = 3, int minutes = 180}) =>
    _repo.pairingFrom(
      _j(
        pairingJson2(
          id,
          side: side,
          status: status,
          mentor: Cast.aarav,
          mentee: Cast.pooja,
          sessions: sessions,
          minutes: minutes,
        ),
      ),
    );

OverviewNeed _need(
  String key, {
  MentoringSide side = MentoringSide.mentee,
  NeedTone tone = NeedTone.warning,
  DateTime? at,
}) => OverviewNeed(
  key: key,
  side: side,
  tone: tone,
  glyph: NeedGlyph.event,
  title: key,
  action: 'Open',
  target: const TabTarget('work'),
  at: at,
);

List<String> _keys(List<OverviewNeed> rows) => [for (final r in rows) r.key];

void main() {
  useDesignClock();

  group('mergeNeeds', () {
    test('problems first, then the soonest clock (undated last), then the mentor before the mentee', () {
      final rows = mergeNeeds([
        _need('mentor-late', side: MentoringSide.mentor, at: designDay(12, 10)),
        _need('mentor-undated', side: MentoringSide.mentor),
        _need('mentee-soon', at: designDay(8, 9)),
        _need('mentee-problem', tone: NeedTone.error),
        _need('mentee-tie', at: designDay(12, 10)),
        _need('mentee-undated'),
        _need('mentor-problem', side: MentoringSide.mentor, tone: NeedTone.error, at: designDay(20, 9)),
      ]);
      expect(_keys(rows), [
        'mentor-problem',
        'mentee-problem',
        'mentee-soon',
        'mentor-late',
        'mentee-tie',
        'mentor-undated',
        'mentee-undated',
      ]);
    });

    test('rows that tie on everything keep the order their side gave', () {
      final rows = mergeNeeds([_need('a'), _need('b'), _need('c')]);
      expect(_keys(rows), ['a', 'b', 'c']);
    });
  });

  group('mentorNeeds', () {
    final bina = _request('r-bina', mentee: Cast.bina, createdAt: designDay(4, 9));

    test('one row per thing My Mentor Engagements asks, each opening it there, ringed', () {
      final asks = MentorRequestsModel(
        actionNeeded: [
          MentorAsk(
            kind: MentorAskKind.mentoringRequest,
            key: 'preq:r-bina',
            person: bina.mentee,
            deadline: designDay(12, 10),
            request: bina,
          ),
          MentorAsk(
            kind: MentorAskKind.problemReported,
            key: 'issue:p-issue',
            person: _sold('p-issue').purchase.buyer,
            urgent: true,
            sold: _sold('p-issue', title: 'FM Interview Question Bank', type: 'RESOURCE'),
          ),
          MentorAsk(
            kind: MentorAskKind.moveRequested,
            key: 'move:p-move',
            person: _sold('p-move').purchase.buyer,
            sold: _sold('p-move'),
          ),
        ],
      );
      final list = mentorNeeds(asks: asks, window: const [], pendingRequests: 1, loading: false);
      expect(_keys(list.items), ['mentor-preq:r-bina', 'mentor-issue:p-issue', 'mentor-move:p-move']);
      expect([for (final r in list.items) r.tone], [NeedTone.warning, NeedTone.error, NeedTone.primary]);
      expect([for (final r in list.items) r.side], everyElement(MentoringSide.mentor));
      expect([for (final r in list.items) r.title], ['Mentoring Request', 'Problem Reported', 'Move Requested']);
      expect(
        [for (final r in list.items) r.body],
        [
          'Bina BranchAdmin',
          'FM Interview Question Bank · Vivek Vendor',
          'Chiller Plant Efficiency Review · Vivek Vendor',
        ],
      );
      expect([for (final r in list.items) r.action], everyElement('Open'));
      expect(
        [for (final r in list.items) r.target],
        const [
          TabTarget('work', focus: 'r-bina'),
          TabTarget('work', focus: 'p-issue'),
          TabTarget('work', focus: 'p-move'),
        ],
      );
      expect(list.items.first.at, designDay(12, 10));
      expect(list.clear, ['All session notes are up to date']);
    });

    test('one row for the sessions held without notes, opening the latest', () {
      final list = mentorNeeds(
        asks: const MentorRequestsModel(),
        window: [
          _session(
            's-old',
            at: designDay(1, 11),
            status: 'COMPLETED',
            mentorshipId: 'pair-hema',
            counterpart: Cast.hema,
          ),
          _session('s-new', at: designDay(3, 11), status: 'COMPLETED', mentorshipId: 'pair-rahul'),
          _session('s-noted', at: designDay(4, 11), status: 'COMPLETED', notes: 'Covered the SLA draft.'),
          _session('s-mentee', at: designDay(5, 11), status: 'COMPLETED', side: 'MENTEE'),
          _session('s-ahead', at: designDay(9, 11)),
        ],
        pendingRequests: 0,
        loading: false,
      );
      final notes = list.items.single;
      expect(notes.key, 'mentor-notes');
      expect(notes.tone, NeedTone.info);
      expect(notes.title, 'Session Notes Pending (2)');
      expect(notes.body, 'Add notes for your session with Rahul Recruiter on 3 Dec and for 1 other session.');
      expect(notes.action, 'Add Notes');
      expect(notes.target, const SiteTarget('/mentorship/my/pair-rahul'));
      expect(list.clear, ['No pending mentoring requests', 'No items in My Mentor Engagements need your attention']);
    });

    test('nothing waiting says so three times; while reading it says nothing', () {
      expect(
        mentorNeeds(asks: const MentorRequestsModel(), window: const [], pendingRequests: 0, loading: false).clear,
        [
          'No pending mentoring requests',
          'No items in My Mentor Engagements need your attention',
          'All session notes are up to date',
        ],
      );
      final reading = mentorNeeds(asks: null, window: null, pendingRequests: 0, loading: true);
      expect(reading.items, isEmpty);
      expect(reading.clear, isEmpty);
      expect(reading.loading, isTrue);
    });
  });

  group('menteeNeeds', () {
    test(
      'a proposed time, a missed session, a payment, a time set, a programme to pay and sessions about to lapse',
      () {
        final list = menteeNeeds(
          proposed: [
            _session('s-proposed', at: designDay(10, 11), side: 'MENTEE', status: 'REQUESTED', counterpart: Cast.aarav),
          ],
          open: [
            _bought(
              'p-missed',
              booking: bookingJson(
                at: designDay(5, 18),
                status: 'NO_SHOW',
                noShowBy: 'MENTEE',
                noShowReportedById: Cast.aarav.id,
                noShowReportedAt: designDay(6, 9),
              ),
            ),
            _bought(
              'p-pay',
              status: 'CONFIRMED',
              booking: bookingJson(at: designDay(8, 15)),
            ),
            _bought(
              'p-time',
              status: 'ACCEPTED',
              request: sessionRequestJson(scheduledAt: designDay(11, 18)),
            ),
            _bought('p-asked', status: 'REQUESTED', request: sessionRequestJson()),
          ],
          terms: [
            _term('t-pay', status: 'PENDING_PAYMENT', mentorshipId: null),
            _term('t-ending', end: designDay(20, 18)),
            _term('t-later', end: DateTime(2027, 2, 1), mentorshipId: 'pair-2'),
            _term('t-used', used: 6, end: designDay(20, 18), mentorshipId: 'pair-3'),
          ],
          sent: const [],
          now: designNow,
          viewerId: Cast.pooja.id,
        );
        expect(_keys(list.items), [
          'proposed-s-proposed',
          'noshow-p-missed',
          'pay-p-pay',
          'time-p-time',
          'plan-pay-t-pay',
          'plan-ending-t-ending',
        ]);
        expect([for (final r in list.items) r.side], everyElement(MentoringSide.mentee));
        final byKey = {for (final r in list.items) r.key: r};
        expect(byKey['proposed-s-proposed']!.title, 'Aarav Khanna proposed a session');
        expect(byKey['proposed-s-proposed']!.action, 'Review the Time');
        expect(byKey['proposed-s-proposed']!.target, const SiteTarget('/mentorship/my/pair-1?session=s-proposed'));
        expect(byKey['noshow-p-missed']!.tone, NeedTone.error);
        expect(byKey['noshow-p-missed']!.title, 'Aarav Khanna says you missed your session');
        expect(byKey['noshow-p-missed']!.action, 'Answer');
        // A purchase is answered on Mentoring Sessions, its row ringed, in the page already open (OV-2): never a
        // second My Mentoring pushed over it, as the website's `/mentorship/my/sessions/<id>` would be in the app.
        expect(byKey['noshow-p-missed']!.target, const TabTarget('purchases', focus: 'p-missed'));
        expect(byKey['pay-p-pay']!.action, 'Pay Now');
        expect(byKey['pay-p-pay']!.at?.isAtSameMomentAs(designDay(8, 15)), isTrue);
        expect(byKey['pay-p-pay']!.target, const TabTarget('purchases', focus: 'p-pay'));
        expect(byKey['time-p-time']!.title, 'Aarav Khanna proposed a time for your 1:1 session');
        expect(byKey['time-p-time']!.target, const TabTarget('purchases', focus: 'p-time'));
        expect(byKey['plan-pay-t-pay']!.title, 'Aarav Khanna accepted your 1:1 mentoring request');
        expect(byKey['plan-pay-t-pay']!.action, 'Review and Pay');
        expect(byKey['plan-pay-t-pay']!.target, const TabTarget('purchases'));
        expect(byKey['plan-ending-t-ending']!.title, '4 paid sessions left with Aarav Khanna');
        expect(byKey['plan-ending-t-ending']!.body, 'Use them by 20 Dec, or they lapse.');
        expect(byKey['plan-ending-t-ending']!.action, 'Schedule a Session');
        expect(byKey['plan-ending-t-ending']!.target, const SiteTarget('/mentorship/my/pair-1'));
        // Money is owed, so nothing says there is nothing to pay.
        expect(list.clear, isEmpty);
        expect(list.waiting, isNull);
      },
    );

    test('a missed session is the mentee to answer only while it is theirs, unanswered and inside two days', () {
      PurchaseBooking booking({String by = 'MENTEE', String? reporter, DateTime? reportedAt, DateTime? objectedAt}) =>
          _bought(
            'p',
            booking: bookingJson(
              at: designDay(5, 18),
              status: 'NO_SHOW',
              noShowBy: by,
              noShowReportedById: reporter ?? Cast.aarav.id,
              noShowReportedAt: reportedAt ?? designDay(6, 9),
              noShowObjectedAt: objectedAt,
            ),
          ).booking!;
      bool canObject(PurchaseBooking b) => canObjectAsMentee(b, viewerId: Cast.pooja.id, now: designNow);
      expect(canObject(booking()), isTrue);
      expect(canObject(booking(by: 'MENTOR')), isFalse);
      expect(canObject(booking(by: 'BOTH')), isTrue);
      expect(canObject(booking(by: 'BOTH', reporter: Cast.pooja.id)), isFalse);
      expect(canObject(booking(objectedAt: designDay(6, 12))), isFalse);
      expect(canObject(booking(reportedAt: designDay(4, 9))), isFalse);
    });

    test('who the member waits on, and "Nothing to pay" only once purchases and terms are read', () {
      final one = menteeNeeds(
        proposed: const [],
        open: const [],
        terms: const [],
        sent: [
          _request('r-1', mentor: Cast.rahul),
          _request('r-2', status: 'DECLINED'),
        ],
        now: designNow,
      );
      expect(one.items, isEmpty);
      expect(one.waiting, 'Waiting on Rahul Recruiter to answer your request');
      expect(one.clear, ['Nothing to pay']);

      final many = menteeNeeds(
        proposed: null,
        open: null,
        terms: const [],
        sent: [
          _request('r-1', mentor: Cast.rahul),
          _request('r-2', mentor: Cast.chetan),
        ],
        now: designNow,
      );
      expect(many.waiting, 'Waiting on 2 mentors to answer your requests');
      expect(many.clear, isEmpty);
    });
  });

  group('Up Next', () {
    test("both diaries as one, soonest first: a mentor's every session, a mentee's once scheduled, calls ahead", () {
      final sessions = [
        _session('s-mentor-asked', at: designDay(8, 9), status: 'REQUESTED'),
        _session('s-mentee', at: designDay(9, 16), side: 'MENTEE', counterpart: Cast.aarav, agenda: '  SLA review  '),
        _session('s-mentee-asked', at: designDay(8, 12), side: 'MENTEE', status: 'REQUESTED'),
        _session('s-mentor', at: designDay(8, 11), mentorshipId: 'pair-rahul', link: null),
      ];
      final bookings = [
        _repo.rangeBookingFrom(_j(rangeBookingJson('bk-call', purchaseId: 'p-call', at: designDay(10, 17)))),
        _repo.rangeBookingFrom(
          _j(rangeBookingJson('bk-bought', purchaseId: 'p-bought', at: designDay(8, 10), side: 'MENTEE')),
        ),
        _repo.rangeBookingFrom(
          _j(rangeBookingJson('bk-done', purchaseId: 'p-done', at: designDay(6, 10), status: 'COMPLETED')),
        ),
        _repo.rangeBookingFrom(_j(rangeBookingJson('bk-past', purchaseId: 'p-past', at: designDay(7, 9)))),
      ];
      final both = upNextRows(sessions: sessions, bookings: bookings, mentor: true, mentee: true, now: designNow);
      expect(
        [for (final r in both) r.id],
        ['s-mentor-asked', 'paid-bk-bought', 's-mentor', 's-mentee', 'paid-bk-call'],
      );
      final mentee = both.firstWhere((r) => r.id == 's-mentee');
      expect(mentee.side, MentoringSide.mentee);
      expect(mentee.agenda, 'SLA review');
      expect(mentee.paid, isFalse);
      expect(mentee.details, const SiteTarget('/mentorship/my/pair-1'));
      final call = both.firstWhere((r) => r.id == 'paid-bk-call');
      expect(call.paid, isTrue);
      expect(call.title, 'Chiller Plant Efficiency Review');
      expect(call.details, const TabTarget('work', focus: 'p-call'));
      expect(both.firstWhere((r) => r.id == 'paid-bk-bought').details, const TabTarget('purchases', focus: 'p-bought'));
      expect(both.firstWhere((r) => r.id == 's-mentor').meetingLink, isNull);

      final mentorOnly = upNextRows(
        sessions: sessions,
        bookings: bookings,
        mentor: true,
        mentee: false,
        now: designNow,
      );
      expect([for (final r in mentorOnly) r.id], ['s-mentor-asked', 's-mentor', 'paid-bk-call']);
      final menteeOnly = upNextRows(
        sessions: sessions,
        bookings: bookings,
        mentor: false,
        mentee: true,
        now: designNow,
      );
      expect([for (final r in menteeOnly) r.id], ['paid-bk-bought', 's-mentee']);
    });

    test('an entry two lists carry is kept once, from the first', () {
      UpNextEntry row(String id, DateTime at, String mode) =>
          UpNextEntry(id: id, side: MentoringSide.mentor, at: at, durationMin: 60, mode: mode);
      final merged = mergeUpNext([
        [row('a', designDay(9, 10), 'VIDEO'), row('b', designDay(8, 10), 'VIDEO')],
        [row('a', designDay(7, 12), 'PHONE'), row('c', designDay(9, 10), 'VIDEO')],
      ]);
      expect([for (final r in merged) r.id], ['b', 'a', 'c']);
      expect(merged[1].mode, 'VIDEO');
    });

    test('Today, Tomorrow, In N days, by calendar day (a detail line, so in sentence case)', () {
      expect(daysAway(designDay(7, 23), designNow), 'Today');
      expect(daysAway(designDay(8, 0, 5), designNow), 'Tomorrow');
      expect(daysAway(designDay(10, 9), designNow), 'In 3 days');
    });
  });

  group('the month and the figures', () {
    test('sessions held this month by side, and their hours', () {
      final totals = monthTotals([
        _session('a', at: designDay(1, 10), status: 'COMPLETED', minutes: 60),
        _session('b', at: designDay(2, 10), status: 'COMPLETED', minutes: 30),
        _session('c', at: designDay(3, 10), status: 'COMPLETED', side: 'MENTEE', minutes: 45),
        _session('d', at: designDay(9, 10)),
      ]);
      expect(totals.given, (count: 2, minutes: 90));
      expect(totals.received, (count: 1, minutes: 45));
      expect(hoursLabel(45), '45m');
      expect(hoursLabel(360), '6h');
      expect(hoursLabel(330), '5h 30m');
    });

    test('how long ago a request was asked', () {
      expect(agoLabel(designNow.subtract(const Duration(hours: 3)), designNow), 'today');
      expect(agoLabel(designNow.subtract(const Duration(hours: 30)), designNow), 'yesterday');
      expect(agoLabel(designDay(4, 9), designNow), '3 days ago');
      expect(agoLabel(designDay(30, 9, 0, 11), designNow), '1 week ago');
      expect(agoLabel(designDay(20, 9, 0, 11), designNow), '2 weeks ago');
      expect(agoLabel(designDay(1, 9, 0, 10), designNow), '1 Oct');
    });

    final held = [_session('h', at: designDay(3, 11), status: 'COMPLETED', minutes: 90)];

    test('a mentor: active mentees, pending requests, sessions this month, rating', () {
      final k = overviewKpis(
        mentor: true,
        mentee: false,
        figures: MentorFigures(
          menteesActive: 2,
          menteesCompleted: 1,
          requestsPending: 1,
          rating: 4.8,
          ratingCount: 12,
          oldestRequestAt: designDay(4, 9),
        ),
        pairings: const [],
        pendingOutgoing: 0,
        upNext: const [],
        month: held,
        goals: null,
        now: designNow,
      );
      expect(
        [for (final x in k) x.label],
        ['Active Mentees', 'Pending Requests', 'Sessions This Month', 'Average Rating'],
      );
      expect([for (final x in k) x.value], ['2', '1', '1', '4.8']);
      expect(
        [for (final x in k) x.sub],
        ['1 completed', 'Oldest waiting 3 days ago', '1.5 hours of mentoring completed', 'Based on 12 reviews'],
      );
      expect(k[1].warning, isTrue);
      expect(k[3].star, isTrue);
    });

    test('a mentee: active mentors, sessions completed, goals achieved, next session', () {
      final pairings = [_pairing('pair-1')];
      final next = UpNextEntry(
        id: 's',
        side: MentoringSide.mentee,
        at: designDay(9, 16),
        durationMin: 60,
        mode: 'VIDEO',
        counterpart: pairings.first.mentor,
      );
      final k = overviewKpis(
        mentor: false,
        mentee: true,
        figures: null,
        pairings: pairings,
        pendingOutgoing: 2,
        upNext: [next],
        month: null,
        goals: [
          _repo.goalFrom(_j(goalJson2('g1', status: 'ACHIEVED'))),
          _repo.goalFrom(_j(goalJson2('g2'))),
          _repo.goalFrom(_j(goalJson2('g3', mentorshipId: 'pair-other'))),
        ],
        now: designNow,
      );
      expect([for (final x in k) x.label], ['Active Mentors', 'Sessions Completed', 'Goals Achieved', 'Next Session']);
      expect([for (final x in k) x.value], ['1', '3', '1', 'Wed 9']);
      expect(
        [for (final x in k) x.sub],
        ['2 requests pending', '3h with your mentors', '1 in progress', '4:00 PM · with Aarav'],
      );
      expect(k[2].suffix, '/ 2');
      expect(k[2].meter, 50);
      expect(k[3].suffix, 'Dec');
    });

    test('both sides: active mentees and mentors, sessions given and received, the next on either side', () {
      final k = overviewKpis(
        mentor: true,
        mentee: true,
        figures: const MentorFigures(
          menteesActive: 2,
          menteesCompleted: 1,
          requestsPending: 1,
          rating: 4.8,
          ratingCount: 12,
        ),
        pairings: [_pairing('pair-1')],
        pendingOutgoing: 0,
        upNext: const [],
        month: [
          ...held,
          _session('r', at: designDay(2, 11), status: 'COMPLETED', side: 'MENTEE', minutes: 60),
        ],
        goals: const [],
        now: designNow,
      );
      expect([for (final x in k) x.label], ['Active Mentees', 'Active Mentors', 'Sessions This Month', 'Next Session']);
      // A tile with no value reads an em dash, as the website's (T3-15).
      expect([for (final x in k) x.value], ['2', '1', '2', '—']);
      expect(k[1].sub, 'No pending requests');
      expect(k[2].sub, '1h 30m given · 1h received');
      expect(k[3].sub, 'No session booked');
      expect(k[3].warning, isTrue);
    });

    test('a mentor with no ratings yet: Average Rating reads an em dash and carries no star (T3-15)', () {
      final k = overviewKpis(
        mentor: true,
        mentee: false,
        figures: const MentorFigures(
          menteesActive: 2,
          menteesCompleted: 1,
          requestsPending: 0,
          rating: 0.0,
          ratingCount: 0,
        ),
        pairings: const [],
        pendingOutgoing: 0,
        upNext: const [],
        month: held,
        goals: null,
        now: designNow,
      );
      expect(k[3].label, 'Average Rating');
      expect(k[3].value, '—');
      expect(k[3].star, isFalse);
      expect(k[3].sub, 'No ratings yet');
    });

    test('a mentee whose goals have not loaded: Goals Achieved reads an em dash (T3-15)', () {
      final k = overviewKpis(
        mentor: false,
        mentee: true,
        figures: null,
        pairings: [_pairing('pair-1')],
        pendingOutgoing: 0,
        upNext: const [],
        month: null,
        goals: null,
        now: designNow,
      );
      expect(k[2].label, 'Goals Achieved');
      expect(k[2].value, '—');
    });
  });

  group('helpers', () {
    test('requests waiting on someone else: free ones pending, 1:1s asked for and not booked', () {
      final count = pendingOutgoingOf(
        [_request('r-1'), _request('r-2', status: 'ACCEPTED')],
        [
          _bought('p-asked', status: 'REQUESTED', request: sessionRequestJson()),
          _bought(
            'p-held',
            status: 'ACCEPTED',
            request: sessionRequestJson(scheduledAt: designDay(11, 18)),
          ),
          _bought(
            'p-booked',
            request: sessionRequestJson(scheduledAt: designDay(9, 18)),
            booking: bookingJson(at: designDay(9, 18)),
          ),
          _bought('p-declined', status: 'DECLINED', request: sessionRequestJson()),
        ],
      );
      expect(count, 3);
      expect(pendingOutgoingOf(null, null), 0);
    });

    test('the pairings that make the member a mentee', () {
      final rows = menteePairings([
        _pairing('mine'),
        _pairing('paused', status: 'PAUSED'),
        _pairing('over', status: 'COMPLETED'),
        _pairing('theirs', side: 'MENTOR'),
      ]);
      expect([for (final p in rows) p.id], ['mine', 'paused']);
    });

    test("a pairing's term: the active one, else one still open, else none", () {
      final terms = [
        _term('t-pending', status: 'PENDING_PAYMENT'),
        _term('t-active'),
        _term('t-old', status: 'EXPIRED', mentorshipId: 'pair-2'),
      ];
      expect(termOf('pair-1', terms)?.id, 't-active');
      expect(termOf('pair-1', [terms.first])?.id, 't-pending');
      expect(termOf('pair-2', terms), isNull);
      expect(termOf('pair-1', null), isNull);
    });

    test('the matching strength is the share of the six signals filled in', () {
      List<MatchingCriterion> met(int n) => [
        for (var i = 0; i < 6; i++) MatchingCriterion('Signal $i', met: i < n, value: ''),
      ];
      expect(matchingStrength(met(0)), 0);
      expect(matchingStrength(met(3)), 50);
      expect(matchingStrength(met(4)), 67);
      expect(matchingStrength(const []), 0);
    });
  });
}
