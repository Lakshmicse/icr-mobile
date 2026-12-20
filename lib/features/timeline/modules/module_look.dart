import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../core/config.dart';
import '../../feed/feed_models.dart';
import '../../feed/widgets/feed_avatar.dart';
import '../look/li_icons.dart';
import '../look/li_look.dart';

/// The frame every row between posts is drawn in: LinkedIn's Android feed module (spec §4, "People you may know" in
/// `li/home-00.png`), shared by the rails, People you may know, Groups you may like and the full People you may know
/// list (HOME_TIMELINE.md §1.7).
///
/// LinkedIn's module lengths land on whole pixels of the reference phone (2.625 px per dp); where the kit's dp value
/// would fall on half a pixel, the pixel value is kept here (written px × [LiLook.refPx]), so a golden at the reference
/// density lines up with the capture.
abstract final class ModuleLook {
  /// The title's left edge and the inset of the dividers between rows: 32 px (12.19 dp), both measured on home-00
  /// (title text box at x 12.2 dp; dividers x 32-1047 px). The kit's 12 dp would start them on half a pixel.
  static const titleLeft = 32 * LiLook.refPx;
  static const dividerInset = 32 * LiLook.refPx;

  /// The title arrow's 16 dp box ends 32 px (12.19 dp) from the right edge (x 383.2-399.2 dp, spec §4.2).
  static const titleArrowRight = 32 * LiLook.refPx;

  /// A row's text lines as Android lays them out (home-00, px): the name 49 (18.67 dp), a description or headline 43
  /// (16.38 dp) for its first line and 46 (17.5 dp) for each line after, the 4 dp gap of People you may know 11, the
  /// reason's TextView 37 (14.1 dp), a reason row with a glyph 42 (16 dp), its words 3 px below the row's top.
  static const nameLine = 49 * LiLook.refPx;
  static const descriptionLine = 43 * LiLook.refPx;
  static const descriptionPitch = 46 * LiLook.refPx;
  static const peopleReasonGap = 11 * LiLook.refPx;
  static const reasonLine = 37 * LiLook.refPx;
  static const reasonRow = 42 * LiLook.refPx;
  static const reasonRowTextTop = 3 * LiLook.refPx;

  /// The reason's words start 53 px (20.19 dp) after the glyph's box: x 92.2 dp with the glyph at 72 (spec §4.1).
  static const reasonTextLeft = 53 * LiLook.refPx;

  /// The outlined pill's words sit 32 px (12.19 dp) inside each end (Connect 75.4 = 51.0 + 2 x 12.2 dp), and the
  /// row's words stop 32 px before the pill (the text column ends at 307.8 dp, the pill starts at 320.0).
  static const pillPad = 32 * LiLook.refPx;
  static const pillGap = 32 * LiLook.refPx;

  /// "Show all"'s box and the 16 dp arrow's box are 11 px (4.2 dp) apart (text view ends 221.3 dp, the arrow's box
  /// starts 225.5 dp); the 7.2 dp of the spec is ink to ink.
  static const footerArrowBoxGap = 11 * LiLook.refPx;

  /// A suggestion's or a group's own logo is drawn when the API sends one; this warm grey stands in when it does not,
  /// with the name's first letter (the website's `#e9e5df` fallback, LinkedIn's ghost disc colour).
  static const pictureFallback = LiLook.ghostDisc;
}

/// One of the four rows' outlined pills ("Connect", "Join"), or its settled state ("Pending", "Requested", "Joined",
/// "Connected"): 32 dp tall, fully rounded, a 1 dp (3 px) border, the words 14 sp 600 with 12.2 dp inside each end
/// (spec §4.1, §4.2). [tone] blue is the action; grey is a state already reached.
class LiPill extends StatelessWidget {
  const LiPill({super.key, required this.label, this.onTap, this.glyph, this.grey = false, this.semanticLabel});

  final String label;
  final VoidCallback? onTap;

  /// A 16 dp glyph before the words (the clock of "Pending", the check of "Joined").
  final LiGlyph? glyph;

