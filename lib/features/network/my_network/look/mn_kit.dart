/// LinkedIn Android's My Network, as one kit the My Network screens are drawn with (docs/network/NETWORK.md, "Kit").
///
/// Every number is LinkedIn's, measured on its reference phone (1080 x 2400 px, 2.625 px per dp) from the private
/// captures of 15 Dec 2026: `n02` (Connections), `n10` (the bar's badge), `n11`-`n17` (the My Network tab, its
/// suggestion cards), `n18` (the More tab's rows), `n19` / `n20` (Invitation manager, Received and Sent), and their
/// view dumps. Lengths LinkedIn laid out on whole pixels are written px × [LiLook.refPx], so a golden at the reference
/// density lines up with the capture. Where LinkedIn reuses a piece of Home or of Groups (the pill, the spinner, the
/// group pictures) the kit takes it from there rather than measuring it again.
///
/// The widgets take plain values (names, addresses, words, callbacks): no provider, repository or navigation is read
/// here. Words are the screens' (LinkedIn's English, else the website's `community.json`); the kit's own defaults are
/// the pill words, "Try again", "Search connections", "Sort by" and LinkedIn's screen-reader sentences with the
/// person's name filled in ("Invite Member P01 to connect", "Remove Member P01 as a suggestion").
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../../../../core/config.dart';
import '../../../account/widgets/account_kit.dart' show CoverBand;
import '../../../feed/feed_models.dart';
import '../../../feed/widgets/feed_avatar.dart';
import '../../../groups/people/person_row.dart' show PersonMoreButton;
import '../../../timeline/data/timeline_models.dart' show groupedNumber;
import '../../../timeline/look/li_group_art.dart';
import '../../../timeline/look/li_group_kit.dart' show LiSpinner;
import '../../../timeline/look/li_icons.dart';
import '../../../timeline/look/li_look.dart';

// =====================================================================================================================
// Numbers and type
// =====================================================================================================================

/// LinkedIn's My Network lengths and colours (dp unless a colour). Each group names the capture it was measured on.
abstract final class MnLook {
  static const _px = LiLook.refPx;

  // --- The landing (n11-n17) -----------------------------------------------------------------------------------------

  /// The landing's side margin: its titles start and its cards stand 32 px (12.19 dp) in from each edge (cards at x
  /// 32-528 and 550-1046 px on every capture).
  static const side = 32 * _px;

  /// The warm band between the landing's blocks: 21 px (8 dp) of #E9E5DF (n11, n12). The Invitation manager's band is
  /// [LiLook.window] (#F4F2EE, n19).
  static const bandHeight = 21 * _px;
  static const band = LiLook.groupGap;

  /// A section's title row ("People you may know based on your recent activity"): LinkedIn's is 120 px (45.71 dp), its
  /// 18 sp words' box (56 px, 21.33 dp) 32 px (12.19 dp) down. The app's title is 16 sp (owner, 20 Dec 2026: "Reduce
  /// Font Size" on "Manage my network", "Invites received" and "People you may know from …"), so its box is 16/18 of
  /// LinkedIn's (18.96 dp) with the same 12.19 dp above and below; a wrapped title steps 20 dp a line (1.25 em).
  static const sectionRow = 120 * _px;
  static const sectionTextTop = 32 * _px;
  static const sectionTitleLine = 56 * _px * 16 / 18;
  static const sectionTitlePitch = 20.0;

  /// The 16 dp arrow at a title row's end (n11: its box at x 383.2-399.2 dp, 12.19 dp from the edge, centred on the
  /// words' line).
  static const sectionArrow = 16.0;

  // --- The suggestion card (n11-n17 and their dumps) --------------------------------------------------------------

  /// The gap between the two cards of a row and between rows: 21 px (8 dp).
  static const cardGap = 21 * _px;

  /// The card's corners (fitted on n11: 19.7 px, 7.5 dp) and its edge, 3 px drawn over the cover. On white the edge
  /// reads #E8E8E8 (232); over a cover it darkens it, so it is 9 % black rather than a grey.
  static const cardRadius = 7.5;
  static const cardEdge = Color(0x17000000);

  /// The cover band: 167 px (63.62 dp) from the card's outer top, full width inside the corners.
  static const cardCover = 167 * _px;

  /// The photo: 96 dp, its top 32 px (12.19 dp) below the card's top, centred, with no ring (n12).
  static const cardPhotoTop = 32 * _px;
  static const cardPhoto = 96.0;

  /// The card's one inner length, 32 px (12.19 dp): the words' and the pill's inset at each side (text views 165 dp
  /// wide in a 189.3 dp card), the gap under the photo, above the reason, above the pill, and under the pill.
  static const cardPad = 32 * _px;

  /// The name, 16 sp 600, up to two lines: 49 px (18.67 dp) for the first, 53 px (20.19 dp) for the second (a
  /// two-line name's view is 38.9 dp).
  static const cardNameLine = 49 * _px;
  static const cardNamePitch = 53 * _px;

  /// The headline, 14 sp 400 #666666, up to two lines: 43 px (16.38 dp), then 46 px (17.52 dp; a view of 33.9 dp).
  static const cardLineLine = 43 * _px;
  static const cardLinePitch = 46 * _px;

  /// The reason ("Based on your profile"), 12 sp 400 #666666, centred: 37 px (14.1 dp). A second line (the website's
  /// longer reasons) steps 15 dp (not captured: 1.25 em).
  static const reasonLine = 37 * _px;
  static const reasonPitch = 15.0;

  /// What may lead the reason (a shared connection's face, a place's picture, a glyph): 16 dp, as Home's reason row
  /// (ModuleLook.reasonRow), 11 px (4.19 dp) before the words; a place's square has the website's 4/24 corners.
  static const reasonLead = 16.0;
  static const reasonLeadGap = 11 * _px;
  static const reasonMarkRadius = 16 / 6;

  /// The X that dismisses: a 32 dp disc of 75 % black (#000000BF: (48, 53, 53) over the default cover's (191, 211,
  /// 213)), 8 dp from the card's top and end, a white 16 dp X.
  static const dismiss = 32.0;
  static const dismissInset = 8.0;
  static const dismissGlyph = 16.0;
  static const dismissFill = Color(0xBF000000);

  // --- The pill (Home's LiPill, measured on home-00; the card's is 165 dp wide, n13) -----------------------------

  /// 32 dp tall, fully rounded, a 3 px edge, the words 14 sp 600 with 32 px (12.19 dp) inside each end, a 16 dp
  /// glyph 11 px (4.19 dp) before them.
  static const pill = 32.0;
  static const pillPad = 32 * _px;
  static const pillGlyph = 16.0;
  static const pillGlyphGap = 11 * _px;

  /// How a pill or a circle that waits for the API is drawn (the groups' disabled opacity).
  static const busyOpacity = LiLook.groupDisabledOpacity;

  // --- Invitation answers (not captured: LinkedIn's Ignore and Accept circles) -------------------------------------

  /// A 40 dp circle with a 3 px edge in a 48 dp touch box: Ignore grey (#666666) with a 20 dp X (14.3 dp of ink),
  /// Accept blue with a 24 dp tick; the two stand [circleGap] apart.
  static const circle = 40.0;
  static const circleTouch = 48.0;
  static const circleGap = 8.0;

  // --- A person on a list (n19, n02) -------------------------------------------------------------------------------

  /// A list's side margin: 16 dp (n19's photos and pills, n02's words).
  static const listSide = 16.0;

  /// The row: a 72 dp photo at x 16, the words at x 263 px (100.19 dp), the pill ending 16 dp from the edge and the
  /// words stopping 32 px (12.19 dp) before it; rows step 96.8 dp, so 12.4 dp above and below the photo.
  static const rowPhoto = 72.0;
  static const rowText = 263 * _px;
  static const rowPad = 12.4;
  static const rowTrailingGap = 32 * _px;

  /// The words start 1 px (0.38 dp) above the photo (name at 479.2 dp, photo at 479.6 on n19) and, with a two-line
  /// headline, end on the photo's foot: 72.38 dp of words beside 72 of photo.
  static const rowTextRaise = 1 * _px;

  /// A pill at a row's end stands 58 px (22.1 dp) under the photo's top, not centred on it (that would be 20 dp): n19's
  /// photo and pill tops are 479.6/501.7, 576.4/598.5, 673.1/695.2 and 769.9/792.0 dp (on the picture, photo ink
  /// 1513-1701 px, pill 1571-1654 px). The answer circles were not captured and stay centred on the photo.
  static const rowPillTop = 58 * _px;

