# Mentorship: the landing and Find Mentors

Designs: `docs/designs/mentorship-landing.jpg` (281 x 1999, so each pixel is 1.45 dp; layout and content only, and blurry) and `docs/designs/find-mentors.jpg` (810 x 2000, measured to the pixel).
Code: `lib/features/mentorship/`. Tests: `test/mentorship_test.dart` (widget and API-table tests), `test/mentor_directory_*_test.dart` (the 11 Dec 2026 pass, below), `test/golden/mentorship_golden_test.dart`, `test/golden/mentor_directory_golden_test.dart`, `test/live/mentorship_live_test.dart` (the local API, signed in as Bharat).
Seed: `tool/seed/mentorship.ts` (the 48 listed mentors, the cohort, the storefront; nothing in it changed for this pass but the closing log lines).

## The screens

| Screen | Where | What it is |
| --- | --- | --- |
| `MentorshipScreen` | the Mentorship tab | The landing (since 11 Dec 2026, the website's order): the Home header, "Explore by Companies", the first mentor grid, "Explore by Expertise", the second grid, "ICR Mentorship in Numbers" (one plain line of figures), "New to ICR" (the newest listed mentors), the "Become an ICR Mentor" band (only for someone who could still apply — `canOfferToMentor`, as the website hides its band from a mentor, an applicant and staff; `offerMentoring`), "Featured Sessions" (the next group sessions with a seat) and "Cohort Programmes" (up to six open programmes in a swipe row). The cards wear the website's ribbon and standing line. |
| `FindMentorsScreen` | pushed over the tab, bottom bar kept | The directory: title bar with the search box, "Find Mentors" with its match count, an "All" chip then the category chips, the filter row (Filters (n), Sort, City), "Filtered By", "Matched to My Goals" (Career Pro, only while nothing narrows the list), the 2-column mentor cards with the save heart and the standing line, "Showing 8 of 48"; the next page is fetched as the list is scrolled (since 9 Nov 2026; no "Load more mentors" button). The Filters sheet is the website's filter column (11 Dec 2026). |

## Wiring

```dart
ChangeNotifierProvider<MentorshipController>(
  create: (c) => MentorshipController(
    AppConfig.demo ? DemoMentorshipRepository() : ApiMentorshipRepository(api: c.read<ApiClient>()),
  ),
  child: ...AppShell(
    mentorship: Builder(
      builder: (ctx) => MentorshipScreen(
        onBack: () => AppShell.selectHome(ctx),
        onOpenMentor: (context, mentorId) => openMentorProfile(context, mentorId),
        viewer: _viewer,
        onAccount: () => AppShell.openDrawer(ctx),
      ),
    ),
  ),
)
```

Unchanged from before, so `app.dart` needs nothing. This pass only **added optional parameters**:

* `MentorshipScreen({required onBack, required onOpenMentor, required viewer, required onAccount, OpenSite openSite = openSitePage})`. `openSite` is how the screen opens a page of the website ("Apply as Mentor", the cohort's "Know More", the bell); tests pass a recorder, the app takes the default.
* `FindMentorsScreen({required onBack, required onOpenMentor, category, search, company, companyOnAccount, controller, openSite})`.
* `openFindMentors(context, {category, search, company, companyOnAccount, required onOpenMentor, openSite})` pushes it. A pushed route sits above the shell's providers, so the helper re-provides the `MentorshipController`.
* `FindMentorsController(repository, {category, search, company, companyOnAccount, minExperience})` can start in any filter state; `clearCompany()` is new.
* `Mentor.userId` is new (what a follow is keyed on). `MentorFilters` gained `company` and `companyOnAccount`.
* `MentorshipScreen` reads `onBack` for symmetry only: the tab wears the Home header, which has no arrow.
* `onOpenMentor` is `openMentorProfile`; this feature imports nothing from `mentor_profile`.

## Endpoints used

| Call | For |
| --- | --- |
| `GET /mentorship/mentors` (`page`, `limit` 8 / 24 / 48, `sortBy`, `sortDir`, `competencies`, `minExperience`, `search`, `companies` (comma-separated), `city`, `topOnly`, `audiences`, `freeOnly` or `maxPlanPaisa`, `certifications` (comma-separated), `mode`, `languages`) | The directory, the landing's grids (the best rated, the most sessions, and `sortBy=createdAt&limit=24` for "New to ICR"), Find Mentors, its `meta.total` ("48 matches") and `meta.hasNext` (whether another page is fetched on scrolling). `availableOnly` is never sent since 11 Dec 2026 (the API ignores it). |
| `GET /mentorship/mentors/facets` | The category chips (`competencies`: label and mentor count), the topics, the count behind "50+ Domains", the City sheet's cities, and the Filters sheet's companies, certifications, languages and audiences. |
| `GET /mentorship/public-stats` | `listedMentors` for the banner's "Join 60+ senior leaders"; with `mentorshipsCompleted`, `competencies` and `cities`, the numbers line. An aid. |
| `GET /mentorship/programmes?status=OPEN&limit=6` | "Cohort Programmes": each card's name, `enrolmentCount`, organiser, `coverUrl`, slug. An aid. |
| `GET /mentorship/group-sessions?limit=8&availableOnly=true&sortDir=asc` | "Featured Sessions" (the first four shown): title, `scheduledAt`, `seatsLeft`, `pricePaisa`, focus areas, competencies, mode, host, `myStatus`. An aid. Since 11 Dec 2026 the landing reads no mentor's storefront (`/mentor-services/mentors/:id`). |
| `GET /mentorship/mentees/me/access`, then `GET /mentorship/mentors/recommended` | "Matched to My Goals": `capabilities.mentorshipSmartMatch` false is the locked row; true asks for the ranking (a bare list, first four). A 403 there is locked too; any other failure is no shelf. |
| `GET /mentorship/mentors/saved/ids` | Which mentors the member saved (part of "your network", and the hearts). Read again for the landing, every first page of Find Mentors and "Matched to My Goals", so a save made on a profile or in Saved Items shows there; a later page keeps its first page's. |
| `GET /members/me/following` | The members they follow (part of "your network"). A mentor is a member, matched on `user.id`. |
| `GET /mentorship/mentees/me` | The member's own `focusAreas`, which select their topics. Answers 200 with an empty body until a mentee profile exists; the app reads that as "none". |
| `GET /auth/me`, `GET /companies/:id` | The company the member acts for (part of "your network"). |
| `POST` / `DELETE /mentorship/mentors/:id/save` | Save and unsave (controllers only, see below). |
| `GET /notifications/unread-count` | The bell's dot. |

Each of the member-specific reads (following, mentee profile, company) is an aid: one that fails leaves that signal out and never the landing. The two mentor grids are not an aid: if either read fails the landing says "Couldn't load mentors" and "Try again" asks again, rather than drawing empty shelves. The landing costs about a dozen requests a load (the API allows 120 a minute per address).

Website pages opened where the app has no screen: `/notifications`, `/mentorship/programmes` and `/mentorship/programmes/<slug>`. "Apply as Mentor" opens `/mentorship/become-a-mentor`, which the app routes to its own form (`BecomeMentorScreen`).

## What the API cannot give, and what the screen shows

| Design element | What it shows instead |
| --- | --- |
| "Top Mentors in My Network" (both grids) | ICR has no mentor network or connections. Both grids carry the design's title, with "My" for the member's own (owner, 9 Dec 2026). The first is "your network": the mentors the member **saved**, **follows**, or who **work at the member's own company**, ahead of the rest, each group best rated first, then the best rated; with no ties it is simply the best rated (the design's eight, in its order, for Bharat). Councils are not used: the directory rows say nothing about a mentor's councils. The second grid is the most sessions delivered, without repeating a face from the first. Both are scoped to the lit domain. |
| "8+ Domains" | The count of domains a listed mentor has, **rounded down to the nearest 1, 5, 10, 50 or 500 with a plus** (`mentorship_format.dart`): 8 → "8+", 14 → "10+", 58 → "50+ Domains", 64 → "60+". Never rounded up, so it is never a claim the data does not carry. The pill is 83.5 x 20 dp at the design's place (the design's blurred edge reads 85 x 22). |
| Category chips: "Operations & FM" lit, "Sustainability & ESG", "Smart B..." | The most-listed domains from `facets`, eight on the landing and all of them on Find Mentors. The landing opens with the most-listed domain lit, as the design does; tapping the lit chip returns to it. Find Mentors opens on the landing's lit domain and brings its chip into view when it is out of the visible part of the row. Glyphs are picked by keyword (`domainGlyph`), since the API has no icons. |
| Company tiles: Microsoft, Amazon, JLL (red), CBRE (blue), CBRE, JLL, Google, Infosys | No endpoint. They are derived from the 48 top-rated mentors in the lit domain, as the website's landing does: the company on the mentor's account, else the organisation on their current role, most mentors first, eight at most. The design's second row repeats CBRE and JLL; real companies cannot repeat, so live it reads Google, Infosys, Cisco, SpaceX. A tile draws the company logo when the account has one (none do in the seed), else the name as a wordmark **coloured by a small palette keyed by name** (`MentorshipBrand`): JLL a deep red `#9B1D24`, CBRE a steel blue `#2A5C8C`, every other name in the design's ink `#111C2D`. Sampled from the design, which is darker than a brand red or green would be (its JLL strokes bottom out near `#742024`, its CBRE near `#21496C`; the values are set between that and what the eye reads). The tile has **no outline**: the design's edge measures 253 of 255, i.e. none. |
| Company tile, tapped | Find Mentors opens with a removable **"Company: SpaceX"** chip in Filtered By, the search box empty, in the landing's lit domain (the tiles are counted within it). Since 11 Dec 2026 every company goes as `companies=`: the API matches the company on a mentor's account **or any organisation in their career** (case aside), so a company known only from a role is found too, and typed words sit beside the chip. |
| Mentor card: seal | Drawn when `status == APPROVED` (every directory row is). |
| Mentor card: "VP Facility Ops @ Infosys" | `career.currentRole` as "Title @ Organisation", else the mentor's own `headline`. |
| Mentor card: cover photo | `coverImage`: an upload path is drawn as a photo; one of the website's eight ready-made cover ids is drawn as its gradient band; none gives the brand-blue band. |
| Mentor card: expertise chips | The first three `competencies`. |
| "Explore by Expertise" and "Learn from top topics" | The topics are the domains ranked ninth onward in `facets` (the API has no topic list); the block hides when there are none. **The design's red and blue chips** are worked out: **red = selected**, the topics among them that are in the member's own `focusAreas` (`GET /mentorship/mentees/me`), else the two most-listed; **blue = suggested**, the two most-listed others. Every other chip is neutral. A topic opens Find Mentors on that domain. The design's one grey-filled chip is a pressed state, so it is demo only. **Since 29 Oct 2026 the chips are as wide as their words and wrap** (the design's three-to-a-row grid shrank "Communication & Stakeholder Management" to a third of its neighbours' size); a name wider than the row is cut with an ellipsis. |
| Banner "Join 3,000+ senior leaders guiding emerging facility managers and corporate real estate professionals." | The design's sentence with the number the API gives, rounded down with a plus: "Join 60+ senior leaders ..." (`public-stats.listedMentors`, 64). The woman's photo is the design's own, **bundled** (`mentorBannerPhoto`, cut from the design at 83 x 108 px, so soft), drawn live as well as in the demo, since the API has no picture for the band. |
| "UPCOMING COHORT": "32 Leaders Registered" | The first open programme: its name and "32 Registered" from `enrolmentCount` (that counts mentors and mentees, so "Leaders" is not claimed). The API does not say who registered, so the three RK / AN / SJ circles become the organiser's photo (or initials) and one circle for everyone else ("+31"). Behind the card the programme's own `coverUrl`, blurred and washed out like the design's city photo (flat grey when there is none). Hidden when no programme is open. |
| "Featured Advisory Sessions" | Gone since 11 Dec 2026, as on the website: **"Featured Sessions"** is the next four group sessions with a seat (`GET /mentorship/group-sessions`), each a row with its pill ("PAID MASTERCLASS", the first focus area, the first competency, else "VIDEO CALL CLINIC"), its title, "WED, 17 DEC, 6:30 PM · 4 SEATS LEFT", the host and a button (View Session, Join Waitlist, Full, Reserve a Seat, Register Free). A row and its button open `/mentorship/groups/<id>`; View More opens `/mentorship/groups`. |
| "48 matches" | `meta.total`. (The API counts the pre-filter set when a price ceiling is on.) |
| "Filters (2)" | One per chip in Filtered By, the words left out: the domain, the city, Top Mentors, the audience, the budget, the years, each company, each certification, the format and the language. |
| "Sort: Top rated" | Since 11 Dec 2026 the website's words: "Sort: Recommended", then Most Mentored, Most Sessions, Most Experienced, Newest (`sortBy` rating, menteesHelped, sessionsCompleted, yearsExperience, createdAt). |
| "Exp: 10+ Yrs" | `minExperience`, chosen as 5+, 10+ or 15+ in the Filters sheet; the chip's cross clears it. |
| "Showing 8 of 48 mentors in this category" and the bar | Loaded count, `meta.total`, and the fraction between them; "in this category" only while a category chip is on. The next page of eight (real page 2, 3 ... of the API) is fetched when the list comes within 400 dp of its end, and again when a page leaves the list shorter than the screen; a small spinner shows under the bar meanwhile (owner, 9 Nov 2026: "infinite scrolling"). |
| Save / bookmark a mentor | Since 11 Dec 2026 a heart at the cover's top-left on every Find Mentors card (the website's directory has one there), saved optimistically and put back with the API's message in a snackbar if refused; none on the viewer's own card. The landing's grids draw none, as the website's landing does not. (The save is live: it feeds "your network".) It says "Save Mentor" / "Remove Saved Mentor", and the mentor's page draws the same heart (`MentorSaveButton`); a save on either, or a Remove in Saved Mentors, shows on the other screens at once (`MentorSaves`, `mentor_saves.dart`; the directory's later pages lay it over the saved mentors they read earlier). 18 Dec, Round 1 review X1. Quick taps on one heart are sent one at a time, in order; only the last tap's answer settles it (a refused one turns it back to what the API last took), and the other screens are told once, so it never comes back on for a moment (`MentorSaveQueue`, 18 Dec, the review of X1). |

