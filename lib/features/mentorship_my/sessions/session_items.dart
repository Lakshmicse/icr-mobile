/// The rows of both sides' Upcoming and Past lists, built from the two feeds the website's sessions table reads
/// (`GET /mentorship/sessions` and `GET /mentor-services/bookings/range`, each row kept to the side it belongs to) and
/// the side's own sources: a time a mentor set on a 1:1 request (held, not booked yet) and the mentor's group dates.
/// The website's `toSessionRows` and `periodRange` (`mentor/work/sessionRows.ts`), with the words of the approved
/// design. Pure: no widgets beyond the glyph and the pill's tone.
library;

import 'package:flutter/widgets.dart' show IconData;
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../mentoring_format.dart';
import '../mentoring_models.dart';
import '../widgets/kit.dart' show PillTone;
import 'purchase_money.dart';
import 'sides.dart';

enum SessionKind { call, mentoring, group }

enum SessionState { scheduled, inProgress, newTimeProposed, awaitingYou, awaitingOther, completed, cancelled, noShow }

/// How a row was paid for: a sale ("Paid"), a paid term's session ("Plan"), free, booked and not paid yet ("due"), or
/// a price still to pay on a time that is only held ("price").
enum SessionPayment { paid, plan, free, due, price }

enum SessionPeriod { upcoming, past60, month }

enum UpcomingBucket { today, nextSevenDays, later }

/// Upcoming and Past each cover this many days (under the API's 62-day cap); By Month reaches further back.
const sessionPeriodDays = 60;

/// What a side adds to the two feeds.
class SessionSources {
  const SessionSources({this.purchases = const [], this.terms = const [], this.groups = const []});

  /// The side's purchases, sold (mentor) or bought (mentee): the open ones, 1:1 requests with a time set included, and
  /// the closed ones already read, which say how a past call was paid.
  final List<ServicePurchase> purchases;

  /// Plan terms sold (mentor) or bought (mentee).
  final List<PlanTerm> terms;

  /// Group sessions the member hosts (the mentor's side only).
  final List<GroupSession> groups;
}

/// One row of a sessions list: a mentoring session in a pairing, a paid 1:1 call (or a time held for one), or one day
/// of a group session the member hosts.
class SessionItem {
  const SessionItem({
    required this.id,
    required this.kind,
    required this.side,
    required this.at,
    required this.durationMin,
    required this.mode,
    required this.title,
    required this.state,
    this.person,
    this.groupLine,
    this.payment,
    this.pricePaisa,
    this.meetingLink,
    this.mentorshipId,
    this.purchaseId,
    this.groupSessionId,
    this.session,
    this.booking,
    this.purchase,
    this.group,
    this.held = false,
    this.needsNotes = false,
    this.proposedBy,
  });

  /// `session-<sessionId>`, `call-<bookingId>`, `held-<purchaseId>` or `group-<groupId>-<seq>`.
  final String id;
  final SessionKind kind;
  final MentoringSide side;
  final DateTime at;
  final int durationMin;
  final String mode;
  final String title;

  /// The other person; null for a group date.
  final Person? person;

  /// A group date's line: "Day 2 of 2 · 14 of 20 registered".
  final String? groupLine;
  final SessionState state;

  /// Null for a group date.
  final SessionPayment? payment;

  /// What is still to pay: with [SessionPayment.price] (a held time's list price) and [SessionPayment.due].
  final int? pricePaisa;
  final String? meetingLink;
  final String? mentorshipId, purchaseId, groupSessionId;

  /// The source of a mentoring item.
  final PairingSession? session;

  /// The source of a call item.
  final RangeBooking? booking;

  /// The purchase behind a call or a held time, when the side's sources hold it.
  final ServicePurchase? purchase;
  final GroupSession? group;

  /// A time the mentor set on a 1:1 request, not booked yet.
  final bool held;

  /// A completed mentoring session with no notes.
  final bool needsNotes;