  /// The row's words: the name 16 sp 600 in 49 px (18.67 dp); 5 px (1.9 dp) under it the headline, 14 sp 400
  /// #666666, two lines (43 px then 46 px); 10 px (3.81 dp) under that the sub-line, 12 sp 400 #666666, 37 px (14.1
  /// dp). With a two-line headline the words are as tall as the photo.
  static const rowNameLine = 49 * _px;
  static const rowNameGap = 5 * _px;
  static const rowLineLine = 43 * _px;
  static const rowLinePitch = 46 * _px;
  static const rowSubGap = 10 * _px;
  static const rowSubLine = 37 * _px;

  /// An invitation's note: P08's box (#F3F2EF, 8 dp corners, 12 dp inside), 8 dp under the words.
  static const noteFill = Color(0xFFF3F2EF);
  static const noteRadius = 8.0;
  static const notePad = 12.0;
  static const noteGap = 8.0;

  /// A row the reader was sent to (`?focus=`): the app's unread tint (the messaging rows').
  static const tint = Color(0xFFF2F7FD);

  /// The "…" at a row's end: the groups' member rows' ⋮ ([PersonMoreButton]: LinkedIn's 4.2 x 17.1 dp of dots, LI-MEM
  /// §6.3, #404040, in a 48 dp box), so the two people lists draw the same dots. n02 shows no rows (0 connections), so
  /// the captured member row is the nearest LinkedIn measurement. The box ends at the screen's edge, its dots centred
  /// 24 dp in (x 387.43 dp, 1017 px), where the 40 dp box 4 dp in put them before.
  static const moreBox = 48.0;

  // --- A row of places (n18, drawn as a list row: hairlines, not boxes) ---------------------------------------------

  /// 48 dp; a 24 dp glyph at x 45 px (17.14 dp), the words 14 sp 600 #1A1A1A at x 129 px (49.14 dp), both centred on
  /// the row; the chevron #666666 22.5 dp, centred 24.5 dp from the end; a count 14 sp 400 #666666 8 dp before it.
  static const navRow = 48.0;
  static const navGlyphLeft = 45 * _px;
  static const navText = 129 * _px;
  static const navChevron = 22.5;
  static const navChevronCentre = 24.5;
  static const navCountGap = 8.0;

  // --- Tabs (n19, n20: Received | Sent) ------------------------------------------------------------------------------

  /// Each tab 236 px (89.9 dp) wide at least, the row 48 dp; the words 16 sp 600 centred, #01754F when chosen and
  /// #404040 otherwise; a 5 px #01754F underline under the chosen tab, a 3 px #E0E0E0 track under the others, and a
  /// 3 px #E8E8E8 hairline across the screen under the row.
  static const tabMinWidth = 236 * _px;
  static const tabRow = 48.0;

  /// The least room at each end of a tab's words when they outgrow [tabMinWidth] ("Received" leaves 11.8 dp, n19).
  static const tabPad = 8.0;
  static const tabUnderline = 5 * _px;
  static const tabTrack = 3 * _px;
  static const tabTrackColor = Color(0xFFE0E0E0);

  // --- The list header line (n02: "0 connections" with search and sort) ---------------------------------------------

  /// 133 px (50.67 dp) and a hairline under it; the words 16 sp 400 #666666 at x 16 with their baseline 81 px (30.86
  /// dp) down; the magnifier (16 dp, 13.3 dp of ink) and the sliders (16.3 dp: 12.2 x 11.4 dp of ink), #404040, each
  /// centred in a 32 dp box, the two boxes flush with the screen's end (centres 48.2 and 16.0 dp from it).
  static const headerRow = 133 * _px;
  static const headerBaseline = 81 * _px;
  static const headerBox = 32.0;
  static const headerSearchGlyph = 16.0;
  static const headerSortGlyph = 16.3;

  // --- Empty, loading, error (n20) ----------------------------------------------------------------------------------

  /// The picture's 128 dp box 117 px (44.57 dp) under the tabs' hairline; the title 24 sp 600 #1A1A1A, its baseline
  /// 142 px (54.1 dp) under the picture; a sentence 14 sp 400 #666666, its baseline 99 px (37.7 dp) under the title's
  /// (82 px, 31.2 dp, under the picture with no title); an action 53 px under the last words (Groups' empty state).
  static const emptyTop = 117 * _px;
  static const emptyArt = 128.0;

  /// LinkedIn's picture fills its 128 dp box: its ink is 336 x 336 px on n20 (x 372-707, y 456-791), n19 (372-707 x
  /// 540-875) and n01 (372-707 x 1090-1425). The groups' drawings the app uses ([GroupIllustration]: 160 x 120 units,
  /// fitted whole in its square) stand on a shadow from x 24 to x 136 whose foot is at y 112, with every drawing but
  /// the posts' inside its width; drawn at 128 / 112 dp a unit (not the 0.8 of a 128 dp square, which left 90 x 71-74
  /// dp of ink low in the box), the shadow spans the box and stands on its foot, so the space under the picture is
  /// LinkedIn's. The drawings are wider than tall, so 22-30 dp of the box's top stay white.
  static const emptyArtCanvas = Size(160, 120);
  static const emptyArtInkLeft = 24.0;
  static const emptyArtInkRight = 136.0;
  static const emptyArtInkFoot = 112.0;
  static const emptyTitleBaseline = 142 * _px;
  static const emptyBodyBaseline = 99 * _px;
  static const emptyBodyBaselineAlone = 82 * _px;
  static const emptyActionGap = 53 * _px;
  static const emptyText = 304.0;
}

/// The kit's type roles beyond `LiType`'s, made the same way: Roboto in Android's line box, `inherit: false`, the
/// 14 sp roles tracked in as `LiType`'s are.
abstract final class MnType {
  /// A section's title on the landing and above a list: 16 sp, 600, #1A1A1A (LinkedIn's is 18 sp; the owner asked for
  /// smaller on 20 Dec 2026).
  static final sectionTitle = _role('sectionTitle', 16, FontWeight.w600, LiLook.text);

  /// A card's or a row's headline: 14 sp, 400, #666666.
  static final headline = _role('headline', 14, FontWeight.w400, LiLook.secondary);

  /// "12 connections" over a list: 16 sp, 400, #666666.
  static final listCount = _role('listCount', 16, FontWeight.w400, LiLook.secondary);

  /// A row of places' words (14 sp, 600, #1A1A1A) and count (14 sp, 400, #666666).
  static final navLabel = _role('navLabel', 14, FontWeight.w600, LiLook.text);
  static final navCount = _role('navCount', 14, FontWeight.w400, LiLook.secondary);

  /// An accepted invitation's sentence: 14 sp, 400, #1A1A1A.
  static final sentence = _role('sentence', 14, FontWeight.w400, LiLook.text);

  /// The empty state's title (24 sp, 600, #1A1A1A, wrapping at 28.13 dp) and sentence (14 sp, 400, #666666, 16.38).
  static final emptyTitle = _role('emptyTitle', 24, FontWeight.w600, LiLook.text).copyWith(height: 28.13 / 24);
  static final emptyBody = _role('emptyBody', 14, FontWeight.w400, LiLook.secondary).copyWith(height: 16.38 / 14);

  /// A failed page's sentence (14 sp, 400, #666666) and its "Try again" (14 sp, 600, #0A66C2).
  static final error = _role('error', 14, FontWeight.w400, LiLook.secondary);
  static final retry = _role('retry', 14, FontWeight.w600, LiLook.blue);

  /// A place's first letter on its stand-in square (the 16 dp reason mark).
  static final markLetter = _role('markLetter', 9, FontWeight.w600, LiLook.secondary).copyWith(height: 1);

  static TextStyle _role(String role, double size, FontWeight weight, Color color) => TextStyle(
    inherit: false,
    debugLabel: 'MnType.$role',
    fontFamily: 'Roboto',
    fontSize: size,
    fontWeight: weight,
    color: color,
    height: LiType.robotoLine,
    letterSpacing: size == 14 ? (weight == FontWeight.w600 ? LiType.tracking14SemiBold : LiType.tracking14) : 0,
    textBaseline: TextBaseline.alphabetic,
  );
}

// =====================================================================================================================
// Words in LinkedIn's line boxes
// =====================================================================================================================

