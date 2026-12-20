/// The Hire screens' rules, pure: what a panel row offers, what the Hire dashboard says needs the member, and the
/// interviewer dashboard's figures for a period. Each copies the website's (`manage/interviews/page.tsx`,
/// `features/jobs/interviewPlace.ts`, `HireDashboard.tsx`, `HiringManagerDashboard.tsx`, `RangeSelector.tsx`).
library;

import 'hire_models.dart';
import 'hire_words.dart';

const _day = Duration(days: 1);

/// The round has not started yet: strictly after [now], as the website's row reads it.
bool isUpcoming(PanelInterview iv, DateTime now) => iv.scheduledAt.isAfter(now);

/// The status the chip shows: a round whose scorecard is in reads Completed while the row still says SCHEDULED
/// (only SCHEDULED, never RESCHEDULED); otherwise the row's own status.
String shownStatus(PanelInterview iv) => iv.feedbackGiven && iv.status == 'SCHEDULED' ? 'COMPLETED' : iv.status;

/// What a panel row shows about the person's scorecard.
enum PanelState {
  /// "Feedback Submitted".
  feedbackSubmitted,

  /// "Scorecard Opens After the Interview": the round is to come.
  scorecardOpens,

  /// "Give Feedback": the round has started and the scorecard is not in.
  giveFeedback,

  /// Nothing: a cancelled round with no scorecard.
  none,
}

PanelState panelState(PanelInterview iv, DateTime now) {
  if (iv.feedbackGiven) return PanelState.feedbackSubmitted;
  final upcoming = isUpcoming(iv, now);
  if (upcoming || iv.cancelled) return iv.cancelled ? PanelState.none : PanelState.scorecardOpens;
  return PanelState.giveFeedback;
}

/// "Join Meeting": a link, a round still to come, not cancelled.
bool canJoin(PanelInterview iv, DateTime now) => iv.meetingLink != null && isUpcoming(iv, now) && !iv.cancelled;

/// The office address of an in-person round (trimmed, its lines kept); null for any other kind.
String? interviewAddress(PanelInterview iv) {
  if (iv.mode != 'IN_PERSON') return null;
  final a = iv.location?.trim() ?? '';
  return a.isEmpty ? null : a;
}

/// Where "Open in Google Maps" goes for an in-person round: the link the recruiter pasted, else a search for the
/// address, else nothing.
String? interviewMapUrl(PanelInterview iv) {
  if (iv.mode != 'IN_PERSON') return null;
  final link = iv.mapLink?.trim() ?? '';
  if (link.isNotEmpty) return link;
  final address = interviewAddress(iv);
  return address == null ? null : 'https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent(address)}';
}

/// "Open in Google Maps" shows for a round still to come and not cancelled.
bool canOpenMap(PanelInterview iv, DateTime now) => interviewMapUrl(iv) != null && isUpcoming(iv, now) && !iv.cancelled;

/// The rounds to come (not cancelled, at or after [now]), soonest first.
List<PanelInterview> upcomingOf(List<PanelInterview> rows, DateTime now) =>
    rows.where((i) => !i.cancelled && !i.scheduledAt.isBefore(now)).toList()
      ..sort((a, b) => a.scheduledAt.compareTo(b.scheduledAt));

/// The rounds in the next 24 hours: from [now] (counted) to 24 hours later (not counted), soonest first.
List<PanelInterview> dueTodayOf(List<PanelInterview> rows, DateTime now) =>
    upcomingOf(rows, now).where((i) => i.scheduledAt.difference(now) < _day).toList();

/// The rounds held with no scorecard from the person (not cancelled, before [now]), in the API's order, so the
/// first is the oldest.
List<PanelInterview> awaitingFeedbackOf(List<PanelInterview> rows, DateTime now) =>
    rows.where((i) => !i.cancelled && i.scheduledAt.isBefore(now) && !i.feedbackGiven).toList();

/// What a row of Needs You opens.
enum HireNeedKind { newApplications, interviewsToday, feedbackDue, verifyCompany }

/// One row of Needs You.
class HireNeed {
  const HireNeed({required this.kind, required this.text, required this.action, this.meta, this.interviewId});

  final HireNeedKind kind;
  final String text;

  /// A second, quieter line ("First at 3:30 PM").
  final String? meta;
  final String action;

  /// The interview Give Feedback opens.
  final String? interviewId;

  /// The website's test id: `need-<id>`.
  String get id => switch (kind) {
    HireNeedKind.newApplications => 'new-applications',
    HireNeedKind.interviewsToday => 'interviews-today',
    HireNeedKind.feedbackDue => 'feedback-due',
    HireNeedKind.verifyCompany => 'verify-company',
  };

  /// A row that warns (amber) rather than informs (blue).
  bool get warning => kind != HireNeedKind.interviewsToday;
}

