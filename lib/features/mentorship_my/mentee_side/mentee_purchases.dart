/// Where everything the member bought or asked for lives on My Mentoring Sessions (contract §4.2), and the words and
/// orders its rows are drawn with (the approved design, 07–11). Pure: no widgets beyond a pill's tone.
///
/// The API's own scopes decide most of it: an open purchase (`scope=open`) is under Mentors, a closed one
/// (`scope=closed`) under Past, and a 1:1 asked for and neither booked nor paid (`requests=only`) under Requests. What
/// waits on the member is pulled to the top of Mentors, as Action Needed: a booking to pay for, a move the mentor
/// asked for, a late answer to keep or refuse, a programme the mentor accepted, and a held 1:1 they have not reviewed
/// (C8).
library;

import '../mentoring_format.dart';
import '../mentoring_models.dart';
import '../sessions/purchase_money.dart';
import '../widgets/kit.dart' show PillTone;

/// The section a purchase or a term sits in.
enum MenteeHome { requests, needs, active, past }

/// A 1:1 asked for and neither booked nor paid: a request, not a purchase (the API's `unbookedRequestWhere`).
bool isSessionRequest(ServicePurchase p) =>
    p.type == ServiceType.oneOnOne && p.booking == null && p.paidAt == null && p.request != null;

/// The mentor asked to move a booked call and waits for the member.
bool movePendingOnMe(ServicePurchase p) {
  final b = p.booking;
  return b != null && b.scheduled && b.proposedAt != null && b.proposedBy == 'MENTOR';
}

/// The member asked to move a booked call and waits for the mentor.
bool movePendingOnThem(ServicePurchase p) {
  final b = p.booking;
  return b != null && b.scheduled && b.proposedAt != null && b.proposedBy != 'MENTOR';
}

/// A 1:1 that was held and that the member has not reviewed: it asks for their hands once (C8).
bool awaitsReview(ServicePurchase p) =>
    p.status == PurchaseStatus.fulfilled && p.type == ServiceType.oneOnOne && !p.hasReview;

/// What Past Purchases says while [waiting] held 1:1 calls wait for the member's review (C8 keeps them out of it): where
/// they are, in the words the page shows, the Mentors pill and its Action Needed heading (R2-2, the second device
/// check of 10 Dec 2026: the website lists them as past purchases). Null when none waits.
String? waitingForReviewLine(int waiting) => waiting <= 0
    ? null
    : '${countLabel(waiting, 'call')} waiting for your review ${waiting == 1 ? 'is' : 'are'} under Mentors, in '
          'Action Needed.';

/// "Cancel Session" on a paid call booked and not over, however far ahead, wherever it is listed (the website's card
/// offers Cancel on every scheduled 1:1). A booking still to pay for has its own Cancel beside Pay.
bool canCancelCall(ServicePurchase p, {required DateTime now}) {
  final b = p.booking;
  return p.type == ServiceType.oneOnOne &&
      p.status == PurchaseStatus.paid &&
      b != null &&
      b.scheduled &&
      b.scheduledAt.add(Duration(minutes: b.durationMin)).isAfter(now);
}

/// "Ask to Move" on a booked call, paid or still to pay for, not started, while no move and no problem report is open:
/// the website's `scheduled && !proposedBy && !openIssue` on any 1:1, its payment status unasked. The API's
/// `proposeReschedule` takes a move on any booked 1:1 whose booking is still scheduled, CONFIRMED included, and refuses
/// one once the call has started, while a report is open, while the other side's move waits, and after two moves.
bool canAskToMove(ServicePurchase p, {required DateTime now}) {
  final b = p.booking;
  return p.type == ServiceType.oneOnOne &&
      (p.status == PurchaseStatus.paid || p.status == PurchaseStatus.confirmed) &&
      b != null &&
      b.scheduled &&
      b.proposedAt == null &&
      !p.issueOpen &&
      now.isBefore(b.scheduledAt);
}

