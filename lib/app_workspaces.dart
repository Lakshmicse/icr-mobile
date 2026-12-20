import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'app_notifications.dart' show appJobsNavigation;
import 'app_community_manage.dart';
import 'app_records.dart';
import 'app_screens.dart';
import 'app_search.dart' show openMentorProfile;
import 'app_site_pages.dart' show mentoringPlaceScreen;
import 'features/mentorship_my/hub/hub_model.dart' show deskPlaceOf, mentoringPlaceOf;
import 'core/api/api_client.dart';
import 'core/config.dart';
import 'features/account/companies/my_companies_screen.dart';
import 'features/become_mentor/become_mentor_screen.dart';
import 'features/become_mentor/pitch/become_mentor_pitch_screen.dart' show BecomeMentorPitchScreen;
import 'features/career/career_hub_screen.dart';
import 'features/career/career_routes.dart' show careerRepositoryOf;
import 'features/career/invitations_screen.dart';
import 'features/career/my_applications_screen.dart';
import 'features/career/saved_jobs_screen.dart';
import 'features/events/api_events_repository.dart';
import 'features/events/demo_events_repository.dart';
import 'features/events/events_controller.dart';
import 'features/events/event_manage_scope.dart';
import 'features/events/events_screen.dart';
import 'features/feed/feed_controller.dart';
import 'features/feed/feed_models.dart' show FeedAuthor;
import 'features/feed/session_viewer.dart';
import 'features/forum/forum_callbacks.dart';
import 'features/forum/forums_controller.dart';
import 'features/forum/forums_screen.dart';
import 'features/hire/hire_entry.dart' show hireDashboardPage, myInterviewsPage;
import 'features/jobs/jobs_controller.dart';
import 'features/jobs/jobs_screen.dart';
import 'features/learning_hub/learning_doors.dart' show LearningRoutes;
import 'features/marketplace/marketplace_controller.dart';
import 'features/membership/membership_models.dart';
import 'features/membership/membership_screen.dart';
import 'features/learning_hub/learning_hub_screen.dart';
import 'features/learning_hub/my_courses_screen.dart';
import 'features/learning_workspace/learning_calendar_screen.dart';
import 'features/mentorship/find_mentors_screen.dart';
import 'features/mentorship/mentorship_controller.dart';
import 'features/mentorship_my/group_sessions_screen.dart';
import 'features/mentorship_my/mentoring_links.dart';
import 'features/mentorship_my/programmes_screen.dart';
import 'features/messaging/inbox_screen.dart';
import 'features/notifications/notification_scope.dart';
import 'features/notifications/notifications_screen.dart' show openNotifications;
import 'features/partner_console/batches_screen.dart';
import 'features/partner_console/courses_screen.dart';
import 'features/partner_console/enrolments_screen.dart';
import 'features/partner_enquiries/enquiries_screen.dart';
import 'features/account/widgets/account_session.dart' show maybeAuth;
import 'features/profile/profile_drawer_data.dart';
import 'features/shell/app_shell.dart';
import 'features/site/refer_screen.dart';
import 'features/workspaces/workspace_screen.dart';
import 'features/workspaces/workspaces.dart';
import 'core/util/links.dart' show SiteRouteOpener, openSitePage;
import 'features/workspaces/role_workspaces.dart' show workspacesFor;
import 'features/contact/contact_screen.dart' show contactRoute;
import 'features/jobs/employer/employer_jobs_screen.dart';
import 'features/marketplace/catalog_board_controller.dart' show CatalogKind;
import 'features/marketplace/categories_screen.dart' show CategoriesScreen, CatalogBoardScreen;
import 'features/marketplace/marketplace_links.dart' show SystemMarketplaceLinks;
import 'features/marketplace/marketplace_navigation.dart' show MarketplaceScope;
import 'features/marketplace/marketplace_screen.dart';
import 'features/site/advertise_screen.dart';
import 'features/support/support_screen.dart';

