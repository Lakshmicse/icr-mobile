import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'app_notifications.dart' show appJobsNavigation, insightsTabOf, openApplicantOverPipeline, openGroupsAt;
import 'app_community_manage.dart';
import 'app_records.dart';
import 'app_screens.dart';
import 'core/api/api_client.dart';
import 'core/config.dart';
import 'core/util/links.dart' show SiteRouteOpener, showMessage;
import 'features/account/companies/create_company_screen.dart';
import 'features/account/companies/my_companies_screen.dart';
import 'features/career/application_logic.dart' show ApplicationsTab;
import 'features/career/career_routes.dart' show CareerRoutes, careerRepositoryOf, careerRoutesOf;
import 'features/career/company_insights_controller.dart' show InsightsTab;
import 'features/hire/hire_entry.dart' show openHireDashboard, openMyInterviews;
import 'features/chapters/api_chapters_repository.dart';
import 'features/chapters/chapter_screen.dart' show ChapterHandoffs, openChapterPage;
import 'features/chapters/demo_chapters_repository.dart';
import 'features/contact/contact_screen.dart' show contactRoute;
import 'features/councils/api_councils_repository.dart';
import 'features/councils/council_screen.dart' show openCouncilPage;
import 'features/councils/demo_councils_repository.dart';
import 'features/feed/feed_models.dart';
import 'features/groups/data/group_models.dart' show GroupLegacyTab, GroupManageSection, GroupPeopleList;
import 'features/groups/groups_nav.dart';
import 'features/jobs/employer/hiring_routes.dart';
import 'features/jobs/jobs_controller.dart';
import 'features/learning_exam/api_exam_repository.dart';
import 'features/learning_exam/certificate_view.dart' show showCertificateSheet;
import 'features/learning_exam/demo_exam_repository.dart';
import 'features/learning_exam/exam_repository.dart' show ExamRepository;
import 'features/learning_exam/verify_sheet.dart' show showVerifySheet;
import 'features/learning_assess/assess_models.dart' show PaperKind;
import 'features/learning_assess/open_group.dart';
import 'features/learning_hub/learning_doors.dart';
import 'features/learning_player/lesson_entry.dart' show openLessonPlayer;
import 'features/learning_study/api_study_repository.dart';
import 'features/learning_study/deck_study_screen.dart';
import 'features/learning_study/demo_study_repository.dart';
import 'features/learning_workspace/course_workspace_screen.dart' show openCourseWorkspace;
import 'features/learning_workspace/learning_calendar_screen.dart';
import 'features/marketplace/catalog_board_controller.dart' show CatalogKind;
import 'features/marketplace/catalog_models.dart' show CategoryNode;
import 'features/marketplace/catalog_pages.dart' show showProductPage;
import 'features/marketplace/categories_screen.dart' show CatalogBoardScreen, CategoriesScreen, CategoryPage;
import 'features/marketplace/marketplace_controller.dart';
import 'features/marketplace/marketplace_filters.dart' show MarketplaceFilters;
import 'features/marketplace/marketplace_links.dart' show SystemMarketplaceLinks;
import 'features/marketplace/marketplace_navigation.dart' show MarketplaceScope;
import 'features/mentorship/mentorship_models.dart' show MentorFilters;
import 'features/mentorship_my/cohorts/cohort_routes.dart' show openCohortManage, openNewCohort;
import 'features/mentorship_my/hub/hub_model.dart';
import 'features/mentorship_my/hub/my_mentoring_page.dart';
import 'features/mentorship_my/mentoring_links.dart' show MentorshipLinks;
import 'features/mentorship_my/sessions/more_pages.dart' show openCertificatesPage;
import 'features/messaging/messaging_launcher.dart';
import 'features/notifications/notification_seen.dart';
import 'features/notifications/notification_target.dart' show NotificationKinds;
import 'features/notifications/notifications_screen.dart' show openNotifications;
import 'features/shell/app_shell.dart';
import 'features/shell/icr_bottom_nav.dart' show AppTab;
import 'features/site/advertise_screen.dart';
import 'features/site/blog_screens.dart';
import 'features/site/legal_page.dart' show legalPages;
import 'features/site/legal_page_screen.dart';
import 'features/site/partner_apply_screen.dart';
import 'features/site/refer_screen.dart';
import 'features/support/support_routes.dart' show openSupportTicket;
import 'features/volunteer/get_involved_screen.dart' show GetInvolvedScreen;
import 'features/account/widgets/account_session.dart' show maybeAuth;
import 'features/forum/forums_controller.dart';
import 'features/forum/forum_models.dart' show ForumThread, ForumTopic;
import 'features/forum/new_thread_screen.dart' show openComposer;
import 'features/learning_hub/my_courses_screen.dart';
import 'features/learning_hub/partner_courses_screen.dart';
import 'features/site/about_screen.dart';