/// Where [p] sits by its own state: a request under Requests (every state of it); a booking to pay for, a move the
/// mentor asked for, a late answer waiting on the member or a held 1:1 not reviewed under Mentors › Action Needed;
/// anything paid or being paid under Mentors › Active; everything else under Past. Which list holds a purchase is the
/// API's to say (`scope`), not this: what the API keeps open beyond these (a consultation that lapsed and is still
/// inside its late-answer window, a problem report still open) is drawn under Active by the list that holds it, and a
/// named purchase is placed by that list too (contract §4.2).
MenteeHome menteeHomeOf(ServicePurchase p) {
  if (isSessionRequest(p)) return MenteeHome.requests;
  if (p.status == PurchaseStatus.confirmed || movePendingOnMe(p) || p.lateAnswerPending || awaitsReview(p)) {
    return MenteeHome.needs;
  }
  if (p.status == PurchaseStatus.paid || p.status == PurchaseStatus.pendingPayment) return MenteeHome.active;
  return MenteeHome.past;
}

/// Where a programme or plan term lives, as the website's `usePlanTerms` sorts them: one the mentor accepted waits on
/// the member's payment; one waiting on the mentor, or running, is active; one that ended after it was paid for, or
/// that the mentor declined, is past. A term cancelled before anything was paid (withdrawn, or its payment window
/// closed) is shown nowhere on the member's side, and nor is a status the website does not list: null.
MenteeHome? termHomeOf(PlanTerm t) => switch (t.status) {
  'PENDING_PAYMENT' => MenteeHome.needs,
  'PENDING_MENTOR' || 'ACTIVE' => MenteeHome.active,
  'COMPLETED' || 'EXPIRED' || 'REFUND_DUE' || 'REFUNDED' || 'DECLINED' => MenteeHome.past,
  _ => null,
};

/// "Report a Problem" is offered on what was paid for or delivered, while no report is open: the API refuses one to
/// pay for, one pending, expired or refunded, and a second report (`reportIssue`).
bool canReportProblem(ServicePurchase p) =>
    (p.status == PurchaseStatus.paid || p.status == PurchaseStatus.fulfilled) && !p.issueOpen;

/// A time the mentor set on the member's 1:1 request, to accept or pay for: what waits on the member under Requests.
bool timeSetOnMe(ServicePurchase p) =>
    isSessionRequest(p) && (p.status == PurchaseStatus.accepted || p.status == PurchaseStatus.pendingPayment);

/// The Requests badge: what waits on the member there, a time a mentor set (decision 7, the approved design's
/// "Requests 1"). Requests waiting on a mentor are not the member's to act on, so they are not counted.
int menteeRequestsBadge(Iterable<ServicePurchase> sessionRequests) => sessionRequests.where(timeSetOnMe).length;

// --- the Requests tab ---------------------------------------------------------------------------------------------

/// My Session Requests, in the order the tab lists them: times set (the soonest reply-by first), then those waiting on
/// a mentor (newest first), then the rest, folded under Earlier (newest first).
class SessionRequestGroups {
  const SessionRequestGroups({this.timeSet = const [], this.waiting = const [], this.earlier = const []});

  final List<ServicePurchase> timeSet;
  final List<ServicePurchase> waiting;
  final List<ServicePurchase> earlier;

  bool get isEmpty => timeSet.isEmpty && waiting.isEmpty && earlier.isEmpty;

  /// "1 to answer · 1 waiting": what the badge counts, then what waits on mentors; a part with nothing is left out.
  String? get note {
    final parts = [
      if (timeSet.isNotEmpty) '${timeSet.length} to answer',
      if (waiting.isNotEmpty) '${waiting.length} waiting',
    ];
    return parts.isEmpty ? null : parts.join(' · ');
  }
}

SessionRequestGroups groupSessionRequests(Iterable<ServicePurchase> rows) {
  final asked = [
    for (final p in rows)
      if (p.request != null && p.booking == null) p,
  ];
  int newestFirst(ServicePurchase a, ServicePurchase b) => b.createdAt.compareTo(a.createdAt);
  final timeSet = [
    for (final p in asked)
      if (p.status == PurchaseStatus.accepted || p.status == PurchaseStatus.pendingPayment) p,
  ];
  timeSet.sort((a, b) {
    final x = a.request?.payBy;
    final y = b.request?.payBy;
    if (x == null && y == null) return newestFirst(a, b);
    if (x == null) return 1;
    if (y == null) return -1;
    final by = x.compareTo(y);
    return by != 0 ? by : newestFirst(a, b);
  });
  final waiting = [
    for (final p in asked)
      if (p.status == PurchaseStatus.requested) p,
  ]..sort(newestFirst);
  final earlier = [
    for (final p in asked)
      if (!timeSet.contains(p) && !waiting.contains(p)) p,
  ]..sort(newestFirst);
  return SessionRequestGroups(timeSet: timeSet, waiting: waiting, earlier: earlier);
}

