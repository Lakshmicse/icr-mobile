# LinkedIn Android home feed: pixel spec (measured from the captures)

Source: `scratchpad/li/*.png` (1080x2400, density 420 = 2.625 px/dp, status bar 24 dp, gesture bar 24 dp, screen 411.43 x 914.29 dp), LinkedIn 4.1.1276, with the matching uiautomator dumps.
Crops made for this report: `scratchpad/work/li-crops/` (listed at the end). Helper scripts: `scratchpad/work/pxa.py` (colour runs / ink boxes / crops), `fit.py` (renders Roboto Regular/Medium/SemiBold/Bold from `E:/ICR/icr-mobile/assets/fonts/` with PIL and fits size + weight to a text run), `stem.py`/`rstem.py` (stroke-width comparison), `lines.py` (baselines and line pitch), `shift.py` (scroll offset between frames).

## 0. Conventions and how values were derived

- 1 dp = 2.625 px. A "1dp" hairline renders as 3 px; a "4dp" gap renders as 11 px; "12dp" = 32 px; "16dp" = 42 px; "24dp" = 63 px; "44dp" = 116 px; "48dp" = 126 px.
- dp values are written as the nominal value with the measured px in brackets where it matters, e.g. "12 dp (32 px)". XML bounds are integer px, so 12.2 dp in a dump = 32 px = nominal 12 dp.
- **Dump caveat:** in every frame where the top bar is hidden (home-01..18) the uiautomator bounds are still laid out as if the 44.2 dp top bar were visible. Screen y = dump y - 44.2 dp. Sizes in dumps are right; positions were taken from pixels.
- Font: Roboto (system). Size was fitted on cap height (Roboto cap = 0.7109 em, x-height 0.5283 em, 'h/l/d' ascender 0.75 em, line box = 1.1719 em) and on rendered width; weight on stem width against static Roboto renders. Calibration: Android draws dark text stems ~3% thinner than PIL (regular body text 3.15-3.27 px vs 3.31 px) and blue text stems equal to PIL (blue SemiBold "Follow" 4.74 px = PIL 4.74 px); Android text runs ~1.5-2% narrower than PIL renders. Weights found: 400, 600, 700 only (no 500).
- Colours: sampled hex of solid pixels (darkest pixels for text). LinkedIn's greys are black at an alpha over white: #1A1A1A = 90% black, #404040 = 75%, #666666 = 60%, #8C8C8C = 45%, #B2B2B2 = 30%, #E8E8E8 = 9%, #F2F2F2 = 5%. On a tinted surface the same alpha gives a different hex (noted where seen).
- Real names/organisations in the captures are replaced by "author name", "company", etc.

---

## 1. Screen frame, top bar, bottom bar, scroll behaviour

### 1.1 Status bar
- 24 dp (0-62 px), background #FFFFFF, dark system icons. Stays white when the top bar is hidden.
- When the top bar is collapsed, a shadow is drawn under the status bar: 16 px (~6 dp) vertical gradient starting at y = 24 dp: #E7E7E7, #EAEAEA, #EFEFEF, #F3F3F3, #F5F5F5, #F6F6F6, #F8F8F8, #F9F9F9, #FAFAFA, #FBFBFB, #FCFCFC x2, #FDFDFD, #FEFEFE x3, then content (home-01/02/18, x=3, y 63-78). Crop: `collapsed-bar-shadow-h07.png`.
- When the top bar is visible there is **no** shadow and **no** divider under it (home-00: bar white to y=178 px, feed gap starts at 179; back-check: content white right below 178).

### 1.2 Top bar (`home_top_bar`), visible frames: home-00, more-expanded, back-check, after-*, hide-panel
- Height **44 dp** (116 px: y 63-178 px = 24.0-68.2 dp). Background #FFFFFF.
- Left "me" button: 60.2 dp wide x 44.2 dp touch box at x=0. Avatar circle visible diameter **60 px = 22.9 dp** (x 49-108, y 91-150 px), centred at x=29.9 dp, y=46.1 dp (bar centre). Likely a 24 dp avatar whose outer ~0.5 dp is white; could not separate from the white bar. Ghost avatar = #E6E3DD disc, silhouette #778FA5 / #9DB3C7.
- Search pill: x 60.2-311.2 dp (**251 dp** wide, px 158-816), y 30.1-62.1 dp (**32 dp** tall, px 79-162), i.e. 6 dp above and below inside the bar. **Fully rounded (radius 16 dp)**: straight top edge runs px 199-775, i.e. 41 px (15.6 dp) in from each end. Border **1 dp (3 px solid) #B2B2B2**, fill **#FFFFFF**.
  - Search icon: 16 dp box at x=72.0 dp (12 dp inside the pill), y=38.1 dp; glyph 35x35 px (13.3 dp), colour **#404040**, stroke ~2 px.
  - Hint "Search": **16 sp, 400, #666666**, text box at x=96.0 dp (8 dp after the icon box); 'S' cap 30 px, x-height 23 px; fit Regular 16 sp w125 vs measured 124 px. Vertically centred in the pill.
- Post (create) button: touch 44.2 x 44.2 dp at x=315.0 dp (4 dp after the pill); glyph = rounded square with plus, 47x47 px (**17.9 dp**), outline 1.5 dp (3.9-4.1 px), colour **#666666**, centred at x=337.1 dp.
- Messaging button: touch 44.2 x 44.2 dp at x=359.2 dp; icon box 24 dp at (369.5, 34.3) dp; glyph speech bubble with 3 dots, 53x50 px (20.2 x 19 dp), outline 1.5 dp, **#666666**, centred at x=381.3 dp. Right margin 8 dp (403.4 -> 411.4).

