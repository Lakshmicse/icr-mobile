# Requirements (RFQ): screens, flows and status

Owner: the requirements builder. Folder: `lib/features/rfq/**`. The Marketplace design's chips "Post RFQ", "My RFQ's (3)" and "Alerts (2 new)" open these screens, and a "Find work" chip (on the Marketplace and on My RFQ's, since 2 Nov 2026 — a supplier had no way to the open requirements) opens the supplier board; the website's `/manage/bids` and its `?tab=` land on the board and My bids. There is no design for the screens themselves: they are built in the language of the Marketplace, Supplier Overview and Jobs designs (Work Sans headings, IBM Plex Sans body, slate ink, 12-radius hairline cards, pill chips). Pixel matching is postponed by the owner's call; the four list screens have recorded goldens (`test/golden/rfq_golden_test.dart`, green) and nothing more was done to them.

> Since 11 Dec 2026 (flows round 1, P10): the composer's **Key Requirement Details** model lives in `rfq_checklist.dart` (`RequirementDetails`, `composeDescription`, `splitDescription`, `detailProblems`, beside `withoutEmptyPrompts`); the block is `RequirementDetailsBlock` in `widgets/composer_parts.dart`. The work email a poster with no company proves is `lib/features/work_email/` (`docs/screens/work_email.md`).

## Status