/// [text] in the height Android gives its TextView: [firstLine] for the first line and [pitch] for each line after,
/// up to [maxLines] (cut with "…"), scaled with the reader's text size. Flutter rounds every line to a whole dp (a 16
/// sp line is 19 dp where Android's is 18.75), so a box sized by Flutter's own lines would grow a pixel or two per line
/// and the card or row would drift from LinkedIn's; this box keeps LinkedIn's height and the words overflow it by the
/// rounding, unclipped (as Home's `LiTextBox`).
///
/// Unlike `LiTextBox` it needs no `LayoutBuilder`, so it answers intrinsic heights: a row of suggestion cards can be
/// as tall as its tallest card ([MnCardRow]). The words are an ordinary [Text] inside, so `find.text` and the screen
/// reader see them. [fill] makes the box as wide as it may be (centred words); otherwise it is as wide as its words.
class MnLines extends SingleChildRenderObjectWidget {
  MnLines(
    this.text, {
    super.key,
    required this.style,
    required this.firstLine,
    this.pitch,
    this.maxLines = 1,
    this.textAlign = TextAlign.start,
    this.fill = false,
  }) : super(
         child: Text(
           text,
           style: _drawn(style, firstLine, pitch, maxLines),
           maxLines: maxLines,
           overflow: TextOverflow.ellipsis,
           textAlign: textAlign,
           textHeightBehavior: maxLines == 1 ? null : liParagraph,
         ),
       );

  final String text;
  final TextStyle style;
  final double firstLine;
  final double? pitch;
  final int maxLines;
  final TextAlign textAlign;
  final bool fill;

  /// One line sits in Roboto's own line box; more lines step [pitch] (the role's height set from it).
  static TextStyle _drawn(TextStyle style, double firstLine, double? pitch, int maxLines) {
    if (maxLines == 1) return style.copyWith(height: LiType.robotoLine);
    final size = style.fontSize ?? 14;
    return style.copyWith(height: (pitch ?? firstLine) / size);
  }

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderMnLines(
    text: text,
    style: _drawn(style, firstLine, pitch, maxLines),
    firstLine: firstLine,
    pitch: pitch,
    maxLines: maxLines,
    fill: fill,
    scaler: MediaQuery.textScalerOf(context),
    direction: Directionality.of(context),
  );

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) {
    (renderObject as _RenderMnLines)
      ..text = text
      ..style = _drawn(style, firstLine, pitch, maxLines)
      ..firstLine = firstLine
      ..pitch = pitch
      ..maxLines = maxLines
      ..fill = fill
      ..scaler = MediaQuery.textScalerOf(context)
      ..direction = Directionality.of(context);
  }
}

class _RenderMnLines extends RenderProxyBox {
  _RenderMnLines({
    required String text,
    required TextStyle style,
    required double firstLine,
    required double? pitch,
    required int maxLines,
    required bool fill,
    required TextScaler scaler,
    required TextDirection direction,
  }) : _text = text,
       _style = style,
       _firstLine = firstLine,
       _pitch = pitch,
       _maxLines = maxLines,
       _fill = fill,
       _scaler = scaler,
       _direction = direction;

  final TextPainter _painter = TextPainter();

  String _text;
  set text(String value) {
    if (value == _text) return;
    _text = value;
    markNeedsLayout();
  }

  TextStyle _style;
  set style(TextStyle value) {
    if (value == _style) return;
    _style = value;
    markNeedsLayout();
  }

  double _firstLine;
  set firstLine(double value) {
    if (value == _firstLine) return;
    _firstLine = value;
    markNeedsLayout();
  }

  double? _pitch;
  set pitch(double? value) {
    if (value == _pitch) return;
    _pitch = value;
    markNeedsLayout();
  }

  int _maxLines;
  set maxLines(int value) {
    if (value == _maxLines) return;
    _maxLines = value;
    markNeedsLayout();
  }

  bool _fill;
  set fill(bool value) {
    if (value == _fill) return;
    _fill = value;
    markNeedsLayout();
  }

  TextScaler _scaler;
  set scaler(TextScaler value) {
    if (value == _scaler) return;
    _scaler = value;
    markNeedsLayout();
  }

  TextDirection _direction;
  set direction(TextDirection value) {
    if (value == _direction) return;
    _direction = value;
    markNeedsLayout();
  }

  /// LinkedIn's height for the words laid out [width] wide: the first line, then a pitch for each line after.
  double _heightFor(double width) {
    _painter
      ..text = TextSpan(text: _text, style: _style)
      ..textDirection = _direction
      ..textScaler = _scaler
      ..maxLines = _maxLines
      ..ellipsis = '…'
      ..textHeightBehavior = _maxLines == 1 ? null : liParagraph
      ..layout(maxWidth: width);
    final lines = _painter.computeLineMetrics().length.clamp(1, math.max(1, _maxLines));
    final size = _style.fontSize ?? 14;
    final factor = _scaler.scale(size) / size;
    return (_firstLine + (lines - 1) * (_pitch ?? _firstLine)) * factor;
  }

  BoxConstraints _childConstraints(BoxConstraints c) =>
      _fill && c.hasBoundedWidth ? BoxConstraints.tightFor(width: c.maxWidth) : BoxConstraints(maxWidth: c.maxWidth);

  @override
  void performLayout() {
    final c = constraints;
    final child = this.child!;
    child.layout(_childConstraints(c), parentUsesSize: true);
    size = c.constrain(Size(child.size.width, _heightFor(c.maxWidth)));
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final width = child!.getDryLayout(_childConstraints(constraints)).width;
    return constraints.constrain(Size(width, _heightFor(constraints.maxWidth)));
  }

  @override
  double computeMinIntrinsicHeight(double width) => _heightFor(width);

  @override
  double computeMaxIntrinsicHeight(double width) => _heightFor(width);

  @override
  void dispose() {
    _painter.dispose();
    super.dispose();
  }
}

// =====================================================================================================================
// Photos
// =====================================================================================================================

/// A person's photo in a circle, [size] dp; their initials on the app's tint when [url] is null or cannot be had
/// (never a broken picture). [url] is the API's value: an `/uploads/…` path or a whole address. Left out of the
/// semantics tree unless given a [semanticLabel] (the rows and cards name the person themselves).
class MnAvatar extends StatelessWidget {
  const MnAvatar({super.key, required this.name, this.url, required this.size, this.semanticLabel});

  final String name;
  final String? url;
  final double size;
  final String? semanticLabel;

  /// The first letters of the first and last words of [name], upper-cased ("Member P01" → "MP"); "?" for no name.
  static String initialsOf(String name) {
    final words = name.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    if (words.isEmpty) return '?';
    final first = words.first.characters.first;
    final last = words.length > 1 ? words.last.characters.first : '';
    return '$first$last'.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final address = AppConfig.absoluteUrl(url);
    final avatar = FeedAvatar(
      photo: address == null ? null : FeedPicture.network(address),
      initials: initialsOf(name),
      size: size,
      label: semanticLabel,
    );
    return semanticLabel == null ? ExcludeSemantics(child: avatar) : avatar;
  }
}

// =====================================================================================================================
// Pills and circles
// =====================================================================================================================

/// The states of LinkedIn's people pill and their English words. Connect and Follow are actions (outlined blue, with
/// Follow's plus); the others are drawn grey: Pending (the clock), Connected and Following (the tick), Message and
/// Withdraw (no glyph). LinkedIn's suggestion card says "Connect" with no glyph (n11-n17), as Home's module does.
enum MnPillKind {
  connect('Connect', null, false),
  pending('Pending', LiGlyph.clock, true),
  connected('Connected', LiGlyph.check, true),
  message('Message', null, true),
  follow('Follow', LiGlyph.plus, false),
  following('Following', LiGlyph.check, true),
  withdraw('Withdraw', null, true);

  const MnPillKind(this.label, this.glyph, this.grey);

  /// The words LinkedIn's pill says in this state.
  final String label;

  /// The 16 dp glyph before the words, if any.
  final LiGlyph? glyph;

  /// Drawn in LinkedIn's secondary grey (#666666) rather than its blue.
  final bool grey;
}

/// LinkedIn's people pill ([MnLook.pill]): 32 dp tall, fully rounded, a 3 px edge, the words 14 sp 600 12.19 dp inside
/// each end, the kind's glyph 16 dp before them. [label] overrides the kind's words. [expand] makes it as wide as it may
/// be with its words centred (the suggestion card's); otherwise it hugs them. [busy] dims it and ignores taps while a
/// request runs. With no [onTap] it is a state, not a button (Connected). [semanticLabel] is LinkedIn's sentence with
/// the person's name ("Invite Member P01 to connect"); the words when null.
class MnPill extends StatelessWidget {
  const MnPill({
    super.key,
    required this.kind,
    this.onTap,
    this.label,
    this.semanticLabel,
    this.expand = false,
    this.busy = false,
  });