/// The pages of the ICR website that the app draws itself, beyond the doors and records `inAppSiteRoute` knows:
/// the tabs, a record named by its id (a job, a discussion, a company, a product, a course, a chapter, a
/// requirement), the small pages (the legal ones, the blog, invitations, advertising, the partner application) and
/// the mentoring and hiring screens. Null for a path the app has no screen for: it opens the app's web view then.
/// `docs/WEBSITE_HANDOFFS.md` lists every path and what it opens.
///
/// [shell] is a context below the signed-in app's providers (`JobsController`, `FeedController`,
/// `MarketplaceController`…); a path whose screen needs one is not taken without it.
SiteRouteOpener? appSitePage(Uri uri, String path, {required FeedAuthor viewer, BuildContext? shell}) {
  final parts = path.split('/').where((p) => p.isNotEmpty).toList();
  final q = uri.queryParameters;

  /// "Open this tab": from any route (a sheet, the notifications list), the shell shows it.
  SiteRouteOpener tab(AppTab t) =>
      (ctx) async => AppShell.goToTab(ctx, t);

  // --- The small pages --------------------------------------------------------------------------------------
  final legal = legalPages[path];
  if (legal != null) {
    return (ctx) => AppShell.push<void>(ctx, (c) => LegalPageScreen(page: legal, onBack: () => Navigator.of(c).pop()));
  }
  // The website's About page (Saathi's "About ICR"; Settings' row), the app's own since 7 Nov 2026.
  if (path == '/about') {
    return (ctx) => AppShell.push<void>(
      ctx,
      (c) => AboutScreen(onBack: () => Navigator.of(c).pop(), signedIn: maybeAuth(c)?.user != null),
    );
  }
  // The website's community console (a staff notification's page: a chapter application, a council proposal, a
  // company asking to host events): the app's own manage pages for the staff who run chapters, councils or
  // events, on the tab and the request the link names.
  if (path == '/admin/community') {
    return (ctx) async {
      final open = communityConsoleRoute(ctx, q);
      if (open == null) return showMessage(ctx, 'This page is for the ICR staff who run chapters, councils or events.');
      await open(ctx);
    };
  }
  // The partner institute's enquiries (`?lead=` opens on one), the app's own since 7 Nov 2026.
  if (path == '/admin/learning/enquiries') return (ctx) => openPartnerEnquiries(ctx, focusId: q['lead']);
  // The partner institute's console (in the Learning row since 16 Nov 2026), the app's own since 12 Nov 2026.
  if (path == '/admin/learning/courses') return (ctx) => openPartnerCourses(ctx);
  if (path == '/admin/learning/batches') return (ctx) => openPartnerBatches(ctx, courseId: q['course']);
  if (path == '/admin/learning/enrolments') return (ctx) => openPartnerEnrolments(ctx, courseId: q['course']);
  // The partner institutes (the Learning hub's door) and the learner's own courses (`/learning/courses` is the
  // website's My courses), so a link to either stays in the app.
  if (path == '/learning/partners' && q['apply'] != '1') {
    return (ctx) => AppShell.push<void>(ctx, (c) => PartnerCoursesScreen(onBack: () => Navigator.of(c).pop()));
  }
  if (path == '/learning/courses') {
    return (ctx) => AppShell.push<void>(ctx, (c) => MyCoursesScreen(onBack: () => Navigator.of(c).pop()));
  }
  // A learner's own course page (`/learning/courses/<code>[?tab=]`, P13): the workspace, on the tab the link names. It
  // gives way to the course's page for a member with no confirmed place, and to the lessons for a recorded course.
  if (parts.length == 3 && parts[0] == 'learning' && parts[1] == 'courses') {
    return (ctx) async {
      await openCourseWorkspace(ctx, parts[2], tab: q['tab']);
    };
  }
  // A recorded course's lesson (`/learning/courses/<code>/learn/<lessonId>`, P12): the lesson player. The workspace of
  // a recorded course hands over to this address.
  if (parts.length == 5 && parts[0] == 'learning' && parts[1] == 'courses' && parts[3] == 'learn') {
    return (ctx) => openLessonPlayer(ctx, code: parts[2], lessonId: parts[4]);
  }
  // The learner's class calendar (P13), the Learning row's My Calendar.
  if (path == '/learning/calendar') {
    return (ctx) => AppShell.push<void>(ctx, (c) => LearningCalendarScreen(onBack: () => Navigator.of(c).pop()));
  }
  if (shell != null) {
    // "Post a job" (`/manage/jobs/new`): the composer, or what a member who cannot post is told.
    if (path == '/manage/jobs/new') return (ctx) => openPostJob(shell, navigation: appJobsNavigation(shell));
    // "Start a discussion" (`/community/new`): the forum's composer.
    if (path == '/community/new') {
      return (ctx) async {
        await openComposer(ctx, repository: shell.read<ForumsController>().repository);
      };
    }
    // A topic's page (`/community/c/<slug>`): the Forums tab on that topic (COMM-22). `c` is matched before a post's
    // slug, as the website's static segment is.
    if (parts.length == 3 && parts[0] == 'community' && parts[1] == 'c') {
      return (ctx) => _openForumTopic(ctx, shell, parts[2]);
    }
    // A post's editor (`/community/<slug>/edit`, COMM-22).
    if (parts.length == 3 && parts[0] == 'community' && parts[2] == 'edit') {
      return (ctx) => _editThread(ctx, shell, parts[1]);
    }
    // Member groups (GROUPS.md §5.4): the Groups page, a group's page, its people and its Manage page, the app's own.
    if (parts.isNotEmpty && parts[0] == 'groups') {
      final group = _groupsPage(parts, q, shell);
      if (group != null) return group;
    }
  }
  if (path == '/blogs') return (ctx) => openBlogs(ctx);
  if (parts.length == 2 && parts[0] == 'blogs') return (ctx) => openBlogPost(ctx, parts[1]);
  if (path == '/refer' || path == '/refer/credits') return (ctx) => openRefer(ctx);
  if (path == '/advertise') {
    return (ctx) => AppShell.push<void>(
      ctx,
      (c) => AdvertiseScreen(
        onBack: () => Navigator.of(c).pop(),
        onTalk: (subject) => Navigator.of(c).push<void>(
          MaterialPageRoute(
            builder: (r) => contactRoute(r, subject: subject, onBell: () => openNotifications(r)),
          ),
        ),
      ),
    );
  }
  if (path == '/learning/partners/apply' || (path == '/learning/partners' && q['apply'] == '1')) {
    return (ctx) => AppShell.push<void>(
      ctx,
      (c) => PartnerApplyScreen(
        onBack: () => Navigator.of(c).pop(),
        onCreateCompany: () => AppShell.push<void>(c, (r) => CreateCompanyScreen.routed(r)),
      ),
    );
  }
  // `?focus=invitations` ("{company} wants you on its team") brings the places waiting for the person into view.
  if (path == '/account/companies') {
    return (ctx) => AppShell.push<void>(
      ctx,
      (c) => MyCompaniesScreen(
        onBack: () => Navigator.of(c).pop(),
        onOpenCompany: shell == null ? null : (id) => unawaited(openCompanyById(shell, id)),
        focusInvitations: q['focus'] == 'invitations',
      ),
    );
  }
  // One help request's thread (`/support/<id>`; opening it reads the notifications about it, as the website's page
  // does). The list (`/support`) and the company's team (`/manage/team`) are `inAppScreens`. Native since 5 Nov 2026.
  if (parts.length == 2 && parts[0] == 'support') {
    return (ctx) => openSupportTicket(
      ctx,
      parts[1],
      onOpened: (c) => unawaited(markNotificationsSeen(c, NotificationKinds.supportTicket, parts[1])),
    );
  }

  // --- The tabs ---------------------------------------------------------------------------------------------
  switch (path) {
    case '/':
    case '/dashboard':
    // The member's timeline is the Home tab (HOME_TIMELINE.md).
    case '/timeline':
      return tab(AppTab.home);
    case '/jobs':
      return (ctx) async {
        AppShell.goToTab(ctx, AppTab.jobs);
        final search = q['q'] ?? q['search'];
        if (search != null && shell != null) shell.read<JobsController>().setSearch(search);
      };
    case '/learning':
    case '/learning/professional-development':
      return tab(AppTab.learning);
    case '/mentorship':
      return tab(AppTab.mentorship);
    case '/community':
      return tab(AppTab.forums);
    case '/vendors':
      // The supplier grid, on the filters a link names (`?q=&cat=&city=&gst=1&msme=1`, the website's `hydrateFilters`).
      final filters = _martFilters(q);
      if (filters == null || shell == null) return tab(AppTab.marketplace);
      return (ctx) async {
        AppShell.goToTab(ctx, AppTab.marketplace);
        await shell.read<MarketplaceController>().setFilters(filters);
      };
    case '/services':
      // `/rfq` is not here: it is the app's Requirements board (`inAppScreens`), found before this is asked.
      return tab(AppTab.marketplace);
  }
  // The products board (`/products`) and the category browser (`/categories`, `/categories/<slug>`), for every member
  // (MART-9), over the Marketplace tab's own controller. With no shell to read it from, `/products` is the
  // Marketplace tab, as it was before the board was reachable.
  if (path == '/products') {
    if (shell == null) return tab(AppTab.marketplace);
    return (ctx) => _pushMart(ctx, shell, const CatalogBoardScreen(kind: CatalogKind.products));
  }
  if (shell != null && path == '/categories') return (ctx) => _pushMart(ctx, shell, const CategoriesScreen());
  if (shell != null && parts.length == 2 && parts[0] == 'categories') {
    return (ctx) => _openCategory(ctx, shell, parts[1]);
  }

  // --- Career (the candidate's side: `/career/...`) ----------------------------------------------------------
  // The application page is where every stage move, interview and offer lands (`application.candidate`
  // notifications, "Your application" links): always the app's own screen, never the website's.
  if (parts.isNotEmpty && parts[0] == 'career' && shell != null) {
    // Built when tapped, not when the path is looked at: the routes read the shell's providers.
    CareerRoutes career() => careerRoutesOf(shell, navigation: appJobsNavigation(shell));
    if (parts.length == 1) return (ctx) => career().hub();
    if (parts[1] == 'applications') {
      if (parts.length == 2) return (ctx) => career().applications(tab: _applicationsTab(q['tab']));
      if (parts.length == 3) {
        final id = parts[2];
        return (ctx) =>
            openRecord(ctx, () => careerRepositoryOf(shell).application(id), (app) => career().application(app));
      }
    }
    if (parts.length == 2) {
      switch (parts[1]) {
        case 'saved':
          return (ctx) => career().savedJobs();
        case 'alerts':
          // `?search=<id>` (an alert's email and notice) opens that saved search's matches.
          final search = q['search'];
          return (ctx) => career().alerts(openId: search == null || search.isEmpty ? null : search);
        case 'invitations':
          return (ctx) => career().invitations();
        case 'interviews':
          return (ctx) => career().interviews();
      }
    }
  }

  // --- Learning ---------------------------------------------------------------------------------------------
  // A programme (`/learning/assessment/<code>`, and a level of it `/<code>/<slug>`) and a mock exam subject
  // (`/learning/mock-tests/<subject>[/<set>]`): their own pages, where a level or set is opened, bought or sat.
  if (parts.length == 2 && parts[0] == 'learning' && parts[1] == 'assessment') {
    return (ctx) => pushLearningPage<void>(ctx, const LearningRoutes().assessment);
  }
  if (parts.length >= 3 && parts.length <= 4 && parts[0] == 'learning' && parts[1] == 'assessment') {
    return (ctx) => openPaperGroup(ctx, PaperKind.assessment, parts[2]);
  }
  if (parts.length == 2 && parts[0] == 'learning' && parts[1] == 'mock-tests') {
    return (ctx) => pushLearningPage<void>(ctx, const LearningRoutes().mockTests);
  }
  if (parts.length >= 3 && parts.length <= 4 && parts[0] == 'learning' && parts[1] == 'mock-tests') {
    return (ctx) => openPaperGroup(ctx, PaperKind.mock, parts[2]);
  }
  if (parts.length == 3 && parts[0] == 'learning' && parts[1] == 'professional-development') {
    return (ctx) async => openCourseByCode(ctx, parts[2]);
  }
  if (path == '/learning/verify') {
    return (ctx) => showVerifySheet(ctx, _examRepository(ctx), initial: q['id'] ?? q['code'] ?? '');
  }
  // The API's own form of a certificate's check (`verifyPathOf`: `/learning/verify/<id>`), as a timeline certificate
  // card links it (LEARN-24).
  if (parts.length == 3 && parts[0] == 'learning' && parts[1] == 'verify') {
    return (ctx) => showVerifySheet(ctx, _examRepository(ctx), initial: parts[2]);
  }
  // A flash-card deck (`/learning/resources/<slug>`, the address the app shares, LEARN-22): its study screen.
  if (parts.length == 3 && parts[0] == 'learning' && parts[1] == 'resources') {
    return (ctx) => _openDeck(ctx, parts[2]);
  }
  if (parts.length == 3 && parts[0] == 'learning' && parts[1] == 'certificates') {
    return (ctx) {
      final repo = _examRepository(ctx);
      return openRecord(
        ctx,
        () async => (await repo.verifyCertificate(parts[2]))!,
        (cert) => showCertificateSheet(ctx, cert),
      );
    };
  }

  // --- Mentoring (`docs/mentoring/MENTORING_SIDES.md` §6.3) ---------------------------------------------------
  // The directory, on every filter a link names (P02, `MentorFilters.fromQuery`: the domain as `?expertise=` or the
  // older `?category=`, words, sort, certifications, languages, company, audience, free, budget, city, mode, experience
  // and top rated). Read from [shell] when the page asking sits above the Mentorship tab's controller (My Mentoring, a
  // pushed page).
  if (path == '/mentorship/mentors') {
    final filters = MentorFilters.fromQuery(q);
    return (ctx) => openMentorDirectory(
      ctx,
      shell: shell,
      filters: filters,
      category: filters.category,
      search: filters.search,
      city: filters.city,
    );
  }
  if (path == '/mentorship/my') {
    final place = mentoringPlaceOf(q);
    return (ctx) => openMentoringPlace(ctx, place);
  }
  if (path == '/mentorship/mentor-desk' || path == '/mentorship/desk') {
    return (ctx) => openMentoringPlace(ctx, const HubPlace());
  }
  // The mentoring certificates page (My Mentoring's ⋯), which Saathi's CPD and certificate answers link to (LB-5).
  if (path == '/mentorship/certificates') {
    return (ctx) => openMentoringPlace(ctx, const CertificatesPlace());
  }
  if (path == '/mentorship/cpd') {
    return (ctx) => AppShell.push<void>(
      ctx,
      (c) => GetInvolvedScreen(onBack: () => Navigator.of(c).pop(), onBell: () => openNotifications(c)),
    );
  }
  // The cohort organiser's two pages (LB-6, 10 Dec 2026): Open a Cohort, and one cohort's own page by its slug. Each
  // opener resolves once the member is back where they started, so My Mentoring's Cohorts tab reads its list again then.
  // The website has no `/mentorship/mentor/programmes` index page.
  if (parts.length == 4 && parts[0] == 'mentorship' && parts[1] == 'mentor' && parts[2] == 'programmes') {
    final slug = parts[3];
    return slug == 'new' ? (ctx) => openNewCohort(ctx) : (ctx) => openCohortManage(ctx, slug);
  }

  // --- Records, by id ----------------------------------------------------------------------------------------
  if (parts.length == 2) {
    switch (parts[0]) {
      case 'jobs':
        if (shell != null) return (ctx) => openJobById(shell, ctx, parts[1], referredBy: q['referredBy']);
      case 'community':
        if (shell != null && parts[1] != 'category') {
          return (ctx) => openPostBySlug(shell, ctx, parts[1], replyId: q['reply']);
        }
      case 'companies':
        if (shell != null) return (ctx) => openCompanyById(shell, parts[1], tab: insightsTabOf(q['tab']));
      case 'products':
        if (shell != null) return (ctx) => quietly(ctx, () => showProductPage(shell, parts[1]));
      case 'chapters':
        // `/chapters/apply` is the website's "Start or lead a chapter" form, not a chapter called "apply".
        if (parts[1] == 'apply') return null;
        return (ctx) => _openChapter(ctx, parts[1]);
      case 'councils':
        // A council's own page is native since 2 Nov 2026 (`council_screen.dart`: overview, events, leadership,
        // members, knowledge, updates; `?tab=` opens on one). Until then the app had no page per council, so this
        // opened the councils directory, and a joined card, its Meeting link and Manage all looked like the same
        // screen (the owner's report).
        // `/councils/propose` is the website's "Propose a council" form, not a council called "propose".
        if (parts[1] == 'propose') return null;
        return (ctx) => _openCouncil(ctx, parts[1], tab: q['tab']);
      case 'rfq':
        return (ctx) async => openRfqRecord(ctx, parts[1], owner: false, section: q['section']);
    }
  }
  // A company's careers page (`/companies/<id>/careers`), which the website moved into its page's Jobs tab (308).
  if (shell != null && parts.length == 3 && parts[0] == 'companies' && parts[2] == 'careers') {
    return (ctx) => openCompanyById(shell, parts[1], tab: InsightsTab.jobs);
  }
  // A sourcing project's page (`/manage/projects/<id>`), the app's own since 12 Nov 2026.
  if (parts.length == 3 && parts[0] == 'manage' && parts[1] == 'projects') {
    return (ctx) => openProjectById(ctx, parts[2]);
  }
  if (parts.length >= 2 && parts[0] == 'manage' && parts[1] == 'requirements' && parts.length == 3) {
    return (ctx) async => openRfqRecord(ctx, parts[2], owner: true, section: q['section'], bidId: q['bid']);
  }
  // A requirement's composer in edit mode (`/manage/requirements/<id>/edit`).
  if (parts.length == 4 && parts[0] == 'manage' && parts[1] == 'requirements' && parts[3] == 'edit') {
    return (ctx) => AppShell.push<void>(ctx, (c) => editRfqScreen(c, parts[2]));
  }
  // The supplier's page for a requirement (`/manage/bids/<id>`, the opportunity) from any link, as its notice opens it.
  if (parts.length == 3 && parts[0] == 'manage' && parts[1] == 'bids') {
    return (ctx) async => openRfqRecord(ctx, parts[2], owner: false, section: q['section']);
  }

  // --- Hiring ------------------------------------------------------------------------------------------------
  if (shell != null && parts.isNotEmpty && parts[0] == 'manage' && parts.length >= 2 && parts[1] == 'jobs') {
    HiringRoutes hiring() => hiringRoutesOf(shell, navigation: appJobsNavigation(shell));
    if (parts.length == 2) return (ctx) => hiring().jobs();
    // The website's page gates the composer on a company to post for (`NoCompany`); so does the app's.
    if (parts.length == 3 && parts[2] == 'new') {
      return (ctx) => openPostJob(shell, navigation: appJobsNavigation(shell));
    }
    if (parts.length == 3) return (ctx) => hiring().editJob(parts[2]);
    if (parts.length == 4 && parts[3] == 'edit') return (ctx) => hiring().editJob(parts[2]);
    // The website's pipeline page (JOBS-17), with `?applicant=` that applicant's page over it; `/applicants` stays an
    // alias for links already sent.
    if (parts.length == 4 && (parts[3] == 'pipeline' || parts[3] == 'applicants')) {
      final applicationId = q['applicant'];
      if (applicationId != null && applicationId.isNotEmpty) {
        return (ctx) => openApplicantOverPipeline(ctx, hiring(), parts[2], applicationId);
      }
      return (ctx) => hiring().applicants(parts[2]);
    }
  }
  // My Interviews (`/manage/interviews`, P06): the hiring team's and the interviewer's rounds.
  if (shell != null && parts.length == 2 && parts[0] == 'manage' && parts[1] == 'interviews') {
    return (ctx) => openMyInterviews(shell, navigation: appJobsNavigation(shell));
  }
  // The Hire dashboard (`/dashboard/hire`, P06) for the roles that hire or interview; anyone else goes Home, as
  // `/dashboard` does.
  if (shell != null && path == '/dashboard/hire') {
    final role = maybeAuth(shell)?.user?.role;
    if (role != null && _hireRoles.contains(role)) {
      return (ctx) => openHireDashboard(shell, navigation: appJobsNavigation(shell));
    }
    return tab(AppTab.home);
  }
  // The website's Career dashboard (`/dashboard/career`): the Career hub.
  if (shell != null && path == '/dashboard/career') {
    return (ctx) => careerRoutesOf(shell, navigation: appJobsNavigation(shell)).hub();
  }
  // An interview's page for its panel (`/manage/interviews/<id>`): the app's own since 4 Nov 2026. Opening it reads
  // what told the person about the round, as the website's page does (`useMarkSeen`).
  if (shell != null && parts.length == 3 && parts[0] == 'manage' && parts[1] == 'interviews') {
    return (ctx) => hiringRoutesOf(shell, navigation: appJobsNavigation(shell)).interview(
      parts[2],
      onOpened: (c) => unawaited(markNotificationsSeen(c, NotificationKinds.interviewPanel, parts[2])),
    );
  }
  return null;
}