### 1.3 Bottom navigation (reference only; ICR keeps its own)
- Container 73.1 dp: 1 dp top hairline **#E8E8E8** (y 841.1 dp, 3 px) with a faint shadow above it (8 px ramp #FEFEFE->#F7F7F7 over white content); item row **48 dp**; then the 24 dp gesture inset, all #FFFFFF.
- 5 tabs, each 81.9 dp wide; icon 24 dp at y = row top + 8.7 dp; label at y = row top + 30.5 dp.
- Labels **10 sp, 400** ('H' cap 19 px; fit "Home" w68 = PIL 10 sp; "My Network" w138 = PIL 138): selected **#191919**, unselected **#666666**. Icons: selected filled **#191919**, unselected filled **#8C8C8C**.
- Selected indicator: **2 dp (5 px) #191919** bar at the very top of the item row (just under the hairline), x 3.0-79.2 dp for tab 1 (tab width minus ~3 dp each side).

### 1.4 Scroll behaviour (frame comparison)
- Scroll offsets between consecutive frames were found by exact strip matching (`shift.py`): 1068-1415 px per swipe.
- **Both bars hide while scrolling down.** home-01..18: top bar hidden in all 18; bottom bar hidden in 16 of 18.
- The top bar is in the layout flow (collapsing app bar), not an overlay: when it came back (menu-post, opened from the state of home-08) the whole list moved down by exactly 116 px (44.2 dp) (author avatar top 561 px in home-08 -> 677 px in menu-post / back-check).
- In home-04 and home-13 the bottom bar was fully back (hairline at 841.1 dp, not mid-animation) while the top bar stayed hidden. Both were the two swipes where the list moved less than the gesture (935 px vs 1151-1178; 1043 px vs 1347-1415), i.e. the list stopped short. Whether that is "show on stop / end of loaded items" or "show on any up-scroll" cannot be told from stills.
- After a bottom sheet opened (post menu) the top bar was expanded again, and both bars stayed visible after the sheet closed (back-check, after-send, after-undo, after-composer, more-expanded).
- Not captured: an upward scroll, a half-collapsed top bar (so "snap" is unknown), animation durations.

---

## 2. Feed list

- Page background / gap colour **#E9E3DC**. Every gap is **4 dp (11 px)**: between the top bar and the first card (y 179-189 px), between modules, between posts.
- Cards are **full width (411.43 dp), no side margins, no corner radius, no border, no shadow**, background #FFFFFF. Verified on rows 184/888 (gap and divider span x 0-1079).
- Order seen at the top of the feed: "Recommended for you" module -> 4 dp -> "People you may know" module -> 4 dp -> posts. No other module types appeared in 18 scroll frames; all posts were single-image or text-only (no video, document, poll, repost, article or ad seen).
- Inner dividers: **1 dp #E8E8E8**. Between rows of a module they are inset **12 dp both sides** (x 32-1047 px); the divider above a module footer is full width.

---

## 3. Post card (person author) - geometry

Reference card: Kasun-post in home-01 (crop `card-full-h01.png`, card px 934-1953). All offsets below are from the card top (= gap bottom).

```
y (dp)   element
0        card top (white)
12       avatar 48 dp circle at x=12 (px: card 934, avatar 966-1091, x 32-157)
12       text column x=68.2..330.7 (262.5 dp wide): name row 18.75 | headline 14.06 | [CTA 14.06] | time row 16
12-3.8   "more" (⋮) and "hide" (X) 32 dp boxes, tops 3.8 dp above the avatar top
60.8/74.9 header text column ends (no CTA / with CTA)
65.0/79.2 header container ends (column + 4.2 dp bottom padding) = body block top
         body block: 4 dp pad + text (14/17.5) + 8 dp pad (4 dp if no media follows)
         media (full bleed, height from aspect)
         action bar 44 dp
         card bottom -> 4 dp gap
```

### 3.1 Header row (whole row is one tap target, 411.4 x 65.1 dp; 79.2 dp with the CTA line)
- **Avatar:** 48 dp circle, x 12 dp (32 px), top 12 dp (32 px) below the card top. Tap target = the avatar (48x48).
- **Text column:** x = 68.2 dp (avatar right 60.2 + 8 dp), width 262.5 dp (ends 330.7 dp, 8.7 dp before the ⋮ box).
- Baselines measured from the avatar top T (px -> dp), identical in every person post:
  - name baseline T + 39 px (14.86 dp) = top-aligned 16 sp natural line (0.928 em ascent).
  - headline baseline T + 78 px (29.7 dp).
  - CTA link baseline T + 115 px (43.8 dp) (only when present).
  - time-row text baseline T + 120 px (45.7 dp) without CTA; T + 157 px (59.8 dp) with CTA. In its 16 dp row the 12 sp text sits bottom-aligned (baseline = row top + 13.0 dp); the globe icon is centred in the row.
- **Name:** **16 sp, 600, #1A1A1A**, 1 line (row 18.75 dp). Fit: 'K' cap 30 px (16.07 sp); stem 5.51 px vs PIL SemiBold 5.42 / Bold 5.91; width 291 vs 290.
- **Badges after the name** (inline, vertically centred on the name row):
  - Verified: shield-with-check outline, glyph 34x38 px (13 x 14.5 dp) in a 16 dp box, **#404040**; starts ~13 px (5 dp) after the last name glyph (an NBSP + icon). Crop `verified-x6.png`.
  - Premium "in": gold rounded square **#C37D16** with white "in", 38x38 px (14.5 dp), ~13 px after the name. Crop `premium-badge-x6.png`. (No ICR equivalent expected.)
