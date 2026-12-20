/// What waits on the member as a mentor, and where a named record lives on My Mentor Engagements (contract §3.2,
/// §3.6): **Action Needed** (the Requests badge, the drawer's count and the Dashboard's Requests line), **Awaiting
/// Their Reply** and the last answered requests to be mentored, each built from the four reads the website's
/// `dueItems` and `waitingItems` read (`mentor/work/model.ts`): requests to be mentored, the open sales, the sold plan
/// terms and the hosted group sessions. Pure, but for the two loaders at the foot ([countMentorAsks],
/// [loadMentorGlance]), which read those four through the API and nothing else.
library;

import '../../../core/api/api_client.dart';
import '../../mentor_desk/mentor_desk_models.dart';
import '../../mentor_desk/mentor_desk_repository.dart';
import '../mentoring_clock.dart';
import '../mentoring_format.dart';
import '../mentoring_models.dart';
import '../sessions/purchase_money.dart';
import '../sessions/session_items.dart';
import '../sessions/sessions_feed.dart';
import '../sessions/sides.dart';
import '../widgets/kit.dart' show PillTone;

// --- the website's clocks (`@icr/shared`) -----------------------------------------------------------------------

/// A 1:1 session asked for expires this long after it was asked (or after the mentee sent a set time back).
const serviceRequestTtlDays = 7;

/// A programme or plan request expires this long after it was made.
const planRequestTtlDays = 21;

/// An accepted programme lapses this long after the mentor accepted it, unless it is paid.
const planPaymentTtlDays = 7;

/// A call nobody closed settles as held this long after its end.
const sessionAutoCloseHours = 6;

/// The person a missed session was reported against may answer for this long.
const noShowObjectionHours = 48;

/// How many answered requests to be mentored the Requests tab keeps (C15).
const recentlyAnsweredLimit = 5;

// --- Action Needed --------------------------------------------------------------------------------------------------

/// The design's eight kinds of thing that wait on the mentor (C7: written consultations and late answers are left out,
/// the app has no answering flow for them).
enum MentorAskKind {
  mentoringRequest('Mentoring Request'),
  sessionRequest('Session Request'),
  programmeRequest('Programme Request'),
  moveRequested('Move Requested'),
  problemReported('Problem Reported'),
  callToClose('Call to Close'),
  attendanceToRecord('Attendance to Record'),
  missedSessionReported('Missed Session Reported');

  const MentorAskKind(this.label);
  final String label;
}

/// One row of Action Needed: what it is, its key (`preq:<id>`, `sreq:<id>`, `req:<id>`, `move:<id>`, `issue:<id>`,
/// `call:<id>`, `grp:<id>`, `noshow:<id>`), who asks, the clock that orders it, and the record behind it.
class MentorAsk {
  const MentorAsk({
    required this.kind,
    required this.key,
    this.person,
    this.deadline,
    this.urgent = false,
    this.request,
    this.sold,
    this.term,
    this.group,
  });

  final MentorAskKind kind;
  final String key;
  final Person? person;

  /// What orders it (soonest first); drawn for some kinds ([deadlineLine]).
  final DateTime? deadline;

  /// A problem or a missed-session report: before everything else.
  final bool urgent;
  final MentoringRequest? request;
  final SoldRow? sold;
  final PlanTerm? term;
  final GroupSession? group;

  /// The id of the record behind it: the request, the sale, the term or the group session.
  String get recordId => request?.id ?? sold?.id ?? term?.id ?? group!.id;

  /// The kind on the name line: "Plan Request" for an ongoing plan, else the kind's own word.
  String get kindLabel =>
      kind == MentorAskKind.programmeRequest && term != null && !term!.programme ? 'Plan Request' : kind.label;

