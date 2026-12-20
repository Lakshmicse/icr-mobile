/// Every word the Hire screens show, from the website's catalogue (`messages/en/hiring.json` `InterviewRow` and
/// `InterviewsInner`, `dashboard.json` `HireDashboard`, `HiringManagerDashboard`, `RangeSelector` and `Workspace`,
/// `common.json` `NoAccess`, `NoCompany` and `PlanLockNotice`, `ui.json` `UiWords.statuses`), in the app's Title
/// Case for titles, buttons, tabs and chips and "My" for "Your" in labels.
library;

import '../career/career_format.dart' show formatDay, formatTime, groupIndian;
import '../jobs/employer/interview_brief_models.dart' show interviewModeWord;

// --- My Interviews -------------------------------------------------------------------------------------------------

const myInterviewsTitle = 'My Interviews';
const myInterviewsIntro = "Interview panels you're assigned to. Submit your scorecard after each round.";
const noInterviewsTitle = 'No Interviews Assigned';
const noInterviewsBody = 'When a recruiter adds you to an interview panel, it will appear here.';
const loadInterviewsFailed = 'Unable to Load My Interviews';
const tryAgain = 'Try Again';

/// What the empty list says belongs to a company (`noCompanyLead`).
const interviewsNoCompanyLead = "Interview panels are made up of a company's team.";

const candidateFallback = 'Candidate';
const feedbackSubmitted = 'Feedback Submitted';
const scorecardOpensAfter = 'Scorecard Opens After the Interview';
const giveFeedback = 'Give Feedback';
const openInterview = 'Open Interview';
const joinMeeting = 'Join Meeting';
const openInMaps = 'Open in Google Maps';
const viewResume = 'View Résumé';

/// "Asha Menon — Facilities Lead".
String candidateForJob(String candidate, String job) => '$candidate — $job';

/// "9 years of experience" (the website says "1 years"; the app keeps the singular whole).
String yearsOfExperience(num years) {
  final shown = years == years.roundToDouble() ? '${years.toInt()}' : '$years';
  return years == 1 ? '$shown year of experience' : '$shown years of experience';
}

/// "Facilities head · 9 years of experience": either part alone when the other is missing; null when both are.
String? candidateFacts(String? headline, num? years) {
  final parts = [?headline, if (years != null) yearsOfExperience(years)];
  return parts.isEmpty ? null : parts.join(' · ');
}

/// "11 Dec 2026, 3:30 PM": the website's medium date and short time.
String interviewWhen(DateTime at) => '${formatDay(at, year: true)}, ${formatTime(at)}';

/// "Round 2 · Operations panel · 11 Dec 2026, 3:30 PM · Video".
String roundLine(int round, String? title, DateTime at, String mode) =>
    'Round $round${title == null ? '' : ' · $title'} · ${interviewWhen(at)} · ${interviewModeWord(mode)}';

/// The status chip's word (`ui.json` `UiWords.statuses`): "No Show", as the website writes it.
String panelStatusWord(String status) => switch (status) {
  'SCHEDULED' => 'Scheduled',
  'RESCHEDULED' => 'Rescheduled',
  'COMPLETED' => 'Completed',
  'CANCELLED' => 'Cancelled',
  'NO_SHOW' => 'No Show',
  _ => status,
};

// --- the notices ---------------------------------------------------------------------------------------------------

const personalAccountTitle = 'You Are Using Your Personal Account';
const notLinkedTitle = "Your Account Isn't Linked to a Company";
const switchCompany = 'Switch Company';
const createCompany = 'Create a Company';
const contactSupport = 'Contact Support';

/// `NoCompany`'s sentence for someone acting as themselves who belongs to companies.
String switchDescription(String lead) => '$lead Switch to one of your companies to work on its behalf.';

/// `NoCompany`'s sentence for someone who belongs to none.
String inviteOrCreateDescription(String lead) =>
    "$lead If your company is already on ICR, ask its admin to invite this email address: accepting the invite "
    "links your account. If it isn't on ICR yet, create it: you become its admin.";

const switchToOpenTitle = 'Switch Company to Open This Page';
const switchToOpenBody = 'This page is for your work at a company. You can open it as:';
const accessDeniedTitle = 'Access Denied';
const accessDeniedBody =
    "You don't have access to this page. If you think this is a mistake, contact your administrator.";
const backToDashboard = 'Back to Dashboard';

// --- the Hire dashboard --------------------------------------------------------------------------------------------

const hireDashboardTitle = 'Hire Dashboard';
const postJob = 'Post a Job';
const loadDashboardFailed = 'Unable to Load the Hire Dashboard';

/// The window the hiring figures cover.
const hireWindowDays = 30;

/// "Northwind Facilities · hiring, last 30 days".
String hireSubtitle(String company) => '$company · hiring, last $hireWindowDays days';

