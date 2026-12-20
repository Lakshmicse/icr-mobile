import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'app_records.dart';
import 'app_screens.dart';
import 'app_search.dart' show openMentorProfile;
import 'app_site_pages.dart' show openMentoringPlace;
import 'features/account/companies/create_company_screen.dart';
import 'features/account/profile/my_profile_screen.dart' show profileSectionForTab;
import 'features/account/widgets/account_session.dart' show maybeAuth;
import 'features/workspaces/workspaces.dart' show isStaff;
import 'features/become_mentor/become_mentor_screen.dart';
import 'features/career/career_routes.dart';
import 'features/career/company_insights_controller.dart' show InsightsTab;
import 'features/career/company_insights_screen.dart' show openCompanyInsightsById;
import 'features/feed/feed_models.dart';
import 'features/groups/data/group_models.dart' show GroupLegacyTab, GroupManageSection, GroupPeopleList, GroupsTab;
import 'features/groups/groups_nav.dart';
import 'features/jobs/employer/applicant_detail_screen.dart';
import 'features/jobs/employer/hiring_routes.dart';
import 'features/jobs/job_detail_sheet.dart';
import 'features/jobs/jobs_controller.dart';
import 'features/jobs/jobs_navigation.dart';
import 'features/learning_assess/assess_models.dart' show PaperKind;
import 'features/learning_assess/open_group.dart';
import 'features/learning_hub/learning_doors.dart';
import 'features/learning_player/lesson_entry.dart' show openLessonPlayer;
import 'features/learning_workspace/course_workspace_screen.dart' show openCourseWorkspace;
import 'features/marketplace/catalog_pages.dart' show showProductPage;
import 'features/membership/membership_models.dart' show MembershipAudience;
import 'features/mentorship_my/hub/hub_model.dart' show deskPlaceOf, mentoringPlaceOf;
import 'features/mentorship_my/certificate_check.dart' show showMentoringCertificateCheck;
import 'features/mentorship_my/group_sessions_screen.dart';
import 'features/mentorship_my/hub/my_mentoring_page.dart' show openMenteeSessions, openMentorEngagements;
import 'features/mentorship_my/pairing_screen.dart';
import 'features/mentorship_my/sessions/more_pages.dart' show openCertificatesPage;
import 'features/mentorship_my/programmes_screen.dart';
import 'features/messaging/messaging_launcher.dart';
import 'features/network/my_network/my_network_controller.dart' show MyNetworkController;
import 'features/network/my_network/my_network_nav.dart' show MyNetworkNav, myNetworkPath;
import 'features/notifications/notification_router.dart';
import 'features/notifications/notification_seen.dart';
import 'features/notifications/notification_target.dart';
import 'features/notifications/notifications_screen.dart' show openNotifications;
import 'features/shell/app_shell.dart';
import 'features/shell/icr_bottom_nav.dart' show AppTab;
import 'features/site/blog_screens.dart' show openBlogPost, openBlogs;
import 'features/support/support_routes.dart' show openSupport, openSupportTicket;

