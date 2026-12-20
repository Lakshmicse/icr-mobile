import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';

/// A door on the Discover sheet: its words, its picture and the website page it stands for.
class DiscoverDoor {
  const DiscoverDoor(this.label, {this.icon, this.glyph, required this.sitePath})
    : assert((icon == null) != (glyph == null), 'A door has one picture: a bundled image or a glyph.');

  final String label;

  /// Under assets/images/icons/, at 2x, in the ICR icon family the website's own icons are drawn in
  /// (`frontend/public/ICR ICons`): cut from the website's where it has one, drawn in its style where it has none
  /// (Groups and Post Requirement).
  final String? icon;

  /// A glyph in ICR blue, for a door the icon family has no picture for yet. No door uses one since Groups got its
  /// picture (18 Dec 2026).
  final IconData? glyph;

  /// The page on the website this door opens: the app's own screen for it when it has one (`openSitePage`), so
  /// `/vendors` is the Marketplace tab, `/community` the Forums tab and `/groups` the Groups page.
  final String sitePath;
}

/// Two doors side by side.
class DiscoverRow {
  const DiscoverRow(this.left, this.right);

  final DiscoverDoor left;
  final DiscoverDoor right;
}

/// The Discover sheet: eight doors in four rows.
class DiscoverSheet extends StatelessWidget {
  const DiscoverSheet({super.key, required this.onOpen});

  /// Called with the door tapped.
  final ValueChanged<DiscoverDoor> onOpen;

  /// The rules, the handle and the space under them (52), four rows of doors with their gaps (206), and the design's
  /// 9 above the bar.
  static const height = 267.0;
  static const radius = 16.0;

  /// A door's height and the gap between two rows.
  static const doorHeight = 44.0;
  static const rowGap = 10.0;

  /// Every door's picture is centred 23 dp from the door's left edge and every label starts 45 dp from it, so the
  /// eight doors line up as one grid whatever the width of their picture (the widest is 30 dp).
  static const artCentre = 23.0;
  static const labelLeft = 45.0;

  /// A label ends at least this far short of its door's right edge. One too long for its door (large text, a narrow
  /// phone) shrinks to fit rather than being cut off, or takes two lines (see [wrapGain]).
  static const labelRight = 4.0;

  /// The smallest a label is drawn: the app's floor (`AppText`: nothing under 12 sp). A label that would have to
  /// shrink past it to keep to one line takes two instead (Post Requirement on a 320 dp phone).
  static const minLabelSize = 12.0;

  /// A label too long for its door takes a second line, broken between its words, when that draws it at least this
  /// much larger than shrinking it onto one line would (5%), so it keeps up with the member's text size: on a 360 dp
  /// phone at 1.3x Post Requirement is about 16.2 sp on two lines, not 13.1 on one. Where two lines would gain less, it
  /// stays on one (Digital Library at 2.0x on a 360 dp phone, whose one line is the larger).
  static const wrapGain = 1.05;

  /// A glyph's size and colour (`DiscoverDoor.glyph`).
  static const glyphSize = 28.0;
  static const glyphColor = AppColors.primary;