  /// The deadline as the row's last fact (the design never puts it at the right edge): "Expires Sun 13 Dec if not
  /// answered", "Settles Mon 7 Dec, 4:45 PM", "Answer by Wed 9 Dec, 9:00 AM"; null for a kind that draws none.
  String? deadlineLine(DateTime now) {
    final d = deadline;
    if (d == null) return null;
    return switch (kind) {
      MentorAskKind.mentoringRequest ||
      MentorAskKind.sessionRequest ||
      MentorAskKind.programmeRequest => 'Expires ${weekdayDay(d, now: now)} if not answered',
      MentorAskKind.callToClose => 'Settles ${whenLabel(d, now: now)}',
      MentorAskKind.missedSessionReported => 'Answer by ${whenLabel(d, now: now)}',
      _ => null,
    };
  }
}

// --- Awaiting Their Reply -------------------------------------------------------------------------------------------

/// What the mentor did their part of and now waits on the other person for.
enum MentorWaitKind { heldTime, movedByMe, paymentDue, unpaidTerm }

/// One row of Awaiting Their Reply. Keys: `held:<id>`, `offer:<id>`, `due:<id>`, `unpaid:<id>`.
class MentorWait {
  const MentorWait({required this.kind, required this.key, this.person, required this.at, this.sold, this.term});

  final MentorWaitKind kind;
  final String key;
  final Person? person;

  /// What orders it (soonest first): the answer-by time, the booked time, or when an unpaid term lapses.
  final DateTime at;
  final SoldRow? sold;
  final PlanTerm? term;

  String get recordId => sold?.id ?? term!.id;

  /// The kind on the name line.
  String get kindLabel => switch (kind) {
    MentorWaitKind.heldTime => 'Session Request',
    MentorWaitKind.movedByMe || MentorWaitKind.paymentDue => '1:1 Call',
    MentorWaitKind.unpaidTerm => term != null && !term!.programme ? 'Plan Request' : 'Programme Request',
  };

  /// A time set that the mentee is paying for already waits on the payment, not on an answer.
  bool get _paying => sold?.purchase.status == PurchaseStatus.pendingPayment;

  /// The pill at the right of the name.
  String get pillLabel => switch (kind) {
    MentorWaitKind.heldTime => _paying ? PurchaseStatus.pendingPayment.label : 'Awaiting Answer',
    MentorWaitKind.movedByMe => 'New Time Requested',
    MentorWaitKind.paymentDue || MentorWaitKind.unpaidTerm => 'Payment Due',
  };

  PillTone get pillTone => switch (kind) {
    MentorWaitKind.heldTime || MentorWaitKind.movedByMe => PillTone.grey,
    MentorWaitKind.paymentDue || MentorWaitKind.unpaidTerm => PillTone.amber,
  };

  /// The row's last fact: "They answer by Wed 9 Dec, 9:00 AM", "Expires if not paid by Fri 11 Dec"; null for none.
  String? deadlineLine(DateTime now) => switch (kind) {
    MentorWaitKind.heldTime => switch (sold?.purchase.request?.payBy) {
      final DateTime by => '${_paying ? 'They pay by' : 'They answer by'} ${whenLabel(by, now: now)}',
      null => null,
    },
    MentorWaitKind.unpaidTerm => 'Expires if not paid by ${weekdayDay(at, now: now)}',
    _ => null,
  };
}

/// What the Requests tab lists; [count] is the badge.
class MentorRequestsModel {
  const MentorRequestsModel({this.actionNeeded = const [], this.awaiting = const [], this.recentlyAnswered = const []});

  final List<MentorAsk> actionNeeded;
  final List<MentorWait> awaiting;

  /// The last answered requests to be mentored, newest first, at most [recentlyAnsweredLimit] (the "Earlier" fold).
  final List<MentoringRequest> recentlyAnswered;

  int get count => actionNeeded.length;
}

DateTime _end(PurchaseBooking b) => b.scheduledAt.add(Duration(minutes: b.durationMin));

/// The website's `canObjectNoShow` for the mentor: a missed session reported against them (MENTOR, or BOTH and reported
/// by someone else), neither answered nor settled, inside [noShowObjectionHours] of the report.
bool canAnswerNoShow(PurchaseBooking b, {String? viewerId, required DateTime now}) {
  final reportedAt = b.noShowReportedAt;
  if (b.status != 'NO_SHOW' || reportedAt == null) return false;
  final against = b.noShowBy == 'BOTH' ? b.noShowReportedById != viewerId : b.noShowBy == 'MENTOR';
  if (!against || b.noShowObjectedAt != null || b.noShowResolvedAt != null) return false;
  return !now.isAfter(reportedAt.add(const Duration(hours: noShowObjectionHours)));
}

