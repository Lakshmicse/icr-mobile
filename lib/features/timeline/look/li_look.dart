import 'package:flutter/painting.dart';

/// LinkedIn's Android look for the Home timeline, measured from LinkedIn 4.1.1276 on a 1080 x 2400 phone at 420 dpi
/// (`docs/timeline/linkedin_android_spec.md`, "the spec" below; the section of every value is named on it). Every
/// colour, length and text style the timeline's screens draw comes from here, never from `AppText` or `HomeLook`
/// (HOME_TIMELINE.md §1.2): the owner asked for LinkedIn's Home, pixel for pixel (1 Dec 2026).
///
/// Lengths are LinkedIn's dp. Where the capture shows that Android rounded a length to whole pixels at 420 dpi
/// (2.625 px per dp) — a 1 dp line is 3 px, the 4 dp feed gap 11 px, the 44 dp bar 116 px — the kit keeps the
/// rounded length, written as px × [refPx], so a golden at the reference density ([refDpr]) lines up with the capture
/// pixel for pixel; on any other phone such a length is within 0.2 dp of the nominal one.
abstract final class LiLook {
  /// The reference phone's density: LinkedIn's captures and the timeline goldens are 1080 x 2400 px at 2.625 px per
  /// dp (411.43 x 914.29 dp, `test/helpers/li_phone.dart`). Spec §0.
  static const refDpr = 2.625;

  /// One pixel of the reference phone, in dp.
  static const refPx = 1 / refDpr;

  // --- Colours (spec §8) -------------------------------------------------------------------------------------------

  /// Status bar, top bar, cards, sheets, the search pill's fill.
  static const white = Color(0xFFFFFFFF);

  /// The feed's background, seen as the 4 dp gaps between cards and modules (spec §2).
  static const canvas = Color(0xFFE9E3DC);

  /// Every 1 dp divider (module rows, footers, the hide panel, sheets), the comment thread line, the comment box's
  /// border, the Author chip's fill, the Reactions tabs' rule, the composer's disabled Post pill and round buttons.
  static const divider = Color(0xFFE8E8E8);

  /// The search pill's border (30 % black). Spec §1.2.
  static const pillBorder = Color(0xFFB2B2B2);

  /// Primary text, 90 % black: names, the words of a post, titles, module descriptions, the hide panel, the sheets'
  /// handles, comment counts.
  static const text = Color(0xFF1A1A1A);

  /// The bottom bar's selected icon, label and indicator, and the View-based sheets' grip (spec §1.3, §5). ICR keeps
  /// its own bottom bar; the grip uses it.
  static const navInk = Color(0xFF191919);

  /// Icons (the action bar, ⋮, X, the audience globe, the search glyph, menu icons), action counts, the post menu's
  /// words, the module footers, the Reactions tab counts and the share tiles' labels: 75 % black.
  static const icon = Color(0xFF404040);

  /// Secondary text, 60 % black: headlines, the degree, times, "more", reason lines, placeholders, the top bar's
  /// create and messaging glyphs and its search hint.
  static const secondary = Color(0xFF666666);

  /// The bottom bar's unselected icons (45 % black), for reference (spec §1.3).
  static const navIcon = Color(0xFF8C8C8C);

  /// The composer's disabled "Post" (spec §6.2).
  static const disabledText = Color(0xFFA3A3A3);

  /// The Send sheet's search field (5 % black), with its hint and glyph: 60 % and 75 % black over that grey
  /// (spec §5.3).
  static const fieldFill = Color(0xFFF2F2F2);
  static const fieldHint = Color(0xFF616161);
  static const fieldIcon = Color(0xFF3D3D3D);

  /// The Send sheet's share-tile circles (spec §5.3).
  static const tile = Color(0xFFF4F2EE);

  /// LinkedIn's blue: links, mentions and hashtags, the CTA line, Follow / Connect text and their 1 dp pill borders,
  /// Undo, the Repost buttons, a comment's Follow. ICR's own blue (0xFF1D63A3) is not used on the timeline
  /// (HOME_TIMELINE.md §1.2).
  static const blue = Color(0xFF0A66C2);