/// The kinds [appNotificationOpeners] registers: each opens the app's own screen for its record. (The router has
/// three more built in: `conversation`, `messaging`, `notifications`; and the staff consoles open nothing.)
/// `test/notification_openers_test.dart` keeps this equal to the map's keys.
const appNotificationKinds = <String>{
  NotificationKinds.job,
  NotificationKinds.jobEdit,
  NotificationKinds.applicationEmployer,
  NotificationKinds.interviewPanel,
  NotificationKinds.applicationCandidate,
  NotificationKinds.jobAlert,
  NotificationKinds.career,
  NotificationKinds.companyPage,
  NotificationKinds.rfqOwner,
  NotificationKinds.rfqSupplier,
  NotificationKinds.rfqPublic,
  NotificationKinds.product,
  NotificationKinds.mentorshipPairing,
  NotificationKinds.mentorshipGroupSession,
  NotificationKinds.mentorshipProgramme,
  NotificationKinds.mentorshipMine,
  NotificationKinds.mentorshipCertificate,
  NotificationKinds.mentorPurchase,
  NotificationKinds.mentorDesk,
  NotificationKinds.mentorApplication,
  NotificationKinds.mentorProfile,
  NotificationKinds.mentorDirectory,
  NotificationKinds.learningAssessment,
  NotificationKinds.learningCourse,
  NotificationKinds.learningWorkspace,
  NotificationKinds.learningLesson,
  NotificationKinds.learningPartners,
  NotificationKinds.adminLearning,
  NotificationKinds.event,
  NotificationKinds.forumThread,
  NotificationKinds.forum,
  NotificationKinds.member,
  NotificationKinds.network,
  NotificationKinds.documents,
  NotificationKinds.profile,
  NotificationKinds.membershipPlans,
  NotificationKinds.membershipHistory,
  NotificationKinds.dashboard,
  NotificationKinds.accountCompanies,
  NotificationKinds.mentorshipCpd,
  NotificationKinds.blog,
  NotificationKinds.refer,
  NotificationKinds.advertise,
  NotificationKinds.team,
  NotificationKinds.supportTicket,
  NotificationKinds.support,
  NotificationKinds.group,
  NotificationKinds.groupManage,
  NotificationKinds.groupMembers,
  NotificationKinds.groups,
};

/// The ICR pages the app has no screen for: a tap opens the website's page in the app's web view, signed in
/// (never the phone's browser). `docs/NOTIFICATION_TARGETS.md` says why for each.
const notificationKindsInWebView = <String>{
  NotificationKinds.talentSearch,
  NotificationKinds.learningTeaching,
  NotificationKinds.teamInvite,
  NotificationKinds.companyWorkspace,
  NotificationKinds.articlesMine,
};

