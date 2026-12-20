/// The pure rules behind My Mentoring's Overview tab (the website's `overview/overviewModel.ts`,
/// `NeedsYouStrip.tsx`'s `useMenteeNeeds`, `mentor/MentorNeeds.tsx`'s `useMentorNeeds`, `UpNextCard.tsx`'s
/// `useUpNextRows` and `overview/useOverviewKpis.ts`): how the two sides' "Needs You" rows and diaries interleave, the
/// month's totals, and the four figures at the top. No widgets and no reads here; `overview_controller.dart` reads,
/// the cards draw, and `test/overview_model_test.dart` holds these still.
library;

import '../../mentorship/mentorship_models.dart' show Mentor;
import '../mentor_side/mentor_asks.dart';
import '../mentoring_format.dart';
import '../mentoring_models.dart';
import '../my_mentoring_controller.dart' show MentoringSide;

// --- where a link goes ----------------------------------------------------------------------------------------------

/// Where a link on the Overview goes: another tab of the page, or a page the website names.
sealed class OverviewTarget {
  const OverviewTarget();
}

/// Another tab of My Mentoring: the website's `?tab=` key, and its `?sub=`, settings section or ringed record.
class TabTarget extends OverviewTarget {
  const TabTarget(this.tab, {this.sub, this.section, this.focus});

  final String tab;
  final String? sub;
  final String? section;
  final String? focus;

  @override
  bool operator ==(Object other) =>
      other is TabTarget && other.tab == tab && other.sub == sub && other.section == section && other.focus == focus;

  @override
  int get hashCode => Object.hash(tab, sub, section, focus);

  @override
  String toString() => 'tab:$tab${sub == null ? '' : '/$sub'}${focus == null ? '' : '#$focus'}';
}

/// A page of the website, by its path (the app opens its own screen for it where it has one).
class SiteTarget extends OverviewTarget {
  const SiteTarget(this.path);

  final String path;

  @override
  bool operator ==(Object other) => other is SiteTarget && other.path == path;

  @override
  int get hashCode => path.hashCode;

  @override
  String toString() => 'site:$path';
}

// --- Needs You ------------------------------------------------------------------------------------------------------

/// How urgent a row is (`DueTone`): a problem report leads and reads red, a reminder blue, the rest amber.
enum NeedTone { error, warning, primary, info }

/// The glyph a row's tile carries, chosen by what the row is.
enum NeedGlyph { time, payment, lapse, problem, person, request, group, notes, event }

/// One thing waiting on the member, from either side, with the button that opens it.
class OverviewNeed {
  const OverviewNeed({
    required this.key,
    required this.side,
    required this.tone,
    required this.glyph,
    required this.title,
    required this.action,
    required this.target,
    this.body,
    this.at,
  });

  final String key;
  final MentoringSide side;
  final NeedTone tone;
  final NeedGlyph glyph;
  final String title;
  final String? body;

  /// When it lapses or happens: how the two sides' rows interleave; none sorts last.
  final DateTime? at;
  final String action;
  final OverviewTarget target;
}

/// One side's rows, with what is waiting on someone else (the mentee's) and the ticks for what is fine.
class NeedsList {
  const NeedsList({this.items = const [], this.waiting, this.clear = const [], this.loading = false});

  final List<OverviewNeed> items;

  /// "Waiting on Aarav Khanna to answer your request": someone else's move, under the rows.
  final String? waiting;
  final List<String> clear;
  final bool loading;
}

/// How many rows the card shows before "Show N More".
const needsLimit = 5;

/// Both sides' rows in one list: problem reports first, then whichever clock runs out soonest, then a mentor's before
/// a mentee's, then the order each side gave (stable).
List<OverviewNeed> mergeNeeds(List<OverviewNeed> rows) {
  final indexed = [for (final (i, r) in rows.indexed) (i, r)];
  indexed.sort((a, b) {
    final x = a.$2;
    final y = b.$2;
    final ex = x.tone == NeedTone.error;
    final ey = y.tone == NeedTone.error;
    if (ex != ey) return ex ? -1 : 1;
    final cx = x.at;
    final cy = y.at;
    if (cx != null && cy != null && cx != cy) return cx.compareTo(cy);
    if (cx != null && cy == null) return -1;
    if (cx == null && cy != null) return 1;
    if (x.side != y.side) return x.side == MentoringSide.mentor ? -1 : 1;
    return a.$1.compareTo(b.$1);
  });
  return [for (final r in indexed) r.$2];
}