- **Degree " • 3rd+":** **12 sp, 400, #666666** ("3rd+" fit w60/61 px, Regular). Bullet 7x7 px (2.7 dp). Text sits ~1.6 dp higher than the name baseline (baseline T+13.2 dp): it is centred on the name row, not baseline-aligned. Gap badge->bullet 13-15 px. Accessibility text: "\u00A0 • 3rd+".
- **Headline:** **12 sp, 400, #666666**, **1 line, ellipsis "…"** at 262.5 dp. Fit Regular 12 sp (w547 vs 540, cov 0.98).
- **CTA link line** (e.g. "View my newsletter", "Visit my website"): **12 sp, 600, #0A66C2**, own 14.06 dp row between headline and time; touch target 48 dp tall centred on the line. Stem 4.10 px vs PIL SemiBold 4.06 / Bold 4.44.
- **Time row:** "20h • " **12 sp, 400, #666666** + globe icon (16 dp box, glyph 36x36 px = 13.7 dp, filled continents in a ring, **#404040**). Spacing: "h" -> bullet 11 px, bullet -> globe 12 px (~4.5 dp each). Accessibility: "20h • Visibility: Global". Crop `time-row-x6.png`.
- **⋮ (View more options):** 32 dp box at x=339.4 dp; icon 16 dp at (347.4, +8); glyph vertical 3 dots 8x34 px (3 x 13 dp), **#404040**; glyph centre x 355.4 dp, y = avatar top + 12.0 dp. Outer touch container 48 dp.
- **X (Hide Post):** 32 dp box at x=375.2 dp (3.8 dp after ⋮, 4.2 dp from the right edge); icon 16 dp; glyph 30x30 px (11.4 dp), **#404040**; centre x 391.2 dp, y = avatar top + 11.6 dp. Outer touch container 44.2 x 48 dp.
- Header spacing summary: card top -> avatar 12 dp; header column 48.75 dp (62.9 with CTA); header bottom padding 4.2 dp.

### 3.2 Company author variant (Brave post, home-17; crop `company-post-h17.png`)
- Logo box 48 dp at x=8.4 dp, top 8.4 dp below the card top; visible logo art ~40 dp (assumed 4 dp inset: logo visual left 12.4 dp, top 12.4 dp; not confirmable because the logo is transparent art). Logo is square (not clipped to a circle).
- Name at x=60.2 dp, top = logo box top + 3.8 dp: **16 sp, 600, #1A1A1A** + verified badge (16 dp, #404040). No degree, no headline.
- Time row directly under the name (16 dp). ⋮/X boxes top = logo box top.
- Header container 56.4 dp (8.4 + 48), body block follows immediately.

### 3.3 Body text (commentary)
- Container: full-width tap target. Text inset **12 dp left and right** (text box 12-399.4 dp; 'I' ink at 35 px with its 3.6 px side bearing -> box at 31.4 px). Longest observed line ends 396.6 dp.
- Style: **14 sp, 400, #1A1A1A**, line pitch **17.5 dp (46 px) = 1.25 em**, constant for every line including blank lines (blank line = one full line; measured on 30+ lines). Fit: 'A' cap 27 px, x-height 20 px; Regular cov 0.95-0.96; stems 3.15-3.27 px.
- Vertical: first baseline = block top + 17.0 dp (45 px) = 4 dp padding + Roboto ascent 12.99 dp (first ascent not padded). Last baseline -> media top = 30 px (11.43 dp) = descent 3.42 + **8 dp**. Text-only post: last baseline -> action bar top = 20 px (7.6 dp) = descent + **4 dp**. Measured block heights: 2 lines 46.9 dp, 3 lines 63.6 dp (media follows), 3 lines 59.8 dp (no media).
  - Flutter equivalent: `TextStyle(fontSize: 14, height: 1.25)` + `TextHeightBehavior(applyHeightToFirstAscent: false, applyHeightToLastDescent: false)`, padding top 4, bottom 8 (media follows) or 4 (action bar follows).
- Header -> first body baseline: avatar top + 70.1 dp (184 px) without CTA; + 84.2 dp (221 px) with CTA (verified on 4 posts).
- **Truncation:** at most **3 rows** (a blank row counts). If row 3 would be blank, stop after row 2 (trailing blank rows are dropped). The shown text then gets **"…" + U+00A0 + "more"** appended at the end of the last row, cutting whole words to fit (observed endings: "packages do… more", "compilation… more", "user… more", "Notifications!… more", "see.… more" - the ellipsis is added even when the paragraph ended naturally).
  - "…" keeps the body colour **#1A1A1A**; **"more" = 14 sp, 400, #666666** (fit w82 = PIL Regular 82). Crop `more-x4.png`.
- **Expanded ("more" tapped):** text expands **in place** in the same card (more-expanded.png): all lines, same style, blank lines kept, no "less" link at the end, media follows. The top bar was visible again in that frame.
- **Links / mentions / URLs in the body:** **14 sp, 700, #0A66C2**, no underline. Stems 5.14-5.35 px vs PIL Bold 5.17 / SemiBold 4.74 (blue text measures equal to PIL, see §0). Seen on an auto-linked domain, a company mention and an "https://lnkd.in/…" URL.
- **Bold runs** (content bold): 700, #1A1A1A (stems ~4.9-5.0 px dark-text = Bold). Emoji inline at text size.
- Long expanded posts: text stays 14/17.5 throughout.