  final MnPillKind kind;
  final VoidCallback? onTap;
  final String? label;
  final String? semanticLabel;
  final bool expand;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final ink = kind.grey ? LiLook.secondary : LiLook.blue;
    final shape = StadiumBorder(
      side: BorderSide(color: ink, width: LiLook.hairline),
    );
    final words = label ?? kind.label;
    final glyph = kind.glyph;
    final tap = busy ? null : onTap;
    final text = Text(
      words,
      style: LiType.pill.copyWith(color: ink),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
    final content = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (glyph != null) ...[
          LiIcon(glyph, size: MnLook.pillGlyph, color: ink),
          const SizedBox(width: MnLook.pillGlyphGap),
        ],
        // Only a pill with a bounded width can cut its words; a hugging one is as wide as they are.
        if (expand) Flexible(child: text) else text,
      ],
    );
    return Semantics(
      container: true,
      button: onTap != null,
      enabled: onTap == null ? null : !busy,
      label: semanticLabel ?? words,
      onTap: tap,
      excludeSemantics: true,
      child: Opacity(
        opacity: busy ? MnLook.busyOpacity : 1,
        child: SizedBox(
          height: MnLook.pill,
          width: expand ? double.infinity : null,
          child: Material(
            color: LiLook.white,
            shape: shape,
            child: InkWell(
              customBorder: shape,
              onTap: tap,
              excludeFromSemantics: true,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: MnLook.pillPad),
                child: expand ? Center(child: content) : content,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// An invitation's two answers.
enum MnCircleKind { ignore, accept }

/// LinkedIn's circled answer of an invitation row: Ignore (a grey X) or Accept (a blue tick), a 40 dp circle with a
/// 3 px edge in a 48 dp touch box ([MnLook.circle]). [semanticLabel] is required: "Ignore Member P01's invitation",
/// "Accept Member P01's invitation". [busy] dims it and ignores taps.
class MnCircleButton extends StatelessWidget {
  const MnCircleButton({super.key, required this.kind, required this.semanticLabel, this.onTap, this.busy = false});

  final MnCircleKind kind;
  final String semanticLabel;
  final VoidCallback? onTap;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final accept = kind == MnCircleKind.accept;
    final ink = accept ? LiLook.blue : LiLook.secondary;
    final tap = busy ? null : onTap;
    final shape = CircleBorder(
      side: BorderSide(color: ink, width: LiLook.hairline),
    );
    return Semantics(
      container: true,
      button: true,
      enabled: tap != null,
      label: semanticLabel,
      onTap: tap,
      excludeSemantics: true,
      child: Opacity(
        opacity: busy ? MnLook.busyOpacity : 1,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: tap,
          excludeFromSemantics: true,
          child: SizedBox.square(
            dimension: MnLook.circleTouch,
            child: Center(
              child: Material(
                color: LiLook.white,
                shape: shape,
                child: InkWell(
                  customBorder: shape,
                  onTap: tap,
                  excludeFromSemantics: true,
                  child: SizedBox.square(
                    dimension: MnLook.circle,
                    child: Center(
                      child: accept
                          ? LiIcon(LiGlyph.check, size: 24, color: ink)
                          : LiIcon(LiGlyph.close, size: 20, color: ink),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// =====================================================================================================================
// People you may know
// =====================================================================================================================

/// LinkedIn's People-you-may-know card (n11-n17; numbers in [MnLook]'s "suggestion card"): the cover band, the 96 dp
/// photo over it, the X that dismisses at the top end, the name (two lines at most), the headline (two lines at most),
/// then at the card's foot the reason line and the pill as wide as the card.
///
/// * [cover] is the member's own banner as the API sends it (`coverImage`: a ready-made cover's key or an
///   `/uploads/…` picture), drawn as their profile draws it (`CoverBand`): with none, the profile's default band, as
///   the website's tile does.
/// * The reason line may be led by a shared connection's face ([reasonPhotoUrl] / [reasonPhotoName]: initials when
///   there is no picture), a place's square picture ([reasonMarkUrl] / [reasonMarkName]: its first letter on warm
///   grey when there is none) or a 16 dp [reasonGlyph], in that order; with none it is centred words. No [reason], no
///   line (the website's MEMBER).
/// * [pill] is the card's state; [onPill] its tap (none: a state, e.g. Connected); [pillBusy] while a request runs.
/// * The screen-reader sentences default to LinkedIn's with the name filled in ([pillSentence]): "Invite Member P01 to
///   connect" (Pending: "Invitation to Member P01 pending. Withdraw it", Connected: "Connected with Member P01"), and
///   "Remove Member P01 as a suggestion" for the X.
///
/// A card is as tall as its words; in a row ([MnCardRow], [mnSuggestionGrid]) the tallest card sets the row's height
/// and each card keeps its reason and pill at its foot, as LinkedIn's do.
class MnSuggestionCard extends StatelessWidget {
  const MnSuggestionCard({
    super.key,
    required this.name,
    this.headline,
    this.reason,
    this.reasonPhotoUrl,
    this.reasonPhotoName,
    this.reasonMarkUrl,
    this.reasonMarkName,
    this.reasonGlyph,
    this.photoUrl,
    this.cover,
    this.pill = MnPillKind.connect,
    this.pillLabel,
    this.onPill,
    this.pillSemanticLabel,
    this.pillBusy = false,
    this.onDismiss,
    this.dismissSemanticLabel,
    this.onOpen,
    this.openSemanticLabel,
  });

  final String name;
  final String? headline;
  final String? reason;
  final String? reasonPhotoUrl;
  final String? reasonPhotoName;
  final String? reasonMarkUrl;
  final String? reasonMarkName;
  final LiGlyph? reasonGlyph;
  final String? photoUrl;
  final String? cover;
  final MnPillKind pill;
  final String? pillLabel;
  final VoidCallback? onPill;
  final String? pillSemanticLabel;
  final bool pillBusy;
  final VoidCallback? onDismiss;
  final String? dismissSemanticLabel;

  /// Opens the person's profile (a tap on the cover, photo, name or headline).
  final VoidCallback? onOpen;

  /// What a screen reader says for the part that opens the profile; the name and headline when null.
  final String? openSemanticLabel;

  /// LinkedIn's sentence for a people pill naming [name] (also for the rows' pills).
  static String pillSentence(MnPillKind kind, String name) => switch (kind) {
    MnPillKind.connect => 'Invite $name to connect',
    MnPillKind.pending => 'Invitation to $name pending. Withdraw it',
    MnPillKind.connected => 'Connected with $name',
    MnPillKind.message => 'Message $name',
    MnPillKind.follow => 'Follow $name',
    MnPillKind.following => 'Following $name. Unfollow',
    MnPillKind.withdraw => 'Withdraw invitation to $name',
  };

  @override
  Widget build(BuildContext context) {
    final line = headline;
    final head = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: MnLook.cardPhotoTop + MnLook.cardPhoto,
          child: Stack(
            children: [
              Positioned(
                left: 0,
                top: 0,
                right: 0,
                height: MnLook.cardCover,
                child: ExcludeSemantics(child: CoverBand(cover: cover)),
              ),
              Positioned(
                left: 0,
                top: MnLook.cardPhotoTop,
                right: 0,
                child: Center(
                  child: MnAvatar(name: name, url: photoUrl, size: MnLook.cardPhoto),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: MnLook.cardPad),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: MnLook.cardPad),
          child: MnLines(
            name,
            style: LiType.moduleName,
            firstLine: MnLook.cardNameLine,
            pitch: MnLook.cardNamePitch,
            maxLines: 2,
            textAlign: TextAlign.center,
            fill: true,
          ),
        ),
        if (line != null && line.trim().isNotEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: MnLook.cardPad),
            child: MnLines(
              line,
              style: MnType.headline,
              firstLine: MnLook.cardLineLine,
              pitch: MnLook.cardLinePitch,
              maxLines: 2,
              textAlign: TextAlign.center,
              fill: true,
            ),
          ),
      ],
    );
    final why = reason;
    final foot = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: MnLook.cardPad),
        if (why != null && why.trim().isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: MnLook.cardPad),
            child: _ReasonLine(text: why, lead: _reasonLead()),
          ),
          const SizedBox(height: MnLook.cardPad),
        ],
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: MnLook.cardPad),
          child: MnPill(
            kind: pill,
            label: pillLabel,
            onTap: onPill,
            busy: pillBusy,
            expand: true,
            semanticLabel: pillSemanticLabel ?? pillSentence(pill, name),
          ),
        ),
        const SizedBox(height: MnLook.cardPad),
      ],
    );
    const shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.all(Radius.circular(MnLook.cardRadius)),
      side: BorderSide(color: MnLook.cardEdge, width: LiLook.hairline),
    );
    final open = onOpen;
    return Semantics(
      container: true,
      explicitChildNodes: true,
      child: Material(
        color: LiLook.white,
        shape: shape,
        clipBehavior: Clip.antiAlias,
        child: Stack(
          fit: StackFit.passthrough,
          children: [
            _HeadFoot(
              head: Semantics(
                container: true,
                button: open != null,
                label: openSemanticLabel ?? [name, if (line != null && line.trim().isNotEmpty) line].join(', '),
                onTap: open,
                excludeSemantics: true,
                child: InkWell(onTap: open, excludeFromSemantics: true, child: head),
              ),
              foot: foot,
            ),
            if (onDismiss != null)
              Positioned(
                top: MnLook.dismissInset,
                right: MnLook.dismissInset,
                child: _DismissButton(
                  onTap: onDismiss!,
                  semanticLabel: dismissSemanticLabel ?? 'Remove $name as a suggestion',
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget? _reasonLead() {
    final faceName = reasonPhotoName;
    if (reasonPhotoUrl != null || faceName != null) {
      return MnAvatar(name: faceName ?? '', url: reasonPhotoUrl, size: MnLook.reasonLead);
    }
    if (reasonMarkUrl != null || reasonMarkName != null) {
      return _PlaceMark(url: reasonMarkUrl, name: reasonMarkName ?? '');
    }
    final glyph = reasonGlyph;
    if (glyph != null) return LiIcon(glyph, size: MnLook.reasonLead, color: LiLook.secondary);
    return null;
  }
}

/// The reason under a card's words: centred words, or [lead] and the words centred together.
class _ReasonLine extends StatelessWidget {
  const _ReasonLine({required this.text, required this.lead});

  final String text;
  final Widget? lead;

  @override
  Widget build(BuildContext context) {
    final mark = lead;
    if (mark == null) {
      return MnLines(
        text,
        style: LiType.moduleReason,
        firstLine: MnLook.reasonLine,
        pitch: MnLook.reasonPitch,
        maxLines: 2,
        textAlign: TextAlign.center,
        fill: true,
      );
    }
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        SizedBox.square(dimension: MnLook.reasonLead, child: mark),
        const SizedBox(width: MnLook.reasonLeadGap),
        Flexible(
          child: MnLines(
            text,
            style: LiType.moduleReason,
            firstLine: MnLook.reasonLine,
            pitch: MnLook.reasonPitch,
            maxLines: 2,
          ),
        ),
      ],
    );
  }
}

/// A place's 16 dp square picture on the reason line (a company's logo, a chapter's or a council's picture); its
/// first letter on warm grey without one, or when it cannot be had.
class _PlaceMark extends StatelessWidget {
  const _PlaceMark({required this.url, required this.name});

  final String? url;
  final String name;

  @override
  Widget build(BuildContext context) {
    final letter = name.trim().isEmpty ? '' : name.trim().characters.first.toUpperCase();
    final standIn = ColoredBox(
      color: LiLook.ghostDisc,
      child: Center(
        child: Text(letter, style: MnType.markLetter, textScaler: TextScaler.noScaling),
      ),
    );
    final address = AppConfig.absoluteUrl(url);
    return ExcludeSemantics(
      child: ClipRRect(
        borderRadius: const BorderRadius.all(Radius.circular(MnLook.reasonMarkRadius)),
        child: SizedBox.square(
          dimension: MnLook.reasonLead,
          child: address == null
              ? standIn
              : Image.network(
                  address,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => standIn,
                  frameBuilder: (_, child, frame, sync) => frame == null && !sync ? standIn : child,
                ),
        ),
      ),
    );
  }
}

/// The card's X: a 32 dp disc of 75 % black with a white 16 dp X.
class _DismissButton extends StatelessWidget {
  const _DismissButton({required this.onTap, required this.semanticLabel});

  final VoidCallback onTap;
  final String semanticLabel;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    label: semanticLabel,
    onTap: onTap,
    excludeSemantics: true,
    child: Material(
      color: MnLook.dismissFill,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        excludeFromSemantics: true,
        child: const SizedBox.square(
          dimension: MnLook.dismiss,
          child: Center(
            child: LiIcon(LiGlyph.close, size: MnLook.dismissGlyph, color: LiLook.white),
          ),
        ),
      ),
    ),
  );
}

/// Lays [head] at the top and [foot] at the bottom of whatever height it is given (a row's tallest card); with no
/// height to fill it is the two stacked. Answers intrinsic sizes, so [MnCardRow] can ask a card how tall it wants to be.
class _HeadFoot extends MultiChildRenderObjectWidget {
  _HeadFoot({required Widget head, required Widget foot}) : super(children: [head, foot]);

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderHeadFoot();
}

class _HeadFootData extends ContainerBoxParentData<RenderBox> {}

class _RenderHeadFoot extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _HeadFootData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _HeadFootData> {
  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _HeadFootData) child.parentData = _HeadFootData();
  }

  RenderBox get _head => firstChild!;
  RenderBox get _foot => lastChild!;

  BoxConstraints _childConstraints(BoxConstraints c) =>
      c.hasBoundedWidth ? BoxConstraints.tightFor(width: c.maxWidth) : const BoxConstraints();

  @override
  void performLayout() {
    final c = constraints;
    final inner = _childConstraints(c);
    _head.layout(inner, parentUsesSize: true);
    _foot.layout(inner, parentUsesSize: true);
    final width = c.hasBoundedWidth ? c.maxWidth : math.max(_head.size.width, _foot.size.width);
    size = c.constrain(Size(width, math.max(c.minHeight, _head.size.height + _foot.size.height)));
    (_head.parentData! as _HeadFootData).offset = Offset.zero;
    (_foot.parentData! as _HeadFootData).offset = Offset(0, size.height - _foot.size.height);
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final inner = _childConstraints(constraints);
    final head = _head.getDryLayout(inner);
    final foot = _foot.getDryLayout(inner);
    final width = constraints.hasBoundedWidth ? constraints.maxWidth : math.max(head.width, foot.width);
    return constraints.constrain(Size(width, math.max(constraints.minHeight, head.height + foot.height)));
  }

  @override
  double computeMinIntrinsicHeight(double width) =>
      _head.getMinIntrinsicHeight(width) + _foot.getMinIntrinsicHeight(width);

  @override
  double computeMaxIntrinsicHeight(double width) =>
      _head.getMaxIntrinsicHeight(width) + _foot.getMaxIntrinsicHeight(width);

  @override
  double computeMinIntrinsicWidth(double height) =>
      math.max(_head.getMinIntrinsicWidth(double.infinity), _foot.getMinIntrinsicWidth(double.infinity));

  @override
  double computeMaxIntrinsicWidth(double height) =>
      math.max(_head.getMaxIntrinsicWidth(double.infinity), _foot.getMaxIntrinsicWidth(double.infinity));

  @override
  void paint(PaintingContext context, Offset offset) => defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}

/// Two suggestion cards side by side as LinkedIn lays them (n11-n17): each as wide as the other, [MnLook.cardGap]
/// apart, the row as tall as its taller card. A row of one ([right] null) keeps the card at half the width.
class MnCardRow extends StatelessWidget {
  const MnCardRow({super.key, required this.left, this.right});

  final Widget left;
  final Widget? right;

  @override
  Widget build(BuildContext context) => IntrinsicHeight(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(child: left),
        const SizedBox(width: MnLook.cardGap),
        Expanded(child: right ?? const SizedBox.shrink()),
      ],
    ),
  );
}

/// The two-column grid of [count] cards from [builder] as a sliver, with LinkedIn's side margin ([MnLook.side]) and
/// gaps ([MnLook.cardGap]); rows are built as they scroll into view.
Widget mnSuggestionGrid({required int count, required IndexedWidgetBuilder builder}) => SliverPadding(
  padding: const EdgeInsets.symmetric(horizontal: MnLook.side),
  sliver: SliverList.builder(
    itemCount: (count + 1) ~/ 2,
    itemBuilder: (context, row) {
      final first = row * 2;
      return Padding(
        padding: EdgeInsets.only(top: row == 0 ? 0 : MnLook.cardGap),
        child: MnCardRow(left: builder(context, first), right: first + 1 < count ? builder(context, first + 1) : null),
      );
    },
  ),
);

// =====================================================================================================================
// People on lists
// =====================================================================================================================

/// A person on a list (invitations, connections, following, search; n19): the 72 dp photo, the name with " • 2nd"
/// after it when [degree] is given, the headline (two lines), [subLine] ("12 mutual connections", "Connected 2 weeks
/// ago"), an invitation's [note] in its grey box, and at the end [trailing] (an [MnPill], or [MnCircleButton]s in a
/// Row) and LinkedIn's ⋮ when [onMore] is given; both centred on the photo. [tinted] draws the row in the unread tint
/// (`?focus=`). [divider] draws a hairline under the row from the words' start. The part of the row that opens the
/// profile reads [openSemanticLabel] (else the name, degree, headline and sub-line); the trailing controls are their
/// own buttons.
class MnPersonRow extends StatelessWidget {
  const MnPersonRow({
    super.key,
    required this.name,
    this.degree,
    this.headline,
    this.subLine,
    this.note,
    this.photoUrl,
    this.trailing,
    this.onMore,
    this.moreSemanticLabel,
    this.onTap,
    this.openSemanticLabel,
    this.tinted = false,
    this.photoSize,
    this.divider = true,
  });

  final String name;

  /// "1st", "2nd", "3rd+": LinkedIn's degree after the name.
  final String? degree;
  final String? headline;
  final String? subLine;
  final String? note;
  final String? photoUrl;
  final Widget? trailing;
  final VoidCallback? onMore;

  /// "More actions for `name`" when null.
  final String? moreSemanticLabel;
  final VoidCallback? onTap;
  final String? openSemanticLabel;
  final bool tinted;

  /// The photo's size: [MnLook.rowPhoto] (72 dp) when null.
  final double? photoSize;
  final bool divider;

  @override
  Widget build(BuildContext context) {
    final line = headline;
    final sub = subLine;
    final words = note;
    final shownDegree = degree;
    final words1 = <Widget>[
      Row(
        children: [
          Flexible(
            child: MnLines(name, style: LiType.moduleName, firstLine: MnLook.rowNameLine),
          ),
          if (shownDegree != null) Text(' • $shownDegree', style: LiType.degree, maxLines: 1),
        ],
      ),
      if (line != null && line.trim().isNotEmpty) ...[
        const SizedBox(height: MnLook.rowNameGap),
        MnLines(line, style: MnType.headline, firstLine: MnLook.rowLineLine, pitch: MnLook.rowLinePitch, maxLines: 2),
      ],
      if (sub != null && sub.trim().isNotEmpty) ...[
        const SizedBox(height: MnLook.rowSubGap),
        MnLines(sub, style: LiType.moduleReason, firstLine: MnLook.rowSubLine),
      ],
      if (words != null && words.trim().isNotEmpty) ...[const SizedBox(height: MnLook.noteGap), _NoteBox(text: words)],
    ];
    return _RowFrame(
      name: name,
      photoUrl: photoUrl,
      photoSize: photoSize ?? MnLook.rowPhoto,
      words: words1,
      openLabel:
          openSemanticLabel ??
          [
            name,
            ?shownDegree,
            if (line != null && line.trim().isNotEmpty) line,
            if (sub != null && sub.trim().isNotEmpty) sub,
            if (words != null && words.trim().isNotEmpty) words,
          ].join(', '),
      onTap: onTap,
      trailing: trailing,
      onMore: onMore,
      moreLabel: moreSemanticLabel ?? 'More actions for $name',
      tinted: tinted,
      divider: divider,
    );
  }
}

/// An invitation the reader accepted, kept in its place (the website's): the photo, [sentence] ("You and Member P01
/// are now connected", built by the screen) and a Message pill.
class MnAcceptedRow extends StatelessWidget {
  const MnAcceptedRow({
    super.key,
    required this.name,
    required this.sentence,
    this.photoUrl,
    this.onMessage,
    this.messageSemanticLabel,
    this.messageKey,
    this.onTap,
    this.tinted = false,
    this.divider = true,
  });

  final String name;
  final String sentence;
  final String? photoUrl;
  final VoidCallback? onMessage;

  /// "Message `name`" when null.
  final String? messageSemanticLabel;

  /// The Message pill's key, so a test or a deep link finds it without its sentence.
  final Key? messageKey;
  final VoidCallback? onTap;
  final bool tinted;
  final bool divider;

  @override
  Widget build(BuildContext context) => _RowFrame(
    name: name,
    photoUrl: photoUrl,
    photoSize: MnLook.rowPhoto,
    words: [
      MnLines(
        sentence,
        style: MnType.sentence.copyWith(height: 1.25),
        firstLine: MnLook.rowLineLine,
        pitch: MnLook.rowLinePitch,
        maxLines: 3,
      ),
    ],
    openLabel: sentence,
    onTap: onTap,
    trailing: onMessage == null
        ? null
        : MnPill(
            key: messageKey,
            kind: MnPillKind.message,
            onTap: onMessage,
            semanticLabel: messageSemanticLabel ?? MnSuggestionCard.pillSentence(MnPillKind.message, name),
          ),
    onMore: null,
    moreLabel: '',
    tinted: tinted,
    divider: divider,
  );
}

/// The frame both list rows share: photo, words, trailing controls, the tint and the hairline.
class _RowFrame extends StatelessWidget {
  const _RowFrame({
    required this.name,
    required this.photoUrl,
    required this.photoSize,
    required this.words,
    required this.openLabel,
    required this.onTap,
    required this.trailing,
    required this.onMore,
    required this.moreLabel,
    required this.tinted,
    required this.divider,
  });

  final String name;
  final String? photoUrl;
  final double photoSize;
  final List<Widget> words;
  final String openLabel;
  final VoidCallback? onTap;
  final Widget? trailing;
  final VoidCallback? onMore;
  final String moreLabel;
  final bool tinted;
  final bool divider;

  /// Where [end] stands beside the photo: a pill [MnLook.rowPillTop] under the photo's top (n19; with another photo
  /// size, as far below its centre line), anything else (the answer circles) centred on it.
  Widget _trailing(Widget end) {
    final pill = end is MnPill;
    return Container(
      height: photoSize,
      margin: const EdgeInsets.only(top: MnLook.rowTextRaise),
      alignment: pill ? Alignment.topCenter : Alignment.center,
      padding: pill
          ? EdgeInsets.only(top: math.max(0, MnLook.rowPillTop + (photoSize - MnLook.rowPhoto) / 2))
          : EdgeInsets.zero,
      child: end,
    );
  }

  @override
  Widget build(BuildContext context) {
    final end = trailing;
    final more = onMore;
    const photoGap = MnLook.rowText - MnLook.listSide - MnLook.rowPhoto;
    final textLeft = MnLook.listSide + photoSize + photoGap;
    final info = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: MnLook.rowTextRaise),
          child: MnAvatar(name: name, url: photoUrl, size: photoSize),
        ),
        const SizedBox(width: photoGap),
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: words,
          ),
        ),
      ],
    );
    return Material(
      color: tinted ? MnLook.tint : LiLook.white,
      child: InkWell(
        onTap: onTap,
        excludeFromSemantics: true,
        child: Stack(
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(
                MnLook.listSide,
                MnLook.rowPad - MnLook.rowTextRaise,
                // The ⋮'s 48 dp box reaches the edge, its dots 24 dp in (MnLook.moreBox).
                more != null ? 0 : MnLook.listSide,
                MnLook.rowPad,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Semantics(
                      container: true,
                      button: onTap != null,
                      label: openLabel,
                      onTap: onTap,
                      excludeSemantics: true,
                      child: info,
                    ),
                  ),
                  if (end != null) ...[const SizedBox(width: MnLook.rowTrailingGap), _trailing(end)],
                  if (more != null)
                    Container(
                      height: photoSize,
                      margin: const EdgeInsets.only(top: MnLook.rowTextRaise),
                      alignment: Alignment.center,
                      // The slot is the kit's; the button, its dots and its touch box are the groups' rows'.
                      child: SizedBox.square(
                        dimension: MnLook.moreBox,
                        child: PersonMoreButton(semanticLabel: moreLabel, onTap: more),
                      ),
                    ),
                ],
              ),
            ),
            if (divider)
              Positioned(
                left: textLeft,
                right: 0,
                bottom: 0,
                height: LiLook.hairline,
                child: const ColoredBox(color: LiLook.divider),
              ),
          ],
        ),
      ),
    );
  }
}