  /// A call's pending move: `BUYER` or `MENTOR` (from the purchase's booking).
  final String? proposedBy;

  /// The move on a call waits on the member (the other side asked), or on the other person (the member asked).
  bool? get moveWaitsOnMe {
    final by = proposedBy;
    if (state != SessionState.newTimeProposed || by == null) return null;
    return side == MentoringSide.mentor ? by == 'BUYER' : by == 'MENTOR';
  }

  bool get _paymentDue =>
      payment == SessionPayment.due && (state == SessionState.scheduled || state == SessionState.inProgress);

  String get _awaitingOther => side == MentoringSide.mentor ? 'Awaiting Mentee' : 'Awaiting Mentor';

  /// The pill's word. A row says whose move it is, or "Payment Due" for a booking not paid yet (the design's rule).
  String get statusWord {
    if (_paymentDue) return 'Payment Due';
    return switch (state) {
      SessionState.scheduled => 'Scheduled',
      SessionState.inProgress => 'In Progress',
      SessionState.newTimeProposed => switch (moveWaitsOnMe) {
        true => 'Awaiting My Reply',
        false => _awaitingOther,
        null => 'New Time Proposed',
      },
      SessionState.awaitingYou => 'Awaiting My Reply',
      SessionState.awaitingOther => _awaitingOther,
      SessionState.completed => 'Completed',
      SessionState.cancelled => 'Cancelled',
      SessionState.noShow => 'No-Show',
    };
  }

  PillTone get statusTone {
    if (_paymentDue) return PillTone.amber;
    return switch (state) {
      SessionState.scheduled || SessionState.inProgress => PillTone.mint,
      SessionState.newTimeProposed => moveWaitsOnMe == false ? PillTone.grey : PillTone.amber,
      SessionState.awaitingYou => PillTone.amber,
      SessionState.awaitingOther => PillTone.grey,
      SessionState.completed => PillTone.blue,
      SessionState.cancelled || SessionState.noShow => PillTone.grey,
    };
  }

  String get kindLabel => switch (kind) {
    SessionKind.call => '1:1 Call',
    SessionKind.mentoring => 'Mentoring',
    SessionKind.group => 'Group Session',
  };

  IconData get kindIcon => switch (kind) {
    SessionKind.call => LucideIcons.video,
    SessionKind.mentoring => LucideIcons.handshake,
    SessionKind.group => LucideIcons.users,
  };

  /// The last word of the meta line: "Paid", "Plan", "Free", or what is still to pay.
  String? get paymentWord => switch (payment) {
    SessionPayment.paid => 'Paid',
    SessionPayment.plan => 'Plan',
    SessionPayment.free => 'Free',
    SessionPayment.due => pricePaisa == null ? 'Payment Due' : moneyLabel(pricePaisa!),
    SessionPayment.price => pricePaisa == null ? null : moneyLabel(pricePaisa!),
    null => null,
  };

  /// "Mon · 7:30 PM · 1 hr · Video Call · Free"; a day in another year than [now]'s names the date with its year after
  /// the weekday: "Mon · 4 Jan 2027 · 7:30 PM · …".
  String metaLine(DateTime now) {
    final local = at.toLocal();
    return [
      _weekdays[local.weekday - 1],
      if (local.year != now.toLocal().year) '${local.day} ${_months[local.month - 1]} ${local.year}',
      timeLabel(at),
      minutesLabel(durationMin),
      modeLabel(mode),
      ?paymentWord,
    ].join(' · ');
  }

  /// "Rahul Recruiter · Talent Acquisition Lead, FM", or a group date's [groupLine].
  String? get personLine {
    final p = person;
    if (p == null) return groupLine;
    final sub = p.subline?.trim() ?? '';
    return sub.isEmpty ? p.name : '${p.name} · $sub';
  }

  /// Its hour is over: [at] plus its length is no later than [now].
  bool ended(DateTime now) => !at.add(Duration(minutes: durationMin)).isAfter(now);
}

const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

