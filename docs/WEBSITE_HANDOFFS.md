# Website hand-offs: what a tap on a "website" row opens

Owner's rule (27 Oct 2026): *"more options redirect to the website; it should not happen — show it in the app as much as possible"*, then: *"the app redirects to the website pages, and before that there is one black screen — the app should render everything in itself, not the website."*

Every link from the app to a page of the ICR website goes through **one seam**, `SiteRoutes.inApp(uri)` (`lib/core/util/links.dart`), and is tried in this order:

1. **Native** — the app has a screen for the page (`inAppSiteRoute` in `lib/app_screens.dart`, filled into `SiteRoutes.resolver` by `lib/app.dart`).
2. **In-app web view** — only what nobody mapped (see the table): `InAppWebScreen` (`lib/features/web/`), signed in as the person (`SiteRoutes.webView`), on white.
3. **Phone** — only what a web view should not do: another site, `mailto:` / `tel:`, a payment, a file to download (`SitePolicy`, `lib/core/util/site_policy.dart`).

Every call site (`openSitePage`, `openUrl`, `JobLinks` / `MarketplaceLinks` / `RfqLinks` `.openUri`, `LibraryDevice.openPage`, the screens' `opener` parameters, `ExamServices.openUrl`, the repositories' `link(...)`/`plansLink()`) reaches the seam, so a new row anywhere benefits without editing it. `grep -rn "launchUrl(" lib` finds only the four `System*Links.open` implementations, `LibraryDevice.open`, `openUrl`'s last step and the web view's own external hand-off. With no resolver set (a screen mounted alone in a test) a link still reaches the browser, as before.

## The in-app web view (`lib/features/web/`)

