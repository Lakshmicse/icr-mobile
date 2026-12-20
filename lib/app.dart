import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'app_screens.dart';
import 'core/api/api_client.dart';
import 'core/auth/auth_controller.dart';
import 'core/auth/session_user.dart';
import 'core/auth/token_store.dart';
import 'core/config.dart';
import 'core/links/incoming_link_host.dart';
import 'core/links/incoming_link_notice.dart';
import 'core/links/incoming_links.dart';
import 'core/theme/app_theme.dart';
import 'app_network.dart';
import 'app_notifications.dart';
import 'app_search.dart' show ShellInboxHost, appSearchEnvironment;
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
import 'features/groups/data/api_groups_repository.dart';
import 'features/groups/data/demo_groups_repository.dart';
import 'features/groups/data/post_places.dart';
import 'features/groups/group_tips_store.dart';
import 'features/groups/groups_controller.dart';
import 'features/groups/groups_nav.dart';
import 'features/jobs/api_jobs_repository.dart';
import 'features/jobs/demo_jobs_repository.dart';
import 'features/jobs/jobs_controller.dart';
import 'features/jobs/jobs_screen.dart';
import 'features/learning_hub/learning_hub_screen.dart';
import 'features/marketplace/api_marketplace_repository.dart';
import 'features/marketplace/demo_marketplace_repository.dart';
import 'features/marketplace/marketplace_controller.dart';
import 'features/marketplace/marketplace_screen.dart';
import 'features/assistant/assistant_controller.dart';
import 'features/assistant/open_assistant.dart' show assistantControllerFor;
import 'features/become_mentor/become_mentor_screen.dart';
import 'features/become_mentor/pitch/become_mentor_pitch_screen.dart' show openBecomeMentorPitch;
import 'features/career/company_insights_screen.dart' show openCompanyInsightsById;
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
import 'features/network/my_network/my_network_controller.dart';
import 'features/notifications/notification_router.dart';
import 'features/notifications/notifications_screen.dart' show openNotifications;
import 'features/profile/profile_drawer.dart';
import 'features/profile/profile_drawer_data.dart';
import 'features/search/search_screen.dart' show SearchEnvironment;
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
      // A page of the website opened from outside waits for the next sign-in's app to be on screen, not under a
      // sign-up step (`IncomingLinkHost`).
      IncomingLinks.instance.signedOut();
    }
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 250),
      child: switch (auth.status) {
        SessionStatus.unknown => const _Splash(),
        // A page of the website opened from outside waits here for the sign-in; the line over the screen says so and
        // offers the browser (`IncomingLinkNotice`).
        SessionStatus.signedOut => const IncomingLinkNotice(child: SignInScreen(key: ValueKey('sign-in'))),
        // Keyed on the company too: switching company (the profile menu, My companies) builds the whole app again,
        // so no tab keeps the previous company's feed, jobs or requirements. A page of the website opened from outside
        // the app (a link in Chrome, WhatsApp, an email) opens over it once it is up: one that came while signed out,
        // right after the sign-in, or after the last sign-up step (`IncomingLinkHost`, docs/WEBSITE_HANDOFFS.md "Links
        // from outside the app").
        SessionStatus.signedIn => IncomingLinkHost(
          key: ValueKey('links-${auth.user?.id}-${auth.user?.companyId}'),
          child: _Home(key: ValueKey('home-${auth.user?.id}-${auth.user?.companyId}'), user: auth.user),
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
      // The website's page about mentoring on ICR (P01); its Become a Mentor opens the form.
      case '/become-a-mentor':
        return openBecomeMentorPitch(context);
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
    // The shared header's Messages (Home, Learning and Mentorship all show it); its "+" and its search are set below
    // the timeline's scope, which the post box opens in and the search's hits read from.
    AppActions.openMessages = (ctx) => MessagingLauncher.openInbox(ctx);
    // A thread's Join reads its session's call from the mentoring record (the booking, the pairing, the group).
    MessagingLauncher.sessionJoin = (ctx, about) => loadSessionJoin(ctx, about);
    // A page the app has no screen for opens in its web view, signed in, rather than the browser.
    SiteRoutes.webView = (ctx, uri) => openInAppWeb(ctx, uri);
    // The header's search field opens the global search: people, jobs, courses, mentors, suppliers, events, groups,
    // discussions, documents and the app's own features.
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
        // Member groups (GROUPS.md §5.2): one controller per signed-in member and company, made only when a group
        // screen, the post box's places or a notification first asks (nothing is read at sign-in). Its posts live in
        // the timeline's controller, whose list of whom the reader follows it shares. The demo's groups keep what the
        // reader writes to a group through the timeline's demo, as the API's group lists do (§3.4).
        ChangeNotifierProvider<GroupsController>(
          create: (c) => GroupsController(
            AppConfig.demo
                ? DemoGroupsRepository(timeline: c.read<TimelineController>().repository)
                : ApiGroupsRepository(
                    api: c.read<ApiClient>(),
                    viewerId: user?.id,
                    following: c.read<TimelineController>().repository.followingIds,
                  ),
            timeline: c.read<TimelineController>(),
            tips: AppConfig.demo
                ? MemoryGroupTipsStore(DemoGroupsRepository.tips)
                : SecureGroupTipsStore(userId: user?.id ?? ''),
          ),
        ),
        Provider<PostPlaces>(create: (c) => GroupPostPlaces(c.read<GroupsController>())),
        Provider<GroupsNav>.value(value: GroupsNav.app()),
        // My Network (docs/network/NETWORK.md D1, D11): one controller per signed-in member and company, started at
        // once for the tab's badge (the summary), disposed with the session; the landing is read when the tab opens.
        ChangeNotifierProvider<MyNetworkController>(create: startMyNetwork),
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
              : ProfileDrawerController.forSession(api: c.read<ApiClient>(), auth: c.read<AuthController>()),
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
              // The bell's host, with the app's search bound under it, wherever the search is opened from: a group's
              // "Search all of ICR" sits on a page pushed above the tabs' controllers that its hits and places read
              // (GROUPS.md §2.8), and Notifications and Messages carry the bell's counts from there as from the header.
              return ShellInboxHost(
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
                      // Made here, so the bell keeps this tab's counts; each opens from the app on screen when it is
                      // used, which is another after a company switch under a page the tab opened (My Applications).
                      navigation: appJobsNavigation(ctx),
                    ),
                  ),
                  forums: SessionViewer(
                    builder: (ctx, viewer) => ForumsScreen(
                      viewer: viewer,
                      controller: ctx.read<ForumsController>(),
                      onBack: () => AppShell.selectHome(ctx),
                      // They ride on every discussion the tab opens, so each opens from the app on screen when it is
                      // used ([appOnScreen]), which is another after a company switch under such a page.
                      callbacks: ForumCallbacks(
                        onBell: () => openNotifications(appOnScreen(ctx)),
                        onOpenMember: (id) => openMemberProfile(appOnScreen(ctx), id),
                        onOpenCompany: (id) {
                          final app = appOnScreen(ctx);
                          openCompanyInsightsById(app, companyId: id, jobs: app.read<JobsController>().repository);
                        },
                      ),
                    ),
                  ),
                  marketplace: Builder(
                    builder: (ctx) => MarketplaceScreen(
                      onBack: () => AppShell.selectHome(ctx),
                      // The bell rides on every page the tab opens (a supplier's, a product's, a category's), so it
                      // opens from the app on screen when it is used ([appOnScreen]), as the Forums tab's do.
                      onBell: () => openNotifications(appOnScreen(ctx)),
                      onPostRfq: () => pushComposer(ctx, appRfqHooks(ctx)),
                      onMyRfqs: () => pushMyRfqs(ctx, appRfqHooks(ctx)),
                      onRfqAlerts: () => pushAlerts(ctx, appRfqHooks(ctx)),
                      onFindWork: () => pushBoard(ctx, appRfqHooks(ctx)),
                      navigation: appMarketplaceNavigation(ctx),
                    ),
                  ),
                  doors: screens,
                  // LinkedIn's My Network, the bar's fourth tab, with the count of invitations waiting on its glyph.
                  network: const MyNetworkTabHost(),
                  networkBadge: shellContext.read<MyNetworkController>().badge,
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