/// A request's pill, in the design's words: "Time Proposed", "Payment Pending", "Requested", "Declined", "Withdrawn",
/// "Expired".
String sessionRequestPill(ServicePurchase p) => switch (p.status) {
  PurchaseStatus.cancelled => 'Withdrawn',
  _ => p.status.label,
};

// --- words --------------------------------------------------------------------------------------------------------

/// One kind, one name on every screen (R5, as the owner adopted it): "1:1 Call", "Resource", "Group Session",
/// "Written Consultation".
String purchaseKind(ServiceType t) => switch (t) {
  ServiceType.oneOnOne => '1:1 Call',
  ServiceType.resource => 'Resource',
  ServiceType.groupSession => 'Group Session',
  ServiceType.query => 'Written Consultation',
};

/// What a purchase cost, or costs: "₹1,499", "Free". Once paid it is what was paid, "Free" at ₹0 (a call a session
/// credit paid for included), as its sheet and the website's card say; until then, the price to pay.
String purchasePrice(ServicePurchase p) {
  if (purchasePaid(p)) return moneyLabel(p.pricePaisa);
  return moneyLabel(p.pricePaisa == 0 ? p.duePaisa : p.pricePaisa);
}

/// "1:1 Call with Vivek Vendor · ₹1,499", "Resource from Chetan CompanyAdmin · ₹499", "Group Session · Hosted by
/// Aarav Khanna".
String purchaseLine(ServicePurchase p) {
  final kind = purchaseKind(p.type);
  final who = p.mentor?.name;
  return switch (p.type) {
    ServiceType.groupSession => who == null ? kind : '$kind · Hosted by $who',
    ServiceType.resource => '${who == null ? kind : '$kind from $who'} · ${purchasePrice(p)}',
    _ => '${who == null ? kind : '$kind with $who'} · ${purchasePrice(p)}',
  };
}

/// "1:1 Call with Bhavna Buyer · 30 min · Video Call · ₹999": a 1:1 asked for.
String sessionRequestLine(ServicePurchase p) {
  final r = p.request;
  return [
    p.mentor == null
        ? purchaseKind(ServiceType.oneOnOne)
        : '${purchaseKind(ServiceType.oneOnOne)} with ${p.mentor!.name}',
    minutesLabel(r?.durationMin ?? 30),
    modeLabel(r?.mode ?? 'VIDEO'),
    moneyLabel(p.duePaisa),
  ].join(' · ');
}

String _first(ServicePurchase p) => p.mentor?.firstName ?? 'The mentor';

/// "Bhavna set a time: Thu 10 Dec, 6:30 PM · 30 min · Video Call. Reply by Wed 9 Dec, 9:00 AM."
String timeSetLine(ServicePurchase p, {DateTime? now}) {
  final r = p.request!;
  final at = r.scheduledAt;
  final when = at == null ? '' : whenLabel(at, now: now);
  return '${_first(p)} set a time: $when · ${minutesLabel(r.durationMin ?? 30)}'
      '${r.mode == null ? '' : ' · ${modeLabel(r.mode!)}'}.'
      '${r.payBy == null ? '' : ' Reply by ${whenLabel(r.payBy!, now: now)}.'}';
}

/// "Waiting for Hema to reply. A reply sets the time."
String waitingLine(ServicePurchase p) =>
    'Waiting for ${p.mentor?.firstName ?? 'the mentor'} to reply. A reply sets the time.';

/// "Vivek is unable to take it: Fully booked until January."
String declinedLine(ServicePurchase p) {
  final reason = (p.request?.declineReason ?? p.cancelReason)?.trim();
  return '${_first(p)} is unable to take it${reason == null || reason.isEmpty ? '.' : ': $reason'}';
}

/// "Booked for Fri 11 Dec, 5:00 PM. Payment of ₹999 is due to confirm it."
String paymentDueLine(ServicePurchase p, {DateTime? now}) {
  final at = p.booking?.scheduledAt ?? p.request?.scheduledAt;
  return '${at == null ? 'Booked.' : 'Booked for ${whenLabel(at, now: now)}.'} '
      'Payment of ${inr(p.duePaisa)} is due to confirm it.';
}