/// Where each kind of notification opens, in the app's own screens (`docs/NOTIFICATION_TARGETS.md` lists every
/// kind and what it opens, or why it opens the website's page in the app's web view, or nothing).
///
/// [shell] is a context below the signed-in app's providers (`JobsController`, `TimelineController`,
/// `MarketplaceController`…): the notifications list is a pushed route, above them, so an opener reads the
/// providers from [shell] and pushes over the context it was handed. A record that is read by id
/// (`_record`) shows a spinner while it loads and "This is no longer available." when it cannot be read.
Map<String, NotificationOpener> appNotificationOpeners({required BuildContext shell, required FeedAuthor viewer}) {
  JobsController jobs() => shell.read<JobsController>();
  JobsNavigation navigation() => appJobsNavigation(shell);
  CareerRoutes career() => careerRoutesOf(shell, navigation: navigation());
  HiringRoutes hiring() => hiringRoutesOf(shell, navigation: navigation());

  /// The openers that need one id from the page; one without it passes (the web view takes the page).
  NotificationOpener withId(String key, void Function(BuildContext ctx, String id, NotificationTarget t) open) =>
      (ctx, t) {
        final id = t[key];
        if (id == null) return false;
        open(ctx, id, t);
        return true;
      };

  NotificationOpener plain(void Function(BuildContext ctx, NotificationTarget t) open) => (ctx, t) {
    open(ctx, t);
    return true;
  };

  /// A page of the website that the app draws itself: the same opener a link to it would take.
  NotificationOpener site(String path) => plain((ctx, t) {
    final open = inAppSiteRoute(Uri.parse(path), viewer: viewer, shell: shell);
    if (open != null) unawaited(open(ctx));
  });

  /// [site] with the options the notification's page carried (`?tab=requests`, `?focus=invitations`): only the
  /// [keys] it named, so the screen opens where the website's page does.
  NotificationOpener siteWith(String path, List<String> keys) => plain((ctx, t) {
    final query = {
      for (final key in keys)
        if (t[key] != null) key: t[key]!,
    };
    final open = inAppSiteRoute(
      Uri(path: path, queryParameters: query.isEmpty ? null : query),
      viewer: viewer,
      shell: shell,
    );
    if (open != null) unawaited(open(ctx));
  });

  return {
    // --- Jobs and hiring -----------------------------------------------------------------------------------
    NotificationKinds.job: withId(
      'jobId',
      (ctx, id, t) => openRecord(
        ctx,
        () => jobs().repository.detail(id),
        (job) => showJobDetail(
          ctx,
          job,
          repository: jobs().repository,
          links: jobs().links,
          navigation: navigation(),
          onChanged: jobs().update,
          onApplied: jobs().applied,
          onHidden: jobs().hidden,
          // The member who shared the job (`?referredBy=`), credited if the reader applies (JOBS-14).
          referredBy: t['referredBy'],
        ),
      ),
    ),
    NotificationKinds.jobEdit: withId('jobId', (ctx, id, t) => unawaited(hiring().editJob(id))),
    // The job's applicants; with `?applicant=` that applicant's page over them, as the website opens the drawer on
    // the job's pipeline.
    NotificationKinds.applicationEmployer: withId('jobId', (ctx, id, t) {
      final applicationId = t['applicationId'];
      if (applicationId == null) {
        unawaited(hiring().applicants(id));
      } else {
        unawaited(openApplicantOverPipeline(ctx, hiring(), id, applicationId));
      }
    }),
    // The panel's page for the round, as the website's `/manage/interviews/:id` (it was that page in a web view
    // until 4 Nov 2026). Opening it reads every notification about the round, as the website's page does.
    NotificationKinds.interviewPanel: withId(
      'interviewId',
      (ctx, id, t) => unawaited(
        hiring().interview(
          id,
          onOpened: (c) => unawaited(markNotificationsSeen(c, NotificationKinds.interviewPanel, id)),
        ),
      ),
    ),
    NotificationKinds.applicationCandidate: withId(
      'applicationId',
      (ctx, id, t) => openRecord(ctx, () => careerRepositoryOf(shell).application(id), (app) {
        // Every stage move and interview told about this application is read once it is open.
        _seen(ctx, NotificationKinds.applicationCandidate, id);
        return career().application(app);
      }),
    ),
    // On the saved search it names (`?search=`), its matches open, as the website's page opens it.
    NotificationKinds.jobAlert: plain((ctx, t) => unawaited(career().alerts(openId: t['searchId']))),
    NotificationKinds.career: plain((ctx, t) => unawaited(career().hub())),
    // On the tab the link names (`?tab=services|products|jobs|people|reviews`), as the website's page opens on it.
    NotificationKinds.companyPage: withId(
      'companyId',
      (ctx, id, t) => unawaited(
        openCompanyInsightsById(shell, companyId: id, jobs: jobs().repository, tab: insightsTabOf(t['tab'])),
      ),
    ),

    // --- Requirements, enquiries and bids ------------------------------------------------------------------
    NotificationKinds.rfqOwner: withId(
      'rfqId',
      (ctx, id, t) => openRfqRecord(ctx, id, owner: true, section: t['section'], bidId: t['bidId']),
    ),
    NotificationKinds.rfqSupplier: withId(
      'rfqId',
      (ctx, id, t) => openRfqRecord(ctx, id, owner: false, section: t['section']),
    ),
    NotificationKinds.rfqPublic: withId(
      'rfqId',
      (ctx, id, t) => openRfqRecord(ctx, id, owner: false, section: t['section']),
    ),
    NotificationKinds.product: withId(
      'productId',
      (ctx, id, t) => unawaited(quietly(ctx, () => showProductPage(shell, id))),
    ),

    // --- The partner institute's console ------------------------------------------------------------------
    // Its enquiries (`/admin/learning/enquiries?lead=`) are the app's own list since 7 Nov 2026, opened on the one
    // the row is about (the owner's tap on "New enquiry about CSF" was told "staff tools"). The console's other
    // sections are still the website's staff pages, which the app does not draw.
    NotificationKinds.adminLearning: (ctx, t) {
      final section = t['section'];
      if (section == 'enquiries') {
        unawaited(openPartnerEnquiries(ctx, focusId: t['leadId']));
        return true;
      }
      // The rest of the partner institute's console: a course's review decision (no section), its batches and its
      // enrolments. ICR's own Learning Center (and its other sections) is a staff console the app does not have.
      final user = maybeAuth(ctx)?.user;
      final institute = user != null && (!isStaff(user) || user.role == 'PARTNER_ADMIN');
      if (!institute) return NotificationRouter.staffOnly(ctx);
      switch (section) {
        case null:
        case 'courses':
          unawaited(openPartnerCourses(ctx));
          return true;
        case 'batches':
          unawaited(openPartnerBatches(ctx, courseId: t['courseId']));
          return true;
        case 'enrolments':
          unawaited(openPartnerEnrolments(ctx, courseId: t['courseId']));
          return true;
      }
      return NotificationRouter.staffOnly(ctx);
    },

    // --- Mentorship ----------------------------------------------------------------------------------------
    NotificationKinds.mentorshipPairing: withId('mentorshipId', (ctx, id, t) {
      _seen(ctx, NotificationKinds.mentorshipPairing, id);
      unawaited(openPairing(ctx, id));
    }),
    NotificationKinds.mentorshipGroupSession: withId('sessionId', (ctx, id, t) {
      _seen(ctx, NotificationKinds.mentorshipGroupSession, id);
      unawaited(openGroupSession(ctx, id));
    }),
    NotificationKinds.mentorshipProgramme: withId('slug', (ctx, id, t) => unawaited(openProgramme(ctx, id))),
    // My Mentoring (`docs/mentoring/MENTORING_SIDES.md` §6.4 and §10), as `/mentorship/my` reads its link:
    // `?tab=purchases` Mentoring Sessions on the sub-tab that lists the purchase (Mentors with none), `requests` and
    // `goals` its sub-tabs, `calendar` the Calendar, `reports` Reports (the concern a notice names ringed); with no
    // tab, Overview.
    // Each reads the links and the Mentorship tab's controller from [shell] (the page is pushed above them), so Find
    // a Mentor on it opens the directory (SH-1).
    NotificationKinds.mentorshipMine: plain(
      (ctx, t) => unawaited(
        openMentoringPlace(
          ctx,
          providers: shell,
          mentoringPlaceOf({
            for (final (param, key) in const [
              ('tab', 'tab'),
              ('purchase', 'purchaseId'),
              ('sub', 'sub'),
              ('concern', 'concernId'),
            ])
              if (t[key] != null) param: t[key]!,
          }),
        ),
      ),
    ),
    // The certificate's own page (the website's public `/mentorship/certificates/:id`: valid, whose, for what, when),
    // the app's sheet since 4 Nov 2026; the certificates list when the link names none.
    NotificationKinds.mentorshipCertificate: (ctx, t) {
      final id = t['certificateId'];
      if (id == null) {
        unawaited(openCertificatesPage(ctx));
      } else {
        unawaited(showMentoringCertificateCheck(ctx, id));
      }
      return true;
    },
    // A sale opens My Mentoring on Mentor Engagements, on the sub-tab that lists it, ringed; a bought 1:1 on Mentoring
    // Sessions, on its sub-tab, ringed.
    NotificationKinds.mentorPurchase: plain((ctx, t) {
      final id = t['purchaseId'];
      _seen(ctx, NotificationKinds.mentorPurchase, id);
      if (t['side'] == 'seller') {
        unawaited(openMentorEngagements(ctx, focusId: id, providers: shell));
      } else {
        unawaited(openMenteeSessions(ctx, focusPurchaseId: id, providers: shell));
      }
    }),
    // The mentor's pages (§6.4 and §10), as `/mentorship/mentor` reads its link: `work` Mentor Engagements (`focus`
    // opens the sub-tab that lists the record, ringed: a new request to be mentored is on Requests; `lane=plans`
    // Mentees), `sales` Earnings, `services|plans` Offerings, `cohorts` Cohorts, `settings` Settings, no tab Overview.
    NotificationKinds.mentorDesk: plain(
      (ctx, t) => unawaited(
        openMentoringPlace(
          ctx,
          providers: shell,
          deskPlaceOf({
            for (final (param, key) in const [
              ('tab', 'tab'),
              ('lane', 'lane'),
              ('focus', 'focusId'),
              ('sub', 'sub'),
              ('section', 'section'),
            ])
              if (t[key] != null) param: t[key]!,
          }),
        ),
      ),
    ),
    NotificationKinds.mentorApplication: plain((ctx, t) => unawaited(openBecomeMentor(ctx))),
    NotificationKinds.mentorProfile: withId('mentorProfileId', (ctx, id, t) => unawaited(openMentorProfile(ctx, id))),
    NotificationKinds.mentorDirectory: plain((ctx, t) => unawaited(openMentorDirectory(ctx, shell: shell))),

    // --- Learning, events, community -----------------------------------------------------------------------
    // "You enrolled into AEE CBCP – Level": the programme's own page (levels, plan, credits), not the landing.
    NotificationKinds.learningAssessment: (ctx, t) {
      final code = t['courseCode'];
      if (code == null) {
        unawaited(pushLearningPage<void>(ctx, const LearningRoutes().assessment));
      } else {
        unawaited(openPaperGroup(ctx, PaperKind.assessment, code));
      }
      return true;
    },
    NotificationKinds.learningCourse: withId('code', (ctx, code, t) => openCourseByCode(ctx, code)),
    // The learner's own course page (P13), on the tab the link names; it gives way to the course's page for someone
    // with no confirmed place, and to the lessons for a recorded course.
    NotificationKinds.learningWorkspace: withId(
      'code',
      (ctx, code, t) => unawaited(openCourseWorkspace(ctx, code, tab: t['tab'])),
    ),
    // A recorded course's lesson (P12): the lesson player.
    NotificationKinds.learningLesson: (ctx, t) {
      final code = t['code'];
      final lessonId = t['lessonId'];
      if (code == null || lessonId == null) return false;
      unawaited(openLessonPlayer(ctx, code: code, lessonId: lessonId));
      return true;
    },
    // `?apply=1` is the institute application; the page itself is the Learning tab's Partner Courses.
    NotificationKinds.learningPartners: (ctx, t) {
      if (t['apply'] != null) return site('/learning/partners?apply=1')(ctx, t);
      AppShell.goToTab(ctx, AppTab.learning);
      return true;
    },
    NotificationKinds.event: (ctx, t) {
      final id = t['slug'] ?? t['eventId'];
      if (id == null) return false;
      unawaited(openEventBySlug(ctx, id));
      return true;
    },
    // A post's page for a timeline post, the discussion page for any other kind (HOME_TIMELINE.md §1.11).
    NotificationKinds.forumThread: withId(
      'slug',
      (ctx, slug, t) => unawaited(openPostBySlug(shell, ctx, slug, replyId: t['replyId'])),
    ),
    NotificationKinds.forum: plain((ctx, t) => AppShell.goToTab(ctx, AppTab.forums)),
    NotificationKinds.member: withId('userId', (ctx, id, t) => unawaited(openMemberProfile(ctx, id))),
    // An invitation to connect opens the Invitation manager on it (marked, its notice read), Sent when the link says
    // so; any other network notice the view its link names, else the My Network tab (NETWORK.md D12, D13). The badge
    // and the invitations are read again, since the notice may be about one that just arrived (D11). "Accepted your
    // invitation" is a `member` notice: the accepter's profile.
    NotificationKinds.network: (ctx, t) {
      MyNetworkController.current?.noteNetworkNotice();
      if (t['tab'] == 'invitations' || t['invitationId'] != null) {
        unawaited(MyNetworkNav.openInvitationManager(ctx, sent: t['direction'] == 'sent', focusId: t['invitationId']));
        return true;
      }
      return MyNetworkNav.openPath(ctx, Uri.parse(myNetworkPath(tab: t['tab'], followers: t['list'] == 'followers')));
    },
    NotificationKinds.documents: plain(
      (ctx, t) => unawaited(inAppSiteRoute(Uri.parse('/documents'), viewer: viewer)?.call(ctx)),
    ),

    // --- The person, plans, home ---------------------------------------------------------------------------
    NotificationKinds.profile: plain(
      (ctx, t) => unawaited(openMyProfile(ctx, section: profileSectionForTab(t['tab']))),
    ),
    NotificationKinds.membershipPlans: plain((ctx, t) => unawaited(openMembership(ctx, audience: _audienceOf(t)))),
    NotificationKinds.membershipHistory: plain(
      (ctx, t) => unawaited(openMembershipHistory(ctx, audience: _audienceOf(t))),
    ),
    NotificationKinds.dashboard: plain((ctx, t) => AppShell.goToTab(ctx, AppTab.home)),

    // --- Pages the app draws itself (`lib/app_site_pages.dart`) --------------------------------------------
    // "{company} wants you on its team" (`?focus=invitations`) lands on the places waiting for the person.
    NotificationKinds.accountCompanies: siteWith('/account/companies', const ['focus']),
    // The company's team, opened on the tab the link names (`?tab=requests`: someone asked to join).
    NotificationKinds.team: siteWith('/manage/team', const ['tab']),
    // The help desk. A request opens its thread and reads the notifications about it, as the website's page does.
    NotificationKinds.supportTicket: withId('ticketId', (ctx, id, t) {
      unawaited(
        openSupportTicket(
          ctx,
          id,
          onOpened: (c) => unawaited(markNotificationsSeen(c, NotificationKinds.supportTicket, id)),
        ),
      );
    }),
    NotificationKinds.support: plain((ctx, t) => unawaited(openSupport(ctx))),
    NotificationKinds.mentorshipCpd: site('/mentorship/cpd'),
    NotificationKinds.refer: site('/refer'),
    NotificationKinds.advertise: site('/advertise'),
    NotificationKinds.blog: (ctx, t) {
      final slug = t['slug'];
      unawaited(slug == null ? openBlogs(ctx) : openBlogPost(ctx, slug));
      return true;
    },

    // --- Member groups (GROUPS.md §5.5) ---------------------------------------------------------------------------
    // Each opens the groups feature's own screen on the shell's context (the app's one navigator, below the groups'
    // providers), its nav read only when the notice is opened. Opening a group's page reads none of its notices: the
    // website's group pages do not either (decision 63).
    NotificationKinds.group: withId(
      'slug',
      (ctx, slug, t) => unawaited(_groupsNav(shell).openGroup(shell, slug, tab: GroupLegacyTab.fromTab(t['tab']))),
    ),
    NotificationKinds.groupManage: withId(
      'slug',
      (ctx, slug, t) =>
          unawaited(_groupsNav(shell).openManage(shell, slug, section: GroupManageSection.fromTab(t['tab']))),
    ),
    NotificationKinds.groupMembers: withId(
      'slug',
      (ctx, slug, t) => unawaited(_groupsNav(shell).openPeople(shell, slug, list: GroupPeopleList.members)),
    ),
    NotificationKinds.groups: plain((ctx, t) => unawaited(openGroupsAt(shell, tab: t['tab'], search: t['q']))),
  };
}

