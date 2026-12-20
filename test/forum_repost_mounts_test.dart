// Tester report B3 (11 Dec 2026): Repost on the Forums screens is Home's repost sheet wherever the screen is mounted.
// The Forums tab sits inside the shell's timeline scope (forums_tab_test.dart). My Forum (the profile menu's row and
// `/community?mine=1` links) and Engage → Community are pages pushed with `AppShell.push`, above `_Home`'s providers,
// which hold the timeline: the screen reaches it through the bell's home context (`NotificationRouter.home`, which
// `InboxHost` sets below those providers). These mount the real pages the app pushes.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/app_screens.dart' show appMentorshipLinks, myForumScreen;
import 'package:icr_mobile/app_workspaces.dart' show openWorkspaceSection;
import 'package:icr_mobile/core/api/api_client.dart';
import 'package:icr_mobile/core/auth/auth_controller.dart';
import 'package:icr_mobile/core/theme/app_theme.dart';
import 'package:icr_mobile/features/feed/feed_controller.dart';
import 'package:icr_mobile/features/forum/forums_controller.dart';
import 'package:icr_mobile/features/forum/forums_screen.dart';
import 'package:icr_mobile/features/jobs/demo_jobs_repository.dart';
import 'package:icr_mobile/features/jobs/jobs_controller.dart';
import 'package:icr_mobile/features/marketplace/demo_marketplace_repository.dart';
import 'package:icr_mobile/features/marketplace/marketplace_controller.dart';
import 'package:icr_mobile/features/mentorship/demo_mentorship_repository.dart';
import 'package:icr_mobile/features/mentorship/mentorship_controller.dart';
import 'package:icr_mobile/features/notifications/notification_router.dart';
import 'package:icr_mobile/features/profile/profile_drawer_data.dart';
import 'package:icr_mobile/features/shell/app_shell.dart';
import 'package:icr_mobile/features/timeline/composer/post_composer.dart' show PostComposerScreen;
import 'package:icr_mobile/features/timeline/timeline_controller.dart';
import 'package:icr_mobile/features/timeline/timeline_nav.dart';
import 'package:icr_mobile/features/timeline/timeline_scope.dart';
import 'package:icr_mobile/features/workspaces/workspace_screen.dart';
import 'package:icr_mobile/features/workspaces/workspaces.dart';
import 'package:provider/provider.dart';

import 'helpers/feed_fixtures.dart';
import 'helpers/fonts.dart';
import 'helpers/forum_fakes.dart';

const _reposted = 'Reposted. Your followers will see it on their timelines.';

