import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/features/mentorship_my/loader.dart';
import 'package:icr_mobile/features/mentorship_my/mentoring_models.dart';
import 'package:icr_mobile/features/mentorship_my/sessions/sides.dart';

import 'helpers/mentoring_cast.dart';

/// The reads and writes the two sides add to the repository (contract §2.2): each one's path, query and body, the
/// pages, the new fields, the matching facts and the calendar's month.
void main() {
  useDesignClock();

  group('sessions and calls by period', () {
    test(
      'sessionsBetween reads the window in UTC and keeps the side, whose answer it waits for and the notes',
      () async {
        final api = FakeApi({
          'GET /mentorship/sessions': (_) => [
            rangeSessionJson(
              's1',
              at: designDay(9, 9),
              status: 'REQUESTED',
              side: 'MENTEE',
              awaiting: 'MENTOR',
              counterpart: Cast.chetan,
              notes: 'Bring the lease schedule.',
            ),
          ],
        });
        final from = DateTime(2026, 12, 7);
        final to = DateTime(2027, 2, 5);
        final s = (await repoOf(api).sessionsBetween(from, to)).single;
        expect(api.queryOf('GET /mentorship/sessions'), {'from': iso(from), 'to': iso(to)});
        expect(s.viewerIsMentor, isFalse);
        expect(s.awaiting, 'MENTOR');
        expect(s.status, SessionStatus.requested);
        expect(s.notes, 'Bring the lease schedule.');
        expect(s.counterpart?.name, 'Chetan CompanyAdmin');
      },
    );

    test('bookingsBetween reads the same window and keeps each call\'s sale, side and move', () async {
      final api = FakeApi({
        'GET /mentor-services/bookings/range': (_) => [
          rangeBookingJson(
            'b1',
            purchaseId: 'p-roster',
            at: designDay(9, 16),
            title: '24x7 Shift Roster Review',
            proposedAt: designDay(11, 17),
            counterpart: Cast.hema,
          ),
        ],
      });
      final from = DateTime(2026, 10, 8);
      final b = (await repoOf(api).bookingsBetween(from, designNow)).single;
      expect(api.queryOf('GET /mentor-services/bookings/range'), {'from': iso(from), 'to': iso(designNow)});
      expect(
        (b.id, b.purchaseId, b.title, b.side),
        ('b1', 'p-roster', '24x7 Shift Roster Review', MentoringSide.mentor),
      );
      expect((b.durationMin, b.mode, b.status), (45, 'VIDEO', 'SCHEDULED'));
      expect(b.scheduledAt.isAtSameMomentAs(designDay(9, 16)), isTrue);
      expect(b.proposedAt?.isAtSameMomentAs(designDay(11, 17)), isTrue);
      expect(b.meetingLink, 'https://meet.google.com/icr-call');
      expect(b.counterpart?.name, 'Hema HiringManager');
    });
  });

  group('group sessions', () {
    test('hostedGroupSessions asks for the caller\'s own, a hundred, and leaves drafts out', () async {
      final api = FakeApi({
        'GET /mentorship/group-sessions': (_) => pageOf([
          hostedGroupJson(
            'g-energy',
            occurrences: [
              occurrenceJson('o1', seq: 1, at: designDay(5, 10), status: 'COMPLETED'),
              occurrenceJson('o2', seq: 2, at: designDay(12, 10)),
            ],
          ),
          hostedGroupJson(
            'g-draft',
            status: 'DRAFT',
            occurrences: [occurrenceJson('o3', seq: 1, at: designDay(20, 10))],
          ),
        ]),
      });
      final rows = await repoOf(api).hostedGroupSessions();
      expect(api.queryOf('GET /mentorship/group-sessions'), {'mine': true, 'limit': 100});
      expect(rows.map((g) => g.id), ['g-energy']);
      expect(rows.single.occurrences.map((o) => (o.seq, o.status)), [(1, 'COMPLETED'), (2, 'SCHEDULED')]);
      expect((rows.single.capacity, rows.single.seatsTaken), (20, 14));
    });

    test('registeredGroupSessions asks for the seats the caller holds, past ones included', () async {
      final api = FakeApi({
        'GET /mentorship/group-sessions': (_) => pageOf([
          hostedGroupJson(
            'g-space',
            title: 'Space Utilisation Basics',
            status: 'COMPLETED',
            myStatus: 'ATTENDED',
            occurrences: [occurrenceJson('o1', seq: 1, at: DateTime(2026, 11, 14, 11), status: 'COMPLETED')],
          ),
        ]),
      });
      final rows = await repoOf(api).registeredGroupSessions();
      expect(api.queryOf('GET /mentorship/group-sessions'), {'registered': true, 'limit': 100});
      expect(rows.single.myStatus, 'ATTENDED');
    });
  });

  group('purchases by scope', () {
    test('purchasesPage sends the side, scope, requests filter and page, and reads the page from meta', () async {
      final api = FakeApi({
        'GET /mentor-services/purchases/mine': (_) =>
            pageOf([purchaseJson('p1', status: 'FULFILLED')], page: 2, hasNext: true, total: 45),
      });
      final page = await repoOf(api).purchasesPage(seller: true, scope: 'closed', page: 2);
      expect(api.queryOf('GET /mentor-services/purchases/mine'), {
        'side': 'SELLER',
        'scope': 'closed',
        'page': 2,
        'limit': 20,
      });
      expect(page.items.single.id, 'p1');
      expect(page.hasNext, isTrue);
      expect(page.total, 45);

      await repoOf(api).purchasesPage(seller: false, requests: 'exclude', limit: 10);
      expect(api.queryOf('GET /mentor-services/purchases/mine'), {
        'side': 'BUYER',
        'scope': 'all',
        'requests': 'exclude',
        'page': 1,
        'limit': 10,
      });
    });

    test('purchasesWhere is the first page\'s rows, fifty by default', () async {
      final api = FakeApi({
        'GET /mentor-services/purchases/mine': (_) => pageOf([
          purchaseJson('p1', side: 'BUYER', status: 'REQUESTED', request: sessionRequestJson()),
          purchaseJson(
            'p2',
            side: 'BUYER',
            status: 'ACCEPTED',
            request: sessionRequestJson(scheduledAt: designDay(10, 18)),
          ),
        ]),
      });
      final rows = await repoOf(api).purchasesWhere(seller: false, scope: 'all', requests: 'only');
      expect(rows.map((p) => p.id), ['p1', 'p2']);
      expect(api.queryOf('GET /mentor-services/purchases/mine'), {
        'side': 'BUYER',
        'scope': 'all',
        'requests': 'only',
        'page': 1,
        'limit': 50,
      });
    });
  });

  group('the new fields', () {
    test('a purchase keeps when it was held and refunded, and a missed session reported on its booking', () async {
      final api = FakeApi({
        'GET /mentor-services/purchases/p1': (_) => purchaseJson(
          'p1',
          status: 'REFUNDED',
          fulfilledAt: designDay(20, 18, 0, 11),
          refundedAt: designDay(26, 9, 0, 10),
          booking: bookingJson(
            at: designDay(20, 17, 0, 11),
            status: 'NO_SHOW',
            noShowBy: 'MENTOR',
            noShowReportedById: Cast.hema.id,
            noShowNote: 'The mentor did not join the call.',
            noShowReportedAt: designDay(20, 19, 0, 11),
            noShowObjectedAt: designDay(21, 9, 0, 11),
            noShowResolvedAt: designDay(23, 9, 0, 11),
          ),
        ),
      });
      final p = await repoOf(api).purchase('p1');
      expect(p.fulfilledAt?.isAtSameMomentAs(designDay(20, 18, 0, 11)), isTrue);
      expect(p.refundedAt?.isAtSameMomentAs(designDay(26, 9, 0, 10)), isTrue);
      final b = p.booking!;
      expect(
        (b.noShowBy, b.noShowReportedById, b.noShowNote),
        ('MENTOR', 'u-hema', 'The mentor did not join the call.'),
      );
      expect(b.noShowReportedAt?.isAtSameMomentAs(designDay(20, 19, 0, 11)), isTrue);
      expect(b.noShowObjectedAt?.isAtSameMomentAs(designDay(21, 9, 0, 11)), isTrue);
      expect(b.noShowResolvedAt?.isAtSameMomentAs(designDay(23, 9, 0, 11)), isTrue);
    });

    test(
      'a term keeps when it was decided and each step the session booked against it; a goal when it was met',
      () async {
        final api = FakeApi({
          'GET /mentor-plans/subscriptions/sold': (_) => [
            termJson(
              't1',
              status: 'PENDING_PAYMENT',
              decidedAt: designDay(4, 11, 20),
              currentPeriodEnd: DateTime(2027, 2, 15),
              steps: [
                stepJson('st1', position: 1, title: 'Plant Baseline', sessionId: 's-1', completedAt: designDay(1, 18)),
                stepJson('st2', position: 2, title: 'Chiller Sequencing'),
              ],
            ),
          ],
          'GET /mentorship/goals/mine': (_) => [
            goalJson2('g1', status: 'ACHIEVED', progress: 100, achievedAt: designDay(20, 9, 0, 11)),
          ],
        });
        final t = (await repoOf(api).soldTerms()).single;
        expect(t.decidedAt?.isAtSameMomentAs(designDay(4, 11, 20)), isTrue);
        expect(t.periodEnd?.isAtSameMomentAs(DateTime(2027, 2, 15)), isTrue);
        expect(t.steps.map((s) => (s.sessionId, s.booked, s.done)), [('s-1', true, true), (null, false, false)]);
        final g = (await repoOf(api).goalsAcross()).single;
        expect(g.achievedAt?.isAtSameMomentAs(designDay(20, 9, 0, 11)), isTrue);
      },
    );
  });

  group('writes', () {
    test('objectNoShow sends the mentor\'s account of it', () async {
      final api = FakeApi({
        'POST /mentor-services/purchases/p1/no-show/object': (_) => {'ok': true},
      });
      await repoOf(api).objectNoShow('p1', '  I was on the call; the link was in the booking.  ');
      expect(api.bodyOf('POST /mentor-services/purchases/p1/no-show/object'), {
        'note': 'I was on the call; the link was in the booking.',
      });
    });

    test('refundPlanTerm sends a reason only when there is one', () async {
      final api = FakeApi({
        'POST /mentor-plans/subscriptions/t1/refund': (_) => {'ok': true},
      });
      await repoOf(api).refundPlanTerm('t1', reason: 'The plant shutdown moved every session.');
      expect(api.bodyOf('POST /mentor-plans/subscriptions/t1/refund'), {
        'reason': 'The plant shutdown moved every session.',
      });
      await repoOf(api).refundPlanTerm('t1', reason: '  ');
      expect(api.bodyOf('POST /mentor-plans/subscriptions/t1/refund'), <String, dynamic>{});
    });
  });

  group('the mentee\'s suggestions and matching facts', () {
    test('recommendedMentors reads each mentor\'s profile id, person, headline and match', () async {
      final api = FakeApi({
        'GET /mentorship/mentors/recommended': (_) => [
          {
            'id': Cast.hema.mentorProfileId,
            'user': castPerson(Cast.hema),
            'headline': Cast.hema.headline,
            'matchScore': 88,
          },
          {'id': Cast.rahul.mentorProfileId, 'user': castPerson(Cast.rahul), 'headline': ' ', 'matchScore': null},
        ],
      });
      final rows = await repoOf(api).recommendedMentors();
      expect(rows.map((r) => (r.mentorProfileId, r.person.name, r.matchScore)), [
        ('mp-hema', 'Hema HiringManager', 88.0),
        ('mp-rahul', 'Rahul Recruiter', null),
      ]);
      expect(rows.first.person.subline, 'Facilities Manager, Critical Environments · Harbourline Data Parks');
    });

    test('matchingFacts reads both facts, and one read failing leaves only its own fact empty', () async {
      Map<String, Reply> routes({bool menteeFails = false, bool profileFails = false}) => {
        'GET /mentorship/mentees/me': (_) => menteeFails
            ? refuse('Unavailable.', status: 500)
            : {'careerStage': 'MID_CAREER', 'targetCertification': 'IFMA Facility Management Professional'},
        'GET /users/me/profile': (_) => profileFails
            ? refuse('Unavailable.', status: 500)
            : {
                'user': {'id': Cast.pooja.id, 'phone': '+919876500000'},
              },
      };
      final both = await repoOf(FakeApi(routes())).matchingFacts();
      expect((both.targetCertification, both.hasPhone), ('IFMA Facility Management Professional', true));
      final noMentee = await repoOf(FakeApi(routes(menteeFails: true))).matchingFacts();
      expect((noMentee.targetCertification, noMentee.hasPhone), (null, true));
      final noProfile = await repoOf(FakeApi(routes(profileFails: true))).matchingFacts();
      expect((noProfile.targetCertification, noProfile.hasPhone), ('IFMA Facility Management Professional', false));
      final neither = await repoOf(FakeApi(routes(menteeFails: true, profileFails: true))).matchingFacts();
      expect((neither.targetCertification, neither.hasPhone), (null, false));
    });

    test('a profile without its user wrapper still says whether a phone is on it', () async {
      final facts = await repoOf(
        FakeApi({
          'GET /mentorship/mentees/me': (_) => <String, Object?>{},
          'GET /users/me/profile': (_) => {'id': Cast.pooja.id, 'phone': '  '},
        }),
      ).matchingFacts();
      expect(facts.hasPhone, isFalse);
    });
  });

  group('the calendar\'s month', () {
    Map<String, Reply> month({bool registeredFails = false}) => {
      'GET /mentorship/sessions': (_) => [
        rangeSessionJson('s-rahul', at: designDay(7, 18), side: 'MENTOR', mentorshipId: 'pair-rahul'),
        rangeSessionJson(
          's-step',
          at: designDay(17, 18, 30),
          side: 'MENTOR',
          mentorshipId: 'pair-vivek',
          counterpart: Cast.vivek,
        ),
        rangeSessionJson(
          's-chetan',
          at: designDay(7, 19, 30),
          side: 'MENTEE',
          mentorshipId: 'pair-chetan',
          counterpart: Cast.chetan,
        ),
      ],
      'GET /mentor-services/bookings/range': (_) => [
        rangeBookingJson('b-hema', purchaseId: 'p-hema', at: designDay(9, 16), side: 'MENTOR', counterpart: Cast.hema),
        rangeBookingJson('b-vivek', purchaseId: 'p-vivek', at: designDay(9, 17), side: 'MENTEE'),
      ],
      'GET /mentorship/group-sessions': (o) {
        if (o.queryParameters['mine'] == true) {
          return pageOf([
            hostedGroupJson(
              'g-energy',
              occurrences: [
                occurrenceJson('o1', seq: 1, at: DateTime(2026, 11, 28, 10), status: 'COMPLETED'),
                occurrenceJson('o2', seq: 2, at: designDay(12, 10)),
              ],
            ),
          ]);
        }
        if (registeredFails) return refuse('Unavailable.', status: 500);
        return pageOf([
          hostedGroupJson(
            'g-lease',
            title: 'Lease Exits Clinic',
            host: Cast.chetan,
            myStatus: 'REGISTERED',
            occurrences: [occurrenceJson('o9', seq: 1, at: designDay(3, 16), status: 'COMPLETED')],
          ),
          // The member's own session again: kept once, as the host's.
          hostedGroupJson('g-energy', occurrences: [occurrenceJson('o2', seq: 2, at: designDay(12, 10))]),
        ]);
      },
      'GET /mentor-plans/subscriptions/sold': (_) => [
        termJson(
          't-vivek',
          mentorshipId: 'pair-vivek',
          steps: [
            for (var i = 1; i <= 6; i++)
              stepJson(
                'st$i',
                position: i,
                title: i == 4 ? 'Condenser Water Treatment' : 'Step $i',
                sessionId: i == 4 ? 's-step' : null,
              ),
          ],
        ),
      ],
      'GET /mentor-plans/subscriptions/mine': (_) => const <Object>[],
    };

    test('every entry carries its side; group sessions give one entry per day in the month', () async {
      final api = FakeApi(month());
      final items = await repoOf(api).calendarFor(DateTime(2026, 12), DateTime(2027, 1));
      expect(items.map((i) => (i.id, i.side)), [
        ('g-lease:1', MentoringSide.mentee),
        ('s-rahul', MentoringSide.mentor),
        ('s-chetan', MentoringSide.mentee),
        ('b-hema', MentoringSide.mentor),
        ('b-vivek', MentoringSide.mentee),
        ('g-energy:2', MentoringSide.mentor),
        ('s-step', MentoringSide.mentor),
      ]);
      final byId = {for (final i in items) i.id: i};
      expect(byId['s-step']!.title, 'Step 4 of 6 · Condenser Water Treatment');
      expect(byId['s-rahul']!.title, 'Mentoring Session');
      expect(byId['s-rahul']!.status, 'SCHEDULED');
      expect(byId['s-rahul']!.counterpartName, 'Rahul Recruiter');
      expect(byId['b-hema']!.purchaseId, 'p-hema');
      expect(byId['g-energy:2']!.kind, CalendarKind.group);
      expect(byId['g-energy:2']!.groupSessionId, 'g-energy');
      expect(byId['g-energy:2']!.counterpartName, isNull, reason: 'one the member hosts has a room, not a person');
      expect(byId['g-lease:1']!.counterpartName, 'Chetan CompanyAdmin');
      expect(byId['g-lease:1']!.status, 'COMPLETED');
      expect(api.queryOf('GET /mentorship/sessions'), {'from': iso(DateTime(2026, 12)), 'to': iso(DateTime(2027, 1))});
    });

    test('a group read that fails leaves its entries out; a feed that fails fails the month', () async {
      final items = await repoOf(
        FakeApi(month(registeredFails: true)),
      ).calendarFor(DateTime(2026, 12), DateTime(2027, 1));
      expect(items.where((i) => i.kind == CalendarKind.group).map((i) => i.id), ['g-energy:2']);
      expect(items.where((i) => i.kind != CalendarKind.group), hasLength(5));

      final broken = FakeApi({...month(), 'GET /mentor-services/bookings/range': (_) => refuse('Down.', status: 500)});
      await expectLater(repoOf(broken).calendarFor(DateTime(2026, 12), DateTime(2027, 1)), throwsA(anything));
    });

    test('the terms behind the sessions are read only for a side that has a session', () async {
      final api = FakeApi({
        ...month(),
        'GET /mentorship/sessions': (_) => [rangeSessionJson('s-only', at: designDay(8, 9), side: 'MENTEE')],
      });
      await repoOf(api).calendarFor(DateTime(2026, 12), DateTime(2027, 1));
      expect(api.count('GET /mentor-plans/subscriptions/sold'), 0);
      expect(api.count('GET /mentor-plans/subscriptions/mine'), 1);
    });
  });

  group('a list read a page at a time (PagedLoader)', () {
    test(
      'load reads page 1; loadMore appends the next and keeps hasMore from it; it stops when there is no more',
      () async {
        final asked = <(int, int)>[];
        var told = 0;
        final pages = PagedLoader<String>(
          (page, limit) async {
            asked.add((page, limit));
            return PageOf(['row ${page * 2 - 1}', 'row ${page * 2}'], hasNext: page < 2, total: 4);
          },
          () => told++,
          limit: 2,
        );
        await pages.ensure();
        expect(pages.items, ['row 1', 'row 2']);
        expect((pages.hasMore, pages.total, pages.loaded), (true, 4, true));
        await pages.ensure();
        expect(asked, [(1, 2)], reason: 'ensure reads once');
        await pages.loadMore();
        expect(pages.items, ['row 1', 'row 2', 'row 3', 'row 4']);
        expect(pages.hasMore, isFalse);
        await pages.loadMore();
        expect(asked, [(1, 2), (2, 2)], reason: 'no more to read');
        expect(told, greaterThanOrEqualTo(4));
        await pages.load();
        expect(pages.items, ['row 1', 'row 2'], reason: 'a reload starts again from page 1');
      },
    );

    test('loadMore does nothing while a page is being read or before the first', () async {
      final gate = Completer<void>();
      var reads = 0;
      final pages = PagedLoader<int>((page, limit) async {
        reads++;
        if (page == 2) await gate.future;
        return PageOf([page], hasNext: true, total: 9);
      }, () {});
      await pages.loadMore();
      expect(reads, 0);
      await pages.load();
      final second = pages.loadMore();
      expect(pages.loadingMore, isTrue);
      await pages.loadMore();
      expect(reads, 2);
      gate.complete();
      await second;
      expect(pages.items, [1, 2]);
    });

    test('a page that answers after a reload never lands on the new list', () async {
      final gate = Completer<void>();
      var firstRound = true;
      final pages = PagedLoader<String>((page, limit) async {
        if (page == 2 && firstRound) await gate.future;
        return PageOf(['${firstRound ? 'old' : 'new'} $page'], hasNext: true, total: 10);
      }, () {});
      await pages.load();
      final stale = pages.loadMore();
      firstRound = false;
      await pages.load();
      gate.complete();
      await stale;
      expect(pages.items, ['new 1']);
      expect(pages.loadingMore, isFalse);
    });

    test('a failure keeps the rows and says the API\'s sentence; reset forgets them', () async {
      var fail = false;
      final pages = PagedLoader<int>((page, limit) async {
        if (fail) throw Exception('The list is resting.');
        return PageOf([page], hasNext: true, total: 3);
      }, () {});
      await pages.load();
      fail = true;
      await pages.loadMore();
      expect(pages.items, [1]);
      expect(pages.error, isNotNull);
      pages.reset();
      expect(pages.items, isEmpty);
      expect((pages.loaded, pages.hasMore, pages.error), (false, false, null));
    });
  });
}