/// Opens a workspace option ([section]: Mentorship, My career…) on its page [index], from the profile menu. [shell]
/// is a context below the signed-in app's providers (the menu's own): the option's screen is a route pushed above
/// them, so the controllers its pages read — the tabs' (`JobsController`, `FeedController`, `ForumsController`,
/// `MentorshipController`…), the mentoring links, the bell's scope — are handed on to it, as the same objects the tabs
/// use. The Mentorship row's pages are screens of their own (owner, 7 Dec 2026, decision 4): each opens as its website
/// page does, never as a tab of a workspace.
Future<void> openWorkspaceSection(
  BuildContext shell,
  WorkspaceSection section, {
  int index = 0,
  required FeedAuthor viewer,
}) {
  if (section.key == 'mentorship') return openSitePage(shell, section.items[index].path);
  final screens = inAppScreens(viewer: viewer);
  final scope = NotificationScope.of(shell);
  final carried = MultiProvider(
    providers: [
      Provider<MentorshipLinks>.value(value: shell.read<MentorshipLinks>()),
      ChangeNotifierProvider<FeedController>.value(value: shell.read<FeedController>()),
      InheritedProvider<ForumsController>.value(value: shell.read<ForumsController>()),
      ChangeNotifierProvider<ProfileDrawerController>.value(value: shell.read<ProfileDrawerController>()),
      ChangeNotifierProvider<MentorshipController>.value(value: shell.read<MentorshipController>()),
      ChangeNotifierProvider<JobsController>.value(value: shell.read<JobsController>()),
      ChangeNotifierProvider<MarketplaceController>.value(value: shell.read<MarketplaceController>()),
    ],
    child: WorkspaceScreen(
      section: section,
      initialIndex: index,
      pageFor: (ctx, item) => workspacePage(ctx, shell, item, viewer: viewer, screens: screens),
    ),
  );
  return AppShell.push<void>(shell, (_) => scope.wrap(carried));
}

/// The app's own screen for a workspace page reached by a link (Saathi's pill, a notification, a "See ..." button):
/// the section of the person's own menu that lists [uri]'s path, opened on that page, as the drawer's row would.
/// Null when the menu has no such row - the page is not theirs (a job seeker's `/manage/jobs`) or the app has no
/// screen for it - so the caller offers nothing rather than the website (owner, 7 Nov 2026).
SiteRouteOpener? workspaceRouteFor(Uri uri, {required FeedAuthor viewer, required BuildContext shell}) {
  final user = maybeAuth(shell)?.user;
  if (user == null) return null;
  final screens = inAppScreens(viewer: viewer);
  bool opens(String p) => workspaceOpens(p, screens);
  final exact = uri.hasQuery ? '${uri.path}?${uri.query}' : uri.path;
  for (final workspace in workspacesFor(user, opens: opens)) {
    for (final section in workspace.sections) {
      var index = section.items.indexWhere((i) => i.path == exact);
      if (index < 0) index = section.items.indexWhere((i) => Uri.parse(i.path).path == uri.path);
      if (index < 0) continue;
      if (!opens(section.items[index].path)) return null;
      return (ctx) => openWorkspaceSection(shell, section, index: index, viewer: viewer);
    }
  }
  return null;
}

/// The pages [workspacePage] builds itself, by path: with the app's screens map ([inAppScreens]), what a workspace's
/// menu may list. Kept beside the switch below; `workspaces_test.dart` builds each.
const workspaceBuiltPaths = {
  '/admin/learning/enquiries',
  '/admin/learning/courses',
  '/admin/learning/batches',
  '/admin/learning/enrolments',
  '/membership',
  '/career/plans',
  '/membership/history',
  '/refer',
  '/mentorship/my',
  '/mentorship/mentors',
  '/mentorship/groups',
  '/mentorship/programmes',
  '/mentorship/cpd',
  '/mentorship/mentor',
  '/mentorship/become-a-mentor',
  '/become-a-mentor',
  '/account/companies',
  '/learning/assessment',
  '/learning/mock-tests',
  '/learning/flash-cards',
  '/learning/formulas',
  '/learning/attempts',
  '/learning/certificates',
  '/learning/calendar',
  '/career',
  '/career/applications',
  '/career/invitations',
  '/career/saved',
  '/profile',
  '/jobs',
  '/learning',
  '/community',
  '/events',
  '/messaging',
  '/manage/jobs',
  '/manage/interviews',
  '/dashboard/hire',
  '/vendors',
  '/products',
  '/categories',
  '/advertise',
  '/support',
};