/// Action Needed (the eight kinds, urgent first, then by the soonest deadline, then those without one), Awaiting Their
/// Reply (soonest first) and the answered requests to be mentored, from the four reads. [viewerId] tells a missed
/// session both people missed, reported by the mentor themselves, from one reported against them.
MentorRequestsModel buildMentorRequests({
  required List<MentoringRequest> incoming,
  required List<SoldRow> sold,
  required List<PlanTerm> terms,
  required List<GroupSession> hosted,
  required DateTime now,
  String? viewerId,
}) {
  final asks = <MentorAsk>[];

  for (final r in incoming) {
    if (r.status != RequestStatus.pending) continue;
    asks.add(
      MentorAsk(
        kind: MentorAskKind.mentoringRequest,
        key: 'preq:${r.id}',
        person: r.mentee,
        deadline: r.expiresAt,
        request: r,
      ),
    );
  }

  for (final r in sold) {
    final p = r.purchase;
    final b = p.booking;
    if (r.sessionRequest) {
      // The clock starts again when the mentee sends a set time back.
      asks.add(
        MentorAsk(
          kind: MentorAskKind.sessionRequest,
          key: 'sreq:${r.id}',
          person: p.buyer,
          deadline: (r.timeDeclinedAt ?? p.createdAt).add(const Duration(days: serviceRequestTtlDays)),
          sold: r,
        ),
      );
    }
    if (r.moveAskedByBuyer && _end(b!).isAfter(now)) {
      asks.add(
        MentorAsk(
          kind: MentorAskKind.moveRequested,
          key: 'move:${r.id}',
          person: p.buyer,
          deadline: b.scheduledAt,
          sold: r,
        ),
      );
    }
    if (r.openIssue) {
      asks.add(
        MentorAsk(kind: MentorAskKind.problemReported, key: 'issue:${r.id}', person: p.buyer, urgent: true, sold: r),
      );
    }
    if (r.bookedCall && !_end(b!).isAfter(now)) {
      asks.add(
        MentorAsk(
          kind: MentorAskKind.callToClose,
          key: 'call:${r.id}',
          person: p.buyer,
          deadline: _end(b).add(const Duration(hours: sessionAutoCloseHours)),
          sold: r,
        ),
      );
    }
    if (p.type == ServiceType.oneOnOne && b != null && canAnswerNoShow(b, viewerId: viewerId, now: now)) {
      asks.add(
        MentorAsk(
          kind: MentorAskKind.missedSessionReported,
          key: 'noshow:${r.id}',
          person: p.buyer,
          deadline: b.noShowReportedAt!.add(const Duration(hours: noShowObjectionHours)),
          urgent: true,
          sold: r,
        ),
      );
    }
  }

  for (final t in terms) {
    if (t.status != 'PENDING_MENTOR') continue;
    asks.add(
      MentorAsk(
        kind: MentorAskKind.programmeRequest,
        key: 'req:${t.id}',
        person: t.counterpart,
        deadline: t.createdAt.add(const Duration(days: planRequestTtlDays)),
        term: t,
      ),
    );
  }

  // A paid group's days already over whose attendance nobody recorded: its seats settle only once the final day's is.
  for (final g in hosted) {
    if (g.pricePaisa == null || g.status != 'SCHEDULED') continue;
    final ended = [
      for (final o in groupDays(g))
        if (o.status == 'SCHEDULED' && !o.scheduledAt.add(Duration(minutes: o.durationMin)).isAfter(now)) o,
    ];
    if (ended.isEmpty) continue;
    final last = ended.last;
    asks.add(
      MentorAsk(
        kind: MentorAskKind.attendanceToRecord,
        key: 'grp:${g.id}',
        deadline: last.scheduledAt
            .add(Duration(minutes: last.durationMin))
            .add(const Duration(hours: sessionAutoCloseHours)),
        group: g,
      ),
    );
  }

  asks.sort(_byUrgency);

  final waits = <MentorWait>[
    for (final r in sold) ...[
      if (r.timeHeld)
        MentorWait(
          kind: MentorWaitKind.heldTime,
          key: 'held:${r.id}',
          person: r.purchase.buyer,
          at: r.purchase.request!.payBy ?? r.purchase.request!.scheduledAt ?? r.purchase.createdAt,
          sold: r,
        ),
      if (r.moveAskedByMentor)
        MentorWait(
          kind: MentorWaitKind.movedByMe,
          key: 'offer:${r.id}',
          person: r.purchase.buyer,
          at: r.purchase.booking!.scheduledAt,
          sold: r,
        ),
      // Held and accepted, the payment still to come (the website's `payment-due`).
      if (r.purchase.status == PurchaseStatus.confirmed && r.purchase.booking?.status == 'COMPLETED')
        MentorWait(
          kind: MentorWaitKind.paymentDue,
          key: 'due:${r.id}',
          person: r.purchase.buyer,
          at: r.purchase.booking!.scheduledAt,
          sold: r,
        ),
    ],
    for (final t in terms)
      if (t.status == 'PENDING_PAYMENT')
        MentorWait(
          kind: MentorWaitKind.unpaidTerm,
          key: 'unpaid:${t.id}',
          person: t.counterpart,
          at: (t.decidedAt ?? t.createdAt).add(const Duration(days: planPaymentTtlDays)),
          term: t,
        ),
  ]..sort((a, b) => a.at != b.at ? a.at.compareTo(b.at) : a.key.compareTo(b.key));

  final answered = [
    for (final r in incoming)
      if (r.status != RequestStatus.pending) r,
  ]..sort((a, b) => (b.respondedAt ?? b.createdAt).compareTo(a.respondedAt ?? a.createdAt));

  return MentorRequestsModel(
    actionNeeded: asks,
    awaiting: waits,
    recentlyAnswered: answered.take(recentlyAnsweredLimit).toList(),
  );
}