/// How far back a mentor's session without notes is still asked about.
const notesDays = 60;

/// The window the notes row reads: from [notesDays] + 1 days before tomorrow's midnight to that midnight.
({DateTime from, DateTime to}) notesWindow(DateTime now) {
  final to = DateTime(now.year, now.month, now.day + 1);
  return (from: DateTime(to.year, to.month, to.day - notesDays - 1), to: to);
}

/// The record behind a mentor's row, as its body names it ("Chiller Plant Efficiency Review · Vivek Vendor").
String? _askTitle(MentorAsk a) => a.sold?.purchase.title ?? a.term?.title ?? a.group?.title;

NeedGlyph _askGlyph(MentorAskKind k) => switch (k) {
  MentorAskKind.problemReported || MentorAskKind.missedSessionReported => NeedGlyph.problem,
  MentorAskKind.mentoringRequest => NeedGlyph.person,
  MentorAskKind.attendanceToRecord => NeedGlyph.group,
  MentorAskKind.sessionRequest || MentorAskKind.programmeRequest => NeedGlyph.request,
  _ => NeedGlyph.event,
};

/// What waits on a mentor: one row per thing My Mentor Engagements' Action Needed holds (each opens it there, ringed),
/// plus one row for session notes still to write. [window] is the notes window's sessions; null while it loads.
NeedsList mentorNeeds({
  required MentorRequestsModel? asks,
  required List<PairingSession>? window,
  required int pendingRequests,
  required bool loading,
}) {
  final items = <OverviewNeed>[
    for (final a in asks?.actionNeeded ?? const <MentorAsk>[])
      OverviewNeed(
        key: 'mentor-${a.key}',
        side: MentoringSide.mentor,
        tone: a.urgent
            ? NeedTone.error
            : a.kind == MentorAskKind.moveRequested
            ? NeedTone.primary
            : NeedTone.warning,
        glyph: _askGlyph(a.kind),
        at: a.deadline,
        title: a.kindLabel,
        body: [?_askTitle(a), ?a.person?.name].join(' · '),
        action: 'Open',
        target: TabTarget('work', focus: a.recordId),
      ),
  ];
  final unlogged = [
    for (final s in window ?? const <PairingSession>[])
      if (s.viewerIsMentor == true && s.status == SessionStatus.completed && (s.notes ?? '').trim().isEmpty) s,
  ]..sort((a, b) => b.scheduledAt.compareTo(a.scheduledAt));
  if (unlogged.isNotEmpty) {
    final latest = unlogged.first;
    final others = unlogged.length - 1;
    final name = latest.counterpart?.name ?? 'a mentee';
    final first = 'Add notes for your session with $name on ${dayLabel(latest.scheduledAt)}';
    items.add(
      OverviewNeed(
        key: 'mentor-notes',
        side: MentoringSide.mentor,
        tone: NeedTone.info,
        glyph: NeedGlyph.notes,
        title: 'Session Notes Pending (${unlogged.length})',
        body: others == 0 ? '$first.' : '$first and for ${countLabel(others, 'other session')}.',
        action: 'Add Notes',
        target: SiteTarget('/mentorship/my/${latest.mentorshipId}'),
      ),
    );
  }
  return NeedsList(
    items: items,
    loading: loading,
    clear: loading
        ? const []
        : [
            if (pendingRequests == 0) 'No pending mentoring requests',
            if ((asks?.actionNeeded ?? const []).isEmpty) 'No items in My Mentor Engagements need your attention',
            if (unlogged.isEmpty) 'All session notes are up to date',
          ],
  );
}

/// The website's `canObjectNoShow` for the mentee: a missed session said to be theirs (MENTEE, or BOTH and reported by
/// someone else), neither answered nor settled, inside [noShowObjectionHours] of the report.
bool canObjectAsMentee(PurchaseBooking b, {String? viewerId, required DateTime now}) {
  final reportedAt = b.noShowReportedAt;
  if (b.status != 'NO_SHOW' || reportedAt == null) return false;
  final against = b.noShowBy == 'BOTH' ? b.noShowReportedById != viewerId : b.noShowBy == 'MENTEE';
  if (!against || b.noShowObjectedAt != null || b.noShowResolvedAt != null) return false;
  return !now.isAfter(reportedAt.add(const Duration(hours: noShowObjectionHours)));
}

