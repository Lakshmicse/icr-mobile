import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'app_network.dart' show MyNetworkNoticeHook, MyNetworkSearchPill;
import 'app_records.dart' show openPostBySlug;
import 'app_screens.dart';
import 'app_site_pages.dart' show openMentoringPlace;
import 'features/mentorship_my/hub/hub_model.dart' show HubPlace;
import 'core/api/api_client.dart';
import 'core/config.dart';
import 'core/util/app_actions.dart';
import 'core/util/links.dart' show SiteRoutes, openSitePage, openUrl, showMessage;
import 'core/widgets/detail_sheet.dart';
import 'features/account/companies/create_company_screen.dart';
import 'features/account/widgets/account_session.dart' show maybeAuth;
import 'features/search/feature_catalogue.dart' show featureOfferedTo;
import 'features/become_mentor/become_mentor_screen.dart';
import 'features/career/career_routes.dart';
import 'features/events/api_events_repository.dart';
import 'features/events/demo_events_repository.dart';
import 'features/events/events_repository.dart';
import 'features/feed/api_feed_repository.dart';
import 'features/feed/demo_feed_repository.dart';
import 'features/feed/feed_controller.dart';
import 'features/feed/feed_models.dart';
import 'features/feed/feed_repository.dart';
import 'features/forum/forum_callbacks.dart';
import 'features/forum/thread_screen.dart';
import 'features/groups/data/api_groups_repository.dart';
import 'features/groups/data/demo_groups_repository.dart';
import 'features/groups/data/group_models.dart' show GroupSummary;
import 'features/groups/data/groups_repository.dart';
import 'features/groups/groups_controller.dart';
import 'features/groups/groups_nav.dart';
import 'features/groups/groups_scope.dart';
import 'features/groups/join/group_join_pill.dart';
import 'features/jobs/api_jobs_repository.dart';
import 'features/jobs/demo_jobs_repository.dart';
import 'features/jobs/employer/hiring_routes.dart';
import 'features/jobs/job_detail_sheet.dart';
import 'features/jobs/job_models.dart';
import 'features/jobs/jobs_controller.dart';
import 'features/jobs/jobs_repository.dart';
import 'features/learning/api_learning_repository.dart';
import 'features/learning/course_sheet.dart';
import 'features/learning/course_sheet_controller.dart';
import 'features/learning/demo_learning_repository.dart';
import 'features/learning/learning_models.dart';
import 'features/learning/learning_repository.dart';
import 'features/learning_hub/learning_doors.dart';
import 'features/library/api_library_repository.dart';
import 'features/library/demo_library_repository.dart';
import 'features/library/document_screen.dart';
import 'features/library/library_models.dart';
import 'features/library/library_repository.dart';
import 'features/marketplace/api_marketplace_repository.dart';
import 'features/marketplace/demo_marketplace_repository.dart';
import 'features/marketplace/marketplace_controller.dart';
import 'features/marketplace/marketplace_repository.dart';
import 'features/marketplace/supplier_sheet.dart';
import 'features/mentor_profile/mentor_profile_screen.dart';
import 'features/mentorship/api_mentorship_repository.dart';
import 'features/mentorship/demo_mentorship_repository.dart';
import 'features/mentorship/mentorship_controller.dart';
import 'features/mentorship/mentorship_repository.dart';
import 'features/mentorship_my/group_sessions_screen.dart';
import 'features/mentorship_my/hub/my_mentoring_page.dart' show openMenteeSessions, openMentorEngagements;
import 'features/mentorship_my/programmes_screen.dart';
import 'features/messaging/messaging_launcher.dart';
import 'features/network/connections/connection_models.dart' show MnPersonResult;
import 'features/network/connections/connections_repository.dart' show connectionsRepositoryOf;
import 'features/network/my_network/my_network_nav.dart' show MyNetworkNav;
import 'features/notifications/notification_router.dart';
import 'features/notifications/notifications_bell.dart' show InboxHost;
import 'features/notifications/notifications_screen.dart' show openNotifications;
import 'features/notifications/unread_counts.dart';
import 'features/rfq/rfq_navigation.dart';
import 'features/search/recent_searches.dart';
import 'features/search/repository_sources.dart';
import 'features/search/search_models.dart';
import 'features/search/search_screen.dart';
import 'features/shell/app_shell.dart';
import 'features/shell/icr_bottom_nav.dart' show AppTab;
import 'features/timeline/timeline_controller.dart' show TimelineController;
import 'features/timeline/timeline_nav.dart' show TimelineNav;

