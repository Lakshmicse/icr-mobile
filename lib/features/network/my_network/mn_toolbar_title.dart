// LinkedIn's grey page title, on the toolbar of its Connections (capture n02) and of its Invitation manager (n19,
// n20): 1080 x 2400 px at 2.625 px per dp, under a 63 px (24 dp) status bar, measured with work/pxa.py (`box`, `ink`)
// on 15 and 18 Dec 2026.
//
//   n02  "Connections"         ink #666666 (3,255 px of it in the box x 190-700, y 110-165), x 192-484 px, rows
//                              115-154 px: no descender, so its last row is where its letters stand, 154 px.
//   n19  "Invitation manager"  ink #666666, x 194-631 px, rows 115-164 px (the g's tail to 164): its flat letters'
//                              foot at 153 px, the baseline 154 px.
//   Both: the baseline 91 px under the bar's top (63 px), three px above a Groups title's 94 px (`LiToolbar`'s own
//   title), from x 72.4 dp, in `LiType.toolbarTitle` (20.4 sp, 500), grey (`LiLook.secondary`) where the Groups
//   titles and n01's "People I follow" are #191919.

import 'package:flutter/material.dart';

import '../../timeline/look/li_look.dart';

/// A My Network page's title as LinkedIn draws it on its Connections and Invitation manager pages (the measurements
/// at the top of this file): 20.4 sp, 500, #666666, 72 dp in, its baseline 91 px under the bar's top. Goes in
/// `LiToolbar.middle`, which starts at the back button's right edge (56 dp); a header for screen readers.
///
/// One line. A title the room does not hold at the reader's text size is drawn smaller, only as far as it must, so
/// every letter shows: "Invitation manager" beside the gear on a 320 dp phone with text at 1.3 (it read "Invitation
/// mana..." there until 18 Dec 2026).
///
/// Kept here rather than in the kit (`look/mn_kit.dart`) only because the two pages that draw it are this part's;
/// it can move there unchanged.
class MnToolbarTitle extends StatelessWidget {
  const MnToolbarTitle(this.text, {super.key, this.besideActions = false});

  final String text;

  /// The bar has actions after the title (the Invitation manager's gear): the title may run up to them, with none of
  /// the 16 dp it otherwise keeps from the bar's end, as `LiToolbar`'s own title does beside its actions.
  final bool besideActions;

  /// From the back button's right edge to the title: LinkedIn's 72.4 dp in, as the Groups titles.
  static const left = LiLook.groupToolbarTitleLeft - LiLook.groupToolbar;

  /// The baseline under the bar's top: 91 capture pixels.
  static const baseline = 91 * LiLook.refPx;

  static final style = LiType.toolbarTitle.copyWith(color: LiLook.secondary);

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(left: left, right: besideActions ? 0 : 16),
    child: LayoutBuilder(
      builder: (context, room) => Align(
        alignment: Alignment.topLeft,
        child: Baseline(
          baseline: baseline,
          baselineType: TextBaseline.alphabetic,
          child: Semantics(
            header: true,
            child: Text(
              text,
              style: style,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textScaler: _fitted(context, room.maxWidth),
            ),
          ),
        ),
      ),
    ),
  );

  /// The reader's text size, or less when the whole title would not fit [room] at it. Smaller through the text's own
  /// size, not a transform, so the baseline stays where LinkedIn has it.
  TextScaler _fitted(BuildContext context, double room) {
    final scaler = MediaQuery.textScalerOf(context);
    if (!room.isFinite || room <= 0) return scaler;
    // The style the Text below draws with: merged over the default one, and bold when the phone asks for bold text.
    var drawn = DefaultTextStyle.of(context).style.merge(style);
    if (MediaQuery.boldTextOf(context)) drawn = drawn.merge(const TextStyle(fontWeight: FontWeight.bold));
    final size = drawn.fontSize ?? 14;
    var factor = scaler.scale(size) / size;
    // Measured again after each step down, since a line's width need not follow its size exactly.
    for (var tries = 0; tries < 3; tries++) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: drawn),
        textDirection: Directionality.of(context),
        textScaler: TextScaler.linear(factor),
        maxLines: 1,
      )..layout();
      final width = painter.width;
      painter.dispose();
      if (width <= room) return tries == 0 ? scaler : TextScaler.linear(factor);
      factor *= room / width;
    }
    return TextScaler.linear(factor);
  }
}