/// "Vivek asks to move this to Fri 11 Dec, 6:00 PM. “A plant shutdown moved to Wednesday.”"
String moveOnMeLine(ServicePurchase p, {DateTime? now}) {
  final b = p.booking!;
  final note = b.proposedNote?.trim();
  return '${_first(p)} asks to move this to ${whenLabel(b.proposedAt!, now: now)}.'
      '${note == null || note.isEmpty ? '' : ' “$note”'}';
}

/// "You asked to move this to Fri 11 Dec, 6:00 PM. Waiting for Vivek."
String moveOnThemLine(ServicePurchase p, {DateTime? now}) =>
    'You asked to move this to ${whenLabel(p.booking!.proposedAt!, now: now)}. '
    'Waiting for ${p.mentor?.firstName ?? 'the mentor'}.';

/// "Vivek answered after the deadline (Sat 5 Dec, 6:00 PM). If you accept the answer, the refund is cancelled. If you
/// keep the refund, you can still read the answer. Decide by Thu 10 Dec. If you do nothing, the refund stands." (the
/// website's `lateAnswerDecideBy`, the mentor by first name as every callout here names them).
String lateAnswerLine(ServicePurchase p, {DateTime? now}) {
  final by = p.lateAnswerDecisionDueAt;
  final at = p.answeredAt;
  return '${_first(p)} answered after the deadline${at == null ? '' : ' (${whenLabel(at, now: now)})'}. '
      'If you accept the answer, the refund is cancelled. If you keep the refund, you can still read the answer.'
      '${by == null ? '' : ' Decide by ${weekdayDay(by, now: now)}. If you do nothing, the refund stands.'}';
}

/// "Problem reported on 6 Dec. The ICR team is reviewing it.": a report still open.
String issueLine(ServicePurchase p, {DateTime? now}) {
  final at = p.issueReportedAt;
  return 'Problem reported${at == null ? '' : ' on ${dayLabel(at, now: now)}'}. The ICR team is reviewing it.';
}

/// "Chetan replied: “I have sent a corrected file by message.”": the mentor's answer to a report still open.
String? issueReplyLine(ServicePurchase p) {
  final note = p.issueResponseNote?.trim();
  if (!p.issueOpen || note == null || note.isEmpty) return null;
  return '${_first(p)} replied: “$note”';
}

/// What the purchase's sheet says beyond the row's facts on the member's side: the late answer waiting on them, a
/// report still open and the mentor's reply to it.
List<String> menteeSheetNotes(ServicePurchase p, {DateTime? now}) => [
  if (p.lateAnswerPending) lateAnswerLine(p, now: now),
  if (p.issueOpen) issueLine(p, now: now),
  ?issueReplyLine(p),
];

/// "Wed 9 Dec, 5:00 PM (in 2 days) · 45 min · Video Call": a booked call.
String bookedLine(PurchaseBooking b, {required DateTime now}) =>
    '${whenLabel(b.scheduledAt, now: now)} (${daysFromNow(b.scheduledAt, now: now)}) · '
    '${minutesLabel(b.durationMin)} · ${modeLabel(b.mode)}';

/// "Held 14 Nov": when a 1:1 took place, the day it was booked for, as the website's card and the sessions lists date
/// the call (a mentor may mark it held days later); without a booking, the day it was marked held.
String heldOnLine(ServicePurchase p, {DateTime? now}) {
  final at = p.booking?.scheduledAt ?? p.fulfilledAt ?? p.paidAt;
  return at == null ? 'Held' : 'Held ${dayLabel(at, now: now)}';
}

/// "Programme with Chetan CompanyAdmin · 4 sessions · ₹9,999".
String termLine(PlanTerm t) {
  final n = t.sessionsAllowance > 0 ? t.sessionsAllowance : t.steps.length;
  return [
    '${t.programme ? 'Programme' : 'Ongoing Plan'}${t.counterpart == null ? '' : ' with ${t.counterpart!.name}'}',
    if (n > 0) countLabel(n, 'session'),
    moneyLabel(t.totalPaisa),
  ].join(' · ');
}

/// The term's pill tone, in the design's colours: running mint, accepted and to pay amber, the rest (waiting on the
/// mentor included) grey.
PillTone termTone(PlanTerm t) => switch (t.status) {
  'ACTIVE' => PillTone.mint,
  'PENDING_PAYMENT' => PillTone.amber,
  _ => PillTone.grey,
};