/// A page under `/groups` as the groups feature's own screen (GROUPS.md §5.4), opened through its nav on [shell] (a
/// context below the groups' providers, on the app's one navigator, as a post opens through the timeline's), the nav
/// read only when the page is opened:
/// - `/groups[?tab=mine|requested|discover|invitations][&q=]`: the Groups page on that tab (`invitations`: My groups at
///   the invitations; words: Discover with them searched);
/// - `/groups/<slug>[?tab=about|manage|members]`: the group's page, then About, Manage or the members over it (the
///   page opens them once `viewer` allows; `posts` and anything else is the page alone);
/// - `/groups/<slug>/members`: the people page on the members (it reads the group itself);
/// - `/groups/<slug>/manage[?tab=<section>]`: Manage, then that section.
/// Null for any other path under `/groups` (the web view takes it).
SiteRouteOpener? _groupsPage(List<String> parts, Map<String, String> q, BuildContext shell) {
  GroupsNav nav() => shell.read<GroupsNav>();
  if (parts.length == 1) return (ctx) => openGroupsAt(shell, tab: q['tab'], search: q['q']);
  final slug = parts[1];
  if (slug.isEmpty) return null;
  if (parts.length == 2) return (ctx) => nav().openGroup(shell, slug, tab: GroupLegacyTab.fromTab(q['tab']));
  if (parts.length == 3 && parts[2] == 'members') {
    return (ctx) => nav().openPeople(shell, slug, list: GroupPeopleList.members);
  }
  if (parts.length == 3 && parts[2] == 'manage') {
    return (ctx) => nav().openManage(shell, slug, section: GroupManageSection.fromTab(q['tab']));
  }
  return null;
}

