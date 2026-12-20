@Tags(['golden'])
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fonts.dart';
import '../helpers/mentoring_cast.dart';
import '../helpers/overview_world.dart';

/// My Mentoring's Overview (owner, 10 Dec 2026) on the design's phone (411 dp wide), clock (Mon 7 Dec 2026, 10:30) and
/// cast, as tall as its cards, as the design's own full-length renders are: a mentor (Aarav Khanna), a mentee (Pooja
/// Professional, mentored by Aarav) and someone on both sides (Aarav, mentored by Chetan CompanyAdmin). Each is
/// exported at 2x to build/screens/ to look at, and pinned.
void main() {
  setUpAll(loadAppFonts);
  useDesignClock();

  Future<void> export(WidgetTester tester, Finder finder, String name) async {
    final boundary = tester.renderObject<RenderRepaintBoundary>(finder);
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 2);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      Directory('build/screens').createSync(recursive: true);
      File('build/screens/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
    });
  }

  /// Pumps [world] on a phone taller than its cards, measures the list, and shoots it at exactly that length.
  Future<void> shoot(WidgetTester tester, OverviewWorld world, String name) async {
    await pumpOverview(tester, world, designHeight: 6000);
    final viewport = tester.renderObject<RenderViewport>(find.byType(Viewport).first);
    var length = 0.0;
    for (var sliver = viewport.firstChild; sliver != null; sliver = viewport.childAfter(sliver)) {
      length += sliver.geometry!.scrollExtent;
    }
    tester.view.physicalSize = Size(822, (length * 2).ceilToDouble());
    await tester.pumpAndSettle();
    final shot = find.byKey(overviewFrame);
    await export(tester, shot, name);
    await expectLater(shot, matchesGoldenFile('goldens/$name.png'));
  }

  testWidgets('a mentor (mentoring_overview_mentor.png)', (tester) async {
    await shoot(tester, mentorOverviewWorld(), 'mentoring_overview_mentor');
  });

  testWidgets('a mentee (mentoring_overview_mentee.png)', (tester) async {
    await shoot(tester, menteeOverviewWorld(), 'mentoring_overview_mentee');
  });

  testWidgets('both sides (mentoring_overview_both.png)', (tester) async {
    await shoot(tester, bothOverviewWorld(), 'mentoring_overview_both');
  });
}