/// What the global search needs from the rest of the app, in one place so the
/// search feature itself imports none of the features it opens: the sources
/// (each built on a screen's own repository), the opener for each kind of
/// record, and the opener for each place in the app the catalogue names.
///
/// Every opener runs with the context the search was opened with: the one the
/// app binds it to under the bell's host ([ShellInboxHost]), whichever page
/// asked, or one inside the shell or on a page pushed over it that carries the
/// tabs' controllers (a workspace's page). The providers the screens read
/// (`JobsController`, `MentorshipLinks`, the bell's `UnreadCounts`...) are in
/// reach, and a tab or a pushed screen reaches the shell the way it does from
/// Home. Where the timeline's controller is not carried, `_openThread` says how
/// a post opens without it.
SearchEnvironment appSearchEnvironment({required FeedAuthor viewer}) => SearchEnvironment(
  sources: _sources,
  offered: (ctx, id) => featureOfferedTo(id, maybeAuth(ctx)?.user),
  recents: (ctx) => AppConfig.demo ? MemoryRecentStore() : SecureRecentStore(userId: viewer.id),
  openers: {
    SearchKind.person: (ctx, hit) => openMemberProfile(ctx, hit.id),
    SearchKind.job: (ctx, hit) => showJobSheet(ctx, hit.payload as Job),
    SearchKind.mentor: (ctx, hit) => openMentorProfile(ctx, hit.id),
    SearchKind.course: (ctx, hit) => _openCourse(ctx, hit.payload as Course),
    SearchKind.supplier: (ctx, hit) => showSupplierSheetById(ctx, hit.id, navigation: appMarketplaceNavigation(ctx)),
    SearchKind.event: (ctx, hit) => openEventBySlug(ctx, hit.slug ?? hit.id),
    // A group's page through the site router, which binds the shell's providers (GROUPS.md §2.20).
    SearchKind.group: (ctx, hit) => openSitePage(ctx, '/groups/${hit.slug ?? hit.id}'),
    SearchKind.discussion: (ctx, hit) => _openThread(ctx, hit.payload as FeedPost, viewer),
    SearchKind.document: (ctx, hit) => _openDocument(ctx, hit.payload as LibraryDocument),
  },
  rowActions: const {SearchKind.group: groupJoinAction, SearchKind.person: personNetworkAction},
  features: _features(viewer),
);

/// Binds the app's search ([AppActions.openSearch]: the header's search field on Home, Learning and Mentorship, and a
/// group's "Search all of ICR") to [shell], a context below every provider the signed-in app holds, the bell's host
/// included ([ShellInboxHost] binds it under its [InboxHost]). The search opens over whatever page asked, and its
/// sources, hits and places run with [shell]: a group's pages are pushed above the tabs' controllers with only the
/// groups' and the timeline's scopes (GROUPS.md §2.8, decision 16), and from there a job, a discussion or a career page
/// would find none of what they read, nor would Notifications and Messages find the bell's counts. A [shell] that is
/// gone (the session ended) leaves the page that asked.
void bindShellSearch(BuildContext shell) {
  AppActions.openSearch = (context, {String? query}) => openGlobalSearch(shell.mounted ? shell : context, query: query);
}

/// The signed-in app's [InboxHost] (the bell's unread counts and the notification router) over [child], with the app's
/// search bound under it ([bindShellSearch]): `app.dart` puts it just above the shell, below every provider the session
/// holds. Bound there, the search's hits and places reach the tabs' controllers and the timeline's from any page, and
/// a place that carries the bell's scope (`NotificationScope.of`) carries the host's: from Home's header or from a
/// group's "Search all of ICR" alike, the Notifications list moves the header's bell and follows its count, and
/// Messages reads its badge again when a thread closes. The same context under the host is the router's
/// [NotificationRouter.home] ([_InboxHome]). [counts] replaces the counts the host would make (tests).
class ShellInboxHost extends StatelessWidget {
  const ShellInboxHost({super.key, required this.api, this.router, this.counts, required this.child});