/// Terms that were paid for, so their sessions are not free (the website's `PAID_TERM_STATUSES`).
const _paidTermStatuses = {'ACTIVE', 'COMPLETED', 'EXPIRED', 'REFUND_DUE', 'REFUNDED'};

/// The pairings a paid term runs: their sessions read "Plan".
Set<String> planMentorshipIds(List<PlanTerm> terms) => {
  for (final t in terms)
    if ((t.mentorshipId ?? '').isNotEmpty && _paidTermStatuses.contains(t.status)) t.mentorshipId!,
};

/// "Step 2 of 4 · Scoring Vendor Bids": the programme step [sessionId] was booked against, its place counted in the
/// term's steps by position; null when no term's step names it.
String? programmeStepTitle(String sessionId, List<PlanTerm> terms) {
  for (final t in terms) {
    final steps = [...t.steps]..sort((a, b) => a.position.compareTo(b.position));
    for (var i = 0; i < steps.length; i++) {
      if (steps[i].sessionId == sessionId) return 'Step ${i + 1} of ${steps.length} · ${steps[i].title}';
    }
  }
  return null;
}

/// The window a period shows, `to` exclusive, read on the phone's clock as the website reads it: Upcoming is today's
/// midnight to 60 days ahead, oldest first; Past is 60 days back from today's midnight up to [now], newest first; By
/// Month is [month]'s calendar month (this one when null), newest first and never past [now].
({DateTime from, DateTime to, bool newestFirst}) periodRange(
  SessionPeriod period, {
  required DateTime now,
  DateTime? month,
}) {
  final local = now.toLocal();
  switch (period) {
    case SessionPeriod.upcoming:
      return (
        from: DateTime(local.year, local.month, local.day),
        to: DateTime(local.year, local.month, local.day + sessionPeriodDays),
        newestFirst: false,
      );
    case SessionPeriod.past60:
      return (from: DateTime(local.year, local.month, local.day - sessionPeriodDays), to: now, newestFirst: true);
    case SessionPeriod.month:
      final m = (month ?? local).toLocal();
      final next = DateTime(m.year, m.month + 1);
      return (from: DateTime(m.year, m.month), to: next.isAfter(now) ? now : next, newestFirst: true);
  }
}

/// Today (the same local day as [now]), the next seven days (tomorrow to a week from today), or later.
UpcomingBucket upcomingBucketOf(DateTime at, DateTime now) {
  final a = at.toLocal();
  final n = now.toLocal();
  final days = (DateTime(a.year, a.month, a.day).difference(DateTime(n.year, n.month, n.day)).inHours / 24).round();
  if (days <= 0) return UpcomingBucket.today;
  if (days <= 7) return UpcomingBucket.nextSevenDays;
  return UpcomingBucket.later;
}

