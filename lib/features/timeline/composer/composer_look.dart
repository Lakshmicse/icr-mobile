import 'package:flutter/painting.dart';

import '../look/li_look.dart';

/// The post box's own lengths and the few colours the timeline's kit does not hold (HOME_TIMELINE.md §1.12, spec
/// §6.2). Everything else the box draws comes from [LiLook], `LiType` and `LiIcon`.
///
/// LinkedIn's composer is a Compose screen whose boxes the capture's dump gives in whole pixels (`li/composer.xml`,
/// 1080 x 2400 at 2.625 px per dp); a length Android rounded is kept as px x [LiLook.refPx], as the kit keeps its own,
/// so the box's golden lines up with `li/composer.png` pixel for pixel. Positions below are from the status bar's
/// foot (63 px).
abstract final class ComposerLook {
  // --- The head: X, photo, "Anyone ▾" / "Comments: Anyone", clock, Post (spec §6.2) ----------------------------------

  /// The head's band, 80.8 dp (212 px): from the status bar to the words. Its controls are centred on its middle.
  static const head = 212 * LiLook.refPx;

  /// The X's touch box, 48.4 dp square (127 px) at the screen's left edge.
  static const closeBox = 127 * LiLook.refPx;

  /// Where Android put each control's box in the band (the dump: the X at 106 px, the photo at 117 px, the two lines
  /// at 129 px, the clock's and Post's 48 dp touch boxes at 106 px, all less the status bar's 63 px): whole pixels,
  /// where centring would leave the X and the photo half a pixel higher.
  static const closeTop = 43 * LiLook.refPx;
  static const photoTop = 54 * LiLook.refPx;
  static const textTop = 66 * LiLook.refPx;

  /// The size the X glyph is drawn at so its ink is LinkedIn's: 39 px (14.9 dp) corner to corner with the 1.5 dp
  /// line (spec §6.2 says "24 dp icon, glyph 15.6 dp"; the capture's ink measures 39 px, 40 with its faint edge).
  /// `LiGlyph.close` spans 10.37 of its 16 units, plus the line's flat ends.
  static const closeGlyph = 21.6;

  /// From the X's box to the photo (149 px), and from the photo to the words beside it (285 px).
  static const closeToPhoto = 22 * LiLook.refPx;
  static const photoToText = 31 * LiLook.refPx;

  /// The two lines beside the photo: "Anyone ▾" on a 16.4 dp row (43 px) and the line under it on 14.1 dp (37 px).
  static const audienceRow = 43 * LiLook.refPx;
  static const sublineRow = 37 * LiLook.refPx;

  /// The filled caret after "Anyone": its 16 dp box starts this far after the word's box (12 px), so its ink starts
  /// 23 px after the word's, and sits this far below the word's middle (the capture's caret ink: x 427-449 px,
  /// y 147-158 px, against the word's ink ending at 404 px).
  static const caretGap = 12 * LiLook.refPx;
  static const caretDrop = 3 * LiLook.refPx;

  /// The clock's disc and the Post pill: 32 dp (84 px) tall, 8 dp (21 px) apart, the pill 16 dp (42 px) from the
  /// right edge.
  static const disc = 84 * LiLook.refPx;
  static const discGap = 21 * LiLook.refPx;
  static const headRight = 42 * LiLook.refPx;

  /// The clock's glyph, drawn so its ink is the capture's 36 px (13.7 dp; `LiGlyph.clock` at 16 dp inks 34 px).
  static const clockGlyph = 17.0;

  /// "Post" sits in a 57.9 dp pill (152 px, `LiLook.postPillWidth`), its words centred; a longer label ("Schedule")
  /// grows the pill with 36 px at each end (LinkedIn's "Post" leaves 39 px around its 74 px of words; Flutter draws the
  /// word 1.6 px wider, which the pill's own width absorbs).
  static const postPad = 36 * LiLook.refPx;

  // --- The words -----------------------------------------------------------------------------------------------------

  /// The words' box: 12.2 dp (32 px) from the left, 16.4 dp (43 px) from the right, its first line 8 dp (21 px) under
  /// the head. In the capture LinkedIn's "Collaborative Posts" tip card sits between the head and the words and
  /// pushes them 280 px (106.7 dp) lower; the tip is LinkedIn's own and is not drawn (spec §6.2).
  static const wordsLeft = 32 * LiLook.refPx;
  static const wordsRight = 43 * LiLook.refPx;
  static const wordsTop = 21 * LiLook.refPx;

  /// LinkedIn's Android field is at least 48 dp tall (`EditText` 48 dp in the dump).
  static const wordsMinHeight = 48.0;

  // --- The foot: the round buttons (spec §6.2) ------------------------------------------------------------------------

  /// The foot's band above the gesture area, 64 dp (168 px): 32 dp discs centred in it, 12.2 dp (32 px) from the right
  /// edge, 8 dp (21 px) apart. Its left part holds the character count and the scheduled time.
  static const foot = 168 * LiLook.refPx;
  static const footSide = 32 * LiLook.refPx;

  /// A glyph on a #E8E8E8 disc: LinkedIn's 75 % black reads #3A3A3A over that grey (spec §0; the capture's discs).
  static const onDisc = LiLook.chipText;

  /// The "Add a photo" glyph at 24 dp inks 14.5 x 11.4 dp, the "+" at 16 dp 12.95 dp: the capture's sizes.
  static const imageGlyph = 24.0;
  static const plusGlyph = 16.0;

  // --- Media under the words -------------------------------------------------------------------------------------------

  /// What the words leave above what the post carries.
  static const mediaTop = 12.0;

  /// The round buttons laid over a photo or the video (remove, ALT): 60 % black, as the website's (`MEDIA_BUTTON`,
  /// rgba(0,0,0,0.6)), with a white glyph.
  static const mediaScrim = LiLook.scrim;
  static const mediaButton = 28.0;

  /// Corners of the picture tiles, the document strip, the poll card and the reposted post's box (the website's 8 px
  /// bordered boxes, web_behaviour §6.8 and the post box's poll preview).
  static const boxRadius = 8.0;

  /// The document strip's badge in the file type's colour (web_behaviour §6.6): PDF, Word, Excel, any other file.
  static const pdfBadge = Color(0xFFC0392B);
  static const wordBadge = Color(0xFF2B579A);
  static const excelBadge = Color(0xFF217346);
  static const fileBadge = Color(0xFF5E6B7A);

  /// The badge's 40 x 48 dp block with 4 dp corners (web_behaviour §6.6).
  static const badgeWidth = 40.0;
  static const badgeHeight = 48.0;

  /// The document strip's light grey (the website's `action.hover`, 4 % black): LinkedIn's #F2F2F2 field grey is the
  /// nearest in the kit.
  static const stripFill = LiLook.fieldFill;

  /// Refusals in words and a count over the limit (the website's `error.main`, web_behaviour §0): LinkedIn's
  /// captures show no error colour.
  static const danger = Color(0xFFBA1A1A);

  /// The poll step's and the schedule step's fields: a 1 dp outline, 4 dp corners, 40 dp tall.
  static const fieldHeight = 40.0;

  /// The chosen poll duration: LinkedIn's selected-pill green (`LiLook.green`, the Reactions sheet's selection).
  static const chosen = LiLook.green;
}

/// The typed words' link style for a mention or a `#topic` as it is typed: the post box's 18 sp words in the
/// link ink and weight of a post's own links (spec §3.3: 700, #0A66C2).
TextStyle composerLinkStyle(TextStyle words) => words.copyWith(color: LiLook.blue, fontWeight: FontWeight.w700);