  final ApiClient api;
  final NotificationRouter? router;
  final UnreadCounts? counts;
  final Widget child;

  @override
  Widget build(BuildContext context) => InboxHost(
    api: api,
    router: router,
    counts: counts,
    child: _InboxHome(child: child),
  );
}

/// The signed-in app's own context under its bell's host, where the search is bound and which the router keeps as its
/// [NotificationRouter.home]: the app on screen that a hand-over made before a company switch opens from
/// (`appOnScreen`), where a record opened across a switch opens, and where a page pushed over the app opens
/// Notifications from (the Invitation manager's gear). Under the host's providers, so a list or a conversation opened
/// from here carries the bell's counts and router (`NotificationScope.of`). `InboxHost` sets its own context, which is
/// above them: until 18 Dec 2026 a Notifications list opened there after a switch held no counts, and a notice read in
/// it moved no bell until the next poll.
class _InboxHome extends StatefulWidget {
  const _InboxHome({required this.child});

  final Widget child;

  @override
  State<_InboxHome> createState() => _InboxHomeState();
}

class _InboxHomeState extends State<_InboxHome> {
  /// The host's router, whose home this context is while it is mounted.
  NotificationRouter? _router;

  @override
  void initState() {
    super.initState();
    _router = Provider.of<NotificationRouter?>(context, listen: false)?..home = context;
  }

  @override
  void dispose() {
    final router = _router;
    if (router != null && identical(router.home, context)) router.home = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    bindShellSearch(context);
    // The bell's count going up may be an invitation to connect: My Network's badge is read again (NETWORK.md D11).
    return MyNetworkNoticeHook(child: widget.child);
  }
}

/// A mentor's profile over whatever asked for it.
Future<void> openMentorProfile(BuildContext context, String mentorId) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (route) => mentorProfileRoute(route, mentorId)));

// --- the sources -------------------------------------------------------------

/// The repository a tab already holds when the search was opened from inside
/// the shell, else one of its own.
T _held<T>(BuildContext ctx, T Function(BuildContext) read, T Function() make) {
  try {
    return read(ctx);
  } catch (_) {
    return make();
  }
}

List<SearchSource> _sources(BuildContext ctx) {
  final api = ctx.read<ApiClient>();
  final demo = AppConfig.demo;
  return repositorySources(
    // My Network's search (NETWORK.md D3): closest first, with the degree and the connections the two share. The same
    // source as each result's pill ([personNetworkAction]); never null here, since the client was read above.
    people: connectionsRepositoryOf(ctx)!,
    jobs: _held<JobsRepository>(
      ctx,
      (c) => c.read<JobsController>().repository,
      () => demo ? DemoJobsRepository() : ApiJobsRepository(api: api),
    ),
    mentorship: _held<MentorshipRepository>(
      ctx,
      (c) => c.read<MentorshipController>().repository,
      () => demo ? DemoMentorshipRepository() : ApiMentorshipRepository(api: api),
    ),
    learning: _learning(api),
    marketplace: _held<MarketplaceRepository>(
      ctx,
      (c) => c.read<MarketplaceController>().repository,
      () => demo ? DemoMarketplaceRepository() : ApiMarketplaceRepository(api: api),
    ),
    events: _events(api),
    groups: _held<GroupsRepository>(
      ctx,
      (c) => c.read<GroupsController>().repository,
      () => demo ? DemoGroupsRepository() : ApiGroupsRepository(api: api, viewerId: null),
    ),
    feed: _held<FeedRepository>(
      ctx,
      (c) => c.read<FeedController>().repository,
      () => demo ? DemoFeedRepository() : ApiFeedRepository(api: api, viewerId: null),
    ),
    library: _library(api),
  );
}

LearningRepository _learning(ApiClient api) =>
    AppConfig.demo ? DemoLearningRepository() : ApiLearningRepository(api: api);
EventsRepository _events(ApiClient api) => AppConfig.demo ? DemoEventsRepository() : ApiEventsRepository(api: api);
LibraryRepository _library(ApiClient api) => AppConfig.demo ? DemoLibraryRepository() : ApiLibraryRepository(api: api);

// --- the records -------------------------------------------------------------

