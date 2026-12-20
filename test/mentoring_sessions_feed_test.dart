import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/features/mentorship_my/mentoring_models.dart';
import 'package:icr_mobile/features/mentorship_my/mentoring_repository.dart';
import 'package:icr_mobile/features/mentorship_my/sessions/session_items.dart';
import 'package:icr_mobile/features/mentorship_my/sessions/sessions_feed.dart';
import 'package:icr_mobile/features/mentorship_my/sessions/sides.dart';

import 'helpers/mentoring_cast.dart';

/// One side's sessions by period (contract §2.4): the window each read sends, By Month's steps, and the next session
/// that counts.
void main() {
  useDesignClock();

  FakeApi feeds({List<Object?> sessions = const [], List<Object?> bookings = const []}) =>
      FakeApi({'GET /mentorship/sessions': (_) => sessions, 'GET /mentor-services/bookings/range': (_) => bookings});

  (String?, String?) window(FakeApi api, String key) {
    final q = api.queryOf(key);
    return (q?['from'] as String?, q?['to'] as String?);
  }

  test('each window sends its from and to, both feeds together', () async {
    final api = feeds();
    final feed = SessionsFeed(repoOf(api), side: MentoringSide.mentor, now: () => designNow);
    var told = 0;
    feed.addListener(() => told++);

    await feed.ensureUpcoming();
    final upcoming = (iso(DateTime(2026, 12, 7)), iso(DateTime(2027, 2, 5)));
    expect(window(api, 'GET /mentorship/sessions'), upcoming);
    expect(window(api, 'GET /mentor-services/bookings/range'), upcoming);
    expect(feed.upcoming.loaded, isTrue);
    expect(told, greaterThan(0));

    await feed.ensurePast();
    final past = (iso(DateTime(2026, 10, 8)), iso(designNow));
    expect(window(api, 'GET /mentorship/sessions'), past);
    expect(window(api, 'GET /mentor-services/bookings/range'), past);
    expect(feed.pastView, PastView.last60Days);

    await feed.showByMonth();
    expect(window(api, 'GET /mentorship/sessions'), (iso(DateTime(2026, 12)), iso(designNow)));
    await feed.previousMonth();
    expect(window(api, 'GET /mentorship/sessions'), (iso(DateTime(2026, 11)), iso(DateTime(2026, 12))));
    expect(window(api, 'GET /mentor-services/bookings/range'), (iso(DateTime(2026, 11)), iso(DateTime(2026, 12))));
    feed.dispose();
  });

  test('By Month starts on this month, steps back without limit and forward only up to this month', () async {
    final api = feeds();
    final feed = SessionsFeed(repoOf(api), side: MentoringSide.mentee, now: () => designNow);
    await feed.ensurePast();
    expect(feed.month, DateTime(2026, 12));

    await feed.showByMonth();
    expect(feed.pastView, PastView.byMonth);
    expect(feed.month, DateTime(2026, 12));
    expect(feed.canGoToNextMonth, isFalse);
    final reads = api.count('GET /mentorship/sessions');
    await feed.nextMonth();
    expect(feed.month, DateTime(2026, 12));
    expect(api.count('GET /mentorship/sessions'), reads);

    for (var i = 0; i < 14; i++) {
      await feed.previousMonth();
    }
    expect(feed.month, DateTime(2025, 10));
    expect(feed.canGoToNextMonth, isTrue);
    await feed.nextMonth();
    expect(feed.month, DateTime(2025, 11));

    await feed.showLast60Days();
    expect(feed.pastView, PastView.last60Days);
    await feed.showByMonth();
    expect(feed.month, DateTime(2026, 12), reason: 'By Month opens on this month again');
    feed.dispose();
  });

  test('refresh reads again only what was read', () async {
    final api = feeds();
    final feed = SessionsFeed(repoOf(api), side: MentoringSide.mentor, now: () => designNow);
    await feed.ensureUpcoming();
    await feed.refresh();
    expect(api.count('GET /mentorship/sessions'), 2);
    await feed.ensurePast();
    await feed.refresh();
    expect(api.count('GET /mentorship/sessions'), 5);
    feed.dispose();
  });

  test('an older month that answers late never lands on the month shown', () async {
    final repo = _GatedRepository();
    final feed = SessionsFeed(repo, side: MentoringSide.mentor, now: () => designNow);
    await feed.showByMonth();
    repo.gates[11] = Completer<void>();
    final november = feed.previousMonth();
    await feed.nextMonth();
    repo.gates[11]!.complete();
    await november;
    expect(feed.month, DateTime(2026, 12));
    expect(feed.past.loaded, isTrue);
    expect(feed.pastItems(const SessionSources()).map((i) => i.id), ['session-s-12']);
    feed.dispose();
  });

  test('rows are built from the sources passed each time, so a source read again redraws them', () async {
    final api = feeds(
      bookings: [rangeBookingJson('b1', purchaseId: 'p-due', at: designDay(11, 17), side: 'MENTEE', minutes: 30)],
    );
    final feed = SessionsFeed(repoOf(api), side: MentoringSide.mentee, now: () => designNow);
    await feed.ensureUpcoming();
    // Its sale not among the sources yet: no word rather than a guess.
    expect(feed.upcomingItems(const SessionSources()).single.payment, isNull);
    final due = repoOf(api).purchaseFrom(purchaseJson('p-due', side: 'BUYER', status: 'CONFIRMED', pricePaisa: 99900));
    expect(feed.upcomingItems(SessionSources(purchases: [due])).single.payment, SessionPayment.due);
    feed.dispose();
  });

  test('nextScheduled: the earliest booked row of this side not over yet, of one pairing when asked', () async {
    final api = feeds(
      sessions: [
        // On the other side: the member is the mentee here (the Desk's old Up Next bug).
        rangeSessionJson('as-mentee', at: designDay(7, 11), side: 'MENTEE', mentorshipId: 'pair-chetan'),
        rangeSessionJson('over', at: designDay(7, 9), minutes: 30),
        rangeSessionJson('cancelled', at: designDay(7, 12), status: 'CANCELLED'),
        rangeSessionJson('asked', at: designDay(7, 13), status: 'REQUESTED', awaiting: 'MENTOR'),
        rangeSessionJson('rahul', at: designDay(7, 18), mentorshipId: 'pair-rahul'),
        rangeSessionJson('bina', at: designDay(15, 18), mentorshipId: 'pair-bina', counterpart: Cast.bina),
      ],
    );
    final feed = SessionsFeed(repoOf(api), side: MentoringSide.mentor, now: () => designNow);
    await feed.ensureUpcoming();
    expect(feed.nextScheduled(const SessionSources())?.id, 'session-rahul');
    expect(feed.nextScheduled(const SessionSources(), mentorshipId: 'pair-bina')?.id, 'session-bina');
    expect(feed.nextScheduled(const SessionSources(), mentorshipId: 'pair-chetan'), isNull);

    final mentee = SessionsFeed(repoOf(api), side: MentoringSide.mentee, now: () => designNow);
    await mentee.ensureUpcoming();
    expect(mentee.nextScheduled(const SessionSources())?.id, 'session-as-mentee');
    feed.dispose();
    mentee.dispose();
  });

  test('a session under way still counts as next until it ends', () async {
    final api = feeds(sessions: [rangeSessionJson('running', at: designDay(7, 10), minutes: 60)]);
    final feed = SessionsFeed(repoOf(api), side: MentoringSide.mentor, now: () => designNow);
    await feed.ensureUpcoming();
    final next = feed.nextScheduled(const SessionSources());
    expect(next?.state, SessionState.inProgress);
    final later = SessionsFeed(repoOf(api), side: MentoringSide.mentor, now: () => designDay(7, 11, 5));
    await later.ensureUpcoming();
    expect(later.nextScheduled(const SessionSources()), isNull);
    feed.dispose();
    later.dispose();
  });

  test('a failed read says the API\'s sentence and keeps no rows', () async {
    final api = FakeApi({
      'GET /mentorship/sessions': (_) => refuse('The sessions could not be read.', status: 500),
      'GET /mentor-services/bookings/range': (_) => const <Object>[],
    });
    final feed = SessionsFeed(repoOf(api), side: MentoringSide.mentor, now: () => designNow);
    await feed.ensureUpcoming();
    expect(feed.upcoming.error, 'The sessions could not be read.');
    expect(feed.upcoming.loaded, isFalse);
    expect(feed.upcomingItems(const SessionSources()), isEmpty);
    feed.dispose();
  });

  test('the feed reads the mentoring clock when no clock is given', () async {
    final api = feeds();
    final feed = SessionsFeed(repoOf(api), side: MentoringSide.mentor);
    expect(feed.now, designNow);
    expect(feed.month, DateTime(2026, 12));
    feed.dispose();
  });

  test('a feed row the API sent is parsed with its side, its move and the other person', () async {
    final rows = await repoOf(
      feeds(
        bookings: [
          rangeBookingJson(
            'b1',
            purchaseId: 'p1',
            at: designDay(9, 16),
            side: 'MENTEE',
            proposedAt: designDay(11, 17),
            counterpart: Cast.hema,
          ),
        ],
      ),
    ).bookingsBetween(DateTime(2026, 12), DateTime(2027, 1));
    final b = rows.single;
    expect(b.side, MentoringSide.mentee);
    expect(b.purchaseId, 'p1');
    expect(b.proposedAt?.isAtSameMomentAs(designDay(11, 17)), isTrue);
    expect(b.counterpart?.name, 'Hema HiringManager');
    expect(b.counterpart?.subline, 'Facilities Manager, Critical Environments');
    expect(b, isA<RangeBooking>());
  });
}

/// Answers each month's sessions when its gate opens (a month with no gate at once): one session two days into it.
class _GatedRepository extends MentoringRepository {
  _GatedRepository() : super(api: FakeApi({}).client());

  final gates = <int, Completer<void>>{};

  @override
  Future<List<PairingSession>> sessionsBetween(DateTime from, DateTime to) async {
    final gate = gates[from.month];
    if (gate != null) await gate.future;
    return [sessionFrom(rangeSessionJson('s-${from.month}', at: from.add(const Duration(days: 2))))];
  }

  @override
  Future<List<RangeBooking>> bookingsBetween(DateTime from, DateTime to) async => const [];
}