void main() {
  setUpAll(loadAppFonts);

  // The bell's router is a static the app's inbox host sets; each test sets its own and puts back what was there.
  NotificationRouter? kept;
  setUp(() => kept = NotificationRouter.current);
  tearDown(() => NotificationRouter.current = kept);

  late FakeForum api;

  Finder key(String k) => find.byKey(ValueKey(k));

  Future<void> settle(WidgetTester tester) async {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
    await tester.pumpAndSettle();
  }

  /// Every request a choice in the sheet and the list's read after it make.
  Future<void> settleAll(WidgetTester tester) async {
    for (var i = 0; i < 3; i++) {
      await settle(tester);
    }
  }

  /// The app around a pushed page, on one API as the app's one client serves the forum and the timeline: the client
  /// and the session above MaterialApp (`IcrApp`); in the home route the timeline's scope (`_Home`) unless [timeline]
  /// is false, and with [tabs] the tabs' controllers a workspace carries; and the bell's router pointing at a context
  /// below them all (`InboxHost`), or none without a timeline. Answers that context, where the shell pushes from.
  Future<BuildContext> pumpApp(WidgetTester tester, {bool timeline = true, bool tabs = false}) async {
    tester.view.physicalSize = const Size(780, 3200);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    api = FakeForum({
      ...timelineQuietRoutes(),
      'GET /timeline': (_) => timelinePage(const []),
      'GET /forum/threads': (_) => page([
        threadCard('a', title: 'Digital Library top stats', author: member('u-ram', 'Ram K'), tags: const ['library']),
      ]),
      'POST /forum/threads': (_) => timelineCard('r1', author: member(timelineViewerId, 'Vendor Admin')),
    });
    final client = clientOn(api);
    final auth = AuthController(api: client, tokens: SignedIn());
    addTearDown(auth.dispose);

    late BuildContext home;
    Widget shell = Builder(
      builder: (context) {
        home = context;
        return const Scaffold(body: SizedBox.expand());
      },
    );
    if (tabs) {
      final feed = FeedController(repositoryOn(api));
      final forums = ForumsController(forumOn(api));
      final drawer = ProfileDrawerController.demo();
      final mentorship = MentorshipController(DemoMentorshipRepository());
      final jobs = JobsController(DemoJobsRepository());
      final marketplace = MarketplaceController(DemoMarketplaceRepository());
      for (final c in [feed, forums, drawer, mentorship, jobs, marketplace]) {
        addTearDown(c.dispose);
      }
      shell = MultiProvider(
        providers: [
          Provider.value(value: appMentorshipLinks),
          ChangeNotifierProvider<FeedController>.value(value: feed),
          InheritedProvider<ForumsController>.value(value: forums),
          ChangeNotifierProvider<ProfileDrawerController>.value(value: drawer),
          ChangeNotifierProvider<MentorshipController>.value(value: mentorship),
          ChangeNotifierProvider<JobsController>.value(value: jobs),
          ChangeNotifierProvider<MarketplaceController>.value(value: marketplace),
        ],
        child: shell,
      );
    }
    if (timeline) {
      final controller = TimelineController(timelineRepositoryOn(api), timers: const _QuietTimers());
      addTearDown(controller.dispose);
      shell = TimelineScope(controller: controller, nav: TimelineNav.app(), observeLifecycle: false, child: shell);
    }
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<ApiClient>.value(value: client),
          ChangeNotifierProvider<AuthController>.value(value: auth),
        ],
        child: MaterialApp(debugShowCheckedModeBanner: false, theme: buildAppTheme(), home: shell),
      ),
    );
    NotificationRouter.current = timeline ? (NotificationRouter()..home = home) : null;
    return home;
  }

  /// The menu's My Forum, pushed over the home route as the profile menu pushes it.
  Future<void> openMyForum(WidgetTester tester, BuildContext home) async {
    unawaited(AppShell.push<void>(home, myForumScreen));
    await tester.pumpAndSettle();
    // `myForumScreen` holds its list in a ChangeNotifierProvider, which the list tells while it is first built: a
    // debug-only "markNeedsBuild() called during build" (the shell holds its own list in an InheritedProvider). Not
    // what this file is about; any other exception still fails the test.
    final aside = tester.takeException();
    if (aside != null) expect('$aside', contains('called during build'));
    await settle(tester);
    expect(find.text('My Forum'), findsWidgets);
    expect(key('repost:a'), findsOneWidget, reason: 'My Forum offers Repost on a public post');
  }

  Future<void> tapRepost(WidgetTester tester) async {
    await tester.tap(key('repost:a'));
    await settle(tester);
  }

  group('My Forum, a page pushed above the shell', () {
    testWidgets("Repost opens Home's sheet, and Repost instantly sends the website's wordless repost", (tester) async {
      final home = await pumpApp(tester);
      await openMyForum(tester, home);
      final myForum = tester.element(find.byType(ForumsScreen));
      expect(Provider.of<TimelineController?>(myForum, listen: false), isNull, reason: 'it sits above the timeline');
      final reads = api.count('GET', '/forum/threads');

      await tapRepost(tester);
      expect(key('li-sheet:action'), findsOneWidget, reason: "Home's sheet");
      expect(find.text('Repost with thoughts'), findsOneWidget);
      expect(find.text('Repost instantly'), findsOneWidget);
      expect(find.text('Repost with Your Thoughts'), findsNothing);
      await tester.tap(key('repost-instant'));
      await settleAll(tester);

      final sent = api.to('POST', '/forum/threads').single.data as Map;
      expect(sent['kind'], 'POST');
      expect(sent['bodyHtml'], '');
      expect(sent['repostOfId'], 'a');
      expect(sent.containsKey('title'), isFalse, reason: 'no "Repost: …" title, so nothing can stack');
      expect(sent['tags'], ['library']);
      expect(
        find.descendant(of: find.byType(ForumsScreen), matching: find.text(_reposted)),
        findsOneWidget,
        reason: 'the toast lands on My Forum',
      );
      expect(api.count('GET', '/forum/threads'), reads + 1, reason: 'My Forum reads its list again, once');
    });

    testWidgets('Repost with thoughts opens the post box over My Forum; leaving it sends and reads nothing', (
      tester,
    ) async {
      final home = await pumpApp(tester);
      await openMyForum(tester, home);
      final reads = api.count('GET', '/forum/threads');
      await tapRepost(tester);
      await tester.tap(key('repost-thoughts'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await settle(tester);
      expect(find.byType(PostComposerScreen), findsOneWidget);
      expect(ModalRoute.of(tester.element(find.byType(PostComposerScreen)))!.isCurrent, isTrue, reason: 'on top');
      expect(key('composer-repost-of'), findsOneWidget, reason: 'the original under the words');
      await tester.tap(key('composer-close'));
      await settleAll(tester);
      expect(find.byType(PostComposerScreen), findsNothing);
      expect(find.byType(ForumsScreen), findsOneWidget, reason: 'back on My Forum');
      expect(api.to('POST', '/forum/threads'), isEmpty);
      expect(api.count('GET', '/forum/threads'), reads);
    });

    testWidgets('with no timeline anywhere, Repost says it cannot and sends nothing', (tester) async {
      final home = await pumpApp(tester, timeline: false);
      expect(NotificationRouter.current, isNull);
      await openMyForum(tester, home);
      await tapRepost(tester);
      expect(find.text('Unable to repost right now. Try again.'), findsOneWidget);
      expect(key('li-sheet:action'), findsNothing);
      expect(find.text('Repost with Your Thoughts'), findsNothing, reason: 'no sheet of its own either');
      expect(api.to('POST', '/forum/threads'), isEmpty);
    });
  });

  group('Engage → Community, a workspace page pushed above the shell', () {
    testWidgets("Repost opens Home's sheet, and Repost instantly sends the website's wordless repost", (tester) async {
      final home = await pumpApp(tester, tabs: true);
      unawaited(
        openWorkspaceSection(
          home,
          const WorkspaceSection(
            key: 'engage',
            title: 'Engage',
            icon: Icons.forum_outlined,
            tint: Colors.indigo,
            items: [WorkspaceItem('Community', Icons.forum_outlined, '/community')],
          ),
          viewer: reader,
        ),
      );
      await tester.pumpAndSettle();
      await settle(tester);
      expect(find.byType(WorkspaceScreen), findsOneWidget);
      final community = tester.element(find.byType(ForumsScreen));
      expect(Provider.of<TimelineController?>(community, listen: false), isNull, reason: 'it sits above the timeline');
      final reads = api.count('GET', '/forum/threads');

      await tapRepost(tester);
      expect(key('li-sheet:action'), findsOneWidget, reason: "Home's sheet");
      expect(find.text('Repost instantly'), findsOneWidget);
      await tester.tap(key('repost-instant'));
      await settleAll(tester);

      final sent = api.to('POST', '/forum/threads').single.data as Map;
      expect(sent['kind'], 'POST');
      expect(sent['bodyHtml'], '');
      expect(sent['repostOfId'], 'a');
      expect(sent.containsKey('title'), isFalse);
      expect(find.descendant(of: find.byType(WorkspaceScreen), matching: find.text(_reposted)), findsOneWidget);
      expect(api.count('GET', '/forum/threads'), reads + 1);
    });
  });
}

/// The new-posts check and the signals' flush never tick here: the timeline only carries the repost.
class _QuietTimers extends TimelineTimers {
  const _QuietTimers();

  @override
  Timer periodic(Duration every, void Function() tick) => Timer(const Duration(days: 365), () {});
}