/// The Forums tab on one topic (`/community/c/<slug>`, the website's topic page): the topic the forum lists under that
/// slug, else one filed under the slug's own words (the board reads discussions by the slug either way).
Future<void> _openForumTopic(BuildContext ctx, BuildContext shell, String slug) async {
  final forums = shell.read<ForumsController>();
  AppShell.goToTab(ctx, AppTab.forums);
  ForumTopic? topic;
  try {
    final listed = forums.topics.isNotEmpty ? forums.topics : await forums.repository.topics();
    for (final t in listed) {
      if (t.slug == slug) topic = t;
    }
  } catch (_) {
    // The topic row reads itself again; the board still filters by the slug.
  }
  await forums.setTopic(topic ?? ForumTopic(id: '', name: topicWordsOf(slug), slug: slug));
}

/// A slug's words in Title Case ("fire-and-life-safety" → "Fire And Life Safety"), the name of a topic the forum's
/// list does not hold.
@visibleForTesting
String topicWordsOf(String slug) =>
    slug.split('-').where((w) => w.isNotEmpty).map((w) => '${w[0].toUpperCase()}${w.substring(1)}').join(' ');

/// A post's editor from a link (`/community/<slug>/edit`, the website's edit page): a discussion opens the forum's form
/// on it. A timeline post, which is edited in its own post box from its page's menu, and a post the reader may not
/// edit open the post's page.
Future<void> _editThread(BuildContext ctx, BuildContext shell, String slug) {
  final repository = shell.read<ForumsController>().repository;
  return openRecord<ForumThread>(ctx, () => repository.thread(slug), (thread) async {
    if (thread.card.kind == ThreadKind.post || !thread.canEdit) return openPostBySlug(shell, ctx, slug);
    await openComposer(ctx, repository: repository, editing: thread);
  });
}