/// Whether a workspace tab can show [path] as the app's own screen: one [workspacePage] builds, or one in the app's
/// screens map. The menu lists only these (owner: nothing hands the member to the website).
bool workspaceOpens(String path, Map<String, WidgetBuilder> screens) {
  final uri = Uri.parse(path);
  return workspaceBuiltPaths.contains(uri.path) || screens.containsKey(path) || screens.containsKey(uri.path);
}

/// The app's own screen for a workspace page (`WorkspaceItem.path`, the website's page), built for a tab: [context]
/// is inside the workspace (its providers), [shell] below the app's. Null for a page the app has no screen for —
/// the tab offers the website's page then.
Widget? workspacePage(
  BuildContext context,
  BuildContext shell,
  WorkspaceItem item, {
  required FeedAuthor viewer,
  required Map<String, WidgetBuilder> screens,
}) {
  void back() => Navigator.of(context).maybePop();
  MentorshipLinks links() => MentorshipLinks.resolve(context, null);
  final uri = Uri.parse(item.path);
  const learning = LearningRoutes();
  switch (uri.path) {
    // Membership
    case '/membership':
    case '/career/plans':
      return MembershipScreen(audience: MembershipAudience.seeker, onBack: back);
    case '/membership/history':
      return MembershipHistoryScreen(audience: MembershipAudience.seeker, onBack: back);
    case '/refer':
      return ReferScreen(onBack: back);

    // Mentorship: My Mentoring on the tab its link names, as a link to the page opens it (§6.3, §10).
    case '/mentorship/my':
      return mentoringPlaceScreen(context, mentoringPlaceOf(uri.queryParameters), onBack: back, links: links());
    case '/mentorship/mentors':
      return FindMentorsScreen(onBack: back, onOpenMentor: openMentorProfile);
    case '/mentorship/groups':
      return GroupSessionsScreen(links: links());
    case '/mentorship/programmes':
      return ProgrammesScreen(links: links(), onBecomeMentor: (c) => openBecomeMentor(c));
    case '/mentorship/cpd':
      // The CPD record and volunteering are one screen, with its controller (`/get-involved`'s builder).
      return getInvolvedScreen(context);
    case '/mentorship/mentor':
      return mentoringPlaceScreen(context, deskPlaceOf(uri.queryParameters), onBack: back, links: links());
    case '/mentorship/become-a-mentor':
      return BecomeMentorScreen(onBack: back, links: links());
    // The website's page about mentoring on ICR (P01); its Become a Mentor opens the form.
    case '/become-a-mentor':
      return BecomeMentorPitchScreen(onBack: back, links: links());

    // Company
    case '/account/companies':
      return MyCompaniesScreen(onBack: back, onOpenCompany: (id) => openCompanyById(shell, id));
    case '/manage/team':
      // `?invite=TRAINER`: the invite form open with that learning role ticked (the Partner Institute row).
      return teamScreen(shell, inviteLearningRole: uri.queryParameters['invite'], onBack: back);

    // Learning
    case '/learning/assessment':
      return learning.assessment(context, back);
    case '/learning/mock-tests':
      return learning.mockTests(context, back);
    case '/learning/flash-cards':
      return learning.flashCards(context, back);
    case '/learning/formulas':
      return learning.knowledgeCenter(context, back);
    case '/learning/attempts':
      return learning.myAttempts(context, back);
    case '/learning/certificates':
      return learning.certificates(context, back);
    case '/learning/calendar':
      return LearningCalendarScreen(onBack: back);

    // Jobs
    case '/career':
      return CareerHubScreen(
        repository: careerRepositoryOf(shell),
        links: shell.read<JobsController>().links,
        navigation: appJobsNavigation(shell),
      );
    case '/career/applications':
      return MyApplicationsScreen(
        repository: careerRepositoryOf(shell),
        links: shell.read<JobsController>().links,
        navigation: appJobsNavigation(shell),
      );
    case '/career/invitations':
      return InvitationsScreen(
        repository: careerRepositoryOf(shell),
        links: shell.read<JobsController>().links,
        navigation: appJobsNavigation(shell),
      );
    case '/career/saved':
      return SavedJobsScreen(
        repository: careerRepositoryOf(shell),
        links: shell.read<JobsController>().links,
        navigation: appJobsNavigation(shell),
      );
    case '/profile':
      return myProfileScreen(context);
    case '/jobs':
      return JobsScreen(onBack: back, navigation: appJobsNavigation(shell));
    // The partner institute's enquiries (the Partner Institute row), the app's own since 7 Nov 2026.
    case '/admin/learning/enquiries':
      return PartnerEnquiriesScreen(onBack: back);
    // The rest of the partner institute's console (in the Learning row since 16 Nov 2026), the app's own since 12 Nov 2026.
    case '/admin/learning/courses':
      return ManageCoursesScreen(onBack: back);
    case '/admin/learning/batches':
      return ManageBatchesScreen(onBack: back, courseId: uri.queryParameters['course']);
    case '/admin/learning/enrolments':
      return EnrolmentsScreen(onBack: back, courseId: uri.queryParameters['course']);
    case '/learning':
      // `?mine=1` (the Learning row's "My courses"): the My courses page alone — what the member holds, not the
      // hub (owner, 6 Nov 2026).
      if (uri.queryParameters['mine'] == '1') return MyCoursesScreen(onBack: back);
      return LearningHubScreen(viewer: viewer, onBack: back);

    // Community
    case '/community':
      return SessionViewer(
        builder: (ctx, v) => ForumsScreen(
          viewer: v,
          controller: ctx.read<ForumsController>(),
          onBack: back,
          callbacks: ForumCallbacks(
            onBell: () => openNotifications(ctx),
            onOpenMember: (id) => openMemberProfile(ctx, id),
            onOpenCompany: (id) => openCompanyById(shell, id),
          ),
        ),
      );
    case '/events':
      return ChangeNotifierProvider<EventsController>(
        create: (c) =>
            EventsController(AppConfig.demo ? DemoEventsRepository() : ApiEventsRepository(api: c.read<ApiClient>())),
        child: EventManageScope(
          onManage: manageEventDoor(shell),
          child: EventsScreen(viewer: viewer, onBack: back, onAccount: back),
        ),
      );
    case '/messaging':
      return const InboxScreen();

    // Hire
    case '/manage/jobs':
      return EmployerJobsScreen(
        repository: shell.read<JobsController>().hiring,
        links: shell.read<JobsController>().links,
        navigation: appJobsNavigation(shell),
      );
    // My Interviews and the Hire dashboard (P06).
    case '/manage/interviews':
      return myInterviewsPage(shell, navigation: appJobsNavigation(shell), onBack: back);
    case '/dashboard/hire':
      return hireDashboardPage(shell, navigation: appJobsNavigation(shell), onBack: back);

    // Company: buying, selling and finding companies
    case '/vendors':
      return MarketplaceScope(
        navigation: appMarketplaceNavigation(shell),
        links: const SystemMarketplaceLinks(),
        child: MarketplaceScreen(
          onBack: back,
          onBell: () => openNotifications(context),
          navigation: appMarketplaceNavigation(shell),
        ),
      );
    case '/products':
      return MarketplaceScope(
        navigation: appMarketplaceNavigation(shell),
        links: const SystemMarketplaceLinks(),
        child: const CatalogBoardScreen(kind: CatalogKind.products),
      );
    case '/categories':
      return MarketplaceScope(
        navigation: appMarketplaceNavigation(shell),
        links: const SystemMarketplaceLinks(),
        child: const CategoriesScreen(),
      );
    case '/advertise':
      return AdvertiseScreen(
        onBack: back,
        onTalk: (subject) => Navigator.of(context).push<void>(
          MaterialPageRoute(
            builder: (r) => contactRoute(r, subject: subject, onBell: () => openNotifications(r)),
          ),
        ),
      );

    // Help
    case '/support':
      return SupportScreen(onBack: back, onOpenContext: (href) => openSitePage(context, href));
  }
  // The rest the app already has a screen for, as the profile menu and the doors open it (`/rfq`, `/manage/bids`,
  // `/chapters`, `/councils`).
  final screen = screens[item.path] ?? screens[uri.path];
  return screen?.call(context);
}
