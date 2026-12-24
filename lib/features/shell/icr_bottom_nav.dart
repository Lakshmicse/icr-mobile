import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import 'nav_web_icons.dart';

/// The shell's tabs. The shell's IndexedStack holds them in this order (Discover, a sheet, last); the open tab is saved
/// by name (`RestorableEnum`), so a tab added in the middle never shifts an old saved one. Forums and Marketplace are
/// tabs with no slot in the bar ([IcrBottomNav.tabs]): `AppShell.goToTab` opens them, and no bar item is lit.
enum AppTab { home, learning, mentorship, network, forums, marketplace, jobs, discover }

extension AppTabLabel on AppTab {
  String get label => switch (this) {
    AppTab.home => 'Home',
    AppTab.learning => 'Learning',
    AppTab.mentorship => 'Mentorship',
    AppTab.network => 'My Network',
    AppTab.forums => 'Forums',
    AppTab.marketplace => 'Marketplace',
    AppTab.jobs => 'Jobs',
    AppTab.discover => 'Discover',
  };
}

/// The bar's colours. [IcrBottomNav.ink] picks one of the two; nothing else in the bar changes with it: the hairline,
/// the 3 dp line's place, the labels' size and the red count stay as they are. The website's icons ([NavWebGlyph],
/// since 23 Dec 2026) are drawn in one colour, as on the website, so neither ink has a second tone any more (the
/// painted glyphs of 18 to 22 Dec had one).
enum NavInk {
  /// LinkedIn's (owner's call, 27 Oct 2026; the bar's look): 90 % black for the open tab and the line over it, 60 % for
  /// the rest.
  linkedIn(active: Color(0xE6000000), inactive: Color(0x99000000)),

  /// ICR blue, as Codex drew the bar on 17 Dec 2026, kept as the owner's alternative: ICR blue for the open tab and the
  /// line over it, slate blue-grey for the rest.
  icrBlue(active: AppColors.primary, inactive: Color(0xFF546479));

  const NavInk({required this.active, required this.inactive});

  /// The open tab's glyph and label, and the line over it.
  final Color active;

  /// Every other tab's glyph and label.
  final Color inactive;
}

/// The bottom bar, drawn like LinkedIn's on Android (owner's call, 27 Oct 2026; measured from their phone's
/// screenshot): six slots under a 1 dp hairline, each a glyph over a 10 sp Roboto label, near-black for the open tab
/// and 60 % black for the rest (or ICR blue, one switch away: [ink]), and the open tab marked by a 3 dp line along the
/// bar's top edge. As first drawn it had equal slots and filled glyphs; since 13 Nov 2026 the slots follow their labels
/// and a glyph is filled only while its tab is open, and since 18 Dec 2026 the glyphs are one painted family (all three
/// below).
///
/// The tabs: Home, Learning, Mentorship, My Network, Jobs, Discover. The owner added Marketplace back on 27 Oct 2026
/// and asked for My Network on 15 Dec 2026 ("the icon should be placed as Same LinkedIn", whose My Network is its
/// middle tab); the same day, from a screenshot of the Discover sheet: "Remove the Marketplace from the Bottom
/// Navigation bar and Replce it with the My Network ." So My Network is fourth, where Marketplace was.
///
/// Marketplace stays a tab of the shell ([AppTab.marketplace]) with no slot here, as Forums has: the website's
/// `/vendors` links, the app's search, Home's rails and the drawer open it with `AppShell.goToTab`, no bar item is
/// lit while it shows, and Back from it goes Home. Its glyph's arm stays in `_NavItem._icon`.
///
/// A tab's glyph is its outline until the tab is the open one, then the filled
/// glyph (owner, 13 Nov 2026: "before selection it should be outlined icons
/// once selected convert it to filled"); the line over the open tab is as it was.
///
/// The tabs stand evenly apart (owner, 13 Nov 2026: "uneven spacing, some icons
/// have the space more some small space"): each takes the width of its own
/// label plus an equal share of what is left, so the gap between two
/// neighbours is the same all along the bar. Six equal slots had put
/// "Mentorship" and "Marketplace" 13 dp apart and "Jobs" and "Discover" 36.
///
/// My Network carries LinkedIn's red count of the invitations waiting ([networkBadge], hidden at 0, [NavBadge]).
///
/// The six glyphs are the website's line icons since 23 Dec 2026 ([NavWebGlyph], `nav_web_icons.dart`; owner: "Copy
/// the Web icons in the bottom navigation bar ."): the designer's SVGs the website's bar draws, in `assets/nav/`, drawn
/// in the bar's ink ([ink]) at the designer's own size in a 24 dp box. From 18 to 22 Dec 2026 they were a painted
/// family (`NavIcon`, `nav_icons.dart`, Codex's "premium" redesign of 17 Dec). Never `material_symbols_icons`: a
/// release build tree-shakes every icon font, and the subset it cut from that package's variable fonts drew `school`
/// and `group` as nothing on a phone while the debug build drew them (27 Oct 2026).
class IcrBottomNav extends StatelessWidget {
  const IcrBottomNav({super.key, required this.current, required this.onSelect, this.networkBadge});