/// The roles the Hire dashboard is for (`/dashboard/hire`): the hiring team and the interviewers.
const _hireRoles = {'RECRUITER', 'BRANCH_ADMIN', 'COMPANY_ADMIN', 'SUPER_ADMIN', 'HIRING_MANAGER'};

/// The supplier grid's filters a `/vendors?…` link names (the website's `hydrateFilters`: `q`, `cat`, `city`, `gst=1`,
/// `msme=1`); null for a link that names none, which opens the tab as it is.
MarketplaceFilters? _martFilters(Map<String, String> q) {
  final search = (q['q'] ?? '').trim();
  final categories = {
    for (final c in (q['cat'] ?? '').split(','))
      if (c.trim().isNotEmpty) c.trim(),
  };
  final city = (q['city'] ?? '').trim();
  final gst = q['gst'] == '1';
  final msme = q['msme'] == '1';
  if (search.isEmpty && categories.isEmpty && city.isEmpty && !gst && !msme) return null;
  return MarketplaceFilters(
    search: search,
    categories: categories,
    city: city.isEmpty ? null : city,
    gst: gst,
    msme: msme,
  );
}

/// A Marketplace page ([page]) pushed over whatever is open, on the Marketplace tab's own controller from [shell].
Future<void> _pushMart(BuildContext ctx, BuildContext shell, Widget page) {
  final market = shell.read<MarketplaceController>();
  final navigation = appMarketplaceNavigation(shell);
  return AppShell.push<void>(
    ctx,
    (_) => MarketplaceScope(
      navigation: navigation,
      links: const SystemMarketplaceLinks(),
      child: ChangeNotifierProvider<MarketplaceController>.value(value: market, child: page),
    ),
  );
}

