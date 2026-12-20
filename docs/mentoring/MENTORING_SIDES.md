# Mentoring in two sides (build contract, 7 Dec 2026)

Owner, 7 Dec 2026: "Okay Start doing it" — the mentoring design (PNGs 00–17), all sixteen recommendations of its
"To confirm" panel, and refinements 1, 2, 3, 4, 5 and 7 of its last section.

So: **My Mentoring and the Mentor Desk's people pages become two screens, one per side, as the website's
`/mentorship/my` halves (15 Nov 2026)**: **My Mentor Engagements** (the people the member mentors) and **My Mentoring
Sessions** (the mentors the member learns from), each with five fixed tabs. The Mentor Desk keeps only the mentor's
business and is titled **Mentor Dashboard**. **Find Mentors** gains suggestions, a City sheet and a Filtered By row.
The **listing wording** that PR #15 left is finished.

Branch `feat/linkedin-groups` (E:/ICR/icr-mobile). Its tree also holds the uncommitted Groups work, the version bump to
1.0.0+44 and PR #15 (2f4e5df) applied uncommitted. Nothing here commits, stages, stashes, checks out, resets or pushes;
nothing builds an APK or touches a phone or the emulator.

Reference material (exact; trust it over memory):

| What | Where |
|---|---|
| The design (owner-confirmed) | `scratchpad/work/mentoring-design/png/00-map.png` … `17-mentor-dashboard.png`; their HTML in `html/` |
| Words, rows and actions per screen | `scratchpad/work/mentoring-design/screens.md` (cited "SCR §NN" by file number) |
| Which app widget draws each part | `scratchpad/work/mentoring-design/kit.md` |
| The website's two sides, and the app today | `scratchpad/work/mentoring-sides.md` |
| The website's listing and directory search changes | `scratchpad/work/mentor-web-changes.md` |
| The website's code | E:/ICR/irc-portal at `origin/main` (2c850bd4), read only through `git show origin/main:<path>` |

`scratchpad` was the lead's session folder on the build machine, outside the repository.
The website's files most often needed: `frontend/src/components/mentorship/mentor/work/{sessionRows,model,WorkWorkspace,ActionNeededCard,rows}.ts(x)`,
`frontend/src/components/mentor-services/{MenteeSessionsWorkspace,PurchasesPanel,SentSessionRequestsPanel}.tsx`,
`frontend/src/components/marketing/mentor-discovery/DirectorySearch.tsx`, `frontend/src/components/forms/fields/CitySearchField.tsx`,
`backend/src/modules/notifications/notification-targets.ts`.

---

## 1. Decisions (binding for every builder)

### 1.1 Confirmed by the owner (7 Dec 2026)

The sixteen recommendations of 00-map's "To confirm" (SCR lines 145–162), as built:

1. **Two screens, one per side, each from its own menu row**, five tabs each.
2. **Who gets which row**: My Mentor Engagements for a member who mentors; My Mentoring Sessions for mentees, members
   who bought from a mentor (owner, 7 Nov) and members with neither, hidden for a member who only mentors (§6.1).
3. **Row names with "My"**: My Mentor Engagements, My Mentoring Sessions.
4. **A row opens its own screen** with its own title bar (no blue "Mentorship" workspace bar over two tab strips).
5. **Five fixed single-word tabs**: Mentees or Mentors · Upcoming · Past · Requests · Goals. A tab never comes and goes;
   an empty one says so.
6. **Opening tab**: Requests while anything waits on the mentor, else Mentees; Mentors for a mentee; a notice opens the
   tab that lists its item, the row ringed.
7. **No figure tiles**: the website's five figures are left out; the only count is the Requests badge.
8. **Calendar as a title-bar icon** on both sides, with the filter All · Mentor · Mentee.
9. **Saved Mentors, Certificates and Reports** move into the mentee side's ⋯ menu (Reports once a concern exists).
10. **The Purchases tab goes**: every purchase has a fixed home (Mentors, Requests or Past).
11. **Mentor Dashboard** keeps Overview · Offerings · Availability · Earnings · Reviews · Settings, titled "Mentor
    Dashboard"; "Hours" reads "Availability"; the Overview's six figures become lines.
12. **My Mentor Engagements opens for anyone who mentors**, whatever their profile's state; the Dashboard stays for
    listed or paused profiles.
13. **Find Mentors**: suggestions while typing, a City pill and sheet (from the third letter it also asks Google through
    the API, which ICR pays per lookup, as the website does), Filtered By chips with Clear All.
14. **Listing wording**: PR #15 (in the tree), then the remaining hints, "My Application", and no ticks for mentors in
    Saved Mentors or search.
15. **Left out on the phone**: the website table's search box, type filters, Export and page numbers (lists load as
    they scroll); the mentor board's Good to Know card and Group Dates drawer; the single Overview tab.
16. **The bottom bar's Mentorship tab** stays as it is (Find Mentors since 12 Nov; its search gains the suggestions).

Refinements taken (SCR "Refinements"):

- **R1** A ⋯ on the mentor side too, holding Certificates and Reports (Reports once a concern exists).
- **R2** The drawer's My Mentor Engagements row shows the same count as its Requests badge (§6.1).
- **R3** The hint reads "Complete the items above to list your profile." (not "Finish").
- **R4** Each kind keeps the app's move wording: **"Move Session"** inside a mentorship, **"Ask to Move"** for a mentee's
  paid call, **"Propose a New Time"** for a mentor's paid call.
- **R5** The kind label reads **"Group Session"** (the screens draw "Group").
- **R7** The calendar opens on the side it was opened from, All one tap away.

**R6 is not taken**: a mentee's group seats stay out of their Upcoming and Past lists, as on the website (they stay under
Mentors › Active, and on the calendar).

Where a PNG and these words differ (R3, R4, R5), these words win. Owner's standing rules hold throughout: white,
hairlines not boxes, full width, compact, light only, Title Case labels, "My" never "Your" in a label, fixed tabs, a tab
never repeats the page title, lists of one kind look alike, no count tiles, newest first in past lists.

### 1.2 This contract's decisions (each settles a question the design left open)

- **C1 Phases and ownership.** Phase 1: F1 and F2 in parallel. Phase 2: S1 and S2 in parallel, on F1's Dart API.
  Phase 3: S3. No file has two owners. **S1 and S2 only add**: they copy what they reuse from old screens into their own
  files and never edit a file an old screen still compiles against (exceptions are named in their packets); **S3
  deletes** the old screens and classes after both land. The tree compiles at the end of every phase.
- **C2 One sessions list for both sides** (`SessionsList`, §2.5), built from the two feeds the website's table reads,
  `GET /mentorship/sessions?from&to` and `GET /mentor-services/bookings/range?from&to`, each row kept to the side it
  belongs to (the API marks `side`), plus the side's own sources (§2.3).
- **C3 Periods** are the website's `periodRange`: Upcoming is today's local midnight to 60 days ahead, oldest first;
  Past is 60 days back from today's midnight up to now, newest first; By Month is one calendar month, newest first
  (owner's past-lists rule; the website lists a month oldest first), clipped at now, so Past never shows a future row.
  Status plays no part: a cancelled or still-requested session is listed by its date; a session earlier today is in
  both lists.
- **C4 A time set on a 1:1 request is a row** in both sides' Upcoming at its set time (SCR §04 row 3, §08 row 3): the
  mentor's reads "Awaiting Mentee", the mentee's "Awaiting My Reply". The website's table leaves them out.
- **C5 Words on a session row** (status, kind, payment) are fixed in §2.3. Join shows only on the session's own day.
- **C6 Group dates**: the mentor's hosted group dates are rows in the mentor's lists (every day of a series); a
  mentee's seats are not rows in the mentee's lists (R6 not taken).
- **C7 Action Needed** on the mentor side holds the design's eight kinds only (§3.6). Written consultations and late
  answers are left out: the app has no answering flow for them.
- **C8 A held 1:1 the member has not reviewed** sits in Mentors › Action Needed (with Leave a Review), read from the
  newest page of closed purchases; Past Purchases leaves it out until it is reviewed. Everything else has one home by
  the API's own scopes (§4.2).
- **C9 Cross-side navigation goes through website paths** (`MentorshipLinks.openSite`), which S3's router maps to the
  app's screens (§6.3). Nothing in S1 imports S2's files or the other way round.
- **C10 The calendar** opens on the side it was opened from (R7); opened from a link it opens on All.
- **C11 A focused row** (a notice's or a link's record) is drawn on the blue tint `MentoringColors.focus` and brought
  into view once, as Partner Enquiries does.
- **C12 Mentor Dashboard reads** for its Overview: the dashboard, the listing's expiry (readiness), earnings, the
  offerings counts, and S1's glance (the Requests count and the mentor's next session).
- **C13 `/mentorship/my` with no tab** (or `tab=overview|active`) opens My Mentor Engagements for a member who acts as a
  mentor, else My Mentoring Sessions.
- **C14 Missed Session Reported** is answered in a sheet ("Answer This Report", `POST …/no-show/object`), since the app
  has no call page; **Refund This Term** is a sheet over `POST /mentor-plans/subscriptions/:id/refund`. Both use
  endpoints the API already has.