  /// The Reactions sheet's selected tab, its words and its 2 dp underline (spec §5.5).
  static const green = Color(0xFF01754F);

  /// The "Author" chip's words: 75 % black over the chip's [divider] fill (spec §5.4).
  static const chipText = Color(0xFF3A3A3A);

  /// LinkedIn's Premium "in" badge (spec §3.1). ICR has no premium badge on a person; kept so the table is whole.
  static const premium = Color(0xFFC37D16);

  /// Behind every sheet: black at 60 % (spec §5).
  static const scrim = Color(0x99000000);

  /// The photo viewer (spec §6.1): black, the dark ramp at its foot, the back arrow, the author's name.
  static const viewer = Color(0xFF000000);
  static const viewerRampTop = Color(0xFF0F1214);
  static const viewerRampBottom = Color(0xFF1A1E22);
  static const viewerBack = Color(0xFFC1C2C2);
  static const viewerName = Color(0xFFE7E7E8);

  /// LinkedIn's photo-less member: a warm grey disc with a blue-grey silhouette (spec §1.2, §8). ICR draws a
  /// person's initials instead (`FeedAvatar`); these are for a place that needs LinkedIn's own ghost.
  static const ghostDisc = Color(0xFFE6E3DD);
  static const ghostHead = Color(0xFF778FA5);
  static const ghostBody = Color(0xFF9DB3C7);

  // LinkedIn's own reaction faces (#378FE9, #DE704A, #F5BB5C, …, spec §3.5 and §8) are deliberately absent: the
  // timeline draws the website's six (`reaction_art.dart`, HOME_TIMELINE.md §1.9).

  // --- Status bar (spec §1.1) ----------------------------------------------------------------------------------------

  /// The status bar's height on the reference phone.
  static const statusBar = 24.0;

  /// The shadow under the status bar while the top bar is hidden: 16 px (6.1 dp) of black fading out, sampled over
  /// white as #E7E7E7, #EAEAEA, … #FEFEFE (spec §1.1). [statusShadowAlphas] are those samples as black's alpha, one
  /// per pixel row from the top.
  static const statusShadow = 16 * refPx;
  static const statusShadowAlphas = [24, 21, 16, 12, 10, 9, 7, 6, 5, 4, 3, 3, 2, 1, 1, 1];

  // --- Top bar (spec §1.2; HOME_TIMELINE.md §1.4) ----------------------------------------------------------------

  /// The bar: 44 dp, which Android draws as 116 px. White, with no divider and no shadow.
  static const topBar = 116 * refPx;

  /// The "me" button at the bar's left (60.2 dp, 158 px) and the photo centred in it: 60 px (22.9 dp) visible.
  static const meButton = 158 * refPx;
  static const meAvatar = 60 * refPx;

  /// Each icon button at the bar's right (44.2 dp, 116 px square), and the 24 dp glyph box in it. Android centres the
  /// 63 px box at a whole pixel, 27 px from the button's left and top ([barGlyphInset]), half a pixel right of and below
  /// the exact centre; the glyphs were measured there (the create glyph's 8 dp arms are then exactly 21 px).
  static const barButton = 116 * refPx;
  static const barGlyph = 24.0;
  static const barGlyphInset = 27 * refPx;

  /// The space after the last button (8 dp, 21 px) and between the search pill and the first button (10 px).
  static const barEndMargin = 8.0;
  static const pillGap = 10 * refPx;

  /// The search pill: 32 dp tall, fully rounded, a [hairline] #B2B2B2 border, centred in the bar.
  static const pillHeight = 32.0;
  static const pillRadius = 16.0;

  /// The magnifier's 16 dp box, 31 px (11.8 dp) in from the pill's outer left edge; the hint 8 dp after the box.
  static const pillGlyph = 16.0;
  static const pillGlyphInset = 31 * refPx;
  static const pillHintGap = 8.0;