  /// A state rather than an action: the border and the words in LinkedIn's secondary grey.
  final bool grey;

  /// What a screen reader says ("Invite Asha Menon to connect"); the words when null.
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final ink = grey ? LiLook.secondary : LiLook.blue;
    final shape = StadiumBorder(
      side: BorderSide(color: ink, width: LiLook.hairline),
    );
    return Semantics(
      button: onTap != null,
      label: semanticLabel ?? label,
      excludeSemantics: true,
      child: SizedBox(
        height: LiLook.pillButton,
        child: Material(
          color: LiLook.white,
          shape: shape,
          child: InkWell(
            customBorder: shape,
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: ModuleLook.pillPad),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (glyph != null) ...[
                    LiIcon(glyph!, size: LiLook.reasonGlyph, color: ink),
                    const SizedBox(width: LiLook.reasonGlyphGap),
                  ],
                  Text(label, style: LiType.pill.copyWith(color: ink), maxLines: 1),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Words laid out by Flutter in the height Android gives their TextView: [firstLine] for the first line and [pitch]
/// for each line after (scaled with the reader's text size). Flutter rounds every line to a whole dp (a 16 sp line is
/// 19 dp where Android's is 18.75, a 14 sp paragraph steps 18 dp where LinkedIn's steps 17.5, HOME_TIMELINE.md §6), so
/// rows sized by Flutter's own lines would grow a pixel or two each and drift down the module; the box keeps LinkedIn's
/// height and the words overflow it by the rounding, unclipped.
class LiTextBox extends StatelessWidget {
  const LiTextBox(this.text, {super.key, required this.style, required this.firstLine, this.pitch, this.maxLines = 1});

  final String text;
  final TextStyle style;
  final double firstLine;

  /// Each line after the first; only for [maxLines] above 1.
  final double? pitch;
  final int maxLines;

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    final size = style.fontSize ?? 14;
    final factor = scaler.scale(size) / size;
    if (maxLines == 1) {
      // One line sits in Roboto's own line box, as a single-line TextView does (a 14 sp description is 16.4 dp tall
      // with its baseline 13 dp down, home-00), even when its role is a paragraph's with the 1.25 pitch.
      return SizedBox(
        height: firstLine * factor,
        child: OverflowBox(
          alignment: AlignmentDirectional.topStart,
          maxHeight: double.infinity,
          child: Text(
            text,
            style: style.copyWith(height: LiType.robotoLine),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final painter = TextPainter(
          text: TextSpan(text: text, style: style),
          maxLines: maxLines,
          ellipsis: '…',
          textDirection: Directionality.of(context),
          textScaler: scaler,
          textHeightBehavior: liParagraph,
        )..layout(maxWidth: constraints.maxWidth);
        final lines = painter.computeLineMetrics().length.clamp(1, maxLines);
        painter.dispose();
        return SizedBox(
          height: (firstLine + (lines - 1) * (pitch ?? firstLine)) * factor,
          child: OverflowBox(
            alignment: AlignmentDirectional.topStart,
            maxHeight: double.infinity,
            child: Text(
              text,
              style: style,
              maxLines: maxLines,
              overflow: TextOverflow.ellipsis,
              textHeightBehavior: liParagraph,
            ),
          ),
        );
      },
    );
  }
}

/// The reason under a suggestion: LinkedIn's 12 sp grey line, alone ("Based on your profile", a 14.1 dp TextView) or
/// after a 16 dp glyph or face ("Recently active on the feed", a 16 dp row with the words at x + 20.2 dp), spec §4.
class LiReasonLine extends StatelessWidget {
  const LiReasonLine(this.text, {super.key, this.glyph, this.face});

  final String text;
  final LiGlyph? glyph;

  /// A person's 16 dp photo in the glyph's place (the first mutual connection).
  final FeedAuthor? face;

  @override
  Widget build(BuildContext context) {
    final lead = face != null
        ? FeedAvatar(photo: face!.photo, initials: face!.initials, size: LiLook.reasonGlyph)
        : glyph != null
        ? LiIcon(glyph!, size: LiLook.reasonGlyph, color: LiLook.secondary)
        : null;
    final words = LiTextBox(text, style: LiType.moduleReason, firstLine: ModuleLook.reasonLine);
    if (lead == null) return words;
    final factor = MediaQuery.textScalerOf(context).scale(12) / 12;
    return SizedBox(
      height: ModuleLook.reasonRow * (factor < 1 ? 1 : factor),
      child: Stack(
        children: [
          PositionedDirectional(start: 0, top: 0, child: lead),
          PositionedDirectional(
            start: ModuleLook.reasonTextLeft,
            end: 0,
            top: ModuleLook.reasonRowTextTop,
            child: words,
          ),
        ],
      ),
    );
  }
}

/// A row's 48 dp picture: a person's photo in a circle, or a logo or cover in a square ([radius] 4 dp for a group's
/// logo, square for a company's, spec §4.1 and HOME_TIMELINE.md §1.7), its first letter on warm grey when there is
/// none.
class ModulePicture extends StatelessWidget {
  const ModulePicture({super.key, required this.picture, required this.name, this.round = false, this.radius = 0});

  final FeedPicture? picture;
  final String name;
  final bool round;
  final double radius;

  @override
  Widget build(BuildContext context) {
    const size = LiLook.modulePicture;
    if (round) {
      return FeedAvatar(
        photo: picture,
        initials: FeedAuthor(id: '', name: name).initials,
        size: size,
      );
    }
    final letter = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      color: ModuleLook.pictureFallback,
      child: Text(
        name.trim().isEmpty ? '?' : name.trim()[0].toUpperCase(),
        style: LiType.authorName.copyWith(fontSize: 20, color: LiLook.secondary),
      ),
    );
    final p = picture;
    // A 48 dp picture is asked for at its drawn size and decoded at it (review R28): the API serves `?w=` copies of
    // a public upload, so a 4000 px logo is never fetched or decoded for one row.
    final pixels = (size * (MediaQuery.maybeDevicePixelRatioOf(context) ?? 3)).ceil();
    final Widget image = p?.asset != null
        ? Image.asset(p!.asset!, width: size, height: size, fit: BoxFit.cover, errorBuilder: (_, _, _) => letter)
        : p?.url != null
        ? CachedNetworkImage(
            imageUrl: AppConfig.sizedUpload(p!.url!, pixels),
            memCacheWidth: pixels,
            width: size,
            height: size,
            fit: BoxFit.cover,
            placeholder: (_, _) => letter,
            errorWidget: (_, _, _) => letter,
          )
        : letter;
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: SizedBox.square(dimension: size, child: image),
    );
  }
}

/// A 1 dp (3 px) #E8E8E8 line: between a module's rows inset 12.19 dp from each side, or the full width above its
/// footer (home-00: x 32-1047 px between rows, 0-1079 above "Show all").
class ModuleDivider extends StatelessWidget {
  const ModuleDivider({super.key, this.inset = true});

  final bool inset;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.symmetric(horizontal: inset ? ModuleLook.dividerInset : 0),
    child: const SizedBox(
      height: LiLook.hairline,
      width: double.infinity,
      child: ColoredBox(color: LiLook.divider),
    ),
  );
}

/// How a row's pill sits beside its picture: level with the picture's top (People you may know's Connect, spec §4.2)
/// or centred on it (a company's Follow, spec §4.1: the pill's top 8 dp below the logo's).
enum PillPlacement { top, centred }

/// One row of a module: [picture] (48 dp) at x 16, the [lines] in a column at x 72, and an optional pill ([action])
/// 16 dp from the right edge, 8 dp of padding above and below (spec §4). The whole row is one tap ([onTap]); the pill
/// is its own.
class ModuleRow extends StatelessWidget {
  const ModuleRow({
    super.key,
    required this.picture,
    required this.lines,
    this.action,
    this.placement = PillPlacement.top,
    this.onTap,
    this.semanticLabel,
  });

  final Widget picture;
  final List<Widget> lines;
  final Widget? action;
  final PillPlacement placement;
  final VoidCallback? onTap;

  /// The row's name for a screen reader ("Asha Menon, Facilities Director").
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final pill = action;
    return Semantics(
      button: onTap != null,
      label: semanticLabel,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: LiLook.moduleRowPad),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(width: LiLook.moduleLeft),
              picture,
              const SizedBox(width: LiLook.moduleText - LiLook.moduleLeft - LiLook.modulePicture),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: lines,
                ),
              ),
              if (pill != null) ...[
                const SizedBox(width: ModuleLook.pillGap),
                Padding(
                  padding: EdgeInsets.only(
                    top: placement == PillPlacement.centred ? (LiLook.modulePicture - LiLook.pillButton) / 2 : 0,
                  ),
                  child: pill,
                ),
              ],
              const SizedBox(width: LiLook.moduleRight),
            ],
          ),
        ),
      ),
    );
  }
}

