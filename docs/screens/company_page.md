# Company page (`/companies/<id>`, `/vendors/<id>`)

One page for every company on ICR, as the website's `CompanyPage.tsx` (11 Dec 2026, gaps MART-1, JOBS-10, MART-13). It replaces two screens: the Marketplace's supplier sheet (`docs/screens/supplier_profile.md`, now a pointer here) and the career screens' company insights page (Jobs, People, Reviews, Salaries, Interviews; `docs/screens/career.md`). A company that sells gets the seller's head; a company that only hires gets the employer's head. Both get the same tabs, pinned bar and foot.

Code: `lib/features/company_page/`.

- `company_page_screen.dart`: the page, its tab strip and every action.
- `company_page_controller.dart`: its state. It holds the careers read, people, join state, the seller's `SupplierController` and the insights controller for reviews.
- `company_page_models.dart`: `CompanyTab`, `CompanyProfile`, `JoinState`, `VendorExtras`, the tab labels.
- `company_page_repository.dart`: the API repository, plus the empty one.
- `demo_company_page_repository.dart`: the sample content.
- `company_page_entry.dart`: `openCompanyPage` and `companyPageRepositoryOf`.
- `company_links.dart`: the page's address and share link.
- `widgets/`: hero, tabs, join, message and contact sheets, bar, report link, similar suppliers.

The career wrapper `lib/features/career/company_insights_screen.dart` (`CompanyInsightsScreen`, `.forId`, `openCompanyInsightsById`) and the Marketplace's `showSupplierSheet*` both open this page now.

## How it opens

- `openCompanyPage(context, companyId:, tab:, company:, supplier:, …)` pushes the page as a full page, not a sheet (owner question 1, recommended answer).
- A card seeds the page so it draws at once:
  - `supplier` for a seller;
  - `company` for an employer.
- Reads:
  - `GET /companies/:id/careers` fills the page: profile, open jobs, people count and rating summary.
  - A seller's listing comes from `GET /vendors/:id`. Its `createdAt` gives "Member Since" and its contact facts fill Contact Info, read with `countView=false`.
  - Each tab reads what it shows the first time it is opened.
- `?tab=` maps through `CompanyTab.fromName`. An unknown or retired tab opens Overview, as on the website (credentials, salaries, interviews).
- The career screens' `InsightsTab` and the old sheet's `SupplierTab` map through `CompanyTab.fromInsights` and `CompanyTab.fromSupplier`:
  - proofs open Reviews;
  - salaries and interviews open Overview.
- Sources come from the caller's context, never from a provider below `MaterialApp.home`, because pushed routes cannot see one there. `companyPageRepositoryOf` picks, in this order:
  1. a provided `CompanyPageRepository`;
  2. the demo build's;
  3. the signed-in `ApiClient`'s;
  4. the sample one beside a sample career source;
  5. else `EmptyCompanyPageRepository`, and the page draws only what it was handed.

## What is on it

- **Title bar:** "Company", then Share and the bell.
  - A seller also gets the bookmark (`POST|DELETE /vendors/:id/save`).
  - Share sends "<name> — supplier on ICR" (a seller) or "<name> on ICR", with `/companies/<id>` and the website's share tags.
