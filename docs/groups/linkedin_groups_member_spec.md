# LinkedIn Android groups: what a MEMBER sees (measured spec)

Source: 19 captures of LinkedIn Android 4.1.1276 taken right after joining one public group, while a member, and after
leaving it: `scratchpad/li/groups/m01-joined` … `m16-left` (1080 x 2400 px, density 420 = 2.625 px per dp, status bar
24 dp, gesture inset 24 dp, screen 411.43 x 914.29 dp), each PNG with the uiautomator XML of the same name.
`scratchpad` = the research session's temporary folder, outside the repository; the captures are kept in the private
folder `E:/ICR/linkedin-captures/li/groups/`, outside every repository (GROUPS.md S6).
For comparisons: the same group seen by an outsider (`g14-group2`), two other groups seen by an outsider (`g05`,
`g15`), the outsider's more sheet (`g06`) and Groups page (`g02`), and the home feed captures behind
[`../timeline/linkedin_android_spec.md`](../timeline/linkedin_android_spec.md) (called **the timeline spec** below;
its section numbers are quoted as "timeline §3.5").

Crops and scripts for this report are in `scratchpad/work/groups-member/` (crops in `crops/`, dp outlines of every dump
in `dumps/`). Scripts: `pxa.py` (colour runs, ink boxes, crops), `auto.py` / `tfit.py` (Roboto size fit by width,
height and coverage), `wt.py` (weight by stem width), `radius.py` (radius of a stroked corner), `fillr.py` (radius of a
filled corner).

**Privacy.** The captures show real people and a real group. Nothing here names them: `<group name>`, `<admin name>`,
`<member name>`, `<your name>`, `<headline>` and `<note text>` stand for what was on screen, and counts that would
identify the group are written as `<N>`.

## 0. Conventions and how values were derived

- 1 dp = 2.625 px; a 1 dp hairline is 3 px. dp values are nominal with the measured px in brackets where it matters.
  Positions are screen dp from the top-left corner (status bar included), unless a row says "from the card top".
- Text size is fitted on rendered width, ink height and coverage against static Roboto (`assets/fonts/Roboto-*.ttf`).
  Weight is read from the median stem width in the x-height zone (`wt.py`); the method was checked on the home feed:
  the "Recommended for you" module title (timeline §4.1, 14 sp 600) measures 4.65 px, ratio 0.98 to PIL SemiBold, and
  a post author name (16 sp 600) 5.34 px, ratio 0.985. **Several texts on the group screens measure a lighter stem than
  that**: 14 sp names at 4.17-4.24 px (ratio 0.96-0.98 to PIL Medium, 0.88-0.90 to SemiBold). They are written below
  as **500**. The home feed was said to use 400/600/700 only (timeline §0); these group screens add 500. Where the app
  has no 500 style, the nearest is the home feed's 600 at the same size.
- Colours are sampled hex of solid pixels (darkest pixels for text). LinkedIn's greys are black at an alpha (timeline
  §0): #191919 / #1A1A1A = 90% black (both roundings occur), #404040 = 75%, #5D5D5D = 60% over #E8E8E8, #666666 = 60%,
  #8C8C8C = 45%, #E8E8E8 = 9%. LinkedIn blue #0A66C2; LinkedIn green (selected pill, radio) #01754F.
- Single-line text views on these screens carry Android's font padding: a 16 sp line is a 21.7 dp view, 14 sp
  19.4 dp (some 16.4 dp), 12 sp 16.4 dp. Multi-line text keeps Roboto's natural pitch unless stated (14 sp: 16.4 dp;
  16 sp: 18.75 dp). Two exceptions: a group post's body is 18.29 dp (§10.3) and the home feed's 17.5 dp (timeline §3.3).
- "Sticky" means outside the scrolling view in the dump and unmoved between frames.
- Words are quoted exactly as LinkedIn shows them, with `<…>` placeholders for content.

---

## 1. Joined: the welcome-note screen (m01-joined, m02-welcome-end)

Shown full screen right after "Join" on a group that has a welcome note. m01 and m02 are the same frame (same scroll
position): in m01 a toast covers the foot; in m02 the toast has gone and the "Continue to group" bar shows. The outsider
never sees this screen; the home feed has no equivalent. Crops: `m02-welcome-top.png`, `m02-admin-row-x2.png`,
`m02-cta-bar.png`, `m01-toast.png`, `toast-corner-m01-x6.png`.

### 1.1 Frame (what scrolls, what is sticky)
- Background #FFFFFF everywhere, status bar white with dark icons.
- **Sticky top bar** (`groups_welcome_msg_close_toolbar`): 56 dp tall under the status bar (24-80 dp), white, **no
  title**. Close button 56 x 56 dp at x 0: X glyph 41 x 41 px (**15.6 dp**, i.e. a 24 dp close icon, LiGlyph.close at
  24 dp), stroke ~1.5 dp, **#666666** (the home composer's close is #404040, timeline §6.2), centred at (27.8, 51.8) dp.
- **Divider 1 dp #E8E8E8** full width at 80.0 dp, under the bar.
- Scroll view 81.1-832.8 dp holds the illustration, the two headings and the note card.
- **Sticky bottom bar**: divider 1 dp #E8E8E8 full width at 832.8 dp; then 4 dp; the button (48 dp touch, 32 dp
  visible); 4 dp; then the 24 dp gesture inset (white).

### 1.2 Illustration and headings (all centred)
- Illustration: **128 x 128 dp** at x 141.7, top 105.1 dp (**24 dp** below the divider), LinkedIn's spot art (two
  figures giving a high five on a bench under a tree, flat colours on a pale-blue half disc). ICR needs its own 128 dp
  spot illustration; nothing to match pixel for pixel.
- Headline "Welcome to <group name>": top 249.1 dp (**16 dp** under the illustration), view 21.7 dp, **16 sp, 700,
  #191919**, centred in x 16-395.4 dp, baseline 266.3 dp (stem 5.75 px = Bold ratio 0.973; width = PIL Bold 16 sp).
- Sub-heading "Group admin sent you this note": directly under it (view top 270.9 dp, 21.7 dp), **16 sp, 400,
  #666666**, centred, baseline 288.0 dp. No gap between the two views.

### 1.3 The note card
- Card x **16-395.4 dp** (379.4 dp wide), top 308.6 dp (**16 dp** under the sub-heading). Border **1 dp #E8E8E8**,
  fill white, **corner radius 8 dp** (fit 21.1 px, rms 0.1 px), no shadow. The card runs past the bottom of the scroll
  view; its foot was not captured.
- **Admin row** (one tap target, 48 dp tall, x 16-343.2 dp, top 8 dp below the card top; content description
  "<admin name>,  • 3rd+, Admin"):
  - Photo **32 dp circle** at x 32 dp (16 dp inside the card), top 324.6 dp (centred in the row).
  - Name at x **72 dp** (8 dp after the photo): **14 sp, 500, #1A1A1A** (stem 4.24 px: PIL Medium ratio 0.979,
    SemiBold 0.895), view 19.4 dp, baseline 346.3 dp.
  - Degree " • 3rd+": 4.1 dp after the name, **12 sp, 500, #666666** (stem 3.70 px, Medium ratio 0.996; the home
    feed's degree is 400), centred on the name row.
  - **"Admin" tag**: 8 dp after the degree; chip **fill #E8E8E8, 49.5 x 19.4 dp (the text view itself, x 188.2-237.7,
    y 331.0-350.4 dp), radius 4 dp** (corner fit 11 px), no border; text "Admin" **14 sp, 500, 60% black (#5D5D5D on
    the chip)**, ~4 dp side padding (ink starts 4.2 dp in) and no vertical padding, baseline on the name's baseline.
    Compare the comments' "Author" chip (timeline §5.4): same fill and radius, 8 dp padding, 400 weight, 75% black.
  - **Message button** 48 x 48 dp at x 343.2 dp (its right edge 4.2 dp inside the card), outside the admin row's tap
    target: paper-plane outline (the action bar's Send, LiGlyph.send), ink **19.8 x 19.8 dp, #404040**, centred.
    Content description "Message".
- **Note text**: x **32-379.4 dp** (16 dp padding both sides), view top 8 dp under the admin row, first baseline
  387.8 dp: **14 sp, 400, #191919**, **line pitch 16.4 dp (43 px) = Roboto's natural line**, blank lines kept as full
  lines, **shown whole** (no truncation, no "more"). Hashtags in the note are **not** links: same colour and weight as
  the text.

### 1.4 "Continue to group" (m02)
- Button view x 16-395.4 dp, 838.1-886.1 dp (48 dp touch); the drawn pill is **32 dp** tall (846.1-878.1 dp, 8 dp
  inset top and bottom), **filled #0A66C2, radius 16 dp** (fit 42.0 px, rms 0.06 px), no border.
- Text "Continue to group" **16 sp, 500, #FFFFFF**, centred (stem 5.14 px white-on-blue, the same as "Invite" in
  §2.5; the Repost sheet's filled "Repost instantly", spec'd 16 sp 600 in timeline §5.2, measures 5.65 px by the same
  method). Closes the screen onto the group page (m03).

### 1.5 Toast "Group successfully joined." (m01)
- Floating card x **8-403.4 dp**, y 833.9-882.3 dp (**48.4 dp** tall): fill #FFFFFF, a 1 dp edge **#EBEBEB**, **radius
  8 dp**, and a soft drop shadow (grey ramp from #C9C9C9 to white over ~20 dp below the card, ~8 dp at the sides,
  i.e. an elevated card, about elevation 6-8). Its bottom sits 8 dp above the gesture inset; it covers the sticky
  button bar.
- Info icon at the left: a rounded square holding a serif "i" (outline, 1.5 dp), ink **17.9 dp, #666666**, centred at
  x 35.8 dp (24 dp icon at x 24 dp, i.e. 16 dp inside the card), vertically centred. ICR has no such glyph yet:
  **new LiGlyph `info`** (rounded square ~18 dp with an "i").
- Text "Group successfully joined." at x **56 dp**, **14 sp, 400, #191919**, one line, vertically centred. The glyphs
  are Roboto 14 sp (h and l 27.6 px tall, x-height 20 px), but the line sets ~3.5% narrower than the app's other 14 sp
  text (411 px against 425 for Roboto 14 sp with kerning; "You have left the group." 368 against 382), as if spaced
  about -0.015 em (-0.2 sp): the toast's own text style. Drawing 14 sp 400 with letter-spacing -0.2 matches it.
- Close: X glyph 30 x 30 px (**11.4 dp**, the 16 dp close icon) **#666666**, icon box 16 dp at x 371.4 dp (16 dp
  inside the card's right edge); content description "Close".
- The toast had gone 1 minute later (m02); its timeout was not measured.

## 2. The group page as a member (m03-member-top)

One scroll view under a sticky top bar: header card, 8 dp gap, "Welcome to the group" section, 8 dp gap, the All /
Recommended row, then the posts. The compose button floats over it. Same group as an outsider: `g14-group2`. Crops:
`m03-topbar.png`, `m03-header.png`, `m03-facepile-x6.png`, `m03-buttons.png`, `m03-welcome-section.png`,
`m03-pinned-row.png`, `m03-fab-x4.png`.

### 2.1 Top bar (sticky; identical for outsider and member)
- 56 dp under the status bar (24-80 dp), white, then a **6.5 dp shadow** under it (#E4E4E4 fading to #FEFEFE over
  17 px on white; it darkens the cover the same way). No divider. Compare the home's collapsed-bar shadow, timeline §1.1.
- Back: 56 x 56 dp button at x 0; arrow glyph 43 x 35 px (**16.4 x 13.3 dp**, a 24 dp back icon, LiGlyph.back),
  **#666666**, centred at (27.8, 48.0) dp.
- Search field (`groups_search_bar`, x 72-403.4 dp): a **flat text field with an underline**, not the home's pill:
  magnifier glyph **19.8 x 19.8 dp (a square; 19.1 dp without its faint edge), #666666** (24 dp icon box at x
  76.2 dp, top 35.4 dp), then the words "Search for posts in <group name>" at x ~100.5 dp, **16 sp, 400,
  #191919** (dark, not a grey hint; stem ratio 0.963 Regular), one line cut with "…", baseline 53.7 dp. Underline **1 dp #666666**, x 72-403.4 dp, at 67.4 dp
  (8 dp right margin). Member and outsider of a public group see the same words; on a private group seen from outside
  (g15) the field holds only "<group name>". Tapping opens the group's post search (`g11-group-search`, outsider spec
  §11).

### 2.2 Cover, logo, and the member-only icons
- Cover image x 0-411.4 dp, **80.0-182.9 dp (102.9 dp tall, 4:1)**, full bleed, no radius.
- Logo: white square box **81.9 x 81.9 dp** at (12.2, 142.1) dp, square corners, no border, no shadow; it overlaps the
  cover by 40.8 dp and runs 41.1 dp below it. The logo art sits inside it as uploaded.
- **Member only:** two 48 x 48 dp icon buttons on the cover's bottom line, right-aligned: **"View group info"** at
  x 303.2 dp and **"Manage group notifications"** at x 351.2 dp (right edge 399.2 dp, 12.2 dp margin), both top
  182.9 dp (they start where the cover ends). Glyphs **#404040**, outline 1.5 dp, centred in their buttons:
  - info: a rounded square holding a serif "i", ink **17.9 x 17.9 dp** (the toast's glyph in a darker grey); new
    LiGlyph `info`;
  - bell: ink **17.9 x 19.4 dp**: LiGlyph.bell at 24 dp. The bell opens the notifications sheet (§5).
- Because of that icon row the name sits **6.9 dp lower** than an outsider's (top 238.9 dp vs 232.0 dp in g14).

### 2.3 Name and type line
- Name: x 12.2 dp, view top 238.9 dp (8 dp under the icon row), view 32.4 dp, **24 sp, 700, #191919** (stem ratio
  0.993 Bold), baseline 264.4 dp. Wraps to more lines when long (g15 shows two).
