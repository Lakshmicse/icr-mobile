import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/theme/app_colors.dart';
import 'package:icr_mobile/core/theme/app_theme.dart';
import 'package:icr_mobile/features/shell/icr_bottom_nav.dart';
import 'package:icr_mobile/features/shell/nav_icons.dart';
import 'package:icr_mobile/features/shell/nav_web_icons.dart';

import 'helpers/fonts.dart';

/// The owner, 13 Nov 2026: "Bottom navigation bar has uneven spacing some icons have the space more some small
/// space." Six equal slots had put the long labels almost touching and left the short ones adrift; each tab now
/// takes its label's width and an equal share of the spare room, so neighbours stand the same distance apart. Since
/// 15 Dec 2026 My Network, with LinkedIn's count of invitations waiting, stands fourth in Marketplace's place (owner:
/// "Remove the Marketplace from the Bottom Navigation bar and Replce it with the My Network ."), still six tabs. Since
/// 23 Dec 2026 the six glyphs are the website's icons ([NavWebGlyph]; owner: "Copy the Web icons in the bottom
/// navigation bar ."), in the bar's one ink switch ([IcrBottomNav.ink]). From 18 to 22 Dec they were a painted family
/// ([NavIcon]), which the shell's stand-in pages still draw and the last tests here still hold.
void main() {
  setUpAll(() async {
    await loadAppFonts();
    // The icons are parsed off the main isolate, which a widget test's fake clock never waits for: parsed here, they
    // are drawn from flutter_svg's cache in the frame that asks for them.
    await NavWebIcon.precache();
  });

  /// The bar alone on a phone [width] dp wide, at 2 px per dp. [boundary] keys a RepaintBoundary around it, for a test
  /// that reads its pixels.
  Future<void> pumpBar(
    WidgetTester tester,
    double width, {
    double textScale = 1,
    AppTab current = AppTab.home,
    ValueListenable<int>? badge,
    Key? boundary,
  }) async {
    tester.view.physicalSize = Size(width * 2, 400);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final bar = IcrBottomNav(current: current, onSelect: (_) {}, networkBadge: badge);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: MediaQuery(
          data: MediaQueryData(size: Size(width, 200), textScaler: TextScaler.linear(textScale)),
          child: Scaffold(
            bottomNavigationBar: boundary == null ? bar : RepaintBoundary(key: boundary, child: bar),
          ),
        ),
      ),
    );
    // The icons' pictures come from the cache in the first frame and are drawn in the next.
    await tester.pump();
  }

  /// The darkest red value of [glyph] drawn on white at 2.625 px per dp (a phone's ratio).
  Future<int> darkest(WidgetTester tester, Widget glyph) async {
    final key = GlobalKey();
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: RepaintBoundary(
            key: key,
            // 40 dp is a whole 105 px, so every pixel of the picture is on the white.
            child: ColoredBox(
              color: const Color(0xFFFFFFFF),
              child: SizedBox.square(dimension: 40, child: Center(child: glyph)),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(key));
    final bytes = (await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 2.625);
      final data = await image.toByteData();
      image.dispose();
      return data;
    }))!;
    var low = 255;
    for (var i = 0; i < bytes.lengthInBytes; i += 4) {
      low = math.min(low, bytes.getUint8(i));
    }
    return low;
  }

  /// The space between each tab and the next. A tab is its label, or its glyph where the word is the narrower.
  List<double> gaps(WidgetTester tester) {
    final spans = [
      for (final tab in IcrBottomNav.tabs)
        () {
          final label = tester.getRect(find.text(tab.label));
          final half = (label.width < IcrBottomNav.glyphWidth ? IcrBottomNav.glyphWidth : label.width) / 2;
          return (left: label.center.dx - half, right: label.center.dx + half);
        }(),
    ];
    return [for (var i = 1; i < spans.length; i++) spans[i].left - spans[i - 1].right];
  }

  /// The slot of [tab] (its label, or "My Network, 3 new invitations" while a count is on it).
  Finder slotOf(AppTab tab) => find.bySemanticsLabel(RegExp('^${RegExp.escape(tab.label)}'));

  /// The glyph drawn in [tab]'s slot.
  Finder glyphOf(AppTab tab) => find.descendant(of: slotOf(tab), matching: find.byType(NavWebGlyph));

  for (final width in [360.0, 390.0, 412.0]) {
    testWidgets('the six tabs stand the same distance apart at ${width.toInt()} dp', (tester) async {
      await pumpBar(tester, width);
      expect(IcrBottomNav.tabs, hasLength(6));
      final between = gaps(tester);
      final least = between.reduce((a, b) => a < b ? a : b);
      final most = between.reduce((a, b) => a > b ? a : b);
      expect(most - least, lessThan(0.5), reason: 'gaps $between');
      expect(least, greaterThan(IcrBottomNav.minGap));
      // The bar is filled edge to edge and nothing overflows.
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('each glyph sits over the middle of its own label', (tester) async {
    await pumpBar(tester, 390);
    for (final tab in IcrBottomNav.tabs) {
      final item = tester.getRect(find.bySemanticsLabel(tab.label));
      final label = tester.getRect(find.text(tab.label));
      expect(label.center.dx, closeTo(item.center.dx, 0.6), reason: tab.label);
    }
  });

  testWidgets('a tab is its outline until it is the open one, then the filled glyph', (tester) async {
    // Owner, 13 Nov 2026: "before selection it should be outlined icons once selected convert it to filled".
    bool drawnFilled(AppTab tab) => tester.widget<NavWebGlyph>(glyphOf(tab)).filled;

    await pumpBar(tester, 390);
    expect(drawnFilled(AppTab.home), isTrue, reason: 'Home is open');
    for (final tab in IcrBottomNav.tabs.skip(1)) {
      expect(drawnFilled(tab), isFalse, reason: tab.label);
    }

    await pumpBar(tester, 390, current: AppTab.learning);
    expect(drawnFilled(AppTab.home), isFalse);
    expect(drawnFilled(AppTab.learning), isTrue);

    await pumpBar(tester, 390, current: AppTab.jobs);
    expect(drawnFilled(AppTab.jobs), isTrue);
    expect(drawnFilled(AppTab.learning), isFalse);
    await pumpBar(tester, 390, current: AppTab.discover);
    expect(drawnFilled(AppTab.discover), isTrue);
    await pumpBar(tester, 390, current: AppTab.mentorship);
    expect(drawnFilled(AppTab.mentorship), isTrue);
    expect(drawnFilled(AppTab.network), isFalse);
    await pumpBar(tester, 390, current: AppTab.network);
    expect(drawnFilled(AppTab.network), isTrue);
    expect(drawnFilled(AppTab.home), isFalse);
    expect(drawnFilled(AppTab.mentorship), isFalse);
  });

  testWidgets("each destination draws its own website icon, the filled twin only while selected", (tester) async {
    // Owner, 23 Dec 2026: "Copy the Web icons in the bottom navigation bar ."
    const icons = {
      AppTab.home: NavWebIcon.home,
      AppTab.learning: NavWebIcon.learning,
      AppTab.mentorship: NavWebIcon.mentorship,
      AppTab.network: NavWebIcon.network,
      AppTab.jobs: NavWebIcon.jobs,
      AppTab.discover: NavWebIcon.discover,
    };
    expect(IcrBottomNav.tabs, icons.keys.toList());
    expect(icons.values.toSet(), hasLength(6));
    for (final selected in [...IcrBottomNav.tabs, AppTab.marketplace, AppTab.forums]) {
      await pumpBar(tester, 390, current: selected);
      await tester.pumpAndSettle();
      expect(find.byType(NavWebGlyph), findsNWidgets(6));
      expect(find.text('Marketplace'), findsNothing);
      for (final tab in IcrBottomNav.tabs) {
        final slot = find.bySemanticsLabel(tab.label);
        final icon = find.descendant(of: slot, matching: find.byType(NavWebGlyph));
        final widget = tester.widget<NavWebGlyph>(icon);
        expect(widget.icon, icons[tab]);
        expect(widget.filled, tab == selected);
        expect(widget.color, tab == selected ? IcrBottomNav.active : IcrBottomNav.inactive);
        // The website's file, painted whole in the ink, as the website paints it through a mask.
        final picture = tester.widget<SvgPicture>(find.descendant(of: icon, matching: find.byType(SvgPicture)));
        expect((picture.bytesLoader as SvgAssetLoader).assetName, icons[tab]!.asset(filled: tab == selected));
        expect(picture.colorFilter, ColorFilter.mode(widget.color, BlendMode.srcIn));
        expect(tester.getSize(icon), const Size.square(24));
        expect(tester.getCenter(icon).dx, closeTo(tester.getCenter(slot).dx, 0.5));
      }
      expect(tester.takeException(), isNull);
    }
  });

  test(
    'every icon file is in the app, an outline and a filled twin for each tab, each the size it is drawn at',
    () async {
      for (final icon in NavWebIcon.values) {
        for (final filled in [false, true]) {
          final name = icon.asset(filled: filled);
          final svg = await rootBundle.loadString(name);
          expect(svg, contains('<svg'), reason: name);
          // The website draws a file at its own width and height, which fit the 24 dp box.
          final size = _svgSize(svg);
          expect(size.width, inInclusiveRange(19, 24), reason: name);
          expect(size.height, inInclusiveRange(18, 21), reason: name);
        }
      }
    },
  );

  testWidgets("each icon is drawn at the designer's own size, centred in its 24 dp box, as the website draws it", (
    tester,
  ) async {
    // The website's mask is `maskSize: 'auto'` in a 24 px box: the file's own width and height, centred.
    final sizes = <String, Size>{};
    await tester.runAsync(() async {
      for (final icon in NavWebIcon.values) {
        for (final filled in [false, true]) {
          final name = icon.asset(filled: filled);
          sizes[name] = _svgSize(await rootBundle.loadString(name));
        }
      }
    });
    for (final current in IcrBottomNav.tabs) {
      await pumpBar(tester, 390, current: current);
      for (final tab in IcrBottomNav.tabs) {
        final box = glyphOf(tab);
        final picture = find.descendant(of: box, matching: find.byType(SvgPicture));
        final name = tester.widget<NavWebGlyph>(box).icon.asset(filled: tab == current);
        expect(tester.getSize(picture), sizes[name], reason: name);
        final centre = tester.getCenter(picture) - tester.getCenter(box);
        expect(centre.distance, lessThan(0.01), reason: name);
      }
    }
  });

  testWidgets("each website icon is one flat coat of the bar's ink: where its lines cross they are no darker", (
    tester,
  ) async {
    // As on the website, whose mask paints the file's shape in one colour. The bar's LinkedIn inks are translucent
    // black, and the designer's lines cross (the compass's needle over its ring, the briefcase's handle on its body).
    for (final color in [NavInk.linkedIn.inactive, NavInk.linkedIn.active]) {
      // One coat on white lets 255 times what the colour leaves through.
      final flat = (255 * (1 - color.a)).round();
      for (final icon in NavWebIcon.values) {
        for (final filled in [false, true]) {
          final low = await darkest(tester, NavWebGlyph(icon, color: color, filled: filled));
          final which = '${icon.name}, ${filled ? 'filled' : 'outlined'}, alpha ${color.a}';
          expect(low, greaterThanOrEqualTo(flat - 1), reason: '$which: no darker joins');
          expect(low, lessThanOrEqualTo(flat + 3), reason: '$which: drawn, in the full ink');
        }
      }
    }
  });

  testWidgets("My Network is fourth, where Marketplace was, and draws the website's My Network icon", (tester) async {
    // Owner, 15 Dec 2026: "the icon should be placed as Same LinkedIn", then, the same day: "Remove the Marketplace
    // from the Bottom Navigation bar and Replce it with the My Network ."
    expect(IcrBottomNav.tabs.indexOf(AppTab.network), 3);
    expect(IcrBottomNav.tabs, [
      AppTab.home,
      AppTab.learning,
      AppTab.mentorship,
      AppTab.network,
      AppTab.jobs,
      AppTab.discover,
    ]);
    expect(AppTab.network.label, 'My Network');
    await pumpBar(tester, 390);
    expect(tester.widget<NavWebGlyph>(glyphOf(AppTab.network)).icon, NavWebIcon.network);
    expect(
      tester.widget<NavWebGlyph>(find.byType(NavWebGlyph).at(3)).icon,
      NavWebIcon.network,
      reason: 'the fourth slot',
    );
    final slot = tester.getRect(slotOf(AppTab.network));
    expect(tester.getRect(glyphOf(AppTab.network)).center.dx, closeTo(slot.center.dx, 0.6));
  });

  // At text 1.3 a 320 dp bar has no room for even gaps and falls back to six equal slots.
  for (final scale in [1.0, 1.3]) {
    testWidgets('at 320 dp, text $scale, the six icons share one centre line inside their slots, and "99+" covers '
        "only a corner of My Network's icon and clears the briefcase", (tester) async {
      // "99+", the widest count, on My Network.
      final badge = ValueNotifier(120);
      addTearDown(badge.dispose);
      await pumpBar(tester, 320, textScale: scale, badge: badge);
      expect(tester.takeException(), isNull);
      final bar = tester.getRect(find.byType(IcrBottomNav));
      final icons = find.byType(NavWebGlyph);
      expect(icons, findsNWidgets(6));
      final y = tester.getCenter(icons.first).dy;
      for (final (i, tab) in IcrBottomNav.tabs.indexed) {
        final icon = tester.getRect(icons.at(i));
        final slot = tester.getRect(slotOf(tab));
        expect(icon.center.dy, y, reason: tab.label);
        expect(icon.center.dx, closeTo(slot.center.dx, 0.6), reason: tab.label);
        expect(slot.height, greaterThanOrEqualTo(48));
        expect(slot.contains(icon.topLeft), isTrue, reason: tab.label);
        expect(slot.contains(icon.bottomRight), isTrue, reason: tab.label);
        if (tab == AppTab.network) {
          final red = tester.getRect(find.byType(NavBadge));
          expect(find.text('99+'), findsOneWidget);
          // On a phone this narrow "99+" reaches past its slot, never as far as the next glyph.
          expect(
            red.right,
            lessThan(tester.getRect(glyphOf(AppTab.jobs)).left),
            reason: '"99+" clear of the briefcase',
          );
          expect(red.left, greaterThanOrEqualTo(icon.right - 4.5 - 0.01), reason: 'the count covers only a corner');
          expect(red.top, greaterThanOrEqualTo(bar.top + 3), reason: 'below the line over the open tab');
        }
      }
    });
  }

  testWidgets('at 320 dp and text 1.3 "99+" is drawn whole where it reaches past My Network\'s slot', (tester) async {
    // The count is a child of the glyph box's own Stack (Clip.none); the slot's Stack clips only its own children, so
    // nothing cuts the "+" at the slot's edge. Read from the pixels: the red runs on past the edge to the count's end.
    final badge = ValueNotifier(120);
    addTearDown(badge.dispose);
    final shot = GlobalKey();
    await pumpBar(tester, 320, textScale: 1.3, badge: badge, boundary: shot);
    final slot = tester.getRect(slotOf(AppTab.network));
    final red = tester.getRect(find.byType(NavBadge));
    expect(red.right, greaterThan(slot.right + 1), reason: 'the count reaches past the slot');

    const ratio = 2.0;
    final origin = tester.getTopLeft(find.byKey(shot));
    final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(shot));
    final (width, bytes) = (await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: ratio);
      final data = await image.toByteData();
      final width = image.width;
      image.dispose();
      return (width, data!);
    }))!;
    // LinkedIn's red, #CC1016, give or take the antialiasing.
    bool isRed(int x, int y) {
      final i = (y * width + x) * 4;
      return (bytes.getUint8(i) - 0xCC).abs() <= 8 &&
          (bytes.getUint8(i + 1) - 0x10).abs() <= 8 &&
          (bytes.getUint8(i + 2) - 0x16).abs() <= 8;
    }

    // Along the count's middle row, from the slot's edge to the bar's.
    final row = ((red.center.dy - origin.dy) * ratio).round();
    final edge = ((slot.right - origin.dx) * ratio).ceil();
    final past = [
      for (var x = edge; x < width; x++)
        if (isRed(x, row)) x,
    ];
    expect(past, isNotEmpty, reason: 'red right of the slot edge');
    expect(past.last / ratio + origin.dx, greaterThan(red.right - 1.5), reason: 'the end of "99+" is drawn, not cut');
  });

  test('one constant switches the inks: LinkedIn greys, or ICR blue', () {
    // The bar's colours come from [IcrBottomNav.ink] alone.
    expect(IcrBottomNav.active, IcrBottomNav.ink.active);
    expect(IcrBottomNav.inactive, IcrBottomNav.ink.inactive);
    // LinkedIn's: 90 % and 60 % black.
    expect(NavInk.linkedIn.active, const Color(0xE6000000));
    expect(NavInk.linkedIn.inactive, const Color(0x99000000));
    // ICR blue's, as Codex drew them on 17 Dec 2026.
    expect(NavInk.icrBlue.active, AppColors.primary);
    expect(NavInk.icrBlue.inactive, const Color(0xFF546479));
  });

  // The painted family the bar drew from 18 to 22 Dec 2026; the shell's stand-in pages for My Network and Jobs still
  // draw two of its glyphs.

  testWidgets('each painted glyph is one flat coat of its colour: where its shapes meet they are no darker (LinkedIn '
      'n10)', (tester) async {
    // LinkedIn's colours are translucent black. A glyph is several shapes (the book's two pages and spine, My Network's
    // two people, the briefcase's handle on its body), and painted one over the other their joins came out darker:
    // 84 % black (#292929) in the 60 % grey.
    for (final color in [NavInk.linkedIn.inactive, NavInk.linkedIn.active]) {
      // One coat on white lets 255 times what the colour leaves through.
      final flat = (255 * (1 - color.a)).round();
      for (final filled in [false, true]) {
        for (final glyph in NavGlyph.values) {
          expect(
            await darkest(tester, NavIcon(glyph, color: color, filled: filled, accent: NavIcon.greyAccentOf(color))),
            greaterThanOrEqualTo(flat - 1),
            reason: '${glyph.name}, ${filled ? 'filled' : 'outlined'}, alpha ${color.a}',
          );
        }
      }
    }
  });

  test("the painted family's second tones: a lighter grey for a grey ink, light blue for ICR blue", () {
    final grey = NavIcon.greyAccentOf(NavInk.linkedIn.active);
    expect(grey.a, 1, reason: 'opaque inside the glyph, which is laid down at the ink alpha');
    expect([grey.r, grey.g], [grey.b, grey.b], reason: 'a grey, no hue');
    expect(grey.b, closeTo(.46, .01));
    expect(NavIcon.blueAccentOf(AppColors.primary), Color.lerp(AppColors.primary, Colors.lightBlue, .54));
    // A glyph drawn without one (the stand-in pages, in ICR blue) takes the light blue.
    expect(const NavIcon(NavGlyph.network, color: AppColors.primary).accent, isNull);
  });

  testWidgets('the count of invitations waiting sits on My Network, hidden at 0, and the screen reader says it', (
    tester,
  ) async {
    final badge = ValueNotifier<int>(0);
    addTearDown(badge.dispose);
    await pumpBar(tester, 390, badge: badge);
    expect(find.byType(NavBadge), findsNothing);
    expect(find.bySemanticsLabel('My Network'), findsOneWidget);

    badge.value = 3;
    await tester.pump();
    expect(find.byType(NavBadge), findsOneWidget);
    expect(find.text('3'), findsOneWidget);
    expect(find.bySemanticsLabel('My Network, 3 new invitations'), findsOneWidget);
    // On the glyph's top-right, inside the bar, LinkedIn's 20.2 dp red.
    final glyph = tester.getRect(glyphOf(AppTab.network));
    expect(tester.widget<NavWebGlyph>(glyphOf(AppTab.network)).icon, NavWebIcon.network);
    final red = tester.getRect(find.byType(NavBadge));
    expect(red.height, closeTo(53 / 2.625, 0.01));
    expect(red.width, closeTo(53 / 2.625, 0.01), reason: 'one digit: a circle');
    expect(red.left, greaterThan(glyph.center.dx));
    expect(red.top, greaterThanOrEqualTo(tester.getRect(find.byType(IcrBottomNav)).top));
    expect(red.center.dy, lessThan(glyph.center.dy));

    badge.value = 1;
    await tester.pump();
    expect(find.bySemanticsLabel('My Network, 1 new invitation'), findsOneWidget);

    badge.value = 14;
    await tester.pump();
    expect(find.text('14'), findsOneWidget);
    expect(tester.getSize(find.byType(NavBadge)).width, greaterThan(53 / 2.625), reason: 'two digits widen it');

    badge.value = 120;
    await tester.pump();
    expect(find.text('99+'), findsOneWidget);
    expect(find.bySemanticsLabel('My Network, 120 new invitations'), findsOneWidget);

    // Nothing on any other tab, and the six still fit.
    expect(find.descendant(of: find.bySemanticsLabel('Home'), matching: find.byType(NavBadge)), findsNothing);
    expect(tester.takeException(), isNull);

    badge.value = 0;
    await tester.pump();
    expect(find.byType(NavBadge), findsNothing);
  });

  for (final (width, scale, count) in [
    (360.0, 1.15, 7),
    (390.0, 1.15, 7),
    (412.0, 1.15, 7),
    (360.0, 1.3, 120),
    (412.0, 1.3, 120),
  ]) {
    testWidgets('at text scale $scale the six tabs fit ${width.toInt()} dp with nothing cut off', (tester) async {
      final badge = ValueNotifier<int>(count);
      addTearDown(badge.dispose);
      await pumpBar(tester, width, textScale: scale, badge: badge);
      expect(tester.takeException(), isNull);
      final bar = tester.getRect(find.byType(IcrBottomNav));
      for (final tab in IcrBottomNav.tabs) {
        final label = tester.getRect(find.text(tab.label));
        final slot = tester.getRect(slotOf(tab));
        expect(label.left, greaterThanOrEqualTo(slot.left - 0.01), reason: tab.label);
        expect(label.right, lessThanOrEqualTo(slot.right + 0.01), reason: tab.label);
        expect(slot.right, lessThanOrEqualTo(bar.right + 0.01));
        // The glyph stays over its label, inside its slot.
        final glyph = tester.getRect(glyphOf(tab));
        expect(glyph.left, greaterThanOrEqualTo(slot.left), reason: tab.label);
        expect(glyph.right, lessThanOrEqualTo(slot.right), reason: tab.label);
      }
      // The badge stays inside My Network's slot.
      final slot = tester.getRect(slotOf(AppTab.network));
      final red = tester.getRect(find.byType(NavBadge));
      expect(red.right, lessThanOrEqualTo(slot.right));
    });
  }

  testWidgets('Marketplace and Forums have no slot: while one is open no bar item is lit', (tester) async {
    // Marketplace left the bar on 15 Dec 2026 as Forums had: the shell still holds both, opened by `AppShell.goToTab`
    // from the website's links, the app's search, Home's rails and the drawer.
    expect(IcrBottomNav.tabs, isNot(contains(AppTab.marketplace)));
    expect(IcrBottomNav.tabs, isNot(contains(AppTab.forums)));
    final handle = tester.ensureSemantics();
    for (final open in [AppTab.marketplace, AppTab.forums]) {
      await pumpBar(tester, 390, current: open);
      expect(find.bySemanticsLabel(open.label), findsNothing, reason: open.label);
      expect(find.text(open.label), findsNothing, reason: open.label);
      for (final tab in IcrBottomNav.tabs) {
        final node = tester.getSemantics(find.bySemanticsLabel(tab.label));
        expect(
          node.flagsCollection.isSelected,
          ui.Tristate.isFalse,
          reason: '${tab.label} while ${open.label} is open',
        );
      }
      // Every glyph is its outline, and no tab has the open tab's line over it.
      final glyphs = tester.widgetList<NavWebGlyph>(find.byType(NavWebGlyph));
      expect(glyphs, hasLength(6));
      expect(glyphs.where((g) => g.filled), isEmpty);
      final lines = find.byWidgetPredicate(
        (w) => w is Positioned && w.height == 3 && w.child is DecoratedBox,
        description: "the open tab's line",
      );
      expect(lines, findsNothing);
    }
    await pumpBar(tester, 390, current: AppTab.jobs);
    expect(
      find.byWidgetPredicate((w) => w is Positioned && w.height == 3 && w.child is DecoratedBox),
      findsOneWidget,
      reason: 'an open tab in the bar has its line',
    );
    handle.dispose();
  });

  testWidgets('each item opens its own tab, My Network included', (tester) async {
    final chosen = <AppTab>[];
    tester.view.physicalSize = const Size(780, 400);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: Scaffold(
          bottomNavigationBar: IcrBottomNav(current: AppTab.home, onSelect: chosen.add),
        ),
      ),
    );
    for (final tab in IcrBottomNav.tabs) {
      await tester.tap(find.bySemanticsLabel(tab.label));
    }
    expect(chosen, IcrBottomNav.tabs);
  });

  testWidgets('with a very large font the bar falls back to equal slots and nothing overflows', (tester) async {
    await pumpBar(tester, 360, textScale: 2);
    expect(tester.takeException(), isNull);
    final widths = {
      for (final tab in IcrBottomNav.tabs) tester.getSize(find.bySemanticsLabel(tab.label)).width.round(),
    };
    expect(widths, hasLength(1), reason: 'equal slots');
  });
}

/// The width and height an SVG file gives itself (`<svg width="20" height="19" …>`).
Size _svgSize(String svg) {
  final tag = RegExp(r'<svg\b[^>]*>').firstMatch(svg)![0]!;
  double attr(String name) => double.parse(RegExp('\\b$name="([0-9.]+)"').firstMatch(tag)![1]!);
  return Size(attr('width'), attr('height'));
}