- **Seller head:**
  - The trust row: "ICR Verified Supplier" and "Member Since Mar 2026".
  - The banner, then the logo on it.
  - The name, with the level badge for Verified and above.
  - "City, State, Country · phone · email · Contact Info".
  - Enquiry, Website and Message. No Company Inbox here: a member of the company gets neither Message nor the inbox on a seller's head, as on the website.
  - "What it does": the top four categories of its services (each service's `category`, never its sub-category), else the listing's own, in words from `GET /categories` (the page reads the names itself when it was not opened from the Mart).
  - The phone number is a tappable line (`tel:`). Call HQ and WhatsApp are gone (owner question 2, recommended answer).
  - Anyone acting for a selling company gets **Edit Listing** in place of Enquiry and Message, editor or not (the website's `isOwner`). As on the website, it opens `/company?tab=identity`, which is the app's own company workspace (through the site routes).
- **Employer head:**
  - The banner and logo.
  - The name, with "Verified" once ICR checked the company.
  - The rating ("4.5 (2)"), the place and Contact Info.
  - "2 open jobs · 2 people on ICR".
  - Message, Work Here? and Write a Review.
- **Contact Info** (a sheet), in this order: "{name} on ICR" (the page's address), Website, Headquarters (street, city, state and country), Phone, Founded and On ICR Since (the company's own date; the listing's only while that is not known). Each row that holds a link opens it.
- **Editors only** (`companyProfileEditors`, on their own company):
  - A pencil on the banner and on the logo. With a picture it opens Edit Banner or Edit Logo, with Upload a New … and Remove …; with none it goes straight to the phone's pictures, as there is nothing to remove (`CompanyImageEdit`). There is no crop step (owner question 3, recommended answer).
  - While a picture saves, its pencil is a small spinner and neither pencil takes a tap.
  - The picture goes through `POST /uploads?purpose=` and then `PATCH /companies/me/banner {url}` or `PATCH /companies/me {logoUrl}`.
- The company's own people see no Enquiry, no Rate This Supplier and no Request to Join.
- **Message:** "Message {company}" asks "What Is It About?". The topics are Sales & Quotes (sellers), Careers, Partnerships and General, then "My Message".
  - Send opens the company's inbox thread through `MessagingLauncher.withCompany` (`POST /messaging/conversations/company`).
  - "Send as" (picking which company to write for) is left to P25.
  - On the employer head, a member of the company sees Company Inbox in place of Message.
- **Work Here? / Request to Join** (`RequestToJoinButton`). An optional note goes to `POST /team/companies/:id/join-requests`. The button then reads:
  - Request Sent, while the request waits;
  - Accept From My Companies, when the company already invited them;
  - nothing, for a member or ICR staff.
- **Tab strip:** Overview, Services (n), Products (n), Jobs (n), People (n), Reviews (n).
  - Services and Products show only while the company sells. There is no Credentials, Salaries or Interviews tab.
  - The strip scrolls sideways and keeps the open tab in view, even at 360 dp with long counts.
- **Overview:**
  - A seller: the stat strip, About (Read More / Read Less), the industries it serves, the buyers' recommendations, and "Active Operating Hubs" with the Support Desk. Only those two rail cards came over from the website's right rail (owner question 4, recommended answer).
  - A hub named after its city shows the name once ("Pune", not "Pune (Pune)").
  - The Support Desk's Headquarters starts with the head office's street; its phone, email and website open the dialler, the mail app and the site.
  - Then "Suggested Similar Suppliers": up to three cards from its first category.
  - A listing that failed to load shows "Unable to Load This Listing" with Try Again above the stat strip.
  - An employer: the rating breakdown, About and Offices.
- **Services:** "Services & Solutions" and "n listed services.". The first six show, then View All n / Show Fewer. Each row has "Enquire Service".
- **Products:** price or "Price on Request" with stock, and "Enquiry".
- **Jobs:** the company's open roles, which open the job sheet. With none: "No Open Roles Right Now".
- **People:**
  - The way to join comes first.
  - Then the members with public profiles, each headed by their current title. View Profile opens the member's page.
  - People are searchable once there are more than a page of them (`GET /companies/:id/people?page=&limit=24&search=`), and View More loads the next page.
- **Reviews:**
  - A seller first gets "Recommendations from the Customers", as the website's `SupplierReviews`. Each rating shows:
    - "VB" in a green circle;
    - "Verified Buyer" and "ICR member · Oct 2026";
    - five stars at the end;
    - the words in italics, or "Rated without a comment.".
  - Rate This Supplier is shown to anyone outside the company's team.
  - Then "Workplace Reviews", with Write a Review (or Update My Review). A seller's Reviews tab heads them with the workplace rating; a company that only hires shows that rating on Overview, not again on Reviews.
  - The member's own review, while not published: "Your review is pending moderation — only you can see this notice." or "Your review was not published. You can edit and resubmit.". The website's third sentence, with the moderator's note ("Your review was not published: {note} You can edit and resubmit."), is ready in `MyReviewNote(note:)` but waits for `EmployerReview` to carry `moderationNote` (handed to the lead, 12 Dec 2026).
  - **MART-13:** anyone may review a company except its own ACTIVE admins, its employees included. The API's own refusal is shown by the form.
- **Foot of every tab:** "Report a Problem with This Supplier" (or "…This Company"). It raises a support ticket about the company (`POST /support/tickets`, context SUPPLIER or COMPANY) and opens it.
- **Pinned bar (sellers):** Request for Quote (RFQ) (`MarketplaceNavigation.onRequestQuote`, else the Marketplace's own quote form) and the message icon, which opens Message on Sales & Quotes.

## Tests

- `test/company_page_models_test.dart`: the tab mapping, labels and parsers.
- `test/company_page_api_test.dart`: every request the API repository sends, and the API's sentences.
- `test/company_page_screen_test.dart`: the employer head, Contact Info, join states, Message, MART-13, people search and paging, editors, report, the empty repository and share tags; and the review's fixes of 12 Dec 2026 (the bookmark and category names from every door, the seller head's buttons, Contact Info's rows, where the workplace rating sits, the Support Desk's links, the refused review's note, and a page closed while it reads).
- `test/company_page_clipping_test.dart`: every tab at 360, 390 and 1000 dp with long names. Nothing overflows and the open tab is on screen.
- `test/marketplace_sheet_test.dart`: the seller half, with every control tapped.
- `test/marketplace_entry_test.dart` and `test/marketplace_layout_test.dart`: the openers and the layout.
- `test/career_insights_test.dart`: the career wrapper and the review forms.
- Live tests: `test/live/career_live_test.dart`, `career_screens_live_test.dart`, `marketplace_live_test.dart`.

## Goldens

All goldens use demo content at 390 dp wide. Their heights were measured on 11 Dec 2026: the 56 dp title bar plus the page's own length, which runs to the report link plus the bar's room.

| Golden | Page | Height (dp) |
|---|---|---|
| `supplier_overview.png` | seller, Overview | 1555 |
| `supplier_services.png` | seller, Services | 1288 |
| `supplier_reviews.png` | seller, Reviews | 1637 |
| `company_overview.png` | Global Infra Solutions, Overview | 926 |

`supplier_compliances.png` is gone, along with the tab.
