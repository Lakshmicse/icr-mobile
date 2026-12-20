@Tags(['golden'])
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/features/mentorship_my/hub/settings_tab.dart';

import '../helpers/fonts.dart';
import '../helpers/mentor_settings_world.dart';
import '../helpers/mentoring_cast.dart';

/// My Mentoring's Settings tab on the design's phone (411 × 914 dp) and clock, Aarav Khanna listed with two mentees:
/// the top (the journey strip and How You Mentor), the tab opened on `?section=availability` (the week, the group
/// defaults and Save Settings), and the foot (My Listing, Profile Strength, Listing and Conduct, How Mentees Find
/// You). Each is exported at 2x to build/screens/ to look at, and pinned.
void main() {
  setUpAll(loadAppFonts);
  useDesignClock();

  Future<void> shoot(WidgetTester tester, String name) async {
    final shot = find.byType(MentorSettingsTab);
    final boundary = tester.renderObject<RenderObject>(shot);
    var node = boundary;
    while (node is! RenderRepaintBoundary) {
      node = node.parent!;
    }
    final repaint = node;
    await tester.runAsync(() async {
      final image = await repaint.toImage(pixelRatio: 2);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      Directory('build/screens').createSync(recursive: true);
      File('build/screens/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
    });
    await expectLater(shot, matchesGoldenFile('goldens/$name.png'));
  }

  testWidgets('the top: the journey strip and How You Mentor (mentor_settings_top.png)', (tester) async {
    await pumpSettings(tester, SettingsWorld(), height: 914);
    await shoot(tester, 'mentor_settings_top');
  });

  testWidgets('opened on section=availability (mentor_settings_availability.png)', (tester) async {
    await pumpSettings(tester, SettingsWorld(), height: 914, focusSection: 'availability');
    await shoot(tester, 'mentor_settings_availability');
  });

  testWidgets('the foot: the four cards (mentor_settings_cards.png)', (tester) async {
    await pumpSettings(tester, SettingsWorld(), height: 914);
    await tester.drag(find.byType(ListView), const Offset(0, -6000));
    await settle(tester);
    await shoot(tester, 'mentor_settings_cards');
  });
}