/// An invitation's note in P08's grey box.
class _NoteBox extends StatelessWidget {
  const _NoteBox({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      color: MnLook.noteFill,
      borderRadius: BorderRadius.all(Radius.circular(MnLook.noteRadius)),
    ),
    child: Padding(
      padding: const EdgeInsets.all(MnLook.notePad),
      child: Text(text, style: MnType.sentence.copyWith(height: 1.25), textHeightBehavior: liParagraph),
    ),
  );
}

/// A glyph that is a button: [glyph] centred in a [width] x [height] box, #404040.
class _GlyphButton extends StatelessWidget {
  const _GlyphButton({
    required this.glyph,
    required this.glyphSize,
    required this.width,
    required this.height,
    required this.semanticLabel,
    required this.onTap,
  });

  final LiGlyph glyph;
  final double glyphSize;
  final double width;
  final double height;
  final String semanticLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    label: semanticLabel,
    onTap: onTap,
    excludeSemantics: true,
    child: InkResponse(
      onTap: onTap,
      excludeFromSemantics: true,
      radius: math.max(width, height) / 2,
      child: SizedBox(
        width: width,
        height: height,
        child: Center(child: LiIcon(glyph, size: glyphSize)),
      ),
    ),
  );
}

// =====================================================================================================================
// Titles, rows of places, tabs, the list header
// =====================================================================================================================

