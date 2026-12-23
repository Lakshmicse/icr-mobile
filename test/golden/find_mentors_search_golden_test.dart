@Tags(['golden'])
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/theme/app_theme.dart';
import 'package:icr_mobile/features/become_mentor/become_mentor_repository.dart';
import 'package:icr_mobile/features/become_mentor/become_mentor_screen.dart';
import 'package:icr_mobile/features/mentorship/mentorship_controller.dart';
import 'package:icr_mobile/features/mentorship_my/mentoring_clock.dart';
import 'package:icr_mobile/features/shell/nav_web_icons.dart';

import '../become_mentor_fakes.dart';
import '../helpers/find_mentors_world.dart';
import '../helpers/fonts.dart';
import '../mentoring_fakes.dart';

/// Find Mentors' suggestions, City sheet and Filtered By row, and the end of My Mentor Profile, on the design's
/// 411 × 914 dp phone (designs 12, 13, 14 and 15 of the mentoring design, 7 Dec 2026), exported at 2x to
/// build/screens/. The mentors are the local test personas with invented facility-management employers; the keyboard
/// is not drawn. Refresh with `flutter test --update-goldens --tags golden test/golden/find_mentors_search_golden_test.dart`.
void main() {
  setUpAll(() async {
    await loadAppFonts();
    // The bar's icons are parsed off the main isolate, which the fake clock never waits for.
    await NavWebIcon.precache();
  });

  _golden('suggestions while typing "ener": a domain, a company, then three mentors (design 12)', (tester) async {
    await pumpFindMentors(tester, CastDirectory(), FindCalls());
    await tester.enterText(mentorSearchBox, 'ener');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    await tester.pumpAndSettle();
    await _export(tester, 'find_mentors_suggestions');
    await expectLater(find.byKey(findMentorsFrame), matchesGoldenFile('goldens/find_mentors_suggestions.png'));
  });

  _golden('the City sheet over the directory, typing "Pu" (design 13)', (tester) async {
    await pumpFindMentors(tester, CastDirectory(), FindCalls(), shell: true);
    await tester.tap(find.byKey(const ValueKey('city-chip')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('city-field')), 'Pu');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    await _export(tester, 'find_mentors_city');
    await expectLater(find.byKey(findMentorsFrame), matchesGoldenFile('goldens/find_mentors_city.png'));
  });

  _golden('"chiller", Energy Management, Pune and 10+ years in Filtered By, three mentors (design 14)', (tester) async {
    final repo = CastDirectory();
    final controller = FindMentorsController(
      repo,
      search: 'chiller',
      category: 'Energy Management',
      city: 'Pune',
      minExperience: 10,
    );
    await tester.runAsync(controller.start);
    await pumpFindMentors(tester, repo, FindCalls(), controller: controller, shell: true);
    await _export(tester, 'find_mentors_filtered');
    await expectLater(find.byKey(findMentorsFrame), matchesGoldenFile('goldens/find_mentors_filtered.png'));
    controller.dispose();
  });

  _golden('the end of My Mentor Profile: a complete draft, the declaration selected (design 15)', (tester) async {
    mentoringNow = () => DateTime(2026, 12, 7, 10, 30);
    addTearDown(() => mentoringNow = DateTime.now);
    designPhone(tester);
    // The hero (since 11 Dec 2026, P01) draws the photo through the image cache, which asks two plugins when the export
    // lets real time run; the photo counts towards "My Profile", so it stays and the plugins are answered instead.
    _mockImageCache();
    final world = completeWorld()
      ..documents = [
        {
          'id': 'doc-1',
          'kind': 'CERTIFICATION',
          'label': 'Site Audit Lead Certificate',
          'fileUrl': '/uploads/site-audit-lead.pdf',
          'fileName': 'site-audit-lead.pdf',
          'fileSize': 245760,
          'status': 'PENDING',
          'reviewNote': null,
          'reviewedAt': null,
          'createdAt': iso(DateTime(2026, 12, 2, 9)),
        },
      ];
    world.profile!['availabilityBlocks'] = [
      {'weekday': 2, 'startMin': 18 * 60, 'endMin': 20 * 60},
      {'weekday': 4, 'startMin': 18 * 60, 'endMin': 20 * 60},
    ];
    final api = world.api(
      extra: {
        'GET /mentorship/code-of-conduct': (_) => {...MentorWorld.conduct, 'version': '2026.2'},
      },
    );
    await tester.pumpWidget(
      RepaintBoundary(
        key: findMentorsFrame,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildAppTheme(),
          home: BecomeMentorScreen(
            repository: BecomeMentorRepository(api: api.client()),
            links: LinkRecorder().links,
            pickPhoto: () async => null,
            pickDocument: () async => null,
          ),
        ),
      ),
    );
    await settle(tester);
    await settle(tester);

    // Scrolled to its end, as the design draws it (the list builds what is in view, so the end comes first).
    Future<void> toTheEnd() async {
      final list = tester.state<ScrollableState>(find.byType(Scrollable).first).position;
      for (var i = 0; i < 6; i++) {
        list.jumpTo(list.maxScrollExtent);
        await tester.pump();
      }
      await tester.pumpAndSettle();
    }

    await toTheEnd();
    await tester.tap(find.byKey(const ValueKey('conduct-check')));
    await settle(tester);
    await toTheEnd();
    expect(find.text('List My Profile'), findsOneWidget);
    expect(find.text('2 of 3'), findsOneWidget, reason: 'the declaration is selected');
    await _export(tester, 'become_mentor_list');
    await expectLater(find.byKey(findMentorsFrame), matchesGoldenFile('goldens/become_mentor_list.png'));
    // The image cache sets a 10-second clean-up timer; let it run before the test ends.
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 11));
  });
}

/// A golden with real shadows (flutter_test draws them hard-edged unless told otherwise) and a caret that does not
/// blink, the flags put back before the test ends, as the framework checks.
void _golden(String description, Future<void> Function(WidgetTester tester) body) {
  testWidgets(description, (tester) async {
    debugDisableShadows = false;
    EditableText.debugDeterministicCursor = true;
    try {
      await body(tester);
    } finally {
      debugDisableShadows = true;
      EditableText.debugDeterministicCursor = false;
    }
  });
}

/// `cached_network_image` wants the phone's file system and a SQLite index: the two plugin channels answer just enough
/// for it to run (as `test/profile_photo_test.dart` does). The picture cannot be fetched in a widget test, so the
/// photo falls back to initials.
void _mockImageCache() {
  final root = Directory.systemTemp.createTempSync('icr-golden-photo');
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const paths = MethodChannel('plugins.flutter.io/path_provider');
  const sqflite = MethodChannel('com.tekartik.sqflite');
  messenger.setMockMethodCallHandler(paths, (call) async => root.path);
  messenger.setMockMethodCallHandler(sqflite, (call) async {
    switch (call.method) {
      case 'getDatabasesPath':
        return root.path;
      case 'openDatabase':
        return 1;
      case 'query':
        return <String, Object?>{'columns': <String>[], 'rows': <Object?>[]};
      case 'insert':
      case 'update':
      case 'batch':
        return 1;
      default:
        return null;
    }
  });
  addTearDown(() {
    messenger.setMockMethodCallHandler(paths, null);
    messenger.setMockMethodCallHandler(sqflite, null);
  });
}

/// The frame as a PNG in build/screens/, to set beside the design.
Future<void> _export(WidgetTester tester, String name) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(findMentorsFrame));
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 2);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    Directory('build/screens').createSync(recursive: true);
    File('build/screens/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
  });
}
