# Become a mentor (and "My mentor profile")

Code: `lib/features/become_mentor/` (the pitch page in `pitch/`). Since 11 Dec 2026 the page is the website's 7 Dec redesign and the pitch page is new: see "11 Dec 2026" at the end, which wins over the older sections where they differ. Tests: `test/become_mentor_redesign_*_test.dart` and `test/become_mentor_pitch_test.dart` (11 Dec), `test/become_mentor_rules_test.dart` (the ported shared rules, one pinned sentence per rule, and the API's shapes), `test/become_mentor_test.dart` (a widget test per control, over `test/become_mentor_fakes.dart`, a stateful fake in the real shapes), `test/live/become_mentor_live_test.dart` (the local API, as Kiran). Doc written 26 Oct 2026. No design PNG exists for these screens: they are built in the visual language of the mentoring screens (`lib/features/mentorship_my/widgets/kit.dart`), flows first.

## The screen

`BecomeMentorScreen` is the website's `/mentorship/become-a-mentor`: titled "Become a mentor" until the member has a profile, "My mentor profile" after. It is one scrolling page of read-only cards, each edited in a bottom sheet from its button, with the application on top.

Two halves, as the website says out loud. The **person's** half (photo, current role, years, languages, career history) is the member's own ICR profile, so a change here shows on their profile too; the **mentoring** half is the mentor profile (`PUT /mentorship/mentors/me`, a partial patch: only what a sheet sends is written, and the first save creates the DRAFT).

| Block | Holds | Sheet |
| --- | --- | --- |
| Banner | Where the application stands, one line (see "Statuses") | none |
| Your application | Progress bar and steps, "Still needed to submit" (each line opens the sheet that fixes it), the code of conduct agreement, Submit | the code of conduct |
| Profile photo | The member's photo | `PhotoSheet` |
| Role and experience | Current role, years in the profession | `IntroForm` |
| Languages | Up to 8 | `LanguagesForm` |
| Career history | Roles, newest first | `ExperienceForm` (add, edit, remove) |
| How you mentor | The bio, plain paragraphs stored as HTML | `BioForm` |
| Expertise | Areas (the 24 competency domains) and topics | `ExpertiseForm` |
| Certifications on your card | Picked from the credentials the member holds | `CertificationsForm` |
| Who you mentor | Audiences and the roles you can help people reach | `AudienceForm` |
| Availability | Capacity, how you meet, cadence, "when you're free" | `AvailabilityForm` |
| Weekly hours | The windows a mentee can book from | `WeeklyHoursForm` |
| Mentor training | Required modules, shown only when the API has some | none (website handoff) |
| Supporting documents | Evidence for the review team (a profile must exist) | `DocumentForm` |
| Your listing | "Accepting new requests", View public profile, Withdraw | confirm dialog |

## Wiring (for the lead)

```dart
// 11 Dec 2026: the pitch page, the website's /become-a-mentor ("Why mentor on ICR"); its "Become a Mentor" opens the form
openBecomeMentorPitch(context, links: ..., onBack: ...);
BecomeMentorPitchScreen({repository, links, onBack, onBecomeMentor});   // repository and onBecomeMentor are test seams

// Pushed from "Apply as Mentor" / the profile drawer / the Mentorship tab's Become a mentor band
openBecomeMentor(context, onOpenMentor: ..., onBell: ..., onOpenWebsite: ..., onOpenConversation: ...);

BecomeMentorScreen({
  onBack, links, repository,                 // repository is a test seam
  onOpenConversation, onOpenMentor, onBell, onOpenWebsite,   // each optional, each has a working default
  pickPhoto = pickPhotoFromDevice, pickDocument = pickEvidenceFromDevice,   // test seams (file_picker by default)
})
```