/// "Chetan accepted. Payment of ₹9,999 starts it." / "Waiting for Chetan to accept. You pay only after they do."
String? termCallout(PlanTerm t) {
  final first = t.counterpart?.firstName ?? 'The mentor';
  return switch (t.status) {
    'PENDING_PAYMENT' => '$first accepted. Payment of ${inr(t.totalPaisa)} starts it.',
    'PENDING_MENTOR' =>
      'Waiting for ${t.counterpart?.firstName ?? 'the mentor'} to accept. You pay only after they do.',
    _ => null,
  };
}

/// "2 of 4 sessions left · ends 31 Jan 2027": what a running plan has left, as both sides write it.
String termAllowanceLine(PlanTerm t, {DateTime? now}) =>
    '${sessionsLeft(t.sessionsLeft, t.sessionsAllowance)}'
    '${t.periodEnd == null ? '' : ' · ends ${dayLabel(t.periodEnd!, now: now)}'}';

/// "Next step: Step 3 of 4 · Writing an SLA Schedule": the first step of a programme not held yet (the step a booked
/// session is for counts until it is held), its place counted by position; null when every step was held.
String? nextStepLine(PlanTerm t) {
  final steps = [...t.steps]..sort((a, b) => a.position.compareTo(b.position));
  for (var i = 0; i < steps.length; i++) {
    if (!steps[i].done) return 'Next step: Step ${i + 1} of ${steps.length} · ${steps[i].title}';
  }
  return null;
}

/// How often a free mentorship meets, as the people rows say it.
const pairingCadences = {
  'WEEKLY': 'Weekly',
  'FORTNIGHTLY': 'Every Two Weeks',
  'MONTHLY': 'Monthly',
  'ADHOC': 'As Needed',
};

/// "Free Mentorship · Monthly · Since 6 Oct", "FM Procurement Essentials · Programme · 4 sessions in order",
/// "Monthly Mentoring Plan · Ongoing Plan · ₹2,500/month".
String mentorKindLine(Pairing p, PlanTerm? term, {DateTime? now}) {
  final t = term;
  if (t == null) {
    final cadence = pairingCadences[p.cadence];
    return ['Free Mentorship', ?cadence, 'Since ${dayLabel(p.startedAt, now: now)}'].join(' · ');
  }
  if (t.programme) {
    final n = t.steps.isNotEmpty ? t.steps.length : t.sessionsAllowance;
    return '${t.title} · Programme · ${countLabel(n, 'session')} in order';
  }
  final per = t.billingPeriodMonths <= 1 ? '/month' : '/${t.billingPeriodMonths} months';
  return '${t.title} · Ongoing Plan · ${inr(t.totalPaisa)}$per';
}

/// The line under a mentor's name on My Mentors, as the website's row writes it (`useRoleLine` over `mentorPerson`):
/// their title at their company, or either alone, else their headline; null when there is none of them. A pairing's
/// mentor comes with no title, so it reads their company ("Silverline Corporate Realty") when they name one. (The
/// website's last resort, "Mentee", is a mentee's word and is not used under a mentor.)
String? mentorRoleLine({String? title, String? company, String? headline}) {
  String? clean(String? s) {
    final t = s?.trim();
    return t == null || t.isEmpty ? null : t;
  }

  final role = clean(title);
  final at = clean(company);
  if (role != null && at != null) return '$role at $at';
  return role ?? at ?? clean(headline);
}

/// "2 sessions held · 2 hr", or "No sessions held yet".
String heldLine(Pairing p) => p.sessionsCount == 0
    ? 'No sessions held yet'
    : '${countLabel(p.sessionsCount, 'session')} held · ${minutesLabel(p.totalMinutes)}';

/// "Next: Mon 7 Dec, 7:30 PM (today)".
String nextSessionLine(DateTime at, {required DateTime now}) =>
    'Next: ${whenLabel(at, now: now)} (${daysFromNow(at, now: now)})';

/// The member's mentors, the one with the soonest session first; those with none last, by name.
List<Pairing> soonestFirst(Iterable<Pairing> rows, DateTime? Function(Pairing p) next) {
  final list = [...rows];
  list.sort((a, b) {
    final x = next(a);
    final y = next(b);
    if (x != null && y != null) return x.compareTo(y);
    if (x != null) return -1;
    if (y != null) return 1;
    return a.counterpart.name.compareTo(b.counterpart.name);
  });
  return list;
}

