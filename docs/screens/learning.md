# Learning

**The Learning tab is now the Learning Center hub ([learning_hub.md](learning_hub.md)); the course grid below is its "ICR Courses" door, pushed over the shell, and the course sheet is what a course card opens from the grid, from the hub's rail and from a partner institute's page.** The course sheet and the grid, built from `docs/designs/course-page.png` (the Course page: a 390 dp-wide frame exported at 378 px, 0.9692 px/dp). The tab's catalogue has no design of its own: it is a **grid of course cards** drawn on the Events agenda's frame, so the tabs read as one app (see "The catalogue grid" below).

## Screens

- **`LearningScreen({required VoidCallback onBack, String title = 'Learning', LearningRoutes routes})`** — the catalogue grid (the hub's ICR Courses door passes `title: 'ICR Courses'`; the constructor `LearningScreen({required onBack})` still works): `TitleBar` with the bell, the kit search field (it opens showing the controller's search, so the hub's "View All" can carry its search in), a row of chips (My courses, Mock exams, Certificates, Flash cards, Knowledge center), then every published course as a **card in a two-column grid** under its kind's heading ("Professional development" for `DEVELOPMENT` courses, "Certification programmes" for `ASSESSMENT`). A card shows the cover with the course's pill, the title (two lines), the awarding body with its logo, a meta line, and a footer with the price, the member's place and the CPD credits (see below). A section with a single course draws one half-width card at the left. The search narrows the loaded list **as you type** by title, summary, code and awarding body. "My courses" is a toggle: on (blue chip), the grid is only the courses the member holds a place on, headed "My courses", each card's meta line the run the place is on ("Aug 23 - 27, 2027 • Riyadh, KSA"). Pull to refresh. (The catalogue loads in one request, so there is no paging.)
- **`Future<void> showCourseSheet(BuildContext context, Course course)`** — the course over the tab through `showDetailSheet`: title, summary, cover with its pill, the tab strip (Face to Face On site Training | Live Virtual Training), "Select Date" with the "2027 Schedule" link, the 2 × n grid of runs with the "Suggest A Date & Location" tile last, "See More Dates →", the price line (or why enrolment is closed), the big button (ENROL NOW · ADD TO CART · BOOK WITH MY PLAN · JOIN THE WAITLIST · REGISTER INTEREST, which opens the website's enrolment path in the app: the cart, then the enrol sheet; see 11 Dec 2026: enrolling), DOWNLOAD BROCHURE, Course Overview (folded after four lines, "show more"), Key Takeaways (numbered timeline), Awarded By (the awarding body), Course Outline ("view full outline", module accordion), What It Covers, Who Should Attend (chips, two across), Prerequisites, How It Is Taught, the enrolment specialist's block, About the Certificate, What You Get, Related Courses, Frequently Asked, the reviews, and the pinned bar (brochure glyph + the big button's words in Title Case).

## Wiring

```dart
ChangeNotifierProvider<LearningController>.value(
  value: hub.learning, // the controller the hub loaded
  child: LearningScreen(onBack: back, title: 'ICR Courses'),
)
```

The hub (`LearningHubScreen`, see [learning_hub.md](learning_hub.md)) makes the `LearningController` and gives the pushed grid the same one, so what it loaded is not read again. `app.dart`'s own `ChangeNotifierProvider<LearningController>` is no longer read by anything. The grid still reads `LearningController` from `Provider`, and so does the sheet: it reads `LearningController` from `Provider` (for the repository and to keep the list in step) and makes its own `CourseSheetController`. `LearningController.start()` runs on first build.

`LearningRepository` changed (nothing outside this feature implements it): `latestReview` became `reviews(course) → CourseReviews { items, total }`, and `enquire` takes an `EnquiryKind` (+ `company`, `headcount`).

## Endpoints

| Call | Used for |
| --- | --- |
| `GET /learning/courses` | the list (published courses; the payload carries each course's open runs, provider and seat figures). **It has no `search` parameter** (`CourseQueryDto` is `kind`, `level`, `providerId`; a `?search=` is silently dropped and every course comes back), so the search box narrows the loaded list. |
| `GET /learning/courses/:code` | the sheet (runs with their enrolment specialist, modules with topics, outcomes, audience, brochure, `certificateEnabled`, `cpdCredits`, `deliveryMode`) |
| `GET /learning/me/enrollments` | the member's places, with each place's run (`batch`: dates, location): "Enrolled" on rows, the CONFIRMED tile, the button's state, "My courses" |
| `GET /learning/courses/:code/reviews?page=1&limit=20` | the testimonial and the list behind "see all N reviews" (published only, newest first, `meta.total`) |
| `POST /learning/courses/:code/enroll { batchId?, note? }` | the enrol sheet's **Confirm Enrolment** / **Join Waitlist**: a free place, a waitlist place on a full run, or a priced place while the server takes no online payment (requested; the institute or ICR confirms it). `note` is the sheet's "Anything We Should Know? (Optional)", trimmed, and not sent when blank |
| `GET /learning/courses/:code/quote ?batchId=&couponCode=&usePlace=false` | the price of a place (`CourseQuoteDto`: `payable`, list, offer, discount and its source, the plan place, GST, total, `couponError`, `notice`), asked as the sheet opens for a priced place and again whenever the run, the code or the plan place changes; `couponCode` only when one is applied, `usePlace=false` only when the member turned the plan place off (the DTO reads the raw value). An answer to an older question is dropped |
| `POST /learning/courses/:code/checkout { batchId?, couponCode?, usePlace }` | the enrol sheet's **Pay ₹X** / **Confirm My Place** (`CheckoutStart`: `devActivated`, or the gateway's `action` and `fields`, run by `runCheckout`); no `couponCode` when a plan place covers it. The member's places are read again afterwards, whatever the outcome |
| `GET /payments/mode` | whether the enrol sheet shows "Test mode: no real payment will be taken …" (only on `simulated`; read once per repository, `false` on any error; the sheet asks it with its first quote, wherever that quote is asked from: the sheet opening, a run picked after a full one, a withdrawal) |
| `DELETE /learning/courses/:courseId/enroll` | the sheet's **Withdraw** (by course **id**), as on the website: a request, a waitlist place or a confirmed place is taken back and the sheet offers ADD TO CART again; a **paid** place is refused (403) with ICR's own sentence, which the sheet shows under the status line ("Your place is paid for. To withdraw, contact ICR support…"). A completed place cannot be withdrawn, and shows no Withdraw. |
| `POST /learning/courses/:code/enquire { name, email, message, kind?, company?, headcount? }` | "ask the institute", "Suggest A Date & Location" and "take this course as in-house" (a `CORPORATE` lead). Name and email come from `GET /auth/me`. Throttled to 5 a minute; refuses a course with no institute (`This course is run by ICR — use the contact page.`). |
| `GET /notifications/unread-count` | the bell |

**Every place is taken in the app** (since 11 Dec 2026), as the website's enrolment panel takes it (`EnrollPanel.tsx`): the quote, the cart, the enrol sheet with the plan place and the price line by line, a discount code, then the app's own checkout (`runCheckout`, the only way money moves) or a requested place. Nothing is handed to the website. `EnrollmentService` refuses `enroll` on a paid course while payments are configured, which the quote's `payable` avoids; a full run's waitlist stays free. The new calls sit on a second interface, `CourseSales` (`enrol/course_sales.dart`), which `ApiLearningRepository` and `DemoLearningRepository` implement, so `LearningRepository` and every fake of it are unchanged; a source that is not a `CourseSales` asks no quote and requests the place, as the website does while payments are not configured. The "2027 Schedule" caption beside Select Date is a caption: the grid is the schedule.

## Every control, and the test that proves it

Widget tests are in `test/learning_test.dart` (a recording fake repository; browser and mail hand-offs are caught on the `url_launcher` channel and asserted). Live tests are in `test/live/learning_live_test.dart` (`flutter test test/live/learning_live_test.dart`, API up).

| Control | What it does | Proved by |
| --- | --- | --- |
| Back | `onBack` (the hub pops the grid; with no hub, the shell goes Home) | *the Learning tab › Back goes back, the bell opens the notifications page* |
| Bell | opens `/notifications` on the website; the dot is `GET /notifications/unread-count` | same test; live *the bell reads the unread count* |
| Search | narrows the loaded list as you type (title, summary, code, awarding body); the clear button and "Clear search" restore it. The API cannot search | *the search narrows the list as you type…*; controller test *the search matches title, summary, code and awarding body…* (asserts no second API call); live *search: the API ignores a search parameter…* (proves `?search=` returns every course, then narrows the real catalogue) and *the search narrows the grid; the clear button gives it back* (cards on screen) |
| My courses chip | toggles the list to **the website's five shelves** (`/learning/courses`, main of 2 Nov 2026): **Mock Exams**, **Assess Your Knowledge** and **Flash Cards** — what the member opened with a plan place, ICR credits or a purchase, and the decks that came with an open course or took a deck place (`plan.flashCardDecks`) (`opened_learning.dart`, the website's `useOpenedLearning`: `GET /learning/me/paper-unlocks` against the programmes and subjects; a credit-opened item badged "Credits"; a card opens the programme's or subject's page) — then **ICR Courses** and **Partner Courses**, the member's places read afresh from `GET /learning/me/enrollments` as the chip goes on, filed by who runs the course; the empty state offers "Browse courses" | *My courses shows the places the member holds…*, *My courses with no places says so…*, *My courses shows the places the member holds as cards, with their run*; live *My courses shows the member's places as cards…*, *Bharat's seeded place reads CONFIRMED…* and, as Pooja, the place she takes appears under My courses |
| Mock exams · Certificates · Flash cards · Knowledge center | open the Learning Center screens in the app (`MockTestsScreen`, `CertificatesScreen`, `FlashCardsScreen`, `KnowledgeCenterScreen`) over the shell, Learning lit; their Back returns to the grid. They were three website links (Mock tests, Certificates, Resources) until the Learning Center's screens existed; the chips are the hub's doors in a row | *the chips open the Learning Center screens in the app, not the website* (in `test/learning_test.dart`, with stand-in screens) |
| A card | opens the course sheet on that course (either column) | *a card opens the course sheet on that course*, *a card of the second column opens its own course*; live *a card opens the real course sheet* |
| The grid | one card per course in each section, two to a row on the Events frame, equal heights per row, a lone course half width at the left, no overflow on 320 dp or with very long text | *the catalogue grid* group (9 tests: frame numbers, section headings, what a card carries, every footer variant, initials and logo, long title/awarding body, a 320 dp phone, meta wrap and footer alignment); live *the grid has one card per course in each section of the real catalogue, two to a row* (counts per kind from `GET /learning/courses`, columns, the seeded card's contents) |
| Pull to refresh · Try again | re-reads the list | *pulling down reads the courses again*, *a failed load says why and Try again…* |
| The two tabs | filter the runs by delivery mode; each opens on its own first run; a tab with none says so and keeps the Suggest tile | *the two tabs filter the runs by mode…*, *a tab with no runs says so…*; live *the two tabs filter the real runs by mode…* (four face to face, two virtual) |
| A date tile | selects that run (ADD TO CART acts on it) | *a date tile selects its run…*; live same test |
| "2027 Schedule" | opens the course on the website (its full schedule) | same widget test |
| See More Dates | unfolds the runs behind the first three ("Show Fewer Dates" folds them); with nothing behind, it is not drawn (it opened the website's course page, which is this sheet) | *See More Dates unfolds the fourth run*, *with no further run there is no See More Dates…*; live (Singapore is the fourth) |
| Suggest A Date & Location | the enquiry form (a date and location request, sent as "Date and location request: …"); ICR's own course (no institute) opens `/contact?subject=…` | *"Suggest A Date & Location" sends a date and location request…*, *ICR's own course has no institute…*; live *Suggest A Date, ask the institute and in-house reach the institute as leads, read back as staff*, and *ICR's own certification programmes have no institute: the API refuses…* |
| The price line | above the big button for every member while a place can be taken: the sale price, the list price struck with a green **N% Off** chip, "+ GST", and "Offer valid till 12 Dec 2026" when the offer ends (the quote's figures, else the run's price and its offer by the website's `batchOffer` rule: rounded, at most 90 %, running through the end of its last day in India). A place a plan covers: the sale price struck, **₹0**, "included in your plan". Nothing for a free place | `test/learning_enrol_test.dart`: *(2) a run's offer…* (4 tests), *(3) the price on the sheet* (3), *(7) … paid: the price line, the cart and the price line by line…*, *covered by a plan place: BOOK WITH MY PLAN, the price struck…* |
| The big button's words | a place held: its status; enrolment closed: **REGISTER INTEREST**; a full run: **JOIN THE WAITLIST** (or **FULL**, which does nothing, with no waitlist); a plan place covers it: **BOOK WITH MY PLAN**; bought here: **ADD TO CART** (**NOT AVAILABLE IN THE APP**, doing nothing, in an App Store build: `StoreRules.sellsDigitalGoods`); otherwise **ENROL NOW**. A priced place shows its words only once its first quote is back: until then both buttons are faded and a tap sends nothing | *(4) what the button says, and whether it answers* (9 tests); `test/learning_test.dart` *a priced place is a paid place, and a full run joins the waitlist*, *closed a minute ago: REGISTER INTEREST…* |
| ENROL NOW · ADD TO CART · BOOK WITH MY PLAN (and the bar's button) | open **Added to Cart** (`enrol/cart_sheet.dart`): the course's cover with a red **Save N%** badge when there is a saving, the title, the delivery and the start date, the price or **Free** (struck list price, "+ GST", the offer's last day), **Checkout** and **Keep Browsing**, then **Frequently Bought Together** (up to four related courses, each with its rating or "From ₹X"/"Free"; a tap opens that course over this one). Checkout opens the enrol sheet. A place already held only says what it is | *(7) … free: the cart, then the enrol sheet with its note, and the place requested*, *paid: the price line, the cart…*; `test/learning_test.dart` *ENROL NOW on a free course takes the selected run…*, *ICR's own course…*; layout *the cart has no clipped text at 390 / 360 / 320 dp* |
| JOIN THE WAITLIST | opens the enrol sheet straight away (no cart), titled **Join the Waitlist — {title}**, with "This batch is full. We will contact you in order if a seat frees up." and **Join Waitlist**. Under the big button: "This batch is full. Joining the waitlist holds your place in order." | *full: JOIN THE WAITLIST opens the enrol sheet at once* |
| REGISTER INTEREST | with the callout "Enrolment is closed and no batch is open. Register your interest and we will tell you when the next one opens." above it: opens the app's contact screen on the Learning topic with the subject "Register interest: {title} ({code})" (`/contact?topic=LEARNING&subject=…`; the website links to `?topic=CERTIFICATION`, which its contact page files under Learning). Nothing is quoted, bought or requested | *closed: the callout, and REGISTER INTEREST opens the contact page about this course*, *Register Interest names the Learning topic, so the contact form opens on Learning whatever the title says*; `test/learning_test.dart` *a run whose enrolment has closed registers interest, from the body or the bar, and buys nothing* |
| The enrol sheet | `enrol/enrol_sheet.dart`, a white bottom sheet that follows the course sheet's controller: **Enrol — {title}**, any refusal in red at the top (where the member is looking), the website's note (reserved, paid, plan place or full), chips (code, run, start date "23 August 2027", duration, delivery), the plan place, then the price line by line (a place bought here) or the note field (a requested place), **Cancel** and the action. **Confirm Enrolment** posts the place (with the note) and closes; the course sheet then shows "Place requested. … will confirm it." and the place's status. A refusal stays in the sheet, the place put back | *(7) … free…*, *payments off: ENROL NOW on a priced course requests a place, with its note*; `test/learning_test.dart` *a refused place is put back and the API's sentence shown in the enrol sheet*; `test/learning_enrol_sheet_test.dart` *(1)*, *(7)*; layout *the enrol sheet has no clipped text at 390 / 360 / 320 dp* |
| The plan place | with places left, a switch (on) "Use a course place from your {plan} plan" with "2 of 3 ICR course places left this term" (Partner Course on a partner's course); off re-quotes with `usePlace=false` and Pay appears. With none left: "You have used all 3 ICR course places your plan includes this term. They come back when your plan renews on 1 April 2027." | *covered by a plan place: the switch off: asked again without the place, and Pay appears*, *every place used: says so, and when they come back* |
| The price line by line | Course fee; Offer (N% off[, till {date}]) `− ₹X`; the discount by its source ("ICR course place, included in your plan", "Code SAVE10", "Member discount (15%)") `− ₹X`; GST (18%); **You pay**. Under it, unless a plan place covers it: a refused code as an amber warning whose close removes the code, the quote's notice, **Remove Code SAVE10** for a code that took, else **Discount Code** and **Apply** (trimmed, upper case); the test-mode line while payments are simulated | *paid: the price line, the cart and the price line by line, with a code applied and removed*, *the test-mode line shows while payments are simulated, not when live*, *no test-mode line on a live server*; *(5) the quote is asked when what it prices changes* (4 tests) |
| Pay ₹X · Confirm My Place | `POST …/checkout`, the sheet closes, the app's own payment view runs the gateway (`runCheckout`; `devActivated` needs none), the member's places are read again (`GET /learning/me/enrollments`, then the course, and the list is told), and the sheet says how it ended: "Payment received. Your place is confirmed.", "Your place is confirmed, included in your plan.", "The payment did not go through, so you are not enrolled. You can try again.", or the app's own "The payment was not completed. If you paid, your place will be confirmed within a minute.". A refusal ("Could not start the payment." or the API's, such as the 409 when a plan's last place was just used) stays in the enrol sheet and the price is asked again. Both buttons are faded while the quote and any checkout are out; a second tap sends nothing | *Pay posts the checkout and runs the gateway in the app: success / failure / cancelled*, *a refused checkout (409) is said in the enrol sheet, and the price is asked again*, *covered by a plan place: BOOK WITH MY PLAN, the price struck, and Confirm My Place*, *the sentence for each way a payment ends*; `test/learning_test.dart` *ADD TO CART on a paid course pays for the place in the app, never on the website*; `test/learning_enrol_sheet_test.dart` (the Learning Partner page as the app pushes it, the real modal sheet, the API on a fake Dio): *(1) a paid run the server cannot take payment for…* at three sizes from either button, *(2) a payable run…*, *(3) a paid place the server confirms: the places are read again*, *(4) two quick taps send one request*, *(5) a refused checkout is said in the enrol sheet…*, *(6) a refused quote…*, *(7) /enroll refused…* |
| A place already held | the big button is replaced by the place itself, as the website's enrolment panel shows it: a tinted banner with the website's sentence (**pending** — blue, "You are pending on London, UK, Sep 14 - 18, 2027. Vinfraa Institute will confirm your place." on a partner's course, "… The ICR team will confirm your place." on ICR's own; **waitlisted** — amber, "… we will be in touch if a seat frees up."; **confirmed** — green, "You are confirmed on …."; **completed** — "You have completed this course.") and a red **Withdraw** under it. The pinned bar keeps its solid "place requested" / "enrolled" button, **disabled** since 9 Nov 2026 (bug sheet #15: a tap on PLACE REQUESTED answered with nothing it could do; until then it repeated the status in a snackbar) | *a held place reads CONFIRMED on its tile and the status line says so…*; live *holding two places on one course is refused by the API* |
| Withdraw | asks once ("Withdraw your request?" for a request or a waitlist place, "Withdraw your place?" for a confirmed one; "Keep it" sends nothing), then `DELETE …/enroll`; the held state clears at once, the course is read again so the run's seats are right, the date tile loses REQUESTED and ADD TO CART returns so the member can ask again, here or on another date. A paid place is refused and stays held, the API's sentence shown in the sheet | *a request is taken back after one question…*, *"Keep it" sends nothing*, *a confirmed place says it is given up*, *a paid place is refused in the API's own words and stays held*, *a waitlist place is told what happens next…*, *a completed course has nothing to withdraw*, *a place on no run names none*; the repository's *a place is taken back through the withdraw endpoint, by the course id* and *a paid place is refused by the API…* |
| DOWNLOAD BROCHURE · the bar glyph | open **Get the brochure** (`widgets/brochure_sheet.dart`): name, email and phone prefilled from the account (`GET /auth/me`, six seconds at most; a read that fails leaves the fields blank and the buttons live — until 2 Nov 2026 it held the buttons for good), company optional; **View brochure** sends the lead and opens the PDF in the app's own viewer (`DocumentViewerScreen`, the library's; the bytes are read with the session and never saved), **Download instead** sends the lead and hands the file to the phone's browser. The lead is the institute's (`POST /learning/courses/:code/enquire`, name, email, phone, company, a message naming the course and how it was read) or, for a course ICR runs itself (no institute; the API refuses the course enquiry), ICR's contact desk (`POST /contact`, topic OTHER). A refusal is shown in the API's words and nothing opens; the form comes back prefilled with what was sent, and the same details go only once while the sheet is open. The viewer is opened with `secure: false`: a brochure is made to be passed around, so it is not screenshot-locked the way a library document is. A course with no brochure has neither the body's button nor the bar's glyph (the glyph opened a snackbar saying there was none until 11 Dec 2026). (The owner's rule, 30 Oct 2026: no file without a lead, and a View that does not download — the plain link had the phone download the PDF with its own "Open in Notes / Download" popup.) | *DOWNLOAD BROCHURE asks who is reading, prefilled; Download sends the lead…*, *View brochure sends the lead and opens the PDF in the app…*, *the brochure form wants a name, a real email and a phone…*, *a course with no brochure offers none…*, *the pinned bar's brochure glyph is drawn only when it opens something*, and in `test/learning_enrol_sheet_test.dart` *(8) the bar's brochure glyph* |
| show more / show less | unfolds the overview | *the overview folds after four lines…* |
| view full outline · module rows | opens every module / folds one | *"view full outline" opens every module; each module folds on its own* |
| Specialist email line | `mailto:` with the course in the subject: the specialist's own address on the demo, ICR's published `info@icr.org.in` live | *the specialist: the email line mails ICR…*, *on the demo the specialist's own email opens…* |
| Specialist third button | demo: WhatsApp (`wa.me`); live: "ask the institute", the enquiry form | same tests; live enquiry test |
| take this course as in-house | the enquiry form with company and "people to train", sent as a `CORPORATE` lead | *"take this course as in-house" is a corporate enquiry…*; live (the lead is read back as staff: `CORPORATE`, company, headcount 12) |
| Awarded By | only with an awarding body: its logo, the overline **Awarded By** (no heading above it: the website's band has none), the name with **ICR Verified** when ICR verified it, "Delivered through ICR. The credential is awarded by {name}; ICR hosts the delivery and stands behind the verification.", **Visit Institute** (its website, outside the app; only with one) and **View Courses** (its page in the app, `PartnerScreen`, over the sheet; only with a slug; Back returns to the sheet) | `test/learning_course_sections_test.dart` *Accredited By: ICR Verified only when verified…* (no "Accredited By" heading, the overline leads the name), *on the sheet, Visit Institute opens the institute's website outside the app; View Courses its page*; `test/learning_enrol_sheet_test.dart` *(10) View Courses opens the institute's page over the course sheet; Back returns to the sheet* |
| What It Covers | only for a course with no modules and with competencies or known domains: **What It Covers** (**Core Competencies** on a certification), **Modules (N)** open with each competency ticked, **Mapped Competency Domains (N)** folded with a chip per known domain (unknown keys dropped and not counted) | *What It Covers: only without modules; its headings by kind; unknown domains not counted* |
| Prerequisites · How It Is Taught | the prerequisites, each ticked; the course's known formats (`LEARNING_FORMATS`: icon, title, description; unknown keys dropped), hairlines between rows | *Prerequisites and How It Is Taught list what the course says; unknown formats are dropped* |
| What You Get | always: "{duration} of teaching", "N modules of syllabus", "{credits} CPD credits toward your record", "Taught in {language}", "A prospectus to take away", then "A credential awarded by {name}" or "A certificate of completion from ICR" | *(4) What You Get* |
| Related Courses | up to nine other taught courses as the catalogue's cards, scrolled sideways, ranked as the website ranks them (two points a shared domain, one for the same awarding body, ties in catalogue order); a card opens that course in a sheet over this one. Not drawn when there is none | *(1) related courses* (2 tests), *Related Courses: a card opens that course in a sheet of its own, over this one* |
| Frequently Asked | the website's questions the course's data can answer (language, formats with places, certified by whom, how to register, prerequisites, CPD), each a row that opens its answer | *(3) Frequently Asked* (2 tests), *Frequently Asked: a question opens its answer*; the sheet's order: *(7) the sheet* (2 tests) |
| see all N reviews | unfolds the remaining reviews ("show fewer reviews" folds them); with more than the page holds, "Showing the newest N of M." under the toggle, and no link out | *the testimonial is the first review…*, *a course with more reviews than the page says how many are shown, and stays in the app*, *one review has no list to open…*; live *the reviews are the published page…* |

Pure logic (pill rules, certificate paragraph, meta line, tile corner words, the API mapping of courses, places, reviews and enquiries, the controllers) is covered in the *formatting*, *the API source* and *the controllers* groups.

## The catalogue grid

There is no PNG for the catalogue. The user's instruction was to follow the grids they already approved, **Find Mentors** and the **Events agenda**; the card here is a cover-on-top card with pills over the cover, a two-line title and a footer, which is exactly the Events agenda card's anatomy, so it takes **that** grid's frame (the numbers are the Events screen's own: `tool/design/measure.py` on `events-home.jpg` gives a card row 371.8 dp across, which the Events code lays as two cards of 184.5 dp with 3 dp between and 9 / 9.5 dp margins, and its photo is 184.5 × 114 dp, 16:10). Find Mentors' frame (17 dp margins, 6 dp gap, 6 dp corners, 0.5 dp edge) belongs to cards with a tiny cover band and was not used.

| | |
| --- | --- |
| Row | 9 dp in on the left, 9.5 dp on the right, **3 dp between the columns**, 4 dp between rows; each row as tall as its taller card (`IntrinsicHeight`); the footer is pinned to the card's bottom so footers line up across a row |
| Card | 10 dp corners, a 1 dp `#EDEDED` edge, no shadow, white; 184.5 dp wide at 390 dp (149 dp at 320) |
| Cover | 16:10 (184.5 × 114 at 390 dp), clipped by the card's corners; the course's `imageUrl`, cropped 4 % at the foot (the seeded cover carries its own drop shadow there); with no image a navy plate with the course's initials ("CA" for "Certificate in Advanced Leadership Skills") |
| Pill | the sheet's pill text (`coverBadge`), compact: 20 dp tall, Plex 7.4 dp, tinted navy rather than white so it reads over a light cover, 8 dp from the left and 9.5 dp from the top of the cover, ellipsis rather than overflow |
| Title | Work Sans 11.6 dp bold on 15 dp lines (the Events card title), at most two lines, ellipsis |
| Awarding body | Work Sans 9.3 dp; its logo (14 dp, rounded) when the provider has one; "ICR Institute" for ICR's own courses |
| Meta line | Plex 9.1 dp, up to two lines (never cut: "Foundation • Certification programme" wraps at 390 dp); a clock with "5 days · 35 hours • In person" when the API gives a duration or delivery, a ribbon with "Foundation • Certification programme" when it does not, a calendar with the run ("Aug 23 - 27, 2027 • Riyadh, KSA") in My courses |
| Footer | wraps rather than overflows: the price — a mint **Free** pill, or the amount in blue (`₹11,800`) — then the member's place when they hold one (solid green with a tick for **Enrolled**/**Completed**, amber for **Place requested**/**On the waitlist**), then **N CPD** when the course carries credits |

Everything the old rows showed is on the card: cover, title, awarding body, meta line (with its glyph), the price and the place chip. The API has **no compare-at (struck-through) price** — `LearningCourse` carries `priceAmount` and `priceCurrency` only — so nothing is struck through; the card has no slot that would need inventing one.

Extra tests for the hub's use of it: *the title bar says what the hub called the screen*, *a controller that arrives narrowed shows its search in the box, and the grid is narrowed*. Goldens: `learning_list.png` (the demo course alone: one half-width card), `learning_grid.png` (a held course, a paid one with credits and a logo, programmes, one with no cover) and an export-only `learning_grid_320.png`. The old `CourseRow` is gone.

**Re-recorded when the tab became the hub:** `learning_list.png` and `learning_grid.png` differ from before only in the chip row (x 167–390, y 98–123 at 1x: the fourth chip, once "Resources", is now "Flash cards", and a fifth, "Knowledge center", scrolls in beside it). Everything else in them is pixel-identical.

## What the design shows that the API cannot give

| Design | API | Shown instead |
| --- | --- | --- |
| Video thumbnail with a play glyph | `imageUrl` is a still; no course holds a trailer | The cover. The seeded cover is the design's thumbnail without its label, so its baked-in play glyph shows; the app draws none (a play button that plays nothing would be a dead control). |
| "PREMIUM CERTIFICATION" pill | no marketing badge | Derived from the record (`coverBadge`): a certificate-issuing course (`certificateEnabled`) reads "PREMIUM CERTIFICATION" at Advanced, Leadership and Specialist and "CERTIFICATION" below; otherwise "<LEVEL> COURSE" (a certification programme: "<LEVEL> CERTIFICATION"). Drawn frosted over the cover, as the design's. |
| Both delivery tabs | `LearningBatch.mode` per run; the site hides a tab with no runs | Both tabs always, as the design; a tab with no runs says "No … dates are scheduled yet." over the Suggest tile. `ONLINE`/`HYBRID` fold into virtual/face-to-face as the site does. |
| "2024 Schedule" | nothing named; the public list carries only OPEN runs that start in the future | The year of the shown runs (`scheduleLabel`), so the seeded course reads **2027** (the design's 2024 is in the past and the API will not serve it). It is a link to the course on the website. |
| "CONFIRMED" on a run | no "confirmed to go ahead" fact about a run | **The member's own place**: the tile of the run they hold a confirmed (or completed) place on reads CONFIRMED in green; a requested place reads REQUESTED, a waitlist place WAITLISTED; every other run reads Open / Limited (≤ 20 % of the capacity left) / Full from the derived seats. The seed gives Bharat Buyer a CONFIRMED place on Riyadh, so the emulator reads as the design's first tile. |
| "Aug 23 - 27, 2024" | `startsAt`/`endsAt` ISO | `runDates`, in the design's wording. |
| "Suggest A Date & Location" | nothing schedules a cohort on request | An enquiry to the institute (a real lead the institute sees). |
| ADD TO CART | no cart on the API; the website has an "Added To Cart" drawer | The website's enrolment path (11 Dec 2026): the big button reads what the place is (ENROL NOW for a free or requested place, ADD TO CART for one bought here, BOOK WITH MY PLAN, JOIN THE WAITLIST, REGISTER INTEREST) and opens the website's cart drawer as a sheet, then its enrol dialog as a sheet, where the place is requested or paid for in the app's own payment view. A place already held: its status line and **Withdraw**, as the website's panel shows it (see "A place already held"). |
| DOWNLOAD BROCHURE | `brochureUrl` when the institute uploaded one | Drawn only with one, as the website shows its prospectus link only then (owner, 2 Nov 2026: a dimmed button on the 35 production courses without a brochure read as a form that would not open). The pinned bar's glyph follows the same rule since 11 Dec 2026. With one, the lead form comes first (above); the website hands the PDF out behind no form, so this is the app's own rule. |
| Course Overview | `description`, else `summary`; may carry HTML | Tags stripped (`plainText`), folded after four lines. |
| Key Takeaways · Who Should Attend | `learningOutcomes`, `audience` | As drawn. Hidden when empty. |
| Course Outline lessons | `LearningCourseModule.topics` (and `summary`) | Topics as the lessons; a module with neither says "Detail for this module is on its way." |
| Specialist's photo, name, role | the run's `enrolmentSpecialist` (`PublicTrainer`) | From the first run that names one. The whole block is hidden when none does. |
| "contact@icrvinfraa.com" | a trainer's contact is never published | **ICR's own published enquiries address, `info@icr.org.in`** (the website's contact page and terms), in the same slot with the same envelope glyph, opening a `mailto:` with the course in the subject. |
| "let's talk on whatsapp" | no number anywhere (the website only has a share-by-WhatsApp link) | "ask the institute" in the same green outline button: the enquiry form (ICR's own course goes to `/contact`). The demo keeps WhatsApp. |
| "take this course as in-house" | no in-house product | A corporate enquiry (`kind: CORPORATE`, company, number of people) to the institute. |
| About the Certificate: two badges and a four-line paragraph | `provider` (name, logo, verified), `certificateEnabled`, `cpdCredits`, `deliveryMode` | The awarding body's logo as the one badge, and a paragraph worded only from those fields ("This programme is delivered through ICR as face to face and live virtual training and awarded by ICR Institute. Upon successful completion, participants receive a certificate recognizing their achievement.", plus the CPD it logs). The section is hidden for a course that issues no certificate and logs no CPD. |
| Testimonial | `GET …/reviews` (published only) | The latest review in quotes with its author and job title; a person glyph without a photo. More than one: "see all N reviews". None: nothing. |
| Bottom bar "add to cart" | — | The same action as the big button, faded with it while a place is being taken. |

Never invented: seats, ratings, dates, prices and contact details all come from the record or are left out. The one address shown that the record does not hold is ICR's own, taken from the website.

## What the seed gives the live app

`tool/seed/learning-jobs.ts` (the learning half): the course CALS (free, certificate-enabled, Leadership level, with a brochure PDF), its institute "ICR Institute" and specialist Bushra A., two modules, **six runs** (Riyadh, London, Dubai and Singapore face to face; two live virtual), **three reviews** (Charles, Anjali, Rohan) and Bharat Buyer's **CONFIRMED place on the Riyadh run**. `--no-enrol` seeds the course without his place (the sheet then reads "ADD TO CART" as the design does); re-running restores it.

- Pooja Professional is deliberately **not** enrolled: she is the persona the live tests enrol, and a person holds one place per course. (The API lets her move between runs but could not give a CONFIRMED place back: a free place taken through the API is PENDING, only the seed can write CONFIRMED.)
- With Bharat's place held, the sheet shows "You are confirmed on Riyadh, KSA, Aug 23 - 27, 2027." and a Withdraw (the website's panel does the same) in place of the design's "ADD TO CART": the honest state of someone who is already in.
- The API's login limit is 10 a minute per address and enquiries 5 a minute: the live file signs each persona in once, and its enquiry tests skip (with the reason) when the limit is hit. Each full run leaves three leads at the seeded institute (tagged "live test"; the API has no way to delete a lead; `--remove` deletes them with the institute).

## Demo content

`DemoLearningRepository` holds the design's course "Certificate in Advanced Leadership Skills" (code CALS): its summary, the four visible overview lines (plus one continuation paragraph so "show more" has something to show), the three runs (Riyadh Aug 23–27 flagged confirmed, London Sep 14–18 open, Dubai Oct 05–09 limited), the two modules with Module 1's three lessons, the three takeaways, the five audience chips, Bushra A. with the design's email (WhatsApp opens with no recipient), the two certificate badges and paragraph, and Charles Selasie Tuffour's review. It is free, so ADD TO CART enrols in place. Artwork cut from the design into `assets/images/demo/learning/` at the design's pixel scale: `course_cover_clean.png` (360 × 155: the thumbnail **without** its label, so the pill is drawn by the app and the demo golden checks it too), `specialist.png` (60 × 60), `badge_icr.png`, `badge_partner.png`.

## Goldens, measurements and deviations

`test/golden/learning_golden_test.dart` exports to `build/screens/` (all at 2x, with shadows drawn with real blur: `flutter_test` otherwise draws them hard-edged, which hides the pinned bar's, the selected tile's and the title bar's):

- `course_sheet.png` — demo content at the design's frame, taller since 11 Dec 2026 by the website's further sections (390 × 2515 dp; it was 2063.5; re-recorded 12 Dec 2026).
- `course_sheet_live.png` / `course_sheet_live_open.png` — **the sheet as the live API draws it**: built through `ApiLearningRepository` from recorded responses of the local API (`test/fixtures/learning/`: the seeded CALS, its reviews, Bharat's place), with bundled pictures standing in for the network ones. The first has Bharat's CONFIRMED place on Riyadh, the second no place ("ENROL NOW": CALS is free). 390 × 2897 and 390 × 2845 dp since 12 Dec 2026 (both were 2400; the first re-recorded then, the second is export-only). Each height is the sheet's whole content, measured by scrolling it to its end.
- `learning_list.png`, `learning_grid.png`, `learning_grid_320.png` — the tab with the demo course, with a fuller catalogue (every card variant), and at 320 dp (export only).

Compared with the flattened design at 780 px (`python tool/design/compare.py flat780.png build/screens/course_sheet.png`): every band starts within about 1.5 dp (most within 1); the bands' ends differ by up to 2 dp only because the design's face is taller than the width-fitted type. Measured from the design in this pass:

- **Cover pill:** frosted glass, 133 × 25.8 dp, 12.4 dp in from the cover's left edge and 15.2 dp above the bottom of its 160 dp frame, corners 3 dp; white 20 % over a blurred (σ 3) picture with a white 20 % hairline (fitted from the design's pixels over the dark jacket and the table); IBM Plex Sans 700 at 8.6 dp, no tracking (cap height 6.2 dp, about 109 dp of ink), 12.4 dp each side of the words. (It was a dark 23 dp pill in Plex 7.5 dp with 0.8 tracking.)
- **Date tiles:** 174 × 74 dp (were 175 × 75), 10.3 dp across and 8.5 dp down; text rows 11 / 6 / 7.5 dp apart (the corner row sat 3 dp low). Selected: white fill, 2 dp ring `#DCDFE0`, soft shadow below (was a tinted fill with a 1.5 dp edge); others a 1 dp `#E7ECF3` edge. CONFIRMED in `#006C49` bold.
- **Pinned bar:** 50.6 dp tall; the button 123 × 35 dp (was 129 × 39), 8.3 dp from the bar's top and 15.5 dp from the right edge, label Work Sans 700 at 12.1 dp (was 12.5); the brochure glyph centred 223 dp from the left in the ink colour (was grey); the shadow fades over 11 dp (alpha 0.10, blur 16), fitted to the design's rows.
- **Glyphs** are Material Symbols at the design's weight, not Lucide: `calendar_month` (13 dp, w700), `shopping_bag` (18 dp w600; 16 in the bar), `download` (18 dp w700), `keyboard_arrow_down` (18 dp w700 in a 12 dp box so it does not push "show more" taller). A closed module's ring is grey (`#656A75`), blue when open. "See More Dates" arrow 15 dp. The tab strip sits 1 dp lower, the Select Date row 1 dp lower.

Remaining differences: the kit's sheet handle (40 × 4 dp) is where the design has a 50 × 7 dp one; the quote's italic is synthesised (no italic Plex bundled); one certificate badge, not two, and a shorter paragraph on a live course (nothing true to fill the second); the live specialist's email line is ICR's, not the specialist's.

Also found on the way: the pinned bar's fixed 123 dp button overflowed by 3 dp for a longer word ("enrolment closed"), which every certification programme shows; it now keeps 123 × 35 dp for "add to cart" and widens for longer labels (*the pinned bar's button is the design's 123 × 35 dp…*). Certification programmes have no runs, so their sheet reads "ENROLMENT CLOSED" although the API would take a course-level place (`POST …/enroll` without a run): that behaviour predates the grid and is unchanged. (Since 11 Dec 2026 it reads REGISTER INTEREST, as the website's panel does, and opens the contact screen; a recorded course is never closed for want of a run.)

## 7 Nov 2026: no chip row

The row of chips under the search (My courses, Mock exams, Certificates, My attempts, Flash cards, Knowledge center) is gone — owner: "remove this bar, let it be navigation through top 3 categories". The hub's tabs are the way around; the hub still turns My courses on and off through `setMineOnly`.

## 9 Nov 2026 (bug sheet)

* **#15** The course sheet's pinned bar is disabled once a place is held (`enabled: canAct && !enrolled`); the body's place banner and Withdraw stay.
* **#2, #20, #34–#37** were done earlier: the brochure behind a lead form with View (30 Oct), the partner Apply banner only for someone it is for (`offerPartnerApplication`, 6 Nov), mock sets' Free/Paid chips only when both kinds exist, flash-card read-aloud, no chip row inside My courses, Share on a formula (8 Nov).

## 12 Nov 2026: My Courses chips, the cards' share disc and the Credits label

- **Chips under My Courses' search** (owner: "add the chips like Mock Exams, and other so that clicks will show those
  course enrolled"): All, Mock Exams, Knowledge Assessments, Flashcards, ICR Programmes, Partner Programmes
  (`MyCourseChips`, `myCourseGroups` in `learning_screen.dart`). A chip shows that group alone; one with nothing under it
  says so ("No mock exams yet" …) with Show all. The same six always show, whatever the member holds.
- **The share disc on every learning card works** (it had no action anywhere): the phone's share sheet with the card's
  name and its website page (`learning/learning_links.dart`: `LearningLinks.course|group|paper|deck`,
  `shareLearningLink`), and a 36 dp target around the 19 dp disc. A card with nothing to share draws no disc.
- **"Credits" is a small white corner label** (`LearnCard.tag`, `HubText.tag`, 11 dp); the hanging tab in 18 dp type
  stays the "ICR" mark of a certification (`LearnCard.badge`).

## 13 Nov 2026: copy refined to the client's standard

Wording only, to the client's 13 Nov standard (Title Case for the names of things, sentence case with a full stop for
sentences, plain international English, no dash inside a sentence). The My Courses chips, the shelf and section titles
they filter by and the catalogue's headings keep the client's 12 Nov words; the chips and `myCourseGroupNotices` still
match.

State titles are headings (the lead's decision the same day): an empty-state, locked-state or error title is in Title Case with no full stop, and the line under it stays a sentence.

| Where | Old | New |
| --- | --- | --- |
| Load error (title) | Couldn't load courses | Unable to Load Courses |
| A My Courses chip with nothing, while searching | Nothing here matches | No Matches Found |
| Empty-state titles to Title Case: 8 strings | No courses match · No courses yet · No mock exams yet … | No Courses Match · No Courses Yet · No Mock Exams Yet … |
| Empty-state bodies: 7 strings | … show up here. | … will appear here. |
| The Flashcards chip's body | Flashcard decks that come with your plan or your courses show up here. | Flashcard decks included with your plan or your courses will appear here. |
| Buttons to Title Case: 4 strings | Show all · Clear search · Browse courses · Try again | Show All · Clear Search · Browse Courses · Try Again |
| A certification's second section | Related courses from our partners | Related Courses from Our Partners |
| Course sheet, links and buttons to Title Case: 9 strings | show more · view full outline · let's talk on whatsapp · request corporate training · see all 41 reviews … | Show More · View Full Outline · Let's Talk on WhatsApp · Request Corporate Training · See All 41 Reviews … |
| Course sheet, the pinned bar (it lower-cased its words) | enrol now · enrolled · on the waitlist | Enrol Now · Enrolled · On the Waitlist (`titleCase` in `learning_format.dart`) |
| The Suggest tile | Suggest A Date & Location | Suggest a Date & Location |
| A module with no lessons | Detail for this module is on its way. | Details for this module will be available soon. |
| Place banner, waitlisted | You are waitlisted on … — we will be in touch if a seat frees up. | You are waitlisted on …. We will contact you if a seat becomes available. |
| Place banner, pending | You are pending on … — the ICR team will confirm your place. | You are pending on …. The ICR team will confirm your place. |
| Withdraw dialog, titles | Withdraw your place? · Withdraw your request? | Withdraw Your Place? · Withdraw Your Request? |
| Withdraw dialog, a held place | You will give up your place on X. You can ask for one again afterwards, if seats remain. | You will lose your place on X. You can request a place again if seats remain. |
| Withdraw dialog, a request | Your request for X will be taken back. You can ask for a place again afterwards. | Your request for X will be withdrawn. You can request a place again later. |
| Withdraw dialog, the button that keeps it | Keep it | Keep It |
| After a failed payment | The payment didn't go through. Nothing was charged. | The payment failed. No amount was charged. |
| After an unfinished payment | The payment wasn't completed. If you did pay, your place is confirmed within a minute. | The payment was not completed. If you paid, your place will be confirmed within a minute. |
| Brochure form, title and buttons | Get the brochure · View brochure · Download instead | Get the Brochure · View Brochure · Download Instead |
| Brochure form, lead | Tell us who you are and the brochure is yours to read here or keep on your phone. | Enter your details to view the brochure here or save it to your phone. |
| Brochure form, fields | Your name · Phone · Company (optional) | Name · Mobile Number · Company (Optional) |
| Brochure form, what is missing | Your name, please. · Enter the email address the brochure goes to. · Your phone number, so the institute can call you back. | Enter your name. · Enter the email address to send the brochure to. · Enter your mobile number so the institute can call you. |
| Enquiry forms, title and labels | Suggest a date & location · Your question · Where and when · What you need · Your company (optional) · People to train (optional) | Suggest a Date & Location · Your Question · Where and When · What You Need · Company (Optional) · People to Train (Optional) |
| Enquiry forms, help line (3) | … Your name and email go with the message. | … Your name and email are sent with the message. |
| Enquiry forms, what is missing | Say a little more about what you would like to know. · How many people? A whole number from 1. | Add more detail to your message. · Enter the number of people as a whole number, 1 or more. |

Left as they were: the ALL-CAPS labels of the design (ENROL NOW, DOWNLOAD BROCHURE, CONFIRMED, PREMIUM CERTIFICATION), which
are a type treatment, not wording; status words on tiles and pills (Open, Limited, Place requested), in sentence case as
the client's "Not added"; the enquiry prefixes and the brochure request's message, which are sent to the API; the
"About the Certificate" paragraph.

Tests: the widget tests that quote these words were updated with them (`test/learning_test.dart`,
`test/learning_opened_test.dart`, the live files by edit only), and *the pinned bar's words are in Title Case, small
words kept lower-case* was added. The enquiry test now expects "Request Corporate Training" twice once the form is open
(the button and the form's title read the same). Goldens `learning_grid`, `course_sheet`, `course_sheet_live`,
`learning_hub_my_courses` and `partner_courses` were re-recorded for the wording.

## 11 Dec 2026 (B5): ENROL NOW on a paid batch always answers

A tester on dev reported that on Skystar's paid batch (Facility Management Fundamentals, ₹1 a place) ENROL NOW in the
course sheet and Enrol Now in its pinned bar did nothing. Three causes:

- **The sheet's messages were drawn under it.** `showMessage` reached the page's messenger, so the checkout's refusal
  ("Online payment is not available yet. Request a place and the ICR team will confirm it.") was drawn on the Learning
  Partner page under the modal sheet and its scrim. The course sheet now keeps its own messenger
  (`showDetailSheet(ownMessages: true)`, `DetailSheetFrame.ownMessages`: a `ScaffoldMessenger` and a white `Scaffold`
  around the body and the bar), from all three places that open it (`showCourseSheet`, `openCourseByCode`, search). What
  it says floats on the sheet, above the pinned bar, at every size, and leaves the bar free to tap. The handle, the body
  and the bar sit exactly where they did. The other detail sheets (events, jobs, certificates, formulas, mentor
  offerings) keep the page's messenger.
- **The app never asked the quote.** The website asks `GET /learning/courses/:code/quote` (with the batch) first and,
  while a place cannot be paid for online, requests it. The app now does the same (`CourseCheckout.payable`): dev
  answers `payable: false`, so the place is requested (`POST …/enroll`) and the sheet shows "Place requested. Skystar
  will confirm it." with the pending place. Where payment is taken, the checkout runs as before. A refused quote is
  shown and nothing else is sent.
- **After a checkout the sheet showed the old place.** The course was read again against the places the repository
  read when the sheet opened. Now the places are read first (`GET /learning/me/enrollments`), then the course, and the
  list's card is told.

Also:

- One action at a time: on a paid place both buttons are faded from the tap until the reload is done (a free place was taken at once), and a second tap sends nothing. Since P11 the same day: faded while the quote and any checkout are out; a second tap sends nothing.
- A run whose own closing time (`enrollmentClosesAt`, now read from the API) has passed reads ENROLMENT CLOSED and sends
  nothing. The website and the API also close a run that has no closing time once it starts; the app leaves that to
  the API (the public list holds only runs still to come), whose refusal the sheet now shows.
- The bar's brochure glyph is drawn only for a course with a brochure.
- A requested place on a partner's course names the institute that confirms it, as the website's panel does: "You are
  pending on …. Skystar will confirm your place." ICR's own courses keep "The ICR team will confirm your place." and
  "Place requested. ICR will confirm it by email."

Tests: `test/learning_enrol_sheet_test.dart` (new). It builds the app's real structure: the Learning Partner page
pushed by `AppShell.push` in a `ShellPage` over a shell Scaffold, inside `TabletFrame`, opening the real modal sheet on
`ApiLearningRepository`, with the API on a fake Dio, at 411 × 891, 1280 × 800 and 800 × 1280. `test/learning_test.dart`
adds tests for the run's closing time (parsed, and on the sheet's clock), the bar's glyph, a closed run sending nothing,
and the pending sentences with and without an institute. Goldens unchanged.

Open for the owner: the list card shows "Free" for a course priced only on its batches (FMF, ₹1 a place; the website shows the cheapest batch's price); the API's wording when
it refuses the quote to a role ("Insufficient role permissions"); whether the other detail sheets should keep their own
messages too; and what to say after a ₹0 place a plan covers (today "Payment received. …").

## 11 Dec 2026 (P11): enrolling, and the course page's sections

The website's enrolment panel and the course page's further sections, in the app (flow parity LEARN-4 and LEARN-12;
website `components/learning/EnrollPanel.tsx`, `course/AddedToCartDrawer.tsx`, `CertificationDetail.tsx`,
`course/CourseSections.tsx`, `course/CourseIntro.tsx`, `course/CourseFooterBands.tsx`, words from
`messages/en/learnCourse.json`). Until now one button took a free place at once and paid for a paid one at once, with no
price, code or plan place anywhere on the sheet.

**Enrolling.**

- The quote (`GET …/quote` with the selected run) is asked as the sheet opens for a priced place, and again on another
  run or tab, a code applied or removed, the plan place switched, a withdrawal and a refused checkout. The previous
  answer stays on screen meanwhile, and a late answer to an older question is dropped. The course is drawn at once;
  its buttons are faded until the first answer says what they do, so the button never says ENROL NOW and then turns
  into ADD TO CART under the member's thumb. It is asked once on opening, never again by the tap (B5's "asked first"
  test expects one). A refused quote is the exception: the tap asks once more and, refused again, says the API's
  sentence on the sheet and sends nothing (B5's test (6), now two quotes).
- The price line, the button's words, the cart, the enrol sheet, the plan place, the price line by line, the code, the
  test-mode line and the payment's sentences are in the Controls table above.
- After any payment the member's places are read afresh: `ApiLearningRepository.checkout` forgets its cached places,
  and the controller reads `GET /learning/me/enrollments` before the course.
- `course_checkout.dart` is gone: `CourseSales.checkout` and `enrol/enrol_flow.dart` replace its seam and
  `buyCoursePlace`. New: `enrol/course_sales.dart` (`CourseSales`, `CourseQuote`, `CoursePlaceAllowance`),
  `enrol/course_offer.dart` (`runOffer`, `offerPaisa`, `ShownPrice`, the India day, `offerEndDay`, `longDay`),
  `enrol/enrol_flow.dart`, `enrol/cart_sheet.dart`, `enrol/enrol_sheet.dart`, `enrol/price_breakdown.dart`, and
  `courseRupees` in `learning_format.dart`.
- The model now reads a course's `access`, `delivery` (RECORDED), `domains`, `formats`, `competencies`, `rating` and
  `enrollmentClosesAt`, and a run's `discountPercent`, `discountEndsOn`, `enrollmentClosesAt` and raw `mode`. Every
  new field is optional, so every existing `Course(...)` still builds.

**The sections**, in the website's order in one column: Overview, Key Takeaways, **Awarded By**, Course Outline,
**What It Covers**, Who Should Attend, **Prerequisites**, **How It Is Taught**, the specialist's block, About the
Certificate, **What You Get**, **Related Courses**, **Frequently Asked**, Testimonials. Each is drawn only when it has
something to say, except What You Get and Frequently Asked, which always have. Tables and rules:
`course_framework.dart` (the website's formats and competency domains by key, every Material Symbols name as the brief
gave it, and `deliveryModeText`), `related_courses.dart` (`rankRelatedCourses`, `fromPrice`), `course_faq.dart`
(`courseFaqs`, `whatYouGet`); the widgets are in `widgets/course_more_sections.dart`. A delivery mode is now worded
("Virtual — live online") wherever the sheet prints one, the no-runs line, About the Certificate's sentence ("as
virtual — live online") and a course card's meta line (the catalogue and Related Courses) included (the no-runs line's
"Dates on enquiry" is left for the recorded-course pass).

**The owner's choices, built with the recommended answer** (each is one constant):

1. The website's "Book with your plan" reads **Book with My Plan** (BOOK WITH MY PLAN on the sheet); sentences keep
   "your" ("included in your plan").
2. The cart's two buttons are the app's own, a filled **Checkout** and a hairline **Keep Browsing**, rather than the
   website's red and black; the website's red Save badge on the picture is kept.
3. The sheet's big button stays upper case (ENROL NOW, ADD TO CART); the pinned bar shows the same words in Title Case.
4. Related Courses are the catalogue's own course cards (the whole card opens the course), not the website's tiles
   with a "View course" button.

**Where the app differs from the website, and why:**

- A run with no closing time of its own is not closed at its start (B5, the owner's call kept); the website closes it
  then. The public list holds only runs still to come, and the API's refusal is shown if one has begun.
- The plan place row is tinted while it is on and plain while it is off, with no ring round it (the owner's "hairlines,
  not boxes"); the website rings it.
- Register Interest opens the app's contact screen on Learning with the course in the subject; the website's link
  carries `topic=CERTIFICATION` (its contact page files it under Learning) and a `certification` code nothing reads,
  and fills in no message.
- The payment given up in the payment view keeps the app's own sentence; the website has no such leg.

Tests: `test/learning_enrol_test.dart` (new: the quote, the offer, the price, the button's words, when the quote is
asked, the API source, and the whole path on the sheet), `test/learning_course_sections_test.dart` (new: ranking, From
price, Frequently Asked, What You Get, delivery words, each section and their order), `test/learning_enrol_fakes.dart`
(a `SellingFake` that is both a `LearningRepository` and a `CourseSales`), `test/learning_enrol_sheet_test.dart` (B5's
cases now reach the place through the cart and the enrol sheet, with every B5 guarantee still asserted, and (10) View
Courses and Back), `test/learning_test.dart` (the cases whose words or path moved) and `test/learning_layout_test.dart`
(the cart and the enrol sheet at 390, 360 and 320 dp, and the course sheet at 320 too). The goldens `course_sheet.png`
and `course_sheet_live.png` are taller, re-recorded on 12 Dec 2026.

**12 Dec 2026 (P11, after review).** Register Interest names the Learning topic (`/contact?topic=LEARNING&subject=…`),
as the website's link opens its contact form on Learning; until the app's `/contact` route reads `topic` (the lead's
file) the form still guesses from the subject. A delivery key ("VIRTUAL", "IN_PERSON") is worded in About the
Certificate and on a course card's meta line too. The payments mode is asked with the sheet's first quote, so a sheet
that opened on a full or held run still shows the test-mode line once a payable run is picked. Awarded By lost the
"Accredited By" heading the website does not have. The two course-sheet goldens were re-recorded.
