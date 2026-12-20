# A job's applicants (the hiring team's pipeline)

Code: `lib/features/jobs/employer/` — `applicants_screen.dart` (`ApplicantsScreen`, the list), `applicant_detail_screen.dart`
(`ApplicantDetailScreen`, one application), `applicants_controller.dart` (both controllers and the stage rules),
`hiring_sheets.dart` (the interview and offer sheets and their frame), and `pipeline/` (`pipeline_models.dart`: the
summary, the job, the rejection reasons; `reject_sheet.dart`; `stage_empty.dart`: what an empty list says). The source
is `HiringRepository` (`api_hiring_repository.dart` over the API, `demo_hiring_repository.dart` for design review and
tests). Posting a job and the jobs a company posted are in `docs/screens/career.md`.

Website reference (`irc-portal` `origin/main`): `frontend/src/app/(app)/manage/jobs/[id]/pipeline/page.tsx`,
`components/ats/pipeline/{PipelineList,PipelineHeader,PipelinePager,RejectDialog,ApplicantDrawer}.tsx`,
`packages/shared/src/pipeline.ts`, `packages/shared/src/enums.ts` (`ALLOWED_APPLICATION_TRANSITIONS`,
`SCHEDULABLE_STAGES`, `OFFERABLE_STAGES`, `ApplicationRejectionReason`), `backend/src/modules/applications/`
(`applications.service.ts` `listForJob` and `moveStage`, `pipeline.controller.ts`, `pipeline.service.ts`),
`frontend/messages/en/hiring.json`.

Opened by `hiringRoutesOf(context).applicants(jobId, title: ..., stage: ...)` (from the jobs a company posted, the
job page's View Applicants, the Hire dashboard) and by the `application.employer` notice, which opens one applicant
over the list. The constructors are unchanged: `ApplicantsScreen(repository:, jobId:, jobTitle:, stage:, links:,
navigation:, onBack:, clock:)`, `ApplicantDetailScreen(repository:, applicant:, jobTitle:, links:, navigation:,
onChanged:, onBack:, clock:)`. Every call needs a recruiter-tier role (Super Admin, Company Admin, Branch Admin,
Recruiter) and the job in the caller's scope; a 403 arrives with the API's sentence ("…different office") and is
shown as it is.

## The calls

| Call | What the app sends | What it reads |
|---|---|---|
| `GET /jobs/:id/applications` | `page` (from 1), `limit` 50 (`pipelinePageSize`, the website's `PIPELINE_PAGE_SIZE`; the API takes up to 100), `stage` (none = every stage but Withdrawn), `sort` `recent`/`match`/`qualifications`, `minRating` 1-5, `qualifiedOnly=true` | `data[]` (the rows, each with its `rejectionReason`), `meta { page, total, hasNext }` → `ApplicantsPage { applicants, total, page, hasMore }`. The list no longer carries counts: `ApplicantsPage.stageCounts` is always empty and kept only because `test/live/role_company_live_test.dart` still names it. |
| `GET /jobs/:id/applications/summary` | the list's filters: `stage`, `minRating`, `qualifiedOnly` | `PipelineSummary`: `stageCounts` (the tabs; never Withdrawn), `reachedCounts`, `views`, `rejectionReasons`, `rejectedWithoutReason`, `averageMatch`, `qualified`, `screened`, `unviewed`, `skills`. `total` is the sum of `stageCounts`. |
| `GET /jobs/:id` | – | `PipelineJob { id, title, status }`: the header's title when the opener did not pass one (a notice, a link). A team member's read is not counted as a view of the posting. |
| `PATCH /applications/:id/stage` | `{ stage }`; `note` when one is given; for a rejection `rejectionReason` (one of the six) and `message` when the team writes one (blank is left out) | nothing; a move the transition table forbids is a 400 "Cannot move application from X to Y.", shown as it is. Rejecting also cancels the application's future rounds and withdraws its draft and sent offers (the API's `closeLiveWork`). |

Offers (`POST /applications/:id/offers`, `POST /offers/:id/send`), rounds, notes, ratings and messages are unchanged.

## The list (`ApplicantsScreen`)

- **Header:** the job's title (passed in, else read once with `GET /jobs/:id`), then the count line from the summary:
  "120 applicants • 37 not viewed", "1 applicant", "No applicants yet" when the job has nobody, "0 applicants" when
  the filters leave nobody. "Not viewed" is every application nobody on the team has opened, at any stage (the
  summary's `unviewed`, the website's "Not reviewed"). When the summary cannot be read there is no count line.
- **Stage tabs:** All, Applied, Screening, Interview, Offer, Hired, Rejected, each with its count from the summary
  ("Screening 20"). The summary is asked with the list's filters, so a tab counts what the list would hold. When the
  summary cannot be read the tabs show their names alone. "All" is the app's own tab (the API's list without a stage:
  everyone but Withdrawn); see the owner's choices.