/// Urgent first; then the soonest deadline, those without one after; ties by kind, then key.
int _byUrgency(MentorAsk a, MentorAsk b) {
  if (a.urgent != b.urgent) return a.urgent ? -1 : 1;
  final da = a.deadline;
  final db = b.deadline;
  if (da != null && db != null) {
    final c = da.compareTo(db);
    if (c != 0) return c;
  } else if (da != null) {
    return -1;
  } else if (db != null) {
    return 1;
  }
  final k = a.kind.index.compareTo(b.kind.index);
  return k != 0 ? k : a.key.compareTo(b.key);
}

/// Every day of a group session (one for a session listed with none).
List<GroupOccurrence> groupDays(GroupSession g) => g.occurrences.isNotEmpty
    ? g.occurrences
    : [GroupOccurrence(id: g.id, seq: 1, scheduledAt: g.scheduledAt, durationMin: g.durationMin, status: g.status)];

// --- words the rows share -------------------------------------------------------------------------------------------

/// What a sale's money says on its row: "₹1,499 Paid", "Free", or the price still to pay ("₹999") while a booked call
/// waits for its payment. A sale a session credit paid for, in whole or in part, is worth its list price ("₹500 Paid",
/// "Paid" where the sale does not carry it), as on Past Engagements; one a code took to ₹0 is free.
String soldPriceWords(ServicePurchase p) {
  if (paidWithCredit(p)) {
    final worth = creditedValuePaisa(p);
    return worth == null ? 'Paid' : '${inr(worth)} Paid';
  }
  if (p.status == PurchaseStatus.confirmed) return p.duePaisa == 0 ? 'Free' : inr(p.duePaisa);
  return p.pricePaisa == 0 ? 'Free' : '${inr(p.pricePaisa)} Paid';
}

/// What a term costs: a programme's price, or an ongoing plan's per month ("₹2,500/month", "₹6,000/3 months").
String planPriceWords(PlanTerm t) {
  if (t.programme) return moneyLabel(t.totalPaisa);
  return t.billingPeriodMonths > 1
      ? '${inr(t.totalPaisa)}/${t.billingPeriodMonths} months'
      : '${inr(t.totalPaisa)}/month';
}