- **C15 Recently Answered** is the last five answered requests to be mentored, newest first, folded.
- **C16 The mentor's next session** (Dashboard's Next Session row, the empty Requests line) is the earliest row of the
  mentor side's Upcoming whose state is Scheduled or In Progress. A session where the member is the mentee never counts
  (the Desk's Up Next bug).

---

## 2. Shared kit, data layer and sessions list (F1)

All new F1 code lives in `lib/features/mentorship_my/sessions/`; F1 also makes additive changes to the files listed in
§2.1. Every public name below is fixed; S1, S2 and S3 code against it.

### 2.1 Files

| File | Holds |
|---|---|
| `sessions/sides.dart` | `MentorTab`, `MenteeTab`, titles and captions, path builders; re-exports `MentoringSide` |
| `sessions/session_items.dart` | `SessionItem` and its enums, `SessionSources`, `buildSessionItems`, `periodRange`, `upcomingBucketOf`, `planMentorshipIds`, `programmeStepTitle` (pure, no widgets) |
| `sessions/sessions_feed.dart` | `SessionsFeed` (a `ChangeNotifier`) |
| `sessions/session_item_tile.dart` | `SessionItemTile`, `SessionItemMenu`, `sessionJoinButton` |
| `sessions/sessions_list.dart` | `SessionsList` (the Upcoming and Past body, with the period toggle and month stepper) |
| `sessions/side_frame.dart` | `MentoringSideFrame`, `SideMoreEntry` |
| `sessions/side_rows.dart` | `PairingPlanRow`, `AllowanceSegments`, `GoalProgressRow`, `FoldLine`, `ClosedRow`, `ClosedRowData`, `closedPurchase`, `closedTerm`, `closedEnrolment`, `LinkLine`, `revealOnce` |
| `sessions/purchase_sheet.dart` | `showPurchaseSheet` |
| `sessions/more_pages.dart` | `openSavedMentorsPage`, `openCertificatesPage`, `openReportsPage` |
| `sessions/add_goal.dart` | `showAddGoalFlow` |
| `sessions/hosted_session.dart` | `openHostedGroupSession` |
| `sessions/mentoring_calendar.dart` | `openMentoringCalendar`, `MentoringCalendarScreen`, `MentoringCalendarController`, `CalendarEntrySheet` |
| `mentoring_models.dart` (additive) | fields and models of §2.2 |
| `mentoring_repository.dart` (additive) | methods of §2.2 |
| `loader.dart` (additive) | `PagedLoader<T>` |
| `widgets/kit.dart` (additive) | `MentoringPage.actions`, `LoadedList.controller`, `SectionTitle.note`, `MentoringColors.focus` |
| `lib/features/workspaces/page_kit.dart` (additive) | `WsDateTile.weekday`, `WsDateTile.past` |

### 2.2 Models and repository (additive; existing behaviour unchanged)

`mentoring_models.dart`:

- `PairingSession.awaiting` (`String?`, `'MENTOR' | 'MENTEE' | null`), read by `sessionFrom` from `s['awaiting']`.
- `PairingGoal.achievedAt` (`DateTime?`), from `g['achievedAt']`.
- `PlanStep.sessionId` (`String?`), from `st['sessionId']`.
- `PlanTerm.decidedAt` (`DateTime?`), from `s['decidedAt']`.
- `ServicePurchase.fulfilledAt`, `ServicePurchase.refundedAt` (`DateTime?`), from `fulfilledAt`, `refundedAt`.
- `PurchaseBooking.noShowBy`, `noShowReportedById`, `noShowNote` (`String?`), `noShowReportedAt`, `noShowObjectedAt`,
  `noShowResolvedAt` (`DateTime?`), from the same keys on `booking`.
- `CalendarItem.side` (`MentoringSide?`) and `CalendarItem.groupSessionId` (`String?`).
- New `RangeBooking` (one row of the bookings feed):
  ```dart
  class RangeBooking {
    const RangeBooking({required this.id, required this.purchaseId, required this.title, required this.scheduledAt,
        required this.durationMin, required this.mode, required this.status, required this.side, this.meetingLink,
        this.proposedAt, this.counterpart});
    final String id, purchaseId, title, mode;
    final DateTime scheduledAt;
    final int durationMin;
    final String status;            // SCHEDULED, COMPLETED, CANCELLED, NO_SHOW
    final MentoringSide side;
    final String? meetingLink;
    final DateTime? proposedAt;     // proposedScheduledAt: a move one side asked for, unanswered
    final Person? counterpart;
  }
  ```
- New `RecommendedMentor { mentorProfileId, person, matchScore (double?) }` and
  `MatchingFacts { targetCertification (String?), hasPhone (bool) }`.

`mentoring_repository.dart` (new methods; the old `calendar()`, `purchases()`, `groupSeats()` stay as they are):

```dart
Future<List<PairingSession>> sessionsBetween(DateTime from, DateTime to);  // GET /mentorship/sessions?from&to (ISO, UTC)
Future<List<RangeBooking>> bookingsBetween(DateTime from, DateTime to);   // GET /mentor-services/bookings/range?from&to
Future<List<GroupSession>> hostedGroupSessions();      // GET /mentorship/group-sessions?mine=true&limit=100, no DRAFT
Future<List<GroupSession>> registeredGroupSessions();  // GET /mentorship/group-sessions?registered=true&limit=100
Future<PageOf<ServicePurchase>> purchasesPage({required bool seller, String scope = 'all', String? requests,
    int page = 1, int limit = 20});                    // GET /mentor-services/purchases/mine?side=SELLER|BUYER&scope&requests&page&limit
Future<List<ServicePurchase>> purchasesWhere({required bool seller, String scope = 'all', String? requests,
    int limit = 50});                                  // page 1 of the above, its items
Future<List<CalendarItem>> calendarFor(DateTime from, DateTime to);   // §2.6
Future<void> objectNoShow(String purchaseId, String note);            // POST /mentor-services/purchases/:id/no-show/object {note}
Future<void> refundPlanTerm(String subscriptionId, {String? reason}); // POST /mentor-plans/subscriptions/:id/refund {reason?}
Future<List<RecommendedMentor>> recommendedMentors();                 // GET /mentorship/mentors/recommended
Future<MatchingFacts> matchingFacts();  // GET /mentorship/mentees/me (targetCertification) + GET /users/me/profile (user.phone); each read failing on its own leaves its fact empty
```

`scope` is `'open' | 'closed' | 'all'`, `requests` is `'only' | 'exclude' | null`, `side` is `SELLER` when `seller`,
else `BUYER` (the API's `listMine`). `PageOf.hasNext` and `total` come from `meta`.

`loader.dart`:

```dart
class PagedLoader<T> {
  PagedLoader(this._fetch, this._changed, {this.limit = 20});
  final Future<PageOf<T>> Function(int page, int limit) _fetch;
  final int limit;
  List<T> items; int total; bool hasMore, loading, loadingMore, loaded; String? error;
  Future<void> load();      // page 1, replaces items
  Future<void> ensure();    // load once
  Future<void> loadMore();  // next page, appended; does nothing while loading, or with no more
  void reset();
}
```

`widgets/kit.dart`: `MentoringPage({…, List<Widget> actions = const []})` passes `actions` to `TitleBar(actions:)`;
`LoadedList({…, ScrollController? controller})` hands it to its list; `SectionTitle({…, String? note})` draws the note
grey (`MentoringText.meta`) at the right when there is no `action`; `MentoringColors.focus = Color(0xFFF0F5FC)`.

`page_kit.dart`: `WsDateTile({required at, highlight = false, weekday = true, past = false})`: `weekday: false` drops
the third line; `past: true` fills `WsColors.grey` with `AppColors.onSurfaceVariant` ink. Existing callers unchanged.

### 2.3 Session items (`session_items.dart`, pure)

```dart
enum SessionKind { call, mentoring, group }
enum SessionState { scheduled, inProgress, newTimeProposed, awaitingYou, awaitingOther, completed, cancelled, noShow }
enum SessionPayment { paid, plan, free, due, price }
enum SessionPeriod { upcoming, past60, month }
enum UpcomingBucket { today, nextSevenDays, later }

class SessionSources {
  const SessionSources({this.purchases = const [], this.terms = const [], this.groups = const []});
  final List<ServicePurchase> purchases; // sold (mentor) or bought (mentee): the open ones, 1:1 requests with a time set included, then the closed ones read
  final List<PlanTerm> terms;            // sold (mentor) or bought (mentee)
  final List<GroupSession> groups;       // hosted group sessions (mentor side only)
}

class SessionItem {
  final String id;               // 'session-<sessionId>', 'call-<bookingId>', 'held-<purchaseId>', 'group-<groupId>-<seq>'
  final SessionKind kind;
  final MentoringSide side;
  final DateTime at;
  final int durationMin;
  final String mode;
  final String title;
  final Person? person;          // the other person; null for a group date
  final String? groupLine;       // 'Day 2 of 2 · 14 of 20 registered'
  final SessionState state;
  final SessionPayment? payment; // null for a group date
  final int? pricePaisa;         // with SessionPayment.price
  final String? meetingLink;
  final String? mentorshipId, purchaseId, groupSessionId;
  final PairingSession? session; // the source of a mentoring item
  final RangeBooking? booking;   // the source of a call item
  final ServicePurchase? purchase; // the purchase behind a call or a held time, when the sources hold it
  final GroupSession? group;
  final bool held;               // a time the mentor set on a 1:1 request, not booked yet
  final bool needsNotes;         // a completed mentoring session with no notes
  final String? proposedBy;      // a call's pending move: 'BUYER' | 'MENTOR' (from the purchase's booking)

  String get statusWord;  PillTone get statusTone;  String get kindLabel;  IconData get kindIcon;
  String metaLine(DateTime now);
  bool ended(DateTime now);      // at + duration <= now
}

List<SessionItem> buildSessionItems({required MentoringSide side, required List<PairingSession> sessions,
    required List<RangeBooking> bookings, required SessionSources sources, required DateTime from,
    required DateTime to, required bool newestFirst, required DateTime now});
List<SessionItem> bookedCallsFrom({required MentoringSide side, required SessionSources sources,
    required DateTime from, required DateTime now}); // calls booked (PAID or CONFIRMED, SCHEDULED) at `from` or later
SessionPayment? callPayment(ServicePurchase? p);
({DateTime from, DateTime to, bool newestFirst}) periodRange(SessionPeriod period, {required DateTime now, DateTime? month});
UpcomingBucket upcomingBucketOf(DateTime at, DateTime now);
Set<String> planMentorshipIds(List<PlanTerm> terms);
String? programmeStepTitle(String sessionId, List<PlanTerm> terms);
const sessionPeriodDays = 60;
```

**Rows** (`from` inclusive, `to` exclusive, every source windowed the same):

- **Mentoring**: each `sessions` row whose `viewerIsMentor` matches the side (`true` for mentor, `false` for mentee).
  Title: `programmeStepTitle(id, sources.terms)` — "Step {n} of {m} · {step title}", `n` the step's place in the term's
  steps ordered by `position` — else "Mentoring Session". Person: `counterpart`. Payment: `plan` when the pairing is in
  `planMentorshipIds(sources.terms)` (terms ACTIVE, COMPLETED, EXPIRED, REFUND_DUE or REFUNDED with a `mentorshipId`),
  else `free`. `needsNotes`: COMPLETED and `notes` blank.
- **Call**: each `bookings` row whose `side` matches. Title: the booking's. Person: `counterpart`. `purchase`: the
  `sources.purchases` row with that `purchaseId`, if any. Payment (`callPayment`; `purchasePaid` and `paidWithCredit`
  in `purchase_money.dart`): `due` when that purchase is CONFIRMED; once paid (`paidAt`, or PAID, FULFILLED,
  REFUND_DUE, REFUNDED), `free` at `pricePaisa` 0, else `paid`, a sale a session credit paid for (₹0 with `netPaisa`
  above 0, which only its mentor sees) reading `paid`; none, so no word, for a sale never paid or one the sources do
  not hold. The website guesses `paid` there; the device check of 8 Dec 2026 found every ₹0 call on Past reading
  "Paid", the closed sales not being among the sources. `proposedBy` from the purchase's booking.
- **Held**: each `sources.purchases` row that is a 1:1 (`ServiceType.oneOnOne`), has no booking, has
  `request.scheduledAt`, and is ACCEPTED or PENDING_PAYMENT: kind `call`, `held: true`, at `request.scheduledAt`,
  duration `request.durationMin ?? 30`, mode `request.mode ?? 'VIDEO'`, title the purchase's, person `buyer` (mentor
  side) or `mentor` (mentee side), payment `price` with `request.listPricePaisa`.
- **Group** (mentor side only): each `sources.groups` session not DRAFT; one item per occurrence (or one for the
  session when it has none); title the session's; `groupLine` "Day {seq} of {n} · " (only when n > 1) + "{taken} of
  {capacity} registered" ("{taken} registered" with no capacity); payment null.

**State**: CANCELLED → cancelled; COMPLETED → completed; NO_SHOW → noShow; REQUESTED (mentoring) → `awaitingYou` when
`awaiting` names the side, else `awaitingOther`; a held time → `awaitingOther` (mentor) or `awaitingYou` (mentee); a
SCHEDULED call with `proposedAt` → newTimeProposed; any other SCHEDULED item → inProgress from its start to its end,
else scheduled.

**Words** (the design's; SCR §04, §08):

| State | Mentor side | Mentee side | Tone |
|---|---|---|---|
| scheduled / inProgress | "Scheduled" / "In Progress" | same | mint |
| newTimeProposed | "New Time Proposed" | same | amber |
| awaitingYou | "Awaiting My Reply" | "Awaiting My Reply" | amber |
| awaitingOther | "Awaiting Mentee" | "Awaiting Mentor" | grey |
| completed | "Completed" | same | blue |
| cancelled / noShow | "Cancelled" / "No-Show" | same | grey |

Kind labels (plain grey `MentoringText.meta` with a 12 dp glyph, never a pill): "1:1 Call" (`LucideIcons.video`),
"Mentoring" (`LucideIcons.handshake`), "Group Session" (`LucideIcons.users`). Payment words, last on the meta line:
"Paid", "Plan", "Free", "Payment Due", or `inr(price)`. The meta line: "{Mon} · {7:30 PM} · {1 hr} · {Video Call} ·
{payment}" (`minutesLabel`, `modeLabel`); a date in another year than now's adds it after the weekday: "Mon · 4 Jan
2027 · 7:30 PM · …". The person line: "{name} · {subline}" (subline omitted when blank), two lines at most.

**Order and groups**: `newestFirst` sorts by `at` descending, else ascending (ties by id). `upcomingBucketOf`: the same
local day as now → today; the next seven days (tomorrow to now + 7 days) → nextSevenDays; later → later. Group labels
"Today · {n}", "Next 7 Days · {n}", "Later · {n}", each with its count of rows (`GroupLabel`, drawn in capitals:
"LATER · 1", as the website's board heads its groups; fix round 5, T3-7).

**`periodRange`**: upcoming = [today 00:00, +60 days), ascending; past60 = [today 00:00 − 60 days, now), descending;
month = [first of `month`, min(first of next month, now)), descending.

### 2.4 `SessionsFeed` (`sessions_feed.dart`)

```dart
class SessionFeedData { const SessionFeedData({this.sessions = const [], this.bookings = const []});
  final List<PairingSession> sessions; final List<RangeBooking> bookings; }
enum PastView { last60Days, byMonth }

class SessionsFeed extends ChangeNotifier {
  SessionsFeed(this.repository, {required this.side, DateTime Function()? now});
  final MentoringRepository repository;
  final MentoringSide side;
  DateTime get now;                          // `now` given, else mentoringNow()
  late final Loader<SessionFeedData> upcoming;
  late final Loader<SessionFeedData> past;   // the window of pastView/month
  PastView get pastView; DateTime get month; // first day of the month By Month shows (this month at first)
  bool get canGoToNextMonth;                 // false on this month
  Future<void> ensureUpcoming(); Future<void> ensurePast();
  Future<void> refresh();                    // reads again whichever of the two was read
  Future<void> showLast60Days(); Future<void> showByMonth(); Future<void> previousMonth(); Future<void> nextMonth();
  List<SessionItem> upcomingItems(SessionSources sources); // the 60 days, then bookedCallsFrom(their end), on either side
  List<SessionItem> pastItems(SessionSources sources);
  SessionItem? nextScheduled(SessionSources sources, {String? mentorshipId}); // earliest item of the 60 days (never a call booked beyond them), scheduled or in progress, not ended; of one pairing when given
}
```

Each load reads `sessionsBetween` and `bookingsBetween` for its window together. Items are built on each call from the
loaded feed and the sources the side passes, so a source reloaded after an action redraws the rows at once.

### 2.5 Widgets

**`MentoringSideFrame`** (`side_frame.dart`): the frame of both side screens (SCR "Shared conventions"; 02, 07).

```dart
class MentoringSideFrame extends StatelessWidget {
  const MentoringSideFrame({super.key, required this.title, required this.caption, required this.tabs,
      required this.selected, required this.onSelect, this.badges, required this.onCalendar,
      this.more = const [], required this.onBell, this.onBack, required this.body});
  final String title, caption; final List<String> tabs; final int selected; final ValueChanged<int> onSelect;
  final List<int>? badges; final VoidCallback onCalendar; final List<SideMoreEntry> more;
  final VoidCallback onBell; final VoidCallback? onBack; final Widget body;
}
class SideMoreEntry { const SideMoreEntry(this.label, {this.count, required this.onTap, required this.key});
  final String label; final int? count; final VoidCallback onTap; final String key; }
```

`MentoringPage` with `actions`: the calendar (`LucideIcons.calendarDays` 20, semantics "Calendar", key
`side-calendar`), then — when `more` is not empty — ⋯ (`LucideIcons.ellipsisVertical` 20, semantics "More", key
`side-more`), each in a 40 × 56 tap area as `BarEditButton`; the bell last. ⋯ opens a menu under it (white, soft
shadow, about 170 dp wide): each entry's label at the left and its count in grey at the right (keys
`side-more-<entry.key>`). Under the bar: the caption (`captionStyle` in `AppColors.onSurfaceVariant`, 16 dp sides, 10 dp
above, two lines at most), the five `SegmentTabs` (16 dp sides, 10 dp above and below) with `badges`, a 1 dp hairline,
then `body`.

**`SessionItemTile`** (`session_item_tile.dart`; SCR §04 row anatomy, `html/04-engagements-upcoming.html`):

```dart
class SessionItemMenu { const SessionItemMenu(this.label, this.onSelected, {this.danger = false}); … }
class SessionItemTile extends StatelessWidget {
  const SessionItemTile({super.key, required this.item, required this.now, this.buttons = const [],
      this.menu = const [], this.onTap, this.focused = false});
  final SessionItem item; final DateTime now; final List<Widget> buttons; final List<SessionItemMenu> menu;
  final VoidCallback? onTap; final bool focused;
}
Widget? sessionJoinButton(SessionItem item, DateTime now, {DateTime Function()? clock});
```

A `MentoringCard` (tint `MentoringColors.focus` when focused) holding: `WsDateTile(weekday: false, past:
item.ended(now))`, 12 dp, then the title (`MentoringText.cardTitle`, two lines) with ⋯ at its right edge
(`LucideIcons.ellipsisVertical` 18, tooltip "More", key `session-more-<id>`, a popup of `menu`; none when `menu` is
empty), the person line or `groupLine` (`MentoringText.body`), the meta line (`MentoringText.meta`), then one wrapping
line: kind label, `StatusPill`, and `buttons` pushed to the end. Key `session-item-<id>`. `sessionJoinButton` is a
`JoinButton` for a scheduled or in-progress item with a meeting link, on the item's own local day while `joinShown`
holds; null otherwise (before its window it is the greyed "Join from 5:45 PM").

**`SessionsList`** (`sessions_list.dart`):

```dart
class SessionsList extends StatefulWidget {
  const SessionsList({super.key, required this.feed, required this.past, required this.sources,
      required this.itemBuilder, this.after = const [], this.emptyAction, this.onEmptyAction,
      this.onNearEnd, this.onRefresh});
  final SessionsFeed feed; final bool past; final SessionSources sources;
  final Widget Function(BuildContext context, SessionItem item) itemBuilder;
  final List<Widget> after;         // sections drawn after the sessions (Past Engagements, Past Purchases)
  final String? emptyAction; final VoidCallback? onEmptyAction;   // the mentee's "Find a Mentor"
  final VoidCallback? onNearEnd;    // the list came within 400 dp of its end (paging `after`)
  final Future<void> Function()? onRefresh; // run with the feed's own refresh on a pull
}
```

Upcoming: the items under their group labels. Past: two Material 3 `ChoiceChip`s, **"Past 60 Days"** and **"By
Month"** (the selected one carries a tick), then for By Month a stepper "‹ November 2026 ›" (`monthLabel`; the arrows'
semantics "Previous Month" and "Next Month"; Next disabled on this month), then the items, newest first. Words: upcoming
empty "No Upcoming Sessions" / "No sessions booked in the next 60 days." (with `emptyAction` under it); past empty "No
Past Sessions" / "No sessions in the last 60 days. Select a month to look further back."; a month with none "No
sessions in November 2026."; a failed load "Unable to Load Sessions" with "Try Again". It is a `LoadedList` with its
own `ScrollController` (for `onNearEnd`).

**`PairingPlanRow`** (`side_rows.dart`; SCR §03, §07: one design for a mentee on the mentor side and a mentor on the
mentee side):

```dart
class PairingPlanRow extends StatelessWidget {
  const PairingPlanRow({super.key, required this.person, required this.statusLabel, required this.statusTone,
      required this.kindLine, required this.onOpen, this.subline, this.allowanceUsed, this.allowance,
      this.allowanceText, this.nextStep, this.nextLine, this.heldLine, this.onMessage, this.onPerson,
      this.menu = const [], this.focused = false});
}
class AllowanceSegments extends StatelessWidget { const AllowanceSegments({super.key, required this.used, required this.allowance}); }
```

Initials or photo (`PersonAvatar` 48), the name (`MentoringText.name`) with the pill at the right, `subline`, then
`MetaLine`s: `kindLine` (handshake glyph for a free mentorship, layers for a plan or programme), `AllowanceSegments`
with `allowanceText` under it when `allowance > 0` (one 6 dp segment per session up to 12, 4 dp apart, the used ones
`MentoringColors.green` on `AppColors.surfaceContainer`; above 12 a single bar), `nextStep` (`LucideIcons.listChecks`),
`nextLine` in mint ink (`LucideIcons.calendarClock`) or "No session booked yet", `heldLine` (`LucideIcons.clock`), then
[Message] (quiet) [Open] (solid) and, with `menu`, ⋯ at the right of the buttons. The row opens on `onOpen`.

**`GoalProgressRow`** (SCR §06, §11): the title (`cardTitle`) with a pill ("Open" blue, "Achieved" mint, "Dropped"
grey), "With {counterpartName} · Target {dayLabel}" or "With {name} · Achieved {dayLabel(achievedAt)}", a 6 dp bar and
"{progress}%". Key `goal-<id>`.

**`FoldLine`**: "{label} ({count})" with "Show" / "Hide" (`MentoringText.buttonQuiet`) at the right; a 1 dp hairline
above.

**`ClosedRow`** with `ClosedRowData closedPurchase(ServicePurchase p, MentoringSide side)`,
`closedTerm(PlanTerm t, MentoringSide side)`, `closedEnrolment(ProgrammeEnrolment e)` (SCR §05 rows 7–9, §09 rows
6–8): the title, the kind line, the outcome line, the amount at the right (`inr`, "Free" at 0; to the mentor a sale a
session credit paid for, in whole or in part (`paidWithCredit`: its earning, `netPaisa`, above its price), is worth
its list price, `request.listPricePaisa`, never "Free" or the buyer's part, and shows no amount where the sale does
not carry one), then the buttons and ⋯. A credit no larger than ICR's fee (a call above ₹7,500 at the 20% fee)
leaves the earning at or under the price, so that sale reads as what the buyer paid, as a discounted one does. A
closed term on the mentor's side (`closedTerm(t, MentoringSide.mentor)`, Mentees' Past Plans fold) leads with the
mentee's face (`ClosedRowData.person`, `PersonAvatar` 48) at the left of the title and the kind line, as a Mentees row
draws it, and the face opens their profile (`ClosedRow.onPerson`, `/members/<id>`); a closed purchase, a cohort place
and every closed row on the member's side have none, as the approved design (05, 09) draws them (R2-6, 11 Dec 2026).

| | Kind line | Outcome line |
|---|---|---|
| purchase, mentor side | "1:1 Call · {buyer}" ("Resource", "Group Session", "Written Consultation" by type) | FULFILLED: "Held {day}" (1:1, group seat) or "Delivered {day}" (resource, consultation), the day `fulfilledAt ?? booking.scheduledAt ?? paidAt`; REFUNDED: "Refunded {day}" + " · Reason: {cancelReason}"; CANCELLED: "Cancelled" + reason; DECLINED: "Declined" + reason; REFUND_DUE: "Refund due"; CONFIRMED with a completed booking: "Payment still due" |
| purchase, mentee side | "{ServiceType.label} · {mentor}" ("1:1 Call", "Resource", "Group Session") | as above |
| term | "Programme · {counterpart}" or "Ongoing Plan · {counterpart}" | COMPLETED "Completed", EXPIRED "Expired", DECLINED, CANCELLED, REFUNDED "… · Reason: …" |
| enrolment | "Cohort Programme · Applied as {role}" | its `statusLabel` |

**`LinkLine`**: a row with a 16 dp glyph and blue words ("Find Another Mentor", `LucideIcons.search`), hairline under.

**`revealOnce(GlobalKey key)`**: after the frame, `Scrollable.ensureVisible(alignment: 0.1, 300 ms)` once.