/// How soon before a paid term ends its unused sessions are worth a row.
const termEndingDays = 21;

/// What a mentee owes: a time a mentor proposed, a missed session to answer, a confirmed session to pay for, an
/// accepted programme to pay for, unused sessions about to lapse; and who they are waiting on, under the rows. A null
/// list is one still being read (or that failed): it adds no rows, and holds back "Nothing to pay".
NeedsList menteeNeeds({
  required List<PairingSession>? proposed,
  required List<ServicePurchase>? open,
  required List<PlanTerm>? terms,
  required List<MentoringRequest>? sent,
  required DateTime now,
  String? viewerId,
}) {
  final items = <OverviewNeed>[];
  for (final s in proposed ?? const <PairingSession>[]) {
    items.add(
      OverviewNeed(
        key: 'proposed-${s.id}',
        side: MentoringSide.mentee,
        tone: NeedTone.warning,
        glyph: NeedGlyph.time,
        at: s.scheduledAt,
        title: '${s.counterpart?.name ?? 'The mentor'} proposed a session',
        body:
            '${whenLabel(s.scheduledAt, now: now)} · ${s.durationMin} min. '
            'Accept it to confirm the session, or ask for another time.',
        action: 'Review the Time',
        target: SiteTarget('/mentorship/my/${s.mentorshipId}?session=${s.id}'),
      ),
    );
  }
  var toPay = false;
  for (final p in open ?? const <ServicePurchase>[]) {
    final name = p.mentor?.name ?? 'The mentor';
    final b = p.booking;
    if (b != null && canObjectAsMentee(b, viewerId: viewerId, now: now)) {
      items.add(
        OverviewNeed(
          key: 'noshow-${p.id}',
          side: MentoringSide.mentee,
          tone: NeedTone.error,
          glyph: NeedGlyph.lapse,
          title: '$name says you missed your session',
          body: '${whenLabel(b.scheduledAt, now: now)}. If that is not right, answer from its page.',
          action: 'Answer',
          target: TabTarget('purchases', focus: p.id),
        ),
      );
      continue;
    }
    if (p.status == PurchaseStatus.confirmed && b != null) {
      toPay = true;
      items.add(
        OverviewNeed(
          key: 'pay-${p.id}',
          side: MentoringSide.mentee,
          tone: NeedTone.warning,
          glyph: NeedGlyph.payment,
          at: b.scheduledAt,
          title: 'Payment due for your session with $name',
          body:
              '${whenLabel(b.scheduledAt, now: now)} · ${b.durationMin} min. '
              'The session is confirmed; pay ${inr(p.duePaisa)} from its page.',
          action: 'Pay Now',
          target: TabTarget('purchases', focus: p.id),
        ),
      );
      continue;
    }
    final at = p.request?.scheduledAt;
    final timeSet =
        at != null && b == null && (p.status == PurchaseStatus.accepted || p.status == PurchaseStatus.pendingPayment);
    if (!timeSet) continue;
    toPay = true;
    final minutes = p.request?.durationMin;
    items.add(
      OverviewNeed(
        key: 'time-${p.id}',
        side: MentoringSide.mentee,
        tone: NeedTone.warning,
        glyph: NeedGlyph.time,
        at: at,
        title: '$name proposed a time for your 1:1 session',
        body:
            '${whenLabel(at, now: now)}${minutes == null || minutes == 0 ? '' : ' · $minutes min'}. '
            'Accept it to confirm the session, or ask for another time.',
        action: 'Review the Time',
        target: TabTarget('purchases', focus: p.id),
      ),
    );
  }
  for (final t in terms ?? const <PlanTerm>[]) {
    final name = t.counterpart?.name ?? 'The mentor';
    if (t.status == 'PENDING_PAYMENT') {
      toPay = true;
      items.add(
        OverviewNeed(
          key: 'plan-pay-${t.id}',
          side: MentoringSide.mentee,
          tone: NeedTone.warning,
          glyph: NeedGlyph.payment,
          title: '$name accepted your 1:1 mentoring request',
          body: '${t.title} · ${countLabel(t.sessionsAllowance, 'session')}. Pay ${inr(t.totalPaisa)} to start.',
          action: 'Review and Pay',
          target: const TabTarget('purchases'),
        ),
      );
      continue;
    }
    final left = t.sessionsLeft;
    final end = t.periodEnd;
    final ending =
        t.status == 'ACTIVE' &&
        left > 0 &&
        end != null &&
        t.mentorshipId != null &&
        _daysUntil(end, now) <= termEndingDays;
    if (!ending) continue;
    items.add(
      OverviewNeed(
        key: 'plan-ending-${t.id}',
        side: MentoringSide.mentee,
        tone: NeedTone.info,
        glyph: NeedGlyph.lapse,
        at: end,
        title: '${countLabel(left, 'paid session')} left with $name',
        body:
            'Use ${left == 1 ? 'it' : 'them'} by ${dayLabel(end, now: now)}, or ${left == 1 ? 'it lapses' : 'they lapse'}.',
        action: 'Schedule a Session',
        target: SiteTarget('/mentorship/my/${t.mentorshipId}'),
      ),
    );
  }
  final asked = [
    for (final r in sent ?? const <MentoringRequest>[])
      if (r.status == RequestStatus.pending) r,
  ];
  final waiting = asked.length == 1
      ? 'Waiting on ${asked.single.mentor.name} to answer your request'
      : asked.length > 1
      ? 'Waiting on ${asked.length} mentors to answer your requests'
      : null;
  return NeedsList(
    items: items,
    waiting: waiting,
    clear: open != null && terms != null && !toPay ? const ['Nothing to pay'] : const [],
  );
}

