import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../look/li_look.dart';

/// The post card's lengths as LinkedIn's Android lays them out on the reference phone, where the kit's nominal dp
/// would land a pixel or two away from the capture: Android places every length at whole pixels of 2.625 per dp,
/// rounding half up (spec §0: 12 dp is 32 px, 4 dp 11 px, 20 dp 53 px, 2 dp 5 px), and those roundings add up along
/// a row (the action bar's Send sits 4 px left of LinkedIn's with the nominal values). Each value is written as the
/// captured pixels × [LiLook.refPx] with the spec section it was measured in, so a golden at the reference density
/// lines up with `li/home-01.png`; on any other phone each is within 0.2 dp of its nominal length.
///
/// Only what the kit ([LiLook]) does not already hold in pixels is here; colours and type always come from the kit.
abstract final class CardLook {
  /// [pixels] of the reference phone, in dp.
  static double px(num pixels) => pixels * LiLook.refPx;

  /// [dp] as Android lays it out at the reference density: whole pixels, half up (spec §0).
  static double snap(double dp) => (dp * LiLook.refDpr + 0.5).floorToDouble() / LiLook.refDpr;

  /// How much larger than LinkedIn's the reader's text setting draws the words (1 at the phone's default, never
  /// less): the rows a line of text sits on grow with it, as an Android TextView measured in sp does, so a larger
  /// font never lays one row over the next.
  static double textGrowth(BuildContext context) => math.max(1.0, MediaQuery.textScalerOf(context).scale(14) / 14);

  // --- the header (spec §3.1; home-01's dump: photo at 32 px, text column at 179 px, ⋮ at 891 px, X at 985 px) ----

  /// The photo's left and top inside the card, and the card's text side: 12 dp, drawn at 32 px.
  static const inset = 32 * LiLook.refPx;

  /// The text column's left: the photo's right (32 + 126 px) and 8 dp (21 px).
  static const textLeft = 179 * LiLook.refPx;

  /// The text column ends 8.7 dp before the ⋮ box: 212 px from the card's right edge (330.7 dp on the reference
  /// phone's 411.4).
  static const textRightGap = 212 * LiLook.refPx;

  /// Where the headline and the time row start below the photo's top: the name's TextView is 49 px tall (18.7 dp),
  /// the headline's 37 px (14.1 dp); the time row is 42 px (16 dp). The column is 128 px (48.75 dp) with a headline.
  static const headlineTop = 49 * LiLook.refPx;
  static const timeTop = 86 * LiLook.refPx;
  static const timeRow = 42 * LiLook.refPx;

  /// Under the column, before the words: 4.2 dp (11 px).
  static const headerBottom = 11 * LiLook.refPx;

  /// The ⋮ and X boxes (32 dp, 84 px): how far their right edges sit from the card's (⋮ 891-975 px, X 985-1069 px
  /// on the 1080 px card: 3.8 dp apart, the X 4.2 dp from the edge), and how far their tops sit above the photo's
  /// top: 11 px (4.2 dp). The dump puts the ⋮ box a pixel lower than the X's, but both glyphs were traced with their
  /// 16 dp boxes 42 px below the card's top (`li_look_golden_test.dart`), which is where their ink lands on home-01.
  static const moreRight = 105 * LiLook.refPx;
  static const hideRight = 11 * LiLook.refPx;
  static const moreRaise = 11 * LiLook.refPx;
  static const hideRaise = 11 * LiLook.refPx;

  /// " • 3rd+" is centred on the name row, not on its baseline: its baseline sits 1.66 dp above the name's (spec
  /// §3.1: T + 13.2 dp against the name's T + 14.86 dp).
  static const degreeLift = 14.86 - 13.2;

  /// In the 16 dp time row the 12 sp words sit at the bottom: their baseline 13.0 dp below the row's top (spec §3.1).
  static const timeBaseline = 13.0;

  // --- the action bar (spec §3.5; home-01's dump: items at 32, 185, 317, 449 px; faces 942-1048 px) -------------------

  /// The bar's side padding: 12.2 dp, 32 px.
  static const barSide = 32 * LiLook.refPx;

  /// Between two items: 1.9 dp (5 px; the nominal 2 dp would be 5.25).
  static const itemGap = 5 * LiLook.refPx;

  /// An item is [8 dp][20 dp glyph][4 dp][count][8 dp], drawn 21 + 53 + 11 + count + 21 px: 40.4 dp without a count.
  static const itemPad = 21 * LiLook.refPx;
  static const glyphBox = 53 * LiLook.refPx;
  static const countGap = 11 * LiLook.refPx;

  /// A count's baseline below the bar's top: the digits' caps are centred on the bar (spec §3.5), which home-01 draws
  /// with the baseline at 71 px of the 116.
  static const countBaseline = 71 * LiLook.refPx;

  /// A count's box as LinkedIn's TextView sizes it: the words' width up to a whole pixel, where Android draws Roboto
  /// 1.5 to 2 % narrower than the app's bundled cut (spec §0), so its boxes are "30" 42 px, "3" 21 px and "1,606"
  /// 92 px (home-01, home-18) where the bundled SemiBold measures 42.2, 21.1 and 93.4 px.
  static double countBox(double textWidth) =>
      (textWidth * LiLook.refDpr * androidTextWidth).ceilToDouble() / LiLook.refDpr;

  /// How much narrower Android draws Roboto than the bundled cut (spec §0: "Android text runs ~1.5-2% narrower").
  static const androidTextWidth = 0.98;

  /// The faces sit a pixel above the bar's middle: LinkedIn's discs span rows 37-76 (home-01) and 39-76 (home-18) of
  /// the 116 px bar, which centres them 1 px high on average (its faces' art differs from ICR's).
  static const facesLift = 1 * LiLook.refPx;

  /// The faces: 16 dp (42 px) apart by 12 dp drawn as 32 px, so three take 106 px (40.4 dp), ending 32 px from the
  /// right edge.
  static const faceStep = 32 * LiLook.refPx;

  // --- the line above a post (HOME_TIMELINE.md §1.8, ICR's call) ------------------------------------------------------

  /// The row (40 dp, 105 px), the 24 dp photo (63 px) and the 8 dp after it (21 px).
  static const contextRow = 105 * LiLook.refPx;
  static const contextPhoto = 63 * LiLook.refPx;
  static const contextGap = 21 * LiLook.refPx;

  // --- panels (spec §3.6; hide-panel.png: the sentence at 32 px, Undo ending at 1027 px, rows of 127 px) ------------

  /// A 14 sp line as Android boxes it: 16.4 dp, 43 px.
  static const panelLine = 43 * LiLook.refPx;

  /// Undo's right edge sits 53 px (20.2 dp) inside the card's: 391.2 dp on the reference phone.
  static const undoRightGap = 53 * LiLook.refPx;

  /// Undo's touch box: 48 x 32 dp around its word.
  static const undoTouchWidth = 48.0;
  static const undoTouchHeight = 32.0;
}