/// The groups feature's ways in, read from the shell when a group notice or link is opened (never while the openers
/// are built: a shell without the groups' providers, a test's, still builds its map).
GroupsNav _groupsNav(BuildContext shell) => shell.read<GroupsNav>();

/// The Groups page as a `/groups?tab=&q=` page names it (GROUPS.md §5.4): `tab=requested` or `discover` opens that tab,
/// `invitations` My groups scrolled to the invitations, and words (`q`) Discover with them searched.
Future<void> openGroupsAt(BuildContext shell, {String? tab, String? search}) {
  final words = search?.trim();
  final searching = words != null && words.isNotEmpty;
  return _groupsNav(shell).openGroups(
    shell,
    tab: searching ? GroupsTab.discover : GroupsTab.fromTab(tab),
    search: searching ? words : null,
    showInvitations: tab == 'invitations',
  );
}

/// The signed-in app on screen, for something made in [made] and used later: [made] while it belongs to that app, above
/// its bell's host (`_Home`'s shell context) or below it (a tab), else the app a company switch has built since
/// (`NotificationRouter.home`, below every provider of that app, as a notification opened across a switch uses it). A
/// switch builds the app again under a page that stays open (a Hire page's Switch, a notification for another
/// company), and the previous app stays mounted under that page until it closes, with the previous company's
/// controllers and shell.
BuildContext appOnScreen(BuildContext made) {
  final home = NotificationRouter.current?.home;
  if (home == null || !home.mounted || identical(home, made)) return made;
  if (!made.mounted) return home;
  var same = false;
  home.visitAncestorElements((e) => !(same = identical(e, made)));
  if (!same) made.visitAncestorElements((e) => !(same = identical(e, home)));
  return same ? made : home;
}

