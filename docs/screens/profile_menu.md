# Profile menu and Discover sheet

Two overlays that open over the shell: the **profile menu** (the drawer the header photo opens; design `docs/designs/profile-menu.png`) and the **Discover sheet** (the bottom sheet the Discover tab opens; design `docs/designs/discover-sheet.png`, its doors rearranged by the owner on 15 Dec 2026). Refined on 23 Oct 2026 to `docs/REFINE_BRIEF.md`.

## Wiring

```dart
// lib/app.dart (not edited by this feature)
AppShell(
  drawer: ProfileDrawer(screens: screens, onOpenCompany: …),  // screens: {'/councils': ..., '/events': ...}
  home: Builder(builder: (ctx) => HomeScreen(viewer: _viewer, onAccount: () => AppShell.openDrawer(ctx))),
  ...
  doors: screens,                              // the Discover sheet's in-app screens
)
```

* `ProfileDrawer({Map<String, WidgetBuilder> screens = const {}})` reads a `ProfileDrawerController` and the `AuthController` from Provider; `ProfileDrawerController.live({api, userId, seed})` / `.demo()`. `ensureLoaded()` runs on first build; `refresh()` reads again. **No public constructor changed.** One field was renamed, `ProfileDrawerData.chapterNames` to `chapterCities` (it holds the chapters' cities; nothing outside the feature read it).
* `DiscoverSheet({required ValueChanged<DiscoverDoor> onOpen})` (unchanged); the door's `sitePath` is the page it opens, `AppShell` decides in-app screen or website (`doors` map, else `openSitePage`).
* Goldens in `test/golden/screens_golden_test.dart`: "profile_drawer" (307 wide, the design's size) and "discover_sheet" → `build/screens/profile_drawer.png`, `discover_sheet.png`; the drawer drawn from the live API is `build/screens/profile_menu_live.png`.
* Tests: `test/profile_drawer_test.dart`, `test/discover_test.dart` (widget), `test/live/profile_menu_live_test.dart` (live, `flutter test test/live/profile_menu_live_test.dart`). The shell test that the header photo opens this menu is in `test/feed_screen_test.dart` ("inside the shell").

## The profile menu

### Endpoints

Every read fails on its own: the drawer keeps what the others returned, and a line whose read failed is simply not drawn (or shows the design's words, below), never a made-up number.

| Call | Gives |
|---|---|
| `GET /users/me/profile` | name, photo, cover (`coverImage`), `designation` (the headline under the name), verified, profile slug |
| `GET /members/:id` | the place (the city of the current role), follow counts (connections = followers + following, "500+" from 500), chapters (cities and the first one's code), councils |
| `GET /users/me/profile-performance` | "Profile Views" (`profileViewsTotal`) |
| `GET /forum/threads?authorId=<me>&limit=100` | "Post Impressions": the sum of `viewCount` over the member's discussions |
| `GET /mentorship/cpd/summary` | the "+12 CPD" pill (lifetime `totalHours`) |
| `POST /auth/logout` | Sign Out (sends the saved refresh token) |

### What the API cannot give, and what is shown instead

| Design | Shown |
|---|---|
| "500+ Connections" | the real count: followers plus following. The local database has 267 accounts that follow Bharat or that he follows, so the line reads "Bengaluru, Karnataka · 267 Connections"; at 500 or more it would read "500+" |
| "Post Impressions" | a discussion's views (the API counts no impressions) |
| "+12 CPD" | lifetime hours (`totalHours`), not this year's (`hoursThisYear`, which the Events board shows as 8.5 of 15). A member with none sees a chevron where the pill would be |
| the chapter badge "BLR" | the first chapter's city as an airport-style code (a known city) or its first three letters |
| the subtitles | "Bengaluru, Pune, New Jersey" (the chapters' cities, three at most and "& more" after), "Sustainability, ESG & Net-Zero +2" (the first council by its short name and how many more). A member with no chapter or council reads the design's own sentences ("Bengaluru, Mumbai, Delhi & more", "Sustainability, ESG & Smart PropTech") |
| the banner photo | Bharat's `coverImage`; a member with none sees the app's own banner |
| the headline and place of a member who has none | not drawn (no placeholders) |

### Seed

`tool/seed/home.ts` gives **Bharat Buyer** (the emulator's persona) the design's data: `designation` "Lead Operations Manager at TechCorp", `coverImage` `/uploads/design-home-cover_town.jpg` (the design's banner, copied into `uploads/`), a current role in Bengaluru (so the place reads "Bengaluru, Karnataka"), every active account following him and him following Marcus, Elena and ten mentors (267 connections), 42 profile-view rows, a CPD entry of 3.5 hours last year (lifetime 12 with the Events seed's 8.5), and three discussions of his own (1,204 views between them). His chapters and councils come from `events-councils.ts` (run first). What the seed changed in Bharat's row is recorded in `Setting` `design-seed:home`, so `powershell -File tool\seed\run.ps1 -Remove` (or `npx ts-node --transpile-only <path>\tool\seed\home.ts --remove` from `E:\ICR\irc-portal\backend`) puts his headline and cover back exactly as they were (verified: columns null again, follows 4, views 5, CPD 3).

### Controls and the tests that prove them

`W` = `test/profile_drawer_test.dart` (or the shell test named), `L` = `test/live/profile_menu_live_test.dart`.

| Control | What it does | Proved by |
|---|---|---|
| header photo (Home) | opens this menu | W (feed_screen_test) "inside the shell the header photo opens the real profile menu over the feed; Back closes it" |
| the photo, name, headline and place (one block; there is no "View Full Profile" button since 27 Oct 2026) | the member's own profile: the app's `/profile` screen, else the website's `/members/<slug>`; the menu closes behind it | W "there is no View Full Profile button; the photo and the name open…", "the line … under the name opens the profile too", "the photo opens the profile too", "the two counts … are plain" |
| YOUR COMPANIES (up to 3 of `GET /me/companies`, the company acted for first with an Active pill) | tap the active one: its page in the app (`ProfileDrawer.onOpenCompany`, app.dart → `openCompanyInsightsById`); tap another: it becomes the one acted for (`POST /me/companies/switch`, fresh session adopted through `CompaniesController`), the menu closes and "Now working as X." shows; "See all" (only with more than 3) opens My companies; no company: the whole block is left out, with no "Create a company" row (owner's call, 28 Oct 2026; a company is created from the account screens); a failed read, a staff account, or no account repository draws nothing; the last list shows at once on reopening (`ProfileDrawerController.cachedCompanies`) while it is read again | W group "My companies" |
| Chapters | `/chapters` on the website (the app has no chapters screen) | W the same test |
| Working Councils | the app's own Councils screen; with no screen it falls back to `/councils` | W "a row the app has a screen for opens it, and the others still open the website"; W the rows test |
| Get Involved & Volunteer | `/get-involved` on the website | W rows test |
| Saved Jobs ("Saved Items & Jobs" until 5 Nov 2026, the owner's rename) | `/career/saved` | W rows test |
| Requirements (was "My RFQ Requirements" until 3 Nov 2026) | `/rfq`: the app's Requirements board, everything posted on ICR, with the member's own list (My RFQ's), Post RFQ and Find work as chips on it (owner: "whatever is posted needs to be seen"; `docs/screens/rfq.md`) | W rows test; W `test/rfq_requirements_board_test.dart` |
| Find Work & Bid | `/manage/bids`: the supplier board | W rows test |
| Certificates & Badges | `/learning/certificates` | W rows test |
| Settings | `/profile?tab=security` (the website's security settings) | W rows test |
| Sign Out | closes the menu, signs out: the saved tokens go and `POST /auth/logout` carries the saved refresh token | W "Sign Out ends the session..." (the request's body is `{refreshToken: 'refresh'}`); L "Sign Out really ends the session..." (a throwaway Pooja sign-in, then `/auth/refresh` with the old token answers 401); L "Sign Out in the menu signs a throwaway Pooja session out, and the API then refuses its token" (the same through the drawer's button) |
| every row, the menu | the menu closes before the page opens (the browser is intercepted in the tests) | W rows test (`find.byType(ProfileDrawer)` is gone after each) |
| Back | closes the menu, nothing else happens | W "Back closes the menu and nothing else happens" |
| the lines | the API's, worded as the design words them | W "the member's lines are the API's, worded as the design words them"; L "every line of the menu is read from the API..." (each compared with the raw endpoint's answer) |
| a member with nothing | the design's words and dashes, no misleading zeros | W "a member with nothing yet reads the design's own words and dashes, never zeros that mislead" |
| a failed read | the rest still fills in | W "each read fails on its own..."; L "the menu's endpoints fail on their own..." |
| a wider pill | the row's title is scaled, never cut | W "a wider pill does not cut the row's title short" |
| the data rules | connections, chapters line, councils line, CPD label, badge code, initials | W "the data" group (six tests) |

The live drawer drawn from the API: L "the menu reads as the design, with the local database's content" (writes `build/screens/profile_menu_live.png`).

### The menu for every account (the owner's drawer design, 6 Nov 2026)

Every signed-in account gets the owner's drawer design under the same header (`ProfileDrawer.workspaces` from `workspacesFor`, `lib/features/workspaces/role_workspaces.dart`): five rows — **Company**, **Marketplace**, **Mentorship**, **Learning**, **Jobs** — each its icon on a grey tile (`#F2F4F6`, Lucide at weight 500 in `#004B83`), its name (14 sp semibold) and, on the right, what is live or a chevron; the row of the bottom bar's tab on screen is filled in ICR blue with white text (`AppShell.currentTab`; none on Home). Then **Account**: My Account, Saved Items, Referrals, Settings (13 sp, plain grey icons). Sign Out stays in Settings.

What a row holds is the website's sidebar for the role (owner, 5 Nov 2026), only the pages the app shows itself (`workspaceOpens`): Company = the company's own pages for the roles that run it (My Company, products, services, offices, certifications, Team, operations) plus "My companies" for every member (where they switch, join or create one); Marketplace = My Requirements for a buyer, Find Work & Bid and Advertise for a seller, and the public boards (Browse RFQs, Supplier Mart, Companies, Products, Categories); Jobs = the hiring pages for the roles that hire (Interviews alone for a hiring manager), the job board and the member's career pages; Mentorship and Learning as before. A Super Admin gets a member's menu (since 28 Dec 2026, below); a Learning Admin and a Partner Admin get their Learning Center console (Learn) and Settings alone. A row opens its pages as tabs (`WorkspaceScreen`).

What is live beside a row (`ProfileDrawerData`, each read failing on its own, nothing drawn while unread): Marketplace shows **LIVE RFQS** while `GET /rfq` has a total above zero; Mentorship shows **● Available** for a listed mentor (`mentorStatus` APPROVED) or **● Paused**; Jobs shows the board's total (`GET /jobs?limit=1&page=100000` — a page past the end, so no promoted job is served and no impression counted); Saved Items shows every kind the member bookmarked added up (`/jobs/saved`, `/mentorship/mentors/saved`, `/vendors/saved`, `/councils/saves/mine`, `/forum/saves/mine`; a kind the account cannot hold counts nothing). Referrals reads **Earn credits** — a referral earns ICR credits; the design's "Earn CPD" would promise CPD hours the programme does not give. Proved by `test/workspaces_test.dart` ("the menu", "the counts beside the rows") and `test/role_workspaces_test.dart`; drawn at the design's size by the golden "profile menu (owner's drawer design)" (`build/screens/profile_menu.png`), laid over `3.png` on 6 Nov 2026.

### A personal member's menu (4–5 Nov 2026; superseded above)

A Professional acting for no company (`isPersonalMember`) gets the website's workspace menu under the same header (`ProfileDrawer.workspaces`, `lib/features/workspaces/workspaces.dart`): **Career**, **Engage** and **Account**, each a row with its icon, its name (18 sp bold) and a chevron. A tap opens it in place — one at a time, so Mentorship, which is in both Career and Engage, is never listed twice; tapping the open one closes it; the one open is kept while the app runs (`chosenWorkspace`) — to its options on a pale `#F0F5FB` panel: a 44 dp tile in the option's colour and its name (16 sp semibold), no chevrons (Career: Mentorship, Mentor Workspace for someone who mentors, My Career, Find Work; Engage: Mentorship, Inbox, Community, Reputation; Account: Membership, Referrals). An option opens its pages as tabs (`WorkspaceScreen`), or its one page. Under a hairline, **ACCOUNT**: My Account, **Saved Jobs**, Certificates & Badges, Settings (14 sp), then Sign Out alone in the foot at 16 sp. Saved Jobs opens My Career on its Saved Jobs tab — the website's `/career/saved` is saved jobs only — not the every-kind Saved items screen the old menu's row opens. Proved by `test/workspaces_test.dart` group "the menu"; drawn on the emulator as Pooja (`professional@icr.test`) against the design on 5 Nov 2026. The design's type reads a size larger on the owner's phone, whose font setting is larger; sizes were matched to the header the design shares with the app (the name, 16 sp).

### Measurements

Text and icon bands in `build/screens/profile_drawer.png` against the design at 2x: **13 of 13 within 2 dp** (worst 2.0 dp, mean 1.23 dp). The live render has the same positions. The banner, the photo, the two counts and the three rows are at the design's coordinates (header 282.75 tall; cover 296 × 52 at 12 from the top; photo at 20, 26; rows 4 dp apart).

Deviation that remains: the design's drawer shows a different photo from its Home header photo; the app uses the member's one profile photo in both.

## The Discover sheet

**Eight doors in four rows, since 15 Dec 2026.** The owner's words, on a screenshot of the sheet: "Replace the Bottom menu like Hire --> Chapters, Sell --> Councils, Advertise --> Digital Library and make the icon color of the Post Requirement as same the others and the top in Place of Chapters, Councils, Digital Library Replace as Follows: Chapters ---> Marketplace, Councils ---> Forums, Digital Library ---> Groups. Remove the "For Business" in it. Remove the Marketplace from the Bottom Navigation bar and Replace it with the My Network."

- **Rows:** Marketplace | Forums, Groups | Events, Chapters | Councils, Post Requirement | Digital Library (`DiscoverSheet.rows`).
- **Gone:** Hire, Sell, Advertise and the "For Business" rule.
- **Layout:** each door is its whole box, 44 dp tall, 10 dp apart. Every picture is centred 23 dp from its door's left edge and every label starts 45 dp in, so the grid lines up whatever the picture's width. A label ends at least 4 dp short of its door's right edge. The sheet is 267 dp tall.
- **Labels:** at the normal text size, on a phone 360 dp wide or wider, each is one line at 13 sp. A label too long for its door (large text, a narrow phone) is never cut off, as Post Requirement's last 26 dp were at 1.3x text on a 360 dp phone until 17 Dec 2026. Instead:
  - it shrinks to fit on one line,
  - unless a second line, broken between its words, draws it at least 5% larger (`DiscoverSheet.wrapGain`), or one line would take it under the app's 12 sp floor (`DiscoverSheet.minLabelSize`). So a label keeps up with the member's text size.
  - On a 360 dp phone at 1.3x, Post Requirement is "Post" over "Requirement" at about 16.2 sp, beside the others' 16.9. From 17 to 18 Dec 2026 it stayed at 13.1 sp on one line, whatever the text size.
  - On a 320 dp phone Post Requirement takes two lines at any text size (on one line it was 10.7 sp until 18 Dec 2026), and Digital Library does at any larger text size (1.15x and up).
  - Where two lines would not gain enough, a label keeps to one: on a 360 dp phone at 2.0x, Digital Library is 16.9 sp on one line, against 16.3 on two.
- **Pictures:** the ICR icon family the website's own icons are drawn in (`frontend/public/ICR ICons`), every one coloured like the others: mostly ICR blue, with orange touches and pale fills.
  - Marketplace is the website's Suppliers storefront and Forums its Discussion Forum bubbles, cut from their white backgrounds at the family's size.
  - Groups (three people with an orange speech bubble) and Post Requirement (a clipboard checklist with an orange up-arrow badge) were drawn in the family's style for this sheet by the icon design run of 15 Dec, as the owner asked. The run stopped before its judge chose; these are designer C's, which the sheet's builder recommended. They replaced Material's groups glyph and the design's grey glyph on 18 Dec 2026. `DiscoverDoor.glyph` (a glyph in ICR blue) stays for a door the family has no picture for yet; no door uses it.
  - **For the owner:** designer A's pair (three overlapping people, the right one orange; a form with an orange plus) is the other finished candidate, in `E:/ICR/session-work/2026-12-15/discover/art/designer-A/`. To use it, copy its `groups.png` and `post_requirement.png` over `assets/images/icons/discover_groups.png` and `discover_post_requirement.png`, and refresh the golden.
- **The bottom bar, same day:** Marketplace left it for My Network (the bar is Home, Learning, Mentorship, My Network, Jobs, Discover; see `docs/network/NETWORK.md`). The Marketplace door is now the way into the Supplier Mart. Links to `/vendors`, Home's rails, search and the menu still open the Marketplace tab, which has no slot in the bar, like Forums.

| Door | Opens |
|---|---|
| Marketplace | the Marketplace tab, the Supplier Mart (`/vendors` through the site router) |
| Forums | the Forums tab (`/community` through the site router) |
| Groups | the app's Groups page on My groups (`/groups` through the site router, the groups feature's own screens) |
| Events | the app's Events board (`/events` in `doors`) |
| Chapters | the app's Chapters screen (`/chapters` in `doors`) |
| Councils | the app's Councils screen (`/councils` in `doors`) |
| Post Requirement | the app's requirement form (`/rfq/new` in `doors`) |
| Digital Library | the app's library (`/documents` in `doors`) |

Where the removed doors' pages still open:
- Post a job: the Jobs tab's Post a Job chip, for every member (`openPostJob`, the gate the Hire door used: the job composer for a hiring team; anyone else is told the way to a company to post for). A hiring team also has the menu's Jobs row → Manage Jobs (Jobs You Posted, with its + Post a Job); staff's Jobs row calls it My Jobs. A member acting as themselves also has the menu's "Hire Talent" door under Explore more on ICR, which opens the create-company screen first.
- The Supplier Mart: the Marketplace door.
- Advertise (`/advertise`): links, notices and the staff Marketplace row.

Tapping a door closes the sheet first; Back from an in-app screen returns to the shell. The sheet closes on a tap on the page behind it, on a long drag down (a short one springs back), on the Discover tab again or another tab, and on Back.

| Control | Proved by (`test/discover_test.dart`) |
|---|---|
| Discover tab opens, Back closes | "Discover opens the sheet over the tab, and Back closes it" |
| tab toggles, another tab closes | "the Discover tab toggles the sheet and another tab closes it" |
| tap behind closes; with the sheet closed the tab gets every tap | "tapping the page behind the sheet closes it", "with the sheet closed the tab gets every tap" |
| the eight doors in four rows, in order; no For Business rule, Hire, Sell or Advertise | "the sheet has the owner's eight doors in four rows, in order, with no "For Business" rule"; "the doors are the owner's eight (15 Dec 2026) and gate nothing themselves" |
| one grid: every label 45 dp in, every picture centred 23 dp in, every door 44 dp tall | "every label starts at the same place in its door, every picture is centred in the same column, and every door is as tall as the others" |
| each door has one picture of its own (no stand-in copy) that fits it; no door is a glyph | "each door has one picture of its own that fits it: a bundled 2x image, or a glyph" |
| every picture is coloured like the family, mostly ICR blue (Post Requirement's was grey until 18 Dec 2026) | "every picture is coloured like the icon family, mostly ICR blue: none is grey" |
| on a 360 dp phone every label is whole and inside its door: at the normal text size one line at full size; at 1.3x Post Requirement takes two lines at over 16 sp and the rest stay one line at full size; at 2.0x only Post Requirement takes two lines (Digital Library's one line is the larger) and no label is under 16 sp | "on a phone 360 dp wide": "at the normal text size every label is whole and full size inside its door", "at 1.3x text every label grows with it: Post Requirement takes two lines rather than staying at 13 sp on one", "at 2.0x text a label takes a second line only where that draws it larger" |
| on a 320 dp phone, at 1.0x, 1.3x and 2.0x text, no label goes under 12 sp: Post Requirement takes two lines, and from 1.3x so does Digital Library, each broken between its words; the rest stay on one; nothing is cut off or leaves its door | "on a phone 320 dp wide": "at 1.0x text no label goes under 12 sp: Post Requirement takes two lines, broken between the words", "at 1.3x text no label goes under 12 sp: Post Requirement and Digital Library take two lines, broken between the words", "at 2.0x text no label goes under 12 sp: Post Requirement and Digital Library take two lines, broken between the words" |
| Councils, Events (in-app, Back returns, nothing to the browser) | "Councils and Events open the app's own screens; Back brings the shell back each time"; "a door with an in-app screen opens it, and Back returns to the shell" |
| every door's target is the website's own path (the app resolves each to its screen; the sheet closes) | "each door names the page it opens on the website"; "every other door opens its page on the website, query and all, and closes the sheet"; `test/in_app_screens_test.dart` "every Discover door is taken by the app; Groups needs the shell" |
| in the app, Marketplace opens the Marketplace tab, Forums the Forums tab and Groups the Groups page on My groups | "in the app Marketplace opens the Supplier Mart, Forums the forum and Groups the Groups page" (the Groups page itself, through the site router: `site_pages_test`, `groups_wiring_test`) |
| a door's whole box | "a door's whole box is the target, not only its words" |
| long drag closes, short drag springs back | "dragging the sheet down closes it, and a short drag settles back open" |
| a screen a door opened can open the profile menu | "a screen a door opened can open the profile menu, which leaves it first" |

The Discover sheet reads no API, so it has no live test; the website paths it opens are the ones the profile menu's live test and the other screens already use.

The owner's 15 Dec layout replaced the design's (`docs/designs/discover-sheet.png`, whose band check was 6 of 6 within 1 dp), so `test/golden/goldens/discover_sheet.png` ("discover sheet over home at 390 × 767" in `test/golden/screens_golden_test.dart`) is the reference now.

**6 Nov 2026 (evening):** the Company row shows only for a member acting for a company (`user.companyId != null`) or staff; a member acting as themselves gets the website's "Do more on ICR" block instead (`startDoorsFor`: Create a company, Hire people, Sell to FM buyers, Find suppliers, Become a mentor — the last only for someone who may, `canOfferToMentor`), and "My companies" is the last tab of the Account row for everyone. Account is a main row (Membership, My membership, What my plans include, Refer a friend, Credits & redemptions, My companies). The menu is drawn LinkedIn-like: white, plain icons, no tiles, no fill on the current row (its words in ICR blue), a thin line between rows and a small-caps heading over each block; the two counts under the name have no box.

**3 Dec 2026 (the owner's way into groups, `docs/groups/GROUPS.md` decision 59):** the block under the rows reads **My Uploads**, **My Forum**, **Groups**, **Settings**. Groups (`account-groups`, Lucide's rounded users at weight 500) opens the app's Groups page in one tap (`/groups` through the site router: My groups, Requested, Discover; the groups feature's own screens, `GroupsNav`), for every signed-in account, staff included, since this block is drawn for all of them; the menu closes behind it. Proved by `test/workspaces_test.dart` ("Groups, after My Forum, opens the Groups page") and `test/groups_wiring_test.dart` (the row's place, its glyph, and the tap through the site router to the Groups page); drawn in `profile_menu.png`. The drawer without the workspaces (`profile_drawer.png`) has no such block and is unchanged.

**12 Nov 2026 (the owner's document "Mobile Profile Screen Text Changes"):** every row's pages are worded as the document lists them, in title case (the table below); the search pages (Search jobs, Search mentors, Search suppliers) left the rows, since the tabs are those searches; the Partner Institute row is **Learning Partner**; a seller's products and services moved from Company to Marketplace. Under the rows the block is now **My Uploads** (`/documents?mine=1`: the library on the member's own documents, each opening to Edit — title and description, `PATCH /documents/:id` — or Delete), **My Forum** (`/community?mine=1`: the forum on its My posts view with its own controller, so the Forums tab keeps its view; a post's page has Edit and Delete for its author) and **Settings**; Saved Items left the block (saved jobs are the Jobs row's). The rows' pages and the block read one size smaller (13 sp) in dark grey, as the document asks. Pages the app has no screen for yet (Source Candidates, Projects, My Products, My Services, Dashboard, Manage Courses, Manage Batches, Enrolment) stay hidden by `workspaceOpens` until their native screens land.

**6 Nov 2026 (night):** each row is a dropdown: its tap lists its pages under it (one row open at a time, chevron down), and a page opens the module on that tab (`onOpenSection(section, index)`). Under the rows only Saved Items and Settings remain; the plans and Refer & Earn are the Account row's pages (its pill reads "Earn credits"). Learning lists the hub, My courses (the hub on its My-courses chip, `/learning?mine=1`), My attempts, Certificates & Badges, then the catalogues; Mentorship adds, for a mentor, the website's Mentor workspace rows (Mentor dashboard, Offerings, Engagements, Availability) or, for an applicant, My mentor profile.

**6 Nov 2026 (late) — the owner's role table.** The rows and their pages now follow the table the owner sent, in its order, instead of the website's sidebar (`workspacesFor` in `lib/features/workspaces/role_workspaces.dart`; `test/role_workspaces_test.dart`):

| Who | Row | Pages (in order) |
|---|---|---|
| every member | Jobs | My Applications, My Saved Jobs |
| | Learning | My Courses (`/learning?mine=1`), My Attempts, My Certificates |
| | Mentorship | Mentor Engagements (`/mentorship/my`), Mentoring Sessions (`/mentorship/my?tab=calendar`); an applicant adds My Mentor Profile, someone acting for a company who may apply adds Become a Mentor |
| | Marketplace | My Requirements (`/manage/requirements`), Enquiries and RFQ (`/rfq`, everything posted) |
| | Company | My Companies (`/account/companies`), first |
| + a mentor (approved or paused) | Mentorship adds, first | Mentor Dashboard (`/mentorship/mentor`) |
| + acting for a company, hiring role (company admin, recruiter, office admin) | Jobs adds, first | Manage Jobs, Manage Hiring Team (`/manage/team`), Source Candidates (`/talent`), Projects (`/manage/projects`) |
| + acting for a company, a role that runs it | Company adds | Dashboard (`/company`), Manage Team; recruiter/office admin also My Locations (View Enquiries & RFQs and Bid for Enquiries & RFQs left this row on 14 Nov 2026) |
| + a seller | Marketplace adds | My Products (`/manage/products`), My Services (`/manage/services`) — moved here from Company |
| + a partner institute's staff (`SessionUser.learningRoles` non-empty, or the admin of a company ICR approved as a partner — `UserDto.learningPartner`) | Learning Partner | Manage Courses, Manage Team, Manage Batches, Enrolment, Enquiries |
| every member | Account | Membership, My Membership, What My Plans Include, Refer a Friend, Credits & Redemptions (Title Case since 18 Dec 2026; My Companies is the Company row's) |

A hiring manager keeps Interviews alone under Jobs and no Company row; a plain PROFESSIONAL at a company gets no Company row. Rows list only pages the app has a screen for (`workspaceOpens`), so today **Add services, Add products, Create a project and every Partner Institute page but Enquiries (native since 7 Nov 2026, `partner_enquiries.md`) and the team rows are hidden** until their native screens exist (they would open the website otherwise). Staff rows (SUPER_ADMIN, LEARNING_ADMIN, PARTNER_ADMIN) are unchanged. Saathi's chips on a page without a module follow the same role (`suggestionsFor`, `AssistantContext.mentor`): a mentor's Mentor dashboard + My offerings, Post a job for a hirer, Enquiries & RFQs for a seller, Post a requirement for a buyer; a member whose role brings nothing gets Dashboard, so there are always at least four.

**Learning › My courses is the page alone** (owner, 6 Nov 2026: "My courses means only the courses which are enrolled, not the Learning page"): `/learning?mine=1` opens `MyCoursesScreen` (`lib/features/learning_hub/my_courses_screen.dart`) — the course grid with its My courses chip on, what the member holds under the website's headings (Mock Exams, Assess Your Knowledge, Flash Cards, ICR Courses, Partner Courses) — with no hub, Catalogue or rows around it; it is the same page the hub's "My courses · View More" opens. `LearningHubScreen` no longer takes `mineOnly`.


**6 Nov 2026 (the doors against the website):** checked the drawer's "Do more on ICR" block, the Discover sheet's business doors and Saathi's chips against `DIRECTION_INTENTS` / `isUndecidedPerson` (`features/onboarding/intents.ts`), `WelcomeCard` / `ExploreServicesCard`, `DISCOVER_BUSINESS` (`lib/nav.ts`) and `UNDECIDED_MEMBER_SUGGESTIONS` (`packages/shared/src/assistant.ts`). Who sees the doors already matched (`startDoorsFor`: no staff role, no company in use; a member acting for a company has its workspace instead); what changed is the words: each door's caption is now the website's own line (Hire people "Create your company page, then post a job.", Sell to FM buyers "Create your company page, then list your services.", Find suppliers "Search verified suppliers and ask for quotes.", Become a mentor "Share your expertise with the next generation."). The set stays Create a company (the app's own first door), Hire, Sell, Find suppliers and Become a mentor (only when `canOfferToMentor`: never applied, mentors no one, not SUPER_ADMIN); the website's other three doors (Find work, Learn and get certified, Find a mentor) are the menu's Jobs, Learning and Mentorship rows. Hire and Sell open the create-company screen (`?role=COMPANY_ADMIN` / `?role=VENDOR`, a query the website's page itself ignores), Find suppliers the Supplier Mart. Nothing offers to register for a role only a team invite gives (recruiter, hiring manager, office admin, partner administrator; `INVITE_ONLY_ROLES`): the job composer's gate already says "ask its admin to make you a recruiter". The Discover sheet gates nothing itself, as the website's menu does: Hire = Post a Job (`/manage/jobs/new`), Sell = Sell on Supplier Mart (`/vendors`), Post requirement (`/rfq/new`), Advertise (`/advertise`); each page asks for a company or a role itself. (Since 15 Dec 2026 Post Requirement is the sheet's only business door: see The Discover sheet.) Saathi's chips for a member with no company already ask the website's four questions. Open: an admin of an approved partner company sees no Partner Institute row until `SessionUser` carries `learningPartner` (see `learning_hub.md`, "Partner application").

## 7 Nov 2026: My companies sits under Company

"My companies" is a tab of the **Company** row for every member (the row exists for everyone now; the company a member runs adds its own tabs before it), not of Account — owner: "Company is displayed under account. Should be under Company". The Account row keeps the membership pages and Refer & Earn.

## 9 Nov 2026: no page title inside a workspace tab

The owner, on My courses, My attempts and My certificates inside the Learning workspace: "the tab is telling the title, there would be no use of the title again; wherever it is, remove it." Inside a workspace tab (`WorkspaceEmbed.of(context)`), `TitleBar` draws nothing — or only its `middle`, a search box — and `AccountBar` draws only its actions (nothing at all when it has none); the page's own back arrow, bell and title are the workspace's. The same page pushed on its own still draws its title bar. Proved by `test/workspaces_test.dart` ("…a page's own bar stepping aside").


## 13 Nov 2026: copy refined to the client's standard

Wording only (the client's 13 Nov marked-up manual). **Every row name stays as the owner's table has it**, and the
pages under each row. The doors under "Explore more on ICR" are door labels, not rows of that table, so they take Title
Case with the rest of the app. Keys, layout and behaviour are unchanged.

| Where | Old | New |
|---|---|---|
| Explore more on ICR, three doors' names | Create a company · Sell to FM buyers · Become a mentor | Create a Company · Sell to FM Buyers · Become a Mentor (Hire Talent and Marketplace already were) |
| Explore more on ICR, the first door's caption | Buying, selling and hiring start with a company page | Buying, selling and hiring start with a company page. |
| The Account row's pill | Earn credits | Earn Credits |
| A company switch that fails | Could not switch company. | Unable to switch company. |
| The older menu's companies block | See all | View All |
| A workspace page that cannot be read (`WsScroll`) | Couldn't load this / Try again | Unable to Load This Page / Try Again |
| The older personal menu's Learning pages (`workspaces.dart`) | My courses · My attempts · Flash cards | My Courses · My Attempts · Flashcards |
| The shared search box (`IcrSearchField`), its clear button's tooltip | Clear search | Clear Search |
| A workspace page with no app screen (`WorkspaceScreen`) | Open my courses | Open My Courses (the row's name as written) |

Also refined here, for want of a screen document of their own:

| Where | Old | New |
|---|---|---|
| The web view (`lib/features/web/`) | This page didn't load. / Try again · Couldn't open www.payu.in/… | Unable to Load This Page / Try Again · Unable to open www.payu.in/…. |
| A tab with no app screen (`UpcomingTab`, shown only when the lead hands a tab no screen) | Jobs is coming to the app / "… on the website for now." (five sentences, one naming Supplier Mart) | Jobs Is Coming to the App / "… are currently available on the website." (Suppliers, never Supplier Mart) |
| Saathi, a reply that failed | Sorry, I had trouble responding. Please try again in a moment. | I was unable to respond. Try again in a moment. |
| Saathi, too many questions (429) | I'm getting a lot of questions at once. Please try again in a minute. | I am receiving many questions right now. Try again in a minute. |

Saathi's greeting, its input hint, the topic answers and the suggestion chips are the website's catalogue and are
untouched.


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

## 14 Nov 2026: My Products and My Services under Marketplace for staff too

The owner, on a Super Admin's menu (Company: My Company, My Products, My Services, Team): "My Products and My
Services should be under Marketplace." A member's menu already had them there since 12 Nov; the Super Admin's
Company row still carried them. Now the Super Admin's Company row is My Company, My Locations, My Certifications, Team
and the operations consoles (only the native ones show), and Marketplace opens My Requirements, My Products, My
Services, then the boards. Both menus read the one list (`_myCatalogue` in `role_workspaces.dart`). Test:
`role_workspaces_test.dart` ("ICR staff get their consoles…").

## 14 Nov 2026: Company is My Companies, Dashboard and Manage Team

The owner, on a company admin's menu (Praveen Kumar at RideBob, an older build that still showed "Add members, View
enquiries & RFQs, Bid for enquiries & RFQs, My companies"), with the rows marked: **Company** = My Companies,
Dashboard, Manage Team; *remove* View Enquiries & RFQs and Bid for Enquiries & RFQs. **Marketplace** = My
Requirements, My Products, My Services, Enquiries and RFQ — what the menu already held for a seller since 12 Nov
(the phone ran a build from before then, with "Post a requirement" and "Search suppliers").

So the Company row no longer lists `/manage/requirements` or `/manage/bids` for anyone: a buyer's requirements are
Marketplace's My Requirements, and everything posted is Marketplace's Enquiries and RFQ (`/rfq`). A seller still
reaches Find Work & Bid (`/manage/bids`) from the Marketplace tab, Saathi's "Enquiries & RFQs" chip and its
notifications. A recruiter or office admin keeps My Locations after Manage Team. The old (non-workspace) drawer's
"Enquiries and RFQ's" link is untouched. Test: `role_workspaces_test.dart` (the company admin, buyer, seller and
real-screens cases).


## 14 Nov 2026: Company first, then Jobs

The owner: "Change the Side drawer First Company and then Jobs." A member's rows now read Company, Jobs, Learning, Mentorship, Marketplace (Learning Partner for partner staff), Account (`role_workspaces.dart`; the Company row moved above Jobs, its contents unchanged). Staff rows are as they were. Tests: `role_workspaces_test.dart`; golden `profile_menu.png`.


## 16 Nov 2026: no Learning Partner row

The owner: "We don't have to give separate tab, if they are learning partner make the admin modules details reflect else it will be only 3 tabs My Courses, My Attempts and My Certificates." The separate Learning Partner row is gone. For a partner institute's staff (a learning role there, or the admin of an approved partner company) the Learning row opens with Manage Courses, Manage Team, Manage Batches, Enrolment and Enquiries, then the three everyone has; for everyone else it is only My Courses, My Attempts and My Certificates (`role_workspaces.dart`). Tests: `role_workspaces_test.dart`.

## 8 Dec 2026: the Mentorship row by side

The Mentorship row's pages follow the member's sides (`docs/mentoring/MENTORING_SIDES.md` §6.1, the approved design 01): **Mentor Dashboard** for a listed or paused mentor (`listedMentor`), **My Mentor Engagements** for anyone who mentors (`actsAsMentor`) with a blue count pill of what waits on them (`ProfileDrawerData.mentorAsks`, from `countMentorAsks`: the same number as its Requests badge, read when the menu loads and again each time it opens), **My Mentoring Sessions** for everyone but dropped for a member who mentors once the menu knows they are mentored by nobody and bought nothing (`menteeSideShown`, `showMentoringSessions`; a read that fails keeps it), then **My Mentor Profile** for an applicant or **Become a Mentor** for someone acting for a company who may apply. The pages open their own screens through the site router (`openSitePage`), never a workspace's tabs, so `onOpenSection` is not called for this row. `ProfileDrawerController.live(…, actsAsMentor:)` (`lib/app.dart`) makes the two extra reads only for a member who acts as a mentor. The closed row is unchanged and `profile_menu.png` did not move for it; the open row is `profile_menu_mentorship.png`. Tests: `test/mentoring_wiring_test.dart`, `test/role_workspaces_test.dart`, `test/workspaces_test.dart`.

## 9 Dec 2026: the pin leads a place only

The header's line under the headline is the place, then the connections ("Pune, Maharashtra · 6 Connections"). With no place saved (or a blank one) the line is the connections alone, with no pin before them (`ProfileDrawerData.hasPlace`); the pin had stood before "6 Connections". Tests: `test/profile_drawer_test.dart` ("the pin leads a place only…", "a place keeps its pin…").

## 15 Dec 2026: the menu reads the session again each time it opens

The owner, on the menu of members whose mentor profiles were listed: "even though the few profiles are mentor ... not showing the Mentor Engagements." The Mentorship row is built from the session (`SessionUser.mentorStatus` and `mentorsSomeone`), which the app read at sign-in and at the start, and again only after a few actions (a profile save, an email check, Become a Mentor, a company switch: `AuthController.refreshUser` and `adoptSession`). A profile listed, paused or withdrawn on the website, or a first mentee, while the app stayed open kept the old rows until the app was restarted. The website reads the session on every page.

Now the menu asks the session to read the person again (`AuthController.freshen`, `GET /auth/me`) each time it opens, at most every 30 seconds (`AuthController.freshenGap`), and the app does the same each time it comes back to the front, at most every 2 minutes (`AuthController.resumeGap`; the controller watches the app's lifecycle from `restore()` until it is disposed). Only a change is told: two reads compare by value (`SessionUser ==`; the order of learning roles and permission keys is no change), so an unchanged read rebuilds nothing. A read that fails keeps the session as it is, one read runs at a time, and an answer is dropped when the session was set another way while it was asked (a sign-out, `refreshUser`). A change builds the shell again from the session, as `_SessionGate` always has, so the open menu's rows follow it at once: **My Mentor Engagements** and **● Available** (or **● Paused**) for a listed mentor, **My Mentor Profile** for an applicant, **Become a Mentor** for someone acting for a company who may apply. The menu then reads what it shows again (`ProfileDrawerController`); a change that lands while that read is under way gets a second read once it ends, asked as the member is now. `GET /auth/me` answers from the account as it is now, so a company switched on the website reaches the app the same way and the app is built again on that company, as after `refreshUser`. A page open over the tabs at that moment is not built again: it keeps what it showed until the member leaves it. A tab or the menu opened from it acts on the app built for the new company, and the switch closes no page: `AppShell._of` takes the shell on screen for any page over the tabs (18 Dec 2026). Until then a page opened with `AppShell.push`, as nearly all are, sent them to the shell it was opened from, which then left, so the member landed on the new company's Home with the menu closed. Who counts as a mentor is unchanged (`actsAsMentor`, `hasMentorApplication`), and so is `refreshUser`, which still tells the app every time it reads. Tests: `test/auth_test.dart` ("reading the person again (freshen)", "two reads of the person", "coming back to the front"), `test/profile_drawer_test.dart` ("the session, read again each time the menu opens"), `test/app_shell_switch_test.dart` ("a tab opened from a page left open across a company switch opens in the new company's shell", "the menu opened from such a page is the new company's").

## 28 Dec 2026: a Super Admin's menu is a member's

The owner: "the Person which logs in by the Superadmin account the menus are different hence I want it same for the Super admin account." Until now a Super Admin's menu was its own (Company: My Company, My Certifications, Team; Marketplace: ten pages including the public boards; Jobs: My Jobs, Source Candidates, Projects, Interviews, Jobs; then Engage and Learn), with no Account row. Now it is a company admin's, row for row (`workspacesFor`, `consoleOnly` in `role_workspaces.dart`): **Company** = My Companies, Dashboard, Manage Team; **Jobs** = Hire Dashboard, Manage Jobs, Manage Hiring Team, Source Candidates, Projects, My Interviews; **Learning** = My Courses, My Calendar, My Attempts, My Certificates; **Mentorship** = My Mentoring, My Mentoring Sessions; **Marketplace** = My Requirements, My Products, My Services, Enquiries and RFQ, Categories; **Account** = the membership pages and Refer & Earn; then the rows every account has (My Uploads, My Forum, Groups, Settings). A Super Admin hires and sells with no company of their own, as the API lets ICR's operator do, so the hiring and selling pages are there. The one difference from a company admin: no My Applications and no My Saved Jobs, because the API's candidate routes (`PERSON_ROLES`) are closed to ICR staff and the pages would only say "Insufficient role permissions". The public boards the old rows listed (Supplier Mart, Companies, Products, Events, Community, Messages…) stay where every member reaches them: the bottom bar, Discover and search. A Learning Admin and a Partner Admin keep their Learn console and Settings alone. Tests: `role_workspaces_test.dart` ("a Super Admin has a member's menu…", "a Learning Admin and a Partner Admin keep…", "the Account rows…"), `workspaces_test.dart` ("a Super Admin: a member's rows…", "a Learning Admin: …").