int _daysUntil(DateTime at, DateTime now) {
  final ms = at.difference(now).inMilliseconds;
  if (ms <= 0) return 0;
  return (ms / Duration.millisecondsPerDay).ceil();
}

// --- the mentors recommended ----------------------------------------------------------------------------------------

/// A mentor the matching engine recommends, two ways: the rail's row (photo, name, match) and the directory's card
/// the first visit draws (`GET /mentorship/mentors/recommended` sends the directory's card, with the match).
class RecommendedCard {
  const RecommendedCard({required this.row, required this.card});

  final RecommendedMentor row;
  final Mentor card;
}

// --- Up Next --------------------------------------------------------------------------------------------------------

/// How far ahead paid calls are read (the pairing sessions' feed has no window).
const paidDays = 30;

/// The paid calls' window: from midnight today, [paidDays] days.
({DateTime from, DateTime to}) paidWindow(DateTime now) {
  final from = DateTime(now.year, now.month, now.day);
  return (from: from, to: DateTime(from.year, from.month, from.day + paidDays));
}

/// One entry of the member's diary: a pairing session or a paid 1:1 call, on either side.
class UpNextEntry {
  const UpNextEntry({
    required this.id,
    required this.side,
    required this.at,
    required this.durationMin,
    required this.mode,
    this.counterpart,
    this.mentorshipId,
    this.purchaseId,
    this.title,
    this.agenda,
    this.meetingLink,
    this.session,
    this.place,
  });

  /// The session's id, or `paid-<booking id>` for a paid call.
  final String id;
  final MentoringSide side;
  final DateTime at;
  final int durationMin;
  final String mode;
  final Person? counterpart;

  /// The pairing a session belongs to; null for a paid call.
  final String? mentorshipId;

  /// The sale a paid call belongs to; null for a pairing session.
  final String? purchaseId;

  /// A paid call's service title: it leads the row.
  final String? title;
  final String? agenda;
  final String? meetingLink;

  /// The pairing session itself, for its meeting-link form.
  final PairingSession? session;

  /// In person: where (the website's `UpNextRow.place`); the row draws it only for a session in person.
  final MeetingPlace? place;

  bool get paid => purchaseId != null;

  /// What its Details opens: the pairing; a paid call on its side's tab of this page, rung (a mentor's in Mentor
  /// Engagements, a mentee's in Mentoring Sessions), never a second My Mentoring over the first.
  OverviewTarget get details => mentorshipId != null
      ? SiteTarget('/mentorship/my/$mentorshipId')
      : side == MentoringSide.mentor
      ? TabTarget('work', focus: purchaseId)
      : TabTarget('purchases', focus: purchaseId);
}