  /// Where to ask for the hint's baseline, below the pill's top edge: 57.5 px (21.9 dp). Android centres the 16 sp
  /// TextView, 21.1 dp tall with Roboto's font padding, at whole pixels, which puts its baseline 58 px down (home-00:
  /// 0.6 dp lower than a centred Flutter line's). Flutter then draws a line's glyphs at its ascent rounded to a whole
  /// dp (SkParagraph: 14.84 dp becomes 15 for Roboto at 16 sp) and snaps them to a pixel, so asking for half a pixel
  /// less lands the ink on Android's baseline, on the phone and in the goldens alike.
  static const pillHintBaseline = 57.5 * refPx;

  // --- Feed (spec §2) ------------------------------------------------------------------------------------------------

  /// Between the bar and the first card, between modules, between posts: 4 dp, 11 px.
  static const gap = 11 * refPx;

  /// LinkedIn's 1 dp line, as Android draws it: 3 whole pixels (a 1 dp line would be 2.6 px with a soft third row).
  static const hairline = 3 * refPx;

  /// The side padding of a card's text, and how far a divider between a module's rows is inset from each side.
  static const side = 12.0;
  static const dividerInset = 12.0;

  // --- Post card (spec §3) -----------------------------------------------------------------------------------------

  /// The author's photo: a 48 dp circle 12 dp from the card's top and left.
  static const avatar = 48.0;
  static const cardTop = 12.0;

  /// The name, headline and time column starts 8 dp after the photo (x 68.2 dp) and ends 8.7 dp before the ⋮ box.
  static const avatarGap = 8.0;

  /// The header's line boxes on Android: the name row (16 sp natural line), the headline and CTA rows (12 sp), the
  /// time row. Flutter draws the first two 19 and 14 dp tall (see [LiType]); place by these, never clip to them.
  static const nameRow = 18.75;
  static const smallRow = 14.06;
  static const timeRow = 16.0;

  /// The space under the header column (above the body block).
  static const headerBottom = 4.2;

  /// The ⋮ and X: 32 dp boxes holding 16 dp glyphs, their tops 3.8 dp above the photo's; the X 4.2 dp from the right
  /// edge and the ⋮ 3.8 dp before it (spec §3.1).
  static const cornerButton = 32.0;
  static const cornerGlyph = 16.0;
  static const cornerRaise = 3.8;
  static const cornerRight = 4.2;
  static const cornerGap = 3.8;

  /// The audience glyph after the time (16 dp box, #404040) and the gap around the " • ".
  static const audienceGlyph = 16.0;

  /// The words: 4 dp above, then 8 dp below when a picture follows or 4 dp when the action bar does (spec §3.3).
  static const bodyTop = 4.0;
  static const bodyBottomMedia = 8.0;
  static const bodyBottomBar = 4.0;

  /// At most three rows of words before "… more" (a blank row counts).
  static const bodyRows = 3;

  /// A single photo: full bleed, its height from its aspect, a portrait one clamped at 4:5 (fitted with white side
  /// bars, not cropped), a landscape one no wider than 1.91:1 (spec §3.4). Several photos sit 2 dp apart.
  static const photoMinAspect = 4 / 5;
  static const photoMaxAspect = 1.91;
  static const photoGap = 2.0;

  // --- Action bar (spec §3.5) --------------------------------------------------------------------------------------

  /// The bar under a post: 44 dp (116 px), 12 dp in from each side, items 2 dp apart.
  static const actionBar = 116 * refPx;
  static const actionSide = 12.0;
  static const actionGap = 2.0;

  /// One item: [8][20 dp glyph][4][count][8]; without a count it is 40.4 dp.
  static const actionPad = 8.0;
  static const actionGlyph = 20.0;
  static const actionCountGap = 4.0;

  /// The reaction faces at the bar's right: 16 dp faces (a 14.5 dp disc inside a 0.75 dp white ring), 12 dp apart
  /// (they overlap by 4 dp), later faces drawn over earlier ones, at most three, 12 dp from the right edge.
  static const face = 16.0;
  static const faceStep = 12.0;
  static const faceRing = 0.75;
  static const facesMax = 3;
  static const facesRight = 12.0;

  /// Own posts: "N impressions" on a 32 dp row under the bar, 12 dp in (HOME_TIMELINE.md §1.8).
  static const impressionsRow = 32.0;

  // --- The line above a post (HOME_TIMELINE.md §1.8: not captured on Android, ICR's call) -------------------------

