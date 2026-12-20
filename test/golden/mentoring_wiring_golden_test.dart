@Tags(['golden'])
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/api/api_client.dart';
import 'package:icr_mobile/core/auth/auth_controller.dart';
import 'package:icr_mobile/core/auth/session_user.dart';
import 'package:icr_mobile/core/theme/app_theme.dart';
import 'package:icr_mobile/features/account/widgets/account_kit.dart' show CoverBand;
import 'package:icr_mobile/features/mentor_desk/mentor_desk_repository.dart';
import 'package:icr_mobile/features/mentorship_my/hub/my_mentoring_page.dart';
import 'package:icr_mobile/features/profile/profile_drawer.dart';
import 'package:icr_mobile/features/profile/profile_drawer_data.dart';
import 'package:icr_mobile/features/workspaces/role_workspaces.dart';
import 'package:provider/provider.dart';

import '../helpers/fonts.dart';
import '../helpers/mentor_side_world.dart';
import '../live/live.dart' show MemoryTokens;
import '../mentoring_fakes.dart' show summaryJson;

/// The wiring's two screens on the design's clock and cast (`docs/mentoring/MENTORING_SIDES.md` §7.3): the profile
/// menu with the Mentorship row open (PNG 01: Aarav Khanna, a listed mentor who is mentored too, "3" beside My Mentor
/// Engagements) at the menu's 307 × 874, and My Mentoring on Overview for that mentor (PNG 17; the website's
/// MentoringOverview since 10 Dec 2026, the Mentor Dashboard's Overview before) at 411 × 914. Each is exported at 2x to
/// build/screens/ to look at beside the design, and pinned. Only ICR's local test personas.
void main() {
  setUpAll(loadAppFonts);
  useDesignClock();
  setUp(() => CoverBand.loadArt = false);
  tearDown(() => CoverBand.loadArt = true);

  /// Writes [boundary] (a repaint boundary) at 2x to build/screens/.
  Future<void> export(WidgetTester tester, Finder boundary, String name) async {
    final render = tester.renderObject<RenderRepaintBoundary>(boundary);
    await tester.runAsync(() async {
      final image = await render.toImage(pixelRatio: 2);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      Directory('build/screens').createSync(recursive: true);
      File('build/screens/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
    });
  }

  // Aarav, listed and mentoring, acting for Greenleaf Facility Services.
  const aarav = SessionUser(
    id: 'u-aarav',
    email: 'aarav@icr.test',
    firstName: 'Aarav',
    lastName: 'Khanna',
    role: 'PROFESSIONAL',
    companyId: 'c-greenleaf',
    mentorStatus: 'APPROVED',
    mentorsSomeone: true,
  );

  testWidgets('profile menu, the Mentorship row open (profile_menu_mentorship.png, PNG 01)', (tester) async {
    tester.view.physicalSize = const Size(614, 1748);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    // He is mentored too (by Bhavna), so My Mentoring Sessions stays; three things wait on him.
    final world = MentorWorld();
    final api = FakeApi({
      ...world.routes,
      'GET /mentorship/summary': (_) =>
          summaryJson(asMentor: 4, asMentee: 1, outgoing: 0, isMentor: true, mentorStatus: 'APPROVED'),
    });
    final tokens = MemoryTokens();
    final auth = AuthController(
      api: ApiClient(tokens: tokens),
      tokens: tokens,
    );
    final menu = ProfileDrawerController.live(
      api: api.client(),
      userId: aarav.id,
      seed: const ProfileDrawerData(
        name: 'Aarav Khanna',
        headline: 'Head of Facilities & Sustainability at Greenleaf Facility Services',
        location: 'Pune, Maharashtra',
        connections: 312,
        profileViews: 148,
        postImpressions: 2310,
        openJobs: 486,
        liveRfqs: 8,
        cover: 'brand',
      ),
      actsAsMentor: () => true,
    );
    addTearDown(menu.dispose);
    await tester.runAsync(menu.refresh);
    expect(menu.data.mentorAsks, 3);

    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildAppTheme(),
        home: MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: auth),
            ChangeNotifierProvider<ProfileDrawerController>.value(value: menu),
          ],
          child: Scaffold(
            backgroundColor: Colors.white,
            body: ProfileDrawer(
              workspaces: workspacesFor(aarav, opens: (_) => true),
              account: accountMenuFor(aarav),
              mentorStatus: aarav.mentorStatus,
              onOpenSection: (_, _) {},
            ),
          ),
        ),
      ),
    );
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey('workspace-mentorship')));
    await settle(tester);
    expect(find.text('My Mentoring'), findsOneWidget);
    expect(find.text('Mentor Dashboard'), findsNothing);
    expect(find.text('My Mentor Engagements'), findsOneWidget);
    expect(find.text('My Mentoring Sessions'), findsOneWidget);

    await export(
      tester,
      find.ancestor(of: find.byType(ProfileDrawer), matching: find.byType(RepaintBoundary)).first,
      'profile_menu_mentorship',
    );
    await expectLater(find.byType(ProfileDrawer), matchesGoldenFile('goldens/profile_menu_mentorship.png'));
  });

  testWidgets('My Mentoring on Overview, a mentor (my_mentoring_overview.png, PNG 17)', (tester) async {
    designPhone(tester);
    final world = MentorWorld();
    final api = FakeApi({
      ...world.routes,
      // SCR §17's sample: one request answered and accepted this month, the profile 85% complete, three events.
      'GET /mentorship/mentors/me/dashboard': (_) => {
        'hasProfile': true,
        'profile': {
          'id': Cast.aarav.mentorProfileId,
          'status': 'APPROVED',
          'headline': Cast.aarav.headline,
          'discoverable': true,
          'rating': 4.9,
          'ratingCount': 23,
          'menteesHelped': 14,
        },
        'completeness': {
          'score': 85,
          'missing': const ['Add your education', 'List your certifications'],
        },
        'requests': {'pending': 1, 'answeredThisMonth': 1, 'acceptedThisMonth': 1, 'acceptRateThisMonth': 100},
        'mentees': {'active': 3, 'completed': 3},
        'isListed': true,
        'recentActivity': [
          _activity(
            'a-1',
            'ACCEPTED',
            'Programme accepted for Rahul Recruiter: Facility Manager Fast Track.',
            designDay(4, 11, 20),
          ),
          _activity('a-2', 'SESSION_COMPLETED', 'Session held with Bina BranchAdmin.', designDay(3, 19)),
          _activity(
            'a-3',
            'GOAL_ACHIEVED',
            'Rahul Recruiter achieved "Draft a business case for occupancy sensors".',
            DateTime(2026, 11, 20, 10),
          ),
        ],
      },
      'GET /mentorship/mentors/me/readiness': (_) => {
        'profileComplete': true,
        'conductAccepted': true,
        'trainingComplete': true,
        'canSubmit': true,
        'blockers': const <Object>[],
        'approvalExpiresAt': iso(DateTime(2028, 3, 12, 10)),
        'renewalDue': false,
      },
    });
    final rec = LinkRecorder();
    await tester.pumpWidget(
      Provider<ApiClient>.value(
        value: api.client(),
        child: RepaintBoundary(
          key: const ValueKey('dashboard-frame'),
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: buildAppTheme(),
            home: MyMentoringPage(
              repository: MentorDeskRepository(api: api.client()),
              links: rec.links,
              now: () => designNow,
              user: aaravSession(world),
            ),
          ),
        ),
      ),
    );
    await settle(tester);
    await settle(tester);
    // The top of the website's Overview (MentoringOverviewTab): the figures, then Needs You.
    expect(find.text('My Mentoring'), findsOneWidget);
    expect(find.text('Mentorship Overview'), findsOneWidget);
    expect(find.text('Needs You'), findsOneWidget);
    expect(find.text('Move Requested'), findsOneWidget);

    const frame = ValueKey('dashboard-frame');
    await export(tester, find.byKey(frame), 'my_mentoring_overview');
    await expectLater(find.byKey(frame), matchesGoldenFile('goldens/my_mentoring_overview.png'));
  });
}

/// One row of the dashboard's `recentActivity` (`MentorshipTimelineEventDto`).
Map<String, Object?> _activity(String id, String type, String note, DateTime at) => {
  'id': id,
  'type': type,
  'note': note,
  'visibility': 'BOTH',
  'actor': castPerson(Cast.aarav),
  'metadata': null,
  'createdAt': iso(at),
};
