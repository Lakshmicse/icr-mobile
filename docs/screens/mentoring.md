# Mentoring after the first request: My mentoring, a pairing, purchases, group sessions, programmes

Code: `lib/features/mentorship_my/`. The mentor's side lives in two sibling folders with their own notes: [`become_mentor.md`](become_mentor.md) (`lib/features/become_mentor/`) and [`mentor_desk.md`](mentor_desk.md) + [`mentor_offerings.md`](mentor_offerings.md) (`lib/features/mentor_desk/`).

Tests (widget tests run against a fake API in the real response shapes; each fixture was checked against a live call):

| File | What it proves |
| --- | --- |
| `test/mentoring_test.dart` | what the API sends (parsers), the price rules (`PriceQuote`), the shell of My mentoring |
| `test/mentoring_tabs_test.dart` | one widget test per control of the Requests, Calendar, Goals, Saved, Certificates, Reports tabs |
| `test/mentoring_pairing_test.dart` + `test/mentoring_pairing_world.dart` | the pairing page: sessions, goals, tasks, notes, shared links, plan, review, concern, support (stateful fake) |
| `test/mentoring_purchases_test.dart` + `test/mentoring_purchases_world.dart` | the Purchases tab, every payment sheet and every handoff |
| `test/mentoring_groups_test.dart` | the group sessions browser and page, programmes (browse, detail, apply) |
| `test/mentoring_fakes.dart` | `FakeApi`, fixtures, the harness (`pumpMyMentoring`, `LinkRecorder`) |
| `test/live/mentoring_live_test.dart` | the local API, as Bharat, Anand, Rohan, Meera, Neha, Kiran |
| `test/golden/mentoring_golden_test.dart` | renders to `build/screens/mentoring_*.png` for looking at (no pixel work yet, by instruction) |

Run: `flutter test --no-pub --timeout=60s test/mentoring_test.dart test/mentoring_tabs_test.dart test/mentoring_pairing_test.dart test/mentoring_purchases_test.dart test/mentoring_groups_test.dart` (129 tests), and with the API up `flutter test --no-pub test/live/mentoring_live_test.dart --concurrency=1` (29 tests; run it twice: it leaves the fixtures as it found them).

## Entry points for the lead

```dart
// My mentoring (the website's /mentorship/my), optionally on one tab
openMyMentoring(context, tab: MyTab.purchases, links: links, onBack: ...);
MyMentoringScreen(initialTab: MyTab.mentoring, onBack: ..., links: links, onOpenConversation: ..., onOpenMentor: ..., onBell: ..., onOpenWebsite: ...);

// One pairing (the website's /mentorship/my/<id>): the target of every "Open" and of a pairing notification
openPairing(context, id, links: links);
PairingScreen(id: id, onBack: ..., links: links, onOpenConversation: ..., onOpenMentor: ..., onBell: ..., onOpenWebsite: ...);

// Group sessions and programmes
openGroupSessions(context, links: links, registeredOnly: false);   GroupSessionsScreen(...)
openGroupSession(context, id, links: links);                       GroupSessionScreen(id: id, ...)
openProgrammes(context, links: links, onBecomeMentor: (context) => ...);   ProgrammesScreen(...)
openProgramme(context, slug, links: links, onBecomeMentor: ...);           ProgrammeScreen(slug: slug, ...)
```

Every screen takes the same four named callbacks (all optional; every one has a working default) and a `MentorshipLinks links` that carries them and more:

| Callback | Called for | Default |
| --- | --- | --- |
| `onOpenConversation(context, conversationId)` | "Message" on a pairing, a bought session, a group room, once the API gave the thread id (the messaging builder's chat screen) | the website's `/messaging?c=<id>` |
| `onOpenMentor(context, mentorProfileId)` | a mentor's name or "View profile" | `mentorProfileRoute` (the in-app profile) |
| `onBell(context)` | the bell | the website's `/notifications` |
| `onOpenWebsite(context, path)` | a page of the website: the public certificate check | the app's screen when it has one, else the web view |
| `openPayment(context, path)` (on `MentorshipLinks`) | a PayU payment page (`/mentorship/my?tab=purchases&purchase=<id>`, a seat, a programme term) | the phone's browser, never the app's own screen for that address (29 Oct 2026) |
| `MentorshipLinks.openPairingThread / openPurchaseThread / openGroupThread(context, recordId)` | preferred over `onOpenConversation` when wired (`MessagingLauncher.forMentorship` etc.) | the API opens the thread, then `onOpenConversation` |
| `MentorshipLinks.openDirectory(context)` | "Find a mentor" | pop |
| `MentorshipLinks.shareFile(context, name, bytes)` | a downloaded private file (shared link or purchased guide) | the share sheet (`share_plus`) |
| `onBecomeMentor(context)` (programme screens) | "Set up my mentor profile" after the API refuses a mentor's application | the website's `/mentorship/become-a-mentor` |

Provide the links once above the shell (`Provider<MentorshipLinks>.value`) or pass them to each screen. Nothing in `lib/app.dart` or the shell was touched; the mentor profile's route helper `mentorProfileRoute` is imported (read-only) for the default of `onOpenMentor`.

## The tabs of My mentoring

Tab keys follow the website (`?tab=`): `active` (Mentoring), `requests`, `calendar`, `purchases`, `goals`, `saved`, `certificates`, `reports`. Saved and Goals show for a member who is a mentee (`actsAsMentee`, the website's `useMentoringSides`); **Purchases always shows** (owner, 9 Nov 2026: it appeared only when a notification opened it and vanished otherwise, so it "should be intact"); Reports shows once a concern was raised; the tab the member is on or was sent to always stays. The tab strip scrolls sideways and brings the open tab into view.

| Tab | Reads | What each control does | Proved by |
| --- | --- | --- | --- |
| Mentoring | `GET /mentorship/summary`, `/mine`, `/requests/mine`, `/requests/incoming`, `/sessions/upcoming`, `/mentees/me/access` | Stat strip; "Needs you" lines open the Requests or Calendar tab; "Up next" opens the pairing, Join opens the meeting link; each pairing card opens the pairing, Message opens its thread (callback); "Find a mentor" (callback) | `mentoring_test.dart` "opens on the member's mentors…", "a member with no mentor yet…", "a load that fails…", "the bell…"; live "the reads behind every tab…" |
| Requests | same | Mentee: "Sent by you" with the plan's allowance, View profile, Withdraw (confirm), Find similar mentors. Mentor: "Asked of you" with Accept (rhythm and note) and Decline (note); the sheet stays open with what was typed on a refusal | `mentoring_tabs_test.dart` Requests ×4; live "a request sent can be withdrawn…", "a mentor declines…", "a mentor accepts…" |
| Calendar | `GET /mentorship/sessions?from&to`, `/mentor-services/bookings/range`, `/mentorship/group-sessions/mine/upcoming` | Month grid (Monday first) with a dot per kind; a day shows its agenda; an entry opens in full with Join and the way to its mentorship, booking or group session; the arrows read the neighbouring month | `mentoring_tabs_test.dart` Calendar ×3; live "the calendar reads a month…" |
| Purchases | `GET /mentor-services/purchases/mine`, `/mentor-plans/subscriptions/mine`, `/mentorship/group-sessions/mine/upcoming`, `/mentorship/programmes/mine` | See [Purchases](#purchases) | `mentoring_purchases_test.dart` (29), live ×7 |
| Goals | `GET /mentorship/mentees/me`, `/goals/mine`, `/mentors/facets` | "What you want from mentoring" (`PUT /mentorship/mentees/me`: career stage required, at most 12 focus areas, 2,000 characters), the goals of every pairing, a goal opens its pairing | `mentoring_tabs_test.dart` Goals ×2; live "what a mentee wants from mentoring is saved…" |
| Saved | `GET /mentorship/mentors/saved` | View profile (callback), Remove (with the directory's heart; the hearts on Find Mentors and the mentor's page empty at once, and a mentor saved there joins the list: `MentorSaves`, 18 Dec, Round 1 review X1) | `mentoring_tabs_test.dart` Saved ×2; `mentee_sessions_test.dart` "Saved Mentors: Remove…"; live "saving a mentor puts them on the Saved tab…" |
| Certificates | `GET /mentorship/mine/certificates` | A certificate opens in full; "Verify online" opens `/mentorship/certificates/<number>` on the website (the public check) | `mentoring_tabs_test.dart` Certificates ×2 |
| Reports | `GET /mentorship/concerns/mine` | Status, urgency and what ICR told the reporter | `mentoring_tabs_test.dart` Reports |

Every tab has a loading state, an error state with "Try again", an empty state, and pull-to-refresh.

## A pairing

`PairingScreen(id)`, from either side. Reads `GET /mentorship/:id`, `/sessions`, `/goals`, `/tasks`, `/timeline`, `/feedback/mine` (once complete), `GET /mentorship/resources?mentorshipId=`, `GET /mentor-plans/subscriptions/mine` and `/sold` (the plan behind it), `GET /mentorship/mine/certificates` (once complete). The first four fail the page; the rest read quietly, so a failing extra never blanks the page.

Order: header, "Needs you" band (the session that slipped, else an unanswered ask, else the next one), sessions, the plan (allowance and syllabus), goals, tasks, shared resources, the review and certificate (once complete), the timeline, "This mentorship".

| Control | What it does (the API's rules) | Proved by |
| --- | --- | --- |
| Message | the pairing's thread through the record (`POST /mentorship/:id/conversation`), then the chat callback | W "Message opens…"; L "Message opens (or reuses) the pairing's thread" |
| Mentor profile (mentee side) | the in-app mentor profile callback | W "Mentor profile opens the mentor" |
| Ask for a time / Book a session | Length (30/45/60/90, or Other 15 to 480), how (only the modes the mentor offers), a free time from the mentor's weekly hours (`GET /mentorship/mentors/:id/slots`) or any time from the phone's pickers, an agenda; a mentee's session is REQUESTED (the mentor confirms), a mentor's is SCHEDULED; a programme books against one of its open steps (`planStepId`). The API's refusals (past time, a mode the mentor does not offer, a clash, a used-up plan, a paused pairing) show in the sheet with what was typed | W "a mentee asks…", "the form checks…", "a time of the phone's own…", "a mentor books straight…", "a programme lists its sessions…"; L "sessions: asked, approved, moved…" |
| Move / Offer another time | either side moves a booked session; only the mentor answers a REQUESTED one (the API says "Your mentor answers this") | W "either person moves…", "a mentor answers a request with another time"; L (same) |
| Approve / Decline (mentor) | approve puts it on both calendars; decline asks a reason (3 to 500) | W "a mentor approves…", "a mentor declines…" |
| Withdraw (mentee) | cancels the ask | W "a mentee withdraws…" |
| Cancel | reason 3 to 500; a cancelled session gives its plan place back | W "cancelling asks for a reason…"; L |
| Mark held (mentor) | the minutes it actually ran (15 to 480: what CPD and the counters claim) and a note; offered once the session has started (the API itself does not require it) | W "a mentor closes a session…"; L |
| Meeting link (mentor) | `PATCH …/meeting-link`; checked as the API checks it (http(s), a host with a dot, 500 characters; blank clears) | W "the mentor sets a meeting link…"; L |
| Join | opens the meeting link | W "Join opens the meeting link" |
| Notes on a held session | notes (8,000), the pair's own recording link; "Summarise these notes" only when saved and 200+ characters, and only on request; editing the notes clears the summary | W "the notes of a held session…", "a summary the site cannot make says so"; L |
| Goals | add (3+ characters), progress, achieved, drop, reopen, remove | W "a goal is added…"; L "goals and tasks…" |
| Tasks | add (2+), tick, untick, delete (only the author) | W "a task is added…"; L |
| Shared resources | share a **link** (title, kind, note, https link) or a **file** (the phone's chooser: a PDF or an image, 10 MB; uploaded with `POST /uploads?purpose=mentorship-resource`, then shared by its stored name); open a link; download a file (read with the session's token, handed to the share sheet); remove (the author, or the mentor who owns the pairing) | W "a link is shared…", "a file is shared from the phone…", "a file that is not a PDF or an image is refused…", "a shared file is read with the session's token…", "a file the API refuses says why…"; L "notes and shared links…", "a PDF is uploaded and shared…" |
| Timeline | add a note, shared or private to its author (a private note is invisible to the other person: proved live); four entries and "All n entries" | W "a note goes on the timeline…", "the timeline shows four entries…"; L |
| The plan | allowance as segments ("1 of 2 sessions left"), the syllabus with its steps in order, "Do not renew" for the buyer of an ongoing plan | W "the plan behind it" ×3; L "the page reads what the API holds…" |
| Pause / Resume / rhythm | `PATCH /mentorship/:id`; a paused pairing offers no booking | W "pause, resume and the rhythm…", "a paused pairing offers no booking…"; L "pause stops booking…" |
| Mark complete | asks first, closes it for both and cancels what is booked; opens the review and the certificate | W "completing it asks first…"; L |
| Rate the mentorship | one to five stars, a comment, "I would recommend" (a mentee's is shown on the mentor's profile without a name; a mentor's is for ICR); once | W "a completed mentorship is rated once…"; L |
| End early | a reason both read; the API also accepts none, the app asks for 3+ | W "ending early asks for a reason…"; L |
| Report a concern | category, 10+ characters, urgent (always for Safety); private to ICR | W "a concern needs ten characters…"; L |
| Contact ICR support | `POST /support/tickets` (subject 5+, body 10+, context MENTORSHIP) | W "support is an ordinary request…"; L (the checks; no ticket is written, support tickets cannot be removed) |

## Purchases

One list in three groups: **Needs you** (a time to accept, a payment due, a move to answer, a programme to pay for, a held session to review), **Active** (an ask waiting, a booked call, a term running or waiting on the mentor, a group seat, a cohort application), **Past** (behind a toggle). `bucketOf` and `termBucket` decide.

| Item and state | Controls (and the API call) | Proved by |
| --- | --- | --- |
| 1:1 asked (REQUESTED) | Withdraw (`POST purchases/:id/withdraw`) | W "a request is withdrawn"; L |
| 1:1 with a time set (ACCEPTED) | **Accept this time** (quote shown: list price, session credit, member discount; `POST accept-time {useCredit}`: a free session or a credit that covers it books at once, a paid one becomes "payment due"); **Ask another time** (note 5 to 500, `POST decline-time`); Withdraw | W "accepting the time…" ×2, "a time that does not suit…"; L "a time that does not suit…", "a paid 1:1 session…" |
| Payment due (CONFIRMED / PENDING_PAYMENT) | **Pay** (see Money), Cancel (reason 5 to 500) | W "paying" ×5; L "a paid 1:1 session…" |
| Booked call (PAID) | Join, **Ask to move** (a time from the mentor's hours, a note 300; `POST reschedule`), a move the mentor proposed: **Accept new time** / **Keep booked time** (`reschedule/accept`, `reschedule/decline`), withdraw your own ask, Cancel, Message (through the record) | W "a booked call" ×7; L "a free 1:1 session…" |
| A guide (FULFILLED resource) | **Download** (the private file read with the session's token, shared), Leave a review (rating, 10+ characters if written, hide my name), Report a problem (10+; `report-issue`, `withdraw-issue`) | W "a guide and after" ×4; L "a free guide…", "a bought guide downloads as the real file" |
| Declined / cancelled / refunded | the reason as the API words it | W "the tab sorts…" |
| Programme or plan term | pending: waiting on the mentor, Withdraw; accepted: **Pay** with the API's own quote (price, member discount, tax, total); running: sessions left, next step, Schedule a session / Open mentorship (pairing), Do not renew | W "programmes, plans, seats and cohort places" ×4, "paying" (term) ×2; L "a programme asked for…" |
| Cohort application | Open programme, Withdraw | W; L "programmes: …" |
| Group seat | Open session, Give up seat (free seats) | W; L "group sessions: …" |

### Money

* **The quote first.** A 1:1 session: `PriceQuote.session` from `GET /mentor-services/member-discounts` (member discount for services, and a session credit that pays up to its cap and **replaces** the discount, never both: the website's and the API's rule). A seat or a guide: `PriceQuote.service` (discount only). A programme or plan: the term's own `pricePaisa / discountPaisa / taxPaisa / totalPaisa` from the API. The sheet names the plan behind a discount or a credit and shows the list price struck through when something came off.
* **Completed in the app** when nothing is left to pay (free, or a credit that covers it) or the gateway is simulated (`GET /payments/mode`); the API is called with `useCredit` as chosen.
* **Real money goes to the website.** When payments are live and an amount is left, the sheet says so, shows the total, and its button opens `/mentorship/my?tab=purchases&purchase=<id>` (a seat: `/mentorship/groups/<id>`; a programme: `/mentorship/my?tab=purchases`), where PayU's page runs. **No API call is made first**, so no gateway order is begun that the app cannot finish. The payments mode on this machine is `live`.
* Every API refusal is shown in the sheet and the sheet stays.

## Group sessions

`GroupSessionsScreen`: segmented "Open sessions" / "My seats" (`registered=true`), search, mode chips "Video Call", "Phone", "In Person" (`mode`; in the words its cards use, `modeLabel`, since 18 Dec), "Seats free" (`availableOnly`), pages of 12 with "Load more sessions" (`page`, `meta.hasNext`). `GroupSessionScreen(id)`: host, when (a series lists its days), mode and venue, seats and price, about, agenda (the sanitised HTML as plain text), topics, the roster the API lets this member see (`rosterScope`), and one thing to do:

| State (the API's `myStatus`, `canRegister`, `seatForSale`, `blockedReason`) | Control | Proved by |
| --- | --- | --- |
| Free seat open | a question for the host (1,000) and **Reserve my seat** (`POST register`) | W "a free seat is taken…"; L "group sessions: …" |
| Full, waitlist on | **Join the waitlist**, then **Leave the waitlist** | W "a full session offers the waitlist…" |
| Holds a seat | **Join the session** (the call link appears only once registered), **Room chat** (`POST conversation`, through the record), **Give up my seat** (free seats) | W; L |
| Paid seat for sale | the quote (member discount), **Reserve a seat · ₹X** → a sheet with a question → the app buys it when the gateway is simulated, else the website's payment page | W "a paid seat shows the quote…", "with a simulated gateway…", "a refused seat purchase…"; L "a paid seat shows its quote…" |
| The API says no | its `blockedReason` verbatim | W "when the API says no…" |
| Held, attended | **Rate this session** (rating, 10+ characters if written, hide my name; a paid seat is reviewed through its purchase) | W "a held session is rated once…", "a paid seat is reviewed through its purchase"; L "a held session is rated once (Meera)…" |
| Attended or holds a seat | **Report a concern** (private to ICR) | W "a concern about a session…" |
| Host | a note that it is managed from the mentor desk | |

**Share** (the title bar, "Share Session", since 28 Dec 2026): the mentorship Share sheet for the session's own page, "<session> by <host>": a private message to anyone on ICR, Share via… or Copy link (`docs/screens/mentor_profile.md`, 28 Dec 2026). None for a cancelled session or a host's draft. Proved by W "sharing a session" ×2.

## Programmes

`ProgrammesScreen`: "Open for applications" (`status=OPEN`, the default), "Under way" (`RUNNING`), "All"; a card shows the member's own application status. `ProgrammeScreen(slug)`: dates, who it has room for (mentees and mentors taken of capacity), the detail, "Your place" (applications, status, the organiser's note, **Withdraw**), the group sessions inside it (`groupSessions(programId)`), and **Apply to join** (open programmes): side (Mentee/Mentor), why (2,000). The API's eligibility refusals are read **by `code`**, not by wording: `PROGRAMME_NEEDS_MENTEE_PROFILE` offers "Tell us what you are after" (the same intent sheet as the Goals tab, saved with `PUT /mentorship/mentees/me`, then the application can go), `PROGRAMME_NEEDS_MENTOR_PROFILE` offers "Set up my mentor profile" (`onBecomeMentor`, else the website). A full side is said so and the button is off. Proved by `mentoring_groups_test.dart` "programmes" ×8 and live "programmes: …".

A cohort's organiser runs it on two screens of the app's own since 10 Dec 2026: Open a Cohort (`/mentorship/mentor/programmes/new`) and the organiser's page of one cohort (`/mentorship/mentor/programmes/<slug>`), both reached from My Mentoring's Cohorts tab (below, "10 Dec 2026", "The cohort organiser's two screens"). The programme page itself has no "Manage This Cohort" yet.

## What the audit found (API behaviour worth knowing)

* `GET /mentorship/mentees/me` answers **200 with an empty body** for a member with no mentee profile.
* A session the mentor sets the time on is **booked at once when it is free** (PAID with a booking); only a paid one waits as ACCEPTED for the mentee to accept (then CONFIRMED, payment due).
* A cancelled group seat reads back as `myStatus: CANCELLED`, not null; programme detail keeps a member's withdrawn places in `myEnrolments`.
* The group-session rating reads back with `authorName: null` when the member hid their name (there is no `anonymous` field).
* A private upload answers a refusal as **bytes** when read as bytes: the repository reads the JSON sentence out of them (found by a widget test), so "Sign in to view this file." reaches the person.
* `POST /mentor-plans/:planId/request` answers `{ ok, subscriptionId, status }`. A second ask while one is open is refused ("You have already asked for this program").
* The API lets a second move be proposed over the first and lets a pairing that ended take a goal: the app offers neither (it hides the buttons).
* A mentor owns the pairing's shared resources and may remove anyone's; a mentee removes only their own.
* Bug found by the first widget test: the Mentoring tab sorted an unmodifiable empty list while loading. Fixed.

## Seed and what a live run leaves

`tool/seed/mentoring.ts`. This pass added three rows for Bharat only, so every state of the Purchases tab can be looked at on the emulator: `buy-bharat-confirmed` (a time accepted, ₹799 due), `buy-bharat-move` (a booked call with a move the mentor asked for) and `buy-bharat-held` (a held session whose review is still to write). Re-run the script (idempotent) to get them. People (password `Password123!`): `mentoring.anand` (mentor desk, a paid storefront), `divya`, `neha` (free mentors), `meera` (mentee with a profile), `rohan` (the live tests' sender: a profile, no pairings, no phone), `kiran` (no mentee profile; the become-a-mentor persona), `tanvi/arjun/isha/vikram/sana/rahul`. Bharat and Pooja get rows that carry the `dsgn-mentoring-` prefix.

Live tests undo what the API allows: a request is withdrawn, a booked call cancelled, a programme application withdrawn, a seat given up, a saved mentor un-saved, Rohan's phone cleared. What the API cannot undo stays on fixture accounts and `--remove` sweeps it: an answered request, an ended-early pairing (created fresh for each test that needs one: Rohan asks Neha, Neha accepts), a timeline note, a review, a concern, a group-session rating (Meera, once), uploaded guide downloads (none are written). The seeded rows other screens read (Bharat's pairings, purchases, terms) are never changed.

## Clock and mentoring-wide helpers

`mentoringNow` (`mentoring_clock.dart`) is the module's clock: everything dated reads it, and goldens and tests pin it. `mentoring_format.dart` (₹ in Indian grouping, dates, `plainText` for the API's sanitised HTML, `linkProblem` for the API's link rule, `sessionsLeft`), `widgets/kit.dart` (the module's own type and widgets: it does not import the Mentor Profile's styles, which are being audited).

## Handoffs kept

| Handoff | Why |
| --- | --- |
| PayU's payment page (`/mentorship/my?tab=purchases&purchase=<id>`, `/mentorship/groups/<id>`, `/mentorship/my?tab=purchases`) | real money; the gateway's return leg is the website's. The quote is shown in the app first |
| `/mentorship/certificates/<number>` | the public check of a certificate by its number; the certificate itself is drawn in the app (a PDF/print is the website's) |
| `/mentorship/become-a-mentor` (only when `onBecomeMentor` is not wired) | the in-app flow is `BecomeMentorScreen`; the lead wires it |
| `/notifications`, `/messaging?c=` (only when the callbacks are not wired) | other builders' screens |

## Left

* The seed has no programme term waiting on payment (a programme's payment sheet is proved with fixtures only): the two programme terms every mentee gets are `PENDING_MENTOR`, and changing one would disturb the mentor desk's tests that answer them.
* The website's reschedule of a purchase takes the buyer's note only up to 300 characters: validated; the mentor's side of a purchase is the mentor desk.
* Pixel matching, goldens as assertions and tablet layouts: postponed by instruction.

## 7 Nov 2026

* **Withdraw asks first** (`withdraw-confirm`) on a requested or accepted purchase.
* Report a problem reads "ICR reviews your report and asks the mentor to respond." — no first name (owner: "where is this text coming that Rashmmi will look into issue?").
* **A mentor who bought a session is a mentee too** (`hasPurchases`): the purchases load with the first screenful, the Purchases tab shows for them, and what waits on them (a time to accept, a payment, a move, a review) is listed under **Needs you** on the overview — a mentor could not find the time set for the session he had bought.

## 9 Nov 2026

* **The Purchases tab is always there** (`_visible`: `MyTab.purchases => true`). Before, it showed only for a mentee or someone with purchases, so a member sent to it by a notification saw it vanish on their next visit.
* **No page title inside a tab**: see `docs/screens/learning_exam.md` → 9 Nov 2026; the rule is the workspace's, and holds here too.

* **Bug sheet #18:** a programme in `OPEN` whose applications closed reads **Applications closed** (`statusLabel` follows `open`), where the badge said "Applications open" over "Applications closed 1 Oct".
* **Bug sheet #12, #28, #31–#33, #38** were done on 3–8 Nov: hairline cards instead of boxes, no RFQ pill in mentoring threads, Withdraw asks first, the session texts, the Purchases tab for a mentor who bought a session.

## 13 Nov 2026: copy refined to the client's standard

The client asked for the on-screen text to be refined "crisp, for global standard", in the style of the wording they marked up for sign-in and Settings. Wording only: no layout, colour or behaviour changed. Names of things a person taps or reads as a label are in Title Case; sentences are in sentence case with a full stop; no dash is used as punctuation; "pick" and "tick" read "select", "is told" reads "is notified", "show up / land here" reads "will appear here", and a load that fails reads "Unable to Load …". The title of an empty state or an error block is a heading (Title Case, no full stop: "No Purchases Yet", "Unable to Load Mentors"); the line under it is a sentence. The retry button reads **Try Again**.

* "Needs you" reads **Action Needed** everywhere (the overview, a pairing, Purchases, and the overline on the attention card), which is the name the overview already used for the group on Engagements.
* Form labels that were questions are now names: "How often?" → "Meeting Frequency", "Where are you in your career?" → "Career Stage", "What is it about?" → "Concern Type", "When?" → "Date and Time".
* Left as they are: the report sentence "ICR reviews your report and asks the mentor to respond." (owner, 7 Nov), the reason sent to the API when a mentee withdraws a session request ("Withdrawn by the mentee."), example hints that show what to type ("Lead a site audit on my own", "Weekday evenings after 7 pm"), the tab names (single words), "FROM ICR", and counts and date lines ("3 sessions held · 2 hr in all").

| Old | New |
| --- | --- |
| {…} a seat | {…} per seat |
| Couldn't load the sessions | Unable to Load Sessions |
| No sessions match | No Matching Sessions |
| Reserve a seat at an open session and it shows up here. | Reserve a seat at an open session and it will appear here. |
| Try another filter, or look again later: hosts add sessions all the time. | Try another filter, or check again later. Hosts add sessions regularly. |
| Load more sessions | View More |
| Couldn't load this session | Unable to Load This Session |
| The days | Session Days |
| Who is going ( | Attendees ( |
| Sent to ICR. Someone will look into it and reply to you. | Sent to ICR. The team will review it and reply to you. |
| Join the session | Join Session |
| You are on the waitlist. You get a seat if one frees up, and the host tells you. | You are on the waitlist. If a seat becomes available, you get it and the host notifies you. |
| Leave the waitlist | Leave Waitlist |
| It is full, but you can join the waitlist. | This session is full. You can join the waitlist. |
| A free seat. Tell the host what you want out of it. | This seat is free. Tell the host what you want from the session. |
| A question for the host (optional) | Question for the Host (Optional) |
| Join the waitlist | Join Waitlist |
| How was it? Your rating helps others choose. | Your rating helps others choose. |
| Hide my name on the rating | Hide My Name |
| What you want out of it | What you want from the session |
| You pay on ICR's secure PayU page, here in the app. | You pay on ICR's secure PayU page in the app. |
| Tell ICR what happened: at least 10 characters. | Describe what happened in at least 10 characters. |
| Goes to ICR's safeguarding team, not to the host. | This goes to ICR's safeguarding team, not to the host. |
| What is it about? | Concern Type |
| This is urgent | Mark as Urgent |
| Couldn't open the conversation. Try again. | Unable to open the conversation. Try again. |
| Awaiting the mentor | Awaiting Mentor |
| The other person has gone quiet. | The other person has stopped responding. |
| Contact outside what you agreed, or asks that made you uneasy. | Contact beyond what you agreed, or requests that made you uncomfortable. |
| ICR is looking into it | Under Review |
| Acted on | Action Taken |
| Couldn't load your mentoring | Unable to Load Your Mentoring |
| No sessions yet. Book your first session | No sessions yet. Book your first session. |
| Needs you | Action Needed |
| {mentor} set a time for {…}: accept it, or ask another | {mentor} set a time for {…}. Accept it or ask for another. |
| No agenda yet — add one so your mentor can prepare | No agenda yet. Add one so your mentor can prepare. |
| Your objective, in your own words | Your Objective |
| Phone number | Mobile Number |
| Every signal mentors match on is filled in. | All mentor matching criteria are complete. |
| See purchases | View Purchases |
| See all saved | View All Saved |
| Requests asked of you — to mentor someone, for a session or for a programme — are on Engagements, | Requests to mentor someone, for a session or for a programme are on Engagements, |
| — {about} | · {about} |
| Declined. {…} has been told. | Declined. {…} has been notified. |
| Asked of you | Requests Received |
| When a member asks you to mentor them, it lands here. | When a member asks you to mentor them, the request will appear here. |
| Sent by you | Requests Sent |
| You have not asked anyone yet | No Requests Sent Yet |
| Couldn't load your requests | Unable to Load Your Requests |
| Could not refresh this month: | Unable to refresh this month: |
| Nothing on this day. | No events on this day. |
| Couldn't load your calendar | Unable to Load Your Calendar |
| No goals yet. Open a mentorship and add one: a goal is what the two of you are working towards. | No goals yet. Open a mentorship and add one. A goal is what you both work towards. |
| Couldn't load your goals | Unable to Load Your Goals |
| Tell mentors what you want out of mentoring. A request needs your career stage first, and a few | Tell mentors what you want from mentoring. A request needs your career stage first. A few |
| lines about the next step you want to take help it get answered. | lines about your next step help it get answered. |
| Set it up | Set Up |
| Nothing saved yet | No Saved Mentors Yet |
| Save a mentor from their profile to keep a shortlist before you ask anyone. Only you see it. | Save a mentor from their profile to build a shortlist before you send a request. Only you can see it. |
| saved. Only you see this list. | saved. Only you can see this list. |
| Couldn't load your saved mentors | Unable to Load Your Saved Mentors |
| Couldn't load your certificates | Unable to Load Your Certificates |
| You have not raised a concern. You can from any mentorship: it goes to ICR, not to the other person. | You have not raised a concern. You can raise one from any mentorship. It goes to ICR, not to the other person. |
| Couldn't load your reports | Unable to Load Your Reports |
| Pick a time first. | Select a time first. |
| Pick a time in the future. | Select a time in the future. |
| Ask for a time | Request a Time |
| is told, and the session is booked at the time you pick. | is notified, and the session is booked at the time you select. |
| The other person is told. It stays booked at the new time. | The other person is notified. The session stays booked at the new time. |
| It goes straight on both calendars. | It is added to both calendars immediately. |
| Which session of the programme? | Programme Session |
| Length | Duration |
| How | Meeting Mode |
| When? / Free times in your/their hours | Date and Time / Free Times in Your/Their Hours |
| No open times in the next two weeks; pick a day and time. | No open times in the next two weeks. Select a day and time. |
| On your phone's clock. The API refuses a time outside the mentor's hours or on top of another session. | Times are shown in your phone's time zone. A time outside the mentor's hours or overlapping another session is not accepted. |
| Pick a day and time | Select a Day and Time |
| Enter the minutes it ran: {minSessionMinutes} to {maxSessionMinutes}. | Enter the minutes it ran, from {minSessionMinutes} to {maxSessionMinutes}. |
| Mark the session held | Mark Session as Held |
| This is what gets counted: {…} was booked. | This duration is counted. {…} was booked. |
| Mark held | Mark as Held |
| Minutes it actually ran | Actual Minutes |
| A note for the timeline (optional) | Timeline Note (Optional) |
| Summaries are not switched on here yet. | Summaries are not available yet. |
| Either of you can write these up. They are private to the two of you. | Either of you can write these notes. They are private to you both. |
| Summarise these notes | Summarise Notes |
| Save your changes first: a summary is made from the saved notes. | Save your changes first. A summary is made from the saved notes. |
| Asked for only when you press it: the notes go to a model to be summarised. | Runs only when you select it. The notes are sent to an AI model to be summarised. |
| is told when it changes. | is notified when it changes. |
| Name the goal: at least 3 characters. | Enter a goal of at least 3 characters. |
| Something the two of you agree to work towards. Both of you can update it. | A goal you both agree to work towards. Either of you can update it. |
| Detail (optional) | Details (Optional) |
| What done looks like | What success looks like |
| Pick a date | Select a Date |
| Name the task: at least 2 characters. | Enter a task of at least 2 characters. |
| Due (optional) | Due Date (Optional) |
| How far along is it? 100% marks it achieved. | Set the progress. 100% marks the goal as achieved. |
| Write the note first. | Enter a note first. |
| A line on the timeline: what happened, what is next. | A timeline entry. Describe what happened and what is next. |
| Private: only you can see it | Private. Only you can see it. |
| That file is over 10 MB. | The file is larger than 10 MB. |
| Give it a title: at least 2 characters. | Enter a title of at least 2 characters. |
| A link or a file | Link or File |
| What it is | Resource Type |
| Why it is worth opening (optional) | Why It Is Useful (Optional) |
| Goes to ICR's safeguarding team, not to the other person. | This goes to ICR's safeguarding team, not to the other person. |
| Give it a subject: at least 5 characters. | Enter a subject of at least 5 characters. |
| Tell us what went wrong: at least 10 characters. | Describe what went wrong in at least 10 characters. |
| Couldn't load this mentorship | Unable to Load This Mentorship |
| How often you meet | Meeting Frequency |
| Rhythm changed. | Meeting frequency updated. |
| A concern is private to ICR: {other} is not told and nothing is shown to them. | A concern is private to ICR. {other} is not notified and nothing is shown to them. |
| It closes the pairing for both of you and cancels anything still booked. | This closes the mentorship for you both and cancels any booked sessions. |
| is told, and you can both leave a review. | is notified, and you can both leave a review. |
| Both of you see the reason. Anything still booked is cancelled. | You both see the reason. Any booked sessions are cancelled. |
| Our schedules no longer line up | Our schedules no longer match |
| Nothing booked. Book a time from your hours. | No sessions booked. Book a time from your hours. |
| Nothing booked yet. Ask for a time; your mentor confirms it. | No sessions booked yet. Request a time and your mentor confirms it. |
| No sessions ahead. | No upcoming sessions. |
| Needs you: a session to close | Action needed: close a session |
| Waiting on {…} to confirm | Waiting for {…} to confirm |
| Needs you: a time to answer | Action needed: respond to a time |
| Waiting on {…} | Waiting for {…} |
| Moved. {…} has been told. | Moved. {…} has been notified. |
| Booked. {…} has been told. | Booked. {…} has been notified. |
| Asked. Your mentor confirms the time. | Request sent. Your mentor confirms the time. |
| confirms a session once it has happened. If it did not, move it to a new time. | confirms a session after it takes place. If it did not take place, move it to a new time. |
| is told, with your reason. | is notified, with your reason. |
| The request is taken back, and the mentor is told. | The request is withdrawn, and the mentor is notified. |
| The programme | Programme |
| A cancelled session gives its place back; a no-show does not. | A cancelled session is returned to your allowance. A no-show is not. |
| It will not renew: it ends at the close of this term. | It will not renew. It ends at the close of this term. |
| No goals yet. A goal is what the two of you are working towards. | No goals yet. A goal is what you both work towards. |
| Nothing on the list. Agree the next steps after a session. | No tasks yet. Agree the next steps after a session. |
| Nothing shared yet. Links and files you share show up for both of you. | Nothing shared yet. Links and files you share are visible to you both. |
| Nothing recorded yet. Notes you add, and what happens, show up here. | Nothing recorded yet. Notes you add and mentorship events will appear here. |
| All {…} entries | View All {…} Entries |
| This mentorship is complete. How did it go? Your rating helps other members choose. | This mentorship is complete. Your rating helps other members choose. |
| Couldn't load the programmes | Unable to Load Programmes |
| No programmes here | No Programmes Found |
| Cohort programmes open for applications from time to time. Look again soon. | Cohort programmes open for applications periodically. Check again soon. |
| Couldn't load this programme | Unable to Load This Programme |
| The detail | Details |
| Your place in the programme is given up, and the mentor is told. | Your place in the programme is released, and the mentor is notified. |
| Apply on the other side | Apply in the Other Role |
| Which side are you applying on? | Applying As |
| The {…} side is full. | All {…} places are taken. |
| What you want out of it | What you want from the programme |
| Tell us what you are after | Add My Mentoring Goals |
| ; you pay {…}. | . You pay {…}. |
| The payment didn't go through. Nothing was charged. | The payment failed. Nothing was charged. |
| The payment wasn't completed. If you did pay, it shows under My mentoring within a minute. | The payment was not completed. If you paid, it will appear under My Mentoring within a minute. |
| It is booked on both calendars at once. | It is booked on both calendars immediately. |
| It is free: nothing to pay. | It is free. There is nothing to pay. |
| after, to confirm it. | afterwards to confirm it. |
| Start it | Start |
| Say which times would, and {name} sets another. | Enter the times that suit you, and {name} sets another. |
| Which times would work for you? | Times That Suit You |
| The other person is told, with your reason. Whether you are refunded follows ICR's cancellation rules. | The other person is notified, with your reason. Refunds follow ICR's cancellation rules. |
| Hide my name on the review | Hide My Name |
| Pick a new time first. | Select a new time first. |
| A note (optional) | Note (Optional) |
| is told, with your reason if you give one. | is notified, with your reason if you give one. |
| A note back (optional) | Reply Note (Optional) |
| is told and the request is closed. You can ask again later. | is notified and the request is closed. You can ask again later. |
| Sessions, guides, programmes and plans you ask for or buy from a mentor show up here, with group sessions and cohorts. | Sessions, guides, programmes and plans you request or buy from a mentor will appear here, with group sessions and cohorts. |
| {mentor} can't take it | {mentor} is unable to take it |
| Withdraw the request | Withdraw Request |
| Ask another time | Ask for Another Time |
| Thanks. Your review is on | Thank you. Your review is on |
| Sent. ICR will look into it. | Sent. ICR will review it. |
| The plan is not taken up, and the mentor is told. | The plan request is withdrawn, and the mentor is notified. |
| A cohort programme | Cohort Programme |
| You are all caught up. | Nothing needs your attention. |
| NEEDS YOU | ACTION NEEDED |
| Lapses {…} if nobody answers | Expires {…} if not answered |
| Write at least {…} characters. | Enter at least {…} characters. |
| Choose a rating from one to five stars. | Select a rating from one to five stars. |
| Write at least {…} characters, or leave the comment empty. | Enter at least {…} characters, or leave the comment empty. |
| What was it like? (optional) | Comment (Optional) |
| When? / Free times | Date and Time / Free Times |
| No open times are listed for the next two weeks; pick a day and time. | No open times are listed for the next two weeks. Select a day and time. |
| On your phone's clock. | Times are shown in your phone's time zone. |
| Tell us where you are in your career first. | Select your career stage first. |
| Where are you in your career? | Career Stage |
| What do you want help with? | Mentoring Goals |
| That is the most you can pick ({_maxFocus}). | You have selected the maximum ({_maxFocus}). |
| Pick up to {_maxFocus}. | Select up to {_maxFocus}. |
| In your words (optional) | Your Objective (Optional) |
| How would you like to meet? | Meeting Mode |
| How often? | Meeting Frequency |
| Couldn't load this | Unable to Load This |
| s mentor and they are told. You can pause or end it later. | s mentor and they are notified. You can pause or end it later. |
| How often will you meet? | Meeting Frequency |
| Optional. It is a rhythm to aim for, not a rule. | Optional. This is a guide, not a rule. |
| They are told, with your note. A kind line helps: they may look for someone else. | They are notified, with your note. A kind note helps, as they may look for another mentor. |
| Couldn't load your purchases | Unable to Load Your Purchases |
| About {subject}. For conduct, use "Report a concern": that stays private. | About {subject}. For conduct issues, use "Report a Concern". It stays private. |
| Buttons, headings, tabs, chips, field labels and status names to Title Case: 215 strings | e.g. "Valid ICR mentoring certificate" → "Valid ICR Mentoring Certificate"; "Certificate not found" → "Certificate Not Found"; "This certificate is no longer valid" → "This Certificate Is No Longer Valid" |

## Mentor Engagements and Mentoring Sessions each show one side (16 Nov 2026)

Owner, on Mentor Engagements → Requests: "please check if we have wrongly mapped, are they my mentors or mentee and down search should not be search mentors". The people listed were right (mentees who asked this mentor: the card draws the request's mentee), but the page also showed the member's own requests to mentors, the plan's request count and Find a Mentor under them. The website splits My mentoring by side: Mentor Engagements is the mentor's (`work`: My Mentees, Upcoming, Past, Engagement Requests, Mentoring Goals), Mentoring Sessions the mentee's (`purchases`: My Mentors, …, the requests they sent).

`MentoringSide` (`my_mentoring_controller.dart`) is passed by the drawer's pages (`app_workspaces.dart`: Mentor Engagements → `mentor`, Mentoring Sessions → `mentee`) to `MyMentoringScreen.side` and on to `RequestsTab`. Mentor side: only **Requests from Mentees** ("No Requests Waiting · Members who ask you to mentor them appear here."); a member who mentors no one is never left with an empty page (they see their own requests). Mentee side: only **My Requests to Mentors**, the plan's count and Find a Mentor. Opened on its own (no side), both show under those headings. A request card now says whose it is: "Mentee · Mid Career · Asked you on 7 Oct" for one received, "<mentor's headline> · You asked on 7 Oct" for one sent. Tests: `test/mentoring_tabs_test.dart` ("Mentor Engagements shows only who asks the mentor…").

## My mentoring is two screens, one per side (8 Dec 2026)

The owner's decisions of 7 Dec 2026 (`docs/mentoring/MENTORING_SIDES.md`, decisions 1 to 4, and §6.8) replace My mentoring (`MyMentoringScreen`, `openMyMentoring`, `mentoring_overview.dart`, `purchases_tab.dart`, all deleted) with **My Mentor Engagements** (the mentor's side: `mentorship_my/mentor_side/`, `openMentorEngagements(context, tab:, focusId:)`, the website's `/mentorship/my?tab=work`; Mentees, Upcoming, Past, Requests, Goals) and **My Mentoring Sessions** (the mentee's: `mentorship_my/mentee_side/`, `openMenteeSessions(context, tab:, focusPurchaseId:)`, `/mentorship/my?tab=purchases`; Mentors, Upcoming, Past, Requests, Goals), which share the sessions list, the calendar (`openMentoringCalendar(context, side:)`) and the ⋯ pages (`openSavedMentorsPage`, `openCertificatesPage`, `openReportsPage`) in `mentorship_my/sessions/`. `my_mentoring_tabs.dart` keeps `respondToRequest`, `SavedTab`, `CertificatesTab`, `showCertificateSheet` and `ReportsTab`; `MyMentoringController`, `PurchasesBook` and `purchases_flows.dart` stay for the screens that still use them. Every address the old screen answered still opens, on the side and tab it means (`myMentoringPlace` / `mentorDeskPlace` in `lib/app_site_pages.dart`, the table of §6.3); `/mentorship/my` with no side opens My Mentor Engagements for a member who acts as a mentor and My Mentoring Sessions for anyone else, and the `MentoringSide` the drawer passed on 16 Nov is no longer needed (each side is its own screen). The old screen's tests went with it (`test/mentoring_tabs_test.dart`, `test/mentoring_purchases_test.dart`, `test/golden/mentoring_golden_test.dart`, `pumpMyMentoring`); the sides are proved by `test/mentor_engagements_test.dart`, `test/mentee_sessions_test.dart`, their `_actions_` tests and goldens, and the wiring by `test/mentoring_wiring_test.dart`. The entry points and the tests table at the top of this page describe the screen as it was before.

Integration, 8 Dec 2026 (the same work): the intent sheet's "Your Objective (Optional)" reads **"My Objective (Optional)"** (the owner's "My", as design 11 writes it); **Target Certification** is chosen from ICR's 25 certifications, as on the website's goals form (`icrCertifications` in `mentoring_models.dart`, "CFMP · Certified Facility Management Professional"; None clears it; a value the list does not hold, set before the list, is shown and kept as it is) and is sent with every save of `PUT /mentorship/mentees/me`, so a save that never touched it keeps the one set on the website; and a missing line of My Matching Profile opens the sheet scrolled to its field (`showIntentSheet(focus:)`, `IntentField`). Saathi's "Mentor Dashboard" and "My Offerings" chips are offered to a listed or paused mentor only (`assistantContextFor`, `listedMentor`). Tests: `test/mentee_sessions_actions_test.dart` (goals and the intent), `test/mentoring_wiring_test.dart` (Saathi).

## 9 Dec 2026: the device check's fixes on both sides

The emulator check of 8 Dec (Pooja, Meera and Bhavna) found these on the two sides; each is fixed, with a test that failed first (`docs/mentoring/MENTORING_SIDES.md` §10, the "Device check" notes on look and words and on bookings and money).

* **A paid call booked more than 60 days ahead.** The mentor's Upcoming lists it after the 60 days, under Later, with its ⋯ (Propose a New Time, Add or Change Meeting Link, Cancel Session) and its sheet (`bookedCallsFrom` in `sessions/session_items.dart`, `SessionsFeed.upcomingItems`), so the calendar's Open Booking finds and rings it. On the mentee's side it stays off Upcoming, as on the website's table, and its row under Mentors › Active now offers Ask to Move and Cancel Session in its sheet (`canAskToMove`, `canCancelCall` in `mentee_purchases.dart`). The next-session lines still look 60 days ahead (C16, the owner's call).
* **Payment words.** A call's last word comes from its sale only: Payment Due while owed, Free for a paid ₹0 sale, Paid for a paid one (and, to its mentor, for one a session credit paid), and nothing when the screen does not know the sale (`callPayment`; it used to guess "Paid"). Both sides now add the closed sales they have read to the session sources, so a held ₹0 call on Past reads Free.
* **Session credits.** To its mentor, a sale a session credit paid for shows its list price on Past Engagements and reads "Paid with a session credit · You earn ₹…" in its sheet; to its buyer it reads Free on the row and in the sheet (`sessions/purchase_money.dart`: `purchasePaid`, `paidWithCredit`, `creditedValuePaisa`; `purchasePrice`).
* **A call opened from the mentee's Past** offers what its purchase does: Leave a Review while it waits for one, Message, Report a Problem; read from the API when no list holds the sale (`MenteeActions.openItem`).
* **Look and words.** The title bar's ⋯ entries are 14 sp medium in ink, counts in grey (`side_frame.dart`). Past's "Past 60 Days" and "By Month" chips are 32 dp (`sessions_list.dart`). Every form sheet opened through `showFormSheet` stops under the status bar. A request the member sent shows the mentor's headline alone on the person line and "You asked on {day}" on a line of its own (`RequestCard`), so a long headline never hides the day. The empty Goals tab's Add Goal has the plus glyph on both sides (`EmptyNote.actionIcon`). Report a Problem gives the example "The file would not open" for a resource only.

Tests: `test/mentoring_bookings_money_test.dart` (bookings, payment words, credits, the Past sheet), `test/mentoring_sides_look_test.dart` (the look and words), and updates to `test/mentoring_session_items_test.dart`, `test/mentoring_sessions_feed_test.dart` and `test/mentee_sessions_test.dart`. Goldens regenerated: `mentoring_session_items.png`, `mentee_sessions_upcoming_menu.png`, `mentor_engagements_upcoming.png`, `mentee_sessions_requests.png`, `mentee_sessions_past.png`, `mentor_engagements_past.png`.

## 9 Dec 2026: after the review and the device re-check

The reviewers of those fixes and a second emulator walk raised 21 points (`device-fix-report.md` in the session's working folder, "After the review and device re-check"). These changed the two sides and Group Sessions; each has a test that failed first (`docs/mentoring/MENTORING_SIDES.md` §10, "Review and device re-check").

* **Session credits paid in part.** A credit takes at most ₹1,500 off what the buyer pays, and the mentor still earns a full-price sale's share. Such a sale now counts as a credit sale on the mentor's side: Past Engagements shows its list price, and its sheet reads "Paid ₹500 and a session credit · You earn ₹1,600" (`paidWithCredit` in `sessions/purchase_money.dart`).
* **Requests rows.** The mentor's rows for a booked call (asked to move, another time offered, ended) word a credit sale by its list price ("₹500 Paid", or "Paid" when the sale carries none), never "₹0 Paid" (`soldPriceWords`).
* **A call held before it was paid** offers only Pay ₹X, on the row and in its sheet. Cancel shows only while the booking is still scheduled, as on the website, since the API refuses to cancel a held call (`MenteePurchaseRow`).
* **Menus.** A session row's ⋯ entries are in the title bar's menu type, 14 sp medium in ink, a danger entry in red (`MentoringText.menuEntry`, `SessionMenuButton`), so one screen no longer shows two menu sizes.
* **Sheets.** The purchase sheet, Add Goal's Choose a Mentee or Choose a Mentor sheet, the calendar's entry sheet, the certificate sheet and the certificate check stop under the status bar (`useSafeArea`), as the form sheets already did.
* **Add a Goal** opened from a side's Goals tab names the other person, and its example is in no one's voice, since either side may add the goal.
* **Group Sessions** with no search or filter on and nothing open reads the website's words. "No Matching Sessions" stays for a search or filter that finds nothing, and "No Seats Held" for a member's own seats.

| Old | New |
| --- | --- |
| Lead a site audit on my own | Lead a site audit end to end (the website's: "Lead a full RFQ cycle end to end") |
| A goal you both agree to work towards. Either of you can update it. (from a side's Goals tab) | A goal you and {first name} agree to work towards. Either of you can update it. (a pairing's own Goals keep the old line) |
| No Matching Sessions (no search or filter on) | Nothing Scheduled Right Now |
| Try another filter, or check again later. Hosts add sessions regularly. (no search or filter on) | Mentors announce group sessions as they schedule them. Check back later, or ask a mentor directly. |
| ₹0 Paid (a credit sale, on the mentor's Requests) | ₹500 Paid (its list price) |
| Paid ₹500 · You earn ₹1,600 (a sale a credit paid in part) | Paid ₹500 and a session credit · You earn ₹1,600 |

Left for the owner: the switch row of My Listing when its sentence takes two lines (about 28 dp under the title, against about 34 dp for one line; design 15's own tile centres it the same way), a 48 dp tap target for Past's 32 dp chips, Ask to Move on a booked call whose payment is due (the website offers it; the app's contract does not), a closed sale's payment word on the mentor's Upcoming before Past is first opened (left out, never guessed), the two sides' Upcoming tabs, and the "Unable to Load Your …" titles, which the approved words per screen prescribe.

Tests: `test/mentor_asks_test.dart`, `test/mentoring_bookings_money_test.dart`, `test/mentoring_sides_look_test.dart` and `test/mentoring_side_kit_test.dart` (the tests named "review …"). No golden moved.

## 9 Dec 2026: "My" on every mentoring screen (owner)

The owner's answer to the review's C5: the member's own things say "My", the load errors included, which the approved words per screen had kept as "Unable to Load Your …". Only Title Case words changed; a sentence that speaks to the member keeps its "Your" ("Your seat is booked.", "Your rating helps others choose.").

| Was | Now |
| --- | --- |
| Unable to Load Your Mentoring / Requests / Goals / Past Purchases (My Mentoring Sessions) | Unable to Load My Mentoring / Requests / Goals / Past Purchases |
| Unable to Load Your Requests / Mentees / Goals / Past Engagements (My Mentor Engagements) | Unable to Load My Requests / Mentees / Goals / Past Engagements |
| Unable to Load Your Calendar / Saved Mentors / Certificates / Reports | Unable to Load My Calendar / Saved Mentors / Certificates / Reports |
| Your Mentee / Your Mentor (a pairing's title) | My Mentee / My Mentor |
| Your Plan, Your Review, Your Certificate (a pairing) | My Plan, My Review, My Certificate |
| Rate Your Mentorship with {name} | Rate My Mentorship with {name} |
| Your Rating (a group session, and the review sheet) | My Rating |
| Free Times in Your Hours (a mentor booking a time) | Free Times in My Hours |
| Your Seat, Reserve Your Seat (a group session) | My Seat, Reserve My Seat |
| Your Place (a programme) | My Place |
| Pay for Your Session / Programme / Plan | Pay for My Session / Programme / Plan |

Kept at first as the confirmed design draws them, since they say what waits on the member rather than name a thing of theirs: the pill "Awaiting Your Reply" (PNG 04 and 08) and the empty Requests' "Nothing Needs Your Attention" (both say "My" since the afternoon: the last section). This settles the "Unable to Load Your …" titles left for the owner above. Tests: the files that asserted the old words, and "review C5…" in `test/mentoring_sides_look_test.dart`, which reads every mentoring folder for a Title Case "Your". No golden of these screens moves: none draws a load error, these sheets or these headings.

## 9 Dec 2026: the owner's choices on both sides

The owner took the recommended answer to each point left for the owner above (`device-fix-report.md`, "The owner's six choices (9 Dec, afternoon)"; `docs/mentoring/MENTORING_SIDES.md` §10). Besides "My" (the section above) and My Listing (`become_mentor.md`):

* **Calls booked far ahead are under Later on both sides.** The mentee's Upcoming now lists the 1:1 calls booked beyond the 60 days after them, under Later, with their buttons and ⋯, as the mentor's Upcoming already did (`SessionsFeed.upcomingItems`, `bookedCallsFrom`). Such a call keeps its row under Mentors too. The empty state shows only when Upcoming lists nothing at all.
* **Open Booking placed a mentee's call as the mentor's side does** (`MenteeSessionsController.callTab`). A call waiting on the member (its payment, or the mentor's move) rang its row under Mentors › Action Needed, where it is answered. Any other call rang its row on Upcoming, near or far ahead. A paid call inside the 60 days used to ring under Mentors › Active. The afternoon's review took this back (the last section).
* **Ask to Move on a call still to pay for.** A booked call whose payment is due offers Ask to Move in its ⋯ on Upcoming, and in its sheet under Mentors between Pay ₹X and Cancel. The row itself stays [Pay ₹X] [Cancel]. The website's card offers it, and the API's `proposeReschedule` takes a move on any scheduled booking, paid or not. The API refuses a move once the call has started, while a report or the other side's move is open, and after two moves; the app leaves the last to the API's answer, as the website does.
* **The mentor's closed sales are read at the start.** My Mentor Engagements reads the first page of closed sales when it opens and after every action, so a call held earlier today shows its payment word on Upcoming at once, before Past is opened.
* **Past's chips stay 32 dp**, as design 05 draws them.

Kept then: the pill "Awaiting Your Reply" and the empty Requests' "Nothing Needs Your Attention" (the section above; changed in the next section). Tests: `test/mentoring_bookings_money_test.dart` (the groups "far-calls-alike", "ask-to-move-due" and "closed-sales-at-start"), with the changed expectations in `test/mentee_sessions_test.dart`, `test/mentor_engagements_test.dart` and `test/mentor_engagements_actions_test.dart`. No golden of these screens moved: their worlds hold no call beyond the 60 days and no sale closed today.

## 9 Dec 2026, afternoon: after the review and the device check

A reviewer and an emulator check of the owner's choices raised 18 points (`device-fix-report.md`, "After the afternoon's review and device check"; `docs/mentoring/MENTORING_SIDES.md` §10). On these screens:

| Was | Now |
| --- | --- |
| Awaiting Your Reply (the pill, both sides' Upcoming) | Awaiting My Reply |
| Nothing Needs Your Attention (the mentor's empty Requests) | Nothing Needs My Attention |
| A goal is set with a mentee on the mentorship page, and its progress will appear here. (the mentor's empty Goals, above its Add Goal) | Add one with a mentee, and its progress will appear here. |
| Open a mentorship and add one. A goal is what you both work towards. (the mentee's empty Goals, above its Add Goal) | Add one with a mentor. A goal is what you both work towards. |

The owner's "My" made no exception, so the two phrases kept above changed too, and the test that reads every mentoring folder for a Title Case "Your" now has none. The old Goals sentences stay where there is no one to add a goal with, and no Add Goal under them.

* **Open Booking on the mentee's side places a call as a notice does again.** The calendar's Open Booking rings the call's purchase on the tab that lists it (`tabListing`): a booked call under Mentors, near or far ahead. The website's calendar and its notices both open the purchase. Ringing its Upcoming row (the section above) hid a problem report's line and Withdraw Report, which only the purchase's row shows, and left the calendar and the notices landing on different tabs. Upcoming still lists the call, far ones under Later.
* **A move the mentor asked for comes first on Upcoming**, even while the call's payment is due: the row under "Awaiting My Reply" reads [Review the Move] [Message], not [Pay ₹X] [Message]. Review the Move opens the call's purchase under Mentors, whose row holds Accept New Time and Keep the Booked Time, and while the call is still to pay for, Pay ₹X and Cancel.
* **A pull on Upcoming reads the closed sales too**, on both sides: a call whose sale the other side closed after the screen opened shows its payment word on the pull.
* **Group Sessions' filter chips run from one edge of the phone to the other**, with the page's 16 dp inside the row, as Find Mentors' do: a chip that does not fit ("Seats Available" on a narrow phone) is cut at the phone's edge, never at the page's margin.

Tests: `test/mentoring_bookings_money_test.dart` ("far-calls-alike", "review-move-due", "pull-closed"), `test/mentoring_sides_look_test.dart` (the C5 guard, Group Sessions' filter chips), `test/mentee_sessions_test.dart` and `test/mentor_engagements_test.dart` (Goals), with the words in `test/mentoring_session_items_test.dart`. Goldens regenerated: `mentoring_session_items.png`, `mentee_sessions_upcoming_menu.png` and `mentor_engagements_upcoming.png`, each by the pill's words alone.

## 10 Dec 2026: My Mentoring is one page with the website's tabs (owner)

The owner asked for the website's `/mentorship/my` as it is: a header card, one row of tabs, and the open tab under them (`docs/mentoring/MENTORING_SIDES.md` §10, "10 Dec 2026"). The two screens of 8 Dec are now two tabs of **My Mentoring** (`lib/features/mentorship_my/hub/`, `MyMentoringPage`), unchanged inside, and the Mentor Dashboard screen is gone.

| Was | Now |
| --- | --- |
| My Mentor Engagements, a screen of its own | My Mentoring's Mentor Engagements tab (`openMentorEngagements` opens the page there), with a count of what waits on the mentor |
| My Mentoring Sessions, a screen of its own | its Mentoring Sessions tab (`openMenteeSessions`), with the website's count of requests awaiting a reply |
| The calendar icon on each side's title bar | the Calendar tab, for the sides the member holds (the All · Mentor · Mentee chips only for a member on both, as the website's `showRole`); Open Booking switches to the side's tab, the record ringed |
| Saved Mentors and Reports in the ⋯ | the Saved Mentors and Reports tabs (Reports once a concern was raised) |
| Certificates in the ⋯ | still the ⋯ (the website has no tab for them) |
| The Mentor Dashboard's Overview, Offerings, Earnings, Settings, Availability, Reviews | the Overview tab (the website's, `MentoringOverviewTab`; the reviews open from its See My Reviews), the Offerings and Earnings tabs, and the Settings tab (the website's, `MentorSettingsTab`, whose Weekly Availability replaces Availability) |
| — | Cohorts, while the member runs a programme cohort |

Each side's tabs show only while the member holds that side, as on the website, and a tab never leaves the row while the page is open. A side comes back on the sub-tab it was left on. The header card shows a chip for each side ("Open to New Mentees", "Mentee · 1 Mentor") and two buttons by the sides held (Find a Mentor, Edit Mentor Profile, Manage Availability, Edit Goals); since 15 Dec 2026 nothing else is written under the name, and the buttons sit beside the photo (the owner's call, "15 Dec 2026: My Mentoring's header" below). Every address and notice of the sections above still lands, now on the page: `/mentorship/my?tab=…&sub=…` and the website's aliases through `mentoringPlaceOf`, `/mentorship/mentor?tab=…` through `deskPlaceOf` (`hub_model.dart`); `myMentoringPlace` and `mentorDeskPlace` of 8 Dec are gone. Tests: `test/my_mentoring_page_test.dart`, `test/mentoring_hub_model_test.dart`, `test/mentoring_wiring_test.dart`.

**The Overview and Settings tabs** are the website's, mounted in the page. The Overview (`MentoringOverviewTab`, `hub/overview_tab.dart`) draws Mentorship Overview, Needs You and Up Next, then each side's cards. What another tab lists opens that tab of the page on the record: a mentee's Answer, Pay Now, Review the Time and a paid call's Details open Mentoring Sessions on the purchase, ringed, where they used to push a second My Mentoring over the first; Find Another and Browse Mentors open Find Mentors over the page, and Back comes back to it. The page keeps the Overview between visits and reads it again only after a minute; it is drawn once the member's sides are known, so a mentor never sees both sides' cards for a moment; a dashboard that cannot be read leaves "Unable to load your figures and listing." with Try Again at its head and the rest of the tab; and Up Next's day reads "In 3 days" (a detail line). Settings (`MentorSettingsTab`, `hub/settings_tab.dart`) tells the page of every change, so the header card's chip follows, and Manage Availability pressed while it is open scrolls to the week on the same form, keeping what was typed. Offerings opens on the section a link names (`group`, `resources`, `plans`). Tests: `test/my_mentoring_page_test.dart` (the two tabs as mounted), `test/mentoring_overview_tab_test.dart`, `test/overview_model_test.dart`, `test/mentoring_overview_cards_test.dart`, `test/mentor_settings_tab_test.dart` and `test/offerings_panel_section_test.dart`. Goldens regenerated on the evening of 10 Dec, each looked at first: `mentor_engagements_*.png` and `mentee_sessions_*.png` (both now draw the page on that tab, the header card and the tab row over the side), `profile_menu_mentorship.png`, `mentoring_overview_{mentor,mentee,both}.png` and `mentor_settings_*.png`; new `my_mentoring_overview.png`; `mentor_dashboard_overview.png` removed (no test draws it).

**Fix round 3 (10 Dec 2026, evening): the review's and the device check's points** (`docs/mentoring/MENTORING_SIDES.md` §10 has them all):

| Was | Now |
| --- | --- |
| Find a Mentor (header, Mentors, Requests, Saved Mentors, a row's Find Similar Mentors) closed My Mentoring when it was opened from the profile menu, a notice or search | it opens Find Mentors over the page; `openMyMentoring` carries the Mentorship tab's controller and the links into the page (SH-1, LB-1) |
| Back from Edit Mentor Profile or Create My Mentor Profile, the page showed what it read before | the page reads the summary, the dashboard and the row again, so a new headline, a hidden listing or a submitted profile shows at once (SH-2; since 15 Dec 2026 the header shows no headline, only the chip's state) |
| What Is Involved opened the same profile form as Create My Mentor Profile | it opens the page about mentoring (`/become-a-mentor`): the website's in the in-app web view (SH-7), the app's own since 11 Dec 2026 (P01) |
| A mentor mentored by nobody saw Find a Mentor in the header for a moment | the header reads the mentor's side only until the reads answer (SH-5) |
| The Overview's Open to New Mentees switch left the header saying "Open to New Mentees" | the header follows at once: the Overview and Settings use the page's own dashboard (SH-3, W1) |
| Open Offerings on an empty Mentees list pushed a second My Mentoring | it switches this page to Offerings (LB-2) |
| The page did not say which tab was open | Android brings the member back on the tab and sub-tab they left (LB-4) |
| `/mentorship/certificates` had no screen, so Saathi dropped its Certificates link | it opens the Certificates page (LB-5) |
| Saved Mentors flashed "No Saved Mentors Yet" before its list | a spinner first (LB-7) |
| "Held 19 Oct", the day the call was marked held | "Held 17 Oct", the day of the call (DC1-1) |
| Past Purchases listed plan and programme terms cancelled before payment | only the website's ended terms (completed, expired, refund due, refunded, declined) (DC1-2) |
| The mentor's headline under their name on Mentors and the Overview's My Mentors | their title at their company, else the company, else the headline (DC1-6) |
| Mentees showed nothing of a mentor's ended plans | a "Past Plans (n)" fold with Message, Open and ⋯ Refund This Term (DC1-3) |
| Offerings: single sessions first, no headings; the pills scrolled away | "Programmes · n" then "Single Sessions · n"; the pills stay pinned (DC1-5, DC1-7) |
| Earnings: the figures first, "Awaiting Payout", "₹-,500" for a refund, a second "Earnings" heading | Statement first, "Awaiting Settlement" and "Settled to You", "Refund reversal" and "−₹500" in red, How Settlement Works (RL-1, RL-4, RL-5, DC1-8) |
| The Overview's and Settings' 100% cards ("Your profile is complete.") | not drawn once nothing is left to do (RL-2, the owner's rule of 14 Nov) |
| My Plans: "with {name} · use by …" | "With {name} · use by …" (RL-7) |
| A cohort the member runs read "Open", beside the "Open" button of a place | "Applications Open", or "Applications Closed" once its closing day has passed (RL-6) |

Left for the owner, with the reasons in the round's report: the Cohorts organiser screens (built, `lib/features/mentorship_my/cohorts/`, not yet wired to Open a Cohort and Manage, which still open the website's pages in the web view; LB-6), Export CSV on Earnings, the website's "Past plans 0" and "Show N more programmes". Tests: `test/f3_*_test.dart`, `test/s3_rl6_cohort_status_test.dart`, and the page, wiring and side tests named above.

**Fix round 4 (11 Dec 2026): the second device check and the tests review** (`docs/mentoring/MENTORING_SIDES.md` §10 has them all):

| Was | Now |
| --- | --- |
| Open a Cohort and Manage opened the website's organiser pages in the web view | the app's own organiser screens, and the Cohorts list is read again on return (LB-6, wired late on 10 Dec) |
| Profile Completeness listed every missing item over Complete My Profile, and closed the Reputation card with a rule | "To strengthen your profile:" over the first three, then Improve Profile, and no rule (R2-1, R2-5) |
| The Open to New Mentees switch, the empty Group Sessions and Get Featured in the app's own words | the website's sentences (R2-3) |
| A rule under How Mentees Find You, just above the save bar's own | none: the bar's rule is the only one (R2-7) |
| Past Purchases said "Nothing you bought has finished yet." under held calls waiting for a review, and "Newest First" over an empty list | "3 calls waiting for your review are under Mentors, in Action Needed."; "Newest First" only on a list with rows, on Past Engagements too (R2-2) |
| Mentees' head read "1 active" | "1 Active", as the Overview's Mentees heading (R2-4) |
| Past Plans rows had no picture | the mentee's face leads each row and opens their profile (R2-6) |

Tests: `test/f4_h2_overview_test.dart`, `test/f4_h2_settings_test.dart`, `test/f4_h3_past_purchases_test.dart`, `test/f4_h3_mentees_count_test.dart`, `test/f4_h3_past_plans_face_test.dart`, and the page, wiring, model and calendar tests (the tests review's T1 to T10).

The second tests review (F4R-1 to F4R-6) tightened six checks, in the tests alone, each shown to fail first against a deliberate break of the code it guards: Edit Cohort checks the day the form shows for an opening day stored as local midnight (F4R-1), and that an untouched description the editor would rewrite goes back as stored (F4R-3); a new cohort's page is read and placed at the unique slug the API answers, `graduate-intake-2027-2`, never at one made from the typed name (F4R-4); the links table's row and the end-to-end Cohorts test check which cohort's page opened, by its slug (F4R-2); Remove in the cohort library reads the shelf again (F4R-5); and the Overview's hairline check takes a rule at a card's foot as a row's only from a row's own key (F4R-6). Files: `test/cohort_organiser_composer_test.dart`, `test/cohort_organiser_library_test.dart`, `test/mentoring_wiring_test.dart` and `test/f4_h2_overview_test.dart`.

**The cohort organiser's two screens** (LB-6; `lib/features/mentorship_my/cohorts/`, the website's `ProgrammeComposer.tsx` and `ProgrammeManage.tsx`). The Cohorts tab's Open a Cohort and Manage go through the links' `openSite`, and `app_site_pages.dart` sends the website's two organiser addresses to the app's own screens (`cohort_routes.dart`):

| Website address | App screen | What it holds |
| --- | --- | --- |
| `/mentorship/mentor/programmes/new` | Open a Cohort (`CohortComposerScreen`, `openNewCohort`); the same form opened from a cohort's Edit is Edit Cohort | Name, One-Line Summary, About This Cohort, the four dates (applications open and close, start and end, each a local day with Clear), the mentee and mentor places (blank means unlimited), Competencies, Focus Areas; Create Draft, or Save Changes on Edit. Once a cohort is created, its own page takes the form's place, as on the website |
| `/mentorship/mentor/programmes/<slug>` | the organiser's page of one cohort (`CohortManageScreen`, `openCohortManage`) | the name with its status pill and "n enrolled · n paired"; Public Page (the app's programme page), Edit, and Publish — Open Applications or Close Intake — Start the Cohort; the mentees' and mentors' applications with Accept, Decline (with a reason the applicant reads, required) and, for an accepted mentee, Pair (a sheet of the accepted mentors ranked by match); the Cohort Library (Share a Link or File). Someone who does not organise the cohort reads "Only this cohort's organisers can manage it." |

Each screen tells the app its website address (`SitePlace`), and each opener finishes only once the member is back where they started, so the Cohorts tab reads its list again then. Where the app differs from the website on purpose (the website's bugs are listed in `E:/ICR/session-work/2026-12-10/hub/G4-report.md`): Publish, Close Intake and Edit send the whole cohort, so they never clear its dates, places, cover, chapter or council; dates are read and written as the phone's local day, so an edit never moves them a day; a refused Accept, Publish or Close Intake shows the API's sentence. Not built: "Manage This Cohort" on the programme page. Tests: `test/cohort_organiser_composer_test.dart` (8), `test/cohort_organiser_manage_test.dart` (16), `test/cohort_organiser_library_test.dart` (7), two rows of the links table and an end-to-end test from the page in `test/mentoring_wiring_test.dart`; goldens `cohort_organiser_new.png`, `_edit_dates.png`, `_edit_foot.png`, `_manage.png`, `_manage_foot.png` and `_pair.png`.

Goldens regenerated on 11 Dec, each looked at before it was accepted: `mentoring_overview_mentor.png` and `mentoring_overview_both.png` (Reputation, the switch's and Get Featured's sentences), `mentor_settings_cards.png` (no rule above the save bar) and `mentor_engagements_mentees.png` ("3 Active · 1 Paused"); none moved with the date. Left for the owner, with the reasons in the round's reports: Needs You and Up Next end on their last row's hairline, where the website draws rules only between rows; whether the mentor's Past Engagements rows lead with the buyer's face, as the website's do; Title Case for the count notes beside Requests and Goals ("1 to answer · 1 waiting", "4 open · 1 achieved"). Suite on 11 Dec 2026: every test outside the live ones, the cohort organiser's included, 6,940 passed; the only failures are the six Groups goldens, which fail on the calendar date as before. `flutter analyze` reports the same 30 issues as before. Run again after the second tests review, at reduced load: 6,940 passed again, the same six Groups goldens failed, and `flutter analyze` reported the same 30 issues.

**Fix round 5 (11 Dec 2026): the final review of build 3** (`docs/mentoring/MENTORING_SIDES.md` §10 has them all):

| Was | Now |
| --- | --- |
| The Calendar left no dot on a day holding only a cancelled session, and a missed session kept its kind's colour | a grey dot for anything cancelled or missed, and its row struck through and grey, as on the website (T3-1) |
| A calendar row's span read "11:30 AM - 12:15 PM" | "11:30 AM – 12:15 PM", with the en dash every other time range uses (T3-16) |
| A stored key showed as stored, "facility-management" | "Facility Management" on the Requests and Goals chips and in Settings' Expertise Areas, and in the header card until its lines were taken out on 15 Dec 2026 (T3-2); only a stored key is worded, so an area a member typed keeps its capitals and hyphens, "ISO-41001", as on the website's chips (F5R-1) |
| "Mentee since" took its month on the phone's clock and its year in UTC | both on the phone's clock (T3-4) |
| A figure with no value read "-" | "—", as on the website (T3-15) |
| Past Engagements rows had no Message | Message on every row and in the sheet a row opens, the purchase's own thread (T3-5) |
| Upcoming's headings read "TODAY", "NEXT 7 DAYS", "LATER" | each with its count, "LATER · 1", as the website's board (T3-7) |
| Offerings: "1:1 Session · ₹499" | "1:1 Call · ₹499", the one name for a 1:1 (T3-11) |
| A programme: "2 sessions · 6 months to use them", "0 members" | "2 sessions in order · use within 6 months", "0 subscribers", the website's words (T3-12) |
| Weekly Availability: "Add a Window" | "Add Hours", the website's words, and the sheet it opens is titled the same (T3-13) |

Tests: `test/f5_round5_test.dart` (new), and new checks in the calendar, Mentor Engagements, sessions list, Mentoring Sessions, bookings, Offerings, Settings, Dashboard and Overview model tests; each failed first against round 4's code, and the repair's F5R-1 checks against the round's first build. Goldens regenerated on 11 Dec, each looked at before it was accepted: `mentoring_calendar.png`, `mentor_engagements_upcoming.png`, `mentee_sessions_upcoming_menu.png` and `mentor_settings_availability.png`. For the owner: Past Engagements give Message on every row, as the website does, while Past Purchases keep it on a 1:1 call only; the counts on the member's own Upcoming headings have no website model. Suite after the repair: 6,952 tests passed in 291 files (6,951 before its own check); the only failures are the six Groups goldens, which fail on the calendar date; `flutter analyze` reports the same 30 issues as before.

## 15 Dec 2026: My Mentoring's header, nothing under the name (owner)

The owner, with a screenshot of My Mentoring for a mentee on a 360 dp phone: "remove the content of the Mentor showing below the name and its below the Buttons should come and the space should be well utilised." The header card (`hub/hub_header.dart`, `HubHeaderCard`) now writes nothing under the name in any reading, which overrides the website's `MentoringHeader` on this point (built on 17 and 18 Dec 2026):

| Was | Now |
| --- | --- |
| One or two lines under the name and the chips: the mentor's headline, the mentee's goal ("Mid Career · Working towards CFMP"), their focus ("Focus: … · Your goals are visible to listed mentors."), the listing ("ICR mentor · Listed in the mentor directory"), or else the website's subtitle "Build your mentoring journey, define your goals, and get matched with the right mentors." | none: the name, then the chips of the sides held ("Open to New Mentees", "Mentee · 2 Mentors") on one line where they fit, only when a side has one |
| The two buttons across the card, under the photo row | right under the name and the chips, in the column beside the photo, filling it: side by side in equal halves while each one's words fit half; else side by side, each as wide as its words with the rest shared, while the two together fit; else one under the other, each as wide as the column. Only when one button alone is wider than the column (a very large text size) do they go under the photo row, across the card, one under the other. One button alone (Find a Mentor on the Goals tab) takes the column's width |
| The page read the mentee's goals as it opened, for the goal and focus lines | not any more: the Goals tab and the Overview read them when they open |

What that gives. On a 360 dp phone at the normal text size: a mentee's Edit Goals and Find a Mentor side by side beside the photo, each as wide as its words; a mentor's Manage Availability and Edit Mentor Profile, and a member on both sides' Find a Mentor and Edit Mentor Profile, one under the other in that column; a member on both sides has their two chips on two lines, since together they are a few dp wider than the column. At 1.3 times the text size a mentee's two buttons are one under the other in the column too; at twice the size a mentor's go under the photo row. On a 411 dp phone a mentee's two sit in equal halves, and a member on both sides has one line of chips and the two buttons side by side; a mentor's two are still one under the other in the column. The photo stays 56 dp and level with the top of the name, the card stays white with no box, and each button keeps its key, words, icon and what it opens.

Gone with the lines: `HubHeaderFacts.lines`, `hubSubtitle`, `HubHeaderMentor.headline` and the `intent` that `hubHeaderFacts` took (the goal, focus and listing lines were built there and used nowhere else). `_HeaderButton.widthIn` rounds the words' width up to a whole dp, so a button sized to its words never overflows by a fraction.

Tests: `test/my_mentoring_page_test.dart`: "the header card's words"; "the header card" (each reading's card holds the name, the chips and the buttons and no other words; opened on Mentoring Sessions, the page reads no goals until Goals is opened, a check that failed first against the old read); and "the header card's buttons" (the photo level with the name, and each way the buttons can sit, each case set up from the buttons' own widths as drawn). Those draw in flutter_test's font, in which a mentee's two buttons are wider than in the app's, so the owner's phone is checked in the app's fonts in `test/my_mentoring_header_look_test.dart`: at 360 dp a mentee's Edit Goals and Find a Mentor side by side right under the name, filling the column (they have about 15 dp to spare: on a phone 16 dp narrower they go one under the other, and the check fails), Find a Mentor alone on the Goals tab, a mentee's two one under the other at 1.3 times the text size, and a mentor's and a member on both sides' two one under the other in the column. `test/f5_round5_test.dart` lost its check of the header's focus line, which no longer exists. Goldens regenerated: the five `mentee_sessions_*.png`, the five `mentor_engagements_*.png` and `my_mentoring_overview.png`; each was compared with its old image, and in each the header is 62 or 63 dp shorter and everything under it is the same, pixel for pixel, only higher.