  /// A 40 dp row, 12 dp in, the actor's 24 dp photo then 8 dp, a [hairline] divider inset 12 dp under it.
  static const contextRow = 40.0;
  static const contextPhoto = 24.0;

  // --- Panels in place of a card (spec §3.6) --------------------------------------------------------------------

  /// The first row (12.2 dp padding over and under a 16.4 dp line), then rows of 48.4 dp with a 24 dp icon at 12.2 dp
  /// and the words at 48.4 dp.
  static const panelPad = 32 * refPx;
  static const panelRow = 127 * refPx;
  static const panelIcon = 24.0;
  static const panelText = 127 * refPx;

  // --- Modules between posts (spec §4) ----------------------------------------------------------------------------

  /// The title row: 44.6 dp, the title 16 dp below the module's top at x 12.2 dp.
  static const moduleTitleRow = 117 * refPx;
  static const moduleTitleTop = 16.0;

  /// A row: 8 dp padding over and under, a 48 dp picture at x 16, the words at x 72 (8 dp after the picture), 12 dp
  /// between the words and the button; a 16 dp right margin; dividers inset [dividerInset].
  static const moduleRowPad = 8.0;
  static const modulePicture = 48.0;
  static const moduleLeft = 16.0;
  static const moduleText = 72.0;
  static const moduleRight = 16.0;
  static const moduleTextGap = 12.0;

  /// A group's square logo is rounded by 4 dp (HOME_TIMELINE.md §1.7).
  static const logoRadius = 4.0;

  /// The reason row under a suggestion: 4 dp below the words, a 16 dp glyph then 4.2 dp, or the words alone.
  static const reasonGap = 4.0;
  static const reasonGlyph = 16.0;
  static const reasonGlyphGap = 4.2;

  /// The outlined Follow / Connect / Join pill: 32 dp tall, fully rounded, a 1 dp #0A66C2 border, ~12 dp inside.
  static const pillButton = 32.0;
  static const pillButtonPad = 12.0;

  /// The footer under a module: a full-width divider, then a 48 dp row with "Show all" and a 16 dp arrow 7.2 dp after.
  static const moduleFooter = 48.0;
  static const footerArrow = 16.0;
  static const footerArrowGap = 7.2;

  // --- Sheets (spec §5) --------------------------------------------------------------------------------------------

  /// The three shells: the post menu (28 dp corners, the handle 12.2 dp down), Repost and Send (16 dp corners, the
  /// handle 9.9 dp down, ending above the gesture area), Comments and Reactions (8 dp corners, the sheet's top at
  /// 73.1 dp). Each opens with a 24 dp bar holding a 48 x 4 dp handle.
  static const menuSheetRadius = 28.0;
  static const actionSheetRadius = 16.0;
  static const listSheetRadius = 8.0;
  static const sheetHandleBar = 24.0;
  static const handleWidth = 48.0;
  static const handleHeight = 4.0;
  static const menuHandleTop = 32 * refPx;
  static const actionHandleTop = 26 * refPx;
  static const listSheetTop = 192 * refPx;

  /// A post-menu row: 48.4 dp, a 24 dp icon at x 16, the words at x 48.
  static const menuRow = 127 * refPx;
  static const menuIcon = 24.0;
  static const menuIconLeft = 16.0;
  static const menuText = 48.0;

  /// The Repost sheet's two buttons: 16 dp in, 48.4 dp tall, 8 dp apart, a 24 dp glyph 4.2 dp before the words;
  /// 16 dp padding above and below.
  static const sheetButton = 127 * refPx;
  static const sheetButtonGap = 8.0;
  static const sheetPad = 16.0;

  /// The Send sheet: the search field 32 dp tall with 4 dp corners, its glyph at 12.2 dp in; share tiles 80 dp wide,
  /// 8 dp apart, a 48 dp circle with a 24 dp glyph, the label 4.2 dp under it.
  static const fieldHeight = 32.0;
  static const fieldRadius = 4.0;
  static const shareTileWidth = 80.0;
  static const shareTileGap = 8.0;
  static const shareCircle = 48.0;