/// "Monthly", "Every Two Weeks": a pairing's agreed cadence, as the design writes it.
const mentoringCadences = <String, String>{
  'WEEKLY': 'Weekly',
  'FORTNIGHTLY': 'Every Two Weeks',
  'MONTHLY': 'Monthly',
  'ADHOC': 'As Needed',
};

// --- where a named record lives ----------------------------------------------------------------------------------------

/// A fold a named row may sit inside: the answered requests on Requests, the finished mentees on Mentees.
enum MentorFold { recentlyAnswered, finished }

/// What the screen holds when it decides where a notice's or a link's record is.
class MentorEngagementsSnapshot {
  const MentorEngagementsSnapshot({
    this.incoming = const [],
    this.sold = const [],
    this.terms = const [],
    this.hosted = const [],
    this.roster = const [],
    this.pairings = const [],
    required this.now,
    this.viewerId,
  });

  final List<MentoringRequest> incoming;
  final List<SoldRow> sold;
  final List<PlanTerm> terms;
  final List<GroupSession> hosted;

  /// The live pairings as mentor (`GET /mentorship/mentors/me/roster`).
  final List<Pairing> roster;

  /// Every pairing, either side (`GET /mentorship/mine`).
  final List<Pairing> pairings;
  final DateTime now;
  final String? viewerId;

  MentorRequestsModel get requests =>
      buildMentorRequests(incoming: incoming, sold: sold, terms: terms, hosted: hosted, now: now, viewerId: viewerId);
}

/// The tab a record opens on, the fold it sits in, and whether the snapshot held it at all (when it did not, the
/// screen reads the purchase: a closed sale is on Past).
class MentorFocus {
  const MentorFocus(this.tab, {this.fold, this.found = true});

  final MentorTab tab;
  final MentorFold? fold;
  final bool found;
}

/// Requests while anything waits on the mentor, else Mentees (decision 6).
MentorTab defaultMentorTab(MentorRequestsModel requests) => requests.count > 0 ? MentorTab.requests : MentorTab.mentees;

const _endedTerms = {'COMPLETED', 'EXPIRED', 'REFUND_DUE', 'REFUNDED', 'CANCELLED', 'DECLINED'};

/// A plan term that has closed, paid for or not: what Mentees lists under Past Plans (the website's `isClosedTerm`,
/// `CLOSED_TERMS`).
bool isClosedTerm(PlanTerm t) => _endedTerms.contains(t.status);

/// Where [focusId] lives (contract §3.2): a request to be mentored, pending or answered; a sale in Action Needed or
/// Awaiting Their Reply (or an ask's own key, `move:<id>`); a booked call; a plan term; a pairing; a hosted group
/// session. Anything else is not found, on the default tab.
MentorFocus mentorFocusOf(String focusId, MentorEngagementsSnapshot s) {
  final model = s.requests;
  for (final r in s.incoming) {
    if (r.id != focusId) continue;
    return r.status == RequestStatus.pending
        ? const MentorFocus(MentorTab.requests)
        : const MentorFocus(MentorTab.requests, fold: MentorFold.recentlyAnswered);
  }
  if (model.actionNeeded.any((a) => a.key == focusId || a.recordId == focusId) ||
      model.awaiting.any((w) => w.key == focusId || w.recordId == focusId)) {
    return const MentorFocus(MentorTab.requests);
  }
  for (final r in s.sold) {
    if (r.id == focusId && r.bookedCall) return const MentorFocus(MentorTab.upcoming);
  }
  for (final t in s.terms) {
    if (t.id != focusId) continue;
    if (t.status == 'PENDING_MENTOR' || t.status == 'PENDING_PAYMENT') return const MentorFocus(MentorTab.requests);
    if (_endedTerms.contains(t.status)) return const MentorFocus(MentorTab.mentees, fold: MentorFold.finished);
    return const MentorFocus(MentorTab.mentees);
  }
  if (s.roster.any((p) => p.id == focusId)) return const MentorFocus(MentorTab.mentees);
  for (final p in s.pairings) {
    if (p.id != focusId || !p.viewerIsMentor) continue;
    return p.status.live
        ? const MentorFocus(MentorTab.mentees)
        : const MentorFocus(MentorTab.mentees, fold: MentorFold.finished);
  }
  for (final g in s.hosted) {
    if (g.id != focusId) continue;
    return MentorFocus(
      model.actionNeeded.any((a) => a.kind == MentorAskKind.attendanceToRecord && a.recordId == g.id)
          ? MentorTab.requests
          : MentorTab.upcoming,
    );
  }
  return MentorFocus(defaultMentorTab(model), found: false);
}

