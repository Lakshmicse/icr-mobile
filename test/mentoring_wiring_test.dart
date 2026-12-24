import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/app_notifications.dart';
import 'package:icr_mobile/app_screens.dart' show appMentorshipLinks, inAppSiteRoute;
import 'package:icr_mobile/app_search.dart' show appSearchEnvironment;
import 'package:icr_mobile/app_workspaces.dart' show workspacePage;
import 'package:icr_mobile/core/api/api_client.dart';
import 'package:icr_mobile/core/auth/auth_controller.dart';
import 'package:icr_mobile/core/auth/session_user.dart';
import 'package:icr_mobile/core/theme/app_theme.dart';
import 'package:icr_mobile/core/util/links.dart' show SiteRoutes, openSitePage;
import 'package:icr_mobile/core/util/screen_trail.dart' show sitePlaceOf;
import 'package:icr_mobile/features/assistant/assistant_models.dart';
import 'package:icr_mobile/features/assistant/open_assistant.dart' show assistantContextFor;
import 'package:icr_mobile/features/become_mentor/become_mentor_screen.dart' show BecomeMentorScreen;
import 'package:icr_mobile/features/become_mentor/pitch/become_mentor_pitch_screen.dart' show BecomeMentorPitchScreen;
import 'package:icr_mobile/features/feed/demo_feed_repository.dart';
import 'package:icr_mobile/features/mentor_desk/desk_people_tabs.dart' show DeskEarningsTab;
import 'package:icr_mobile/features/mentor_desk/mentor_desk_repository.dart';
import 'package:icr_mobile/features/mentor_desk/offerings/offerings_panel.dart' show OfferingsPanel;
import 'package:icr_mobile/features/mentor_profile/mentor_profile_navigation.dart' show MentorProfileNavigation;
import 'package:icr_mobile/features/mentorship/demo_mentorship_repository.dart';
import 'package:icr_mobile/features/mentorship/find_mentors_screen.dart';
import 'package:icr_mobile/features/mentorship/mentorship_controller.dart';
import 'package:icr_mobile/features/mentorship_my/cohorts/cohort_composer.dart' show CohortComposerScreen;
import 'package:icr_mobile/features/mentorship_my/cohorts/cohort_manage.dart' show CohortManageScreen;
import 'package:icr_mobile/features/mentorship_my/hub/hub_cohorts.dart' show CohortsBody;
import 'package:icr_mobile/features/mentorship_my/hub/hub_model.dart';
import 'package:icr_mobile/features/mentorship_my/hub/my_mentoring_page.dart';
import 'package:icr_mobile/features/mentorship_my/hub/settings_tab.dart' show MentorSettingsTab;
import 'package:icr_mobile/features/mentorship_my/mentee_side/mentee_sessions_screen.dart';
import 'package:icr_mobile/features/mentorship_my/mentor_side/mentor_asks.dart' show countMentorAsks;
import 'package:icr_mobile/features/mentorship_my/mentor_side/mentor_engagements_screen.dart';
import 'package:icr_mobile/features/mentorship_my/mentoring_links.dart' show MentorshipLinks;
import 'package:icr_mobile/features/mentorship_my/mentoring_models.dart' show MentoringSummary;
import 'package:icr_mobile/features/mentorship_my/my_mentoring_tabs.dart' show ReportsTab, SavedTab;
import 'package:icr_mobile/features/mentorship_my/sessions/mentoring_calendar.dart';
import 'package:icr_mobile/features/mentorship_my/sessions/sides.dart';
import 'package:icr_mobile/features/mentorship_my/widgets/kit.dart' show MentoringCard, MentoringColors;
import 'package:icr_mobile/features/notifications/notification_router.dart';
import 'package:icr_mobile/features/notifications/notification_target.dart';
import 'package:icr_mobile/features/profile/profile_drawer.dart';
import 'package:icr_mobile/features/profile/profile_drawer_data.dart';
import 'package:icr_mobile/features/search/feature_catalogue.dart';
import 'package:icr_mobile/features/workspaces/role_workspaces.dart';
import 'package:icr_mobile/features/workspaces/workspace_screen.dart';
import 'package:icr_mobile/features/workspaces/workspaces.dart';
import 'package:provider/provider.dart';

import 'helpers/mentee_side_world.dart' show boughtJson;
import 'helpers/mentor_settings_world.dart' show SettingsWorld;
import 'helpers/mentor_side_world.dart';
import 'helpers/my_mentoring_hub.dart';
import 'live/live.dart' show MemoryTokens;
import 'mentoring_fakes.dart' show concernJson, summaryJson;