  /// The Comments sheet (spec §5.4): the sort row, a comment's 32 dp photo at 12.2 dp and its words at 52.6 dp,
  /// replies 40 dp further in, the 2 dp thread line turning into a reply with a 12.1 dp radius (measured on the
  /// comments captures by the sheets' builder; the spec's first reading said 8), the Author chip, the box at the foot.
  static const sortRow = 116 * refPx;
  static const commentPhoto = 32.0;
  static const commentPhotoLeft = 32 * refPx;
  static const commentText = 138 * refPx;
  static const replyIndent = 40.0;
  static const threadLine = 2.0;
  static const threadRadius = 12.1;
  static const chipHeight = 43 * refPx;
  static const chipPad = 8.0;
  static const chipRadius = 4.0;
  static const commentBar = 152 * refPx;
  static const commentBox = 116 * refPx;

  /// The Reactions sheet (spec §5.5): 48 dp tabs 89.9 dp wide with a 2 dp underline, 80 dp rows, a 52.2 dp photo
  /// with a 20 dp reaction badge on its corner, the words at 88 dp.
  static const tabRow = 48.0;
  static const tabWidth = 236 * refPx;
  static const tabUnderline = 5 * refPx;
  static const reactorRow = 80.0;
  static const reactorPhoto = 137 * refPx;
  static const reactorBadge = 20.0;
  static const reactorText = 88.0;

  // --- Composer (spec §6.2) ----------------------------------------------------------------------------------------

  /// The post box's 40 dp photo, its 32 dp round buttons and its 57.9 x 32 dp "Post" pill.
  static const composerPhoto = 40.0;
  static const roundButton = 32.0;
  static const postPillWidth = 152 * refPx;
}

/// Lays paragraph text out as LinkedIn's Android does: a 1.25 em pitch between lines, with neither the first line's
/// ascent nor the last line's descent padded (spec §3.3: the first baseline sits Roboto's ascent below the block's
/// top, the last descent ends it). Give it to every multi-line [Text] whose style is one of [LiType]'s paragraph roles.
const liParagraph = TextHeightBehavior(applyHeightToFirstAscent: false, applyHeightToLastDescent: false);

/// LinkedIn's Android type (spec §7): Roboto at 400, 600 and 700 only (LinkedIn uses no 500).
///
/// A single-line role is laid out on Roboto's own line box as Android draws it (its hhea metrics, 1900 + 500 units of
/// 2048 = 1.1719 em: 12 sp -> 14.06 dp, 14 -> 16.41, 16 -> 18.75, 20 -> 23.44). The box is written out
/// ([robotoLine]) rather than left to a null `height`, which gives the same box on a phone but not on a desktop test
/// host: there Roboto is measured on its Windows metrics (2146 + 555 = 1.3188 em, a 21.1 dp line at 16 sp), and
/// goldens and layout tests would disagree with the phone. With the default proportional leading the two agree to
/// 0.06 dp. A paragraph role sets `height: 1.25` and is drawn with [liParagraph]; its first ascent is the font's own,
/// so on the desktop test host the first line of a paragraph still sits lower than on a phone (1.7 dp at 14 sp).
///
/// Flutter rounds the height of every line it lays out to a whole dp (SkParagraph), where Android rounds to whole
/// pixels: a 16 sp line is 19 dp tall (Android 18.75), a 12 sp line 14 dp (14.06), and a 14 sp paragraph steps 18 dp a
/// line where LinkedIn's steps 17.5 (46 px). No style can avoid it; size boxes from the drawn text rather than from
/// LinkedIn's line heights, or a 19 dp line is clipped in an 18.75 dp box.
///
/// Every role is `inherit: false`, so nothing of the ambient `DefaultTextStyle` can leak in (Material 3's bodyMedium
/// would lend its 1.43 line height and 0.25 tracking to a null `height` or `letterSpacing`). One consequence: Flutter
/// cannot animate between an inheriting and a non-inheriting style, so a Material widget that lerps two styles (a
/// `TabBar`'s `labelStyle` and `unselectedLabelStyle`) must be given both from here.
///
/// The 14 sp roles are tracked in a little ([tracking14SemiBold], [tracking14]): the bundled Roboto set the same words
/// wider than LinkedIn's on the same phone at that size, and only at that size (device check, 1 Dec 2026).
abstract final class LiType {
  /// Roboto's line box on Android, in em: its hhea ascent and descent (1900 + 500 units of 2048).
  static const robotoLine = (1900 + 500) / 2048;