- **Sort** (Most Recent, Best Match, Most Qualified), the **rating filter** (3, 4, 5 stars and up) and **Qualified**
  (met every must-have question) are unchanged. A new stage, sort or filter, and pull to refresh, start again at
  page 1.
- **A row:** photo or initials, name, headline, company and years, the stage, the match, "2 of 3 met", the stars, and
  the unviewed dot (`unviewed-<id>`) on **any** row nobody on the team has opened, whatever its stage. The right-hand
  line is the next interview, else the offer's state, else for a rejected row its reason in the website's words
  ("Position filled") or "No reason recorded", else "Applied 24 Oct".
- **The row menu** (⋮) offers only the moves the API allows from that stage (`stageMoves`, the website's
  `ALLOWED_APPLICATION_TRANSITIONS`) and Schedule Interview at the stages the website books rounds at, in the
  application page's Next Step order with Reject last (at Interview: Schedule Interview, Move to Offer, Reject; see
  "The one next step" below). A rejection is final: nothing leads out of Rejected (or Hired), so a rejected row has no
  menu. A move shows at once and the counts follow; a refusal puts the row and the counts back and shows the API's
  sentence.
- **View More** (the app's `ViewMoreRow`) closes the list while a next page holds more, 50 at a time.
- **Empty states** (key `applicants-empty`), headings in Title Case, sentences as the website's:

| When | Heading | Sentence | Button |
|---|---|---|---|
| The job has nobody (All tab, no filter; or a stage tab while the summary says nobody at all) | No Applicants Yet | Candidates who apply will appear here, organised by stage. Share the public job link or source candidates to get started. | – |
| Applied is empty | No Applicants Yet | There are no new applicants right now. Share the job link or source candidates to build your pipeline. | – |
| Screening is empty | No Candidates in Screening | No candidates are in screening. Move one from Applied. | – |
| Interview is empty | No Interviews Yet | No interviews are in progress. Move a screened candidate to this stage to schedule one. | – |
| Offer is empty | No Offers Yet | No offers have been sent. Candidates move here once you send them an offer from their profile. | – |
| Hired is empty | No Hires Yet | No hires yet. Accepted offers land here automatically. | – |
| Rejected is empty | No Rejected Candidates | No candidates have been rejected. A rejection is final, so candidates listed here cannot be moved back. | – |
| A rating or Qualified leaves nobody | No Candidates Match These Filters | Loosen or clear the filters to see the rest of your pipeline. | **Clear Filters** (rating and Qualified off, the stage kept) |

A list that cannot be read shows `applicants-error` with the API's sentence (a pull to refresh keeps what was on
show).

### Paging, and why nobody is skipped

