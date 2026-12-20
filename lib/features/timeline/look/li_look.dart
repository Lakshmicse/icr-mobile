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

  // === Groups (docs/groups/GROUPS.md §6.1) ===========================================================================
  //
  // LinkedIn's group screens, measured as an outsider (`docs/groups/linkedin_groups_spec.md`, "LI-OUT") and as a
  // member (`linkedin_groups_member_spec.md`, "LI-MEM") on the same reference phone. They are LinkedIn's older
  // view-based screens: a fixed 56 dp toolbar with a shadow, warm grounds, 500-weight words. Lengths Android rounded
  // to whole pixels are kept as px × [refPx], as above.

  // --- Group colours (GROUPS.md §6.1) -------------------------------------------------------------------------------

  /// The group page's ground between blocks (8 dp) and between posts (7.6 dp), and the default logo's tile.
  static const groupGap = Color(0xFFE9E5DF);

  /// The window behind lists: About, Manage and the analytics pages' ground, under the last row of a list, the setup
  /// tips' discs, a request's note box, the pencil circle's faint edge.
  static const window = Color(0xFFF4F2EE);

  /// The 1 dp line under the Groups page's tabs (warm, where every other divider is [divider]).
  static const tabDivider = Color(0xFFDFDEDA);

  /// The create form's callout and the group search's highlighted "Search posts in this group" row.
  static const callout = Color(0xFFF9FAFB);

  /// Titles, headings, names, the words of fields and toasts on the group screens (90 % black, as [navInk]).
  static const title = Color(0xFF191919);

  /// Names and lines on people, admin, suggested-group and My groups rows: LinkedIn draws them pure black.
  static const black = Color(0xFF000000);

  /// The "Owner" / "Manager" chip's word, over the chip's [divider] fill.
  static const chipInk = Color(0xFF171717);

  /// The admin star and "Admin", the Activity and highlight glyphs, the create form's callout.
  static const slate = Color(0xFF56687A);

  /// "Search in `<group name>`" under "Search posts in this group" (75 % black over [callout]).
  static const searchSub = Color(0xFF3E3F3F);

  /// A greyed Comment or Repost in the group card's bar: #404040 at 30 %.
  static const disabledAction = Color(0xFFC6C6C6);

  /// A disabled "Create" / "Save" and a disabled radio's ring and dot (30 % black).
  static const disabledLabel = Color(0xFFB3B3B3);

  /// "Invite" on the invite page while nobody is ticked.
  static const inviteOff = Color(0xFF8D8D8D);

  /// The toast's 1 dp edge.
  static const toastEdge = Color(0xFFEBEBEB);

  /// The picture editor's stage.
  static const editorStage = Color(0xFF212121);

  /// A form's problem (LinkedIn's red; not captured: checked on the device).
  static const error = Color(0xFFCC1016);

  /// The toolbar's shadow as the capture shows it over white: one grey per pixel row from the toolbar's foot, 17 px
  /// (6.5 dp) of black 10 % fading to 0.4 % (LI-OUT §2.2). [toolbarShadowAlphas] are the same rows as black's alpha,
  /// which is how [toolbarShadow] is drawn over whatever lies under the bar (a cover darkens the same way).
  static const toolbarShadow = [
    Color(0xFFE5E5E5),
    Color(0xFFE8E8E8),
    Color(0xFFEDEDED),
    Color(0xFFF1F1F1),
    Color(0xFFF3F3F3),
    Color(0xFFF5F5F5),
    Color(0xFFF6F6F6),
    Color(0xFFF8F8F8),
    Color(0xFFF9F9F9),
    Color(0xFFFAFAFA),
    Color(0xFFFBFBFB),
    Color(0xFFFCFCFC),
    Color(0xFFFCFCFC),
    Color(0xFFFDFDFD),
    Color(0xFFFEFEFE),
    Color(0xFFFEFEFE),
    Color(0xFFFEFEFE),
  ];
  static const toolbarShadowAlphas = [26, 23, 18, 14, 12, 10, 9, 7, 6, 5, 4, 3, 3, 2, 1, 1, 1];

  /// The default cover (GROUPS.md decision 45, the website's `groupVisuals.tsx`): two lavender halves and two discs.
  static const coverLeft = Color(0xFFD9CBE7);
  static const coverRight = Color(0xFFE6DCEF);
  static const coverDisc = Color(0xFFBBA8D3);

  /// The default logo's groups mark, on a [groupGap] tile.
  static const logoMark = Color(0xFF8C8C8C);

  /// The analytics chart's lines (the website's colours, WEB §16.7).
  static const chartNewMembers = Color(0xFF378FE9);
  static const chartActiveMembers = Color(0xFF7A8B19);
  static const chartPosts = Color(0xFF5F9B41);
  static const chartPostViews = Color(0xFFE06847);

  // --- Group lengths: the frame (GROUPS.md §2.0, §6.1; LI-OUT §2) ----------------------------------------------------

  /// The toolbar under the status bar: 56 dp, white, fixed, with [groupToolbarShadow] of shadow under it.
  static const groupToolbar = 56.0;
  static const groupToolbarShadow = 17 * refPx;

  /// The title's box starts 72 dp in; its baseline 35.8 dp (94 px) under the bar's top (screen 59.8 dp). The device
  /// check (4 Dec 2026) found the 20 sp title drawn 2 px lower than LinkedIn's (its ink foot at 158 px against 156) on
  /// a 95 px baseline. SkParagraph draws the words on their ascent rounded to a whole dp; 18.6 dp rounds up 0.4 dp at
  /// 20 sp, 19.0 dp under 0.1 dp at 20.4 sp. So [LiType.toolbarTitle]'s 20.4 sp by itself sets the words 1 px higher
  /// on the same baseline (the test host, which drew the 20 sp title's foot where the phone did, puts the 20.4 sp foot
  /// on 156 px with this 94 px baseline and on 155 px with 93), and the baseline moves 1 px.
  static const groupToolbarTitleLeft = 72.0;
  static const groupToolbarTitleBaseline = 94 * refPx;

  /// The leading glyph's centre: x 28; y 28.0 under the bar's top on the Groups page, the create form, the people
  /// pages and Manage, 24.2 ([groupPageToolbarGlyphY]) on the group page, About and the group search (LI-OUT §2.2).
  static const groupToolbarGlyphX = 28.0;
  static const groupToolbarGlyphY = 28.0;
  static const groupPageToolbarGlyphY = 63.5 * refPx;

  /// The create form's close sits 4.2 dp further in (its glyph centre x 32.2) and draws a 14.9 dp X; every other
  /// close draws 15.6 dp. `LiGlyph.close` spans 10.37 of its 16 units plus its flat ends, hence the sizes below.
  static const groupFormCloseInset = 11 * refPx;
  static const groupCloseGlyph = 22.45;
  static const groupFormCloseGlyph = 21.6;

  /// The create form's title sits 0.4 dp higher than the others (its baseline 35.4 dp, 93 px, down; LI-OUT §12.1, and
  /// the device check of 4 Dec 2026, which found it 2 px low as every title: see [groupToolbarTitleBaseline]). Its box
  /// starts at x 72 as theirs do: LI-OUT's x 72.8 is where LinkedIn's ink starts ("C" from 192 px, as "Groups"' "G"),
  /// and a box at 72.8 drew the "C" from 194 px on the phone.
  static const groupFormTitleLeft = groupToolbarTitleLeft;
  static const groupFormTitleBaseline = 93 * refPx;

  /// A text action at the toolbar's right (Groups page "Create", the form's "Create" / "Save"): an 88 x 48 dp box,
  /// its words' baseline 33.9 dp under the bar's top at 16 sp and 33.1 dp at 14 sp (the caps centred on the bar). The
  /// Groups page's box is flush with the right edge; the form's sits 8.4 dp in.
  static const groupToolbarActionWidth = 88.0;
  static const groupToolbarActionBaseline = 89 * refPx;
  static const groupFormActionBaseline = 87 * refPx;
  static const groupFormActionRight = 22 * refPx;

  /// The Groups page's tabs: a 48 dp row, each tab its words plus 12.2 dp a side, the words' baseline 29.5 dp down, a
  /// 2 dp (5 px) underline under the chosen one, then the 1 dp [tabDivider].
  static const groupTabRow = 48.0;
  static const groupTabPad = 32 * refPx;
  static const groupTabBaseline = 29.5;
  static const groupTabUnderline = 5 * refPx;

  /// Between the blocks of a group page (21 px) and between its posts (20 px).
  static const groupSectionGap = 21 * refPx;
  static const groupPostGap = 20 * refPx;

  /// The group page's side margin (32 px), the cover's shape, the logo over it.
  static const groupSide = 32 * refPx;
  static const groupCoverAspect = 4.0;
  static const groupLogo = 215 * refPx;
  static const groupLogoOverCover = 107 * refPx;

  // --- The top card (GROUPS.md §2.2.3) -------------------------------------------------------------------------------

  static const groupIconRow = 48.0;
  static const groupNameGap = 8.0;

  /// From the name's last baseline to the type line's (69 px).
  static const groupTypeBaselineGap = 69 * refPx;

  /// LinkedIn's `groups_top_card_guideline`: 4.2 dp between the lines of the top card.
  static const groupGuide = 11 * refPx;

  static const groupMembersRow = 48.0;

  /// The members row's faces: 32 dp, each 20.2 dp after the one before (53 px), later faces on top, no ring.
  static const groupFace = 32.0;
  static const groupFaceStep = 53 * refPx;

  static const groupButtonsRow = 48.0;

  /// A pill: 32 dp drawn in a 48 dp touch box; the wide Join, the two half pills 12.2 dp apart.
  static const groupPill = 32.0;
  static const groupPillWide = 899 * refPx;
  static const groupPillHalf = 434 * refPx;
  static const groupPillGap = 32 * refPx;

  /// The round "•••": a 32 dp ring in a 48 dp box at x 359.2.
  static const groupMoreCircle = 32.0;
  static const groupMoreCircleBoxLeft = 943 * refPx;

  /// The white under the top card's buttons.
  static const groupCardFoot = 11 * refPx;

  // --- Cards on a group page (§2.2.4, LI-OUT §4.3, §6) --------------------------------------------------------------

  /// A card's header: 20/700, its baseline 33.9 dp under the card's top, in a 51.4 dp box (39.2 for the last card).
  static const groupHeaderBaseline = 89 * refPx;
  static const groupHeaderBox = 135 * refPx;
  static const groupHeaderBoxLast = 103 * refPx;

  /// The About card's words start 51.4 dp under its top, three lines at most.
  static const groupAboutTextTop = 135 * refPx;
  static const groupAboutLines = 3;

  /// A card's footer ("Show all", "Show N more admins"): 48 dp, after a full-width divider.
  static const groupFooterRow = 48.0;

  /// The footer's glyph after the words: "Show all" → 7.2 dp, "Show N more admins" ⌄ 8 dp.
  static const groupFooterArrowGap = 19 * refPx;
  static const groupFooterChevronGap = 21 * refPx;

  /// The footer's words: their baseline 30.1 dp down its 48 dp row (LI-OUT §4.3, §6.2).
  static const groupFooterBaseline = 79 * refPx;

  /// An admin row: 64.4 dp with a one-line subtitle, 73.9 with two; a 40 dp photo box holding a 36 dp circle; the
  /// words at x 64.
  static const groupAdminRow = 169 * refPx;
  static const groupAdminRowTwoLines = 194 * refPx;
  static const groupAdminPhotoBox = 40.0;
  static const groupAdminPhoto = 95 * refPx;
  static const groupAdminTextLeft = 64.0;

  /// The "Owner" / "Manager" chip: 19.4 dp tall, 4.5 dp of padding, 4.9 dp after the name.
  static const groupChipHeight = 51 * refPx;
  static const groupChipPad = 12 * refPx;
  static const groupChipGap = 13 * refPx;
  static const groupChipRadius = 4.0;

  /// The admin row's Message ring is centred at x 379.4.
  static const groupMessageCentreX = 996 * refPx;

  /// A suggested group's row: 124.2 dp, the words at x 72, dividers from x 64, the Join pill 88 x 32 at (72, +72).
  static const groupSuggestionRow = 326 * refPx;
  static const groupRowTextLeft = 72.0;
  static const groupRowDividerLeft = 64.0;
  static const groupRowJoinWidth = 88.0;
  static const groupRowJoinTop = 72.0;

  // --- The feed (§2.2.5, §2.3) ---------------------------------------------------------------------------------------

  /// "All" / "Recommended": a 48 dp row, the pills 43.4 and 133 dp wide.
  static const groupPillsRow = 48.0;
  static const groupAllPill = 114 * refPx;
  static const groupRecommendedPill = 349 * refPx;

  /// "Pinned by admin": a 39.6 dp row; the header under it is 64 dp (72 without the row).
  static const groupPinnedRow = 104 * refPx;
  static const groupPostHeader = 72.0;
  static const groupPostHeaderPinned = 64.0;

  /// The header's text column starts at x 68.2; its baselines sit 14.86, 31.62 and 48.0 dp under the photo's top.
  static const groupPostTextLeft = 179 * refPx;
  static const groupNameBaseline = 39 * refPx;
  static const groupHeadlineBaseline = 83 * refPx;
  static const groupThirdBaseline = 126 * refPx;

  /// "+ Follow": a 91.8 x 46.1 dp box at x 279.6 (319.6 on a pinned post's header).
  static const groupFollowBoxWidth = 241 * refPx;
  static const groupFollowBoxHeight = 121 * refPx;
  static const groupFollowBoxLeft = 734 * refPx;
  static const groupFollowBoxLeftPinned = 839 * refPx;

  /// The post's ⋮: a 40 dp box at (371.4, 4.2).
  static const groupMoreBox = 40.0;
  static const groupMoreBoxLeft = 975 * refPx;
  static const groupMoreBoxTop = 11 * refPx;

  /// The words of a group post: a 18.29 dp pitch (48 px), the first baseline 19.43 dp under the header.
  static const groupBodyPitch = 48 * refPx;
  static const groupBodyFirstBaseline = 51 * refPx;

  /// From the words' last baseline to a picture or box (12.6 dp), or to the counts line (8.4 dp).
  static const groupBodyToBox = 33 * refPx;
  static const groupBodyToCounts = 22 * refPx;

  /// The counts line and the labelled action bar: 44.2 dp each; the bar's 16 dp glyphs 5.7 dp down, its words'
  /// baseline 34.6 dp down.
  static const groupCountsRow = 116 * refPx;
  static const groupActionBar = 116 * refPx;
  static const groupActionGlyph = 16.0;
  static const groupActionGlyphTop = 15 * refPx;
  static const groupWordBaseline = 91 * refPx;

  /// The previewed comment: 16 dp of padding, a 32 dp photo at x 16, the words at x 56, a 48 dp "Like | Reply" row
  /// (the rule at x 88, "Reply" at x 97.1).
  static const groupPreviewTop = 16.0;
  static const groupPreviewPhoto = 32.0;
  static const groupPreviewLeft = 56.0;
  static const groupPreviewActions = 48.0;
  static const groupPreviewRuleX = 88.0;
  static const groupPreviewReplyX = 255 * refPx;

  /// The admin star's ink and the audience glyph's ink on a group card.
  static const groupAdminStar = 38 * refPx;
  static const groupAudienceGlyph = 24 * refPx;

  /// The guest footer's bar (56.4 dp) and the compose button (a 56 dp disc, 16 dp from the right, 40 from the foot).
  static const groupGuestBar = 148 * refPx;
  static const groupFab = 56.0;
  static const groupFabRight = 16.0;
  static const groupFabBottom = 40.0;

  // --- Sheets (GROUPS.md §2.0; LI-MEM §3.1, §5; LI-OUT §10) ----------------------------------------------------------

  /// The groups shell: 16 dp corners, a 48 dp grip bar holding a 48 x 6 dp #191919 handle 21 dp down, rows of 48 dp,
  /// 24 dp of white under the last row.
  static const groupSheetRadius = 16.0;
  static const groupGripBar = 48.0;
  static const groupHandleWidth = 48.0;
  static const groupHandleHeight = 16 * refPx;
  static const groupHandleTop = 55 * refPx;
  static const groupSheetRow = 48.0;
  static const groupSheetFoot = 24.0;

  /// A page row: a 24 dp glyph at x 24, the words at x 56 (x 24 without a glyph), their baseline 29.3 dp down.
  static const groupSheetGlyphLeft = 24.0;
  static const groupSheetTextLeft = 56.0;
  static const groupSheetRowBaseline = 77 * refPx;

  /// A post-menu row: the glyph centred in a 48 dp box at x 0, the words at x 48; 8 dp of list padding over the foot.
  static const groupMenuGlyphBox = 48.0;
  static const groupMenuTextLeft = 48.0;
  static const groupMenuPad = 8.0;

  /// A sheet's title: a 24 dp line under the grip bar, its baseline 19.4 dp down.
  static const groupSheetTitleRow = 24.0;
  static const groupSheetTitleBaseline = 51 * refPx;

  /// A choice row (the bell sheet): 48 dp, 54.1 dp with a sub-line; the words at x 64; the label's baseline 30 dp
  /// down alone, 25.1 dp with a sub-line, whose baseline is 42.7 dp down.
  static const groupChoiceRow = 142 * refPx;
  static const groupChoiceTextLeft = 64.0;
  static const groupChoiceBaseline = 30.0;
  static const groupChoiceLabelBaseline = 66 * refPx;
  static const groupChoiceSubBaseline = 112 * refPx;

  /// The choice's radio: a 20 dp ring of 2 dp, a 10 dp dot (3 dp of white between), centred at x 371.4 in a 32 dp
  /// view 24 dp from the right edge.
  static const groupRadio = 20.0;
  static const groupRadioStroke = 2.0;
  static const groupRadioDot = 10.0;
  static const groupRadioCentreX = 975 * refPx;
  static const groupRadioView = 32.0;

  // --- Toast and dialog (GROUPS.md §2.10.6-7; LI-MEM §1.5, §11.3) ---------------------------------------------------

  /// The toast: x 8 to 8 from the right, 48.4 dp tall (a second line grows it), 8 dp above the gesture area, 8 dp
  /// corners; its info glyph's 24 dp box 16 dp in, the words 48 dp in, the 16 dp close box 16 dp from its right.
  static const groupToastSide = 8.0;
  static const groupToastHeight = 127 * refPx;
  static const groupToastBottom = 8.0;
  static const groupToastRadius = 8.0;
  static const groupToastGlyphLeft = 16.0;
  static const groupToastTextLeft = 48.0;
  static const groupToastCloseRight = 16.0;

  /// The dialog: 358.1 dp wide (26.7 dp margins on the reference phone), 8 dp corners, 24 dp padding; the title's
  /// baseline 39.2 dp under its top, the message's first baseline 70.1 dp; a 56.4 dp row of 48 dp text buttons
  /// (8 dp padding, 64 dp at least, their baseline 29.3 dp down), the last 12.2 dp inside the right edge.
  static const groupDialogWidth = 940 * refPx;
  static const groupDialogMargin = 70 * refPx;
  static const groupDialogRadius = 8.0;
  static const groupDialogPad = 24.0;
  static const groupDialogTitleBaseline = 103 * refPx;
  static const groupDialogTextBaseline = 184 * refPx;
  static const groupDialogButtons = 148 * refPx;
  static const groupDialogButtonMin = 64.0;
  static const groupDialogButtonPad = 8.0;
  static const groupDialogButtonBaseline = 77 * refPx;
  static const groupDialogButtonsRight = 32 * refPx;

  // --- People rows and list search (GROUPS.md §2.11; LI-MEM §6) -----------------------------------------------------

  static const groupMemberPad = 32 * refPx;
  static const groupMemberPhotoBox = 40.0;
  static const groupMemberPhoto = 95 * refPx;
  static const groupMemberTextLeft = 158 * refPx;
  static const groupMemberLineWidth = 638 * refPx;
  static const groupMemberMoreX = 817 * refPx;
  static const groupMemberMessageX = 943 * refPx;

  /// A people row's divider runs from x 52.2 to 4.2 dp short of the right edge (407.2 on the reference phone).
  static const groupMemberDividerLeft = 137 * refPx;
  static const groupMemberDividerEnd = 11 * refPx;

  /// A list's search row: 48.4 dp (its full-width divider included), the 1.9 dp strip of [window] above it on the
  /// people pages, the field from x 52.2 (its words 8 dp further in), the underline 37.3 dp down.
  static const groupSearchRow = 127 * refPx;
  static const groupSearchStrip = 5 * refPx;
  static const groupSearchFieldLeft = 137 * refPx;
  static const groupSearchTextLeft = 158 * refPx;
  static const groupSearchUnderline = 98 * refPx;

  /// The magnifier's size: `LiGlyph.search` drawn so its ink is LinkedIn's 19.8 dp (52 px) in its 24 dp box.
  static const groupSearchGlyph = 24.9;

  /// A list search's words: their baseline 29.7 dp down the row (LI-MEM §6.2).
  static const groupSearchBaseline = 78 * refPx;

  /// An underline field's line: 2 px of #404040 (LinkedIn's "1 dp" Material line draws 2 solid pixels), 2 dp of
  /// #0A66C2 while the field has the focus.
  static const groupUnderline = 2 * refPx;
  static const groupUnderlineFocused = 2.0;

  // --- The Groups page (GROUPS.md §2.1) --------------------------------------------------------------------------------

  /// A My groups row: 76.2 dp, the name's baseline 33.2 dp down, the count's 53.0.
  static const groupMineRow = 200 * refPx;
  static const groupMineNameBaseline = 87 * refPx;
  static const groupMineCountBaseline = 139 * refPx;

  /// A Discover card: 189.7 x 222.5 dp, a 62.1 dp cover, a 96 dp logo, 7.5 dp corners; the name's and the count's
  /// baselines and the pill's top, from the card's top.
  static const groupDiscoverCardWidth = 498 * refPx;
  static const groupDiscoverCardHeight = 584 * refPx;
  static const groupDiscoverCover = 163 * refPx;
  static const groupDiscoverLogo = 96.0;
  static const groupDiscoverRadius = 7.5;
  static const groupDiscoverNameBaseline = 350 * refPx;
  static const groupDiscoverCountBaseline = 417 * refPx;
  static const groupDiscoverPillTop = 468 * refPx;

  /// LinkedIn's empty state: the 128 dp art, the words 304 dp wide, an 88 x 32 dp pill. The title's baseline sits
  /// 41.9 dp under the art; the words' first baseline 37.7 dp under the title's; the pill's 48 dp touch box 20.2 dp
  /// under the words' last baseline (LI-OUT §3.3).
  static const groupEmptyArt = 128.0;
  static const groupEmptyText = 304.0;
  static const groupEmptyPillWidth = 88.0;
  static const groupEmptyTitleBaseline = 110 * refPx;
  static const groupEmptyBodyBaseline = 99 * refPx;
  static const groupEmptyActionGap = 53 * refPx;

  // --- The create form's vocabulary (GROUPS.md §2.18; LI-OUT §12) ---------------------------------------------------

  /// The form's 24 dp margins; a field's block 77.7 dp, one every 97.9 dp; from the block's top the label's baseline
  /// (40.75), the underline (48.4) and the helper's baseline (74.3); field words 3.8 dp inside the margin.
  static const groupFormSide = 24.0;
  static const groupFieldBlock = 204 * refPx;
  static const groupFieldPitch = 257 * refPx;
  static const groupFieldLabelBaseline = 107 * refPx;
  static const groupFieldUnderline = 127 * refPx;
  static const groupFieldHelperBaseline = 195 * refPx;
  static const groupFieldInset = 10 * refPx;

  /// A field's label once it has floated above the words (12 sp): its baseline 20 dp down the block. Not captured
  /// (LinkedIn's floated label was not seen): Material's place for it, checked on the device.
  static const groupFieldFloatBaseline = 20.0;

  /// The helper's and the counter's inset from the field's sides (x 28.2 against the form's 24).
  static const groupFieldHelperInset = 11 * refPx;

  /// A form's radio: a 20.6 dp ring of 1.9 dp, a 9.5 dp dot, centred 16 dp into the option (x 40) and 24 dp down; the
  /// words 56 dp into the option (x 80), the label's baseline 15.2 dp down, the hint's first 40.35 dp down.
  static const groupRadioRing = 54 * refPx;
  static const groupRadioRingStroke = 5 * refPx;
  static const groupRadioDotForm = 25 * refPx;
  static const groupRadioRingCentreX = 40.0;
  static const groupOptionTextLeft = 80.0;
  static const groupOptionLabelBaseline = 40 * refPx;
  static const groupOptionHintBaseline = 106 * refPx;
  static const groupOptionMin = 48.0;

  /// A form's checkbox: 18.3 dp, 2 dp corners, centred 24 dp into the option (x 48).
  static const groupCheckbox = 48 * refPx;
  static const groupCheckboxRadius = 2.0;
  static const groupCheckboxCentreX = 48.0;

  /// The type callout (51.8 dp, 7.4 dp corners), the pencil circles, the "Add Industry" chip, the invite page's bar.
  static const groupCallout = 136 * refPx;
  static const groupCalloutRadius = 7.4;
  static const groupPencilCircle = 32.0;
  static const groupIndustryChipWidth = 362 * refPx;
  static const groupInviteBar = 80.0;

  /// A link box's corners (7.5 dp), and the repost box's (7 dp on its stroke's centre line).
  static const groupLinkBoxRadius = 7.5;
  static const groupRepostBoxRadius = 7.0;

  /// A disabled pill or row is drawn at 40 % (LinkedIn's disabled controls were not captured; "Pin this post" while a
  /// pin is on its way is 40 %, GROUPS.md §2.3.2).
  static const groupDisabledOpacity = 0.4;

  /// A pill's glyph (16 dp) and its words: 4 dp apart, so the inks are LinkedIn's 5.7 dp apart. A wide pill centres
  /// the pair 2 dp left of its middle; a tight one keeps the glyph at its 12 dp padding (LI-OUT §4.2, §4.6, §6.3).
  static const groupPillGlyph = 16.0;
  static const groupPillGlyphGap = 4.0;
  static const groupPillGlyphShift = 2.0;
}

