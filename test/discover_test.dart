import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/app_screens.dart';
import 'package:icr_mobile/core/theme/app_text.dart';
import 'package:icr_mobile/core/theme/app_theme.dart';
import 'package:icr_mobile/core/util/links.dart';
import 'package:icr_mobile/features/discover/discover_sheet.dart';
import 'package:icr_mobile/features/feed/demo_feed_repository.dart';
import 'package:icr_mobile/features/groups/data/group_models.dart' show GroupsTab;
import 'package:icr_mobile/features/groups/groups_nav.dart';
import 'package:icr_mobile/features/shell/app_shell.dart';
import 'package:icr_mobile/features/shell/icr_bottom_nav.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'helpers/fonts.dart';
import 'helpers/layout_audit.dart';

Widget _shell() => MaterialApp(
  theme: buildAppTheme(),
  home: const AppShell(
    home: Scaffold(body: Center(child: Text('the feed'))),
  ),
);

/// A door's words on the open sheet. The sheet's Marketplace and the bottom bar's (while the bar still has one) are
/// told apart by where they sit.
Finder _door(String label) => find.descendant(of: find.byType(DiscoverSheet), matching: find.text(label));

/// The owner's eight doors (15 Dec 2026), row by row, left before right, with the website page each stands for.
const _doors = {
  'Marketplace': '/vendors',
  'Forums': '/community',
  'Groups': '/groups',
  'Events': '/events',
  'Chapters': '/chapters',
  'Councils': '/councils',
  'Post Requirement': '/rfq/new',
  'Digital Library': '/documents',
};

/// A PNG's size in pixels, from its header.
(int, int) _pngSize(ByteData data) => (data.getUint32(16), data.getUint32(20));

/// The app's smallest text: nothing under 12 sp (`AppText`, owner's call, 27 Oct 2026).
const _floor = 12.0;

