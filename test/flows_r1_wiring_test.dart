import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/app_notifications.dart';
import 'package:icr_mobile/app_records.dart' show openCourseByCode;
import 'package:icr_mobile/app_search.dart' show appSearchEnvironment;
import 'package:icr_mobile/app_screens.dart' show inAppSiteRoute;
import 'package:icr_mobile/app_site_pages.dart' show topicWordsOf;
import 'package:icr_mobile/app_workspaces.dart' show workspaceBuiltPaths;
import 'package:icr_mobile/core/api/api_client.dart';
import 'package:icr_mobile/core/auth/auth_controller.dart';
import 'package:icr_mobile/core/auth/session_user.dart';
import 'package:icr_mobile/core/theme/app_theme.dart';
import 'package:icr_mobile/core/widgets/detail_sheet.dart' show DetailSheetFrame;
import 'package:icr_mobile/features/account/profile/my_profile_screen.dart';
import 'package:icr_mobile/features/become_mentor/become_mentor_screen.dart' show BecomeMentorScreen;
import 'package:icr_mobile/features/become_mentor/pitch/become_mentor_pitch_screen.dart' show BecomeMentorPitchScreen;
import 'package:icr_mobile/features/career/company_insights_controller.dart' show InsightsTab;
import 'package:icr_mobile/features/career/job_alerts_screen.dart' show JobAlertsScreen;
import 'package:icr_mobile/features/contact/contact_controller.dart';
import 'package:icr_mobile/features/contact/contact_models.dart' show ContactTopic;
import 'package:icr_mobile/features/contact/contact_screen.dart' show ContactScreen;
import 'package:icr_mobile/features/feed/demo_feed_repository.dart';
import 'package:icr_mobile/features/jobs/demo_jobs_repository.dart';
import 'package:icr_mobile/features/jobs/jobs_controller.dart';
import 'package:icr_mobile/features/learning/learning_models.dart' show Course;
import 'package:icr_mobile/features/learning_player/lesson_player_screen.dart' show LessonPlayerScreen;
import 'package:icr_mobile/features/learning_workspace/course_workspace_screen.dart' show CourseWorkspaceScreen;
import 'package:icr_mobile/features/learning_workspace/learning_calendar_screen.dart';
import 'package:icr_mobile/features/learning_workspace/workspace_models.dart' show WorkspaceTab;
import 'package:icr_mobile/features/mentor_profile/mentor_profile_screen.dart' show MentorProfileScreen;
import 'package:icr_mobile/features/network/connections/connection_models.dart' show InvitationDirection;
import 'package:icr_mobile/features/network/connections/manage_invitations_screen.dart' show ManageInvitationsScreen;
import 'package:icr_mobile/features/notifications/notification_target.dart';
import 'package:icr_mobile/features/rfq/post_rfq_screen.dart' show PostRfqScreen;
import 'package:icr_mobile/features/search/search_models.dart' show SearchHit, SearchKind;
import 'package:icr_mobile/features/workspaces/role_workspaces.dart';
import 'package:provider/provider.dart';

import 'live/live.dart' show MemoryTokens;
import 'mentoring_fakes.dart' show FakeApi, Reply;

