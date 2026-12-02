import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'app_screens.dart';
import 'core/api/api_client.dart';
import 'core/auth/auth_controller.dart';
import 'core/auth/session_user.dart';
import 'core/auth/token_store.dart';
import 'core/config.dart';
import 'core/theme/app_theme.dart';
import 'app_notifications.dart';
import 'app_search.dart' show appSearchEnvironment;
import 'app_workspaces.dart';
import 'core/util/app_actions.dart';
import 'core/util/links.dart' show SiteRoutes, openSitePage;
import 'core/util/screen_trail.dart';
import 'core/widgets/tablet_frame.dart';
import 'features/auth/auth_palette.dart';
import 'features/auth/sign_in_screen.dart';
import 'features/feed/api_feed_repository.dart';
import 'features/feed/demo_feed_repository.dart';
import 'features/feed/feed_controller.dart';
import 'features/feed/feed_models.dart';
import 'features/feed/session_viewer.dart';
import 'features/forum/forum_callbacks.dart';
import 'features/forum/forums_controller.dart';
import 'features/forum/forums_screen.dart';
import 'features/jobs/api_jobs_repository.dart';
import 'features/jobs/jobs_navigation.dart';
import 'features/jobs/demo_jobs_repository.dart';
import 'features/jobs/jobs_controller.dart';
import 'features/jobs/jobs_screen.dart';
import 'features/learning_hub/learning_hub_screen.dart';
import 'features/marketplace/api_marketplace_repository.dart';
import 'features/marketplace/demo_marketplace_repository.dart';
import 'features/marketplace/marketplace_controller.dart';
import 'features/marketplace/marketplace_screen.dart';
import 'features/account/companies/create_company_screen.dart';
import 'features/assistant/assistant_controller.dart';
import 'features/assistant/open_assistant.dart' show assistantControllerFor;
import 'features/become_mentor/become_mentor_screen.dart';
import 'features/career/company_insights_screen.dart' show openCompanyInsightsById;
import 'features/shell/icr_bottom_nav.dart' show AppTab;
import 'features/mentorship_my/mentoring_links.dart' show MentorshipLinks;
import 'features/mentorship_my/programmes_screen.dart';
import 'features/mentorship_my/session_join_source.dart';
import 'features/messaging/messaging_launcher.dart';
import 'features/rfq/rfq_navigation.dart';
import 'features/mentor_profile/mentor_profile_screen.dart';
import 'features/mentorship/api_mentorship_repository.dart';
import 'features/mentorship/demo_mentorship_repository.dart';
import 'features/mentorship/mentorship_controller.dart';
import 'features/mentorship/find_mentors_screen.dart' show FindMentorsScreen;
import 'features/notifications/notification_router.dart';
import 'features/notifications/notifications_bell.dart';
import 'features/notifications/notifications_screen.dart' show openNotifications;
import 'features/profile/profile_drawer.dart';
import 'features/profile/profile_drawer_data.dart';
import 'features/search/search_screen.dart' show SearchEnvironment, openGlobalSearch;
import 'features/shell/app_shell.dart';
import 'features/timeline/composer/composer_environment.dart' show ComposerDrafts;
import 'features/timeline/composer/post_composer.dart' show openPostComposer;
import 'features/timeline/data/api_timeline_repository.dart';
import 'features/timeline/data/demo_timeline_repository.dart';
import 'features/timeline/timeline_controller.dart';
import 'features/timeline/timeline_nav.dart';
import 'features/timeline/timeline_scope.dart';
import 'features/timeline/timeline_screen.dart';
import 'features/workspaces/role_workspaces.dart';
import 'features/web/open_in_app_web.dart';

class IcrApp extends StatelessWidget {
  const IcrApp({super.key, this.tokens});

  final TokenStore? tokens;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider<TokenStore>(create: (_) => tokens ?? TokenStore()),
        Provider<ApiClient>(create: (c) => ApiClient(tokens: c.read<TokenStore>())),
        ChangeNotifierProvider<AuthController>(
          create: (c) => AuthController(api: c.read<ApiClient>(), tokens: c.read<TokenStore>())..restore(),
        ),
        // One conversation with Saathi for as long as the app runs, wherever it is opened from.
        ChangeNotifierProvider<AssistantController>(create: assistantControllerFor),
      ],
      child: MaterialApp(
        title: 'ICR',
        debugShowCheckedModeBanner: false,
        theme: buildAppTheme(),
        // Android ends an app in the background when another needs the memory; with a saved state the app comes back
        // on the tab and screen the person left (`AppShell.restorationId`), not on Home. `ScreenTrail` knows the screen.
        restorationScopeId: 'icr',
        navigatorObservers: [ScreenTrail.instance],
        // A wide window (a tablet sideways) gets the website's centred page frame around everything, dialogs and
        // sheets included, since the frame sits around the navigator.
        builder: (context, child) => TabletFrame(child: child!),
        home: const _SessionGate(),
      ),
    );
  }
}

