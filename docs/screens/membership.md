# Membership (the plans)

The website's plans pages — `/pricing/<audience>`, `/career/plans`, `/membership`, `/membership/history` — as one screen in the app, so a "See plans" in Learning, a mentor profile, an application or a requirement, and a membership notification, never leave the app. Code: `lib/features/membership/`. Tests: `test/membership_test.dart` (models, controller, every control of the screen over a fake repository).

**No design exists for this screen.** It is drawn in the language of the designed ones (Work Sans titles, IBM Plex Sans body, the `TitleBar` with back arrow and bell, 12 dp cards with a hairline edge, the pill chips), like the notifications screen.

## What is built

- **`MembershipScreen({audience, onBack, repository, controller})`** — title bar "Membership" (back, bell with the app-wide unread dot), a row of chips for the ladders **the member has**, in the website's order (Professional, Mentor, Market Place, Job Portal, Learning, Partner Institution — `MembershipAudience`, the app's copy of `MEMBERSHIP_AUDIENCE_META`: label, slug, tagline, description), the ladder's tagline and line, then:
  - **Which ladders get a chip** is the website's own rule for its `/membership` tabs, not the whole list: a ladder the member **holds a plan on**, or **may buy on and that has a plan on sale** (`MembershipRepository.audiences()`, from `GET /subscriptions/me/all` and the all-audiences catalogue). So a professional sees Professional (and Mentor once Mentor plans are on sale), a company admin adds Market Place and Job Portal, a partner institute's admin sees Partner Institution; **Learning has no chip** because Learning plans are not sold any more (owner's call, 28 Oct 2026: "this membership is not there in the server and the local"), unless a member still holds one. A link that opens a ladder with nothing on sale that is not the member's (an old `/pricing/learning`) moves to their first ladder; a ladder with plans on sale that a link names stays on show. If the member's ladders cannot be read, only the ladder the screen opened on is shown.
  - **Your plan** (`membership-your-plan`): the plan held or "Free", when it ends ("Ends 11 Mar 2027"; "Renews" only once auto-renew exists), a paid next term, a change scheduled for the renewal, a retired plan, a price that changed since it was bought; **Renew for ₹…** (today's price, from the API's `renewal` quote) and **Plan history & receipts**.
  - A **card per plan** on sale (`plan-<id>`): name, "YOURS" on the one held (the free rung when nothing is), the price as the website words it — the annual term's price with "/year + GST", a struck-through compare-at price, "From ₹…" on a plan sold by conversation, "Custom pricing" with no price at all, "Price valid till" / "Available until" when staff set an end — the description, then **what the plan includes**, every line from the plan's own `benefits` (`PlanBenefitValueDto`: only `shown` ones; service terms such as an account manager listed apart under SERVICE TERMS with a handshake glyph). Nothing on a card is typed into the app.
  - The card's button (`plan-choose-<id>`): **Choose <plan>** (starts the checkout), **Current plan** / **Free** (quiet, disabled), **Talk to us** on a plan sold by conversation (the button reads Contact Us; the app's contact form, topic Something Else, subject "<Ladder> <Plan> plan" — the website's `talkToUsHref`, whose `?topic=MEMBERSHIP` the website has filed under Something Else since 9 Nov 2026, when the API began to take only `CONTACT_TOPICS`; the app sent MEMBERSHIP until 11 Dec, which the API refused, B6). A member who cannot buy on a ladder (no company, not an approved mentor…) reads the API's `reason` in a notice and gets no buttons.
  - States: loading boxes, "Couldn't load the plans" with Try again, "No plans on sale yet".
- **Choosing a plan** (`MembershipController.choose` → `POST /subscriptions/checkout { priceId }`):
  - `devActivated` (test mode, ₹0): "You're on <plan>." and the plan is marked at once (`/subscriptions/me` is read again).
  - a gateway form (`action` + `fields`): the app has no gateway leg, so the payment **continues on the website's plans page** for that ladder (`openUrl(…, inApp: false)`, never the app's own screen for it) and the notice says so. See the API gap below.
  - a refusal (a term already paid for, a plan that must wait for the renewal, 503 with no PayU on the server): the API's sentence, in the notice, the card unchanged.
- **`MembershipHistoryScreen({audience, repository})`** (`/membership/history?audience=`): the member's terms newest first — plan, "Running" or why it stopped (Renewed, Changed plan, Cancelled, Ended), the dates, the amount ("Complimentary", "Free", or ₹). Receipts are not fetched (the website prints them).
- **Not built, on purpose:** switching at renewal (`schedule-change`), stopping reminders (`cancel`/`resume`), auto-renew, coupons and custom offers (`/pricing/offer/<code>`), receipts. The API refuses the cases that need them with a sentence the screen shows.

## Where it opens from

Every hand-off to the website goes through `openUrl` (`core/util/links.dart`) or a feature's `openUri` (jobs, marketplace, requirements), and each asks `SiteRoutes.resolver` first — set once in `lib/app.dart` to `inAppSiteRoute` (`lib/app_screens.dart`). So:

| Website page | Opens |
| --- | --- |
| `/pricing`, `/pricing/<slug>`, `/career/plans`, `/membership` | `MembershipScreen` on that ladder (`MembershipAudience.fromSitePath`) |
| `/membership/history?audience=` | `MembershipHistoryScreen` |
| `/notifications` | the app's notifications |
| `/chapters`, `/councils`, `/events`, `/documents`, `/profile`, `/career/saved`, … | the screen the Discover doors and the profile menu already had (`inAppScreens`) |
| anything else | the browser, as before |

Nothing at the call sites changed: the Learning locks (`plansLink()` in `learning_assess`/`learning_study`, the exam brief's "See the … plan"), the mentor profile's "See Plans", the application timeline's and quota's "See plans" (`JobLinks.openSite('/career/plans')`), a requirement's "See plans" (`/pricing/supplier`) all reach the screen through the resolver. The notification router registers `membership.plans` and `membership.history` openers too (`?audience=`, or the slug). Tests leave the resolver unset, so a screen's own test still sees the website URL it asks for.

## Endpoints

| Call | Used for |
| --- | --- |
| `GET /subscriptions/catalogue` (no audience) | which ladders have a plan on sale, for the chips. Public. |
| `GET /subscriptions/catalogue?audience=` | the cards (`MembershipPlanDto`: prices, `benefits`, `contactSales`, `availableUntil`). Public. |
| `GET /subscriptions/me?audience=` | Your plan: the subscription held, `tier`, `renewal`, `nextTerm`, `scheduledChange`, `planRetired` |
| `GET /subscriptions/me/all` | `canBuy` and `reason` for the ladder (a failed read leaves "may buy": the checkout's own refusal then says why); also whether the member holds a plan on each ladder, for the chips |
| `GET /subscriptions/me/history?audience=` | the history screen (`MembershipHistoryDto.terms`) |
| `POST /subscriptions/checkout { priceId }` | Choose and Renew (`MembershipCheckoutDto`: `devActivated`, or `action` + `fields`) |

`FEED_SOURCE=demo` uses `DemoMembershipRepository`: four plans a ladder, Silver held on Professional, every checkout activated on the spot.

## API gap (for the lead)

`POST /subscriptions/checkout` answers a PayU **form** (`action`, `fields`) meant for a browser to POST. A phone cannot be handed a POST from a URL, so a gateway checkout started in the app is finished on the website's plans page. A `GET /subscriptions/pay/:subscriptionId` that renders and auto-submits that form (or a hosted-page URL from PayU) would let the app open the phone's browser straight at the gateway and return through `in.org.icr://`. Written up in `docs/backend-requests/membership.md`.

## 13 Nov 2026: copy refined to the client's standard

The client's marked-up manual (13 Nov 2026) asks for crisp, international wording: Title Case for buttons, headings,
labels and chips, plain sentences, "Unable to load" for "Couldn't load", "Select" for "Choose", and "Marketplace",
never "Supplier Mart". Wording only.

The lead's rulings of the same day are applied too: an empty-state, locked-state or error *title* is a heading (Title Case, no full stop) and the line under it a sentence; the retry button reads "Try Again".

| Where | Was | Now |
|---|---|---|
| Buttons, headings and chips to Title Case (18 strings) | Current plan · Custom pricing · Not renewing · Plan history & receipts · Plan history · Changed plan · Pay for your plan · What my plans include · See plans · Winning work · Your listing · Your team · Courses and learners · Member prices · Learning: access · Learning: discounts · Service terms | Current Plan · Custom Pricing · Not Renewing · Plan History & Receipts · Plan History · Changed Plan · Pay for Your Plan · What My Plans Include · See Plans · Winning Work · Your Listing · Your Team · Courses and Learners · Member Prices · Learning: Access · Learning: Discounts · Service Terms |
| A plan's button | Choose Gold | Select Gold |
| A priced-per-customer plan's button (it opens the contact form) | Talk to us | Contact Us |
| Empty and error titles (the lead's ruling) | Couldn't load the plans · Couldn't load the history · No plans on sale yet · No plan here · No terms yet | Unable to Load the Plans · Unable to Load the History · No Plans on Sale Yet · No Plan Here · No Terms Yet |
| Retry | Try again | Try Again |
| A failed read of What My Plans Include (a sentence, not a title) | Couldn't read your plans. | Unable to load your plans. |
| A plan no longer sold | Gold is no longer sold: choose another plan below before this term ends. | Gold is no longer sold. Select another plan below before this term ends. |
| Checkout started with no gateway | The checkout for Gold was started; ICR will confirm it. | Checkout for Gold has started. ICR will confirm it. |
| The Market Place ladder's description | For manufacturers, service providers, consultants and technology companies on Supplier Mart. | For manufacturers, service providers, consultants and technology companies on the Marketplace. |

Left as they were: the ladders' names and taglines ("Market Place", "Job Portal", "Learn. Connect. Grow."), which are
the website's; plan and benefit names and values, which come from the API; "Free", "Running", "Complimentary",
"Renewed", "Cancelled", "Ended"; "Renew for ₹…".