/// The rows of one side for the window [from, to) (`to` exclusive; every source windowed the same), oldest first or
/// [newestFirst], ties by id.
List<SessionItem> buildSessionItems({
  required MentoringSide side,
  required List<PairingSession> sessions,
  required List<RangeBooking> bookings,
  required SessionSources sources,
  required DateTime from,
  required DateTime to,
  required bool newestFirst,
  required DateTime now,
}) {
  bool inWindow(DateTime at) => !at.isBefore(from) && at.isBefore(to);
  final mentor = side == MentoringSide.mentor;
  final plans = planMentorshipIds(sources.terms);
  final purchases = {for (final p in sources.purchases) p.id: p};
  final items = <SessionItem>[];

  // Mentoring sessions on this side (a row whose side the API did not say belongs to neither).
  for (final s in sessions) {
    if (s.viewerIsMentor != mentor || !inWindow(s.scheduledAt)) continue;
    items.add(
      SessionItem(
        id: 'session-${s.id}',
        kind: SessionKind.mentoring,
        side: side,
        at: s.scheduledAt,
        durationMin: s.durationMin,
        mode: s.mode,
        title: programmeStepTitle(s.id, sources.terms) ?? 'Mentoring Session',
        person: s.counterpart,
        state: _sessionState(s, side, now),
        payment: plans.contains(s.mentorshipId) ? SessionPayment.plan : SessionPayment.free,
        meetingLink: s.meetingLink,
        mentorshipId: s.mentorshipId,
        session: s,
        needsNotes: s.status == SessionStatus.completed && (s.notes ?? '').trim().isEmpty,
      ),
    );
  }

  // Paid calls on this side. The feed carries no price: the call's sale says how it was paid when the sources hold it
  // (open, or closed and read), and one they do not hold says nothing rather than a guess.
  for (final b in bookings) {
    if (b.side != side || !inWindow(b.scheduledAt)) continue;
    items.add(_callItem(b, purchases[b.purchaseId], side, now));
  }

  // A time the mentor set on a 1:1 request: listed at that time until the mentee takes it (or pays for it).
  final held = <String>{};
  for (final p in sources.purchases) {
    final r = p.request;
    final at = r?.scheduledAt;
    if (p.type != ServiceType.oneOnOne || p.booking != null || r == null || at == null) continue;
    if (p.status != PurchaseStatus.accepted && p.status != PurchaseStatus.pendingPayment) continue;
    if (!inWindow(at) || !held.add(p.id)) continue;
    items.add(
      SessionItem(
        id: 'held-${p.id}',
        kind: SessionKind.call,
        side: side,
        at: at,
        durationMin: r.durationMin ?? 30,
        mode: r.mode ?? 'VIDEO',
        title: p.title,
        person: mentor ? p.buyer : p.mentor,
        state: mentor ? SessionState.awaitingOther : SessionState.awaitingYou,
        payment: SessionPayment.price,
        pricePaisa: r.listPricePaisa,
        purchaseId: p.id,
        purchase: p,
        held: true,
      ),
    );
  }

  // The mentor's group dates, every day of a series (a draft is the host's sketch, not a session anyone comes to).
  if (mentor) {
    for (final g in sources.groups) {
      if (g.status == 'DRAFT') continue;
      final days = g.occurrences.isNotEmpty
          ? g.occurrences
          : [
              GroupOccurrence(
                id: g.id,
                seq: 1,
                scheduledAt: g.scheduledAt,
                durationMin: g.durationMin,
                status: g.status,
              ),
            ];
      final seats = g.capacity == null ? '${g.seatsTaken} registered' : '${g.seatsTaken} of ${g.capacity} registered';
      for (final o in days) {
        if (!inWindow(o.scheduledAt)) continue;
        items.add(
          SessionItem(
            id: 'group-${g.id}-${o.seq}',
            kind: SessionKind.group,
            side: side,
            at: o.scheduledAt,
            durationMin: o.durationMin,
            mode: g.mode,
            title: g.title,
            groupLine: days.length > 1 ? 'Day ${o.seq} of ${days.length} · $seats' : seats,
            state: _groupState(g.status == 'CANCELLED' ? 'CANCELLED' : o.status, o.scheduledAt, o.durationMin, now),
            meetingLink: g.meetingLink,
            groupSessionId: g.id,
            group: g,
          ),
        );
      }
    }
  }

  items.sort((a, b) {
    final byTime = newestFirst ? b.at.compareTo(a.at) : a.at.compareTo(b.at);
    return byTime != 0 ? byTime : a.id.compareTo(b.id);
  });
  return items;
}