/// The sheet alone on a phone [width] dp wide, its words at [scale] times the normal size (Android's font size
/// setting).
Future<void> _pumpSheet(WidgetTester tester, {required double width, required double scale}) async {
  tester.view.physicalSize = Size(width * 2, 1600);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: buildAppTheme(),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
        child: child!,
      ),
      home: Scaffold(
        body: Align(
          alignment: Alignment.bottomCenter,
          child: DiscoverSheet(onOpen: (_) {}),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// A label as drawn: its words' box (after any shrinking), how much they were shrunk (1: not at all), the words on
/// each of its lines, and its door's box.
({Rect words, double shrink, List<String> lines, Rect door}) _measure(WidgetTester tester, String label) {
  final words = _door(label);
  final drawn = tester.getRect(words);
  // Each letter's line, found by the top of the box it is drawn in.
  final paragraph = tester.renderObject<RenderParagraph>(words);
  final byLine = <double, StringBuffer>{};
  for (var i = 0; i < label.length; i++) {
    final boxes = paragraph.getBoxesForSelection(TextSelection(baseOffset: i, extentOffset: i + 1));
    if (boxes.isEmpty) continue;
    byLine.putIfAbsent(boxes.first.top.roundToDouble(), StringBuffer.new).write(label[i]);
  }
  final tops = byLine.keys.toList()..sort();
  return (
    words: drawn,
    shrink: drawn.height / tester.getSize(words).height,
    lines: [for (final top in tops) byLine[top].toString().trim()],
    door: tester.getRect(find.ancestor(of: words, matching: find.byType(InkWell)).first),
  );
}

void main() {
  // The app's own Roboto, so a label is as wide here as on a phone.
  setUpAll(loadAppFonts);

  group('on a phone 360 dp wide', () {
    testWidgets('at the normal text size every label is whole and full size inside its door', (tester) async {
      await _pumpSheet(tester, width: 360, scale: 1);
      for (final label in _doors.keys) {
        final m = _measure(tester, label);
        expect(m.shrink, closeTo(1, 0.001), reason: '$label is drawn at its full size');
        expect(m.lines, [label], reason: '$label is one line');
        expect(m.words.left - m.door.left, DiscoverSheet.labelLeft, reason: label);
        expect(
          m.words.right,
          lessThanOrEqualTo(m.door.right - DiscoverSheet.labelRight + 0.01),
          reason: '$label is not cut off',
        );
      }
    });

    testWidgets('at 1.3x text every label grows with it: Post Requirement takes two lines rather than staying at 13 '
        'sp on one', (tester) async {
      await _pumpSheet(tester, width: 360, scale: 1.3);
      final shrunk = <String>[];
      for (final label in _doors.keys) {
        final m = _measure(tester, label);
        expect(m.words.left - m.door.left, closeTo(DiscoverSheet.labelLeft, 0.01), reason: label);
        expect(
          m.words.right,
          lessThanOrEqualTo(m.door.right - DiscoverSheet.labelRight + 0.01),
          reason: '$label is not cut off',
        );
        expect(m.words.top, greaterThanOrEqualTo(m.door.top - 0.01), reason: '$label stays inside its door');
        expect(m.words.bottom, lessThanOrEqualTo(m.door.bottom + 0.01), reason: '$label stays inside its door');
        expect(m.words.center.dy, closeTo(m.door.center.dy, 0.5), reason: '$label sits in the middle of its door');
        if (label == 'Post Requirement') {
          // Too long for its door on one line, where it would stay at 13.1 sp, the normal size, as it did from 17 to
          // 18 Dec 2026 (and was cut off, 26 dp of it, before that). On two lines it is about 16.2 sp, as near the
          // others' 16.9 as the door's height allows.
          expect(m.lines, ['Post', 'Requirement']);
          expect(AppText.discoverTile.fontSize! * 1.3 * m.shrink, greaterThan(16), reason: label);
        } else {
          expect(m.lines, [label], reason: '$label is one line');
        }
        if (m.shrink < 0.999) shrunk.add(label);
      }
      // The rest grow with the text, all the way.
      expect(shrunk, ['Post Requirement']);
      expect(layoutProblems(), isEmpty);
      expect(tester.takeException(), isNull);
    });

    testWidgets('at 2.0x text a label takes a second line only where that draws it larger', (tester) async {
      await _pumpSheet(tester, width: 360, scale: 2);
      for (final label in _doors.keys) {
        final m = _measure(tester, label);
        final size = AppText.discoverTile.fontSize! * 2 * m.shrink;
        expect(
          m.words.right,
          lessThanOrEqualTo(m.door.right - DiscoverSheet.labelRight + 0.01),
          reason: '$label is not cut off',
        );
        expect(m.words.top, greaterThanOrEqualTo(m.door.top - 0.01), reason: '$label stays inside its door');
        expect(m.words.bottom, lessThanOrEqualTo(m.door.bottom + 0.01), reason: '$label stays inside its door');
        expect(size, greaterThan(16), reason: label);
        // Post Requirement: about 13.1 sp on one line, 16.3 on two. Digital Library: about 16.9 sp on one line, which
        // two lines (16.3, all the door's height allows) would not beat, so it keeps to one.
        expect(m.lines, label == 'Post Requirement' ? ['Post', 'Requirement'] : [label], reason: label);
      }
      expect(layoutProblems(), isEmpty);
      expect(tester.takeException(), isNull);
    });
  });

  group('on a phone 320 dp wide', () {
    for (final scale in [1.0, 1.3, 2.0]) {
      // At 1.0x Digital Library fits on one line; from 1.3x two lines draw it larger (about 16.2 sp, against 13.7 on
      // one line).
      final wrapped = {
        'Post Requirement': ['Post', 'Requirement'],
        if (scale > 1) 'Digital Library': ['Digital', 'Library'],
      };
      testWidgets('at ${scale}x text no label goes under 12 sp: ${wrapped.keys.join(' and ')} '
          '${wrapped.length > 1 ? 'take' : 'takes'} two lines, broken between the words', (tester) async {
        await _pumpSheet(tester, width: 320, scale: scale);
        for (final label in _doors.keys) {
          final m = _measure(tester, label);
          expect(m.words.left - m.door.left, closeTo(DiscoverSheet.labelLeft, 0.01), reason: label);
          expect(
            m.words.right,
            lessThanOrEqualTo(m.door.right - DiscoverSheet.labelRight + 0.01),
            reason: '$label is not cut off',
          );
          expect(m.words.top, greaterThanOrEqualTo(m.door.top - 0.01), reason: '$label stays inside its door');
          expect(m.words.bottom, lessThanOrEqualTo(m.door.bottom + 0.01), reason: '$label stays inside its door');
          expect(AppText.discoverTile.fontSize! * scale * m.shrink, greaterThanOrEqualTo(_floor - 0.01), reason: label);
          // On one line Post Requirement would have to shrink to 10.7 sp, as it did until 18 Dec 2026.
          expect(m.lines, wrapped[label] ?? [label], reason: label);
        }
        expect(layoutProblems(), isEmpty);
        expect(tester.takeException(), isNull);
      });
    }
  });

  testWidgets('a door with an in-app screen opens it, and Back returns to the shell', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: AppShell(
          home: const Scaffold(body: Center(child: Text('the feed'))),
          doors: {'/events': (_) => const Scaffold(body: Center(child: Text('the events screen')))},
        ),
      ),
    );
    await tester.tap(find.text('Discover'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Events'));
    await tester.pumpAndSettle();
    expect(find.text('the events screen'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('the events screen'), findsNothing);
    expect(find.text('the feed'), findsOneWidget);
    // The sheet closed when the door was taken.
    expect(find.text('Chapters'), findsNothing);
  });

  testWidgets('a screen a door opened can open the profile menu, which leaves it first', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: AppShell(
          drawer: const Drawer(child: Text('the profile menu')),
          home: const Scaffold(body: Center(child: Text('the feed'))),
          doors: {
            '/events': (ctx) => Scaffold(
              body: Center(
                child: TextButton(onPressed: () => AppShell.openDrawer(ctx), child: const Text('my photo')),
              ),
            ),
          },
        ),
      ),
    );
    await tester.tap(find.text('Discover'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Events'));
    await tester.pumpAndSettle();
    expect(find.text('my photo'), findsOneWidget);

    await tester.tap(find.text('my photo'));
    await tester.pumpAndSettle();
    expect(find.text('my photo'), findsNothing);
    expect(find.text('the profile menu'), findsOneWidget);
  });

  testWidgets('Discover opens the sheet over the tab, and Back closes it', (tester) async {
    await tester.pumpWidget(_shell());
    expect(find.text('Chapters'), findsNothing);

    await tester.tap(find.text('Discover'));
    await tester.pumpAndSettle();
    expect(find.text('Chapters'), findsOneWidget);
    expect(find.text('Digital Library'), findsOneWidget);
    // The tab is still there underneath.
    expect(find.text('the feed'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Chapters'), findsNothing);
    expect(find.text('the feed'), findsOneWidget);
  });

  testWidgets('the bar lights Discover while its sheet is open, and the tab again after Back', (tester) async {
    // As the website lights its Discover tile while the Discover panel is open (`HomeHeader.tsx`). The tab under the
    // sheet stays the open one: Back, the saved tab and the profile menu's row still read it.
    await tester.pumpWidget(_shell());
    AppTab lit() => tester.widget<IcrBottomNav>(find.byType(IcrBottomNav)).current;
    expect(lit(), AppTab.home);

    await tester.tap(find.text('Discover'));
    await tester.pumpAndSettle();
    expect(lit(), AppTab.discover);
    expect(AppShell.currentTab(tester.element(find.text('the feed'))), AppTab.home, reason: 'the tab under the sheet');

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Chapters'), findsNothing);
    expect(lit(), AppTab.home);

    // A tap on the lit Discover closes the sheet as well.
    await tester.tap(find.text('Discover'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Discover'));
    await tester.pumpAndSettle();
    expect(find.text('Chapters'), findsNothing);
    expect(lit(), AppTab.home);
  });

  testWidgets('with the sheet closed the tab gets every tap', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: AppShell(
          home: Scaffold(
            body: Center(
              child: TextButton(onPressed: () => taps++, child: const Text('like')),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('like'));
    expect(taps, 1);

    await tester.tap(find.text('Discover'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('like'), warnIfMissed: false);
    await tester.pumpAndSettle();
    // That tap landed on the page behind the sheet, which closes it.
    expect(taps, 1);
    expect(find.text('Chapters'), findsNothing);
  });

  testWidgets('tapping the page behind the sheet closes it', (tester) async {
    await tester.pumpWidget(_shell());
    await tester.tap(find.text('Discover'));
    await tester.pumpAndSettle();

    await tester.tapAt(const Offset(200, 80));
    await tester.pumpAndSettle();
    expect(find.text('Chapters'), findsNothing);
  });

  testWidgets('the Discover tab toggles the sheet and another tab closes it', (tester) async {
    await tester.pumpWidget(_shell());
    await tester.tap(find.text('Discover'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Discover'));
    await tester.pumpAndSettle();
    expect(find.text('Chapters'), findsNothing);

    await tester.tap(find.text('Discover'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Jobs'));
    await tester.pumpAndSettle();
    expect(find.text('Chapters'), findsNothing);
    expect(find.text('Jobs Is Coming to the App'), findsOneWidget);
  });

  testWidgets('each door names the page it opens on the website', (tester) async {
    final opened = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: Scaffold(
          body: Align(
            alignment: Alignment.bottomCenter,
            child: DiscoverSheet(onOpen: (door) => opened.add(door.sitePath)),
          ),
        ),
      ),
    );
    for (final label in _doors.keys) {
      await tester.tap(find.text(label));
    }
    // Marketplace is the Supplier Mart (`/vendors`), the Marketplace tab, which has no place in the bar since 15 Dec.
    expect(opened, _doors.values);
  });

  test('the doors are the owner\'s eight (15 Dec 2026) and gate nothing themselves', () {
    // Hire, Sell, Advertise and the "For Business" rule left the sheet; Marketplace, Forums and Groups came in. Whether
    // the member may use a door is the page's own answer (the requirement form asks for a buyer), as on the website;
    // the sheet is the same for a member with a company, one without and a visitor.
    expect({for (final d in DiscoverSheet.doors) d.label: d.sitePath}, _doors);
    expect(DiscoverSheet.rows, hasLength(4));
    // None of them offers a role that only an invite gives.
    for (final d in DiscoverSheet.doors) {
      expect(d.sitePath, isNot(contains('role=')), reason: d.label);
    }
  });

  group('every door', () {
    /// The shell with the two screens the app has (Councils and Events) and the browser's channel listened to.
    Future<List<Uri>> pumpShell(WidgetTester tester) async {
      final launched = <Uri>[];
      const channel = MethodChannel('plugins.flutter.io/url_launcher');
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'launch') launched.add(Uri.parse((call.arguments as Map)['url'] as String));
        return call.method == 'launch' || call.method == 'canLaunch';
      });
      addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, null));
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(),
          home: AppShell(
            home: const Scaffold(body: Center(child: Text('the feed'))),
            doors: {
              '/councils': (_) => const Scaffold(body: Center(child: Text('the councils screen'))),
              '/events': (_) => const Scaffold(body: Center(child: Text('the events screen'))),
            },
          ),
        ),
      );
      return launched;
    }

    Future<void> openSheet(WidgetTester tester) async {
      await tester.tap(find.text('Discover'));
      await tester.pumpAndSettle();
    }

    testWidgets('the sheet has the owner\'s eight doors in four rows, in order, with no "For Business" rule', (
      tester,
    ) async {
      await pumpShell(tester);
      await openSheet(tester);
      final labels = _doors.keys.toList();
      // Top to bottom, left to right, two to a row.
      final spots = [for (final l in labels) tester.getTopLeft(_door(l))];
      for (var i = 1; i < spots.length; i++) {
        final a = spots[i - 1], b = spots[i];
        final sameRow = i.isOdd;
        expect(
          sameRow ? b.dy == a.dy && b.dx > a.dx : b.dy > a.dy && b.dx < a.dx,
          isTrue,
          reason: '${labels[i - 1]} then ${labels[i]}',
        );
      }
      for (final gone in ['For Business', 'Hire', 'Sell', 'Advertise']) {
        expect(find.text(gone), findsNothing, reason: gone);
      }
    });

    testWidgets('every label starts at the same place in its door, every picture is centred in the same column, and '
        'every door is as tall as the others', (tester) async {
      await pumpShell(tester);
      await openSheet(tester);
      final middle = tester.getCenter(find.byType(DiscoverSheet)).dx;
      final lefts = <String, Set<double>>{};
      for (final label in _doors.keys) {
        final door = find.ancestor(of: _door(label), matching: find.byType(InkWell)).first;
        final box = tester.getRect(door);
        expect(box.height, DiscoverSheet.doorHeight, reason: label);
        final column = box.center.dx < middle ? 'left' : 'right';
        lefts.putIfAbsent(column, () => {}).add(tester.getTopLeft(_door(label)).dx - box.left);
        final picture = find.descendant(of: door, matching: find.byWidgetPredicate((w) => w is Image || w is Icon));
        expect(tester.getCenter(picture).dx - box.left, closeTo(DiscoverSheet.artCentre, 0.01), reason: label);
      }
      expect(lefts['left'], {DiscoverSheet.labelLeft});
      expect(lefts['right'], {DiscoverSheet.labelLeft});
    });

    testWidgets('each door has one picture of its own that fits it: a bundled 2x image, or a glyph', (tester) async {
      final images = <String>[];
      for (final door in DiscoverSheet.doors) {
        final icon = door.icon;
        final double width;
        final double height;
        if (icon == null) {
          expect(door.glyph, isNotNull, reason: door.label);
          width = height = DiscoverSheet.glyphSize;
        } else {
          expect(door.glyph, isNull, reason: door.label);
          final data = await rootBundle.load('assets/images/icons/$icon');
          expect(data.lengthInBytes, greaterThan(100), reason: door.label);
          images.add(base64Encode(data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes)));
          // Drawn at scale 2.
          final (w, h) = _pngSize(data);
          width = w / 2;
          height = h / 2;
        }
        // Centred 23 dp in, its right edge stays at least 6 dp short of the label at 45 dp (it is at most 32 dp wide),
        // and it is at most 28 dp tall, inside the 44 dp door.
        expect(DiscoverSheet.artCentre + width / 2, lessThanOrEqualTo(DiscoverSheet.labelLeft - 6), reason: door.label);
        expect(height, lessThanOrEqualTo(28), reason: door.label);
      }
      // No door borrows another's picture (Groups once had a copy of Chapters' as a stand-in).
      expect(images.toSet(), hasLength(images.length));
      // Every door has a picture in the icon family's style; none is a glyph (Groups was Material's until 18 Dec 2026).
      expect([
        for (final d in DiscoverSheet.doors)
          if (d.glyph != null) d.label,
      ], isEmpty);
    });

    test('every picture is coloured like the icon family, mostly ICR blue: none is grey', () async {
      // The owner, 15 Dec 2026: "make the icon color of the Post Requirement as same the others". Its picture was the
      // design's grey glyph until 18 Dec 2026, with no blue in it.
      for (final door in DiscoverSheet.doors) {
        final icon = door.icon;
        // A glyph is drawn in ICR blue; the test above names any door that has one.
        if (icon == null) continue;
        final data = await rootBundle.load('assets/images/icons/$icon');
        final codec = await ui.instantiateImageCodec(data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes));
        final frame = await codec.getNextFrame();
        codec.dispose();
        final rgba = (await frame.image.toByteData(format: ui.ImageByteFormat.rawStraightRgba))!;
        frame.image.dispose();
        // Of the pixels that show, the share in a clear blue (the family draws in ICR blues, with orange touches and
        // pale fills).
        var shown = 0;
        var blue = 0;
        for (var i = 0; i < rgba.lengthInBytes; i += 4) {
          if (rgba.getUint8(i + 3) < 128) continue;
          shown++;
          final (r, g, b) = (rgba.getUint8(i), rgba.getUint8(i + 1), rgba.getUint8(i + 2));
          if (b > r + 40 && b >= g) blue++;
        }
        expect(shown, greaterThan(100), reason: door.label);
        expect(blue / shown, greaterThan(0.4), reason: '${door.label} is drawn in ICR blue, as the family is');
      }
    });

    testWidgets('Councils and Events open the app\'s own screens; Back brings the shell back each time', (
      tester,
    ) async {
      final launched = await pumpShell(tester);
      for (final (label, screen) in [('Councils', 'the councils screen'), ('Events', 'the events screen')]) {
        await openSheet(tester);
        await tester.tap(find.text(label));
        await tester.pumpAndSettle();
        expect(find.text(screen), findsOneWidget, reason: label);
        expect(find.text('Chapters'), findsNothing, reason: 'the sheet closed when the door was taken');

        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(find.text(screen), findsNothing);
        expect(find.text('the feed'), findsOneWidget);
      }
      expect(launched, isEmpty, reason: 'nothing went to the browser');
    });

    testWidgets('every other door opens its page on the website, query and all, and closes the sheet', (tester) async {
      // With no site router (this shell has none), a door with no screen in `doors` goes to the website by its path;
      // in the app the site router opens the app's own screen for each (the next test, and in_app_screens_test).
      final launched = await pumpShell(tester);
      final doors = {
        for (final e in _doors.entries)
          if (e.key != 'Councils' && e.key != 'Events') e.key: 'https://icr.org.in${e.value}',
      };
      for (final entry in doors.entries) {
        launched.clear();
        await openSheet(tester);
        await tester.tap(_door(entry.key));
        await tester.pumpAndSettle();
        expect(launched.map((u) => u.toString()), [entry.value], reason: entry.key);
        expect(find.text('Chapters'), findsNothing, reason: '${entry.key} closes the sheet');
        expect(find.text('the feed'), findsOneWidget);
      }
    });

    testWidgets('in the app Marketplace opens the Supplier Mart, Forums the forum and Groups the Groups page', (
      tester,
    ) async {
      // The app's site router on the shell's context, as `app.dart` binds it (`_wireShell`), under the groups' nav;
      // the Marketplace and Forums tabs stand in for the Supplier Mart and the forum.
      final groupsOpened = <GroupsTab>[];
      addTearDown(() => SiteRoutes.resolver = null);
      await tester.pumpWidget(
        Provider<GroupsNav>.value(
          value: GroupsNav.app(
            openGroups: (context, {tab = GroupsTab.mine, search, showInvitations = false, replace = false}) async =>
                groupsOpened.add(tab),
          ),
          child: MaterialApp(
            theme: buildAppTheme(),
            home: Builder(
              builder: (shell) {
                SiteRoutes.resolver = (uri) => inAppSiteRoute(uri, viewer: DemoFeedRepository.me, shell: shell);
                return const AppShell(
                  home: Scaffold(body: Center(child: Text('the feed'))),
                  marketplace: Scaffold(body: Center(child: Text('the supplier mart'))),
                  forums: Scaffold(body: Center(child: Text('the forum'))),
                );
              },
            ),
          ),
        ),
      );
      // Marketplace left the bottom bar on 15 Dec 2026 and Forums has never had a place in it: their doors open the
      // tabs, which have no slot.
      for (final (label, tab, page) in [
        ('Marketplace', AppTab.marketplace, 'the supplier mart'),
        ('Forums', AppTab.forums, 'the forum'),
      ]) {
        await openSheet(tester);
        await tester.tap(_door(label));
        await tester.pumpAndSettle();
        expect(find.text(page), findsOneWidget, reason: label);
        expect(AppShell.currentTab(tester.element(find.text(page))), tab, reason: label);
        expect(find.text('Chapters'), findsNothing, reason: '$label closes the sheet');
      }
      // Groups is the groups feature's own page, on My groups, as the profile menu's Groups row opens it.
      await openSheet(tester);
      await tester.tap(_door('Groups'));
      await tester.pumpAndSettle();
      expect(groupsOpened, [GroupsTab.mine]);
      expect(find.text('Chapters'), findsNothing, reason: 'Groups closes the sheet');
    });

    testWidgets('a door\'s whole box is the target, not only its words', (tester) async {
      final launched = await pumpShell(tester);
      await openSheet(tester);
      // Near the box's right edge, far from the label: still the Groups door.
      final box = tester.getRect(_door('Groups'));
      await tester.tapAt(Offset(box.right + 60, box.center.dy));
      await tester.pumpAndSettle();
      expect(launched.single.path, '/groups');
    });

    testWidgets('dragging the sheet down closes it, and a short drag settles back open', (tester) async {
      await pumpShell(tester);
      await openSheet(tester);
      // The handle's band, at the sheet's top.
      final handle = tester.getTopLeft(find.byType(DiscoverSheet)) + const Offset(200, 16);
      await tester.dragFrom(handle, const Offset(0, 40));
      await tester.pumpAndSettle();
      expect(find.text('Chapters'), findsOneWidget, reason: 'a short pull springs back');

      await tester.dragFrom(handle, const Offset(0, 300));
      await tester.pumpAndSettle();
      expect(find.text('Chapters'), findsNothing);
      expect(find.text('the feed'), findsOneWidget);
    });
  });
}