/// A course's sheet. `showCourseSheet` reads the Learning list's controller,
/// which a search does not have, so this is the same sheet without the list.
Future<void> _openCourse(BuildContext ctx, Course course) async {
  final controller = CourseSheetController(repository: _learning(ctx.read<ApiClient>()), seed: course)..load();
  await showDetailSheet<void>(
    ctx,
    place: courseSitePath(course),
    // What the sheet says about a place is drawn on the sheet, as `showCourseSheet` draws it.
    ownMessages: true,
    body: (_) => ChangeNotifierProvider.value(value: controller, child: const CourseSheetBody()),
    bottomBar: (_) => ChangeNotifierProvider.value(value: controller, child: const CourseSheetBar()),
  );
  controller.dispose();
}

/// A discussion's page, as the Forums tab opens one; a timeline post (kind POST) opens the LinkedIn-style post page
/// instead, as a `/community/<slug>` link does (docs/timeline/HOME_TIMELINE.md §1.11). The post page reads the
/// timeline's controller and nav: in reach of [ctx] inside the shell, but not from a page pushed above the timeline's
/// scope (a workspace's Learning page carries the tabs' controllers only). From there the post opens through the site
/// router, which the shell binds to a context below that scope (`_wireShell` in `app.dart`); with neither (the app not
/// put together yet), the discussion page shows it, which reads any kind.
Future<void> _openThread(BuildContext ctx, FeedPost post, FeedAuthor viewer) async {
  if (post.kind == ThreadKind.post) {
    if (_timelineInReach(ctx)) return openPostBySlug(ctx, ctx, post.slug);
    final page = AppConfig.sitePage('/community/${post.slug}');
    if (SiteRoutes.hasScreen(page) == true) return openUrl(ctx, page);
  }
  final feed = ctx.read<FeedController>();
  await openThreadPage(
    ctx,
    repository: feed.repository.forum,
    viewer: viewer,
    slug: post.slug,
    preview: post,
    unread: feed.unread,
    callbacks: ForumCallbacks(onBell: () => openNotifications(ctx), onOpenMember: (id) => openMemberProfile(ctx, id)),
  );
}

/// Whether [ctx] is below the timeline's scope: its controller and nav, which the post page reads, are in reach.
bool _timelineInReach(BuildContext ctx) {
  try {
    ctx.read<TimelineController>();
    ctx.read<TimelineNav>();
    return true;
  } on ProviderNotFoundException {
    return false;
  }
}

Future<void> _openDocument(BuildContext ctx, LibraryDocument doc) =>
    openDocumentPage(ctx, repository: _library(ctx.read<ApiClient>()), documentId: doc.id, initial: doc);

/// A group hit's Join pill (GROUPS.md §2.20: look `search`, in the reader's standing, Join, Requested, Joined or
/// Accept), running the groups feature's flows. The search is pushed above the session's providers, so the pill is put
/// under the scopes [ctx] (the context the search was opened from) reads: the groups' controller and nav, and the
/// timeline's, since a join may open the group's welcome note, a group page. With any of them out of reach the row keeps
/// its kind label.
Widget? groupJoinAction(BuildContext ctx, SearchHit hit) {
  final group = hit.payload;
  if (group is! GroupSummary || !_groupsInReach(ctx)) return null;
  return GroupsScope.wrap(
    ctx,
    GroupJoinPill(key: Key('search.join.${group.slug}'), group: group, look: GroupPillLook.search),
  );
}

/// A person hit's network pill (NETWORK.md D3, D5): Connect with a note, Pending, Ignore and Accept, or Message, run
/// with the session's connections source and opened from [ctx], the context the search was opened from. With no
/// source in reach (no API client above [ctx]) the row keeps its kind label.
Widget? personNetworkAction(BuildContext ctx, SearchHit hit) {
  final result = hit.payload;
  final repository = connectionsRepositoryOf(ctx);
  if (result is! MnPersonResult || repository == null) return null;
  return MyNetworkSearchPill(key: Key('search.person.${result.id}'), result: result, repository: repository, host: ctx);
}