### 3.4 Media (single image)
- **Full bleed**: x 0-411.43 dp, no padding, no radius, no border. Directly below the body block (whose 8 dp bottom padding is the only space above it); the action bar sits **directly** under the media (0 dp).
- Height = width / aspect ratio of the image, portrait **clamped at 4:5** (max height 514.3 dp = 1350 px). Unclipped heights seen: 231.6 dp (1.776, 16:9), 215.6 dp (1.908, 1.91:1), 411.4 dp (1:1, x2), 450.3 dp (0.914), 457.1 dp (0.900), 514.3 dp (0.800, x3).
- An image narrower than 4:5 is **fitted (not cropped) inside the 4:5 box with white (#FFFFFF) side bars**: home-07 image content x 49-1031 px, white bars 49 px (18.7 dp) each side, box 1350 px tall.
- Widest landscape clamp: not observed (1.908 was the widest unclipped image).
- A "cr" content-credentials badge (32 dp at 12.2 dp inset) appears on some images: LinkedIn-specific, skip.

### 3.5 Action bar (social bar)
- Height **44 dp (116 px)**, white, directly under media (or under the text block). No counts row above it, no divider. The card ends at its bottom edge (then the 4 dp gap).
- Row padding **12 dp left and right**; items are **content-width, left-aligned**, separated by **2 dp (5 px)**.
- Item = [8 dp][icon 20 dp][4 dp][count][8 dp]; without a count the item is 40 dp (Send always; Comment/Repost when 0). Measured widths: 40.4 dp (no count), 48.4 (1 digit), 56.4 (2 digits), 75.4 ("1,606": 35.3 dp text). Glyph centre = item left + 17.9 dp (47 px); count text box = item left + 32 dp. From the dump: icon View 20.2 dp at item left + 8.0, count View at icon right + 4.2.
  - Order: Like (thumbs-up outline), Comment (round speech bubble, tail bottom-left), Repost (two arrows forming a square loop), Send (paper plane, pointing up-right).
  - Icons: outline, stroke ~1.5 dp (3.9-4.3 px), **#404040**, glyphs 44x49 px (like), 49x45 (comment), 41x49 (repost), 47x48 (send).
  - Counts: **14 sp, 600, #404040**, digits vertically centred on the bar (digit cap centre = bar centre). Stems 4.6 px vs PIL SemiBold 4.74. Format "1,606" (comma thousands, no K abbreviation seen).
  - The number next to Like is the **total of all reactions** ("1,606" with content-desc "1,606 reactions").
  - Zero comments / zero reposts: icon only (no "0").
- Example positions (Kasun card, bar top 1838 px): like glyph x 57-100, "30" 118-157, comment 208-256, "3" 271-288, repost 344-384, "2" 403-421, send 471-517, faces 944-1045.
- **Reaction faces cluster** (right side): faces **16 dp** each (visible disc 38 px = 14.5 dp + ~1 dp white ring), horizontal **step 12 dp (32 px), overlap 4 dp**, later faces drawn **on top** (z increases to the right), white ring separates them. Right edge at 399.2 dp (**12 dp** right margin). Cluster width: 1 face 16 dp, 2 faces 28.2 dp, 3 faces 40.4 dp. Vertically centred. Max 3 faces, ordered by reaction count (Like first in every sample; matches the Reactions sheet counts 88/4/2 = Like, Insightful, Love). Tap target = cluster (opens Reactions).
  - Face art (LinkedIn's own): Like = blue disc #378FE9 / thumb #D0E7FF with navy outline; Love = #DE704A disc / #FFF3F1 heart with dark-red outline; Insightful = #F5BB5C disc / #FDF2DF bulb; Celebrate = green disc, light-green #DDF6CE hands with #175006 outline; a purple #771971 disc with a gold star (reaction name not verified). Crops `faces3-x8.png`, `faces-compare-x6.png`, `reactor-tabs-x2.png`.

### 3.6 Hide (X) -> in-place panel (hide-panel.png; crop `hide-panel-crop.png`)
- The post card is replaced by a panel of the same full width; 4 dp gaps above and below remain. Panel height 187 dp.
- Row 1 (40.8 dp: 12.2 dp top pad, 16.4 dp text line, 12.2 dp bottom): "Post hidden in feed. You'll get less like this." **14 sp, 600, #1A1A1A** at x=12.2 dp; "Undo" **14 sp, 600, #0A66C2**, right edge at 391.2 dp (touch 48 x 32 dp).
- Divider 1 dp #E8E8E8, inset 12 dp both sides.
- Then 3 rows, **48.4 dp** each, x 12.2-399.4 dp: icon 24 dp at x=12.2 dp (#1A1A1A outline), text at x=48.4 dp **14 sp, 600, #1A1A1A**: "Hide posts by <author name>" (eye-slash), "Seems like AI slop" (diamond with "!"), "Report post" (flag). No bottom padding after the last row.

---

## 4. Modules between posts (home-00; crop `top-and-modules-h00.png`)

### 4.1 "Recommended for you" (follow suggestions)
- Card: top at gap end; **title row 44.6 dp**: title text box at x=12.2 dp, 16 dp below the card top, 12.2 dp bottom.
  - Title "Recommended for you": **14 sp, 600, #1A1A1A** ('R' cap 26 px; 'd' stem 4.65 px = SemiBold). No action on the right.
- Rows (3 shown): vertical padding **8 dp**; row height = 8 + max(48, text column) + 8 (seen 67.0 and 84.6 dp).
  - Logo box 48 dp at x=16 dp, top = row top + 8. Square art, no frame (visible art ~40 dp in the sample).
  - Text column at x=72 dp (8 dp after the logo), width 246.9 dp (ends 12 dp before the button):
    - name **16 sp, 600, #1A1A1A** (1 line, 18.75 dp)
    - description **14 sp, 400, #1A1A1A**, up to 2 lines at 17.5 dp pitch (2 lines = 33.9 dp)
    - reason row (16 dp tall, no gap above): trending icon 16 dp at x=72 (glyph 39x25 px, #666666) + 4.2 dp + "Popular on LinkedIn" **12 sp, 400, #666666** at x=92.2 dp.
  - **Follow** button: outlined pill **64.4 x 32 dp**, radius 16 dp, border **1 dp #0A66C2**, fill white, text "Follow" **14 sp, 600, #0A66C2** centred (~12 dp horizontal padding), right edge 395.4 dp (**16 dp** right margin), vertically centred on the 48 dp logo (button top = logo top + 8).
  - Divider between rows: 1 dp #E8E8E8 inset 12 dp.
- Footer: full-width divider 1 dp #E8E8E8, then a **48.4 dp** row: "Show more" **16 sp, 600, #404040** + 8.8 dp + arrow-right icon (glyph 43x35 px = 16.4 x 13.3 dp, #404040; 24 dp icon), the pair centred horizontally, text vertically centred.

### 4.2 "People you may know"
- Title row 44.6 dp: "People you may know" **14 sp, 600, #1A1A1A** at x=12.2 dp, 16 dp from the top; at the right an arrow-right icon (16 dp icon, glyph 33x26 px = 12.6 x 9.9 dp, **#1A1A1A**), centre x 391.2 dp (right margin ~12 dp), centred on the title.
- Rows (3 shown), padding 8 dp, heights 69.3 / 88.8 / 88.8 dp:
  - Photo **48 dp circle** at x=16 dp.
  - Text column x=72 dp, width 235.8 dp (ends 12 dp before the button):
    - name **16 sp, 600, #1A1A1A** + verified badge (16 dp, glyph 34x38 px, #404040)
    - headline **14 sp, 400, #1A1A1A**, **max 2 lines**, ellipsis "…", pitch 17.5 dp
    - **4 dp gap**, then reason row: "Based on your profile" **12 sp, 400, #666666** (14.1 dp line), or 16 dp row with a clock icon 16 dp (#666666) + 4.2 dp + "Recently active on the feed" at x=92.2 dp.
  - **Connect** button: outlined pill **75.4 x 32 dp**, radius 16, border 1 dp #0A66C2, text "Connect" **14 sp, 600, #0A66C2**, right edge 395.4 dp, top = photo top.
  - Dividers 1 dp #E8E8E8 inset 12 dp.
- Footer: full-width divider, then a **48 dp** row: "Show all" **14 sp, 600, #404040** + 7.2 dp + arrow (16 dp icon, glyph 12.6 x 9.9 dp, #404040), centred.
- Note the two footers differ: "Show more" 16 sp with a 24 dp arrow, "Show all" 14 sp with a 16 dp arrow.

---

## 5. Sheets

Scrim behind every sheet: **black 60%** (white -> #666666, #B2B2B2 -> #474747). Three different sheet shells were seen:

| Sheet | Top corner radius | Handle | Bottom |
|---|---|---|---|
| Post menu (Compose) | **28 dp** (74 px; fit r=74 px) | 48 x 4 dp **#1A1A1A**, top 12.2 dp below sheet top, in a 24 dp control bar | white to the screen bottom (covers gesture area) |
| Repost, Send (View-based) | **16 dp** (42 px) | 48 x 4 dp **#191919**, top 9.9 dp below sheet top, 24 dp grip bar | sheet ends above the 24 dp gesture area; scrim shows there |
| Comments, Reactions | **8 dp** (21 px) | 48 x 4 dp #1A1A1A, top 12.2 dp below sheet top, 24 dp control bar | ends above gesture area |

### 5.1 Post ⋮ menu (menu-post.png; crop `menu-sheet-crop.png`)
- Sheet wraps its content: top at 574.9 dp (1509 px) for 6 rows. 24 dp control bar, then rows, then the 24 dp gesture inset (white).
- Rows **48.4 dp** (127 px pitch), full width. Icon **24 dp at x=16 dp**, vertically centred (#404040 outline, glyphs 16-22 dp). Text box at **x=48 dp**: **14 sp, 600, #404040** (line 16.4 dp; fit SemiBold, darkest #404040).
- Items in order: **Save** (bookmark), **Share via** (share: 3 connected nodes), **Hide posts by <author name>** (eye with slash), **Not interested** (thumbs-down), **Seems like AI slop** (diamond with "!"), **Report post** (flag).

### 5.2 Repost sheet (sheet-repost.png)
- Sheet top 729.5 dp; grip bar 24 dp; content 16 dp top padding; bottom padding 16 dp; sheet height 160.8 dp.
- Two full-width buttons, x **16-395.4 dp** (379.4 dp wide), **48.4 dp** tall, **8 dp** apart, pill (radius = half height):
  1. "Repost with thoughts": outlined, border **1 dp #0A66C2**, white fill, pencil-in-square icon 24 dp **#0A66C2**, text **16 sp, 600, #0A66C2**.
  2. "Repost instantly": filled **#0A66C2**, repost icon 24 dp white, text **16 sp, 600, #FFFFFF**.
  - Icon + 4.2 dp + text, the pair centred in the button.

### 5.3 Send sheet (sheet-send.png)
- Sheet top 672.0 dp, height 218.3 dp; 24 dp grip bar.
- Title "Send as message" **16 sp, 600, #1A1A1A** at x=16 dp, 12.2 dp below the grip bar.
- Search field: x 16-395.4 dp, **32 dp** tall, fill **#F2F2F2**, radius **4 dp**, no border; search icon 16 dp at x=28.2 dp (75% black = #3D3D3D on the grey); placeholder "Search" **14 sp, 400, 60% black (#616161 on #F2F2F2)** at x=56.4 dp. 8 dp below the title.
- Full-width divider 1 dp #E8E8E8, 4.2 dp under the field.
- Share row 22 dp below the divider: tiles **80 dp** wide, **8 dp** apart, first at x=0; circle **48 dp** centred (x 16-64 in tile 1), fill **#F4F2EE** with a 24 dp icon (75% black); label **12 sp, 400, #404040**, centred, 4.2 dp under the circle. Tiles: "Share via" (share icon), "Copy link" (link icon), then installed apps ("Messages", "Gmail") with their own icons.

### 5.4 Comments sheet (comments-open.png; crops `comment1.png`, `reply-author-x2.png`, `thread-curve-x8.png`)
- Expanded sheet: top at **73.1 dp** (192 px), i.e. ~49 dp of the feed visible under the status bar; radius 8 dp; 24 dp control bar with handle.
- Sort control: "Most relevant" **14 sp, 400, #1A1A1A** at x=12.2 dp + filled caret-down (16 dp icon at x=100.2 dp, glyph 24x13 px, #1A1A1A); row 44.2 dp.
- **Comment row** (top-level):
  - Avatar **32 dp circle** at x=12.2 dp (inside a 48 dp touch box at x=4.2), top = row top + 8 dp.
  - Content column at **x=52.6 dp**.
  - Line 1 (16.4 dp, top = avatar top): name **14 sp, 600, #1A1A1A** + (badge) + " • 3rd+" **12 sp, 400, #666666**; on the right: time "21h" **12 sp, 400, #666666** (right-aligned, ends at 319.2 dp), "Follow" **14 sp, 600, #0A66C2** (text at 327.2 dp; touch 56 x 32.4 dp), ⋮ 16 dp icon in a 32 dp box at x=375.2 dp.
  - Line 2: headline **12 sp, 400, #666666**, 1 line, ellipsis (14.1 dp).
  - Body: 8 dp below the headline; **14 sp, 400, #1A1A1A**, 17.5 dp pitch, trimmed first/last line (3 lines = 51.4 dp); "@mention" at the start of a reply in **14 sp, 700, #0A66C2**.
  - Reaction row 42.3 dp, 4.2 dp under the body: like icon 20 dp at x=54.5 dp + **8 dp** + count **14 sp, 400, #1A1A1A**; then reply (speech bubble) icon 20 dp at x=104.4 dp + 8 dp + count. Icons #404040. Right side: who reacted (reaction badge 16 dp + reactor avatar 24 dp, overlapping), right edge 399.2 dp.
- **Thread line:** **2 dp (5 px) #E8E8E8**, centred under the parent avatar (x 27-29 dp), from the parent's 48 dp avatar box bottom (8 dp below the visible avatar) down; ends with a **quarter-circle of ~8 dp radius** turning right, horizontal stub ending at **x = 44.2 dp** (the parent avatar's right edge), at the vertical centre of the next child element (reply avatar centre, or the centre of the notice row).
- Replies: indented **40 dp** (avatar at x=52.2 dp, content at 92.6 dp); same anatomy. The post author's reply shows an **"Author" chip**: text **14 sp, 400, 75% black (#3A3A3A on the chip)**, chip fill **#E8E8E8**, height 16.4 dp (no vertical padding), **8 dp** horizontal padding, radius **4 dp**, 4 dp after the name.
- Notice row (49.9 dp): "Some replies may not be displayed in the **Most relevant** view. To see these replies, select **Most recent**." **14 sp, 400, #666666** with the two bold runs at **700** in the same #666666 ('l' stem 4.99 px grey = Bold; SemiBold text on the same screens measures 4.6-4.7 px), x=52.2 dp, 2 lines, 8 dp vertical padding.
- **Comment box at the foot** (57.9 dp bar): full-width divider 1 dp #E8E8E8 on top; avatar 32 dp at x=12.2 dp; input pill x **52.2-399.2 dp**, **44.2 dp** tall, fully rounded, border **1 dp #E8E8E8**, no fill; placeholder "Add a comment..." **14 sp, 400, #666666** at x≈73.5 dp; 4 dp under the pill.

### 5.5 Reactions sheet (reactors.png; crop `reactor-avatar-badge-x4.png`)
- Same shell as comments (top 73.1 dp, radius 8 dp, handle).
- Title "Reactions" **20 sp, 600, #1A1A1A** at x=16 dp (line 23.6 dp), directly under the 24 dp control bar.
- Tabs row **48 dp**, tabs **89.9 dp** wide each, left-aligned: "All 94" (text only, x=24.4 dp in tab), then [reaction icon 24 dp + count] tabs ("88", "4", "2"), icon at tab left + 19.8 dp, count right after it.
  - Selected tab text **16 sp, 600, #01754F**; unselected counts **16 sp, 600, #404040**.
  - Selected indicator **2 dp (5 px) #01754F**, full tab width (0-89.9 dp), sitting on a full-width **1 dp #E8E8E8** divider.
- Rows **80 dp**, x 16-395.4 dp:
  - Avatar block 64 dp at x=16: photo **52.2 dp circle** at x=22.1 dp, reaction badge **20 dp** (with ~1 dp white ring) overlapping the bottom-right (badge at 59.8 dp, 51.8 dp from the block top).
  - Text column x=88 dp, width 207.2 dp: name **16 sp, 600, #1A1A1A** + " • 3rd+" **12 sp, 400, #666666** (name ellipsizes), headline **12 sp, 400, #1A1A1A** (dark, not grey), max 2 lines, pitch 15 dp (12/1.25).
  - Action at the right (text button, **no border**): "+" icon 16 dp + "Follow", or person-plus icon + "Connect"; **14 sp, 600, #0A66C2**, icon #0A66C2; touch 32 dp tall, right edge 395.4 dp.
  - Separator **1 dp #E8E8E8 from x=88 dp to 395.4 dp** (inset to the text column, 16 dp right margin).

---

## 6. Photo viewer and composer (main facts only)

### 6.1 Photo viewer (photo-viewer.png)
- Full screen **#000000**; status bar over black; bottom area a dark ramp (#0F1214 -> #1A1E22).
- Back arrow top-left: 48.4 dp box at (8, 24) dp, glyph light grey (#C1C2C2).
- Image fitted to the full width, centred vertically.
- Right action rail (x ≈ 347-411 dp): Like (32 dp icon) with count below, Comment + count, Repost + count, Send, all white outline icons, counts **14 sp** white; rail boxes 64 dp wide, ~61 dp pitch.
- Bottom: avatar ~40 dp at x≈16 dp; name **16 sp, 600**, near-white (#E7E7E8) + verified badge; headline **12 sp**, light grey, 1 line; caption 1 line **14 sp** white with "… more" (grey) at x=12 dp; "…" overflow (more options) at the right of the caption row.

### 6.2 Composer ("post box", composer.png)
- White full screen. Top row: X close (24 dp icon, glyph 15.6 dp #404040, 48.4 dp touch at y=40.4 dp); avatar **40 dp** circle at x≈56.8 dp; "Anyone ▾" **14 sp, 600, #1A1A1A** with a filled caret; under it "Add collaborators" **12 sp, 400, #666666**; right: schedule (clock) round button 32 dp fill #E8E8E8; **"Post"** pill 57.9 x 32 dp, radius 16, disabled = fill **#E8E8E8**, text **14 sp, 600, #A3A3A3**.
- A dismissible tip card (LinkedIn "Collaborative Posts") - LinkedIn-specific, skip.
- Placeholder "Share your thoughts ..." **18 sp, 400, #666666** at x=12.2 dp.
- Bottom right: two round 32 dp buttons (media/photo, "+"), fill #E8E8E8.
- The floating vertical pill (mic/backspace/enter/emoji) on the left is the emulator keyboard, not LinkedIn.

---

## 7. Type scale (all Roboto)

| Role | sp | weight | colour | line box / pitch | evidence |
|---|---|---|---|---|---|
| Top-bar search hint | 16 | 400 | #666666 | view 21.7 dp | cap 30 px; fit w124 vs 125 |
| Module title | 14 | 600 | #1A1A1A | 16.4 | cap 26 px; stem 4.65 |
| Module row name | 16 | 600 | #1A1A1A | 18.75 | fit w331 vs 332 |
| Module description / PYMK headline | 14 | 400 | #1A1A1A | 17.5 pitch | fit cov 0.95 |
| Module reason line | 12 | 400 | #666666 | 14.06 | fit w272 = 272 |
| "Show more" footer | 16 | 600 | #404040 | 18.75 | fit w210 = 210 |
| "Show all" footer | 14 | 600 | #404040 | 16.4 | fit |
| Follow / Connect pill text | 14 | 600 | #0A66C2 | 16.4 | stem 4.74 = SemiBold |
| Post author name | 16 | 600 | #1A1A1A | 18.75 | cap 30 px; stem 5.51 |
| Degree " • 3rd+" | 12 | 400 | #666666 | centred in name row | fit |
| Post headline | 12 | 400 | #666666 | 14.06, 1 line | fit |
| CTA link under headline | 12 | 600 | #0A66C2 | 14.06 | stem 4.10 vs 4.06 |
| Post time | 12 | 400 | #666666 | 16 row | fit w49 = 49 |
| Body | 14 | 400 | #1A1A1A | 17.5 pitch | cap 27 px; 46 px pitch |
| Body "more" | 14 | 400 | #666666 | - | fit w82 = 82 |
| Body links / mentions / URLs | 14 | 700 | #0A66C2 | - | stems 5.14-5.35 vs 5.17 |
| Body bold runs | 14 | 700 | #1A1A1A | - | stems ~5.0 |
| Action counts | 14 | 600 | #404040 | - | stems 4.6 |
| Bottom-nav label | 10 | 400 | #666666 / #191919 | - | cap 19 px |
| Post-menu sheet row | 14 | 600 | #404040 | 16.4 | fit |
| Hide panel heading and rows | 14 | 600 | #1A1A1A | 16.4 | fit |
| Undo | 14 | 600 | #0A66C2 | - | stem 4.75-4.93 |
| Repost sheet buttons | 16 | 600 | #0A66C2 / #FFFFFF | 18.7 | fit |
| Send sheet title | 16 | 600 | #1A1A1A | 18.7 | fit |
| Send search placeholder | 14 | 400 | 60% black on #F2F2F2 = #616161 | 16.4 | |
| Share tile label | 12 | 400 | #404040 | 15.2 view | fit |
| Comments sort | 14 | 400 | #1A1A1A | 16.4 | fit |
| Comment name | 14 | 600 | #1A1A1A | 16.4 | fit |
| Comment degree, time | 12 | 400 | #666666 | 14.1 | fit |
| Comment headline | 12 | 400 | #666666 | 14.1, 1 line | fit |
| Comment Follow | 14 | 600 | #0A66C2 | 16.4 | fit |
| Comment body | 14 | 400 | #1A1A1A | 17.5 pitch | fit |
| Comment like/reply counts | 14 | 400 | #1A1A1A | 16.4 | stems 3.5-3.9 |
| Replies notice | 14 | 400 (bold runs 700) | #666666 | 17.5 pitch | stem 4.99 on bold run |
| "Author" chip | 14 | 400 | 75% black (#3A3A3A on #E8E8E8) | 16.4 | |
| "Add a comment..." | 14 | 400 | #666666 | | fit |
| Reactions title | 20 | 600 | #1A1A1A | 23.6 | fit |
| Reactions tab (selected / other) | 16 | 600 | #01754F / #404040 | 18.7 | fit |
| Reactions row name | 16 | 600 | #1A1A1A | 18.75 | fit |
| Reactions row headline | 12 | 400 | #1A1A1A | 15 pitch, 2 lines | fit |
| Composer placeholder | 18 | 400 | #666666 | 21.3 | fit |
| Composer "Anyone" / "Add collaborators" | 14 / 12 | 600 / 400 | #1A1A1A / #666666 | | fit |

Single-line labels use Roboto's natural line box (1.1719 em: 12 sp -> 14.06 dp, 14 -> 16.41, 16 -> 18.75, 20 -> 23.44); multi-line text uses 1.25 em pitch with the first ascent and last descent not padded.

---

## 8. Colours

| Hex | Role |
|---|---|
| #FFFFFF | status bar, top bar, cards, sheets, search pill fill, bottom nav |
| #E9E3DC | feed background / 4 dp gaps between cards and modules |
| #E8E8E8 | all 1 dp dividers (module rows, footers, hide panel, sheets), bottom-nav hairline, comment thread line (2 dp), comment-box border, Author chip fill, Reactions tab divider, composer disabled Post / round buttons |
| #E7E7E7 -> #FEFEFE | 6 dp shadow ramp under the status bar when the top bar is collapsed |
| #B2B2B2 | search pill border (30% black) |
| #1A1A1A | primary text (90% black): names, body, titles, module descriptions, hide panel, PYMK header arrow, Compose sheet handles, comment counts |
| #191919 | bottom-nav selected icon/label/indicator, View-based sheet grip |
| #404040 | icons (action bar, ⋮, X, globe, verified badge, search icon, menu icons), action counts, post-menu text, footers "Show more"/"Show all", Reactions tab counts, share-tile labels (75% black) |
| #666666 | secondary text (60% black): headline, degree, time, "more", reason lines, placeholders, top-bar create/messaging icons and search hint, bottom-nav labels, replies notice; also the sheet scrim result over white |
| #8C8C8C | bottom-nav unselected icons (45% black) |
| #A3A3A3 | disabled "Post" text in the composer |
| #F2F2F2 | Send-sheet search field fill (5% black) |
| #F4F2EE | Send-sheet share-tile circles |
| #0A66C2 | LinkedIn blue: links/mentions, CTA line, Follow/Connect text + 1 dp pill borders, Undo, Repost buttons (outline + fill), comment Follow |
| #01754F | Reactions selected tab text + 2 dp underline |
| #C37D16 | Premium "in" badge |
| rgba(0,0,0,0.6) | scrim behind every sheet |
| #000000 | photo viewer background |
| #378FE9, #D0E7FF | Like face disc / thumb |
| #DE704A, #FFF3F1 | Love face disc / heart |
| #F5BB5C, #FDF2DF | Insightful face disc / bulb |
| #DDF6CE, #175006 | Celebrate face hands / outline (disc green) |
| #771971 | purple face disc with gold star (reaction name unverified) |
| #E6E3DD, #778FA5, #9DB3C7 | ghost (no photo) avatar |

---

## 9. Exact English strings seen (LinkedIn UI, not user content)

Top bar: "Search". Modules: "Recommended for you", "Popular on LinkedIn", "Follow", "Show more", "People you may know", "Based on your profile", "Recently active on the feed", "Connect", "Show all". Post: " • 3rd+", "View my newsletter", "Visit my website", "20h • " (+globe), "…\u00A0more". Accessibility: "Reaction button state: no reaction", "Comment", "Repost", "Send", "94 reactions", "View more options", "Hide Post", "Visibility: Global", "View image". Post menu: "Save", "Share via", "Hide posts by <name>", "Not interested", "Seems like AI slop", "Report post". Hide panel: "Post hidden in feed. You'll get less like this.", "Undo". Repost: "Repost with thoughts", "Repost instantly". Send: "Send as message", "Search", "Share via", "Copy link". Comments: "Most relevant", "Follow", "Author", "Some replies may not be displayed in the Most relevant view. To see these replies, select Most recent.", "Add a comment...". Reactions: "Reactions", "All 94", "Follow", "Connect". Composer: "Anyone", "Add collaborators", "Share your thoughts ...", "Post". Bottom nav: "Home", "Jobs", "My Network", "Notifications", "More".

---

## 10. Not measured / uncertain

- Top-bar avatar: visible 22.9 dp; whether the asset is 24 dp with a white ring is unknown.
- Company logo inset inside its 48 dp box (assumed 4 dp, i.e. 40 dp art) and whether logos get a corner radius: not determinable (transparent logo art).
- Bar behaviour on scroll **up**, snap, and animation timings were not captured (see §1.4 for what was seen).
- Pressed/ripple states, long-press reactions picker, the reaction-picker layout, liked (active) state colours of the Like button: not captured.
- Max landscape aspect (min media height) not observed; portrait clamp 4:5 with fit + white side bars seen once.
- Name of the purple-star reaction face not verified; reaction artwork is LinkedIn's.
- Dark mode not captured.
- Bottom-nav label measured at 10 sp although its view is 13.7 dp tall (font padding).
- All sizes assume the device font scale 1.0.

## 11. Crops (all in `scratchpad/work/li-crops/`)

`topbar-x2.png` (top bar), `module-title-x3.png`, `top-and-modules-h00.png` (top bar + both modules), `card-full-h01.png` (one full post card px 923-1964 for side-by-side comparison), `post-header-h01.png`, `header-newsletter-x2.png` (CTA line), `time-row-x6.png`, `premium-badge-x6.png`, `verified-x6.png`, `company-post-h17.png`, `text-only-post-h18.png`, `more-x4.png`, `mathbold-x3.png`, `actionbar-h18-x2.png`, `faces3-x8.png`, `faces-compare-x6.png`, `reactor-tabs-x2.png`, `reactor-avatar-badge-x4.png`, `hide-panel-crop.png`, `menu-sheet-crop.png`, `comment1.png`, `reply-author-x2.png`, `thread-curve-x8.png`, `collapsed-bar-shadow-h07.png`, `_m3.png` / `_m4.png` (frame montages).

Reference landmarks in `li/home-01.png` for a pixel diff of one card: gap 923-933 px; card top 934; avatar x 32-157 y 966-1091; name baseline 1005; headline baseline 1044; time baseline 1086; ⋮ glyph x 929-936 y 981-1014; X glyph x 1012-1041 y 982-1011; body block top 1105, baselines 1150/1196/1242; image 1272-1837; action bar 1838-1953 (like glyph x 57-100, "30" 118-157, comment 208-256, "3" 271-288, repost 344-384, "2" 403-421, send 471-517, faces 944-1045); next gap 1954-1964.
