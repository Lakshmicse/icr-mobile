import 'package:flutter/painting.dart';

import '../look/li_look.dart';

/// The lengths and colours of LinkedIn's sheets that the look kit ([LiLook]) does not carry, measured on the
/// reference captures (`li/menu-post.png`, `sheet-repost.png`, `sheet-send.png`, `comments-open.png`,
/// `reactors.png`, 1080 x 2400 px at 2.625 px per dp) with their uiautomator dumps. Each value is the capture's whole
/// pixels times [LiLook.refPx], so a golden at the reference density lands on the capture pixel for pixel, and names
/// the spec section (`docs/timeline/linkedin_android_spec.md` §5) it belongs to.
abstract final class SheetLook {
  static const _px = LiLook.refPx;

  // --- Every sheet (spec §5) -----------------------------------------------------------------------------------

  /// The menu sheet's spacer under its last row, before the gesture inset (`menu-post.xml`: a 3 px view at 2334 px).
  static const menuFootSpacer = 3 * _px;

  /// A sheet's handle is a stadium: 4 dp tall, its ends fully round (the captures' handle rows, 2 dp radius).
  static const handleRadius = 2.0;

  // --- Repost sheet (spec §5.2, `sheet-repost.png`) ------------------------------------------------------------

  /// The words beside a pill's 24 dp glyph start 11 px (4.2 dp) after it (`366 → 377 px`).
  static const pillGlyphGap = 11 * _px;

  // --- Send sheet (spec §5.3, `sheet-send.png`) -----------------------------------------------------------------

  /// "Send as message" starts 32 px (12.2 dp) under the grip bar (1827 → 1859 px).
  static const sendTitleTop = 32 * _px;

  /// The search field's top, measured from the grip bar's foot: 124 px (1827 → 1951), i.e. 8 dp of space and the
  /// field's 8 dp touch inset under the title's 49 px box.
  static const sendFieldTop = 124 * _px;

  /// Its magnifier: a 16 dp box 32 px in from the field's left (42 → 74 px), 21 px down (1951 → 1972).
  static const sendGlyphInset = 32 * _px;
  static const sendGlyphTop = 21 * _px;

  /// The hint's box: 106 px in from the field's left (42 → 148 px), 21 px down.
  static const sendHintInset = 106 * _px;

  /// The divider under the field: 11 px (4.2 dp) below it (2035 → 2046 px).
  static const sendDividerGap = 11 * _px;

  /// The share row: 58 px (22 dp) under the divider (2049 → 2107 px).
  static const shareRowTop = 58 * _px;

  /// A tile's label: 11 px (4.2 dp) under its circle, 40 px (15.2 dp) of box, centred on the circle; then 53 px
  /// (20.2 dp) to the sheet's foot (2233 → 2244 → 2284 → 2337 px).
  static const shareLabelGap = 11 * _px;
  static const shareLabelBox = 40 * _px;
  static const shareFoot = 53 * _px;

  /// A tile's circle is 42 px (16 dp) in from the tile's left, its 24 dp glyph 32 px in from the circle's.
  static const shareCircleInset = 42 * _px;

  // The people rows (not captured: the account had no connections). ICR's call, from LinkedIn's module rows
  // (spec §4.2): a 48 dp photo at x 16, the words at x 72, 8 dp padding over and under.

  /// A connection's row.
  static const personRow = 64.0;

  /// The tick at a row's end: a 24 dp circle, LinkedIn's green when ticked.
  static const tick = 24.0;

  /// The space above the note and the Send pill, and between them.
  static const sendFormGap = 12.0;

  // --- Reactions sheet (spec §5.5, `reactors.png`) -----------------------------------------------------------------

  /// The title's box: 62 px (23.6 dp) under the control bar (255 → 317 px); the tabs follow.
  static const reactionsTitleBox = 62 * _px;

  /// "All 94" is 64 px (24.4 dp) into its tab; a reaction tab's 24 dp badge 52 px (19.8 dp) in, its count's box right
  /// after it with 8 dp of padding before the digits (badge 288-351 px, "88" inked from 374 px).
  static const allTabInset = 64 * _px;
  static const kindTabInset = 52 * _px;
  static const tabCountGap = 21 * _px;

  /// The tab strip's own rule: 3 px of #E0E0E0 at its foot, as wide as the tabs (440-442 px, x 0-944), under the
  /// selected tab's green; the sheet-wide #E8E8E8 line follows under the strip (443-445 px).
  static const tabRule = Color(0xFFE0E0E0);

  /// The list starts 21 px (8 dp) under the tabs' line (446 → 467 px); rows are 210 px with a 3 px line between.
  static const reactorsTop = 21 * _px;

  /// A row's photo: 52.2 dp, 58 px in (22.1 dp), centred on the row; its badge at x 157 px (59.8 dp), 136 px
  /// (51.8 dp) below the row's top.
  static const reactorPhotoLeft = 58 * _px;
  static const reactorBadgeLeft = 157 * _px;
  static const reactorBadgeTop = 136 * _px;

  /// The words' column: x 88 dp, 207.2 dp wide (231 → 775 px).
  static const reactorTextWidth = 544 * _px;

  /// The text action: 8 dp inside a 32 dp box, its 16 dp glyph 4.2 dp before the word (859 → 901 → 912 px), the box's
  /// right edge 16 dp from the sheet's (1038 px).
  static const reactorActionPad = 21 * _px;
  static const reactorActionGap = 11 * _px;
  static const reactorRight = 42 * _px;

  /// The separators run from the words' column to 16 dp short of the right edge (x 231-1037 px).
  static const reactorDividerRight = 42 * _px;