/// The Jobs area's hand-overs: the Jobs tab's own, which ride on every page the tab opens (My Jobs' My Applications,
/// Saved Jobs, the career hub), and those of a job or a career screen opened from outside it (a notification, a link, a
/// menu row). [made] is where they were made: the tab, whose bell keeps the tab's counts, or the shell's context. Each
/// opens from the app on screen when it is used ([appOnScreen]), not from the one it was made in: after a company
/// switch under such a page, Find Similar Jobs searched the previous company's Jobs tab, which then faded out with its
/// app (until 18 Dec 2026).
JobsNavigation appJobsNavigation(BuildContext made) {
  BuildContext app() => appOnScreen(made);

  return JobsNavigation(
    onBell: () => openNotifications(app()),
    onOpenConversation: (id) => MessagingLauncher.openConversation(app(), id),
    onOpenProfile: (id) => openMemberProfile(app(), id),
    onEditProfile: () => openMyProfile(app()),
    onOpenCompany: (id) {
      final at = app();
      unawaited(openCompanyInsightsById(at, companyId: id, jobs: at.read<JobsController>().repository));
    },
    onFindJobs: (query) {
      final at = app();
      AppShell.goToTab(at, AppTab.jobs);
      if (query != null) at.read<JobsController>().setSearch(query);
    },
    onCreateCompany: () => AppShell.push<void>(app(), (c) => CreateCompanyScreen.routed(c)),
    onDemonstrateSkills: () => AppShell.goToTab(app(), AppTab.learning),
  );
}

