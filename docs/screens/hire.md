# Hire: My Interviews and the Hire dashboard

Website: `frontend/src/app/(app)/manage/interviews/page.tsx` (My Interviews) and
`frontend/src/components/dashboards/workspace/HireDashboard.tsx` in the frame of `workspace/frame.tsx`, with
`components/dashboards/HiringManagerDashboard.tsx` for a hiring manager (the Hire dashboard, `/dashboard/hire`).
Code: `lib/features/hire/` (the reports sub-folder `hire/reports/` is a later packet's). Tests:
`test/hire_rules_test.dart` (the rules and the models), `test/hire_api_repository_test.dart` (every call),
`test/hire_my_interviews_test.dart`, `test/hire_dashboard_test.dart`, `test/hire_interviewer_dashboard_test.dart`
(every control tapped, every state, a 360 dp phone at text scale 1 and 1.3). The Hire tests keep their own fakes
(`test/hire_fakes.dart`: `SpyHire`, `HireLinks`, `HireNavigation`, `openHire`, `hireNow` = 26 Oct 2026 09:00).
Gaps closed: JOBS-3 and JOBS-12 (`E:/ICR/session-work/2026-12-11/flows/JOBS-audit.md`).

Both pages are full width, all white, with hairlines between rows and sections and no boxes, in the Jobs area's
faces (`CareerText`) and frame (`CareerScaffold`: back, title, bell).

## Where they open from

- `myInterviewsPage(shell, navigation:, onBack:)` and `hireDashboardPage(...)` (`hire_entry.dart`) read the
  `JobsController` the shell holds (its `hiring` source and `links`) and make the Hire source beside it
  (`hireRepositoryFor(hiring)`: the API's beside `ApiHiringRepository`, the sample content beside the demo's).
  `openMyInterviews(shell, navigation:)` and `openHireDashboard(...)` push them.
- Wired (Round 1, 11-15 Dec 2026): the addresses `/manage/interviews` and `/dashboard/hire` (the Hire dashboard for
  the hiring roles, Home for anyone else) and the Jobs workspace rows "Hire Dashboard" (first) and "My Interviews" for
  every hiring role; proved by `test/flows_r1_wiring_test.dart`.
- From the dashboard: Open, In Interview, Interviews, All Interviews and the interviewer's My Interviews push
  My Interviews; it and every interview's page read the panels again on return.

## My Interviews (`MyInterviewsScreen`)

Who may open it: hiring manager, recruiter, office admin, company admin, Super Admin (`interviewPageRoles`, the
website's `INTERVIEW_PAGE_ROLES`).

| Piece | Words | Data / action |
|---|---|---|
| Title bar | "My Interviews" | bell: `HiringRepository.unreadNotifications()`, opens `JobsNavigation.openNotifications` |
| First line (muted) | "Interview panels you're assigned to. Submit your scorecard after each round." | |
| The list | one row per round, hairlines between, **in the API's order** (oldest first, owner question 1) | `GET /interviews/mine` (a bare array). Pull to refresh; read again on the way back from an interview's page. A reading that fails while rows are showing keeps them and says the API's sentence in a snackbar |
| Row heading | "{candidate} — {job}", "Candidate" with no name | `application.applicant`, `application.job.title` |
| Facts | "{headline} · {n} years of experience", either alone; none when both are missing | `application.resume.headline`, `experienceYears` ("1 year of experience" in the singular; the website writes "1 years") |
| Round line | "Round {n}{ · title} · 11 Dec 2026, 3:30 PM · Video" | mode words "Video", "In Person", "Phone" (`interviewModeWord`) |
| Status chip | Scheduled, Rescheduled, Completed (green), Cancelled and No Show (red) | a round whose scorecard is in reads Completed while it is still SCHEDULED (never RESCHEDULED) |
| Scorecard | "Feedback Submitted" (green, ticked) / "Scorecard Opens After the Interview" (outlined, a round to come) / **Give Feedback** (filled, a round that has started) / nothing (cancelled) | `feedback` holds only the caller's own receipt. Give Feedback opens the interview's page (`HiringRoutes.interview`) at its top: the website lands on `#scorecard` (see the build report) |
| Address | an in-person round's location, trimmed, its lines kept | |
| Buttons | **Open Interview** (always); **Join Meeting** (a link, a round to come, not cancelled); **Open in Google Maps** (in person: the pasted `mapLink`, else `https://www.google.com/maps/search/?api=1&query=<address>`; to come, not cancelled); **View Résumé** (`resumeFileUrl`, else the profile résumé's `fileUrl`) | the interview's page; `JobLinks.openUri`; `openApplicantResume` (the bytes with the session, in the app's document viewer) |

Other states:

- Loading: the first line and a spinner.
- No rounds: "No Interviews Assigned" / "When a recruiter adds you to an interview panel, it will appear here."
- No rounds and no company (no `companyId`, not a Super Admin): holding companies, "You Are Using Your Personal
  Account" / "Interview panels are made up of a company's team. Switch to one of your companies to work on its
  behalf." with **Switch Company** (My Companies, as the website's link; the list is read again on the way back);
  holding none, "Your Account Isn't Linked to a Company" / "Interview panels are
  made up of a company's team. If your company is already on ICR, ask its admin to invite this email address:
  accepting the invite links your account. If it isn't on ICR yet, create it: you become its admin." with
  **Create a Company** and **Contact Support** (`/support`), as the website's `NoCompany`.
- A role outside the list, or the API refusing the list (403): when another of their companies gives them a panel
  role, "Switch Company to Open This Page" / "This page is for your work at a company. You can open it as:" and a
  button per such company ("Contoso Estates · Recruiter"), which switches to it where the page stays, as the
  website's does (the account's switch with its fresh session adopted; the buttons wait meanwhile, a refusal is said
  in a snackbar), and the page then reads again as that company. A page given no switch (shown on its own) opens My
  Companies instead and reads again on the way back. Otherwise "Access Denied" / "You don't have access to this page. If you think this is a
  mistake, contact your administrator." Both end with **Back to Dashboard** (leaves the page).
- A failure: "Unable to Load My Interviews", the API's sentence, **Try Again** (the website has no error state).

Keys: `panel-<id>`, `panel-status-<id>`, `panel-feedback-submitted-<id>`, `panel-scorecard-opens-<id>`,
`panel-give-feedback-<id>`, `panel-open-<id>`, `panel-join-<id>`, `panel-maps-<id>`, `panel-resume-<id>`,
`panel-address-<id>`, `interviews-empty`, `interviews-no-company`, `interviews-no-access`, `interviews-error`.

## The Hire dashboard (`HireDashboardScreen`)

Title bar "Hire Dashboard" (the drawer row's words; the page never repeats it). It reads who is looking first
(`GET /auth/me`, `GET /me/companies`, and `GET /employer-verification/gate` for a company admin acting for a
company): a hiring manager gets the interviewer dashboard, a recruiter, office admin, company admin or Super Admin
the board, anyone else the refusal above (the lead's route sends them Home first, as the website sends a member
without the workspace back to `/dashboard`). Who is looking failing to load: "Unable to Load the Hire Dashboard",
the API's sentence, **Try Again**.

### The board (phone order = the website's: needs, figures, main, rail)

| Piece | Words | Data / action |
|---|---|---|
| Title bar action | ⊕ "Post a Job" | the composer (`HiringRoutes.postJob`) |
| Coming back | — | every page opened from the board (My jobs, a job's applicants, the composer, an interview's page, My Interviews, the company check) reads everything again on the way back, as the website's dashboard does whenever it shows; so does pull to refresh. A part that was showing and fails keeps its value and the API's sentence is said in a snackbar |
| First line (muted) | "{company} · hiring, last 30 days" (left out when the name is unknown) | the active company of `/me/companies` |
| Needs You | "Needs You" and "1 item" / "3 items"; with nothing waiting "You're up to date. Nothing needs you here right now." with a green tick; a spinner while the counts it is built from load | the first row's button filled, the rest outlined |
| — new applications | "7 new applications are waiting for review" (singular "1 new application is …"); **Review** | `GET /applications?stage=APPLIED&limit=1` `meta.total` > 0; My jobs |
| — the next 24 hours | "You have 2 interviews in the next 24 hours", meta "First at 3:30 PM"; **Open** | rounds not cancelled from now (counted) to 24 hours later (not counted); My Interviews |
| — scorecards owed | "2 interviews are awaiting your feedback"; **Give Feedback** | rounds not cancelled, started, with no scorecard; the oldest one's page |
| — verify | "Verify {company} to publish jobs" ("Verify your company to publish jobs" with no name); **Verify Now** | company admins only, gate `verified == false`; `JobsNavigation.verifyCompany` |
| Figures, two by two | **Open Jobs**; **Applications** "Last 30 days"; **In Interview**; **Hired** "Last 30 days" | `GET /jobs?companyId=&status=OPEN&limit=1` (0 with no company, nothing asked); report `totals.applications`; `GET /applications?stage=INTERVIEW&limit=1`; report `totals.hires`. A figure not in or failed reads "–", never 0. Open Jobs and Applications open My jobs, In Interview My Interviews, Hired `/manage/reports` |
| How Far Candidates Got | note "Everyone who applied in the last 30 days, by the furthest stage they reached"; Applied, Screening, Interview, Offer, Hired | `GET /analytics/recruiter?days=30` `funnel`, a bar each scaled to the largest, in the API's order |
| Plan lock | heading "How Far Candidates Got", the server's sentence (`lock.message`), **See Job Portal Plans** ("See Plans" for an audience the app does not know) | under the bars when `lock` is set (the funnel and busiest jobs are then empty, the totals stay); `/pricing/<pricingSlug>`. A lock glyph between hairlines, no dashed box |
| Busiest Jobs | "Busiest Jobs", **All My Jobs**; rows "Facilities Operations Lead" over "21 Applications · 1 Hired · Opened 2 Oct 2026" ("Opened –" with no day); empty "No job has received an application in this period." | `topJobs`, five at most; a row opens its applicants. The website's four-column table becomes two lines on a phone |
| Quick Actions | **Post a Job**, **Source Candidates** (`/talent`), **Interviews** (My Interviews), **Hiring Reports** (`/manage/reports`) | rows with a glyph and a chevron |
| My Upcoming Interviews | lead "11 Dec, 3:30 PM", the candidate, else the round's title, else "Interview", the job under it; empty "You are on no interview panel in the days ahead."; **All Interviews** | four at most of the rounds to come (not cancelled), soonest first; a row opens its page |

`/manage/reports` (Hired, Hiring Reports) opens the website until the reports packet builds it; no change here then.

Left out on purpose (owner question 2): the three cards the website puts above every dashboard (Getting started,
Individual educator, Learning staff).

Keys: `workspace-dashboard-hire`, `hire-subtitle`, `needs-you`, `need-new-applications`, `need-interviews-today`,
`need-feedback-due`, `need-verify-company`, `need-action-<id>`, `needs-all-caught-up`, `figure-open-jobs`,
`figure-applications`, `figure-in-interview`, `figure-hires` (value `figure-<id>-value`), `bars-funnel`,
`funnel-<STAGE>`, `plan-lock`, `records-top-jobs`, `top-jobs-all`, `top-job-<jobId>`, `quick-actions`,
`quick-<id>`, `list-upcoming-interviews`, `upcoming-<id>`, `upcoming-all`, `hire-error`, `hire-no-access`.

### The interviewer dashboard (a hiring manager)

Reads only `/interviews/mine` (never the report or the counts).

| Piece | Words | Data / action |
|---|---|---|
| Heading | "Welcome Back, {first name} 👋" (Title Case as every heading; the website writes "Welcome back"; wave kept, owner question 3), "Interviewer Dashboard" | `/auth/me` |
| Period | a pill opening a menu: **Last 7 Days** (default), **Last 30 Days**, **Last 90 Days**, **Last 12 Months**, **Custom…** | a custom pair of days through Flutter's date range picker ("Custom Period", "From", "To", "Apply", "Cancel"; no day after today); over three years (1,098 days) it is refused with "Pick a period of three years or less." and the period stays; the pill then reads "1 Oct 2026 – 31 Oct 2026" |
| Figures | **Upcoming Interviews** (every round to come), **Interviews Held** (past rounds in the period), **Feedback Submitted** (of those, with the scorecard in), **Awaiting My Feedback** (every past round without it, any period) | "—" while loading; cancelled rounds never count. A preset is the last 7, 30, 90 or 365 days up to now; a custom period runs from its first midnight to the midnight after its last day |
| Quick Actions | **My Interviews**, **Messages** (`/messaging`) | |
| My Upcoming Interviews | rows: the round's title else "Round 2" (opens its page); "Candidate · Job" ("—" for a blank; the job opens `/jobs/<id>`); "11 Dec 2026, 3:30 PM"; the mode chip (opens the call when there is a link) and the status chip | six at most, soonest first. The website's table has no heading; the phone list takes the board's "My Upcoming Interviews", so the first figure's words are not said twice |
| Empty | "No Scheduled Interviews" / "You will be notified when an interview is assigned to you." | |
| Failure | "Unable to Load My Interviews", the API's sentence, **Try Again** | |

Keys: `interviewer-dashboard`, `interviewer-welcome`, `period-picker`, `period-<range>`, `period-label`,
`stat-upcoming`, `stat-held`, `stat-feedback-given`, `stat-awaiting` (value `<key>-value`), `quick-my-interviews`,
`quick-messages`, `interviewer-row-<id>`, `interviewer-open-<id>`, `interviewer-job-<id>`, `interviewer-mode-<id>`,
`interviewer-empty`, `interviewer-error`.

## The calls

| Call | Who | Used for |
|---|---|---|
| `GET /auth/me` | signed in | `id`, `firstName`, `role`, `companyId` |
| `GET /me/companies` | signed in | the active company's name; the companies held; other companies where the role opens the page (a failure leaves them unknown) |
| `GET /employer-verification/gate` | signed in; asked for a company admin only | `verified` (a failure leaves the nudge out) |
| `GET /interviews/mine` | hiring team and hiring managers | the rounds, oldest first |
| `GET /analytics/recruiter?days=30` | hiring team | totals, funnel, busiest jobs, lock |
| `GET /applications?stage=APPLIED\|INTERVIEW&limit=1` | hiring team | `meta.total` |
| `GET /jobs?companyId=&status=OPEN&limit=1` | public | `meta.total` |

Already read through the employer source, unchanged: the bell's count, a résumé's bytes, an interview's page, My
jobs, a job's applicants and the composer.

## Sample content (`DemoHireRepository`)

A recruiter, Meera, at Northwind Facilities. Around now: a video round in three hours with a call link, an
in-person round tomorrow at 10:30 with the office's address, a phone round yesterday still owing its scorecard,
one six days ago with it, one cancelled the day after tomorrow; a report with the funnel 42/18/9/3/1 and three
busy jobs, no lock; 7 new applications, 4 in interview, 5 open jobs.
