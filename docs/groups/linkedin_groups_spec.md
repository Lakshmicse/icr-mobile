# LinkedIn Android Groups: pixel spec (measured from the captures, 3 Dec 2026)

Source: `scratchpad/li/groups/*.png` plus the uiautomator dump of the same name (`*.xml`), taken on 3 Dec 2026 on an
emulator: 1080x2400 px, density 420 = 2.625 px per dp, status bar 24 dp, gesture area 24 dp, screen 411.43 x 914.29 dp,
LinkedIn 4.1.1276. The account is in no group, so every group screen is the **non-member (outsider) view**.
`scratchpad` = the research session's temporary folder, outside the repository; the captures are kept in the private
folder `E:/ICR/linkedin-captures/li/groups/`, outside every repository (GROUPS.md S6).

Companion to [`../timeline/linkedin_android_spec.md`](../timeline/linkedin_android_spec.md) (the home feed, called
"home spec" below, cited as `linkedin_android_spec.md:<line>`). Where a groups element is the same as a home element this
document says so and does not repeat the numbers; it measures only what differs.

Helper scripts (all outside the repo): `scratchpad/uix.py` (dump outline in dp), `scratchpad/px.py` (nodes with pixel
centres), `scratchpad/work/pxa.py` (colour runs, ink boxes, crops), `scratchpad/work/stem.py` / `rstem.py` (stroke widths),
`scratchpad/work/lines.py` (baselines, line pitch), `scratchpad/work/shift.py`, and new for this report in
`scratchpad/work/groups/`: `tfit.py` (text width vs Roboto sizes), `wt.py` and `auto.py` (size by width + **weight by stem
width**, run on every text node of a dump), `radius.py` / `edge_radius.py` (corner radii). Crops: `scratchpad/work/groups/crops/`
(listed in section 20).

PRIVACY: the captures show real people and real LinkedIn groups. Names, faces, headlines, post words and group names are
written here only as placeholders (`<group name>`, `<admin name>`, `<post text>` ...). Counts are written as `<N>`.

---

## 0. Conventions, and the four facts that make the groups screens different

- 1 dp = 2.625 px. A "1 dp" line renders 3 px; 8 dp = 21 px; 12.2 dp = 32 px; 16 dp = 42 px; 48 dp = 126 px.
  Positions are dp from the screen top-left unless a section says "from the card top". XML bounds are whole px, so
  "12.2 dp" in a dump is 32 px = nominal 12 dp. The group page and the post card use 12.2 dp side margins; the
  admin, suggested-group and course rows start at 16 dp; the create form uses 24 dp.
- **Dumps are trustworthy for position on these screens**: unlike the home feed (home spec §0, `linkedin_android_spec.md:10`)
  no group screen hides its top bar, so dump y = screen y. Every position was still checked against the pixels.
- Fonts: Roboto, fitted on width and cap/ascender height against the bundled static Roboto
  (`E:/ICR/icr-mobile/assets/fonts/`). **Weight was decided by stroke (stem) width**, not by width: `wt.py`/`auto.py` take
  every stroke in the x-height zone and compare the median with PIL renders of the same string. Calibrated on the home
  captures: text the home spec measured as 600 gives stem ratio 0.977-0.980 against PIL SemiBold ("Show more",
  "Recommended for you", "Show all"); blue text on white gives ~0.995 at its true weight ("Repost with thoughts" 600:
  0.994); white text on blue reads ~4 % heavy ("Repost instantly" 600: 1.042).
- Colours: hex of solid pixels; greys are black at an alpha over white, as in the home spec (`#191919`/`#1A1A1A` 90 %,
  `#404040` 75 %, `#666666` 60 %, `#B2B2B2` 30 %, `#E8E8E8` 9 %). `#191919` and `#1A1A1A` are the same ink measured on
  different glyphs; this document writes the value each element measured.
- For builders: the app already bundles Roboto 400/500/600/700 (`pubspec.yaml`, family `Roboto`), so every weight here
  is available. Remember the two Flutter facts in `../timeline/HOME_TIMELINE.md` §6: Flutter rounds each text line to a
  whole dp (so the 16.38 dp and 18.29 dp pitches below step 16-17 and 18 dp), and the Windows test host measures Roboto
  on other metrics; position text by the baselines given here and check them on the device.

**What sets the groups screens apart from the home feed (read this first):**
1. **They are LinkedIn's older view-based screens.** The top bar is a 56 dp Material toolbar with an elevation shadow,
   it never collapses, and the window behind lists is `#F4F2EE`. The home's 44 dp search bar that hides on scroll does
   not appear anywhere in Groups.
2. **Weight 500 (Roboto Medium) is everywhere**: toolbar titles (20/500), tabs (14/500), every button and pill label
   (16/500: "Join", "Discover", "Follow", "Show all", "All", "Recommended", "Add Industry"), the action-bar words
   (12/500), the sheet rows (14/500). The home spec found only 400/600/700 (`linkedin_android_spec.md:11`).
   Headings are 20/700 or 24/700. Bodies are 14/400.
3. **The post card is LinkedIn's previous card**: author name 16/700 in `#404040` (home: 16/600 `#1A1A1A`), a
   "+ Follow" text button (home post cards have none), a separate counts line (reaction faces + number on the left, "N reposts"
   on the right), a hairline, then an action bar of four equal columns with **words under 16 dp icons**. Body text has an
   18.29 dp line pitch (home 17.5). Gaps between posts are 7.6-8 dp of `#E9E5DF` (home 4 dp of `#E9E3DC`).
4. **Corners are ~7.5 dp on cards** (Discover card, link preview, callout), sheets have 16 dp corners and a 48 x 6 dp
   handle, pills are fully round and 32 dp tall inside 48 dp touch boxes.

---

## 1. Screen inventory

| Capture | Screen | State shown |
|---|---|---|
| `g02-mygroups` | Groups page, tab **Your groups** | empty state |
| `g03-requested` | Groups page, tab **Requested** | the same empty state as Your groups (pixel-identical below the tab row) |
| `g04-discover` | Groups page, tab **Discover** | two-column grid of suggested groups, scrolled to the top |
| `g05-group-outsider` | a **public** group's page, non-member | top of the page |
| `g14-group2` | another public group, non-member | top; this group has **no cover**, so LinkedIn's default cover art shows |
| `g06-group-more` | the group's "More options" sheet | over g05 |
| `g07-about`, `g08-about-end` | "About this group" page | top, and scrolled to the end |
| `g09-feed-1` ... `g09-feed-6` | the public group page scrolled down through its posts | pill bar becomes sticky from feed-2 |
| `g10-post-page` | one group post's own page | scrolled to the top |
| `g10-post-menu` | a group post's "Post options" sheet, non-member | over feed-6 |
| `g11-group-search` | the group's search screen | nothing typed |
| `g12-create`, `g12-create-1` (= `-2`) | "Create a new group" form, Public chosen | top, and scrolled |
| `g12-create-private` | the same form with Private chosen | scrolled like `-1` |
| `g15-group3`, `g15-group3-2` | a **private, listed** group's page, non-member | top, and scrolled |

Ignored as briefed: `g00-start`, `g01-sidepanel`, `g13-create-close`, `g14-private-outsider`, `tmp.xml`. `g12-create-2` is
byte-identical to `g12-create-1` in its dump and differs only in the status-bar clock pixels.

---

## 2. Chrome shared by every group screen

### 2.1 Status bar
- 0-24 dp, `#FFFFFF`, dark system icons, on every screen (same as home, `linkedin_android_spec.md:20`). Under a sheet's
  scrim it turns `#666666` like the rest of the screen (g06, g10-post-menu: rows 0-79 px solid `#666666`).

### 2.2 Toolbar (all screens)
- **56 dp tall under the status bar (24-80 dp), `#FFFFFF`, never hides.** In 6 scroll frames of the group feed
  (g09-feed-1..6) and on every other screen the toolbar is at the same place. No collapsing, no search pill.