  /// The tracking of the 14 sp roles at 600, in dp. On the reference phone the same 14 sp 600 words came out about
  /// 2.5 % wider than LinkedIn's ("Not interested" 230 px against 223, "Report post" 189 against 184, "Share via" 148
  /// against 145), which this takes back. 12, 16 and 20 sp matched LinkedIn's within 1 % and are left alone.
  static const tracking14SemiBold = -0.17;

  /// The tracking of the other 14 sp roles: 400 came out 1.3 % wider ("Most relevant" 218 px against 215, "Add a
  /// comment..." 285 against 282). A 700 run (a link, a bold word) sits inside a 400 paragraph and keeps its spacing.
  static const tracking14 = -0.08;

  // Top bar (spec §1.2).

  /// "Search" in the top bar's pill: 16 sp, 400, #666666.
  static final searchHint = _line('searchHint', 16, _regular, LiLook.secondary);

  // Modules (spec §4).

  /// A module's title ("People you may know"): 14 sp, 600, #1A1A1A.
  static final moduleTitle = _line('moduleTitle', 14, _semiBold, LiLook.text);

  /// A module row's name: 16 sp, 600, #1A1A1A, one line.
  static final moduleName = _line('moduleName', 16, _semiBold, LiLook.text);

  /// A module row's description, and a suggested person's headline (two lines at most): 14 sp, 400, #1A1A1A.
  static final moduleDescription = _paragraph('moduleDescription', 14, _regular, LiLook.text);

  /// A module row's reason ("Based on your profile"): 12 sp, 400, #666666.
  static final moduleReason = _line('moduleReason', 12, _regular, LiLook.secondary);

  /// The "Show more" footer: 16 sp, 600, #404040 (LinkedIn's follow suggestions; ICR's modules say "Show all").
  static final showMore = _line('showMore', 16, _semiBold, LiLook.icon);

  /// The "Show all" footer: 14 sp, 600, #404040.
  static final showAll = _line('showAll', 14, _semiBold, LiLook.icon);

  /// The words of an outlined Follow / Connect / Join pill: 14 sp, 600, #0A66C2.
  static final pill = _line('pill', 14, _semiBold, LiLook.blue);

  // The post header (spec §3.1).

  /// The author's name: 16 sp, 600, #1A1A1A, one line.
  static final authorName = _line('authorName', 16, _semiBold, LiLook.text);

  /// " • 1st" after the name: 12 sp, 400, #666666, centred on the name row (not on its baseline).
  static final degree = _line('degree', 12, _regular, LiLook.secondary);

  /// The author's headline: 12 sp, 400, #666666, one line with "…".
  static final headline = _line('headline', 12, _regular, LiLook.secondary);

  /// A link line under the headline ("Visit my website"): 12 sp, 600, #0A66C2.
  static final cta = _line('cta', 12, _semiBold, LiLook.blue);

  /// "3d • " before the audience glyph: 12 sp, 400, #666666.
  static final time = _line('time', 12, _regular, LiLook.secondary);

  // The line above a post (HOME_TIMELINE.md §1.8: 12 sp, the name 600 #1A1A1A, the rest 400 #666666).

  /// The actor's name in "Priya Nambiar likes this".
  static final contextName = _line('contextName', 12, _semiBold, LiLook.text);

  /// The rest of the line ("likes this", "Suggested").
  static final contextText = _line('contextText', 12, _regular, LiLook.secondary);

  // The words of a post (spec §3.3), all on the 17.5 dp pitch so a run in any of them keeps the paragraph's lines.

  /// The commentary: 14 sp, 400, #1A1A1A, 1.25 pitch (draw with [liParagraph]).
  static final body = _paragraph('body', 14, _regular, LiLook.text);

  /// The title a discussion, question or announcement opens with (HOME_TIMELINE.md §1.8): 14 sp, 600, #1A1A1A.
  static final bodyTitle = _paragraph('bodyTitle', 14, _semiBold, LiLook.text);