/// The lead's wiring of Round 1 (`session-work/2026-12-11/flows/PLAN.md`, "The lead's wiring"): each website address a
/// Round 1 packet built a screen for opens that screen, on what the address names (tab, record, filter), never the web
/// view; each new notice kind opens it too; and the drawer rows that lead there. Only the app's test personas.
void main() {
  const host = ValueKey('host');
  final viewer = DemoFeedRepository.me;

  SessionUser member({String role = 'PROFESSIONAL', String? companyId}) => SessionUser(
    id: 'u-meera',
    email: 'meera@icr.test',
    firstName: 'Meera',
    lastName: 'Iyer',
    role: role,
    companyId: companyId,
  );

  Map<String, dynamic> userJson(SessionUser u) => {
    'id': u.id,
    'email': u.email,
    'firstName': u.firstName,
    'lastName': u.lastName,
    'role': u.role,
    'companyId': u.companyId,
  };

  /// A page to open things from, laid out as the app is: the API (answering nothing: every read is a 404, so a screen
  /// shows its own error and never the web view) and the signed-in [user] above the navigator, the Jobs tab's
  /// controller inside its home. Returns a context below both (the "shell" the routes read).
  Future<BuildContext> pumpHost(WidgetTester tester, {SessionUser? user, Map<String, Reply> routes = const {}}) async {
    tester.view.physicalSize = const Size(822, 1828);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final api = FakeApi({...routes});
    final auth = AuthController(api: api.client(), tokens: MemoryTokens());
    final who = user ?? member();
    await tester.runAsync(() => auth.adoptSession(accessToken: 'a', refreshToken: 'r', user: userJson(who)));
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<ApiClient>.value(value: api.client()),
          ChangeNotifierProvider<AuthController>.value(value: auth),
        ],
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildAppTheme(),
          home: ChangeNotifierProvider<JobsController>(
            create: (_) => JobsController(DemoJobsRepository()),
            child: const Scaffold(body: SizedBox(key: host)),
          ),
        ),
      ),
    );
    return tester.element(find.byKey(host));
  }

  /// A few frames: the pushed page builds and its first reads (404s) come back. Never `pumpAndSettle`, which a spinner
  /// would hold forever.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }
  }

  /// Takes everything down, so nothing is left running.
  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await settle(tester);
  }

  Future<void> open(WidgetTester tester, String path, {SessionUser? user}) async {
    final shell = await pumpHost(tester, user: user);
    final opener = inAppSiteRoute(Uri.parse('https://icr.org.in$path'), viewer: viewer, shell: shell);
    expect(opener, isNotNull, reason: 'the app has a screen for $path');
    opener!(shell);
    await settle(tester);
  }

  T widgetOf<T extends Widget>(WidgetTester tester) => tester.widget<T>(find.byType(T));

  group('a website address opens the screen a Round 1 packet built, on what it names', () {
    final table = <String, void Function(WidgetTester)>{
      // P01: the page about mentoring on ICR; the form keeps its own address.
      '/become-a-mentor': (tester) {
        expect(find.byType(BecomeMentorPitchScreen), findsOneWidget);
        expect(find.byType(BecomeMentorScreen), findsNothing, reason: 'not the form');
      },
      '/mentorship/become-a-mentor': (tester) {
        expect(find.byType(BecomeMentorScreen), findsOneWidget);
        expect(find.byType(BecomeMentorPitchScreen), findsNothing);
      },
      // P03: "Request mentoring" opens the request on arrival.
      '/mentorship/mentors/mp1?request=1': (tester) =>
          expect(widgetOf<MentorProfileScreen>(tester).openRequest, isTrue),
      '/mentorship/mentors/mp1': (tester) => expect(widgetOf<MentorProfileScreen>(tester).openRequest, isFalse),
      // P08: Manage Invitations, on the side and invitation the link names.
      '/network?tab=invitations&direction=sent&focus=i1': (tester) {
        final s = widgetOf<ManageInvitationsScreen>(tester);
        expect((s.direction, s.focusId), (InvitationDirection.sent, 'i1'));
      },
      '/network?tab=invitations': (tester) {
        final s = widgetOf<ManageInvitationsScreen>(tester);
        expect((s.direction, s.focusId), (InvitationDirection.received, null));
      },
      // P12: a recorded course's lesson.
      '/learning/courses/ABC/learn/l1': (tester) {
        final s = widgetOf<LessonPlayerScreen>(tester);
        expect((s.code, s.lessonId), ('ABC', 'l1'));
      },
      // P13: the learner's course page on its tab, and My Calendar.
      '/learning/courses/ABC?tab=assignments': (tester) {
        final s = widgetOf<CourseWorkspaceScreen>(tester);
        expect((s.code, s.initialTab), ('ABC', WorkspaceTab.assignments));
      },
      '/learning/courses/ABC': (tester) =>
          expect(widgetOf<CourseWorkspaceScreen>(tester).initialTab, WorkspaceTab.syllabus),
      '/learning/calendar': (tester) => expect(find.byType(LearningCalendarScreen), findsOneWidget),
      // P07: the website's older tab names land on their sections.
      '/profile?tab=next-role': (tester) =>
          expect(widgetOf<MyProfileScreen>(tester).initialSection, profileSectionForTab('next-role')),
      // The plan's own: an alert's email link opens that saved search.
      '/career/alerts?search=s1': (tester) => expect(widgetOf<JobAlertsScreen>(tester).openId, 's1'),
      '/career/alerts': (tester) => expect(widgetOf<JobAlertsScreen>(tester).openId, isNull),
      // The requirement composer in edit mode.
      '/manage/requirements/r1/edit': (tester) => expect(widgetOf<PostRfqScreen>(tester).editRfqId, 'r1'),
      // `/contact?topic=` with the website's older topics (`LEGACY_CONTACT_TOPICS`).
      '/contact?topic=MENTORING': (tester) {
        final c = tester.element(find.byType(ContactScreen)).read<ContactController>();
        expect(c.topic, ContactTopic.fromApi('MENTORSHIP'));
      },
    };

    for (final MapEntry(key: path, value: check) in table.entries) {
      testWidgets(path, (tester) async {
        await open(
          tester,
          path,
          user: member(role: 'COMPANY_ADMIN', companyId: 'c1'),
        );
        check(tester);
        await close(tester);
      });
    }

    // Addresses whose screens read the Marketplace, the Forums or a record under a veil: here only that the app has a
    // screen for each (an opener; the web view is what a null would open).
    const resolved = [
      '/mentorship/mentors?sort=rating&top=1&exp=10&lang=Hindi&cert=IFMA&for=STUDENT&budget=1000&mode=VIDEO&city=Pune',
      '/manage/jobs/j1/pipeline',
      '/manage/jobs/j1/pipeline?applicant=a1',
      '/manage/jobs/j1/applicants',
      '/jobs/j1?referredBy=u2',
      '/manage/interviews',
      '/dashboard/hire',
      '/dashboard/career',
      '/companies/c1?tab=products',
      '/companies/c1/careers',
      '/vendors/v1',
      '/vendors/new',
      '/vendors/mine',
      '/vendors?q=chiller&city=Pune',
      '/products',
      '/categories',
      '/categories/hvac',
      '/learning/verify/CERT-1',
      '/learning/resources/fire-safety-basics',
      '/manage/certifications',
      '/manage/bids/r1',
      '/timeline',
      '/community/c/facility-management',
      '/community/t1/edit',
    ];
    testWidgets('each of the other addresses has the app\'s own screen', (tester) async {
      final shell = await pumpHost(
        tester,
        user: member(role: 'RECRUITER', companyId: 'c1'),
      );
      for (final path in resolved) {
        expect(
          inAppSiteRoute(Uri.parse('https://icr.org.in$path'), viewer: viewer, shell: shell),
          isNotNull,
          reason: path,
        );
      }
      await close(tester);
    });
  });

  group('the rules the routes read', () {
    test('a company page\'s tab: the website\'s six, a retired or unknown one Overview', () {
      expect(insightsTabOf('products'), InsightsTab.products);
      expect(insightsTabOf('services'), InsightsTab.services);
      expect(insightsTabOf('salaries'), InsightsTab.overview);
      expect(insightsTabOf('credentials'), InsightsTab.overview);
      expect(insightsTabOf(null), InsightsTab.overview);
    });

    test('a contact link\'s topic, read as the website reads it', () {
      ContactTopic? api(String key) => ContactTopic.fromApi(key);
      expect(ContactTopic.fromLink('MENTORING'), api('MENTORSHIP'));
      expect(ContactTopic.fromLink(' certification '), api('LEARNING'));
      expect(ContactTopic.fromLink('LEARNING_ACCESS'), api('LEARNING'));
      expect(ContactTopic.fromLink('VENDOR'), api('SUPPLIER_MART'));
      expect(ContactTopic.fromLink('VOLUNTEER'), api('GET_INVOLVED'));
      for (final other in ['MEMBERSHIP', 'PARTNERSHIP', 'PRESS', 'SUPPORT']) {
        expect(ContactTopic.fromLink(other), api('OTHER'), reason: other);
      }
      expect(ContactTopic.fromLink(null), isNull);
      expect(ContactTopic.fromLink('NOTHING'), isNull);
    });

    test('a topic the forum does not list is named from its slug', () {
      expect(topicWordsOf('fire-and-life-safety'), 'Fire And Life Safety');
      expect(topicWordsOf('hvac'), 'Hvac');
    });
  });

  group('a notice opens the screen of the address it names', () {
    test('the new kinds read back from their addresses', () {
      final lesson = NotificationTarget.parse('/learning/courses/ABC/learn/l1');
      expect((lesson.kind, lesson['code'], lesson['lessonId']), (NotificationKinds.learningLesson, 'ABC', 'l1'));
      final invite = NotificationTarget.parse('/network?tab=invitations&focus=i1&direction=sent');
      expect(
        (invite.kind, invite['tab'], invite['invitationId'], invite['direction']),
        (NotificationKinds.network, 'invitations', 'i1', 'sent'),
      );
      final accepted = NotificationTarget.parse('/network?tab=connections');
      expect((accepted.kind, accepted['tab']), (NotificationKinds.network, 'connections'));
      final alert = NotificationTarget.parse('/career/alerts?search=s1');
      expect((alert.kind, alert['searchId']), (NotificationKinds.jobAlert, 's1'));
      expect(appNotificationKinds, containsAll([NotificationKinds.learningLesson, NotificationKinds.network]));
      expect(notificationKindsInWebView, isNot(contains(NotificationKinds.learningLesson)));
    });

    final notices = <String, void Function(WidgetTester)>{
      '/network?tab=invitations&focus=i1': (tester) => expect(widgetOf<ManageInvitationsScreen>(tester).focusId, 'i1'),
      '/learning/courses/ABC/learn/l1': (tester) => expect(widgetOf<LessonPlayerScreen>(tester).lessonId, 'l1'),
      '/learning/courses/ABC?tab=schedule': (tester) {
        final s = widgetOf<CourseWorkspaceScreen>(tester);
        expect((s.code, s.initialTab), ('ABC', WorkspaceTab.schedule));
      },
      '/career/alerts?search=s1': (tester) => expect(widgetOf<JobAlertsScreen>(tester).openId, 's1'),
      '/profile?tab=history': (tester) =>
          expect(widgetOf<MyProfileScreen>(tester).initialSection, profileSectionForTab('history')),
    };
    for (final MapEntry(key: href, value: check) in notices.entries) {
      testWidgets(href, (tester) async {
        final shell = await pumpHost(
          tester,
          user: member(role: 'COMPANY_ADMIN', companyId: 'c1'),
        );
        final target = NotificationTarget.parse(href);
        final opener = appNotificationOpeners(shell: shell, viewer: viewer)[target.kind];
        expect(opener, isNotNull, reason: target.kind);
        expect(opener!(shell, target), isTrue, reason: 'the app opens it itself');
        await settle(tester);
        check(tester);
        await close(tester);
      });
    }
  });

  // The tester-bug session's leftover (PLAN.md, "Added 11 Dec 17:50"): a course's sheet opened from a link and from
  // the app search keeps its own messenger, so what it says about a place is drawn on the sheet, not under it (B5).
  group('a course sheet opened from outside the Learning tab draws its messages on the sheet', () {
    const course = {
      'id': 'c-fmf',
      'kind': 'DEVELOPMENT',
      'code': 'FMF',
      'slug': 'facility-management-fundamentals',
      'title': 'Facility Management Fundamentals',
      'status': 'PUBLISHED',
      'enrollmentOpen': true,
    };
    final routes = <String, Reply>{
      'GET /learning/courses': (_) => [course],
    };

    void ownsItsMessages(WidgetTester tester) {
      expect(widgetOf<DetailSheetFrame>(tester).ownMessages, isTrue);
      expect(
        find.descendant(of: find.byType(DetailSheetFrame), matching: find.byType(ScaffoldMessenger)),
        findsOneWidget,
      );
    }

    testWidgets('from a link (`openCourseByCode`)', (tester) async {
      final shell = await pumpHost(tester, routes: routes);
      openCourseByCode(shell, 'FMF');
      await settle(tester);
      ownsItsMessages(tester);
      await close(tester);
    });

    testWidgets('from the app search', (tester) async {
      final shell = await pumpHost(tester, routes: routes);
      final open = appSearchEnvironment(viewer: viewer).openers[SearchKind.course]!;
      open(
        shell,
        SearchHit(
          kind: SearchKind.course,
          id: 'c-fmf',
          title: 'Facility Management Fundamentals',
          payload: const Course(id: 'c-fmf', code: 'FMF', title: 'Facility Management Fundamentals'),
        ),
      );
      await settle(tester);
      ownsItsMessages(tester);
      await close(tester);
    });
  });

  group('the drawer rows that lead there', () {
    List<String> pages(SessionUser user, String label) => [
      for (final i in workspacesFor(user, opens: (_) => true).firstWhere((w) => w.label == label).sections.single.items)
        i.path,
    ];

    test('the Hire dashboard and My Interviews for every hiring role, My Calendar and Categories for everyone', () {
      for (final role in ['RECRUITER', 'BRANCH_ADMIN', 'COMPANY_ADMIN', 'HIRING_MANAGER']) {
        final jobs = pages(member(role: role, companyId: 'c1'), 'Jobs');
        expect(jobs.first, '/dashboard/hire', reason: role);
        expect(jobs, contains('/manage/interviews'), reason: role);
      }
      expect(pages(member(), 'Jobs'), isNot(contains('/dashboard/hire')), reason: 'a member who hires for no one');
      expect(pages(member(), 'Learning'), contains('/learning/calendar'));
      expect(pages(member(), 'Marketplace'), contains('/categories'));
      // No Become a Mentor row (owner, 24 Dec 2026); the form stays the app's own page for My Mentor Profile.
      final recruiterMentorship = pages(member(role: 'RECRUITER', companyId: 'c1'), 'Mentorship');
      expect(recruiterMentorship, isNot(contains('/mentorship/become-a-mentor')));
      expect(recruiterMentorship, isNot(contains('/become-a-mentor')));
    });

    test('each new row\'s page is one the app builds itself', () {
      for (final path in [
        '/learning/calendar',
        '/manage/interviews',
        '/dashboard/hire',
        '/mentorship/become-a-mentor',
      ]) {
        expect(workspaceBuiltPaths, contains(path), reason: path);
      }
    });
  });
}