/// One category's page (`/categories/<slug>`), found in the category tree; the category browser when no category
/// has that slug.
Future<void> _openCategory(BuildContext ctx, BuildContext shell, String slug) async {
  final market = shell.read<MarketplaceController>();
  CategoryNode? found;
  try {
    void look(List<CategoryNode> nodes) {
      for (final n in nodes) {
        if (found != null) return;
        if (n.slug == slug) {
          found = n;
          return;
        }
        look(n.children);
      }
    }

    look(await market.loadCategories());
  } catch (_) {
    // The browser reads the tree again itself.
  }
  if (!ctx.mounted) return;
  final node = found;
  await _pushMart(ctx, shell, node == null ? const CategoriesScreen() : CategoryPage(node: node));
}

/// A flash-card deck by its slug, found among the shelves (a list that takes none of the plan's places), opened on its
/// study screen; "no longer available" when no deck has that slug.
Future<void> _openDeck(BuildContext ctx, String slug) {
  final repository = AppConfig.demo ? DemoStudyRepository() : ApiStudyRepository(api: ctx.read<ApiClient>());
  return openRecord(
    ctx,
    () async => (await repository.topics()).firstWhere((t) => t.slug == slug && t.isDeck),
    (deck) => AppShell.push<void>(ctx, (_) => DeckStudyScreen.deck(repository: repository, deck: deck)),
  );
}