`links` is the `MentorshipLinks` of `lib/features/mentorship_my/mentoring_links.dart`; the four named callbacks are folded over it with `MentorshipLinks.resolve`. Used here: `onOpenMentor(context, mentorProfileId)` ("View public profile" of a listed mentor; default: the in-app profile route), `onBell(context)` (default: the website's `/notifications`), `onOpenWebsite(context, path)` (the training modules and the credentials page, below; default `openSitePage`). `onOpenConversation` is accepted for the family of screens but nothing on this screen opens a thread. Nothing in `lib/app.dart`, the shell or `pubspec.yaml` was touched.

## Endpoints used

| Call | For |
| --- | --- |
| `GET /mentorship/mentors/me` | The profile. **200 with an empty body** when the member has none: read as "no profile" |
| `PUT /mentorship/mentors/me` | Every mentoring sheet; the first one creates the DRAFT. `null` clears a scalar, `[]` a list |
| `POST /mentorship/mentors/me/submit` | Submit / resubmit |
| `DELETE /mentorship/mentors/me` | Withdraw (a soft delete: a later save revives it as a DRAFT, never as the status it left with) |
| `PATCH /mentorship/mentors/me/visibility` | "Accepting new requests" on its own |
| `PUT /mentorship/mentors/me/availability` | Weekly hours, replace-all (`blocks: []` clears) |
| `GET /mentorship/mentors/me/readiness` | The gates: code of conduct, training, renewal |
| `GET /mentorship/code-of-conduct`, `POST /mentorship/mentors/me/code-of-conduct {version}` | Read and agree (the API refuses a version that is not current) |
| `GET/POST/DELETE /mentorship/mentors/me/documents[/:id]`, `POST /uploads?purpose=mentor-screening` | Evidence |
| `GET /users/me/profile`, `PATCH /users/me` | The person: role, years, languages, photo (`avatarUrl`, `''` clears it) |
| `POST /uploads?purpose=avatar` | The photo's file |
| `GET /profile/experience`, `PUT /profile/experience {rows}` | Career history; the whole list is saved |
| `GET /credentials/me` | The credentials a card may show (never a rejected one, never one with no short code) |
| `GET /job-titles` | ICR's job titles, offered as suggestions for a role (any text is accepted) |
| `GET /profile/education`, `/profile/career-breaks`, `/profile/links` and the profile's writes (`PATCH /users/me`, `PATCH /users/me/resume`, `PUT /profile/experience`, `PUT /profile/education`, `PUT /profile/career-breaks`, `PATCH /profile/links`, the phone OTP pair, `POST /uploads`) | 11 Dec 2026: Profile Information, read and written by the profile's own `MyProfileController` and sheets through `ApiAccountRepository` (no repository code added here) |
| `GET /mentorship/public-stats` | 11 Dec 2026, the pitch page: the live figures (shown only while `listedMentors > 0`) |
| `GET /mentorship/mentors?limit=6&sortBy=rating&sortDir=desc` | The pitch page's Mentors on ICR (`data[]`: `id`, `user{firstName, lastName, avatarUrl}`, `headline`, `competencies`, `certifications`, `city`, `rating`, `ratingCount`) |
| `GET /mentorship/testimonials` | The pitch page's What ICR Mentors Say |

Every shape was checked against a real call as Kiran (and Anand for a listed profile) before the models were written; the fixtures in `test/become_mentor_fakes.dart` are those shapes.

## The rules: ported, and proved against the API

`become_mentor_rules.dart` is a port of `packages/shared/src/mentor-rules.ts` (`mentorProfileProblems`, `mentorPersonProblems`, `htmlToPlainText`) with each sentence taken from the shared catalogue's `validation.mentor.*`, and of the profile rules a role and the intro use (`experienceProblems`, `yearsProblem`, `designationProblem`). Saving a draft applies only the limits; `forSubmit` adds what review needs. `test/become_mentor_rules_test.dart` pins every sentence (bioNeeded, bioMore with its count, bioTooLong, competenciesMax, competenciesNeeded, topicsMax, audienceNeeded, targetRolesMax, availabilityNoteMax, avatarNeeded, roleMax, roleMin, roleNeeded, yearsRange, yearsNeeded, languagesMax, languagesNeeded, experienceNeeded, and the role rules), the boundary of each limit, and the field each problem names.

**The live test proves the port is right, not just self-consistent:** it walks a draft through every state and asserts `controller.needed` equals the API's own `readiness.blockers` (less the two gates), line for line and in order, after the first save, after the person's half, after the bio, after expertise and audience (empty list: ready), and after removing the photo. It also asserts the API's submit refusal contains every line the checklist names.

## What each control does, and what proves it

W = `test/become_mentor_test.dart` (widget), R = `test/become_mentor_rules_test.dart`, L = `test/live/become_mentor_live_test.dart` (the local API as Kiran; every write undone).

| Control | What it does | Proved by |
| --- | --- | --- |
| First view (no profile) | Draft banner, "0 of 3 steps done", one line per thing needed, Submit disabled with its reason, no documents or listing card, nothing read that needs a profile | W "sees where to start…", "a missing photo is the first thing needed"; L "the reads parse…" |
| A checklist line | Opens the sheet that fixes it (photo, role/years, languages, role, bio, expertise, audience, availability, certifications; training goes to the module) | W "a line of the checklist opens the sheet…", "unfinished training…", "a module opens in the learning centre…" |
| Load failure, Try again, pull to refresh, bell | Says why and asks again; re-reads everything; opens notifications | W "a load that fails…", "pulling down reads it all again", "the bell…" |
| How you mentor | Plain paragraphs to `<p>` HTML (`&`, `<`, `>` escaped); "N of the 100 characters needed"; over 20,000 refused before sending; emptied sends `null`; a refusal keeps the sheet and what was typed | W "How you mentor" ×5; R bio and limit tests; L "each section saves…", "the limits are the API's too…" |
| Expertise | Search and choose from the 24 domains, at most 12 (the 13th does nothing); topics typed, duplicates ignored, at most 12, removable | W "Expertise" ×3; L "each section saves…" |
| Who you mentor | Audience boxes kept in enum order; roles from ICR's titles or typed, at most 8 | W "Who you mentor" ×2; L "each section saves…" |
| Availability | Capacity 1 to 10, modes, cadence (tap again to clear: sent as `null`), note ≤ 280 (refused with the API's sentence) | W "Availability" ×3; L "each section saves…", "the limits…" |
| Weekly hours | Windows per weekday as 30-minute steps to minutes after midnight; Monday-first list; end after start and no overlap on a day (the API's own sentences, checked first); at most 21; not available before a profile exists | W "Weekly hours" ×4; L "weekly hours…" |
| Certifications | Picked from held credentials (verified marked), never typed; a code no longer held stays visible, blocks the save and is removed first; "Manage my credentials" opens `/profile?tab=credentials&code=1` | W "Certifications" ×3; L "the limits…" (`NOTMINE` refused) |
| Role and years | `PATCH /users/me`; 2 to 100 characters, whole years 0 to 60; blank role and years clear them; title suggestions | W "Role and experience" ×4; R; L "the person's own half…" |
| Languages | Suggestions or typed, ≤ 40 characters each, at most 8 | W "Languages" ×2; L "the person's own half…" |
| Career history | Add, edit, remove a role; every rule's sentence under the form; the whole list is saved; an edited role keeps its linked company page, employment type and industries (the page's company link is dropped when the organisation changes) | W "Career history" ×5; R role rules; L "the person's own half…" |
| Photo | Pick, upload (`purpose=avatar`), save as the photo; remove; > 5 MB refused before sending; backing out sends nothing; an upload the API refuses says why | W "The photo" ×5; L "a photo is uploaded…" |
| Code of conduct | The checkbox agrees to the current version (creating the empty draft first when there is none); the whole code can be read and agreed in the sheet; a stale version is refused in the API's words; the box waits for the code to load | W "The code of conduct" ×4; L "the code of conduct…" |
| Submit | Enabled only when nothing is needed and the code is agreed; goes to review (banner changes, button goes); the API's refusal is shown and the draft stays | W "Submitting" ×3; L "submitting…" |
| Statuses | See below | W "Where the application stands" ×5; R `MentorStatus` |
| Training | Progress and each module, Enrol / Open on the website, blocks the submit until done | W "Mentor training" ×4; R readiness shapes |
| Documents | Pick a PDF or picture ≤ 10 MB, upload (`purpose=mentor-screening`, private), attach with a kind and label; only a pending one can be removed; a rejected one shows the reviewer's note; 12 at most | W "Supporting documents" ×5; L "supporting documents…" |
| Accepting new requests | Switch, on its own (`PATCH …/visibility`) | W "Your listing"; L "accepting new requests…" |
| Withdraw | Confirm, then the profile is gone and the page starts again; the API's refusal while mentorships are under way is shown | W "Your listing" ×2; L "submitting…" (withdraw and revive), "a mentor with mentorships under way…" (Anand: refused, nothing changed) |

## Statuses

Draft: "Draft - not yet visible" with Submit. Pending (awaiting review): the vetting line, no Submit. Approved (Listed): "Members can find you in the directory…", "View public profile" (`onOpenMentor`), no Submit; when `renewalDue`, a callout with the expiry date. Paused (by ICR): hidden from the directory, mentorships unaffected. Rejected (Not approved): the reviewer's `reviewNote` **verbatim** (or "The review team asked for changes."), and "Resubmit for review".

## What the API cannot do, and what the screen does

* **Documents are not on the website's composer** (only the review console reads them), but the API takes them from the mentor (`POST me/documents`), so the app offers them as optional evidence, uploaded through `file_picker`.
* **Training enrolment** has no endpoint here: a module is opened in the learning centre (below).
* **The code of conduct agreement is kept on the profile row** and cannot be taken back: a withdrawn-and-revived profile still carries it, and the live tests read the state rather than assume it.
* **A withdrawn profile keeps its old fields** (the revive only resets status and review note), so the live tests empty every field before withdrawing.
* **A file that was uploaded cannot be deleted** (no endpoint): the live tests leave two tiny files per run in `backend/uploads` (one picture, one PDF) and say so.

## Handoffs to the website, and why

* **Mentor training modules** (`/learning/professional-development/<code>`): the Learning Center's own screens belong to the learning feature.
* **Manage my credentials** (`/profile?tab=credentials&code=1`): the credentials editor belongs to the profile feature (not built in the app yet).

Nothing is paid here; there is no other handoff.

## Backend requests

None. Everything the flow needs exists and was exercised.

## Seed

No change: `tool/seed/mentoring.ts` already makes `mentoring.kiran@design.icr.test` ("has not applied to mentor", with a seeded photo, no role, years, languages or history) and Anand (a listed mentor with live pairings, for the withdrawal refusal and the parser check). The live tests leave Kiran as the seed does: no profile, no role or years or languages, no history, the seeded photo.

## Left

* The weekly-hours editor is also where the mentor desk edits hours; this screen's copy is for applicants and for reaching the same editor from the application. The desk (a separate folder) has its own.
* Credentials, education, links and career breaks are the profile feature's, not edited here (only the career history a mentor card needs).
* No pixel matching (the owner postponed it): sizes follow the mentoring screens' scale.

## 6 Nov 2026: aligned to the website on main (who, statuses, the declaration, the session)

Read against `frontend/src/lib/permissions.ts`, `app/(app)/mentorship/become-a-mentor/page.tsx`, `components/mentorship/composer/*`, `packages/shared/src/mentor-rules.ts` and `UpsertMentorProfileDto` / `SubmitMentorProfileDto` / `submitMine`. What changed here:

* **Who may open it.** The website's `RequireMember` refuses only ICR's operator (`OPERATOR_ROLES` = `SUPER_ADMIN`); every other role may apply (`LEARNING_ADMIN` and `PARTNER_ADMIN` included). The screen now shows the operator "Access denied" with the website's sentence and reads nothing. `canOfferToMentor` in `session_user.dart` already matched the website (visitor: yes; member: not the operator, `mentorStatus == null`, not `mentorsSomeone`); `test/mentorship_test.dart` now pins its truth table, and that the Mentorship landing's band and empty-state "Apply as Mentor" are shown only when it is true.
* **The one declaration (replaces the separate "agree" tick).** While the application can be sent (draft, or not approved) the code of conduct is one tick beside Submit, worded as the website words it ("I confirm these details are true, and I have read and accepted the ICR Mentor Code of Conduct (version N) and agree to comply with applicable ICR mentoring policies."). It waits until nothing is needed, is **not written** when ticked, and is sent with Submit (`POST /mentorship/mentors/me/submit {conductVersion}`), so the acceptance and the submission are one write; it is cleared once sent and stays ticked after a refusal. A sent-back application is declared again even when the code is already on record. The sheet's "I agree" ticks the same declaration. Only a listed, paused or waiting mentor behind on the current code gets the old behaviour: the tick records the agreement at once (and a renewal is that tick). Once agreed, "Code of conduct" + "Accepted · version". Hints under Submit are the website's: "Finish the items above to submit." / "Tick the declaration to submit." / "Your tick is recorded when you submit."
* **The session follows the profile** (`useSyncMentorStatus` and the refresh after save/submit): the first save (which creates the DRAFT), a submit and a withdrawal refresh `/auth/me`, and opening the page refreshes it once if a reviewer moved the status elsewhere, so the drawer's doors ("Become a mentor" / "My mentor profile" / the mentor desk) and `canOfferToMentor` catch up.
* **Copy** now byte-for-byte the website's: "Draft · not yet visible" (a middle dot), the renewal callout (title "Your listing is due for renewal", the date as "10 Nov 2026", and "...to stay on the directory." when there is no date), the certifications card's three empty states ("None of your credentials has a short code yet...", "Record a certification under your credentials...", "Optional. Show the certifications you hold...") with "Manage my credentials" where there is nothing to pick.
* **Rules.** `become_mentor_rules.dart` was checked sentence by sentence against `validation.mentor.*` (18 of the 19 keys, all identical; `meetingLink` is the mentor desk's field) and limit by limit against `MENTOR_PROFILE_LIMITS` / `PERSON_PROFILE_LIMITS`; no change was needed.
* Stale lines above, superseded: Availability has no "Capacity" (the portal retired the mentee limit on 27 Oct 2026; the sheet already had none); "Code of conduct" and "Submit" rows and the Statuses paragraph read "Draft - not yet visible" and a tick that agrees at once: see the first bullets here.
* **Not on the website's composer, kept here:** Weekly hours, Supporting documents and Your listing (accepting requests, withdraw) are the app's own additions (the website has hours and the visibility switch on the mentor desk, and no mentor document upload and no withdrawal button at all, though the API takes both); and the person's half lacks the website's name, location, Education and Contact cards (they are /profile's). Whether to keep or drop the app-only cards is the owner's call.

## 9 Nov 2026 (bug sheet #39): the details first, then the application

The owner: "first it should ask the user to fill the details and then show what is completed or pending". `BecomeMentorScreen` now orders the page: the intro line, the status banner (Draft · not yet visible / Under review / Live…), the renewal callout when due, **Your ICR profile** and **Mentoring** sections to fill, then **Review and submit** — the application card (`_ApplicationCard`: the three steps, what is still needed with a tap to each fix, the code of conduct tick and Submit for review), then the footer. Nothing in the card changed; only its place.

## 13 Nov 2026: copy refined to the client's standard

The client asked for the on-screen text to be refined "crisp, for global standard", in the style of the wording they marked up for sign-in and Settings. Wording only: no layout, colour or behaviour changed. Names of things a person taps or reads as a label are in Title Case; sentences are in sentence case with a full stop; no dash is used as punctuation; "pick" and "tick" read "select", "is told" reads "is notified", "show up / land here" reads "will appear here", and a load that fails reads "Unable to Load …". The title of an empty state or an error block is a heading (Title Case, no full stop: "No Purchases Yet", "Unable to Load Mentors"); the line under it is a sentence. The retry button reads **Try Again**.

* This supersedes "Copy now byte-for-byte the website's" (6 Nov) for the strings in the table: the hints under Submit, the rule sentences and the section names now differ from the website's by the client's style.
* Left as they are: the declaration and the code of conduct sheet (legal wording: "I confirm these details are true…", "Your Commitment as an ICR Mentor", "Mentor Declaration", "I Agree"), the operator's "Access Denied" sentence, "Draft · not yet visible", "Your listing is due for renewal", the certifications card's three empty states, the competency, language and audience option values (stored; only the audience labels shown are Title Case), "Organisation" in a career role (a past employer need not be a company on ICR), and example hints.

| Old | New |
| --- | --- |
| from your certifications — no longer on your profile. | from your certifications (no longer on your profile). |
| ICR review — in progress | ICR Review (In Progress) |
| The code of conduct has not loaded yet — try again in a moment. | The code of conduct has not loaded yet. Try again in a moment. |
| It is how mentees find you. Up to | This is how mentees find you. Up to |
| Happy to talk about | Conversation Topics |
| Concrete conversations, e.g. “Managing your first team”. Up to | Specific topics, for example “Managing your first team”. Up to |
| Type a topic | Enter a topic |
| Pick everyone you are happy to hear from. | Select everyone you are willing to mentor. |
| Pick from the list or type your own. Up to | Select from the list or enter your own. Up to |
| Pick or type a role | Select or enter a role |
| How you'll meet | Meeting Modes |
| Preferred cadence | Preferred Meeting Frequency |
| When you're free | Availability Note |
| That is {…} windows. Keep it to {…}. | You have {…} windows. The maximum is {…}. |
| is no longer on your profile — remove it to save. | is no longer on your profile. Remove it to save. |
| are no longer on your profile — remove them to save. | are no longer on your profile. Remove them to save. |
| — the most your mentor card shows. | . This is the most your mentor card shows. |
| Studying, or under two years in | Studying, or under two years of experience |
| That file is too big. Choose one under | The file is too large. Choose one under |
| Just the job title. | Job title only. |
| Type a language | Enter a language |
| What you did (optional) | Description (Optional) |
| Evidence for ICR's review team: a certificate, proof of where you work, a reference. A PDF or a picture, under 10 MB. | Evidence for ICR's review team, such as a certificate, proof of employment or a reference. A PDF or an image, under 10 MB. |
| What it is | Document Type |
| A label (optional) | Label (Optional) |
| The file | File |
| “How you mentor” is too long — keep it under 20,000 characters. | “How You Mentor” is too long. Keep it under 20,000 characters. |
| Say a little more about how you mentor — at least {…} characters ({chars} so far). | Describe how you mentor in at least {…} characters ({chars} so far). |
| Tell mentees how you mentor — at least {…} characters. | Describe how you mentor in at least {…} characters. |
| Add at least one area of expertise — it is how mentees find you. | Add at least one area of expertise. This is how mentees find you. |
| Keep “Happy to talk about” to | Keep “Conversation Topics” to |
| Keep “When you're free” to | Keep “Availability Note” to |
| Add a profile photo — it is the first thing a mentee sees. | Add a profile photo. It is the first thing a mentee sees. |
| characters — just the job title. | characters. Enter the job title only. |
| minCareerYear} on. | minCareerYear} onwards. |
| The start date can’t be in the future. | The start date cannot be in the future. |
| Add when this role ended, or tick “I work here now”. | Add when this role ended, or select “I Work Here Now”. |
| The end date can’t be in the future. If you still work here, tick “I work here now”. | The end date cannot be in the future. If you still work here, select “I Work Here Now”. |
| Couldn't load your mentor profile | Unable to Load Your Mentor Profile |
| Give an hour a month, and someone gets to skip a mistake you already made. | Give an hour a month to help someone learn from your experience. |
| Mentor approval runs for two years. Tick the code of conduct agreement in Your application to stay | Mentor approval runs for two years. Select the code of conduct agreement in Your Application to stay |
| Sent to the ICR review team — we will let you know when your profile is live. | Sent to the ICR review team. We will notify you when your profile is live. |
| Worried about something in a mentoring relationship? You can raise it with ICR from any pairing, and | If you have a concern about a mentoring relationship, you can raise it with ICR from any mentorship. |
| the other person is never told. | The other person is never notified. |
| Not added yet — needed to submit. | Not added yet. Required to submit. |
| The languages you can mentor in — add at least one to submit. | The languages you can mentor in. Add at least one to submit. |
| Mentees read this first — at least | Mentees read this first. At least |
| None yet — add at least one to submit. | None yet. Add at least one to submit. |
| no longer on your profile — remove | no longer on your profile. Remove |
| Not chosen yet — needed to submit. | Not selected yet. Required to submit. |
| Cadence | Meeting Frequency |
| Save any section above first: your hours belong to your mentor profile. | Save any section above first. Your hours belong to your mentor profile. |
| No weekly hours set: a mentee asks you for a time instead of picking a free one. | No weekly hours set. A mentee asks you for a time instead of selecting a free one. |
| Short modules on how ICR mentoring works — boundaries, feedback, and what to do when something goes wrong. Finish them before your profile goes to review. | Short modules on how ICR mentoring works: boundaries, feedback, and what to do when something goes wrong. Complete them before your profile goes to review. |
| Optional evidence for ICR's review team: a certificate, proof of where you work, a reference. | Optional evidence for ICR's review team, such as a certificate, proof of employment or a reference. |
| Attached. ICR's review team will read it. | Attached. ICR's review team will review it. |
| Hidden: you are not taking new requests. | Hidden. You are not taking new requests. |
| You cannot withdraw while a mentorship is under way: pause your profile instead. | You cannot withdraw while a mentorship is in progress. Pause your profile instead. |
| A member of the ICR team is reading your profile. We vet mentors because your name will carry the | A member of the ICR team is reviewing your profile. We review every mentor because you represent the |
| association's to someone early in their career. | association to someone early in their career. |
| Review usually takes a couple of days. | Review usually takes a few days. |
| Still needed to submit | Required to Submit |
| Still missing from your card | Missing from Your Card |
| Finish the items above to submit. | Complete the items above to submit. |
| Tick the declaration to submit. | Select the declaration to submit. |
| Your tick is recorded when you submit. | Your acceptance is recorded when you submit. |
| Type and press Add | Enter and select Add |
| That is the most you can add ({…}) | Maximum reached ({…}). |
| Nothing matches. | No matches. |
| {…} of {…} chosen: the most you can pick. | {…} of {…} selected. This is the maximum. |
| {…} chosen, up to {…}. | {…} selected, up to {…}. |
| Buttons, headings, tabs, chips, field labels and status names to Title Case: 85 strings | e.g. "Your profile" → "Your Profile"; "Code of conduct" → "Code of Conduct"; "Mentor training" → "Mentor Training" |

## 7 Dec 2026: the listing wording finished

After icr-mobile PR #15 ("List My Profile", no ICR review), the hints and labels it left still said "submit" or
"Your". Now as the website's application card (`mentee.json`, 1 Dec 2026) and the mentoring design's screen 15
(`docs/mentoring/MENTORING_SIDES.md` §5.3):

| Old | New |
| --- | --- |
| Check and Submit | Check and List |
| Your Application (the card, and the renewal callout's "in Your Application") | My Application |
| Your Profile (the first step) | My Profile |
| Required to Submit | Required to List My Profile |
| Missing from Your Card | Missing from My Card |
| Complete the items above to submit. | Complete the items above to list your profile. |
| Select the declaration to submit. | Select the declaration to list your profile. |
| Your Listing | My Listing (design 15) |
| Mentees can find you and ask. (on a profile not listed yet) | Mentees can find you and ask once your profile is listed. (design 15; a listed one keeps the old line) |
| Your profile goes live as soon as you submit. Your acceptance is recorded with it. | Your profile goes live as soon as you list it. Your acceptance is recorded with it. (design 15 and SCR §15, beside "List My Profile"; integration, 8 Dec) |
| Your ICR Profile (the first group heading) | My ICR Profile (the owner's "My"; integration, 8 Dec) |
| "Not Checked Yet" on a document, amber | "Not Checked Yet", grey (design 15: a plain state, since no ICR review is promised; integration, 8 Dec) |

Kept: the fields' own "Required to submit." lines (the website keeps them). Tests: `test/become_mentor_test.dart`;
golden `become_mentor_list.png` (the end of the page with a complete draft and the declaration selected,
`test/golden/find_mentors_search_golden_test.dart`).

## 9 Dec 2026: My Listing sits as design 15

The Accepting New Requests switch starts 2 dp under "My Listing" (`SectionCard(gap: 2)`; every other card keeps 8) and is a dense row (`dense: true`, 64 dp, its words in the middle), so the two lines start about 35 dp apart, as design 15 draws them. They were 44 dp apart on the device and in `become_mentor_list.png`. Test: `test/become_mentor_test.dart` ("the switch sits close under the title, in a dense row"). Golden regenerated (9 Dec): `become_mentor_list.png` (about 34 dp from title to switch; the card is 14 dp shorter, so the page above it, shown scrolled to its end, sits 14 dp lower).

## 9 Dec 2026: after the review and the device re-check

* The sheet that Role and Experience opens (also the Mentor Dashboard's "State your years of experience") is headed **My Role and Experience**. It read "Your Role and Experience"; the member's own things on the mentoring screens say "My", as My ICR Profile, My Listing and My Application on the page behind it do. Test: `test/become_mentor_test.dart` ("review D5…").
* Left for the owner: when the switch's sentence under My Listing takes two lines ("Your profile is hidden. Existing mentorships are unaffected." always does on a phone; the draft's sentence does at 390 dp and below), the row centres its words, so they start about 28 dp under the title, against about 34 dp for one line. Design 15's own tile (64 dp, its words in the middle) gives about the same 28 dp, so the app follows the design's construction; a fixed inset would hold 35 dp in both states if the owner prefers it.
* No golden moved.

## 9 Dec 2026: "My" on the rest of the page (owner)

| Was | Now |
| --- | --- |
| Unable to Load Your Mentor Profile | Unable to Load My Mentor Profile |
| Your Commitment as an ICR Mentor (the code of conduct sheet's subtitle; the website's dialog says "Your") | My Commitment as an ICR Mentor |
| Withdraw Your Mentor Profile? (the withdraw dialog) | Withdraw My Mentor Profile? |

The member's own things say "My" on every mentoring screen (the owner's answer to the review's C5), as My ICR Profile, My Listing, My Application and My Role and Experience already did; this replaces the 13 Nov note that kept the code of conduct's "Your Commitment as an ICR Mentor". Sentences keep their "Your" ("Your profile is live. …"; the renewal callout's first line, kept here as "Your listing is due for renewal", is read as the heading it is since the afternoon: the last section). Tests: `become_mentor_test.dart`. No golden moves: `become_mentor_list.png` draws none of these.

## 9 Dec 2026: My Listing's switch row on fixed insets (owner)

The owner chose the fixed inset left open above: the Accepting New Requests row is no longer a list tile, which centres its words, but the same parts on fixed insets (`MergeSemantics` around an `InkWell` keyed `visibility`, the words 15 dp into the row and 14 dp above its foot, the `Switch.adaptive` beside them in `ExcludeFocus`, one tap target as `SwitchListTile` builds it). Its words now start 35 dp under the title's whether the sentence under them takes one line or two (they were about 34 and 28 dp); with one line the row is design 15's 64 dp, and a second line grows it downward. The row still starts 2 dp under the title (`SectionCard(gap: 2)`). Test: `test/become_mentor_test.dart` ("the switch row's words start 35 dp under the title, whether its sentence takes one line or two (design 15)"), in place of "the switch sits close under the title, in a dense row". Golden regenerated (9 Dec, by the integrator): `become_mentor_list.png`. At its 411 dp the draft's sentence takes one line, so the card keeps its height: "Accepting New Requests" sits 1 dp lower (35 dp under the title's top, from 34) and the sentence 2 dp nearer it, as design 15 draws them. The two-line case is held by the widget test.

## 9 Dec 2026, afternoon: after the review and the device check

* **The renewal callout's first line is a heading: "My Listing Is Due for Renewal".** It is the website's alert title (`yourListingIsDueFor`, "Your listing is due for renewal"), drawn on the website as the alert's heading, so under the app's words rule it is Title Case and says "My" for the member's own listing. The sentence under it is unchanged. Test: `test/become_mentor_test.dart` (the renewal callout), which failed first on the old line.
* **The Accepting New Requests row is the kit's `SwitchRow`** (`lib/features/mentorship_my/widgets/kit.dart`), the same parts on the same insets as the section above, now shared with the Mentor Dashboard's "Let Members Find Me" (`mentor_desk.md`), so the one control sits alike on both screens. Its key (`visibility`), words and behaviour are unchanged, and `become_mentor_list.png` did not move.

## 11 Dec 2026: the website's 7 Dec redesign, and the pitch page (MENT-1, MENT-2, MENT-3)

The reference is the website on origin/main c6714477. Its 10 Dec change (f86591ce) took "How It Works" and "Check & list" out of the page's head, so neither is built here. Nobody at ICR reviews a profile since 30 Nov 2026: Submit lists it, PENDING only means ICR is holding it, and no sentence on the page promises a review ("taking a look", "ICR is checking").

### The page, top to bottom (the website's order; its right rail falls under everything on a phone)

| # | Part | Keys |
| --- | --- | --- |
| 1 | The head: where the profile stands as a dot and a word (Draft, Being Checked, Listed, Paused, Turned Down; a tap says what it means), "View Public Profile" once listed, ICR's note once turned down. The old banner is gone. | `status-line`, `view-public`, `review-note` |
| 2 | "My Listing Is Due for Renewal", when due (words unchanged) | `renewal` |
| 3 | The profile's own head (`MentorPersonHero` around the profile's `ProfileHeader`): cover, photo, name, headline, place, years in the profession, Contact Information. No "Joined" (owner question Q3). | `mentor-hero`, the profile's `profile.*` keys |
| 4 | **Profile Information**, with "Open My Profile" (`/profile`): Experience (with Career Break), Education, Languages, Contact and Links | `group-profile`, `open-my-profile` |
| 5 | **Mentoring Preferences**: Mentoring Approach (four lines, then "View More"), Areas of Expertise, Featured Certifications, Preferred Mentee Groups, Mentoring Availability, Weekly Hours (the app's), Mentor Training (only when ICR asks for some, with "N of M Complete") | `group-mentoring`, `card-<section>`, `bio-more`, `training-bar` |
| 6 | Supporting Documents and My Listing, the app's own (My Listing lost "View Public Profile" to the head) | `card-documents`, `card-listing`, `visibility` |
| 7 | **My Application**: its standing on the title line ("Not Started" with no profile), the steps bar with "2 of 3" (a screen reader says "2 of 3 steps completed"), "Still Needed to List My Profile" or "Still Missing from My Card", the code of conduct ("Accepted · 2026.2" once agreed), Submit | `application`, `application-status`, `steps-bar`, `steps-done`, `conduct-accepted`, `submit` |
| 8 | "Worried about something in a mentoring relationship? You can raise it with ICR from any pairing, and the other person is never told." The link opens `/mentorship/my`. | `raise-line`, `raise-concern` |

An empty section shows only its "+ Add" on its title line; a filled list section shows + and a pencil, a filled single section only the pencil. The three app-only hints under Submit are gone (owner question Q2); the only hint left is the website's, for a turned-down profile that is ready again. After a submit that does not list the profile at once: "Thank you. Your profile is not listed yet. We will let you know as soon as it is."

### Profile Information is the profile's own

The half is read by the profile's `MyProfileController` and edited in the profile's own sheets, so a change here is a change on `/profile` and the other way round. After each save the page reads the person again for the checklist (`BecomeMentorController.reloadPerson`).

| Control | Sheet | Saved message |
| --- | --- | --- |
| Cover, photo | `showCoverSheet`, `showPhotoSheet` | |
| Edit Intro (also the checklist's role and years line, `FixTarget.intro`) | `showIntroSheet` | "Intro saved." |
| Experience add and edit (`FixTarget.experience`), Career Break | `showExperienceSheet`, `showCareerBreakSheet` | "Experience saved.", "Career break saved." |
| A gap in the career history: My Profile's own row (`CareerGapRow`, `account/profile/career_gap_row.dart`, since 18 Dec, Round 1 review X7): "A gap of …", the dates with an em dash, Add a Career Break, Add a Role, and for a gap running up to today Ready for My Next Role (only while acting as a person, as on My Profile) | `showCareerBreakSheet`, `showExperienceSheet`, `showJobPreferencesSheet` | "Career break saved.", "Experience saved.", "Job preferences saved." |
| Education | `showEducationSheet` | "Education saved." |
| Languages (`FixTarget.languages`) | `showLanguagesSheet` | "Languages saved." |
| Contact Information, Contact and Links | `showContactInfoSheet`, `showContactSheet`, `showPhoneSheet` | "Contact information saved." |

A section whose read failed says "Unable to Load Your …" on its own and the rest of the page stays up.

### Words that changed (the website's, Title Case on headings and labels, "My" for the member's own, no dash as punctuation: owner question Q1)

| Was | Now |
| --- | --- |
| How You Mentor (section, sheet, label) | Mentoring Approach |
| Expertise, Certifications on Your Card, Who You Mentor, Availability | Areas of Expertise, Featured Certifications, Preferred Mentee Groups, Mentoring Availability |
| Conversation Topics, "Enter a topic" | Happy to Talk About, "Type a topic" |
| Meeting Modes, Preferred Meeting Frequency, Availability Note | How You'll Meet, Preferred Cadence, When You're Free |
| "Chat / Async" | "Chat" |
| Early Career: "…under two years of experience" | "…under two years in" |
| Step "ICR Is Taking a Look" | "Not Listed Yet" |
| "Describe how you mentor in at least 100 characters (6 so far)." | "Describe your mentoring approach (minimum 100 characters, 6 so far)." |
| "Add at least one area of expertise. This is how mentees find you." | "Add your areas of expertise to help mentees discover you." |
| "Choose who you want to mentor." | "Select the types of mentees you’d like to mentor." |
| "Add at least one language you mentor in." | "Add the languages you mentor in." |
| "Add at least one role to your career history." | "Add at least one role to your professional experience." |
| Edit Role and Years, Edit How You Mentor, Edit Expertise, Edit Who You Mentor, Edit Availability, Edit Certifications | Edit Intro, Edit Mentoring Approach, Edit Areas of Expertise, Edit Mentee Groups, Edit Mentoring Availability, Edit Featured Certifications |

On the page the facts read "Main Areas", "Happy to Talk About", "Who You Want to Mentor", "Meeting Format" ("Video Call" when none is chosen), "Session Frequency" and "Preferred Days & Times", as the website's cards do. The sheets' helpers and hints follow the website too (`become_mentor_forms.dart`); `test/become_mentor_redesign_words_test.dart` pins each one, and that none of the dropped sentences is left on the page.

### The pitch page: "Become a Mentor" (`pitch/`)

The website's `/become-a-mentor` (`BecomeMentorLanding`), which the app did not have. One white page under a "Become a Mentor" bar (owner question Q5), its sections split by hairlines, in the website's order:

| Section | Shown | Keys |
| --- | --- | --- |
| ICR Mentoring: the headline, the sentence, "Become a Mentor" (the form) and "Browse Mentors" (the directory), "Free for ICR members…" | always | `pitch-hero`, `pitch-cta`, `pitch-browse` |
| Why This Matters Now: 40%, 68%, 17 weeks, each with "Source: …" | always | `pitch-facts`, `fact-<id>` |
| The live figures, two by two: Mentors Listed, Cities, Areas of Expertise Covered, Mentorships Completed (digits grouped) | only while someone is listed | `pitch-stats`, `stat-<id>` |
| Mentors on ICR: the six best-rated, each with photo, name, "★ 4.8 (12)" or the city, the headline, two certifications (green) and two areas as chips; a tap opens the mentor; "View All" opens the directory | only when some are listed | `pitch-mentors`, `pitch-mentor-<id>`, `pitch-view-all` |
| Why Mentor with ICR: Earn CPD Credit, Sharpen My Own Thinking, Build My Standing, Keep the Profession Going | always | `pitch-reasons`, `reason-<id>` |
| How It Works: Build My Profile, You Get Listed, A Mentee Reaches Out, then "Become a Mentor" | always | `pitch-steps`, `step-<id>`, `pitch-cta-2` |
| What ICR Mentors Say | only when there are quotes | `pitch-quotes`, `quote-<id>` |
| Questions: the sentence, "Contact ICR" (`/contact?topic=MENTORING`), the eight answers opening in place (cost, time, criteria, who, matching, privacy, stopping, certification) | always | `pitch-questions`, `pitch-contact`, `faq-<id>` |
| Ready When You Are, then "Become a Mentor" | always | `pitch-closing`, `pitch-cta-3` |

All its words are in `pitch/pitch_content.dart`, keyed by the website's ids. Three answers had a " — " on the website: cost and privacy become a new sentence and a comma, and who becomes a colon. The three reads (`MentorPitchRepository`: `stats`, `topMentors`, `testimonials`) run side by side; a read that fails or comes back empty only leaves its section out, so the page never ends in an error. Pulling down reads them again. The app is for members only, so "Become a Mentor" always opens the form, never the sign-up.

### Tests (11 Dec)

* `test/become_mentor_redesign_head_test.dart`, `…_application_test.dart`, `…_words_test.dart` (41 together), `test/become_mentor_redesign_person_test.dart` (22), `test/become_mentor_pitch_test.dart` (22): all new, all failed before the work.
* `test/become_mentor_test.dart` (74) and `test/become_mentor_rules_test.dart` (38) moved to the new words and layout; the person sheets' old tests went, since the profile's sheets are tested by the profile.
* `test/live/become_mentor_live_test.dart`: two pinned sentences updated (lines 185 and 190), not run (it needs the local API).
* Not moved here, for others: `test/golden/find_mentors_search_golden_test.dart:127` still looks for "2 of 3 steps completed" (now spoken, the text reads "2 of 3") and `goldens/become_mentor_list.png` needs drawing again; `test/live/role_staff_mentor_live_test.dart` still looks for the old `banner-<STATUS>` keys and the "taking a look" sentence.

### Wiring (done by the lead, 11 Dec 2026)

* `/become-a-mentor` opens `openBecomeMentorPitch`; `/mentorship/become-a-mentor` (with `?fix=`) stays the form (`app_screens.dart`, `app.dart`'s `_openMentorshipPath`, the workspace page).
* My Mentoring's "What Is Involved" opens the pitch page in the app instead of the website in a web view, reading through the page's own API; the pitch's Become a Mentor opens the form as Create My Mentor Profile does.
* The drawer's "Become a Mentor" went to the pitch page (owner question Q4). Since 18 Dec (Round 1 review X2) it opens the form, as every in-app Become a Mentor does on the website (`useBecomeMentorHref`); the pitch page stays for links from outside the app. "My Mentor Profile" stays the form.
* Contact reads `?topic=MENTORING` as the Mentorship topic (`ContactTopic.fromLink`, the website's `LEGACY_CONTACT_TOPICS`).
* The three headings the website words "Sharpen your own thinking", "Build your standing" and "Build your profile" read "Sharpen My Own Thinking", "Build My Standing" and "Build My Profile" (the owner's "My" for "Your" rule, held by `mentoring_sides_look_test`).

### After the review (12 Dec 2026, P01-R1 to R4)

* **A screen reader can press every pill.** `MentorPill` is its own semantics node, and when it carries a spoken name ("Add Education") the node carries the tap itself, since replacing the drawn words also dropped the InkWell's tap. Every empty section's "+ Add", Career Break and Supporting Documents' Add were unpressable with TalkBack before.
* **Back from the website's pages, the page reads itself again.** "Open My Profile", the credentials page (the certifications' "+ Add" with nothing to pick, and the picker's "Manage My Credentials") and a mentor training module all wait for the page they open to close, then read the page again (`_openAndReread`). The open picker follows those reads, so a credential just recorded can be ticked at once.
* **Meeting Format** reads "Video Call" only before a profile exists (what its first save starts from). A profile saved with no format reads "Not set", as the website's `MentorAvailabilitySection` does, and its sheet opens with nothing chosen.
* **A section still loading or failed.** As on the website, Experience's "Career Break" shows only once the career breaks are read (and there is room for one); filled, its icon is disabled while they load and gone when the read failed. A sheet that waits for a read says so in a whole sentence ("Your links are still loading. Try again in a moment."); when the read failed it says "… did not load. Try again in a moment." and reads it again.
* Tests: `test/become_mentor_redesign_review_test.dart` (14, all failed before the fixes but the two that guard what stayed); `test/become_mentor_test.dart`'s "Manage my credentials" test now waits for the read on return.