/// Lays paragraph text out as LinkedIn's Android does: a 1.25 em pitch between lines, with neither the first line's
/// ascent nor the last line's descent padded (spec §3.3: the first baseline sits Roboto's ascent below the block's
/// top, the last descent ends it). Give it to every multi-line [Text] whose style is one of [LiType]'s paragraph roles.
const liParagraph = TextHeightBehavior(applyHeightToFirstAscent: false, applyHeightToLastDescent: false);

/// LinkedIn's Android type (spec §7): Roboto at 400, 600 and 700 on Home, whose screens use no 500; the group screens
/// add 500 (GROUPS.md §6.2, the roles after "Groups" below).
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

  // === Groups (docs/groups/GROUPS.md §6.2) ===========================================================================
  //
  // LinkedIn's group screens set most words in Roboto Medium (500), which the Home screens never use (LI-OUT §0). A
  // 500 role carries no tracking ([tracking500], GROUPS.md decision 29). A role with a measured pitch other than the
  // font's natural line ("¶ n" in the contract) sets `height` to that pitch; one whose pitch is wider than the natural
  // line is drawn with [liParagraph].

  /// The tracking of every 500 role: none. The device check (4 Dec 2026, the ICR app beside LinkedIn on the same
  /// emulator) found the 500 words it measured ("Create", the tabs) within 1 % of LinkedIn's width, so nothing is
  /// taken back (decision 29, settled).
  static const tracking500 = 0.0;

  // The frame (§2.0, §2.1).

  /// A toolbar's title ("Groups", "About this group"): 20.4 sp, 500, #191919. On the phone LinkedIn's titles came out
  /// 2 % larger than a 20 sp Roboto Medium ("Groups" 169 px wide against 164, its capitals 38 px tall against 37;
  /// device check, 4 Dec 2026).
  static final toolbarTitle = _line('toolbarTitle', 20.4, _medium, LiLook.title);

  /// The Groups page's "Create": 16 sp, 500, #404040.
  static final toolbarAction = _line('toolbarAction', 16, _medium, LiLook.icon);

  /// The create form's "Create" / "Save": 14 sp, 500, #0A66C2, and #B3B3B3 while it cannot be pressed.
  static final formAction = _line('formAction', 14, _medium, LiLook.blue);
  static final formActionOff = _line('formActionOff', 14, _medium, LiLook.disabledLabel);

  /// The invite page's "Invite": 16 sp, 500, #0A66C2, and #8D8D8D while nobody is ticked.
  static final inviteAction = _line('inviteAction', 16, _medium, LiLook.blue);
  static final inviteActionOff = _line('inviteActionOff', 16, _medium, LiLook.inviteOff);

  /// The words of a group's toolbar field and of the create form's fields: 16 sp, 400, #191919; the hint #666666.
  static final groupField = _line('groupField', 16, _regular, LiLook.title);
  static final groupFieldHint = _line('groupFieldHint', 16, _regular, LiLook.secondary);

  /// The invite page's search: 18 sp, 400, #191919; the hint #666666.
  static final inviteField = _line('inviteField', 18, _regular, LiLook.title);
  static final inviteHint = _line('inviteHint', 18, _regular, LiLook.secondary);

  /// A list's search row (Discover, the people pages): 14 sp, 400, #191919; the hint #666666.
  static final listSearch = _line('listSearch', 14, _regular, LiLook.title);
  static final listSearchHint = _line('listSearchHint', 14, _regular, LiLook.secondary);

  /// A tab's words: 14 sp, 500, #404040; the chosen tab #01754F.
  static final tab = _line('tab', 14, _medium, LiLook.icon);
  static final tabSelected = _line('tabSelected', 14, _medium, LiLook.green);

  /// LinkedIn's empty state: the title 24 sp, 700, #191919 (natural pitch 28.13 dp), the words 14 sp, 400, #666666
  /// (16.38 dp); a smaller title 16 sp, 500, #191919.
  static final emptyTitle = _pitched('emptyTitle', 24, _bold, LiLook.title, 28.13);
  static final emptyBody = _pitched('emptyBody', 14, _regular, LiLook.secondary, 16.38);
  static final emptySmallTitle = _line('emptySmallTitle', 16, _medium, LiLook.title);

  // The group page (§2.2).

  /// The group's name on its page: 24 sp, 700, #191919, wrapping at 28.19 dp.
  static final groupName = _pitched('groupName', 24, _bold, LiLook.title, 28.19);

  /// The type line: "Public group" 14 sp, 500, #191919, then " • N members" 14 sp, 400.
  static final typeKind = _line('typeKind', 14, _medium, LiLook.title);
  static final typeCount = _line('typeCount', 14, _regular, LiLook.title);

  /// The members row's "N members": 14 sp, 400, #1A1A1A.
  static final membersCount = _line('membersCount', 14, _regular, LiLook.text);

  /// A card's header ("About this group", "Group admins"): 20 sp, 700, #191919.
  static final cardHeader = _line('cardHeader', 20, _bold, LiLook.title);

  /// A description, rules, the About page's words: 14 sp, 400, #1A1A1A, natural pitch.
  static final aboutText = _pitched('aboutText', 14, _regular, LiLook.text, 16.38);

  /// "Show all", "Show N more admins": 16 sp, 500, #0A66C2.
  static final footerLink = _line('footerLink', 16, _medium, LiLook.blue);

  /// The words of a pill: white on a filled one, blue on a primary one, #404040 on a secondary or choice one; a grey
  /// text button ("Ignore", "Decline").
  static final pillFilled = _line('pillFilled', 16, _medium, LiLook.white);
  static final pillPrimary = _line('pillPrimary', 16, _medium, LiLook.blue);
  static final pillSecondary = _line('pillSecondary', 16, _medium, LiLook.icon);
  static final textButtonGrey = _line('textButtonGrey', 16, _medium, LiLook.secondary);

  /// A person's name on people, admin and suggested-group rows: 16 sp, 500, pure black; their line 14 sp, 400.
  static final personName = _line('personName', 16, _medium, LiLook.black);
  static final personLine = _pitched('personLine', 14, _regular, LiLook.black, 16.38);

  /// Under a person's line: "Asked on 3 Dec 2026" 12 sp, 400, #666666; "Invited" / "Asked to join" 12 sp, 500.
  static final personMeta = _line('personMeta', 12, _regular, LiLook.secondary);
  static final personStanding = _line('personStanding', 12, _medium, LiLook.secondary);

  /// The "Owner" / "Manager" chip's word: 14 sp, 500, #171717.
  static final roleChip = _line('roleChip', 14, _medium, LiLook.chipInk);

  /// A Discover card's name (16 sp, 500, #1A1A1A) and member count (12 sp, 400, #666666).
  static final discoverName = _line('discoverName', 16, _medium, LiLook.text);
  static final discoverCount = _line('discoverCount', 12, _regular, LiLook.secondary);

  /// The Activity row and the member highlights: 14 sp, 400, #191919.
  static final activityText = _line('activityText', 14, _regular, LiLook.title);

  /// The About page's details: the label 14 sp, 400, #1A1A1A; the value #666666.
  static final detailLabel = _line('detailLabel', 14, _regular, LiLook.text);
  static final detailValue = _line('detailValue', 14, _regular, LiLook.secondary);

  // Sheets, dialogs, toasts (§2.9, §2.10).

  /// A groups sheet's title ("Manage notifications about …"): 18 sp, 500, #191919.
  static final sheetTitle = _line('sheetTitle', 18, _medium, LiLook.title);

  /// A groups sheet's row: 14 sp, 500, #666666.
  static final sheetRowText = _line('sheetRowText', 14, _medium, LiLook.secondary);

  /// A choice row's label (16 sp, 500, #404040) and its sub-line (12 sp, 400, #666666).
  static final choiceLabel = _line('choiceLabel', 16, _medium, LiLook.icon);
  static final choiceSub = _line('choiceSub', 12, _regular, LiLook.secondary);

  /// The dialog's title (20 sp, 500, #191919) and message (16 sp, 400, #191919 at 18.75 dp).
  static final dialogTitle = _pitched('dialogTitle', 20, _medium, LiLook.title, 23.44);
  static final dialogText = _pitched('dialogText', 16, _regular, LiLook.title, 18.75);

  /// The dialog's "Cancel" and action: 14 sp, 500, #666666, tracked 1.26 dp (0.09 em) as captured, sentence case.
  static final dialogButton = _line('dialogButton', 14, _medium, LiLook.secondary).copyWith(letterSpacing: 1.26);

  /// The toast's words: 14 sp, 400, #191919, set 0.2 dp tighter than the app's other 14 sp text (LI-MEM §1.5).
  static final toast = _line('toast', 14, _regular, LiLook.title).copyWith(letterSpacing: -0.2);

  /// The welcome screen: "Welcome to `<group>`" 16 sp, 700, #191919 (wrapping at the natural 18.75 dp), "Group admin
  /// sent you this note" 16 sp, 400, #666666; the note's sender 14 sp, 500, #1A1A1A and its words 14 sp, 400,
  /// #191919 at 16.4 dp.
  static final welcomeTitle = _pitched('welcomeTitle', 16, _bold, LiLook.title, 18.75);
  static final welcomeSub = _line('welcomeSub', 16, _regular, LiLook.secondary);
  static final noteSender = _line('noteSender', 14, _medium, LiLook.text);
  static final noteText = _pitched('noteText', 14, _regular, LiLook.title, 16.4);

  /// The "Welcome to the group" card: its heading 16 sp, 700, #191919 at 18.75 dp; the note 16 sp, 400, #1A1A1A at
  /// 18.7 dp.
  static final welcomeCardTitle = _pitched('welcomeCardTitle', 16, _bold, LiLook.title, 18.75);
  static final welcomeCardText = _pitched('welcomeCardText', 16, _regular, LiLook.text, 18.7);

  /// A count at a row's end ("Requests to join  2"): 14 sp, 500, #0A66C2.
  static final countBadge = _line('countBadge', 14, _medium, LiLook.blue);

  // The group post card (§2.3).

  /// The author's name: 16 sp, 700, #404040 (Home's is 16/600 #1A1A1A).
  static final groupAuthor = _line('groupAuthor', 16, _bold, LiLook.icon);

  /// "Admin" after the star: 12 sp, 700, #56687A.
  static final adminBadge = _line('adminBadge', 12, _bold, LiLook.slate);

  /// "+ Follow": 16 sp, 500, #0A66C2.
  static final followLink = _line('followLink', 16, _medium, LiLook.blue);

  /// "Pinned by admin" and the post page's group row: 14 sp, 400, #1A1A1A.
  static final pinnedText = _line('pinnedText', 14, _regular, LiLook.text);

  /// "Highlight this post by pinning it at the top.": 14 sp, 400, #666666, natural pitch.
  static final pinPrompt = _pitched('pinPrompt', 14, _regular, LiLook.secondary, 16.38);

  /// The words of a group post, all on its 18.29 dp pitch (draw with [liParagraph]): the words 14/400 #1A1A1A, a
  /// discussion's title 14/600, "…" and "more" #666666, links 14/700 #0A66C2, bold runs 14/700 #1A1A1A.
  static final groupBody = _pitched('groupBody', 14, _regular, LiLook.text, 18.29);
  static final groupBodyTitle = _pitched('groupBodyTitle', 14, _semiBold, LiLook.text, 18.29);
  static final groupBodyMore = _pitched('groupBodyMore', 14, _regular, LiLook.secondary, 18.29);
  static final groupBodyLink = _pitched('groupBodyLink', 14, _bold, LiLook.blue, 18.29);
  static final groupBodyBold = _pitched('groupBodyBold', 14, _bold, LiLook.text, 18.29);

  /// The counts line ("12", "3 comments • 1 repost"): 14 sp, 400, #666666.
  static final countsText = _line('countsText', 14, _regular, LiLook.secondary);

  /// The labelled action bar's words: 12 sp, 500, #404040; a greyed one #C6C6C6.
  static final actionWord = _line('actionWord', 12, _medium, LiLook.icon);
  static final actionWordOff = _line('actionWordOff', 12, _medium, LiLook.disabledAction);

  /// The previewed comment: the name 14 sp, 500, #1A1A1A; the words 14 sp, 400, #1A1A1A at 16.4 dp; "Like" and
  /// "Reply" 12 sp, 500, #666666.
  static final previewName = _line('previewName', 14, _medium, LiLook.text);
  static final previewText = _pitched('previewText', 14, _regular, LiLook.text, 16.4);
  static final previewAction = _line('previewAction', 12, _medium, LiLook.secondary);

  /// The guest footer's sentence: 14 sp, 400, #1A1A1A, natural pitch.
  static final guestFooter = _pitched('guestFooter', 14, _regular, LiLook.text, 16.38);

  // The group search (§2.8) and the Groups page's footer (§2.1.1).

  /// "Search posts in this group" (14 sp, 500, #191919) over "Search in `<group>`" (12 sp, 400, #3E3F3F).
  static final suggestTitle = _line('suggestTitle', 14, _medium, LiLook.title);
  static final suggestSub = _line('suggestSub', 12, _regular, LiLook.searchSub);

  /// "Search all of ICR": 14 sp, 500, #0A66C2.
  static final searchAllLink = _line('searchAllLink', 14, _medium, LiLook.blue);

  /// "Search other trusted communities …": the sentence 14 sp, 400, #191919 at 16.4 dp, "Search" 14 sp, 700, blue.
  static final footerSentence = _pitched('footerSentence', 14, _regular, LiLook.title, 16.4);
  static final footerSentenceLink = _pitched('footerSentenceLink', 14, _bold, LiLook.blue, 16.4);

  // The create form (§2.18).

  /// A field's floated label, helper and problem: 12 sp, 400, #666666 / #666666 / #CC1016.
  static final formLabelFloat = _line('formLabelFloat', 12, _regular, LiLook.secondary);
  static final formHelper = _line('formHelper', 12, _regular, LiLook.secondary);
  static final formError = _line('formError', 12, _regular, LiLook.error);

  /// A section's label ("Group type *", "Permissions"): 14 sp, 400, #666666.
  static final formSection = _line('formSection', 14, _regular, LiLook.secondary);

  /// An option's label and "Industry (up to 3)": 14 sp, 400, #1A1A1A.
  static final formStrong = _line('formStrong', 14, _regular, LiLook.text);

  /// An option's hint: 12 sp, 400, #666666 at 14.48 dp.
  static final formOptionHint = _pitched('formOptionHint', 12, _regular, LiLook.secondary, 14.48);

  /// A plain sentence in the form ("Public groups always appear in …"): 14 sp, 400, #191919, natural pitch.
  static final formSentence = _pitched('formSentence', 14, _regular, LiLook.title, 16.38);

  /// The type callout: 14 sp, 400 (700 for a link), #56687A, natural pitch.
  static final callout = _pitched('callout', 14, _regular, LiLook.slate, 16.38);
  static final calloutLink = _pitched('calloutLink', 14, _bold, LiLook.slate, 16.38);

  // Analytics (§2.15) and notices.

  /// A figure (24 sp, 700, #191919) over its label (14 sp, 400, #666666).
  static final figure = _line('figure', 24, _bold, LiLook.title);
  static final figureLabel = _line('figureLabel', 14, _regular, LiLook.secondary);

  /// The chart's axis values and dates: 12 sp, 400, #666666.
  static final chartLabel = _line('chartLabel', 12, _regular, LiLook.secondary);

  /// A notice on #F2F2F2 ("The picture could not be uploaded."): 12 sp, 400, #616161 at 14.48 dp.
  static final noticeText = _pitched('noticeText', 12, _regular, LiLook.fieldHint, 14.48);

  static const _regular = FontWeight.w400;
  static const _medium = FontWeight.w500;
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

  /// [tracking500] at weight 500 (any size), [tracking14SemiBold] and [tracking14] at 14 sp, none at any other size.
  static double _tracking(double size, FontWeight weight) {
    if (weight == _medium) return tracking500;
    if (size != 14) return 0;
    return weight == _semiBold ? tracking14SemiBold : tracking14;
  }

  static TextStyle _paragraph(String role, double size, FontWeight weight, Color color) =>
      _line(role, size, weight, color).copyWith(height: 1.25);

  /// A role whose lines step [pitch] dp (LinkedIn's measured pitch for that text).
  static TextStyle _pitched(String role, double size, FontWeight weight, Color color, double pitch) =>
      _line(role, size, weight, color).copyWith(height: pitch / size);
}