- **Elevation shadow**, drawn over whatever is below it (it darkens the top of a group's cover image in g14):
  17 px (6.5 dp) ramp starting at y = 80.0 dp: `#E5E5E5 #E8E8E8 #EDEDED #F1F1F1 #F3F3F3 #F5F5F5 #F6F6F6 #F8F8F8 #F9F9F9
  #FAFAFA #FBFBFB #FCFCFC #FCFCFC #FDFDFD #FEFEFE #FEFEFE #FEFEFE` over white (g02 x=1060, y 210-226 px; g09-feed-1 gives
  the same ramp within 1 level). As alpha: black 10 % fading to 0.4 %. Crop: `groups-toolbar-tabs-x1.png`.
- Leading button: 56 x 56 dp touch at x = 0 (Close on the create form: at x = 4.2). Two vertical placements occur:
  - y = 24.0 dp (glyph centre y 52.0): Groups page, post page, create form.
  - y = 20.2 dp (glyph centre y 48.2): group page, About page, group search.
- Back glyph: arrow pointing left (shaft + open chevron), **`#666666`**, ink 43 x 35 px = **16.4 x 13.3 dp**, x 19.8-36.2 dp
  (centre x 28.0 dp), stroke 1.5 dp (diagonal run 5.4 px). = `LiGlyph.back`, sized so its ink is 16.4 dp wide, in
  `#666666` (the home has no toolbar back). Crop `back-arrow-x8.png`.
- Close glyph (create form): X, `#666666`, ink 39 x 39 px = 14.9 dp, centred at (32.2, 52.0) dp, stroke ~1.5 dp.
- Title (Groups page, About page, create form): **20 sp, 500, `#191919`** (create form measured `#1A1A1A`), text box
  x = 72.0 dp, baseline 59.8-60.2 dp (text vertically centred on the 56 dp bar: bar centre 52, cap centre 52.9).
  Stem check: Medium ratio 0.986-0.989, SemiBold 0.90 (so 500, not 600). Cap 'A' 38 px, ascender 'h' 40 px = 20 sp; the
  TextView is 27.0 dp = 20 sp with Android's font padding. The run measures ~3 % wider than the bundled static Roboto
  Medium at 20 sp ("About this group" 401 px vs 389; "Groups" 169 vs 164); width alone fits 20.5 sp. Use 20 sp/500 and
  judge the width on the device.
- Text action at the right (Groups page "Create", create form "Create"): a text button 88 x 48 dp, its box flush with
  the screen edge on the Groups page (x 323.4-411.4, text ink 344.4-390.5 dp, 20.9 dp from the edge) and 8.4 dp in on
  the create form (x 315.0-403.0, ink 339.0-379.4). Style differs per screen (3.1, 12.1).

### 2.3 Window background and the gesture area
- The window behind every list is **`#F4F2EE`** (LinkedIn's warm canvas). It shows (a) in the 24 dp gesture area when the
  content ends above it (g02/g03 empty state, g08 at the end of About) and (b) as the gap colour on the About page.
- Otherwise the content is drawn edge to edge **under** a transparent gesture area (g04, g05, g09, g12, g15: the list
  continues under the handle). The gesture handle itself (the dark bar at y ≈ 2366 px) is the system's, not LinkedIn's.

### 2.4 Gaps and dividers
| Where | Gap | Colour |
|---|---|---|
| Group page (public or private): between top card, About, Activity, admins, suggestions, pill bar | **8 dp (21 px)** | **`#E9E5DF`** |
| Group page: between two posts | **7.6 dp (20 px)**, probably two 4 dp card margins rounded down | `#E9E5DF` |
| About page: between section cards | 8 dp (21 px) | **`#F4F2EE`** |
| About page: before the LinkedIn Learning block | 16 dp (42 px) | `#F4F2EE` |
| Groups page (tabs) | none, white page | - |

Note the two warm greys: the group page's `#E9E5DF` is darker than the About page's `#F4F2EE`; the home feed uses
`#E9E3DC` (`linkedin_android_spec.md:51`), a third value, and only 4 dp.

Dividers are **1 dp (3 px) `#E8E8E8`** unless stated. Insets: full width above a card footer ("Show all",
"Show N more admins", "Show all recommendations") and under the pill bar; 12.2 dp both sides between the parts of a
post (under the pinned row, between counts line and action bar); from 64 dp to the right edge between admin rows and
between suggested-group rows; from 137.9 dp to the right edge between course rows. The Groups-page tab divider is the one
exception: **`#DFDEDA`** (warm), full width.

### 2.5 Bottom-sheet shell (group "More options" sheet g06, post "Post options" sheet g10-post-menu)
- Scrim black 60 % (`#666666` over white), covering the status bar too.
- Sheet `#FFFFFF`, **top corners 16 dp** (edge fit 41.0 px, rms 0.15 px; the same fit reads the home's 28 dp menu sheet as
  27.6 dp). The sheet ends above the 24 dp gesture area (sheet bottom 890.3 dp), where the scrim shows.
- Grip bar **48 dp** (`bottom_sheet_grip_bar`, content-desc "Bottom Sheet Control Bar, Double Tap to Dismiss"); its
  handle is **48 x 6.1 dp (126 x 16 px), `#191919`, fully rounded ends**, top 20.95 dp below the sheet top (centred in
  the bar). Home sheets: a 48 x 4 dp handle in a 24 dp bar (`linkedin_android_spec.md:177-181`). Crop `sheet-handle-x8.png`.
- Rows 48 dp (home 48.4), then 24 dp of white below the last row (32 dp in g10-post-menu, which adds 8 dp of list
  padding). The row anatomy differs between the two sheets: see 7 and 10.

---

## 3. Groups page (g02 Your groups, g03 Requested, g04 Discover)

Reached from LinkedIn's side panel ("Groups"). Content-desc of the list: "Groups list".

### 3.1 Toolbar
- Back (the y 24.0 dp variant), title **"Groups"** 20/500 `#191919`, ink x 72.8-137.5 dp, baseline 60.19 dp.
- **"Create"** text button (content-desc "Create a new group"): **16 sp, 500, `#404040`** (stem: Medium 0.976, SemiBold
  0.890), ink 344.4-390.5 x 46.1-58.3 dp, baseline 57.90 dp, no border, no fill. Opens the create form (section 12).

### 3.2 Tabs row (`group_list_pager_tab_layout`, 80.0-128.0 dp)
- Three tabs, **left-aligned and content-sized** (a scrollable TabLayout), each = label + 12.2 dp padding each side:
  "Your groups" x 0-101.3, "Requested" 101.3-193.1, "Discover" 193.1-272.0 dp. Height 48 dp.
- Labels **14 sp, 500**: selected **`#01754F`** (LinkedIn green), others **`#404040`**. Text box at tab left + 12.2 dp;
  baseline 109.3-109.7 dp (cap centre 104.5 = row centre 104). Stems: Medium 0.966-0.981.
- Selected indicator: **2 dp (5 px) `#01754F`**, the full tab width, at 126.1-128.0 dp, sitting on the divider.
- Divider under the row: 1 dp (3 px) **`#DFDEDA`**, full width, 128.0-129.1 dp.
- Content-descs: "Your groups, Tab 1 of 3", "Requested, Tab 2 of 3", "Discover, Tab 3 of 3".
- Compare the home Reactions-sheet tabs (`linkedin_android_spec.md:220-222`): same green and 2 dp underline, but those
  labels are 16/600 and their divider is `#E8E8E8`; these are 14/500 on a warm `#DFDEDA` divider.
- The pager below (129.1-914.3 dp) also swipes between the tabs.

### 3.3 Empty state (Your groups and Requested are identical)
LinkedIn shows the **same** "discover" empty state on both tabs (no "no requests" wording in this build).
- Container 304 dp wide (x 53.7-357.7), centred horizontally; the block sits ~12 dp above the viewport's vertical
  centre (container y 319.6-675.8 dp in a 129.1-890.3 viewport).
- Illustration **128 x 128 dp** at (141.7, 351.6): LinkedIn's spot art (a person on a chair with a tablet, a desk with a
  monitor, a plant and a dog). ICR draws its own.
- Title **"Discover groups"**: **24 sp, 700, `#191919`** (stem: Bold 0.995), centred, baseline 521.52 dp (title box
  16 dp below the image box).
- Description **"Discover trusted groups that share and support your goals."**: **14 sp, 400, `#666666`**, centred,
  wraps to 2 lines inside 304 dp, baselines 559.24 / 575.62 dp (**pitch 16.38 dp = natural line, no extra spacing**).
- Button **"Discover"**: outlined pill **88 x 32 dp** (x 161.5-249.5, y 603.8-635.8 dp) inside a 48 dp touch box,
  border **1 dp (3 px) `#0A66C2`**, fill white, label **16 sp, 500, `#0A66C2`** centred (baseline 625.9 dp; stem
  Medium 0.994 on blue = 500). Switches to the Discover tab.
- Below the content the window shows `#F4F2EE` in the gesture area.

### 3.4 Discover tab: grid of suggested groups (g04)
- `GridView`, **2 columns**, cards **189.7 x 222.5 dp** (the second column 189.3 wide), column 1 at x 12.2, column 2 at
  x 209.9 dp: **12.2 dp outer margins, 8 dp gaps** between columns and between rows; first row top 141.3 dp (12.2 dp
  below the tab divider); row pitch 230.5 dp. Page background white. Scrolls vertically.
- **Card**: `#FFFFFF`, corner radius **≈ 7.5 dp** (border centre line fits 17.4-18.3 px, outer edge ≈ 19.5 px), a
  **1 dp `#E8E8E8` edge** (2 px solid) and a soft elevation shadow outside it: sides 4-5 px `#E4E4E4 → #FEFEFE`, bottom
  6 px `#DDDDDD #EAEAEA #F2F2F2 #F8F8F8 #FCFCFC #FEFEFE` (≈ 1-2 dp elevation). Crops `discover-card1-x2.png`,
  `discover-corner-tl-x10.png`, `discover-corner-bl-x10.png`. The whole card is one tap target (opens the group).
- Card anatomy, **dp from the card's top-left**:

```
0     cover strip 62.1 dp tall, full card width, clipped by the card's top corners (group cover, centre-cropped;
      LinkedIn's default cover art when the group has none, see 3.5)
4.2   dismiss button: 24 dp circle at x 161.5 (4.2 dp from the card's right edge), 48 dp touch box in the corner
12.2  logo 96 x 96 dp, centred (x 46.8), inside a 1 dp frame of black ~8 % (renders #E8E8E8 on white,
      #C9BED6 over the lavender cover); square corners; overlaps the cover by 49.9 dp
116.2 name box (21.7 dp): baseline 133.4
145.9 member-count box (16.4 dp): baseline 158.9
178.3 Join pill top (touch box 170.3-218.3)
210.3 Join pill bottom
222.5 card bottom (12.2 dp below the pill)
```

  - **Dismiss**: circle fill **black ≈ 66 %** (`#514F54` over `#E7E0F0`, `#423B4A` over `#B9A7D0`), white X glyph
    28 x 28 px (10.7 dp), 1.5 dp strokes, round ends. Content-desc "Dismiss this suggestion". Crop `dismiss-x-x8.png`.
  - **Name**: **16 sp, 500, `#1A1A1A`**, one line, centred, ellipsis "…" at the end; its box is 177.5 dp wide (card
    width − 6.1 dp each side), so a cut name's ink is narrower (152.7 dp in card 1).
  - **Member count**: "<N> members" (comma thousands, e.g. "1,234,567 members"), **12 sp, 400, `#666666`**, centred.
  - **Join**: outlined pill **165.3 x 32 dp** at x 12.2 (12.2 dp inset both sides), border 1 dp `#0A66C2`, label
    **"Join" 16 sp, 500, `#0A66C2`** centred (baseline 200.8 dp from the card top). Content-desc "Join".
- One screen shows 6 full cards plus the next row's covers; no section title, no "see all".

### 3.5 LinkedIn's default group art (no cover, no logo)
- **Default cover** (g14 full width, g04 card 1, g12 form): left half **`#D8CAE8`**, right half **`#E7E0F0`**, split at
  50 % of the width, with two **`#BBA9D2`** discs whose diameter equals the cover height: one centred at ≈ 69 % of the width
  (x 616-870 px of 1080 on the middle row), one cut by the right edge (from ≈ 88 %). Flat colours, no gradient.
- **Default logo** (create form, content-desc "Group logo image is not set"): `#E6E3DD` background with grey-blue
  overlapping round shapes in rows (`#778FA5`, `#9DB3C7`, `#57687B`), the palette of LinkedIn's ghost member avatar
  (`linkedin_android_spec.md:327`). ICR should draw its own defaults rather than copy this art.

---

## 4. A public group's page, non-member (g05, g14, g09-feed-1..6)

One scrolling page (`main_content`, with pull-to-refresh) under the fixed toolbar: top card, About card, the feed
filter pills, then the group's posts. Order and y positions (g05, dp):

```
24-80     toolbar: back + in-group search field (4.1)
80-182.9  cover 102.9 dp (= width / 4)                       } top card (4.2)
142.1-224 logo 81.9 dp, overlapping the cover by 40.8 dp      }
232-264.4 group name (24/700)                                 }
268.6-288 type line "Public group • <N> members"              }
292.2-344.4 Join pill + round "more" button row               }
344.4-352.4 gap 8 dp #E9E5DF
352.4-517.4 About card (4.3)
517.4-525.3 gap 8 dp #E9E5DF
525.3-573.3 pills "All" / "Recommended" (4.4); divider 1 dp #E8E8E8 at 573.3
574.5-...  posts (section 5), 7.6 dp #E9E5DF between posts
           sticky "Join group" footer once the top card's Join has scrolled away (4.6)
```

### 4.1 Toolbar with the in-group search field
- Back at the y 20.2 dp placement (glyph centre 48.2 dp).
- The rest of the bar is a **search field look-alike** (`groups_search_bar`, one tap target 331.4 x 33.1 dp at (72.0, 35.4)):
  - magnifier glyph **`#666666`**, ink 52 x 50 px = 19.8 x 19.0 dp at x 78.1-97.9, y 37.7-56.6 dp (round lens with a
    handle to the bottom right; compare the home's 13.3 dp `#404040` search glyph, `linkedin_android_spec.md:28`);
  - text **"Search for posts in <group name>"**: **16 sp, 400, `#191919`** (dark, not a grey hint), starting x 101.0 dp,
    baseline 53.71 dp, one line, ellipsis "…" at the end when long;
  - an **underline 1 dp (3 px) `#666666`**, x 72.0-403.4 dp, y 67.4-68.6 dp (a Material text-field line, not a pill).
- Tap opens the group search screen (section 11).
- **Private group, non-member (g15)**: the field shows only **"<group name>"** (no "Search for posts in" prefix),
  still with the magnifier and underline, ellipsized ("<group name start>…").

### 4.2 Top card
- **Cover**: full width x 102.9 dp (270 px; 4:1), centre-cropped image, square corners, content-desc
  "<group name> group cover image", tappable (opens the image). Default art when none (3.5).
- **Logo**: **81.9 dp square** (215 px) at x 12.2, y 142.1 dp, i.e. its top 62.1 dp into the cover and its lower half below
  it. **White backing square, the image fitted inside** (a wide logo is letterboxed on white, g15), **no border, no
  radius**. Content-desc "<group name> group logo", tappable.
- **Name**: **24 sp, 700, `#191919`** (stem: Bold 0.995-1.004), box x 12.2, top 232.0 dp (8 dp under the logo), width
  387 dp; baseline 257.52 dp; wraps (2 lines in g15, baselines 257.52 / 285.71: pitch 28.19 dp = natural 24 sp line).
- **Type line** (one Button, clickable; probably opens About or the member list, not tested), 19.4 dp box at y 268.6,
  baseline 283.81 dp (311.62 with a 2-line name):
  - people glyph: **three heads**, the middle one taller, outline on a base line, **`#404040`**, ink 42 x 26 px =
    16.0 x 9.9 dp at x 12.2-28.2 dp. Crop `typeline-icon-x8.png`.
  - **"Public group"** **14 sp, 500, `#191919`** (ink from x 33.1 dp); then " • " (bullet 3 dp, `#191919`); then
    **"<N> members"** **14 sp, 400, `#191919`**. Private listed group: **"Private Listed • <N> members"**.
- 4.2 dp spacer (`groups_top_card_guideline`), then the button row (292.2-344.4 dp):
  - **Join**: filled pill **`#0A66C2`**, **32 dp tall** (y 300.2-332.2), x 12.2-354.7 dp (fills the row up to the round
    button, 12.5 dp before it), fully rounded, **with an elevation shadow** (above: 4 px `#FEFEFE → #F3F3F3`; below:
    11 px `#DADADA #E3E3E3 #E9E9E9 #EEEEEE #F2F2F2 #F5F5F5 #F8F8F8 #FAFAFA #FCFCFC #FDFDFD #FEFEFE`; sides 10 px
    `#FEFEFE → #E2E2E2`; ≈ 2 dp elevation). Label: white **"+"** glyph 12.95 dp (34 px) square, 1.5 dp strokes
    (= `LiGlyph.plus`), at x 157.3-170.3, then 5.7 dp, then **"Join" 16 sp, 500, white** (x 176.0-205.7, baseline
    322.67 dp; stem: Medium 1.040 against the white-on-blue calibration of 1.042 at the true weight). Content-desc
    "Join group". The pair sits ~2 dp left of the pill centre.
  - **More**: **32 dp circle**, outline **1 dp (3 px) `#404040`**, no fill, x 367.2-399.2 dp, y 300.2-332.2; inside,
    three dots in a row ("•••"), **`#404040`**, each 3 dp (7-8 px), 4.8 dp apart centre to centre. Touch 48 dp at
    (359.2, 292.2). Content-desc "More options". Opens the sheet in section 7.
  - Row bottom padding 4.2 dp, then the 8 dp gap.

### 4.3 About card (on the group page)
- Card 352.4-517.4 dp (165.0 dp), white:
  - title **"About this group"** **20 sp, 700, `#191919`**, box (12.2, 364.6) (12.2 dp top padding), baseline 386.29 dp.
  - body = the group's description, **14 sp, 400, `#1A1A1A`**, box x 12.2, top 403.8, width 387 dp; **at most 3 lines**,
    line pitch **16.38 dp** (natural; no extra spacing), baselines 419.05 / 435.43 / 451.81; overflow ends with **"…"**
    appended to the last visible character (g05 "…details.…" where the cut fell on a paragraph end; g15 "…shar…"
    mid-word). The description's own line breaks are kept.
  - divider 1 dp `#E8E8E8` **full width** at 468.2 dp (12.2 dp below the body box).
  - footer button **"Show all" + arrow**, row 469.3-517.3 (48 dp), content-desc "Show all information about this group":
    "Show all" **16 sp, 500, `#0A66C2`** (ink 174.9-233.5, baseline 499.43 dp), then 7.2 dp, then a right arrow glyph
    (shaft + chevron) **`#0A66C2`** 12.6 x 9.9 dp (ink 240.8-253.3). **The words are centred on the screen** (their ink
    centre 204.2 vs 205.7) **and the arrow hangs after them**, so the pair as a whole sits 8 dp right of centre. Opens
    the About page (section 8).
  - Compare the home module footer "Show all" (`linkedin_android_spec.md:168`): 14/600 `#404040` with a `#404040`
    arrow; here it is blue, 16/500.

### 4.4 Feed filter pills ("All" / "Recommended")
- Row 48 dp (525.3-573.3 in g05) on white, then a **full-width 1 dp `#E8E8E8` divider**.
- Two pills, **32 dp tall** (8 dp from the row top), fully rounded, label 16 sp, 500, horizontal padding ≈ 12 dp:
  - **"All"** (selected): fill **`#01754F`**, label **white**, pill x 14.5-57.9 dp (43.4 dp) inside a 48 dp touch box at
    x 12.2 (the box is a minimum width, the pill is inset 2.3 dp). Content-desc "View all group posts".
  - **"Recommended"**: fill white, outline **1 dp (3 px) `#B2B2B2`**, label **`#404040`**, pill x 68.2-201.1 dp
    (133 dp). Content-desc "View recommended group posts".
  - Gap between the touch boxes 8 dp (between the visible pills 10.3 dp).
  - The selected state is a fill swap (green fill + white text vs white fill + grey outline); no checkmark.
  - Crop `pills-x2.png`.
- **Sticky**: when the page scrolls, the pill row stops under the toolbar and stays there (g09-feed-2..6: pills at
  80.0-128.0 dp, divider at 128.0, the toolbar's shadow falling on the pill row; the posts scroll under it). In feed-1 it
  has not reached the top yet (at 94.5 dp, with the last 6.5 dp of the "Show all" row and the gap above it).
- Home has no counterpart (the home feed's "Sort by" is a menu); the closest is the composer's pill shapes.

### 4.5 Post list
- RecyclerView "News feed". The first post starts right under the pill divider (no gap); posts are separated by
  **7.6 dp (20 px) of `#E9E5DF`**; cards are full width, white, no radius, no border, no shadow (like home).
- The first post was **pinned** in both public groups ("Pinned by admin", 5.1).
- Under "All", after the pinned post the ages run 1yr, 2yr, 2yr, 2yr ... (newest first as far as these coarse ages
  show; "Recommended" was not captured).
- All 14 captured group posts were text + link preview or text only; no image, video, document, poll or repost appeared. (A picture post and a repost with words were later captured as a member: LI-MEM §10.7.)
- **No comment counts appear anywhere** in the 14 posts while repost counts do ("<N> reposts", "1 repost"): LinkedIn seems
  to hide comments from non-members (INFERRED, consistent with the post page's notice in 9.3).

### 4.6 Guest sticky footer ("Join group to …")
- Appears only **after scrolling** (absent at the top of the page in g05, g14, g15; present in g09-feed-1..6 and
  g15-group3-2, i.e. once the top card's Join pill is off screen; the exact trigger was not captured). It stays fixed
  above the gesture area while the list scrolls under it.
- Geometry (dp): divider **1 dp `#E8E8E8` full width** at 833.9; white container 833.9-890.3 (**56.4 dp**); below it the
  24 dp gesture area is transparent (posts visible).
  - group logo **32 x 32 dp** at (12.2, 846.1) (square, fitted; a wide logo is letterboxed);
  - text **14 sp, 400, `#1A1A1A`**, box x 52.2-303.2 dp (251 dp), up to 2 lines, baselines 859.43 / 875.81 (pitch 16.38);
    public group: **"Join group to receive updates, add comments and create posts."**; private group:
    **"Join group to see what members are talking about."**
  - **Join** pill **88 x 32 dp**, x 311.2-399.2, y 846.1-878.1 dp, fill `#0A66C2`, shadow (below 17 px
    `#CACACA → #FEFEFE`, right 9 px: a stronger elevation than the top card's Join), white "+" 12.95 dp at
    x 324.6-337.5 + "Join" 16 sp, 500, white at x 350.1-379.8 (baseline 868.57). Content-desc "Join group".
- The whole footer is one tap target too (`groups_entity_guest_sticky_footer_container` clickable).

### 4.7 Scroll behaviour summary
- Toolbar: fixed, never hides (contrast the home bar, which hides on scroll, `linkedin_android_spec.md:41`).
- Top card and About card scroll away; the pill row then sticks under the toolbar.
- Guest footer appears once scrolled, fixed at the bottom.
- Pull-to-refresh on the page (`groups_feed_swipe_refresh_layout`), not exercised.

---

## 5. Group post card (non-member view) and how it differs from the home card

Reference: the second post in g09-feed-1 (card top 510.48 dp = 1340 px) and the pinned first post (card top 143.6 dp).
Full-card crop: `group-card-full-feed1.png`; header crops `group-post-header-x1.png`, `group-post-header-verified-x1.png`.

```
dp from the card top (regular post)      pinned post adds a 39.6 dp "Pinned by admin" row + 1.1 dp divider on top,
0      card top (white)                   and its actor block is 64 dp with the avatar at +8 (see 5.1)
0      "+ Follow" text button box at x 279.6 (91.8 x 46.1 dp)
4.2    "Post options" ⋮ box 40 dp at x 371.4
12.2   avatar 48 dp circle at x 12.2 (T = avatar top)
       text column x 68.2: name (baseline T+14.86) | headline (T+31.62) | badge/time line (T+48.0)
72.0   end of the actor block = body block top
       body: first baseline +19.43, pitch 18.29, max 3 rows + "… more"
       link preview (bordered, 96.4 dp) 12.6 dp below the last baseline
       counts line 44.2 dp (faces + count left, "N reposts" right)
       divider 1 dp #E8E8E8 inset 12.2 dp both sides
       action bar 44.2 dp (Like | Comment | Repost | Send, icon over word)
end    card bottom -> 7.6 dp #E9E5DF gap
```

### 5.1 "Pinned by admin" row (pinned post only)
- Row **39.6 dp**, full width: push-pin glyph (head with concave sides, a base bar, a needle down; outline 1.5 dp)
  **`#666666`**, ink 17.1 x 21.3 dp at x 15.6-32.4 dp (a 24 dp icon at x ≈ 12), vertically centred; text
  **"Pinned by admin"** **14 sp, 400, `#1A1A1A`** at x 45.3 dp, baseline row top + 25.16 dp; at the right the post's
  **⋮** (`feed_header_control_dropdown`, content-desc "Post options", 40 x 39.6 dp at x 371.4): three dots, `#404040`,
  each 3 dp (8 px), 4.76 dp pitch, column x 390.1-393.1 dp, centred on the row. Crop `pin-x8.png`.
- Divider 1 dp `#E8E8E8` inset 12.2 dp both sides under the row.
- Then the actor block is **64 dp** (avatar top = block top + 8 dp, not 12.2) and has no ⋮ of its own (the row above holds
  it), so "+ Follow" sits at the far right (box x 319.6, glyph 333.3).
- Home counterpart: the "line above a post" (40 dp row, 24 dp photo, 12 sp words; `../timeline/HOME_TIMELINE.md` §6,
  `LiLook.contextRow` 40). Here the words are 14 sp and the icon is a pin.

### 5.2 Actor header
- **Avatar 48 dp circle** at x 12.2, top = card top + 12.2 dp (same as home). Content-desc "View <name>’s  graphic link".
- Text column x **68.2 dp**; its right limit is the Follow button (column 203.4 dp wide when the ⋮ is present, 243.4 dp on
  the pinned post).
- **Name**: **16 sp, 700, `#404040`** (stem: Bold 1.030, SemiBold 1.123; darkest pixels `#404040` on three different
  names). Baseline T + 14.86 dp (39 px, same as home). Home: 16/600 `#1A1A1A`.
- **Verified badge** (when present): shield-with-check outline, `#404040`, 14.1 x 14.5 dp, ~5 dp after the name
  (same art as home, `linkedin_android_spec.md:86`). Name content-desc "<name>, Verified • 3rd+".
- **Degree**: " • 3rd+" **12 sp, 400, `#666666`**, bullet 2.7 dp, **on the name's baseline** (home: centred on the row,
  1.6 dp higher).
- **Headline**: **12 sp, 400, `#666666`**, 1 line, ends with " …" (word-cut plus ellipsis), baseline T + 31.62 dp
  (16.76 dp below the name; home T + 29.7).
- **Third line** (`feed_actor_secondary_headline`), baseline T + 48.0 dp (16.38 below the headline; home time row
  T + 45.7):
  - post by a **group admin**: filled **star** `#56687A` (14.5 dp) + **"Admin" 12 sp, 700, `#56687A`** (the role badge),
    then " • ", then an empty ~4 dp gap, then "Admin" again in 12/400 `#666666`, then " • 2yr • " and the audience globe.
    Content-desc "Admin • 2 years ago • Visible to anyone on or off LinkedIn" (the second "Admin" is LinkedIn's own
    duplication; ICR should draw the badge once). Crop `admin-line-x4.png`.
  - edited post: "... • 2yr • Edited • " + globe.
  - other members: "1yr • " + globe.
  - time format "2yr", "1yr", "9mo", "1mo" (content-desc "2 years ago").
  - **globe**: filled continents in a ring, **9.1 dp (24 px), `#666666`** (home: 13.7 dp `#404040`).
- **"+ Follow"** text button (no border, no fill): "+" glyph **`#0A66C2`** 12.95 dp (1.5 dp strokes) then 7.2 dp, then
  **"Follow" 16 sp, 500, `#0A66C2`** (stem Medium 0.994). Text baseline T + 17.1 dp (2.3 dp below the name baseline).
  Position: with a ⋮, box x 279.6-371.4 dp (glyph 293.3-306.3, text 313.5-359.3); on the pinned post box x 319.6-411.4
  (glyph 333.3-346.3, text 353.5-399.2, i.e. 12.2 dp from the edge). Touch box 91.8 x 46.1 dp from the card top
  (91.8 x 37.7 from the actor block top on the pinned post).
  Home post cards have no Follow at all; the home's Follow is an outlined 14/600 pill in modules
  (`linkedin_android_spec.md:154`) and a 14/600 blue link on comments (`linkedin_android_spec.md:208`).
- **⋮ "Post options"** (regular posts): 40 x 40 dp box at (371.4, card top + 4.2); dots `#404040`, 3 dp each, pitch
  4.76 dp, column x 390.1-393.1, from card top + 18.3 to + 30.5 dp. **There is no hide (X) button** (home has ⋮ and X).

### 5.3 Body text
- **14 sp, 400, `#1A1A1A`** (cap 26 px), text box x 12.2 dp, full width minus 12.2 dp each side.
- **Line pitch 18.29 dp (48 px) = 1.306 em** (home 17.5 dp = 1.25 em). A blank line takes one full pitch.
- **First baseline = body block top + 19.43 dp** (51 px). Body block top = actor block bottom.
- Bottom: last baseline + **12.6 dp** (33 px) = top of a link preview; last baseline + **8.4 dp** (22 px) = top of the
  counts line when nothing follows.
- **Truncation**: 3 rows (a blank row counts), then **"…" + space + "more"**: here **both the "…" and "more" are
  `#666666`** (home keeps "…" in `#1A1A1A`, `linkedin_android_spec.md:109`); "more" 14/400 `#666666`.
- Links, URLs (`https://lnkd.in/...`) and hashtags: **14 sp, 700, `#0A66C2`** (same as home).
- On the post's own page the whole text shows (no "more").

### 5.4 Link preview (article card)

> Note (3 Dec 2026): the member captures measure this thumbnail's view at 108.2 x 71-72 dp (LI-MEM check, m12-2 and
> m12-3), so its width may follow the linked picture. ICR's cards draw no link previews (the website links the
> address in the words), so the app builds none. A group post with a picture and a repost with words are measured
> in `linkedin_groups_member_spec.md` §10.7.
- Bordered box x **12.2-399.2 dp**, **1 dp `#E8E8E8`** (2 px solid plus anti-aliasing), radius **≈ 7.5 dp** (centre line
  18.7 px), white. Height **96.4 dp** with a thumbnail (12.2 + 72 + 12.2), **64.4 dp** without one (12.2 + 40 + 12.2).
  Whole box is one tap target (opens the link).
- **Thumbnail 128 x 72 dp** (16:9) at x 24.0 (11.8 dp inside the border), y +12.2, centre-cropped, corner radius
  **≈ 7 dp** (18.5 px).
- Text column x 164.2 dp (12.2 dp after the thumbnail) to 387.4 (12.2 dp right padding), **vertically centred** in the box:
  - title **14 sp, 500, `#191919`**, up to 2 lines, pitch 16.38 dp;
  - the link's domain ("<domain>.com") **12 sp, 400, `#666666`**, baseline 21.33 dp below the title's last baseline.
- Without a thumbnail the text column starts at x 24.0 dp (the title then runs to the right padding, one line seen).
- Crops `embed-corner-tl-x8.png`, `embed-img-corner-x10.png`.

### 5.5 Counts line
- **44.2 dp**, white, between the content and the action bar (home has no counts line: the counts sit inside the bar,
  `linkedin_android_spec.md:123`).
- Left (`feed_conversations_reactions_count`, a 137.1 dp tap target, content-desc "<N> reactions"; full width when
  there are no reposts): **reaction faces** starting at x 12.95 dp, then the total **"<N>"**.
  - faces: the same art as home (`linkedin_android_spec.md:132-133`): visible disc 14.5 dp + white ring (16 dp), **step
    12 dp**, later faces drawn on top, at most 3, most-used first. Cluster width 14.5 / 26.7 / 38.5 dp for 1 / 2 / 3 faces.
    Vertically centred on the row. Crop `faces-groups-x6.png`.
  - count **14 sp, 400, `#666666`**, 5.7 dp after the cluster, digits centred on the row (baseline row top + 27.4 dp).
    Home: 14/600 `#404040` beside the like icon.
- Right (`feed_conversations_comments_views_count`, 274.3 dp tap target): **"<N> reposts"** / **"1 repost"**,
  **14 sp, 400, `#666666`**, right-aligned to 399.2 dp (12.2 dp margin), same baseline. Absent when 0.
- Then a **1 dp `#E8E8E8` divider inset 12.2 dp** both sides.

### 5.6 Action bar with words
- **44.2 dp**, **four equal columns of 102.9 dp** (the full width / 4), each one button: **Like, Comment, Repost, Send**.
  Content-descs "Like", "Comment", "Repost", "Send" (home's Like: "Reaction button state: no reaction").
- Each column: **icon** in a 16 dp box centred horizontally, top = bar top + 5.7 dp (glyph ink ~14-15 dp: like 36 x 39 px,
  comment 36 x 35, repost 32 x 40, send 39 x 39); then the **word** centred below, **12 sp, 500, `#404040`**, baseline =
  bar top + 34.6 dp. Glyphs are the home's outline shapes (thumbs-up, round speech bubble, two-arrow loop, paper
  plane), stroke 1.5 dp (3.94 px), **`#404040`**, drawn at ~15 dp instead of 20 (= `LiIcon(..., size: 16)`).
  Crops `group-actionbar-x1.png`, `group-action-icons-x3.png`.
- **Comment is disabled for a non-member**: icon and word **`#C6C6C6`** (= `#404040` at 30 %); not clickable in the feed
  (on the post page it is clickable but still drawn grey, see 9).
- No counts in the bar, no faces in the bar.
- Home: content-width items, left-aligned, 20 dp icons with counts beside them, no words, faces at the right end
  (`linkedin_android_spec.md:122-133`).

### 5.7 Group card vs home card at a glance
| Part | Home card (home spec §3) | Group card |
|---|---|---|
| Line above the post | context row (who reacted), 12 sp | "Pinned by admin" row, pin icon, 14 sp, with the ⋮ |
| Author name | 16/600 `#1A1A1A` | **16/700 `#404040`** |
| Degree | centred on the name row | on the name baseline |
| Headline baseline | T + 29.7 dp | T + 31.6 dp |
| Third line | "20h • " + 13.7 dp `#404040` globe | role badge (★ Admin, `#56687A`) • time • (Edited •) 9.1 dp `#666666` globe |
| Follow | outlined pill / none | "+ Follow" text button, 16/500 blue |
| Corner buttons | ⋮ and X (hide) | ⋮ only |
| Body pitch | 17.5 dp | 18.29 dp |
| "…" colour | `#1A1A1A` | `#666666` |
| Counts | in the bar, 14/600 `#404040`, faces at the right | separate 44.2 dp line: faces + 14/400 `#666666` count left, "N reposts" right |
| Action bar | 4 content-width items, 20 dp icons + counts | 4 equal columns, 16 dp icons over 12/500 words |
| Gap between posts | 4 dp `#E9E3DC` | 7.6 dp `#E9E5DF` |
| Non-member | n/a | Comment greyed (`#C6C6C6`) |

---

## 6. A private (listed) group's page, non-member (g15-group3, g15-group3-2)

A non-member of a private group sees **no posts and no filter pills**. The page is a list of cards
(`groups_guest_recycler_view`) separated by 8 dp `#E9E5DF` gaps. y positions from g15 (dp):

```
24-80        toolbar: back + field showing just "<group name>…" (4.1)
80-372.2     top card: cover, logo, 2-line name (baselines 257.52 / 285.71), type line "Private Listed • <N> members"
             (baseline 311.62), Join pill 328.0-360.0 + round more button
372.2-380.2  gap
380.2-462.1  Activity card
470.1-635.1  About card (same component as 4.3: title, 3-line body with "…", full-width divider, "Show all →")
643.0-955.8  Group admins card (3 rows + "Show <N> more admins")
             gap, then "Groups you might be interested in" card (g15-group3-2)
             guest footer "Join group to see what members are talking about." once scrolled (4.6)
```

### 6.1 Activity card
- Header **"Activity"** **20 sp, 700, `#191919`** at x 12.2, baseline card top + 33.1 dp (413.33 in g15).
- Row: two-people glyph (a larger person and a smaller one behind it, outline 1.5 dp) **`#56687A`**, ink 14.5 x 13.7 dp at
  x 12.95-27.4 dp; then **"+<N> members in the last week"** **14 sp, 400, `#191919`** at x 32.0 dp, baseline card top +
  65.9 dp. Card bottom = row baseline + 16 dp. Crop `activity-icon-x8.png`.
- The same card appears on the About page (8.3).

### 6.2 Group admins card (also on the About page, 8.6)
- Header **"Group admins"** **20 sp, 700, `#191919`**, x 12.2, baseline header top + 33.9 dp (header box 51.4 dp tall).
- **Admin row** (`groups_info_admin_list_item`, one tap target = the profile; content-desc "<name>, Owner, <headline>"):
  73.9 dp with a 2-line subtitle, 64.4 dp with 1 line. Inside, the lockup starts 4.2 dp below the row top:
  - photo: **40 dp box at x 16.0**, the visible circle **36 dp** (x 17.9-53.7), centred in the box. Ghost avatar =
    `#E6E3DD` disc with the `#778FA5`/`#9DB3C7` silhouette (as home).
  - name **16 sp, 500, `#000000`** (pure black; stem Medium 0.973-0.983) at x 64.0, baseline lockup top + 17.5 dp.
  - role chip right after the name (4.9 dp gap): **"Owner"** / **"Manager"**, fill **`#E8E8E8`**, radius **4 dp**, height
    19.4 dp (top = lockup top + 1.2), horizontal padding ≈ 4.5 dp, text **14 sp, 500, `#171717`**. Crop
    `owner-chip-x8.png`. (Home "Author" chip: same fill and radius, but 14/400 `#3A3A3A`, 8 dp padding, 16.4 dp tall.)
  - subtitle (the person's headline) **14 sp, 400, `#000000`**, up to 2 lines, first baseline 19.4 dp below the name's,
    pitch 16.38 dp, width to 343.2 dp.
  - **message button**: **32 dp circle, outline 1 dp `#404040`**, paper-plane glyph (`LiGlyph.send` shape, `#404040`,
    ≈ 14.5 dp) centred; circle centre (379.4, lockup top + 24) dp; touch box 48 dp at x 355.4. Content-desc "Message".
    Crop `admin-message-x6.png`.
  - divider **1 dp `#E8E8E8` from x 64.0 to the right edge** between rows.
- After 3 rows (when there are more): full-width divider, then a 48 dp row **"Show <N> more admins"** **16 sp, 500,
  `#0A66C2`** + 8.0 dp + chevron-down glyph `#0A66C2` 17.1 x 8.8 dp; text baseline row top + 30.1 dp; as with
  "Show all", the words are centred on the screen (ink 122.7-281.5, centre 202.1) and the chevron hangs after them.
  Content-desc "Show <N> more admins that manage this group". Expands in place (INFERRED from the chevron).

### 6.3 "Groups you might be interested in" card
- Header **"Groups you might be interested in"** **20 sp, 700, `#191919`**, baseline header top + 33.9 dp (header box
  39.2 dp, i.e. 12.2 dp less bottom padding than the admins header).
- **Group row** (`groups_list_item`, 124.2 dp, one tap target; content-desc "<group name>, <N> members"):
  - logo **48 dp square** at (16.0, row top + 16), image fitted, no frame.
  - name **16 sp, 500, `#000000`** at x 72.0, baseline row top + 33.1, wraps to 2 lines (pitch 18.67 dp, 49 px).
  - "<N> members" **14 sp, 400, `#000000`**, baseline row top + 52.9 (one line under a one-line name).
  - **Join**: outlined pill **88 x 32 dp at x 72.0**, top row top + 72.0 (under the text, left-aligned with it),
    border **1 dp `#404040`**, fill white, **"+" glyph `#404040` 12.95 dp** at x 85.3 + **"Join" 16 sp, 500, `#404040`**
    at x 112.0. Content-desc "Join group". This is LinkedIn's **secondary** (grey) outlined button; the Discover card's
    Join is the blue outlined one.
  - divider 1 dp `#E8E8E8` from x 64.0 to the right edge.

### 6.4 Differences from the public outsider view
| | Public group (g05) | Private listed group (g15) |
|---|---|---|
| Search field | "Search for posts in <group name>" | "<group name>" only |
| Type line | "Public group • <N> members" | "Private Listed • <N> members" |
| Below the top card | About card, pills, posts | Activity card, About card, Group admins, Groups you might be interested in |
| Footer text | "Join group to receive updates, add comments and create posts." | "Join group to see what members are talking about." |
| Admins | only on the About page | on the page itself (and on About) |

---

## 7. The group's "More options" sheet (g06)

Opened by the round "•••" button on the top card. Shell as 2.5 (sheet top 722.3 dp, height 168 dp).
- Two rows, **48 dp** each (770.3 and 818.3 dp). Each row is one TextView with the icon as a compound drawable:
  text box at x 24.0 dp; **icon 24 dp at x 24.0** (glyph centre x ≈ 36 dp), `#404040`; **text at x 56.4 dp**
  (8 dp drawable padding), **14 sp, 500, `#666666`** (stem Medium 0.969; darkest pixels `#666666`).
- Rows, in order:
  1. **"Share this group"**: a hollow arrow that curves up from the bottom left and points right (Material "forward"
     outline), ink 19.4 x 20.2 dp at x 26.7-45.9 dp.
  2. **"Report this group"**: the waving flag outline (= `LiGlyph.flag`), ink 16.4 x 18.3 dp at x 27.8-44.2 dp.
- 24 dp of white under the last row. Crop `group-sheet-icons-x4.png`.
- Compare the home post menu (`linkedin_android_spec.md:183-186`): icon at x 16, text at x 48, 14/600 `#404040`, 48.4 dp
  rows, 28 dp corners.

---

## 8. "About this group" page (g07 top, g08 end)

A separate screen (toolbar title **"About this group"**, back at the y 20.2 dp placement), a list of white cards on
`#F4F2EE` with **8 dp** gaps (16 dp before the Learning block). Every card: 12.2 dp side padding, header **20 sp, 700,
`#191919`** whose baseline is 33.2-33.9 dp below the card top, body text **14 sp, 400** with the natural 16.38 dp pitch,
card bottom ≈ last baseline + 16.4 dp. Full text everywhere (no clamp on this page). y positions from g07 (dp):

### 8.1 Description (80.0-261.3)
- "Description" baseline 113.52. Body **`#1A1A1A`**, first baseline 146.67, pitch 16.38, a blank line between paragraphs
  (32.76 dp step). Same text as the group page's About card, untruncated.

### 8.2 Details (269.3-431.2)
- "Details" baseline 303.24.
- Pairs of label / value, all **14 sp, 400**: label **`#1A1A1A`**, value **`#666666`**:
  - **"Public"** (baseline 336.00) / **"Anyone on or off LinkedIn can see posts in the group."** (359.62);
  - **"Created"** (391.24) / **"<Mon YYYY>"**, a short month and the year (414.86).
  - Steps: label → value 23.6 dp, value → next label 31.6 dp.
- A private group would show its own type line here (not captured; see 18).

### 8.3 Activity (439.2-521.1)
- Same as 6.1 ("Activity" baseline 472.38; row baseline 505.14).

### 8.4 Rules (529.1-644.9)
- "Rules" baseline 563.05; body `#1A1A1A`, baselines 595.81 / 612.19 / 628.57.

### 8.5 Posts require approval (653.0-752.4; only when the group reviews posts)
- **"Posts require approval"** baseline 686.86.
- **"Members’ posts require admin approval before they become visible to others."** 14/400 `#1A1A1A` followed by
  **"Learn more"** **14 sp, 700, `#0A66C2`** inline (a link); baselines 719.62 / 736.00.

### 8.6 Group admins (760.4-...)
- As 6.2 ("Group admins" baseline 794.29; rows from 811.8). In g08 the card ends with the last admin row (no "Show more"
  for 2 admins).

### 8.7 LinkedIn Learning block (g08, 505.5-890.3 after a 16 dp gap) — LinkedIn-specific
- Brand lockup: the "in" logo `#0077B5` 20 dp at x 18 + "LEARNING" in spaced capitals (19.75 sp fit, 400,
  `#1A1A1A`), baseline 536.0. Skip or replace with ICR's own Learning.
- **"Suggested courses for this group"** **16 sp, 400, `#1A1A1A`** at x 16.4, baseline 566.86.
- Course rows **87.2 dp**: thumbnail **113.1 x 62.9 dp** (16:9) at (16.0, row + 12.2), square corners; title **14 sp,
  500, `#1A1A1A`** at x 137.1, up to 2 lines with an ellipsis, **pitch 18.29 dp**, first baseline row + 27.5; "<N>
  viewers" **12 sp, 400, `#666666`**, baseline 25.14 dp below the title's last baseline; a **bookmark outline
  `#0A66C2`** (18.3 x 23.6 dp ink) in a 51 dp box at x 352.4, top-aligned (content-desc "Save <course title>"). Row
  content-desc "Play course <course title>". Dividers from x 137.9 to the right edge.
- Footer: full-width divider, then 48 dp **"Show all recommendations"** **16 sp, 500, `#0A66C2`** (ink 119.6-313.9,
  baseline 872.76) + right arrow `#0A66C2` 12.6 x 9.9 dp after a 6.5 dp gap (ink 320.4-333.0); here the words sit
  11 dp right of the screen centre.

---

## 9. A group post's own page (g10-post-page)

Opened by tapping a post in the group feed.

### 9.1 Toolbar
- Back (the y 24.0 placement) and, at the right, a **vertical ⋮** "More options" (`conversations_menu_control`,
  56 x 56 dp at x 355.4): three dots **`#666666`**, **3.4 dp each, 6.9 dp pitch** (bigger than the card's 3 dp / 4.76),
  column x 381.7-385.1 dp, centred on the bar. No title.

### 9.2 The post
- **Group row** (`feed_header_body`, 40 dp, clickable: opens the group): three-people glyph (the type-line icon's
  shape, here `#666666`, ink 24 x 16.4 dp at x 12.2-36.2) + **"<group name>"** **14 sp, 400, `#1A1A1A`** at x 45.3,
  baseline row top + 25.5 dp; then a 1 dp `#E8E8E8` divider inset 12.2 dp. Crop `group-header-icon-x8.png`. This is
  the same row anatomy as "Pinned by admin" (5.1) but without a ⋮.
- Then the card as in section 5 with: an actor block of 72 dp whose "+ Follow" sits at the far right (no ⋮: the menu is
  in the toolbar); the **whole body** (no "… more"; hashtags and links 14/700 blue); the link preview; the counts line;
  the inset divider; the action bar with **Comment drawn disabled (`#C6C6C6`)**, though here the button is clickable.

### 9.3 Comment-scope notice (instead of a comment box)
- Full-width row **46.9 dp**, fill **`#F2F2F2`**, directly under the action bar.
- Icon: **speech bubble with a diagonal slash** (gaps where the slash crosses), outline 1.5 dp, **`#3D3D3D`**
  (75 % black on `#F2F2F2`), ink 20 x 20 dp at x 14.1-33.9, vertically centred (= `LiGlyph.commentOff`). Crop
  `comment-off-icon-x8.png`.
- Text **"Only group members can comment on this post. You can still react or repost it."** **12 sp, 400, `#616161`**
  (60 % black on the grey) at x 41.1 dp, 2 lines, baselines row top + 21.0 / + 35.4 (pitch 14.48 dp).
- ICR's website already words the same idea for a connections-only post ("Only connections can comment on this post.
  You can still react or share it.", `CommentControl.tsx` per the portal's CLAUDE.md); the home spec has no such row.

### 9.4 Reactions strip
- **"Reactions"** **16 sp, 400, `#1A1A1A`** at x 12.2, baseline 757.33 (row 732.2-769.9 = 37.7 dp).
- One row (`reactions_rollup_items`, content-desc "Reactions list", tap opens the reactors list): **48 dp boxes every
  56 dp** from x 12.2 (7 fit the width), each a **≈ 38 dp photo circle** (4th box: x 185.1-222.9, y 772.2-811.0 dp, i.e.
  inset ≈ 5 dp left and 2.3 dp top in its 48 dp box) with the reactor's **16 dp reaction badge** (ringed in white)
  overlapping its bottom-right. Content-desc per item "View <name>’s". Crop
  `reactor-ghost-badge-x6.png`.
- Nothing else below (no comments list for a non-member).

---

## 10. A group post's "Post options" sheet, non-member (g10-post-menu)

Opened from a post's ⋮. Shell as 2.5 (sheet top 666.3 dp, 224 dp tall).
- Three rows, **48 dp** each (714.3, 762.3, 810.3 dp), each a full-width button:
  - icon in a **48 x 48 dp box at x 0** (glyph centred at x 24 dp), **`#404040`**, outline 1.5 dp;
  - text box at **x 48.0** (ink from 48.4), **14 sp, 500, `#666666`**, baseline row top + 29.3 dp.
- Items, in order (a non-member gets only these three):
  1. **"Save"**: bookmark outline, ink 15.6 x 20.6 dp (x 16.0-31.6).
  2. **"Share via"**: three connected nodes, ink 18.3 x 19.0 dp (x 14.5-32.4).
  3. **"Report post"**: waving flag outline, ink 15.6 x 18.3 dp (x 16.0-31.6).
- 8 dp list padding + 24 dp under the last row.
- Home post menu for comparison (`linkedin_android_spec.md:183-186`): 6 items (Save, Share via, Hide posts by <name>, Not
  interested, Seems like AI slop, Report post), icon box at x 16 (centre 28), text 14/600 `#404040` at x 48, 48.4 dp rows,
  28 dp corners, 4 dp handle. The group sheet uses the same glyphs, a lighter text and its own shell.

---

## 11. Group search (g11-group-search)

Opened by tapping the toolbar field on the group page.
- Toolbar: back (y 20.2 placement); an **EditText** at x 56.0-355.4, y 35.8-67.8 dp with the hint **"Search"** **16 sp,
  400, `#666666`** (ink from 56.8, baseline 57.90). **No magnifier, no underline, no pill** here. The usual toolbar
  shadow below. (The keyboard was not up in the capture.)
- A suggestion list directly under the toolbar:
  - row **"Search posts in this group"** (`search_box`, 56 dp, 80.0-136.0), fill **`#F9FAFB`** (the highlighted /
    default choice): title **14 sp, 500, `#191919`** at x 16.4, baseline 107.43; subtitle **"Search in <group name>"**
    **12 sp, 400, `#3E3F3F`** (75 % black on the grey), baseline 124.57.
  - divider 1 dp `#E8E8E8`, full width, at 136.0.
  - **"Search all of LinkedIn"** **14 sp, 500, `#0A66C2`** at x 16.4, baseline 164.57 (48 dp button at 149.3). For ICR
    this would read "Search all of ICR" (the contract decides).
- The rest is white. The results list and its empty state ("Error page" container) were not captured.

---

## 12. "Create a new group" form (g12-create, g12-create-1, g12-create-private)

A full-screen form with a fixed toolbar and one scrolling column. **Side margins 24 dp** (x 24.0-387.4), unlike the
12.2 dp of the group page. Crops `form-images-x1.png`, `form-radios-x1.png`, `form-checkboxes-x1.png`.

### 12.1 Toolbar
- **Close** X (content-desc "Close"), 56 dp box at (4.2, 24.0), glyph `#666666` 14.9 dp.
- Title **"Create a new group"** **20 sp, 500, `#1A1A1A`**, ink from x 72.8, baseline 59.81.
- **"Create"** text button (content-desc "Create group"), 88 x 48 dp at (315.0, 27.8): **disabled** while the required
  fields are empty: **14 sp, 500, `#B3B3B3`** (30 % black), ink 339.0-379.4, baseline 57.14. Its enabled colour was not
  captured (INFERRED: LinkedIn blue `#0A66C2` or `#404040`).

### 12.2 Pictures (80.0-240.0 dp)
- **Background**: full-width 102.9 dp cover (80.0-182.9) showing the default cover art (3.5); content-desc
  "Group background". **Edit button**: a **32 dp white circle** at (355.4, 104.0) with a faint 1 dp `#F4F2EE` edge and a
  **blue `#0A66C2` outline pencil** (diagonal, tip lower-left, ≈ 12 dp, stroke ≈ 1 dp); content-desc "Upload a
  background image". Crop `pencil-button-x6.png`.
- **Logo**: **81.9 dp square at (24.0, 141.7)** (note: x 24, not 12.2), a **1.9 dp white frame** around the picture,
  square corners; the default logo art (3.5: cream top `#E6E3DD`, a row of three slate discs `#778FA5`, the lower half
  split into a `#57687B` band and a `#9DB3C7` band). Content-desc "Group logo image is not set" (a button). **Edit
  button**: the same 32 dp white pencil circle at (89.9, 208.0), overlapping the logo's bottom-right corner; content-desc
  "Upload a group logo".
- **"* Indicates required"** **14 sp, 400, `#1A1A1A`**, right-aligned to x 386.7 dp, baseline 206.10 (beside the logo).

### 12.3 Text fields (Material "underline" text fields)
Each field block is 77.7 dp, blocks every 97.9 dp, x 24.0-387.4. Offsets from the block top:
- label/hint **16 sp, 400, `#666666`** at x 27.8, baseline +40.75 (floats up when focused or filled: INFERRED, Material);
- underline **1 dp `#404040`** (2 px solid + anti-aliasing) at +48.4, x 27.8-383.6;
- helper text **12 sp, 400, `#666666`** at x 28.2, baseline +74.3.

| Field | Label (hint) | Helper | Block top (dp, g12-create) |
|---|---|---|---|
| name | **"Group name *"** | "Name your group" | 260.2 |
| description | **"About this group *"** | "What is the purpose of your group?" | 358.1 |
| location | "Location" | "Add a location to your group" | 551.6 |
| rules | "Rules" | "Set the tone and expectations of your group" | 649.5 |

The EditText's own content-desc joins label and helper ("Group name *, Name your group, ").

### 12.4 Industry
- **"Industry (up to 3)"** **14 sp, 400, `#1A1A1A`** at x 24, baseline 471.24 (between the description and location
  blocks).
- **"Add Industry +"** chip: outlined pill **137.9 x 32 dp** at (24.0, 491.4), border **1 dp `#B2B2B2`**, text
  **"Add Industry" 16 sp, 500, `#404040`** at x 35.8 (12 dp padding), baseline 512.76, then a trailing **"+"** glyph
  `#404040` 13.7 dp at x 137.9-151.6. Touch 48 dp. Chosen industries presumably appear as chips before it (not captured).

### 12.5 Group type
- **"Group type *"** **14 sp, 400, `#666666`** at x 24, baseline segment top + 39.3 (766.48 in g12-create); content-desc
  "Group type required".
- Two radio options, 24 dp apart; each option container starts with a 48 dp radio box at x 24:
  - **radio**: ring **20.6 dp** (54 px) outer, **1.9 dp** stroke, centred at x 40.0 dp and option top + 24 dp;
    **selected: ring and a 9.5 dp centre dot `#01754F`**; unselected: ring `#404040`.
  - **label 14 sp, 400, `#1A1A1A`** at x 80 (ink 81.1), baseline option top + 15.2.
  - **description 12 sp, 400, `#666666`** at x 80, first baseline option top + 40.35, pitch 14.48 dp, width to 387.4.
  - **"Public"** (selected by default) / "Anyone, on or off LinkedIn can see posts in the group. The group appears in search
    results and is visible to others on members’ profiles." (3 lines, option 72.8 dp).
  - **"Private"** / "Only group members can see posts in the group." (1 line, option 48 dp).
- **Callout** under the options (12.2 dp below the Private option's 48 dp box; x 24.0-387.4, 51.8 dp tall), fill
  **`#F9FAFB`**, radius **≈ 7.4 dp** (19.3 px), no border: an **info glyph** (filled rounded square with a knocked-out
  italic "i", **`#56687A`**, 12.2 dp; ink x 42.3-54.1, from callout top + 11.4 to + 23.2) and
  **"Group type can’t be changed once it’s created."**
  **14 sp, 400, `#56687A`** + **"Learn more"** **14 sp, 700, `#56687A`** (same slate colour, a link), at x 61.3,
  baselines callout top + 23.2 / + 39.6. Crop `info-icon-x10.png`.

### 12.6 Discoverability
- Label 14/400 `#666666` at x 24, 24 dp below the callout.
- **Public chosen**: the label reads **"Discoverability"** and is followed by a plain sentence **"Public groups appear in
  search results and are visible to others on members’ profiles."** **14 sp, 400, `#191919`** at x 24 (2 lines, pitch
  16.38). No choice.
- **Private chosen** (g12-create-private): the label reads **"Discoverability *"** (content-desc "Group discoverability
  required") and two radio options as 12.5 (radio x 40, label x 80):
  - **"Listed"** (selected by default): "The group appears in search results, is visible to others on members’ profiles,
    and LinkedIn users can see whether a connection is a member."
  - **"Unlisted"**: "The group does not appear in search results for non-group members and is not visible to non-group
    members on members’ profiles."

### 12.7 Permissions
- **"Permissions"** 14/400 `#666666` at x 24.
- Two checkbox options (option top = the 48 dp checkbox box at x 24):
  - **checkbox 18.3 dp** square, centred at x 48.0 and option top + 24, small radius (≈ 2 dp), **checked = `#01754F` fill
    with a white tick** (unchecked not captured; presumably a `#404040` outline);
  - **label 14 sp, 400, `#1A1A1A`** at x 80, baseline option top + 15.3; **description 12 sp, 400, `#666666`** at x 80,
    first baseline option top + 40.4, pitch 14.48.
  - **"Allow members to invite their connections"** / "Group members can invite 1st degree connections to the group. All
    requests to join will still require admin approval." (checked in the capture)
  - **"Require new posts to be reviewed by admins"** / "Members’ posts will require admin approval within 14 days before
    they become visible to others." (checked in the capture)
- The form ends there (no submit button at the bottom; "Create" is in the toolbar).

---

## 13. Glyphs (for the app's `LiIcon` set)

Existing `LiGlyph` names are from `lib/features/timeline/look/li_icons.dart`. "New" = the set needs a glyph for it.
All are outlines with a **1.5 dp** line unless marked filled, matching `LiIcon`'s fixed stroke.

| Where | Glyph | Ink size (dp) | Colour | `LiGlyph` |
|---|---|---|---|---|
| Toolbar back | arrow left (shaft + chevron) | 16.4 x 13.3 | `#666666` | `back` |
| Create form close | X | 14.9 | `#666666` | `close` (at ~20 dp) |
| Group toolbar field | magnifier, lens top-left, handle to bottom-right | 19.8 x 19.0 | `#666666` | `search` (draw at ~24 dp) |
| Top card type line | **three people, middle one taller, on a base line** (thick outline) | 16.0 x 9.9 | `#404040` | **new** (`groupPeople`) |
| Post page group row | the same three-people shape, larger | 24.0 x 16.4 | `#666666` | **new** (same glyph) |
| Activity row | **two people**, a larger in front and a smaller behind | 14.5 x 13.7 | `#56687A` | `connections` if its art matches, else **new** |
| Join / Follow / Add Industry | plus | 12.95 (13.7 on the chip) | white / `#0A66C2` / `#404040` | `plus` |
| Top-card more | three dots in a row, 3 dp dots, 4.8 dp pitch, in a 32 dp ring | 13 x 3 | `#404040` | `moreHorizontal` |
| Post ⋮ (feed) | three vertical dots, 3 dp, 4.76 dp pitch | 3 x 12.2 | `#404040` | `more` |
| Post page toolbar ⋮ | three vertical dots, 3.4 dp, 6.9 dp pitch | 3.4 x 17.1 | `#666666` | `more` at ~24 dp |
| Pinned row | **push-pin**: head with concave sides, base bar, needle | 17.1 x 21.3 | `#666666` | **new** (`pin`) |
| Admin badge | **five-point star, filled** | 14.5 x 14.5 | `#56687A` | **new** (`starFilled`) |
| Verified badge | shield with a check | 14.1 x 14.5 | `#404040` | not in the set yet (the home uses it too) |
| Audience | globe (filled continents in a ring) | 9.1 | `#666666` | `globe` at ~11 dp |
| Action bar | like, comment, repost, send (home shapes) | 13.7-14.9 | `#404040`; disabled `#C6C6C6` | `like`, `comment`, `repost`, `send` at 16 dp |
| Counts line | reaction faces | 14.5 disc + ring = 16 | art | `ReactionFaces` |
| "Show all", "Show all recommendations" | arrow right (shaft + chevron) | 12.6 x 9.9 | `#0A66C2` | `arrowRight` |
| "Show N more admins" | **open chevron down** | 17.1 x 8.8 | `#0A66C2` | **new** (`chevronDown`; `caretDown` is the small filled triangle) |
| Group sheet | **curved forward arrow** (hollow arrow curving up from the bottom left, pointing right) | 19.4 x 20.2 | `#404040` | **new** (`shareForward`) |
| Group sheet, post menu | flag | 16.4 x 18.3 / 15.6 x 18.3 | `#404040` | `flag` |
| Post menu | bookmark | 15.6 x 20.6 | `#404040` | `bookmark` |
| Post menu | share (three joined nodes) | 18.3 x 19.0 | `#404040` | `share` |
| Admin message button | paper plane in a 32 dp ring | ≈ 14.5 | `#404040` | `send` |
| Comment-scope notice | speech bubble struck through | 20 x 20 | `#3D3D3D` | `commentOff` |
| Course save | bookmark | 18.3 x 23.6 | `#0A66C2` | `bookmark` |
| Picture edit buttons | **bare pencil** (diagonal, tip lower-left; no square) | ≈ 12.2 | `#0A66C2` | **new** (`pencil`; `edit` is pencil-over-square) |
| Create callout | **info: filled rounded square, white italic "i"** (filled) | 12.2 | `#56687A` | **new** (`infoFilled`) |
| Discover dismiss | X in a 24 dp dark disc (round ends) | 10.7 | white | `close` |
| Radio / checkbox | drawn controls, not icons | 20.6 ring / 18.3 box | `#01754F` / `#404040` | Flutter `Radio` / `Checkbox` styled |

---

## 14. Type scale (all Roboto)

Single lines use Android's natural box (12 sp 14.06 dp, 14 sp 16.41, 16 sp 18.75, 20 sp 23.44, 24 sp 28.13).
Multi-line pitches are measured. "Stem" is the ratio to the PIL render of the chosen weight (see 0).

| Role | sp | weight | colour | pitch (multi-line) | evidence |
|---|---|---|---|---|---|
| Toolbar title | 20 | 500 | `#191919` | - | stem Medium 0.986-0.989; cap 38 px |
| Toolbar text action "Create" (Groups page) | 16 | 500 | `#404040` | - | w121 = PIL Medium 121; stem 0.976 |
| "Create" disabled (create form) | 14 | 500 | `#B3B3B3` | - | fit 14.25 Medium |
| Group toolbar field text | 16 | 400 | `#191919` | - | fit 16.00 Regular; stem 0.961 |
| Group search hint | 16 | 400 | `#666666` | - | fit 16.00 Regular |
| Tabs | 14 | 500 | `#01754F` / `#404040` | - | stem Medium 0.966-0.981 |
| Empty-state title | 24 | 700 | `#191919` | - | stem Bold 0.995 |
| Empty-state description | 14 | 400 | `#666666` | 16.38 | stem 0.976 |
| Group name (top card) | 24 | 700 | `#191919` | 28.19 | stem Bold 0.995-1.004 |
| Type line "Public group" / "<N> members" | 14 | 500 / 400 | `#191919` | - | stems 0.951 / 0.949 |
| Card headers (About this group, Activity, Group admins, Groups you might be interested in; About page sections) | 20 | 700 | `#191919` | - | stem Bold 0.964-0.982 |
| About body (group page and About page) | 14 | 400 | `#1A1A1A` | 16.38 | stem 0.975 |
| Details value, viewers, member count (cards) | 14 / 12 | 400 | `#666666` | - | fits |
| Card footer links (Show all, Show N more admins, Show all recommendations) | 16 | 500 | `#0A66C2` | - | stem Medium 0.992-0.995 |
| Filled button label (Join) | 16 | 500 | `#FFFFFF` | - | stem 1.040 (white-on-blue calibration 1.042 at the true weight) |
| Outlined primary pill (Discover, Join on a Discover card) | 16 | 500 | `#0A66C2` | - | stem 0.994-0.995 |
| Outlined secondary pill (Recommended, Join on a suggestion, Add Industry) | 16 | 500 | `#404040` | - | stem 0.976-0.979 |
| Filter pill selected (All) | 16 | 500 | `#FFFFFF` on `#01754F` | - | stem 1.032 |
| Discover card name | 16 | 500 | `#1A1A1A` | - | stem 0.955-0.974 |
| Discover card count | 12 | 400 | `#666666` | - | fit 12.25 |
| Pinned row / post-page group row | 14 | 400 | `#1A1A1A` | - | stem 0.978-0.984 |
| Post author name | 16 | 700 | `#404040` | - | stem Bold 1.030 |
| Degree, headline, time line | 12 | 400 | `#666666` | - | fits 12.0-12.25 |
| Admin badge "Admin" | 12 | 700 | `#56687A` | - | stem Bold 0.997 |
| "+ Follow" | 16 | 500 | `#0A66C2` | - | stem 0.994 |
| Post body | 14 | 400 | `#1A1A1A` | **18.29** | cap 26 px; 48 px pitch |
| "…" and "more" | 14 | 400 | `#666666` | - | fit 14.00 |
| Links, hashtags in a post | 14 | 700 | `#0A66C2` | - | stem Bold 0.978-0.981 |
| Link preview title | 14 | 500 | `#191919` | 16.38 | stem 0.968-0.985 |
| Link preview domain | 12 | 400 | `#666666` | - | fit 12.25 |
| Counts line ("<N>", "<N> reposts") | 14 | 400 | `#666666` | - | stem 0.958-0.966 |
| Action-bar words | 12 | 500 | `#404040` (disabled `#C6C6C6`) | - | stem 0.960-0.985 |
| Guest footer text | 14 | 400 | `#1A1A1A` | 16.38 | stem 0.973-0.980 |
| Activity row | 14 | 400 | `#191919` | - | stem 0.974 |
| Admin / suggested-group name | 16 | 500 | `#000000` | 18.67 | stem 0.959-0.983 |
| Admin headline, suggested-group count | 14 | 400 | `#000000` | 16.38 | stem 0.961-0.980 |
| Role chip (Owner, Manager) | 14 | 500 | `#171717` on `#E8E8E8` | - | stem 0.947-0.980 |
| Details label | 14 | 400 | `#1A1A1A` | - | stem 0.965-0.986 |
| "Learn more" (About page) | 14 | 700 | `#0A66C2` | - | stem Bold 0.984 |
| "Suggested courses for this group" | 16 | 400 | `#1A1A1A` | - | stem 0.961 |
| Course title | 14 | 500 | `#1A1A1A` | 18.29 | stem 0.968 |
| Comment-scope notice | 12 | 400 | `#616161` on `#F2F2F2` | 14.48 | stem 0.943-0.946 |
| "Reactions" (post page) | 16 | 400 | `#1A1A1A` | - | stem 0.961 |
| Sheet rows (group sheet, post menu) | 14 | 500 | `#666666` | - | stem 0.957-0.971 |
| "Search posts in this group" | 14 | 500 | `#191919` | - | stem 0.968 |
| "Search in <group name>" | 12 | 400 | `#3E3F3F` on `#F9FAFB` | - | stem 0.942 |
| "Search all of LinkedIn" | 14 | 500 | `#0A66C2` | - | stem 0.999 |
| "* Indicates required" | 14 | 400 | `#1A1A1A` | - | stem 0.964 |
| Text-field label (hint) | 16 | 400 | `#666666` | - | stem 0.949-0.961 |
| Text-field helper | 12 | 400 | `#666666` | - | stem 0.943-0.948 |
| Form section label (Group type *, Discoverability, Permissions) | 14 | 400 | `#666666` | - | stem 0.955-0.986 |
| "Industry (up to 3)" | 14 | 400 | `#1A1A1A` | - | stem 0.975 |
| Option label (Public, Private, Listed, Unlisted, checkbox labels) | 14 | 400 | `#1A1A1A` | - | stem 0.957-0.986 |
| Option description | 12 | 400 | `#666666` | 14.48 | stem 0.943-0.946 |
| Public discoverability sentence | 14 | 400 | `#191919` | 16.38 | stem 0.977 |
| Callout text / "Learn more" | 14 | 400 / 700 | `#56687A` | 16.38 | stems 1.009 / 0.990 |

---

## 15. Colours

| Hex | Role |
|---|---|
| `#FFFFFF` | status bar, toolbar, cards, sheets, page background of the Groups page and the create form, pill fills, white labels |
| `#F4F2EE` | window background: About-page gaps, the gesture area when content ends, the faint ring of the pencil buttons |
| `#E9E5DF` | group-page gaps (8 dp between sections, 7.6 dp between posts) |
| `#E8E8E8` | 1 dp dividers, Discover-card edge, link-preview border, role-chip fill; logo frame on white |
| `#DFDEDA` | Groups-page tab-row divider |
| `#F2F2F2` | comment-scope notice background |
| `#F9FAFB` | create-form callout, highlighted search suggestion |
| `#B2B2B2` | secondary outline (Recommended pill, Add Industry chip) |
| `#B3B3B3` | disabled "Create" text |
| `#C6C6C6` | disabled action (Comment) icon and word = `#404040` at 30 % |
| `#666666` | toolbar glyphs (back, close, magnifier), the toolbar field's underline, hints and helpers, secondary text, sheet-row text, pin, post-page ⋮ and group-row icon, small globe, "…" + "more", counts |
| `#616161` | notice text on `#F2F2F2` (60 % black) |
| `#404040` | Groups-page "Create", unselected tabs, post author name, action icons and words, ⋮ dots, outlines of the round more/message buttons, secondary pill labels, verified badge, type-line icon, text-field underline, unselected radio, sheet icons |
| `#3E3F3F`, `#3D3D3D` | 75 % black on `#F9FAFB` / `#F2F2F2` (search subtitle, comment-off icon) |
| `#191919` / `#1A1A1A` | titles, headings, group name, bodies, field text, option labels |
| `#171717` | role-chip text |
| `#000000` | names and headlines in the admin and suggested-group rows |
| `#0A66C2` | Join fills, primary outlines and labels, Follow, card footer links, links/hashtags, pencil glyph, course bookmark, "Search all of LinkedIn" |
| `#01754F` | selected tab label + 2 dp underline, selected filter pill, selected radio, checked checkbox |
| `#56687A` | admin star + "Admin", Activity icon, callout text and info glyph |
| `#0077B5` | LinkedIn Learning logo (LinkedIn-specific, skip) |
| `#D8CAE8`, `#E7E0F0`, `#BBA9D2` | default group cover (left half, right half, discs) |
| `#E6E3DD`, `#778FA5`, `#9DB3C7`, `#57687B` | default group logo; ghost avatar |
| black 60 % | sheet scrim |
| black ≈ 66 % | Discover card dismiss disc |
| black 10 % → 0.4 % over 6.5 dp | toolbar elevation shadow |

---

## 16. Exact English strings (LinkedIn UI only; placeholders for data)

- Groups page: "Groups", "Create" (content-desc "Create a new group"), "Your groups", "Requested", "Discover"
  (content-descs "Your groups, Tab 1 of 3" ...), "Groups list", "Discover groups", "Discover trusted groups that share and
  support your goals.", "Discover", "Dismiss this suggestion", "<N> members", "Join".
- Group page: "Search for posts in <group name>", "<group name> group cover image", "<group name> group logo",
  "Public group • <N> members", "Private Listed • <N> members", "Join" (content-desc "Join group"), "More options",
  "About this group", "Show all" (content-desc "Show all information about this group"), "All" ("View all group posts"),
  "Recommended" ("View recommended group posts"), "News feed", "Activity", "+<N> members in the last week",
  "Group admins", "Owner", "Manager", "Message", "Show <N> more admins" ("Show <N> more admins that manage this group"),
  "Groups you might be interested in", "Join group to receive updates, add comments and create posts.",
  "Join group to see what members are talking about.".
- Post card: "Pinned by admin", "Post options", "<name> • 3rd+", "Admin", "2yr", "1yr", "9mo", "1mo", "Edited", "… more",
  "<N> reactions", "<N> reposts", "1 repost", "Like", "Comment", "Repost", "Send"; content-descs "View <name>’s  graphic
  link", "<name>, Verified • 3rd+", "Admin • 2 years ago • Visible to anyone on or off LinkedIn", "1 year ago • Visible to
  anyone on or off LinkedIn".
- Group "More options" sheet: "Share this group", "Report this group"; grip "Bottom Sheet Control Bar, Double Tap to
  Dismiss".
- Post options (non-member): "Save", "Share via", "Report post".
- Post page: "More options", "Feed post", "<group name>", "Only group members can comment on this post. You can still react
  or repost it.", "Reactions", "Reactions list", "View <name>’s".
- About page: "About this group", "Description", "Details", "Public", "Anyone on or off LinkedIn can see posts in the
  group.", "Created", "<Mon YYYY>", "Activity", "Rules", "Posts require approval", "Members’ posts require admin approval
  before they become visible to others.", "Learn more", "Group admins", "LEARNING", "Suggested courses for this group",
  "<N> viewers", "Save <course>", "Play course <course>", "Show all recommendations".
- Search: "Search", "Search posts in this group", "Search in <group name>", "Search all of LinkedIn".
- Create form: "Close", "Create a new group", "Create" ("Create group"), "Group background", "Upload a background image",
  "Group logo image is not set", "Upload a group logo", "* Indicates required", "Group name *", "Name your group",
  "About this group *", "What is the purpose of your group?", "Industry (up to 3)", "Add Industry", "Location", "Add a
  location to your group", "Rules", "Set the tone and expectations of your group", "Group type *" ("Group type required"),
  "Public", "Anyone, on or off LinkedIn can see posts in the group. The group appears in search results and is visible to
  others on members’ profiles.", "Private", "Only group members can see posts in the group.", "Group type can’t be changed
  once it’s created.", "Learn more", "Discoverability", "Public groups appear in search results and are visible to others
  on members’ profiles.", "Discoverability *" ("Group discoverability required"), "Listed", "The group appears in search
  results, is visible to others on members’ profiles, and LinkedIn users can see whether a connection is a member.",
  "Unlisted", "The group does not appear in search results for non-group members and is not visible to non-group members on
  members’ profiles.", "Permissions", "Allow members to invite their connections", "Group members can invite 1st degree
  connections to the group. All requests to join will still require admin approval.", "Require new posts to be reviewed
  by admins", "Members’ posts will require admin approval within 14 days before they become visible to others.".
- Typography of the strings: LinkedIn uses the typographic apostrophe ’ (U+2019) and the bullet • (U+2022) with spaces;
  numbers use comma thousands.

---

## 17. Groups vs the home feed: what differs (summary for the contract)

| Element | Home (home spec) | Groups (this spec) |
|---|---|---|
| Top bar | 44 dp search-pill bar, hides on scroll, no shadow (§1.2, §1.4) | 56 dp Material toolbar (80 dp with the status bar), fixed, 6.5 dp shadow, back arrow `#666666` |
| Search entry | grey-outlined 32 dp pill, `#666666` hint | in-group text-field look-alike: magnifier + dark 16/400 text + 1 dp `#666666` underline |
| Weights in use | 400, 600, 700 | 400, **500**, 700 (no 600 anywhere) |
| Gap colour / height | `#E9E3DC`, 4 dp | `#E9E5DF` 8 dp (7.6 between posts); About page `#F4F2EE` |
| Module / card title | 14/600 | 20/700 |
| Footer link | "Show all" 14/600 `#404040` + grey arrow | "Show all" 16/500 `#0A66C2` + blue arrow, after a full-width divider |
| Pills | Follow/Connect outlined 14/600 blue, 64-75 dp | 32 dp pills, 16/500: filled blue (Join), outlined blue (primary), outlined `#B2B2B2`/`#404040` (secondary), filled green (selected filter) |
| Post card | §3 | section 5 (table 5.7) |
| Sheets | 28 / 16 / 8 dp corners, 4 dp handle in a 24 dp bar, rows 48.4, text 14/600 `#404040` | 16 dp corners, 6 dp handle in a 48 dp bar, rows 48, text 14/500 `#666666` |
| Chips | "Author" 14/400 `#3A3A3A`, 8 dp padding | "Owner"/"Manager" 14/500 `#171717`, ~4.5 dp padding, 19.4 dp tall, same fill and 4 dp radius |
| Selected-state green | Reactions tab `#01754F` | tabs, filter pill, radios, checkboxes `#01754F` |
| Elevation | none on cards | Discover cards, Join buttons and the toolbar have shadows |

---

## 18. Not in the captures: LinkedIn's usual patterns, all INFERRED

**Measured elsewhere:** a sibling report, [`linkedin_groups_member_spec.md`](linkedin_groups_member_spec.md), measures
LinkedIn's **member** view from a second set of captures (`m01-joined` ... `m16-left`, taken after joining and then
leaving one public group). Going by its section titles it covers the joined/welcome screen, the member's group page
(members row, Invite + Share + more, "Welcome to the group", the "Start a post in this group" button), the member's more
sheet, notification settings, the members page and a member's menu, invite connections, the share sheet, the group post
box, the member's feed (counts line, action bar, comment preview), "Your groups" with one group, its row sheet and the
"Leave" dialog. **Where it covers a state, its measurements replace the INFERRED notes below** (18.1, 18.3 "Your
groups", 18.4 inviting, 18.5). Not in either report as far as its section titles show: a filled Requested list,
invitations received, the owner's and manager's tools (18.6), request/withdraw states on private groups (18.2).

The owner's account is in no group in this report's captures, so none of the following was seen here. Everything in this section is **INFERRED**: it
describes how LinkedIn usually does it (from the component ids in these dumps where noted, otherwise from general
knowledge of LinkedIn's apps), for the contract to decide. Where the dumps give evidence it is cited; nothing here should
be copied as a measurement. Unless stated otherwise, assume the measured components above are reused (32 dp pills,
16/500 labels, 20/700 card headers, 8 dp `#E9E5DF` gaps, the 16 dp-corner sheet).

### 18.1 A member's view of a group (Joined state)
- **Top card buttons** (INFERRED): the blue Join pill is replaced. LinkedIn usually shows, for a member, an **"Invite"**
  pill (person-plus glyph + "Invite", the same 32 dp filled `#0A66C2` pill, shown when members may invite connections)
  beside the round **"•••"**; when invites are off the main pill is absent or reads "Start a post". A **bell** (32 dp
  outlined ring like the "•••" one) for the member's notification setting sits beside "•••" on LinkedIn's web page; on
  Android it is more often a row in the "•••" sheet ("Update your settings"). The contract should pick one; ICR's web
  has a bell on the group head (`PUT /groups/:slug/notifications`).
- **"•••" sheet for a member** (INFERRED, same shell and row style as section 7): "Share this group", "Update your
  settings" (notifications), "Leave this group", "Report this group".
- **Start a post in the group** (INFERRED): a white card under the top card (before the pills): the member's photo
  (40-48 dp circle) and a rounded field "Start a post in this group" (looks like the home's search pill: 1 dp `#B2B2B2`
  outline, 16/400 `#666666` placeholder), sometimes followed by a row of media actions (Photo, Video, Poll). Tapping
  opens the composer addressed to the group ("Post to <group name>"); in a group that reviews posts the composer, or a
  notice after posting, says the post waits for admin approval ("Members’ posts require admin approval before they
  become visible to others." is the captured wording on About, 8.5). ICR's web: "Start a public post" with Video · Photo ·
  Poll.
- **Feed for a member** (INFERRED): the guest footer is gone; **Comment is enabled** (`#404040`) and opens the comments
  sheet as on home; the counts line gains comments at the right ("<N> comments • <N> reposts", LinkedIn's older
  format); the post page shows the comment list and a comment box instead of the grey notice (9.3).
- **A member's own post in a reviewed group** (INFERRED): visible only to the author and the admins with a "Pending
  approval" line until approved.
- **Leave** (INFERRED): "Leave this group" opens a confirmation dialog ("Leave group?" / "You’ll no longer see posts from
  this group" style body / "Cancel", "Leave"), then returns to the Groups page.
- **Post menu for a member** (INFERRED): "Save", "Share via", "Report post"; on the member's own post also "Edit post"
  and "Delete post"; group admins also get "Pin"/"Unpin" (LinkedIn says "Pinned by admin" on the pinned post, 5.1) and
  "Remove from group". ICR's web pins one post (`POST/DELETE /groups/:slug/posts/:threadId/pin`).

### 18.2 Join, request and withdraw states
- **Public group, Join tapped** (INFERRED): joins at once; the top card switches to the member state (18.1) and a
  snackbar may confirm. On a Discover card the "Join" pill becomes a disabled "Joined"-style state or the card leaves the
  grid; on a suggestion row the same.
- **Group that approves members (private, or any with approval)** (INFERRED): Join sends a request; the pill becomes
  **"Requested"** (secondary outlined style, `#B2B2B2`/`#404040`), the group appears in the **Requested** tab, and
  tapping "Requested" offers **"Withdraw request"** (a sheet row or dialog). ICR's web: `decideJoin` decides instant vs
  request by the group's join rules.
- **Dismiss (X) on a Discover card** (INFERRED): removes the card from the grid; LinkedIn may show an undo snackbar.

### 18.3 Filled "Your groups" and "Requested" lists
- (INFERRED, with evidence from the component ids) The rows are probably the **`groups_list_item`** component already
  captured on the private page (6.3): logo 48 dp square at x 16, name **16/500 `#000000`** at x 72, a second line
  (member count, 14/400) and dividers from x 64. "Your groups": no button, the row opens the group, possibly with a
  "•••" per row (Leave, Update settings, Share) and a manager badge for groups the member runs. "Requested": the same
  rows with a secondary **"Withdraw"** button (or text) where 6.3 has "Join".
- Order (INFERRED): Your groups by recent activity; LinkedIn's web also offers "Groups you manage" vs "Groups you're
  in" sections. The page's toolbar and tabs stay as 3.1-3.2. The current empty state (3.3) shows only when a list is empty.

### 18.4 Invitations
- (INFERRED) A group invitation reaches the member as a notification and as a card in My Network → Invitations
  ("<name> invited you to join <group name>" with **Accept** / **Ignore**), and on the Groups page as a section above
  "Your groups" with the same two actions (Accept = primary outlined or filled pill, Ignore = text button `#666666`).
  Accepting from a manager admits at once; ICR's web already models this (`GroupInvitationDto.needsApproval`).
- **Inviting** (INFERRED): "Invite" on the top card opens a full-screen picker: a search field "Search by name", the
  member's connections as rows (40-48 dp photo, name, headline, a checkbox at the right), a selected-count and an
  "Invite" button in the toolbar (blue text, disabled until one is chosen). LinkedIn limits invitations per day (ICR's
  web: `GROUP_LIMITS.invitesPerDay`).

### 18.5 Members list
- (INFERRED, with evidence) The admin rows (6.2) are built from the **members-list component**: their ids are
  `groups_members_item_entity_lockup` and `groups_members_item_message`. So the members screen most likely lists every
  member with the same row: 36 dp photo in a 40 dp box at x 16, name 16/500 black, role chip only for Owner/Manager,
  headline 14/400 black up to 2 lines, the 32 dp round message button, dividers from x 64. Probably reached from the
  top card's "<N> members" (the type line is a clickable button, 4.2) with a toolbar "<N> members" or "Members", a search
  field "Search members", and for an owner/manager a "•••" per row: "Remove from group", "Block", "Make manager",
  "Make owner" / "Remove as manager".

### 18.6 Owner's and manager's tools
- (INFERRED) An extra entry for those who run the group: on LinkedIn's apps it is a **"Manage"** / **"Admin tools"**
  button on the top card or a row in the "•••" sheet, opening a manage screen with sections:
  - **Requests to join**: rows (photo, name, headline, when requested) with **Accept** (primary) and **Deny** (secondary
    or text), plus "Accept all";
  - **Pending posts** (groups that review posts): each post shown in full with **Approve** / **Decline**; LinkedIn
    discards a post nobody answers after 14 days (the create form's own wording: "Members’ posts will require admin
    approval within 14 days before they become visible to others.");
  - **Members**, **Admins** (invite or remove managers; transfer ownership), **Invited** (withdraw), **Blocked**
    (unblock);
  - **Edit group**: the create form (section 12) prefilled, toolbar "Edit group" and "Save"; the group type row is fixed
    ("Group type can’t be changed once it’s created.");
  - group settings: discoverability (private only), the two permissions (12.7).
- Their posts carry the **★ Admin** badge (seen, 5.2). ICR's web already has the manage page with members · admins ·
  requests · invited · blocked · pending · analytics · engagement; the contract maps those to these screens.

### 18.7 Other states not seen
- The "Recommended" filter's content and its selected look (presumably the same green fill as "All").
- A group post with a photo, video, document, poll or repost; comments under group posts.
- The Discover grid after scrolling (more rows, load-more spinner).
- The group search results list and its empty state ("Error page" container exists in g11's dump).
- Pressed / ripple states, snackbars, dialogs, the report flow, the share flow, the keyboard-up search.
- A private group's Details row on the About page (probably "Private" / "Only group members can see posts in the group.",
  and "Listed"/"Unlisted" wording, INFERRED from the create form).
- The enabled "Create" button, a filled form, an added industry chip, the floating labels.

---

## 19. Not measured / uncertain

- **Weight 500 widths**: Android draws the Medium runs ~2-3 % wider than the bundled static Roboto Medium at the same
  size (titles 401 vs 389 px; "Create" equal). Sizes were decided by cap/ascender height and the TextView box, not by
  width; judge widths on the device.
- **Corner radii** of the Discover card, link preview and callout measure 7.0-7.5 dp (outer edge 19-19.5 px; the edge fit
  reads a known 28 dp corner as 27.6). 8 dp is within error if the contract prefers a round number; the thumbnail
  measures ≈ 7 dp, the role chip 4 dp, sheets 16 dp.
- **Elevations** are described by their measured shadow ramps, not as Material elevation values (toolbar ≈ 4 dp, Join
  ≈ 2 dp, footer Join larger, Discover card ≈ 1-2 dp).
- The **guest footer's trigger** (it is absent at the top of the page and present once scrolled; the exact scroll
  point was not captured).
- The 7.6 dp gap between posts (20 px) vs 8 dp (21 px) everywhere else: likely two 4 dp margins.
- The **second "Admin"** in the time line of admin posts (5.2) is drawn by LinkedIn as captured; whether it is a bug
  or a deliberate "role • role" is unknown.
- Comment counts are absent for the outsider (4.5); whether LinkedIn hides them for non-members or the posts simply had
  none is not provable from stills (14 posts, zero comment counts, repost counts present).
- "About this group" body clamp is 3 lines on the group page; the About page shows all of it (no "see more" seen).
- Dark mode, font scales other than 1.0, tablets: not captured.

---

## 20. Crops and landmarks

Crops (all in `scratchpad/work/groups/crops/`; several show real people, keep them out of the repo):
`groups-toolbar-tabs-x1.png`, `title-groups-x4.png`, `back-arrow-x8.png`, `discover-card1-x2.png`,
`discover-corner-tl-x10.png`, `discover-corner-bl-x10.png`, `dismiss-x-x8.png`, `group-top-and-about-g05.png`,
`typeline-icon-x8.png`, `g15-logo-x2.png`, `pills-x2.png`, `pin-x8.png`, `group-post-header-x1.png`,
`group-post-header-verified-x1.png`, `name-x4.png`, `admin-line-x4.png`, `group-card-full-feed1.png`,
`embed-corner-tl-x8.png`, `embed-img-corner-x10.png`, `faces-groups-x6.png`, `group-actionbar-x1.png`,
`group-action-icons-x3.png`, `guest-footer-x1.png`, `group-more-sheet-x1.png`, `group-sheet-icons-x4.png`,
`sheet-handle-x8.png`, `about-details-activity-x1.png`, `activity-icon-x8.png`, `owner-chip-x8.png`,
`admin-message-x6.png`, `suggested-groups-x1.png`, `group-header-icon-x8.png`, `comment-off-icon-x8.png`,
`reactor-ghost-badge-x6.png`, `post-menu-sheet-x1.png`, `group-search-x1.png`, `form-images-x1.png`,
`pencil-button-x6.png`, `form-radios-x1.png`, `form-checkboxes-x1.png`, `info-icon-x10.png`.

Pixel landmarks for a side-by-side diff (px in the 1080 x 2400 captures):
- `g05-group-outsider.png`: toolbar 0-209 (shadow 210-226); cover 210-479; logo 32-246 x 373-587; name baseline 676;
  type line baseline 745; Join pill 32-931 x 788-871 (shadow to 882); more ring 964-1047 x 788-871; gap 904-924;
  "About this group" baseline 1014; body baselines 1100/1143/1186; divider 1229-1231; "Show all" baseline 1311; gap
  1358-1378; pills 1400-1483 (All 38-151, Recommended 179-527); divider 1505-1507; pinned row 1508-1611.
- `g09-feed-1.png` (second post): gap 1320-1339; card top 1340; avatar 32-157 x 1372-1497; name baseline 1411; headline
  baseline 1455; time baseline 1498; ⋮ dots x 1024-1031, y 1388-1419; "+ Follow" glyph x 770-803, text from 823; body
  baselines 1579/1627/1675; link preview without a thumbnail 32-1047 x 1709-1875 (border), counts row 1877-1992,
  divider 1993-1995 (x 32-1047), action bar 1996-2111; next gap 2112-2131.
- `g09-feed-1.png` (first, pinned post): pinned row 377-480, divider 481-483 (x 32-1047), avatar top 505, name baseline
  544, headline 588, admin line 631; body baselines 703/799 (blank line between); link preview border 833-1083, thumbnail
  63-398 x 864-1052; counts row 1085-1200 (faces 34-134, "<N>" 150-209, "<N> reposts" 896-1028); divider 1201-1203;
  action bar 1204-1319 (icons 1220-1259, words baseline 1295); gap 1320-1339.
- `g04-discover.png` (first card): card 32-529 x 371-955 (edge), cover 371-533, logo frame 153-410 x 400-656, dismiss
  disc 456-518 x 382-444, name baseline 721, count baseline 788, Join pill 64-497 x 839-922.
