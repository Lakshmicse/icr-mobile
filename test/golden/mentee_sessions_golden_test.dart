@Tags(['golden'])
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/api/api_client.dart';
import 'package:icr_mobile/core/theme/app_theme.dart';
import 'package:icr_mobile/features/mentorship_my/hub/my_mentoring_page.dart' show MyMentoringPage;
import 'package:icr_mobile/features/mentorship_my/mentee_side/mentee_sessions_screen.dart';
import 'package:icr_mobile/features/mentorship_my/sessions/sides.dart';
import 'package:provider/provider.dart';

import '../helpers/fonts.dart';
import '../helpers/mentee_side_world.dart';

/// My Mentoring on its Mentoring Sessions tab (owner, 10 Dec 2026: the side is a tab of the one page), on the design's
/// phone (411 × 914 dp), its clock (Mon 7 Dec 2026, 10:30) and its cast, signed in as Pooja: the page's header card and
/// row of tabs, then each of the side's five tabs as the approved PNGs 07–11 draw it, Upcoming with the page's ⋯ open
/// (Certificates; Saved Mentors is a tab of the row). Drawn as the page, as the Mentor Engagements goldens are.
/// Exported at 2x to build/screens/ to look at, and pinned as goldens.
void main() {
  setUpAll(loadAppFonts);
  useDesignClock();

  const frame = ValueKey('mentee-sessions-frame');

  Future<void> export(WidgetTester tester, String name) async {
    final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(frame));
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 2);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      Directory('build/screens').createSync(recursive: true);
      File('build/screens/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
    });
  }

  Future<void> pump(WidgetTester tester, MenteeTab tab) async {
    tester.view.physicalSize = const Size(822, 1828);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final api = MenteeSideWorld().api();
    await tester.pumpWidget(
      RepaintBoundary(
        key: frame,
        child: Provider<ApiClient>.value(
          value: api.client(),
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: buildAppTheme(),
            home: menteeSessionsPage(api, LinkRecorder(), tab: tab),
          ),
        ),
      ),
    );
    await settle(tester);
    await settle(tester);
    await settle(tester);
    expect(find.byType(MyMentoringPage), findsOneWidget);
    expect(find.byType(MenteeSessionsScreen), findsOneWidget);
  }

  Future<void> shoot(WidgetTester tester, String name) async {
    await export(tester, name);
    await expectLater(find.byKey(frame), matchesGoldenFile('goldens/$name.png'));
  }

  /// A golden with real shadows (the title bar's, the ⋯ menu's), which flutter_test draws hard-edged unless told
  /// otherwise; the flag is put back before the test ends, as the framework checks.
  void golden(String description, Future<void> Function(WidgetTester tester) body) {
    testWidgets(description, (tester) async {
      debugDisableShadows = false;
      try {
        await body(tester);
      } finally {
        debugDisableShadows = true;
      }
    });
  }

  golden('Mentors: Action Needed, then My Mentors (mentee_sessions_mentors.png)', (tester) async {
    await pump(tester, MenteeTab.mentors);
    await shoot(tester, 'mentee_sessions_mentors');
  });

  golden('Upcoming with the page\'s ⋯ open (mentee_sessions_upcoming_menu.png)', (tester) async {
    await pump(tester, MenteeTab.upcoming);
    await tester.tap(find.byKey(const ValueKey('side-more')));
    await tester.pumpAndSettle();
    // The page's ⋯ holds Certificates; Saved Mentors is a tab of the page's row.
    expect(find.byKey(const ValueKey('side-more-certificates')), findsOneWidget);
    expect(find.byKey(const ValueKey('side-more-saved')), findsNothing);
    await shoot(tester, 'mentee_sessions_upcoming_menu');
  });

  golden('Past by month, December 2026, then Past Purchases (mentee_sessions_past.png)', (tester) async {
    await pump(tester, MenteeTab.past);
    await tester.tap(find.text('By Month'));
    await settle(tester);
    await settle(tester);
    await shoot(tester, 'mentee_sessions_past');
  });

  golden('Requests: My Session Requests, then My Requests to Mentors (mentee_sessions_requests.png)', (tester) async {
    await pump(tester, MenteeTab.requests);
    await shoot(tester, 'mentee_sessions_requests');
  });

  golden('Goals: the goals, the intent and the matching profile (mentee_sessions_goals.png)', (tester) async {
    await pump(tester, MenteeTab.goals);
    await shoot(tester, 'mentee_sessions_goals');
  });
}