/// The warm band between blocks: [MnLook.bandHeight] (8 dp) of [color] (#E9E5DF on the landing; [LiLook.window] on
/// the Invitation manager).
class MnBand extends StatelessWidget {
  const MnBand({super.key, this.height = MnLook.bandHeight, this.color = MnLook.band});

  final double height;
  final Color color;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: height,
    width: double.infinity,
    child: ColoredBox(color: color),
  );
}

/// A section's title over its cards or rows (n11: "People you may know based on your recent activity"): 16 sp 600
/// #1A1A1A ([MnType.sectionTitle]), 12.19 dp from the top and the bottom of its row, two lines at most, [left] in from the start ([MnLook.side] on the
/// landing, [MnLook.listSide] over a list) and as far from the end. With [onTap] it is a button and ends in LinkedIn's
/// 16 dp arrow (n11's "Invitations" row); [trailing] replaces the arrow.
class MnSectionHeader extends StatelessWidget {
  const MnSectionHeader({
    super.key,
    required this.title,
    this.trailing,
    this.onTap,
    this.semanticLabel,
    this.left = MnLook.side,
  });

  final String title;
  final Widget? trailing;
  final VoidCallback? onTap;
  final String? semanticLabel;
  final double left;

  @override
  Widget build(BuildContext context) {
    final tap = onTap;
    final end = trailing ?? (tap == null ? null : const LiIcon(LiGlyph.arrowRight, size: MnLook.sectionArrow));
    final row = Padding(
      padding: EdgeInsets.fromLTRB(left, MnLook.sectionTextTop, left, MnLook.sectionTextTop),
      child: Row(
        children: [
          Expanded(
            child: MnLines(
              title,
              style: MnType.sectionTitle,
              firstLine: MnLook.sectionTitleLine,
              pitch: MnLook.sectionTitlePitch,
              maxLines: 2,
            ),
          ),
          if (end != null) ...[const SizedBox(width: 8), end],
        ],
      ),
    );
    if (tap == null) return Semantics(header: true, child: row);
    return Semantics(
      container: true,
      button: true,
      header: true,
      label: semanticLabel ?? title,
      onTap: tap,
      excludeSemantics: true,
      child: InkWell(onTap: tap, excludeFromSemantics: true, child: row),
    );
  }
}