- Type line (a button; content description = its text): people glyph (three heads, outline, ink **16 x 9.9 dp,
  #404040**, at x 12.2 dp, vertically centred) + 4 dp + **"Public group"** at x ~32.2 dp, **14 sp, 500, #191919**
  (stem 4.19 px, Medium ratio 0.968), baseline 290.7 dp, view 19.4 dp. **The member's line ends there; the
  outsider's reads "Public group • <N> members"** (g14) because the member gets a members row instead. A private group
  reads "Private Listed" (g15). The people glyph is new: LiGlyph `group` (three heads and shoulders, 16 dp).
- A 4.2 dp guideline, then the footer.

### 2.4 Members row (member only)
- One tap target, x 0-411.4 dp, **48 dp** tall (303.2-351.2 dp), 4.2 dp under the type line's guideline; content
  description "<N> members". Opens the members page (§6).
- Face pile at x 12.2 dp, top 311.2 dp: **three 32 dp circles**, step **20.2 dp** (overlap 11.8 dp), later faces drawn
  **on top**, **no white ring** between them (ghost avatars and photos touch directly); pile 72.4 x 32 dp. Faces are
  members' photos (ghost avatar #E6E3DD / #778FA5 when none, as timeline §1.2).
- "<N> members" at x 92.6 dp (8 dp after the pile): **14 sp, 400, #1A1A1A**, comma thousands, vertically centred
  (baseline 332.6 dp).
- Chevron right at the far right: ink **6.9 x 13 dp, #404040**, ink right edge at 395.4 dp (16 dp margin), centred on
  the row: a 24 dp chevron; new LiGlyph `chevronRight`.

### 2.5 Action buttons (member: Invite + Share + more; outsider: Join + more)
- Row 355.4-403.4 dp (48 dp touch), 4.2 dp under the members row; the drawn shapes are **32 dp** tall
  (363.4-395.4 dp).
- **Invite** (primary): x 12.2-177.5 dp (**165.3 dp**), pill **filled #0A66C2, radius 16 dp**, with a **soft shadow**
  (~4 dp ramp from #D7D7D7 below, #E2E2E2 at the sides; about elevation 2). Text "Invite" **16 sp, 500, #FFFFFF**,
  centred (stem 5.10 px white-on-blue, which reads ~4% heavy against the Repost sheet's 600 calibration, so Medium).
  Content description "Invite members to the group". Opens §7.
- **Share** (secondary): x 189.7-355.0 dp (**165.3 dp**, 12.2 dp after Invite), pill **outlined 1 dp #0A66C2**, white
  fill, no shadow, radius 16 dp; text "Share" **16 sp, 500, #0A66C2** (stem 4.94 px = PIL Medium; the Repost sheet's
  "Repost with thoughts", spec'd 600, measures 5.39 px). Content description "Share the group". Opens §8.
- **More**: 48 dp button at x 359.2 dp; drawn as a **32 dp circle, 1 dp #404040 outline**, white fill, holding three
  horizontal dots (ink 13 x 3 dp, dots ~3 dp, 4.8 dp apart = LiGlyph.moreHorizontal at 16 dp), #404040; circle right
  edge 399.2 dp. Content description "More options". Opens §3.
- The two pills share the row equally (165.3 dp each) whatever their words. **Outsider (g14):** a single full-width
  "Join" pill x 12.2-355.1 dp (342.9 dp), filled, with a "+" glyph before the word, and the same round more button.
- Footer ends 4.2 dp under the row (407.6 dp).

### 2.6 Section gaps on group pages
- Between the header card and the next section, and between sections: **8 dp of #E9E5DF** (21 px). Same on the
  outsider's page and between group posts (g14: 20-21 px). **The home feed's gaps are 4 dp of #E9E3DC** (timeline §2).

### 2.7 "Welcome to the group" (member only, replaces the outsider's "About this group")
- Section 415.6-654.8 dp, white. Title "Welcome to the group" at x 12.2 dp, view top 427.8 dp (12.2 dp under the
  gap), view 27.0 dp, **20 sp, 700, #191919** (stem ratio 0.990 Bold), baseline 449.5 dp: the same style as the
  outsider's "About this group" title.
- Card (a one-item carousel, `groups_promotions_carousel`): x **12.2-399.6 dp** (387.4 dp), 466.7-643.0 dp (176.4 dp),
  **1 dp #E8E8E8 border, radius 8 dp** (same corner profile as §1.3), white, no shadow; 12.2 dp under the title's view;
  12 dp white below it before the gap.
  - Admin photo **48 dp circle** at (28.2, 482.7) dp: 16 dp inside the card.
  - Heading "Group admin sent you a welcome note" at x 84.2 dp (8 dp after the photo), width 255.2 dp, top 486.5 dp:
    **16 sp, 700, #191919**, wraps (two lines here), pitch **18.75 dp** (natural), first baseline 503.6 dp.
  - Close: 40 x 40 dp button at (347.4, 470.9) dp, X glyph **11.4 dp** (16 dp close icon) **#404040**, centred at
    (367.4, 490.9) dp, i.e. 20 dp from the card's right edge and 24 dp from its top. Content description "Close
    onboarding suggestion card". Dismissal was not captured.
  - The note: x 28.2-375.6 dp (16 dp left, 24 dp right padding), top 538.7 dp (8 dp under the photo), **16 sp, 400,
    #1A1A1A**, **max 2 lines, "…" at the end of line 2** (cut mid-word), pitch 18.7 dp, first baseline 555.8 dp.
    Newlines of the note are folded into spaces here (the full screen keeps them, §1.3).
  - "View note": 8 dp under the note, button 94.5 x 48 dp at x 28.2 dp; drawn pill **94.5 x 32 dp, 1 dp #0A66C2
    border, white, radius 16 dp**; text **16 sp, 500, #0A66C2** (stem 4.88 px), 12 dp side padding. Opens the
    full-screen note (§1).
  - 8 dp under the button's view, the card ends.

### 2.8 Feed controls: All / Recommended (same as the outsider)
- Row 662.9-710.9 dp (48 dp), then a **full-width 1 dp #E8E8E8 divider** at 710.9 dp.
- Two radio pills, 32 dp boxes at y 670.9-702.9 dp, **8 dp apart**:
  - **"All" (selected)**: box x 12.2-60.2 dp (48 dp minimum width); fill **#01754F**, **43.4 x 32 dp** (x 14.5-57.9,
    y 670.9-702.9 dp: the full 32 dp height, but only as wide as the word plus ~12 dp each side, centred in the 48 dp
    box, so 2.3 dp in from each side of it), fully rounded (radius 16 dp), no border; text **16 sp, 500, #FFFFFF**,
    centred (stem 5.10 px white on green, the same as "Invite").
  - **"Recommended" (not selected)**: x 68.2-201.1 dp (133 dp), **1 dp #B2B2B2 border**, white fill, fully rounded;
    text **16 sp, 500, #404040** (stem ratio 0.976 Medium), ~12 dp side padding.
  - Content descriptions "View all group posts" / "View recommended group posts".
- **Sticky:** once scrolled, this row pins under the top bar (§10.1).

### 2.9 "Pinned by admin" (first post only; same as the outsider)
- Row inside the post card, 712.0-751.6 dp (**39.6 dp**): pin glyph (push-pin outline, ink **17.1 x 21.3 dp,
  #666666**, 24 dp box at x 12.2 dp, vertically centred) + 8 dp + "Pinned by admin" at x ~44.2 dp **14 sp, 400,
  #1A1A1A**, baseline 737.1 dp; at the right a ⋮ ("Post options", 40 x 39.6 dp at x 371.4 dp; glyph 3 x 13 dp
  #404040 = LiGlyph.more at 16 dp). New LiGlyph `pin`.
- Then a **1 dp #E8E8E8 divider inset 12.2 dp both sides** (x 12.2-399.2 dp) at 751.6 dp, then the post header.

### 2.10 Compose button ("Start a post in this group", member only)
- Floating action button **56 dp circle, filled #0A66C2**, x 339.4-395.4 dp, y 818.3-874.3 dp: **16 dp from the
  right edge, 16 dp above the gesture inset** (40 dp from the screen bottom). Shadow offset downwards: below the disc
  it fades from #C9C9C9 at the edge through #E7E7E7 (6 dp down) to #FEFEFE (13 dp down); at the sides from #E5E5E5 to
  #FEFEFE over 7 dp: Material's resting FAB elevation, 6 dp.
- Glyph: pencil over a rounded square (LiGlyph.edit), ink **18.3 x 18.3 dp, #FFFFFF**, centred (24 dp icon).
- It floats above the posts (covers text under it). Shown at the top of the page; hidden in every scrolled frame
  (§10.6). Opens the group post box (§9). The outsider has no compose button.

## 3. The member's more sheet (m04-member-more)

Crops: `m04-more-sheet.png`, `m04-m14-sheet-icons-x4.png` (gear, bell, leave, flag, and m14's share arrow at 4x).

### 3.1 The groups sheet shell (m04, m06, m08, m10, m14 all use it; the outsider's g06 too, outsider spec §2.5)
- Scrim **black 60%** over the page and the status bar (white -> #666666, #0A66C2 -> #04294E), as timeline §5.
- Sheet white, full width, **top corners 16 dp** (42 px; traced: 33 px in at 1 px down, 21 px at 6 px, 4 px at 26 px,
  0 at 46 px), no shadow line. It wraps its rows and **ends at 890.3 dp, above the 24 dp gesture inset**, where the
  scrim shows.
- **Grip bar 48 dp** ("Bottom Sheet Control Bar, Double Tap to Dismiss") with the handle centred in it: **48 x 6 dp,
  #191919, fully rounded** (handle top 21 dp below the sheet top). Taller than the home sheets' 48 x 4 dp handle in a
  24 dp control bar (timeline §5).
- Rows **48 dp**, full width, no dividers. With an icon: **24 dp icon box at x 24 dp**, vertically centred, glyphs
  outline 1.5 dp **#404040**; text box at **x 56 dp** (icon + 8 dp), **14 sp, 500, #666666** (stem 4.20-4.23 px,
  Medium ratio 0.97; coverage 0.96), vertically centred (baseline = row top + 29.3 dp). Without an icon (m08) the text
  starts at x 24 dp.
- **24 dp** of white under the last row.
- Compared with the home's post menu (timeline §5.1): there rows are 48.4 dp, the icon at x 16 dp, the text at x 48 dp
  in **14 sp, 600, #404040**, the corner 28 dp and the handle 48 x 4 dp in a 24 dp bar. The groups sheets are lighter
  and greyer text with 8 dp more inset.

### 3.2 Rows (member, opened from the round more button)
Sheet top 626.3 dp, four rows from 674.3 dp:

| Row | Glyph (ink, #404040) | Words |
|---|---|---|
| 1 | gear: an 8-tooth cog with a round hole, **20.2 x 20.2 dp**; new LiGlyph `settings` | "Update group settings" |
| 2 | bell, **17.9 x 19.4 dp** (LiGlyph.bell) | "Manage group notifications" |
| 3 | leave: a rounded door frame open on its right side with an arrow pointing right out of it, **20.2 x 20.2 dp**; new LiGlyph `leave` | "Leave this group" |
| 4 | flag, **16.4 x 18.3 dp** (LiGlyph.flag) | "Report this group" |

- **Outsider's sheet (g06, outsider spec §7):** two rows only, "Share this group" (forward arrow) and "Report this
  group"; the member's has no "Share this group" because the Share button is on the page. The Groups list's row sheet
  (§11.2) has a third wording.
- Row 1 opens a web page (§4); row 2 the notifications sheet (§5); row 3 a confirmation dialog (assumed the same as
  §11.3; not captured from this sheet); row 4 the report flow (not captured).

## 4. "Update group settings" (m05-member-settings): a LinkedIn web page, described only

- Opens in LinkedIn's in-app browser: a 56 dp white bar with a close X, the page's address as a bold title
  ("linkedin.com/psettings/group/<id>?li_theme=light", one line cut with "…") over the full address with a lock
  glyph, and share / ⋮ buttons (sizes not measured: browser chrome). The status bar turns #E9E5DF.
- Page: "Group Settings"; "Settings for Group <group name>" (the name a blue link); **Messaging**: "Choose whether
  group members in your extended network can message you." with the switch "Allow messages from group members" (On);
  **Display group on profile**: "Control whether this group is publicly visible on LinkedIn." with the switch "Show
  group in search results" (On); dividers between the blocks; footer "Manage your group **Notifications** for all
  groups" (link). Switches are web toggles, green **#057642** track with a white knob. The rest of the page is
  #E9E5DF.
- **ICR has no per-group equivalent** of either switch. What ICR does have per member and group is the post-notice bell
  (`MemberGroupMember.postNotices`, §5). Nothing in this page needs drawing in the app; the row can open ICR's own
  notification choice instead, or be left out.
- Outsider: no such row (g06 offers only Share and Report). Home: no equivalent.

## 5. "Manage notifications about <group name>" (m06-bell)

Opened by the bell under the cover (§2.2) and by "Manage group notifications" (§3.2). Crop: `m06-bell-sheet.png`.
- Same shell as §3.1; sheet top 644.2 dp; handle 665.1-671.2 dp.
- Title directly under the grip bar: x 24 dp, view 692.2-716.2 dp (24 dp), **"Manage notifications about <group
  name>"**, **18 sp, 500, #191919** (stem 5.40 px, Medium ratio 0.971; width = PIL Medium 18 sp), one line,
  baseline 711.6 dp.
- Three radio rows (the whole row is the radio target), x 0-411.4 dp:

| Row | Height | Glyph (24 dp box at x 24, #404040) | Label (x 64 dp) | Sub-line |
|---|---|---|---|---|
| All | 48 dp (716.2-764.2) | a bell with two short "ringing" arcs on its upper right, ink **21.7 x 20.2 dp**; new LiGlyph `bellRinging` | "All" | none |
| Most relevant (default, selected) | **54.1 dp** (764.2-818.3) | the plain bell, **17.9 x 19.4 dp** | "Most relevant" | "Personalized based on your activity" |
| Off | 48 dp (818.3-866.3) | the bell struck through by a diagonal, **19.4 x 19.4 dp**; new LiGlyph `bellOff` | "Off" | none |

- Label **16 sp, 500, #404040** (stem 4.77 px with the true #404040, Medium ratio 0.966), view 21.7 dp, at **x 64 dp**
  (16 dp after the icon box). Sub-line **12 sp, 400, #666666** (Regular ratio 0.964), view 16.4 dp, directly under
  the label. Single-line rows centre the label; the two-line row centres the pair (baselines 789.3 / 806.9 dp).
- Radio: 32 dp view at x 355.4 dp (24 dp right margin), drawn as a **20 dp circle with a 2 dp ring**; off = ring
  **#404040**; on = ring **#01754F** plus a **10 dp #01754F dot** (3 dp white between ring and dot). Centre x 371.4 dp.
- 24 dp under the last row, then the gesture inset. No "Done" button: a tap selects and (presumably) saves.
- **Outsider:** no bell and no such row, so no way to this sheet. **Home:** no equivalent sheet; the closest shell is
  the post menu (timeline §5.1), whose rows have no radios.
- **ICR mapping:** ICR's group bell is two-state (`PUT /groups/:slug/notifications { posts: boolean }`, told of each
  new post or not). "All" and "Most relevant" both mean "on" there unless the API grows a third state; "Off" is off.
  Say so in the app rather than invent a ranking.

## 6. Members page (m07-members) and a member's menu (m08-member-row-menu)

Opened from the members row (§2.4). The outsider cannot open it (the outsider's line has no row to tap). Crops:
`m07-members-top.png`, `m07-row-x2.png`.

### 6.1 Top bar (sticky)
- 56 dp under the status bar, white, the same 6.5 dp shadow as §2.1. Back arrow 16.4 x 13.3 dp **#666666** in a 56 dp
  button at x 0 (centre y 52 dp).
- Title **"<N> members"** at x 72 dp, view 38.5-65.5 dp: **20 sp, 500, #191919** (stem 6.10 px, Medium ratio 0.988;
  width sits between 20 and 20.5 sp), baseline 60.2 dp, comma thousands.

### 6.2 Search row
- Between the bar (ends 80.0 dp) and the row a **1.9 dp (5 px) full-width strip of the window's #F4F2EE** shows; the
  bar's shadow falls on it, so it reads #DAD9D6 to #E9E7E3 (on the group page the same shadow starts at #E5E5E5).
- Row 81.9-130.3 dp (48.4 dp), outside the scrolling list in the dump: magnifier **24 dp icon at x 12.2 dp** (glyph
  19.8 x 19.8 dp, **#666666**, as §2.1), then an underlined field: hint **"Search members"** at x ~61 dp, **14 sp, 400,
  #666666** (Regular ratio 0.964), baseline 111.6 dp; underline **1 dp #404040** from x 52.2 to 407.6 dp at 119.2 dp.
- **Full-width 1 dp #E8E8E8 divider** at 129.1 dp, then the list.

### 6.3 Member rows
- Row = **12.2 dp padding top and bottom** around max(text block, 48 dp buttons); heights seen **65.5 dp** (your own
  row, one-line headline, no buttons), **72.4 dp** (one-line headline), **81.9 dp** (two-line headline). The whole row
  is one tap target (opens the profile).
- Photo view **40 dp** at x 12.2 dp, top = row top + 12.2 dp; the picture inside it is drawn as a **36 dp circle**
  (95 px; x 14.1-50.3 dp), 2 dp in from each side of the view, on photos and ghost avatars alike (ghost when none).
  Every other avatar on these screens fills its view.
- Name at x **60.2 dp** (8 dp after the photo's view, 10 dp after the drawn circle), view 21.7 dp: **16 sp, 500,
  #000000** (pure black on this page; stem 4.82 px with black ink, Medium ratio 0.976), one line; a verified shield (ink 14.5 x 15.2 dp, #404040) follows
  the name when the member has one. **No degree** on this page.
- Headline directly under the name: **14 sp, 400, #000000** (Regular ratio 0.975), **max 2 lines**, "…" at the end,
  pitch **16.4 dp**, width 243 dp (x 60.2-303.2 dp, 8 dp short of the buttons).
- Buttons, top-aligned with the photo (top = row top + 12.2 dp):
  - "More options": 48 dp at x 311.2 dp; vertical three dots, ink **4.2 x 17.1 dp, #404040** (a 24 dp ⋮, larger than
    the feed's 16 dp one; LiGlyph.more at ~21 dp). Opens §6.4.
  - "Message": 48 dp at x 359.2 dp, drawn as a **32 dp circle with a 1 dp #404040 outline** (x 367.2-399.2 dp, 12.2 dp
    from the edge) around a paper plane, ink **14.9 x 14.9 dp, #404040** (LiGlyph.send at 16 dp). Opens a message to
    that member.
- **Your own row comes first** and has no buttons; it showed "--" as its headline (the test account's own headline,
  not a LinkedIn placeholder as far as one frame tells).
- Dividers **1 dp #E8E8E8 from x 52.2 to 407.2 dp** at the foot of each row (they start at the photo view's right
  edge, 1.9 dp past the drawn circle, and stop 4.2 dp short of the screen edge).
- Order after your own row: not explained on screen (not alphabetical); ICR's `GET /groups/:slug/members` order applies,
  and its `search` and location / company / industry / school filters back the search field.

### 6.4 A member's ⋮ sheet (m08)
- The groups sheet shell (§3.1); sheet top 770.3 dp; **one row, no icon: "Connect"** at x **24 dp**, **14 sp, 500,
  #666666**, row 818.3-866.3 dp. (The member was "3rd+"; other states were not captured. ICR: the network's Connect /
  Pending / Message by `GET /network/relations`.)

### 6.5 Compared with the home's people rows
- The home's Reactions sheet rows (timeline §5.5) are 80 dp with a 52 dp photo, name 16 sp **600 #1A1A1A** with the
  degree, headline 12 sp #1A1A1A over 2 lines, a blue text action ("+ Follow" / "Connect") and a divider from the text
  column. The members page uses a 36 dp photo in a 40 dp box, **pure-black 16 sp 500** names with **no degree**,
  **14 sp 400 black** headlines, grey round icon buttons (⋮ and a ringed plane) and dividers from x 52.2 dp. No
  people-row style of the app matches it exactly; it needs its own row widget.

## 7. Invite connections (m09-invite)

Opened by "Invite" (§2.5). Full screen, white. Crop: `m09-invite-top.png`, `m09-filter-icon-x6.png`.
- **Top bar 80 dp under the status bar** (24-104 dp; taller than the other bars, its controls sit in the bottom 56 dp):
  close X **15.6 dp #666666** in a 56 dp button at (0, 48) dp; title **"Invite connections"** at x 72 dp, **20 sp,
  500, #191919** (stem 6.09 px, Medium ratio 0.986), baseline 84.2 dp; at the right the text button **"INVITE"**, all
  caps, **16 sp, 500, #8D8D8D** while nothing is picked (disabled; stem ratio 0.994 Medium), ink x 347.0-395.0 dp
  (16 dp margin), baseline 81.9 dp. Then the 6.5 dp shadow.
- Search row 104.0-152.0 dp (48 dp): a borderless field, hint **"Search connections by name"** at x 16.8 dp, **18 sp,
  400, #666666** (width = PIL Regular 18 sp; Regular ratio 0.95), baseline 135.2 dp; at the right a 48 dp button
  "Invitee Suggestions Filters" (content description "Invitee Suggestions Filters, 0 filters applied"): two
  horizontal slider lines with round knobs (upper knob right, lower knob left), ink **17.9 x 17.1 dp (two 7.6 dp
  slider rows 1.9 dp apart), #404040**, new LiGlyph `filters`. **Full-width 1 dp #E8E8E8 divider** at 152.0 dp.
- Empty state, centred in the area below (block centre 509.5 dp): illustration **128 dp** at (141.7, 421.3) dp
  (LinkedIn art: a figure at a door beside two chairs), then 16 dp, then **"No connections found"**, **24 sp, 700,
  #191919**, centred (stem 8.73 px, Bold ratio 0.986; the same empty-state title as "Discover groups", outsider spec
  §3.3), baseline 591.2 dp. No body line, no button.
- The bottom **48 dp (866.3-914.3 dp) is #F4F2EE**, outside the page's views in the dump (the window background;
  what normally fills it was not seen).
- The picker's rows with connections in it were not captured (the test account has no connections), so the row
  design and how a pick is shown are unknown. **Outsider:** no Invite button. **Home:** no equivalent screen.
  ICR has the data for this frame: `GET /groups/:slug/invite-candidates` (anyone with a public profile, connections
  first, `search`, and location / company / industry / school filters), `GET /groups/:slug/invite-candidates/facets`
  behind the filter button, and `POST /groups/:slug/invitations { userId }` once per picked person (ICR invites anyone
  on ICR, not only connections, so the empty state is rarer). Keep the frame: title, INVITE disabled until someone is
  picked, search field, filter button.

## 8. Share sheet (m10-share)

Opened by "Share" (§2.5). The groups sheet shell (§3.1), sheet top 674.3 dp, three rows from 722.3 dp:

| Row | Glyph (ink, #404040) | Words |
|---|---|---|
| 1 | pencil over a rounded square, **18.3 x 18.3 dp** (LiGlyph.edit) | "Share in a post" |
| 2 | paper plane, **19.8 x 19.8 dp** (LiGlyph.send) | "Send in a private message" |
| 3 | three joined circles, **18.7 x 19.4 dp** (LiGlyph.share) | "Share via…" (one "…" character) |

- Text at x 56 dp, **14 sp, 500, #666666** (stem 4.20 px). Crop: `m10-share-sheet.png`.
- The outsider has no Share button; its more sheet offers "Share this group" (forward arrow) instead (g06), which
  presumably opens these same choices (not captured).
- **ICR mapping:** the website's group Share menu (`GroupShareMenu`) has the same three jobs in other words: "Repost
  to timeline" (the post box with the group's name and address) = row 1, "Send in a message" (`openCompose({ body })`)
  = row 2, "Copy link" = row 3's place (the app may open the system share sheet there, as LinkedIn does). For a
  private unlisted group, or for a visitor, the website offers only Copy link.

## 9. The group post box (m11-group-composer)

Opened by the compose button (§2.10). Full screen, white; the floating vertical pill on the left of the capture is
the emulator's keyboard, not LinkedIn. This is a different screen (`share_compose_*` views) from the home composer
(a server-driven Compose screen, timeline §6.2).
Crops: `m11-composer-top.png`, `m11-avatar-badge-x6.png`, `m11-editor-bar-x3.png`.

### 9.1 Top bar (24-72.4 dp, 48.4 dp; no divider, no shadow)
- Close: 48.4 dp button at (0, 24) dp; X **15.6 dp, #404040**, centred at (24.2, 48.2) dp.
- Author: your photo **32 dp circle** at (56.4, 32.4) dp, and over its lower-right quarter the **group's logo badge:
  a 17.9 dp white square** (square corners, no border) at (72.8, 50.3) dp holding the logo art; it overhangs the photo
  by 2.3 dp right and 3.8 dp down (invisible on white).
- Audience button ("Post settings, <group name>"), x 98.7 dp: **"<group name>"**, **16 sp, 500, #666666** (stem
  4.86 px with the true grey, Medium ratio 0.983), baseline 54.5 dp, then ~6.5 dp and a filled caret-down, ink
  **9.1 x 4.6 dp, #404040** (LiGlyph.caretDown). No second line (the home's "Add collaborators" is absent).
- **No schedule clock.**
- "Post": button 57.5 x 48 dp at x 341.7 dp; drawn pill **57.5 x 32 dp** (32.4-64.4 dp), radius 16 dp, disabled =
  fill **#E8E8E8**, text **16 sp, 500, #A2A2A2**; right margin 12.2 dp. (Home: 57.9 x 32 dp, **14 sp, 600, #A3A3A3**.)

### 9.2 Text area
- EditText from 80.4 dp, full width. Placeholder = **the group's own posting prompt** as set by its admins
  ("<group's prompt>"), **18 sp, 400, #666666**, text box at **x 16 dp** (home: 12.2 dp), first baseline 99.8 dp,
  natural pitch 21.1 dp, wraps.

### 9.3 Editor bar (842.3-890.3 dp, then the 24 dp gesture inset)
- Plain white, no divider, **no grey circles** (the home's are 32 dp #E8E8E8 discs). Two 48 dp icon buttons:
  - "Photo" at x 296.4 dp: landscape frame with a sun and hills (LiGlyph.image), ink **20.2 x 16.4 dp, #666666**,
    centred at (320.6, 866.1) dp;
  - "More" at x 347.8 dp: a thin plus, ink **17.9 x 17.9 dp, #666666** (LiGlyph.plus at ~22 dp), centred at
    (372.0, 866.5) dp; right margin 15.6 dp.
- **ICR mapping:** the website's group post box already fixes the place ("Post to <group name>" in words, the group's
  logo on the author's photo) and has no group prompt; the app's post box keeps its own tools and swaps the "Anyone"
  pill for the group's name with the logo badge. ICR has no per-group prompt, so the placeholder stays ICR's.

## 10. The member's feed (m12-member-feed-1 to -4)

Four frames scrolling down from m03 (m12-1 is 430.5 dp below m03). Crops: `m12-1-counts-actions.png`,
`m12-1-actionbar-x2.png`, `m12-counts-faces-x8.png`, `m12-2-comment-preview.png`, `m12-2-sticky-pills.png`,
`m12-2-post-header-x1.png`.

### 10.1 What scrolls and what pins
- The page is a scroll view holding the header and a nested post list. Once the header has scrolled away (m12-2..4)
  the **All / Recommended row pins under the top bar**: row 80.0-128.0 dp, pills at 88.0-120.0 dp (8 dp in, as in
  flow), **full-width 1 dp #E8E8E8 divider at 128.0 dp**, and the top bar's 6.5 dp shadow falls over the row's top.
  Posts scroll under it from 129.1 dp. In m12-1 the row is still in flow (232.4 dp), under the welcome card's tail.
- The top bar (back + search) never hides (unlike the home's collapsing bar, timeline §1.4).
- No pull-to-refresh state was captured (`groups_feed_swipe_refresh_layout` exists).

### 10.2 Gaps and cards
- Each post is a full-width white card, no radius, no border. **Between posts: 7.6 dp (20 px) of #E9E5DF**; between
  the header sections it is 8 dp (21 px). The home feed: 4 dp of #E9E3DC.

### 10.3 Post header and body (the same for outsider and member; summary of the outsider spec §5.1-5.3)
- Container 72 dp (64 dp under the "Pinned by admin" row): photo **48 dp** at x 12.2 dp, 12.2 dp below the card top
  (8 dp under the pinned row); text column at x 68.2 dp.
- Name **16 sp, 700, #404040** (stem 6.14 px with the true #404040, Bold ratio 1.04) + verified shield + " • 3rd+"
  (**12 sp, 400, #666666**). **The home feed's name is 16 sp, 600, #1A1A1A** (timeline §3.1).
- Headline 12 sp, 400, #666666, one line, "…".
- Group line: a filled star (ink **15.2 x 14.5 dp, #56687A**) + "Admin" **12 sp, 700, #56687A** (stem Bold ratio 1.01)
  + " • " + "Admin" again in **12 sp, 400, #666666** (LinkedIn repeats it; the outsider spec suggests drawing it once)
  + " • 1mo • " + globe (content description "Admin • 1 month ago • Visible to anyone on or off LinkedIn"). Shown on
  posts by the group's admins; ICR's "★ Admin" (`ForumThreadGroupDto.authorIsAdmin`) is the same fact.
- **"+ Follow"** text button at the top right (91.8 x 46 dp at x 279.6 dp, beside the ⋮; at x 319.6 dp on the pinned
  post, whose ⋮ sits in the pinned row): plus glyph ink **12.95 dp #0A66C2** (LiGlyph.plus at 16 dp) + "Follow"
  **16 sp, 500, #0A66C2** (stem 4.91 px = PIL Medium; the home's Follow pills are 14 sp 600).
- ⋮ ("Post options") 40 x 40 dp at x 371.4 dp, 4.2 dp below the card top; glyph 3 x 13 dp #404040.
- Body text as the outsider spec §5.3 measured it, re-checked on m12-1: **14 sp, 400, #1A1A1A, pitch 18.29 dp**
  (48 px; the home's is 17.5 dp), 3 rows then "… more" with both "…" and "more" in #666666; links and hashtags
  14 sp 700 #0A66C2. Link previews and pictures: outsider spec §5.4.

### 10.4 Counts line, divider, action bar (member) — differs from the home and from the outsider
- **Counts row, 44.2 dp**, right under the body or media:
  - left: reaction faces (16 dp, step 12 dp, later on top, white ring: the home's cluster, timeline §3.5) starting at
    x 12.2 dp, then ~6 dp, then the total **"<n>" 14 sp, 400, #666666** (the reaction count, content description
    "<n> reactions"). The faces + number are one button (presumably opening the reactions list; not captured).
  - right-aligned to 399.2 dp (12.2 dp margin): **"<n> comments • <n> reposts"**, **14 sp, 400, #666666**, one text
    ("3 comments • 1 repost", singular at 1; a post with neither shows nothing there and the reactions button spans the
    row). Vertically centred on the row (baseline ~478 dp in m12-1).
  - **Outsider (g14): the same row reads only "<n> reposts"** — the comment count is not shown to someone who may not
    comment.
- **Divider 1 dp #E8E8E8, x 12.2-399.2 dp** (inset 12.2 dp both sides) between the counts row and the action bar.
- **Action bar 44.2 dp, four equal buttons of 102.9 dp** (each a quarter of the width, content centred), each an
  **icon over a word**:
  - icon box **16 dp**, top = bar top + 5.7 dp; glyphs outline **#404040**: Like (thumbs-up, ink 14.1 x 14.9 dp),
    Comment (round bubble, tail bottom-left, 14.1 x 13.7 dp), Repost (two arrows in a square loop, 12.2 x 15.2 dp),
    Send (paper plane, 14.9 x 14.9 dp) — LiGlyph.like / comment / repost / send drawn at ~16-17 dp;
  - word directly under the icon (view 16.4 dp, baseline = bar top + 34.7 dp): **"Like", "Comment", "Repost",
    "Send"**, **12 sp, 500, #404040** (width = PIL Medium 12 sp; Medium ratio 0.98).
  - **Member: Comment enabled, #404040.** Outsider (g14): Comment's icon and word are **#C6C6C6** and the button is not
    clickable.
  - **Home feed:** icons 20 dp with their counts beside them, content-width items from the left, the faces at the
    right end, no counts row, no words, no divider (timeline §3.5).

### 10.5 One comment previewed under a post (member; the outsider sees none)
- Directly under the action bar, **no divider**, one comment ("highlighted comment"), 160 dp for a three-line comment
  (522.7-682.7 dp in m12-2); then the gap. Seen under one post (3 comments); **the pinned post (28 comments) showed
  none**, and posts without comments show none, so LinkedIn chooses which posts get a preview (rule unknown; ICR could
  show the post's latest comment, which the card already carries: `ForumThreadCardDto.latestReply`, a
  `ForumReplyPreviewDto` with the author, a ~220-character excerpt and any picture).
- Commenter photo **32 dp circle at x 16 dp**, top = 16 dp below the preview's top.
- Column at **x 56 dp** (8 dp after the photo), right edge 387.4 dp:
  - name line (view 19.4 dp): name **14 sp, 500, #1A1A1A** (stem 4.17 px, Medium ratio 0.962; the home's comment
    name measures 600), then the member badge if any (LinkedIn's gold "in", 14.1 dp; ICR has none), then " • 3rd+"
    **12 sp, 400, #666666** (bullet 2.7 dp). **No time and no ⋮** on the preview.
  - headline (view 16.4 dp): **12 sp, 400, #666666**, one line, "…".
  - comment text (its view starts at x 48 dp with 8 dp start padding, so the words start at 56 dp): **14 sp, 400,
    #1A1A1A**, pitch **16.4 dp** (the home's comment body is 17.5 dp), hashtags and mentions **14 sp, 700, #0A66C2**.
    Three lines seen, no "more" (a longer one was not captured).
  - actions row (48 dp touch, text baseline 663.2 dp): **"Like"** at x 56 dp, a **1 x 16 dp #E8E8E8 vertical rule**
    at x 88.0 dp (8 dp after "Like"'s box), then **"Reply"** at x 97.1 dp; both **12 sp, 500, #666666**, no icons, no
    counts (the home's comment rows have icon + count pairs, timeline §5.4).
- Tapping the preview presumably opens the post's comments (not captured).

### 10.6 The compose button while scrolling
- m03 (top of the page): the 56 dp blue compose button shows at (339.4, 818.3) dp.
- m12-1..4 (scrolled 430+ dp down): **it is gone** — absent from all four dumps (removed, not slid off-screen), and
  the pixels where it stood show content.
- No upward-scroll frame was captured, so whether it returns on any upward scroll or only near the top is unknown.
  The usual Android behaviour for a feed FAB is "hide on scroll down, show on scroll up"; the app can follow that and
  note it as assumed.
- **Outsider:** no compose button; instead, once scrolled, a sticky "Join group to …" footer with a Join pill appears
  above the gesture area (outsider spec §4.6). **A member gets neither once scrolled** (no
  `groups_entity_guest_sticky_footer_container` in m12-1..4): the bottom of the screen is plain feed.

### 10.7 A post with a picture, and a repost (m12-1, m12-2, m12-4; added by the check)
The outsider spec saw no group post with a picture or a repost (its §5, §19); these frames show one of each.
- **One picture** (`feed_single_image_presenter`, m12-1 / m12-2): **full bleed**, x 0-411.4 dp, no border, no radius,
  at the picture's own aspect (here 411.4 x 166.5 dp, about 2.5:1; a tallest-allowed height was not seen). Its top is
  **12.6 dp (33 px) under the body's last baseline**, the same gap as above a link preview (outsider spec §5.3), and
  the counts row starts at its bottom edge with no gap. Content description = the picture's alt text (LinkedIn's
  generated one here). Tapping presumably opens the photo viewer (not captured).
- **A repost with the reposter's words** (m12-4, a post by an admin): the reposter's header and body as any group post
  (§10.3; body 14 sp 400 #1A1A1A, pitch 18.29 dp, blank lines kept), then the **original post in a bordered card**
  (`feed_component_border_wrapper`):
  - Card view x 11.8-399.6 dp, its top 12.6 dp under the reposter's last baseline; border **1 dp #E8E8E8** (2 px solid
    plus a half pixel each side, drawn from x 12.2 to 399.2 dp), corners **7 dp** on the stroke's centre line (outer
    edge 7.5 dp; fit 18.5 px, rms 0.07), white: the link preview's card (outsider spec §5.4). The border runs down
    both sides of the original's picture too.
  - Original's header (67.4 dp): photo **40 dp circle** at x 19.8 dp, 8 dp inside the card's top and left; text column
    at x 67.8 dp; name **16 sp, 700, #404040** (baseline header top + 14.9 dp), then the member's badge if any (a gold
    "in", 14.1 dp, as in §10.5), then " • 3rd+" 12 sp 400 #666666 on the name's baseline; headline 12 sp 400 #666666,
    one line + "…" (baseline + 31.6 dp); time line "3mo • " + globe, 12 sp 400 #666666 (baseline + 48.0 dp). No group
    role line (the original was not posted in the group). **"+ Follow"** at the top right (button x 307.8, 91.8 x
    37.7 dp; plus 12.95 dp and "Follow" 16 sp 500 #0A66C2, the word ending 12.2 dp inside the card). No ⋮ in the card.
  - Original's text: **14 sp, 400, #1A1A1A, from x 19.8 dp (8 dp inside the card)**, pitch 18.29 dp, 3 rows then
    "… more" in #666666, as a group body.
  - Original's picture: directly under its text, across the card's inside (x 11.8-399.6 dp view, the border on top of
    its edges), at its own aspect (220.6 dp were visible before the screen's foot).
  - The repost's own counts row and action bar were below the screen's foot (not captured); presumably they follow the
    card as on any post.
- **ICR mapping:** a repost is `ForumThreadCardDto.repostOf` (with words) or `.original` (a wordless repost, drawn as
  the original's own card under "<name> reposted this"); a picture is the card's `images` (with `imageAlts`), drawn
  on the website by `PostImages`. LinkedIn's wordless repost was not captured on a group page.

## 11. The Groups page as a member: Your groups, the row's sheet, leaving (m13-m16)

The chrome is the outsider's (g02, outsider spec §3.1-3.2): 56 dp bar with back (#666666), "Groups" (**20 sp, 500,
#191919**, baseline 60.2 dp) and a "Create" text button (**16 sp, 500, #404040**, content description "Create a new
group"); then the 6.5 dp shadow; tabs row 80-128 dp: "Your groups" (selected, **14 sp, 500, #01754F**, a **2 dp
#01754F underline the full tab width**, 0-101.3 dp), "Requested" and "Discover" (**14 sp, 500, #404040**); content
descriptions "Your groups, Tab 1 of 3" etc.; a **1 dp #DFDEDA** divider at 128.0 dp. Crops:
`m13-your-groups-top.png`, `m14-row-sheet.png`, `m15-leave-dialog.png`, `m16-toast.png`.

### 11.1 Your groups with one group (m13)
- Row **76.2 dp** (129.1-205.3 dp), white, one tap target (content description "<group name> is a Standard group with
  <N> members"):
  - logo **48 dp square** at (16, 145.1) dp, square corners, no frame (the logo art as uploaded);
  - name at x **72 dp** (8 dp after the logo), view 21.7 dp: **16 sp, 500, #000000** (pure black; Medium ratio
    0.983), baseline 162.3 dp;
  - "<N> members" directly under it, view 19.4 dp: **14 sp, 400, #000000**, baseline 182.1 dp, comma thousands;
  - ⋮ ("<group name> group more action") 48 dp at x 355.4 dp, top 145.1 dp: vertical dots ink **4.2 x 17.1 dp,
    #404040** (the 24 dp ⋮ of §6.3). Opens §11.2.
  - No divider under a single row; no unread or activity marks.
- **Below the list the page is #F4F2EE** (LinkedIn's warm grey) down to the screen bottom, gesture inset included.
- Footer line on that grey, a full-width button 205.3-257.1 dp (51.8 dp): **"Search"** (**14 sp, 700, #0A66C2**, a
  link; where it leads was not captured) + " other trusted communities that share and support your goals." (**14 sp,
  400, #191919**), centred, wraps to two lines, pitch 16.4 dp, first baseline 228.6 dp.
- **Outsider / no groups (g02):** the same tab holds the "Discover groups" empty state instead (see §11.4).

### 11.2 The row's ⋮ sheet (m14)
- The groups sheet shell (§3.1), sheet top 626.3 dp, four rows from 674.3 dp, text **14 sp, 500, #666666** at x 56:

| Row | Glyph (ink, #404040) | Words |
|---|---|---|
| 1 | forward arrow: a hollow curved arrow pointing right, **19.4 x 20.6 dp**; new LiGlyph `forward` | "Share this group" |
| 2 | gear, **20.2 dp** (`settings`) | "Update your settings" |
| 3 | leave, **20.2 dp** (`leave`) | "Leave this group" |
| 4 | flag, **16.4 x 18.3 dp** (LiGlyph.flag) | "Report this group" |

- Same rows as the member's page sheet (§3.2) except row 1 ("Share this group" here, "Update group settings" there)
  and row 2's words ("Update your settings" here, "Manage group notifications" there): the list has no Share button
  and no bell.

### 11.3 "Leave <group name>?" dialog (m15)
- A centred dialog **358.1 x 168.4 dp** at (26.7, 373.0) dp (26.7 dp side margins, vertically centred), white,
  **radius 8 dp**, with a soft shadow; scrim **black 60%** over the page (#F4F2EE -> #62615F).
- Title **"Leave <group name>?"** at x 50.7 dp (24 dp padding), view top 390.9 dp: **20 sp, 500, #191919** (Medium
  ratio 0.988), baseline 412.2 dp.
- 8 dp, then the message **"You will no longer receive updates from this group. Would you still like to leave this
  group?"**: **16 sp, 400, #191919**, x 50.7 dp, wraps (3 lines in 310 dp), pitch **18.75 dp**, first baseline
  443.1 dp.
- Buttons row (56.4 dp, buttons 48 dp tall at 489.1 dp), right-aligned: **"Cancel"** (x 235.0 dp, 65.5 dp wide) then
  8 dp then **"Leave"** (x 308.6 dp, 64.0 dp; right edge 12.2 dp inside the dialog). Text buttons, no fill, no border:
  **14 sp, 500, #666666, letter-spacing ~1.3 sp (0.09 em)**, sentence case, **8 dp side padding and a 64 dp minimum
  width** ("Cancel" is its ~50 dp of text + 2 x 8 dp; "Leave" is the 64 dp minimum, its word centred), baseline
  518.5 dp.
  **"Leave" is not coloured** (no red, no blue): both words are the same grey.
- The same dialog is assumed for "Leave this group" on the group page (§3.2; not captured there).

### 11.4 After leaving (m16)
- The list empties at once and the tab shows the empty state (identical to g02): illustration **128 dp** at
  (141.7, 351.6) dp, "Discover groups" (view 32.4 dp), "Discover trusted groups that share and support your goals."
  (2 lines), and an outlined **"Discover"** pill (88 x 48 dp touch); measured in the outsider spec §3.3.
- Toast **"You have left the group."**: the same toast as §1.5 (x 8-403.4 dp, 833.9-882.3 dp, white, 1 dp #EBEBEB
  edge, radius 8 dp, drop shadow, info glyph, **14 sp, 400, #191919** at x 56 dp, close X 11.4 dp #666666).
- No undo in the toast.

## 12. Differences at a glance

### 12.1 Member vs outsider (the same public group: m03/m12 vs g14)

| Place | Outsider (g14) | Member (m03, m12) |
|---|---|---|
| Right after joining | (nothing) | full-screen welcome note (§1) + "Group successfully joined." toast |
| Under the cover | nothing; name top 232.0 dp | "View group info" (info) and "Manage group notifications" (bell) 48 dp buttons; name top 238.9 dp |
| Type line | "Public group • <N> members" | "Public group" |
| Members row | none | face pile (3 x 32 dp), "<N> members", chevron; opens the members page |
| Buttons | "+ Join" full-width filled pill + round more | "Invite" filled + "Share" outlined (165.3 dp each) + round more |
| First section | "About this group" + description + "Show all →" | "Welcome to the group" note card with "View note" (until closed) |
| More sheet | Share this group, Report this group | Update group settings, Manage group notifications, Leave this group, Report this group |
| Counts line | "<n> reposts" only | "<n> comments • <n> reposts" |
| Comment button | #C6C6C6, not clickable | #404040, enabled |
| Under a post | nothing | one comment preview with "Like \| Reply" |
| Compose | none | 56 dp blue round "Start a post in this group" (hidden once scrolled) |
| Once scrolled | sticky "Join group to …" footer with a Join pill | nothing at the foot (the compose button has gone) |

The same for both: the top bar, cover and logo, the name's style, the All / Recommended row (pinned once scrolled), the
"Pinned by admin" row, the post header, body and media, the action bar's layout and the 8 dp gaps.

### 12.2 Group screens vs the home feed (timeline spec)

| Thing | Home feed | Group screens |
|---|---|---|
| Gap between cards | 4 dp #E9E3DC | 8 dp (7.6 between posts) #E9E5DF |
| Top bar | collapses on scroll, pill search, no shadow when shown | fixed, back + underlined search field, 6.5 dp shadow always |
| Post author name | 16 sp 600 #1A1A1A | 16 sp **700 #404040** |
| Post body | 14/400, pitch 17.5 dp, "…" #1A1A1A | 14/400, pitch 18.29 dp, "…" and "more" #666666 |
| Author's group role | none | star + "Admin" 12 sp 700 #56687A in the time line |
| Follow on a post | (pill in modules, 14 sp 600) | "+ Follow" text button, 16 sp 500 #0A66C2 |
| Counts | beside the action icons; faces at the right end | own 44.2 dp row: faces + total left, "<n> comments • <n> reposts" right |
| Action bar | 20 dp icons + counts, items packed left, no words | 16 dp icons over 12 sp 500 words, four equal quarters, 1 dp divider above (inset 12.2 dp) |
| Comments in the feed | none (sheet only) | one previewed comment: 32 dp photo at x 16, name 14 sp 500, text 14/16.4, "Like \| Reply" 12 sp 500 #666666 |
| Sheets | radius 28/16/8 dp, 48 x 4 dp handle, rows icon x 16 / text x 48, 14 sp 600 #404040 | radius 16 dp, 48 x 6 dp handle in a 48 dp bar, rows icon x 24 / text x 56, 14 sp 500 #666666 |
| Composer | "Anyone ▾" + "Add collaborators", 40 dp avatar, schedule clock, Post 14 sp 600, grey round tool buttons | group name ▾ 16 sp 500 #666666, 32 dp avatar + 17.9 dp group logo badge, no clock, Post 16 sp 500, plain 48 dp tool icons, the group's prompt as placeholder |
| Weights | 400 / 600 / 700 | 500 for most names, labels, buttons, tabs and sheet rows; 700 for headings and post authors |
| Text black | #1A1A1A | #000000 in the members list and the Groups list rows |

## 13. Glyphs the group screens need (for the LiIcon set)

All outline 1.5 dp unless filled; colours as drawn on these screens.

| Glyph | Where | Ink size (dp) | Colour | LiGlyph |
|---|---|---|---|---|
| close (X) | welcome screen, invite page (24 dp icon); toast, welcome card (16 dp icon) | 15.6 / 11.4 | #666666, #404040 | `close` |
| back arrow | group page, members page, Groups page | 16.4 x 13.3 | #666666 | `back` |
| magnifier | group search field, members search | 19.8 x 19.8 | #666666 | `search` (drawn at ~24 dp, larger than the home's 16 dp) |
| info (rounded square with a serif "i") | under the cover; toasts | 17.9 x 17.9 | #404040 (page), #666666 (toast) | **new `info`** |
| bell | under the cover; sheet rows | 17.9 x 19.4 | #404040 | `bell` |
| bell ringing (bell + two arcs upper right) | notifications sheet "All" | 21.7 x 20.2 | #404040 | **new `bellRinging`** |
| bell off (bell struck through) | notifications sheet "Off" | 19.4 x 19.4 | #404040 | **new `bellOff`** |
| people (three heads) | "Public group" line | 16 x 9.9 | #404040 | **new `group`** |
| chevron right | members row | 6.9 x 13 | #404040 | **new `chevronRight`** |
| three dots horizontal | round more button | 13 x 3 | #404040 | `moreHorizontal` |
| ⋮ small | pinned row, post header | 3 x 13 | #404040 | `more` (16 dp) |
| ⋮ large | members rows, Groups list row | 4.2 x 17.1 | #404040 | `more` (~21-24 dp) |
| push-pin | "Pinned by admin" | 17.1 x 21.3 | #666666 | **new `pin`** |
| pencil over square | compose button (white), share sheet row 1 | 18.3 x 18.3 | #FFFFFF / #404040 | `edit` |
| paper plane | welcome card message, members message (in a ring), share sheet, action bar | 19.8 / 14.9 / 14.9 | #404040 | `send` |
| three joined circles | share sheet "Share via…" | 18.7 x 19.4 | #404040 | `share` |
| forward arrow (hollow curved arrow) | "Share this group" (g06, m14) | 19.4 x 20.6 | #404040 | **new `forward`** |
| gear | "Update group settings" / "Update your settings" | 20.2 x 20.2 | #404040 | **new `settings`** |
| leave (door frame open right + arrow out) | "Leave this group" | 20.2 x 20.2 | #404040 | **new `leave`** |
| flag | "Report this group" | 16.4 x 18.3 | #404040 | `flag` |
| sliders (two lines with knobs) | invite filters | 17.9 x 17.1 | #404040 | **new `filters`** |
| star, filled | "Admin" in the post time line | 15.2 x 14.5 | #56687A | **new `star`** (filled) |
| like / comment / repost / send | group action bar | 14.1 x 14.9 / 14.1 x 13.7 / 12.2 x 15.2 / 14.9 x 14.9 | #404040 | existing, drawn at ~16-17 dp |
| plus | "+ Follow"; composer "More" | 12.95 / 17.9 | #0A66C2 / #666666 | `plus` |
| caret down (filled) | composer audience | 9.1 x 4.6 | #404040 | `caretDown` |
| photo frame | composer "Photo" | 20.2 x 16.4 | #666666 | `image` (~33 dp) |
| radio | notifications sheet | 20 dp ring, 2 dp stroke, 10 dp dot | #404040 off; #01754F on | a control, not a glyph |

## 14. Not measured / uncertain

- **The compose button's return:** hidden in every scrolled frame; no upward scroll was captured (§10.6).
- **Weights:** these screens measure 500 for names, buttons, tabs and sheet rows where the home feed measures 600
  (§0). The method reproduces the home's 600s, so the difference is real, but LinkedIn may name both "semibold"; draw
  with the app's 500 if it has one, else its 600.
- Dismissing the "Welcome to the group" card (its X), "View note"'s transition, the report flow, the leave dialog
  opened from the group page, a members-list search, a member's sheet for a 1st-degree connection, the invite picker
  with people in it, the share sheet's targets, and the notification choice being saved: not captured.
- The welcome note card's foot (§1.3) is off-screen in m01/m02; its bottom padding is unknown.
- Toast timing (shown at m01, gone by m02, about a minute apart) and whether it can be swiped away.
- The group post box with text typed (enabled "Post" colour), its "More" sheet and its audience sheet.
- A post's picture: its tallest allowed height and its tap target (photo viewer) were not seen; nor a wordless repost or a
  repost of a post with no picture on a group page (§10.7).
- The order of the members list beyond "you first".
- Font scale 1.0 and light theme only.

## 15. Element table

Captures in `scratchpad/li/groups/`, crops in `scratchpad/work/groups-member/crops/`. Sizes in dp, text as
size/weight colour (e.g. "14/500 #666666" = 14 sp, weight 500).

| Element | dp / sp / colour summary | Capture | Crop |
|---|---|---|---|
| Welcome screen bar | 56 dp bar under the status bar, no title; X 15.6 #666666 in a 56 dp button; 1 dp #E8E8E8 divider at 80 | m02-welcome-end | m02-welcome-top.png |
| Welcome illustration | 128 x 128 at (141.7, 105.1), 24 under the divider | m02-welcome-end | m02-welcome-top.png |
| "Welcome to <group name>" | 16/700 #191919, centred, view 21.7, baseline 266.3 | m02-welcome-end | m02-welcome-top.png |
| "Group admin sent you this note" | 16/400 #666666, centred, directly under | m02-welcome-end | m02-welcome-top.png |
| Note card | x 16-395.4, top 308.6, 1 dp #E8E8E8, radius 8, white | m02-welcome-end | m02-admin-row-x2.png |
| Admin row | 48 tall, 8 below the card top; photo 32 at x 32; name 14/500 #1A1A1A at x 72; " • 3rd+" 12/500 #666666 | m02-welcome-end | m02-admin-row-x2.png |
| "Admin" tag | chip #E8E8E8 49.5 x 19.4 (its text view), radius 4, ~4 side padding; 14/500 60% black (#5D5D5D) | m02-welcome-end | m02-admin-row-x2.png |
| Note "Message" button | 48 at x 343.2; paper plane 19.8 #404040 | m02-welcome-end | m02-admin-row-x2.png |
| Note text | 14/400 #191919, x 32-379.4, pitch 16.4, whole note, hashtags not linked | m02-welcome-end | m02-welcome-top.png |
| "Continue to group" bar | 1 dp #E8E8E8 at 832.8; pill 379.4 x 32 filled #0A66C2, radius 16; 16/500 #FFFFFF; sticky | m02-welcome-end | m02-cta-bar.png |
| Toast | 395.4 x 48.4 at (8, 833.9); white, 1 dp #EBEBEB, radius 8, shadow; info glyph 17.9 #666666 at x 24; text 14/400 #191919 at x 56, set ~0.015 em tight; X 11.4 #666666 | m01-joined, m16-left | m01-toast.png, toast-corner-m01-x6.png, m16-toast.png |
| Group top bar | 56 dp + 6.5 dp shadow; back 16.4 x 13.3 #666666; magnifier 19.8 x 19.8 #666666; "Search for posts in <group name>" 16/400 #191919; underline 1 dp #666666 x 72-403.4 | m03-member-top | m03-topbar.png |
| Cover | 411.4 x 102.9 at y 80 (4:1) | m03-member-top | m03-header.png |
| Logo | white square 81.9 at (12.2, 142.1), square corners | m03-member-top | m03-header.png |
| Info + bell buttons (member) | 48 at x 303.2 / 351.2, top 182.9; info 17.9, bell 17.9 x 19.4, #404040 | m03-member-top | m03-header.png |
| Group name | 24/700 #191919, top 238.9 (232.0 for an outsider) | m03-member-top | m03-header.png |
| Type line | people glyph 16 x 9.9 #404040 + 4 + "Public group" 14/500 #191919 | m03-member-top | m03-header.png |
| Members row (member) | 48 tall; 3 faces 32 dp, step 20.2, no ring; "<N> members" 14/400 #1A1A1A at 92.6; chevron 6.9 x 13 #404040 at the right (16 margin) | m03-member-top | m03-facepile-x6.png, m03-header.png |
| "Invite" | 165.3 x 32 filled #0A66C2, radius 16, soft shadow; 16/500 #FFFFFF | m03-member-top | m03-buttons.png |
| "Share" | 165.3 x 32, 1 dp #0A66C2, white; 16/500 #0A66C2; 12.2 after Invite | m03-member-top | m03-buttons.png |
| Round more | 32 dp circle, 1 dp #404040; dots 13 x 3 #404040; right edge 399.2 | m03-member-top | m03-buttons.png |
| Section / post gaps | 8 dp #E9E5DF between sections, 7.6 dp between posts (home: 4 dp #E9E3DC) | m03-member-top, m12-member-feed-1 | m12-1-counts-actions.png |
| "Welcome to the group" title | 20/700 #191919 at x 12.2, view top 12.2 under the gap | m03-member-top | m03-welcome-section.png |
| Welcome card | 387.4 x 176.4, 1 dp #E8E8E8, radius 8; photo 48 at (28.2, 482.7); heading 16/700 #191919 pitch 18.75; X 11.4 #404040 in 40; note 16/400 #1A1A1A, 2 lines + "…" | m03-member-top | m03-welcome-section.png |
| "View note" | 94.5 x 32 pill, 1 dp #0A66C2, radius 16; 16/500 #0A66C2; 12 side padding | m03-member-top | m03-welcome-section.png |
| All / Recommended | 48 row + full-width 1 dp #E8E8E8; "All" fill #01754F 43.4 x 32 (word + ~12 each side, centred in its 48 box), 16/500 #FFFFFF; "Recommended" 133 x 32, 1 dp #B2B2B2, 16/500 #404040; 8 apart; pins under the top bar | m03-member-top, m12-member-feed-2 | m12-2-sticky-pills.png |
| "Pinned by admin" | 39.6 row; pin 17.1 x 21.3 #666666 at x 12.2; 14/400 #1A1A1A at x 44.2; ⋮ 3 x 13 #404040; divider #E8E8E8 inset 12.2 | m03-member-top | m03-pinned-row.png |
| Compose button | 56 dp circle #0A66C2 at (339.4, 818.3), 16 from the right, 40 from the bottom; pencil-square 18.3 #FFFFFF; shadow ~6; gone once scrolled | m03-member-top, m12-member-feed-1..4 | m03-fab-x4.png |
| Groups sheet shell | radius 16; handle 48 x 6 #191919 centred in a 48 bar; rows 48; icon box 24 at x 24 (#404040); text 14/500 #666666 at x 56; 24 foot; scrim black 60%; ends above the gesture inset | m04-member-more | m04-more-sheet.png |
| Member more sheet | gear 20.2, bell 17.9 x 19.4, leave 20.2, flag 16.4 x 18.3; "Update group settings", "Manage group notifications", "Leave this group", "Report this group" | m04-member-more | m04-m14-sheet-icons-x4.png |
| Group settings page | web page; background #E9E5DF; switches #057642; described only | m05-member-settings | - |
| Notifications sheet title | "Manage notifications about <group name>" 18/500 #191919 at x 24, view 24 | m06-bell | m06-bell-sheet.png |
| Notifications rows | 48 / 54.1 / 48 tall; glyph box 24 at x 24 (bellRinging 21.7 x 20.2, bell, bellOff 19.4), #404040; label 16/500 #404040 at x 64; sub-line 12/400 #666666 | m06-bell | m06-bell-sheet.png |
| Radio | 20 dp ring 2 dp, #404040 off; #01754F ring + 10 dp dot on; centre x 371.4 | m06-bell | m06-bell-sheet.png |
| Members top bar | back #666666; "<N> members" 20/500 #191919 at x 72; 6.5 dp shadow | m07-members | m07-members-top.png |
| Members search row | 48.4 tall; magnifier 19.8 #666666 at x 12.2; "Search members" 14/400 #666666; underline 1 dp #404040 x 52.2-407.6; full divider #E8E8E8 | m07-members | m07-members-top.png |
| Member row | 12.2 padding; photo view 40 at x 12.2, drawn as a 36 dp circle 2 dp inside it; name 16/500 #000000 at x 60.2 (no degree); headline 14/400 #000000, 2 lines max, pitch 16.4; divider #E8E8E8 x 52.2-407.2 | m07-members | m07-row-x2.png |
| Member row buttons | ⋮ 4.2 x 17.1 #404040 in 48 at x 311.2; message: 32 dp ring 1 dp #404040 + plane 14.9, at x 359.2 | m07-members | m07-row-x2.png |
| Member ⋮ sheet | one text row "Connect" 14/500 #666666 at x 24 | m08-member-row-menu | - |
| Invite top bar | 80 dp under the status bar; X 15.6 #666666; "Invite connections" 20/500 #191919; "INVITE" 16/500 #8D8D8D (disabled, caps) | m09-invite | m09-invite-top.png |
| Invite search row | 48 tall; "Search connections by name" 18/400 #666666 at x 16.8; filters glyph 17.9 x 17.1 #404040; full divider #E8E8E8 | m09-invite | m09-invite-top.png, m09-filter-icon-x6.png |
| Invite empty state | art 128 at (141.7, 421.3); "No connections found" 24/700 #191919; bottom 48 dp #F4F2EE | m09-invite | m09-empty-title-x2.png |
| Share sheet | "Share in a post" (edit 18.3), "Send in a private message" (send 19.8), "Share via…" (share 18.7 x 19.4); 14/500 #666666 | m10-share | m10-share-sheet.png |
| Group post box bar | 48.4 bar; X 15.6 #404040; photo 32 + logo badge 17.9 white square; "<group name>" 16/500 #666666 + caret 9.1 x 4.6 #404040; "Post" 57.5 x 32 #E8E8E8, 16/500 #A2A2A2; no clock | m11-group-composer | m11-composer-top.png, m11-avatar-badge-x6.png |
| Post box placeholder | the group's prompt, 18/400 #666666 at x 16, pitch 21.1 | m11-group-composer | m11-composer-top.png |
| Post box tools | plain 48 dp buttons at x 296.4 / 347.8; photo frame 20.2 x 16.4, plus 17.9, #666666 | m11-group-composer | m11-editor-bar-x3.png |
| Group post header | photo 48; name 16/700 #404040; star 15.2 + "Admin" 12/700 #56687A; "+ Follow" 16/500 #0A66C2; ⋮ 3 x 13 #404040 | m12-member-feed-2 | m12-2-post-header-x1.png |
| Counts row | 44.2 tall; faces 16 dp step 12 from x 12.2; total 14/400 #666666; "<n> comments • <n> reposts" 14/400 #666666 right at 399.2 | m12-member-feed-1 | m12-1-counts-actions.png, m12-counts-faces-x8.png |
| Counts / actions divider | 1 dp #E8E8E8, x 12.2-399.2 | m12-member-feed-1 | m12-1-counts-actions.png |
| Action bar | 44.2 tall, 4 x 102.9; 16 dp icons #404040 (Comment enabled) over words "Like", "Comment", "Repost", "Send" 12/500 #404040 | m12-member-feed-1 | m12-1-actionbar-x2.png |
| Comment preview | no divider; photo 32 at x 16; name 14/500 #1A1A1A, " • 3rd+" and headline 12/400 #666666; text 14/400 #1A1A1A pitch 16.4, tags 14/700 #0A66C2; "Like" + 1 x 16 #E8E8E8 rule + "Reply" 12/500 #666666 | m12-member-feed-2 | m12-2-comment-preview.png |
| Post picture | one picture full bleed (x 0-411.4), own aspect, top 12.6 under the body's last baseline, counts row at its foot | m12-member-feed-1, m12-member-feed-2 | - |
| Repost card | 1 dp #E8E8E8, radius 7 (centre line), x 11.8-399.6, top 12.6 under the last baseline; photo 40 at 8 in; name 16/700 #404040; 12/400 #666666 lines; "+ Follow" 16/500 #0A66C2; text 14/400 #1A1A1A from x 19.8, pitch 18.29; picture across the inside | m12-member-feed-4 | - |
| Groups page chrome | "Groups" 20/500 #191919; "Create" 16/500 #404040; tabs 14/500 #01754F (2 dp underline) / #404040; divider 1 dp #DFDEDA | m13-your-groups | m13-your-groups-top.png |
| Your groups row | 76.2 tall; logo 48 square at x 16; name 16/500 #000000 at x 72; "<N> members" 14/400 #000000; ⋮ 4.2 x 17.1 #404040 | m13-your-groups | m13-your-groups-top.png |
| Your groups footer | on #F4F2EE: "Search" 14/700 #0A66C2 + " other trusted communities that share and support your goals." 14/400 #191919, centred, pitch 16.4 | m13-your-groups | m13-your-groups-top.png |
| Row ⋮ sheet | "Share this group" (forward 19.4 x 20.6), "Update your settings", "Leave this group", "Report this group"; 14/500 #666666 | m14-row-more | m14-row-sheet.png, m04-m14-sheet-icons-x4.png |
| Leave dialog | 358.1 x 168.4 at (26.7, 373.0), radius 8, shadow; title 20/500 #191919; message 16/400 #191919 pitch 18.75; "Cancel" / "Leave" 14/500 #666666, letter-spacing ~1.3 sp, 8 dp padding, 64 dp minimum width | m15-leave-confirm | m15-leave-dialog.png |
| After leaving | "Discover groups" empty state (as g02) + toast "You have left the group." | m16-left | m16-toast.png |

## Checked (3 Dec 2026)

A second agent re-measured this spec from the captures (1080 x 2400 px, 2.625 px per dp) with its own scripts in
`scratchpad/work/groups-member-check/` (`disc.py` box of a shape, `fab.py` filled disc, `rfit.py` corner radius from
the sub-pixel left edge, `strokefit.py` radius of a stroked corner by rendering, `track.py` letter-spacing from an ink
width, `words.py` word widths against Roboto sizes, `privscan.py` capture words found in this file; crops in
`crops/`), plus `pxa.py`, `fit.py` and `wt.py`. Text
weight was re-calibrated on the home's Repost sheet (`li/sheet-repost`): a known 600 at 16 sp measures a stem of
5.39 px blue on white and 5.65 px white on blue, so the group screens' 4.88-4.94 px (blue) and 5.10 px (white) are
500, as written. A wrong number was corrected in place above; this list records what was checked.

| # | Number in this spec | Measured | Verdict |
|---|---|---|---|
| 1 | Info glyph 17.9 x 17.9 dp #404040, centred in the 48 dp button at (303.2, 182.9) | 47 x 47 px, darkest #404040, centre (859, 543) px = (327.2, 206.9) dp = the button's centre | confirmed |
| 2 | Bell glyph 17.9 x 19.4 dp #404040 in the button at x 351.2 | 47 x 51 px, #404040, centre x 375.2 dp | confirmed |
| 3 | Header glyph outline ~1.5 dp | info frame: 3 px solid + 1 px half + faint edge = ~3.6 px | confirmed |
| 4 | People glyph 16 x 9.9 dp #404040 at x 12.2 | 42 x 26 px from x 32 px, #404040, centred on the line (284.6 vs 285.1 dp) | confirmed |
| 5 | "Public group" 14 sp 500 #191919, baseline 290.7 dp, text at ~32.2 dp | cap 27 px; stem 4.19 px (Medium 0.968); darkest #191919; baseline 763 px = 290.7 dp; "P" ink at 33.1 dp (32.0 + its side bearing) | confirmed |
| 6 | Face pile: 32 dp circles, step 20.2 dp, later on top, no white ring, top 311.2 dp | faces 84 px; edges at x 32 / 85 / 138 px (step 53 px); no white pixel between faces; top 817 px = 311.2 dp | confirmed |
| 7 | "<N> members" 14 sp 400 #1A1A1A, baseline 332.6 dp | stem 3.25 px (Regular 0.982); darkest #1A1A1A; baseline 873 px = 332.6 dp; width = PIL Regular 14 sp | confirmed |
| 8 | Chevron 6.9 x 13 dp #404040, ink right edge 395.4 dp | 18 x 34 px, #404040, right edge 1037 px = 395.4 dp, centred on the row (327.0 vs 327.2 dp) | confirmed |
| 9 | Invite pill x 12.2-177.5 dp, 363.4-395.4 dp, #0A66C2, radius 16 dp | x 32-465 px (434 px = 165.3 dp), y 954-1037 px (84 px = 32 dp); r fit 42.0 px, rms 0.05 | confirmed |
| 10 | Invite shadow: ~4 dp ramp from #D7D7D7 below, #E2E2E2 at the sides | below #D7D7D7 to #FEFEFE over 12 px; left #E2E2E2 over 10 px, right #EBEBEB over 7 px | confirmed (lighter on the right) |
| 11 | "Invite" 16 sp 500 #FFFFFF | stem 5.10 px white on blue; a 600 measures 5.65 px by the same method (ratio 0.90) | confirmed |
| 12 | Share pill 165.3 dp, 1 dp #0A66C2 outline, 12.2 dp after Invite, radius 16 | x 498-931 px (434 px), outline 3 px, gap 466-497 px (32 px = 12.2 dp), outer edge r 42.0 px | confirmed |
| 13 | "Share" 16 sp 500 #0A66C2 | stem 4.94 px = PIL Medium; a 600 measures 5.39 px (ratio 0.92) | confirmed |
| 14 | More button: 32 dp circle, 1 dp #404040, right edge 399.2 dp; dots 13 x 3 dp, 4.8 dp apart | outline x 964-1047 px (84 px), 3 px #404040, right edge 399.2 dp; dots span 34 px = 13.0 dp, centres 12.5 px = 4.76 dp apart | confirmed |
| 15 | Section gaps 8 dp #E9E5DF | 21 px #E9E5DF at 407.6-415.6 and 654.9-662.9 dp | confirmed |
| 16 | "Welcome to the group" 20 sp 700 #191919, baseline 449.5 dp | stem 7.32 px (Bold 0.990), #191919, baseline 1180 px = 449.5 dp, width = PIL Bold 20 sp | confirmed |
| 17 | Welcome card x 12.2-399.6, 466.7-643.0 dp, 1 dp #E8E8E8, radius 8 dp; 12 dp white below | border 3 px #E8E8E8 at x 32 / 1046 px and y 1225 / 1685 px; outer edge r 22.4 px = 8 dp radius + half the 1 dp stroke; 31 px (11.8 dp) white below | confirmed |
| 18 | Card photo 48 dp at (28.2, 482.7) | 126 x 126 px at (74, 1267) px | confirmed |
| 19 | Card heading 16 sp 700 #191919, first baseline 503.6, pitch 18.75 dp | stem 5.75 px (Bold 0.973), #191919, baselines 1322 / 1371 px (49 px = 18.7 dp) | confirmed |
| 20 | Card close X 11.4 dp #404040 centred at (367.4, 490.9) | 30 x 30 px, #404040, centre (964.5, 1288.5) px = (367.4, 490.9) dp | confirmed |
| 21 | Card note 16 sp 400 #1A1A1A, 2 lines, first baseline 555.8, pitch 18.7 dp | stem 3.67 px (Regular 0.965), #1A1A1A, baselines 1459 / 1508 px (49 px) | confirmed |
| 22 | "View note" pill 94.5 x 32 dp, 1 dp #0A66C2, radius 16; 16 sp 500 #0A66C2; 12 dp side padding | x 74-321 px (248 px), y 1562-1645 px (84 px), outline 3 px, r 42.0 px; stem 4.88 px; ink 11.8 dp / 12.2 dp from the pill's ends | confirmed |
| 23 | "All" fill visible 43.4 x 29.8 dp, about 1 dp inside its box | 114 x 84 px = **43.4 x 32.0 dp** (x 38-151, y 1761-1844 px in every straight column), cap edges fit r 42 px; inset 2.3 dp from the 48 dp box at each side, none at top or bottom | **wrong, fixed** (§2.8, §15) |
| 24 | "All" 16 sp 500 #FFFFFF; "Recommended" 133 x 32 dp, 1 dp #B2B2B2, 16 sp 500 #404040, ~12 dp padding | "All" stem 5.10 px white on green; "Recommended" border 3 px #B2B2B2 at x 179-527 px, y 1761-1844 px; text #404040, stem 4.82 px (Medium 0.976), width = PIL Medium 16 sp, ink 12.9 dp in from the outer edge | confirmed |
| 25 | Divider under the pills full width #E8E8E8 at 710.9 dp; pinned-row divider x 12.2-399.2 dp | row 1866-1868 px #E8E8E8 across all 1080 px; row 1974 px #E8E8E8 from x 32 to 1047 px | confirmed |
| 26 | Compose button 56 dp #0A66C2 at (339.4, 818.3), 16 dp from the right, 40 dp from the bottom | fill box x 891-1037, y 2148-2294 px = 56.0 x 56.0 dp at (339.4, 818.3); right margin 16.0 dp, bottom 40.0 dp | confirmed |
| 27 | Compose shadow "~5 dp below, ~6 dp at the sides" | below: #C9C9C9 at the edge, #E7E7E7 at 6 dp, #FEFEFE at 13 dp; sides: #E5E5E5 to #FEFEFE over 7 dp | **imprecise, reworded** (§2.10) |
| 28 | Compose glyph 18.3 x 18.3 dp #FFFFFF, centred | white ink 48 x 48 px = 18.3 dp, centre (367.6, 846.1) vs the disc's (367.4, 846.3) | confirmed |
| 29 | Groups sheet scrim black 60%; sheet ends at 890.3 dp, the scrim showing in the gesture inset (m04, m06, m08, m10) | gesture strip 2337-2399 px = #666666 (white under 60% black) with the system's home bar; sheet white to 2336 px = 890.3 dp | confirmed |
| 30 | Bell sheet top 644.2 dp; handle 48 x 6 dp #191919, 21 dp below the top; top corners 16 dp | white from 1691 px; handle x 478-601 px solid (126 px with edges = 48.0 dp), y 1746-1761 px (6.1 dp) from 665.1 dp; corner fit r 42.0 px (rms 0.04) | confirmed |
| 31 | Bell sheet title 18 sp 500 #191919 at x 24, baseline 711.6 dp | stem 5.40 px (Medium 0.971), #191919, baseline 1868 px = 711.6 dp, width 787 px (PIL Medium 18 sp 792) | confirmed |
| 32 | Row glyphs: bellRinging 21.7 x 20.2, bell 17.9 x 19.4, bellOff 19.4 x 19.4 dp, #404040 | 57 x 53, 47 x 51, 51 x 51 px (bellOff 50 px wide without its faint edge), all #404040 | confirmed |
| 33 | Labels 16 sp 500 #404040 at x 64; sub-line 12 sp 400 #666666; baselines 789.3 / 806.9 dp | stems 4.77-4.86 px (Medium 0.966-0.983), #404040; sub-line stem 2.75 px (Regular 0.964), #666666; baselines 2072 / 2118 px = 789.3 / 806.9 dp | confirmed |
| 34 | Radio: 20 dp circle, 2 dp ring, 10 dp dot, #404040 off / #01754F on, centre x 371.4 dp; "2 dp white between ring and dot" | outer 52.3 px = 19.9 dp, ring 5.2 px = 2.0 dp, dot 26.2 px = 10.0 dp, centre 975 px = 371.4 dp; white between ring and dot 7.9 px = **3.0 dp** | sizes confirmed; **gap wrong, fixed** (§5) |
| 35 | Members page title 20 sp 500 #191919 at x 72, baseline 60.2 dp | stem 6.10 px (Medium 0.988), #191919, baseline 158 px = 60.2 dp, width between PIL Medium 20 and 20.5 sp | confirmed |
| 36 | Back arrow 16.4 x 13.3 dp #666666, centre y 52 dp | 43 x 35 px, #666666, centre (28.0, 52.0) dp | confirmed |
| 37 | Members search: magnifier 19.8 x 19 dp #666666 (also §2.1) | a square: 50 x 50 px (19.05 dp) at the usual threshold, 52 x 52 px (19.8 dp) with its faint edge, on m07 and m03 alike | **imprecise, made square** (§2.1, §6.2, §13, §15) |
| 38 | Hint "Search members" 14 sp 400 #666666 at x ~61, baseline 111.6; underline 1 dp #404040 x 52.2-407.6 at 119.2; divider #E8E8E8 at 129.1 | stem 3.20 px (Regular 0.964), #666666, "S" ink at 60.95 dp, baseline 293 px = 111.6 dp; underline 313-314 px solid #404040 from x 137 to 1069 px; divider 339-341 px #E8E8E8 | confirmed |
| 39 | (not in the spec) what lies between the members bar and the search row | a full-width 5 px strip (80.0-81.9 dp) of the window's #F4F2EE under the bar's shadow (#DAD9D6 to #E9E7E3) | **missing, added** (§6.2) |
| 40 | Member photo "40 dp circle" at x 12.2 dp | the view is 40 dp but the circle drawn is 95 px = **36.2 dp** (x 14.1-50.3 dp), on ghost avatars and photos and on your own row; the welcome admin (32), comment (32), composer (32) and post-author (48) photos fill their views | **wrong, fixed** (§6.3, §6.5, §15) |
| 41 | Member name 16 sp 500 #000000; headline 14 sp 400 #000000, pitch 16.4 dp | name stem 4.82 px (Medium 0.976), #000000; headline stem 3.23 px (Regular 0.975), #000000, two-line baselines 839 / 882 px (43 px) | confirmed |
| 42 | Member row dividers 1 dp #E8E8E8 x 52.2-407.2 dp at each row's foot | 514-516 px and 707-709 px (the rows' feet), x 137-1068 px | confirmed |
| 43 | Member ⋮ 4.2 x 17.1 dp #404040; message ring 32 dp, 1 dp #404040, x 367.2-399.2; plane 14.9 dp | ⋮ 11 x 45 px #404040; ring 84 px, 3 px #404040, x 964-1047 px; plane 39 x 39 px = 14.9 dp centred in the ring | confirmed |
| 44 | Comment preview photo 32 dp at x 16, 16 dp below the preview top | 84 x 84 px at (42, 1414) px = (16.0, 538.7) dp; preview top 522.7 dp | confirmed |
| 45 | Preview name 14 sp 500 #1A1A1A at x 56; degree 12 sp 400 #666666, bullet 2.7 dp; headline 12 sp 400 #666666 | name stem 4.17 px (Medium 0.962), #1A1A1A, ink from 56.8 dp; "3rd+" stem 2.76 px (Regular 0.969), #666666, bullet 7 x 7 px; headline stem 2.75 px (Regular 0.966), #666666 | confirmed |
| 46 | Preview text 14 sp 400 #1A1A1A from x 56, pitch 16.4 dp; tags 14 sp 700 #0A66C2 | stem 3.22-3.23 px (Regular 0.974), #1A1A1A, ink from 56.0 dp, baselines 1569 / 1612 / 1655 px (43 px); tags #0A66C2, stem 5.25 px (Bold 1.015) | confirmed |
| 47 | "Like" at x 56, rule 1 x 16 dp #E8E8E8 at x 88.0, "Reply" at x 97.1; 12 sp 500 #666666, baseline 663.2 | stems 3.63 / 3.65 px (Medium 0.98), #666666, baseline 1741 px = 663.2 dp; rule 3 x 42 px #E8E8E8 at 231 px = 88.0 dp; "R" ink at 97.9 dp | confirmed |
| 48 | Group top-bar shadow #E4E4E4 fading to #FEFEFE over 17 px | m12-2 and m13: #E5E5E5 at 80.0 dp to #FEFEFE at 226 px (17 px) | confirmed |
| 49 | Leave dialog 358.1 x 168.4 dp at (26.7, 373.0), radius 8 dp; scrim black 60% (#F4F2EE -> #62615F) | white box x 70-1009, y 979-1420 px = 358.1 x 168.4 dp at (26.7, 373.0); corner fit 21.0 px (rms 0.03); scrim #666666 over white and #62615F over #F4F2EE | confirmed |
| 50 | Dialog title 20 sp 500 #191919, baseline 412.2; message 16 sp 400 #191919, pitch 18.75, first baseline 443.1, x 50.7 | title stem 6.10 px (Medium 0.988), #191919, baseline 1082 px = 412.2 dp; message stem 3.65 px (Regular 0.96), #191919, baselines 1163 / 1212 / 1261 px (49 px), ink from 50.7 dp | confirmed |
| 51 | "Cancel" / "Leave" 14 sp 500 #666666, letter-spacing ~1.3 sp (0.09 em), baseline 518.5 | stems 4.20 / 4.13 px (Medium 0.97 / 0.95), #666666, baseline 1361 px = 518.5 dp; ink widths 126 / 108 px give 0.090 / 0.102 em of tracking | confirmed |
| 52 | Dialog buttons "12 dp side padding" | "Cancel" carries ~50.4 dp of tracked text in a 65.5 dp button (7.5 dp a side); "Leave" is 64.0 dp, the minimum width, with 43 dp of text: 8 dp padding and a 64 dp minimum | **wrong, fixed** (§11.3) |
| 53 | Welcome screen: close X 15.6 dp #666666 centred at (27.8, 51.8); divider 1 dp #E8E8E8 at 80.0 dp | 41 x 41 px #666666, centre (28.0, 52.0) dp; 210-212 px #E8E8E8 | confirmed |
| 54 | "Welcome to <group name>" 16 sp 700 #191919, baseline 266.3; sub-heading 16 sp 400 #666666, baseline 288.0 | stem 5.75 px (Bold 0.973), #191919, baseline 699 px; sub stem 3.65 px (Regular 0.960), #666666, baseline 756 px | confirmed |
| 55 | Note card x 16-395.4, top 308.6, 1 dp #E8E8E8, radius 8 dp | border 3 px at x 42 / 1035 px, top 810 px = 308.6 dp; outer edge r 22.4 px (8 dp + half the stroke, as row 17) | confirmed |
| 56 | Admin name 14 sp 500 #1A1A1A, baseline 346.3; degree 12 sp **500** #666666 (unlike the home's 400) | name stem 4.24 px (Medium 0.979), #1A1A1A, baseline 909 px; degree stem 3.67 px (Medium 0.989) where the comment preview's 400 degree measures 2.76 px | confirmed |
| 57 | "Admin" chip 48.8 x 18.7 dp, radius 2 dp, ~4 dp padding; 14 sp 500 #5D5D5D | fill 130 x 51 px = **49.5 x 19.4 dp** (the whole text view, x 188.2-237.7 dp), corner coverage fit **r 11 px = 4 dp** (rms 0.007); word stem 4.24 px (Medium 0.979), #5D5D5D, ink 4.2 dp in, baseline 346.3 dp | **size and radius wrong, fixed** (§1.3, §15) |
| 58 | Message plane 19.8 x 19.8 dp #404040 | 51 x 51 px (19.4 dp; 19.8 with its faint edge), #404040 | confirmed |
| 59 | Note text 14 sp 400 #191919 at x 32, first baseline 387.8, pitch 16.4, blank lines kept | stem 3.20-3.27 px (Regular 0.97-0.99), #191919, first baseline 1018 px = 387.8 dp, later lines 43 px apart, a blank line = 86 px | confirmed |
| 60 | Bottom bar: divider 1 dp #E8E8E8 at 832.8; pill x 16-395.4, 846.1-878.1 dp, #0A66C2, radius 16; "Continue to group" 16 sp 500 #FFFFFF, centred | divider 2186-2188 px; pill 2221-2304 px, x 42-1037 px, r 42.0 px; word stem 5.14 px (0.91 of a white-on-blue 600), width = PIL Medium 16 sp, centre 205.9 vs the pill's 205.7 dp | confirmed |
| 61 | Toast x 8-403.4, 833.9-882.3 dp, 1 dp #EBEBEB edge, radius 8 dp, shadow from #C9C9C9 below and ~8 dp at the sides | edge 3 px #EBEBEB at x 21 px and y 2189 / 2313 px; the edge follows a 21 px corner; below #C9C9C9 onwards, left side ramp over 21 px | confirmed |
| 62 | Toast info glyph 17.9 dp #666666 centred at x 35.8; close X 11.4 dp #666666 in a 16 dp box at x 371.4 | 47 x 47 px #666666, centre x 36.0 dp; X 30 x 30 px #666666, centre 379.4 dp (the box's centre) | confirmed |
| 63 | Toast text 14 sp 400 #191919 at x 56 | stem 3.23 px (Regular 0.975), #191919, ink from 56.8 dp; glyph heights = Roboto 14 sp, but the line sets ~3.5% narrower than Roboto 14 sp with kerning (m01 411 vs 425 px, m16 368 vs 382) while the app's other 14 sp lines match it (879 vs 876) | **size confirmed; tighter setting added** (§1.5) |
| 64 | More sheet (m04) top 626.3 dp; glyphs gear 20.2, bell 17.9 x 19.4, leave 20.2, flag 16.4 x 18.3 dp, #404040 | white from 1644 px = 626.3 dp; 53 x 53, 47 x 51, 53 x 53, 43 x 48 px, all #404040 | confirmed |
| 65 | Sheet rows: text at x 56, 14 sp 500 #666666, baseline = row top + 29.3 dp | ink from 56.8 dp; stems 4.19-4.22 px (Medium 0.97), #666666; baselines 703.6 / 751.6 / 799.6 / 847.6 dp for rows from 674.3 / 722.3 / 770.3 / 818.3 | confirmed |
| 66 | Share sheet (m10) top 674.3; edit 18.3, send 19.8, share 18.7 x 19.4 dp #404040; text 14 sp 500 #666666 | white from 1770 px; 48 x 48, 51 x 51 (19.4 dp), 49 x 51 px, #404040; stem 4.20 px (Medium 0.969) | confirmed |
| 67 | Row sheet (m14) forward glyph 19.4 x 20.6 dp #404040 | 51 x 54 px, #404040 | confirmed |
| 68 | Counts row: faces 16 dp from x 12.2, ~6 dp, total 14 sp 400 #666666; right text 14 sp 400 #666666 ending at 399.2, baseline ~478 | faces' ink from 12.2 dp (2 faces to 39.6 dp), total's ink 6.1 dp later; both texts stem 3.24-3.35 px (Regular), #666666, baseline 1255 px = 478.1 dp; right text ink ends 398.9 dp | confirmed |
| 69 | Counts / actions divider 1 dp #E8E8E8, x 12.2-399.2 | 1299-1301 px #E8E8E8 from x 32 to 1047 px | confirmed |
| 70 | Action icons #404040, top = bar top + 5.7 dp: like 14.1 x 14.9, comment 14.1 x 13.7, repost 12.2 x 15.2, send 14.9 x 14.9 dp | ink from bar top + 6.1 dp; 37 x 39, 38 x 37, 32 x 40, 39 x 39 px (comment 14.5 x 14.1 dp, a pixel larger each way), all #404040 | confirmed (within 1 px) |
| 71 | Action words 12 sp 500 #404040, baseline = bar top + 34.7 dp | stems 3.62-3.65 px (Medium 0.98), #404040, width = PIL Medium 12 sp; baseline 1393 px = 530.7 dp (bar top 496.0) | confirmed |
| 72 | Post author name 16 sp 700 #404040 | stem 6.14 px with #404040 (Bold 1.038), width = PIL Bold 16 sp | confirmed |
| 73 | Star 15.2 x 14.5 dp #56687A + "Admin" 12 sp 700 #56687A | star 40 x 38 px #56687A; "Admin" stem 4.50 px (Bold 1.014), #56687A, width = PIL Bold 12 sp | confirmed |
| 74 | "+ Follow": plus 12.95 dp #0A66C2 + "Follow" 16 sp 500 #0A66C2; post ⋮ 3 x 13 dp #404040 | plus 34 x 34 px #0A66C2; "Follow" stem 4.91 px (Medium 0.994), width = PIL Medium 16 sp; ⋮ 8 x 34 px #404040 | confirmed |
| 75 | Verified shield after a name 14.5 x 15.2 dp | post header shield 38 x 40 px = 14.5 x 15.2 dp | confirmed |
| 76 | "Pinned by admin": pin 17.1 x 21.3 dp #666666 in a 24 dp box at x 12.2; text 14 sp 400 #1A1A1A at ~44.2, baseline 737.1; ⋮ 3 x 13 #404040 | pin 45 x 56 px #666666 centred at x 24.2 dp; text stem 3.26 px (Regular 0.984), #1A1A1A, ink from 45.3 dp, baseline 1935 px = 737.1 dp; ⋮ 8 x 34 px #404040 | confirmed |
| 77 | (not in the spec) a group post with one picture (m12-1, m12-2) | picture 0-1079 px wide, 700-1136 px (411.4 x 166.5 dp), no border; top 33 px under the last baseline 667 px; counts row from 433.1 dp | **missing, added** (§10.7, §15) |
| 78 | (not in the spec) a repost with words: the original in a card (m12-4) | card border 1 dp #E8E8E8 (x 32-35 / 1044-1047 px), stroke corner fit r 18.5 px = 7.05 dp (outer 7.55; the same fit gives the welcome card 8.0 dp); top 33 px under the reposter's last baseline (1440 px); photo 105 px = 40 dp at (19.8, 569.1); name stem 6.11 px (Bold 1.034) #404040, baseline 584.0 dp; degree, headline, time 12 sp 400 #666666 at 584.0 / 600.8 / 617.1 dp; badge 37 px gold; Follow word ends 387.4 dp; text from 19.8 dp, #1A1A1A, stem 3.24 px, pitch 48 px; border continues beside the picture | **missing, added** (§10.7, §15) |
| 79 | Invite bar: X 15.6 dp #666666 in a 56 dp button at (0, 48); "Invite connections" 20 sp 500 #191919, baseline 84.2; "INVITE" 16 sp 500 #8D8D8D, ink x 347.0-395.0, baseline 81.9 | X 41 x 41 px #666666, centre (28.0, 76.0) dp; title stem 6.09 px (Medium 0.986), #191919, baseline 221 px = 84.2 dp; INVITE stem 4.91 px (Medium 0.994), #8D8D8D, ink 911-1036 px = 347.0-395.0 dp, baseline 215 px = 81.9 dp | confirmed |
| 80 | Invite hint 18 sp 400 #666666 at x 16.8, baseline 135.2; divider #E8E8E8 at 152.0 | stem 4.05 px (Regular 0.950), #666666, ink from 16.8 dp, baseline 355 px; divider 399-401 px #E8E8E8 | confirmed |
| 81 | Invite filters glyph 17.9 x 16.4 dp #404040 | two slider rows of 20 px, 5 px apart: 47 x 45 px = **17.9 x 17.1 dp** (49 px wide with its faint edge), #404040 | **height wrong, fixed** (§7, §13, §15) |
| 82 | Invite empty state: art 128 dp at (141.7, 421.3); "No connections found" 24 sp 700 #191919, baseline 591.2; bottom 48 dp #F4F2EE | art 336 x 336 px at (372, 1106) px; title stem 8.73 px (Bold 0.986), #191919, baseline 1552 px; #F4F2EE from 2274 px = 866.3 dp | confirmed |
| 83 | Post box: X 15.6 dp #404040 centred (24.2, 48.2); "<group name>" 16 sp 500 #666666, baseline 54.5; caret 9.1 x 4.6 dp #404040 | X 41 x 41 px #404040, centre (24.2, 48.2) dp; name stem 4.86 px (Medium 0.983), #666666, baseline 143 px; caret 24 x 12 px #404040 | confirmed |
| 84 | "Post" disabled: 57.5 x 32 dp at 341.7, radius 16, #E8E8E8; 16 sp 500 #A2A2A2 | fill 151 x 84 px at (897, 85) px = (341.7, 32.4) dp; r 42.0 px; word stem 4.79 px (Medium 0.968), #A2A2A2 | confirmed |
| 85 | Placeholder 18 sp 400 #666666 at x 16, first baseline 99.8, pitch 21.1 dp | stem 4.06-4.07 px (Regular 0.95), #666666, width = PIL Regular 18 sp, ink from 16.8 dp, baselines 262 / 317 px (55 px = 21.0 dp) | confirmed |
| 86 | Tools: photo 20.2 x 16.4 dp centred (320.6, 866.1), plus 17.9 dp centred (372.0, 866.5), #666666 | 53 x 43 px centred (320.6, 866.5) dp; 47 x 47 px centred (372.0, 866.5) dp; both #666666 | confirmed |
| 87 | Groups bar "Groups" 20 sp 500 #191919, baseline 60.2; "Create" 16 sp 500 #404040; tabs 14 sp 500, #01754F selected / #404040; 2 dp #01754F underline 0-101.3 dp; divider #DFDEDA at 128.0 | title stem 6.10 px (Medium 0.989), baseline 158 px; Create stem 4.82 px (Medium 0.976), #404040; tab stems 4.32 / 4.26 px (Medium), #01754F / #404040; underline 331-335 px from x 0 to 265 px; divider 336-338 px #DFDEDA | confirmed |
| 88 | Your groups row: name 16 sp 500 #000000, baseline 162.3; "<N> members" 14 sp 400 #000000, baseline 182.1; ⋮ 4.2 x 17.1 dp; #F4F2EE below from 205.3 dp | name stem 4.86 px (Medium 0.983), #000000, baseline 426 px; count stem 3.25 px (Regular 0.981), #000000, baseline 478 px; ⋮ 11 x 45 px; #F4F2EE from 539 px | confirmed |
| 89 | Footer: "Search" 14 sp 700 #0A66C2 + the rest 14 sp 400 #191919, centred, pitch 16.4, first baseline 228.6 | blue ink 31-144 px, stem 5.18 px (Bold 1.001), width = PIL Bold 14 sp; rest stem 3.23 px (Regular 0.975), #191918 on the grey; baselines 600 / 643 px (43 px) | confirmed |
| 90 | Group name 24 sp 700 #191919, baseline 264.4; top 238.9 dp vs the outsider's 232.0 (g14) | stem 8.80 px (Bold 0.993), #191919, baseline 694 px = 264.4 dp; g14 dump: name view top 232.0 dp | confirmed |
| 91 | Search words 16 sp 400 #191919, baseline 53.7; underline 1 dp #666666, x 72-403.4 at 67.4 | stem 3.66 px (Regular 0.963), #191919, baseline 141 px; underline 177-179 px #666666 from x 189 to 1058 px | confirmed |
| 92 | Cover 80.0-182.9 dp; logo white square 81.9 dp at x 12.2 | cover pixels to 479 px (182.9 dp); white logo box x 32-246 px (12.2-94.1 dp) over the cover | confirmed |
| 93 | Pinned pill row once scrolled: pills 88.0-120.0, divider at 128.0 (m12-2) | "All" fill 114 x 84 px at y 231-314 px = 88.0-120.0 dp (the same 43.4 x 32 dp as in flow, see row 23); divider 336-338 px #E8E8E8 | confirmed |
| 94 | Between posts 7.6 dp (20 px) #E9E5DF | 20 px #E9E5DF in m12-1 (540.2-547.8 dp) and m12-2 | confirmed |
| 95 | Member ⋮ sheet: top 770.3; "Connect" at x 24, 14 sp 500 #666666, row 818.3-866.3 | white from 2022 px; ink from 24.8 dp; stem 4.23 px (Medium 0.976), #666666; baseline 847.6 dp = row top + 29.3 | confirmed |
| 96 | After leaving: art 128 dp at (141.7, 351.6); outlined "Discover" pill | art 336 x 336 px at (372, 923) px; pill outline #0A66C2 from 603.8 to 635.8 dp (32 dp) | confirmed |

Totals: 96 numbers or groups of numbers re-measured; 8 corrected in place ("All" pill height, compose shadow,
radio gap, magnifier, member photo, dialog button padding, "Admin" chip, invite filters glyph), 2 refined (toast
text setting, members-page strip under the bar), 2 screens' contents added (a post with a picture, a repost card;
§10.7). Privacy: the file was scanned for every word of the captures' texts; no person's name, headline, post words
or group name is in it (the hit "B2B" is the colour #B2B2B2), and the group's numeric id in the settings address is
written as `<id>`.

Also seen, outside this file: the link-preview thumbnails in m12-2 / m12-3 are 108.2 x 71-72 dp views
(`feed_entity_image`), where the outsider spec §5.4 gives 128 x 72 dp; the width may follow the linked picture.