ExamRepository _examRepository(BuildContext ctx) =>
    AppConfig.demo ? DemoExamRepository() : ApiExamRepository(api: ctx.read<ApiClient>());

/// A chapter's page by its slug or id, with the hand-overs the Chapters screen gives it.
Future<void> _openChapter(BuildContext ctx, String idOrSlug) => openChapterPage(
  ctx,
  repository: AppConfig.demo ? DemoChaptersRepository() : ApiChaptersRepository(api: ctx.read<ApiClient>()),
  idOrSlug: idOrSlug,
  handoffs: ChapterHandoffs(
    onOpenEvent: (slugOrId) => openEventBySlug(ctx, slugOrId),
    onOpenVolunteer: (chapter) => AppShell.push<void>(ctx, (c) => getInvolvedScreen(c, chapter: chapter)),
    onBell: () => openNotifications(ctx),
    onOpenMember: (id) => openMemberProfile(ctx, id),
    onMessage: (id) => MessagingLauncher.withPerson(ctx, id),
    manage: chapterManageDoor(ctx),
    pageWrap: communityFrame,
  ),
);

/// A council's page by its slug or id, on the website's `?tab=` when it names one, with the hand-overs the
/// Councils board gives it.
Future<void> _openCouncil(BuildContext ctx, String idOrSlug, {String? tab}) => openCouncilPage(
  ctx,
  repository: AppConfig.demo ? DemoCouncilsRepository() : ApiCouncilsRepository(api: ctx.read<ApiClient>()),
  idOrSlug: idOrSlug,
  handoffs: appCouncilHandoffs(ctx),
  tab: tab,
);