/// Sign-in until there is a session, then Home.
class _SessionGate extends StatelessWidget {
  const _SessionGate();

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();
    if (auth.status != SessionStatus.signedIn) {
      // Signed out, a link to the website has only the legal pages to open in the app (sign-up's consent line);
      // the rest stays with the phone, and a resolver left over from a session that ended is not kept.
      SiteRoutes.resolver = signedOutSiteRoute;
      SiteRoutes.webView = null;
      // A post left half-written in the post box is the member's own; the next person to sign in on this phone must
      // not find it (drafts are kept in memory per member until the app closes).
      ComposerDrafts.clearAll();
    }
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 250),
      child: switch (auth.status) {
        SessionStatus.unknown => const _Splash(),
        SessionStatus.signedOut => const SignInScreen(key: ValueKey('sign-in')),
        // Keyed on the company too: switching company (the profile menu, My companies) builds the whole app again,
        // so no tab keeps the previous company's feed, jobs or requirements.
        SessionStatus.signedIn => _Home(
          key: ValueKey('home-${auth.user?.id}-${auth.user?.companyId}'),
          user: auth.user,
        ),
      },
    );
  }
}

class _Home extends StatelessWidget {
  const _Home({super.key, required this.user});

  final SessionUser? user;

  FeedAuthor get _viewer => viewerOf(user);

  /// A mentor's profile, over whatever screen asked for it. It draws its own
  /// action bar, so it has no tab bar.
  /// The Mentorship tab's website hand-overs that the app now has screens for.
  Future<void> _openMentorshipPath(BuildContext context, String path) {
    switch (path) {
      case '/notifications':
        return openNotifications(context);
      case '/become-a-mentor':
        return openBecomeMentor(context);
      case '/mentorship/programmes':
        return openProgrammes(context, onBecomeMentor: (c) => openBecomeMentor(c));
      default:
        return openSitePage(context, path);
    }
  }

  /// What needs the providers: the notification openers, and the website links that open a record by its id
  /// (a job, a discussion, a company…) the same way, through [shell].
  Map<String, NotificationOpener> _wireShell(BuildContext shell) {
    SiteRoutes.resolver = (uri) => inAppSiteRoute(uri, viewer: _viewer, shell: shell);
    return appNotificationOpeners(shell: shell, viewer: _viewer);
  }

  /// The timeline's ways out (HOME_TIMELINE.md §5.2): the app's own member and company screens; every other opener is
  /// `TimelineNav.app`'s (the site router, Messages, the player, the bell, search, the drawer, the tabs). [providers]
  /// is a context below the tabs' controllers, which a sheet built on the root navigator cannot read itself.
  TimelineNav _timelineNav(BuildContext providers) => TimelineNav.app(
    openProfile: openMemberProfile,
    openCompany: (ctx, id) =>
        openCompanyInsightsById(ctx, companyId: id, jobs: providers.read<JobsController>().repository),
  );

  /// The header's "+" on every tab (Home, Learning, Mentorship): LinkedIn's post box (HOME_TIMELINE.md §1.12). It
  /// reads the timeline's controller from where it is opened, or from [shell] when that is a page above the shell's
  /// scope (a pushed screen with the shared header).
  Future<void> _composePost(BuildContext ctx, BuildContext shell) async {
    final scoped = ctx.mounted && ctx.findAncestorWidgetOfExactType<TimelineScope>() != null;
    await openPostComposer(scoped ? ctx : shell);
  }