  // --- Comments sheet (spec §5.4, `comments-open.png`) ---------------------------------------------------------------

  /// From the control bar's foot to the first comment: 107 px (255 → 362); "Most relevant" 32 px (12.2 dp) down,
  /// its caret 11 px (4.2 dp) after the words (252 → 263 px).
  static const sortBlock = 107 * _px;
  static const sortTextTop = 32 * _px;
  static const sortCaretGap = 11 * _px;

  /// The caret sits 4 px lower than its box's middle would put it (its ink at 305-317 px beside words at 287 px).
  static const sortCaretDrop = 4 * _px;

  /// A comment: its 32 dp photo and its first line 21 px (8 dp) below the row's top (362 → 383 px), the photo's
  /// 48 dp touch box at x 4.2 dp (11 px).
  static const commentTop = 21 * _px;
  static const photoBoxLeft = 11 * _px;

  /// The first line's box is 43 px, then 5 px to the headline's (383 → 426 → 431 px): 48 px from top to top.
  static const nameToHeadline = 48 * _px;

  /// The headline's box (37 px), then 8 dp to the words (431 → 468 → 489 px): 58 px from top to top. Without a
  /// headline the words follow the name's 43 px box after the same 8 dp.
  static const headlineToBody = 58 * _px;
  static const nameToBody = 64 * _px;

  /// The words' right edge: 1048 px (399.2 dp), 12.2 dp from the sheet's.
  static const commentRight = 32 * _px;

  /// The ⋮: a 32 dp box at x 375.2 dp (985 px) from the row's top, 4.2 dp from the right edge (1069 → 1080 px).
  static const moreRight = 11 * _px;

  /// "Follow": a 56 x 32.4 dp touch box (838-985 px, 362-447 px) right of the time, its word 8 dp in (859 px).
  static const followBox = 147 * _px;
  static const followHeight = 85 * _px;
  static const followPad = 21 * _px;

  /// The time's right edge: at Follow's box (838 px), or 8 dp before the ⋮ box when there is no Follow (964 px).
  static const timeGap = 21 * _px;

  /// The Author chip: 11 px (4.2 dp) after the name's box (506 → 517 px), as tall as the name's line (43 px).
  static const chipGap = 11 * _px;
  static const chipBox = 43 * _px;

  /// The reactions row: 11 px (4.2 dp) under the words, 111 px (42.3 dp) tall (624 → 635 → 746 px). Its like
  /// button's box starts 11 px left of the words' column (127 vs 138 px), its glyph 16 px in (143 px); a count 8 dp
  /// after its glyph (196 → 217 px); the reply button's box 8 dp after the like's count (237 → 258 px).
  static const reactionGap = 11 * _px;
  static const reactionRow = 111 * _px;
  static const likeOutdent = 11 * _px;
  static const actionInset = 16 * _px;
  static const countGap = 21 * _px;
  static const actionGap = 21 * _px;

  /// A comment's like and reply glyphs: 53 px (20.2 dp).
  static const commentGlyph = 20.0;

  /// The faces at the row's right end, which ends with the words (1048 px).
  static const facesRight = 32 * _px;

  /// The replies notice: a row of 131 px (49.9 dp) or more, its words 21 px (8 dp) down at x 52.2 dp (137 px),
  /// wrapping before 1021 px ("relevant" goes to the second line; the box measured 137-1016 px): 16 dp from the right.
  static const noticeRow = 131 * _px;
  static const noticeTop = 21 * _px;
  static const noticeLeft = 137 * _px;
  static const noticeRight = 16.0;

  /// The thread line (fitted on comments-open.png, `work/sheets/curvefit.py`): 2 dp wide with round caps, its centre
  /// at x 73.5 px (27.97 dp, the spec's 27-29 dp), from 126 px (48 dp, the foot of the photo's touch box) below the
  /// comment's top (the cap reaches 2.5 px higher) down to each answer's anchor, 63 px (24 dp) below the answer's top
  /// (its photo's centre, or the notice's), where it turns right on a quarter circle of 31.75 px (12.1 dp; the fit's
  /// error is 0.1 px over 43 points, where the spec's "~8 dp" was read by eye) into a stub whose centre ends at
  /// 115.5 px (44 dp, about the parent photo's right edge; the cap's ink ends at 118 px).
  static const threadX = 73.5 * _px;
  static const threadStart = 126 * _px;
  static const threadAnchor = 63 * _px;
  static const threadRadius = 31.75 * _px;
  static const threadEnd = 115.5 * _px;

  /// The box at the foot (a 152 px bar): its photo 36 px down, the pill 25 px down and 11 px above the bar's foot,
  /// from x 52.2 dp to 399.2 dp (137-1048 px), the hint 56 px into the pill (2185 → 2221 / 2210 / 2326, 193 px).
  static const barPhotoTop = 36 * _px;
  static const boxTop = 25 * _px;
  static const boxFoot = 11 * _px;
  static const boxLeft = 137 * _px;
  static const boxRight = 32 * _px;
  static const boxHintInset = 56 * _px;

  /// The highlight on a comment a link or a notification named (ICR's: LinkedIn's was not captured).
  static const focusFill = Color(0xFFEDF3F8);

  /// A comment's picture: at most this tall, 8 dp corners (the website's 240 px).
  static const pictureMaxHeight = 240.0;
  static const pictureRadius = 8.0;

  /// The words of a comment open "… more" past this many lines (the website's `CLAMP_LINES`).
  static const commentLines = 5;

  /// LinkedIn's selection green for a picked person or a chosen option.
  static const picked = LiLook.green;
}
