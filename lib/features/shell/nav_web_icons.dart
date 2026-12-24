import 'package:flutter/widgets.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// The bottom bar's icons are the website's (owner, 23 Dec 2026: "Copy the Web icons in the bottom navigation bar .").
/// They are the files the website's header draws on its bar (`frontend/public/header-icons`, `NAV_ICON_GLYPH` in
/// `components/header/navIcons.ts`), the designer's ICR set, copied unchanged into `assets/nav/`: an outline at rest
/// and its filled twin for the open tab.
///
/// The website paints an icon as a mask in the tile's colour (the SVG gives only the shape) at the designer's own size,
/// 20 to 23 px, centred in a 24 px box (`maskSize: 'auto'`). [NavWebGlyph] does the same in dp, in the bar's ink.
///
/// The website's bar has no Home tile, so Home is the same designer's house from the pack's Ridepal folder, where the
/// website's bell comes from too.
enum NavWebIcon {
  home('home'),
  learning('learning'),
  mentorship('mentorship'),
  network('network'),
  jobs('jobs'),
  discover('discover');

  const NavWebIcon(this.file);

  /// The file's name in `assets/nav/`, without `-filled` and `.svg`.
  final String file;

  /// The outline, or with [filled] its filled twin.
  String asset({required bool filled}) => 'assets/nav/$file${filled ? '-filled' : ''}.svg';

  /// Reads and parses all twelve files. An SVG is parsed off the main isolate, so a picture not yet in flutter_svg's
  /// cache is drawn a frame or more late; `main()` starts this before the first screen, so the bar never shows an empty
  /// slot. Throws if a file is missing, which is how a test finds out.
  static Future<void> precache() async {
    await Future.wait([
      for (final icon in values)
        for (final filled in [false, true]) SvgAssetLoader(icon.asset(filled: filled)).loadBytes(null),
    ]);
  }
}

/// One of the bar's icons ([NavWebIcon]) in [color], centred in a box [extent] square.
class NavWebGlyph extends StatelessWidget {
  const NavWebGlyph(this.icon, {super.key, required this.color, this.filled = false});

  /// The box, as on the website.
  static const extent = 24.0;

  final NavWebIcon icon;

  /// The ink. The shape is painted in it whole, so a translucent ink (the bar's greys) is one flat coat, with no darker
  /// specks where the designer's lines cross.
  final Color color;

  /// The filled twin, or the outline.
  final bool filled;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: extent,
      child: Center(
        child: SvgPicture.asset(
          icon.asset(filled: filled),
          colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
          excludeFromSemantics: true,
        ),
      ),
    );
  }
}
