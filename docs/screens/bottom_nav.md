# Bottom bar

`lib/features/shell/icr_bottom_nav.dart` (`IcrBottomNav`), icons in `nav_web_icons.dart` (the website's own icons
since 23 Dec 2026, files in `assets/nav/`). Six tabs: Home, Learning, Mentorship, My Network, Jobs, Discover. White, a
hairline over it, a 3 dp line over the open tab, 90 % black for the open tab and 60 % for the rest. One constant,
`IcrBottomNav.ink`, switches those colours to ICR blue (18 Dec, below). My Network carries the red count of
invitations waiting. Forums and Marketplace are tabs of the shell with no slot in the bar (below).

## 13 Nov 2026: even spacing, outlined until selected

The owner: "Bottom navigation bar has uneven spacing some icons have the space more some small space . and the
icons before selection it should be outlined icons once selected convert it to filled and line as it is coming now."

- **Spacing.** Six equal slots put "Mentorship" and "Marketplace" 13 dp apart and "Jobs" and "Discover" 36. Each
  tab now takes the width of its own label (never less than the 24 dp glyph box, `glyphWidth`) plus an equal share of
  the spare room (`contentWidths`), so the gap between two neighbours is the same all along the bar. The slots still
  fill the bar edge to edge, so the tap areas meet. Under `minGap` (a very large font) it falls back to equal slots
  and the labels shrink to fit.
- **Glyphs.** A tab draws its outline until it is the open one, then the filled glyph. Flutter's own static pairs
  (`school_outlined`/`school_rounded`, `group_outlined`/`group_rounded`, `grid_view_outlined`/`grid_view_rounded`,
  and `storefront_*` / `forum_*` for the two tabs with no slot); the house, the briefcase and My Network's two people,
  which the app paints itself, take `filled: false` and draw the same shapes as a line (1.7 dp for the house and the
  briefcase, 1.5 dp for My Network's, as LinkedIn's). Never `material_symbols_icons` here: a release build dropped
  its glyphs (27 Oct 2026). (The glyphs were replaced on 18 Dec 2026; the outline-until-open rule stays. See below.)
- The line over the open tab is unchanged; it is as wide as the tab's slot.

## 15 Dec 2026: My Network in Marketplace's place

The owner asked first: "implement the My network in the mobile", the tab placed "as Same LinkedIn" (LinkedIn's My
Network is its middle tab). That made seven tabs for a few hours. The same day, from a screenshot of the Discover
sheet: "Remove the Marketplace from the Bottom Navigation bar and Replce it with the My Network ." So the bar is six
tabs again, and My Network is fourth, where Marketplace was.

- **Where.** `AppTab.network` is the fourth of the six tabs, labelled "My Network" (LinkedIn's word, kept in its
  case). Its page is the shell's `network` widget (`AppShell(network:)`); with none given it is the "coming soon"
  stand-in, whose website link is `/network` (`AppShell.sitePathOf`). The open tab is saved by name
  (`RestorableEnum`), so adding `network` to the enum moves no saved tab.
- **Marketplace, a tab with no slot.** `AppTab.marketplace` stays in the enum and in the shell's `IndexedStack`, exactly
  as `AppTab.forums` has since Forums left the bar: `AppShell.goToTab(context, AppTab.marketplace)` opens it, from
  the website's `/vendors` and `/services` links (`app_site_pages.dart`), the app's search (`app_search.dart`,
  "marketplace"), Home's Market Place rail (`timeline_nav.dart`, `RailKind.marketplace`) and the drawer's Marketplace
  row (`profile_drawer.dart`, which marks its row while the tab shows). While it shows no bar item is lit; its title
  bar's Back and the phone's Back go Home; Saathi leans to `/vendors`; Android's restore reopens it by name. Its glyph's
  arm stays in `_NavItem._icon`, so a slot given back draws as it did.
- **Glyph.** `NetworkIcon` (`nav_icons.dart`) paints LinkedIn's two people, 53 x 48 px at 2.625 px per dp, the larger
  figure in front on the left as in `li/network/n10-home-bar-badge`: a 1.5 dp line (the capture's strokes are 3.5-4
  px) until it is the open tab, then filled. `NetworkIconPlacement.top` (2.2 dp) puts its feet on the line the house
  and the briefcase stand on. It reads apart from Mentorship's three-person `group` glyph beside it. (Replaced on
  18 Dec 2026 by the painted family's two people: see below.)