/// The tracker's tab a `?tab=` names (`/career/applications?tab=offers`); the first tab otherwise.
ApplicationsTab? _applicationsTab(String? tab) => switch (tab) {
  'interviews' => ApplicationsTab.interviews,
  'offers' => ApplicationsTab.offers,
  'archived' => ApplicationsTab.archived,
  'all' => ApplicationsTab.all,
  'active' => ApplicationsTab.active,
  _ => null,
};

// --- Mentoring places (`docs/mentoring/MENTORING_SIDES.md` §6.3 and §10) ---------------------------------------------

/// Opens [place] over [context]: My Mentoring on its tab, or the certificates page. Every way into mentoring reads its
/// place through `mentoringPlaceOf` (`/mentorship/my`) or `deskPlaceOf` (`/mentorship/mentor`): a link ([appSitePage],
/// `inAppSiteRoute`), a notification (`appNotificationOpeners`, which hands its [providers]) and a workspace page.
Future<void> openMentoringPlace(
  BuildContext context,
  MentoringPlace place, {
  MentorshipLinks? links,
  BuildContext? providers,
}) => switch (place) {
  HubPlace() => openMyMentoring(context, place, links, providers),
  CertificatesPlace() => openCertificatesPage(context, links: links),
};

/// [place] as a page of a workspace (`workspacePage`): My Mentoring, built rather than pushed. Null for the
/// certificates page, which is only ever pushed.
Widget? mentoringPlaceScreen(
  BuildContext context,
  MentoringPlace place, {
  VoidCallback? onBack,
  MentorshipLinks? links,
}) => switch (place) {
  HubPlace() => MyMentoringPage(place: place, onBack: onBack, links: links),
  CertificatesPlace() => null,
};
