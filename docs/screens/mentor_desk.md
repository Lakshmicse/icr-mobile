# The mentor's desk (core)

Code: `lib/features/mentor_desk/` (everything except `offerings/`, which is built by the offerings fork and mounted as one tab). Tests: `test/mentor_desk_test.dart` (gates, Overview, Requests, Mentees, Calendar, Offerings mount), `test/mentor_desk_work_test.dart` (the desk's own rules, Work, Hours, Settings, Earnings, Reviews), `test/mentor_desk_fakes.dart` (a stateful fake API in the real shapes: a write changes the next read), `test/live/mentor_desk_live_test.dart` (the local API as Anand). No seed change: `tool/seed/mentoring.ts` already holds what the desk draws (Anand, his storefront, four requests, six sold sessions, programme requests, earnings, reviews).

## Entry point for the lead

```dart
MentorDeskScreen(
  initialTab: DeskTab.overview,
  onBack: ...,
  links: links,                 // or the four named callbacks below
  onOpenConversation: (context, conversationId) => ...,   // messaging builder's chat screen ("Message" through the record)
  onOpenMentor: (context, mentorProfileId) => ...,
  onBell: (context) => ...,
  onOpenWebsite: (context, path) => ...,                  // /terms (the seller terms); /profile resolves to the app's own profile
  onBecomeMentor: (context) => ...,                       // the lead wires it to BecomeMentorScreen
);
openMentorDesk(context, tab: DeskTab.requests, links: links, onBecomeMentor: ...);
```

`MentorshipLinks` (`lib/features/mentorship_my/mentoring_links.dart`) carries the same callbacks; the named ones win when both are given. Nothing in `lib/app.dart` or the shell was touched. The tab keys follow the enum names (`DeskTab.fromKey('requests')`).

## Who may open it

The desk is **hidden without a mentor profile** and until ICR approves it. The first read is `GET /mentorship/mentors/me/dashboard` (`hasProfile`, `profile.status`):

| State | What the screen shows |
| --- | --- |
| no profile | "You're not a mentor yet" and "Become a mentor" (`onBecomeMentor`); no tabs |
| DRAFT | "Finish your application", "Continue your application" |
| PENDING | "Your application is in review", "See my application", the status pill |
| REJECTED | "Your application was not approved" with the reviewer's `reviewNote` verbatim, "Change my application" |
| APPROVED or PAUSED | the desk. A paused profile (ICR's pause or a renewal) keeps the desk, says it is out of the directory, disables the directory switch and offers "Review my profile" (`onBecomeMentor`) |

Proved by `test/mentor_desk_test.dart` "the desk is for a mentor with an approved profile" (five states, the failed load with Try again, the tab list with its counts, the bell) and live "the dashboard reads for a listed mentor, and says there is no profile…" (Anand ready, Bharat no profile, Kiran not usable) and the unit test "the gate tells no profile from a profile in review from the desk".

## Tabs, controls and what proves each

W = widget test, L = live test. Every tab has loading, error with "Try again", empty state and pull-to-refresh. The strip scrolls and shows a count on **Requests** (what waits on the mentor) and **Work**.

| Tab | Reads | Controls | Proved by |
| --- | --- | --- | --- |
| **Overview** | `GET mentors/me/dashboard`, `requests/incoming`, `sessions/upcoming`, sold purchases, sold terms | Stat strips (active mentees, completed, to answer, rating, helped, accepted this month — no "places": the portal keeps no limit on how many mentees a mentor takes since 27 Oct 2026, `discoverable` alone stops requests); "Needs you" lines, each opens the tab or pairing that answers it; Up next card (Join, opens the pairing); **directory switch** (`PATCH mentors/me/visibility {discoverable}`, optimistic, goes back and says why on a refusal; disabled while paused); completeness bar with what is missing and "Finish my profile" (the website's `/profile`, the one handoff); recent activity | W Overview ×9 ("shows how the mentor stands…", the Work and pairing lines, Up next, the switch with a refusal, completeness, capacity, paused, activity); L "every tab reads…", "the directory switch hides the profile and lists it again" |
| **Requests** | `requests/incoming`, `mentor-services/purchases/mine?side=SELLER&scope=open`, `mentor-plans/subscriptions/sold` | **Free requests**: Accept (rhythm, note: `POST requests/:id/accept {responseNote, cadence}`) and Decline (note) through the My-mentoring sheets and `RequestCard`; **sessions asked for**: "Accept and set time" (`POST purchases/:id/accept {scheduledAt}`) with the suggested times (`GET purchases/:id/suggested-times`, a star on the mentee's own pick), "See all free times" (`GET mentors/:id/slots`), or any future time from the pickers; free sessions are booked at once, paid ones are held until the mentee pays; Message (through the purchase); Decline (reason 5-500, `POST purchases/:id/decline`); a time the mentee sent back is shown on the card and in the sheet; **waiting on the mentee**: "Withdraw this time" (asks first: `POST purchases/:id/withdraw` **cancels the whole request**, it does not reopen it); **programme and plan requests**: Accept (`POST mentor-plans/subscriptions/:id/decide {decision: ACCEPT}`, nothing is charged until the buyer pays) and Decline (reason 5-400); accepted programmes waiting for payment; answered requests lately | W Requests ×14; L "a free session request…", "a paid session request…", "a programme request…", "a free mentoring request is declined from the desk…" |
| **Mentees** | `GET mentors/me/roster`, `mentorship/mine`, `sessions/upcoming` | Live mentees and finished ones as pairing cards; tap opens the pairing (`PairingScreen`, the same page as My mentoring); Message opens the pairing's thread (`MentorshipLinks.messagePairing`) | W Mentees ×3; L "every tab reads…" |
| **Calendar** | `sessions?from&to`, `mentor-services/bookings/range`, `group-sessions/mine/upcoming` | The member-side month grid and entry sheet reused as they are (dots per kind, a day's agenda, Join, arrows to the next month); an entry opens its mentorship (a paid call opens Work, a clinic opens Offerings) | W Calendar ×2; L "the calendar reads across…" |
| **Work** | the same sold purchases and terms | **Needs you**: a buyer's problem ("Reply", 10-2000 characters, `POST purchases/:id/respond-issue`); a call whose hour has passed ("Mark held" `POST purchases/:id/complete`, "Cancel call" reason 5-500); a move the mentee asked for ("Accept new time" `reschedule/accept`, "Keep the booked time" `reschedule/decline`, "Offer another time"). **Calls ahead**: Join, "Meeting link" (validated as the API's `IsMeetingLink`, `PATCH purchases/:id/meeting-link`), "Offer another time" (free hours or the pickers, note up to 300, `POST purchases/:id/reschedule`), Cancel, Message. **Waiting on others**: "Withdraw the offer" for a move the mentor proposed, a time held, a payment due. **Programmes and plans running**: sessions left and programme progress, opens the mentorship | W Work ×13 (including the sorting and the pinned clock); L "a free session request is accepted… a move offered and accepted, a call that has not started (the API says so), and cancelled", "a problem a buyer reports…" |
| **Offerings** | (the offerings fork) | `OfferingsPanel(api, links, onChanged)`, handed the desk's own `ApiClient` | W "the tab mounts the offerings panel…" |
| **Hours** | `GET mentors/me` (`availabilityBlocks`, `timezone`) | The week, Monday first (the API's 0 is Sunday); "Add Hours" (the website's words since 11 Dec 2026; it was "Add a window") on one or several days (start and end from the time pickers); remove a window; Discard; "Save hours" replaces the whole week (`PUT mentors/me/availability {blocks}`), enabled only when something changed. Checked before sending exactly as the API checks: end after start, no overlap on a day, at most 21 windows (`hoursProblem`); an API refusal is shown and the edit kept | W Hours ×6 and the unit test on `hoursProblem`; L "weekly hours: read, changed, read back and put back; the API's own refusals" (the API's sentences match the form's) |
| **Earnings** | `GET mentor-services/mine/earnings`, all sold purchases, sold terms, `GET /subscriptions/entitlements` (the fee) | **Read only**, laid out as the website's SalesPanel on a phone (10 Dec 2026): the note "{n} sold items need your attention…" with Open Engagements while something waits on Mentor Engagements; "Statement", each ledger line with what it was for and who bought it, "Refund reversal" first on a reversal, "awaiting settlement" or "settled 21 Oct (NEFT-DEMO-0042)", a reversal's amount "−₹1,199.20" in red; the figures "Awaiting Settlement" and "Settled to You" with the website's note; "How Settlement Works" with the mentor's own fee (`GET /subscriptions/entitlements`); no control moves money | W Earnings ×8; f3_g2a_money_words, f3_g2a_earnings_banner, f3_join_earnings_note; L "every tab reads…" |
| **Reviews** | `GET mentors/:id/feedback`, `GET mentor-services/mine`, `GET mentor-services/:id/reviews` | **Read only**: rating, anonymous ratings from mentees ("A mentee"), reviews of each service with the buyer's name | W Reviews ×2; L "every tab reads…" |
| **Settings** | `GET mentors/me` | Modes (at least one), rhythm, places 1-10 (stepper), timezone (up to 64), the standing meeting link (validated, empty clears it), availability note (up to 280), bio. **Only what changed is sent** (`PUT mentors/me`), so an untouched rich bio keeps its formatting; an edited bio is plain paragraphs sent as escaped `<p>` (`bioToHtml`). A refusal keeps what was typed | W Settings ×6 and the unit test on `bioToHtml`; L "settings: only what changed is sent, read back and put back; a bad link is refused" |

## What the audit found

* Every response shape was read from the live API as Anand (dashboard, roster, settings, sold purchases, terms, earnings, feedback, service reviews, suggested times) before the parsers were written. The roster is the same pairing shape as `mentorship/mine`, so the member-side parser is reused.
* **`POST purchases/:id/withdraw` by the seller cancels the request** ("Withdrawn by the mentor before payment"); it does not return it to the queue. The desk says so, asks first, and the live test proves it. (An earlier reading of the website suggested otherwise.)
* **Completing a call needs it to have started** (`This call has not started yet.`), so "Mark held" is offered only for calls whose hour has passed, as the website does.
* A decline of a programme request without a reason is refused with the API's own sentence (`Tell them why - a bare refusal is what stops people asking.`); the form requires five characters first.
* `scope=open` on the sold list includes a resource with an unresolved problem, which is how an issue reaches Work.
* A service's `ratingCount` on the storefront reads 0 while reviews exist, so Reviews reads each service's reviews (one call per service).

## Reused from My mentoring (read only, nothing in `mentorship_my` was edited)

`RequestCard` and the accept and decline sheets (`respondToRequest`), `MonthGrid` and `CalendarTab`, `PairingCard`, `PairingScreen`, the kit (`MentoringCard`, `Callout`, `StatStrip`, `SegmentTabs`, forms, `SlotPicker`, `pickDateTime`), `MentoringRepository` (free requests, calendar, slots, reschedule, cancel), `MentorshipLinks` and the pinned clock `mentoringNow`. The desk borrows one `MyMentoringController` for the free requests, pairings, what is next and the calendar.

## Handoffs kept

* "Finish my profile" opens `/profile`, which the app resolves to its own profile screen (`SiteRoutes`): the missing items (certifications, work history, education) belong to the person's own profile, not the mentor desk.
* A buyer pays on the website's PayU page; the desk only shows "payment due".
* Payouts are ICR's: the Earnings tab is read-only by design.

## Left

* Group sessions and the offerings create, edit and pause screens are the offerings fork's (the Offerings tab).
* The bio editor is plain text (the website's is rich text); an unedited rich bio is never rewritten.
* Withdrawing a held time cancels the request; the API has no "give the time back and keep the request" call.
* Late answers to written consultations are not handled: the API retired that service type.

**6 Nov 2026 (owner).** The Overview's six figures are one `StatStrip` of plain figures in two rows of three with a hairline under — no grey tiles (`StatTile`/`StatStrip` in `mentorship_my/widgets`, shared with the People tabs' strips): "these designs should not have the background colour and efficiently use the space".

## 13 Nov 2026: copy refined to the client's standard

The client asked for the on-screen text to be refined "crisp, for global standard", in the style of the wording they marked up for sign-in and Settings. Wording only: no layout, colour or behaviour changed. Names of things a person taps or reads as a label are in Title Case; sentences are in sentence case with a full stop; no dash is used as punctuation; "pick" and "tick" read "select", "is told" reads "is notified", "show up / land here" reads "will appear here", and a load that fails reads "Unable to Load …". The title of an empty state or an error block is a heading (Title Case, no full stop: "No Purchases Yet", "Unable to Load Mentors"); the line under it is a sentence. The retry button reads **Try Again**.

* Left as they are: the tab names (single words), the checklist lines that already start with a verb ("Add a profile photo"), example hints, counts ("3 requests to answer"), and fallback names ("A member", "A buyer").

| Old | New |
| --- | --- |
| Pick a time first. | Select a time first. |
| Pick a time in the future. | Select a time in the future. |
| Nothing free is suggested. Pick any time below. | No free times are suggested. Select any time below. |
| Free on your calendar, in your hours. A star is a time they said suits them. | Free on your calendar, within your hours. A star marks a time they prefer. |
| See all free times | View All Free Times |
| Hide the full list | Hide Full List |
| Your weekly hours do not bind it: any future time you pick is yours to set. A clash with another session does. | Your weekly hours do not limit this. Select any future time that does not clash with another session. |
| Pick a day and time | Select a Day and Time |
| It is booked on both calendars at once. | It is booked on both calendars immediately. |
| It is booked once they accept it and pay; nothing is charged before. | It is booked once they accept it and pay. Nothing is charged before that. |
| is asked; the call stays as it is until they accept. | is asked. The call stays as booked until they accept. |
| When? / Free times in your hours | Date and Time / Free Times in Your Hours |
| A note for {name} (optional) | Note for {name} (Optional) |
| is told when it changes. Leave it empty to use your standing link. | is notified when it changes. Leave it empty to use your standing link. |
| Couldn't load your desk | Unable to Load Your Desk |
| Your profile is paused: it is out of the directory and takes no new requests. | Your profile is paused. It is hidden from the directory and takes no new requests. |
| You keep serving the mentees you have. | You continue with your current mentees. |
| Nothing is waiting on you. | Nothing needs your attention. |
| Lately | Recent Activity |
| Switched on. | (11 Dec 2026) the website's one sentence, in either state: "When this option is turned off, members cannot find you in the directory or send you new requests. Existing mentorships will not be affected." |
| Switched off: nobody new can find you. Current mentees are not affected. | (11 Dec 2026) the website's one sentence, in either state: "When this option is turned off, members cannot find you in the directory or send you new requests. Existing mentorships will not be affected." |
| State your years of experience | Add your years of experience |
| Say when you are free | Add your availability |
| Nothing is missing. | Your profile is complete. |
| Finish my profile | (11 Dec 2026) Improve Profile, under the website's "To strengthen your profile:", which names the first three missing items |
| Couldn't load your mentees | Unable to Load Your Mentees |
| You keep what is left after ICR's fee. ICR pays out by bank transfer and records the reference here. | (10 Dec 2026) the website's note: "ICR collects payments and transfers your share monthly. Figures are shown after the platform fee." |
| Nothing on this page can be changed from the app. | (10 Dec 2026) removed (RL-4) |
| Paid sessions, resources, programmes and plans show up here as they are sold. | (10 Dec 2026) Each paid sale appears here once it is fulfilled: a session held, a resource bought, or a programme or plan paid for. A refund appears as a reversal. |
| Couldn't load your earnings | Unable to Load Your Earnings |
| On what you sell | On Your Offerings |
| Couldn't load your reviews | Unable to Load Your Reviews |
| Nothing is waiting on you | Nothing Needs Your Attention |
| Mentoring requests, session requests and programme requests land here. | Mentoring requests, session requests and programme requests will appear here. |
| Sessions asked for | Session Requests |
| Waiting on the mentee | Waiting for the Mentee |
| Accepted, waiting for payment | Accepted, Awaiting Payment |
| They pay on the website; the mentorship starts when they do. | They pay on the website. The mentorship starts when they pay. |
| Answered lately | Recently Answered |
| Couldn't load your requests | Unable to Load Your Requests |
| Waiting on you | Awaiting Your Reply |
| Suits them: {…} | Preferred times: {…} |
| Booked. {…} has been told. | Booked. {…} has been notified. |
| Why | Reason |
| Send decline | Decline Request |
| The request is cancelled and {…} is told. | The request is cancelled and {…} is notified. |
| The hour you held is free again, and they can ask again. | The time you held is free again, and they can ask again. |
| Accepting promises your time; they are charged only when they pay. | Accepting commits your time. They are charged only when they pay. |
| They read your reason as written. A kind line helps: they may look at another offer of yours. | They read your reason as written. A kind note helps, as they may consider another of your offerings. |
| Members book calls with you inside these windows, in {…}. | Members book calls with you within these windows, in {…}. |
| Your phone may be in another timezone: the times here are yours, as you set them. | Your phone may be in another time zone. The times here are shown as you set them. |
| No hours set. Without them members can still ask you for a time, and you pick it. | No hours set. Members can still ask you for a time, and you select it. |
| Couldn't load your hours | Unable to Load Your Hours |
| Pick at least one day. | Select at least one day. |
| The hours you take calls, on the days you pick. | The hours you take calls, on the days you select. |
| Pick at least one way you meet. | Select at least one meeting mode. |
| Give your timezone, for example Asia/Kolkata. | Enter your time zone, for example Asia/Kolkata. |
| Your bio is too long: keep it under {maxBio} characters. | Your bio is too long. Keep it under {maxBio} characters. |
| How you meet | Meeting Modes |
| How often you usually meet | Usual Meeting Frequency |
| Your timezone | Your Time Zone |
| Your weekly hours are read in it. | Your weekly hours use this time zone. |
| Used for sessions where you set no link of your own. Leave it empty to clear it. | Used for sessions that have no link of their own. Leave it empty to clear it. |
| A note on your availability | Availability Note |
| Couldn't load your settings | Unable to Load Your Settings |
| No paid work right now | No Paid Work at Present |
| Calls, programmes and plans people buy from you show up here. | Calls, programmes and plans people buy from you will appear here. |
| Needs you | Action Needed |
| Calls ahead | Upcoming Calls |
| Waiting on others | Waiting for Others |
| Programmes and plans running | Active Programmes and Plans |
| Couldn't load your paid work | Unable to Load Your Paid Work |
| ICR settles an unclosed call as held a day after it ends. Confirm it, or cancel if it did not happen. | ICR marks an unconfirmed call as held one day after it ends. Confirm it, or cancel it if it did not take place. |
| Mark held | Mark as Held |
| {…} is told, with your reason. | {…} is notified, with your reason. |
| Asks to move | Move Requested |
| They ask for: {…} | Requested: {…} |
| New time asked | New Time Requested |
| Withdraw the offer | Withdraw Offer |
| ; they accept and pay. | . They accept and pay. |
| The call is done; the buyer has not paid yet. | The call is complete. The buyer has not paid yet. |
| You're not a mentor yet | You Are Not a Mentor Yet |
| Build a mentor profile and, once ICR approves it, this is where you run your mentoring: requests, mentees, calendar, hours and earnings. | Create a mentor profile. Once ICR approves it, you manage your mentoring here: requests, mentees, calendar, hours and earnings. |
| ICR is reading your mentor profile. The desk opens when it is approved. | ICR is reviewing your mentor profile. The desk opens when it is approved. |
| See my application | View My Application |
| You can change your profile and send it again. | You can update your profile and submit it again. |
| Change my application | Update My Application |
| Finish your application | Complete Your Application |
| Your mentor profile is a draft. Complete it and send it to ICR; the desk opens once it is approved. | Your mentor profile is a draft. Complete it and submit it to ICR. The desk opens once it is approved. |
| Continue your application | Continue Application |
| Buttons, headings, tabs, chips, field labels and status names to Title Case: 58 strings | e.g. "Accept and book" → "Accept and Book"; "Suggested times" → "Suggested Times"; "Or choose another time" → "Or Choose Another Time" |

## 8 Dec 2026: the Mentor Dashboard

The desk is now titled **Mentor Dashboard** and has six tabs: Overview, Offerings, **Availability** (Hours renamed; `DeskTab.fromKey('hours')` still reads it), Earnings, Reviews, Settings, with a hairline under the strip and no counts on it (`docs/mentoring/MENTORING_SIDES.md` §6.2, the approved design 17, decision 11). Requests, Mentees, Calendar and Work moved to My Mentor Engagements (`desk_requests_tab.dart` and `desk_work_tab.dart` deleted, `DeskMenteesTab` and the controller's derived lists and badges gone). The Overview keeps the six figures (To Answer is My Mentor Engagements' Requests badge), then **My Mentor Engagements** where Action Needed and Up Next were: "Requests" / "{n} waiting on you" opens it on Requests, "Next Session" / "Today, 6:00 PM · Rahul Recruiter" on Upcoming (`loadMentorGlance`, the mentor's side only: Up Next could show a session where the mentor was the mentee, bug fix 2), then **In the Directory** (the pill, "Listed until {day}" from `GET /mentorship/mentors/me/readiness` `approvalExpiresAt`, the switch), **My Profile** and Recent Activity. The not-yet words name the dashboard ("ICR is taking a look at your mentor profile. The dashboard opens when it is listed."). The gate and `openMentorDesk(context, tab:)` are unchanged. The contract's "At a Glance" lines were not built: the design and decision 11 keep the six figures, which say the same. Tests: `test/mentor_desk_test.dart` (gates, Overview), `test/mentor_desk_work_test.dart` (Availability, Settings, Earnings, Reviews), `test/mentoring_wiring_test.dart` (the two links, the next session's side); golden `mentor_dashboard_overview.png`. The tables above describe the ten-tab desk as it was.

## 9 Dec 2026: the missing lines open their forms

My Profile's missing lines are the API's own sentences (`CHECKS` in the portal's `mentor-dashboard.service.ts`), drawn as sent. `fixPathFor` (`desk_overview_tab.dart`) now knows them all: "State your years of experience" opens the intro form and "Say when you are free" the availability form. The table held the copy pass's words for those two ("Add your years of experience", "Add your availability"), which the API never sends, so both opened the bare page (device check, 8 Dec). The old words still map, and a sentence the table does not know still opens the page. Test: `test/mentor_desk_test.dart` ("every line the API sends opens the form that sets it").

## 9 Dec 2026: "My" on the Mentor Dashboard (owner)

The member's own things say "My" on every mentoring screen, the load errors included (the owner's answer to the review's C5).

| Was | Now |
| --- | --- |
| Unable to Load Your Dashboard / Earnings / Reviews / Hours / Settings | Unable to Load My Dashboard / Earnings / Reviews / Hours / Settings |
| From Your Mentees, On Your Offerings (Reviews) | From My Mentees, On My Offerings |
| Your Time Zone, Your Standing Meeting Link (Settings) | My Time Zone, My Standing Meeting Link |
| Your Profile Was Turned Down, Complete Your Application (before the dashboard opens) | My Profile Was Turned Down, Complete My Application |
| Free Times in Your Hours (Offer Another Time) | Free Times in My Hours |

Sentences keep their "Your" ("Your weekly hours use this time zone.", "Your profile is paused. …"). Tests: `mentor_desk_test.dart`, `mentor_desk_work_test.dart`. No golden moves: `mentor_dashboard_overview.png` draws none of these words.

## 9 Dec 2026, afternoon: the directory switch sits as My Listing's

The review of the owner's choices found the Overview's "Let Members Find Me" switch still a `SwitchListTile`, which centres its words: they sat about 18 dp into the row, and lifted when the sentence under them took two lines, where My Listing's row (`become_mentor.md`) keeps them on fixed insets. Both screens now draw the same row, `SwitchRow` (`lib/features/mentorship_my/widgets/kit.dart`): one tap target whose parts read as one, the words 15 dp into the row and 14 dp above its foot whether the sentence takes one line or two, the switch beside them. Its key (`visibility-switch`), words, refusals and the paused state are unchanged. With one line the row is 8 dp shorter, so the cards under it sit 8 dp higher. Test: `test/mentor_desk_test.dart` ("the directory switch sits as My Listing's does…", which failed first on the list tile's 17.9 dp). Golden regenerated: `mentor_dashboard_overview.png`.

The words "Nothing Needs Your Attention" and "Awaiting Your Reply" in the tables above belong to the ten-tab desk as it was; on My Mentor Engagements they read "Nothing Needs My Attention" and "Awaiting My Reply" (`mentoring.md`).

## 10 Dec 2026: the Mentor Dashboard became My Mentoring's tabs (owner)

As on the website ("the Mentor dashboard row went in Nov 2026, when the dashboard became My mentoring's Overview"), the Dashboard is no longer a screen: `mentor_desk_screen.dart` (`MentorDeskScreen`, `openMentorDesk`) is deleted and its tabs are tabs of **My Mentoring** (`lib/features/mentorship_my/hub/my_mentoring_page.dart`; `docs/mentoring/MENTORING_SIDES.md` §10, "10 Dec 2026"). Offerings (`OfferingsPanel`) and Earnings (`DeskEarningsTab`) are its Offerings and Earnings tabs; Offerings opens on the section a link names (`group` or `groups` Group Mentoring, `resources` Resources, `plans` 1:1 Mentoring scrolled to Ongoing Plans, `mentoring` or none 1:1 Mentoring at its top), and switches in place when a link names another while it is open. The page's Overview is the website's (`MentoringOverviewTab`, `lib/features/mentorship_my/hub/overview_tab.dart`): the Dashboard's figures, requests, listing switch and rating are its Mentorship Overview, Needs You, Directory Listing (Open to New Mentees) and Reputation cards; the Dashboard's Reviews open from Reputation's See My Reviews (a My Reviews page holding `DeskReviewsTab`); its Recent Activity is gone, as the website's Overview has none; and a paused profile's way back is the header card's Edit Mentor Profile. The page's Settings is the website's (`MentorSettingsTab`, `settings_tab.dart`), whose Weekly Availability takes the place of the Dashboard's Availability; pressing Manage Availability while Settings is open scrolls to the week on the same form. The Dashboard's Overview (`OverviewTab`) is deleted, and `desk_overview_tab.dart` keeps only what the new tabs use (`toggleListing`, `mentorProfilePath`, `fixPathFor`, `DeskCompleteness`). Its Settings and Availability (`DeskSettingsTab`, `DeskHoursTab`) are mounted nowhere now: their code is kept, and their tests draw them alone. `MentorDeskController` is unchanged; the page owns it (through `MentorEngagementsController.desk`), and the Overview and Settings read through it (`MentorSettingsTab(desk:)`, W1), so the dashboard is read once for the header, the tabs, the Overview and Settings, and a change made on either tab (the Overview's Open to New Mentees, Settings' Taking New Mentees or a save) shows in the header card at once (SH-3).

The gate of "Who may open it" is now the website's: a mentor's tab (Offerings, Cohorts, Earnings, Settings, and Mentor Engagements for a member who mentors nobody) shows "You're Not Listed as a Mentor Yet" with Create My Mentor Profile and What Is Involved while the member has no mentor profile, and the tab itself for a profile in any state; the not-yet screens are gone, and the profile's state is the header card's chip ("Being Checked", "Draft", "Turned Down", "Paused"), Edit Mentor Profile leading back to it. The mentor's tabs show only while the member mentors. `/mentorship/mentor?tab=…` and a desk notice open the page on the matching tab (`deskPlaceOf`: `hours` and `availability` Settings on Availability, `earnings` and `sales` Earnings, `services` and `plans` Offerings, `requests` and `mentees` Mentor Engagements on that sub-tab, `reviews` and none Overview). Tests: `test/mentor_desk_test.dart` ("the Mentor Dashboard, retired into My Mentoring"; Overview, now the page's: the figures, Needs You, Directory Listing's switch and a paused profile; Offerings) and `test/mentor_desk_work_test.dart` (Mentor Engagements on the page; Availability and Settings drawn alone through `pumpDeskTab`); `test/my_mentoring_page_test.dart` (a mentor's tab with no profile, and the Overview and Settings as mounted); `test/offerings_panel_section_test.dart` (Offerings' sections). Golden: `mentor_dashboard_overview.png`, drawn by no test any more, is removed; `my_mentoring_overview.png` (the page on Overview) is new (both on the evening of 10 Dec).

**Fix round 3 (10 Dec 2026, evening).** On the Dashboard's pieces that live on as My Mentoring's tabs:
- *Earnings* (`DeskEarningsTab`) is laid out as the website's `SalesPanel` on a phone (the Earnings row above): a refund reversal reads "Refund reversal" with its amount "−₹1,199.20" in red (`inr` now prints a negative amount, RL-1); the empty note says a paid sale appears once it is fulfilled, and "This page cannot be edited in the app." is gone (RL-4); the list is headed "Statement", never a second "Earnings" (RL-5); the statement comes first, then "Awaiting Settlement" and "Settled to You" (DC1-8). Tests: `test/mentor_desk_work_test.dart` (Earnings), `test/f3_g2a_money_words_test.dart`, `test/f3_g2a_earnings_banner_test.dart`, `test/f3_join_earnings_note_test.dart`.
- *Completeness* (`DeskCompleteness`, in the Overview's Reputation card) is not drawn once nothing is missing, and Settings' Profile Strength likewise (RL-2, the owner's rule of 14 Nov for a done card). It names the first three missing items under "To strengthen your profile:" and ends at Improve Profile, with no rule of its own (R2-1, R2-5, 11 Dec 2026). Tests: `test/f3_g2b_overview_test.dart`, `test/mentor_settings_tab_test.dart`, `test/f4_h2_overview_test.dart`.
- *Not listed.* What Is Involved opens the page about mentoring (`/become-a-mentor`; the app's own since 11 Dec 2026, P01), no longer the profile form Create My Mentor Profile opens (SH-7), and coming back from either, the page reads the member's mentoring again (SH-2).
- *Offerings* (`OfferingsPanel`): see [`mentor_offerings.md`](mentor_offerings.md), "10 Dec 2026".

**Fix round 4 (11 Dec 2026): the second device check and the tests review** (`docs/mentoring/MENTORING_SIDES.md` §10). On the Dashboard's pieces in My Mentoring:
- *Completeness* (`DeskCompleteness`) names only the first three missing items, in the API's order, under the website's "To strengthen your profile:", and its button reads Improve Profile, still opening the profile editor (R2-1). It is no longer a card of its own inside the Reputation card: the same column under a 14 dp gap, so no rule closes the Reputation card (R2-5). Settings' Profile Strength still names four, as the website's Settings does.
- *The listing switch.* The Overview's Open to New Mentees reads the website's one sentence in every state, "When this option is turned off, members cannot find you in the directory or send you new requests. Existing mentorships will not be affected." (R2-3; the wording table above); the line above the switch still says the state.
- *Settings* (`MentorSettingsTab`, which replaced the Dashboard's Settings and Availability): How Mentees Find You, the last section, draws no rule of its own, so the pinned Save Settings bar's rule is the only line above the bar (R2-7); a save sends one PUT, with only what changed (T8).

Tests: `test/f4_h2_overview_test.dart`, `test/f4_h2_settings_test.dart`, `test/mentor_desk_test.dart`, `test/mentor_settings_tab_test.dart`. Goldens regenerated on 11 Dec, each looked at first: `mentoring_overview_mentor.png`, `mentoring_overview_both.png` and `mentor_settings_cards.png`. For the owner: Needs You and Up Next end on their last row's hairline (each row is a block closed by one), where the website draws rules only between rows.