/// Pairing sessions and paid calls as one diary, soonest first, on the sides the member holds. A mentee's pairing
/// session counts only once scheduled; a paid call only while scheduled and ahead.
List<UpNextEntry> upNextRows({
  required List<PairingSession> sessions,
  required List<RangeBooking> bookings,
  required bool mentor,
  required bool mentee,
  required DateTime now,
}) {
  final free = <UpNextEntry>[
    for (final s in sessions)
      if (_sessionShown(s, mentor: mentor, mentee: mentee))
        UpNextEntry(
          id: s.id,
          side: _sideOf(s, mentor),
          at: s.scheduledAt,
          durationMin: s.durationMin,
          mode: s.mode,
          counterpart: s.counterpart,
          mentorshipId: s.mentorshipId,
          agenda: (s.agenda ?? '').trim().isEmpty ? null : s.agenda!.trim(),
          meetingLink: s.meetingLink,
          session: s,
          place: s.place,
        ),
  ];
  final calls = <UpNextEntry>[
    for (final b in bookings)
      if ((b.side == MentoringSide.mentor ? mentor : mentee) && b.status == 'SCHEDULED' && b.scheduledAt.isAfter(now))
        UpNextEntry(
          id: 'paid-${b.id}',
          side: b.side,
          at: b.scheduledAt,
          durationMin: b.durationMin,
          mode: b.mode,
          counterpart: b.counterpart,
          purchaseId: b.purchaseId,
          title: b.title,
          meetingLink: b.meetingLink,
          place: b.place,
        ),
  ];
  return mergeUpNext([free, calls]);
}

MentoringSide _sideOf(PairingSession s, bool mentor) => switch (s.viewerIsMentor) {
  true => MentoringSide.mentor,
  false => MentoringSide.mentee,
  null => mentor ? MentoringSide.mentor : MentoringSide.mentee,
};

bool _sessionShown(PairingSession s, {required bool mentor, required bool mentee}) =>
    _sideOf(s, mentor) == MentoringSide.mentor ? mentor : mentee && s.status == SessionStatus.scheduled;

/// Several diaries as one, soonest first, each entry once (the first list to carry an id keeps it); stable.
List<UpNextEntry> mergeUpNext(List<List<UpNextEntry>> lists) {
  final seen = <String>{};
  final out = <(int, UpNextEntry)>[];
  for (final list in lists) {
    for (final row in list) {
      if (!seen.add(row.id)) continue;
      out.add((out.length, row));
    }
  }
  out.sort((a, b) {
    final c = a.$2.at.compareTo(b.$2.at);
    return c != 0 ? c : a.$1.compareTo(b.$1);
  });
  return [for (final r in out) r.$2];
}

/// "Today", "Tomorrow", "In 3 days" (a detail line, so in sentence case): whole calendar days from today.
String daysAway(DateTime at, DateTime now) {
  final local = at.toLocal();
  final days = DateTime(local.year, local.month, local.day).difference(DateTime(now.year, now.month, now.day)).inDays;
  return switch (days) {
    <= 0 => 'Today',
    1 => 'Tomorrow',
    _ => 'In $days days',
  };
}

// --- the month's figures and the four numbers --------------------------------------------------------------------------

/// One side's completed sessions in a window: how many, and the minutes they ran.
typedef SideTotal = ({int count, int minutes});

/// The month's held sessions, by the side the member was on: what they gave and what they received.
({SideTotal given, SideTotal received}) monthTotals(List<PairingSession> sessions) {
  SideTotal total(bool mentorSide) {
    final held = [
      for (final s in sessions)
        if (s.viewerIsMentor == mentorSide && s.status == SessionStatus.completed) s,
    ];
    return (count: held.length, minutes: held.fold(0, (n, s) => n + s.durationMin));
  }

  return (given: total(true), received: total(false));
}

/// The calendar month around [now]: its first day to the next month's.
({DateTime from, DateTime to}) monthWindow(DateTime now) =>
    (from: DateTime(now.year, now.month), to: DateTime(now.year, now.month + 1));