  /// "more" after "…" + U+00A0: 14 sp, 400, #666666 (the "…" keeps [body]'s colour).
  static final bodyMore = _paragraph('bodyMore', 14, _regular, LiLook.secondary);

  /// Links, mentions, hashtags and web addresses in the words: 14 sp, 700, #0A66C2, no underline.
  static final bodyLink = _paragraph('bodyLink', 14, _bold, LiLook.blue);

  /// Bold runs in the words: 14 sp, 700, #1A1A1A.
  static final bodyBold = _paragraph('bodyBold', 14, _bold, LiLook.text);

  // The action bar (spec §3.5).

  /// A count beside a glyph ("1,606"): 14 sp, 600, #404040; a reacted Like's count takes the reaction's ink.
  static final actionCount = _line('actionCount', 14, _semiBold, LiLook.icon);

  /// "N impressions" under an own post's bar: 12 sp, 400, #666666.
  static final impressions = _line('impressions', 12, _regular, LiLook.secondary);

  // The bottom bar (spec §1.3), for reference: ICR keeps its own.

  /// A tab's label: 10 sp, 400, #666666; selected #191919.
  static final navLabel = _line('navLabel', 10, _regular, LiLook.secondary);
  static final navLabelSelected = _line('navLabelSelected', 10, _regular, LiLook.navInk);

  // Panels and the post menu (spec §3.6, §5.1).

  /// A row of the post's ⋮ sheet: 14 sp, 600, #404040.
  static final menuRow = _line('menuRow', 14, _semiBold, LiLook.icon);

  /// The hide panel's sentence and its rows: 14 sp, 600, #1A1A1A.
  static final panel = _line('panel', 14, _semiBold, LiLook.text);

  /// "Undo": 14 sp, 600, #0A66C2.
  static final undo = _line('undo', 14, _semiBold, LiLook.blue);

  // The Repost and Send sheets (spec §5.2, §5.3).

  /// "Repost with thoughts" (outlined) and "Repost instantly" (filled): 16 sp, 600, #0A66C2 / #FFFFFF.
  static final repostOutlined = _line('repostOutlined', 16, _semiBold, LiLook.blue);
  static final repostFilled = _line('repostFilled', 16, _semiBold, LiLook.white);

  /// "Send as message": 16 sp, 600, #1A1A1A.
  static final sendTitle = _line('sendTitle', 16, _semiBold, LiLook.text);

  /// The Send sheet's "Search": 14 sp, 400, 60 % black over the grey field (#616161).
  static final fieldHint = _line('fieldHint', 14, _regular, LiLook.fieldHint);

  /// What is typed into that field (not captured: the hint's size in the primary ink).
  static final fieldInput = _line('fieldInput', 14, _regular, LiLook.text);

  /// A share tile's label ("Copy link"): 12 sp, 400, #404040, centred.
  static final shareTile = _line('shareTile', 12, _regular, LiLook.icon);

  // The Comments sheet (spec §5.4).

  /// "Most relevant ▾": 14 sp, 400, #1A1A1A.
  static final commentsSort = _line('commentsSort', 14, _regular, LiLook.text);

  /// A commenter's name: 14 sp, 600, #1A1A1A.
  static final commentName = _line('commentName', 14, _semiBold, LiLook.text);

  /// A comment's " • 3rd+" and its time: 12 sp, 400, #666666.
  static final commentMeta = _line('commentMeta', 12, _regular, LiLook.secondary);

  /// A commenter's headline: 12 sp, 400, #666666, one line.
  static final commentHeadline = _line('commentHeadline', 12, _regular, LiLook.secondary);

  /// "Follow" on a comment: 14 sp, 600, #0A66C2.
  static final commentFollow = _line('commentFollow', 14, _semiBold, LiLook.blue);

  /// A comment's words: 14 sp, 400, #1A1A1A, 1.25 pitch; an "@mention" in it is [bodyLink].
  static final commentBody = _paragraph('commentBody', 14, _regular, LiLook.text);