/// The calls booked on the side's open sales or purchases at [from] or later, oldest first, ties by id: the feeds stop
/// at 60 days, and both sides' Upcoming list these after them, under Later, as the website's board lists every booked
/// call (contract §3.4, §4.4). Booked means paid or confirmed, with its booking still scheduled.
List<SessionItem> bookedCallsFrom({
  required MentoringSide side,
  required SessionSources sources,
  required DateTime from,
  required DateTime now,
}) {
  final mentor = side == MentoringSide.mentor;
  final seen = <String>{};
  final items = <SessionItem>[
    for (final p in sources.purchases)
      if (p.booking case final b?)
        if (p.type == ServiceType.oneOnOne &&
            (p.status == PurchaseStatus.paid || p.status == PurchaseStatus.confirmed) &&
            b.scheduled &&
            !b.scheduledAt.isBefore(from) &&
            seen.add(b.id))
          _callItem(
            RangeBooking(
              id: b.id,
              purchaseId: p.id,
              title: p.title,
              scheduledAt: b.scheduledAt,
              durationMin: b.durationMin,
              mode: b.mode,
              status: b.status,
              side: side,
              meetingLink: b.meetingLink,
              proposedAt: b.proposedAt,
              counterpart: mentor ? p.buyer : p.mentor,
            ),
            p,
            side,
            now,
          ),
  ];
  items.sort((a, b) {
    final byTime = a.at.compareTo(b.at);
    return byTime != 0 ? byTime : a.id.compareTo(b.id);
  });
  return items;
}

/// How a call's sale was paid, its row's last word: due while it is booked and not paid; free when it was paid at ₹0
/// (a sale a session credit paid reads paid to its mentor, who earns from it); paid; nothing for a sale never paid,
/// or one the sources do not hold (contract §2.3).
SessionPayment? callPayment(ServicePurchase? p) {
  if (p == null) return null;
  if (p.status == PurchaseStatus.confirmed) return SessionPayment.due;
  if (!purchasePaid(p)) return null;
  return p.pricePaisa == 0 && !paidWithCredit(p) ? SessionPayment.free : SessionPayment.paid;
}

/// A paid call's row: from the bookings feed, or from its sale's own booking beyond the feed's days.
SessionItem _callItem(RangeBooking b, ServicePurchase? p, MentoringSide side, DateTime now) {
  final payment = callPayment(p);
  return SessionItem(
    id: 'call-${b.id}',
    kind: SessionKind.call,
    side: side,
    at: b.scheduledAt,
    durationMin: b.durationMin,
    mode: b.mode,
    title: b.title,
    person: b.counterpart,
    state: _bookingState(b, now),
    payment: payment,
    pricePaisa: payment == SessionPayment.due ? p!.duePaisa : null,
    meetingLink: b.meetingLink,
    purchaseId: b.purchaseId,
    booking: b,
    purchase: p,
    proposedBy: p?.booking?.proposedBy,
  );
}

/// A booked hour: in progress from its start to its end by the clock, scheduled before.
SessionState _byClock(DateTime at, int durationMin, DateTime now) =>
    !now.isBefore(at) && now.isBefore(at.add(Duration(minutes: durationMin)))
    ? SessionState.inProgress
    : SessionState.scheduled;

SessionState _sessionState(PairingSession s, MentoringSide side, DateTime now) => switch (s.status) {
  SessionStatus.cancelled => SessionState.cancelled,
  SessionStatus.completed => SessionState.completed,
  SessionStatus.noShow => SessionState.noShow,
  SessionStatus.requested =>
    s.awaiting == (side == MentoringSide.mentor ? 'MENTOR' : 'MENTEE')
        ? SessionState.awaitingYou
        : SessionState.awaitingOther,
  SessionStatus.scheduled => _byClock(s.scheduledAt, s.durationMin, now),
};

SessionState _bookingState(RangeBooking b, DateTime now) => switch (b.status) {
  'CANCELLED' => SessionState.cancelled,
  'COMPLETED' => SessionState.completed,
  'NO_SHOW' => SessionState.noShow,
  _ => b.proposedAt != null ? SessionState.newTimeProposed : _byClock(b.scheduledAt, b.durationMin, now),
};

SessionState _groupState(String status, DateTime at, int durationMin, DateTime now) => switch (status) {
  'CANCELLED' => SessionState.cancelled,
  'COMPLETED' => SessionState.completed,
  _ => _byClock(at, durationMin, now),
};