const needsYou = 'Needs You';

/// "1 item", "3 items".
String itemCount(int count) => count == 1 ? '1 item' : '$count items';

const allCaughtUp = "You're up to date. Nothing needs you here right now.";

/// "7 new applications are waiting for review".
String newApplicationsNeed(int n) => n == 1
    ? '${groupIndian(n)} new application is waiting for review'
    : '${groupIndian(n)} new applications are waiting for review';

/// "You have 2 interviews in the next 24 hours".
String interviewsTodayNeed(int n) =>
    n == 1 ? 'You have $n interview in the next 24 hours' : 'You have $n interviews in the next 24 hours';

/// "First at 3:30 PM".
String firstAt(DateTime at) => 'First at ${formatTime(at)}';

/// "2 interviews are awaiting your feedback".
String feedbackDueNeed(int n) =>
    n == 1 ? '$n interview is awaiting your feedback' : '$n interviews are awaiting your feedback';

/// "Verify Northwind Facilities to publish jobs"; "Verify your company to publish jobs" when the name is unknown.
String verifyCompanyNeed(String? company) {
  final name = company?.trim() ?? '';
  return name.isEmpty ? 'Verify your company to publish jobs' : 'Verify $name to publish jobs';
}

const reviewAction = 'Review';
const openAction = 'Open';
const verifyNowAction = 'Verify Now';

const figureOpenJobs = 'Open Jobs';
const figureApplications = 'Applications';
const figureInInterview = 'In Interview';
const figureHires = 'Hired';
const lastDays = 'Last $hireWindowDays days';

/// A figure not in yet, or whose source failed: a dash, never a zero that reads as real.
const noFigure = '–';

const funnelTitle = 'How Far Candidates Got';
const funnelNote = 'Everyone who applied in the last $hireWindowDays days, by the furthest stage they reached';

/// The plan lock's button: "See Job Portal Plans", or "See Plans" when the audience is unknown.
String seePlans(String? audience) => audience == null ? 'See Plans' : 'See $audience Plans';

const topJobsTitle = 'Busiest Jobs';
const allMyJobs = 'All My Jobs';
const topJobsEmpty = 'No job has received an application in this period.';

/// "12 Applications · 1 Hired · Opened 3 Oct 2026" ("Opened –" when the job has no opening day).
String topJobLine(int applications, int hires, DateTime? openedAt) {
  final apps = applications == 1 ? '1 Application' : '${groupIndian(applications)} Applications';
  final opened = openedAt == null ? 'Opened –' : 'Opened ${formatDay(openedAt, year: true)}';
  return '$apps · ${groupIndian(hires)} Hired · $opened';
}

const quickActions = 'Quick Actions';
const sourceCandidates = 'Source Candidates';
const quickInterviews = 'Interviews';
const hiringReports = 'Hiring Reports';

const upcomingTitle = 'My Upcoming Interviews';
const allInterviews = 'All Interviews';
const upcomingEmpty = 'You are on no interview panel in the days ahead.';
const interviewFallback = 'Interview';

/// "11 Dec, 3:30 PM": the day and month (never the year) and the time.
String upcomingLead(DateTime at) => '${formatDay(at, now: at)}, ${formatTime(at)}';

// --- the interviewer dashboard -------------------------------------------------------------------------------------

/// "Welcome Back, Meera 👋": the dashboard's heading, in Title Case as every heading (the website writes "Welcome back").
String welcomeBack(String? firstName) => 'Welcome Back, ${firstName ?? ''} 👋';

const interviewerDashboard = 'Interviewer Dashboard';
const statUpcoming = 'Upcoming Interviews';
const statHeld = 'Interviews Held';
const statFeedbackGiven = 'Feedback Submitted';
const statAwaiting = 'Awaiting My Feedback';

/// A figure while the interviews load (the website's em dash on this dashboard).
const statLoading = '—';

const quickMyInterviews = 'My Interviews';
const quickMessages = 'Messages';
const noScheduledTitle = 'No Scheduled Interviews';
const noScheduledBody = 'You will be notified when an interview is assigned to you.';

/// An interview with no title: "Round 2".
String roundWord(int round) => 'Round $round';

/// A blank candidate or job on the interviewer's list.
const emDash = '—';

// --- the period ----------------------------------------------------------------------------------------------------

const customPeriod = 'Custom Period';
const periodFrom = 'From';
const periodTo = 'To';
const periodApply = 'Apply';
const periodCancel = 'Cancel';
const customEllipsis = 'Custom…';
const pickBothDays = 'Pick both days.';
const endBeforeStart = 'The end day is before the start day.';
const periodTooLong = 'Pick a period of three years or less.';

/// "1 Oct 2026 – 31 Oct 2026".
String customLabel(DateTime from, DateTime to) => '${formatDay(from, year: true)} – ${formatDay(to, year: true)}';