| Screen | File | Widget tests | Live tests |
|---|---|---|---|
| Requirements (everything posted, 3 Nov 2026) | `requirements_board_screen.dart` | 21 (`test/rfq_requirements_board_test.dart`) | 8 (`test/live/rfq_posted_live_test.dart`) |
| Alerts | `rfq_alerts_screen.dart` | 9 (`test/rfq_alerts_test.dart`) | reading + marking read |
| My RFQ's | `my_rfqs_screen.dart` | 38 (`test/rfq_my_rfqs_test.dart`) | reading + the write flows below |
| Post your requirement (composer, the website's `/rfq/new` since 3 Nov 2026) | `post_rfq_screen.dart` | 71 (`test/rfq_post_test.dart` 50, `test/rfq_post_details_test.dart` 15, `test/rfq_post_work_email_test.dart` 6) | post, edit, files, no-company enquiry and RFQ refusal |
| Requirement (buyer's page) | `rfq_detail_screen.dart` | 46 (`test/rfq_detail_test.dart`) | triage, award, PO, thread, invites, close |
| Open requirements (supplier board, "Find work") | `open_requirements_screen.dart` | 22 (`test/rfq_board_test.dart`) | reading |
| Opportunity (supplier's page, reply / bid) | `opportunity_screen.dart` | 43 (`test/rfq_opportunity_test.dart`) | reply, plan gate, pre-qualification, decline |
| My Bids | `my_bids_screen.dart` | 13 (`test/rfq_my_bids_test.dart`) | reading |

Totals: 229 widget tests, 4 golden tests, 45 live tests (`test/live/rfq_live_test.dart`, 29 reading + 16 writing). `flutter analyze --no-pub lib/features/rfq` and every rfq test file are clean. Every live write is undone: each requirement the tests post is deleted in `addTearDown` (which takes its bids, invitations and responses with it); a check after the last run found 0 leftover requirements and 0 leftover bids.

Not drawn, because the API has no call for it: **edit or withdraw a placed bid** (see "Backend request" below). Everything else in the brief is built.

## What each control does, and the test that proves it

### Requirements (everything posted)

The owner, 3 Nov 2026: the profile menu's requirements page must show "whatever is posted". The menu's row was "My RFQ Requirements", the member's own list, which is empty for most accounts and refused for a recruiter; it is now **Requirements** and opens this board, the website's public `/rfq` page (`GET /rfq`: public requirements in every status but draft, newest first, the buyer named on each card). Every `/rfq` link lands here too (it opened the Marketplace tab, which lists no requirements). The list is the same for every reader; who reads decides only where a card opens and which chips show.

| Control | Behaviour | Test |
|---|---|---|
| The list | everything posted, newest first; the reader's own company's requirements among the others; never a draft or an invite-only one; "N requirements posted" above | `everything posted shows, newest first...`; live: `a person with no company sees every public requirement...` |
| A card | the supplier board's card with where it stands (Live, Awarded, Closed, Cancelled) and what it has drawn ("3 replies", "1 bid"); the supplier board's own cards are unchanged | `each card says where the requirement stands...`, `an RFQ counts bids...`, `the supplier board draws its cards as before...` |
| Tabs All / Open / Awarded / Closed | `?status=`; a cancelled one is under All only; an empty tab offers "See all" | `a tab asks the API for that status only...`; live: `each tab is one status...` |
| Search | the API's, over titles and descriptions; nothing found offers "Clear search" | `a search narrows the list...`; live: `a search is the API's...` |
| Opening a card | the owner's page when the reader runs it (`Poster.manages`, the portal's `managesRequirement`: staff; the company's buyers, sellers and admins; the person's own no-company enquiry), else the page suppliers read, which shows a non-supplier the brief and says so | `the reader's own company's requirement opens on the owner's page`, `another buyer's opens on the page suppliers read`, `a recruiter at the same company reads its requirement as a supplier would`, `who runs a requirement` group; live: `Sunrise's buyer runs Sunrise's requirements...` |
| Post RFQ, My RFQ's (with its count), Find work | Post RFQ for everyone but a company role that does not post; My RFQ's for the roles that run requirements and anyone acting as themselves; Find work for the selling roles | `the toolbar follows the role` group; live: `a recruiter reads the same list...` |
| Paging | pages of 100 (the API's most). The portal answers every page with the first (`docs/backend-requests/rfq.md` §3) and stays so (owner, 3 Nov 2026: the portal changes only for payments and the forum), so a tab or a search shows its newest 100; the board stops when a page brings nothing new, and when the API counts more it says "Showing the newest 100 of N. Search, or pick a tab, to find the others." | `pages are read as the list is scrolled...`, `a page that only repeats the last stops the paging, and the board says...`, `a list read whole is never called short`; live: `the portal's list answers every page with the first...` |
| Posting shows at once | a draft is never on the board; published, it is first | live: `a requirement is on the board the moment it is published...` |
| Failure | "Couldn't load the requirements", the API's sentence, Try again | `a list that cannot be read says so...` |

### Alerts

| Control | Does | Proved by |
|---|---|---|
| Back arrow | pops (or `onBack`) | `the arrow goes back` |
| Bell | reads the alerts again (or `onBell`) | same call as pull to refresh |
| All / Unread pills | filters the list; Unread carries the count of new alerts | `the Unread tab keeps...` |
| Mark all read | marks every unread alert read; any the API refuses go back to unread and the API's sentence is shown | `an alert the API refuses...` |
| An alert | marks it read, then opens the owner page for an alert about the buyer's requirement, the supplier page for a supplier's, with the section and the bid it names (`RfqAlert.section`, `bidId`) | `a tap reads the alert...`, `a tap on an invitation...`; live: `an alert about the bid reaches the buyer, names its bid...` |
| Pull down, failed load, empty | as the other lists | `pulling the list down...`, `a failed load says so...`, `the Unread tab keeps...` |

The API filters notifications by read state only, so the screen reads them a hundred at a time, newest first, until the API has no next page or five pages are read, and keeps those about requirements (`RfqAlert.isAbout`); a supplier is told about every requirement that matches, and one page hid an invitation behind newer notices of other kinds (27 Oct, vendor role pass). There is no "mark unread" in the API.

### My RFQ's

38 widget tests: views (Live / Drafts / Awarded / Closed with counts), search, status filter, a card opens the buyer's page, Post RFQ, the account with no company is offered `onCreateCompany`, paging, pull down, failed load, empty states; since 11 Dec 2026 also the Pending Actions card (each line's words and where it opens) and each row's dates (below). Live: `an enquiry posted through the composer's controller reads back as it was typed` (the row and `summary()` counts), `a draft is saved, edited ... and published`.

### Post your requirement (the composer)

**The website's `/rfq/new`, as it behaves on `main` (owner, 3 Nov 2026: "how this page is behaving has to replicate in the Post Requirement").** Read from `RequirementComposer.tsx`, `RequirementModePicker.tsx`, `YourDetailsFields.tsx`, `PostingForEmployer.tsx`, `RequirementSideRail.tsx`, `ProgressCard.tsx` and `RequirementSuccessPanel.tsx`, and matched in order, words and behaviour. One scrolling form with a review step; every rule is the API's own (`CreateRfqDto`), held in `rfq_rules.dart` (`RequirementDraft`, `RfqLimits`).

What changed to match it: the title bar reads "Post your requirement"; the kind is a card with no heading or number, two compact cards side by side ("ENQUIRY · Quick supplier matching", "RFQ · Formal quotation process"); the numbered sections start at Your details (1) and run to Timeline (6); the contact fields show no counter and the email carries a lock with the website's sentence; Service needed carries the website's caption and help; an enquiry's text is "Your requirement"; after the form come the website's send note, **Your progress** (sections ticked, each a tap away), **What happens next** (with the dates picked) and **Why ICR**; the success panel adds "Browse suppliers". **Taken out, because the website's composer has none of them:** the Title field (a new requirement is titled from what it asks, "IT & ITES — Security Services", "Bharat Facilities — Security Services RFQ"), Budget, Line items, an enquiry's Reply-by date, "Who can reply" (a private enquiry starts from a supplier's "Request a quote", as on the website) and "Save draft" (a new requirement is posted once reviewed). None of them is sent unseen either, from a copy or a date picked before the kind changed (`PostRfqController._newRequirement`). Editing a requirement, which the website does not offer, keeps its own fields (title, budget, reply-by, and Save draft for a draft).

**Key Requirement Details (11 Dec 2026, the website's `RequirementDetailsFields`).** Six short answers sit above the text, under "Key Requirement Details" with "{n} of 6 answered": Scope of Work, Area / Quantity, Service Frequency (a list: One-Off, Daily, Weekly, Fortnightly, Monthly, Quarterly, Annually, 24×7, with Not Decided to clear), Expected Start Date (today or later, from the calendar), Operating Hours and Number of Locations (1 to 999). Each answered one is written at the head of the description as a labelled line ("Frequency: 24x7", "Number of sites: 3", "Start date: 15 Nov 2026"), then a blank line, then the text; an unanswered one adds nothing, and editing or copying a requirement whose description carries the lines fills the fields back and leaves the rest as text (`splitDescription`). The 20-character minimum and the 5,000 maximum count the whole description ("n / 5,000" under the field, red past the limit), so an enquiry with details and no text sends, and the text box is optional once a detail is answered; an RFQ's box reads "Scope of Services" until then and "Detailed Requirement Description" after. **The model is in `rfq_checklist.dart`** (`RequirementDetails`, `composeDescription`, `splitDescription`, `detailProblems`), ported from the website's `requirementDetails.ts` and its spec; `withoutEmptyPrompts` stays there for older descriptions. It replaced the "Add to your description" checklist.

**The work email (11 Dec 2026, MART-2).** Someone acting for no company (not staff) sends an enquiry only with a work email proven by a code (the API's `verifiedWorkEmail`, `WORK_EMAIL_NEEDED`): Buyer Details shows the shared `WorkEmailField` (`lib/features/work_email/`, `docs/screens/work_email.md`) in place of the locked Business Email, Buyer Details is not ticked until it is proven, Send lists "Business Email: Confirm your business email with the code we send to it", and the requirement carries the proven address as `contactEmail`, never the account's. Editing such a requirement asks the same. A 403 `WORK_EMAIL_NEEDED` from the API closes the review, puts its sentence under the field and scrolls to Buyer Details (a section the list has not built yet is reached by stepping down from the top). A company's buyer keeps the locked account address.

**Acting for no company** (the website's `PostingForEmployer`, and the API since the requirement party guard): the form opens, and an enquiry is theirs to send. "Posting for" names the employers from the profile's current roles and the companies they belong to in another role (a choice when there are several), and offers the companies they may post for, which switch the account (`RfqHooks.onSwitchCompany`, the account screens' switch with the fresh session adopted). With no employer, the line is left out and the company's name is asked. An RFQ says "An RFQ is posted for a registered company, so suppliers know who is buying. An enquiry needs no registration.", offers Create a company (and Switch company when they belong to one that posts), and Create RFQ is disabled. It used to block the whole form.

| Control | Does | Proved by |
|---|---|---|
| Kind: Enquiry / RFQ | two compact cards side by side, no heading; RFQ adds criteria and the two deadlines; switching keeps what was typed | `opens on an enquiry...`, `choosing RFQ adds its criteria...` |
| Section numbers and progress | Your details is 1; each number becomes a tick once its section is complete (the website's rules); the progress card counts them and each row scrolls to its section | `the sections are numbered from Your details...` |
| Posting for | the company acted for; for someone acting for no company, the employer (a choice among several), or a company to switch to | `acting for no company, an enquiry is sent for the employer...`, `with several employers "Posting for" is a choice...`, `with no employer on the profile, the company name is asked`; live: `acting for no company, the composer sends an enquiry named for the employer...` |
| Company and contact | filled from the account; no counters; the email is locked for a company's buyer, and for someone acting for no company is the work email proven in place; phone shape and name length checked | `opens on an enquiry...`, `a phone of the wrong shape and a long contact name are refused...`; `test/rfq_post_work_email_test.dart` (all six) |
| Places | type-ahead on `GET /locations/search`; a tap adds a place with its state and country; the typed text can be added as it stands; a cross removes; at most 10; a failed search says so and still lets the typed name in. Places in two countries send no single country or state | `a search finds places...`, `what was typed can be added...`, `a failed search says so...`, `at most ten places`, `places in two countries...` |
| Category, sub-category, specialisation | each opens the next level; the website's help under them | `a category opens its sub-categories...` |
| Title | made from the facility and the service, as the website makes it; shown only when editing | `a new requirement is titled from the facility and the service...`, `an RFQ is titled from the company and the service...` |
| Key Requirement Details + description | six answers written as labelled lines at the head of the description; an unanswered one adds nothing; the minimum and maximum count the whole description, shown as "n / 5,000"; a past start date and a number of sites outside 1 to 999 are refused under their fields and listed as "Key Requirement Details" | `test/rfq_post_details_test.dart` (15), `a detail answered and then cleared adds nothing...`, `too short a description...` |
| Budget | shown only when editing; a rupee amount | `editing a requirement shows its budget...` |
| Files | picked, uploaded at once (`POST /uploads?purpose=rfq-attachment`, public), each with a title; wrong type and over 10 MB turned away with the reason before any trip; a refused upload stays with its sentence and Retry; a bin removes; at most 10; the post waits while one is going up; sent as titled uploads | `a file goes up as it is chosen...`, `the title is the buyer's own words...`, `a wrong type and a file over 10 MB...`, `a refused upload stays...`, `a file is removed...`, `the files are sent with the post...`, `while a file is still going up the post waits`; live: `files: a requirement's is public...` |
| RFQ criteria | years in business (>= 1, whole), turnover, compliance items toggle; counted when closed | `its criteria open, are counted...`, `the last 3 years cannot be less than one year...` |
| Deadlines | picked from the calendar (a day means the whole Indian day); the quote deadline must follow the pre-qualification one | `the two deadlines are picked from the calendar...`, `a complete RFQ is sent...` |
| RFQ with no company | the website's sentence, Create a company (Switch company when one posts), Create RFQ disabled; back to an enquiry, it sends | `acting for no company, an RFQ says it needs one...`, `with no callback wired, the way to a company opens the website page`; live: `a person with no company may post an enquiry but not an RFQ...` |
| Review | the website's rows (type, contact, facility, places, service, description or scope, attachments, and an RFQ's criteria and deadlines); Edit goes back to that section | `the review lists what suppliers will read...` |
| Post | sends what the form asks and nothing else, PUBLIC and PUBLISHED, and says how many suppliers it reached (`alertedNow`) | `confirming sends the enquiry...`, `a new requirement goes out open to every matching supplier...`; live: `an enquiry posted through the composer's controller...` |
| A refusal | shows the API's sentence, keeps everything typed, the next send goes through | `a refusal shows the API's own sentence...` |
| Edit a draft / a live requirement | starts from it; a draft offers Save draft and Publish, a live one only Save changes and cannot change its kind; the file list is sent whole only when it changed | `a draft being edited is saved again as a draft...`, `editing a draft starts from it...`, `editing a live requirement...`, `a changed file list is sent whole...`; live: `a draft is saved, edited ... and published` |
| Post a similar one | starts from the old one with its dates and files left out, titled anew | `"Post a similar requirement" starts from the old one...` |
| Leave | a form with something typed asks first ("Leave without sending?"); Keep editing stays; Leave pops with no result; an untouched form goes straight back | `a form with something typed asks first...`, `Leave goes back with no result...` |
| After a post | "View requirement" opens it in place of the composer; "Browse suppliers" opens the Supplier Mart; "Post another" is a blank form of the same kind | `"View requirement" opens it...`, `"Post another" is a blank form...` |
| A failed load | says so, with Try again | `a failed load says so...` |

Still different from the website, on purpose: the send button is pinned at the foot (a phone's convention) with the website's two sentences in a card above the rail; "My Requirements" reads "My RFQ's" in the rail and on the success panel, the app's name for that list. The app is stricter in one place: every place must name its state and country, because `locations`, `state` and `country` are derived from `serviceLocations`. A facility type retired from the list (Corporate Offices) is still accepted on an older requirement (`legacyFacilityTypes`).

### Requirement (the buyer's page)

Tabs: Bids (or Responses on a staged RFQ), Suppliers (enquiries; a staged RFQ chooses suppliers by screening instead), Messages, Brief.

| Control | Does | Proved by |
|---|---|---|
| Header | status, stage, counts; a link opened with `focusBid` rings that bid and opens on the bids, `section=invited` opens the suppliers | `says where it stands...`, `a bid in the link is ringed...`, `section=invited opens the suppliers` |
| Bids list | shortlisted first, then by price; best price and top rating marked; reading it tells the API (`markSeen`) | `says where it stands, and lists the replies...`, `marks the best price...` |
| Sort | what the replies are weighed on | `the sort picks what the replies are weighed on` |
| Compare | lays live bids side by side, best in each row marked, a name opens that bid; declined bids left out; not offered for one bid | `Compare lays the live bids...`, `Compare leaves out a declined bid...` |
| Shortlist / Decline / Restore | shows at once, goes to the API, can be taken back; a refusal puts the bid back and shows the API's words | `Shortlist shows at once...`, `Decline and Restore`, `a refusal puts the bid back...`; live: `shortlist and decline are taken back, and what the buyer decided reads the same for the supplier` |
| Select (award) | asks first; Keep it changes nothing; confirming closes the enquiry with that supplier (others declined and told) or, for an RFQ, awards and says the purchase order; a refused award changes nothing | `Select asks first...`, `an RFQ is awarded, and the purchase order comes back...`, `a refused award changes nothing...`; live: `selecting a reply closes the enquiry for the others...`, `a staged RFQ runs from pre-qualification to a purchase order...` |
| Long message | cut, "Show more" reads it all | `a long message is cut...` |
| Message (a bid) | opens the thread through `onOpenConversation`; with no thread the API opens one naming the supplier's company; with no chat wired the website's inbox opens on it; a thread that cannot be opened says why | `Message on a bid that has a thread...`, `on a bid with no thread yet...`, `with no chat wired...`, `a thread that cannot be opened...`; live: `a thread is opened with a bidder, the supplier finds the same one...` |
| A bid's file | private upload: fetched with the session and handed to the phone (`share_plus`); one the phone cannot take or fetch is said so | `a bid's file is a private upload...`, `a file the phone cannot take...`; live: `files: ... a bid's is private to the buyer and its supplier` |
| Suppliers tab | who was invited and what they did, message them; "Invite companies" suggests the ones that fit (the invited are left out) or finds by name; a refusal stays in the sheet with the choice kept; a closed requirement offers none | `lists who was invited...`, `Invite companies suggests...`, `a supplier is found by name...`, `a closed requirement offers no invitations` |
| Messages tab | each supplier's thread with the last words and what is unread, opens in the chat | `each supplier's thread shows the last words...`, `a requirement nobody has written about says so` |
| Brief | the owner sees the brief with the contact; files open outside the app | `shows the brief to the owner...` |
| Close / Cancel / Publish / Delete draft | Close asks first and says it is closed; Cancel says it cannot be undone; a refused close puts the page back with the API's sentence; a draft offers Publish, Edit, Cancel and Delete (Delete asks, then leaves the page); a live one never Publish or Delete | `a live requirement offers Edit, Close, Cancel...`, `Close asks first...`, `Cancel says it cannot be undone...`, `a refused close puts the page back...`, `a draft offers Publish...`, `Delete draft asks first...`; live: `a draft is deleted for good, and a closed requirement is closed for suppliers` |
| Edit / Post a similar one | opens the composer (the page reads again when it comes back) | `Edit opens the composer on this requirement...`, `"Post a similar one" opens the composer...` |
| Staged RFQ | five stages shown, the button moves it on, a refused move shows the sentence; each pre-qualification response is read against the criteria with the unmet ones named; Qualify / Not qualified screen it (Shortlist waits for the shortlisting stage); a refused screening goes back | `shows its five stages...`, `a refused move shows the sentence...`, `each pre-qualification response is read against the criteria...`, `Qualify and Not qualified screen a response...`, `a refused screening goes back...`, `Message on a response opens the thread...` |
| Not the caller's | shows the brief and says so | `a requirement that is not the caller's shows the brief and says so` |
| Failed load, pull down, empty | as the other pages | `a failed load says so...`, `pulling the page down reads it again`, `an enquiry with no replies says so` |

### Find work (the open board)

| Control | Does | Proved by |
|---|---|---|
| Tabs Recommended / All open / Invited | Recommended is `matchedOnly=true`; All open is every public requirement; Invited is `GET /rfq/invited` (declined left out, waiting ones first) with the number waiting on the tab | `Recommended lists...`, `All open adds...`, `Invited shows...` |
| Search box | `search=`; "Clear search and filters" in the empty state | `searching narrows...` |
| Sort chip | Best match, Newest, Closing soon, Highest budget | `Sort puts the highest budget first` |
| Closing soon | `closingInDays=7` on and off | `Closing soon keeps...` |
| Verified buyers | keeps the verified buyers' requirements. The API applies `verifiedBuyer` after it has cut the page (a page can come back short or empty with more behind it), so the board asks for whole pages without it, keeps the verified ones itself and walks on (up to five pages) until a screenful is gathered; "more" follows the API's pages, not the kept rows (27 Oct, vendor role pass) | `Verified buyers drops...`, `the verified buyers on later pages are found...`, `the chip shows them instead of "No requirements match"`; live: `paging the open board in small pages...` |
| Filters (n) | sheet: city and budget from/to validated as rupee amounts; the chip counts what is on; Clear | `Filters narrows...`, `Filters refuses...` |
| My Bids chip | opens My Bids with the count | `the My Bids chip opens...` |
| A card | opens the Opportunity page | `a card opens...` |
| Scroll to the end | next page until one comes back short | `more is read as...` |
| Not verified / plan limit | banner "not verified yet"; "2 of 5 quotes used this month" | `an unverified listing...`, `a plan with a limit...` |
| No listing / not a supplier | "Start selling" (`POST /vendors`) / "This is for supplier accounts" | `with no listing...`, `a buyer account...` |
| Early access | a requirement published inside the early-access window is released to plans in order; the board reads only what the API released | live reading group |
| Pull down, failed load, empty | each tab has its own empty sentence | `a failed load...`, `with nothing matched...` |

### Opportunity (the supplier's page)

The page reads `GET /rfq/:id`, `GET /rfq/:id/opportunity`, `GET /vendors/me/access` and the unread count. `ResponseState` picks the card: `form`, `sent`, `preQual`, `screening`, `evaluation`, `declined`, `closed`, `own`, `notSupplier`, `noListing`.

| Control | Does | Proved by |
|---|---|---|
| Header | names the buyer, how well the requirement fits and what the supplier can do | `names the buyer, how well the requirement fits...` |
| Back, bell, failed load, pull down, private/missing | as the other pages; a private or missing requirement is "not available" | `the arrow goes back and the bell opens the alerts`, `a failed load...`, `pulling the page down...`, `a private or missing requirement...` |
| Early-access window | shows the API's sentence and the way to the plans (`onSeePlans`, else the website's `/pricing/supplier`) | `the early-access window shows the API's sentence...`, `with no plans screen wired, "See plans" opens the website's pricing page` |
| Reply form | message, price, lead time; an empty reply is refused before it is sent; a price only or a message only is enough on an enquiry; price (above 0, at most the API's ceiling) and lead time (whole days) held to the API's rules; a quote on an RFQ needs a price | `an empty reply is refused...`, `a reply is sent as the API takes it and read back...`, `a reply with a price only is enough...`, `the price and lead time are held to the rules the API holds...`; live: `the board lists it, a supplier replies from the page's controller, and a second reply is refused` |
| Quote files | upload as `bid-attachment` (private) with a title; a file with no title is refused; a send waits while one is going up | `files go up as bid attachments...`, `a file with no title is refused...`; live: `files: ... a bid's is private...` |
| Plan gate | a used-up plan is said up front but the send still goes, so the **server's own sentence** shows in the form (`mentionsPlan` then offers "See plans"); an unverified listing is told so and the API's refusal is shown; a passed deadline is the API's refusal, shown in place | `a used-up plan is said up front, still lets the send go...`, `an unverified listing is told so...`, `a deadline that has passed...`; live: `the free plan's monthly quotes run out, and the refusal names the plan in the API's own words`, `who may not reply is refused in the API's words...` |
| No listing | "Start selling" in one tap, then the form; a verified company is told it can quote right away | `a company with no supplier listing starts selling...`, `a verified company with no listing...` |
| Not a supplier / own requirement | a buyer's account is told the page is for suppliers; a company's own requirement is not bid on: the page says so and opens it as its owner | `a buyer's account is told...`, `a company's own requirement is not bid on...` |
| Invitation | said at the top of the form; Decline asks first; a refused decline leaves the invitation open with the API's sentence; an ordinary requirement carries no invitation | `is said at the top of the form, and Decline asks first`, `a refused decline leaves the invitation open...`, `an ordinary requirement carries no invitation`; live: `an invite-only enquiry is seen only by the invited, who may decline it...` |
| Pre-qualification | an RFQ in pre-qualification asks for the criteria answers, validated as the API does; the card then says it is being screened; a refusal stays in the form | `an RFQ in pre-qualification asks for the criteria answers...`, `the answers go as the API takes them...`, `a refusal is shown in the form...`; live: the staged RFQ test |
| Quote stage | a shortlisted supplier at the quote stage is told so, needs a price and sees the allowance; stages show as a timeline with no owner button | `a shortlisted supplier at the quote stage...`, `the stages show to the supplier as a timeline...` |
| Your bid | read back with price, lead time, message and files; the bar says "View your reply"; "See all your bids" opens My Bids; a quotation file is opened through the session | `is read back with its price...`, `"See all your bids" opens My Bids`, `a quotation the supplier sent is opened through their session` |
| Edit bid / Withdraw | built (prefilled form, a refusal keeps the form as typed; Withdraw asks first and re-opens the form) but **drawn only where `supportsBidChanges` is true**; a closed requirement, an awarded, declined or past-deadline bid take no changes. Where the API has no call (today), a bid still being weighed shows the line "A sent reply cannot be changed or withdrawn on ICR yet. To correct it, message the buyer." (`bid-changes-note`, `OpportunityController.bidChangesNeedBuyer`, added 27 Oct by the vendor role pass) instead of two missing buttons; a settled bid or a closed requirement shows no line | `Edit bid opens the form with what was sent...`, `leaving an edit keeps the bid as it was`, `a refused change shows the API's sentence...`, `Withdraw asks first...`, `where the API has no call to change a bid the buttons are not drawn, and the page says why`, `where a bid can be changed the page offers the buttons and no excuse`, `a requirement that has closed takes no changes, and does not promise a way to make them`, `with no API call to change a bid, only a bid still being weighed is sent to the buyer`, `a requirement that has closed takes no changes`, `a bid awarded, declined or past its deadline cannot be changed`; live: `the portal has no call yet to change or withdraw a bid...` |
| Message the buyer | opens the thread through `onOpenConversation`; one that cannot be opened is said in the card | `Message the buyer opens the thread...`, `a thread that cannot be opened...`; live: the thread test |
| Buyer's contact | refused before a bid in the API's words, shown after; a plan that does not include it offers the plans | `the contact details are refused before a bid...`, `a plan that does not include the contact offers the plans` |
| Buyer's files | open in the phone's viewer (public uploads), not the website | `files of the buyer's open in the phone's viewer...` |

### My Bids

| Control | Does | Proved by |
|---|---|---|
| Tabs Submitted / Shortlisted / Won / Archived | each bid is on exactly one (a pending bid on a closed requirement is Archived; a declined invitation too) | `opens on Submitted...`; live: `shortlist and decline are taken back...` |
| A card, "View requirement" | opens the Opportunity page | `a card opens the requirement...` |
| "Message buyer" | `POST /rfq/:id/conversation`, then `onOpenConversation(threadId)` | `Message buyer opens the thread...` |
| "Find work" (empty Submitted) | opens the open board | `Find work from the empty...` |
| Not a supplier / no listing | "This is for supplier accounts" / "Start selling" | `a buyer account is told...`, `with no listing...` |
| Pull down, failed load | as above | `pulling down...`, `a failed load...` |
| Edit / withdraw | not drawn (API has no call) | n/a |

## Company roles that do not post (27 Oct, `docs/ROLE_TEST_company.md`)

An office admin, a recruiter and a hiring manager belong to a company, but the API's `POST|GET /rfq` roles are `BUYER`, `COMPANY_ADMIN`, `VENDOR` and staff, so every requirements call is a 403 "Insufficient role permissions" for them (and the supplier side too). `Poster.roleCannotPost` (a company, and a role outside that list) is what the screens read: **Post RFQ** shows "Requirements aren't part of your role" in place of the form (no Send, no draft), **My RFQ's** says the same with the company's name and no "Create a company page" button, and **the requirement page** (the brief still reads for them) says it is their company's and that its replies are for the company's admins and buyers. A person with no company gets the form and may send an enquiry; only an RFQ asks for a company (since 3 Nov 2026, as on the website). Proved by `test/role_company_fixes_test.dart` and `test/live/role_company_*`. Two smaller fixes from the same pass: a passed deadline reads "Pre-qual closed 8 days ago" (it said "closes closed"), and the service picker says "Loading the list of services..." until the list is in (it said "could not load" while loading).

## Handoffs kept

| Thing | Where it goes |
|---|---|
| A requirement's files (public `rfq-attachment` uploads) | the phone's viewer, via `RfqLinks.openUri` |
| A bid's files (private `bid-attachment`) | fetched with the bearer token, saved, and handed to the phone's share sheet (`RfqLinks.shareFile`, `share_plus`) |
| Picking files | `RfqLinks.pickFiles` (`file_picker` 13.2) |
| A thread | `onOpenConversation(id)`; fallback the website's `/messaging?c=<id>` |
| A supplier's profile | `onOpenSupplier(vendorId)`; fallback `/vendors/<id>` |
| Founding a company | `onCreateCompany`; fallback `/account/companies/new` |
| The supplier plans | `onSeePlans`; fallback `/pricing/supplier` |

## Wiring (for the lead)

`rfq_navigation.dart` is the one place screens open each other. Signatures kept: `rfq_navigation.dart` and `rfq_scope.dart` (the Marketplace chips "Post RFQ", "My RFQ's (n)", "Alerts (n new)" need nothing else).

Build the hooks once:

```dart
final hooks = rfqHooksFor(
  context,
  onOpenConversation: (threadId) => ...,   // the app's chat on that thread
  onOpenSupplier: (vendorId) => ...,       // the supplier's profile
  onCreateCompany: () => ...,              // the account screens' "create a company"
  onSeePlans: () => ...,                   // the supplier plans
);
```

`RfqHooks(repository, links, onOpenConversation, onOpenSupplier, onCreateCompany, onSeePlans)`; the repository defaults to `rfqRepositoryOf(context)` (a `Provider<RfqRepository?>` above, else an `ApiRfqRepository` per `ApiClient`, else the demo repository when `AppConfig.demo`).

| Chip / path | Call |
|---|---|
| Post RFQ | `pushComposer(context, hooks, {editId, copyFromId, kind})` (answers a `PostResult?`) |
| My RFQ's (3) | `pushMyRfqs(context, hooks)`; the count comes from `readRfqCounts(context)` |
| Alerts (2 new) | `pushAlerts(context, hooks)`; the count from the same call |
| Supplier's board | `pushBoard(context, hooks)` |
| Supplier's bids | `pushMyBids(context, hooks)` |
| A notification about a requirement | `pushRfqDetail(context, hooks, id, {section, focusBid})` (owner) or `pushOpportunity(context, hooks, id, {section})` (supplier); `RfqAlert.side` says which |

Every screen widget also takes the same optional constructor arguments (`repository`, `links`, `onBack`, `onBell`, `onOpenConversation`, `onOpenSupplier`, and `onCreateCompany` / `onSeePlans` where they apply).

## Backend request

`docs/backend-requests/rfq.md` section 1: `PATCH|DELETE /rfq/:id/bids/mine` so a supplier can change or take back a placed bid. The app side is already built behind `RfqRepository.supportsBidChanges` (`ApiRfqRepository` defaults to false). When the portal ships the calls, change the one line that builds the repository to `ApiRfqRepository(api: ..., supportsBidChanges: true)`; the Edit bid and Withdraw buttons appear on the Opportunity page's "Your bid" card, and the live test `the portal has no call yet...` will say the calls now answer 200 (flip its expectations then).

Found while testing live: `GET /rfq/:id` does not carry the caller's `inviteStatus` (only `GET /rfq/invited` does), so a private requirement's page reads the invitation list once to know whether the supplier declined. No change needed in the portal.

## Seed and personas

`tool/seed/rfq.ts` (run from `E:\ICR\irc-portal\backend`, local database only):

```
NODE_PATH=E:/ICR/irc-portal/node_modules npx ts-node --transpile-only E:/ICR/icr-mobile/tool/seed/rfq.ts
... same with --remove      (deletes what it created and what the live tests left)
```

Password for every persona below: `Rfq@12345`. Markers: ids start `design-rfq-`, emails end `@rfq-design.icr.test`.

| Persona | Who | Use |
|---|---|---|
| `buyer@icr.dev` | Bharat Buyer, no company | the emulator's person; reads and manages 5 requirements, cannot post |
| `rfq.buyer@` | Bhavya Buyer, admin of Sunrise Facilities Pvt Ltd | the persona the live tests post, triage and award as (11 requirements) |
| `rfq.bluedot@` | Bluepeak Security, VERIFIED, Gold | main supplier persona |
| `rfq.innowork@` | Innova Facility Services, CERTIFIED, Gold | second bidder |
| `rfq.securetech@` | SecureNet Systems, VERIFIED, free plan (3 RFQ quotes a month) | the plan-gate persona |
| `rfq.greenguard@` | GreenShield Services, REGISTERED | not verified: the API refuses its bids |

`tool/seed/run.ps1` and `tool/seed/README.md` (the lead's files) do not list `rfq.ts` yet.

## Left

- Edit / withdraw a bid goes live when the portal ships the two endpoints above.
- The quote sheet a supplier's page opens is the Marketplace's (`request_quote_sheet.dart`, `docs/screens/marketplace.md`, "Request a quote").
- Goldens and pixel matching for the screens built in this run (composer, buyer's page, opportunity page) are postponed by the owner's call.

## 13 Nov 2026: copy refined to the client's standard

The client's marked-up manual (13 Nov 2026) asks for crisp, international wording: Title Case for the names of things
a person taps or reads as a label (the manual's own example here is "Post Requirement"), plain sentences with a full
stop, no dash used as punctuation, "Select" and "Enter" for "Pick", "Choose" and "Give", "Unable to load" for
"Couldn't load", "will appear here" for "shows here". The owner's own words are kept and only capitalised: Open for
Bids, Bid Submitted, Awarded, Submit Enquiry, Publish RFQ, Post RFQ, My RFQ's. Wording only: no layout or behaviour
changed.

The lead's rulings of the same day are applied too: an empty-state, locked-state or error *title* is a heading (Title Case, no full stop) and the line under it a sentence; the retry button reads "Try Again".

| Where | Was | Now |
|---|---|---|
| Buttons, headings, tabs, chips, field labels, menu rows and dialog titles to Title Case (251 strings) | Find work · Submit enquiry · Open for bids · Bid submitted · Invited to quote · Invite only · Closing soon · Verified buyers · Waiting on you · Save draft · Save changes · Keep editing · Review your RFQ · Buyer details · Service details · Requirement specifications · Supplier criteria · Facility / property type · Pre-qualification deadline · Quote deadline · Reply by · Years in business · Annual turnover · Statutory compliance · Mobile number · Contact person · Upload files · Add a line item · What happens next · View requirement · Post another · What you posted · Invite suppliers · Send invitations · Confirm award · Select supplier · Remove shortlist · Best price · Lead time · Tender stage · Start screening & shortlist · Reply now · Quote now · Your price · Message to buyer · Submit quote · Send reply · Edit bid · View all my bids · Message buyer · Open as owner · Mark all read · See plans · Start selling | Find Work · Submit Enquiry · Open for Bids · Bid Submitted · Invited to Quote · Invite Only · Closing Soon · Verified Buyers · Waiting on You · Save Draft · Save Changes · Keep Editing · Review Your RFQ · Buyer Details · Service Details · Requirement Specifications · Supplier Criteria · Facility / Property Type · Pre-Qualification Deadline · Quote Deadline · Reply By · Years in Business · Annual Turnover · Statutory Compliance · Mobile Number · Contact Person · Upload Files · Add a Line Item · What Happens Next · View Requirement · Post Another · What You Posted · Invite Suppliers · Send Invitations · Confirm Award · Select Supplier · Remove Shortlist · Best Price · Lead Time · Tender Stage · Start Screening & Shortlist · Reply Now · Quote Now · Your Price · Message to Buyer · Submit Quote · Send Reply · Edit Bid · View All My Bids · Message Buyer · Open as Owner · Mark All Read · See Plans · Start Selling |
| Dialog titles | Close this requirement? · Cancel this requirement? · Delete this draft? · Leave without sending? · Withdraw your quote? · Decline this invitation? | Close This Requirement? · Cancel This Requirement? · Delete This Draft? · Leave Without Sending? · Withdraw Your Quote? · Decline This Invitation? |
| The composer's title and the board's button | Post a requirement | Post Requirement |
| Empty, locked and error titles (the lead's ruling) | Couldn't load your bids · Couldn't load your requirements · Couldn't load the board · Couldn't load the requirements · Couldn't load your alerts · Couldn't load this requirement · Couldn't open the form · No bids waiting · Nothing shortlisted yet · Nothing awarded yet · Nothing archived · Post your first requirement · No requirements match · Nothing in awarded · None closed right now · No requirements posted yet · No invitations · Nothing matched to your services yet · No open requirements right now · No new alerts · No alerts yet · No responses yet · No bids yet · No one invited yet · No messages yet · Requirements aren't part of your role · Requirements are posted by buyers and companies · Not open to your plan yet · This requirement is not available · Responses come from suppliers · This requirement is closed · This is your company's own requirement · This is for supplier accounts · Start selling to find work · Nothing matches | Unable to Load Your Bids · Unable to Load Your Requirements · Unable to Load the Board · Unable to Load the Requirements · Unable to Load Your Alerts · Unable to Load This Requirement · Unable to Open the Form · No Bids Waiting · Nothing Shortlisted Yet · Nothing Awarded Yet · Nothing Archived · Post Your First Requirement · No Requirements Match · Nothing in Awarded · None Closed Right Now · No Requirements Posted Yet · No Invitations · Nothing Matched to Your Services Yet · No Open Requirements Right Now · No New Alerts · No Alerts Yet · No Responses Yet · No Bids Yet · No One Invited Yet · No Messages Yet · Requirements Aren't Part of Your Role · Requirements Are Posted by Buyers and Companies · Not Open to Your Plan Yet · This Requirement Is Not Available · Responses Come from Suppliers · This Requirement Is Closed · This Is Your Company's Own Requirement · This Is for Supplier Accounts · Start Selling to Find Work · No Matches Found |
| Retry | Try again | Try Again |
| A failed read said in a sentence | Couldn't open the conversation. · The list of services could not load. | Unable to open the conversation. · Unable to load the list of services. |
| A file that will not open | Nothing on this phone could open quotation.pdf. · Couldn't fetch quotation.pdf. Try again. | No app on this phone can open quotation.pdf. · Unable to download quotation.pdf. Try again. |
| Empty lists | Quotes you send show here until… · Awarded bids, with their purchase order, show here. · Requirements show here as they reach this state. · When a buyer invites you to quote on a requirement, it shows here. · New requirements show here as buyers post them. Pull down to check again. · Describe what you need once; matched suppliers are alerted and their quotes come back here. | Quotes you send will appear here until… · Awarded bids and their purchase orders will appear here. · Requirements will appear here as they reach this state. · When a buyer invites you to quote on a requirement, it will appear here. · New requirements will appear here as buyers post them. Pull down to refresh. · Describe what you need once. Matched suppliers are alerted and their quotes will appear here. |
| Nothing matches | Try other words, or show every type. · Try other words, or take a filter off. · Try other words. | Try different words or show every type. · Try different words or remove a filter. · Try different words. |
| Alerts, all read | You are all caught up. Matches, invitations and bids show here as they come in. · …a bid comes in or a decision is made, it shows here. | You have no unread alerts. Matches, invitations and bids will appear here as they arrive. · …a bid arrives or a decision is made, it will appear here. |
| The board, cut short | …Search, or pick a tab, to find the others. | …Search or select a tab to find the others. |
| Not verified yet | …you can bid only once it is. | …you can bid only after it is verified. |
| Close, cancel and delete dialogs | Suppliers can no longer reply. The responses you have stay here. · It is taken off the board and suppliers can no longer reply. This can’t be undone. · Only your team has seen it. It is deleted for good. | Suppliers can no longer reply. The responses you have received remain here. · It will be removed from the board and suppliers can no longer reply. This cannot be undone. · Only your team has seen it. It will be deleted permanently. |
| Select and award dialogs | …and tells the others. Take it forward in messages. This can’t be undone. · …declines all other bids. This can’t be undone. · BlueDot selected. The other suppliers have been told. · Awarded to BlueDot — purchase order PO-1. | …and notifies the others. Continue in messages. This cannot be undone. · …declines all other bids. This cannot be undone. · BlueDot selected. The other suppliers have been notified. · Awarded to BlueDot. Purchase order PO-1. |
| The owner's status line | Awarded. Close it once the work is under way. · Closed: suppliers can no longer reply. · Cancelled: it is no longer listed. | Awarded. Close it once the work has started. · Closed. Suppliers can no longer reply. · Cancelled. It is no longer listed. |
| Leaving the composer | Nothing you have typed is sent or kept. Leaving drops it. | Nothing you have entered is sent or saved. Leaving discards it. |
| The composer's helpers | A requirement keeps its kind once posted. · Suppliers are matched by this category, so pick the closest. · Replies are taken until the end of this day; after it the enquiry closes by itself. · …if one fits; suppliers listed under it are matched first. · What suppliers see first. Left blank it reads "…". · Specific details get sharper quotes. · Answering these up front saves a round of questions. | A requirement’s type cannot be changed after it is posted. · Suppliers are matched by this category, so select the closest. · Replies are accepted until the end of this day. After that, the enquiry closes automatically. · …if one fits. Suppliers listed under it are matched first. · What suppliers see first. If left blank, it reads "…". · Specific details get more accurate quotes. · Answering these now avoids follow-up questions. |
| The composer's limits | The most places (10) are added · The most (10) files are attached · You have attached the most (10) files. · 3 things to fix before sending | The maximum of 10 places is added · The maximum of 10 files is attached · You have attached the maximum of 10 files. · 3 items to fix before sending |
| The composer's refusals (wording only where a rule calls for it) | Enter a phone number · Enter a phone number of 10 to 15 digits · Give the requirement a title · Pick at least one place · Add a little more detail: at least 40 characters (12 so far) · Give every file a title · Choose at least one supplier to invite · Pick a date within two years · Say what you need · Add the mobile number suppliers can reach you on. · Pick a date · Give this file a title | Enter a mobile number · Enter a mobile number of 10 to 15 digits · Enter a title for the requirement · Select at least one place · Add more detail: at least 40 characters (12 so far) · Enter a title for every file · Select at least one supplier to invite · Select a date within two years · Enter what you need · Add the mobile number suppliers can contact you on. · Select a date · Enter a title for this file |
| The supplier's page | Tell the buyer how you would handle it. A price is optional. · The buyer is told you will not respond. · You've been shortlisted: submit your detailed quote below. · Keep the bid as it is | Describe how you would handle it. A price is optional. · The buyer will be notified that you will not respond. · You have been shortlisted. Submit your detailed quote below. · Keep Bid Unchanged |
| The budget filter | The most cannot be below the least | The maximum cannot be below the minimum |
| The supplier picker | No supplier by that name | No supplier found with that name. |

Left as they were: the generated requirement title ("Housekeeping RFQ", "Office — Housekeeping") and the option lists
(industries, facility types, countries, compliance names, units), which are stored; the checklist's item names
("Scope of work"…), which are written into the description when added; "Post RFQ", "My RFQ's", "Publish RFQ",
"Alerts", "Requirements"; single-word statuses and stages (Draft, Active, Closed, Awarded, Shortlisted, Declined…);
the remaining short refusals under a field ("Use at most 120 characters", "Cannot be negative", "Enter an amount in
rupees"), which already use the direct verb and are also printed after a label in the "items to fix" list, so they
keep their form without a full stop; the sentences about who may post or bid, which state the API's roles; the
upload row's small "Retry".

11 Dec 2026, the composer's new words, from the website: Key Requirement Details · {n} of 6 answered · "Answering
these now avoids follow-up questions. Fill in what you know; each answer is added to your requirement." · Scope of Work · Area / Quantity · Service Frequency
· Not Decided · Expected Start Date · Operating Hours · Number of Locations · Detailed Requirement Description ·
"Suppliers see this exactly as you write it. Specific details get more accurate quotes." · Add a detailed description
of your requirement · Use at most 5,000 characters (n now) · Pick today or a later date · Business Email: Confirm your
business email with the code we send to it. The labelled lines written into a description ("Scope of work:", "Size or
quantity:", "Frequency:", "Start date:", "Working hours:", "Number of sites:") are the website's stored labels, which it
reads back; they stay as they are.

Goldens re-recorded (wording only, each diff looked at first): `rfq_board.png`, `rfq_my_bids.png`,
`rfq_my_rfqs.png`, `rfq_alerts.png`, `rfq_posted.png`.

## 17 Nov 2026: "Not Shortlisted", never "Declined", for a bid

The owner, on an enquiry's Supplier Responses: "Its not Declined ---> Not Shortlisted". A bid the owner turns
down, or one left over when another is awarded or selected, reads **Not Shortlisted** on the owner's response card
(`ownerBidLabel`) and in `BidStatus.rejected.label`, the website's own word for it (`rfq.json` →
`bidStatuses.REJECTED`). The card's button is still "Decline" and the supplier's side still reads "Not Selected";
"Declined" stays only where a supplier turned an invitation down ("You Declined", "Invitation Declined").

## 11 Dec 2026: "Pending Actions", "Pending Responses" and the rows' dates (B11)

A tester's report: My RFQ's opened on a card headed "Waiting on You 2" over two live enquiries nobody had answered,
each reading "No responses yet: invite more suppliers". Read plainly, "Waiting on You" says a supplier answered. A line
opened its enquiry on Responses ("No Responses Yet"), not on Suppliers, where the invite is. A Closed enquiry lower in
the list had a live one's title, and no row showed a date to tell them apart.

What it was. The card is the API's next steps on the buyer's live requirements (`GET /rfq/mine/summary` →
`actionItems`: AWARD, SCREEN, BIDS and NO_REPLIES, from published requirements only), which the website calls
"Pending Actions". The app headed it "Waiting on You", the website's old name (until 19 Oct 2026) for the ATTENTION
view, and its ATTENTION tab still carried that name, so one name stood for two sets. The demo data sends only SCREEN
and BIDS, which are exactly the requirements with responses to review, so the two looked like one set. The Closed
enquiry is a second record: an enquiry's title is generated from its facility type and service ("Manufacturing —
Integrated Facility Management"), and that one was posted and closed on 5 Nov.

What changed. The grouping is the API's and the website's (the owner reviewed it on 12 Nov 2026), so it stays.

| Where | Was | Now |
|---|---|---|
| The card's heading | Waiting on You | Pending Actions (`rfq.json` → `RequirementActionItems.title`) |
| The ATTENTION tab | Waiting on You | Pending Responses (the website's tile) |
| A NO_REPLIES line | No responses yet: invite more suppliers · by 13 Dec | No responses yet. Invite relevant suppliers to increase visibility. With a reply-by date still to come: Responses close in 2 days. Invite relevant suppliers to increase visibility. (the website's words; no " · by") |
| Where a NO_REPLIES line opens | Responses | Suppliers, with Invite Suppliers (`actionSection` → `invited`, as the website's `consoleHref(rfqId, 'invited')`) |
| A row | no date, unless it had a deadline; "Posted by {name}" on a colleague's | its days, in the website's words (`datesLine`): "Created by you on 24 Oct", "Posted on 2 Nov", "Posted by {name} on 2 Nov", "Posted: 5 Nov · Closed: 5 Nov" (Awarded and Cancelled alike; the second day is its last change) |

- AWARD, SCREEN and BIDS lines keep " · by {day}" (`actionLine` in `rfq_format.dart`).
- A date that has passed is never named after "Responses close", since `relativeDay` says "closed today" of one.
- A colleague's name is in the draft's and the live row's date line, so the row's separate "Posted by" went. An ended
  row names no one, as the owner's review of the website's row has it (12 Nov 2026). "Awarded to …" stays.
- A row's line that is too long for the card (a long name) now wraps instead of running past the edge.

Left for the owner: the row's "Awaiting Supplier Responses" line, the AWARD line's words (its " · by" names a quote
date that has passed), and the Ended tab as "Closed", all three as on the website. "My RFQ's" stays (the owner's word,
13 Nov 2026). The support desk's "Waiting on You" is another screen and is unchanged.

Tests: `test/rfq_my_rfqs_test.dart` (38): the tester's account as the API shapes it (two NO_REPLIES steps,
ATTENTION 0), the lines with dates, `actionSection`, `actionLine` read hour by hour around a date, and the dates on a
card. Golden: only `rfq_my_rfqs.png` was re-recorded, after a look beside the old one. It differs in the heading and
the three rows' dates, and the rows below them move down to make room.