  void _openMentor(BuildContext context, String mentorId) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (route) => mentorProfileRoute(route, mentorId)));
  }

  @override
  Widget build(BuildContext context) {
    final screens = inAppScreens(viewer: _viewer);
    // Every hand-off to the website asks this first, so "See plans" or a bell
    // deep in a feature opens the app's own screen for that page.
    SiteRoutes.resolver = (uri) => inAppSiteRoute(uri, viewer: _viewer);
    // The shared header's Messages (Home, Learning and Mentorship all show it); its "+" is set below the timeline's
    // scope, which it opens the post box in.
    AppActions.openMessages = (ctx) => MessagingLauncher.openInbox(ctx);
    // A thread's Join reads its session's call from the mentoring record (the booking, the pairing, the group).
    MessagingLauncher.sessionJoin = (ctx, about) => loadSessionJoin(ctx, about);
    // A page the app has no screen for opens in its web view, signed in, rather than the browser.
    SiteRoutes.webView = (ctx, uri) => openInAppWeb(ctx, uri);
    // The header's search field opens the global search: people, jobs, courses, mentors, suppliers, events,
    // discussions, documents and the app's own features.
    AppActions.openSearch = openGlobalSearch;
    SearchEnvironment.current = appSearchEnvironment(viewer: _viewer);

    // One controller per tab, above the shell, so a sheet opened from a tab can
    // read its tab's controller and a tab keeps its state while another is open.
    return MultiProvider(
      providers: [
        Provider<MentorshipLinks>.value(value: appMentorshipLinks),
        // The forum as the rest of the app reads it (the Forums tab, search, deep links, notification openers, the
        // workspaces). Home no longer lists `/forum/threads`, so nothing is read here at sign-in.
        ChangeNotifierProvider<FeedController>(
          create: (c) => FeedController(
            AppConfig.demoFeed ? DemoFeedRepository() : ApiFeedRepository(api: c.read<ApiClient>(), viewerId: user?.id),
          ),
        ),
        // Home's timeline, one per signed-in member and company (`_Home` is keyed on both), disposed with them. It
        // shares the app's forum, whose list of whom the reader follows the rest of the app keeps current. It reads
        // page 1 at once but counts itself off screen until `TimelineScreen` says it shows (the shell may come back
        // on another tab), so nothing is polled for a Home nobody has opened.
        ChangeNotifierProvider<TimelineController>(
          create: (c) =>
              TimelineController(
                  AppConfig.demoFeed
                      ? DemoTimelineRepository()
                      : ApiTimelineRepository(
                          api: c.read<ApiClient>(),
                          viewerId: user?.id,
                          forum: c.read<FeedController>().repository.forum,
                        ),
                )
                ..setVisible(false)
                ..start(),
        ),
        // The Forums tab's list, held here above the tabs. Held, not
        // listened to (an InheritedProvider, not a ChangeNotifierProvider): the tab listens to it itself, and starts
        // it while it is being built, when a provider's own listener must not be told.
        InheritedProvider<ForumsController>(
          create: (c) => ForumsController(c.read<FeedController>().repository.forum),
          dispose: (_, forums) => forums.dispose(),
        ),
        ChangeNotifierProvider<ProfileDrawerController>(
          create: (c) => AppConfig.demoFeed
              ? ProfileDrawerController.demo()
              : ProfileDrawerController.live(
                  api: c.read<ApiClient>(),
                  session: c.read<AuthController>(),
                  userId: user?.id ?? '',
                  seed: ProfileDrawerData(
                    name: user?.fullName ?? 'You',
                    photoUrl: AppConfig.absoluteUrl(user?.avatarUrl),
                    verified: user?.emailVerified ?? false,
                  ),
                ),
        ),
        ChangeNotifierProvider<MentorshipController>(
          create: (c) => MentorshipController(
            AppConfig.demo ? DemoMentorshipRepository() : ApiMentorshipRepository(api: c.read<ApiClient>()),
          ),
        ),
        ChangeNotifierProvider<JobsController>(
          create: (c) =>
              JobsController(AppConfig.demo ? DemoJobsRepository() : ApiJobsRepository(api: c.read<ApiClient>())),
        ),
        ChangeNotifierProvider<MarketplaceController>(
          create: (c) => MarketplaceController(
            AppConfig.demo ? DemoMarketplaceRepository() : ApiMarketplaceRepository(api: c.read<ApiClient>()),
          ),
        ),
      ],
      // The timeline's controller and ways out, above the shell so every tab's header "+" can open the post box and a
      // link or a notification can open a post; the scope also tells the timeline when the app goes to the background.
      child: Builder(
        builder: (providers) => TimelineScope(
          controller: providers.read<TimelineController>(),
          nav: _timelineNav(providers),
          // The bell's unread count and the notification router, for every tab and every pushed screen.
          child: Builder(
            // Below the providers: the notification openers read `JobsController`, `FeedController`, the timeline...
            // from here, because the notifications list is a pushed route and sits above them.
            builder: (shellContext) {
              AppActions.composePost = (ctx) => _composePost(ctx, shellContext);
              return InboxHost(
                api: context.read<ApiClient>(),
                router: NotificationRouter(openers: _wireShell(shellContext)),
                child: AppShell(
                  // One person acting for one company: a saved tab and screen never come back for another (a company
                  // switch builds the shell again under a new id, as `_SessionGate` keys `_Home`).
                  restorationId: 'shell-${user?.id}-${user?.companyId}',
                  drawer: ProfileDrawer(
                    screens: screens,
                    // The owner's drawer design (6 Nov 2026): Company, Marketplace, Mentorship, Learning, Jobs, each
                    // holding the pages the role has on the website (owner, 5 Nov 2026) that the app shows itself, then
                    // Account.
                    workspaces: user == null
                        ? null
                        : workspacesFor(user!, opens: (path) => workspaceOpens(path, screens)),
                    account: user == null ? const AccountMenu() : accountMenuFor(user!),
                    // The website's "Do more on ICR" for a member acting as themselves: a company to hire, sell or buy
                    // with, and becoming a mentor (owner, 6 Nov 2026).
                    doors: user == null ? const [] : startDoorsFor(user!),
                    mentorStatus: user?.mentorStatus,
                    onOpenSection: (section, i) =>
                        openWorkspaceSection(shellContext, section, index: i, viewer: _viewer),
                    // A company in "My companies" opens its page in the app; `shellContext` is below the providers.
                    onOpenCompany: (ctx, id) => openCompanyInsightsById(
                      shellContext,
                      companyId: id,
                      jobs: shellContext.read<JobsController>().repository,
                    ),
                  ),
                  // LinkedIn's home timeline (HOME_TIMELINE.md §1.1); the reader as they are now, so a new photo shows
                  // on their posts at once.
                  home: SessionViewer(builder: (ctx, viewer) => TimelineScreen(viewer: viewer)),
                  learning: SessionViewer(
                    builder: (ctx, viewer) => LearningHubScreen(
                      viewer: viewer,
                      onBack: () => AppShell.selectHome(ctx),
                      onAccount: () => AppShell.openDrawer(ctx),
                      // The banner's "Know more": the Events screen, as the Discover door opens it.
                      onMasterclasses: () => AppShell.push<void>(ctx, screens['/events']!),
                    ),
                  ),
                  // The tab is the mentors themselves: the full list with its search and filters (owner, 12 Nov 2026:
                  // "user should not press view more to check the mentors"). It was the landing, whose shelf showed a
                  // few.
                  mentorship: Builder(
                    builder: (ctx) => FindMentorsScreen(
                      onBack: () => AppShell.selectHome(ctx),
                      onOpenMentor: _openMentor,
                      openSite: _openMentorshipPath,
                    ),
                  ),
                  jobs: Builder(
                    builder: (ctx) => JobsScreen(
                      onBack: () => AppShell.selectHome(ctx),
                      navigation: JobsNavigation(
                        onBell: () => openNotifications(ctx),
                        onOpenConversation: (id) => MessagingLauncher.openConversation(ctx, id),
                        onOpenProfile: (id) => openMemberProfile(ctx, id),
                        onEditProfile: () => openMyProfile(ctx),
                        onOpenCompany: (id) =>
                            openCompanyInsightsById(ctx, companyId: id, jobs: ctx.read<JobsController>().repository),
                        onFindJobs: (query) {
                          AppShell.goToTab(ctx, AppTab.jobs);
                          if (query != null) ctx.read<JobsController>().setSearch(query);
                        },
                        onCreateCompany: () => AppShell.push<void>(ctx, (c) => CreateCompanyScreen.routed(c)),
                        onDemonstrateSkills: () => AppShell.goToTab(ctx, AppTab.learning),
                      ),
                    ),
                  ),
                  forums: SessionViewer(
                    builder: (ctx, viewer) => ForumsScreen(
                      viewer: viewer,
                      controller: ctx.read<ForumsController>(),
                      onBack: () => AppShell.selectHome(ctx),
                      callbacks: ForumCallbacks(
                        onBell: () => openNotifications(ctx),
                        onOpenMember: (id) => openMemberProfile(ctx, id),
                        onOpenCompany: (id) =>
                            openCompanyInsightsById(ctx, companyId: id, jobs: ctx.read<JobsController>().repository),
                      ),
                    ),
                  ),
                  marketplace: Builder(
                    builder: (ctx) => MarketplaceScreen(
                      onBack: () => AppShell.selectHome(ctx),
                      onBell: () => openNotifications(ctx),
                      onPostRfq: () => pushComposer(ctx, appRfqHooks(ctx)),
                      onMyRfqs: () => pushMyRfqs(ctx, appRfqHooks(ctx)),
                      onRfqAlerts: () => pushAlerts(ctx, appRfqHooks(ctx)),
                      onFindWork: () => pushBoard(ctx, appRfqHooks(ctx)),
                      navigation: appMarketplaceNavigation(ctx),
                    ),
                  ),
                  doors: screens,
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _Splash extends StatelessWidget {
  const _Splash();

  @override
  Widget build(BuildContext context) {
    // Always the light splash: white, with the ICR logo in its own colours. The app has no dark theme yet (owner,
    // 13 Nov 2026), so a phone in dark mode no longer gets a dark splash before a light app.
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark.copyWith(
        statusBarColor: Colors.white,
        systemNavigationBarColor: Colors.white,
        systemNavigationBarIconBrightness: Brightness.dark,
      ),
      child: Scaffold(
        key: const ValueKey('splash'),
        backgroundColor: Colors.white,
        body: Center(child: Image.asset(AuthPalette.light.logo, width: 180)),
      ),
    );
  }
}