/// The tab [focusId] opens on (the default tab for a record the snapshot does not hold).
MentorTab mentorTabFor(String focusId, MentorEngagementsSnapshot snapshot) => mentorFocusOf(focusId, snapshot).tab;

/// A sale that has closed and that the mentor's Past Engagements lists: not open, and not a request declined or
/// withdrawn before anyone paid (the API's `scope=closed` for a seller).
bool isClosedSale(ServicePurchase p) => !p.status.open && !(p.request != null && p.paidAt == null);

// --- for the drawer and the Dashboard (S3) ------------------------------------------------------------------------------

/// What the Mentor Dashboard shows of My Mentor Engagements: the Requests count and the mentor's next session (C16).
class MentorGlance {
  const MentorGlance({required this.asks, this.next});

  final int asks;
  final SessionItem? next;
}

Future<T> _quiet<T>(Future<T> Function() read, T empty) async {
  try {
    return await read();
  } catch (_) {
    return empty;
  }
}

typedef _AskReads = ({MentorRequestsModel model, SessionSources sources});

Future<_AskReads> _readAsks(MentorDeskRepository repo, {String? viewerId, required DateTime now}) async {
  final reads = await Future.wait<Object>([
    _quiet(repo.mentoring.requestsReceived, const <MentoringRequest>[]),
    _quiet(repo.sold, const <SoldRow>[]),
    _quiet(repo.soldTerms, const <PlanTerm>[]),
    _quiet(repo.mentoring.hostedGroupSessions, const <GroupSession>[]),
  ]);
  final sold = reads[1] as List<SoldRow>;
  final terms = reads[2] as List<PlanTerm>;
  final hosted = reads[3] as List<GroupSession>;
  return (
    model: buildMentorRequests(
      incoming: reads[0] as List<MentoringRequest>,
      sold: sold,
      terms: terms,
      hosted: hosted,
      now: now,
      viewerId: viewerId,
    ),
    sources: SessionSources(purchases: [for (final r in sold) r.purchase], terms: terms, groups: hosted),
  );
}

/// The Requests badge's number, for the drawer's My Mentor Engagements row: the same four reads the screen makes
/// (requests to be mentored, the open sales, the sold terms, the hosted group sessions), so the two always agree. A
/// read that fails counts as empty, as it does on the screen; this never throws.
Future<int> countMentorAsks(ApiClient api, {String? viewerId, DateTime? now}) async => (await _readAsks(
  MentorDeskRepository(api: api),
  viewerId: viewerId,
  now: now ?? mentoringNow(),
)).model.count;

/// The Requests count and the mentor's next session (C16: the earliest row of the mentor side's Upcoming that is
/// scheduled or in progress; a session where the member is the mentee never counts), for the Mentor Dashboard.
Future<MentorGlance> loadMentorGlance(ApiClient api, {String? viewerId, DateTime? now}) async {
  final repo = MentorDeskRepository(api: api);
  final read = await _readAsks(repo, viewerId: viewerId, now: now ?? mentoringNow());
  final feed = SessionsFeed(repo.mentoring, side: MentoringSide.mentor, now: now == null ? null : () => now);
  try {
    await feed.ensureUpcoming();
    return MentorGlance(asks: read.model.count, next: feed.nextScheduled(read.sources));
  } finally {
    feed.dispose();
  }
}