## Every control, and what proves it

W = `test/mentorship_test.dart` (what the API cannot change), L = `test/live/mentorship_live_test.dart` (the local API, Bharat).

| Control | What it does | Proved by |
| --- | --- | --- |
| Landing: header search | Submitting opens Find Mentors with those words in the box (an empty search opens nothing); not narrowed by the lit domain | W "the header search opens Find Mentors with the words", "an empty search opens nothing", "the header search is not narrowed..."; L "the search box finds a mentor by name" |
| Landing: category chips (both rows) | Re-scope both grids, the tiles and the topics to that domain; the lit chip again returns to the default | W "a category chip re-scopes the shelves..."; L "a category chip re-scopes both grids, live" |
| Landing: company tile | Opens Find Mentors with the "Company: X" chip in the lit domain, search box empty | W "a company tile opens Find Mentors on its chip...", "...after another domain was lit..."; L "a company tile narrows to that employer behind its chip" |
| Landing: topic chip | Opens Find Mentors on that domain | W "a topic chip opens Find Mentors on that domain"; L "a topic chip from the landing is a domain the directory filters on" |
| Landing: the grids' "View More" links | Open Find Mentors on the lit domain in the grid's own order (the best rated, Most Sessions, Newest for "New to ICR"), bottom bar kept with Mentorship lit | W "View More opens...", "the second View More..."; `mentor_directory_landing_test.dart` "View More sorts" |
| Landing: the Domains pill ("15+ Domains") | Opens **"All domains"**, a sheet listing every domain a listed mentor has (`overview.domains`, the whole `facets.competencies` list, with each count); a pick opens Find Mentors on that domain. Fixed 29 Oct 2026: it used to open Find Mentors on the lit chip, so the "15+" could never be seen. | W "the Domains pill lists every domain..." |
| Landing: mentor card | Opens that mentor's profile (`onOpenMentor`) | W "a mentor card opens that mentor's profile"; L "every card opens a mentor that exists" |
| Landing: "Apply as Mentor" | Opens the become-a-mentor form, `/mentorship/become-a-mentor` (`becomeMentorFormPath`), as the website's `useBecomeMentorHref` does; the banner's own link wins when the API sends one (18 Dec, Round 1 review X2: before, it opened the page about mentoring, `/become-a-mentor`). The band and the empty state's button are drawn only while `offerMentoring` is true: the shell passes `canOfferToMentor(user)` (`session_user.dart`: no mentor profile in any state, mentors nobody, not staff — `mentorStatus` and `mentorsSomeone` ride on `/auth/me`) | W "Apply as Mentor opens the website's page" |
| Landing: a programme's "Learn More" | Opens that programme's page on the website; "Cohort Programmes" View More opens `/mentorship/programmes` | W "the cohort card's button opens its programme"; `mentor_directory_landing_test.dart`; L (the programme and its slug exist) |
| Landing: a featured session (row or button) | Opens `/mentorship/groups/<id>`; its View More opens `/mentorship/groups` | W "each featured session opens its page on the website"; `mentor_directory_landing_test.dart`; L (the session exists) |
| Landing: bell | Opens `/notifications` | W "the bell opens the notifications on the website"; L "the bell's number is the API's unread count" |
| Landing: pull to refresh | Reads the landing again | W "pulling down reads the landing again"; L "pulling down reads the landing again and gets the same answer" |
| Landing: a failed load | Says why; "Try again" asks again | W "a refused load says why, and Try again asks again", "a mentor grid that cannot be read fails the landing" |
| "Your network" (saved, followed) | A saved or followed mentor leads the first grid; taking it back restores it | L "a saved mentor leads the first grid...", "a followed mentor leads the first grid too...", "the optimistic save through the controller..."; W "your network: saved, followed and same-company mentors lead...", "with no ties..." |
| Find Mentors: Back | Leaves the screen | W "Back leaves the screen" |
| Find Mentors: search box (and its cross) | Searches by the words; the cross brings everyone back | W "the search box searches by the words typed", "the clear cross..."; L "the search box finds a mentor by name, and clearing it brings every mentor back" |
| Find Mentors: category chips | Narrow to a domain; the lit chip again clears it; a chip far down the row is scrolled into view | W "a category chip narrows...", "opening on a domain far down the chips brings its chip into view"; L "a category chip narrows to that domain" |
| Find Mentors: Filters sheet, experience | 5+ / 10+ / 15+ years, shown as "Exp: n+ Yrs" with a cross | W "the Filters sheet sets the minimum experience...", "the cross on the Exp chip takes the filter off"; L "the minimum-experience filter keeps only mentors with that many years" |
| Find Mentors: Filters sheet | The website's eight sections (Top Mentors, Mentorship Offered To, Budget, Experience, Companies, Certifications, Mentoring Format, Language), each a chip in Filtered By; "Free Slot" is gone (11 Dec 2026) | W "the sheet's switch is Top Mentors..."; `mentor_directory_filters_test.dart`; L "Top Mentors asks for top mentors only", "Free Programme asks for mentors who sell no plan", "two companies go as one `companies` list" |
| Find Mentors: "Matched to My Goals" | Up to four ranked mentors with hearts, only while nothing narrows the list; locked, "See Plans" opens `/career/plans` | `mentor_directory_matched_test.dart` |
| Find Mentors: a card's heart | Saves or unsaves the mentor; a refusal puts it back and says why | `mentor_directory_cards_test.dart` |
| Find Mentors: "Clear all" | Takes off every filter "Filters (n)" counts (words and sort stay) | W "Clear all in the sheet takes off every filter the chip counts"; L "the Filters sheet's Clear all state is the whole directory" |
| Find Mentors: Sort | Recommended, Most Mentored, Most Sessions, Most Experienced, Newest | W "the sort menu orders the directory by what is chosen"; L "every sort reaches the API and the cards come back in that order" |
| Find Mentors: "Company: X" chip | Stays out of the search box; its cross takes it off | W "the company chip stays out of the search box...", "a company chip leads the filter row..."; L "a company tile narrows to that employer..." (and the `companies` filter path: "a company goes to the directory's own `companies` filter") |
| Find Mentors: scrolling to the end | Appends the next real page and moves the bar; a first page shorter than the screen is followed by the next without a tap; the "All" chip clears the domain | W "scrolling to the end fetches the next page...", "a first page shorter than the screen...", "the \"All\" chip clears the domain"; L "Load more mentors reads the real next page, and the pages add up to the total", "a filter changed after Load more starts again from page one" |
| Find Mentors: card | Opens that mentor's profile | W "a card opens that mentor's profile" |
| Find Mentors: bell | Opens `/notifications` | W "the bell opens the notifications on the website" |
| Find Mentors: pull to refresh | Reads the directory again, filters kept | W "pulling down reads the directory again"; L "pulling down reads the directory again and keeps the filters" |
| The design's state | Operations & FM + 10+ years is "Filters (2)", "Exp: 10+ Yrs", "48 matches", "Showing 8 of 48 mentors in this category" | W "the design's state..."; L "the design's state: ... is 48 matches" |
| Counts promised with a plus | 8 / 14 / 58 / 64 / 3,120 round down; never up | W "counts promised with a plus" |
| Company wordmark colours | JLL red, CBRE blue, the rest ink | W "the company tiles' colours", "the company tiles are coloured by brand" |
| Topic tints | Red selected (own focus areas, else top two), blue suggested | W "topic tints...", "the member's mentee focus areas select their topics..."; L (the seeded topics read red, red, blue, blue) |