/// A module between posts (spec §4.2): its 44.6 dp title row (the title 14 sp 600 16 dp down at x 12.2, LinkedIn's
/// arrow at the right), its rows with inset dividers between them, a full-width divider and the 48 dp "Show all"
/// footer with its arrow. The title row and the footer open the same place ([onShowAll]). [kind] names the keys:
/// `module:<kind>` on the module, `module-all:<kind>` on the footer.
///
/// A module with nowhere to show all ([onShowAll] null, "Groups you may like", GROUPS.md decision 58) has neither the
/// title's arrow nor the footer: its title row is a plain heading and its last row ends it.
class ModuleCard extends StatelessWidget {
  const ModuleCard({
    super.key,
    required this.kind,
    required this.title,
    required this.rows,
    this.onShowAll,
    this.showAllLabel = 'Show all',
  });

  final String kind;
  final String title;
  final List<Widget> rows;
  final VoidCallback? onShowAll;
  final String showAllLabel;

  @override
  Widget build(BuildContext context) {
    final showAll = onShowAll;
    // A Material, not a ColoredBox: the rows' ink would be painted under an opaque box.
    return Material(
      key: ValueKey('module:$kind'),
      color: LiLook.white,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _TitleRow(title: title, onTap: showAll),
          for (final (i, row) in rows.indexed) ...[if (i > 0) const ModuleDivider(), row],
          if (showAll != null) ...[
            const ModuleDivider(inset: false),
            _Footer(key: ValueKey('module-all:$kind'), label: showAllLabel, onTap: showAll),
          ],
        ],
      ),
    );
  }
}