The API pages with `skip: (page - 1) * limit` over the rows as they are **now**. When a move or a rejection takes a row
off the stage tab on show, every later row moves up one on the server, so the row that was first on the next page now
ends the last page already read. After such a move, while a next page exists, the controller reads the last loaded
page again (same page number) and appends the rows not shown yet; View More then asks the next page as usual. Rows
are never shown twice (each append skips ids already on show). Opening an application, or booking a round from a
row, re-reads the pages on show in place (`reload`), so a long list keeps its place. That re-read is laid over the
list only if nothing changed the rows while it ran: View More, a move, a rejection, a rating or a change from the
application page each move a rows counter, and an answer that started before one of them is read again (up to three
times), never laid over newer rows, so a page added meanwhile is not dropped and a row moved meanwhile does not come
back with its old stage. A row whose move is still on its way keeps what the member did to it.

### The counts after a change

A move, a rejection or a change made on the application page changes the numbers at once (the guess: one off the old
stage, one on the new), then the summary is read again quietly, with no spinner, and its numbers replace the guess.
If that read fails the guess stays until the next refresh. A reply to an older stage, sort or filter is dropped.

## One application (`ApplicantDetailScreen`)

`GET /applications/:id` and `/events`; opening it is the team's "viewed" receipt. Who applied (headline, company,
place, years, skills, when and how, expected pay, notice), email / résumé / LinkedIn / profile links, the cover note, an
AI summary when there is one, the **screening answers marked against your bar** (met, below your bar, misses a
must-have, not graded), the **interviews** (when, mode, panel, notes, scorecards; **Reschedule**, **Cancel** (asks
first), and for a round whose time has passed **Mark done** / **No-show**), the **offer** (amount, joining and reply-by
dates, the candidate's note), the team's **notes and rating**, and the **activity** trail. **Next Step** buttons: the
one next step (filled, first), then the other moves forward, **Schedule Interview** and **Make an Offer** (outlined),
**Message** (the thread with the applicant, in the app) and **Reject**, which keep their places.

- *Schedule / Reschedule* (`InterviewSheet`; also Schedule Interview in a row's ⋮, at every stage the website books
  rounds at — Applied, Screening, Interview and Offer, `schedulableStages`): round name, date, time, 30 / 45 / 60 / 90
  minutes, video (link) / in person (address, map link) / phone, notes for the panel, and the panel from
  `GET /team/members` (the booker is ticked); the sheet checks what the API checks and keeps the API's refusal under
  the button with everything typed.
- *Make an Offer* (`OfferSheet`): salary, per year / month / hour, job title, joining date, reply-by date, note; **Save
  Draft** or **Send Offer**. A draft offer has **Send** and **Edit** on its card; a sent offer can be changed but not
  sent twice.
- *Hired* and *Rejected* are final: the API allows no move out of either.

### The one next step (owner, 14 Dec 2026)

The owner, on Build 46: "after clicking move to interview it shows the 'move to offer' option … the next option should
be 'schedule interview'". The filled button is now the one next step, `applicantNextStepOf(stage, interviews,
offers)` (`applicant_next_step.dart`; named apart from the candidate tracker's own `nextStepOf`), not the first move in
`stageMoves`, and `applicantNextStepButtons` puts the card's buttons in order. The website still fills the next stage
(`stageMoves` in `components/ats/applicant/types.ts`); this is the app's own order, and the website is unchanged.

| Stage, and what the page read | Filled, first | Then, outlined |
|---|---|---|
| Applied | Move to Screening | Move to Interview, Schedule Interview, Make an Offer |
| Screening | Move to Interview | Schedule Interview, Make an Offer |
| Applied or Screening, a draft offer | nothing (the offer card has Send Offer, which moves them to Offer) | the stage's moves first, Schedule Interview |
| Interview, no round booked and none held (a cancelled or no-show round counts as not booked, and a round held before the move into Interview as not held) | Schedule Interview | Move to Offer, Make an Offer |
| Interview, a round booked and not yet held (`SCHEDULED` or `RESCHEDULED` with no scorecard, even past its time until marked) | nothing | Schedule Interview first (for another round), Move to Offer, Make an Offer |
| Interview, a round held in the Interview stage (`COMPLETED`, or `SCHEDULED` with a scorecard in, set for no earlier than the move into Interview) and none booked | Make an Offer | Move to Offer, Schedule Interview |
| Interview, a draft offer | nothing (the offer card has Send Offer) | Schedule Interview, Move to Offer |
| Offer, no live offer (none, or declined, withdrawn, expired) | Make an Offer | Mark as Hired, Schedule Interview |
| Offer, an `ACCEPTED` offer | Mark as Hired | Schedule Interview |
| Offer, a `DRAFT` or `SENT` offer | nothing | Mark as Hired, Schedule Interview |
| Hired, Rejected, Withdrawn | nothing | (Message only) |
| Interview or Offer before the page has read the rounds and offers | nothing (never an offer) | as the stage's row, without Make an Offer |

Message and Reject follow in every row. The round and offer statuses are the API's (`InterviewStatus`, `OfferStatus`
in `packages/shared/src/enums.ts`), as the app reads them on `GET /applications/:id`. The API never marks a round done
by itself: a panelist's scorecard leaves it `SCHEDULED`, and one can be filed only once the round has started. So a
`SCHEDULED` round with a scorecard in counts as held (`roundHeld`), as the Hire screens read it (`shownStatus` in
`hire/hire_rules.dart`, only `SCHEDULED`) and the website's interviews page does; the round's own card still shows the
API's status and its **Mark as Done**. A round whose time has passed with no scorecard stays booked: Next Step leads
with Schedule Interview, outlined, and marking it done or a no-show is on the round's card.

A round held before the move into Interview was that stage's round (review, 18 Dec 2026): the API books a round at
Applied and Screening too, and never moves the stage for it. So after **Move to Interview** such a round does not fill
Make an Offer; Schedule Interview is filled and the snack offers it, as the owner's words ask (`roundHeldAtInterview`).
When the application moved into Interview is the latest `STAGE_CHANGE` to `INTERVIEW` in the timeline the page reads
(`GET /applications/:id/events`, `interviewStageSince`); the API's stages only move forward, so there is one. A round
booked at Screening for a time after the move counts once held, and with no such move in the timeline every held round
counts.

After **Move to Interview**, when booking a round is then the next step, the snack "Asha Rao moved to interview."
carries **Schedule** (`detail-moved-schedule`, `persist: false`), which opens the same interview sheet as the button;
with a round already booked the snack has no action, so it never disagrees with the card. The snack belongs to the page
(`ScheduleSnack`, `schedule_snack.dart`): the app's snacks go to one root messenger and follow the reader to the next
screen, so this one goes when the page is left or a page opens over it, and its Schedule acts only while the page is in
front. Every button keeps its key (`detail-move-<STAGE>`, `detail-schedule`, `detail-offer`, `detail-message`,
`detail-reject`); only which one is a `FilledButton` changes.

**The pipeline's row follows the page** (review, 15 Dec 2026). A row's ⋮ lists its entries in the card's order
(`ApplicantRow.menuEntries`: `applicantNextStepButtons` from `applicantRowNextStep`, less Make an Offer, which the menu
does not offer), then **Reject** last: at Interview it reads Schedule Interview, Move to Offer, Reject (before, Move to
Offer, Reject, Schedule Interview); at Applied Move to Screening, Move to Interview, Schedule Interview, Reject; at
Offer Mark as Hired, Schedule Interview, Reject. A move to Interview from the ⋮ gets the same **Schedule** on its snack
(`moved-schedule-<applicationId>`, the row's own interview sheet) when the row has no round to come and no live
offer, and it goes when the list is left or an application opens over it. The row knows only the next round still to
come (`nextInterview`) and the latest offer, never a round already held, so where the page leads with Make an Offer
(a held round) the menu still leads with Schedule Interview, and the list's snack may offer Schedule for someone the
page would offer Make an Offer. A round held before the move into Interview counts on neither, so after a move to
Interview the page and the list's snack both offer Schedule for it (review, 18 Dec 2026).

The Hire dashboard's "Needs you" rows are about applications, rounds and scorecards, not one applicant, and the app
has no review mode, so nothing else offers a next action for an applicant.

What changed on 11 Dec 2026:

- **Next Step:** a rejected applicant has only **Message** (no move, schedule, offer or reject: a rejection is final).
- **Make an Offer** is offered at Applied, Screening, Interview and Offer (`offerableStages`, the website's
  `OFFERABLE_STAGES`), while the application has no live offer (draft, sent or accepted) — one at a time, as before.
  Sending an offer moves the application to Offer from any of those stages.
- **Reject** opens the reject sheet (below); after it, the stage pill reads Rejected, the trail "Moved from screening to
  rejected", and the list's row follows through `onChanged`.
- The trail's auto-archive line reads "Archived automatically: a must-have answer was missed" (the website's).

## The reject sheet (`pipeline/reject_sheet.dart`)

Opened from a row's ⋮ → Reject and from the application's Reject; the website's `RejectDialog` for one person, in the
frame the interview and offer sheets use (`HiringSheetFrame`; the frame's X is Cancel). While the rejection is being
sent the sheet cannot be closed, as the website's dialog cannot (`onClose` is undefined while pending): the X is off,
the back button and a tap outside are refused and a swipe down does nothing, so the API's answer always lands, a
refusal in the sheet and a rejection as the snack.

| Element (key) | Words |
|---|---|
| Heading | Reject Aarav Khanna? |
| Label, then six chips (`reject-reason-<VALUE>`), none picked each time it opens | Reason: Doesn't Meet Must-Haves, Not Enough Experience, Salary Expectation Too High, Location Doesn't Suit, Position Filled, Other |
| Tick, on by default (`reject-send`) | Send Them a Message |
| Label and the message (`reject-message`; 5 lines and up, at most 4,000 characters), shown while ticked | Message, prefilled: "Hi {first name},\n\nThank you for applying for <job>. We’ve decided to move forward with other candidates for this role.\n\nWe wish you the best, and we hope you’ll apply for our future openings." (`<job>` is the job's title, "this job" when unknown; `{first name}` stays as it is, the API puts the candidate's name there) |
| Helper | {first name} becomes each candidate’s name. |
| Button (`reject-confirm`), red, disabled until a reason is picked | Reject (Rejecting… while sent) |
| Refusal (`reject-problem`) | the API's sentence, under the fields; the sheet stays open with everything set |

It sends `PATCH /applications/:id/stage { stage: REJECTED, rejectionReason, message }`; unticked or blank sends no
message (the candidate still gets the bell notice). Afterwards the app says "Aarav Khanna was rejected." The website's
"Now / After 24 hours" and the batches line belong to its bulk rejection, which the app does not have yet.

The six reasons (`RejectionReason`, the website's `ApplicationRejectionReason`): `MUST_HAVES` "Doesn't meet
must-haves", `EXPERIENCE` "Not enough experience", `SALARY` "Salary expectation too high", `LOCATION` "Location
doesn't suit", `POSITION_FILLED` "Position filled", `OTHER` "Other". `label` is the website's sentence case, read on a
rejected row; `chip` is the Title Case the sheet's chips use.

## Words: website → app

| Website (`hiring.json`, `ui.json`) | App |
|---|---|
| `PipelineSummaryStrip.stageNames`: Applied, Screening, Interview, Offer, Hired, Rejected | the same on the tabs, the row and page pills, the trail ("Moved from applied to screening") and the snack ("Aarav Khanna moved to screening.") — `stageWord`. Before 11 Dec the app said "In Review" and "Not Selected". |
| `ApplicantDrawer.moveTo` "Move to screening" | Move to Screening, Move to Interview, Move to Offer, Mark as Hired, Reject (`moveVerb`) |
| `PipelineList.notReviewed` "Not reviewed" | the dot, and "N not viewed" in the header |
| `PipelineList.noReason` "No reason recorded" | No reason recorded |
| `PipelineInner.noApplicantsYet` / `candidatesWhoApplyWillAppear` | No Applicants Yet / the same sentence |
| `PipelineInner.noCandidatesMatchTheseFilters` / `loosenOrClearTheFilters` / `clearFilters` | No Candidates Match These Filters / the same sentence / Clear Filters |
| `StageEmpty.titles.<STAGE>` / `StageEmpty.<STAGE>` | the table above (Screening drops "Drag a candidate here, or") |
| `PipelineInner.rejectOne` "Reject {name}?" | Reject Aarav Khanna? |
| `RejectDialog.reason`, `sendOne`, `message`, `defaultMessage`, `firstNameHint`, `reject` | Reason, Send Them a Message, Message, the same message, the same helper, Reject |
| `hiring.json:92` "Archived automatically: a must-have answer was missed" | the same |

The candidate's own screens (`lib/features/career/**`) keep their words ("In review", "Not selected"), as the
website's candidate pages do.

## Not here yet (packet P19's, which takes these files over)

The website's search, filters beyond rating and Qualified (match, skills, sources, reason), quick views (Not reviewed,
Top matches, Must-haves met, New this week), the Rejected tab grouped by reason, bulk moves and rejections, the
board, review mode, the KPI strips and the header's actions, Previous / Next paging with rows per page. The summary
already carries what most of them need (`views`, `rejectionReasons`, `reachedCounts`, `skills`).

## Owner's choices (built with the recommended answer; the owner may change them)

1. **The "All" tab** stays first (the website shows one stage at a time and opens on the first that holds anyone).
2. **Paging** is the app's View More at the foot, 50 at a time, not Previous / Next with rows per page.
3. **Screening's empty sentence** is "No candidates are in screening. Move one from Applied." (the app has no board
   to drag on).
4. **The reasons' capitals:** Title Case on the sheet's chips ("Doesn't Meet Must-Haves"), the website's sentence case
   where a reason is read in a line ("Position filled").
5. **After rejecting one person** the app says "Aarav Khanna was rejected.", as it confirms every other move (the
   website says nothing).
6. **The one next step** (owner, 14 Dec 2026): at Interview with no round booked, Schedule Interview is filled and Move
   to Offer follows outlined. The owner's words cover only that button order; the rest is the lead's recommended
   extension (15 Dec 2026), built as recommended:
   - a booked round (`SCHEDULED`, `RESCHEDULED`) fills nothing and keeps Schedule Interview first, outlined;
   - a held round (`COMPLETED`) with none booked fills Make an Offer;
   - at Offer, Make an Offer is filled with no live offer, Mark as Hired with an accepted one, nothing with a draft or
     sent one;
   - after Move to Interview the snack offers Schedule.

   Then the builder's own calls, where the brief was silent (recommended; the owner may change them):
   - a draft offer at Interview fills nothing, and before the page is read nothing at Interview or Offer is filled;
   - the snack's Schedule appears only when booking is then the next step (not with a round already booked);
   - a booked round whose time has passed with no scorecard stays booked: Next Step leads with Schedule Interview,
     outlined, and marking it done (which then fills Make an Offer) or a no-show is on the round's card. The other way
     would be to lead with nothing while the only live round is past.

   And the review's (15 Dec 2026), also recommended:
   - a `SCHEDULED` round with a scorecard in counts as held, so Make an Offer is filled once the panel has scored it,
     whether or not someone pressed Mark as Done (the API never marks a round done by itself; the Hire screens and the
     website's interviews page read it the same way);
   - a draft offer at Applied or Screening fills nothing either, so the page never has two filled buttons (the offer
     card's Send Offer is the step, and it moves them to Offer); the stage's move stays first, outlined;
   - a row's ⋮ follows the card's order with Reject last, and a move to Interview from the list offers Schedule too;
   - the snack's Schedule goes with its screen (left, or covered by another page).

   And the second review's (18 Dec 2026), also recommended:
   - a round held before the move into Interview (booked and held at Applied or Screening) leaves Schedule Interview
     filled after the move, with Schedule on the snack, as the owner's words ask; before, it filled Make an Offer. A
     round booked at Screening but held after the move fills Make an Offer. The move's time comes from the timeline;
     with none read, every held round counts, as before.

## Wiring (done in Round 1, 11-15 Dec 2026)

- `/manage/jobs/<id>/pipeline` opens the applicants (`hiringRoutesOf(context).applicants(id)`), and with
  `?applicant=<applicationId>` that applicant over it, as the `application.employer` notice does
  (`openApplicantOverPipeline`); `/applicants` stays an alias. Proved by `test/flows_r1_wiring_test.dart`.
- `test/live/role_company_live_test.dart` reads the count from `pipelineSummary`.
- `FLOW_PARITY.md` closes JOBS-1, JOBS-2 and the pipeline half of JOBS-22.
- An applicant opened from a notice or a link passes no `onChanged`, so the list under it catches up only on pull to
  refresh.

## Proved by

`W` = a widget test, `U` = pure logic, `A` = the API repository over a fake HTTP client, `L` = the real API.

| Control | Proved by |
|---|---|
| Transition table (nothing out of Rejected), schedulable and offerable stages, stage words and move verbs, the six reasons, the summary's parsing, total and guess, the auto-archive line | U `test/pipeline_rules_test.dart`, `test/jobs_employer_rules_test.dart` |
| The four calls: page and limit, `meta`, the row's reason, the summary's filters, the rejection's body (reason, message, blank left out), the job's title, a 400 with the API's sentence | A `test/pipeline_api_test.dart` |
| Tabs and header from the summary (not the loaded rows), View More to the end with no id twice, the no-skip re-read after a move, the summary read again after a move, the title read when none was passed, a summary or list that fails, the eight empty states and Clear Filters, the dot on any unviewed row, a stale reply dropped (a page, the counts and the page read again after a move, each held back and answered last), the pages on show read again while View More or a move happens, Withdrawn never a row | W `test/pipeline_counts_test.dart` (a generated pipeline of 120, `test/pipeline_fakes.dart`) |
| No ⋮ on a rejected row and its reason line, the application's Next Step for a rejected applicant, the reject sheet (words, order, disabled Reject, tick, message, helper), what it sends (reason, message, unticked, edited), a refusal kept in the sheet, the sheet held open while a rejection is sent (X, a tap outside, a swipe, back), Make an Offer from Applied, the stage words on tabs, menu, snack and trail | W `test/pipeline_reject_test.dart`, `test/jobs_applicants_test.dart` |
| The one next step: every stage and round and offer case (a scored round held, a draft offer at every stage), before the page is read, the card's order and its one filled button, Schedule from the card and from the snack after Move to Interview (and none with a round booked), the snack gone once the page is left or covered, a round marked done filling Make an Offer, a round held at Screening leaving Schedule Interview filled (and on the snack) after Move to Interview, one booked at Screening and held after the move filling Make an Offer, when Interview began (`interviewStageSince`), the table's first move kept apart from the filled button; the row's rule, its ⋮ in the card's order with Reject last, the list's Schedule snack and its going when an application opens | U+W `test/applicant_next_step_test.dart`, U `test/pipeline_rules_test.dart` |
| The pipeline over the real API: counts from the summary, paging, a rejection with a reason and a message, the move back refused | L `test/live/jobs_employer_live_test.dart` (the pipeline groups; `tool/seed/career.ts` puts `box-leela` back in Applied) |
