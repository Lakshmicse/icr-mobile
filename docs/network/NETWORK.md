# My Network in the app

Owner, 15 Dec 2026: "implement the My network in the mobile", placed "as Same LinkedIn": a bottom-bar tab in the
middle. Look and behaviour from LinkedIn Android's My Network, data and functions from the portal's `/network` API
and the website's `/network`. Lead's decisions L1-L4: `E:/ICR/session-work/2026-12-15/network/LEAD-DECISIONS.md`;
the API: `research/api_contract.md` there.

## Status

Built 15-17 Dec 2026 in the isolated copy `E:/ICR/session-work/2026-12-15/network/tree` (baseline commit `02837ba`, a
copy of `E:/ICR/icr-mobile`) by eight agents: data and look (the foundation), then landing, invitations, lists,
follow, shell and wiring, and put together by the integration pass on 17 Dec 2026 (the whole suite, the goldens,
the privacy check, this file), then corrected after a review on 18 Dec 2026 (see "Review fixes" under How to test)
and checked once more as a whole (the final check, 18 Dec 2026, under How to test).
Not built into an APK (the owner builds only when asked). The files changed are listed in
`E:/ICR/session-work/2026-12-15/network/CHANGED-FILES.txt`.

**Merged with Codex's bar icons and two fixes on 18 Dec 2026**, in a mix prepared in
`E:/ICR/session-work/2026-12-18/merge/tree` and copied into `E:/ICR/icr-mobile` that day at 14:18:56
(`E:/ICR/session-work/2026-12-18/merge/APPLY.md`). Codex built a My Network of its own into `E:/ICR/icr-mobile` on
16-17 Dec. The mix is this one with three things of Codex's: the bar's painted glyphs, which the owner asked Codex for
on 17 Dec, drawn in this bar's LinkedIn inks with one constant for Codex's ICR blue (Kit, The bottom-bar tab); an
accepted row on the landing that leaves when that connection is removed elsewhere (BH-B1); and the Invitation manager
reading on, up to five more pages, to a notified invitation the pages read do not hold. Codex's screens and its test
record (`docs/network/TESTING.md`) are not taken; How to test and Tests below cover the mix.

