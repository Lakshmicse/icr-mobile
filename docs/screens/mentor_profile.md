# Mentor Profile (Overview, Offerings, offering sheet)

Feature folder: `lib/features/mentor_profile/`. Designs: `docs/designs/mentor-profile-overview.png`, `mentor-profile-offerings.jpg`, `offering-sheet.jpg`.

## The screens

| Screen | Entry point |
|---|---|
| Mentor Profile, **Overview** tab (hero with Share, Copy Link and Save, stats, About, Career Journey, Education, Credentials, Technical Mastery, Recommendations, pinned bar) | `MentorProfileScreen` |
| Mentor Profile, **Offerings** tab (filter chips, hint, one row per offering) | same screen, `ProfileTab.offerings` |
| The foot of every tab: **Similar Mentors** and **Report a Problem with This Mentor** | same screen |
| The photo and the cover **full size** (a dark viewer with a Close cross, over the whole app) | `showPictureViewer` (`lib/core/widgets/picture_viewer.dart`, the one viewer the member page uses too) |
| **Recommendations** tab (not in the designs: the reviews list under the same hero) | same screen, `ProfileTab.recommendations` |
| **Offering sheet** (photo, details, programme tiles, curriculum roadmap with its term toggle, price bar) | `showOfferingSheet(context, offering)` |
| Request forms (not in the designs): free mentoring request, 1:1 session request, mobile number | `request_sheets.dart` |

## Wiring (what the shell does)

```dart
Navigator.push(context, MaterialPageRoute(builder: (c) => mentorProfileRoute(c, mentorProfileId)));
```

* `Widget mentorProfileRoute(BuildContext context, String mentorId, {bool openRequest = false})` creates a `MentorProfileController` over `ApiMentorProfileRepository(api: context.read<ApiClient>())`, or `DemoMentorProfileRepository()` when `AppConfig.demo` (`--dart-define=FEED_SOURCE=demo`), provides it, and returns `MentorProfileScreen(mentorId:, onBack: Navigator.maybePop, openRequest:)`. `openRequest` is the website's `?request=1`: once the profile has loaded, the free mentoring request opens by itself for a viewer who may ask and has no pairing or request in play (`MentorProfileController.opensRequestOnArrival`); for anyone else it does nothing. The lead's `_inAppRecord` in `lib/app_screens.dart` passes it from a link.
* `mentorId` is the **mentor profile id** (`MentorProfile.id`: what `GET /mentorship/mentors` lists and what a member profile's `mentorProfileId` carries), not the user id.
* `MentorProfileScreen({required String mentorId, required VoidCallback onBack})` reads its `MentorProfileController` from `Provider` and calls `load()` once. A host that wants the controller itself (a test, a different shell) provides it and builds the screen directly, as the goldens do.
* `showOfferingSheet(BuildContext context, MentorOffering offering)` reads the page's `MentorProfileController` from `context` (for the programme's other terms, and to run the actions), like `showJobSheet` reads `JobsController`.
* Nothing in `lib/app.dart`, the shell or `pubspec.yaml` was touched, and no public constructor changed in the 23 Oct refinement. The profile is reached by pushing the route; no tab hosts it.

## Files