- **App bar**: back (through the page's history first, then leaves the screen), the page's own title (while a page has failed to load, the title the app opened it with, else the site's host, such as "dev.icr.org.in", never the web view's error page's "Webpage not available": 18 Dec 2026), close. A 2 dp progress line under it, "Unable to Load This Page" with *Try Again*. Hardware Back does the same as the arrow.
- **Links inside the page**: a page of the website (`SitePolicy.isSite`: same scheme, host and port as `SITE_URL`) stays in the view; another host, `mailto:`, `tel:`, `intent:`, a payment return (`/api/`, `/payments/`), `/uploads/…` and file extensions (`pdf ics zip doc(x) xls(x) ppt(x) csv apk vcf`) go to the phone. A frame inside the page (video, map) is the page's business.
- **Signed in**: the website keeps its session in `localStorage` (`icr.accessToken`, `icr.refreshToken`; `frontend/src/lib/api.ts`). The view loads `/robots.txt` of the same origin, writes the ACCESS token there, then loads the page. **Only the access token goes across**: the API's refresh tokens are single use and rotated (`AuthService.refresh`), so a web view that held the app's would spend it and sign the app out. The page gets a fresh 15-minute token (renewed through the app's own session first when under 3 minutes are left) and a new one every 9 minutes while the screen is open (`WebSessionBridge`); the session is removed from the page's storage when the screen closes. A page of another site never gets it.
- **Verified** against the local site (headless Chromium, the same mechanism: access token only, from `/robots.txt`): `/profile` and `/dashboard` render signed in as the persona, the same page without it does not. Not run inside an Android WebView, and not against production.
- A **payment** no longer leaves the app (2 Nov 2026, owner's call: "all payments should be in the app itself"): a rail's checkout (`POST …/checkout`, answered with `{ action, fields }`) is posted to the gateway inside the app's own payment view (`lib/features/payments/payment_screen.dart`: PayU's and the bank's pages stay in the view, a UPI or wallet app's link is opened by the phone, and the website page the API's callback redirects to — `?status=success|failure` — ends it), then the screen reads its data again. Wired: a level or set, a bundle, the exam brief's "Pay now", a membership plan, and since 4 Nov 2026 a course place (the enrol sheet's checkout, `payForPlace` in `lib/features/learning/enrol/enrol_flow.dart`), a mentor's service or plan (Purchase Guide, Subscribe: `lib/features/mentor_profile/mentor_profile_actions.dart`), a mentoring session, programme term or group session seat (`finishPayment` in `lib/features/mentorship_my/purchases_flows.dart`) and an event ticket (Get Tickets: `buyEventTicket` in `lib/features/events/event_tickets.dart`), each through `runCheckout`. Still the website's, handed to the phone's browser: a job boost (**Promote** on Jobs You Posted, `/manage/jobs`) and a mentor's featured month (**Get Featured** on My Mentoring's Overview, `/mentorship/my`). A device check that must not pay taps only those two: any other payment button starts a real order in the app's own payment view (a real charge on a build whose API holds live PayU keys).

## Destinations

`NATIVE` = the app's own screen, `WEB` = the in-app web view, `EXT` = stays with the phone. Where each is wired: the doors and
records in `inAppSiteRoute` (`lib/app_screens.dart`), everything else in `appSitePage` (`lib/app_site_pages.dart`); a record read
by its id goes through `lib/app_records.dart` (the same code the notification openers use).

| Destination | Triggered from | Now |
|---|---|---|
| `/notifications` | every bell fallback | NATIVE: Notifications |
| `/pricing`, `/pricing/<audience>`, `/career/plans`, `/membership`, `/membership/history` | "See plans" in Learning locks, mentor plans, career and RFQ quotas, notifications | NATIVE: Membership |
| checkout of a plan | Membership "Choose" | **NATIVE (2 Nov 2026)**: `POST /subscriptions/checkout`, paid in the app's payment view |
| `/chapters`, `/councils`, `/events`, `/documents`, `/get-involved` | Discover doors, profile menu, banners | NATIVE |
| `/admin/community[?tab=&application=&proposal=&search=]` | the pencil on the Chapters, Councils and Events pages; a staff notification (`admin.community`, `admin.eventHosts`) | **NATIVE (13 Nov 2026)** for the staff who hold `chapters:manage`, `councils:manage` or `events:manage`: Manage Chapters / Councils / Events on the tab and the request named (`communityConsoleRoute`); anyone else is told it is a staff page |
| `/chapters/<slug>` | chapter cards' page link, share | **NATIVE (round 2)**: the chapter page (`openChapterPage`) |
| `/councils/<slug>[?tab=]` | council cards' page link, a link in a message, a notification, a member's councils, a saved council | **NATIVE (2 Nov 2026)**: the council page (`openCouncilPage`, `council_screen.dart`), opened on the `?tab=` section (`overview`, `events`, `leadership`, `members`, `knowledge`, `updates`, `gallery`); an id works as well as a slug. Round 2 sent it to the app's councils directory, which made a joined card, its Meeting link and Manage all look like one screen (the owner's report) |
| `/events/<slug>` | event cards, share, roundtables | NATIVE: the event sheet. **Get Tickets** (a priced event) pays in the app's own payment view since 4 Nov 2026 (`buyEventTicket`, then `runCheckout`); from round 3 until then it opened the page with the phone (`openExternal`). `/events/icr`, `/events/partners` and `/events/mine` are the website's lists of ICR's, partners' and the member's own events, not events: the web view, as the app's events board has none of the three (17 Dec 2026; before, an event sheet that could not load) |
| `/mentorship/mentors/<id>[?request=1]`, `…#reviews` | mentor cards, mentoring links, the website's "Request mentoring" | NATIVE: the mentor profile (Recommendations tab); `?request=1` opens the request on arrival (11 Dec 2026, P03). Report, Similar Mentors and Explore All stay in the app; payment stays in the app's checkout |
| `/mentorship/mentors[?expertise=\|category=][&q=][&sort=][&cert=][&lang=][&company=][&for=][&free=1][&budget=][&city=][&mode=][&exp=][&top=1]` | mentorship banners, links | **NATIVE (round 2; every filter since 11 Dec 2026, P02)**: Find Mentors on every filter the link names (`MentorFilters.fromQuery`; the website's older `category` is the domain) |
| `/mentorship/my[?tab=]`, `/mentorship/my/sessions[/<id>]`, `/mentorship/mentor[?tab=]`, `/mentorship/mentor-desk`, `/mentorship/desk` | the drawer's Mentorship pages, notifications, Saathi, links | **NATIVE (8 Dec 2026)**: My Mentor Engagements, My Mentoring Sessions, the calendar, the ⋯ pages and the Mentor Dashboard, each on the tab and record the address names ([the table below](#8-dec-2026-the-two-mentoring-sides)); My mentoring and the ten-tab desk until then |
| `/mentorship/cpd` | the CPD notification | **NATIVE (round 2)**: Get Involved & Volunteer, where the CPD credits are |
| `/members/<slug-or-id>` | public member links, notifications | NATIVE: the member profile |
| `/contact[?subject=][&topic=]`, `/quote`, `/messaging[?c=]` | links, Events "Host an event", course enquiry | NATIVE. `?topic=` lands on that topic since 11 Dec 2026, the website's older topics as it files them (`LEGACY_CONTACT_TOPICS`: MENTORING → Mentorship, CERTIFICATION and LEARNING_ACCESS → Learning, VENDOR → Market Place, VOLUNTEER → Get Involved, MEMBERSHIP, PARTNERSHIP, PRESS and SUPPORT → Something Else) |
| `/network`, `/network?tab=grow` | links, Jobs' and Events' network buttons, Home's People you may know "Show all" | **NATIVE (15 Dec 2026)**: the My Network tab (docs/network/NETWORK.md D1, D13, D15) |
| `/network?tab=invitations[&direction=sent][&focus=<id>]` | the invitation notices, links | **NATIVE (11 Dec 2026, P08)**: the Invitation manager on Received or Sent, scrolled to the invitation named and ringed, its notices read |
| `/network?tab=connections`, `/network?tab=following[&list=followers]`, `/network?tab=manage` | links, network notices, the menu's Connections figure | **NATIVE (15 Dec 2026)**: My Network's Connections, Following and followers (on Followers with `list=followers`), and Manage my network, through `MyNetworkNav.openPath` (D13, D16) |
| `/vendors/<id>` | supplier links | **NATIVE (11 Dec 2026)**: the company page (`lib/features/company_page/`, `docs/screens/company_page.md`), the seller's head and its tabs |
| `/vendors/new`, `/vendors/mine` | Start Selling on a new company, older links | **NATIVE (11 Dec 2026)**: the company workspace (Identity for `/vendors/mine`), as the website redirects them; before, the app read `new` as a supplier's id and said it was no longer listed (MART-21) |
| `/become-a-mentor` | the website's header row, Saathi's "Why mentor on ICR" (the drawer's Become a Mentor opens the form since 18 Dec, Round 1 review X2) | **NATIVE (11 Dec 2026, P01)**: the page about mentoring on ICR (`openBecomeMentorPitch`); its Become a Mentor opens the form |
| `/mentorship/become-a-mentor`, `/mentorship/programmes`, `/mentorship/groups` | mentorship banners and cohorts; Saathi's Group Sessions chip (`/mentorship/groups`, the group sessions browser, since 9 Dec 2026: before, the chip was dropped because the bare page had no screen) | NATIVE |
| `/mentorship/programmes/<slug>`, `/mentorship/groups/<id>`, `/mentorship/my/<id>` | a cohort card's "Know More", links in messages | **NATIVE (round 3)**: the programme, the group session, the pairing — the screens the notification router already opened. `/mentorship/groups/new` is the website's "Host a group session", not a session: the app's composer, as My Mentoring's Create a Group Session opens it, and `?copy=<id>` (the website's "Run it again") starts it from that session with its dates left blank (17 Dec 2026); a save there says "Saved." and opens the new session's page, or My Mentoring's group sessions for separate sessions, one per date, where the website's composer goes next (18 Dec 2026) |
| `/account/companies/new[?role=]`, `/rfq/new`, `/manage/requirements`, `/profile[?tab=security]`, `/career/saved`, `/learning/certificates` | Discover doors, profile menu, Settings | NATIVE |
| `/account/companies` | the companies notification, links | **NATIVE (round 2)**: My companies |
| `/jobs`, `/jobs?q=` | job links, "Find jobs" | **NATIVE (round 2)**: the Jobs tab (with the search typed) |
| `/jobs/<id>[?referredBy=]` | job links, shares, notifications | **NATIVE (round 2)**: the job sheet, read by id; the member who shared it (`referredBy`) is credited when the reader applies (11 Dec 2026, P05) |
| `/manage/jobs`, `/manage/jobs/new`, `/manage/jobs/<id>[/edit\|/pipeline[?applicant=]]` | employer "post a job", View Applicants, applicant notices | **NATIVE (round 2)**: the hiring screens; `/pipeline` is the applicants screen and `?applicant=` that applicant's page over it (11 Dec 2026, P04; the older `/applicants` stays an alias). **Promote** is a payment: it opens `/manage/jobs` with the phone (round 3) |
| `/manage/interviews`, `/dashboard/hire` | the Jobs row's My Interviews and Hire Dashboard, links | **NATIVE (11 Dec 2026, P06)**: My Interviews; the Hire dashboard for the hiring team and interviewers (anyone else goes Home, as `/dashboard` does) |
| `/dashboard/career`, `/career/alerts[?search=<id>]` | links, an alert's email and notice | **NATIVE (11 Dec 2026)**: the Career hub; Job Alerts with that saved search's matches open |
| `/companies/<id>[?tab=overview\|services\|products\|jobs\|people\|reviews]`, `/companies/<id>/careers` | company links, share | **NATIVE (11 Dec 2026)**: the company page on that tab; a retired tab (salaries, interviews, credentials) opens Overview; `/careers` opens Jobs, as the website's 308 does |
| `/products/<id>` | product links, share | **NATIVE (round 2)**: the product page |
| `/vendors[?q=&cat=&city=&gst=1&msme=1]`, `/services` | links, fallback tab | **NATIVE (round 2)**: the Marketplace tab, on the filters a `/vendors` link names (11 Dec 2026, the website's `hydrateFilters`) |
| `/products`, `/categories`, `/categories/<slug>` | links, the Marketplace row's Categories | **NATIVE (11 Dec 2026)**: the products board and the category browser for every member, on that category (MART-9). Where no shell is up to lend the Marketplace's controller, `/products` is the Marketplace tab, as before |
| `/manage/certifications` | the company's certifications links | **NATIVE (11 Dec 2026)**: the company workspace's Certifications tab, the same editor (ASSOC-24) |
| `/manage/requirements/<id>/edit`, `/manage/bids/<id>` | requirement links, bid notices | **NATIVE (11 Dec 2026)**: the requirement composer in edit mode; the supplier's page for the requirement |
| `/rfq` | links, the profile menu's Requirements row | **NATIVE (3 Nov 2026)**: the Requirements board, everything posted (it was the Marketplace tab, which lists no requirements) |
| `/rfq/<id>`, `/manage/requirements/<id>` | requirement links | **NATIVE (round 2)**: the supplier's page / the buyer's page |
| `/community`, `/community/<slug>[?reply=]` | Forums fallback, post link, notifications | **NATIVE (round 2)**: the Forums tab; the thread page by slug, at the reply |
| `/timeline`, `/community/c/<slug>`, `/community/<slug>/edit` | links | **NATIVE (11 Dec 2026)**: Home (the member's timeline); the Forums tab on that topic; a discussion's form on it (a timeline post, and a post the reader may not edit, opens its own page, where its Edit is) (COMM-22). The website's older forum category slugs (`fm-operations`…) are not mapped to their taxonomy topics |
| `/learning`, `/learning/professional-development` | "Coming to the app" fallback, links | **NATIVE (round 2)**: the Learning tab |
| `/learning/professional-development/<code>` | course links, partner link | **NATIVE (round 2)**: the course sheet, read by code. `#enrol` (a paid place) is taken in the app since 11 Dec 2026: the quote, the cart, the enrol sheet and the app's own checkout (P11). Nothing is handed to the website for it any more |
| `/learning/courses/<code>[?tab=syllabus\|assignments\|schedule]`, `/learning/calendar` | My Courses, `learning.workspace` notices, the Learning row's My Calendar | **NATIVE (11 Dec 2026, P13)**: the learner's course page on that tab (a member with no confirmed place gets the course's page, a recorded course its lessons); the class calendar |
| `/learning/courses/<code>/learn/<lessonId>` | a recorded course's page, `learning.lesson` notices | **NATIVE (11 Dec 2026, P12)**: the lesson player. The screen is not kept awake while a lesson plays (no new package this round) |
| `/learning/resources/<slug>` | the app's own share of a deck | **NATIVE (11 Dec 2026)**: that flash-card deck's study screen (LEARN-22) |
| `/learning/assessment[/<key>]` | assessment links | **NATIVE (round 2)**: Assess Your Knowledge |
| `/learning/verify[?id=]`, `/learning/verify/<id>`, `/learning/certificates/<id>` | certificate page and verify, a timeline certificate card | **NATIVE (round 2)**: the verify sheet (with the id from the path since 11 Dec 2026, LEARN-24, the API's `verifyPathOf` form); the certificate sheet |
| `/privacy`, `/terms` | Settings, sign-up legal line | **NATIVE (round 2)**: the legal page, drawn from the website's own words bundled as `assets/legal/*.json` (`tool/legal/extract.cjs` regenerates them). Signed out too, since round 3 (`signedOutSiteRoute`: before a session the resolver only knows these two) |
| `/blogs`, `/blogs/<slug>` | blog notifications, links | **NATIVE (round 2)**: the blog list and post, from `GET /cms/blogs` |
| `/refer`, `/refer/credits` | Assess group "Earn more", notifications | **NATIVE (round 2)**: Invite (`GET /referrals/me`) |
| `/advertise` | Discover "Advertise", notifications | **NATIVE (round 2)**: Advertise: the placements, the person's price, their placements; "Talk to us" opens the contact form (buying one is a payment) |
| `/learning/partners/apply`, `/learning/partners?apply=1` | Partner courses "Apply" | **NATIVE (round 2)**: the application form (`POST /learning/partners/applications`) |
| `/company[?tab=verification\|details\|certifications]` | Jobs gates, Marketplace, Settings | **NATIVE (12 Nov 2026)**: the company workspace (`CompanyWorkspaceScreen`, the `/company` row below). Until then the web view: the KYC dossier with document uploads plus offices and team admin |
| `/manage/interviews/<id>` | interview panel notifications, links | **NATIVE (4 Nov 2026)**: the panel's interview page and scorecard (`InterviewBriefScreen`). The owner met `/robots.txt` on a black page going Back from its web view; the web view now replaces that priming page in its history (`WebSessionBridge.replaceWith`) and closes if it ever comes back to it — on any signal the view gives (a URL change, a page starting, a page finishing), since 7 Nov 2026, when the owner met it again under the About page's title from Saathi on a device that reported no URL change for the Back |
| `/manage/team[?tab=requests\|pending]` | team notifications ("someone asked to join your team"), the Company workspace's Team page | **NATIVE (5 Nov 2026)**: `TeamScreen` (`lib/features/team/`): Members (edit role and office, remove), Requests (approve with a role and office, decline), Pending (cancel an add from ICR, revoke an email invite), "Add someone on ICR" and "Invite by email". Left out: the company-inbox card, the inbox-topic and learning-role editors, the seat history |
| `/admin/learning/courses`, `/admin/learning/batches[?course=]`, `/admin/learning/enrolments[?course=]`, `/admin/learning/enquiries[?lead=]` | the Learning Partner row; `admin.learning` notifications | **NATIVE (12 Nov 2026)** for a partner institute's staff: Manage Courses, Manage Batches, Enrolment (`lib/features/partner_console/`, `docs/screens/partner_console.md`) and Enquiries (`lib/features/partner_enquiries/`). A notification with no section (a course's review decision) opens Manage Courses. ICR's own Learning Center console (every institute's batches, the review queue, mock exams) stays a staff tool: its rows are not offered and its notifications say so |
| `/manage/products`, `/manage/services` | the Marketplace and Company rows' My Products and My Services | **NATIVE (12 Nov 2026)**: `ProductsScreen` / `ServicesScreen` (`lib/features/catalog/`, `docs/screens/catalog.md`): the list with figures, search, filters, sort and category chips, select and delete, add and edit sheets with the photo upload and the terms, Duplicate, and Start selling when the company has no supplier listing. Left out: CSV export, the grid view and the photo cropper |
| `/company[?tab=overview\|identity\|verification\|certifications]`, `/manage/verification` | the Company row's Dashboard, "Verify your company" links (job composer, talent search, the new-company steps) | **NATIVE (12 Nov 2026)**: `CompanyWorkspaceScreen` (`lib/features/company/`, `docs/screens/company.md`): the header, Overview (completeness, trust, figures, plans, public profile), Company Details edited section by section, the company check (KYC) and the supplier level with its evidence, Certifications. Team opens the app's team page. Left out: the public profile's QR code |
| `/manage/projects`, `/manage/projects/<id>` | the Jobs row's Projects (a hiring team's sourcing projects) | **NATIVE (12 Nov 2026)**: `ProjectsScreen` / `ProjectScreen` (`lib/features/projects/`, `docs/screens/projects.md`): the list with search, Only mine and Show archived, New project, the project's pipeline by stage and Find candidates, archive, edit and delete. A job named on a project opens the app's job sheet |
| `/talent` | the Jobs row's Source Candidates | **NATIVE (12 Nov 2026)**: `TalentScreen` (`lib/features/talent/`, `docs/screens/talent.md`): Browse and Match to a job, search, sort, the filters sheet, Describe who you want, saved searches, the quick view (reveal contact, invite to a job, message, notes and tags) and the employer gate's notices. Left out: the bulk bar and the `?savedSearch=` link |
| `/support`, `/support/<id>` | the support notifications, Settings › Help & support, Contact › Raise a request | **NATIVE (5 Nov 2026)**: `SupportScreen` and `TicketScreen` (`lib/features/support/`): the requests under Open / Waiting on you / Resolved / All with a search, the common questions, the account manager, the thread (reply with files, reopen, rate, history) and "New request" as a sheet. Private attachments open in the app's viewer with the session |
| `/account/companies?focus=invitations` | "X added you to a company" | **NATIVE (5 Nov 2026)**: My companies › **Waiting for you** (accept, which adopts the fresh session, or decline) |
| `/groups[?tab=mine\|requested\|discover\|invitations][&q=]`, `/groups/<slug>[?tab=posts\|about\|manage\|members]`, `/groups/<slug>/members`, `/groups/<slug>/manage[?tab=<section>]` | the drawer's Groups row, a group post's " • in <group>" line and its post page's group row, Home's "Groups you may like" rows, the global search (a group hit, the "Groups" place), group notifications, a link in a message or a post | **NATIVE (3 Dec 2026)**: the groups feature (`lib/features/groups/`, `docs/groups/GROUPS.md` §5.4), through its nav (`GroupsNav`) on the shell's context, so it is taken only with the shell (`appSitePage`): the Groups page on the tab named (`invitations` is My groups at its invitations; words in `q` open Discover with them searched); a group's page (`posts` or no tab), with About, Manage or the members page over it for the older `?tab=about\|manage\|members` links once the reader may; the members page; Manage, then the section `?tab=` names (members, admins, requests, invited, blocked, pending, analytics, engagement; any other opens Manage alone). Any other page under `/groups/<slug>/` is the web view's. `/mentorship/groups/<id>` is matched first and stays the mentoring group session. Home's "Groups you may like" has no "Show all" any more (it opened `/groups?tab=discover`) |
| `/ai` | the website's assistant page, Saathi's launcher on every tab | **NATIVE (6 Nov 2026)**: `AssistantScreen` (`lib/features/assistant/`), the website's chat panel as a page of its own: `POST /ai/chat` read as a stream (the website's SSE frames; one JSON reply when the stream cannot be had, the website's line on a 429), the page's suggestion chips (`suggestionsFor`, the website's `suggestionsEn` by the tab's path), a reply's pages as pills that open the app's own screens, one conversation kept for the app's run (`AssistantController` above the shell). Drawn as LinkedIn's messaging (owner, 6 Nov): white, full-width rows with avatar, name and time, hairlines between turns, no bubbles or boxes |
| `/manage/articles`, `/invite/<token>`, `/manage/reports`, `/learning/courses/<code>/certificate` | articles notifications, an emailed team invitation, the Hire dashboard's Hiring Reports, a course certificate's page | WEB: a member's own articles, accepting an invitation by its emailed token, Hiring Reports (until P47) and a course's certificate page (until P22) are not in the app. (`/talent` was on this row until 12 Nov 2026; it is the app's own, above) |
| a path nobody mapped, and `/events/<slug>/extra`, `/community/category/<x>` | a notification's `path`, an old link | WEB, on white with the app's loading state |
| `/uploads/…`, `*.pdf` / `*.ics` / `*.zip` / Office files, `/api/…`, `/payments/…` | attachments, brochures, certificates, calendar files, a payment's return leg | EXT — except a **course brochure** (30 Oct 2026): the course sheet asks a lead form first, then **View brochure** reads the PDF in the app's own viewer; only **Download instead** hands the file out (EXT); and an **applicant's résumé** (4 Nov 2026), a PRIVATE upload the phone's browser is refused: the applicant page and the interview page read it with the session and show it in the app's viewer (`openApplicantResume`) |
| `/auth/callback` | where Google / LinkedIn sign-in returns | EXT, on purpose: the secure browser tab that started the sign-in hands it back to the app through the manifest's https intent filter, so neither the routing nor the web view takes it (`SitePolicy.externalPrefixes`). The sign-in buttons open that tab, never the web view: Google blocks embedded web views |
| Zoom / Google Meet / Teams session links | every "Join" | EXT: another site |
| employer apply links, an institute's own website, flash-card and formula resource links | Jobs, Learning | EXT: another site |
| WhatsApp, `mailto:` (course enquiry, the legal pages' contact), `tel:` | contact rows | EXT |
| LinkedIn share and "Add to LinkedIn", Google Calendar "add" | certificates, events | EXT: another site |

Counts (one row = one destination group, counted again on 15 Dec 2026 with Round 1 of the other flows added): **NATIVE 61 rows**, **WEB 2 rows** (the articles / emailed-invitation / Hiring Reports / course certificate pages, and a path nobody mapped), **EXT 6 rows**. (The `/company` row read WEB until 15 Dec 2026, though the company workspace has been the app's own since 12 Nov.)

## Round 3 (29 Oct 2026): payments reach the website, and nothing links to the screen it sits on

An inventory of every hand-off (194 call sites) found two faults that `SiteRoutes` had hidden:

1. **Payments that never reached checkout.** A page the app has a screen for resolves to that screen, so a payment
   button that called plain `openUrl` opened the member's own sheet again: the course sheet's "add to cart" for a paid
   place, "Get Tickets", a mentor's "Purchase Guide" / "Subscribe", the mentoring "Pay ₹… on the website" (a session or
   a programme term), the exam brief's "Pay on the website" and the employer's "Promote". Each now leaves the app
   with the phone: `openExternal` (`core/util/links.dart`), `ExamServices.openExternal`, `JobLinks.openExternal`,
   `MentorshipLinks.openPayment`. PayU runs on the website and its return leg is the website's, so these stay there
   by design. (The certificate's "Download PDF on the website" was the seventh of these until 2 Nov 2026, when the
   PDF moved into the app: **Download PDF** on the certificate sheet builds the file on the phone, a port of the
   website's own PDF writer (`certificate_pdf.dart`), and saves it through the system "Save as" sheet. No website
   page is involved, so it is not a hand-off any more.) All but **Promote** have since left this list, each paid in
   the app's own payment view (`runCheckout`): the exam brief's payment on 2 Nov 2026, and a course place, **Get
   Tickets**, a mentor's Purchase Guide / Subscribe and the mentoring payments (a session or a programme term) on 4 Nov
   2026. **Promote** still opens the website with the phone, and so does **Get Featured** (My Mentoring's Overview, a
   mentor's featured month, added later: `MentorshipLinks.openPayment`).
2. **Links that only opened the screen they sat on.** Removed: the job sheet's "Open on the ICR website" and "Show
   comparative applicant insights"; the course sheet's schedule link, its "See More Dates" with nothing more to show,
   and "read all N reviews on the website" (the sheet says "Showing the newest N of M."); the event sheet's "Overview"
   and its "Event page" buttons (ended, invite-only, waitlisted, a place with no pass) and the pass dialog's "Event
   page"; the certificate register's "Open the register on the website". "Manage & View" on the Events board opens the
   next booked event's sheet, where its pass and Cancel are. A product with an unreadable supplier opens the quote form.

Still the web view, each a build of its own: the company verification dossier (`/company?tab=verification`, from the
post-job gate) and "Write an article" (`/manage/articles`). (A council's own page was on this list until 2 Nov 2026; it
is native now.)

## No black frame

Three things used to put a dark frame before a page, all fixed (`test/web_test.dart`):

1. The in-app web view showed the platform's black before its first paint, and, with a session to carry across, a plain static page of the site
   (`/robots.txt`) that the session is written from. It now sits under an opaque white loading state (`Key('web.loading')`, a spinner) until the page
   the person asked for has finished; the web view itself is painted white too.
2. The spinner that covers a record being read by its id (`openRecord`, `lib/app_records.dart`) had a dark 15 % scrim; it is a white veil now.
3. Pages that were the web view are native screens (above), which have no loading frame of their own to flash.

## Left alone, and why

- `lib/features/feed/home_screen.dart` hands the promoted card's link to `openSitePage` as a *path*; a full external URL there would be glued onto the site address.
- The `UpcomingTab` "coming to the app" screens in `AppShell` are defaults for a tab the shell is not given a screen for; the app gives every tab one, so they are unreachable (tests build a bare shell).
- Payments stayed on the website until early November 2026, when the app could not finish a PayU checkout (`docs/backend-requests/membership.md`). Since 4 Nov 2026 every one but Promote and Get Featured is paid in the app's own payment view (the payment line under "The in-app web view", above).
- The council pages are native since 2 Nov 2026 (`/councils/<slug>[?tab=]`, `council_screen.dart`). What stays the website's is its sidebar (the next-event countdown, related councils, "Contact the chair"), which the Events section and the chips stand in for, and the Discussions tab, a "coming soon" card there too; see `docs/screens/councils.md`.
- The legal pages are the words the website had at the last build; run `node tool/legal/extract.cjs` from the portal when they change.

## API gap

`docs/backend-requests/web-session.md`: a short-lived, web-only session for the in-app web view (so a page can renew its own token), instead of the 15-minute access token the app can hand over today.

## 8 Dec 2026: the two mentoring sides

My mentoring and the mentor desk became My Mentor Engagements, My Mentoring Sessions and the Mentor Dashboard
(`docs/mentoring/MENTORING_SIDES.md` §6.3). The website's `?tab=` words are never renamed, since links already sent
carry them; `myMentoringPlace` and `mentorDeskPlace` (`lib/app_site_pages.dart`) read every one, and
`test/mentoring_wiring_test.dart` opens each address below and checks the screen, its tab and its record.

| Address | Opens |
|---|---|
| `/mentorship/my?tab=work[&sub=][&focus=]` | My Mentor Engagements on `sub`, or on the tab that lists `focus`, ringed; the Desk's older `only=plans` or `lane=plans` Mentees, `only=waiting` Requests, `only=today\|week`, `view=sessions` or another `lane` Upcoming |
| `/mentorship/my?tab=purchases[&sub=][&purchase=]` | My Mentoring Sessions on `sub`, or on the tab that lists `purchase`, ringed |
| `/mentorship/my?tab=requests`, `?tab=goals` | My Mentoring Sessions on Requests, on Goals |
| `/mentorship/my?tab=calendar` | the calendar, on All |
| `/mentorship/my?tab=saved\|certificates\|reports` | the Saved Mentors, Certificates or Reports page, on its own |
| `/mentorship/my?tab=services\|plans\|cohorts\|mentoring`, `?tab=sales`, `?tab=settings[&section=availability]` | the Mentor Dashboard on Offerings, Earnings, Settings (Availability with the section) |
| `/mentorship/my` (no tab, `overview`, `active`) | the member's own side: My Mentor Engagements for a member who acts as a mentor, else My Mentoring Sessions |
| `/mentorship/my/sessions/<purchaseId>`, `/mentorship/my/sessions` | My Mentoring Sessions on the tab that lists the purchase; on Mentors |
| `/mentorship/mentor` (no tab, `overview`) | the Mentor Dashboard on Overview (Saathi's "Mentor Dashboard") |
| `/mentorship/mentor?tab=work[&focus=]` | as `/mentorship/my?tab=work` (the website redirects it there) |
| `/mentorship/mentor?tab=requests`, `?tab=mentees` | My Mentor Engagements on Requests, on Mentees (the Desk's old tabs) |
| `/mentorship/mentor?tab=calendar` | the calendar, on the mentor's side |
| `/mentorship/mentor?tab=services\|plans\|sales\|earnings\|settings\|hours\|availability\|reviews` | the Mentor Dashboard on that tab (Saathi's "My Offerings" is `services`) |
| `/mentorship/mentor-desk`, `/mentorship/desk` | the Mentor Dashboard |
| `/mentorship/mentors?category\|expertise=&q=&city=` | Find Mentors on that domain, those words and that city |

## 11 Dec 2026: Round 1 of the other flows

Fourteen packets built the website's pages the app lacked (`session-work/2026-12-11/flows/PLAN.md`); the rows above say
what each address opens now, and `test/flows_r1_wiring_test.dart` opens each and checks the screen and what it was told.
Found on the website while building, for its owners to fix:

- **The PDF reader's "cannot be downloaded" line** (`frontend/src/components/learning/player/PdfViewer.tsx` 388-390,
  `learnCourse.json` 707) sits right above Download PDF, which the owner allowed on 2 Dec 2026. The app leaves the line
  out; the website's should go.
- **The assignment hand-in picker** offers `.doc`, `.docx`, `.xls`, `.xlsx` and `.zip`, but the API's learning-assignment
  upload takes only PDF and pictures, so those files are refused after they are picked. The app offers only PDF, PNG,
  JPEG and WebP.
- **The supplier's quote card and Request a Quote dialog** (`SupplierQuoteCard.tsx`, `RequestQuoteDialog.tsx`) never ask
  a sender acting for no company for a company or a proven work email, so the API refuses them ("Name the company you
  are posting for.", 403 `WORK_EMAIL_NEEDED`); the app asks both in place. The card's Name allows 120 and Company 160
  characters, but the API takes 80 and 120 (`REQUIREMENT_LIMITS`); the app holds the API's limits.

## Links from outside the app (15 Dec 2026)

The owner, 14 Dec 2026: a chapter's link opened Chrome, where the website, signed out, offered Join Chapter to a member
of the chapter. A page of the ICR website tapped outside the app (Chrome, WhatsApp, an email, another app) now opens in
the app.

- **Which links.** Pages of the site the build reaches, and only that one: a dev build takes
  `https://dev.icr.org.in/…`, a production build `https://icr.org.in/…`. The App Links filter is on `LinkActivity`
  (`android/app/src/main/AndroidManifest.xml`), its host the `appLinkHost` placeholder, which
  `android/app/build.gradle.kts` works out from the same `--dart-define` values as `AppConfig.siteFor` (`SITE_URL`,
  else an https `API_BASE_URL`'s host, else production), and falls back to `icr.org.in` for a site whose
  `assetlinks.json` does not vouch for the app. A link to the other ICR site is not claimed and opens in the browser,
  as before: production and dev hold different records (production started afresh on 13 Nov 2026), so a dev build
  must never show dev's copy of a production link. If one reaches the app anyway, `IncomingLinks` hands it to the
  browser. Under the path prefixes `/chapters`, `/councils`, `/events`, `/community`, `/groups`, `/network`,
  `/members/`, `/timeline`, `/blogs`, `/documents`, `/get-involved`, `/jobs`, `/career`, `/companies`, `/company`,
  `/talent`, `/manage/jobs`, `/manage/interviews`, `/manage/team`, `/manage/projects`, `/manage/certifications`,
  `/vendors`, `/products`, `/categories`, `/rfq`, `/quote`, `/manage/requirements`, `/manage/bids`,
  `/manage/products`, `/manage/services`, `/mentorship`, `/become-a-mentor`, `/learning`, `/dashboard`, `/profile`,
  `/account/companies`, `/messaging`, `/notifications`, `/support`, `/membership`, `/refer`, `/reviews`, `/contact`.
  Each prefix is a page the app draws itself: `test/incoming_links_test.dart` asks the router (`inAppSiteRoute`) for
  every one, so the list cannot drift from it. A page under a prefix that has no screen of its own (`/chapters/apply`)
  opens the app's web view, as any link does. The website's own pages that sit where the router reads a record's id are
  the router's to name (`_inAppRecord` in `lib/app_screens.dart`, since 17 Dec 2026), for a link from outside and one
  inside the app alike: the events board's lists `/events/icr`, `/events/partners` and `/events/mine` open the web
  view, as the app's events board has none of the three, and `/mentorship/groups/new` opens the app's group-session
  composer (`?copy=<id>` starts it from that session); before, the router opened them as an event or a group session
  that could not load (`test/site_list_pages_test.dart`). `test/incoming_links_test.dart` also checks the website's
  pages under every prefix (a list taken from irc-portal on 15 Dec 2026 and still the same on 18 Dec, to refresh when
  the website adds one) against the router. Never `/auth` (the sign-in return stays the CallbackActivity's alone),
  `/api`, `/uploads`, `/payments`, `/pricing` (a custom offer is paid at `/pricing/offer/<code>`), `/meet`, nor the
  whole site. Not `www.icr.org.in`: its `assetlinks.json` answers with a redirect, so Android cannot verify it.
- **Verified with no website change.** Each site's `/.well-known/assetlinks.json` lists package `org.icr.icr_mobile`
  with the SHA-256 fingerprint of the debug keystore every build was signed with until 21 Dec 2026. Since then the
  app is `com.vinfraa.icr` and a release build is signed with the Play upload key when `android/key.properties` is
  there (`docs/PLAY_STORE_RELEASE.md`), so the file lists `com.vinfraa.icr` with the debug and upload keys too.
  Android checks at install; `adb shell pm get-app-links com.vinfraa.icr` shows each host
  `verified`. **When the app gets a release key, both sites' `assetlinks.json` must list that key's fingerprint too**
  (beside the debug one for as long as debug builds are installed), or Android stops giving the app these links and
  they open in the browser again. With Play App Signing (the default for a new app on Play) that is the **app signing
  key** Google holds, not the upload key: Play Console → App integrity shows its SHA-256 and a ready `assetlinks.json`.
  On Android 6 to 11 a phone verifies every host the app claims or none, and a dev build claims two:
  `dev.icr.org.in` here and `icr.org.in/auth/callback` (the CallbackActivity). So a dev build installed while either
  site's file cannot be read gets an "Open with" choice for those links until it is installed again. A production
  build claims `icr.org.in` alone.
- **How a link opens.** Android gives the link to `LinkActivity`, which draws nothing: it starts `MainActivity` in the
  app's own task (`FLAG_ACTIVITY_NEW_TASK | CLEAR_TOP | SINGLE_TOP`) and closes. A sender that opens links without
  NEW_TASK (Android's own `URLSpan`, so many messaging apps) would otherwise start a second copy of the app in its own
  task, with a second Flutter engine; each copy would refresh the session and the API would refuse the second refresh
  of the rotated token, signing the member out. `IncomingLinksChannel.kt` hands Dart each https link once
  (`org.icr.icr_mobile/links`): the one the app was opened with when Dart first asks, later ones as they come
  (`onNewIntent`), and not again when Android re-creates the activity or starts it from Recents. `IncomingLinks`
  (`lib/core/links/incoming_links.dart`, started in `main()`) keeps the build's own site and holds the latest link
  until the signed-in app is up. `IncomingLinkHost` (`lib/core/links/incoming_link_host.dart`, around `_Home` in
  `lib/app.dart`) opens it through `SiteRoutes.inApp` (the seam every link inside the app takes: the app's own screen,
  else its web view), over Home, so Back leaves it for Home. Right after a sign-in it waits until the app itself is on
  screen: sign-up signs the new member in at "About You" and still asks "Your Work" above the app, which a link opened
  then would cover, or close for a tab's page (`AppShell.goToTab` goes back to the shell). Once the app has been on
  screen a link opens at once, over whatever is open, also after a company switch builds the app again. A page the app
  must not show (a payment, a file) and a page of another site go to the browser by name (`browse`, `setPackage`),
  never through url_launcher, which Android would hand straight back to the app. The same link handed over again
  within 300 ms opens once: the phone's side already hands each tap over once, so this only guards a double hand-over
  and never swallows a member's second tap.
- **One ICR in Recents** (18 Dec 2026, from the emulator check). Back on Home finishes `MainActivity`, and a force stop
  or an update ends it, but its card stays in Recents with no screen in it, and only a tap on that card puts one there
  again. A link opened a new task beside such a card (`taskAffinity=""` leaves Android nothing to match the two on),
  so Recents showed two ICR cards, and a tap on the older one started a second copy of the app beside the first: the
  very case `LinkActivity` is there to prevent. Now `MainActivity` removes, as it starts, every other task of its own
  that holds no running screen (`removeStaleTasks`: `ActivityManager.getAppTasks()`, then `finishAndRemoveTask()`), so
  a link, the launcher icon or a tap on a card always leaves one ICR. A task that still has a screen is never touched
  (a link reaches that one through `onNewIntent`, as before), nor one the sign-in return or `LinkActivity` started.
- **Signed out**, the link waits for the sign-in, and a line over the sign-in screen says "Sign in to open this page."
  with **Open in Browser** (`IncomingLinkNotice`), for a visitor who only wants to read the page (a shared job, the
  quote form, a certificate's check). It hands the page to the browser by name and forgets it.
- **The app's own hand-offs to the phone come back to it now**, since the app is the phone's handler for those pages:
  `openExternal` for a payment the website still takes (Promote and Get Featured; every other payment, Get Tickets
  included, moved into the app's own payment view by 4 Nov 2026). `LinkActivity` knows them by the intent's referrer
  (the app's own package) and passes them on to the browser (the default one), so they reach the website as before.
- Flutter's own deep linking is off (`flutter_deeplinking_enabled` false, `shouldHandleDeeplinking`): it would push the
  link's path as a named route, and the app has none.
- `test/incoming_links_test.dart` (the site, the hold, the sign-up step, the routes, the web view, the browser, a
  repeat, the sign-in notice, the chapter page, the manifest and Gradle, the website's pages) and
  `test/incoming_links_app_test.dart` (the whole app opened by a chapter's link while signed out: after a sign-in,
  after sign-up's last step, and handed to the browser from the sign-in screen). Checked on the emulator on 18 Dec
  2026; not yet on a phone.