// --- a group seat -------------------------------------------------------------------------------------------------

/// "Group Session · Hosted by Aarav Khanna · 2 hr · Video Call".
String seatLine(GroupSession s) =>
    'Group Session · Hosted by ${s.host.name} · ${minutesLabel(s.durationMin)} · ${modeLabel(s.mode)}';

/// "Day 2: Sat 12 Dec, 10:00 AM": the next day of a series not over yet (its last once every day is); a session of
/// one day reads its time alone.
String seatWhenLine(GroupSession s, {required DateTime now}) {
  final days = [...s.occurrences]..sort((a, b) => a.seq.compareTo(b.seq));
  if (days.length <= 1) return whenLabel(days.isEmpty ? s.scheduledAt : days.single.scheduledAt, now: now);
  final next = days.firstWhere(
    (o) => o.status != 'CANCELLED' && o.scheduledAt.add(Duration(minutes: o.durationMin)).isAfter(now),
    orElse: () => days.last,
  );
  return 'Day ${next.seq}: ${whenLabel(next.scheduledAt, now: now)}';
}

// --- goals --------------------------------------------------------------------------------------------------------

/// Open goals by target date (none last), the ones still worked towards.
List<PairingGoal> openGoals(Iterable<PairingGoal> goals) {
  final open = [
    for (final g in goals)
      if (g.status == GoalStatus.open) g,
  ];
  open.sort((a, b) {
    final x = a.targetDate;
    final y = b.targetDate;
    if (x != null && y != null) return x.compareTo(y);
    if (x != null) return -1;
    if (y != null) return 1;
    return a.title.compareTo(b.title);
  });
  return open;
}

/// Goals achieved (newest first), then those dropped: the Finished or Dropped fold.
List<PairingGoal> finishedGoals(Iterable<PairingGoal> goals) {
  final achieved = [
    for (final g in goals)
      if (g.status == GoalStatus.achieved) g,
  ]..sort((a, b) => (b.achievedAt ?? DateTime(0)).compareTo(a.achievedAt ?? DateTime(0)));
  final dropped = [
    for (final g in goals)
      if (g.status == GoalStatus.dropped) g,
  ];
  return [...achieved, ...dropped];
}

// --- the matching profile -----------------------------------------------------------------------------------------

/// One of the six things mentors are matched on, as the website counts them (`signalsFor`), with what the member gave.
class MatchingCriterion {
  const MatchingCriterion(this.label, {required this.met, required this.value});

  final String label;
  final bool met;

  /// What the member gave ("Mid Career", "3 areas", "Added"), or "Not Added".
  final String value;
}

const notAdded = 'Not Added';

List<MatchingCriterion> matchingCriteria(MenteeIntent? intent, MatchingFacts? facts) {
  final stage = intent?.careerStage ?? '';
  final areas = intent?.focusAreas ?? const <String>[];
  // The intent carries it since the sheet sets it; the matching facts read the same record, for when it failed.
  final certification = (intent?.targetCertification ?? facts?.targetCertification)?.trim() ?? '';
  final cadence = intent?.cadence ?? '';
  final objective = intent?.goalSummary?.trim() ?? '';
  final phone = facts?.hasPhone ?? false;
  return [
    MatchingCriterion(
      'Career Stage',
      met: stage.isNotEmpty,
      value: stage.isEmpty ? notAdded : careerStages[stage] ?? stage,
    ),
    MatchingCriterion(
      'Mentoring Goals',
      met: areas.isNotEmpty,
      value: areas.isEmpty ? notAdded : countLabel(areas.length, 'area'),
    ),
    MatchingCriterion(
      'Target Certification',
      met: certification.isNotEmpty,
      value: certification.isEmpty ? notAdded : certification,
    ),
    MatchingCriterion(
      'Meeting Frequency',
      met: cadence.isNotEmpty,
      value: cadence.isEmpty ? notAdded : cadences[cadence] ?? cadence,
    ),
    MatchingCriterion('My Objective', met: objective.isNotEmpty, value: objective.isEmpty ? notAdded : 'Added'),
    MatchingCriterion('Mobile Number', met: phone, value: phone ? 'Added' : notAdded),
  ];
}