/// The wiring of mentoring (`docs/mentoring/MENTORING_SIDES.md` §6 and §10): since 10 Dec 2026 every way in opens My
/// Mentoring, the one page, on a tab. The profile menu's Mentorship row (My Mentoring first, then the two sides' tabs
/// per member, the count beside My Mentor Engagements, My Mentoring Sessions left out for a member who only mentors,
/// each a page of its own, never the workspace's tabs), every website path of §6.3 and notification of §6.4 opening the
/// right tab, sub-tab and record, the Overview's two ways into Mentor Engagements, the app search's three entries and
/// Saathi's two chips. Aarav Khanna's world (`helpers/mentor_side_world.dart`) answers the reads, on the design's
/// clock. Only ICR's local test personas.
void main() {
  useDesignClock();
  tearDown(() => SiteRoutes.resolver = null);

  const host = ValueKey('host');
  final viewer = DemoFeedRepository.me;

  SessionUser member({
    String role = 'PROFESSIONAL',
    String? companyId,
    String? mentorStatus,
    bool mentorsSomeone = false,
  }) => SessionUser(
    id: Cast.aarav.id,
    email: 'aarav@icr.test',
    firstName: Cast.aarav.firstName,
    lastName: Cast.aarav.lastName,
    role: role,
    companyId: companyId,
    mentorStatus: mentorStatus,
    mentorsSomeone: mentorsSomeone,
  );

  Map<String, dynamic> userJson(SessionUser u) => {
    'id': u.id,
    'email': u.email,
    'firstName': u.firstName,
    'lastName': u.lastName,
    'role': u.role,
    'companyId': u.companyId,
    'mentorStatus': u.mentorStatus,
    'mentorsSomeone': u.mentorsSomeone,
  };

  // Aarav: listed, mentoring four people, acting for Greenleaf Facility Services.
  final aarav = member(companyId: 'c-greenleaf', mentorStatus: 'APPROVED', mentorsSomeone: true);

  /// The reads that say whether a mentor is a mentee too: Aarav mentored by nobody, asking nobody, buying nothing.
  Map<String, Reply> onlyMentors(MentorWorld world) => {
    'GET /mentorship/summary': (_) =>
        summaryJson(asMentor: 4, asMentee: 0, outgoing: 0, isMentor: true, mentorStatus: 'APPROVED'),
    // What he sold (the seller's side) is the world's; what he bought is nothing.
    'GET /mentor-services/purchases/mine': (o) => o.queryParameters['side'] == 'BUYER'
        ? pageOf(const [], limit: 1, total: 0)
        : world.routes['GET /mentor-services/purchases/mine']!(o),
    'GET /mentor-plans/subscriptions/mine': (_) => const <Object>[],
    'GET /mentorship/programmes/mine': (_) => const <Object>[],
    'GET /mentorship/group-sessions/mine/upcoming': (_) => const <Object>[],
  };

  /// A page to open things from, laid out as the app is (`lib/app.dart`): the API (Aarav's world and [extra]) and the
  /// signed-in [user] above the app's one navigator, and the signed-in providers (the app's mentoring links, the
  /// Mentorship tab's controller that Find Mentors reads) inside its home, below the navigator. A page pushed on the
  /// navigator therefore sits above them, as every page the app pushes does (SH-1, LB-1).
  Future<BuildContext> pumpHost(WidgetTester tester, {Map<String, Reply> extra = const {}, SessionUser? user}) async {
    designPhone(tester);
    final api = FakeApi({...MentorWorld().routes, ...extra});
    final auth = AuthController(api: api.client(), tokens: MemoryTokens());
    if (user != null) {
      await tester.runAsync(() => auth.adoptSession(accessToken: 'a', refreshToken: 'r', user: userJson(user)));
    }
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<ApiClient>.value(value: api.client()),
          ChangeNotifierProvider<AuthController>.value(value: auth),
        ],
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildAppTheme(),
          home: MultiProvider(
            providers: [
              Provider<MentorshipLinks>.value(value: appMentorshipLinks),
              ChangeNotifierProvider<MentorshipController>(
                create: (_) => MentorshipController(DemoMentorshipRepository()),
              ),
            ],
            child: const Scaffold(body: SizedBox(key: host)),
          ),
        ),
      ),
    );
    return tester.element(find.byKey(host));
  }

  /// Lets what was opened read and draw, then takes it all down, so nothing is left running.
  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await settle(tester);
  }

  // --- where My Mentoring opened ---------------------------------------------------------------------------------

  /// My Mentoring, opened on [place] (one page, on top): the page was told it, and its open tab is the place's.
  void Function(WidgetTester) hub(HubPlace place) => (tester) {
    expect(find.byType(MyMentoringPage), findsOneWidget, reason: 'one My Mentoring');
    expect(tester.widget<MyMentoringPage>(find.byType(MyMentoringPage)).place, place, reason: 'where it opened');
    expect(openHubTabOf(tester), place.opens, reason: 'the open tab');
  };

  /// Mentor Engagements, the open tab, on [tab] or for [focus] (its sub-tab row and rows as the 7 Dec screen's).
  void engagementsOpen(WidgetTester tester, {MentorTab? tab, String? focus}) {
    expect(openHubTabOf(tester), HubTab.work);
    final s = tester.widget<MentorEngagementsScreen>(find.byType(MentorEngagementsScreen));
    expect(
      (s.embedded, s.initialTab, s.focusId),
      (true, tab, focus),
      reason: 'Mentor Engagements (embedded, tab, focus)',
    );
    expect(find.byType(MenteeSessionsScreen), findsNothing);
  }

  void Function(WidgetTester) engagements({MentorTab? tab, String? focus}) => (tester) {
    hub(HubPlace(tab: HubTab.work, mentorSub: tab, focusId: focus))(tester);
    engagementsOpen(tester, tab: tab, focus: focus);
  };

  void Function(WidgetTester) sessions({MenteeTab? tab, String? purchase}) => (tester) {
    hub(HubPlace(tab: HubTab.purchases, menteeSub: tab, purchaseId: purchase))(tester);
    final s = tester.widget<MenteeSessionsScreen>(find.byType(MenteeSessionsScreen));
    expect(
      (s.embedded, s.initialTab, s.focusPurchaseId),
      (true, tab, purchase),
      reason: 'Mentoring Sessions (embedded, tab, purchase)',
    );
    expect(find.byType(MentorEngagementsScreen), findsNothing);
  };

  /// The Calendar tab, both sides at once (All) or on the chip a link names.
  void Function(WidgetTester) calendar({MentoringSide? side}) => (tester) {
    hub(HubPlace(tab: HubTab.calendar, calendarSide: side))(tester);
    final s = tester.widget<MentoringCalendarScreen>(find.byType(MentoringCalendarScreen));
    expect((s.embedded, s.side), (true, side), reason: 'the calendar (embedded, side)');
  };

  /// Overview: the tab a link with no tab, or one no tab has, opens.
  void Function(WidgetTester) overview() => hub(const HubPlace());

  /// Offerings, on the section a link names (`plans`, `mentoring`, `groups`).
  void Function(WidgetTester) offerings({String? section}) => (tester) {
    hub(HubPlace(tab: HubTab.services, section: section))(tester);
    expect(tester.widget<OfferingsPanel>(find.byType(OfferingsPanel)).section, section, reason: 'the section');
  };

  void Function(WidgetTester) cohorts() => (tester) {
    hub(const HubPlace(tab: HubTab.cohorts))(tester);
    expect(find.byType(CohortsBody), findsOneWidget);
  };

  void Function(WidgetTester) earnings() => (tester) {
    hub(const HubPlace(tab: HubTab.sales))(tester);
    expect(find.byType(DeskEarningsTab), findsOneWidget);
  };

  /// Settings (the website's MentorSettings), told the section a link names (`availability` scrolls to the week).
  void Function(WidgetTester) settings({String? section}) => (tester) {
    hub(HubPlace(tab: HubTab.settings, section: section))(tester);
    expect(tester.widget<MentorSettingsTab>(find.byType(MentorSettingsTab)).focusSection, section, reason: 'section');
  };

  void Function(WidgetTester) saved() => (tester) {
    hub(const HubPlace(tab: HubTab.saved))(tester);
    expect(find.byType(SavedTab), findsOneWidget);
  };

  void Function(WidgetTester) reports({String? concern}) => (tester) {
    hub(HubPlace(tab: HubTab.reports, concernId: concern))(tester);
    expect(tester.widget<ReportsTab>(find.byType(ReportsTab)).focusId, concern);
  };

  /// The certificates page (no tab on the website; the page's ⋯ holds it), opened on its own: its title bar names it.
  void certificates(WidgetTester tester) {
    expect(
      find.widgetWithText(AppBar, 'Certificates').evaluate().isNotEmpty ||
          find.text('Certificates').evaluate().isNotEmpty,
      isTrue,
    );
    expect(find.byType(MyMentoringPage), findsNothing);
  }

  void Function(WidgetTester) findMentors({String? category, String search = '', String? city}) => (tester) {
    final s = tester.widget<FindMentorsScreen>(find.byType(FindMentorsScreen));
    expect((s.category, s.search, s.city), (category, search, city), reason: 'Find Mentors (category, search, city)');
  };

  // --- the profile menu (§6.1) ------------------------------------------------------------------------------------

  group('the profile menu\'s Mentorship row', () {
    List<(String, String)> pagesOf(SessionUser u) => [
      for (final item in workspacesFor(
        u,
        opens: (_) => true,
      ).firstWhere((w) => w.key == 'mentorship').sections.single.items)
        (item.label, item.path),
    ];

    test('lists each member\'s pages, My Mentoring first (owner, 10 Dec 2026)', () {
      const hub = ('My Mentoring', '/mentorship/my');
      const engagements = ('My Mentor Engagements', '/mentorship/my?tab=work');
      const mySessions = ('My Mentoring Sessions', '/mentorship/my?tab=purchases');
      const profile = ('My Mentor Profile', '/mentorship/become-a-mentor');
      // The form, as the website's console row and every "Become a mentor" button (`useBecomeMentorHref`).
      const become = ('Become a Mentor', '/mentorship/become-a-mentor');

      // A listed mentor who is also mentored (the menu drops My Mentoring Sessions only once it knows otherwise).
      expect(pagesOf(aarav), [hub, engagements, mySessions]);
      // Paused, with mentees.
      expect(pagesOf(member(mentorStatus: 'PAUSED', mentorsSomeone: true)), [hub, engagements, mySessions]);
      // A listed mentor with nobody yet: the engagements, as any mentor.
      expect(pagesOf(member(mentorStatus: 'APPROVED')), [hub, engagements, mySessions]);
      // An applicant (held) who still has mentees: the engagements, and the application.
      expect(pagesOf(member(mentorStatus: 'PENDING', mentorsSomeone: true)), [hub, engagements, mySessions, profile]);
      // A draft with nobody mentored.
      expect(pagesOf(member(mentorStatus: 'DRAFT')), [hub, mySessions, profile]);
      // A mentee or a buyer, acting as themselves and allowed to apply (owner, 24 Dec 2026: Become a Mentor left the
      // removed "Explore more on ICR" block for this row).
      expect(pagesOf(member()), [hub, mySessions, become]);
      // The same, acting for a company.
      expect(pagesOf(member(role: 'BUYER', companyId: 'c-kestrel')), [hub, mySessions, become]);
      // Nobody is offered the Mentor Dashboard any more: it became My Mentoring's Overview.
      for (final u in [aarav, member(), member(mentorStatus: 'PAUSED')]) {
        expect(pagesOf(u).map((p) => p.$1), isNot(contains('Mentor Dashboard')));
      }
      expect(myMentoringPath, hub.$2);
      expect(mentorEngagementsPath, engagements.$2);
      expect(mentoringSessionsPath, mySessions.$2);
    });

    test(
      'My Mentoring Sessions stays unless a mentor is known to be mentored by nobody and to have bought nothing',
      () {
        const none = MentoringSummary(isMentor: true, mentorStatus: 'APPROVED', activeAsMentor: 4);
        // A member who does not act as a mentor always has it.
        expect(menteeSideShown(actsAsMentor: false, summary: none), isTrue);
        // Not known yet.
        expect(menteeSideShown(actsAsMentor: true), isTrue);
        // A live mentor, a request sent, anything bought.
        expect(
          menteeSideShown(actsAsMentor: true, summary: const MentoringSummary(activeAsMentor: 4, activeAsMentee: 1)),
          isTrue,
        );
        expect(
          menteeSideShown(actsAsMentor: true, summary: const MentoringSummary(activeAsMentor: 4, pendingOutgoing: 1)),
          isTrue,
        );
        expect(menteeSideShown(actsAsMentor: true, summary: none, bought: true), isTrue);
        expect(menteeSideShown(actsAsMentor: true, summary: none), isFalse);
      },
    );

    test(
      'the menu reads what waits on a mentor (countMentorAsks) and drops My Mentoring Sessions once known',
      () async {
        final world = MentorWorld();
        final api = FakeApi({...world.routes, ...onlyMentors(world)});
        final asks = await countMentorAsks(api.client(), viewerId: Cast.aarav.id);
        expect(asks, 3, reason: 'Pooja\'s request, Hema\'s move and Bina\'s session request');

        final menu = ProfileDrawerController.live(
          api: api.client(),
          userId: Cast.aarav.id,
          seed: const ProfileDrawerData(name: 'Aarav Khanna'),
          actsAsMentor: () => true,
        );
        await menu.refresh();
        expect(menu.data.mentorAsks, asks);
        expect(menu.data.showMentoringSessions, isFalse);

        // Pooja's request answered: the count follows when the menu opens again.
        world.incoming = [
          for (final r in world.incoming)
            if (r['id'] != 'req-pooja') r,
        ];
        await menu.freshenMentorAsks();
        expect(menu.data.mentorAsks, 2);
        menu.dispose();
      },
    );

    test('My Mentoring Sessions stays while it is not known, or the mentor is mentored or bought something', () async {
      Future<bool> shown(Map<String, Reply> extra) async {
        final world = MentorWorld();
        final menu = ProfileDrawerController.live(
          api: FakeApi({...world.routes, ...onlyMentors(world), ...extra}).client(),
          userId: Cast.aarav.id,
          seed: const ProfileDrawerData(name: 'Aarav Khanna'),
          actsAsMentor: () => true,
        );
        await menu.refresh();
        final result = menu.data.showMentoringSessions;
        menu.dispose();
        return result;
      }

      expect(await shown({'GET /mentorship/summary': (_) => (500, '{"message":"Down"}')}), isTrue);
      expect(
        await shown({'GET /mentorship/summary': (_) => summaryJson(asMentor: 4, asMentee: 1, outgoing: 0)}),
        isTrue,
      );
      expect(await shown({'GET /mentor-services/purchases/mine': (o) => pageOf(const [], limit: 1, total: 1)}), isTrue);
      expect(await shown({'GET /mentor-plans/subscriptions/mine': (_) => (500, '{"message":"Down"}')}), isTrue);
    });

    test('a member who mentors nobody is never asked about it: no count, no mentee reads', () async {
      final world = MentorWorld();
      final api = FakeApi({...world.routes, ...onlyMentors(world)});
      final menu = ProfileDrawerController.live(
        api: api.client(),
        userId: Cast.pooja.id,
        seed: const ProfileDrawerData(name: 'Pooja Professional'),
      );
      await menu.refresh();
      expect(menu.data.mentorAsks, isNull);
      expect(menu.data.showMentoringSessions, isTrue);
      expect(api.calls, isNot(contains('GET /mentorship/summary')));
      expect(api.calls, isNot(contains('GET /mentorship/requests/incoming')));
      menu.dispose();
    });

    /// The menu over a page, opened, with the Mentorship row dropped down.
    Future<List<String>> pumpMenu(WidgetTester tester, Map<String, Reply> extra) async {
      designPhone(tester, height: 1400);
      final world = MentorWorld();
      final api = FakeApi({...world.routes, ...onlyMentors(world), ...extra});
      final auth = AuthController(api: api.client(), tokens: MemoryTokens());
      await tester.runAsync(() => auth.adoptSession(accessToken: 'a', refreshToken: 'r', user: userJson(aarav)));
      final menu = ProfileDrawerController.live(
        api: api.client(),
        userId: Cast.aarav.id,
        seed: const ProfileDrawerData(name: 'Aarav Khanna'),
        actsAsMentor: () => true,
      );
      addTearDown(menu.dispose);
      await tester.runAsync(menu.refresh);
      SiteRoutes.resolver = (uri) => inAppSiteRoute(uri, viewer: viewer);
      final sections = <String>[];
      final scaffold = GlobalKey<ScaffoldState>();
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            Provider<ApiClient>.value(value: api.client()),
            ChangeNotifierProvider<AuthController>.value(value: auth),
            ChangeNotifierProvider<ProfileDrawerController>.value(value: menu),
          ],
          child: MaterialApp(
            theme: buildAppTheme(),
            home: Scaffold(
              key: scaffold,
              drawer: ProfileDrawer(
                workspaces: workspacesFor(aarav, opens: (_) => true),
                account: accountMenuFor(aarav),
                mentorStatus: aarav.mentorStatus,
                onOpenSection: (section, index) => sections.add('${section.key}:$index'),
              ),
              body: const Center(child: Text('the page')),
            ),
          ),
        ),
      );
      scaffold.currentState!.openDrawer();
      await settle(tester);
      await tester.tap(find.byKey(const ValueKey('workspace-mentorship')));
      await settle(tester);
      return sections;
    }

    testWidgets(
      'the count sits beside My Mentor Engagements; a mentor mentored by nobody has no My Mentoring Sessions',
      (tester) async {
        await pumpMenu(tester, const {});
        expect(find.text('My Mentoring'), findsOneWidget);
        expect(find.text('Mentor Dashboard'), findsNothing);
        expect(find.text('My Mentor Engagements'), findsOneWidget);
        expect(find.text('My Mentoring Sessions'), findsNothing);
        // The pill on the My Mentor Engagements page (the row's second page) reads the Requests badge's number.
        final row = find.byKey(const ValueKey('workspace-mentorship-1'));
        expect(find.descendant(of: row, matching: find.text('My Mentor Engagements')), findsOneWidget);
        expect(find.descendant(of: row, matching: find.text('3')), findsOneWidget);
        expect(
          find.descendant(of: find.byKey(const ValueKey('workspace-mentorship-0')), matching: find.text('3')),
          findsNothing,
        );
        await close(tester);
      },
    );

    testWidgets('a mentor who is mentored too keeps My Mentoring Sessions, third', (tester) async {
      await pumpMenu(tester, {
        'GET /mentorship/summary': (_) => summaryJson(asMentor: 4, asMentee: 1, outgoing: 0, isMentor: true),
      });
      final labels = [
        for (final key in ['workspace-mentorship-0', 'workspace-mentorship-1', 'workspace-mentorship-2'])
          (tester.widget<Text>(find.descendant(of: find.byKey(ValueKey(key)), matching: find.byType(Text)).first)).data,
      ];
      expect(labels, ['My Mentoring', 'My Mentor Engagements', 'My Mentoring Sessions']);
      await close(tester);
    });

    testWidgets('each page opens My Mentoring on its tab, never the workspace\'s tabs', (tester) async {
      final sections = await pumpMenu(tester, const {});
      await tester.tap(find.text('My Mentor Engagements'));
      await settle(tester);
      engagements()(tester);
      expect(find.byType(WorkspaceScreen), findsNothing);
      expect(sections, isEmpty);
      await close(tester);

      await pumpMenu(tester, const {});
      await tester.tap(find.text('My Mentoring'));
      await settle(tester);
      overview()(tester);
      expect(find.byType(WorkspaceScreen), findsNothing);
      await close(tester);

      final shown = await pumpMenu(tester, {
        'GET /mentorship/summary': (_) => summaryJson(asMentor: 4, asMentee: 1, outgoing: 0, isMentor: true),
      });
      await tester.tap(find.text('My Mentoring Sessions'));
      await settle(tester);
      sessions()(tester);
      expect(find.byType(WorkspaceScreen), findsNothing);
      expect(shown, isEmpty);
      await close(tester);
    });

    // The menu as the app makes it (`ProfileDrawerController.forSession`), under a session that changes while the app
    // is open: Become a Mentor reads the session again (`AuthController.refreshUser`) once a profile is listed or
    // withdrawn, and the menu must follow it, not what the member was when the home screen was built (tests-2).
    group('a session that changes sides while the app is open', () {
      late Map<String, dynamic> me;
      late AuthController auth;
      late ProfileDrawerController menu;
      final scaffold = GlobalKey<ScaffoldState>();

      Future<void> pumpSession(WidgetTester tester, SessionUser user, {Map<String, Reply> extra = const {}}) async {
        designPhone(tester, height: 1400);
        me = userJson(user);
        final world = MentorWorld();
        final api = FakeApi({...world.routes, ...onlyMentors(world), 'GET /auth/me': (_) => me, ...extra});
        auth = AuthController(api: api.client(), tokens: MemoryTokens());
        await tester.runAsync(() => auth.adoptSession(accessToken: 'a', refreshToken: 'r', user: me));
        menu = ProfileDrawerController.forSession(api: api.client(), auth: auth);
        addTearDown(menu.dispose);
        await tester.runAsync(menu.refresh);
        SiteRoutes.resolver = (uri) => inAppSiteRoute(uri, viewer: viewer);
        await tester.pumpWidget(
          MultiProvider(
            providers: [
              Provider<ApiClient>.value(value: api.client()),
              ChangeNotifierProvider<AuthController>.value(value: auth),
              ChangeNotifierProvider<ProfileDrawerController>.value(value: menu),
            ],
            child: MaterialApp(
              theme: buildAppTheme(),
              home: Scaffold(
                key: scaffold,
                // The rows follow the live session, as the app's do (`workspacesFor(user!)` in `_Home`).
                drawer: Builder(
                  builder: (context) {
                    final now = context.watch<AuthController>().user!;
                    return ProfileDrawer(
                      workspaces: workspacesFor(now, opens: (_) => true),
                      account: accountMenuFor(now),
                      mentorStatus: now.mentorStatus,
                      onOpenSection: (_, _) {},
                    );
                  },
                ),
                body: const Center(child: Text('the page')),
              ),
            ),
          ),
        );
      }

      /// Becomes [user] as Become a Mentor does (`auth.refreshUser()`), then waits (up to 2 s) for the menu to read
      /// again, as it does whenever the session is read anew.
      Future<void> becomes(WidgetTester tester, SessionUser user, bool Function() read) async {
        me = userJson(user);
        await tester.runAsync(() async {
          await auth.refreshUser();
          for (var i = 0; i < 100 && !read(); i++) {
            await Future<void>.delayed(const Duration(milliseconds: 20));
          }
        });
        await tester.pump();
      }

      /// Opens the menu with the Mentorship row dropped down, and the pages it lists, in order.
      Future<List<String>> openRow(WidgetTester tester) async {
        scaffold.currentState!.openDrawer();
        await settle(tester);
        await tester.tap(find.byKey(const ValueKey('workspace-mentorship')));
        await settle(tester);
        return [
          for (final page in [
            'My Mentoring',
            'Mentor Dashboard',
            'My Mentor Engagements',
            'My Mentoring Sessions',
            'My Mentor Profile',
          ])
            if (find.text(page).evaluate().isNotEmpty) page,
        ];
      }

      Future<void> closeMenu(WidgetTester tester) async {
        scaffold.currentState!.closeDrawer();
        await settle(tester);
      }

      /// The pill beside My Mentor Engagements (its page of the row, `workspace-mentorship-<i>`), if any.
      String? countBesideEngagements(WidgetTester tester) {
        final page = find.ancestor(
          of: find.text('My Mentor Engagements'),
          matching: find.byWidgetPredicate((w) => '${w.key}'.contains("'workspace-mentorship-")),
        );
        final texts = [
          for (final t in tester.widgetList<Text>(find.descendant(of: page, matching: find.byType(Text)))) t.data,
        ];
        return texts.firstWhere((t) => t != null && RegExp(r'^\d+\+?$').hasMatch(t), orElse: () => null);
      }

      testWidgets('a profile listed during the session: the count shows on the next open', (tester) async {
        // Aarav with a draft profile, mentoring nobody: no mentor's pages, and nothing read for them.
        await pumpSession(tester, member(companyId: 'c-greenleaf', mentorStatus: 'DRAFT'));
        expect(await openRow(tester), ['My Mentoring', 'My Mentoring Sessions', 'My Mentor Profile']);
        expect(menu.data.mentorAsks, isNull);
        await closeMenu(tester);

        // Submitted: since 30 Nov a profile is listed at once, and Become a Mentor reads the session again.
        await becomes(
          tester,
          member(companyId: 'c-greenleaf', mentorStatus: 'APPROVED'),
          () => menu.data.mentorAsks != null && !menu.data.showMentoringSessions,
        );
        expect(await openRow(tester), ['My Mentoring', 'My Mentor Engagements']);
        expect(menu.data.mentorAsks, 3, reason: 'Pooja\'s request, Hema\'s move and Bina\'s session request');
        expect(countBesideEngagements(tester), '3');
        await close(tester);
      });

      testWidgets('a mentor who withdraws with no mentee left: My Mentoring Sessions back and the count gone', (
        tester,
      ) async {
        await pumpSession(
          tester,
          member(companyId: 'c-greenleaf', mentorStatus: 'APPROVED'),
          extra: {
            'GET /mentorship/summary': (_) =>
                summaryJson(asMentor: 0, asMentee: 0, outgoing: 0, isMentor: true, mentorStatus: 'APPROVED'),
          },
        );
        expect(await openRow(tester), ['My Mentoring', 'My Mentor Engagements']);
        expect(countBesideEngagements(tester), '3');
        await closeMenu(tester);

        // Withdrawn (back to a draft), mentoring nobody: a member with neither side keeps My Mentoring Sessions.
        await becomes(
          tester,
          member(companyId: 'c-greenleaf', mentorStatus: 'DRAFT'),
          () => menu.data.showMentoringSessions && menu.data.mentorAsks == null,
        );
        expect(await openRow(tester), ['My Mentoring', 'My Mentoring Sessions', 'My Mentor Profile']);
        expect(menu.data.mentorAsks, isNull);
        expect(menu.data.showMentoringSessions, isTrue);
        await close(tester);
      });
    });
  });

  // --- links (§6.3) ---------------------------------------------------------------------------------------------

  group('a website link opens My Mentoring on the right tab, sub-tab and record', () {
    final table = <String, void Function(WidgetTester)>{
      // Mentor Engagements, with the Desk's older words.
      '/mentorship/my?tab=work': engagements(),
      '/mentorship/my?tab=work&sub=goals': engagements(tab: MentorTab.goals),
      '/mentorship/my?tab=work&sub=past': engagements(tab: MentorTab.past),
      '/mentorship/my?tab=work&focus=R1': engagements(focus: 'R1'),
      '/mentorship/my?tab=work&only=plans': engagements(tab: MentorTab.mentees),
      '/mentorship/my?tab=work&lane=plans': engagements(tab: MentorTab.mentees),
      '/mentorship/my?tab=work&only=waiting': engagements(tab: MentorTab.requests),
      '/mentorship/my?tab=work&only=today': engagements(tab: MentorTab.upcoming),
      '/mentorship/my?tab=work&only=week': engagements(tab: MentorTab.upcoming),
      '/mentorship/my?tab=work&view=sessions': engagements(tab: MentorTab.upcoming),
      '/mentorship/my?tab=work&lane=services': engagements(tab: MentorTab.upcoming),
      // Mentoring Sessions, and the old `requests` and `goals` tabs that became its sub-tabs.
      '/mentorship/my?tab=purchases': sessions(),
      '/mentorship/my?tab=purchases&sub=requests': sessions(tab: MenteeTab.requests),
      '/mentorship/my?tab=purchases&purchase=P1': sessions(purchase: 'P1'),
      '/mentorship/my?tab=requests': sessions(tab: MenteeTab.requests),
      '/mentorship/my?tab=goals': sessions(tab: MenteeTab.goals),
      '/mentorship/my/sessions/P1': sessions(purchase: 'P1'),
      '/mentorship/my/sessions': sessions(),
      // The page's other tabs, and the certificates page (its ⋯).
      '/mentorship/my?tab=calendar': calendar(),
      '/mentorship/my?tab=saved': saved(),
      '/mentorship/my?tab=reports': reports(),
      '/mentorship/my?tab=reports&concern=C1': reports(concern: 'C1'),
      '/mentorship/my?tab=certificates': certificates,
      // The page's own address, which Saathi's CPD and certificate answers link to (LB-5).
      '/mentorship/certificates': certificates,
      '/mentorship/my?tab=services': offerings(),
      '/mentorship/my?tab=services&section=groups': offerings(section: 'groups'),
      '/mentorship/my?tab=plans': offerings(section: 'plans'),
      '/mentorship/my?tab=mentoring': offerings(section: 'mentoring'),
      '/mentorship/my?tab=cohorts': cohorts(),
      '/mentorship/my?tab=sales': earnings(),
      '/mentorship/my?tab=settings': settings(),
      '/mentorship/my?tab=settings&section=availability': settings(section: 'availability'),
      // No tab, or a word no tab has: Overview (the website's `tabFromParam`).
      '/mentorship/my?tab=reviews': overview(),
      '/mentorship/my?tab=nonsense': overview(),
      // `/mentorship/mentor` (the website redirects it to `/mentorship/my` with its query) and the Desk's own words.
      '/mentorship/mentor': overview(),
      '/mentorship/mentor?tab=overview': overview(),
      '/mentorship/mentor?tab=work&focus=R1': engagements(focus: 'R1'),
      '/mentorship/mentor?tab=work': engagements(),
      '/mentorship/mentor?tab=requests': engagements(tab: MentorTab.requests),
      '/mentorship/mentor?tab=mentees': engagements(tab: MentorTab.mentees),
      '/mentorship/mentor?tab=calendar': calendar(side: MentoringSide.mentor),
      '/mentorship/mentor?tab=services': offerings(),
      '/mentorship/mentor?tab=plans': offerings(section: 'plans'),
      '/mentorship/mentor?tab=cohorts': cohorts(),
      '/mentorship/mentor?tab=sales': earnings(),
      '/mentorship/mentor?tab=earnings': earnings(),
      '/mentorship/mentor?tab=settings': settings(),
      '/mentorship/mentor?tab=settings&section=availability': settings(section: 'availability'),
      '/mentorship/mentor?tab=hours': settings(section: 'availability'),
      '/mentorship/mentor?tab=availability': settings(section: 'availability'),
      '/mentorship/mentor?tab=reviews': overview(),
      '/mentorship/mentor-desk': overview(),
      '/mentorship/desk': overview(),
      // Find Mentors on what the link names (the website's older `expertise` is the category).
      '/mentorship/mentors?category=hard-services&q=chiller&city=Pune': findMentors(
        category: 'hard-services',
        search: 'chiller',
        city: 'Pune',
      ),
      '/mentorship/mentors?expertise=energy-management': findMentors(category: 'energy-management'),
      // The cohort organiser's two pages (LB-6): Open a Cohort, and one cohort's own page, the app's screens.
      '/mentorship/mentor/programmes/new': (tester) => expect(find.byType(CohortComposerScreen), findsOneWidget),
      '/mentorship/mentor/programmes/graduate-intake-2027': (tester) {
        expect(find.byType(CohortManageScreen), findsOneWidget);
        // The cohort the address names: the page reads the cohort by this slug (F4R-2).
        expect(tester.widget<CohortManageScreen>(find.byType(CohortManageScreen)).slug, 'graduate-intake-2027');
      },
    };

    for (final MapEntry(key: path, value: check) in table.entries) {
      testWidgets(path, (tester) async {
        final ctx = await pumpHost(tester, user: aarav);
        final open = inAppSiteRoute(Uri.parse('https://icr.org.in$path'), viewer: viewer);
        expect(open, isNotNull, reason: 'the app has a screen for $path');
        open!(ctx);
        await settle(tester);
        await settle(tester);
        check(tester);
        await close(tester);
      });
    }

    // C13, as the website since 10 Dec: `/mentorship/my` with no tab named opens Overview, whatever sides the member
    // holds; the row then shows each side's tabs only while they hold it.
    for (final path in ['/mentorship/my', '/mentorship/my?tab=overview', '/mentorship/my?tab=active']) {
      testWidgets('$path: Overview, for a mentor and for anyone else', (tester) async {
        const both = [
          HubTab.active,
          HubTab.work,
          HubTab.purchases,
          HubTab.services,
          HubTab.calendar,
          HubTab.saved,
          HubTab.sales,
          HubTab.settings,
        ];
        var ctx = await pumpHost(tester, user: aarav);
        inAppSiteRoute(Uri.parse('https://icr.org.in$path'), viewer: viewer)!(ctx);
        await settle(tester);
        overview()(tester);
        expect(hubTabsOf(tester), both, reason: 'Aarav mentors and is mentored');
        await close(tester);

        ctx = await pumpHost(tester, user: member(mentorStatus: 'PENDING', mentorsSomeone: true));
        inAppSiteRoute(Uri.parse('https://icr.org.in$path'), viewer: viewer)!(ctx);
        await settle(tester);
        overview()(tester);
        expect(hubTabsOf(tester), both, reason: 'an applicant who mentors someone, and is mentored');
        await close(tester);

        ctx = await pumpHost(
          tester,
          user: member(),
          extra: {'GET /mentorship/summary': (_) => summaryJson(asMentor: 0, asMentee: 1, outgoing: 0)},
        );
        inAppSiteRoute(Uri.parse('https://icr.org.in$path'), viewer: viewer)!(ctx);
        await settle(tester);
        overview()(tester);
        expect(hubTabsOf(tester), [
          HubTab.active,
          HubTab.purchases,
          HubTab.calendar,
          HubTab.saved,
        ], reason: 'a mentee only');
        await close(tester);
      });
    }

    // A workspace's tab on one of these addresses (`workspacePage`) builds My Mentoring on the tab the link names, as
    // the link itself opens it: the same `mentoringPlaceOf` and `deskPlaceOf`.
    final workspacePages = <String, void Function(WidgetTester)>{
      '/mentorship/my': overview(),
      '/mentorship/my?tab=work&sub=past': engagements(tab: MentorTab.past),
      '/mentorship/my?tab=purchases&sub=goals': sessions(tab: MenteeTab.goals),
      '/mentorship/my?tab=calendar': calendar(),
      '/mentorship/mentor?tab=sales': earnings(),
      '/mentorship/mentor?tab=requests': engagements(tab: MentorTab.requests),
    };
    for (final MapEntry(key: path, value: check) in workspacePages.entries) {
      testWidgets('$path as a workspace\'s page', (tester) async {
        final ctx = await pumpHost(tester, user: aarav);
        final page = workspacePage(
          ctx,
          ctx,
          WorkspaceItem('Mentoring', Icons.volunteer_activism_outlined, path),
          viewer: viewer,
          screens: const {},
        );
        expect(page, isNotNull, reason: 'the app builds $path itself');
        Navigator.of(ctx).push(MaterialPageRoute<void>(builder: (_) => page!));
        await settle(tester);
        await settle(tester);
        check(tester);
        await close(tester);
      });
    }
  });

  // --- notifications (§6.4) ----------------------------------------------------------------------------------------

  group('a notification opens My Mentoring on the right tab, sub-tab and record', () {
    Future<void> open(WidgetTester tester, NotificationTarget target) async {
      final ctx = await pumpHost(tester, user: aarav);
      final sites = <String>[];
      final router = NotificationRouter(
        openers: appNotificationOpeners(shell: ctx, viewer: viewer),
        openSite: (context, path) async => sites.add(path),
      );
      await router.open(ctx, target);
      await settle(tester);
      await settle(tester);
      expect(sites, isEmpty, reason: '${target.kind} opens the app\'s own screen, not the web view');
    }

    final parsed = <String, (String, Map<String, String>, void Function(WidgetTester))>{
      // Bug fix 1: a new request to be mentored opened My Mentoring's overview; now Requests, the row ringed.
      '/mentorship/my?tab=work&focus=R1': (
        NotificationKinds.mentorDesk,
        {'tab': 'work', 'focusId': 'R1'},
        engagements(focus: 'R1'),
      ),
      '/mentorship/my?tab=work&lane=plans': (
        NotificationKinds.mentorDesk,
        {'tab': 'work', 'lane': 'plans'},
        engagements(tab: MentorTab.mentees),
      ),
      '/mentorship/my?tab=work': (NotificationKinds.mentorDesk, {'tab': 'work'}, engagements()),
      '/mentorship/mentor?tab=work&focus=R1': (
        NotificationKinds.mentorDesk,
        {'tab': 'work', 'focusId': 'R1'},
        engagements(focus: 'R1'),
      ),
      '/mentorship/my?tab=work&sub=requests': (
        NotificationKinds.mentorDesk,
        {'tab': 'work', 'sub': 'requests'},
        engagements(tab: MentorTab.requests),
      ),
      '/mentorship/my?tab=sales': (NotificationKinds.mentorDesk, {'tab': 'sales'}, earnings()),
      '/mentorship/my?tab=services': (NotificationKinds.mentorDesk, {'tab': 'services'}, offerings()),
      '/mentorship/my?tab=plans': (NotificationKinds.mentorDesk, {'tab': 'plans'}, offerings(section: 'plans')),
      '/mentorship/my?tab=cohorts': (NotificationKinds.mentorDesk, {'tab': 'cohorts'}, cohorts()),
      '/mentorship/my?tab=settings': (NotificationKinds.mentorDesk, {'tab': 'settings'}, settings()),
      '/mentorship/my?tab=settings&section=availability': (
        NotificationKinds.mentorDesk,
        {'tab': 'settings', 'section': 'availability'},
        settings(section: 'availability'),
      ),
      '/mentorship/mentor': (NotificationKinds.mentorDesk, const {}, overview()),
      '/mentorship/mentor?tab=earnings': (NotificationKinds.mentorDesk, {'tab': 'earnings'}, earnings()),
      // A bought 1:1's page: My Mentoring Sessions on the tab that lists it.
      '/mentorship/my/sessions/P1': (
        NotificationKinds.mentorPurchase,
        {'purchaseId': 'P1', 'side': 'buyer'},
        sessions(purchase: 'P1'),
      ),
      // The member's side.
      '/mentorship/my?tab=purchases&purchase=P1': (
        NotificationKinds.mentorshipMine,
        {'tab': 'purchases', 'purchaseId': 'P1'},
        sessions(purchase: 'P1'),
      ),
      '/mentorship/my?tab=purchases': (NotificationKinds.mentorshipMine, {'tab': 'purchases'}, sessions()),
      '/mentorship/my?tab=requests': (
        NotificationKinds.mentorshipMine,
        {'tab': 'requests'},
        sessions(tab: MenteeTab.requests),
      ),
      '/mentorship/my?tab=goals': (NotificationKinds.mentorshipMine, {'tab': 'goals'}, sessions(tab: MenteeTab.goals)),
      '/mentorship/my?tab=calendar': (NotificationKinds.mentorshipMine, {'tab': 'calendar'}, calendar()),
      '/mentorship/my?tab=purchases&sub=goals': (
        NotificationKinds.mentorshipMine,
        {'tab': 'purchases', 'sub': 'goals'},
        sessions(tab: MenteeTab.goals),
      ),
      '/mentorship/my?tab=saved': (NotificationKinds.mentorshipMine, {'tab': 'saved'}, saved()),
      '/mentorship/my?tab=certificates': (NotificationKinds.mentorshipMine, {'tab': 'certificates'}, certificates),
      // No tab named: Overview, whatever the member's sides (the website's, since 10 Dec).
      '/mentorship/my': (NotificationKinds.mentorshipMine, const {}, overview()),
      '/mentorship/my?tab=reports&concern=C1': (
        NotificationKinds.mentorshipMine,
        {'tab': 'reports', 'concernId': 'C1'},
        reports(concern: 'C1'),
      ),
    };

    for (final MapEntry(key: href, value: (kind, params, check)) in parsed.entries) {
      testWidgets('$href is $kind', (tester) async {
        final target = NotificationTarget.parse(href);
        expect(target.kind, kind);
        for (final MapEntry(:key, :value) in params.entries) {
          expect(target[key], value, reason: key);
        }
        await open(tester, target);
        check(tester);
        await close(tester);
      });
    }

    testWidgets('a sale (mentor.purchase, seller) opens Mentor Engagements on the sub-tab that lists it', (
      tester,
    ) async {
      await open(
        tester,
        const NotificationTarget(
          NotificationKinds.mentorPurchase,
          href: '/mentorship/my?tab=work&focus=p-roster',
          params: {'purchaseId': 'p-roster', 'side': 'seller'},
        ),
      );
      engagements(focus: 'p-roster')(tester);
      await close(tester);
    });

    testWidgets('a certificate notice that names none opens the Certificates page', (tester) async {
      await open(
        tester,
        const NotificationTarget(NotificationKinds.mentorshipCertificate, href: '/mentorship/my?tab=certificates'),
      );
      certificates(tester);
      await close(tester);
    });

    // The API's concern notices (`mentorship-concerns.service.ts`: `{ kind: 'mentorship.mine', tab: 'reports',
    // concernId }`) open Reports on that report, ringed and brought into view, as the website's `?concern=` does
    // (behaviour-8).
    testWidgets('a concern notice rings its report and brings it into view', (tester) async {
      // Eight reports, newest first; the one the notice names is the oldest, below the fold on a phone.
      final concerns = [
        for (var i = 1; i <= 8; i++)
          {
            ...concernJson(),
            'id': 'concern-$i',
            'detail': 'Report $i: the mentor has not confirmed the chiller plant walk-through.',
            'createdAt': iso(designNow.subtract(Duration(days: i))),
          },
      ];
      final ctx = await pumpHost(tester, user: aarav, extra: {'GET /mentorship/concerns/mine': (_) => concerns});
      final router = NotificationRouter(
        openers: appNotificationOpeners(shell: ctx, viewer: viewer),
        openSite: (context, path) async => fail('$path opened the web view'),
      );
      await router.open(ctx, NotificationTarget.parse('/mentorship/my?tab=reports&concern=concern-8'));
      await settle(tester);
      await settle(tester);
      reports(concern: 'concern-8')(tester);

      Finder report(int i) => find.textContaining('Report $i:', skipOffstage: false);
      Color? tintOf(int i) => tester
          .widget<MentoringCard>(
            find.ancestor(of: report(i), matching: find.byType(MentoringCard, skipOffstage: false)).first,
          )
          .tint;
      expect(
        find.textContaining('Report 8:'),
        findsOneWidget,
        reason: 'the report the notice names is brought into view',
      );
      final row = tester.getRect(find.textContaining('Report 8:'));
      final screen = tester.view.physicalSize / tester.view.devicePixelRatio;
      expect(row.top >= 0 && row.bottom <= screen.height, isTrue, reason: 'within the screen: $row');
      expect(tintOf(8), MentoringColors.focus, reason: 'the report the notice names is ringed');
      expect(
        [
          for (var i = 1; i <= 7; i++)
            if (report(i).evaluate().isNotEmpty) tintOf(i),
        ],
        everyElement(isNull),
        reason: 'and no other',
      );
      await close(tester);
    });
  });

  // --- the Overview's ways into the other tabs (§6.2, bug fix 2; §10) --------------------------------------------------

  // My Mentoring's Overview (the website's MentoringOverview since 10 Dec): what waits on the mentor, their mentees
  // and the calls they bought each switch the page to the side's tab, on the record, as the website's Overview does.
  group('My Mentoring\'s Overview, for a mentor', () {
    Future<LinkRecorder> pumpOverview(
      WidgetTester tester,
      MentorWorld world, {
      Map<String, Reply> extra = const {},
    }) async {
      designPhone(tester, height: 2400);
      final api = FakeApi({...world.routes, ...extra});
      final rec = LinkRecorder();
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        Provider<ApiClient>.value(
          value: api.client(),
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: buildAppTheme(),
            home: MyMentoringPage(
              repository: MentorDeskRepository(api: api.client()),
              links: rec.links,
              user: aaravSession(world),
            ),
          ),
        ),
      );
      await settle(tester);
      await settle(tester);
      return rec;
    }

    Future<void> tapInView(WidgetTester tester, Finder f) async {
      await tester.ensureVisible(f);
      await tester.pumpAndSettle();
      await tester.tap(f);
      await settle(tester);
      await settle(tester);
    }

    testWidgets('a request to be mentored in Needs You opens Mentor Engagements on it, in the page', (tester) async {
      await pumpOverview(tester, MentorWorld());
      overview()(tester);
      final open = find.byKey(const ValueKey('need-action-mentor-preq:req-pooja'));
      if (open.evaluate().isEmpty) await tapInView(tester, find.byKey(const ValueKey('needs-more')));
      await tapInView(tester, open);
      engagementsOpen(tester, focus: 'req-pooja');
      expect(find.byType(MyMentoringPage), findsOneWidget, reason: 'the tab changed; nothing was pushed');
      await close(tester);
    });

    testWidgets('Show All Mentees opens Mentor Engagements on Mentees, in the page', (tester) async {
      await pumpOverview(tester, MentorWorld());
      await tapInView(tester, find.text('Show All Mentees'));
      engagementsOpen(tester, tab: MentorTab.mentees);
      expect(find.byType(MyMentoringPage), findsOneWidget);
      await close(tester);
    });

    testWidgets('Details on a call the mentor bought opens Mentoring Sessions on it, in the page', (tester) async {
      final world = MentorWorld();
      final rec = await pumpOverview(
        tester,
        world,
        extra: {
          'GET /mentor-services/purchases/mine': (o) {
            final q = o.queryParameters;
            if (q['side'] != 'BUYER') return world.routes['GET /mentor-services/purchases/mine']!(o);
            final bought = boughtJson(
              'p-aarav-bought',
              title: 'Lease Abstract Review',
              mentor: Cast.bhavna,
              createdAt: designDay(2, 10),
              paidAt: designDay(2, 10),
              booking: bookingJson(id: 'b-aarav-bought', at: designDay(8, 17)),
            );
            return pageOf(q['scope'] == 'open' && q['requests'] == 'exclude' ? [bought] : const [], limit: 50);
          },
        },
      );
      await tapInView(tester, find.byKey(const ValueKey('up-next-details-paid-b-aarav-bought')));
      expect(openHubTabOf(tester), HubTab.purchases);
      final s = tester.widget<MenteeSessionsScreen>(find.byType(MenteeSessionsScreen));
      expect((s.embedded, s.focusPurchaseId), (true, 'p-aarav-bought'));
      expect(find.byType(MyMentoringPage), findsOneWidget, reason: 'not a second My Mentoring over the first');
      expect(rec.sites, isEmpty);
      await close(tester);
    });
  });

  // --- app search and Saathi (§6.5) ---------------------------------------------------------------------------------

  group('app search and Saathi', () {
    test('the three entries, and who is offered each', () {
      final ids = [for (final f in featureCatalogue) f.id];
      expect(ids, containsAll(['my_mentoring', 'mentor_engagements', 'mentoring_sessions']));
      expect(ids, isNot(contains('mentor_desk')), reason: 'the Mentor Dashboard became My Mentoring\'s Overview');
      final byId = {for (final f in featureCatalogue) f.id: f};
      expect(byId['my_mentoring']!.title, 'My Mentoring');
      expect(byId['mentor_engagements']!.title, 'My Mentor Engagements');
      expect(byId['mentoring_sessions']!.title, 'My Mentoring Sessions');
      // Whoever typed what the Dashboard answered still finds it.
      for (final word in ['mentor dashboard', 'offerings', 'availability', 'earnings', 'calendar']) {
        expect(byId['my_mentoring']!.keywords, contains(word), reason: word);
      }

      final plain = member();
      final applicantWithMentees = member(mentorStatus: 'PENDING', mentorsSomeone: true);
      final paused = member(mentorStatus: 'PAUSED');
      expect(
        [
          for (final u in [null, plain, applicantWithMentees, paused, aarav]) featureOfferedTo('mentor_engagements', u),
        ],
        [false, false, true, true, true],
      );
      // My Mentoring is everyone's, as the website's row and the drawer's.
      expect(
        [
          for (final u in [null, plain, applicantWithMentees, paused, aarav]) featureOfferedTo('my_mentoring', u),
        ],
        [true, true, true, true, true],
      );
      expect(
        [
          for (final u in [null, plain, applicantWithMentees, paused, aarav]) featureOfferedTo('mentoring_sessions', u),
        ],
        [true, true, true, true, true],
      );
    });

    final searchOpens = <String, void Function(WidgetTester)>{
      'my_mentoring': overview(),
      'mentor_engagements': engagements(),
      'mentoring_sessions': sessions(),
    };
    for (final MapEntry(key: id, value: check) in searchOpens.entries) {
      testWidgets('the search entry $id opens My Mentoring on its tab', (tester) async {
        final ctx = await pumpHost(tester, user: aarav);
        final opener = appSearchEnvironment(viewer: viewer).features[id];
        expect(opener, isNotNull);
        opener!(ctx);
        await settle(tester);
        await settle(tester);
        check(tester);
        await close(tester);
      });
    }

    testWidgets('Saathi\'s two chips open My Mentoring on Overview and on Offerings', (tester) async {
      final chips = suggestionsFor(
        const AssistantContext(path: '/', signedIn: true, role: 'PROFESSIONAL', hasCompany: true, mentor: true),
      );
      final pages = {for (final c in chips.where((c) => c.isPage)) c.label: c.href!};
      expect(pages['My Mentoring'], '/mentorship/my');
      expect(pages['My Offerings'], '/mentorship/my?tab=services');
      expect(pages, isNot(contains('Mentor Dashboard')));

      for (final (label, check) in [('My Mentoring', overview()), ('My Offerings', offerings())]) {
        final ctx = await pumpHost(tester, user: aarav);
        inAppSiteRoute(Uri.parse('https://icr.org.in${pages[label]}'), viewer: viewer)!(ctx);
        await settle(tester);
        await settle(tester);
        check(tester);
        await close(tester);
      }
    });

    // The two chips are a listed (or paused) mentor's (§6.2): an applicant who mentors someone through a programme
    // pairing has My Mentor Engagements but no offerings to run, so Saathi offers them neither.
    test('Saathi offers the two mentor chips to a listed mentor only', () {
      List<String> chipsOf(SessionUser? u) => [for (final c in suggestionsFor(assistantContextFor(u))) c.label];
      final atCompany = <String, SessionUser>{
        'plain': member(companyId: 'c-greenleaf'),
        'draft': member(companyId: 'c-greenleaf', mentorStatus: 'DRAFT'),
        'applicant mentoring someone': member(companyId: 'c-greenleaf', mentorStatus: 'PENDING', mentorsSomeone: true),
        'turned down, mentoring someone': member(
          companyId: 'c-greenleaf',
          mentorStatus: 'REJECTED',
          mentorsSomeone: true,
        ),
        'paused': member(companyId: 'c-greenleaf', mentorStatus: 'PAUSED'),
        'listed': aarav,
      };
      expect(assistantContextFor(null).mentor, isNull);
      expect(
        {for (final MapEntry(:key, :value) in atCompany.entries) key: assistantContextFor(value).mentor},
        {
          'plain': false,
          'draft': false,
          'applicant mentoring someone': false,
          'turned down, mentoring someone': false,
          'paused': true,
          'listed': true,
        },
      );
      for (final who in ['paused', 'listed']) {
        expect(chipsOf(atCompany[who]), containsAll(['My Mentoring', 'My Offerings']), reason: who);
        expect(chipsOf(atCompany[who]), isNot(contains('Mentor Dashboard')), reason: who);
        expect(chipsOf(atCompany[who]), isNot(contains('Find a Mentor')), reason: who);
      }
      for (final who in ['plain', 'draft', 'applicant mentoring someone', 'turned down, mentoring someone']) {
        expect(chipsOf(atCompany[who]), isNot(contains('My Mentoring')), reason: who);
        expect(chipsOf(atCompany[who]), isNot(contains('My Offerings')), reason: who);
        expect(chipsOf(atCompany[who]), contains('Find a Mentor'), reason: who);
      }
      // Acting as themselves: the My Mentoring chip leads the general set for a listed mentor only.
      expect(chipsOf(member(mentorStatus: 'APPROVED')).first, 'My Mentoring');
      expect(chipsOf(member(mentorStatus: 'PENDING', mentorsSomeone: true)), isNot(contains('My Mentoring')));
    });
  });

  // --- Find a Mentor from My Mentoring, opened as the app opens it (SH-1, LB-1) -----------------------------------------

  group('My Mentoring opened as the app opens it: Find a Mentor and links to its own tabs', () {
    tearDown(() => NotificationRouter.current = null);

    /// My Mentoring opened through its website address from [from], as the profile menu's row opens it.
    Future<void> openHubFrom(WidgetTester tester, BuildContext from, [String path = '/mentorship/my']) async {
      SiteRoutes.resolver = (uri) => inAppSiteRoute(uri, viewer: viewer);
      unawaited(openSitePage(from, path));
      await settle(tester);
      await settle(tester);
      expect(find.byType(MyMentoringPage), findsOneWidget, reason: 'My Mentoring is open');
    }

    /// Find Mentors on top, My Mentoring still under it, nothing thrown.
    void directoryOverPage(WidgetTester tester) {
      expect(tester.takeException(), isNull);
      expect(find.byType(FindMentorsScreen), findsOneWidget, reason: 'Find Mentors on top');
      expect(find.byType(MyMentoringPage, skipOffstage: false), findsOneWidget, reason: 'My Mentoring still under it');
    }

    /// Back from Find Mentors lands on My Mentoring.
    Future<void> backToPage(WidgetTester tester) async {
      Navigator.of(tester.element(find.byType(FindMentorsScreen))).pop();
      await settle(tester);
      expect(find.byType(FindMentorsScreen), findsNothing);
      expect(find.byType(MyMentoringPage), findsOneWidget, reason: 'Back returns to My Mentoring');
    }

    Future<void> tapText(WidgetTester tester, Finder target) async {
      await tester.scrollUntilVisible(target, 200, scrollable: hubBodyList());
      await tester.pumpAndSettle();
      await tester.tap(target);
      await settle(tester);
      await settle(tester);
    }

    testWidgets("the header's Find a Mentor opens Find Mentors over the page, and Back returns to it", (tester) async {
      final ctx = await pumpHost(tester, user: aarav);
      await openHubFrom(tester, ctx);
      await tester.tap(find.byKey(const ValueKey('hub-find-mentor')));
      await settle(tester);
      await settle(tester);
      directoryOverPage(tester);
      await backToPage(tester);
      await close(tester);
    });

    testWidgets('so it does on a page a notice opened from the notifications list, a route above the providers', (
      tester,
    ) async {
      final ctx = await pumpHost(tester, user: aarav);
      SiteRoutes.resolver = (uri) => inAppSiteRoute(uri, viewer: viewer);
      // The notifications list: pushed on the app's navigator, so it sits above the signed-in providers.
      unawaited(
        Navigator.of(ctx).push(
          MaterialPageRoute<void>(
            builder: (_) => const Scaffold(body: SizedBox(key: ValueKey('notices'))),
          ),
        ),
      );
      await settle(tester);
      final notices = tester.element(find.byKey(const ValueKey('notices')));
      // The app's router, its openers wired below the providers (`shell`), opens the notice over the list.
      final router = NotificationRouter(
        openers: appNotificationOpeners(shell: ctx, viewer: viewer),
      );
      await router.open(notices, NotificationTarget.parse('/mentorship/my'));
      await settle(tester);
      await settle(tester);
      expect(find.byType(MyMentoringPage), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('hub-find-mentor')));
      await settle(tester);
      await settle(tester);
      directoryOverPage(tester);
      await backToPage(tester);
      await close(tester);
    });

    testWidgets("and on a page a mentor's profile opened (pushed above the providers): Find Another Mentor", (
      tester,
    ) async {
      final ctx = await pumpHost(tester, user: aarav);
      SiteRoutes.resolver = (uri) => inAppSiteRoute(uri, viewer: viewer);
      // The signed-in app's own context, below its providers, as `InboxHost` sets it.
      NotificationRouter.current = NotificationRouter()..home = ctx;
      unawaited(
        Navigator.of(ctx).push(
          MaterialPageRoute<void>(
            builder: (_) => const Scaffold(body: SizedBox(key: ValueKey('mentor-profile'))),
          ),
        ),
      );
      await settle(tester);
      // "Already Asked": the profile opens My Mentoring Sessions on Mentors.
      unawaited(
        const MentorProfileNavigation().purchases(tester.element(find.byKey(const ValueKey('mentor-profile')))),
      );
      await settle(tester);
      await settle(tester);
      expect(openHubTabOf(tester), HubTab.purchases);
      await tapText(tester, find.text('Find Another Mentor'));
      directoryOverPage(tester);
      await backToPage(tester);
      await close(tester);
    });

    testWidgets("the Overview's Find Another opens Find Mentors over the page (OV-7's link)", (tester) async {
      final ctx = await pumpHost(tester, user: aarav);
      await openHubFrom(tester, ctx);
      await tapText(
        tester,
        find.descendant(of: find.byKey(const ValueKey('overview-my-mentors')), matching: find.text('Find Another')),
      );
      directoryOverPage(tester);
      await close(tester);
    });

    testWidgets("Find Matching Mentors opens Find Mentors on the goals' first area", (tester) async {
      final ctx = await pumpHost(
        tester,
        user: aarav,
        extra: {
          'GET /mentorship/mentees/me': (_) => {
            'careerStage': 'MID_CAREER',
            'focusAreas': ['Vendor Management', 'Space Planning'],
            'preferredModes': ['VIDEO'],
            'cadence': 'MONTHLY',
            'discoverable': true,
          },
        },
      );
      await openHubFrom(tester, ctx, '/mentorship/my?tab=purchases&sub=goals');
      await tapText(tester, find.text('Find Matching Mentors'));
      directoryOverPage(tester);
      findMentors(category: 'Vendor Management')(tester);
      await close(tester);
    });

    testWidgets("What Is Involved opens the app's page about mentoring, never the profile form (SH-7, P01)", (
      tester,
    ) async {
      final ctx = await pumpHost(
        tester,
        user: member(),
        extra: {
          'GET /mentorship/summary': (_) => summaryJson(asMentor: 0, asMentee: 0, outgoing: 0),
          'GET /mentorship/mentors/me/dashboard': (_) => {'hasProfile': false},
        },
      );
      final web = <String?>[];
      SiteRoutes.webView = (_, uri) async => web.add(sitePlaceOf(uri));
      addTearDown(() => SiteRoutes.webView = null);
      await openHubFrom(tester, ctx, '/mentorship/my?tab=settings');
      expect(find.text('You\'re Not Listed as a Mentor Yet'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('hub-what-is-involved')));
      await settle(tester);
      await settle(tester);
      expect(find.byType(BecomeMentorPitchScreen), findsOneWidget, reason: "the app's page about mentoring");
      expect(find.byType(BecomeMentorScreen), findsNothing, reason: 'not the form');
      expect(web, isEmpty);
      Navigator.of(tester.element(find.byType(BecomeMentorPitchScreen))).pop();
      await settle(tester);
      // Create My Mentor Profile is still the form.
      await tester.tap(find.byKey(const ValueKey('hub-create-mentor-profile')));
      await settle(tester);
      await settle(tester);
      expect(find.byType(BecomeMentorScreen), findsOneWidget);
      expect(web, isEmpty);
      await close(tester);
    });

    testWidgets('Open Offerings on an empty Mentees list opens Offerings in this page, never a second page (LB-2)', (
      tester,
    ) async {
      final ctx = await pumpHost(
        tester,
        user: aarav,
        extra: {'GET /mentorship/mentors/me/roster': (_) => const <Object>[]},
      );
      await openHubFrom(tester, ctx, '/mentorship/my?tab=work&sub=mentees');
      await tapText(tester, find.text('Open Offerings'));
      expect(find.byType(MyMentoringPage, skipOffstage: false), findsOneWidget, reason: 'one My Mentoring');
      expect(openHubTabOf(tester), HubTab.services);
      await close(tester);
    });

    testWidgets("Settings' See How You Appear opens Find Mentors over the page, through the page's own way to the "
        'website', (tester) async {
      final settings = SettingsWorld();
      final ctx = await pumpHost(
        tester,
        user: aarav,
        extra: {
          // Settings' own reads (the profile, the readiness, the code of conduct); the dashboard is Aarav's.
          for (final e in settings.routes.entries)
            if (e.key != 'GET /mentorship/mentors/me/dashboard') e.key: e.value,
        },
      );
      await openHubFrom(tester, ctx, '/mentorship/my?tab=settings');
      expect(openHubTabOf(tester), HubTab.settings);
      // The tab sends `/mentorship/mentors` through the page's links, as every link of the website on the page does.
      await tapText(tester, find.text('See How You Appear'));
      directoryOverPage(tester);
      await backToPage(tester);
      await close(tester);
    });

    testWidgets("Cohorts: Open a Cohort and Manage open the app's organiser screens, and the list is read again once "
        'the member is back (LB-6)', (tester) async {
      var reads = 0;
      final ctx = await pumpHost(
        tester,
        user: aarav,
        extra: {
          'GET /mentorship/programmes/organising': (_) {
            reads++;
            return [
              {
                'id': 'prog-intake',
                'slug': 'graduate-intake-2027',
                'name': 'Graduate Intake 2027',
                'status': 'DRAFT',
                'enrolmentCount': 0,
                'mentorshipCount': 0,
              },
            ];
          },
        },
      );
      await openHubFrom(tester, ctx, '/mentorship/my?tab=cohorts');
      expect(openHubTabOf(tester), HubTab.cohorts);
      final manage = find.descendant(
        of: find.byKey(const ValueKey('cohort-prog-intake')),
        matching: find.text('Manage'),
      );
      for (final (control, screen) in [
        (find.byKey(const ValueKey('cohorts-open')), CohortComposerScreen),
        (manage, CohortManageScreen),
      ]) {
        final before = reads;
        await tester.tap(control);
        await settle(tester);
        await settle(tester);
        expect(find.byType(screen), findsOneWidget, reason: "the app's own screen, $screen");
        if (screen == CohortManageScreen) {
          // The row's cohort by its slug, never its id ('prog-intake'): the page reads the cohort by it (F4R-2).
          expect(tester.widget<CohortManageScreen>(find.byType(CohortManageScreen)).slug, 'graduate-intake-2027');
        }
        expect(reads, before, reason: '$screen: not read while the member is away');
        Navigator.of(tester.element(find.byType(screen))).pop();
        await settle(tester);
        await settle(tester);
        expect(find.byType(screen), findsNothing);
        expect(openHubTabOf(tester), HubTab.cohorts);
        expect(reads, before + 1, reason: '$screen: read again once the member is back');
      }
      await close(tester);
    });
  });
}