class _TitleRow extends StatelessWidget {
  const _TitleRow({required this.title, required this.onTap});

  final String title;

  /// Where the title row leads (with LinkedIn's arrow at its end); null for a plain heading.
  final VoidCallback? onTap;

  /// The 16 dp arrow is centred on the title's 16.4 dp line.
  static const _arrowTop = LiLook.moduleTitleTop + (16.41 - LiLook.footerArrow) / 2;

  @override
  Widget build(BuildContext context) {
    final arrow = onTap != null;
    return Semantics(
      header: true,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          height: LiLook.moduleTitleRow,
          child: Stack(
            children: [
              PositionedDirectional(
                start: ModuleLook.titleLeft,
                end: arrow ? ModuleLook.titleArrowRight + LiLook.footerArrow + LiLook.side : ModuleLook.titleArrowRight,
                top: LiLook.moduleTitleTop,
                child: Text(title, style: LiType.moduleTitle, maxLines: 1, overflow: TextOverflow.ellipsis),
              ),
              if (arrow)
                const PositionedDirectional(
                  end: ModuleLook.titleArrowRight,
                  top: _arrowTop,
                  child: LiIcon(LiGlyph.arrowRight, size: LiLook.footerArrow, color: LiLook.text),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Footer extends StatelessWidget {
  const _Footer({super.key, required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          height: LiLook.moduleFooter,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(label, style: LiType.showAll, maxLines: 1),
              const SizedBox(width: ModuleLook.footerArrowBoxGap),
              const LiIcon(LiGlyph.arrowRight, size: LiLook.footerArrow, color: LiLook.icon),
            ],
          ),
        ),
      ),
    );
  }
}