  /// The tabs the bar shows, left to right: My Network in Marketplace's place (owner, 15 Dec 2026).
  static const tabs = [AppTab.home, AppTab.learning, AppTab.mentorship, AppTab.network, AppTab.jobs, AppTab.discover];

  /// The hairline included, without the bottom inset the bar adds.
  static const height = 52.0;

  /// THE switch for the bar's colours: [NavInk.linkedIn], LinkedIn's greys (the owner's call of 27 Oct 2026), or
  /// [NavInk.icrBlue], the ICR blue Codex drew on 17 Dec 2026. It sets [active] and [inactive]; change this one line to
  /// switch (docs/screens/bottom_nav.md says what else to redo).
  static const ink = NavInk.linkedIn;

  /// The open tab's glyph and label, and the line over it, in [ink].
  static Color get active => ink.active;

  /// Every other tab's glyph and label, in [ink].
  static Color get inactive => ink.inactive;

  static const _rule = Color(0xFFD5D5D5);

  final AppTab current;
  final ValueChanged<AppTab> onSelect;

  /// The invitations waiting for the reader (`GET /network/summary` → `invitationsReceived`), drawn on My Network;
  /// null or 0 draws nothing.
  final ValueListenable<int>? networkBadge;

  /// The least two neighbours may stand apart before the bar falls back to equal slots.
  static const minGap = 6.0;

  /// How wide each tab's own content is, in the bar's order: its label, or its glyph where that is wider.
  static List<double> contentWidths(TextScaler scaler) => [
    for (final tab in tabs)
      () {
        final painter = TextPainter(
          text: TextSpan(text: tab.label, style: AppText.navLabel),
          textDirection: TextDirection.ltr,
          textScaler: scaler,
          maxLines: 1,
        )..layout();
        final width = painter.width;
        painter.dispose();
        return width < glyphWidth ? glyphWidth : width;
      }(),
  ];

  /// The box a glyph is drawn in: a tab is never narrower ("Jobs" is a shorter word than its briefcase is wide).
  static const glyphWidth = NavWebGlyph.extent;

  /// What a screen reader hears for [tab] with [badge] invitations waiting: "My Network, 3 new invitations".
  static String semanticLabelOf(AppTab tab, int badge) {
    if (tab != AppTab.network || badge <= 0) return tab.label;
    return '${tab.label}, $badge new invitation${badge == 1 ? '' : 's'}';
  }

  @override
  Widget build(BuildContext context) {
    final badge = networkBadge;
    if (badge == null) return _bar(context, 0);
    return ValueListenableBuilder<int>(valueListenable: badge, builder: (context, count, _) => _bar(context, count));
  }