The live file signs in once and retries a request the API turns away with 429, because a landing load alone is a dozen requests and other people's tests share the address. What it writes (a save, a follow) it takes back in a `finally`; its last test checks Bharat's saves and follows are as it found them.

## Demo content

`DemoMentorshipRepository` (behind `AppConfig.demo`) reproduces both designs exactly: the eight cards with their names, roles and chips (Rajesh Sharma twice, Lisa Cheng, David Kim, Sophia Patel, Michael Johnson, Emma Thompson, James Rodriguez), the eight company tiles (coloured by the palette, as live), the nine topics with the design's own tints, the banner copy, two programmes ("FM Leadership & ESG Masterclass", "32 Leaders Registered", and a second so the row swipes), three group sessions (one for each kind of button), the numbers (48, 120, 15, 12), "Matched to My Goals" (Sophia, Michael, Emma, James), facets for every Filters section, "8+ Domains" and "48 matches". A company filter matches the role's company. Cover and avatar photos are cut from the Find Mentors export at its 2x scale into `assets/images/demo/mentorship/` (`cover_<id>.jpg`, `avatar_<id>.jpg`; the banner photo comes from the landing and is low resolution). More pages repeat the eight cards under new ids up to 48.

## Verification

Goldens (`flutter test --tags golden test/golden/mentorship_golden_test.dart`, add `--update-goldens` to refresh) write to `build/screens/`:

* `mentorship_landing.png` (780 x 5658, the 390 x 2829 frame above the shell's bar) and `find_mentors.png` (780 x 1874): the designs' content, to compare;
* `mentorship_landing_live.png`: the landing as the live API fills it (the pill "50+ Domains", the eight real tiles, red and blue topics, the banner sentence, the cohort card with its cover and "+31"), a render to look at;
* `find_mentors_company.png`: Find Mentors on a company tile (chip first in the row, "Filters (3)").

Compare with:

```
python tool/design/measure.py docs/designs/find-mentors.jpg --flatten --frame 16,14,794,1994 --out fm.png
python tool/design/devcompare.py build/screens/find_mentors.png fm.png side.png
```

The landing design is 269 px wide inside its frame (crop 6,5,275,1994 and upscale to 780 wide) before it lines up with `devcompare.py`.

### Measured deviations

Method: ink bands (rows holding dark text, avatars, headings) are found in the design and in the render, paired in order, and compared by their top edge and by their ink-weighted centre (the centre is steadier against the landing's blur). Differences are in dp, render minus design.

**Landing** (blurry design): 86 bands paired. By top edge mean -0.06 dp, 84 within 2 dp and all 86 within 3; by centre mean +0.18, 83 within 2 and all 86 within 3. This pass fixed: the first grid's heading gap (-1.3 dp, given back below it), the row gap (+0.4 dp, given back below each grid), the "Learn from top leaders" line (+0.9 dp), the session cards' inner gaps (title to blurb -2.0, blurb to button +3.3, pill to title +1.0, the third card's top rule -4.4) and the gap under the "Featured Advisory Sessions" heading (-1.9). What is left over 2 dp: the second-row names of both grids (+2.1 to +2.6, a design that spaces its two-line cards 1.5 dp wider than its one-line ones). The pill, tiles, topic grid, banner, cohort card and sessions are within 2 dp.

**Find Mentors** (precise design): 32 bands, mean +0.08 dp, all within 2 dp (31 by centre, the last at +2.2). The search box and the bell sit where the design has them; "Showing 8 of 48 mentors in this category" and the bar are within 1 dp; "Load more mentors" within 2.5 dp.

Things drawn differently: the design's grey-filled first topic chip (a pressed state); the banner's photo is the soft low-resolution cut at the right where the design has a full-width tinted photo; the second tile row's CBRE and JLL (real companies cannot repeat); company wordmarks are Work Sans where the design's are logo faces; category glyphs are Lucide, the design's are Material; mentor-card corners are 6 dp.

## API behaviour worth knowing (the portal was not touched)

* **`sortBy=yearsExperience&sortDir=desc` lists a mentor with no years first** (Postgres sorts NULL first on a descending sort), so "Most experienced" can open on a card with no experience. The fix is `nulls: 'last'` in the portal's `orderBy`; the app cannot patch it without breaking the pages.
* **`companies` matches the company on a mentor's ICR account or any organisation in their career**, case aside (`mentor-profile.service.ts`, origin/main), so the app sends every company that way since 11 Dec 2026. (Before, it matched the account only, and the app filtered a role-only company by words.)
* **`GET /mentorship/mentees/me` answers 200 with no body** for a member with no mentee profile.
* **120 requests a minute per address** (`ThrottlerModule`): the landing is about a dozen requests a load, so a burst of refreshes next to a test run can be answered 429, which now fails the landing visibly ("Couldn't load mentors") instead of emptying it.

## Left out

* The shell's bottom bar (the shell draws it).
* Any mentor ratings on the card, and the website's competency taxonomy beyond what `facets` returns.
* A direct "Book" deep link from a session card: `mentor_profile`'s `showOfferingSheet` takes that feature's own model, so a card opens the mentor and the offering is one tap further. Wiring one is a change to `app.dart`'s `onOpenMentor` (the lead's file).

## Shared kit

Reused unchanged: `HomeHeader`, `TitleBar`, `IcrSearchField`, `IcrChip`, `ChipRow`, `Hairline`. Own copies or additions inside this feature: `CategoryChipRow` (a scrolling row of its own now, so it can bring the lit chip into view), `MentorCard`, `LandingHeading`, the company tiles, topic grid, banner, cohort card and session cards (`widgets/`), `MentorshipNotice` (the Jobs screen's `_Notice` is private), `mentorship_format.dart` (the "+" rounding) and `MentorshipBrand` (the wordmark palette). `TitleBar` is given a custom `leading` and a padded `middle` so the search box starts and ends where the design's does.

## 9 Nov 2026: "All" and infinite scrolling on Find Mentors

The owner: "this page should have the filter All, and infinite scrolling: if he scrolls, the API should fetch the next view of the mentors." `CategoryChipRow` takes `allLabel`/`onAll` (Find Mentors passes "All"; the landing's row has none); `FindMentorsScreen` owns a `ScrollController` and asks `loadMore()` within 400 dp of the end and after any frame that leaves the list shorter than the screen (`autoLoad`, on by default; tests that pin the first page pass false). The "Load more mentors" button is gone; the foot keeps "Showing N of M" and the bar, with a small spinner while a page is on its way.

## 12 Nov 2026: Message on a mentor's card

Owner: "connect to message them and click on the other space it will goes to profile". Every mentor card (the
Mentorship tab's grid and Find Mentors) has a **Message** button at its foot (`MentorCard.onMessage`, through
`MentorRow` / `MentorGrid`): it opens a plain conversation with the mentor's account (`MessagingLauncher.withPerson`,
`POST /messaging/conversations`, reused when the two already share one). The rest of the card opens the profile as
before. No button on a card whose mentor has no account id, nor on the viewer's own card. The buttons of a row sit
level at the cards' foot. The website's directory cards have no such button; the profile's own "Send message" is
unchanged (the pairing's thread, else the request sheet).

## 13 Nov 2026: copy refined to the client's standard

The client asked for the on-screen text to be refined "crisp, for global standard", in the style of the wording they marked up for sign-in and Settings. Wording only: no layout, colour or behaviour changed. Names of things a person taps or reads as a label are in Title Case; sentences are in sentence case with a full stop; no dash is used as punctuation; "pick" and "tick" read "select", "is told" reads "is notified", "show up / land here" reads "will appear here", and a load that fails reads "Unable to Load …". The title of an empty state or an error block is a heading (Title Case, no full stop: "No Purchases Yet", "Unable to Load Mentors"); the line under it is a sentence. The retry button reads **Try Again**.

* The card's **Message** button (the owner's 12 Nov wording) is unchanged.
* Left as they are: the banner ("Become an ICR Mentor & Shape the Next Generation", "Apply as Mentor"), the section headings (already Title Case), the kind names ("1:1 Session", "Async Query", "Group Session", "Resource"), the search hint, counts ("48 matches", "Showing 10 of 48 mentors"), the "UPCOMING COHORT" overline, and the sample content in `demo_mentorship_repository.dart`.

| Old | New |
| --- | --- |
| Couldn't load mentors | Unable to Load Mentors |
| No mentors match | No Matching Mentors |
| No mentors are listed yet | No Mentors Listed Yet |
| Mentors show up here as ICR approves them. | Mentors will appear here once ICR approves them. |
| {slaHours} Hrs TAT | {slaHours}-Hr Reply |
| Only mentors with a free slot | Free Slot Only |
| Be the first to guide the next generation of facility and real estate leaders. | Apply to guide the next generation of facility and real estate leaders. |
| Learn from top leaders at top enterprises | Learn from top leaders at top enterprises. |
| Learn from top topics | Learn from mentors on top topics. |
| Buttons, headings, tabs, chips, field labels and status names to Title Case: 13 strings | e.g. "Cohort programme" → "Cohort Programme"; "Clear filters" → "Clear Filters"; "Free slot" → "Free Slot" |

## 7 Dec 2026: suggestions, a City sheet and "Filtered By" on Find Mentors

The website's directory search of 4 Dec 2026 (`DirectorySearch.tsx`, `CitySearchField.tsx`), as the owner confirmed it
(mentoring design 12–14, `docs/mentoring/MENTORING_SIDES.md` §5). No API change: every call below already existed.

* **Suggestions while typing** (`widgets/mentor_suggestions.dart`). The box's hint reads "Name, company, domain or
  topic", the website's words, whole in the 40 dp box (the longer "Search mentors by …" was cut). While it has focus and holds two
  letters or more, a white panel covers the page under the title bar: up to three domains and three companies from
  the facets at once (labels holding the words, those starting with them first), then up to four mentors from
  `GET /mentorship/mentors?search=<words>&limit=4` 250 ms after typing pauses, added below so the row under the finger
  never moves; the last mentors stay until the answer for new words arrives, and an answer to older words is dropped.
  Rows are drawn as the app search's `HitRow`. No "no results" row: with nothing to suggest there is no panel. Domain
  sets the category (its chip lights); Company sets "Company: …", sent as `companies=`; Mentor opens the profile; a
  pick leaves the box and puts back the words already searched. The keyboard's Search searches the words; the × empties
  the box and lifts the search.
* **City** (`widgets/mentor_city_sheet.dart`). The filter row is Filters (n), Sort, City; set, the pill reads "City:
  Pune" on the brand's tint. Its 75 % sheet is the head-office picker's look: "City" with nothing beside it (the
  handle, a tap above the sheet and Back close it, changing nothing), a field ("Search city", a × "Clear City" that
  lifts the city at once), **Cities With Mentors** (the
  facets' cities, the eight busiest at rest, six while typing, each "9 mentors" / "1 mentor", the city in force
  ticked) and, from two letters after 300 ms, **Other Places** (`GET /locations/search?q=`: ICR's city list, and from
  three letters Google's places, which ICR pays for per lookup; those already listed left out; six; "State, Country"
  under an Indian place). A row sets the city (a listed one's own spelling, a place's bare city, so "Dubai" for
  "Dubai, United Arab Emirates"); Search sets the typed words, in the directory's spelling when it holds the city.
  Sent as `city=`.
* **Filtered By** (`widgets/filtered_by_row.dart`), under the filter row while anything narrows the list: the words
  (with a magnifier), the domain, the city, "Company: …", "Exp: n+ Yrs", "Free Slot", each taken off by a tap on it or
  its circled × (the list reads its first page again), then **Clear All**, which takes every filter and the words off
  and keeps the sort. The Company, Exp and Free Slot chips left the filter row. "Filters (n)" counts the city; the
  empty list's "Clear Filters" keeps the sort too (it used to reset it). The Filters sheet's own reset reads "Clear
  Filters" too (it was "Clear All"): it keeps the words and the sort, where the row's Clear All also takes the words
  off.
* **Code**: `MentorFilters.city`; `MentorFacets`, `CityChoice`, `MentorSuggestions`, `rankFacets`;
  `MentorshipRepository.facets()`, `suggestMentors(words)` and `places(query)` with working defaults (a class that
  `implements` the repository still writes them: Dart lends no bodies to an interface); `FindMentorsController` takes
  `city` and `suggestDelay` and gained `facets`, `suggestions`, `draft`, `typed`, `pickDomain`, `pickCompany`,
  `setCity`, `clearAll` (the category chips now come from `facets()`); `openFindMentors(…, city:)` and
  `FindMentorsScreen(city:)`; `IcrSearchField` takes an optional `onChanged` and `focusNode`.
* **Tests**: `test/find_mentors_search_test.dart`, `test/find_mentors_city_test.dart`,
  `test/find_mentors_filters_test.dart` (over `test/helpers/find_mentors_world.dart`, the design's cast);
  `test/golden/find_mentors_search_golden_test.dart`: `find_mentors_suggestions.png`, `find_mentors_city.png`,
  `find_mentors_filtered.png` (411 × 914 dp). `find_mentors.png` and `find_mentors_company.png` were redrawn for the
  City pill and the Filtered By row; `mentorship_landing.png` and `mentorship_landing_live.png` for PR #15's cards
  without a tick.
* Since mentors list themselves (1 Dec 2026) no tick sits beside a mentor: PR #15 took it off the cards, and this pass
  off the Saved Mentors card and the app search's mentor hits (companies and suppliers keep theirs).

## 9 Dec 2026: the search box keeps the keyboard; the clear cross

* The suggestions panel no longer closes the keyboard. Find Mentors' layers (the page, the panel, the title bar) each have a key, so when the panel comes or goes the title bar keeps its place and the search box keeps its keyboard. Unkeyed, the panel's arrival rebuilt the bar in another layer's slot: the keyboard closed and the next letter was lost ("fac" read "fa"; device check, 8 Dec). Test: `test/find_mentors_search_test.dart` ("typed letter by letter, the box keeps the keyboard…", the keyboard shown once, then letters only).
* `IcrSearchField` (every screen's search box): with words and nothing after it, the clear cross keeps its 48 dp tap target and the 10 dp end margin goes, so the cross sits 25 dp in from the edge as the kit draws it (it sat 35 dp in). A box with a trailing glyph, or with no words, is unchanged. Test: `test/search_field_test.dart`. Goldens regenerated (9 Dec): `find_mentors_suggestions.png` (the cross 10 dp further out, and the caret now shows after "ener", as design 12 draws it, since the box keeps its input) and `find_mentors_filtered.png` (the cross). No other screen's golden has words in such a box, so none other moved.

## 9 Dec 2026: coming back from a mentor does not bring the keyboard back

The device re-check found that a result card tapped while the search box still held focus (the keyboard put away with the system Back) left the box focused, so coming back from the mentor's profile opened the keyboard again over the page, and the first Back only closed it. Flutter gives focus back to the box when the pushed page closes. Opening a card or messaging its mentor (`_openCard`, `_messageCard`) now takes focus from the box first, as a suggestion pick and the City sheet already did, and so do the Filters and Sort sheets. Tests: `test/find_mentors_search_test.dart` ("review D2…": with the keyboard up, a mentor's profile opened from a card, or the Filters sheet, is closed again, and the box has no focus and the keyboard stays shut). No golden moved.

## 9 Dec 2026: "Top Mentors in My Network" (owner)

Both grids of the landing are titled **Top Mentors in My Network** (`mentorNetworkTitle`): the design's title with "My", as the member's own things now read on every mentoring screen. Tests: `mentorship_test.dart`. Goldens regenerated (9 Dec): `mentorship_landing.png` and `mentorship_landing_live.png`, where only the two grids' title changed.

## 11 Dec 2026: the website's directory, its cards and the landing's lower half

The website's mentor directory and landing on origin/main (`FilterSidebar.tsx`, `ActiveFilters`, `MentorShelf.tsx`, `FeaturedSessions.tsx`, `ProgrammesRail`, the landing's `StatTiles`), brought to the app. No portal change: every call already existed.

* **Filters sheet** (`widgets/mentor_filter_sheet.dart`, `showMentorFilterSheet`), the website's column in its order: **Top Mentors** (a switch with its star: `topOnly`, 4.5 or higher from three mentees and ten sessions), **Mentorship Offered To** (Anyone or one career stage, `audiences`; shown when the facets have any), **Budget (Per Month)** (Free Programme, Under ₹10,000, Under ₹25,000, Under ₹50,000; one at a time, the lit one tapped again clears it; `freeOnly` or `maxPlanPaisa`), **Experience** (Any, 5+, 10+, 15+ Years), **Companies** (a field, "e.g., CBRE, JLL, Arup", and ticks for the four busiest employers and any chosen; a typed name is taken on Done, when the field is left, and by Show Mentors, as the website's field takes it on leaving), **Certifications** (a field that suggests only certifications a listed mentor holds, and the chosen ones as chips with a cross), **Mentoring Format** (Any Format, Video Call, Phone, In Person, Chat) and **Language** (Any or one; shown when the facets have any). The foot: **Clear Filters** (every filter off; the words and the sort stay) and **Show Mentors**. "Free Slot" is gone: the website dropped it on 27 Oct 2026 (every listed mentor takes requests) and the API ignores `availableOnly`, so the app never sends it.
* **Filtered By** follows the website's order: the words, the domain, the city, Top Mentors, the audience, the budget, "Exp: n+ Yrs", each "Company: …", each certification, the format, the language. Each chip takes off only its own value (one company of two). "Filters (n)" counts one per chip, the words left out.
* **A link to the website's directory** (`/mentorship/mentors?…`) opens on its filters: `MentorFilters.fromQuery` reads `q`, `sort`, `expertise` (or `category`), `cert`, `lang`, `company`, `for`, `free=1`, `budget`, `city`, `mode`, `exp` and `top=1`. A list the app holds one of (domain, audience, language) takes the first; an unknown sort is Recommended; an unknown mode or audience is dropped (the API would refuse the whole search); a budget or years that is not a whole number above nought is dropped, and so are years over 60. The route itself is the lead's (`lib/app_site_pages.dart`).
* **Sort** reads as the website's: Recommended, Most Mentored, Most Sessions, Most Experienced, Newest.
* **Matched to My Goals** (`widgets/matched_shelf.dart`), at the top of the list while nothing narrows it (no words, domain, city or filter; a sort is fine): four mentors from `GET /mentorship/mentors/recommended` with hearts, after `GET /mentorship/mentees/me/access` says the plan carries `mentorshipSmartMatch`. Without it, one row with no heading (the website heads only the matched cards), "Career Pro ranks the whole directory against your goals." with **See Plans** (`/career/plans`). Any other failure draws nothing.
* **Cards** (`MentorCard.showStanding`, `onSave`; My Mentoring's cards are unchanged): the website's ribbon, **FEATURED** or **TOP MENTOR**, a white pill with navy words centred on the photo's lower edge (a long press gives the website's sentence), and the standing line under the role: "★ 4.8 (12 reviews)", else "3 sessions delivered" ("1 session delivered"), else "New to the directory". The head grows 8 dp so the ribbon clears the name. The standing line is 11 sp, half a point under the role line as the website sets it (12 px under 12.5). The save heart sits at the cover's top-left as on the website's directory, on Find Mentors' cards only.
* **The landing's lower half**, in the website's order after the second grid: **ICR Mentorship in Numbers** (owner question 1, built as recommended: one plain line of figures with their words, hairlines above and below, no boxes, zeros left out, nothing when the stats cannot be read), **New to ICR** with the website's lead line "Recently listed mentors, taking on their first mentees." (owner question 2: the newest listed, `sortBy=createdAt`, no face from the grids above), the band, **Featured Sessions** and **Cohort Programmes** (owner question 3: the app's own cohort card kept, up to six in a swipe row, the next card peeking 48 dp; one programme is full width). "Featured Advisory Sessions" and its storefront reads are gone. Every one of these blocks is an aid: one that cannot be read leaves only itself out. Each grid's View More opens Find Mentors in that grid's order.
* **Not as on the website**: the ribbon sits on the photo's lower edge, not the cover's top-right (the heart is at the top-left and the app's cover is short); Companies and Certifications show while the facets have any **or** something is chosen (the website hides them with no facet, which would leave a chosen value with no way to see it in the sheet); the app's Clear Filters keeps the words (the website's clears them too; the row's Clear All still takes them off); the programme cards are top-aligned rather than of equal height.
* **Code**: `mentor_filter_labels.dart` (new); `MentorFilters` gained `companies`, `topOnly`, `audience`, `freeOnly`, `maxPlanPaisa`, `certifications`, `mode`, `language`, `fromQuery`, `cleared()` and lost `companyOnAccount` (`company` stays as a getter for the first company; `availableOnly` stays, does nothing); `MentorFacets` gained `certifications`, `languages`, `audiences`; `MentorshipRepository.matched()` (default: none); `MentorshipOverview` holds `cohorts`, `sessions`, `numbers` (`cohort` is the first); `FindMentorsController(initial:)`, `matched`, `matchedLocked`, `narrowed`, `removeFilter`, `toggleSave`; `openFindMentors(filters:)` and `FindMentorsScreen(filters:)`; `widgets/` gained `mentor_filter_sheet.dart`, `matched_shelf.dart`, `mentor_save_button.dart`, `mentorship_numbers.dart`, `featured_sessions.dart`, `programmes_row.dart`. `FindMentorsController(companyOnAccount:)` is accepted and ignored.
* **A budget page can come back empty** (review, 11 Dec): the API drops the mentors over a budget after reading the page, while `hasNext` still counts them all, so on the default sort the first page of "Under ₹10,000" is often empty with more to come. Find Mentors passes over an empty page to the next (up to `FindMentorsController.emptyPagesPassed`, 10, a read; then the list asks on as it would on scrolling), shows the spinner meanwhile, and says "No Matching Mentors" only when no page is left, as the website's list carries on under its empty state. Load more passes over empty pages the same way, and a page read for filters that have since changed is dropped.
* **An odd row is left out alone**: a group session or programme row the landing cannot read (not an object, a time or title that is not text) leaves out only itself, never the landing.
* **Tests**: `test/mentor_directory_query_test.dart`, `…_cards_test.dart`, `…_filters_test.dart`, `…_matched_test.dart`, `…_landing_test.dart`, `…_reads_test.dart` (over `test/mentor_directory_fakes.dart`); goldens `find_mentors_sheet_full.png`, `find_mentors_matched.png`, `mentor_cards_standing.png`, `mentorship_landing_lower.png`. Moved: `mentorship_landing.png`, `mentorship_landing_live.png`, `find_mentors.png`, `find_mentors_company.png`, `find_mentors_city.png`, `find_mentors_filtered.png`.