**`showPurchaseSheet(BuildContext context, {required ServicePurchase purchase, required MentoringSide side,
List<Widget> actions = const []})`** (`purchase_sheet.dart`): a modal sheet (`showDragHandle`, white, `useSafeArea`,
so one taller than the screen stops under the status bar) with the kind in
small grey capitals, the title (`MentoringText.hero`), "With {name}", the time (booking or set time) with
`daysFromNow`, duration · mode, the amount ("Paid ₹1,499"; "Free" when paid at ₹0; the price until it is paid; to
the mentor a sale a session credit paid for reads "Paid with a session credit", and one it paid in part "Paid {inr}
and a session credit", {inr} what the buyer paid; the mentor's adds "You earn {inr(netPaisa)}"), the status
pill, what happened (cancel, refund or decline reason; a reported problem's note), then `actions`.

**More pages** (`more_pages.dart`), each a pushed `MentoringPage` with today's tab content:

```dart
Future<void> openSavedMentorsPage(BuildContext context, {MyMentoringController? controller, MentorshipLinks? links}); // "Saved Mentors", SavedTab
Future<void> openCertificatesPage(BuildContext context, {MyMentoringController? controller, MentorshipLinks? links}); // "Certificates", CertificatesTab
Future<void> openReportsPage(BuildContext context, {MyMentoringController? controller, MentorshipLinks? links});      // "Reports", ReportsTab (a pairing opens with openPairing)
```

Each calls the controller's `ensureTab` for its tab first. With no `controller` (a link or a notice opens the page) the
page makes its own from `MentoringRepository(api: context.read<ApiClient>())` and disposes it; links resolve as
`MentorshipLinks.resolve(context, links)`. `SavedTab`, `CertificatesTab`, `ReportsTab` stay in
`my_mentoring_tabs.dart` (S3 keeps them).

**`showAddGoalFlow(BuildContext context, {required MentoringRepository repository, required List<Pairing> pairings,
required String chooseTitle})`** (`add_goal.dart`) → `Future<bool>`: with one live pairing it opens that pairing's
`GoalForm` (`PairingController(repository, id)`); with more, a sheet titled `chooseTitle` ("Choose a Mentee" /
"Choose a Mentor"; `useSafeArea`) lists them (`PersonRow`), then the form. True when a goal was added. The form names
the other person, since a side's Goals tab does not show them behind it (`GoalForm.withName`, the pairing's
`counterpart.firstName`): "A goal you and {first} agree to work towards. Either of you can update it." (a pairing's
own Goals keep "A goal you both agree to work towards."). Its example reads "Lead a site audit end to end", in no one's
voice, since either side may add the goal (the website's "Lead a full RFQ cycle end to end").

**`openHostedGroupSession(BuildContext context, String groupSessionId)`** (`hosted_session.dart`): reads
`OfferingsRepository(api).session(id)` and shows `showSessionSheet(context, OfferingsController(repo), session)` (the
host's sheet: days, roster, Record Attendance, Edit, Cancel). A failed read says the API's sentence.

### 2.6 The calendar (`mentoring_calendar.dart`; decision 8, R7)

```dart
Future<void> openMentoringCalendar(BuildContext context, {MentoringSide? side, MentorshipLinks? links,
    MentoringRepository? repository, void Function(CalendarItem item)? onOpenOwnCall});
class MentoringCalendarScreen extends StatefulWidget { /* same parameters, plus `DateTime Function()? now` */ }
class MentoringCalendarController extends ChangeNotifier {
  MentoringCalendarController(MentoringRepository repository, {MentoringSide? side,
      Set<MentoringSide> sides = bothMentoringSides, DateTime Function()? now});
  DateTime get month; MentoringSide? get side; void setSide(MentoringSide? side);  // null = All
  Set<MentoringSide> get sides; bool get choosesSide; Future<void> setSides(Set<MentoringSide> sides);
  late final Loader<List<CalendarItem>> items;   // calendarFor(month, next month)
  List<CalendarItem> get shown;                  // items on the chosen side (all with null)
  Future<void> previousMonth(); Future<void> nextMonth(); Future<void> goToMonth(DateTime day);
}
class CalendarEntrySheet extends StatelessWidget { … }
```

`calendarFor(from, to)` reads the two feeds and `hostedGroupSessions()` (side mentor) and `registeredGroupSessions()`
(side mentee, past ones included), one item per occurrence inside the window; every item carries its `side`. A group
read that fails leaves its items out; a feed that fails fails the month.

(10 Dec 2026) The controller and the screen take the member's `sides` (both by default, `bothMentoringSides`). The
chips are drawn only for a member on both sides (`choosesSide`, the website's `showRole`); `setSide` ignores a side for
a member on one, and `setSides` follows the page (the chips come with a second side and go with it, back to All; a
side gained reads the month again). `calendarFor(from, to, {hostedGroups, registeredGroups})` reads each side's group
sessions only while the member holds that side (the website's `useMyGroups`).

`MentoringPage` titled "Calendar" (bell). The body: chips "All", "Mentor", "Mentee" (`ChipRow` of `IcrChip`, the chosen
one `ChipTone.primary`; opening on `side`, All when null), the `MonthGrid` with the shown items' marks (every status, as
the website's grid: a day holding something cancelled or missed keeps a grey dot beside its kinds' dots, and that row is
struck through and grey, its bar too, the website's `isStruck`; fix round 5, T3-1), the legend ("Mentoring", "1:1 Call",
"Group Session": the session rows' kind names, R5; a booking is not always paid),
the day heading and the day's rows (as today's calendar rows: colour bar, title, span · name, status), "No events on
this day.". A row opens `CalendarEntrySheet`: the legend's kind in capitals ("MENTORING", "1:1 CALL", "GROUP
SESSION"), title, when, length and mode, "With {name}" or "Hosted by
{name}", status, then Join (in its window), "Open Mentorship" (`openPairing`), "Open Booking" and "Open Session".
**Open Booking**: an item on the side the calendar was opened from, with `onOpenOwnCall` given, closes the sheet and the
calendar and calls it; otherwise `links.openSite` with `mentorSidePath(focusId: purchaseId)` (mentor item) or
`/mentorship/my/sessions/<purchaseId>` (mentee item). **Open Session**: a hosted item → `openHostedGroupSession`; a
registered item → `openGroupSession`. A failed month: "Unable to Load My Calendar" with "Try Again". Item titles
follow §2.3 (a mentoring item reads "Mentoring Session" or its programme step).

### 2.7 `sides.dart`

```dart
export '../my_mentoring_controller.dart' show MentoringSide;
enum MentorTab { mentees('Mentees'), upcoming('Upcoming'), past('Past'), requests('Requests'), goals('Goals');
  const MentorTab(this.label); final String label; static MentorTab? fromSub(String? sub); }   // sub = name
enum MenteeTab { mentors('Mentors'), upcoming('Upcoming'), past('Past'), requests('Requests'), goals('Goals'); … }
const mentorSideTitle = 'My Mentor Engagements';
const mentorSideCaption = 'Manage mentoring relationships where you provide guidance to other professionals.';
const menteeSideTitle = 'My Mentoring Sessions';
const menteeSideCaption = 'Manage your learning and development engagements with other mentors.';
String mentorSidePath({MentorTab? tab, String? focusId});      // '/mentorship/my?tab=work[&sub=<tab>][&focus=<id>]'
String menteeSidePath({MenteeTab? tab, String? purchaseId});   // '/mentorship/my?tab=purchases[&sub=<tab>][&purchase=<id>]'
```

---

## 3. My Mentor Engagements (S1)

Files: `lib/features/mentorship_my/mentor_side/` (§9). Design: PNGs 02–06, SCR §02–§06.

### 3.1 Entry, screen and controller

```dart
Future<void> openMentorEngagements(BuildContext context, {MentorTab? tab, String? focusId, MentorshipLinks? links});
class MentorEngagementsScreen extends StatefulWidget {
  const MentorEngagementsScreen({super.key, this.initialTab, this.focusId, this.onBack, this.links, this.repository, this.now});
  final MentorTab? initialTab; final String? focusId; final VoidCallback? onBack; final MentorshipLinks? links;
  final MentorDeskRepository? repository;   // a seam for tests; MentorDeskRepository(api) by default
  final DateTime Function()? now;
}
class MentorEngagementsController extends ChangeNotifier {
  MentorEngagementsController(MentorDeskRepository repository, {DateTime Function()? now, String? viewerId});
  final MentorDeskController desk;          // MentorDeskController(repository): sold, terms, roster, its `mentoring` (requests, pairings, goals, certificates, concerns) and its actions
  final SessionsFeed feed;                  // SessionsFeed(repository.mentoring, side: MentoringSide.mentor)
  late final Loader<List<GroupSession>> hosted;            // repository.mentoring.hostedGroupSessions()
  late final PagedLoader<ServicePurchase> pastSales;       // purchasesPage(seller: true, scope: 'closed', page, limit: 20)
  SessionSources get sources;               // purchases: desk.sold (their purchases), then pastSales.items; terms: desk.terms, groups: hosted
  MentorRequestsModel get requests;         // buildMentorRequests(...) over what is loaded
  Future<void> start();                     // §3.2
}
```

The frame: `MentoringSideFrame(title: mentorSideTitle, caption: mentorSideCaption, tabs: MentorTab labels, badges: [0,
0, 0, requests.count, 0], more: [Certificates (count), Reports (count, only with a concern)])`; the calendar icon opens
`openMentoringCalendar(side: MentoringSide.mentor, onOpenOwnCall: <select the tab listing that purchase and ring it>)`.

S1 uses only these members of `MentorDeskController` (S3 keeps them): `repository`, `mentoring`, `roster`, `sold`,
`terms`, `now`, `refreshCore()`, `acceptSession`, `declineSession`, `withdrawHeld`, `decideTerm`, `completeCall`,
`cancelCall`, `proposeMove`, `answerMove`, `respondIssue`, `setCallLink` (through `CallLinkForm`); and of
`desk_forms.dart`: `AcceptSessionForm`, `ProposeMoveForm`, `CallLinkForm`, `buyerName`, the limits. It never uses the
Desk's derived lists (`requestCount`, `workCount`, `freeRequests`, `issues`, …), which S3 deletes, nor the Dashboard's
own reads (`dashboard`, `sessions/upcoming`): `refreshCore()` reads only the received requests, the sales and the
sold terms.

### 3.2 Start, opening tab, focus

`start()` reads `desk.refreshCore()`, `desk.roster`, `desk.mentoring.pairings`, `hosted`, `feed.ensureUpcoming()`,
the first page of closed sales (`pastSales.load()`), `desk.mentoring.certificates` and `desk.mentoring.concerns` (the
⋯ counts). The closed sales are read at start (owner, 9 Dec 2026) because a call held earlier today, whose sale has
closed, reads its payment word from them on Upcoming, as the mentee's side reads its closed purchases at start. It does
**not** gate on the profile's status (decision 12). The body shows `LoadedList(loading)` until the received requests,
sold purchases, terms and hosted sessions are loaded; then, with no `initialTab` and no `focusId`, the tab is Requests
when `requests.count > 0`, else Mentees. A tab's other reads load when it is first opened (Past: `feed.ensurePast()`,
and `pastSales.ensure()`, which reads only when the first read failed; Goals: `desk.mentoring.goals`).

**Focus** (`mentorTabFor(String focusId, MentorEngagementsSnapshot s)`, pure, in `mentor_asks.dart`): a pending request
to be mentored → requests; an answered one → requests with Recently Answered open; a sold purchase in Action Needed or
Awaiting Their Reply → requests; a booked call → upcoming; a plan term PENDING_MENTOR or PENDING_PAYMENT → requests,
ACTIVE → mentees, ended → mentees with Finished open; a pairing (roster or finished) → mentees; a hosted group session
with attendance to record → requests, else upcoming; anything else → `repository.mentoring.purchase(id)` and, when it is
a closed sale, past (ringed only when on the loaded page); a failed read → the default tab. The row is ringed (C11).

### 3.3 Mentees (SCR §03)

Rows: `desk.roster` (live pairings as mentor), each with the sold term ACTIVE on the same `mentorshipId`, sorted by
`feed.nextScheduled(sources, mentorshipId:)` (soonest first; none last, then by name). Above them, grey: "{a} active ·
{p} paused · soonest session first" (a part with 0 left out; the line only with a row). `PairingPlanRow` per row:

| Part | Free mentorship | Ongoing plan | Programme |
|---|---|---|---|
| pill | `PairingStatus.label` (Active mint, Paused amber) | same | same |
| kind line | "Free Mentorship · {cadence label} · Since {dayLabel(startedAt)}" | "{title} · Ongoing Plan · {inr(totalPaisa)}/month" ("/{n} months" for a longer period) | "{title} · Programme · {steps.length} sessions in order" |
| allowance | — | "{left} of {n} sessions left · Term ends {dayLabel(periodEnd)}" | same |
| next step | — | — | "Next step: Step {k} of {m} · {title}" |
| next | "Next: {whenLabel} ({daysFromNow})" or "No session booked yet" | same | same |
| held | "{countLabel(sessionsCount, 'session')} held · {minutesLabel(totalMinutes)}" ("No sessions held yet" at 0) | same | same |

Message → `links.messagePairing`; Open (and a tap) → `openPairing`, then `start()` again. ⋯ (active pairings only):
"Book a Session" (`openSessionForm` for the pairing; a mentor's booking is set at once) and, with an ACTIVE term,
"Refund This Term" (C14 sheet: title "Refund This Term"; subtitle "This ends the term today, reverses your earnings for
it and notifies {name}. Sessions already held are not affected. The ICR team processes the refund."; label "Reason
(Optional)"; submit "Refund Term"; optional; at most 500; danger; done "Refunded. {first name} has been notified.";
reloads `desk.terms` and `feed`). Paused rows have no ⋯.

"Finished ({n})" fold (closed): pairings from `desk.mentoring.pairings` with `viewerIsMentor` and not live, each with
its latest sold term, pill "Completed" or "Ended", only [Open]. Empty: "No Mentees Yet" / "When you accept a request or
a member pays for a plan, your mentee will appear here, with their sessions, goals and notes." / [Open Offerings] →
`links.openSite('/mentorship/mentor?tab=services')`. Failed: "Unable to Load My Mentees" / "Try Again".

### 3.4 Upcoming (SCR §04)

`SessionsList(feed, past: false, sources)` with `SessionItemTile`s:

| Item | Buttons | ⋯ |
|---|---|---|
| mentoring, scheduled | Join (§2.5), [Message] (pairing) | "Move Session" (`openSessionForm` with the session), "Cancel Session" (text sheet "Cancel This Session?", reason ≥ 3 → `PairingController.cancel`), "Open Mentorship" |
| mentoring, awaitingYou | [Review Request] (solid) → `openPairing` | "Open Mentorship" |
| mentoring, awaitingOther | [Message] | "Cancel Session", "Open Mentorship" |
| call, scheduled | Join, [Message] (purchase) | "Propose a New Time" (`ProposeMoveForm`), the link entry, "Cancel Session" (sheet "Cancel This Session?" / "Cancel Session" → `cancelCall`) |
| call, started (now ≥ its start) and no move asked by the buyer | Join, [Message] | "Mark as Held" (→ `completeCall`), the link entry, "Cancel Session" |
| call, buyer asked to move | [Review the Move] (solid; select Requests, ring `move:<purchaseId>`), [Message] | the link entry, "Cancel Session" |
| call, mentor asked to move | [Message] | "Withdraw the Time" (→ `answerMove(accept: false)`), the link entry, "Cancel Session" |
| held | [Message] | "Withdraw the Time" (dialog "Withdraw This Time?" / "Keep It" / "Withdraw" → `withdrawHeld`) |
| group | [Open Session] (`openHostedGroupSession`) | — |
| cancelled, completed | [Message] | — |

**The link entry** (the website's "Add meeting link" / "Change link"): "Add Meeting Link", or "Change Meeting Link"
once the booking has one, on any booked call still SCHEDULED (the API sets a link on nothing else), never on a time
only held; it opens `CallLinkForm` ("Meeting Link", "Save Link"; an empty field clears the link → `setCallLink`), done
"Link saved.". The call's sheet carries the same entry as a button. A call that has started is never moved (the API
refuses a new time once it has started) and may be marked held from its start, as the website's ended-or-live
branch has it; a move the buyer asked for is answered first. After the 60 days, Upcoming lists every call booked on an
open sale beyond them (`bookedCallsFrom`), under Later with the same buttons and ⋯, as the website's board lists every
booked call: so a call months ahead keeps its link entry, Propose a New Time and Cancel Session, and the calendar's
Open Booking rings it (the device check of 8 Dec 2026 landed on an empty tab). The mentee's Upcoming lists them the
same way (§4.4). The next-session lines (C16) still look 60 days ahead, the owner's call.

A tap: mentoring → `openPairing`; call or held → `showPurchaseSheet(side: mentor)` with the row's buttons; group →
`openHostedGroupSession`. After any action, `desk.sold`, `desk.terms` and `feed` are read again, each once: a Desk
action that already read `sold` or `terms` again is not followed by a second read (`afterAction(soldRead:,
termsRead:)`), and the first page of Past Engagements (the closed sales) is read again, since a call marked held or
cancelled closes its sale and its row then reads its payment word from there. A pull on Upcoming
(`refreshSessions`) reads `desk.sold`, `desk.terms`, `hosted` and that first page of closed sales again, so a sale
the mentee closed after the screen opened shows its word on the pull too (the review of 9 Dec 2026, afternoon).

### 3.5 Past (SCR §05)

`SessionsList(feed, past: true, sources, after: [Past Engagements])`. Items: a completed mentoring item with
`needsNotes` gets [Add Notes] (→ `openPairing`) and [Message]; other mentoring and call items [Message]; a group item
[Open Session]. **Past Engagements**: `SectionTitle(title: 'Past Engagements', note: 'Newest First')` (the note only
while the list has rows, R2-2), then `pastSales.items` as `ClosedRow(closedPurchase(p, MentoringSide.mentor))` with
[Message] (the purchase's thread, `closedSaleButtons`, as the website's `HistoryRow`; a tap → `showPurchaseSheet`, which
carries the same [Message]; fix round 5, T3-5), more as the list nears its end (`onNearEnd` → `pastSales.loadMore()`, a
small spinner while loading), empty "Nothing has finished yet.".

### 3.6 Requests (SCR §02)

`mentor_asks.dart` (pure):

```dart
enum MentorAskKind { mentoringRequest, sessionRequest, programmeRequest, moveRequested, problemReported, callToClose,
  attendanceToRecord, missedSessionReported }
class MentorAsk { final MentorAskKind kind; final String key; final Person? person; final DateTime? deadline;
  final bool urgent; final MentoringRequest? request; final SoldRow? sold; final PlanTerm? term; final GroupSession? group; }
enum MentorWaitKind { heldTime, movedByMe, paymentDue, unpaidTerm }
class MentorWait { final MentorWaitKind kind; final String key; final Person? person; final DateTime at;
  final SoldRow? sold; final PlanTerm? term; }
class MentorRequestsModel { final List<MentorAsk> actionNeeded; final List<MentorWait> awaiting;
  final List<MentoringRequest> recentlyAnswered; int get count => actionNeeded.length; }
MentorRequestsModel buildMentorRequests({required List<MentoringRequest> incoming, required List<SoldRow> sold,
    required List<PlanTerm> terms, required List<GroupSession> hosted, required DateTime now, String? viewerId});
MentorTab mentorTabFor(String focusId, MentorEngagementsSnapshot snapshot);
Future<int> countMentorAsks(ApiClient api, {String? viewerId, DateTime? now});            // for the drawer (S3)
Future<MentorGlance> loadMentorGlance(ApiClient api, {String? viewerId, DateTime? now}); // for the Dashboard (S3)
class MentorGlance { final int asks; final SessionItem? next; }
```

**Action Needed** (the badge; the same number in the drawer and on the Dashboard). Constants (the website's):
`serviceRequestTtlDays = 7`, `planRequestTtlDays = 21`, `planPaymentTtlDays = 7`, `sessionAutoCloseHours = 6`,
`noShowObjectionHours = 48`.

| Kind | From | Key | Deadline (orders; drawn at the right where named) |
|---|---|---|---|
| Mentoring Request | incoming PENDING | `preq:<id>` | `expiresAt` (not drawn; the line says it) |
| Session Request | sold `SoldRow.sessionRequest` | `sreq:<id>` | (`timeDeclinedAt ?? createdAt`) + 7 days: "Expires {weekdayDay}" |
| Programme Request | sold term PENDING_MENTOR | `req:<id>` | `createdAt` + 21 days: "Expires {weekdayDay}" |
| Move Requested | `moveAskedByBuyer` and not over | `move:<id>` | the booked time |
| Problem Reported | `openIssue` | `issue:<id>` | none; urgent |
| Call to Close | a booked call whose end has passed | `call:<id>` | end + 6 h: "Settles {whenLabel}" |
| Attendance to Record | a hosted group with a price, SCHEDULED, a scheduled day already over | `grp:<id>` | that day's end + 6 h |
| Missed Session Reported | booking NO_SHOW, reported against the mentor (`noShowBy` MENTOR, or BOTH and reported by someone else), not objected or resolved, within 48 h | `noshow:<id>` | reported + 48 h: "Answer by {whenLabel}"; urgent |

Order: urgent first, then soonest deadline, then those without one. **Awaiting Their Reply**: held times (pill "Awaiting
Answer"), the mentor's own move proposals (pill "New Time Requested"), CONFIRMED calls (pill "Payment Due"), sold terms
PENDING_PAYMENT (pill "Payment Due", deadline `decidedAt ?? createdAt` + 7 days), soonest first. **Recently
Answered**: incoming not PENDING, newest first, five at most (C15).

Rows (SCR §02 (c)): the person's tile, "{name}" bold with " · {kind}" grey on the same line (a group's title in place of
a name), the deadline grey at the right where named, then:

- **Mentoring Request**: `RequestCard`'s lines ("Mentee · {stage} · Asked you on {day}", message, focus pills, "Match
  score {n}%", "Expires in {n} days if not answered"); [Accept] (solid, check) [Decline] [View Profile]. Accept and
  Decline are `respondToRequest(context, desk.mentoring, r, accept:)`; View Profile → `links.openSite('/members/<menteeId>')`.
- **Session Request**: "Requested a 1:1 session"; "{title} · {minutes} · {mode} · {price}"; the topic in quotes;
  "Preferred times: {text}"; an earlier "asked for another time" note as a grey callout; [Accept and Set Time]
  (`AcceptSessionForm`) [Decline] (text sheet "Decline This Request?", "Reason", 5–500, "Decline Request") [Message].
- **Programme Request**: "Requested a programme" (or "Requested a plan"); "{title} · Programme · {n} sessions ·
  {price}"; "No payment is taken until you accept."; [Accept] [Decline] (the Desk's decide sheets).
- **Move Requested**: "{title} · 1:1 Call · {minutes} · {price} Paid"; "Booked: {when}"; "Requested: {when}" (mint);
  the note in quotes; [Accept New Time] (solid) [Offer Another Time] (`ProposeMoveForm`) [Keep the Booked Time].
- **Problem Reported**: the title; "Reported {day}"; the note in quotes; a mint callout "You replied {day}: …" once
  answered; [Reply] / [Reply Again] (the Desk's reply sheet → `respondIssue`) [Message].
- **Call to Close**: "{title} · 1:1 Call · {minutes}"; "Booked: {when}"; [Mark as Held] (solid) [Cancel Session]
  (danger) [Message].
- **Attendance to Record**: "{Day k of n · }{seats}"; "Paid seats are settled to you once attendance for the final day
  is recorded, whether or not each attendee is marked present."; [Record Attendance] → `openHostedGroupSession`.
- **Missed Session Reported**: "Says you missed this session"; the reporter's note in quotes; [Open to Answer] (C14
  sheet: title "Answer This Report", subtitle "The other person sees your answer, and ICR decides. Nothing settles until
  it has.", label "What Happened", 5–500, submit "Send Answer" → `objectNoShow`; done "Answer sent.") [Message].
- **Awaiting Their Reply** rows: held → "{title} · {minutes} · {mode} · {price}", "You set {when}", "They answer by
  {whenLabel(payBy)}", [Message] [Withdraw This Time] (the dialog of §3.4); moved by me → "Booked: {when}", "You
  offered: {when}", [Message] [Withdraw the Time]; payment due → "Held {day}. Payment is still due." [Message]; unpaid
  term → "{title} · Programme · {n} sessions · {price}", "You accepted on {dayLabel(decidedAt)}", "Lapses if it is not
  paid by {weekdayDay}", [Message] (`MessagingLauncher.withPerson` with the buyer).

Sections: `SectionTitle('Action Needed', note: 'Most Urgent First')`, `SectionTitle('Awaiting Their Reply')` (only
with rows), `FoldLine('Recently Answered', n)` (only with rows; read "Earlier (n)", §10). Its rows read in the live rows'
order (`_RequestFrame`, PNG 02): "{name} · Mentoring Request", the outcome pill ("Accepted" mint, "Declined" red,
"Withdrawn" or "Expired" grey), "Mentee · {stage} · Asked you on {day}", the request as an italic quote in “ ”, the
focus pills, "Match score {n}%", then the mentor's answer as a mint callout "You replied {day}: {note}" (as a
Problem Reported row's); no buttons; key `answered-req-<id>`. Nothing
waiting: an `EmptyNote(compact)` "Nothing Needs My Attention" with "Your next session is {whenLabel} with {name}."
(C16) or "Mentoring requests, session requests and programme requests will appear here.". Failed: "Unable to Load My
Requests" / "Try Again". Keys `ask-<key>`, `wait-<key>`.

### 3.7 Goals (SCR §06)

`desk.mentoring.goals` kept to pairings where the member is the mentor. Line: "{o} open · {a} achieved · {avg}% average
progress", the mentee side's own `goalsSummaryLine` (`sessions/side_rows.dart`: a count of nothing left out, progress
held to 0–100, no line when nothing counts) with a quiet [Add Goal] (plus glyph) at its right (`showAddGoalFlow(chooseTitle: 'Choose a Mentee')` over the
live mentees; no button without one; reloads goals). Rows `GoalProgressRow`: open ones by target date (none last),
then achieved (newest first), then dropped. A row opens its pairing. Empty: "No Goals Yet" / with a live mentee, whom
the [Add Goal] under it offers, "Add one with a mentee, and its progress will appear here."; with none, "A goal is set
with a mentee on the mentorship page, and its progress will appear here.". Failed: "Unable to Load My Goals".

### 3.8 ⋯ (R1)

"Certificates" (count) → `openCertificatesPage(controller: desk.mentoring)`; "Reports" (count, only when
`desk.mentoring.concerns` holds one) → `openReportsPage`.

---

## 4. My Mentoring Sessions (S2)

Files: `lib/features/mentorship_my/mentee_side/` (§9). Design: PNGs 07–11, SCR §07–§11.

### 4.1 Entry, screen and controller

```dart
Future<void> openMenteeSessions(BuildContext context, {MenteeTab? tab, String? focusPurchaseId, MentorshipLinks? links});
class MenteeSessionsScreen extends StatefulWidget {
  const MenteeSessionsScreen({super.key, this.initialTab, this.focusPurchaseId, this.onBack, this.links, this.repository, this.now});
  final MenteeTab? initialTab; final String? focusPurchaseId; final VoidCallback? onBack; final MentorshipLinks? links;
  final MentoringRepository? repository; final DateTime Function()? now;
}
class MenteeSessionsController extends ChangeNotifier {
  MenteeSessionsController(MentoringRepository repository, {DateTime Function()? now});
  final MyMentoringController my;          // pairings, sent, quota, intent, goals, focusOptions, saved, certificates, concerns, book (terms, seats, enrolments, flows)
  final SessionsFeed feed;                 // side: MentoringSide.mentee
  late final Loader<List<ServicePurchase>> openPurchases;    // purchasesWhere(seller: false, scope: 'open', requests: 'exclude')
  late final Loader<List<ServicePurchase>> sessionRequests;  // purchasesWhere(seller: false, scope: 'all', requests: 'only')
  late final PagedLoader<ServicePurchase> pastPurchases;     // purchasesPage(seller: false, scope: 'closed', requests: 'exclude')
  late final Loader<List<RecommendedMentor>> recommended;
  late final Loader<MatchingFacts> matching;
  SessionSources get sources;   // purchases: openPurchases + sessionRequests + pastPurchases.items, terms: my.book.terms
  int get requestsBadge;        // pending sent requests + REQUESTED session requests + ACCEPTED/PENDING_PAYMENT ones
  Future<void> start();
}
```

Frame: `MentoringSideFrame(title: menteeSideTitle, caption: menteeSideCaption, tabs: MenteeTab labels, badges:
[0, 0, 0, requestsBadge, 0], more: [Saved Mentors (count), Certificates (count), Reports (count, only with a
concern)])`; calendar → `openMentoringCalendar(side: MentoringSide.mentee, onOpenOwnCall: …)`, whose Open Booking
rings the call's purchase on the tab that lists it (`tabListing`, §4.2, once the purchases have answered:
`purchasesSettled`), as a notice about the same purchase is placed, since the website's calendar and its notices both
open the purchase. A booked call is under Mentors, near or beyond the 60 days (Action Needed while it waits on the
member, else Active), where its answers, its moves and its problem report are; Upcoming lists it too (§4.4). The
afternoon's review of 9 Dec 2026 took back the integration's ringing of its Upcoming row, which showed neither a
report's line nor Withdraw Report and left the calendar and the notices landing apart. The screen always opens
on Mentors unless a tab or a purchase is given. `start()` reads `my.pairings`, `my.sent`, `my.quota`, `my.book.terms`,
`my.book.seats`, `my.book.enrolments`, `openPurchases`, `sessionRequests`, `pastPurchases` (page 1, for C8),
`feed.ensureUpcoming()`, `recommended`, `my.saved`, `my.certificates`, `my.concerns`. Goals reads `my.goals`,
`my.intent`, `my.focusOptions`, `matching` on first open.

### 4.2 Where a purchase lives (`mentee_purchases.dart`, pure)

```dart
enum MenteeHome { requests, needs, active, past }
MenteeHome menteeHomeOf(ServicePurchase p);
MenteeHome termHomeOf(PlanTerm t);                // PENDING_PAYMENT needs; PENDING_MENTOR, ACTIVE active; else past
bool movePendingOnMe(ServicePurchase p); bool movePendingOnThem(ServicePurchase p);   // copied from purchases_tab.dart
bool canReportProblem(ServicePurchase p);          // PAID or FULFILLED with no report open (the API's reportIssue)
List<String> menteeSheetNotes(ServicePurchase p); // a late answer to decide, an open report, the mentor's reply
```

`menteeHomeOf`: a 1:1 with no booking, not paid, with a request → requests (all its states); CONFIRMED, a booked call
the mentor asked to move, a written consultation answered after its deadline and waiting on the member's decision
(`lateAnswerPending`), or a FULFILLED 1:1 with no review → needs (C8); PAID or PENDING_PAYMENT → active; anything else
→ past. Which list holds a purchase is the API's to say (`openPurchaseWhere` also keeps open a REFUND_DUE consultation
inside the late-answer window and anything with a problem report open), so a row from `openPurchases` whose home reads
past is drawn under Active. A `focusPurchaseId` is placed by list, as the website's `MenteeSessionsWorkspace` does: once
`openPurchases`, `sessionRequests` and `pastPurchases` (page 1) have each answered or failed
(`MenteeSessionsController.purchasesSettled`), `tabListing(id)` opens Requests when `sessionRequests` holds it, Mentors
when `openPurchases` or `toReview` does, Past when `pastPurchaseRows` does, and Mentors otherwise (a purchase no list
holds, or a failed read); `purchase-<id>` is then ringed. There is no read of the single purchase.

### 4.3 Mentors (SCR §07)

Mentor rows: live pairings from `my.pairings` where the member is the mentee, each with the bought term ACTIVE on it,
`PairingPlanRow` as §3.3 with the mentee's words: allowance "{left} of {n} sessions left · use by {dayLabel}", the
person `mentor`, no ⋯; Message → `links.messagePairing`; Open → `openPairing`. Then `LinkLine('Find Another Mentor')` →
`links.directory`. Then `GroupLabel('Action Needed')` and `GroupLabel('Active')` (each only with rows), then
`FoldLine('Finished', n)` (finished pairings as mentee, [Open] only), then `SectionTitle('Recommended for You', action:
'Browse All Mentors')` with up to three rows (`PersonRow`, "{n}% match" mint pill; a tap → `links.mentor`).

Purchase rows (copied from `purchases_tab.dart` and restyled to SCR §07 (c); keys `purchase-<id>`, `term-<id>`,
`seat-<id>`, `enrolment-<id>`; a tap on the title → `showPurchaseSheet(side: mentee)`):

| Row | Lines | Buttons |
|---|---|---|
| CONFIRMED call | "1:1 Session with {mentor} · {price}"; amber "Booked for {when}. Payment of {inr} is due to confirm it." | [Pay ₹X] (solid, `showPaySessionSheet`) [Cancel] (danger, `showCancelBookingSheet`; only while the booking is SCHEDULED: once the call is held the API refuses to cancel it, and the website's card offers no Cancel then) |
| booked call, the mentor asked to move | "1:1 Session with {mentor} · {price}"; "{when} ({daysFromNow}) · {minutes} · {mode}"; amber "{first} asks to move this to {when}. “{note}”" with [Accept New Time] [Keep Booked Time] | [Message], Join on the day |
| booked call, the member asked to move | as above with grey "You asked to move this to {when}. Waiting for {first}." with [Withdraw Request] | [Message] |
| booked call | as above, no callout | Join on the day, [Message] |
| FULFILLED 1:1, no review | "1:1 Session with {mentor} · {price}"; "Held {day}" | [Leave a Review] (solid) [Message] |
| resource (PAID) | "Resource from {mentor} · {price}" | [Download] [Message] |
| group seat purchase (PAID) | "Group Session · Hosted by {mentor}" | [Open Session] |
| written consultation answered late (REFUND_DUE, `lateAnswerPending`; needs) | "Written Consultation from {mentor} · {price}"; amber "{first} answered after the deadline ({when}). If you accept the answer, the refund is cancelled. If you keep the refund, you can still read the answer. Decide by {day}. If you do nothing, the refund stands." with [Accept the Answer] [Keep the Refund] (`book.decideLateAnswer`) | — |
| any other REFUND_DUE (active, by the API's list) | as its kind; amber "A refund is due to you. ICR is processing it." | — |
| a problem report open (`issueOpen`; active, by the API's list) | as its kind; grey "Problem reported on {day}. The ICR team is reviewing it." with [Withdraw Report] (danger, asks first, `book.withdrawIssue`); "{first} replied: “{note}”" once the mentor answers | as its kind |
| term PENDING_PAYMENT | "Programme with {mentor} · {n} sessions · {inr}"; amber "{first} accepted. Payment of {inr} starts it." | [Pay ₹X] [Withdraw] |
| term PENDING_MENTOR | as above; grey "Waiting for {first} to accept. You pay only after they do." | [Withdraw] |
| term ACTIVE | "{Programme or Ongoing Plan} with {mentor} · {n} sessions · {inr}", allowance line | [Schedule a Session] or [Open Mentorship]; [Do Not Renew] (an ongoing plan) |
| seat held / waitlisted | "Group Session · Hosted by {host} · {minutes} · {mode}"; "Day {k}: {when}" (the next day; "{when}" for one) | [Open Session] (`openGroupSession`); [Give Up Seat] (a free seat) |
| cohort place | "Cohort Programme · Applied as {role}" | [Open Programme] [Withdraw] |

Pills keep the app's words (`PurchaseStatus.label`, `PlanTerm.statusLabel`, "Seat Held", "Waitlisted"). A row's
{price} is what was paid once paid ("Free" at ₹0, a call a session credit paid for included, as its sheet says), the
price to pay until then (`purchasePrice`). The sheet a tap opens (`MenteePurchaseRow.sheetActions`) repeats the
late-answer and report lines (`menteeSheetNotes`) and adds, after the row's buttons, "Ask to Move" (`canAskToMove`: a
booked call, paid or still to pay for, not started, with no move and no report open) and "Cancel Session"
(`canCancelCall`: a paid call booked and not over), however far ahead the call is, then "Report a Problem"
(`canReportProblem`: PAID or FULFILLED with no report open, as the API's `reportIssue` allows). On a call still to pay
for (CONFIRMED), "Ask to Move" sits between the row's [Pay ₹X] and [Cancel], whose Cancel releases the booking; the row
itself keeps [Pay ₹X] [Cancel]. The owner's call of 9 Dec 2026, as the website's card offers it: the API's
`proposeReschedule` takes a move on any booked 1:1 whose booking is still SCHEDULED, CONFIRMED included, and refuses
one once the call has started, while a report is open, while the other side's move waits, and after two moves
(`BOOKING_MAX_RESCHEDULES`); the app, like the website, leaves the last to the API's refusal, shown in the move sheet. Every flow is
today's (`purchases_flows.dart`, `PurchasesBook`); after one, `openPurchases`, `sessionRequests`, `pastPurchases` (page
1), `my.book.terms` and `feed` are read again. Empty mentors: "No Mentors Yet" / "Once a mentor accepts your request,
they will appear here with your next session." / [Find a Mentor]. Failed: "Unable to Load My Mentoring".

### 4.4 Upcoming (SCR §08)

`SessionsList(feed, past: false, sources, emptyAction: 'Find a Mentor', onEmptyAction: links.directory)`:

| Item | Buttons | ⋯ |
|---|---|---|
| mentoring, scheduled | Join, [Message] | "Move Session" (`openSessionForm`), "Cancel Session", "Open Mentorship" |
| mentoring, awaitingYou | [Review Request] (solid) → `openPairing` | "Open Mentorship" |
| mentoring, awaitingOther (the member's ask) | [Message] | "Withdraw Request" (`confirmWithdraw` → `PairingController.cancel(s, 'Withdrawn by the mentee.')`), "Open Mentorship" |
| call, scheduled | Join, [Message] | "Ask to Move" (`showProposeMoveSheet`; `canAskToMove`, so not once it has started or while a report is open), "Cancel Session" (`showCancelBookingSheet`), "Report a Problem" (`canReportProblem`; also after the call ends) |
| call, payment due | [Pay ₹X] (solid) [Message] | "Ask to Move" (`canAskToMove`), "Cancel Session" (the row's Cancel) |
| call, the mentor asked to move (paid or still to pay for; pill "Awaiting My Reply") | [Review the Move] (solid; select Mentors, ring `purchase-<id>`, whose row holds Accept New Time, Keep the Booked Time and, while it is due, Pay ₹X) [Message] | "Cancel Session", "Report a Problem" (`canReportProblem`) |
| call, the member asked to move | [Message] | "Withdraw Request" (→ `book.answerMove(accept: false)`), "Cancel Session" |
| held (a time the mentor set) | [Review Request] (solid) → select Requests, ring `purchase-<id>` | "Withdraw Request" (`confirmWithdraw` → `book.withdrawRequest`) |
| cancelled, completed | [Message] | — |

A tap: mentoring → `openPairing`; call → `showPurchaseSheet` for its purchase (from `sources`, else read) with the
row's buttons. After the 60 days, Upcoming lists every call booked beyond them on the member's purchases
(`bookedCallsFrom` over `sources`, paid or still to pay for), under Later with the same buttons and ⋯, as the mentor's
Upcoming does (§3.4; the owner's call of 9 Dec 2026). Such a call keeps its row under Mentors too (Active, or Action
Needed while it waits on the member), whose sheet moves or cancels it (§4.3), and the calendar's Open Booking rings
that row, as a notice about it does (§4.1). The empty state still reads "No sessions booked in the next 60 days."
only when Upcoming lists nothing at all. A pull on Upcoming (`refreshTab(MenteeTab.upcoming)`) reads its feed,
`openPurchases`, `sessionRequests`, `my.book.terms` and the first page of closed purchases again, so a purchase the
mentor closed after the screen opened shows its word on the pull (the review of 9 Dec 2026, afternoon).

### 4.5 Past (SCR §09)

As §3.5 with `after`: `SectionTitle('Past Purchases', note: 'Newest First')` (the note only while the list has rows),
then on page 1 the past terms (`closedTerm`) and past cohort places (`closedEnrolment`), then `pastPurchases.items`
(without the C8 rows) as `ClosedRow(closedPurchase(p, MentoringSide.mentee))` with [Download] (a resource with a file),
[Leave a Review] (FULFILLED and not reviewed), [Message] (a mentor and a paid or held purchase), ⋯ "Report a Problem"
(`showReportIssueSheet`, `canReportProblem`). While held calls wait for a review (C8), it says where they are, "{n}
call(s) waiting for your review is/are under Mentors, in Action Needed." (`waitingForReviewLine`), above any rows or
in place of the empty line (R2-2, 11 Dec 2026). Empty: "Nothing you bought has finished yet.". A call row's tap opens its purchase's sheet with
what its row under Mentors offers there (`sheetActions`): [Leave a Review] on a held call not reviewed, [Message],
"Report a Problem".

### 4.6 Requests (SCR §10)

**My Session Requests** (`sessionRequests` with a request and no booking): `SectionTitle('My Session Requests', note:
'{w} waiting · {a} answered')` (w = REQUESTED, a = ACCEPTED or PENDING_PAYMENT); rows time-set first (soonest reply-by
first), then waiting (newest first); `FoldLine('Earlier', n)` for the rest (newest first). Section drawn only with rows.

| State | Pill | Lines | Buttons |
|---|---|---|---|
| ACCEPTED | "Time Proposed" (amber) | "1:1 Session with {mentor} · {minutes} · {mode} · {price}"; amber "{first} set a time: {when} · {minutes} · {mode}. Reply by {whenLabel(payBy)}."; "Sent {dayLabel(createdAt)}" | [Accept This Time] (solid, `showAcceptTimeSheet`) [Ask for Another Time] (while `timeDeclineCount < 2`) [Withdraw] |
| PENDING_PAYMENT | "Payment Pending" (amber) | as ACCEPTED | [Pay to Confirm] (`showPaySessionSheet`) |
| REQUESTED | "Requested" (grey) | "1:1 Session with …"; grey "Waiting for {first} to reply. A reply sets the time."; "Your preferred times: {text}"; "Sent {day}" | [Withdraw] |
| DECLINED | "Declined" (red) | "{first} is unable to take it: {reason}" | [Send a New Request] → `links.mentor` |
| CANCELLED / EXPIRED | "Withdrawn" / "Expired" (grey) | "Sent {day}" | [Send a New Request] |

**My Requests to Mentors**: `SectionTitle('My Requests to Mentors')`, the quota callout (today's words), `RequestCard
(received: false)` rows pending first, then newest; pending: [View Profile] (`links.mentor`) [Withdraw] (today's
dialog); declined or expired: [Find Similar Mentors] (`links.openSite('/mentorship/mentors?category=<first focus area>')`,
the directory alone with none). None sent: "No Requests Sent Yet" / "Find a mentor whose experience fits and send a
request." / [Find a Mentor]. Failed: "Unable to Load My Requests".

### 4.7 Goals (SCR §11)

`SectionTitle('Development Goals', action: 'Add Goal')` (`showAddGoalFlow(chooseTitle: 'Choose a Mentor')` over the
live mentors; no action without one); open goals (`GoalProgressRow`) by target date, then `FoldLine('Finished or
Dropped', n)`; none: "No Goals Yet" / with a live mentor, whom the [Add Goal] under it offers, "Add one with a mentor. A
goal is what you both work towards."; with none, "Open a mentorship and add one. A goal is what you both work
towards.". Then the
card **"What You Want from Mentoring"** (today's `_IntentCard`, copied: pill "Visible to Mentors" / "Hidden", stage,
objective, focus pills, "{modes} · {cadence}", [Edit] → `showIntentSheet`), or with no answers today's callout with [Set
Up]. Then **"My Matching Profile"**: six lines, each a tick (`LucideIcons.circleCheck`, green) or an open circle and its
value at the right — "Career Stage" (stage label / "Not Added"), "Mentoring Goals" ("{n} areas"), "Target Certification"
(the value / "Not Added"), "Meeting Frequency" (cadence / "Not Added"), "My Objective" ("Added" / "Not Added"), "Mobile
Number" ("Added" / "Not Added"); then "Missing Information: {names}" when any; [Edit Goals] (the intent sheet) [Find
Matching Mentors] (`links.openSite('/mentorship/mentors?category=<first focus area>')`). Failed: "Unable to Load My
Goals".

### 4.8 ⋯ (decision 9)

"Saved Mentors" (count) → `openSavedMentorsPage(controller: my)`; "Certificates" (count) → `openCertificatesPage`;
"Reports" (count, only with a concern) → `openReportsPage`.

---

## 5. Find Mentors and the listing leftovers (F2)

Design: PNGs 12–15, SCR §12–§16; website `DirectorySearch.tsx`, `CitySearchField.tsx`.

### 5.1 Data

- `MentorFilters.city` (`String?`); `count` = domain + city + experience + free slot + company (the words are not
  counted); `copyWith(city:, clearCity:)`. `directoryQuery` sends `city`.
- `class MentorFacets { const MentorFacets({this.competencies = const [], this.cities = const [], this.companies = const []});
  final List<MentorCategory> competencies, cities, companies; }` from `GET /mentorship/mentors/facets`.
- `class CityChoice { const CityChoice({required this.label, required this.city, this.hint}); final String label, city;
  final String? hint; }` (`hint` "Tamil Nadu, India" under an Indian place; none when the label already names them).
- `MentorshipRepository` gains concrete defaults, so its test implementers compile: `Future<MentorFacets> facets()`
  (default: `categories()` as competencies), `Future<List<Mentor>> suggestMentors(String words)` (default: page 1 of
  `search`, four), `Future<List<CityChoice>> places(String query)` (default: none). `ApiMentorshipRepository` reads the
  API (`GET /mentorship/mentors?search=<words>&limit=4`; `GET /locations/search?q=`, Google's only from three letters,
  which the API decides); `DemoMentorshipRepository` answers from its sample mentors and a short city list.
- `FindMentorsController` gains `facets`, `suggestions` (`domains` ≤ 3 and `companies` ≤ 3 from the facets — labels
  containing the words, those starting with them first — from the second letter at once; `mentors` ≤ 4 after 250 ms
  without typing, from the second letter, the previous list kept until the answer, an answer to older words dropped),
  `typed(String)`, `pickDomain(String)`, `pickCompany(String)` (`company: name, companyOnAccount: true`, sent as
  `companies=`), `setCity(String?)`, `clearAll()` (`MentorFilters(sort: filters.sort)`), and a constructor `city` and
  `suggestDelay`. `openFindMentors` and `FindMentorsScreen` gain `city`.
- `IcrSearchField` (core) gains optional `onChanged` and `focusNode` (additive).

### 5.2 Screens

- **Suggestions (12)**: the box's hint "Name, company, domain or topic" (the website's, and PNG 13's: it fits the
  40 dp box whole, where a longer hint was cut); while it has focus, two or
  more letters and any row, a white panel under the title bar covers the page: rows (48 dp tile, the name in
  `SearchStyles.title`, a mentor's headline under it in `SearchStyles.sub`, the kind at the right in
  `SearchStyles.kind`): domains (a tag glyph on `#EDF3F8` in a circle, "Domain"), companies (a building glyph in a
  4 dp-corner square, "Company"), mentors (photo or blue initials, "Mentor"); hairlines between. No "no results" row:
  with none the panel hides. Domain → `pickDomain` (its category chip lights, a chip appears in Filtered By); Company →
  `pickCompany`; Mentor → `onOpenMentor`; the keyboard's Search searches the words; × empties the box and lifts the
  search.
- **City (13)**: the filter row is [Filters (n)] [Sort: X ▾] [City ▾]; set, it reads "City: Pune ▾" on a tint
  (`ChipTone.tinted`, `WsColors.tint`). It opens a 75 % sheet in the head-office picker's look: handle, "City" 20 dp
  in, with nothing at its right (PNG 13: no Close; the handle, the scrim and Back close it), an outlined 48 dp field
  (search glyph, hint "Search city", a × "Clear City" with words),
  **"Cities With Mentors"** (the facets' cities: empty → the eight with most mentors; typing → those containing the
  words, starting ones first then by count, six; each "{n} mentors" / "1 mentor" at the right) and, from two letters
  after 300 ms, **"Other Places"** (`places(q)`, those not already listed, six, the hint under). A row sets the city
  (a listed one's own spelling; a place's bare `city`) and closes; Search on typed words sets them (in the directory's
  spelling when it knows the city); the field's × clears the city at once; closing the sheet changes nothing.
- **Filtered By (14)**: under the filter row while anything filters: "Filtered By" (grey) then removable chips in this
  order — the words (magnifier glyph), the domain, the city, "Company: {name}", "Exp: {n}+ Yrs", "Free Slot" — each
  with a circle-x, then **"Clear All"** in blue text; the row wraps. A chip or its x removes that filter (back to page
  1); Clear All keeps the sort. The Company, Exp and Free Slot chips leave the filter row. "No Matching Mentors" /
  "Try other words, or clear the filters." / [Clear Filters] also keeps the sort. The Filters sheet's own reset reads
  **"Clear Filters"** (PNG 14, the website's column button), not Clear All: it keeps the words and the sort, where the
  row's Clear All also takes the words off.

### 5.3 Listing leftovers (SCR §15, §16; decision 14, R3)

`become_mentor_screen.dart` and `become_mentor_controller.dart`: "Check and Submit" → **"Check and List"**; "Your
Application" → **"My Application"** (the card, and the renewal callout's "in My Application"); the step "Your Profile"
→ **"My Profile"**; "Required to Submit" → **"Required to List My Profile"**; "Missing from Your Card" → **"Missing from
My Card"**, and so "Certifications on Your Card" (the card and its sheet, `become_mentor_forms.dart`) → **"Certifications
on My Card"**, one card named one way; "Complete the items above to submit." → **"Complete the items above to list your profile."**; "Select the
declaration to submit." → **"Select the declaration to list your profile."**. Fields' own "Required to submit." lines
stay (the website keeps them). **No tick for a mentor**: `saved_cards.dart` draws none on a saved mentor;
`repository_sources.dart`'s `MentorsSource` sets `verified: false` on every mentor hit (companies and suppliers keep
theirs).

---

## 6. Wiring (S3)

### 6.1 The drawer (PNG 01; decisions 2–4, R2)

`role_workspaces.dart`, the Mentorship row's pages, in this order:

```dart
if (listedMentor(user))  WorkspaceItem('Mentor Dashboard', Icons.volunteer_activism_outlined, '/mentorship/mentor'),
if (actsAsMentor(user))  WorkspaceItem('My Mentor Engagements', Icons.handshake_outlined, '/mentorship/my?tab=work'),
WorkspaceItem('My Mentoring Sessions', Icons.event_note_outlined, '/mentorship/my?tab=purchases'),
if (hasMentorApplication(user)) WorkspaceItem('My Mentor Profile', Icons.how_to_reg_outlined, '/mentorship/become-a-mentor')
else if (!actsAsMentor(user) && forCompany && canOfferToMentor(user))
  WorkspaceItem('Become a Mentor', Icons.volunteer_activism_outlined, '/mentorship/become-a-mentor'),
```

`listedMentor(user)` (new, `workspaces.dart`) is APPROVED or PAUSED. `ProfileDrawerData` gains `int? mentorAsks` and
`bool showMentoringSessions` (default true); `ProfileDrawerController.live` gains `bool Function()? actsAsMentor`,
asked at every read (`refresh()`, `freshenMentorAsks()`), never stored: the app makes the menu with
`ProfileDrawerController.forSession(api:, auth:)`, which asks the session's member at that moment, so a profile listed
or withdrawn while the app is open is followed on the next open (Become a Mentor reads the session again, and the menu
reads again with it). While it says no, the menu holds no count and lists My Mentoring Sessions; only for
such a member it reads `countMentorAsks(api, viewerId: userId)` and whether they are also a mentee — `GET
/mentorship/summary` (`activeAsMentee > 0 || pendingOutgoing > 0`) or anything bought (`purchasesPage(seller: false,
limit: 1).total > 0`, or any bought term, cohort place or seat): a pure `bool menteeSideShown({required bool
actsAsMentor, MentoringSummary? summary, bool bought = false})`. The drawer drops the My Mentoring Sessions page once
that is known false, and draws `mentorAsks` (> 0) as a blue count pill (`_Pill`, as Jobs' count) at the right of the My
Mentor Engagements page (`_SubRow` gains `trailing`). The Mentorship row's pages open their own screens
(`openSitePage(shell, item.path)`), never `WorkspaceScreen`. `mentorshipSection` (unused) is deleted.

### 6.2 Mentor Dashboard (PNG 17; decision 11, C12)

`MentorDeskScreen` keeps its class names: title **"Mentor Dashboard"**; `DeskTab` is `overview('Overview')`,
`offerings('Offerings')`, `availability('Availability')`, `earnings('Earnings')`, `reviews('Reviews')`,
`settings('Settings')` (`fromKey` also reads `hours` as availability); a hairline under the strip; no badges. The gate
is unchanged (listed or paused). Not-yet words: none "Create a mentor profile. Once it is listed, you manage your
mentoring business here: offerings, availability, earnings, reviews and settings."; held "ICR is taking a look at your
mentor profile. The dashboard opens when it is listed."; draft "Your mentor profile is a draft. Complete it and submit
it. The dashboard opens once it is listed.".

Overview, top to bottom: the paused callout (today's); **"In the Directory"**: "Listed in the Directory" + pill, "Listed
until {dayLabel}" (`GET /mentorship/mentors/me/readiness` → `approvalExpiresAt`, the line only when known), the "Let
Members Find Me" switch (today's; since the review of 9 Dec 2026, afternoon, My Listing's row, `SwitchRow` in
`widgets/kit.dart`, §10); **"My Mentor Engagements"**: "Mentees, sessions and requests are listed there.", a
row "Requests" / "{n} waiting on you" ("Nothing waiting on you") → `openMentorEngagements(tab: requests)`, a row "Next
Session" / "{Today|Tomorrow|weekdayDay}, {time} · {name}" ("No session booked") → `openMentorEngagements(tab:
upcoming)` (both from `loadMentorGlance`, C16); **"At a Glance"** lines (label left, value right, hairlines): "Average
Rating" "★ {rating} · {n} reviews" (or "No reviews yet") › Reviews; "Mentees Helped"; "Active Mentees"; "Accepted This
Month" ("{pct}%", "-" with none answered); "Awaiting Payout" (`earnings.unsettledPaisa`) › Earnings; "Live Offerings"
(active services + active plans + scheduled group sessions, from `OfferingsRepository`) › Offerings; **"My Profile"**
(today's completeness card); **"Recent Activity"** (today's). The six figures, Action Needed and Up Next go.

### 6.3 Routes and links (C9, C13)

| Path | Opens |
|---|---|
| `/mentorship/my?tab=work[&sub=][&focus=]` | `openMentorEngagements(tab: MentorTab.fromSub(sub), focusId: focus)`; old `only=plans` or `lane=plans` → mentees; `only=waiting` → requests; `only=today\|week`, `view=sessions`, another `lane` → upcoming |
| `/mentorship/my?tab=purchases[&sub=][&purchase=]` | `openMenteeSessions(tab: MenteeTab.fromSub(sub), focusPurchaseId: purchase)` |
| `/mentorship/my?tab=requests` / `goals` | `openMenteeSessions(tab: requests / goals)` |
| `/mentorship/my?tab=calendar` | `openMentoringCalendar()` (All) |
| `/mentorship/my?tab=saved\|certificates\|reports` | `openSavedMentorsPage` / `openCertificatesPage` / `openReportsPage` (no controller) |
| `/mentorship/my?tab=services\|plans\|cohorts\|mentoring` / `sales` / `settings[&section=availability]` | `openMentorDesk(tab: offerings / earnings / settings or availability)` |
| `/mentorship/my` (no tab, `overview`, `active`) | C13 |
| `/mentorship/my/sessions/<purchaseId>` | `openMenteeSessions(focusPurchaseId:)` |
| `/mentorship/my/sessions` | `openMenteeSessions()` |
| `/mentorship/mentor` (no tab, `overview`) | `openMentorDesk(tab: overview)` |
| `/mentorship/mentor?tab=work[&focus=]` | as `/mentorship/my?tab=work` (the website redirects it there) |
| `/mentorship/mentor?tab=requests` / `mentees` | `openMentorEngagements(tab: requests / mentees)` (the Desk's old tabs) |
| `/mentorship/mentor?tab=calendar` | `openMentoringCalendar(side: mentor)` |
| `/mentorship/mentor?tab=services\|plans\|sales\|settings\|hours\|availability\|reviews\|earnings` | the Dashboard on that tab |
| `/mentorship/mentor-desk`, `/mentorship/desk` | the Dashboard |
| `/mentorship/mentors?category\|expertise&q&city` | `openFindMentors(category:, search:, city:)` |
| `/mentorship/certificates` | the certificates page (`CertificatesPlace`); Saathi's CPD and certificate answers link to it (10 Dec 2026) |

`app_screens.dart` (`_inAppRecord`), `app_site_pages.dart` (`appSitePage`) and `app_workspaces.dart` (`workspacePage`'s
two mentoring cases; `workspaceBuiltPaths` keeps both paths) follow this table. `api_mentor_profile_repository.dart`'s
bare `'/mentorship/my'` (a plan bought before its pairing exists) becomes `'/mentorship/my?tab=purchases'`.

### 6.4 Notifications (bug fix 1)

`NotificationTarget.parse`: `/mentorship/my?tab=work|sales|services|plans|cohorts|settings` is **`mentor.desk`** with
`tab`, `lane`, `focusId` (from `focus`), as `/mentorship/mentor?…` already is; `/mentorship/my` with any other tab
stays `mentorship.mine` with `tab`, `purchaseId`, `concernId`.

| Kind | Opens |
|---|---|
| `mentor.desk` tab `work` with `focusId` | `openMentorEngagements(focusId:)` (a request to be mentored → Requests, ringed) |
| `mentor.desk` tab `work`, `lane=plans`, no focus | `openMentorEngagements(tab: mentees)` |
| `mentor.desk` tab `work`, nothing else | `openMentorEngagements()` |
| `mentor.desk` tab `sales` / `services\|plans\|cohorts` / `settings` / none | Dashboard › Earnings / Offerings / Settings / Overview |
| `mentor.purchase` side `seller` | `openMentorEngagements(focusId: purchaseId)` |
| `mentor.purchase` side `buyer` | `openMenteeSessions(focusPurchaseId: purchaseId)` |
| `mentorship.mine` tab `purchases` (+ `purchaseId`) | `openMenteeSessions(focusPurchaseId:)` (Mentors without one) |
| `mentorship.mine` tab `requests` / `goals` / `calendar` | Sessions › Requests / Goals / the calendar |
| `mentorship.mine` tab `reports` (+ `concernId`) | `openReportsPage(focusId:)` (`MorePlace(reports, focusId:)` from `?concern=`): that report ringed and brought into view once, as the website's `MyReportsPanel` |
| `mentorship.certificate` without an id | `openCertificatesPage` |
| `mentorship.pairing`, `.groupSession`, `.programme`, `mentor.profile`, `.directory`, `.application` | unchanged |

### 6.5 App search and Saathi

`feature_catalogue.dart`: `my_mentoring` goes; `mentor_engagements` "My Mentor Engagements" / "Mentees, sessions and
requests for the people I mentor" (`Icons.handshake_outlined`, keywords "mentor engagements mentees mentee requests
sessions goals mentoring requests", offered when `actsAsMentor`); `mentoring_sessions` "My Mentoring Sessions" / "My
mentors, sessions, requests and goals" (`Icons.event_note_outlined`, keywords "my mentoring sessions mentors booked
purchases requests goals calendar", every member); `mentor_desk` reads "Mentor Dashboard" / "Offerings, availability,
earnings and reviews" (keywords "mentor dashboard desk offerings availability hours earnings payouts reviews settings",
offered when `listedMentor`). `app_search.dart` opens them. Saathi's chips keep their words and pages ("Mentor
Dashboard" → `/mentorship/mentor`, "My Offerings" → `/mentorship/mentor?tab=services`) and must still open the
Dashboard's Overview and Offerings; since they open the Dashboard they are offered when `listedMentor`
(`assistantContextFor` in `open_assistant.dart`), so an applicant who mentors someone through a programme gets "Find a
Mentor" in their place.

### 6.6 Mentor profile and other words

`MentorProfileNavigation.goals` → `openMenteeSessions(tab: goals)`; `purchases(context, {bool request = false})` →
`openMenteeSessions(tab: request ? requests : mentors)`, called with `request: true` for a 1:1 or a consultation
(`mentor_profile_actions.dart`). Messages naming old places: "Added. Find it in My Mentoring Sessions.", "You have
joined {title}. Schedule your first session from My Mentoring Sessions.", "Request sent. Once {first} accepts, you pay
from My Mentoring Sessions." (`api_` and `demo_mentor_profile_repository.dart`); "You host this session. Manage it from
the Mentor Dashboard." (`group_sessions_screen.dart`).

### 6.7 The two bug fixes (`mentoring-sides.md` "Two small faults")

1. A notice about a new mentoring, programme or plan request opened the Desk's Work tab (in fact `/mentorship/my?tab=
   work&focus=` parsed as `mentorship.mine` and opened My Mentoring's overview): §6.4 opens Engagements › Requests with
   the row ringed. The overview's "Review" line goes with the overview.
2. The Desk's Up Next could show a session where the mentor was the mentee: the Overview's Next Session reads the
   mentor side only (C16); Up Next goes.

### 6.8 Retirement (after S1 and S2)

Deleted: `mentorship_my/my_mentoring_screen.dart` (`openMyMentoring`), `mentorship_my/mentoring_overview.dart`,
`mentorship_my/purchases_tab.dart`, `mentor_desk/desk_requests_tab.dart`, `mentor_desk/desk_work_tab.dart`;
`my_mentoring_tabs.dart` loses `RequestsTab`, `CalendarTab`, `CalendarItemSheet` (and their private parts),
`GoalsTab`, `_IntentCard`, `_GoalRow` (keeps `respondToRequest`, `SavedTab`, `CertificatesTab`, `showCertificateSheet`,
`ReportsTab`); `desk_people_tabs.dart` loses `DeskMenteesTab`; `MentorDeskController` loses the derived lists and
badges (`freeRequests` … `requestCount`, `workCount`). `MyMentoringController`, `PurchasesBook`, `purchases_flows.dart`,
`MentorDeskRepository`, `desk_forms.dart`, `MentoringRepository.calendar` stay (in use, or harmless). Old links keep
working through §6.3.

---

## 7. Tests and goldens

### 7.1 Rules

- `flutter test --no-pub --exclude-tags live <files>`; `flutter analyze` with no new issue (note the count before
  starting); `dart format -l 120` on every changed file. Never write into `test/golden/failures/` on purpose.
- A test that fails first wherever behaviour is new or fixed; a widget test for each new screen and tab; a golden for
  each new screen (new golden files only; an existing one moves only where §7.4 lists it).
- Sample data: the local personas only (Pooja Professional, Rahul Recruiter, Bhavna Buyer, Vivek Vendor, Bina
  BranchAdmin, Hema HiringManager, Chetan CompanyAdmin, Aarav Khanna) and invented facility-management content (SCR
  "Cast"); never a real person.
- The design clock: `mentoringNow = () => DateTime(2026, 12, 7, 10, 30)`, reset in `tearDown`.
- New goldens at 411 × 914 dp (`physicalSize: Size(822, 1828)`, `devicePixelRatio: 2`), `@Tags(['golden'])`, fonts
  loaded (`helpers/fonts.dart`), exported to `build/screens/` as the existing golden tests do.

### 7.2 Fixtures (F1: `test/helpers/mentoring_cast.dart`)

The eight personas as JSON (`castPerson`), with the SCR cast's headlines, cities and mentor profile ids; the design
clock; and builders in the API's shapes: `rangeSessionJson`, `rangeBookingJson`, `purchaseJson` (with `booking` and
`request` options), `termJson` (with steps carrying `sessionId`), `hostedGroupJson` (occurrences), `goalJson2`,
`incomingRequestJson`, `pairingJson2`, `pageOf` (rows + meta). It reuses `FakeApi`, `LinkRecorder`, `phone`,
`pumpApp`, `settle`, `iso` from `test/mentoring_fakes.dart`. S1 and S2 compose their design worlds from it in their own
helpers (`test/helpers/mentor_side_world.dart`, `test/helpers/mentee_side_world.dart`).

### 7.3 New goldens

| Packet | File | Design |
|---|---|---|
| F1 | `mentoring_session_items.png` (one item of each state and kind), `mentoring_calendar.png` (Mentor chosen) | 04, 05, 08 rows; decision 8 |
| F2 | `find_mentors_suggestions.png`, `find_mentors_city.png`, `find_mentors_filtered.png`, `become_mentor_list.png` | 12, 13, 14, 15 |
| S1 | `mentor_engagements_requests.png`, `_mentees.png`, `_upcoming.png`, `_past.png`, `_goals.png` | 02–06 |
| S2 | `mentee_sessions_mentors.png`, `_upcoming_menu.png` (⋯ open), `_past.png`, `_requests.png`, `_goals.png` | 07–11 |
| S3 | `profile_menu_mentorship.png` (307 × 874, the Mentorship row open, a listed mentor with 3 asks), `mentor_dashboard_overview.png` | 01, 17 |

### 7.4 Existing goldens that may move (and no other)

| Golden | Owner | Why |
|---|---|---|
| `find_mentors.png`, `find_mentors_company.png` | F2 | City pill and Filtered By row; PR #15 took the tick |
| `mentorship_landing.png`, `mentorship_landing_live.png` | F2 | only if PR #15's tick removal already changed them |
| `mentor_profile_overview.png`, `mentor_profile_offerings.png` | F2 | only if PR #15's "ICR Mentor" pill and tick already changed them |
| `search_idle.png`, `search_typing.png`, `search_people.png` | S3 | the catalogue's entries; mentor hits lose the tick |
| `profile_menu.png` | S3 | only if the collapsed Mentorship row changes |

Each mover lists, in its result, every golden it regenerated and why.

### 7.5 Existing tests that change, by owner

- **F1**: none (only new files).
- **F2**: `test/mentorship_test.dart`, `test/mentorship_layout_test.dart`, `test/become_mentor_test.dart`,
  `test/become_mentor_rules_test.dart`, `test/golden/mentorship_golden_test.dart`, `test/golden/mentor_profile_golden_test.dart`.
- **S1, S2**: none (only new files).
- **S3**: deletes `test/mentoring_tabs_test.dart`, `test/mentoring_purchases_test.dart`,
  `test/golden/mentoring_golden_test.dart`; edits `test/mentoring_fakes.dart` (drops `pumpMyMentoring`),
  `test/mentoring_test.dart` (drops the overview's widget tests), `test/mentor_desk_test.dart`,
  `test/mentor_desk_work_test.dart`, `test/mentor_desk_fakes.dart`, `test/workspaces_test.dart`,
  `test/role_workspaces_test.dart`, `test/site_pages_test.dart`, `test/site_routes_test.dart`,
  `test/notification_openers_test.dart`, `test/notifications_test.dart`, `test/search_features_test.dart`,
  `test/golden/search_golden_test.dart`, `test/golden/screens_golden_test.dart`, `test/assistant_test.dart`,
  `test/in_app_screens_test.dart`, `test/mentor_profile_test.dart`, and the live tests that stop compiling
  (`test/live/mentoring_live_test.dart`, `role_buyer_ui.dart`, `role_buyer_mentorship.dart`, `role_staff_cases.dart`,
  `career_member_live_test.dart`, `role_staff_mentor_live_test.dart`, `mentor_desk_live_test.dart`), compile fixes only.

---

## 8. Left out (and why)

The website table's search, type filters, Export and page numbers (decision 15); its Good to Know card, Group Dates
drawer and single Overview; written consultations and late answers on the mentor side (C7; no answering flow in the
app); a mentee's group seats in their session lists (R6); the calendar's list view, holidays and sync; Find Mentors'
other website filters (Top mentors, format, certifications, language, career stage, budget); the "continue" and
"session pulse" conduct features of the website's call page.

## 9. Ownership

| Packet | Owns (create or edit) |
|---|---|
| F1 | `lib/features/mentorship_my/sessions/**` (new); `mentorship_my/mentoring_models.dart`, `mentoring_repository.dart`, `loader.dart`, `widgets/kit.dart`; `lib/features/workspaces/page_kit.dart`; tests `test/helpers/mentoring_cast.dart`, `test/mentoring_session_items_test.dart`, `test/mentoring_sessions_feed_test.dart`, `test/mentoring_sessions_list_test.dart`, `test/mentoring_side_kit_test.dart`, `test/mentoring_calendar_test.dart`, `test/mentoring_repository_sides_test.dart`, `test/golden/mentoring_sessions_golden_test.dart` and its two PNGs |
| F2 | `lib/features/mentorship/**` (incl. new `widgets/mentor_suggestions.dart`, `widgets/mentor_city_sheet.dart`, `widgets/filtered_by_row.dart`); `lib/core/widgets/search_field.dart`; `lib/features/become_mentor/become_mentor_screen.dart`, `become_mentor_controller.dart`; `lib/features/account/saved/widgets/saved_cards.dart`; `lib/features/search/repository_sources.dart`; `docs/screens/mentorship.md`, `docs/screens/become_mentor.md`; the tests of §7.5 and new `test/find_mentors_search_test.dart`, `test/find_mentors_city_test.dart`, `test/find_mentors_filters_test.dart`, `test/mentor_ticks_test.dart`, `test/golden/find_mentors_search_golden_test.dart`; goldens of §7.3–7.4 |
| S1 | `lib/features/mentorship_my/mentor_side/**` (new); tests `test/helpers/mentor_side_world.dart`, `test/mentor_asks_test.dart`, `test/mentor_engagements_test.dart`, `test/mentor_engagements_actions_test.dart`, `test/golden/mentor_engagements_golden_test.dart` and its five PNGs |
| S2 | `lib/features/mentorship_my/mentee_side/**` (new); `mentorship_my/purchases_flows.dart` (its two "My Mentoring" sentences only); tests `test/helpers/mentee_side_world.dart`, `test/mentee_purchases_test.dart`, `test/mentee_sessions_test.dart`, `test/mentee_sessions_actions_test.dart`, `test/golden/mentee_sessions_golden_test.dart` and its five PNGs |
| S3 | `lib/app.dart`, `lib/app_screens.dart`, `lib/app_site_pages.dart`, `lib/app_notifications.dart`, `lib/app_workspaces.dart`, `lib/app_search.dart`; `lib/features/notifications/notification_target.dart`; `lib/features/workspaces/role_workspaces.dart`, `workspaces.dart`; `lib/features/profile/profile_drawer.dart`, `profile_drawer_data.dart`; `lib/features/search/feature_catalogue.dart`; `lib/features/mentor_desk/mentor_desk_screen.dart`, `mentor_desk_controller.dart`, `desk_overview_tab.dart`, `desk_people_tabs.dart`, `desk_requests_tab.dart`, `desk_work_tab.dart`, `desk_setup_tabs.dart`; `lib/features/mentor_profile/mentor_profile_navigation.dart`, `mentor_profile_actions.dart`, `api_mentor_profile_repository.dart`, `demo_mentor_profile_repository.dart`; `lib/features/mentorship_my/my_mentoring_screen.dart`, `mentoring_overview.dart`, `purchases_tab.dart`, `my_mentoring_tabs.dart`, `group_sessions_screen.dart`; `docs/screens/mentoring.md`, `mentor_desk.md`, `profile_menu.md`, `search.md`, `docs/NOTIFICATION_TARGETS.md`, `docs/WEBSITE_HANDOFFS.md`; the tests of §7.5; new `test/mentoring_wiring_test.dart`, `test/golden/mentoring_wiring_golden_test.dart` and its two PNGs |

Files several packets read but none edits: `my_mentoring_controller.dart`, `purchases_controller.dart`,
`pairing_*.dart`, `mentoring_links.dart`, `mentoring_format.dart`, `widgets/blocks.dart`, `widgets/forms.dart`,
`widgets/request_sheets.dart`, `widgets/intent_form.dart`, `mentor_desk_repository.dart`, `desk_forms.dart`,
`mentor_desk_models.dart`, `offerings/**`, `mentoring_clock.dart`. A change needed in a file a packet does not own goes
in its result as a cross-owner request, with the exact words.

## 10. As built (8 Dec 2026; device-check fixes 9 Dec 2026; one page 10 Dec 2026; fix rounds 4 and 5 11 Dec 2026)

### 15 Dec 2026: the header card, nothing under the name (owner)

The owner, 15 Dec 2026, with a screenshot of My Mentoring for a mentee on a 360 dp phone: "remove the content of the
Mentor showing below the name and its below the Buttons should come and the space should be well utilised." This wins
over the website's `MentoringHeader` and over the header card point of the 10 Dec section below, which now says the
same. Built on 17 and 18 Dec 2026 in `hub_header.dart`:

- **Nothing under the name, in any reading.** The headline, goal, focus and listing lines and the website's subtitle
  are gone, with what only fed them (`HubHeaderFacts.lines`, `hubSubtitle`, `HubHeaderMentor.headline`, the `intent`
  that `hubHeaderFacts` took). The chips stay under the name, on one line where they fit, and only for a side that has
  one. The page no longer reads the mentee's goals as it opens (`MyMentoringHubController._startMentee`): the Goals tab
  and the Overview read them when they open.
- **The buttons right under the name** (under the chips when there are any), in the column beside the photo, filling
  it (`_HeaderButtons`): side by side in equal halves while each one's words fit half the column; else side by side,
  each as wide as its words with the rest shared, while the two together fit; else one under the other, each as wide
  as the column. Only when one button alone is wider than the column (a very large text size) do they go under the
  photo row, across the card, one under the other. One button alone (Find a Mentor on the Goals tab) takes the
  column's width. The widths come from `_HeaderButton.widthIn`, which now rounds the words' width up to a whole dp.
- **What stays.** The 56 dp photo, level with the top of the name; the card's padding; white with no box; each
  button's key, words, icon and what it opens.
- **On a phone.** At 360 dp and the normal text size: a mentee's Edit Goals and Find a Mentor side by side beside the
  photo; a mentor's two buttons, and those of a member on both sides, one under the other in the column; a member on
  both sides has their two chips on two lines, since together they are a few dp wider than the column. At 411 dp a
  mentee's two are in equal halves, and a member on both sides has one line of chips and the two buttons side by side;
  a mentor's two stay one under the other.
- **Tests and goldens.** `test/my_mentoring_page_test.dart` ("the header card's words", "the header card", "the header
  card's buttons"; the check that the page reads no goals until Goals is opened failed first against the old read).
  Those draw in flutter_test's font, in which a mentee's two buttons are wider than in the app's, so
  `test/my_mentoring_header_look_test.dart` checks the 360 dp phone in the app's fonts: a mentee's two side by side
  right under the name, filling the column (about 15 dp to spare: on a phone 16 dp narrower they go one under the
  other and the check fails), Find a Mentor alone on the Goals tab, a mentee's two one under the other at 1.3 times the
  text size, and a mentor's and a member on both sides' two one under the other in the column.
  `test/f5_round5_test.dart` lost its check of the header's focus line. Regenerated, each compared with its old image
  (the header 62 or 63 dp shorter, everything under it the same, only higher): the five `mentee_sessions_*.png`, the
  five `mentor_engagements_*.png` and `my_mentoring_overview.png`.

### 10 Dec 2026: My Mentoring, one page with the website's tabs (owner), and 11 Dec 2026: fix rounds 4 and 5

The owner's instruction of 10 Dec 2026 wins over this contract wherever the two differ (decisions 1 to 4 and 11, §6.1
to §6.3, §6.5 and §6.8): mentoring is one page, **My Mentoring**, laid out as the website's `/mentorship/my`
(`frontend/src/app/(app)/mentorship/my/page.tsx`, `overviewModel.ts` and `MentoringHeader.tsx` on origin/main
e76d0622): a header card, one row of tabs, and the open tab under them. The two sides built since 7 Dec are two of its
tabs, unchanged inside; the Mentor Dashboard screen is gone. Code: `lib/features/mentorship_my/hub/`.

- **The page** (`my_mentoring_page.dart`, `MyMentoringPage`; `openMyMentoring(context, place)`): the title "My
  Mentoring", the bell, and ⋯ with Certificates (the website has no Certificates tab). The header card scrolls away
  with the content and the tab row stays pinned under the title bar (a `NestedScrollView`; the open tab's list shares
  the page's scroll, `SharesPageScroll`). `openMentorEngagements` and `openMenteeSessions` keep their names and open the
  page on those tabs. My Mentoring tells the app its address (`SitePlace`, `hubPath`: the tab and the side's sub-tab),
  so the app comes back on that tab after Android ends it. `openMyMentoring` reads the links and the Mentorship tab's
  `MentorshipController` before it pushes the page (from the caller, else a notice's `shell`, else the signed-in
  app's own, `mentorshipContextOf`) and pushes the page inside them, so Find a Mentor, and every other way to the
  directory on the page, opens Find Mentors over it, and Back comes back to it (SH-1, LB-1; before, the page was
  pushed above those providers and Find a Mentor closed it). A link inside the page to one of its own addresses
  (`/mentorship/my?…`, `/mentorship/mentor?…`) switches the tab in place, never a second My Mentoring over the first
  (LB-2, the page's `_openSite`), and a link to the member's mentor profile reads the page again once they are back
  (SH-2, below).
- **The tabs, in the website's order** (`hub_model.dart`, `HubTab`; the keys are the website's `?tab=` words, kept for
  links): Overview (`active`), Mentor Engagements (`work`), Mentoring Sessions (`purchases`), Offerings (`services`),
  Cohorts (`cohorts`), Calendar (`calendar`), Saved Mentors (`saved`), Earnings (`sales`), Settings (`settings`) and
  Reports (`reports`). Who sees each is `visibleHubTabs`, the website's `visibleTabs`: Overview and Calendar everyone;
  Mentor Engagements, Offerings, Earnings and Settings while the member mentors; Mentoring Sessions and Saved Mentors
  while they are a mentee; Cohorts only while they run a programme cohort; Reports only once they raised a concern;
  and the tab a link names. The sides are the drawer's (§6.1; `MyMentoringHubController.mentor`, `.mentee`), and a
  read that fails leaves a side's tabs shown. The row stays empty until the reads that decide it have answered; from
  then on a tab once shown stays for the page's life, so no tab comes and goes.
- **The two counts** (`HubTabRow`): Mentor Engagements shows what waits on the mentor, the drawer's number
  (`countMentorAsks`), read at the start wherever the page opens and then the Requests tab's own count; the website
  shows its `pendingIncoming`, which leaves out the moves and session requests the app's Requests tab lists.
  Mentoring Sessions shows the website's `pendingOutgoing`: requests to be mentored nobody has answered, and the 1:1
  sessions asked for that wait on a mentor or on the member.
- **A side keeps its sub-tab** (the website's `KEPT_VIEW_PARAMS`): choosing Mentor Engagements or Mentoring Sessions
  again opens the sub-tab it was left on, one a link or a notice placed included; the record a link rang is not rung
  again. Both sides read the member's mentoring (pairings, requests, goals, certificates, concerns) through one
  `MyMentoringController`, the mentor side's, handed to the mentee side (`MenteeSessionsController(shared:)`), and
  Mentor Engagements' first start uses what the page already read, so each list is read once.
- **The header card** (`hub_header.dart`, the website's `MentoringHeader` rules in `hubHeaderFacts`): the photo and
  name, and a chip for each side: "Open to New Mentees" (mint) for a listed profile, "Not Taking New Mentees" for an
  approved one hidden from the directory, else the profile's state ("Being Checked" in blue, "Draft", "Paused",
  "Turned Down"); "Mentee · 1 Mentor" while the member has a mentor. Nothing else is written under the name (owner,
  15 Dec 2026, the section above): until then one or two lines followed, the headline, the goal ("Mid Career · Working
  towards CFMP"), the focus ("Focus: Facility Management, Energy Management · Your goals are visible to listed
  mentors.") or the listing ("ICR mentor · Listed in the mentor directory"), and the website's subtitle when there was
  nothing else. Two buttons by the sides held: a mentor Manage Availability (Settings on Availability) and Edit Mentor
  Profile; a mentee Edit Goals (Mentoring Sessions on Goals, not drawn while that is open) and Find a Mentor; both
  sides Find a Mentor and Edit Mentor Profile. They sit right under the name and the chips, in the column beside the
  photo: side by side while they fit there, else one under the other, and under the photo row only when one alone is
  wider than the column (the section above). While the reads that decide the sides are on their way, a member
  the session says mentors reads as a mentor only, as the website's first reading does, so a mentor mentored by nobody
  never sees Find a Mentor and then loses it (SH-5; a read that fails keeps the mentee's side). Coming back from the
  mentor profile (Edit Mentor Profile, Create My Mentor Profile, What Is Involved, the Overview's Finish and Edit
  Public Profile, Settings' My Mentor Profile), the page reads the summary, the dashboard and what decides the row
  again (`MyMentoringHubController.reread`), and the Overview its own reads, so a hidden listing or a profile just
  submitted shows at once in the chip, with the mentor's tabs joining the row (SH-2; a new headline did too until the
  header stopped showing it on 15 Dec 2026). The website's "My mentoring"
  eyebrow is left out: the title bar says it. A profile turned down has no note in the header; the Overview carries
  it.
- **What each tab shows.** Overview: the website's `MentoringOverview`, for every member (`MentoringOverviewTab`, the
  next two points). Mentor Engagements: the 7 Dec screen without its title bar (`MentorEngagementsScreen(embedded:
  true)`), its sub-tab row under the page's tab row; it opens for anyone who mentors someone whatever their profile's
  state (decision 12). Mentoring Sessions: likewise (`MenteeSessionsScreen(embedded: true)`). Offerings: the
  Dashboard's (`OfferingsPanel`), opened on the section a link names (below). Cohorts: `CohortsBody`
  (`hub_cohorts.dart`, the website's `MyCohortsPanel`: Cohorts I Run from `GET /mentorship/programmes/organising`,
  then Cohorts I Am On); a cohort that takes applications reads "Applications Open", and "Applications Closed" in grey
  once its closing day has passed, as the cohort's own page says (RL-6). Open a Cohort and Manage open the app's own
  organiser screens (`lib/features/mentorship_my/cohorts/`, wired late on 10 Dec 2026: `app_site_pages.dart` sends
  the website's `/mentorship/mentor/programmes/new` and `/<slug>` to them), and the tab reads its list again once the
  member is back (LB-6). Calendar: the mentoring calendar of the sides the member holds; the All · Mentor · Mentee
  chips only for a member on both (the website's `showRole`), on All or on the chip a link names; each side's group
  sessions read only while that side is held (the website's `useMyGroups`); Open Booking switches tab, a sale to
  Mentor Engagements and a purchase to Mentoring Sessions, on the sub-tab that lists it, its row ringed. Saved Mentors
  and Reports: the pages that were in the ⋯ (`SavedTab`, `ReportsTab`, the concern a link names ringed). Earnings: the
  Dashboard's, laid out as the website's `SalesPanel` on a phone (statement first, "Awaiting Settlement" and "Settled
  to You" with the website's note, How Settlement Works with the mentor's own fee; a refund reversal reads "Refund
  reversal" and `−₹…`; the note "{n} sold items need your attention…" with Open Engagements while something waits on
  Mentor Engagements, the page handing over that tab's count). Settings: the website's `MentorSettings`
  (`MentorSettingsTab`, below). The Dashboard's Availability and Reviews are no longer tabs: the week is a section of
  Settings, and the reviews open from the Overview's See My Reviews. A mentor's tab for a member with no mentor
  profile shows the website's "You're Not Listed as a Mentor Yet" with Create My Mentor Profile (the profile form) and
  What Is Involved, which opens the app's own page about mentoring on ICR (`BecomeMentorPitchScreen`, the website's
  `/become-a-mentor`, since 11 Dec 2026; before, the website's page in the web view), never the form (SH-7). The
  page's Become a Mentor opens the form as Create My Mentor Profile does.
- **The Overview** (`overview_tab.dart`, `overview_controller.dart`, `overview_model.dart`, `overview_cards.dart`,
  `overview_mentee_cards.dart`; the website's `MentoringOverview.tsx` and `overviewModel.ts`): the cards for the sides
  the member holds, in the website's order. Mentorship Overview (four figures per side), Needs You (both sides,
  problems first, five rows then Show N More) and Up Next (three rows, with Details and Join Call, and a mentor's Add
  or Change Meeting Link); a mentor's Mentees; a mentee's My Mentors and Development Goals; then, for a mentor,
  Directory Listing (its Open to New Mentees switch, Manage opening Settings) and Reputation (See My Reviews), whose
  Profile Completeness names the first three missing items under "To strengthen your profile:" and ends at Improve
  Profile with no rule (R2-1, R2-5), for one who is also a mentee My Plans or Recommended for You and My Matching
  Profile, else Group Sessions, and Get Featured while the profile is approved; for a mentee only, My Matching
  Profile, My Plans, Recommended for You and Saved Mentors. The Open to New Mentees switch, the empty Group Sessions
  and Get Featured read the website's own sentences (R2-3). A member on neither side gets the first-visit guide
  (Start My Mentoring). What another tab lists opens that
  tab of this page, never a second My Mentoring over it: a mentor's row opens Mentor Engagements on the record; a
  mentee's Answer, Pay Now, Review the Time and an Up Next call's Details open Mentoring Sessions on the purchase,
  ringed (they used to open `/mentorship/my/sessions/<id>`, which pushed a second My Mentoring); View Calendar, Manage
  and the Saved Mentors links open their tabs. Find Another, Browse Mentors and Browse All Mentors open Find Mentors
  over the page (SH-1). A card with nothing left to do is not drawn (owner, 14 Nov): Reputation's Profile Completeness
  once nothing is missing, and My Matching Profile once every signal is in, drawn only after the reads that decide it
  have answered, so it never flashes (RL-2). A first-visit mentee's Recommended for You draws the directory's own
  mentor cards, two to a row, with "NN% Match" (the saved list's cards when there are no recommendations), and Career
  Plus is a link inside the website's sentence about the free limit. My Plans reads "With {name} · use by {date}"
  (RL-7). An in-person session or call in Up Next reads "Where: {venue}", with Directions when it is pinned. The
  Overview's Open to New Mentees switch writes through the page's own desk, so the header's chip follows at once
  (SH-3; its listing line, gone since 15 Dec 2026, did too). A mentor's profile, a conversation and a pairing
  open their own pages as before. See My Reviews pushes My Reviews (the Dashboard's `DeskReviewsTab`). Get Featured
  opens the website's My Mentoring in the phone's browser, whose own card takes the payment; nothing pays in the app.
  Up Next's day reads "Today", "Tomorrow" or "In 3 days" (a detail line, in sentence case).
- **The Overview's reads.** Its `OverviewController` belongs to the page (`MyMentoringHubController.overview`,
  disposed with the page) and reads through the page's own controllers: the member's mentoring through the shared
  `MyMentoringController`, and the dashboard, roster, listing and requests through the page's `MentorDeskController`.
  So each of these is read once for the page; choosing Overview again draws it at once from what was read, and reads
  again only when the last read is more than a minute old (`OverviewController.revisit`, `freshFor`), as the website's
  query cache does; a pull reads everything again. Show N More and the scroll position start afresh on each visit, as
  on the other tabs. The tab is drawn only once the reads that decide the sides have answered (`sidesKnown`), so a
  member who only mentors sees a mentor's Overview from the first paint, never both sides for a moment. A dashboard
  that cannot be read no longer blanks the tab: one line, "Unable to load your figures and listing." with Try Again,
  stands at its head, and Needs You, Up Next and the mentee's cards stay, as the website draws its Overview without
  the dashboard.
- **Settings** (`settings_tab.dart`, `settings_controller.dart`, `settings_models.dart`, `settings_cards.dart`,
  `settings_expertise.dart`, `settings_time_zone.dart`; the website's `MentorSettings.tsx`), one column in the
  website's order: the journey strip (Profile › Listed › Requests › Sessions); How You Mentor (Taking New Mentees,
  which saves at once, How Often, How You Meet); Scheduling Details (the availability note, My Time Zone chosen from a
  list, My Standing Meeting Link, Expertise Areas, at most 20); Weekly Availability (the Dashboard's day rows and Add
  Hours, the website's words, which opens the sheet of the same name, no rows for an empty week); Group Session
  Defaults; then My Listing, Profile Strength, Listing and Conduct (Re-Accept, I Agree) and How Mentees Find You, which
  draws no rule of its own, since the pinned Save Settings bar
  under it draws one (R2-7). Profile Strength is not drawn once nothing is missing (RL-2). Save Settings is pinned at
  the foot and sends only what changed. The tab has its own controller and reads (the profile,
  the readiness, the code of conduct); the dashboard is the page's (`MentorSettingsTab(desk:)`), read once for the
  header, the Overview and Settings (W1). Every save,
  switch and acceptance tells the page (`onChanged`, `MyMentoringHubController.afterSettings`), which reads the
  dashboard again, and the listing's date when it had been read, so the header's chip and the Overview follow.
  `section=availability` (the header's Manage Availability, `/mentorship/mentor?tab=hours`) brings the week into view
  once the profile is read. Pressed again while Settings is open, Manage Availability scrolls there again on the same
  form, keeping what was typed: the page bumps `focusRequest` and keeps the tab mounted, where it used to build the
  tab afresh. The Dashboard's Settings and Availability (`DeskSettingsTab`, `DeskHoursTab`) are mounted nowhere now;
  their code is kept, and their tests draw them alone (`pumpDeskTab`). The Dashboard's Overview (`OverviewTab`) is
  deleted; `toggleListing`, `mentorProfilePath`, `fixPathFor` and `DeskCompleteness` stay in `desk_overview_tab.dart`
  for the new tabs.
- **Offerings opens on its section** (`OfferingsPanel.section`, the page's `section`): `group` or `groups` opens Group
  Mentoring, `resources` Resources, `plans` 1:1 Mentoring scrolled to Ongoing Plans once they have answered, and
  `mentoring` or none 1:1 Mentoring at its top. A link that names a section while Offerings is open switches the panel
  in place (`focusRequest`), keeping what it read.
- **The cohort organiser's two screens** (LB-6; `lib/features/mentorship_my/cohorts/`, the website's
  `ProgrammeComposer.tsx` and `ProgrammeManage.tsx`; built on 10 Dec 2026, wired late that evening, in the full suite
  since 11 Dec). Cohorts' Open a Cohort and Manage go through `links.openSite`, and `app_site_pages.dart` sends the
  website's two organiser addresses to the app's own screens (`cohort_routes.dart`):
  - `/mentorship/mentor/programmes/new` opens **Open a Cohort** (`CohortComposerScreen`, `openNewCohort`): Name, One-Line
    Summary, About This Cohort, the four dates (applications open and close, start and end, each a local day with
    Clear), the mentee and mentor places (blank means unlimited), Competencies and Focus Areas, then Create Draft. Once
    it is saved, the new cohort's own page takes the form's place, as on the website. The same form opened from that
    page's Edit is **Edit Cohort** (Save Changes): it sends back what it does not show (the cover, chapter and council)
    and an untouched date as it was stored, so a save never clears or shifts them.
  - `/mentorship/mentor/programmes/<slug>` opens **the organiser's page of one cohort** (`CohortManageScreen`,
    `openCohortManage`): the name with its status pill and "n enrolled · n paired"; Public Page (the app's programme
    page), Edit, and Publish — Open Applications or Close Intake — Start the Cohort; the mentees' and mentors'
    applications with Accept, Decline (with a reason the applicant reads, required) and, for an accepted mentee, Pair
    (a sheet of the accepted mentors ranked by match); and the Cohort Library (Share a Link or File). Someone who does
    not organise the cohort reads "Only this cohort's organisers can manage it." and nothing more is read.
  - Each screen tells the app its website address (`SitePlace`), and each opener finishes only once the member is back
    where they started, so the Cohorts tab reads its list again then (`hub_cohorts.dart`, `_openThenRead`). Not built:
    the programme page's "Manage This Cohort" for an organiser (the website's `canOrganise`), so a cohort opened from
    its public page or a notice reaches its management only through My Mentoring's Cohorts. Tests:
    `test/cohort_organiser_composer_test.dart` (8), `test/cohort_organiser_manage_test.dart` (16),
    `test/cohort_organiser_library_test.dart` (7), two rows of the links table and the end-to-end test from the page in
    `test/mentoring_wiring_test.dart`, and `test/s3_rl6_cohort_status_test.dart`; goldens `cohort_organiser_*.png` (6).
- **Links and notices** (`mentoringPlaceOf`, `deskPlaceOf`, `hubPath` in `hub_model.dart`; the website's
  `tabFromParam`, `TAB_ALIASES`, `TAB_SUB_ALIASES`, `mentorSubFromParams`, `menteeSubFromParams`). `/mentorship/my`
  with no tab, `overview`, `active`, `reviews` or a word no tab has opens Overview; `work` takes `sub`, else `focus`
  (the sub-tab that lists the record, ringed), else the Desk's older `only`, `lane` and `view`; `purchases` takes `sub`
  and `purchase`; the old `requests` and `goals` tabs open Mentoring Sessions on those sub-tabs; `services` takes
  `section`, and `plans` and `mentoring` open Offerings on those sections; `settings` takes `section`; `reports` takes
  `concern`; `calendar`, `saved`, `cohorts` and `sales` open their tabs; `certificates` opens the Certificates page.
  `/mentorship/mentor` (the website redirects it to `/mentorship/my` with its query) reads the same, and the
  Dashboard's own words too: `requests` and `mentees` Mentor Engagements on those sub-tabs, `calendar` the Calendar on
  Mentor, `hours` and `availability` Settings on Availability, `earnings` Earnings, `overview` and `reviews` Overview.
  `/mentorship/mentor-desk`, `/mentorship/desk` and `/mentorship/my/sessions[/<id>]` still land. The notices
  `mentorship.mine` and `mentor.desk` go through the same two functions (`sub` and `section` are read now too), and a
  workspace's page on any of these addresses builds the page the same way (`workspacePage`).
- **The ways in.** The drawer's Mentorship row: My Mentoring (everyone, on Overview) where Mentor Dashboard was, then
  My Mentor Engagements (a member who mentors, with the count) and My Mentoring Sessions (as §6.1), then My Mentor
  Profile or Become a Mentor. App search: `my_mentoring`, offered to everyone and still found by the Dashboard's
  words, replaces `mentor_desk`; `mentor_engagements` and `mentoring_sessions` open the page on their tabs. Saathi's
  chip "My Mentoring" (`/mentorship/my`) replaces "Mentor Dashboard", still a listed or paused mentor's only, and "My
  Offerings" opens Offerings. `MentorDeskScreen` and `openMentorDesk` are deleted; the Dashboard's tabs live on as
  tab bodies. The side screens' own title bars, their calendar icon and their ⋯ pages (`MentoringSideFrame`,
  `openMentoringCalendar`) are kept, but nothing in the app opens a side outside the page any more.
- **Fix round 3 (10 Dec 2026, evening): the review's and the device check's points.** Besides what the bullets above
  now say:
  - *Mentoring Sessions.* A delivered 1:1 waiting for a review reads "Held {the day of the call}", not the day it was
    marked held, in Action Needed and in Past Purchases (DC1-1). Past Purchases keeps only the terms the website lists
    as ended (completed, expired, refund due, refunded, declined): a programme or plan cancelled before it was paid
    for shows nowhere on the member's side, and the Mentors tab no longer names such a term on a free mentorship
    (DC1-2). The line under a mentor's name on the Mentors tab and on the Overview's My Mentors is their title at
    their company, else the company, else the headline (`mentorRoleLine`; `Person.title` and `Person.company` from the
    pairing's `title` and `company.name`), as the website's `mentorPerson` (DC1-6).
  - *Mentor Engagements.* Mentees ends with a "Past Plans (n)" fold, as the website's: each programme or plan that
    ended (completed, expired, refund due, refunded, cancelled, declined) with whom, how it ended, Message, Open when it
    had a pairing, and ⋯ Refund This Term on a paid one that completed or expired; a cancelled or declined plan shows
    no amount, and a link or notice naming a closed plan opens the fold with its row ringed (DC1-3). The empty
    Mentees list's Open Offerings opens this page's Offerings tab (LB-2).
  - *Offerings.* 1:1 Mentoring lists the programmes first under "Programmes · n", then "Single Sessions · n" (DC1-5).
    The three pills (1:1 Mentoring · Group Mentoring · Resources) stay pinned under the page's tab row while the list
    scrolls, and each pill opens its list at the top (DC1-7).
  - *Calendar.* The All · Mentor · Mentee chips only for a member on both sides, and each side's group sessions read
    only while that side is held (SH-4, LB-3, RL-3, DC1-4; above).
  - *Saved Mentors.* The first frame shows a spinner, never "No Saved Mentors Yet" before the list arrives (LB-7).
  - *Earnings.* As the website's `SalesPanel` (RL-1, RL-4, RL-5, DC1-8; above).
  - *Ways in.* `/mentorship/certificates` opens the Certificates page, so Saathi's CPD and certificate answers keep
    their Certificates link (LB-5). Up Next's venue reaches the app: the repository keeps `location`, `locationLat`
    and `locationLng` from the session and booking rows (`MeetingPlace`), the website's `VenueLine`.
  - *For the owner.* Kept as the website has them or left open, each named in the round's report
    (`E:/ICR/session-work/2026-12-10/hub/F3-report.md`): the Cohorts organiser pages' wiring (LB-6); Export CSV on
    Earnings; the empty Earnings note repeating How Settlement Works; Past Plans drawn only when there is one (the
    website always draws "Past plans 0"); the amount on a paid closed plan; the website's "Show N more programmes".
- **Fix round 4 (11 Dec 2026): the second device check and the tests review.** Besides what the bullets above now say:
  - *Cohorts.* Open a Cohort and Manage open the app's organiser screens, and the list is read again on return (LB-6,
    wired late on 10 Dec; an end-to-end test from the page since 11 Dec). The two screens, their addresses and what
    each holds are the bullet "The cohort organiser's two screens" above; their 31 tests and six goldens joined the
    full suite on 11 Dec.
  - *Overview.* Profile Completeness names the first three missing items under "To strengthen your profile:" and
    ends at Improve Profile, with no rule closing the Reputation card (R2-1, R2-5); the Open to New Mentees switch,
    the empty Group Sessions and Get Featured read the website's sentences (R2-3).
  - *Settings.* How Mentees Find You draws no rule above the pinned save bar (R2-7).
  - *Mentoring Sessions.* Past Purchases says where held calls wait for a review, and "Newest First" sorts only a
    list with rows, on Past Engagements too (R2-2; §3.5, §4.5).
  - *Mentor Engagements.* Mentees' head reads "3 Active · 1 Paused" (R2-4), and a Past Plans row leads with the
    mentee's face (R2-6; §2.5).
  - *Tests.* The tests review's T2 to T10: the row and the Calendar while the bought reads are held back
    (`test/helpers/f4_held_api.dart`), a failed summary, Settings' save reaching the Overview's listing date, What Is
    Involved and a new photo, Reports for one side, one PUT a save, See How You Appear through the page; and the
    test links keep a payment apart from a site (`LinkRecorder.payments`, T9). New files: `test/f4_h2_*_test.dart`
    and `test/f4_h3_*_test.dart`. The failing runs that came before each fix are kept as `fails-first-F4-*` in
    `E:/ICR/session-work/2026-12-10/hub`.
  - *Tests, the second review* (F4R-1 to F4R-6; in the tests alone, each shown to fail first against a deliberate
    break of the code it guards, then to pass with the code put back). Edit Cohort holds an opening day stored as
    15 Dec's local midnight and checks that the form shows Tue 15 Dec, so a form that read the UTC day (a day early in
    India) fails, even though its save would still send the stored moments back (F4R-1); its description is one the
    editor rewrites (an `<h2>`, which the editor writes as `<h3>`), so an untouched description must go back exactly
    as stored (F4R-3). Create Draft and the form's address test answer the create with a slug the API made unique,
    `graduate-intake-2027-2`, and the new page must be read and placed at it, never at a slug made from the typed name
    (F4R-4). The links table's row for one cohort's page and the end-to-end Cohorts test check the page's slug, so the
    address resolver taking the wrong part, or Manage sending the cohort's id, fails (F4R-2). Remove in the cohort
    library checks that the shelf is read again, as Share's does (F4R-5). The Overview's hairline check takes a rule
    at a card's foot as a row's only when the card above it is keyed as one of the Overview's rows (`need-`,
    `up-next-`, `roster-`, `group-`, `my-mentor-`, `goal-`, `plan-`, `rail-mentor-`), never a block drawn as a keyed
    card (F4R-6). Files: `test/cohort_organiser_composer_test.dart`, `test/cohort_organiser_library_test.dart`,
    `test/mentoring_wiring_test.dart` and `test/f4_h2_overview_test.dart`. The runs are `fails-first-F4-T-*` and
    `F4-T-report.md` in `E:/ICR/session-work/2026-12-10/hub`.
  - *For the owner* (`F4-H2-report.md`, `F4-H3-report.md` there): Needs You and Up Next end on their last row's
    hairline, where the website draws none; a face on the mentor's Past Engagements rows, as the website's; Title Case
    for the count notes beside Requests and Goals ("1 to answer · 1 waiting", "4 open · 1 achieved"). Still open from
    the cohort organiser's builder (`G4-report.md`): "Manage This Cohort" on the programme page.
  - *Goldens* (regenerated on 11 Dec 2026, each looked at before it was accepted; none moved with the date, since the
    mentoring goldens run on the pinned clock). `mentoring_overview_mentor.png` and `mentoring_overview_both.png`:
    Reputation's "To strengthen your profile:" with Improve Profile and no closing rule, and the switch's and Get
    Featured's sentences (R2-1, R2-3, R2-5); `mentor_settings_cards.png`: no rule under How Mentees Find You, so the
    list ends 1 dp sooner (R2-7); `mentor_engagements_mentees.png`: "3 Active · 1 Paused" (R2-4). No other golden moved,
    the cohort organiser's six included.
  - *Suite* (11 Dec 2026). Every test outside the live ones, now with the cohort organiser's: 6,940 passed in 290
    files. The only failures are the six Groups goldens, which fail on the calendar date as before. `flutter analyze`
    reports the same 30 issues as before. The runs are `F4-full-00.txt` to `F4-full-06.txt` and `F4-report.md` in
    `E:/ICR/session-work/2026-12-10/hub`. Run again after the second tests review, at reduced load
    (`--concurrency=4`): 6,940 passed again in the same 290 files, the same six Groups goldens failed, and
    `flutter analyze` reported the same 30 issues (`F4-final-00.txt` to `F4-final-06.txt`, `F4-final-analyze.txt`).
- **Fix round 5 (11 Dec 2026): the final review of build 3** (`recheck3/review-L1.md` to `review-L3.md` and the
  round's report `F5-report.md`, in `E:/ICR/session-work/2026-12-10/hub`). Besides what the sections above now say:
  - *Calendar.* The month keeps every status, as the website's grid does: a day holding something cancelled or missed
    keeps a grey dot after its kinds' dots, where a day holding only a cancelled session looked free, and that row is
    struck through and grey, its bar too (`calendarStruck`, the website's `isStruck`; `MonthGrid.struckDays`; T3-1).
    A row's span reads "11:30 AM – 12:15 PM", with the en dash every other time range in the app uses (`spanLabel`,
    T3-16).
  - *Words from keys.* A stored key reads as words: "facility-management" is "Facility Management" on the Requests
    and Goals chips, in Settings' Expertise Areas when the taxonomy does not hold the key, and in the header card's
    Focus line and career stage until the owner took those lines out on 15 Dec 2026 (`keyWords` in
    `mentoring_format.dart`; T3-2). Only the two kinds of stored key are
    worded: a lowercase slug, the website's `humanizeKey` rule, and an enum word such as "MID_CAREER". Anything a member
    typed is kept as typed, with its spaces and its capitals, as the website's chips show it: "ISO-41001", "COVID-19"
    and "Co-working" stay as they are, where the first build of this round read them "Iso 41001", "Covid 19" and
    "Co Working" (F5R-1, the round's repair on 12 Dec). Two listed mentors hold the competency "E-Commerce", which the
    request form offers, so such a request's chip now reads "E-Commerce", not "E Commerce".
  - *Overview.* "Mentee since Oct 2026" reads its month and its year on the member's clock, so a pairing started late
    on 31 Dec UTC no longer reads a year early (T3-4); a figure with no value shows an em dash, "—", as the website's
    figures do (T3-15).
  - *Mentor Engagements.* Every Past Engagements row, and the sheet it opens, carries Message, the purchase's own
    thread (`closedSaleButtons`, the website's `HistoryRow`; T3-5). Upcoming's group headings carry their counts,
    "TODAY · 1", "NEXT 7 DAYS · 3", "LATER · 3", on both sides (T3-7).
  - *Offerings.* A 1:1 is a "1:1 Call" here too, "1:1 Call · ₹499" (both kind enums; T3-11). A programme reads
    "2 sessions in order · use within 6 months" and "0 subscribers", the website's `PlanRow`; an ongoing plan's count
    reads subscribers too (T3-12).
  - *Settings.* Weekly Availability's button reads "Add Hours", the website's words, and so does the title of the
    sheet it opens; the sheet's own button still reads "Add Window" (T3-13).
  - *Tests.* New: `test/f5_round5_test.dart` (T3-2 with F5R-1, T3-4, T3-16; in `i-group-06`). Changed:
    `mentoring_calendar_test` (T3-1), `mentor_engagements_test` (T3-5, T3-7), `mentoring_sessions_list_test`,
    `mentee_sessions_test` and `mentoring_bookings_money_test` (T3-7), `mentor_offerings_test` (T3-11),
    `mentor_offerings_groups_test` (T3-12), `mentor_settings_tab_test`, `mentor_desk_work_test` and the live
    `role_staff_mentor_live_test` (T3-13), and `overview_model_test` (T3-15). Each new check failed first against
    round 4's code: `fails-first-F5-T3-*.txt`. The repair's checks (a typed area kept as typed by `keyWords`, and
    "ISO-41001" on the header card, both request rows and the goals card) failed first against the round's first
    build: `fails-first-F5R-F5R-1.txt`.
  - *Goldens* (each looked at before it was accepted): `mentoring_calendar.png` (the en dash in its two spans),
    `mentor_engagements_upcoming.png` and `mentee_sessions_upcoming_menu.png` (the counts on the group headings) and
    `mentor_settings_availability.png` (Add Hours). `mentor_engagements_past.png` did not move: its frame ends above
    the first Past Engagements row's buttons.
  - *For the owner.* Past Engagements give Message on every row, as the website does, while the member's Past
    Purchases keep it on a 1:1 call only (§4 above); the counts on the member's own Upcoming headings have no website
    model, since the website's member side has no groups.
  - *Suite* (11 and 12 Dec 2026). Every test outside the live ones: 6,951 passed in 291 files. The only failures are the
    six Groups goldens, which fail on the calendar date as before. `flutter analyze` reports the same 30 issues as
    before. The runs are `F5-full-00.txt` to `F5-full-06.txt` (groups 00 to 04 on 11 Dec, 05 and 06 on 12 Dec, on the
    same code) and `F5-report.md` in `E:/ICR/session-work/2026-12-10/hub`. Run again after the repair (12 Dec): 6,952
    passed in the same 291 files, the one more being the repair's own check; the same six Groups goldens failed, and
    `flutter analyze` reported the same 30 issues (`F5R-full-00.txt` to `F5R-full-06.txt` and `F5R-report.md`, in the
    same folder).
- **Tests.** `test/my_mentoring_page_test.dart` (the tab row per member and that it never loses a tab, the two counts,
  a side's kept sub-tab, the header card's words and buttons, the Calendar's Open Booking, a mentor's tab with no
  profile, that each list is read once, and the two tabs as mounted: the Overview drawn once the sides are known, its
  rows opening tabs of the page, kept between visits and read again after a minute; Settings on the section a link
  names, a change reaching the header, and Manage Availability on an open Settings),
  `test/mentoring_hub_model_test.dart` (the tab rules and every alias), `test/mentoring_wiring_test.dart` (the drawer,
  every address, every notice, search, Saathi and a workspace's page, and the Overview's rows for a mentor),
  `test/overview_model_test.dart`, `test/mentoring_overview_tab_test.dart`, `test/mentoring_overview_cards_test.dart`
  and `test/mentoring_overview_look_test.dart` (the Overview), `test/mentor_settings_tab_test.dart` (Settings),
  `test/offerings_panel_section_test.dart` (Offerings' sections), and `test/mentor_desk_test.dart` and
  `test/mentor_desk_work_test.dart` (the Dashboard's pieces: its Overview group now reads the page's Overview, and its
  Settings and Availability are drawn alone). Fix round 3 added `test/f3_g1_*` (the Calendar's sides, the page's
  address, `/mentorship/certificates`, the first frames), `test/f3_g2a_*` and `test/f3_join_earnings_note_test.dart`
  (Earnings), `test/f3_g2b_overview_test.dart` (done cards, My Plans, the venue, the first visit),
  `test/f3_g3a_mentee_side_test.dart` (Held, Past Purchases, the mentor's line), `test/f3_g3b_*` (Past Plans,
  Offerings), `test/f3_join_*` (the venue and mentor-line reads, the test world) and
  `test/s3_rl6_cohort_status_test.dart` (the cohort's words); the page and wiring tests carry SH-1, SH-2, SH-3, SH-5,
  SH-7, LB-1, LB-2 and W1.
- **Goldens** (regenerated 10 Dec 2026, evening, each looked at before it was accepted). Both sides' goldens draw the
  page, the header card and the tab row over the side: the five `mentor_engagements_*.png` and, to match them, the
  five `mentee_sessions_*.png` (their test now pumps `menteeSessionsPage`, Pooja on Mentoring Sessions; Upcoming opens
  the page's ⋯, which holds Certificates). `profile_menu_mentorship.png`: the row's first page reads My Mentoring.
  `mentoring_overview_mentor.png`, `_mentee.png` and `_both.png`: Up Next's "In 3 days", a paid call's "1:1 session
  with …", the stars to the tenth, My Plans' "With …". `mentor_settings_*.png`: the pinned Save Settings bar, "Every
  Two Weeks", the time zone picker. New: `my_mentoring_overview.png` (the page on Overview for a mentor). Removed:
  `mentor_dashboard_overview.png`, which no test draws. Unchanged: `mentoring_calendar.png`,
  `mentoring_session_items.png`, `search_*.png`, `profile_drawer*.png`, `profile_menu.png`, `mentorship_landing*.png`,
  `find_mentors*.png`, `mentor_profile_*.png` and `become_mentor_list.png`.
- **Suite** (10 Dec 2026, evening). Every test outside the live ones passes (6,856) except the six Groups goldens,
  which fail on the calendar date; the cohort organiser's new tests (LB-6, not wired yet) were run apart by their
  builder. `flutter analyze` reports the same 30 issues as before.

### 8 and 9 Dec 2026

The builders followed one rule where this text claims to quote the design and differs from it: the owner-confirmed
PNG wins, outside R3, R4 and R5. Where the build reads differently from the sections above:

- **§2 (F1).** A session row draws its ⋯ at the end of the buttons line, not beside the title. State words: "Awaiting
  Your Reply" (amber) when the other side asked, "Awaiting Mentee" / "Awaiting Mentor" (grey) when the member asked,
  "New Time Proposed" only for a purchase not in `sources`, "Payment Due" (amber) with the price ending the meta line.
  The mentee caption is "Manage your learning and development engagements with mentors." (`menteeSideCaption`).
  `PairingPlanRow` draws its allowance line above the segments; `FoldLine` draws no hairline of its own;
  `sessionJoinButton` offers no Join on a booking still to be paid.
- **§3 (S1).** Requests' fold reads "Earlier (n)" (C15's five, newest first). A request's deadline is its last fact
  line, with an hourglass. Request words are the design's: "Expires Sat 26 Dec if not answered", "Requested a 1:1
  call", "Asked to move a booked 1:1 call", "Asked for a programme", "Expires if not paid by {day}". Mentees' line is
  "3 Active · 1 Paused" (Title Case since 11 Dec 2026, as the Overview's Mentees heading, R2-4) with "Soonest Session
  First" at the right; "{n} sessions held" shows on a free mentorship only;
  the allowance reads "1 of 2 sessions left · ends 31 Dec". Goals folds the finished ones under "Finished or Dropped
  (n)". Upcoming's [Review the Move] is a solid button, and that row's ⋯ holds only the link entry and Cancel Session.
- **§3, review round (8 Dec 2026).** A booked call carries "Add Meeting Link" / "Change Meeting Link" (the website's
  "Add meeting link" and "Change link"; the review's finding said "Edit", the website never does) in its ⋯ and its
  sheet; PNG 04's ⋮ list predates it. A call that has started offers Mark as Held in place of Propose a New Time. The
  mentor's cancel sheet reads "Cancel This Session?" / "Cancel Session", as every other.
- **§4 (S2).** Mentors runs Action Needed, My Mentors ("Soonest Session First"), Finished (n), Find Another Mentor,
  Active, Recommended for You, each under a `SectionTitle`. The Requests badge counts only what waits on the member
  (times a mentor set), as decision 7 and PNGs 07–11 do. One kind name on both sides and every screen ("1:1 Call",
  "Resource", "Group Session", "Written Consultation"; R5). A programme's next step is the first step not held yet,
  on both sides. Recommended rows read "Match score 88%". Active lists no running term already on its mentor's row.
  Requests' note reads "1 to answer · 1 waiting", with Accept This Time and Ask for Another Time inside the callout.
  Past's [Message] is on a 1:1 call only. My Matching Profile names only what is missing: the count line, one row per
  missing criterion (each opens the intent sheet at its field; Mobile Number opens My Profile) and [Find Matching
  Mentors]. Goals' line ends in a quiet [+ Add Goal], on both sides.
- **§5.3 (F2, then the integration).** Also from design 15: "Your Listing" → "My Listing"; on a profile not listed yet
  "Mentees can find you and ask once your profile is listed."; the hint under List My Profile "Your profile goes live
  as soon as you list it. Your acceptance is recorded with it."; the composer's first heading "My ICR Profile"; a
  document's "Not Checked Yet" pill grey.
- **§6.2 (S3).** The Overview keeps the owner's six figures (decision 11 as confirmed, PNG 17) where this text lists
  "At a Glance" lines; "Live Offerings" and its loader are not built. Recent Activity shows each timeline event's label
  and note: the API's timeline has no review event, so the design's sentences cannot all be written.
- **§6.5 (integration).** Saathi's two chips are offered to a listed or paused mentor only (`assistantContextFor`,
  `listedMentor`), since they open the Dashboard.
- **Added by the integration.** The intent sheet's **Target Certification**, as the website's goals form has it:
  chosen from ICR's 25 certifications (`icrCertifications`; None clears it; a value set before the list is kept as it
  is) and sent with every save, so a save that never touched it keeps a certification set on the website. The sheet's
  "Your Objective (Optional)" reads "My Objective (Optional)".
- **Device check (8 Dec 2026), look and words.** The title bar's ⋯ entries read in the design's menu type (M3
  labelLarge: 14 sp, medium, ink), with their counts in grey meta. Past's "Past 60 Days" and "By Month" are PNG 05's
  32 dp chips. Every mentoring form sheet (`showFormSheet`) stops under the status bar. A request the member sent
  shows the mentor's headline alone on the person line, and "You asked on {day}" is a fact line of its own (send
  glyph) before the deadline, so a long headline is cut, never the day (SCR §10 row 3 puts both on one line; the
  website keeps the day at the card's foot). The empty Goals tab's [Add Goal] carries the summary line's plus glyph,
  on both sides (§3.7 gives that state words only; the website's empty goals card keeps its action). Report a
  Problem's example "The file would not open" is a resource's only; a call's sheet has none, as on the website.
- **Device check (8 Dec 2026), bookings and money.** A paid call booked beyond the 60 days keeps its moves on both
  sides: the mentor's Upcoming lists it after them (§3.4), and the mentee's row under Mentors offers Ask to Move and
  Cancel Session in its sheet (§4.3); the calendar's Open Booking rings it on either side. The next-session lines (C16)
  still look 60 days ahead, the owner's call. A session row's payment word comes from its sale, open or closed and
  read, and is left out for a sale not known or never paid (§2.3). A sale a session credit paid for is paid to its
  mentor ("Paid with a session credit · You earn …", its list price on Past Engagements) and free to its buyer, on the
  row as in the sheet (§2.5, §4.3). A call opened from the mentee's Past offers what its purchase does (§4.5).
- **Device check (8 Dec 2026), Find Mentors, the profile and the wiring.** Find Mentors' three layers (page, panel,
  title bar) carry keys, so the suggestions panel coming or going never rebuilds the search box: the keyboard stays
  open and no letter is lost (§5.2). Every search box's clear cross sits 25 dp in from its edge, as the kit draws it,
  with its 48 dp tap target kept (`IcrSearchField`). My Listing's switch starts 2 dp under the title in a dense row,
  about 34 dp from title to switch, as design 15 (§5.3). On another mentor's profile the pinned bar is the Scaffold's
  own foot, so a note is drawn above it and both read; "Taking new mentees" may take two lines; the pin marks a city
  only, and with no city each way of meeting is its own chip with its own glyph, as on the website's hero (design 16).
  The Mentor Dashboard's missing lines are matched on the API's own sentences, so "State your years of experience"
  opens the intro form and "Say when you are free" the availability form (§6.2). `/mentorship/groups` opens the app's
  group sessions, so Saathi keeps its Group Sessions chip on mentorship pages (§6.5). The drawer's pin leads a place
  only, never the connections alone (§6.1).
- **Goldens moved by the device-check fixes (9 Dec 2026).** `find_mentors_suggestions.png` (the cross 10 dp further
  out, and the caret now shows, since the box keeps its input), `find_mentors_filtered.png`, `become_mentor_list.png`,
  `mentor_profile_overview.png` ("Across 4 countries" on two lines), `mentoring_session_items.png` (a cancelled call
  whose sale is not known has no payment word), `mentee_sessions_upcoming_menu.png`, `mentor_engagements_upcoming.png`,
  `mentee_sessions_requests.png`, `mentee_sessions_past.png` and `mentor_engagements_past.png`. No other golden moved.
- **Review and device re-check (9 Dec 2026).** A sale a session credit paid for in part is a credit sale too
  (`paidWithCredit`: its earning above its price; the API takes up to ₹1,500 off what the buyer pays and leaves the
  mentor a full-price sale's earning): to its mentor it is worth its list price on Past Engagements, and its sheet
  reads "Paid ₹500 and a session credit · You earn ₹1,600" (§2.5). The mentor's Requests rows word a credit sale the
  same way ("₹500 Paid", or "Paid" with no list price; `soldPriceWords`), never "₹0 Paid". A booked call whose payment
  is due offers Cancel only while its booking is SCHEDULED, since the API refuses to cancel a held call (§4.3). A
  session row's own ⋯ entries are in the title bar's menu type (`MentoringText.menuEntry`: 14 sp, medium, ink; a
  danger entry red). Five more sheets stop under the status bar (`useSafeArea`): the purchase sheet, Add Goal's
  chooser, the calendar's entry sheet, the certificate sheet and the certificate check. Add Goal's form names the
  other person, and its example is in no one's voice (§2.5). Opening or messaging a mentor from Find Mentors, and its
  Filters and Sort sheets, take the keyboard away first, so coming back does not open it again over the page. The
  Become a Mentor role form is headed "My Role and Experience". Group Sessions with no search or filter on and nothing
  open reads the website's "Nothing Scheduled Right Now" ("No Matching Sessions" stays for a search or filter that
  finds nothing). Left for the owner: My Listing's switch row when its sentence takes two lines (the row centres its
  words, as design 15's own tile does, so they start about 28 dp under the title, against about 34 dp for one line); a
  48 dp tap target for Past's 32 dp chips; Ask to Move on a booked call whose payment is due (the website offers it,
  §4.3 and §4.4 do not); a closed sale's word on the mentor's Upcoming before Past is first opened (§3.2: a word is
  never guessed); the two sides' Upcoming; and the "Unable to Load Your …" titles, which the approved words per screen
  prescribe. No golden moved.
- **"My" on every mentoring screen (owner, 9 Dec 2026).** The member's own things say "My", as the words rule of the
  approved words per screen (`mentoring-design/screens.md`) asks; the owner's decision of 9 Dec overrides the titles
  that same document prescribes. The 26 load errors read "Unable to Load My …" (§2.6, §3.3, §3.6, §3.7, §4.3, §4.6
  and §4.7 above quote them so since the afternoon's review), and so do the other headings, labels, buttons and sheet
  titles that said "Your":
  a pairing's title (My Mentee, My Mentor), My Plan, My Review, Rate My Mentorship with {name} and My Certificate; a
  group session's My Seat, My Rating and Reserve My Seat; a programme's My Place; Pay for My Session, Pay for My
  Programme and Pay for My Plan; the review sheet's My Rating; the mentor's Free Times in My Hours; the Mentor
  Dashboard's From My Mentees, On My Offerings, My Time Zone, My Standing Meeting Link, My Profile Was Turned Down and
  Complete My Application; the landing's Top Mentors in My Network; on another mentor's profile Set My Goals First,
  Add My Mobile Number and My Message; and on My Mentor Profile My Commitment as an ICR Mentor (the website's dialog
  says "Your") and Withdraw My Mentor Profile?. A sentence that speaks to the member keeps its "Your" ("Your seat is
  booked."). The two Title Case phrases first kept as the confirmed design draws them, being what waits on the member
  rather than a thing of theirs, the pill "Awaiting Your Reply" (PNG 04 and 08) and the empty Requests' "Nothing Needs
  Your Attention" (SCR §02), read "Awaiting My Reply" and "Nothing Needs My Attention" since the afternoon's review:
  the owner's "My" made no exception. A test reads every mentoring folder for a Title Case "Your", with no exception
  (`test/mentoring_sides_look_test.dart`, "review C5…"). Goldens regenerated by the integration: `mentorship_landing.png`
  and `mentorship_landing_live.png` (both grids' title, nothing else); no other golden draws these words.
- **The owner's choices of 9 Dec 2026, bookings and My Listing.** Four of the items left for the owner above are
  settled so, the fifth kept. The mentee's Upcoming lists the 1:1 calls booked beyond the 60 days after them, under
  Later, with their buttons and ⋯, as the mentor's does (`SessionsFeed.upcomingItems` takes `bookedCallsFrom` on either
  side); such a call keeps its row under Mentors too, and the empty state still shows only when Upcoming lists nothing
  at all. The integration also had the calendar's Open Booking ring a mentee's call on its Upcoming row unless it
  waited on the member; the afternoon's review took that back (below): Open Booking rings the call's purchase under
  Mentors, as a notice about it does (§4.1, §4.4). A booked call whose payment is due
  offers Ask to Move, in its ⋯ and in its sheet between [Pay ₹X] and [Cancel], as the website's card does and the
  API's `proposeReschedule` allows: any booked 1:1 whose booking is still SCHEDULED, CONFIRMED included, refused once
  the call has started, while a report or the other side's move is open, and after two moves, the last left to the
  API's refusal on both sides, as on the website (§4.3, §4.4). The mentor's side reads the first page of closed sales
  at start, so a call held earlier today whose sale has closed shows its payment word on Upcoming at once, and every
  action reads that page again (§3.2, §3.4); since the afternoon's review a pull on Upcoming reads it again too, on
  either side (below). My Listing's switch row sits on fixed insets, its words 35 dp under the title's whether its
  sentence takes one line or two, 64 dp tall with one line as design 15 (`docs/screens/become_mentor.md`). Past's
  chips stay 32 dp, the owner's call. Tests: `test/mentoring_bookings_money_test.dart` ("The owner's choices of 9 Dec
  2026") and `test/become_mentor_test.dart` (My Listing). Golden regenerated by the integration:
  `become_mentor_list.png`, where at 411 dp the draft's sentence takes one line, so the card keeps its height and only
  the row's words move (the first line 1 dp lower, the sentence 2 dp nearer it); the two sides' Upcoming goldens hold
  no call beyond the 60 days and no sale closed today, and did not move.
- **Integration of the owner's six choices (9 Dec 2026, afternoon).** The owner took the recommended answer to each of
  the six points left open in "Review and device re-check": "My" on every mentoring screen (C5), calls booked far ahead
  under Later on both sides (B7, D4), Ask to Move on a call still to pay for (B5), the mentor's closed sales read at
  the start (B4), Past's chips kept at 32 dp (C2) and My Listing's row on fixed insets (A1), as the two bullets above
  describe. Only three goldens moved, each by the intended change alone: `become_mentor_list.png`,
  `mentorship_landing.png` and `mentorship_landing_live.png`. `flutter analyze` shows the same 30 issues as before.
  Every test outside the live ones passes (6,561) except the six Groups goldens, which fail on the calendar
  (`device-fix-report.md`, "The owner's six choices (9 Dec, afternoon)").
- **After the afternoon's review and device check (9 Dec 2026).** Of 18 points raised, eleven were real and are fixed.
  Words: the pill reads "Awaiting My Reply" on both sides and the mentor's empty Requests "Nothing Needs My Attention"
  (§1.2 C4, §2.3, §3.6), and the guard admits no Title Case "Your" at all; the renewal callout's first line, the
  website's alert title, is a heading, "My Listing Is Due for Renewal"; an empty Goals tab with someone to add a goal
  with leads to the Add Goal under it ("Add one with a mentee, and its progress will appear here."; "Add one with a
  mentor. A goal is what you both work towards."), and keeps the approved words where there is no one (§3.7, §4.7).
  Bookings: the mentee's calendar Open Booking places a call by the tab that lists its purchase again, as a notice
  does (§4.1), since ringing its Upcoming row hid a report's line and Withdraw Report and set the calendar and the
  notices apart; the far calls stay under Later. A call the mentor asked to move offers [Review the Move] on the
  mentee's Upcoming even while its payment is due (§4.4). A pull on Upcoming reads the first page of closed sales or
  purchases again, on both sides (§3.4, §4.4). Look: My Listing's "Accepting New Requests" and the Dashboard's "Let
  Members Find Me" are one row, `SwitchRow` (`widgets/kit.dart`), on My Listing's fixed insets (§6.2); Group
  Sessions' filter chips scroll from one edge of the phone to the other, the page's 16 dp inside the row. Left: the two
  sides' Open Booking on a booked call (the mentor's rings Upcoming, the mentee's the purchase under Mentors), Title
  Case "Your" outside the mentoring screens, the second-person headings the approved words prescribe ("What You Want
  from Mentoring", "How You Mentor", "Recommended for You"), the role card's name against its sheet's, the app-wide
  hint colour and the seed data's two "Rajesh Sharma". Goldens regenerated, each by the intended change alone:
  `mentoring_session_items.png`, `mentee_sessions_upcoming_menu.png` and `mentor_engagements_upcoming.png` (the pill)
  and `mentor_dashboard_overview.png` (the switch row, and the cards under it 8 dp higher). `flutter analyze` shows
  the same 30 issues; every test outside the live ones passes (6,568) except the six Groups goldens
  (`device-fix-report.md`, "After the afternoon's review and device check").