  /// The doors, top to bottom (owner, 15 Dec 2026, on a screenshot of the sheet): Marketplace, Forums and Groups in
  /// the places of Chapters, Councils and Digital Library; Chapters, Councils and Digital Library in those of Hire,
  /// Sell and Advertise; Events and Post Requirement where they were; and no "For Business" rule. Marketplace left the
  /// bottom bar the same day for My Network, so its door is the way into the Supplier Mart. Short names on the doors
  /// (owner, 5 Nov 2026).
  ///
  /// Groups and Post Requirement have pictures drawn in the icon family's style for this sheet, as the owner asked
  /// ("make the icon color of the Post Requirement as same the others"); until 18 Dec 2026 they were Material's groups
  /// glyph and the design's grey glyph. Of the 15 Dec design run's candidates these are designer C's
  /// (`docs/screens/profile_menu.md`, The Discover sheet).
  static const rows = [
    DiscoverRow(
      DiscoverDoor('Marketplace', icon: 'discover_marketplace.png', sitePath: '/vendors'),
      DiscoverDoor('Forums', icon: 'discover_forums.png', sitePath: '/community'),
    ),
    DiscoverRow(
      DiscoverDoor('Groups', icon: 'discover_groups.png', sitePath: '/groups'),
      DiscoverDoor('Events', icon: 'discover_events.png', sitePath: '/events'),
    ),
    DiscoverRow(
      DiscoverDoor('Chapters', icon: 'discover_chapters.png', sitePath: '/chapters'),
      DiscoverDoor('Councils', icon: 'discover_councils.png', sitePath: '/councils'),
    ),
    DiscoverRow(
      DiscoverDoor('Post Requirement', icon: 'discover_post_requirement.png', sitePath: '/rfq/new'),
      DiscoverDoor('Digital Library', icon: 'discover_library.png', sitePath: '/documents'),
    ),
  ];

  /// Every door, row by row, left before right.
  static Iterable<DiscoverDoor> get doors => rows.expand((row) => [row.left, row.right]);

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(radius)),
      child: Container(
        height: height,
        color: Colors.white,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const _Rule(AppColors.slate200),
            // The handle: 40 × 4, ten down from the top edge.
            SizedBox(
              height: 33,
              child: Align(
                alignment: Alignment.topCenter,
                child: Padding(
                  padding: const EdgeInsets.only(top: 9),
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(color: AppColors.slate300, borderRadius: BorderRadius.circular(2)),
                  ),
                ),
              ),
            ),
            const _Rule(AppColors.slate100),
            const SizedBox(height: 17),
            // The design's margins: 21 on the left, 19 on the right.
            Padding(
              padding: const EdgeInsets.only(left: 21, right: 19),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (i, row) in rows.indexed) ...[
                    if (i > 0) const SizedBox(height: rowGap),
                    _DoorRow(row, onOpen: onOpen),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Rule extends StatelessWidget {
  const _Rule(this.color);

  final Color color;

  @override
  Widget build(BuildContext context) => ColoredBox(color: color, child: const SizedBox(height: 1));
}

class _DoorRow extends StatelessWidget {
  const _DoorRow(this.row, {required this.onOpen});

  final DiscoverRow row;
  final ValueChanged<DiscoverDoor> onOpen;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: DiscoverSheet.doorHeight,
      child: Row(
        children: [
          Expanded(child: _Door(row.left, onOpen: onOpen)),
          const SizedBox(width: 10),
          Expanded(child: _Door(row.right, onOpen: onOpen)),
        ],
      ),
    );
  }
}

class _Door extends StatelessWidget {
  const _Door(this.door, {required this.onOpen});

  final DiscoverDoor door;
  final ValueChanged<DiscoverDoor> onOpen;

  @override
  Widget build(BuildContext context) {
    final icon = door.icon;
    return Material(
      color: AppColors.slate50,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => onOpen(door),
        child: Stack(
          children: [
            Positioned(
              left: 0,
              width: DiscoverSheet.artCentre * 2,
              top: 0,
              bottom: 0,
              child: Center(
                child: icon != null
                    ? Image.asset('assets/images/icons/$icon', scale: 2, filterQuality: FilterQuality.high)
                    : Icon(door.glyph, size: DiscoverSheet.glyphSize, color: DiscoverSheet.glyphColor),
              ),
            ),
            Positioned(
              left: DiscoverSheet.labelLeft,
              right: DiscoverSheet.labelRight,
              top: 0,
              bottom: 0,
              child: Align(alignment: Alignment.centerLeft, child: _DoorLabel(door.label)),
            ),
          ],
        ),
      ),
    );
  }
}