`mentor_profile_models.dart` (what the screens draw), `mentor_profile_repository.dart` (abstract), `api_mentor_profile_repository.dart`, `demo_mentor_profile_repository.dart` (the designs' sample content), `mentor_profile_controller.dart`, `mentor_profile_screen.dart` (screen, tabs, `mentorProfileRoute`), `offering_sheet.dart`, `request_sheets.dart`, `mentor_profile_actions.dart` (what each button does), `mentor_profile_links.dart` (the shared address with its `utm_` tags, and the share sheet), `mentor_profile_navigation.dart` (where the page hands over to the rest of the app), `mentor_profile_format.dart` (₹, dates, next slot, tags and labels), `mentor_profile_styles.dart` (colours and type), `widgets/` (hero, `hero_icon_buttons.dart` for Share, Copy Link and Save, `picture_viewer.dart`, ring, tabs, overview sections, `credentials_section.dart`, offerings rows, `profile_foot.dart` for Similar Mentors and the report link, bottom bar). `widgets/plan_card.dart` is gone (11 Dec 2026).

## Endpoints used (all `/api/v1`)

| Purpose | Call |
|---|---|
| The public profile: name, headline, bio, photo, cover key, years, city, modes, languages, competencies, topics, rating, counts, `isTopMentor`, `career.currentRole`, `experience`, `education`, `credentials` (evidenced certificates), `certifications` (codes the mentor claims), `availabilityBlocks`, `timezone`, `openSlots`, `viewer` | `GET /mentorship/mentors/:id` |
| 1:1 sessions, resources, written consultations | `GET /mentor-services/mentors/:id` (the storefront; `live: false` sells nothing) |
| Structured programmes (with syllabus); an ongoing (`RECURRING`) plan in the same answer is dropped, as on the website | `GET /mentor-plans/by-mentor/:id` |
| Similar Mentors (the first four the API ranks; a failure shows none) | `GET /mentorship/mentors/:id/similar` |
| Whether the viewer saved this mentor (signed out or a failure: not saved) | `GET /mentorship/mentors/saved/ids` |
| **Save / remove the save** | `POST` / `DELETE /mentorship/mentors/:id/save` |
| **Report a Problem with This Mentor** (the app's support request, category `MENTORSHIP`, about this profile) | `POST /support/tickets` (through `showRaiseTicketSheet`) |
| The viewer's own plan requests (marks a programme already asked for) | `GET /mentor-plans/subscriptions/mine` |
| The mentor's upcoming group sessions | `GET /mentorship/group-sessions?hostId=<user id>&limit=6&page=1` |
| Named testimonials (filtered to this mentor) | `GET /mentorship/testimonials` |
| Anonymous written feedback from mentees | `GET /mentorship/mentors/:id/feedback` |
| The bell | `GET /notifications/unread-count` |
| Whether a mobile number is on file | `GET /auth/me` |
| **Ask for free mentoring** | `POST /mentorship/requests` `{ mentorProfileId, message, phone? }` |
| **Ask for a 1:1 session** (the mentor sets the time) | `POST /mentor-services/:serviceId/request` `{ topic, mode, preferredTimes?, phone? }` |
| **Request a programme** | `POST /mentor-plans/:planId/request` `{ phone? }` |
| **Take a free plan** | `POST /mentor-plans/:planId/subscribe` `{ phone? }` |
| **Take a free resource** | `POST /mentor-services/:serviceId/checkout` `{}` |
| Open a live pairing's thread | `POST /mentorship/:mentorshipId/conversation` |

The app never withdraws anything: a request already in play reads "Requested" and opens My Mentoring Sessions. The live tests undo what they do through `POST /mentor-services/purchases/:id/withdraw`, `POST /mentor-plans/subscriptions/:id/cancel`, `POST /mentorship/requests/:id/withdraw` and `PATCH /users/me { phone: '' }`.

Money moves only through the app's existing checkout: a **paid** resource comes back as the gateway's form and is paid in the app's own payment view (`runCheckout`, since 4 Nov 2026); an accepted programme is paid from My Mentoring Sessions; a group seat opens that session's page (`/mentorship/groups/:id`, an app screen through `openSitePage`). Nothing on this page starts a payment of its own.

## What the buttons do (precedence follows the website's `MentorProfile.tsx`)

Hero button and pinned bar (`heroActionsFor`), always the **free** request, as the website's hero (11 Dec 2026), first match wins:

| Viewer | Button (hero and bar) | Does |
|---|---|---|
| The mentor's own profile | Edit My Profile (hero only, no bar) | the mentor's own profile editor |
| A live pairing (`mentorshipId`) | Open Our Mentorship | the pairing's page |
| A request in play (`pendingRequestId`) | Request Pending (enabled, the quiet white button with a hairline and no glyph, as the website's) | My Mentoring Sessions, on My Requests |
| No mentee profile (`NO_MENTEE_PROFILE`) | Set My Goals First | the goals screen |
| Plan limit (`PLAN_LIMIT`) | View Plans | `/career/plans` |
| Anyone else | Request Mentoring | the free request form; **greyed** while `canRequest` is false (the retired `AT_CAPACITY` included) |

A free 1:1 session is no longer sold from the hero ("Book Trial (₹0)" and the bar's "Book Free Trial" are gone): it is booked from its row on the Offerings tab, whose sheet still reads "Book Trial (₹0)". The API's `blockedReason` is drawn as a note under the two buttons for any viewer but the owner. Only Request Mentoring carries the calendar glyph, as on the website; the owner's Edit My Profile keeps its pencil.

"Send Message" (and the bar's chat icon): a live pairing: the thread is opened with `POST /mentorship/:id/conversation` and opens in the app's messaging; otherwise the mentoring request form (the website sends cold messages the same way: there is no ungated DM). With no pairing and no right to ask it is greyed and opens nothing (the note under the buttons says why). Hidden on the mentor's own profile.

**Share, Copy Link, Save** (three round buttons under the cover, as the website's): Share opens the mentorship Share sheet (since 28 Dec 2026, below): **Send in a private message** (anyone on ICR; the profile's link alone waits in the message box, and the thread draws it as the mentor's card), **Share via…** (the phone's share sheet with the profile's address tagged `utm_source=share_via&utm_medium=native&utm_content=mentor`; the website's `shareLink`: other parameters are kept, earlier `utm_source`/`utm_medium`/`utm_content` replaced) and **Copy link**; Copy Link beside it puts the same address with `utm_medium=copy_link` on the clipboard and says "Link copied."; Save is Find Mentors' heart (`MentorSaveButton`, its round look; filled when saved, "Save Mentor" / "Remove Saved Mentor"), turned at once and turned back with the API's sentence on a refusal. A save made here shows on Find Mentors' cards and in Saved Mentors, and one made there shows here (`MentorSaves`, Round 1 review X1). Quick taps are sent one at a time, in order, and only the last tap's answer settles the heart, so it never comes back on for a moment; a refused tap turns it back to what the API last took. A tap made while the page reads the saved mentors (on opening, or a pull to refresh) is kept: the read never turns it back (`MentorSaveQueue`).

**The photo and the cover** open full size in a dark viewer (Close, or the phone's Back): the photo as a circle, the cover at its 4:1. A mentor with no photo (initials) or no cover of their own (the navy band) has nothing to open. The ICR Mentor pill on the cover keeps its own note.

**Credentials** (Overview, after Education): each evidenced certificate as "name (code)" over "issuer · year", then the codes the mentor claims that no certificate carries as chips (compared upper-case, as the website). No section when both are empty.

**The foot of every tab**: Similar Mentors (up to four; View opens that mentor's profile in the app; Explore All opens Find Mentors) and **Report a Problem with This Mentor**, which opens the app's support request about this profile (category Mentorship) for every viewer, the owner included, as the website shows it.

"ICR Mentor" on the cover is a badge that explains itself on tap (listed in the ICR mentor directory, agreed to the code of conduct); it is drawn only while the profile is `APPROVED`, which every listed profile is. No ICR review is promised: since 30 Nov 2026 a profile is listed when its owner submits it.

**Offering buttons** (`runOfferingAction`): a single session ("Book Now") and a written consultation ("Ask Query") open the session request form; a programme ("Book Now") sends `POST /mentor-plans/:id/request` (a phone sheet first when the profile has no number) and the row then reads "Requested"; a **free** resource ("Get Guide") is taken in the app (`/checkout {}`); a **paid** resource ("Purchase Guide") is paid in the app's own payment view; a group seat ("Reserve Seat") opens that session's page. A session or programme already asked for is never asked for twice: its button reads "Requested" and opens My Mentoring Sessions (Requests for a 1:1 call or consultation, Mentors for a programme).

**What the offering sheet says** is drawn on the sheet (it keeps its own messenger, `showDetailSheet(ownMessages: true)`, as the course sheet since B5): a refusal (the API's sentence, "Not Available in the App", a payment that did not go through) floats above the sheet's bar while the sheet stays open. A note that comes with a finished action (a sent request, a taken guide, a payment made) is said on the page, because the sheet closes behind it. The sheet's bar is as tall as its own lines (`mainAxisSize.min`): the sheet's Scaffold hands its foot the whole height.

**A refusal is a refusal.** The controller reports an API refusal as `CheckoutState.refused` with the API's own sentence (it used to ride as `completed` plus a message, and a sheet closed behind it). When that sentence is "add a mobile number" (`isPhoneRefusal`: the number was cleared on the website since the profile loaded, or `/auth/me` could not be read), the session and mentoring forms reveal their phone field and the programme path opens the phone sheet and sends again.

**The offering sheet.** The photo, title, chips, tiles and roadmap are the offering's. A programme the mentor lists once per length (same title: "1 Month", "3 Months", "6 Months") is **one row**, its shortest term; its sheet toggles between the terms, and the roadmap, the tiles, the price on the bar and the button all follow the term on show (the request goes to that term's plan id). With one term there is no toggle. There is no "Plans" button (the ongoing plan it opened is not offered, 11 Dec 2026). The bar says "Price ₹X" for a programme or a session, "Price Free" with "Trial: ₹0" for a free session or free programme; the button reads "Book Trial (₹0)" when free, else the offering's word ("Book Now", "Purchase Guide").

Optimistic actions roll back on an `ApiError` and show its message: the mentoring request (button goes to "Request Pending", restored on refusal) and the session request (the row says "Requested").

## Controls and what proves each

Widget tests are in `test/mentor_profile_test.dart` and `test/mentor_profile_parity_test.dart` (the 11 Dec 2026 pass: parity), live tests (the local API, seeded design mentor) in `test/live/mentor_profile_live_test.dart`.

| Control | What it does | Proved by |
|---|---|---|
| Back | `onBack`; the route pops the profile | widget: "Back leaves the page…", "the route helper: Back pops the profile" |
| Bell | the website's `/notifications`; the red dot is the API's unread count | widget: same; live: "the bell" |
| ICR Mentor | explains the badge; absent unless `APPROVED` | widget: "Back leaves the page…", "ICR Mentor is drawn only for a listed profile"; live: profile reads as the design |
| Overview / Offerings / Recommendations | switch the content under the hero | widget: "the three tabs show their own content" |
| "…read more" | unfolds the bio | widget: "...read more unfolds the bio" |
| "View all 42 verified reviews" | the website's `/mentorship/mentors/:id#reviews`; 42 is the API's `ratingCount` | widget: "View all verified reviews…"; live: Recommendations |
| Pull to refresh, "Try again" | reload the profile | widget: "pull to refresh…", "a profile that could not load offers Try again…" |
| Offering filters (All, 1:1 Mentorship, Group Sessions, Resources) | narrow the rows; a filter with nothing behind it says so | widget: "the offering filters…"; live: Offerings |
| Book Trial (₹0) (the free session's sheet) | session request form; `POST /mentor-services/:id/request`; the row then reads "Requested" | widget: "the free session's Book Trial…", "the sheet's Book Trial…"; live: "Book Trial (₹0): a session request is kept…" (as Pooja, then withdrawn) |
| Request form validation | topic ≥ 20, message ≥ 30 characters, number ≥ 8 digits when asked; the API's own limits | widget: "the free session's Book Trial…", "the mentoring request: checks its length…"; live: "the request forms refuse a short message…" |
| Phone needed | the form asks for a number when the profile has none, and when the API says it is missing; the number is saved with the request | widget: "a session form without a number…", "an API that finds the number missing…", "a programme asked for with no number…"; live: "the session form needs a number…" (as Dev: refused, kept with a number, then withdrawn and the number cleared) |
| Send Message / chat glyph | mentoring request form; live pairing: the thread; no pairing and no right to ask: greyed, the API's reason under the buttons; owner: hidden | widget: "Send Message…", "the chat glyph…", "the mentoring request…"; parity: "the API's reason sits under the buttons…"; live: "Send Message: a mentor you are paired with…" (as Yash), "the mentoring request…" (as Pooja, withdrawn) |
| Hero button by standing | Edit My Profile / Open Our Mentorship / Request Pending (My Requests, quiet) / Set My Goals First / View Plans / Request Mentoring (greyed when the API refuses) | widget: "with no free session the main button follows where the viewer stands", "Send Message: …the owner has none"; parity: "a mentor who sells a free 1:1 session…", "Request Pending is a way to My Requests…", "where the viewer stands decides the button…", "Request Pending is the quiet button with no glyph…" |
| `?request=1` | opens the free request once the profile loads, only for a viewer who may ask; after a failed first load, once Try Again (or a pull to refresh) brings the profile | parity: "?request=1 opens the request on arrival…", "?request=1 through the route…", "?request=1 survives a failed first load…" |
| Share / Copy Link / Save | the Share sheet (a private message with the link, Share via… with the tagged address, Copy link); the clipboard and "Link copied."; the heart (`POST`/`DELETE …/save`) | parity: "Share opens the Share sheet…", "Save: the cards' heart saves…", "a refused save turns the heart back…"; `people_parity_test` |
| An offering's Share | on the offering sheet's photo ("Share Offering"): the Share sheet, "<offering> by <mentor>" with the mentor's page; a group session with its own page | parity: "an offering's Share, on its photo…", "a group session's Share sends the session's own page…" |
| Photo / cover | full size, Close or Back | parity: "the photo opens full size…", "a cover the mentor chose opens full size…" |
| Credentials | evidenced rows, then the claimed codes no row carries | parity: "Credentials: each evidenced row…" |
| Similar Mentors: View / Explore All | that mentor's profile / Find Mentors | parity: "Similar Mentors: up to four…", "…at the foot of every tab", "no Similar Mentors when there are none…", "the default hand-overs…" (the real defaults: a second profile pushed in the app, the directory through the app's site routes) |
| Report a Problem with This Mentor | the app's support request about this profile (`POST /support/tickets`, category `MENTORSHIP`, `contextType` `MENTOR`, `contextId` the profile id), then the new request | parity: "Report a Problem with This Mentor raises a request…", "the default hand-overs…" |
| Book Now (session) / Ask Query | the request form for that session | widget: "each offering button does its own job" |
| Book Now (programme) | `POST /mentor-plans/:id/request`; "Requested" and a follow-up on the website | widget: "a programme: Book Now sends the request…"; live: "a programme asked for is kept…" (the free and the 3-month term, then cancelled) |
| Get Guide (free resource) | `POST /mentor-services/:id/checkout {}`; "Added to your purchases" | widget: "a free guide is taken in the app…"; live: "Get Guide…" (**not undone**: the API has no way to give a purchase back; a repeat returns the same purchase) |
| Purchase Guide (paid) | the app's own payment view (the demo opens the profile's page) | widget: "each offering button does its own job"; live: "Purchase Guide (paid): the website, and nothing is bought here" (counts of purchases and subscriptions unchanged) |
| Reserve Seat | the website, on that session's page | widget: "a group session's seat is reserved on the website…" |
| View … Syllabus Preview / tap a row | opens the sheet | widget: "the preview link opens the sheet…", "draws the overview, then the offerings…" |
| Sheet: term toggle | roadmap, tiles, price and button follow the term | widget: "the sheet toggles between the terms…", "one term has no toggle"; live: "the sheet's roadmap…" |
| Sheet: Book Trial, dismiss | the session form; closes on a tap behind it | widget: "the preview link opens the sheet…", "the sheet's Book Trial…", "an open sheet closes…" |
| Sheet: a refusal | drawn on the sheet, which stays open; a sent request's note on the page as the sheet closes; nothing is paid | parity: "an offering sheet's refusal is drawn on the sheet…" |

## What the API cannot give, and what is shown instead

| Design element | What the app shows |
|---|---|
| "Top 5% Mentor" | `isTopMentor` as **"Top Mentor"** (rating ≥ 4.5 from ≥ 3 mentees and ≥ 10 sessions). The API has no percentile. |
| "26+ Sessions Conducted" | `sessionsCompleted`, as "26+" from ten sessions up ("at least", true of an exact count) and the plain number below. |
| "12 Active Mentees" | `menteesHelped` (completed mentorships) captioned **"Mentees Helped"**; the API has no count of live mentees, and calling the 12 "active" would be wrong. |
| "Across 4 countries" | No such data: a mentor's mentees are private, and the public profile has no country for them. Shows "Taking new mentees" in the same band and type (the portal keeps no limit on mentees since 27 Oct 2026 and sends no `openSlots`; an older API's count would still read "N slot(s) open" / "At capacity"). |
| Cover photo | `User.coverImage` is a preset key *or* an upload path. A path is drawn; a preset key (the mobile app has no preset art) falls back to the navy gradient. |
| Round photo with the MENTOR ring | The ring is drawn in code around `avatarUrl` (initials when there is none). |
| "✓ Verified Mentor", blue seal | **"ICR Mentor"**, shown while the profile is `APPROVED`, which every listed mentor is. ICR no longer reviews a profile before listing it (30 Nov 2026), so the pill promises no review. |
| "Supply Chain Leader at **Microsoft** • Ex-Tata Aerospace • BITS Pilani • IIT KGP" | The API derives `career.currentRole` from the first current role of the career history, which the design's Career Journey spends on a different title ("APAC Lead, Azure Planning & Execution"). The line is therefore **the mentor's own headline** when it already names the current employer (the seed's headline is exactly the design's line), with that employer set in bold; otherwise "title at **organisation** • headline", as the website draws it. Nothing is repeated. |
| "15+ Yrs Exp" | `yearsExperience` as "N+ Yrs Exp" (hidden when 0). |
| "Hyderabad (Hybrid)" | `city` with the mentor's meeting modes: **"Hybrid"** when they offer both a meeting in person and a remote one, otherwise the modes themselves, in the request sheet's words ("Video Call / Phone", "In Person"). |
| "Next Slot: Tomorrow, 7:00 PM" | The website's `nextSlot` over `availabilityBlocks` in the mentor's `timezone` (a window already running does not count). It does not subtract bookings (the exact bookable times are `GET /mentors/:id/slots`, unused here), takes the zones ICR mentors use at fixed offsets (no daylight saving) and falls back to the phone's clock for an unknown zone. Hidden when the mentor set no hours. |
| "Book Trial (₹0)" on the hero, "Book Free Trial" on the bar | **Not drawn** (11 Dec 2026): the website's hero always asks for free mentoring, and there is no "trial" product. The hero and the bar read "Request Mentoring"; the mentor's **free 1:1 session** (a `ONE_ON_ONE` service priced ₹0) is booked from its row on Offerings, whose sheet keeps "Book Trial (₹0)". |
| "15+ Years Leadership" at Career Journey | **"N+ Years Experience"** from `yearsExperience`; the API has no "leadership" years. |
| Role length "2 yrs 4 mos", "10 Yrs" | Computed from the role's start and end dates. A past role's "10 Yrs" and "3 Yrs" match; the current role's length is true *today* ("4 yrs 4 mos" for a role begun in July 2022), where the design's "2 yrs 4 mos" is the day the mock was drawn. |
| "Aerospace & Defense CoE", "Global Operations Practice" (the line after the dates) | The role's `city` (the API has no unit or practice); the seed writes the design's words there. |
| Career dots | The two most recent roles get blue rings joined by a line segment each; older ones a faint disc with a pale core (a drawing choice, measured on the design; the API has no emphasis). |
| "Batch of 2009 - 2011 • Operations & Strategy" | Education years and `fieldOfStudy`. |
| "Domain Expertise" / "Softwares & Frameworks" | `competencies` / `topics`, captioned as the design. The API has no software list: for a mentor whose topics are not tools the second caption is the design's wording over their focus areas. |
| Reviewer "Dev Mangtani • Operations Analyst • 1 yr ago", five stars | A curated testimonial carries a name, title and photo but **no date and no rating** (`MentorTestimonial` has `createdAt`; the public `GET /mentorship/testimonials` select leaves it out). It reads with the **mentor's rating as stars** (5.0 draws five), and shows its age as soon as the API sends `createdAt` (the app already reads it; the seed backdates the testimonial by about a year). Mentee feedback carries rating and date but no author ("A mentee • 1 yr ago"). "View all 42 verified reviews" is `ratingCount` and opens the website's `#reviews`. |
| "FLAGSHIP COHORT / Pro Mentorship Tier / ₹12,500 /mo", "Only 2 slots left", "Apply for Pro Mentorship →" | **Not drawn** (11 Dec 2026): the website offers no ongoing (`RECURRING`) plan on a mentor's profile, so the card, its row and its sheet are gone. |
| Offering tags "BEST SELLER", "15 Min" | "BEST SELLER" is 5+ sales of a service or 5+ subscribers of a plan; beside it the length stands alone ("15 Min"), otherwise a session reads "15 Min • 1:1 Video". |
| Offering tags "Digital Guide", "Instant Download", "Curated Prompts", "PDF & Templates" | The mentor has no tag field. A resource is tagged from its **file** (`resourceTag`): a real extension names its kind ("PDF Guide", "Templates Pack", "Spreadsheet"…); a plain name the mentor wrote ("Curated Prompts", "PDF & Templates") is kept, as the website shows a resource by its file name; a slug (`linkedin-niche-bible`) reads "Digital Guide" and, since that says nothing about the file, is joined by the green "Instant Download". |
| "Async Query • 24h TAT" and "Ask Query" (SOP review) | **Not reachable.** Written consultations are retired (`RETIRED_MENTOR_SERVICE_TYPES`): the API refuses to list one, so the seed's SOP review is a free checklist, tagged "PDF Guide" with "Get Guide". (The `QUERY` mapping stays for a storefront that still serves one.) |
| "Inspect 4-week diagnostic preview ⌄" | Only a programme with a syllabus has a preview: "Inspect N-session syllabus preview" (about as wide as the design's). |
| Offering sheet's "DISCOVERY CALL" pill | Derived from the kind: "1:1 SESSION" / "FREE SESSION", "1:1 MENTORING" (a programme), "ONGOING PLAN", "RESOURCE", "GROUP SESSION", "WRITTEN CONSULTATION". |
| Sheet photo and "★ 4.96 (128 reviews)" | The offering's `coverUrl` (navy gradient without one); a service's own `rating` and `ratingCount` when it has ratings; a plan's photo carries the **mentor's** rating (plans have none of their own: "★ 5.00 (42 reviews)"). |
| Sheet title and copy | The offering's `title` and `blurb`. (The design's sheet title "What's going wrong?" differs from its row title "What's going wrong?" Discovery Call; only the demo has both.) |
| "👤 1:1 Live Call · 🕓 30 Minutes · 📅 Mon, Thu, Sat slots" | The mode ("1:1 Video Call"), the session length and the weekdays of the mentor's availability blocks. |
| "Program Details" tiles ("2 Sessions / Week", "Unlimited support"…) | The API has no such tiles. Live tiles are derived from the data: a programme: session count, minutes per session, the window to finish in, private thread; a plan: sessions a month, minutes, term, thread; a session: "1 Session", minutes, mode, thread; a resource: instant download and the file; a group session: date and seats left. |
| "Curriculum Roadmap" (1 / 3 / 6 Months, "① Root Cause Analysis & Strategy — Month 1", four weeks) | The API has **no weekly curriculum** and no phases. A programme's roadmap is its syllabus (`modules`), one block per term: "N-session syllabus" with the term's span ("Month 1", "Months 1-3") and a line per session, "Session N: title" (a title the mentor numbered themselves, "Week 2: …", is left as written). The toggle is the programme's terms (plans sharing a title), shown only when there are two or more. Every other offering has no roadmap and the section is hidden. |
| "Starts at ₹12,500 /mo", "Trial: ₹0", "+ applicable taxes", "Plans" | "Starts at" and "Plans" went with the ongoing plan (11 Dec 2026). A free session or free programme reads "Price Free" with "Trial: ₹0"; a paid one its own price and note. |
| Share, Save, Similar Mentors, Credentials, the report link (not in the designs) | Drawn as the website has them (11 Dec 2026): the three round buttons under the cover, Credentials after Education, Similar Mentors and the report link at the foot of every tab. The website's follower counts beside the name (`FollowStats`) are not drawn yet. |
| Similar Mentors' order | The API's own (`GET …/similar`); the app shows the first four and never re-ranks. |

## Where the brief for this pass differed from the PNGs

Two wordings the brief quoted are not in the PNGs, so the PNGs were followed: the **pinned bar** reads "Book Free Trial" in both `mentor-profile-overview.png` and `mentor-profile-offerings.jpg` ("Book Trial (₹0)" is the hero button and the sheet's bar), and the plan button reads "Apply for Pro Mentorship →", not "… Tier →". (Both left the page on 11 Dec 2026, when the hero followed the website.)

## The seed (Srikanth's rows in `tool/seed/mentorship.ts`)

`SRK` and the rows built from it: the headline is the design's hero line; the career history is exactly the design's three roles (first title "APAC Lead, Azure Planning & Execution" at the linked "Microsoft Corporation", hyphens as the design draws them) and three education rows (BITS twice); the storefront is the five rows after the first (a free 15-minute interview session, three resources whose file names give "Digital Guide", "Curated Prompts" and "PDF & Templates", a free SOP checklist); the first row is the **diagnostic programme in three terms** (1 month free, four weeks as the design; 3 months ₹14,999; 6 months ₹24,999; the 1-month term has six subscribers, so it reads BEST SELLER); the Pro Mentorship Tier at ₹12,500; four mentee reviews about a year old and the Dev Mangtani testimonial (backdated). `--remove` still undoes all of it (every id carries the `dsgn-mentorship-` prefix and cascades from the profile; a plan or service something was bought from is retired instead of deleted when the script changes).

## Demo content

`DemoMentorProfileRepository` holds the three designs' sample content exactly: Srikanth Sriramagiri, the three roles, three education rows, the four-plus-four chips, the review, the six offerings (prices ₹499 → ₹9, ₹399 → ₹9, ₹599 → ₹9, free sessions), two credentials (CSCP from ASCM, 2019; Lean Six Sigma Black Belt from IASSC, 2017) with PMP as a claimed code, three Similar Mentors on the bundled demo photos, the sheet's roadmap (1 / 3 / 6 months; only the 1-month weeks are in the design, the longer terms add plausible modules) and the sheet's own title and copy. It goes through the same code paths as live data (the headline carries the hero line, the modes are "Video Call" and "In Person" behind "Hybrid"); only its "Next Slot" is the design's fixed text and its "Active Mentees / Across 4 countries" and "15+ Years Leadership" are the design's own words. `--dart-define=FEED_SOURCE=demo`.

Artwork is cut from the design exports and stored under `assets/images/demo/mentorship/` (the registered directory), prefixed `profile_`: `profile_cover.jpg` (cover, with the baked-in avatar and "Verified Mentor" pill painted out), `profile_avatar.png` (photo, 99 px), `profile_reviewer.png` (30 px, as small as the design draws it), `profile_offering_cover.jpg` (the sheet's photo, with its baked-in pill and rating blurred; both are redrawn in code).

## Tests and goldens

* `test/mentor_profile_test.dart` (widget tests): formatting and labels (₹ grouping, role lengths, next slot across zones, bio paragraphs, `sessionsLabel`, `resourceTag`, `applyName`, `stepLabel`), the Hybrid label and the hero's role line, the API mapping through an `HttpClientAdapter` table (profile, offerings order and tags, hidden types dropped, reviews with stars and dates, request bodies, buy outcomes, the pairing thread, a pending programme), the controller (every offering a row, a programme in several terms as one row, filters, rollback on refusal, a refused purchase), and a widget test per control (see the table above).
* `test/mentor_profile_parity_test.dart` (widget tests, 11 Dec 2026): credentials and claimed codes, Similar Mentors, the save, no `RECURRING` plan, the share address, the controller's save and arrival rule, and the screen's hero buttons, note, `?request=1`, Share, Copy Link, Save, Credentials, the foot, the picture viewer and the absence of any ongoing plan. The website is intercepted at the `url_launcher` channel, so a test says which page a button opens.
* `test/live/mentor_profile_live_test.dart` (live): the local API with the seeded mentor, as Bharat, Pooja, Dev and Yash. Run `flutter test test/live/mentor_profile_live_test.dart`. Writes are undone (a session request is withdrawn, a programme request cancelled, a mentoring request withdrawn, a number cleared) except taking a free resource, which the API cannot undo and which returns the same purchase on a repeat. The API limits sign-ins per minute, so the file waits out a 429 rather than failing on it.
* `test/golden/mentor_profile_golden_test.dart` (tag `golden`) renders the three screens from demo content and writes `build/screens/mentor_profile_overview.png` (390 × 2641.5 dp), `mentor_profile_offerings.png` (390 × 1728) and `offering_sheet.png` (390 × 951.6, the sheet with its own messenger, as it opens), plus Flutter goldens in `test/golden/goldens/`. The two page frames are the demo page's whole height (12 Dec 2026, measured by scrolling the list to its end: 2507.5 and 1593.6 dp of list plus 134 dp of title bar and pinned bar; the 11 Dec estimates of 2757 and 1728 came from a lazy list's guess). All three move with the 11 Dec 2026 pass and were not regenerated by it.

**Measured against the designs** (the design resized to 780 px; text-line centres and rules, 2 px = 1 dp): on the live-shaped Overview every text line from the hero to the plan card is within 1 dp of the design and nearly all within 0.5 dp (hairlines within 0.5 dp, the "View all" bar's top and the plan card's top within 0.5 dp); on Offerings every row, tag, title, blurb, button and rule is within 0.5 dp and the plan card's top is on the design's pixel; the sheet's photo, title, copy, chips, tiles, roadmap and bar are within about 1.5 dp. Measured on the design this pass: the timeline ring is 14.6 dp with a 4.2 dp ring, each line 2 dp wide starting 1.3 dp under its dot and stopping with the row's text, the oldest dot a 13 dp faint disc with a 6 dp core on the same axis; the "Present" pill hangs 2.5 dp below the title's centre; the Offerings info bar is 42 dp.

Remaining deviations: type is the bundled faces sized by width, so glyphs run about 1 px shorter than the mock's; the sheet's handle is the shared 40 × 4 dp bar (the design's is wider); the sheet's top corners are 16 dp (the design's are about 20); the avatar ring's thickness is measured to about 1 dp; Offerings' info-strip glyph is Material's "touch app", the nearest to the design's hand; the bio and role descriptions wrap at fixed widths (305 and 303 dp) tuned so lines break where the design's do.

## Left out

* A group seat is reserved on that session's page, not from the row.
* Picking a time when requesting a 1:1 session (the mentor sets it on accepting, as on the website); `GET /mentors/:id/slots` is not used.
* Withdrawing or following up a request (pay, decline-time, reschedule), the review dialog, and a session's own page: the website's `/mentorship/my/sessions/:id`.
* The website's follower counts beside the mentor's name (`FollowStats`), and chapter rows.

## 7 Nov 2026

The mentor's own profile has one **Edit My Profile**, in the hero: `HeroActions.barLabel` is null for the owner and no bar is pinned (owner: "the edit profile is shown in two places").

## 13 Nov 2026: copy refined to the client's standard

The client asked for the on-screen text to be refined "crisp, for global standard", in the style of the wording they marked up for sign-in and Settings. Wording only: no layout, colour or behaviour changed. Names of things a person taps or reads as a label are in Title Case; sentences are in sentence case with a full stop; no dash is used as punctuation; "pick" and "tick" read "select", "is told" reads "is notified", "show up / land here" reads "will appear here", and a load that fails reads "Unable to Load …". The title of an empty state or an error block is a heading (Title Case, no full stop: "No Purchases Yet", "Unable to Load Mentors"); the line under it is a sentence. The retry button reads **Try Again**.

* Left as they are: the hero and bar buttons already in Title Case ("Request Mentoring", "Book Trial (₹0)", "Open Our Mentorship", "Request Pending", "At Capacity", "Edit My Profile"), the kickers in capitals ("BEST SELLER", "1:1 MENTORING", "ONGOING PLAN"), "...read more" / "show less", the stat captions ("Taking new mentees", "2 slots open"), the plan card's bullet lines, mentor-written content, and `demo_mentor_profile_repository.dart` (sample content; only its "In Person" mode word follows the repository's, because "Hybrid" is worked out from that word).

| Old | New |
| --- | --- |
| You are on {…}. Schedule your first session from My mentoring. | You have joined {…}. Schedule your first session from My Mentoring. |
| One live call; the mentor sets the time after accepting. | One live call. The mentor sets the time after accepting. |
| Message the mentor around the session. | Message the mentor before and after the session. |
| Yours as soon as the purchase clears. | Available as soon as the purchase is complete. |
| Async Query • {…}h TAT | Async Query • {…}h Reply |
| Worked through in order. | Completed in order. |
| The window to finish the syllabus in. | The period to complete the syllabus. |
| Booked as you go, session by session. | Booked one session at a time. |
| Each one a live 1:1 call. | Each is a live 1:1 call. |
| Paid per term; it never renews on its own. | Paid per term. It never renews automatically. |
| Inspect {total}-session syllabus preview | View {total}-Session Syllabus Preview |
| The next occurrence. | The next session date. |
| Reserved from the session's own page. | Seats are reserved on the session page. |
| Tell Us Your Goals First | Set Your Goals First |
| See Plans | View Plans |
| Your request is with this mentor, awaiting a reply. | Your request is awaiting this mentor's reply. |
| Softwares & Frameworks | Software & Frameworks |
| Couldn't load this mentor | Unable to Load This Mentor |
| Program Details | Programme Details |
| Tell the mentor a little more: at least {_minMessage} characters. | Enter at least {_minMessage} characters for the mentor. |
| Free. {name} reads this before answering, so say why them and what help you want. | Free. {name} reads this before answering. Explain why you chose them and what help you need. |
| Say what you want to discuss: at least {_minTopic} characters. | Describe what you want to discuss in at least {_minTopic} characters. |
| ; you pay only after that. | . You pay only after that. |
| What do you want to discuss? | Discussion Topic |
| Your goal, and where you are stuck | Your goal and where you need help |
| How would you like to meet? | Meeting Mode |
| Days and times that suit you (optional) | Preferred Days and Times (Optional) |
| Tap any offering to inspect curriculum breakdown & lock your schedule. | Select an offering to view its curriculum and book your schedule. |
| Nothing here yet. This mentor has not listed anything under this filter. | This mentor has no offerings under this filter. |
| Education & Academic | Education |
| You can't message this mentor yet. | You cannot message this mentor yet. |
| Buttons, headings, tabs, chips, field labels and status names to Title Case: 28 strings | e.g. "Added to your purchases. Find it in My mentoring, under Purchases." → "Added to your purchases. Find it in My Mentoring, under Purchases."; "accepts, you pay from My mentoring, under Purchases." → "accepts, you pay from My Mentoring, under Purchases."; "1:1 {modeWord} call" → "1:1 {modeWord} Call" |


## 14 Nov 2026: the banner shows wherever the person appears

The owner, on the profile's banner: "banner has the upload options but its not in the app." The banner a person
sets on their profile (a ready-made cover such as "Skyline at dusk", or their own uploaded picture) showed on the
profile page only. The side menu read the stored value as a web address, so a ready-made cover ("skyline") became
`https://…/skyline`, failed, and the menu fell back to its own gradient; the mentor profile's hero dropped a
ready-made cover for its navy band; the mentor card drew the cover's colours without its picture.

All three now draw it through the profile's own `CoverBand` (`account/widgets/account_kit.dart`), with
`isProfileCover` deciding what counts as a cover (a `PROFILE_COVERS` id or an own `/uploads/...` picture, never an
outside address): `ProfileDrawerData.cover`, `MentorProfile.coverPreset` beside `cover`, and the mentor card's band.
Uploading is unchanged: the camera on the profile's banner opens the cover sheet (ready-made covers and "Upload Your
Own"). Tests: `profile_drawer_test.dart` ("the banner is the one the person set…"), `mentor_profile_test.dart`.

## 9 Dec 2026: the pinned bar, the mentees note, the place chip

* The pinned bar is the Scaffold's `bottomNavigationBar`, no longer a layer over the page, so a note (the ICR Mentor pill's, or any other snackbar here) is drawn 10 dp above the bar and both read (design 16). With no bar (the mentor's own profile) the page keeps the room it left before.
* The mentees cell's note ("Taking new mentees") may take two lines. Beside the Languages cell it was cut to "Taking new me…" at the 12 sp floor.
* The pin marks a city only: "Pune (Hybrid)" as before. With no city, each way of meeting is a chip with its own glyph, as the website's hero draws them (`MODE_ICON`): Video, Phone, Chat, and the place mark for In Person.

Tests: `mentor_profile_test.dart` (the note above the bar, "Taking new mentees" whole, the chips with and without a city). Golden regenerated (9 Dec): `mentor_profile_overview.png` ("Across 4 countries" on two lines, plus one row of pixels at the bar's top edge). `mentor_profile_offerings.png` did not move: the bar as the Scaffold's foot draws the same pixels.

## 9 Dec 2026: "My" on another mentor's profile (owner)

The member's own things say "My" on every mentoring screen: the button for a member with no goals yet reads **Set My Goals First** (the hero and the pinned bar; it read "Set Your Goals First"), the number sheet before a plan or programme **Add My Mobile Number**, and the request sheet's field **My Message**. The account's own number sheet, outside mentoring, keeps "Add Your Mobile Number". The field's hint "Your goal and where you need help" is a sentence and stays. Tests: `mentor_profile_test.dart`. No golden moves.

## 11 Dec 2026: the profile follows the website (parity pass)

* **The hero always asks for free mentoring** (MENT-8). The order is the owner, a pairing (Open Our Mentorship), a request in play (Request Pending, which now opens My Requests), no mentee profile (Set My Goals First), the plan limit (View Plans), then Request Mentoring, greyed while the API says the viewer may not ask. The "Book Trial (₹0)" hero button and the bar's "Book Free Trial" are gone; the free session is booked from its row and its sheet. The API's `blockedReason` is a note under the buttons (never on the owner's page), and Send Message waits with it when there is no pairing. A link with `?request=1` opens the request once the profile has loaded, for a viewer who may ask.
* **No ongoing plan** (MENT-7): `RECURRING` plans are dropped from the offerings, the plan card and the sheet's Plans button are deleted, and the demo's Pro Mentorship Tier with them.
* **Share, Copy Link and Save** on the hero (MENT-4), **Credentials** after Education (MENT-12), **Similar Mentors** and **Report a Problem with This Mentor** at the foot of every tab (MENT-17), and the **photo and the cover full size** (MENT-20).
* Owner's choices built with the recommended answer: the Save glyph was a bookmark (filled when saved, "Save Mentor" / "Remove Saved Mentor"; the website draws a heart), and since 18 Dec it is the heart Find Mentors' cards draw, so the app has one Save Mentor (Round 1 review X1); Similar Mentors and the report link sit at the foot of every tab; the designed "Book Trial (₹0)" hero button goes, the free session staying on Offerings.
* The rating chip moved into the name row to make room for the three round buttons under the cover.

Wired and recorded (15 Dec 2026): `/mentorship/mentors/<id>?request=1` passes `openRequest` to the page (`test/flows_r1_wiring_test.dart`), and the goldens `mentor_profile_overview.png` (390 × 2641.5), `mentor_profile_offerings.png` (390 × 1728) and `offering_sheet.png` are recorded again.

Tests: `test/mentor_profile_parity_test.dart` (new, 28 tests), `test/mentor_profile_test.dart` (the hero, plan and sheet tests moved), `test/mentor_profile_clipping_test.dart` (unchanged, passes at 360, 390 and 1000 dp).

## 12 Dec 2026: review fixes

* **A refusal on an offering sheet is drawn on the sheet** (from the tester bugs' B5). The sheet keeps its own messenger, so the API's refusal, "Not Available in the App" and a payment that did not go through float above the sheet's bar, where the member is looking; before, they went under the sheet's scrim and nothing seemed to happen. A sent request's or a taken guide's note, and a payment made, are still said on the page, which outlives the closing sheet. The sheet's bar now takes only its own height (its column took the whole sheet inside the sheet's Scaffold and the body vanished).
* **`?request=1` survives a failed first load**: the page keeps watching the profile, and the request opens once Try Again or a pull to refresh brings it, as the website's check runs again when the profile is read.
* **Request Pending is quiet**: white with a pale blue hairline and dark blue words, on the hero and the bar, still opening My Requests, as the website's `quietSx`. Only Request Mentoring carries the calendar glyph (Open Our Mentorship, Set My Goals First and View Plans lost it, as on the website).
* The ICR Mentor and "Requested" lines above were brought up to date, and the golden frames set to the measured page heights.

Tests: `test/mentor_profile_parity_test.dart` (32: four new, for the sheet's refusal, the real default hand-overs, the failed first load and the quiet button). The three goldens move as before (the overview and offerings frames now 390 × 2641.5 and 390 × 1728; the hero icons on Open Our Mentorship, Set My Goals First and View Plans are not in any golden).

## 18 Dec 2026: review of the shared Save and the meeting words

* **A heart tapped while the page reads the saved mentors stays as tapped.** The page reads `GET /mentorship/mentors/saved/ids` with the profile, and on a pull to refresh; a tap made before that answer came was undone by it. The read is now taken only when nothing was chosen since it began: a save sent from this page wins, as does one made on another screen (`MentorSaves.chosenSince`), and a read that lands while a tap is still being sent only notes what the API held, which the heart goes back to if that tap is refused.
* **Quick taps never make the heart flicker.** Each screen sends a mentor's taps one at a time, in order (`MentorSaveQueue`, shared by this page, Find Mentors and the Mentorship landing). Only the last tap's answer settles the heart, and the other screens are told once, with what the API holds at the end.
* **The ways of meeting read as the request sheet words them.** The API's codes go through the app's one map (`meetingModes`, the website's `MENTORSHIP_MODE_LABELS`): "Video Call", "Phone", "In Person", "Chat". The place chip reads "Pune (Video Call / Phone)", the hero's chips with no city "Video Call", "Phone", "Chat", "In Person", and an offering still names one call ("1:1 Video Call", "15 Min • 1:1 Video"), because the code decides it, not the word.

Tests: `test/people_parity_test.dart` (ten new, holding the reads and the answers), `test/mentor_profile_test.dart` (the meeting words; the hero's chips). No golden moved: the demo's "Video Call" and "In Person" still read "Hyderabad (Hybrid)".

## 28 Dec 2026: sharing a mentor, an offering and a group session

The owner asked that mentorship sessions and a mentor's offerings can be shared with other people ("Mentorship Sessions or any offerings from them can be share to the others").

* **One Share sheet for Mentorship** (`showMentorshipShareSheet`, `lib/features/mentorship/mentorship_share.dart`), drawn as a group's Share: **Send in a private message**, **Share via…** and **Copy link**.
* **Send in a private message** opens New message: the member picks anyone on ICR, and that conversation opens with the words waiting in its box, unsent, for them to add to and send (`sendInPrivateMessage`, `lib/features/messaging/send_in_message.dart`). Words already waiting in that conversation are kept, and the share goes on a line under them (`draftWith`, the website's `composeDraft.ts`). A group's Share now uses the same function; before, it replaced a waiting draft.
* **What the message holds:** a mentor's page is its link alone, which the thread draws as the mentor's card. An offering (a 1:1 call, a programme, a consultation, a resource) is "<offering> by <mentor>" above the mentor's page, because the website gives these no page of their own. A group session is "<session> by <host>" above its own page, `/mentorship/groups/<id>`, which the app opens as its own screen when tapped in a message.
* **Share via…** and **Copy link** tag the address as the website does: `utm_medium=native` or `copy_link`, and `utm_content=mentor` or `group_session`.
* **Where Share is:** the hero (as before, now opening the sheet), a round Share on the photo of every offering's sheet ("Share Offering"), and the title bar of a group session's page ("Share Session"; none for a cancelled session or a host's draft).
* The hero's round buttons are now nodes of their own for a screen reader (`MentorRoundIcon`, `container: true`): on an offering's photo, the kicker and the rating were read as part of the Share button.
* Not shared: ICR's own programmes (`/mentorship/programmes`). They are not a mentor's offering, and the website's programme page has no Share either.
* Not on the website: its Share menu offers Copy link, LinkedIn, WhatsApp, X, Facebook, Email and More, but no private message, and a group session's link in a website message is a plain link, not a card.
* No golden moved: `offering_sheet.png` draws the sheet's body without a Share (its test builds `OfferingSheetBody` with no `onShare`).

Tests: `test/mentorship_share_test.dart` (new, 14: `draftWith`, what each share holds and how it is tagged, the sheet's three ways, a clipboard that refuses, and New message to the thread with the words in its box), `test/mentor_profile_parity_test.dart` (34: the Share test rewritten for the sheet, and two new for an offering and a group session), `test/mentoring_groups_test.dart` (two new: Share Session, and none for a cancelled session or a draft).