  /// A comment's like and reply counts: 14 sp, 400, #1A1A1A.
  static final commentCount = _line('commentCount', 14, _regular, LiLook.text);

  /// "Some replies may not be displayed in the Most relevant view…": 14 sp, 400, #666666, its two bold runs 700.
  static final repliesNotice = _paragraph('repliesNotice', 14, _regular, LiLook.secondary);
  static final repliesNoticeBold = _paragraph('repliesNoticeBold', 14, _bold, LiLook.secondary);

  /// "Author" on the post author's own comment: 14 sp, 400, 75 % black over the #E8E8E8 chip.
  static final authorChip = _line('authorChip', 14, _regular, LiLook.chipText);

  /// "Add a comment...": 14 sp, 400, #666666.
  static final commentHint = _line('commentHint', 14, _regular, LiLook.secondary);

  /// What is typed into the comment box (not captured: the comment's own size and ink).
  static final commentInput = _paragraph('commentInput', 14, _regular, LiLook.text);

  // The Reactions sheet (spec §5.5).

  /// "Reactions": 20 sp, 600, #1A1A1A.
  static final reactionsTitle = _line('reactionsTitle', 20, _semiBold, LiLook.text);

  /// A tab's "All 94" or count: 16 sp, 600, #404040; the selected tab #01754F.
  static final reactionsTab = _line('reactionsTab', 16, _semiBold, LiLook.icon);
  static final reactionsTabSelected = _line('reactionsTabSelected', 16, _semiBold, LiLook.green);

  /// A reactor's name: 16 sp, 600, #1A1A1A.
  static final reactionsName = _line('reactionsName', 16, _semiBold, LiLook.text);

  /// A reactor's headline: 12 sp, 400, #1A1A1A (dark, not grey), two lines at most on a 15 dp pitch.
  static final reactionsHeadline = _paragraph('reactionsHeadline', 12, _regular, LiLook.text);

  /// A reactor's text action ("+ Follow", "Connect"): 14 sp, 600, #0A66C2.
  static final reactionsAction = _line('reactionsAction', 14, _semiBold, LiLook.blue);

  // The composer (spec §6.2).

  /// "Share your thoughts ...": 18 sp, 400, #666666.
  static final composerHint = _line('composerHint', 18, _regular, LiLook.secondary);

  /// What is typed into the post box (not captured: the placeholder's size in the primary ink).
  static final composerInput = _paragraph('composerInput', 18, _regular, LiLook.text);

  /// "Anyone ▾" beside the photo: 14 sp, 600, #1A1A1A.
  static final composerAudience = _line('composerAudience', 14, _semiBold, LiLook.text);

  /// The line under it (LinkedIn's "Add collaborators"; ICR's comment choice): 12 sp, 400, #666666.
  static final composerSubline = _line('composerSubline', 12, _regular, LiLook.secondary);

  /// "Post": 14 sp, 600, white on #0A66C2 once there is something to post, #A3A3A3 on #E8E8E8 before.
  static final postButton = _line('postButton', 14, _semiBold, LiLook.white);
  static final postButtonDisabled = _line('postButtonDisabled', 14, _semiBold, LiLook.disabledText);

  static const _regular = FontWeight.w400;
  static const _semiBold = FontWeight.w600;
  static const _bold = FontWeight.w700;

  /// The bundled Roboto is four static cuts (400, 500, 600, 700), so a `fontWeight` picks a real face.
  static TextStyle _line(String role, double size, FontWeight weight, Color color) => TextStyle(
    inherit: false,
    debugLabel: 'LiType.$role',
    fontFamily: 'Roboto',
    fontSize: size,
    fontWeight: weight,
    color: color,
    height: robotoLine,
    letterSpacing: _tracking(size, weight),
    textBaseline: TextBaseline.alphabetic,
  );

  /// [tracking14SemiBold] and [tracking14] at 14 sp, none at any other size.
  static double _tracking(double size, FontWeight weight) {
    if (size != 14) return 0;
    return weight == _semiBold ? tracking14SemiBold : tracking14;
  }

  static TextStyle _paragraph(String role, double size, FontWeight weight, Color color) =>
      _line(role, size, weight, color).copyWith(height: 1.25);
}