/// A door's words: one line at the kit's size when they fit. Words too long for their door shrink to fit on one line,
/// unless two lines, broken between the words, draw them larger by [DiscoverSheet.wrapGain] or more, or one line would
/// take them under [DiscoverSheet.minLabelSize]. On two lines they shrink only as far as the longest word and the
/// door's height need.
class _DoorLabel extends StatelessWidget {
  const _DoorLabel(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    // Measured in the style the words are drawn in.
    var style = DefaultTextStyle.of(context).style.merge(AppText.discoverTile);
    if (MediaQuery.boldTextOf(context)) style = style.merge(const TextStyle(fontWeight: FontWeight.bold));
    final scaler = MediaQuery.textScalerOf(context);
    final direction = Directionality.of(context);
    return LayoutBuilder(
      builder: (context, room) {
        Size sizeOf(String text, {double maxWidth = double.infinity}) {
          final painter = TextPainter(
            text: TextSpan(text: text, style: style),
            textDirection: direction,
            textScaler: scaler,
          )..layout(maxWidth: maxWidth);
          final size = painter.size;
          painter.dispose();
          return size;
        }

        final oneLine = FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(label, maxLines: 1, style: AppText.discoverTile),
        );
        final words = label.split(' ');
        final full = scaler.scale(style.fontSize!);
        // The size the words are drawn at on one line, shrunk to the door's width.
        final oneLineSize = full * math.min(1.0, room.maxWidth / sizeOf(label).width);
        if (words.length < 2 || oneLineSize >= full) return oneLine;
        // On two lines: as wide as the room, or as the longest word if that is wider (with a dp to spare, so no word is
        // broken), then shrunk to fit the door's width and height.
        final wrapWidth = math.max(room.maxWidth, words.map((word) => sizeOf(word).width).reduce(math.max) + 1);
        final wrappedHeight = sizeOf(label, maxWidth: wrapWidth).height;
        final twoLineSize = full * math.min(1.0, math.min(room.maxWidth / wrapWidth, room.maxHeight / wrappedHeight));
        final wrap =
            twoLineSize > oneLineSize &&
            (oneLineSize < DiscoverSheet.minLabelSize || twoLineSize >= oneLineSize * DiscoverSheet.wrapGain);
        if (!wrap) return oneLine;
        return FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: SizedBox(
            width: wrapWidth,
            child: Text(label, style: AppText.discoverTile),
          ),
        );
      },
    );
  }
}

/// The sheet over the open tab. The page behind it blurs and dims as the
/// sheet slides up; the bar underneath stays as it is. Tapping the page, the
/// Discover tab again, Back, or dragging the sheet down closes it.
class DiscoverLayer extends StatelessWidget {
  const DiscoverLayer({super.key, required this.controller, required this.onClose, required this.onOpen});

  /// 0 closed, 1 open; owned by the shell so Back and the tab can drive it.
  final AnimationController controller;
  final VoidCallback onClose;
  final ValueChanged<DiscoverDoor> onOpen;

  /// How soft the page behind the sheet goes, in dp.
  static const blur = 2.0;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      child: DiscoverSheet(onOpen: onOpen),
      builder: (context, sheet) {
        final t = controller.value;
        if (t == 0) return const SizedBox.shrink();
        return Stack(
          fit: StackFit.expand,
          children: [
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onClose,
              child: ClipRect(
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: blur * t, sigmaY: blur * t),
                  child: ColoredBox(color: AppColors.sheetScrim.withValues(alpha: AppColors.sheetScrim.a * t)),
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: -(1 - t) * DiscoverSheet.height,
              child: GestureDetector(
                onVerticalDragUpdate: (d) => controller.value -= (d.primaryDelta ?? 0) / DiscoverSheet.height,
                onVerticalDragEnd: (d) {
                  if ((d.primaryVelocity ?? 0) > 300 || controller.value < 0.5) {
                    controller.reverse();
                  } else {
                    controller.forward();
                  }
                },
                child: sheet,
              ),
            ),
          ],
        );
      },
    );
  }
}
