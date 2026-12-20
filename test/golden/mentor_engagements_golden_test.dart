@Tags(['golden'])
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/features/mentorship_my/mentor_side/mentor_engagements_screen.dart';
import 'package:icr_mobile/features/mentorship_my/sessions/sides.dart';

import '../helpers/fonts.dart';
import '../helpers/mentor_side_world.dart';

/// My Mentor Engagements on the design's phone (411 × 914 dp), clock (Mon 7 Dec 2026, 10:30) and cast, one golden per
/// tab (the approved design, 02 to 06): Requests opening with three things waiting, Mentees, Upcoming with the title
/// bar's ⋯ open (Certificates 2), Past on By Month (December 2026) with the closed sales, and Goals. Each is exported
/// at 2x to build/screens/ to look at, and pinned.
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

  Future<void> shoot(WidgetTester tester, String name) async {
    final shot = find.byKey(engagementsFrame);
    await export(tester, shot, name);
    await expectLater(shot, matchesGoldenFile('goldens/$name.png'));
  }

  _golden('Requests, opening with three things waiting (mentor_engagements_requests.png)', (tester) async {
    await pumpEngagements(tester, height: 914);
    expect(find.byType(MentorEngagementsScreen), findsOneWidget);
    await shoot(tester, 'mentor_engagements_requests');
  });

  _golden('Mentees (mentor_engagements_mentees.png)', (tester) async {
    await pumpEngagements(tester, tab: MentorTab.mentees, height: 914);
    await shoot(tester, 'mentor_engagements_mentees');
  });

  _golden('Upcoming with the title bar\'s ⋯ open (mentor_engagements_upcoming.png)', (tester) async {
    await pumpEngagements(tester, tab: MentorTab.upcoming, height: 914);
    await tester.tap(find.byKey(const ValueKey('side-more')));
    await tester.pumpAndSettle();
    await shoot(tester, 'mentor_engagements_upcoming');
  });

  _golden('Past on By Month, December 2026 (mentor_engagements_past.png)', (tester) async {
    await pumpEngagements(tester, tab: MentorTab.past, height: 914);
    await tester.tap(find.text('By Month'));
    await settle(tester);
    await shoot(tester, 'mentor_engagements_past');
  });

  _golden('Goals (mentor_engagements_goals.png)', (tester) async {
    await pumpEngagements(tester, tab: MentorTab.goals, height: 914);
    await shoot(tester, 'mentor_engagements_goals');
  });
}

/// A golden with real shadows (flutter_test draws a hard black edge in their place unless told otherwise; the ⋯ menu
/// has one), the flag put back before the test ends, as the framework checks.
void _golden(String description, Future<void> Function(WidgetTester tester) body) {
  testWidgets(description, (tester) async {
    debugDisableShadows = false;
    try {
      await body(tester);
    } finally {
      debugDisableShadows = true;
    }
  });
}