**Then held to the owner's rule, 18 Dec 2026**: "If the codex code is upto claudes level doesnt break means its okay
to merge if any problem rewrite using the claude itself." A read-only audit weighed all 45 places where Codex's My
Network and bar differ from this one (`E:/ICR/session-work/2026-12-18/merge/OWNER-RULE.md`). Ten small changes were
made in the app after it, each with a test that failed first (How to test, The owner's rule): Discover lit while its
sheet is open; the bar's red count clear of the second person; the invite sheet's buttons wrapping on a narrow phone;
a new session forgetting the last one's invitations; a member page dropping the degree when the connection is removed
elsewhere; Ignore and Accept on a search row; no notice after withdrawing from a card; room for Saathi at the
landing's foot; the demo keeping an accepted person's name; and the Invitation manager's gear back.

## What was built

| Part | Where | What the member gets |
|---|---|---|
| The tab | `lib/features/shell/` (`AppTab.network`, `NavIcon(NavGlyph.network)`, `NavBadge`, `AppShell(network:, networkBadge:)`) | The bar is six tabs, Home · Learning · Mentorship · **My Network** · Jobs · Discover (owner, 15 Dec 13:31: My Network in Marketplace's place; the Mart still opens from links, search, Home's rails and the drawer with no bar item lit). Two people, from the painted family of six glyphs Codex drew on 17 Dec (taken by the merge of 18 Dec 2026), a line until the tab is open, then filled; the bar in LinkedIn's greys, one constant away from Codex's ICR blue; a red count of the invitations waiting ("99+" above 99), read aloud as "My Network, 3 new invitations". The tab keeps its state while another shows and is restored by name. |
| The landing | `lib/features/network/my_network/landing/` (`MyNetworkScreen`, `mn_landing_parts.dart`) | Home's top bar (it slides away going down and comes back going up, with no shadow under the status bar, as on n12-n17); "Manage my network"; "Invites received (N)" and the first three invitations with Ignore and Accept (an accepted one stays: "You and <name> are now connected", Message); People you may know in the website's sections of LinkedIn's two-column cards, each section running on through its cohort as its foot comes near, then "Suggestions for you" to the API's 50 pages. Connect sends at once and turns Pending; Pending asks the 21-day question before withdrawing; the X takes the card away at once. Pull to refresh; grey cards while page 1 is read; "No one to suggest yet"; the failure with Try again for the page and for a next page. |
| Invitation manager | P08's `lib/features/network/connections/manage_invitations_screen.dart`, `invitations_controller.dart`, `widgets/invitation_row.dart`, re-dressed | "Invitation manager" with the gear at the bar's end ("Notification settings", the notifications' Preferences; back since 18 Dec 2026), Received · Sent (no Focused or People chip); rows with the 72 dp photo, name, headline, the shared connections or when it came, the note, LinkedIn's circled Ignore and Accept; an accepted row stays with Message; Sent rows "Sent 3d ago" with Withdraw (asked first, the 21-day sentence); LinkedIn's empty states ("No new invitations", "No sent invitations"); under an ended Received list, "Suggestions for you" (up to 20 from page 1, each with its reason in words, Connect with no note); `?focus=` scrolls to the invitation, tints it (#F2F7FD) and reads its notice; 20 a page. |
| Connections | `lib/features/network/my_network/connections/` (`MyConnectionsScreen`, `MnConnectionsController`) | "Connections", "<N> connections" with LinkedIn's search and sort (Recently added, First name, Last name); rows with "Connected 2 weeks ago", a Message pill and ⋮ → Remove connection (the website's question; the row leaves once the API agrees); 20 a page as it scrolls; an empty state with a "People you may know" button. |
| Following & followers | `lib/features/network/my_network/follow/` (`MyFollowScreen`, `MyFollowController`) | "<first name>'s Network" with the tabs Following (people followed outside one's connections) and Followers; LinkedIn's Following and Follow pills (follow at once, unfollow asked first: "Unfollow <name>?"); the count line moves with each change; empty states ("You are not following anyone outside your connections.", "Nobody follows you yet."). |
| Manage my network | `lib/features/network/my_network/manage/` (`ManageMyNetworkScreen`, `mn_place_glyphs.dart`) | LinkedIn's row list (n18's model, hairlines rather than boxes): Connections, Following & followers, Invites sent (opening the Invitation manager on Sent), Groups, Events, Chapters, Councils, each with the summary's figure and opening the app's page; a row the API sends no figure for is left out; no count tiles. |
| Wiring | `lib/app.dart`, `lib/app_network.dart`, `lib/app_notifications.dart`, `lib/app_screens.dart`, `lib/app_search.dart`, `lib/features/search/`, `lib/features/notifications/notification_target.dart`, `lib/features/profile/profile_drawer*.dart`, `lib/features/timeline/timeline_controller.dart`, `lib/features/timeline/modules/people_module.dart`, `lib/features/account/members/member_profile_controller.dart` | One `MyNetworkController` per session (badge read at sign-in; the badge and the invitations waiting read again on resume and when the tab opens, at most once a minute, and whenever the bell's count moves, up or down); every `/network` link and notice opens the tab or its pages (D12, D13); the app's search lists People from `GET /network/people` with the degree, the shared connections and a Connect, Pending or Message pill, or Ignore and Accept circles for someone who invited the reader (since 18 Dec 2026); the drawer's "N Connections" is the real count and opens Connections; Home's "Show all" switches to the tab; Home, member pages and search follow changes made elsewhere through `NetworkEvents`; the follow-only package and the flat People you may know page are gone. |

## How to test

From the tree, with Flutter 3.41.4 (`--no-pub`: the packages are already fetched):

```
flutter test --no-pub --exclude-tags live                         # everything but the live tests
flutter test --no-pub test/<file>.dart                            # one file
flutter test --no-pub --update-goldens test/golden/<file>.dart    # re-record a golden, only after looking at the render
flutter test --no-pub --tags live                                 # the live tests: the local API up, its seeds in
flutter analyze --no-pub
dart format -l 120 <files>
```

My Network's tests, with the counts of the final check's whole-suite run (18 Dec 2026, every one passing); where the
merge, the owner's rule pass or the review's fixes of 18 Dec 2026 changed a file, its count since:

| File | Tests | What it holds |
|---|---|---|
| `test/my_network_data_test.dart` | 19 | the models read from the captured answers (`test/fixtures/network/`, 24 files from the seeded local API), the API repository's requests and the events it sends, the demo |
| `test/my_network_controller_test.dart` | 37 | the section rule, paging and its stops, dedupe, Connect, Pending, withdraw, the X, Accept and Ignore, the badge and the invitations read together, what other screens change, an accepted row leaving when that connection is removed elsewhere (BH-B1, the merge), a new session and a stop forgetting the last session's invitations (the owner's rule) |
| `test/mn_kit_test.dart` | 24 | the kit (see Kit → Tests and goldens) |
| `test/shell_six_tabs_test.dart` | 6 | the six tabs, Marketplace through `goToTab` with no bar item lit, the tab restored by name after Android ended the app |
| `test/bottom_nav_spacing_test.dart` | 21 | the bar: spacing at several widths, each tab's painted glyph in the ink's colours (one coat, one centre line at 320 dp), the ink switch's two sides, the badge and its sentence, text scale 1.15 and 1.3, a very large font (the merge); at 320 dp, at text 1.0 and 1.3, "99+" clear of the second head, the open tab's line and the briefcase, and drawn whole where it reaches past its slot (the owner's rule) |
| `test/my_network_landing_test.dart` | 26 | the landing: the page, the invitations, a card, the sections running on in place (and only near the screen, the view kept still), the first page; a card's withdraw saying nothing, or the API's sentence when refused, and the last card clear of Saathi's launcher (the owner's rule) |
| `test/connections_invitations_test.dart` | 41 | the Invitation manager: the frame and its gear (the owner's rule), Received, a notified invitation on a later page (the merge), Suggestions for you under Received, Sent, the controller; the title whole and clear of the gear at 320 and 360 dp with text up to 1.3 (four, the review) |
| `test/invitations_focus_paging_test.dart` | 2 | the Invitation manager reading on to a notified invitation: five more pages at most, then nothing; a next page that fails is read once (the merge) |
| `test/connections_profile_test.dart` | 32 | the member page: the degree, connections, Connect, an answer given in the Invitation manager or on My Network; the invite sheet on a 320 dp phone with text at 150 %, and a connection removed elsewhere leaving no degree (the owner's rule); one removed here leaving no degree when the read after it fails (the review) |
| `test/connections_models_test.dart` | 10 | reading the API, the words |
| `test/my_connections_test.dart` | 24 | Connections: the controller on the API and on the demo, the page, "Connected … ago", the demo keeping the name of someone who just connected (the owner's rule) |
| `test/manage_my_network_test.dart` | 8 | Manage my network: the rows and figures, a figure left out, the spinner and the failure, each row's page |
| `test/my_follow_test.dart` | 20 | Following & followers: the controller, the words, the page |
| `test/my_network_wiring_test.dart` | 20 | the website's links, network notices, the badge read again (the bell's count moving after its first answer), the menu, the app search (Ignore and Accept on a row of someone who invited the reader, and the two circles on a 320 dp phone with text at 1.3: the owner's rule), Home, the member page |
| `test/notifications_test.dart` | 30 | the bell and its counts, `UnreadCounts.hasRead` (the counts' first answer) among them |
| `test/profile_drawer_test.dart` | 41 | the drawer, its "N Connections" link among them, and the session read again each time the menu opens (the app's, for the owner's report of 15 Dec; kept by the merge) |
| `test/search_sources_test.dart`, `test/search_groups_test.dart` | 16, 11 | the app search's sources, People from `GET /network/people` among them |
| `test/timeline_modules_test.dart` | 14 | Home's People you may know, Groups you may like and the rails |

Goldens, at 1080 px wide like the captures (`flutter test --no-pub test/golden/<file>.dart`):

| File | Tests | Images in `test/golden/goldens/` |
|---|---|---|
| `mn_kit_golden_test.dart` | 5 | `mn_kit_cards`, `mn_kit_rows`, `mn_kit_pills_places`, `mn_kit_empty`, `mn_bar_badge` |
| `my_network_landing_golden_test.dart` | 5 | `my_network_landing_busy`, `_scrolled`, `_newcomer`, `_next_page`, `_error` |
| `invitation_manager_golden_test.dart` | 4 | `invitation_manager_received`, `_received_empty`, `_sent`, `_sent_empty` |
| `my_network_lists_golden_test.dart` | 7 | `my_network_connections`, `_short`, `_more`, `_search`, `_sort`, `_remove`, `_empty`, and `my_network_manage` |
| `my_follow_golden_test.dart` | 5 | `my_follow_following`, `_followers`, `_empty`, `_unfollow_dialog`, `_failed` |
| `connections_golden_test.dart` | 3 | `connections_invitations` (re-dressed), `connections_member_head`, `connections_member_experience` |
| `screens_golden_test.dart` | 1 of its tests | `bottom_nav` (the six tabs) |
| `bottom_nav_golden_test.dart` | 1 | `bottom_nav_states` (Codex's, kept by the merge: every tab open in turn) |

The merge's glyphs change every image that draws the bar: the 20 that `docs/screens/bottom_nav.md` lists,
`mn_bar_badge`, `bottom_nav` and `bottom_nav_states` among them. The merge re-recorded all 20 in its last step (18 Dec
2026), each after a look at its diff: in every one only the bar changed, and nothing above it.

`timeline_people_list.png` left with its screen. The live tests this work changed (`test/live/account_live_test.dart`,
`profile_menu_live_test.dart`, `role_buyer_account.dart`, `role_staff_live_test.dart`, `search_live_test.dart`) were
not run in the integration pass nor in the final check: they sign in and some of them write, which those passes may
not do. Nor did the merge of 18 Dec 2026 run them. It kept Codex's read-only `test/live/my_network_live_test.dart`:
signed out, the summary is refused; as a buyer and as a professional, the summary agrees with both invitation lists,
every connections sort, following and followers, and people search, suggestions and a cohort answer. By Codex's
record it passed against the local API on 16 Dec 2026. Run it with the local API up and its seeds in:
`flutter test --no-pub --tags live test/live/my_network_live_test.dart`.

### The integration run (17 Dec 2026)

- `flutter analyze --no-pub`: 30 issues, no error, all of them there at the baseline (18 in files nobody touched, 12
  in `test/live/role_staff_live_test.dart`: the baseline's prints and its unused `operator`).
- `dart format -l 120` on the 74 Dart files changed or added: nothing to change.
- The whole suite once (`flutter test --no-pub --exclude-tags live`, 21 minutes): 8,307 tests, 8,283 passed, 24
  failed.
  - 17 were goldens of other screens drawn with the old bar under them (Marketplace where My Network now is),
    re-recorded on purpose after looking at each difference (only the bottom 46 px): `home_demo`,
    `discover_sheet` (re-recorded only so this copy's suite passes: D21 lets this copy redraw it because the bar
    under the sheet changed, but under L1 the image is never merged; at merge-back keep the Discover session's
    `discover_sheet.png` (irc-portal-c6, eight doors) and re-record it once both the six-tab bar and the new sheet
    are in), `find_mentors_filtered`,
    `learning_assess_levels_bundle_both`, `_levels_capital`, `_levels_plan`, `_levels_priced`,
    `_mock_bundle_credits`, `_mock_sets`, `_mock_sets_design`, `_programme_design`, `study_card_back`,
    `study_card_front`, `study_card_front_plain`, `study_deck_course_lock`, `study_locked`, `study_summary`. The four
    files run again without the flag: 43 passed.
  - 7 fail at the baseline too, from files and code this work did not change: six goldens of
    `test/golden/group_page_golden_test.dart` (`group_manager`, `group_member`, `group_member_feed`,
    `group_public_outsider`, `group_public_outsider_scrolled`, `group_search_results`), where a post's age is worked
    out from today ("1w" in the image, "3w" now); and `test/web_test.dart`'s "the tabs, the small pages and the
    records named by a slug need no more than the app", which expects `/products` to be the app's with no shell,
    while `appSitePage` (`lib/app_site_pages.dart`, unchanged) takes it only with one.
- Re-recorded earlier in the pass, because `MnTabs` now centres its words (n20): `invitation_manager_received`,
  `_received_empty`, `_sent`, `_sent_empty`, `my_follow_following`, `_followers`, `_empty`, `_unfollow_dialog`,
  `_failed`, `mn_kit_rows`, `mn_kit_empty` and `connections_invitations` (the other images of those files came out
  the same).

### Review fixes, lists and data (18 Dec 2026)

The review's findings on the lists, the data and this file, as settled (the landing, look and wiring fixes are in
the next part):

- MN-R1, an invitation withdrawn by its sender or answered on another device: `tabShown` and the app coming back now
  read the summary and the received invitations together, at most once a minute (`MyNetworkController._refreshDue`),
  so the badge and "Invites received" cannot disagree; and `MyNetworkNoticeHook` (`lib/app_network.dart`, the
  wiring's file, one comparison) calls `noteNetworkNotice` when the bell's count moves either way, since the API takes
  the recipient's notice back when an invitation is settled.
- MN-R3, a suggestion the API no longer knows (404: no longer active and public, or blocked): the X keeps the card
  gone and says nothing; a card's Connect refused that way (404 or `NETWORK.NOT_CONNECTABLE`) takes the card away
  with the API's sentence. Other failures bring the card back, as before.
- MN-R4: the empty Following tab says "You are not following anyone outside your connections.", true of a list that
  leaves connections out.
- MN-R6: the Invitation manager's suggestion rows word a shared place ("Also at …", "Also studied at …", "Also in
  …": `MnSuggestion.whyWords`), since those rows draw no place mark beside a bare name.
- MN-R7: Manage my network has an "Invites sent" row (the summary's `invitationsSent`, the first figure of the
  website's overview card, which L3 makes this page), opening the Invitation manager on Sent; screen readers hear
  the Following & followers row's one figure, as it is drawn.
- LOOK-1: the Connections title is LinkedIn's grey one (n02), drawn by `MnToolbarTitle`
  (`lib/features/network/my_network/mn_toolbar_title.dart`), which the Invitation manager uses too.
- NET-R1: the lost "Write an Article" door is recorded under Retired and in "Open questions for the owner".
- NET-R3: the `discover_sheet` note above, and D20-D21 restated under Decisions.

Tests after these fixes: `my_network_controller_test.dart` 34, `connections_invitations_test.dart` 35,
`my_network_data_test.dart` 19, `my_connections_test.dart` 22, `manage_my_network_test.dart` 8, `my_follow_test.dart`
20, and in `my_network_wiring_test.dart` the notice hook's case now expects a read when the count goes down. Goldens
re-recorded on purpose after looking at each: `my_network_connections`, `_short`, `_more`, `_search`, `_sort`,
`_remove`, `_empty` (the grey title), `my_network_manage` (Invites sent), `invitation_manager_received`,
`_received_empty` and `connections_invitations` (the worded reasons), `my_follow_empty` (the sentence).

### Review fixes, landing, look and wiring (18 Dec 2026)

- MN-R2, the landing's paging: a list asks for its next page only while its foot is within 600 dp of the screen,
  below its bottom or above its top (the website's `rootMargin`), so a foot the reader flung far past asks for nothing
  more until they come back to it. Each of the landing's slivers is keyed (`mn-sliver-<name>`) and sits in
  `_KeepStill`, which keeps the view still when anything above the screen's top changes height (a page landing up
  there, cards leaving), as the browser's scroll anchoring does on the website: a `scrollOffsetCorrection` in the same
  layout, so a fling carries on (a post-frame `jumpTo` would have stopped it).
- MN-R5: the landing's empty sentence is "People you may know appear here as more members join ICR." The API's
  `MEMBER` floor already holds every active public member, so joining a chapter, council or group, or connecting,
  adds nobody to an empty list; only new members do.
- LOOK-2: an empty state's picture fills its 128 dp box, as LinkedIn's 336 x 336 px does (n19, n20, n01): the groups'
  drawing at 128/112 dp a unit, its shadow edge to edge and its foot on the box's foot. The title and the sentence stay
  where they were; a picture a screen passes in is drawn as given.
- LOOK-3: the pill at a person row's end (Connect, Message, Withdraw, Follow and Following, the accepted row's
  Message) sits 58 px (22.1 dp) under the photo's top (`MnLook.rowPillTop`, n19); the Ignore and Accept circles stay
  centred.
- LOOK-4: a row's ⋮ is the groups' `PersonMoreButton` (17.1 dp of dots in a 48 dp box, #404040, the dots where they
  were); a pill beside it (Connections' Message) therefore sits 4 dp further in, which no capture shows either way.
- LOOK-5: the bar's painted glyphs whose shapes meet (My Network's two people, the briefcase's outline) are drawn in
  one coat (`_oneCoat` in `nav_icons.dart`), so a join is no darker than the rest of the grey
  (`docs/screens/bottom_nav.md`).
- NET-R2: `UnreadCounts.hasRead` turns true at the counts' first answer, which always tells the listeners (0
  included); `MyNetworkNoticeHook` takes that answer as its starting point, so a session's start asks for no second
  summary read, and only a later move of the count calls `noteNetworkNotice` (up or down, MN-R1).
- NET-R4: `myNetworkRepositoryFor` is gone: `startMyNetwork` and the search's people source use
  `connectionsRepositoryOf(context)`, the one place that picks demo or API.

Goldens re-recorded on purpose by these fixes, after looking at each: `mn_kit_rows`, `mn_kit_empty`, `mn_bar_badge`,
`home_demo`, `bottom_nav` and `discover_sheet` (the bar's glyphs; `discover_sheet` under D21, never merged). The 31
images of other files these fixes changed were re-recorded by the final check (below).

### The final check (18 Dec 2026)

After the review fixes, the tree as a whole, once more:

- `flutter analyze --no-pub`: 30 issues, no error, the same 30 (file by file, rule by rule) as an extract of the
  baseline `02837ba` gives: 18 in files nobody touched, 12 in `test/live/role_staff_live_test.dart` (the baseline's
  prints and its unused `operator`, 10 lines lower). Nothing new.
- `dart format -l 120 --set-exit-if-changed` on the 77 Dart files changed or added: nothing to change.
- The goldens the fixes left to other files' owners, re-recorded after measuring each difference: 16 of the lists'
  (`my_network_connections`, `_short`, `_sort`, `_more`, `_remove`, `_search`, `_empty`,
  `invitation_manager_received`, `_received_empty`, `_sent`, `_sent_empty`, `my_follow_following`, `_followers`,
  `_empty`, `_unfollow_dialog`, `connections_invitations`), different only in the pills at the rows' ends, the ⋮'s
  dots and the empty states' pictures (LOOK-2, -3, -4); and 15 of other screens drawn over the bar
  (`find_mentors_filtered`, eight `learning_assess_*`, six `study_*`), different only in the My Network and Jobs
  glyphs, 221-240 px each (LOOK-5). The seven golden files run with `--update-goldens`: 54 passed, and exactly
  those 31 images changed.
- The whole suite once (`flutter test --no-pub --exclude-tags live`, 24 minutes): 8,320 tests, 8,313 passed, 7
  failed. The seven are the integration run's, and they fail the same way on the baseline (the two files run on the
  extract of `02837ba`: 57 passed, the same 7 failed): the six date-dependent `group_page` goldens ("1w" in the
  image, "3w" now) and `web_test.dart`'s `/products` case.
- The privacy check: the texts of the eleven view dumps (`li/network/*.xml`: the people's names, read from
  LinkedIn's screen-reader sentences, their words, and every other text and its parts) against the 21,427 lines this
  work added under `lib`, `test` and `docs`, and against the whole of those folders: no name, headline, company or
  place from the captures. The only overlaps are a first name the seeded e2e persona and P08's demo use, two surnames
  of the demo's fictional people, LinkedIn's interface words, and job-title words in the seeded headlines of
  `test/fixtures/network/`.
- The doc lines the fixers asked for: this file, `docs/screens/bottom_nav.md` (one coat; My Network's line is
  1.5 dp) and `docs/screens/network.md` (Invites sent).

### The owner's rule (18 Dec 2026)

The owner, 18 Dec 2026: "If the codex code is upto claudes level doesnt break means its okay to merge if any problem
rewrite using the claude itself." A read-only audit applied it to all 45 places where Codex's My Network and bottom
bar differ from this one: `E:/ICR/session-work/2026-12-18/merge/OWNER-RULE.md` (the decisions in its section 2, the
evidence in `merge/rule-audit/`). Codex's part was kept in 9, rewritten in 7, this one's kept in 25, and 4 were the
same. 35 were already in the mix. The other ten were made in the app on 18 Dec 2026, one at a time, each with a test
that was run once before its change and failed then (the logs are in `E:/ICR/session-work/2026-12-18/code/logs/`):

1. **Discover lit while its sheet is open** (R8, Codex's). `AppShell` hands the bar
   `_discoverOpen ? AppTab.discover : _tab`; `_tab` stays the tab underneath (`docs/screens/bottom_nav.md`, 18 Dec).
   Test: `discover_test.dart`, the bar lights Discover while its sheet is open and the tab again after Back.
   Golden: `discover_sheet`.
2. **The bar's red count clear of the second person** (R1b, Codex's place, no clip change). `NavBadge.left` 19.5 and
   `top` -3.5: the red starts 4.5 dp inside the glyph box's right edge and 3.5 dp under the bar's top, below the open
   tab's line. On the narrowest phones "99+" reaches past My Network's slot, drawn whole and clear of the briefcase.
   Tests: `bottom_nav_spacing_test.dart`'s 320 dp case, now at text 1.0 and 1.3, and a new one that reads from the
   pixels that "99+" is drawn whole past the slot at text 1.3. Goldens: `bottom_nav_states`, `mn_bar_badge`.
3. **The invite sheet's buttons wrap** (R10, Codex's). At 320 dp with text at 1.5, Send ran 38.6 dp off the screen
   with an overflow error; in a `Wrap` it goes under Cancel, and when both fit the sheet looks as before. Test:
   `connections_profile_test.dart`.
4. **A new session forgets the last one's invitations** (R11, Codex's). `NetworkEvents.clearSession()`, called when a
   session's controller starts and when it stops, so after a sign-out and a new sign-in an answer never falls back on
   the last member's invitation id, which the API refuses as not found. Tests: two in
   `my_network_controller_test.dart`.
5. **A removal made elsewhere drops the degree** (X-2: a fault on both sides, so only Codex's degree fix was taken).
   `ConnectController` sets the member page's relation to none with no degree, so the head no longer reads "· 1st"
   beside Connect; the degree comes back with the next read. Test: `connections_profile_test.dart`.
6. **Ignore and Accept on a search row** (R15). Someone who invited the reader gets the invitation card's two circles,
   Ignore before Accept, as the website's search row offers both; Ignore says "Invitation ignored." and the row turns
   Connect. Codex's compact pills, which cut the names, were not taken. Tests: two in `my_network_wiring_test.dart`
   (the order and Ignore, and the two circles on a 320 dp phone with text at 1.3).
7. **No notice after withdrawing from a card** (R16, Codex's), as the website's card and the Invitation manager's
   suggestion rows; a refusal still shows its sentence. Test: `my_network_landing_test.dart`.
8. **Room for Saathi at the landing's foot** (R17, Codex's): 88 dp of white after the last list, so Saathi's 52 dp
   launcher no longer covers the last card's pill when the suggestions end (LK-B3). Test:
   `my_network_landing_test.dart`.
9. **The demo keeps an accepted person's name** (X-1, Codex's). In demo mode, someone the reader connected with by
   answering their invitation read "ICR member" in Connections and was missing from search. Tests:
   `my_connections_test.dart`.
10. **The Invitation manager's gear is back** (X-4): the base app's gear button, drawn with the kit's cog (an outline,
    as n19's gear is), with the website's words "Notification settings" and a tap a screen reader can make. Tests:
    `connections_invitations_test.dart`. Goldens: the four `invitation_manager_*` and `connections_invitations`; in
    each the gear is the only change.

Then the review's fixes (18 Dec 2026), each with a test that failed first. The Invitation manager's title runs up to
the gear and is drawn smaller only where it would not fit whole; on a 320 dp phone with text at 1.15 and above it
read "Invitation mana...". The gear's Notifications opens under the bell's counts, so Mark All Read there clears the
bell. A connection removed on the member page drops the degree even when the read after it fails, as one removed
elsewhere does (item 5). Tests: `connections_invitations_test.dart`, `tabs_navigation_switch_test.dart`,
`connections_profile_test.dart`. No golden moved.

Every other place stays as the mix has it. Seven taste choices are left to the owner (Open questions for the owner).

### By hand, once the owner asks for a build

Signed in as a seeded test persona on the local API (never a real member on dev or production):

1. The bar: My Network fourth, the red count of the invitations waiting on it, gone at 0, the second person's head
   showing beside it; Discover lit while its sheet is open.
2. The tab: Manage my network, Invites received with Ignore and Accept (an accepted row stays with Message), the
   sections of People you may know running on as you scroll, Connect turning Pending, Pending asking before it
   withdraws and then saying nothing, the X taking a card away, the last card clear of Saathi's button at the end;
   pull to refresh.
3. Manage my network → Connections (search, the three sorts, ⋮ → Remove connection), Following & followers (follow,
   unfollow asked first), the places.
4. Invites received → Invitation manager: Received and Sent, Withdraw asked first, the empty states, the gear opening
   the notification settings.
5. From elsewhere: an invitation notice opens the Invitation manager on its row; a `/network` link opens the tab;
   the app search's People rows (Ignore and Accept for someone who invited you); the drawer's "N Connections"; Home's
   People you may know "Show all"; a member's page following a change made on My Network; Connect's sheet on a
   narrow phone with large text, Send under Cancel.

Still open before a release (Codex's release checks of 17 Dec 2026, kept when its test record was dropped; worded
here for the local API's seeded personas, never a real member):

6. With two seeded test personas, each on its own phone: what one writes reaches the server, two answers given at
   once, and a notice arriving from the other phone. The whole 21-day wait before inviting again, with the server's
   clock moved on.
7. On a real Android phone: the app ended by Android and opened again, a request cut off and resumed, long lists
   scrolled for a long time, coming back online, TalkBack's order, and the largest system font.
8. The whole suite and the release build, each on its own: these checks cover My Network and the screens next to it,
   not the whole app or a release build.

## Seams

Written by the foundation agent "data" (15 Dec 2026) and kept up to date by the integration pass (17 Dec 2026). Every
name below exists and compiles; code against it.

### Repository (`lib/features/network/connections/`)

P08's `ConnectionsRepository` (abstract) grows these calls; `ApiConnectionsRepository` and
`DemoConnectionsRepository` implement them. P08's existing calls are unchanged.

```dart
Future<MnNetworkSummary> summary();                                   // GET /network/summary
Future<MnSuggestionPage> suggestions({int page = 1});                  // GET /network/suggestions?limit=24&page=
Future<MnSuggestionPage> suggestionCohort(MnSuggestionCohort cohort, {int page = 1});
                                                                       // GET /network/suggestions/cohort?signal=&name=&limit=24&page=
Future<void> dismissSuggestion(String userId);                         // POST /network/suggestions/:userId/dismiss
Future<PeoplePage<MnPersonResult>> searchPeople(String query, {int page = 1});
                                                                       // GET /network/people?search=&page=&limit=10
                                                                       // (under 2 characters: an empty page, no request)
Future<PeoplePage<ConnectionPerson>> myConnections({String? search, MnConnectionSort sort = MnConnectionSort.recent,
    int page = 1});                                                    // GET /network/connections?page=&limit=20&sort=&search=
Future<PeoplePage<FollowListPerson>> myFollowing({bool outsideConnections = true, int page = 1});
                                                                       // GET /members/me/following?outside=connections&page=&limit=20
Future<PeoplePage<FollowListPerson>> myFollowers(String myId, {int page = 1});
                                                                       // GET /members/<myId>/followers?page=&limit=20
```

- Failures are `ApiError` (`lib/core/api/api_error.dart`): show `e.message` (the API's sentence, already in the
  reader's language), or `mnFailedSentence` when it is blank; branch on `e.code` (`NETWORK.<REFUSAL>`), never on the
  words.
- An older API answers 404 to `suggestionCohort`; the controller then keeps the section's page-1 people.
- **The repositories tell `NetworkEvents`** (and `FollowEvents` where follows change) after every write the API
  agreed to: invite, accept, ignore, withdraw, remove, dismiss, follow, unfollow. A screen or controller calling the
  repository must not fire them again. Every read naming an invitation (invitations, relation, people search, an
  invite's answer) remembers who it is with (`NetworkEvents.remember`), so accept, ignore and withdraw, which take
  only the invitation's id, can name the member. That memory is one session's: `NetworkEvents.clearSession()` empties
  it when a session's `MyNetworkController` starts or stops (since 18 Dec 2026, Codex's, R11), so after a sign-out and
  a new sign-in a withdraw never falls back on the last member's invitation id, which the API refuses as not found.
- Demo (`DemoConnectionsRepository`, D18): fictional people only. `pool` (120 suggestions; page 1 cuts into the
  sections "Facility Partners Ltd" (5) and "ICR Bengaluru Chapter" (7) plus 12 others; the two cohorts run to a
  second page), `connections` (Priya Menon `u-priya` first, 24 in all), 8 followed outside connections (`u-fo-<n>`),
  12 followers (`u-fr-<n>`). Switches for tests: `failSummary`, `failSuggestionPages` / `failCohortPages` (sets of
  page numbers), `cohortRouteMissing` (404), `failSearch`, P08's `failLists` / `failActions` / `refuseWith`, `hidden`,
  and `gate` (a `Completer` every call waits on). `calls` logs `summary:me`, `suggestions:<page>`,
  `cohort:<key>:<page>`, `dismiss:<id>`, `people:<query>:<page>`, `myConnections:<sort>:<search>:<page>`,
  `myFollowing:<outside|all>:<page>`, `myFollowers:<id>:<page>` beside P08's. `invite` now answers with the relation
  (as the API's `{ outcome, relation }` does), so P08's profile reads no relation after a Connect.

### Models (`lib/features/network/connections/connection_models.dart`)

Existing P08 models reused, not duplicated: `ConnectionPerson` (`NetworkPersonDto`, with `connectedAt` on a
connections row), `MemberRelation`, `LinkState`, `ConnectionInvitation`, `PeoplePage<T>`, `FollowListPerson`,
`InviteResult`. New:

| Name | What |
|---|---|
| `MnNetworkSummary` | `connections`, `invitationsReceived`, `invitationsSent`, `following` (outside connections), `followers`, `invitationsLeft`; `int? groups, chapters, councils, events` (null on an older API: leave that row out) |
| `MnSignal` | enum `mutual, company, school, group, followsYou, youFollow, active, member` (`api`: `MUTUAL`…) |
| `MnSuggestionReason` | `signal`, `int? count`, `String? name`, `String? imageUrl`; `String? get line` = the website's reason sentence ("Also at {name}", "{n} mutual connections"…; null for `MEMBER`) |
| `MnSuggestion` | `person` (`ConnectionPerson`), `score`, `reason`, `mutualCount`, `mutuals` (≤ 1); `id`; `line` (the card's headline line: the headline, else the company unless the reason names it, else null); `why` (the card's reason line); `whyWords` (the reason in words alone, for a row with no face or mark: a place's `reason.line`, "Also at {name}", else `why.text`) |
| `MnSuggestionWhy` | `kind` (`MnWhyKind`: `mutual` with `face`, "Asha Rao is a mutual connection" / "… and 2 other mutual connections"; `place`, the place's name bare with its `imageUrl`; `reason`, the worded reason; `none`), `text`, `signal` |
| `MnSuggestionCohort` | `signal` + `name` (null for MUTUAL): what a section asks the cohort route for; `key` |
| `MnSuggestionPage` | `people` (`List<MnSuggestion>`), `page`, `sent` (rows the API sent, an unreadable one included), `isLast` (fewer than 24 sent, or page 50); `MnSuggestionPage.empty` |
| `MnPersonResult` | `person` (`ConnectionPerson`) + `relation` (`MemberRelation`: state, degree, mutualCount, mutuals ≤ 1, invitationId) |
| `MnConnectionSort` | enum `recent, name, lastName` (`api`), with `label`: "Recently added", "First name", "Last name" |
| `MnConnection` | `typedef MnConnection = ConnectionPerson` (a connections row: `connectedAt` is set) |
| `MnPeoplePage<T>` | `typedef MnPeoplePage<T> = PeoplePage<T>` |
| `MnLimits` | `suggestionPage` 24, `suggestionPages` 50, `minSection` 4, `maxSections` 3, `searchPage` 10, `searchMin` 2, `searchMax` 80, `listPage` 20, `invitationsPreview` 3 |

### Events (`lib/features/network/network_events.dart`)

```dart
enum NetworkChangeKind { invited, withdrawn, accepted, ignored, removed, dismissed }
class NetworkChange { final NetworkChangeKind kind; final String userId; final String? invitationId; final Object? source; }
abstract final class NetworkEvents {
  static Stream<NetworkChange> get stream;          // broadcast, synchronous, as GroupEvents / FollowEvents
  static void changed(NetworkChange change);
}
```

- Fired after the API said yes, once per change, by the connections repositories (above). Another writer of
  connections (Home's `TimelineRepository`, if it keeps its own invite or dismiss calls) fires them the same way.
  `accepted` and `removed` also change follows: the helpers `NetworkEvents.accepted(...)` and
  `NetworkEvents.removed(...)` fire `FollowEvents.note(userId, follows: true|false)` too.
- `userId` may be empty for an accept, ignore or withdraw of an invitation the app never read (then
  `invitationId` is set). `source` is the sender (the repository): informative only.
- Helpers: `NetworkEvents.invited(userId, invitationId:, source:)`, `.withdrawn(...)`, `.accepted(...)`,
  `.ignored(...)`, `.removed(...)`, `.dismissed(...)`; `remember(invitationId, userId)`, `userOf(invitationId)`,
  `invitationWith(userId)`, `clearSession()` (forgets them all; `MyNetworkController.start` and `stop` call it).
- A listener must not write anything synchronously (the stream is synchronous): update state and notify.

### State (`lib/features/network/my_network/my_network_controller.dart`)

`class MyNetworkController extends ChangeNotifier`, one per signed-in session (created in `lib/app.dart` by the
wiring agent, provided with `ChangeNotifierProvider.value`):

```dart
MyNetworkController({required ConnectionsRepository repository, DateTime Function()? clock,
    Duration summaryEvery = const Duration(minutes: 1)});
ConnectionsRepository get repository;                 // the session's source; the pages it pushes read it too
static MyNetworkController? current;                  // set by start(), for a route outside the provider
static MyNetworkController? of(BuildContext context); // the provided one, else current
void start(); void stop();                            // wiring: summary read now; on resume as tabShown, once a minute
MnNetworkSummary? get summary;
ValueListenable<int> get badge;                       // invitationsReceived; 0 hides the badge
Future<void> refreshSummary({bool force = false});    // once a minute unless forced; Manage my network calls it on open
void noteNetworkNotice();                             // the bell's count moved, a network notice was opened or an answer found an invitation settled: summary + invitations read again
void tabShown();                                      // the tab came on screen: load() the first time, else summary + invitations, once a minute
// The landing:
Future<void> load();                                  // first open (summary, invitations, suggestions page 1); retries after a failure
Future<String?> reload();                             // pull to refresh; the cards stay until the new page; null or the sentence
bool get loaded; bool get loading; bool get failed;   // page 1 of suggestions: loading/failed only while nothing is drawn
List<ConnectionInvitation> get invitationsPreview;    // the first three received; an accepted one stays (`accepted` true)
int get invitationsTotal;                             // waiting, = badge
bool get invitationsLoading; bool get invitationsFailed; Future<void> retryInvitations();
bool isInvitationBusy(String invitationId);
Future<String?> accept(String invitationId);          // null on success, else the sentence to show
Future<String?> ignore(String invitationId);
List<MnSuggestionSection> get sections;               // 0-3, the website's
MnSuggestionList get suggestionsForYou;
bool get suggestionsReady;                            // every section finished or failed: Suggestions for you may run on
Future<void> loadMoreSection(MnSuggestionSection section);  // a section's foot came near
Future<void> loadMoreSuggestions();                   // its foot came near (continues an unfinished section first)
Future<void> loadMore();                              // one listener for the page: first unfinished section, else the grid
MnSuggestion? suggestionOf(String userId);
MnTileState tileStateOf(String userId);               // connect, pending, connected
bool isBusy(String userId);
Future<String?> connect(String userId);               // sends with no note, Pending at once; null on success
Future<String?> withdraw(String userId);              // after the reader confirmed (mnWithdrawTitle, P08's withdrawBody)
Future<String?> dismiss(String userId);               // the card leaves at once; back in place on a refusal, not on a 404
MnSuggestionGroups mnGroupSuggestions(List<MnSuggestion> people, {int row = 4, int maxSections = 3});  // the rule, pure
```

- An accepted row stays in `invitationsPreview` until a pull to refresh, or until that connection is removed
  anywhere (`NetworkChangeKind.removed`: BH-B1, fixed by the merge of 18 Dec 2026 with Codex's line).
- `start()` empties `NetworkEvents`' invitation memory (`clearSession()`) unless this controller is already
  `current`, and `stop()` empties it while it is `current` (R11, 18 Dec 2026). A company switch makes a new
  controller, so it empties the memory too; a page left open across the switch then names an answer by its
  invitation id alone, which its listeners already handle.
- `MnSuggestionSection`: `cohort` (`MnSuggestionCohort`), `title` (website English), `signal`, `name`, `key`,
  `people` (`List<MnSuggestion>`, unmodifiable, without anyone dismissed or blocked), `hasMore`, `loading`, `error`
  (bool: the last next page failed; `loadMoreSection` again retries).
- `MnSuggestionList` ("Suggestions for you"): `title`, `people`, `hasMore`, `loading`, `error`.
- `enum MnTileState { connect, pending, connected }`.
- Paging is the screen's: call `loadMoreSection(section)` when a section's foot nears and `loadMoreSuggestions()`
  when the grid's does, and again after a page arrives while the foot is still near (a post-frame check), as the
  website's observer does. A page that added nobody new asks for the next by itself (up to five in a row).
- Words shared by the screens: `lib/features/network/my_network/my_network_words.dart` (`mnFailedSentence`,
  `mnCouldNotLoad`, `mnTryAgain`, `mnTitle`, `mnManageMyNetwork`, `mnInvitesReceived`, `mnManageAllInvitations`,
  `mnInvitationManager`, `mnPeopleYouMayKnow`, `mnSuggestionsForYou`, `mnSectionTitle`, `mnLoadingMore`,
  `mnConnectName`, `mnDismissName` ("Remove <name> as a suggestion", LinkedIn's), `mnPendingName`, `mnPhotoOf`,
  `mnWithdrawTitle`, `mnWithdraw`, `mnCancel`, `mnNowConnectedRow`, `mnMutualCount`); P08's toasts stay in
  `connections/connection_words.dart`.

### Navigation (`lib/features/network/my_network/my_network_nav.dart`)

```dart
abstract final class MyNetworkNav {
  static void selectTab(BuildContext context);                                          // the My Network tab
  static Future<void> openInvitationManager(BuildContext context, {bool sent = false, String? focusId});
  static Future<void> openConnections(BuildContext context);
  static Future<void> openFollowing(BuildContext context, {bool followers = false});
  static Future<void> openManageMyNetwork(BuildContext context);
  static Future<T?> push<T>(BuildContext context, WidgetBuilder builder, {String? place}); // re-provides the controller
  static bool isMyNetworkUri(Uri uri);                                                  // /network, any host
  static bool openPath(BuildContext context, Uri uri);                                  // D13; false if not /network
}
String myNetworkPath({String? tab, bool sent = false, String? focusId, bool followers = false});
```

- `openPath`: `?tab=invitations[&direction=sent][&focus=<id>]` the Invitation manager, `?tab=connections`,
  `?tab=following[&list=followers]`, the app's own `?tab=manage` (Manage my network's `SitePlace`, so Android's
  restore reopens it), and `/network`, `?tab=grow` or any other tab the My Network tab.
- Pages pushed through `push` (Connections, Following, Manage my network) find the controller with
  `context.watch<MyNetworkController>()`; `selectTab` also calls `tabShown()`.

### Screens

| File | Class | Opened by | Keys |
|---|---|---|---|
| `lib/features/network/my_network/landing/my_network_screen.dart` | `MyNetworkScreen({controller, viewer, onOpenMember, onMessage, now})`, const with no arguments | the tab (`MyNetworkTabHost` in `lib/app_network.dart`); `MyNetworkNav.selectTab` (pushed when there is no shell) | `my-network-list`, `mn-manage-my-network`, `mn-invites-received`, `mn-invitation-<id>`, `mn-invitation-<ignore\|accept\|message>-<id>`, `mn-list-<list key>`, `mn-card-<user id>`, the skeleton's |
| `lib/features/network/connections/manage_invitations_screen.dart` | `ManageInvitationsScreen({repository, direction, focusId, onBack, onOpenMember, onSettings, onMessage, markSeen, now, withSuggestions = true})` | `MyNetworkNav.openInvitationManager(context, {sent, focusId})` (= `openManageInvitations`), `manageInvitationsRoute` | `invitations.settings` (the gear), `invitations.received`, `invitations.sent`, `invitations.list.<received\|sent>`, `invitation.<id>`, `invitation.<accept\|ignore\|withdraw\|message>.<id>`, `invitations.suggestions`, `invitations.suggestion.<userId>` |
| `lib/features/network/my_network/connections/my_connections_screen.dart` | `MyConnectionsScreen({repository, onOpenMember, onMessage, onFindPeople, onBack, clock})` | `MyNetworkNav.openConnections`; the drawer's "N Connections"; one's own count on one's member page | `mn-connections-list`, `mn-connection:<id>`, `mn-connection-message:<id>`, `mn-connections-search`, `mn-connections-search-clear`, `mn-connections-none-found`, `mn-sort:<recent\|name\|lastName>`, `mn-remove-connection` |
| `lib/features/network/my_network/follow/my_follow_screen.dart` | `MyFollowScreen({followers = false, repository, viewerId, viewerFirstName, onOpenMember})` | `MyNetworkNav.openFollowing(context, {followers})` | `mn-follow-tab-following` / `-followers`, `mn-follow-list-<tab>`, `mn-follow-count-<tab>`, `mn-follow-row-<tab>-<id>`, `mn-follow-pill-<tab>-<id>` |
| `lib/features/network/my_network/manage/manage_my_network_screen.dart` | `ManageMyNetworkScreen({onOpen, onBack})`, rows `MnManageRow` | `MyNetworkNav.openManageMyNetwork` (the landing's first row) | `mn-manage:<connections\|following\|invitesSent\|groups\|events\|chapters\|councils>` |

Every page also uses the kit's keys (`mn-loading`, `mn-error`, `mn-error-retry`, `mn-empty`, `mn-empty-action`). A page
with no `repository` uses the session's: `MyNetworkController.repository`, else `connectionsRepositoryOf(context)`
(Connections, Following & followers), or `connectionsRepositoryOf(context)` (the Invitation manager).

#### The landing (D2, D4, D5)

The landing's own lengths, beside the kit's (`MnLandingLook` in `mn_landing_parts.dart`; captures n11-n17):

| What | LinkedIn | Capture |
|---|---|---|
| Band between two blocks | 21 px (8 dp) of #E9E5DF (`MnLook.bandHeight`) | n11 y 896-916, n12 y 168-188, 1620-1640 |
| Band under "Invites received" | 42 px (16 dp): the block's band and the next block's, stacked | n11 y 1037-1078 |
| "Invites received" row | 120 px (45.71 dp); the app's 43.34 dp at 16 sp (owner, 20 Dec 2026), the kit's section row | n11 y 917-1036 |
| Title row to first card | 0: the row ends where the cards' edge starts | n11 y 1079-1198, n12 y 1641-1760 |
| Under a grid's last row | LinkedIn's 48 dp holds its "Show all", not built (owner, 3 Dec); the app leaves 12 dp (`gridFoot`) | n12 y 1494-1619 |
| Top bar | slides away going down, back going up, snapping when the finger lifts | n12-n17 |
| Status bar shadow | none while the bar is away (Home draws one, My Network does not) | n12 x 540 y 50-89, n15 x 1060 y 40-119 |

- The order is "Manage my network" (a title row with its arrow; LinkedIn keeps the same page under its More tab), an
  8 dp band, "Invites received" (with "(N)" while any wait; the row stays with no number at 0) and up to three
  invitations, a 16 dp band, the sections, "Suggestions for you", then 88 dp of white (`mn-sliver-saathi-room`,
  Codex's, since 18 Dec 2026), so Saathi's launcher (52 dp and its 16 dp margin) never sits on the last card's pill.
- A list asks for its next page while its foot is within 600 dp of the screen, below its bottom or above its top
  (`MyNetworkScreen.nearFoot`, the website's `rootMargin` of 400 CSS px plus a fling), and the list lays out 600 dp
  beyond the screen (`cacheExtent`) so a foot there can be measured. One request per list at a time; a page that
  leaves the foot near is followed by the next. A page landing above the screen leaves the view still (`_KeepStill`
  round each of the landing's slivers, keyed `mn-sliver-<name>`: the browser's scroll anchoring, done as a
  `scrollOffsetCorrection` so a fling carries on).
- A received invitation's line is the shared connections, else when it came ("25 Nov").
- `tabShown()` is called by the landing itself whenever `AppShell.shownTab` shows the tab (or once outside a shell),
  and also by `MyNetworkTabHost` and `MyNetworkNav.selectTab`; the repeats are harmless (`load()` does nothing while
  loading or loaded, and the summary is read at most once a minute).

#### The Invitation manager (D6)

P08's screen, re-dressed as n19/n20 (its measurements are in the comment at the top of the file). The toolbar is the
groups' `LiToolbar` with "Invitation manager" drawn by `MnToolbarTitle` (`my_network/mn_toolbar_title.dart`:
`LiType.toolbarTitle` in #666666, its baseline 91 px under the bar, as LinkedIn's; Connections uses it too); the tabs are
`MnTabs`, centred in their 236 px slots as on n20; the Focused chip and P08's green "People N" chip are gone. The
gear at the toolbar's end, dropped at first, is back since 18 Dec 2026 (X-4 under the owner's rule; the website's page
has one beside its title, and n19 one at the end of its tabs row): the base app's 48 dp button in the toolbar, drawn
with the kit's cog (`LiIcon(LiGlyph.settings)`, 24 dp in `LiLook.icon`: an outline with an open ring, as n19's gear is,
where the base app's Material Symbols glyph is filled), spoken as the website's "Notification settings" with a tap of
its own for screen readers, opening `onSettings` when given, else the notifications' Preferences tab
(`openNotifications(..., tab: NotificationsTab.preferences)`); key `invitations.settings`. That list opens where the
bell's counts are: the app pushes this page outside the bell's host, so the list opens from the signed-in app's own
context (`NotificationRouter.home`), and Mark All Read there clears the bell at once. Until the review of 18 Dec 2026
it opened from the page's own context, held no counts, and the bell moved only at the next poll. The title runs up to
the gear's box (`MnToolbarTitle(besideActions: true)`, without the 16 dp it keeps elsewhere) and is drawn smaller,
only as far as it must, where it would not fit whole: on a 320 dp phone with text at 1.15 and above it read
"Invitation mana..." until the same review. A received row's line is
the shared connections, else "5d ago"; a sent row's "Sent 3d ago". A notified invitation (`focusId`) the pages read do
not hold is looked for on the next received pages, up to five more (`_focusPagesMax`), then taken to be gone (Codex's
paging, kept with a cap by the merge of 18 Dec). Under Received,
once its list has ended, "Suggestions for you" (n19, the website's `SuggestionsForYou`): up to 20 people from
suggestions page 1, read once, rows with no hairlines, Connect with no note and no X, each row's third line its
reason in words (`MnSuggestion.whyWords`: "Also at <company>", "Also studied at <school>", "Also in <group>", or the
mutual sentence; a bare place name, as the cards draw it beside the place's mark, would read as the person's own
affiliation here); a failed read draws nothing
(`withSuggestions: false` turns it off). `InvitationsController` counts accept, ignore and withdraw once even though
the repository's `NetworkEvents` and the step itself both report them; a settled refusal (closed, already connected,
404) drops the row, asks `MyNetworkController.current?.noteNetworkNotice()` and reads the list again. P08's
`ConnectController` (a member page's buttons) now follows `NetworkEvents` for its member too, without calling
`onTieChanged` for those. The words are sentence case now ("Invite X to connect", "Send without a note", "Withdraw
invitation?", "Remove X from your connections?", "Remove connection", "Try again", "Cancel"). `onSettings`, gone
from the constructor with the gear at first, is back with it (18 Dec 2026); a test that taps the gear passes one, or
it opens the real notifications page.

#### Connections (D7)

Measured on n02 (comment at the top of `my_connections_screen.dart`): `LiToolbar` with "Connections" in
`MnToolbarTitle` (grey #666666, its baseline 91 px under the bar, as n02 and the Invitation manager), the kit's
`MnListHeader` ("24 connections", magnifier, sliders), the rows, 40 dp of white, then the warm ground (`MnLook.band`,
LinkedIn's look; kept against the all-white rule, an open question for the owner).
Rows are `MnPersonRow`: photo or initials, name, headline, "Connected 2 weeks ago", a Message pill ("Message <name>")
and ⋮ ("More actions for <name>"). `GET /network/connections`, 20 a page, deduplicated by id; after a removal the
current page is read again once before the next, so nobody is skipped. The magnifier swaps the line for
`LiListSearchRow` (300 ms settle; X or back closes it). Sort is LinkedIn's "Sort by" sheet with radios; the order
lasts for the app's run (`MnConnectionsController.visitSort`), never in the address. ⋮ → "Remove connection" →
the website's dialog ("Remove <full name> from your connections?", "Remove") → DELETE: the row dims and leaves only
once the API agrees (not optimistic); a 404 drops it and reads the summary again; another refusal shows the API's
sentence. Removed or blocked people leave and a connection accepted elsewhere is added at the top, with no read.

#### Following & followers (D8)

One `LiToolbar` titled "<first name>'s Network" (the website's title for this view, "Network" without a name; it
names neither tab, which LinkedIn's n01 "People I follow" would), `MnTabs` Following · Followers, each tab read when
first opened and kept in an `IndexedStack`. Following is `GET /members/me/following?outside=connections`, Followers
`GET /members/<my id>/followers`; 20 a page, infinite scroll, pull to refresh. Rows are `MnPersonRow` with the
kit's "Following" (tick) and "+ Follow" pills; follow is at once, unfollow asks first ("Unfollow <name>?" / "You
will stop seeing <first name>'s posts on your timeline. <first name> will not be told."). Both are optimistic with a
busy guard; a refusal puts the row back and shows the API's sentence; a 404 drops the row. Someone unfollowed stays
listed with "+ Follow" for the visit, as on the website. The next page number is worked out from how many drawn rows
are still in the API's list, so nobody is skipped after unfollows. The empty states are measured on n01 (comment at
the top of `my_follow_screen.dart`); the empty Following says "You are not following anyone outside your
connections." rather than n01's "Looks like you are not following anyone.", which is untrue of a list that leaves
connections out (accepting an invitation makes both people follow each other).

#### Manage my network (D9)

Rows `MnNavRow` in n18's model: Connections, Following & followers (LinkedIn's words; its figure is the summary's
`following`, people followed outside connections, and screen readers hear that one figure: "Following & followers,
8 following"), Invites sent (the summary's `invitationsSent`, the first figure of the website's overview card, which
L3 makes this page; the paper plane), Groups, Events, Chapters, Councils. The summary is read when the page opens
(`refreshSummary`, at most once a minute) and on a pull; before the first answer only the three list rows stand,
over a spinner; a failed read says so with Try again. Connections, Following & followers and Invites sent (the
Invitation manager on Sent) open through `MyNetworkNav`; the places through `openSitePage('/groups' | '/events' |
'/chapters' | '/councils')`, the app's own screens. The Events calendar is drawn from n18; the Chapter (map pin) and
Council (pillared building) glyphs are ICR's own (`mn_place_glyphs.dart`), since LinkedIn has no such rows.

#### Wiring (D3, D10-D16)

- `lib/app.dart`: `ChangeNotifierProvider<MyNetworkController>(create: startMyNetwork)` in `_Home` (keyed on the member
  and company, so a sign-out or a company switch disposes it); `AppShell(network: const MyNetworkTabHost(),
  networkBadge: <controller>.badge)`.
- `lib/app_network.dart` holds the glue: `startMyNetwork` (its source is `connectionsRepositoryOf`, the one place that
  picks demo or API), `MyNetworkTabHost` (`tabShown` when the tab arrives), `MyNetworkNoticeHook` (inside
  `ShellInboxHost`: the bell's count moving after its first answer (`UnreadCounts.hasRead`), up for a new notice or
  down for one taken back or read, calls `noteNetworkNotice`; the unread count a session starts with does not),
  `MyNetworkSearchPill` (a search row's Connect, Pending or Message pill, or its Ignore and Accept circles).
- Search (D3): People come from `ConnectionsRepository.searchPeople` (`GET /network/people`), each row with the degree
  (" · 2nd") and one shared-connections line (`SearchHit` gained both as optional fields) and the pill: Connect opens
  P08's note sheet, Pending asks before withdrawing, Message for a connection (LinkedIn's; the website shows
  "Connected": open for the owner). Someone who invited the reader gets Ignore and Accept, the invitation card's two
  circles (`MnCircleButton`, 104 dp with the gap between them, which still fit a 320 dp phone with text at 1.3; since
  18 Dec 2026, R15: the website's row offers both, and before only Accept was drawn, as a pill): Ignore says
  "Invitation ignored." and the row turns Connect; Accept keeps the key `search.network.<id>`, Ignore's is
  `search.network.ignore.<id>`. Where the circles stand the name and headline wrap sooner (two lines each at most).
  The pill follows `NetworkEvents`; a refusal shows the API's sentence; a stale answer reads the relation again and
  says nothing. The catalogue gained My Network, Invitations and Connections (`my_network`, `invitations`,
  `connections`).
- Links (D13): every `/network` URL goes through `MyNetworkNav.openPath` (`app_screens.dart`); the old
  `networkRoute` and `manageInvitationsRoute` branches are gone. Jobs' "Open Network" and the event sheet's "View
  Network" already open `/network` through the site router, so they now lead to the tab.
- Notices (D11, D12): a network notice calls `noteNetworkNotice()`; an invitation notice opens the Invitation manager
  on it (Sent when the link says so); any other opens what its `tab` names, else the tab; `notification_target.dart`
  keeps `list`. Acceptances are `member` notices and still open the profile.
- Drawer (D16): the place line's "N Connections" is a tap target opening Connections (screen readers: a second action,
  "Open your connections, N Connections"); the figure is the summary's, and `profile_drawer_data.dart` no longer adds
  followers and following together. With no controller above the drawer the line shows only the place.
- Home (D10, D15): `TimelineController` announces its own connect, withdraw and dismiss (`source: this`) and follows
  changes made elsewhere (the people module's pills and the relations behind the degrees move in place; a removal
  forgets the relation, read again when a card asks). The module's "Show all" opens `/network` through
  `TimelineNav.openPath`. The Groups people page follows the timeline's relations, so it needed nothing.
- Member page (D10): `MemberProfileController` reads the member again after an accept or a removal made elsewhere.
  A removal made elsewhere also drops the degree from the page's relation at once (`ConnectController`, X-2, 18 Dec
  2026); before, the head read "· 1st" beside Connect until the relation was read again. The degree comes back with
  the next read.
- Retired (D14, D15): `network_screen.dart`, `network_controller.dart`, `network_models.dart`,
  `network_repository.dart`, `api_network_repository.dart`, `demo_network_repository.dart`, `test/network_test.dart`,
  `timeline/modules/people_you_may_know_screen.dart` and its golden `timeline_people_list.png`. The live tests that
  used them now use `ApiConnectionsRepository` and `MyNetworkScreen`. With the old `NetworkScreen` went one
  behaviour no other screen had: its Feed header's "Write an Article" action (the website's article composer,
  `/manage/articles` then, `/timeline/article` since Nov 2026), the app's only way to start an article; nothing
  replaces it (Saathi's suggestion chip only mentions articles). See "Open questions for the owner".

### Tests

`test/my_network_data_test.dart` (the models from the captured answers in `test/fixtures/network/`, the API
repository's requests and events, the demo) and `test/my_network_controller_test.dart` (the section rule on four
personas' first pages, paging and its stops, dedupe, a card's Connect, Pending, withdraw and X, Accept and Ignore,
the badge, what other screens change). A screen's test can build the controller over `DemoConnectionsRepository`
(`gate`, the `fail…` switches) or over `ApiConnectionsRepository` with `test/helpers/account_harness.dart`'s
`FakeApi`; dispose it in `tearDown` (it listens to the static event streams).

The merge of 18 Dec 2026 added a test for each fix it took from Codex's version, and each fails without its fix:
`my_network_controller_test.dart`'s "an accepted row leaves the landing when that connection is removed elsewhere"
(BH-B1) and `connections_invitations_test.dart`'s "notification focus also reaches a later page". The app's Round 1
test `test/flows_r1_wiring_test.dart` also opens `/network?tab=invitations…` by link and by notice. Codex's test
record, `docs/network/TESTING.md`, described its own screens' tests and went with them: this section and How to
test are the record now. The owner's rule pass of 18 Dec 2026 added a test for each of its ten changes, each failing
before its change (How to test, The owner's rule).

## Decisions (D1-D21, restated)

The lead's, binding; L1-L4 (where it opens, scope, look and words, where the work happens) are in
`LEAD-DECISIONS.md`. Briefly:

- **D1 Tab.** `AppTab.network`, "My Network", path `/network`; LinkedIn's two-people glyph (`NetworkIcon`, outline,
  filled when selected; since the merge of 18 Dec 2026 the two people of Codex's painted family,
  `NavIcon(NavGlyph.network)`); a red count of received invitations still open (hidden at 0, "9+" in the brief,
  "99+" as built: see "Decisions taken while building"; named for screen readers); state kept across tabs,
  restored by name. Changed by the owner at 13:31 (L1): six tabs, Home · Learning ·
  Mentorship · **My Network** · Jobs · Discover, in Marketplace's place; `AppTab.marketplace` stays, with no slot.
- **D2 Top bar:** Home's (photo opening the drawer, the search pill, messaging), as LinkedIn's; scrolling as the
  captures n12-n17 show.
- **D3 No Search people box:** the top bar's search covers people; the app's search shows People from
  `GET /network/people` (closest first, degree, mutual line, Connect).
- **D4 The landing:** (a) "Manage my network" row to its page; (b) "Invites received" row to the Invitation manager,
  with up to three received invitations (Ignore, Accept; the badge follows at once); (c) People you may know: page 1
  cut into at most three sections (four or more people each, the website's titles) of LinkedIn's two-column cards
  that run on in place through the cohort route, no "Show all"; then "Suggestions for you" to the API's 50 pages. A
  person is drawn once; nothing is read again after an action; loading, empty and error states with "Try again". No
  contact import, "Popular on LinkedIn", "Catch up" or tab row.
- **D5 A card's Connect** sends at once with no note and turns Pending (Pending asks to withdraw, with the 21-day
  sentence); the X dismisses and the card leaves at once. A profile's and a search result's Connect opens P08's note
  sheet. Refusals show the API's sentence in LinkedIn's toast.
- **D6 Invitation manager** (P08's, re-dressed as n19/n20): "Invitation manager", Received | Sent, no gear or
  Focused chip; Ignore and Accept circles; an accepted row stays ("You and <name> are now connected", Message);
  Withdraw with its confirm; LinkedIn's empty states; `?focus=` scrolls to the row, tints it and reads its notice; 20
  a page. (Since the merge of 18 Dec 2026 a `?focus=` beyond the pages read is looked for on up to five more. Since
  the owner's rule of the same day the gear is back, "Notification settings", opening the notifications'
  Preferences: X-4.)
- **D7 Connections page:** "Connections", "<N> connections", search and sort (recently added, first name, last
  name); rows with "Connected <time> ago", Message and "..." to Remove connection (confirmed). One's own only; a
  member's lists stay P08's.
- **D8 Following and followers:** one page, two tabs (Following outside connections; Followers), a short title that
  does not repeat a tab's name, Following and Follow pills, unfollowing asks first, FollowEvents told.
- **D9 Manage my network:** LinkedIn's rows (glyph, label, count, arrow): Connections, Following and followers,
  Groups, Events, Chapters, Councils, each with the summary's figure, opening the app's page; a row whose figure the
  API does not send is left out; no count tiles.
- **D10 NetworkEvents:** invited, withdrawn, accepted, ignored, removed, dismissed, with the member's id; accept and
  remove tell FollowEvents too; Home, the Groups people page, member profiles, search and every My Network screen
  listen.
- **D11 The badge:** `MyNetworkController` (one per session), the summary's `invitationsReceived`, read at sign-in, on
  resume (at most once a minute), when the tab opens and after a network notice; Accept and Ignore change it at once;
  no polling.
- **D12 Notifications:** an invitation notice opens the Invitation manager on its invitation; any other network
  notice the tab; acceptance notices (kind member) keep opening the member's profile.
- **D13 Deep links:** `/network` and `?tab=grow` the tab; `?tab=invitations[&direction=sent][&focus=<id>]` the
  Invitation manager; `?tab=connections`; `?tab=following[&list=followers]` (`MyNetworkNav.openPath`).
- **D14 Retired:** the old follow-only package (`network_screen.dart`, `network_controller.dart`,
  `network_models.dart`, `network_repository.dart`, `api_network_repository.dart`, `demo_network_repository.dart`);
  every way into it opens the new tab or pages; `FollowListsScreen` stays. (Not named by D14, and gone with it: the
  old screen's "Write an Article" door; see "Open questions for the owner".)
- **D15 Home's People you may know:** "Show all" switches to the tab; `people_you_may_know_screen.dart` is retired;
  the three-person module stays.
- **D16 The drawer's "Connections":** the summary's connection count, opening the Connections page.
- **D17 Names:** `NetworkController`, `NetworkScreen`, `NetworkTab`, `NetworkPerson`, `PersonRow`, `InvitationRow`,
  `InvitationsController`, `ConnectPill`, `ConnectionsPage` and `showInviteSheet` are taken; new code lives in
  `lib/features/network/my_network/` with the prefix `MyNetwork` or `Mn`.
- **D18 Demo mode:** `DemoConnectionsRepository` answers every new call with fictional people.
- **D19 Signed out:** the sign-in prompt the app shows for other member-only places.
- **D20 Restart note:** the run was stopped once, right after the foundation, to apply D1's change; a part whose files
  already existed from an earlier start continued from them rather than starting over.
- **D21 The Discover sheet** belongs to another session's copy (owner, 15 Dec: its doors become Marketplace | Forums,
  Groups | Events, Chapters | Councils, Post Requirement | Digital Library): `lib/features/discover/discover_sheet.dart`,
  `assets/images/icons/discover_*.png`, `test/discover_test.dart` and the Discover test in
  `test/in_app_screens_test.dart` are never edited here; `test/golden/goldens/discover_sheet.png` may be redrawn here
  only because the bar under it changed, and is not merged (L1: whoever merges second re-records it). (In the app,
  since the owner's rule of 18 Dec 2026, `test/discover_test.dart` also holds the test that the bar lights Discover
  while the sheet is open, and `discover_sheet.png` was re-recorded there for it: R8.)

## Decisions taken while building

Small calls the builders and the integration pass made themselves (the lead's brief: decide small things, say so).
Each can be changed in one place.

- **Badge cap "99+"**, not D1's "9+ style": the website caps at 99+, and LinkedIn's capture (n10) shows "14", which a
  9+ cap would hide (look, shell).
- **Events and their senders.** The repositories (API and demo) tell `NetworkEvents` once the API agreed; controllers
  and screens never tell them again. Home's `TimelineController`, which writes the network through its own
  repository, tells them itself with `source: this` and ignores its own (data, wiring).
- **Dismiss is optimistic**: the card leaves at once and comes back where it was, with the API's sentence, on a
  refusal (web_behaviour.md §15.12), except a 404 ("Member not found": no longer active and public, or blocked),
  which keeps it gone and says nothing (the reader wanted it gone, and a card brought back would fail the same way on
  every press; the website never brings a tile back); a card's
  Connect refused with a 404 or `NETWORK.NOT_CONNECTABLE` takes the card away with the API's sentence (review, 18
  Dec). **Remove connection is not**: the row dims and leaves once the API agrees, and
  the toast says "<full name> is no longer a connection." (data, lists).
- **Connect refusals that only mean the page was stale** (`ALREADY_INVITED`, `ALREADY_CONNECTED`) show Pending or
  Connected and say nothing; a withdraw refused with `INVITATION_CLOSED` reads the relation and shows what is true
  (data). Accept or Ignore refused as closed, or a 404, drops the row and forces a summary read (data, invitations).
- **A page that added nobody new** (everyone already drawn above) asks for the next one at once, up to five in a row,
  to keep within the API's 120 requests a minute per route; a section whose next page failed counts as settled, so
  "Suggestions for you" can still run on, and keeps its Try again (data).
- **Follow changes mark the summary stale** rather than starting a timer: the next `refreshSummary` reads however
  recent the last read (data).
- **The badge and "Invites received" are read together** when the tab comes back and when the app does, at most once
  a minute, and whenever the bell's count moves, down included: the API takes an invitation's notice back when its
  sender withdraws it or it is answered on another device, and a badge read without the rows (or the rows without
  the badge) left the two disagreeing until Accept failed (review, 18 Dec; the hook's one comparison is in the
  wiring's `lib/app_network.dart`).
- **`/network?tab=manage`** is an app-only address for Manage my network, so Android's restore reopens it; the website
  has no such tab and opens its landing (data).
- **The card's X** reads LinkedIn's "Remove <name> as a suggestion"; the uncaptured pill sentences are worded the same
  way ("Invitation to <name> pending. Withdraw it", "Connected with <name>", "Following <name>. Unfollow", "Withdraw
  invitation to <name>", "Message <name>", "More actions for <name>") (look).
- **Places rows** are full-width rows with hairlines, not n18's boxes (the owner's rule); the **Ignore and Accept
  circles** (not captured) are 40 dp in a 48 dp touch box, 8 dp apart; **a missing photo** is initials on #DCE6F2 and
  **a missing cover** the profile's default band (look).
- **"Manage my network" is the landing's first row** (LinkedIn keeps the same page under its More tab, which ICR does
  not have); **"Invites received" stays with no number** when nothing waits; under a grid's last row 12 dp of white
  instead of LinkedIn's 48 dp, which holds the "Show all" the owner did not want (landing).
- **The landing's empty and sign-in words are the app's own** ("No one to suggest yet" / "People you may know appear
  here as more members join ICR.", since the API's `MEMBER` floor already holds every active public member, so only
  new members fill an empty list (review, 18 Dec); the sign-in words only show when the screen is mounted alone, since
  the app shows no tabs signed out) (landing).
- **Withdrawing from a card's Pending** says nothing once it is done, as the website's card and the Invitation
  manager's suggestion rows (since 18 Dec 2026, Codex's, R16: before, the card repeated the question in the Sent
  list's toast, "Invitation to X withdrawn. You can invite them again in 21 days."); a refusal still shows its
  sentence. A successful Connect shows none either, since the card's Pending says it (landing).
- **The Invitation manager** drops P08's "People N" chip and LinkedIn's Focused chip (whether to add the website's
  "People N" chip is open for the owner); the gear, dropped with them at first, is back since 18 Dec 2026 (X-4); adds
  "Suggestions for you" under an ended Received list (n19, the website's §5.5) with no X and no note; a received
  invitation with no shared connections says when it came ("5d ago"), a sent one "Sent 3d ago"; the screen-reader
  labels stay the website's ("Send a message to X", "Withdraw invitation sent to X"); hairlines between invitation
  rows (the website's) but not between suggestion rows (n19) (invitations). A suggestion row's reason is worded
  ("Also at <company>"), since the row has no place mark to show that the place is shared (review, 18 Dec).
- **The lists' grey title** (n02, n19) is one widget, `MnToolbarTitle`, kept in `lib/features/network/my_network/`
  beside the lists rather than in the kit, whose file is the look part's; it can move into `mn_kit.dart` unchanged.
  Following & followers keeps the dark title, as n01 draws it (review, 18 Dec).
- **Connections**: an empty list says "No connections yet / You will find people you may know on My Network." with a
  "People you may know" pill (LinkedIn's n02 draws nothing); Message is LinkedIn's outlined pill on each row, not the
  website's round button; the sort lasts for the app's run, never in the address; the error sentence drops the
  website's trailing "Try again." because the button under it says it (lists).
- **Manage my network** says "Following & followers" (LinkedIn's "&", where D9 wrote "and"); the Chapter and Council
  glyphs are ICR's own; places open the app's screens through `openSitePage` (lists). It also has an **"Invites
  sent"** row, beyond D9's list (review, 18 Dec): the website's overview card, which L3 makes this page, leads with
  that figure, and the controller already kept it. The Following & followers row shows and speaks one figure
  (following); the followers figure is on the page it opens, since a row of places holds one number.
- **Following & followers is titled "<first name>'s Network"** (the website's), not LinkedIn's "People I follow",
  which would repeat the Following tab and be wrong over Followers (D8's rule; the lists agent asked for "Following
  & followers" as the title too, which would repeat both tabs, so the follow agent's title stands). Follow and
  unfollow are optimistic with a busy guard; infinite scroll instead of the website's "Show more results"; no degree
  tag and no ⋮ on these rows; the empty Following says "You are not following anyone outside your connections."
  (n01's look; its sentence was untrue of this list, review, 18 Dec), the empty Followers the website's (follow).
- **Search** shows Message for a connection (LinkedIn's; the website shows "Connected", which opens Remove: open for
  the owner) and Ignore and Accept for someone who invited the reader, the invitation card's circles (since 18 Dec
  2026, R15; at first only Accept, with Ignore left to the Invitation manager); the shared-connections line is words
  only, no faces; the catalogue gained My Network, Invitations and Connections (wiring).
- **The drawer's "N Connections"** is a tap target inside the place line (pixel-identical to before), with a second
  screen-reader action; with no controller above the drawer the line shows only the place (wiring).
- **Integration (17 Dec)**: `MnTabs` centres its words in each tab (n20: "Received" inks 34-201 px and "Sent"
  312-395 px of two 236 px tabs), as the invitations agent measured; `MnAcceptedRow.messageKey` keys the Message
  pill (`invitation.message.<id>`, `mn-invitation-message-<id>`); `MyNetworkController.repository` lets the pages
  pushed from My Network read the controller's own source; the demo's Following list holds only people the reader
  still follows, as the API's. Not taken: wrapping `MnPill`'s words in a `Flexible` (a hugging pill sits in rows that
  give it unbounded width, where a flex child throws; the Connections empty state keeps its `FittedBox`), moving the
  place glyphs into the kit (only Manage my network draws them), an `MnPillKind.accept` (the search's Accept was the
  Connect pill with LinkedIn's word; since 18 Dec 2026 it is the invitation card's circle), and making Following &
  followers' restore address follow its open tab (it restores on the tab it was opened on).

## Open questions for the owner

Taste choices only, where neither side has a fault (`E:/ICR/session-work/2026-12-18/merge/OWNER-RULE.md`, section 4,
18 Dec 2026, in its order). Each has a recommended answer, and the app does that now, except the last, which is not
built. All seven are open until the owner says. Two earlier questions were settled by the owner's rule on 18 Dec
2026: Discover is lit while its sheet is open, and the bar's red count moved clear of the second person.

1. **The bar's colours.** LinkedIn's greys (the owner's call of 27 Oct 2026) or ICR blue (Codex's, 17 Dec)? One line
   switches it (`IcrBottomNav.ink`, Kit, The bottom-bar tab). Recommended, and on now: LinkedIn's greys.
2. **Phones narrower than 350 dp.** Keep even gaps between the tabs (the owner's rule of 13 Nov 2026; at 320 dp the
   Jobs tap area is then 39 dp wide, under the usual 48), or give each tab the same width (Codex's: 53 dp each at
   320 dp, with uneven gaps)? Recommended, and on now: even gaps; the tap areas still meet edge to edge.
3. **How far the Invitation manager looks for a notified invitation** (the merge of 18 Dec 2026). When the first
   page does not hold it, the list reads up to five more pages (120 invitations deep), then stops. Codex's read every
   page; the website reads only what it has loaded. One constant, `_focusPagesMax` in
   `manage_invitations_screen.dart`. Recommended, and on now: keep five.
4. **A connection in people search.** The app shows Message (LinkedIn's); the website shows "Connected", which opens
   Remove. Recommended, and on now: Message; Remove stays on the person's page and in Connections, where it asks
   first.
5. **The website's "People N" chip** in the Invitation manager. Add it? Recommended, and on now: leave it out; the
   Received and Sent tabs already say what each list holds.
6. **The warm grey under a short Connections list** (LinkedIn's own look, LK-B2, against the all-white rule). Keep
   it? Recommended, and on now: keep it.
7. **Writing an article from the app.** The old My Network screen (retired, D14) had a "Write an Article" action in
   its Feed header that opened the website's article composer; it was the app's only way to start one, and nothing
   replaces it (Saathi's suggestion chip only mentions articles). Keep a door? If so, where: a "Write article" row in
   the post composer's "+" sheet (`lib/features/timeline/composer/composer_sheets.dart`, beside photo, video,
   document and poll; the website puts "Write article" under its timeline's Start a post), or a row in the drawer.
   Either opens `openSitePage(context, '/timeline/article')`, the website's composer since Nov 2026. Recommended: the
   row in the "+" sheet. Not built until the owner says.

## Who owns which files

| Part | Files | Agent |
|---|---|---|
| data | `lib/features/network/connections/connection_models.dart`, `connections_repository.dart`, `api_connections_repository.dart`, `demo_connections_repository.dart`; `lib/features/network/network_events.dart`; `lib/features/network/my_network/my_network_controller.dart`, `my_network_nav.dart`, `my_network_words.dart`; `test/fixtures/network/`, `test/my_network_data_test.dart`, `test/my_network_controller_test.dart`; this file's Seams, Decisions and this table | data (foundation) |
| look | `lib/features/network/my_network/look/` (`mn_kit.dart`); the first cut of `lib/features/shell/` (`AppTab.network`, `NetworkIcon`, `NavBadge`, `AppShell`'s `network` and `networkBadge`); this file's Kit | look (foundation) |
| shell | `lib/features/shell/` after the owner's six-tab change (L1, 13:31): `icr_bottom_nav.dart`, `app_shell.dart` (comments), `test/bottom_nav_spacing_test.dart`, `test/shell_six_tabs_test.dart`, `docs/screens/bottom_nav.md` | shell |
| landing | `lib/features/network/my_network/landing/` (`MyNetworkScreen` and its parts) | landing |
| invitations | P08's Invitation manager, re-dressed (D6): `lib/features/network/connections/manage_invitations_screen.dart`, `invitations_controller.dart` and the rows they draw | invitations |
| lists (connections + manage) | `lib/features/network/my_network/connections/` (`MyConnectionsScreen`), `lib/features/network/my_network/manage/` (`ManageMyNetworkScreen`); since the review (18 Dec) `lib/features/network/my_network/mn_toolbar_title.dart` | lists |
| follow | `lib/features/network/my_network/follow/` (`MyFollowScreen`) | follow |
| wiring | `lib/app.dart` (the controller, `network:` and `networkBadge:`), `lib/app_network.dart`, routes and deep links, notifications, search, the drawer, Home's hand-off, the member page, the retirement (D12-D16), `test/my_network_wiring_test.dart` | wiring |
| integration | every file after the builders (17 Dec 2026): the requests they left, the whole suite, the goldens, the privacy check, this file's Status, What was built, Screens, decisions and How to test, `docs/screens/network.md` | integration |
| final check | every file after the review fixes (18 Dec 2026): the goldens and doc lines the fixers left to others, the whole suite, analyze, format, the privacy check, `CHANGED-FILES.txt` | final check |

Each screen builder wrote its own tests and goldens beside these; nobody edited another part's files (a change
needed there was a request to its owner, applied or answered by the integration pass).

## Kit

Written by the foundation agent "look" (15 Dec 2026). Everything is in
`lib/features/network/my_network/look/mn_kit.dart` (one import). The widgets take **plain values** (no provider reads,
no repository, no navigation): the screens pass names, addresses, words and callbacks. Every number is LinkedIn's,
measured on the captures (`n02`, `n10`, `n11`-`n17`, `n18`, `n19`, `n20` and their view dumps; 1080 x 2400 px, 2.625 px
per dp) or taken from Home's and Groups' kits where LinkedIn reuses a piece. Each number is in `MnLook` with its
source in the comment above it, and the table under "Measured" sums them up.

`LiLook`, `LiType` and `LiGlyph` gained nothing. The kit's numbers and type roles are its own (`MnLook`, `MnType`),
because `LiGlyph.values` feeds the Home look's golden and test, and every glyph the kit needs was already there
(the kit draws `clock`, `check`, `plus`, `close`, `more`, `arrowRight`, `chevronRight`, `search` and `filters`; a
row of places takes its glyph from the screen, e.g. `send`, `connections`, `followers`, `groupPeople`). The Home and
Groups goldens are unchanged.

Reuse from the Groups kit (`lib/features/timeline/look/li_group_kit.dart`), not duplicated here: `showGroupToast`
(LinkedIn's snackbar: `NETWORK.<REFUSAL>` sentences, "Invitation sent"), `showLiDialog` (the confirms: withdraw,
remove connection, unfollow), `LiToolbar` (a page's top bar: back arrow and title), `LiListSearchRow` (a list's
search field), `LiDivider`, `LiSpinner`, `LiGhostAvatar`. The empty states draw the groups' pictures
(`GroupIllustration`, `li_group_art.dart`), and a card's cover is the profile's `CoverBand` (`account_kit.dart`).

### The bottom-bar tab (`lib/features/shell/`)

- `AppTab.network`; enum order home, learning, mentorship, **network**, forums, marketplace, jobs, discover (the
  shell's IndexedStack follows the enum; `RestorableEnum` saves the name, so an old saved tab still restores).
  Label `'My Network'`. `IcrBottomNav.tabs` = Home, Learning, Mentorship, **My Network**, Jobs, Discover (owner, 15 Dec
  13:31: My Network in Marketplace's place; `AppTab.marketplace`, like `AppTab.forums`, has no slot and opens through
  `AppShell.goToTab`, with no bar item lit, Back going Home; its glyph arm stays in the bar's code). The six fit 360,
  390 and 412 dp at text scale 1.15. `docs/screens/bottom_nav.md` has the bar's own notes.
- `IcrBottomNav({required AppTab current, required ValueChanged<AppTab> onSelect, ValueListenable<int>? networkBadge})`:
  the badge listenable is optional; null or 0 draws no badge.
- `NavIcon(NavGlyph.network, color:, filled:, accent:)` in `nav_icons.dart`, since the merge of 18 Dec 2026: the
  two people of the bar's one painted family, the six glyphs Codex drew on 17 Dec at the owner's request
  (`NavGlyph`: a house, an open book, a person with a star, two people, a briefcase, a compass). Each is painted on
  a 24 dp square (`NavIcon.extent`) with 1.7 dp round strokes, all six on one centre line: a line until the tab is
  open, then filled, the second person in the ink's second tone (`accent`). All six are painted in one coat
  (`_oneCoat`: the shapes opaque in a layer laid down at the colour's alpha), so where shapes meet the grey is no
  darker than the rest. It replaced `NetworkIcon` (LinkedIn's two people, measured on `n10`, a 1.5 dp line) and
  `NetworkIconPlacement`.
- The ink is one constant, `IcrBottomNav.ink` (`icr_bottom_nav.dart`). `NavInk.linkedIn` is on: 90 % black for the
  open tab, its label and its line, 60 % for the rest, and a lighter grey second tone (`NavIcon.greyAccentOf`).
  `NavInk.icrBlue` is Codex's: ICR blue for the open tab, a slate blue-grey for the rest, and a light-blue second
  tone (`NavIcon.blueAccentOf`). Changing that one line switches the bar; then the images that draw it are
  re-recorded, each after a look at its diff. `docs/screens/bottom_nav.md` lists them, and says what of Codex's
  bar was not taken.
- `NavBadge({required int count})` in `icr_bottom_nav.dart`: LinkedIn's red count, #CC1016, 20.19 dp tall, Roboto 12 sp
  600 white, "99+" above 99 (the website's cap). The tab's screen-reader label becomes "My Network, 3 new invitations"
  ("1 new invitation"), `IcrBottomNav.semanticLabelOf`. Since 18 Dec 2026 (the owner's rule, R1b) it sits at Codex's
  place, `left` 19.5 dp and `top` -3.5 dp from the glyph box: the red starts 4.5 dp inside the box's right edge and
  3.5 dp under the bar's top, so the second person's head and the open tab's line both show. n10's place, measured on
  a bell, covered both (Measured, below).
- While the Discover sheet opens or is open the bar lights Discover (`AppShell` passes
  `_discoverOpen ? AppTab.discover : _tab`; Codex's, since 18 Dec 2026, R8), as the website lights its open menu's
  tile; the open tab underneath is unchanged.
- `AppShell(..., Widget? network, ValueListenable<int>? networkBadge)`: the tab's screen (an `UpcomingTab` stand-in
  when null) and the count it hands the bar. `AppShell.networkBadgeOf(context)` gives any page under the shell the
  same listenable; `AppShell.sitePathOf(AppTab.network)` is `'/network'`.
- `ShellPage(tab:, child:)` keeps its constructor: it reads `AppShell.networkBadgeOf(context)`, so a page pushed over
  the shell shows the same count.
- `AppShell.shownTab(context)` tells the tab on screen as it changes (null while the drawer or Discover covers it);
  the landing and `MyNetworkTabHost` listen to it to call `tabShown()`.
- The shell owns no request. `lib/app.dart` passes `network: const MyNetworkTabHost()` (the `MyNetworkScreen` inside
  it) and `networkBadge:` (the session controller's `badge`) where it builds `AppShell`.

### Widgets (`mn_kit.dart`)

```dart
/// LinkedIn's lengths and colours, each with the capture it was measured on, and the kit's type roles (Roboto in
/// Android's line box, as LiType's).
abstract final class MnLook { ... }
abstract final class MnType { sectionTitle, headline, listCount, navLabel, navCount, sentence, emptyTitle, emptyBody,
    error, retry, markLetter }

/// Words in the height Android gives its TextView ([firstLine], then [pitch] a line, up to [maxLines] cut with "…"),
/// scaled with the reader's text size. Answers intrinsic heights (no LayoutBuilder), so cards in a row can match.
MnLines(String text, {Key? key, required TextStyle style, required double firstLine, double? pitch, int maxLines = 1,
    TextAlign textAlign = TextAlign.start, bool fill = false});

/// A photo in a circle; the person's initials on the app's tint (#DCE6F2) when [url] is null or fails, never a
/// broken picture. [url] is the API's value (an /uploads/… path or a whole address). MnAvatar.initialsOf(name):
/// "Member P01" → "MP".
const MnAvatar({Key? key, required String name, String? url, required double size, String? semanticLabel});

/// The people pill's states and English words: Connect and Follow (with its plus) outlined blue; Pending (clock),
/// Connected and Following (tick), Message and Withdraw outlined grey. Connect has no glyph (n11-n17).
enum MnPillKind { connect, pending, connected, message, follow, following, withdraw }

/// 32 dp tall, fully rounded, a 3 px edge. [label] overrides the kind's words; [expand] fills the width (the card's);
/// [busy] dims it and ignores taps; no [onTap]: a state, not a button. [semanticLabel] defaults to the words.
const MnPill({Key? key, required MnPillKind kind, VoidCallback? onTap, String? label, String? semanticLabel,
    bool expand = false, bool busy = false});

/// An invitation's circled answers: Ignore (grey X) and Accept (blue tick), 40 dp in a 48 dp touch box.
enum MnCircleKind { ignore, accept }
const MnCircleButton({Key? key, required MnCircleKind kind, required String semanticLabel, VoidCallback? onTap,
    bool busy = false});

/// LinkedIn's People-you-may-know card: the cover ([cover]: the API's `coverImage`, a ready-made cover's key or an
/// /uploads/… picture, drawn by CoverBand; none: the profile's default band), the 96 dp photo, the X at the top end
/// (only with [onDismiss]), the name and the headline (two lines each), then at the foot the reason line and the pill
/// as wide as the card. The reason may be led by a shared connection's face ([reasonPhotoUrl]/[reasonPhotoName]),
/// a place's square ([reasonMarkUrl]/[reasonMarkName], its first letter when there is no picture) or a 16 dp
/// [reasonGlyph], in that order; no [reason], no line. The card is as tall as its words.
const MnSuggestionCard({Key? key, required String name, String? headline, String? reason, String? reasonPhotoUrl,
    String? reasonPhotoName, String? reasonMarkUrl, String? reasonMarkName, LiGlyph? reasonGlyph, String? photoUrl,
    String? cover, MnPillKind pill = MnPillKind.connect, String? pillLabel, VoidCallback? onPill,
    String? pillSemanticLabel, bool pillBusy = false, VoidCallback? onDismiss, String? dismissSemanticLabel,
    VoidCallback? onOpen, String? openSemanticLabel});
static String MnSuggestionCard.pillSentence(MnPillKind kind, String name); // the pills' screen-reader sentences

/// Two cards side by side, equally wide and as tall as the taller (IntrinsicHeight), each keeping its reason and
/// pill at its foot; a row of one keeps the card at half the width.
const MnCardRow({Key? key, required Widget left, Widget? right});

/// The two-column grid as a sliver with the landing's side margin and gaps; rows built as they scroll into view.
Widget mnSuggestionGrid({required int count, required IndexedWidgetBuilder builder});

/// A person on a list (invitations, connections, following, search): the 72 dp photo, the name (+ " • 2nd" when
/// [degree]), the headline (two lines), [subLine] ("12 mutual connections", "Connected 2 weeks ago"), an invitation's
/// [note] in its grey box, and at the end [trailing] (an MnPill, or MnCircleButtons in a Row) and LinkedIn's ⋮ when
/// [onMore] is given. [tinted]: the unread tint (?focus=). The part that opens the profile reads
/// [openSemanticLabel], else the name, degree, headline, sub-line and note; the trailing controls are their own
/// buttons.
const MnPersonRow({Key? key, required String name, String? degree, String? headline, String? subLine, String? note,
    String? photoUrl, Widget? trailing, VoidCallback? onMore, String? moreSemanticLabel, VoidCallback? onTap,
    String? openSemanticLabel, bool tinted = false, double? photoSize, bool divider = true});

/// An invitation the reader accepted, kept in its place: the photo, [sentence] ("You and Member P01 are now
/// connected", built by the screen) and a Message pill ([messageKey] on it, added by the integration pass).
const MnAcceptedRow({Key? key, required String name, required String sentence, String? photoUrl,
    VoidCallback? onMessage, String? messageSemanticLabel, Key? messageKey, VoidCallback? onTap, bool tinted = false,
    bool divider = true});

/// The warm band between blocks: 8 dp of #E9E5DF on the landing (LiLook.window on the Invitation manager).
const MnBand({Key? key, double height = MnLook.bandHeight, Color color = MnLook.band});

/// A section's title (16 sp 600, two lines at most) in a 43.34 dp row, [left] in from each side (MnLook.side on the
/// landing, MnLook.listSide over a list). With [onTap] a button ending in the 16 dp arrow ("Invitations (2)");
/// [trailing] replaces the arrow.
const MnSectionHeader({Key? key, required String title, Widget? trailing, VoidCallback? onTap,
    String? semanticLabel, double left = MnLook.side});

/// A row of a list of places (n18's, drawn with a hairline rather than its box): 48 dp, an optional 24 dp [glyph],
/// the [label], the [count] grouped ("1,204"; none when null, "0" drawn), the chevron. [semanticLabel] defaults to
/// "label, count".
const MnNavRow({Key? key, required String label, int? count, Widget? glyph, VoidCallback? onTap,
    String? semanticLabel, bool divider = true});

/// LinkedIn's tab row (Received | Sent; Following | Followers): each tab at least 89.9 dp with its words centred in
/// it (n20), the chosen one green over a 5 px underline, the others #404040 over a 3 px track, a hairline under the
/// row; [trailing] at its end (n19's settings).
const MnTabs({Key? key, required List<String> labels, required int index, required ValueChanged<int> onTap,
    List<Key>? tabKeys, Widget? trailing});

/// The "<N> connections" line (n02) with search and sort at its end, each drawn only with its callback, and a
/// hairline under it.
const MnListHeader({Key? key, required String text, VoidCallback? onSearch, VoidCallback? onSort,
    String searchSemanticLabel = 'Search connections', String sortSemanticLabel = 'Sort by'});

/// An empty list (n20): [art] in a 128 dp box (the groups' members picture when null; GroupArtKind.requests for
/// Received and .invited for Sent, as the website), the title, an optional sentence and action, [top] under what is
/// above. Keys: 'mn-empty', 'mn-empty-action'.
const MnEmptyState({Key? key, required String title, String? body, Widget? art, Widget? action,
    double top = MnLook.emptyTop});

/// A row with LinkedIn's spinner (key 'mn-loading').
const MnLoadingRow({Key? key, double height = 72});

/// A failed page or next page: the sentence and a "Try again" text button (keys 'mn-error', 'mn-error-retry').
const MnErrorRow({Key? key, required String message, required VoidCallback onRetry, String retryLabel = 'Try again'});
```

Words are passed in by the screens (LinkedIn's English, else the website's `community.json`); the kit's only defaults
are the pill words, "Try again", "Search connections", "Sort by" and the screen-reader sentences below.

### Screen-reader sentences

- From LinkedIn's view dumps (`n11`-`n17`), with the person's name filled in: "Invite Member P01 to connect" (the
  card's Connect) and "Remove Member P01 as a suggestion" (its X). Follow reads "Follow Member P01".
- Not captured, so the kit words them in the same manner (`MnSuggestionCard.pillSentence`, for the rows' pills too):
  "Invitation to Member P01 pending. Withdraw it", "Connected with Member P01", "Message Member P01",
  "Following Member P01. Unfollow", "Withdraw invitation to Member P01"; a row's ⋮ "More actions for Member P01".
  The circles' sentences are the screen's (`semanticLabel` is required): "Ignore Member P01's invitation",
  "Accept Member P01's invitation".
- The part of a card or row that opens the profile is one button named by the person ("Member P01, Site lead"); each
  control at its end is a separate button. A busy pill or circle reads as disabled. A tab reads as selected.

### Measured

At 2.625 px per dp; "px" is a capture pixel. Where a length was laid on whole pixels it is written px × `LiLook.refPx`.

| Piece | LinkedIn's numbers | Capture |
|---|---|---|
| Landing | side margin 32 px (12.19 dp); band 21 px (8 dp) of #E9E5DF | n11-n17 |
| Section title row | 120 px (45.71 dp); words 18 sp 600 #1A1A1A, their 56 px box 32 px down; arrow 16 dp, 12.19 dp from the end. The app draws the words at 16 sp (owner, 20 Dec 2026: "Reduce Font Size"), so its row is 43.34 dp and a wrapped title steps 20 dp | n11 |
| Card | two across, 21 px (8 dp) apart and between rows; corners 7.5 dp; 3 px edge, 9 % black | n11-n17 |
| Card cover and photo | cover 167 px (63.62 dp); photo 96 dp, 32 px from the top, no ring | n12 |
| Card words | inset 32 px; name 16 sp 600, 49 px then 53 px a line; headline 14 sp #666666, 43 px then 46 px; reason 12 sp #666666, 37 px | n13 dumps |
| Card foot | 32 px above the reason, above the pill and under it; pill 165 dp wide | n13 |
| Card X | 32 dp disc of 75 % black, 8 dp from the top and end, white 16 dp X | n11-n17 |
| Card heights | one-line name, two-line headline, reason and pill: 255.62 dp (a bare card, worked out from the same lengths: 195.43 dp) | n13 |
| Pill | 32 dp, fully rounded, 3 px edge, 14 sp 600, 32 px inside each end, 16 dp glyph 11 px before the words | home-00, n13 |
| Person row | 72 dp photo at x 16; words at x 263 px (100.19 dp), 1 px above the photo; rows step 96.8 dp; the end control 16 dp from the edge, the words stopping 32 px before it; an end pill's top 58 px (22.1 dp) under the photo's top, not centred (the circles, not captured, stay centred); the ⋮ the groups' `PersonMoreButton` (4.2 x 17.1 dp of dots, #404040, in a 48 dp box ending at the edge, the dots centred 24 dp in) | n19; LI-MEM §6.3 |
| Row words | name 16 sp 600 in 49 px; 5 px; headline 14 sp #666666, 43 px then 46 px; 10 px; sub-line 12 sp #666666, 37 px | n19 dumps |
| Row of places | 48 dp; glyph 24 dp at x 45 px; words 14 sp 600 at x 129 px; chevron 22.5 dp centred 24.5 dp from the end; count 14 sp #666666 8 dp before it | n18 |
| Tabs | each at least 236 px (89.9 dp), the words centred in it, row 48 dp; 16 sp 600, #01754F chosen over a 5 px underline, #404040 over a 3 px #E0E0E0 track; 3 px hairline under the row | n19, n20 |
| List header | 133 px (50.67 dp) and a hairline; 16 sp #666666, baseline 81 px down; search 16 dp and sort 16.3 dp, #404040, in 32 dp boxes flush with the end | n02 |
| Empty state | 128 dp picture 117 px under the tabs, its ink filling the box (336 x 336 px; the groups' drawing at 128/112 dp a unit, its shadow edge to edge, its foot on the box's foot); title 24 sp 600, baseline 142 px under the picture; sentence 14 sp #666666, baseline 99 px under the title's | n20, n19, n01 |
| Bar badge | #CC1016, 53 px (20.19 dp) tall and at least as wide; 12 sp 600 white; left edge 1 px right of the slot's middle. The app's place differs since 18 Dec 2026: n10's count sits on a bell, and over My Network's two people that place covered the second head and the open tab's line, so the app puts the red 4.5 dp inside the glyph box's right edge and 3.5 dp under the bar's top (`NavBadge.left` 19.5, `top` -3.5, Codex's place) | n10 |

Not captured, and so taken from elsewhere: the Ignore and Accept circles (40 dp in a 48 dp box, grey X and blue tick,
8 dp apart), the invitation note's box (P08's: #F3F2EF, 8 dp corners, 12 dp inside), the unread tint (messaging's
#F2F7FD), a wrapped title's or reason's second line (1.25 em), and the reason's leading face or mark (16 dp, as Home's
reason row).

### Tests and goldens

- `test/mn_kit_test.dart` (24): the heights above, the screen-reader sentences and taps, busy and selected states,
  equal card rows, an odd grid, 360 dp at text scale 1.3 with nothing overflowing, the initials, dry layout, and
  since the review an end pill's place on a row, the ⋮'s dots and the empty state's picture filling its box.
- `test/golden/mn_kit_golden_test.dart` (5), at 1080 px wide like the captures: `mn_kit_cards.png` (a missing photo
  with initials, a missing cover, a long name, Pending, Connected, busy, each reason lead), `mn_kit_rows.png` (tabs,
  invitations with a note, a tinted row, an accepted row, Connect, Pending, the list header, Message with ⋮,
  Following, Follow, Withdraw), `mn_kit_pills_places.png` (every pill, busy, expanded, the circles, rows of places),
  `mn_kit_empty.png` (empty states, the failed and loading rows) and `mn_bar_badge.png` ("3" and "99+").
- `test/bottom_nav_spacing_test.dart` and the golden `bottom_nav.png` for the bar (six tabs since the shell agent's
  pass), and `test/shell_six_tabs_test.dart` for the shell itself. Since the merge of 18 Dec 2026 also Codex's
  `test/golden/bottom_nav_golden_test.dart` (`bottom_nav_states.png`: every tab open in turn), and since the owner's
  rule of that day the Discover test that the bar lights Discover while its sheet is open (`test/discover_test.dart`).