/// A row of a list of places (LinkedIn's More tab, n18, drawn as a list row with a hairline rather than its box):
/// 48 dp, an optional 24 dp [glyph] (a `LiIcon(…, size: 24)`), the [label], the [count] at the end (none when null;
/// "0" is drawn), then the chevron. [semanticLabel] defaults to "`label`, `count`".
class MnNavRow extends StatelessWidget {
  const MnNavRow({
    super.key,
    required this.label,
    this.count,
    this.glyph,
    this.onTap,
    this.semanticLabel,
    this.divider = true,
  });

  final String label;
  final int? count;
  final Widget? glyph;
  final VoidCallback? onTap;
  final String? semanticLabel;
  final bool divider;

  @override
  Widget build(BuildContext context) {
    final mark = glyph;
    final shown = count == null ? null : groupedNumber(count!);
    final textLeft = mark == null ? MnLook.listSide : MnLook.navText;
    return Semantics(
      container: true,
      button: onTap != null,
      label: semanticLabel ?? [label, ?shown].join(', '),
      onTap: onTap,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        excludeFromSemantics: true,
        child: SizedBox(
          height: MnLook.navRow,
          child: Stack(
            children: [
              if (mark != null)
                Positioned(
                  left: MnLook.navGlyphLeft,
                  top: (MnLook.navRow - 24) / 2,
                  child: SizedBox.square(dimension: 24, child: mark),
                ),
              Positioned.fill(
                left: textLeft,
                child: Row(
                  children: [
                    Expanded(
                      child: Text(label, style: MnType.navLabel, maxLines: 1, overflow: TextOverflow.ellipsis),
                    ),
                    if (shown != null) ...[
                      const SizedBox(width: MnLook.navCountGap),
                      Text(shown, style: MnType.navCount, maxLines: 1),
                      const SizedBox(width: MnLook.navCountGap),
                    ],
                    const LiIcon(LiGlyph.chevronRight, size: MnLook.navChevron, color: LiLook.secondary),
                    const SizedBox(width: MnLook.navChevronCentre - MnLook.navChevron / 2),
                  ],
                ),
              ),
              if (divider)
                Positioned(
                  left: textLeft,
                  right: 0,
                  bottom: 0,
                  height: LiLook.hairline,
                  child: const ColoredBox(color: LiLook.divider),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// LinkedIn's tab row (n19, n20: Invitation manager's Received | Sent; also Following | Followers): each tab at least
/// 89.9 dp wide, the chosen one's words green over a 5 px green underline, the others #404040 over a 3 px grey track,
/// a hairline across the screen under the row. [trailing] sits at the row's end (n19's settings). [tabKeys] key each
/// tab for tests and deep links.
class MnTabs extends StatelessWidget {
  const MnTabs({
    super.key,
    required this.labels,
    required this.index,
    required this.onTap,
    this.tabKeys,
    this.trailing,
  });

  final List<String> labels;
  final int index;
  final ValueChanged<int> onTap;
  final List<Key>? tabKeys;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final end = trailing;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: MnLook.tabRow,
          child: Row(
            children: [
              for (var i = 0; i < labels.length; i++)
                _Tab(
                  key: tabKeys != null && i < tabKeys!.length ? tabKeys![i] : null,
                  label: labels[i],
                  selected: i == index,
                  position: '${i + 1} of ${labels.length}',
                  onTap: () => onTap(i),
                ),
              const Spacer(),
              ?end,
            ],
          ),
        ),
        const SizedBox(
          height: LiLook.hairline,
          child: ColoredBox(color: LiLook.divider),
        ),
      ],
    );
  }
}

class _Tab extends StatelessWidget {
  const _Tab({super.key, required this.label, required this.selected, required this.position, required this.onTap});

  final String label;
  final bool selected;
  final String position;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    selected: selected,
    label: '$label, tab $position',
    onTap: onTap,
    excludeSemantics: true,
    child: InkWell(
      onTap: onTap,
      excludeFromSemantics: true,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: MnLook.tabMinWidth),
        // LinkedIn centres the words in the tab (n20: "Received" inks 34-201 px and "Sent" 312-395 px of two 236 px
        // tabs), so a tab wider than its words keeps them in its middle.
        child: Stack(
          alignment: Alignment.center,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: MnLook.tabPad),
              child: Center(
                widthFactor: 1,
                child: Text(label, style: selected ? LiType.reactionsTabSelected : LiType.reactionsTab, maxLines: 1),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: selected ? MnLook.tabUnderline : MnLook.tabTrack,
              child: ColoredBox(color: selected ? LiLook.green : MnLook.tabTrackColor),
            ),
          ],
        ),
      ),
    ),
  );
}