- **One coat** (review, 18 Dec 2026). A painted glyph whose shapes meet (My Network's two people, filled or outlined,
  and the briefcase's outline) is drawn in one coat: `_oneCoat` (`nav_icons.dart`) paints the shapes opaque in a
  layer laid down at the colour's alpha, so a join is the same flat 60 % grey as the rest. Painted one over another,
  the translucent grey doubled at every join (#292929 specks; LinkedIn's glyph has none). The house is one path and
  needs none. The flat grey comes out one level lighter (#656565 for #666666), which does not show. (Since 18 Dec
  2026 every glyph is painted this way: see below.)
- **Count.** `NavBadge`: LinkedIn's #CC1016 stadium, 53 px (20.19 dp) tall and at least as wide, the number in
  Roboto 12 sp 600 white, its left edge 7.5 dp right of the slot's middle and 3.5 dp above the glyph box (`left`,
  `top`; until 18 Dec 2026 LinkedIn's 1 px and 6.15 dp, see below). Hidden at 0; above 99 it reads "99+", as the website's badge does
  (LinkedIn's capture shows two digits, "14", so a "9+" cap would hide what LinkedIn shows). It does not grow with the
  reader's text size, and the screen reader hears the tab as "My Network, 3 new invitations" ("1 new invitation"),
  `IcrBottomNav.semanticLabelOf`.
- **Where the number comes from.** `IcrBottomNav(networkBadge:)` takes a `ValueListenable<int>` (the invitations
  waiting, `GET /network/summary` → `invitationsReceived`). `AppShell(networkBadge:)` hands it to the bar and to any
  page through `AppShell.networkBadgeOf(context)`; `ShellPage` passes the same one to its own bar, so the count is the
  same on every page. The shell owns no request: whoever builds `AppShell` passes the listenable
  (`MyNetworkController.badge`, in `lib/app.dart`).
- **Fit.** The six labels stand evenly apart at 360, 390 and 412 dp, and fit at text scale 1.15 with nothing cut off,
  the badge inside My Network's slot.

## 18 Dec 2026: one painted family, and one switch for the colours

The owner asked Codex on 17 Dec 2026, in the app's folder: "Redesign the icons in the bottom bar like the premium way
possible looking odd". Codex redrew all six glyphs that day. It also changed the bar's colours, line and badge. The
My Network mix of 18 Dec takes Codex's glyphs into this bar and keeps this bar's colours, line, badge and spacing.
Codex's ICR blue stays as the other side of one switch.

Later the same day the owner set a rule for Codex's code: "If the codex code is upto claudes level doesnt break means
its okay to merge if any problem rewrite using the claude itself." Under it two more of Codex's bar choices came in:
Discover lit while its sheet is open, and its place for the red count (R8 and R1b in
`E:/ICR/session-work/2026-12-18/merge/OWNER-RULE.md`, which weighs each difference).

- **The family.** `NavIcon(glyph, color:, filled:, accent:)` with `NavGlyph` (`nav_icons.dart`): a house, an open
  book, a person with a star, two people, a briefcase and a compass. Each is painted on a 24 dp square
  (`NavIcon.extent`, which `glyphWidth` reads) with 1.7 dp round strokes, and all six share one centre line. A tab
  draws the outline until it is open, then the filled glyph, with a second tone on part of it: the book's right page,
  the mentor's star, the second person. `HouseIcon`, `BriefcaseIcon`, `NetworkIcon` and `NetworkIconPlacement` are
  gone. Learning, Mentorship and Discover no longer use Material glyphs. Forums and Marketplace have no slot and no
  painted glyph, so their Material pairs stay in `_NavItem._icon`.
- **One coat, for all six.** Each glyph is painted inside one layer laid down at the ink's alpha (`_oneCoat`). So
  LinkedIn's translucent greys stay one flat coat where shapes meet: the book's pages and spine, the briefcase's
  handle and body. Painted straight, the outlined book's spine came out #101010 in the 60 % grey. The white details
  (the house's slot, the book's spine, the briefcase's band, the compass needle) are white inside that layer, so on
  the white bar they read as cut-outs. An opaque ink skips the layer.
- **The switch.** One constant: `IcrBottomNav.ink` in `icr_bottom_nav.dart`.
  - `NavInk.linkedIn` is on (the owner's call of 27 Oct 2026). 90 % black (`0xE6000000`) for the open tab, its label
    and the line over it; 60 % black (`0x99000000`) for the rest. The second tone is a lighter grey of the same black
    (`NavIcon.greyAccentOf`): #838383 on the bar, as far from the white as Codex's light blue is (3.8 : 1).
  - `NavInk.icrBlue` is Codex's, the owner's alternative. ICR blue (`AppColors.primary`, #1D63A3) for the open tab and
    its line; slate blue-grey #546479 for the rest; a light-blue second tone (`NavIcon.blueAccentOf`: ICR blue 54 % of
    the way to `Colors.lightBlue`).
  - **To switch**, change `static const ink = NavInk.linkedIn;` to `NavInk.icrBlue` (or back). Nothing else moves: the
    1 dp #D5D5D5 hairline, the 3 dp line across the open slot, the 10 sp label, the spacing and the red count stay.
    The bar's tests read the colours from the constant and pass on either side (both were run on 18 Dec 2026). The
    one-coat test always checks LinkedIn's greys. Then re-record the images that draw the bar (listed below), each
    after opening its diff.
- **The count over the two people** (moved under the owner's rule, R1b). `NavBadge` keeps LinkedIn's #CC1016 with no
  ring and "99+" above 99; only its place changed, to Codex's: `left` 19.5 dp and `top` -3.5 dp from the glyph box.
  The red now starts 4.5 dp inside the glyph box's right edge and 3.5 dp under the bar's top, below the open tab's
  3 dp line, so the second person's head shows. The mix had kept LinkedIn's place (`left` 12.38 dp, `top` -6.15 dp),
  measured on a bell (`li/network/n10-home-bar-badge`): over the two people it covered the second head, and it
  started 0.85 dp under the bar's top, inside the open tab's line. The count sits in the glyph box's own `Clip.none`
  Stack, and a Stack clips only its own positioned children, so My Network's slot never cuts "99+" (Fit, below); no
  clip was changed. Re-recorded for it, each after a look at its diff: `bottom_nav_states.png` and `mn_bar_badge.png`.
- **Not taken from Codex's bar:** ICR blue as the default (it is the switch's other side), the 10.5 sp medium label,
  the short 26 dp line that slides, the #D72E46 badge with a white ring and its "9+" cap, and equal slots below
  350 dp (open for the owner: `docs/network/NETWORK.md`, "Open questions for the owner").
- **Discover lit while its sheet is open** (Codex's, taken under the owner's rule, R8). `AppShell` hands the bar
  `current: _discoverOpen ? AppTab.discover : _tab`, so while the Discover sheet opens or is open the bar lights
  Discover, as the website lights its open menu's tile. `_tab` stays the tab underneath: `AppShell.currentTab`, the
  restore and Back are as before, and a tap on the lit Discover still closes the sheet. The mix lit the tab under the
  sheet instead (Home in `discover_sheet.png`). Re-recorded for it after a look at its diff: `discover_sheet.png`.
- **Stand-in pages.** `AppShell`'s "coming to the app" pages for My Network and Jobs (shown only when the shell is
  given no screen for them) draw `NavIcon(NavGlyph.network)` at 1.6x and `NavIcon(NavGlyph.jobs)` at 1.45x in ICR
  blue, with the light-blue second tone.
- **Fit.** At 320 dp the six glyphs share one centre line and stay inside their slots. "99+" reaches past My Network's
  slot on the narrowest phones: at 320 dp it ends 2.4 dp past it, and 9.7 dp past it at text 1.3 (where the bar falls
  back to equal slots), drawn whole and clear of the briefcase. A tap on that bit opens Jobs. It takes over 99
  invitations on a phone narrower than about 350 dp; with text at 1.3, only where the bar falls back to equal slots
  (past at 330 dp, inside from 340 dp; measured on 18 Dec 2026). At 360 and 412 dp with text at 1.3, the labels,
  glyphs and "99+" fit inside their slots with nothing cut off. The slots follow the 13 Nov rule, so short words get
  narrow slots: at 320 dp Home is 41.6 dp wide and Jobs 38.7 dp; at 360 dp they are 48.3 and 45.4. The tap areas still
  meet edge to edge. Codex's equal slots below 350 dp (53.3 dp each at 320 dp) were not taken; that is open for the
  owner.

## 23 Dec 2026: the website's icons

The owner asked first to "copy the home Icon to the mobile from the web", then, the same day: "Copy the Web icons in
the bottom navigation bar ." So the bar now draws the icons the website's header draws, in place of the painted
family of 18 Dec.

- **The files.** `assets/nav/` holds the website's own SVGs, copied byte for byte from the portal's
  `frontend/public/header-icons` (the designer's ICR set, the files `NAV_ICON_GLYPH` in
  `components/header/navIcons.ts` names): `learning` (a screen with a play button), `mentorship` (a person with a
  star), `network` (two people), `jobs` (a briefcase) and `discover` (four circles), each an outline and a `-filled`
  twin. The website's bar has no Home tile, so it has no house; Home is the same designer's house from the pack's
  Ridepal folder (`Home.svg`, outlined and filled), where the website's bell comes from too.
- **How they are drawn.** `NavWebGlyph(icon, color:, filled:)` (`nav_web_icons.dart`, `NavWebIcon` names the six)
  draws the file at its own size (20 to 24 dp wide, 19 or 20 dp tall), centred in the 24 dp box, painted whole in the
  bar's ink (`ColorFilter.mode(ink, BlendMode.srcIn)`). That is what the website does: it paints the same file as a
  CSS mask at its own size (`maskSize: 'auto'`) in the tile's colour. flutter_svg lays the colour over the whole
  picture in one layer, so LinkedIn's translucent greys stay one flat coat where the designer's lines cross (the test
  reads the pixels).
- **Outline until open** stays (13 Nov): the outline at rest, the filled twin on the open tab, as the website fills
  the icon of the page it is on.
- **No second tone.** The website's icons are one colour, so `NavInk.accentOf` is gone and the switch sets only the
  two inks. `NavIcon.greyAccentOf` and `blueAccentOf` stay with the painted family.
- **Ready before the first screen.** An SVG is parsed off the main isolate, so a picture not yet parsed is drawn a
  frame or more late. `main()` starts `NavWebIcon.precache()` before `runApp`, so the bar never opens with an empty
  slot. A widget test's fake clock never waits for that isolate, so a test that reads the bar's pixels (the goldens
  below) calls `NavWebIcon.precache()` in its `setUpAll`. Other widget tests that draw the bar leave the icons
  unparsed and check nothing about them.
- **The painted family** (`nav_icons.dart`) stays only for the shell's two stand-in pages (18 Dec, "Stand-in pages").
- **The count** is where it was (`left` 19.5 dp, `top` -3.5 dp from the glyph box). Over the website's two people
  the red covers the right edge of the second person's head; both people still read. The website, too, puts its
  count on the icon's top-right corner (a 15 px MUI `Badge` on the icon, `HomeHeader.tsx`).
- Re-recorded, each after checking that its diff lay only on the bar's icons: `bottom_nav.png`, `home_demo.png`,
  `discover_sheet.png`, `bottom_nav_states.png`, `mn_bar_badge.png`, and the Find Mentors and Learning images listed
  below.

Images that draw the bar, to re-record after any change to it, each after a look at its diff: `bottom_nav.png`,
`home_demo.png` and `discover_sheet.png` (`test/golden/screens_golden_test.dart`); `bottom_nav_states.png`
(`test/golden/bottom_nav_golden_test.dart`, every tab open in turn, counts on two rows); `mn_bar_badge.png`
(`test/golden/mn_kit_golden_test.dart`: "3" on the open tab, "99+" on a closed one); `find_mentors_filtered.png`
(`test/golden/find_mentors_search_golden_test.dart`); eight images of
`test/golden/learning_assess_golden_test.dart` (`learning_assess_levels_bundle_both`, `_levels_capital`,
`_levels_plan`, `_levels_priced`, `_mock_bundle_credits`, `_mock_sets`, `_mock_sets_design`, `_programme_design`);
and six of `test/golden/learning_study_golden_test.dart` (`study_card_back`, `_card_front`, `_card_front_plain`,
`_deck_course_lock`, `_locked`, `_summary`).

Tests: `test/bottom_nav_spacing_test.dart` (equal gaps for the six tabs at 360, 390 and 412 dp, the glyph over its
label, the large-font fallback, outline and filled per tab, each tab's own website icon file in the bar's colours,
every file in the app at the size it is drawn, each drawn at the designer's size centred in its box, one flat coat
for every website icon in both of LinkedIn's greys (read from the pixels), My Network fourth with its website icon,
one centre line at 320 dp at text 1.0 and 1.3 with "99+" clear of the briefcase, covering only a corner of the icon
and below the open tab's line, "99+" drawn whole where it reaches past My Network's slot at 320 dp and text 1.3 (read
from the pixels), the switch's two sides, the painted family's one coat and second tones, Marketplace and Forums with
no slot and nothing lit while one is open, each item opening its own tab, the count hidden at 0 and said to the
screen reader, the six tabs at text scale 1.15 and 1.3), `test/shell_six_tabs_test.dart` (the shell's six tabs, My Network's page and count, the Mart through
`goToTab` with nothing lit, the tab restored by name, the count on a pushed page's bar) and `test/discover_test.dart`
(the bar lights Discover while its sheet is open, and the tab under it again after Back). The live role test
(`test/live/role_staff_live_test.dart`) opens the Mart with `AppShell.goToTab`, as the app's own ways in do.