/// Reads whatever else told the person about the record that was just opened (the website's `useMarkSeen`, which its
/// record pages call): the row they tapped is read already, its siblings are read here and the bell follows.
void _seen(BuildContext ctx, String kind, String? id) {
  if (id != null) unawaited(markNotificationsSeen(ctx, kind, id));
}

/// One applicant, as the website opens them in the job's pipeline drawer (`/manage/jobs/<id>/pipeline?applicant=`, from
/// a link or a notice): the job's applicants underneath (Back lands there), the applicant's page over it. An applicant
/// that cannot be read leaves the pipeline showing, and says so.
Future<void> openApplicantOverPipeline(
  BuildContext ctx,
  HiringRoutes hiring,
  String jobId,
  String applicationId,
) async {
  unawaited(hiring.applicants(jobId));
  await openRecord(ctx, () => hiring.repository.applicant(applicationId), (detail) {
    _seen(ctx, NotificationKinds.applicationEmployer, applicationId);
    return Navigator.of(ctx).push<void>(
      MaterialPageRoute(
        builder: (_) => ApplicantDetailScreen(
          repository: hiring.repository,
          applicant: detail.applicant,
          jobTitle: detail.jobTitle,
          links: hiring.links,
          navigation: hiring.navigation,
          clock: hiring.clock,
        ),
      ),
    );
  });
}

/// A company page's tab (`?tab=`): an unknown or retired one (salaries, interviews, credentials) opens Overview, as on
/// the website.
InsightsTab insightsTabOf(String? tab) => switch (tab) {
  'services' => InsightsTab.services,
  'products' => InsightsTab.products,
  'jobs' => InsightsTab.jobs,
  'people' => InsightsTab.people,
  'reviews' => InsightsTab.reviews,
  _ => InsightsTab.overview,
};

/// The ladder a membership notification names: `?audience=` as the API key, or the plans page's slug.
MembershipAudience? _audienceOf(NotificationTarget t) =>
    MembershipAudience.fromApi(t['audience']) ?? MembershipAudience.fromSlug(t['slug'] ?? t['audience']);