/// "6h", "5h 30m", "45m".
String hoursLabel(int minutes) {
  final h = minutes ~/ 60;
  final m = minutes % 60;
  if (h == 0) return '${m}m';
  return m == 0 ? '${h}h' : '${h}h ${m}m';
}

/// "today", "yesterday", "3 days ago", "1 week ago", "2 weeks ago", else the day: how long ago something was asked.
String agoLabel(DateTime at, DateTime now) {
  final days = now.difference(at).inHours ~/ 24;
  if (days <= 0) return 'today';
  if (days == 1) return 'yesterday';
  if (days < 7) return '$days days ago';
  final weeks = days ~/ 7;
  if (weeks == 1) return '1 week ago';
  if (weeks < 5) return '$weeks weeks ago';
  return dayLabel(at, now: now);
}

/// One of the four numbers at the top.
class OverviewKpi {
  const OverviewKpi({
    required this.key,
    required this.label,
    required this.value,
    required this.sub,
    this.suffix,
    this.warning = false,
    this.meter,
    this.star = false,
  });

  final String key;
  final String label;
  final String value;

  /// Words after the number: "/ 4", "Dec".
  final String? suffix;
  final String sub;
  final bool warning;

  /// 0 to 100: a meter under the number.
  final int? meter;

  /// A star after the number: the rating.
  final bool star;
}

const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

/// "Wed 9" over "Dec": a day as the Next Session figure writes it.
(String, String) _dayFigure(DateTime at) {
  final l = at.toLocal();
  return ('${_weekdays[l.weekday - 1]} ${l.day}', _months[l.month - 1]);
}

/// What the mentor side reads for the figures: the dashboard's counts, the rating and the oldest waiting request.
class MentorFigures {
  const MentorFigures({
    required this.menteesActive,
    required this.menteesCompleted,
    required this.requestsPending,
    required this.rating,
    required this.ratingCount,
    this.oldestRequestAt,
  });

  final int menteesActive;
  final int menteesCompleted;
  final int requestsPending;
  final double rating;
  final int ratingCount;
  final DateTime? oldestRequestAt;
}