/// Whether [ctx] is below the groups' scope and the timeline's: what [GroupsScope.wrap] reads.
bool _groupsInReach(BuildContext ctx) {
  try {
    ctx.read<GroupsController>();
    ctx.read<GroupsNav>();
    ctx.read<TimelineController>();
    ctx.read<TimelineNav>();
    return true;
  } on ProviderNotFoundException {
    return false;
  }
}

// --- the places in the app ---------------------------------------------------

/// Every catalogue id the app can open. An id left out is not offered.
Map<String, FeatureOpener> _features(FeedAuthor viewer) {
  FeatureOpener tab(AppTab t) =>
      (ctx) async => AppShell.goToTab(ctx, t);

  /// A page the app already has a screen for, by the website path the rest of
  /// the app maps (`inAppSiteRoute`).
  FeatureOpener path(String p) => (ctx) async {
    final open = inAppSiteRoute(Uri.parse(p), viewer: viewer);
    if (open != null) await open(ctx);
  };

  FeatureOpener learning(LearningPageBuilder Function(LearningRoutes r) pick) =>
      (ctx) => pushLearningPage<void>(ctx, pick(const LearningRoutes()));

  return {
    'home': tab(AppTab.home),
    'jobs': tab(AppTab.jobs),
    'learning': tab(AppTab.learning),
    'mentorship': tab(AppTab.mentorship),
    'marketplace': tab(AppTab.marketplace),
    'forums': tab(AppTab.forums),

    // My Network (NETWORK.md D1, D13): the tab, the Invitation manager and the reader's Connections.
    'my_network': (ctx) async => MyNetworkNav.selectTab(ctx),
    'invitations': (ctx) => MyNetworkNav.openInvitationManager(ctx),
    'connections': (ctx) => MyNetworkNav.openConnections(ctx),

    'assess': learning((r) => r.assessment),
    'mock': learning((r) => r.mockTests),
    'flash': learning((r) => r.flashCards),
    'knowledge': learning((r) => r.knowledgeCenter),
    'attempts': learning((r) => r.myAttempts),
    'certificates': path('/learning/certificates'),

    'saved_jobs': (ctx) => careerRoutesOf(ctx).savedJobs(),
    'applications': (ctx) => careerRoutesOf(ctx).applications(),
    'job_alerts': (ctx) => careerRoutesOf(ctx).alerts(),
    'interviews': (ctx) => careerRoutesOf(ctx).interviews(),
    'career': (ctx) => careerRoutesOf(ctx).hub(),
    'posted_jobs': (ctx) async {
      if (ctx.read<JobsController>().canHire) return hiringRoutesOf(ctx).jobs();
      showMessage(ctx, 'Posting jobs starts with a company. Create one and invite your hiring team.');
      return AppShell.push<void>(ctx, (c) => CreateCompanyScreen.routed(c));
    },

    'find_mentors': (ctx) => openMentorDirectory(ctx),
    'become_mentor': (ctx) => openBecomeMentor(ctx),
    'mentor_engagements': (ctx) => openMentorEngagements(ctx),
    'mentoring_sessions': (ctx) => openMenteeSessions(ctx),
    'my_mentoring': (ctx) => openMentoringPlace(ctx, const HubPlace()),
    'programmes': (ctx) => openProgrammes(ctx, onBecomeMentor: (c) => openBecomeMentor(c)),
    'group_sessions': (ctx) => openGroupSessions(ctx),

    'post_rfq': path('/rfq/new'),
    'my_rfqs': path('/manage/requirements'),
    'rfq_alerts': (ctx) => pushAlerts(ctx, appRfqHooks(ctx)),
    'create_company': path('/account/companies/new?role=COMPANY_ADMIN'),

    'events': path('/events'),
    'councils': path('/councils'),
    'chapters': path('/chapters'),
    // Through the site router, which binds the shell's providers the Groups page reads (GROUPS.md §2.20).
    'groups': (ctx) => openSitePage(ctx, '/groups'),
    'library': path('/documents'),
    'get_involved': path('/get-involved'),

    'profile': path('/profile'),
    'settings': path('/profile?tab=security'),
    'saved': path('/career/saved'),
    'plans': path('/pricing'),
    'plan_history': path('/membership/history'),
    'notifications': (ctx) => openNotifications(ctx),
    'messages': (ctx) => MessagingLauncher.openInbox(ctx),
  };
}