/// The line over a list (n02's "0 connections") with LinkedIn's search and sort glyphs at its end, and a hairline
/// under it. A glyph is drawn only when its callback is given.
class MnListHeader extends StatelessWidget {
  const MnListHeader({
    super.key,
    required this.text,
    this.onSearch,
    this.onSort,
    this.searchSemanticLabel = 'Search connections',
    this.sortSemanticLabel = 'Sort by',
  });

  final String text;
  final VoidCallback? onSearch;
  final VoidCallback? onSort;
  final String searchSemanticLabel;
  final String sortSemanticLabel;

  @override
  Widget build(BuildContext context) {
    final search = onSearch;
    final sort = onSort;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: MnLook.headerRow,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(width: MnLook.listSide),
              Expanded(
                child: Align(
                  alignment: AlignmentDirectional.topStart,
                  child: Baseline(
                    baseline: MnLook.headerBaseline,
                    baselineType: TextBaseline.alphabetic,
                    child: Text(text, style: MnType.listCount, maxLines: 1, overflow: TextOverflow.ellipsis),
                  ),
                ),
              ),
              if (search != null)
                _GlyphButton(
                  glyph: LiGlyph.search,
                  glyphSize: MnLook.headerSearchGlyph,
                  width: MnLook.headerBox,
                  height: MnLook.headerRow,
                  semanticLabel: searchSemanticLabel,
                  onTap: search,
                ),
              if (sort != null)
                _GlyphButton(
                  glyph: LiGlyph.filters,
                  glyphSize: MnLook.headerSortGlyph,
                  width: MnLook.headerBox,
                  height: MnLook.headerRow,
                  semanticLabel: sortSemanticLabel,
                  onTap: sort,
                ),
            ],
          ),
        ),
        const SizedBox(
          height: LiLook.hairline,
          child: ColoredBox(color: LiLook.divider),
        ),
      ],
    );
  }
}

// =====================================================================================================================
// Empty, loading, error
// =====================================================================================================================

/// An empty list (n20's "No sent invitations"): [art] in a 128 dp box ([GroupIllustration] of the people when null;
/// the website draws the groups' requests picture for Received and its invited picture for Sent), the title, an
/// optional sentence and an optional action, centred, [top] under whatever is above (LinkedIn's 44.57 dp under the
/// tabs). A groups' drawing is drawn to fill the box as LinkedIn's picture does ([MnLook.emptyArtInkFoot]); any other
/// [art] is the screen's own and gets the whole box. Key of the box: `mn-empty-art`.
class MnEmptyState extends StatelessWidget {
  const MnEmptyState({super.key, required this.title, this.body, this.art, this.action, this.top = MnLook.emptyTop});

  final String title;
  final String? body;
  final Widget? art;
  final Widget? action;
  final double top;

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    final words = body;
    final button = action;
    final hasTitle = title.trim().isNotEmpty;
    final titleDescent = _descent(MnType.emptyTitle, scaler);
    final bodyAscent = _ascent(MnType.emptyBody, scaler);
    return KeyedSubtree(
      key: const ValueKey('mn-empty'),
      child: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: MnLook.emptyText),
          child: Padding(
            padding: EdgeInsets.only(top: top, left: 16, right: 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox.square(
                  key: const ValueKey('mn-empty-art'),
                  dimension: MnLook.emptyArt,
                  child: switch (art ?? const GroupIllustration(GroupArtKind.members)) {
                    final GroupIllustration drawing => _FilledArt(drawing),
                    final Widget own => own,
                  },
                ),
                if (hasTitle)
                  Baseline(
                    baseline: MnLook.emptyTitleBaseline * scaler.scale(24) / 24,
                    baselineType: TextBaseline.alphabetic,
                    child: Semantics(
                      header: true,
                      child: Text(title, style: MnType.emptyTitle, textAlign: TextAlign.center),
                    ),
                  ),
                if (words != null && words.trim().isNotEmpty)
                  hasTitle
                      ? Padding(
                          padding: EdgeInsets.only(
                            top: math.max(
                              0,
                              MnLook.emptyBodyBaseline * scaler.scale(14) / 14 - titleDescent - bodyAscent,
                            ),
                          ),
                          child: Text(words, style: MnType.emptyBody, textAlign: TextAlign.center),
                        )
                      : Baseline(
                          baseline: MnLook.emptyBodyBaselineAlone * scaler.scale(14) / 14,
                          baselineType: TextBaseline.alphabetic,
                          child: Text(words, style: MnType.emptyBody, textAlign: TextAlign.center),
                        ),
                if (button != null)
                  Padding(
                    padding: EdgeInsets.only(
                      top: math.max(
                        0,
                        MnLook.emptyActionGap -
                            (words != null && words.trim().isNotEmpty
                                ? _descent(MnType.emptyBody, scaler)
                                : titleDescent),
                      ),
                    ),
                    child: KeyedSubtree(key: const ValueKey('mn-empty-action'), child: button),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// How far [style]'s first baseline sits below its line's top, as this host lays it out.
  static double _ascent(TextStyle style, TextScaler scaler) {
    final painter = TextPainter(
      text: TextSpan(text: 'Hg', style: style),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
    )..layout();
    final ascent = painter.computeDistanceToActualBaseline(TextBaseline.alphabetic);
    painter.dispose();
    return ascent;
  }

  /// How far [style]'s line reaches below its baseline, as this host lays it out.
  static double _descent(TextStyle style, TextScaler scaler) {
    final painter = TextPainter(
      text: TextSpan(text: 'Hg', style: style),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
    )..layout();
    final descent = painter.height - painter.computeDistanceToActualBaseline(TextBaseline.alphabetic);
    painter.dispose();
    return descent;
  }
}

/// A groups' drawing filling the empty state's 128 dp box as LinkedIn's picture does (measured in [MnLook]'s "Empty"
/// numbers: LinkedIn's ink 336 x 336 px on n19, n20 and n01, the app's 236 x 187-195 px before): the drawing at
/// 128 / 112 dp a unit, its shadow from the box's left edge to its right edge and its foot on the box's foot. The
/// square it is drawn in is larger than the box; what lies outside the box is the drawing's empty margin.
class _FilledArt extends StatelessWidget {
  const _FilledArt(this.drawing);

  final GroupIllustration drawing;

  @override
  Widget build(BuildContext context) {
    const canvas = MnLook.emptyArtCanvas;
    const unit = MnLook.emptyArt / (MnLook.emptyArtInkRight - MnLook.emptyArtInkLeft);
    // GroupIllustration fits its canvas whole in its square: as wide as the square, centred top to bottom.
    final side = canvas.width * unit;
    final canvasTop = (side - canvas.height * unit) / 2;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned(
          left: -MnLook.emptyArtInkLeft * unit,
          top: MnLook.emptyArt - canvasTop - MnLook.emptyArtInkFoot * unit,
          width: side,
          height: side,
          child: GroupIllustration(drawing.kind, size: side, inks: drawing.inks),
        ),
      ],
    );
  }
}

/// A row with LinkedIn's spinner ([LiSpinner], 24 dp blue): a page or a next page on its way.
class MnLoadingRow extends StatelessWidget {
  const MnLoadingRow({super.key, this.height = 72});

  final double height;

  @override
  Widget build(BuildContext context) => SizedBox(
    key: const ValueKey('mn-loading'),
    height: height,
    child: const Center(child: LiSpinner()),
  );
}

/// A page or a next page that could not be had: [message] and a "Try again" text button ([retryLabel]), centred.
class MnErrorRow extends StatelessWidget {
  const MnErrorRow({super.key, required this.message, required this.onRetry, this.retryLabel = 'Try again'});

  final String message;
  final VoidCallback onRetry;
  final String retryLabel;

  @override
  Widget build(BuildContext context) => Padding(
    key: const ValueKey('mn-error'),
    padding: const EdgeInsets.fromLTRB(MnLook.listSide, 16, MnLook.listSide, 8),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(message, style: MnType.error, textAlign: TextAlign.center),
        Semantics(
          container: true,
          button: true,
          label: retryLabel,
          onTap: onRetry,
          excludeSemantics: true,
          child: InkWell(
            key: const ValueKey('mn-error-retry'),
            onTap: onRetry,
            excludeFromSemantics: true,
            borderRadius: const BorderRadius.all(Radius.circular(4)),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48, minWidth: 64),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Center(widthFactor: 1, child: Text(retryLabel, style: MnType.retry)),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}