  Widget _bar(BuildContext context, int badge) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: _rule, width: 1)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: height,
          child: LayoutBuilder(
            builder: (context, box) {
              final widths = contentWidths(MediaQuery.textScalerOf(context));
              final spare = box.maxWidth - widths.fold<double>(0, (sum, w) => sum + w);
              final gap = spare / tabs.length;
              // No room to stand apart (a very large font): equal slots, and the labels shrink to fit them.
              final equal = gap < minGap;
              Widget item(AppTab tab) => _NavItem(
                tab: tab,
                selected: tab == current,
                badge: tab == AppTab.network ? badge : 0,
                onTap: () => onSelect(tab),
              );
              return Row(
                children: [
                  for (final (i, tab) in tabs.indexed)
                    // The last takes what is left, so rounding never overflows the row.
                    if (equal || i == tabs.length - 1)
                      Expanded(child: item(tab))
                    else
                      SizedBox(width: widths[i] + gap, child: item(tab)),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({required this.tab, required this.selected, required this.badge, required this.onTap});

  final AppTab tab;
  final bool selected;
  final int badge;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? IcrBottomNav.active : IcrBottomNav.inactive;
    return Semantics(
      button: true,
      selected: selected,
      label: IcrBottomNav.semanticLabelOf(tab, badge),
      excludeSemantics: true,
      child: InkResponse(
        onTap: onTap,
        radius: 32,
        containedInkWell: false,
        highlightShape: BoxShape.circle,
        child: Stack(
          alignment: Alignment.topCenter,
          children: [
            // The open tab's line, over the hairline, a little short of the slot's edges.
            if (selected)
              Positioned(
                top: 0,
                left: 3,
                right: 3,
                height: 3,
                child: DecoratedBox(decoration: BoxDecoration(color: IcrBottomNav.active)),
              ),
            Positioned(
              top: 7,
              child: SizedBox(
                width: NavWebGlyph.extent,
                height: NavWebGlyph.extent,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Positioned.fill(child: Center(child: _icon(color))),
                    if (badge > 0)
                      Positioned(
                        left: NavBadge.left,
                        top: NavBadge.top,
                        child: NavBadge(count: badge),
                      ),
                  ],
                ),
              ),
            ),
            // The slot is as wide as the label and its share of the spare room; in the equal-slot fallback a long
            // label ("Mentorship", "My Network") shrinks to fit.
            Positioned(
              top: 33,
              left: 1,
              right: 1,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(tab.label, maxLines: 1, style: AppText.navLabel.copyWith(color: color)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Filled for the open tab, the outline for the rest: the website's icons (`nav_web_icons.dart`) in the bar's ink.
  Widget _icon(Color color) => switch (tab) {
    AppTab.home => _web(NavWebIcon.home, color),
    AppTab.learning => _web(NavWebIcon.learning, color),
    AppTab.mentorship => _web(NavWebIcon.mentorship, color),
    AppTab.network => _web(NavWebIcon.network, color),
    AppTab.jobs => _web(NavWebIcon.jobs, color),
    AppTab.discover => _web(NavWebIcon.discover, color),
    // Forums and Marketplace have no slot in [IcrBottomNav.tabs] (Marketplace since 15 Dec 2026). The website has a
    // line icon for each (`forum`, `marketplace`), not copied while they have no slot; their Material pairs stay, so a
    // slot given back still draws (it would want the website's pair then).
    AppTab.forums => Icon(selected ? Icons.forum_rounded : Icons.forum_outlined, size: 24, color: color),
    AppTab.marketplace => Icon(selected ? Icons.storefront_rounded : Icons.storefront_outlined, size: 24, color: color),
  };

  Widget _web(NavWebIcon icon, Color color) => NavWebGlyph(icon, color: color, filled: selected);
}

/// LinkedIn's red count on a bar glyph (`li/network/n10-home-bar-badge`, Notifications showing "14"; 2.625 px per dp):
/// a #CC1016 stadium 53 px (20.19 dp) tall, as wide as its height for one digit and 58 px (22.1 dp) for "14", the
/// number 12 sp 600 white (cap height 23 px = 8.76 dp; stems 3.8 px, between Roboto 500 and 600 at 12 sp; the width
/// matches 600) 4.3 dp inside each end, and no ring around it (the bell's line meets the red with no gap).
///
/// Its place is the one Codex drew on 17 Dec 2026, not n10's. n10's was measured on a bell: on My Network's glyph it
/// covered the second person's head and, 0.85 dp under the bar's top, ran into the line over the open tab. Here the
/// red starts 4.5 dp inside the glyph box's right edge ([left]) and 3.5 dp under the bar's top ([top], from the glyph
/// box at 7 dp), below that line, so the second head shows. On a narrow phone "99+" reaches past My Network's slot into
/// Jobs', drawn whole and clear of the briefcase: the count is a child of the glyph box's own Stack, which does not
/// clip, and the slot's Stack clips only its own children.
///
/// Above 99 it reads "99+" (LinkedIn's shows two digits; the website's badge caps at 99+). It does not grow with the
/// reader's text size: the bar's label and the screen reader say the number.
class NavBadge extends StatelessWidget {
  const NavBadge({super.key, required this.count});

  final int count;

  /// LinkedIn's red.
  static const color = Color(0xFFCC1016);

  /// The badge's height, and its least width: 53 px.
  static const height = 53 / 2.625;

  /// The words' inset from each end: (58 px − "14" set at 12 sp 600) ÷ 2.
  static const pad = 4.3;

  /// From the 24 dp glyph box's top-left corner.
  static const left = 19.5;
  static const top = -3.5;

  static const _style = TextStyle(
    inherit: false,
    fontFamily: 'Roboto',
    fontSize: 12,
    fontWeight: FontWeight.w600,
    color: Color(0xFFFFFFFF),
    height: 1,
    letterSpacing: 0,
    textBaseline: TextBaseline.alphabetic,
  );

  /// What the badge shows for [count].
  static String textOf(int count) => count > 99 ? '99+' : '$count';

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Container(
        key: const ValueKey('nav-badge'),
        height: height,
        constraints: const BoxConstraints(minWidth: height),
        padding: const EdgeInsets.symmetric(horizontal: pad),
        alignment: Alignment.center,
        decoration: const ShapeDecoration(color: color, shape: StadiumBorder()),
        child: Text(textOf(count), style: _style, textScaler: TextScaler.noScaling, maxLines: 1),
      ),
    );
  }
}