/// What is waiting on the member, most urgent first: new applications, rounds in the next 24 hours, scorecards owed,
/// and, for a company admin whose company is not verified, the verification.
List<HireNeed> hireNeeds(HireViewer viewer, int? newApplications, List<PanelInterview>? interviews, DateTime now) {
  final rows = interviews ?? const <PanelInterview>[];
  final today = dueTodayOf(rows, now);
  final awaiting = awaitingFeedbackOf(rows, now);
  final applications = newApplications ?? 0;
  return [
    if (applications > 0)
      HireNeed(kind: HireNeedKind.newApplications, text: newApplicationsNeed(applications), action: reviewAction),
    if (today.isNotEmpty)
      HireNeed(
        kind: HireNeedKind.interviewsToday,
        text: interviewsTodayNeed(today.length),
        meta: firstAt(today.first.scheduledAt),
        action: openAction,
      ),
    if (awaiting.isNotEmpty)
      HireNeed(
        kind: HireNeedKind.feedbackDue,
        text: feedbackDueNeed(awaiting.length),
        action: giveFeedback,
        interviewId: awaiting.first.id,
      ),
    if (viewer.isCompanyAdmin && viewer.hasCompany && viewer.verified == false)
      HireNeed(kind: HireNeedKind.verifyCompany, text: verifyCompanyNeed(viewer.companyName), action: verifyNowAction),
  ];
}

// --- the interviewer's period --------------------------------------------------------------------------------------

/// The periods the interviewer dashboard offers (`RangeSelector`'s options).
enum HireRange {
  days7('Last 7 Days', 7),
  days30('Last 30 Days', 30),
  days90('Last 90 Days', 90),
  months12('Last 12 Months', 365),
  custom(customEllipsis, 30);

  const HireRange(this.label, this.days);
  final String label;
  final int days;
}

/// The chosen period: a preset counting back from now, or a pair of days.
class HirePeriod {
  const HirePeriod(this.range, {this.from, this.to});

  const HirePeriod.custom(DateTime this.from, DateTime this.to) : range = HireRange.custom;

  /// Last 7 days, the website's default.
  static const initial = HirePeriod(HireRange.days7);

  final HireRange range;
  final DateTime? from;
  final DateTime? to;

  /// The pill's words: the preset's, or "1 Oct 2026 – 31 Oct 2026".
  String get label {
    final f = from, t = to;
    if (range == HireRange.custom && f != null && t != null) return customLabel(f, t);
    return range == HireRange.custom ? 'Custom' : range.label;
  }
}

DateTime _dayOf(DateTime d) => DateTime(d.year, d.month, d.day);

/// The period as `[start, end)`: a preset is the last 7, 30, 90 or 365 days up to [now]; a custom one runs from its
/// first day's midnight to the midnight after its last day, on the phone's clock.
(DateTime, DateTime) periodBounds(HirePeriod p, DateTime now) {
  final from = p.from, to = p.to;
  if (p.range == HireRange.custom && from != null && to != null) {
    final end = _dayOf(to);
    return (_dayOf(from), DateTime(end.year, end.month, end.day + 1));
  }
  return (now.subtract(Duration(days: p.range.days)), now);
}

/// The longest custom period the dashboard draws, in days (`ADMIN_DASHBOARD_MAX_CUSTOM_DAYS`).
const maxCustomDays = 3 * 366;

/// Why a custom period cannot be applied, or null: both days, in order, three years at most (counted inclusively).
String? customPeriodProblem(DateTime? from, DateTime? to) {
  if (from == null || to == null) return pickBothDays;
  // Counted on calendar days, so a clock change inside the period never shortens it.
  final a = DateTime.utc(from.year, from.month, from.day);
  final b = DateTime.utc(to.year, to.month, to.day);
  final span = b.difference(a).inDays + 1;
  if (span < 1) return endBeforeStart;
  if (span > maxCustomDays) return periodTooLong;
  return null;
}

/// The interviewer dashboard's four figures.
typedef InterviewerStats = ({int upcoming, int held, int feedbackGiven, int awaiting});

/// Upcoming (every round to come, any period), held (past rounds in the period), feedback submitted (held rounds
/// with the person's scorecard) and awaiting (every past round without it, any period). Cancelled rounds never count.
InterviewerStats interviewerStats(List<PanelInterview> rows, HirePeriod period, DateTime now) {
  final active = rows.where((i) => !i.cancelled).toList();
  final (from, to) = periodBounds(period, now);
  final held = active.where((i) {
    final at = i.scheduledAt;
    return !at.isBefore(from) && at.isBefore(to) && at.isBefore(now);
  }).toList();
  return (
    upcoming: active.where((i) => !i.scheduledAt.isBefore(now)).length,
    held: held.length,
    feedbackGiven: held.where((i) => i.feedbackGiven).length,
    awaiting: active.where((i) => i.scheduledAt.isBefore(now) && !i.feedbackGiven).length,
  );
}