/// The four numbers, for whichever sides count (the website's `useOverviewKpis`): a mentor's active mentees, pending
/// requests, sessions this month and rating; a mentee's active mentors, sessions completed, goals achieved and next
/// session; someone on both: active mentees, active mentors, sessions this month (given and received) and the next
/// session on either side. [mentor] is a mentor with a profile; [mentee] a mentee with a mentor.
List<OverviewKpi> overviewKpis({
  required bool mentor,
  required bool mentee,
  required MentorFigures? figures,
  required List<Pairing> pairings,
  required int pendingOutgoing,
  required List<UpNextEntry> upNext,
  required List<PairingSession>? month,
  required List<PairingGoal>? goals,
  required DateTime now,
}) {
  final totals = monthTotals(month ?? const []);
  final f = figures;
  final activeMentees = OverviewKpi(
    key: 'mentees',
    label: 'Active Mentees',
    value: '${f?.menteesActive ?? 0}',
    sub: '${f?.menteesCompleted ?? 0} completed',
  );
  final activeMentors = OverviewKpi(
    key: 'mentors',
    label: 'Active Mentors',
    value: '${pairings.length}',
    sub: pendingOutgoing > 0
        ? '$pendingOutgoing ${pendingOutgoing == 1 ? 'request' : 'requests'} pending'
        : 'No pending requests',
  );
  OverviewKpi nextOf(UpNextEntry? row) {
    if (row == null) {
      // A tile with no value shows an em dash, as the website's figures do (T3-15).
      return const OverviewKpi(key: 'next', label: 'Next Session', value: '—', sub: 'No session booked', warning: true);
    }
    final (day, month) = _dayFigure(row.at);
    final first = row.counterpart?.firstName ?? '';
    return OverviewKpi(
      key: 'next',
      label: 'Next Session',
      value: day,
      suffix: month,
      sub: first.isEmpty ? timeLabel(row.at) : '${timeLabel(row.at)} · with $first',
    );
  }

  if (mentor && mentee) {
    final held = totals.given.count + totals.received.count;
    return [
      activeMentees,
      activeMentors,
      OverviewKpi(
        key: 'sessions',
        label: 'Sessions This Month',
        value: '$held',
        sub: held > 0
            ? '${hoursLabel(totals.given.minutes)} given · ${hoursLabel(totals.received.minutes)} received'
            : 'No sessions completed yet this month',
      ),
      nextOf(upNext.firstOrNull),
    ];
  }

  if (mentor) {
    final req = f?.requestsPending ?? 0;
    final oldest = f?.oldestRequestAt;
    final rating = f?.rating ?? 0;
    final ratingCount = f?.ratingCount ?? 0;
    final givenMinutes = totals.given.minutes;
    final hours = givenMinutes / 60;
    final hoursText = hours.toStringAsFixed(givenMinutes % 60 == 0 ? 0 : 1);
    return [
      activeMentees,
      OverviewKpi(
        key: 'requests',
        label: 'Pending Requests',
        value: '$req',
        sub: oldest != null ? 'Oldest waiting ${agoLabel(oldest, now)}' : 'No requests awaiting your response',
        warning: req > 0,
      ),
      OverviewKpi(
        key: 'sessions',
        label: 'Sessions This Month',
        value: '${totals.given.count}',
        sub: givenMinutes > 0
            ? '$hoursText ${hours == 1 ? 'hour' : 'hours'} of mentoring completed'
            : 'No sessions completed yet this month',
      ),
      OverviewKpi(
        key: 'rating',
        label: 'Average Rating',
        value: ratingCount > 0 ? rating.toStringAsFixed(1) : '—',
        star: ratingCount > 0,
        sub: ratingCount > 0 ? 'Based on ${countLabel(ratingCount, 'review')}' : 'No ratings yet',
      ),
    ];
  }

  final mine = {for (final p in pairings) p.id};
  final ours = [
    for (final g in goals ?? const <PairingGoal>[])
      if (mine.contains(g.mentorshipId)) g,
  ];
  final achieved = ours.where((g) => g.status == GoalStatus.achieved).length;
  final open = ours.length - achieved;
  final held = pairings.fold(0, (n, p) => n + p.sessionsCount);
  final minutes = pairings.fold(0, (n, p) => n + p.totalMinutes);
  return [
    activeMentors,
    OverviewKpi(
      key: 'held',
      label: 'Sessions Completed',
      value: '$held',
      sub: held == 0 ? 'No sessions yet. Book your first.' : '${hoursLabel(minutes)} with your mentors',
    ),
    OverviewKpi(
      key: 'goals',
      label: 'Goals Achieved',
      value: goals == null ? '—' : '$achieved',
      suffix: goals != null && ours.isNotEmpty ? '/ ${ours.length}' : null,
      meter: ours.isEmpty ? null : (achieved * 100 / ours.length).round(),
      sub: open > 0 ? '$open in progress' : 'No goals outstanding',
    ),
    nextOf(upNext.where((r) => r.side == MentoringSide.mentee).firstOrNull),
  ];
}

/// The member's requests that wait on someone else (the website's `pendingOutgoing`): free requests still pending, and
/// the 1:1 sessions asked for and not booked, waiting on the mentor or held with a time set.
int pendingOutgoingOf(List<MentoringRequest>? sent, List<ServicePurchase>? sessionRequests) {
  final free = (sent ?? const <MentoringRequest>[]).where((r) => r.status == RequestStatus.pending).length;
  final asked = [
    for (final p in sessionRequests ?? const <ServicePurchase>[])
      if (p.request != null && p.booking == null) p,
  ];
  final live = asked.where(
    (p) =>
        p.status == PurchaseStatus.requested ||
        p.status == PurchaseStatus.accepted ||
        p.status == PurchaseStatus.pendingPayment,
  );
  return free + live.length;
}

/// The pairings that make the member a mentee today: theirs as the mentee, active or paused.
List<Pairing> menteePairings(List<Pairing>? all) => [
  for (final p in all ?? const <Pairing>[])
    if (!p.viewerIsMentor && p.status.live) p,
];

/// The term a pairing runs under, from [terms]: the active one, else any still open; null for free mentoring.
PlanTerm? termOf(String mentorshipId, List<PlanTerm>? terms) {
  final mine = [
    for (final t in terms ?? const <PlanTerm>[])
      if (t.mentorshipId == mentorshipId) t,
  ];
  return mine.where((t) => t.status == 'ACTIVE').firstOrNull ?? mine.where((t) => t.open).firstOrNull;
}
