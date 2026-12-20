// A timeline post the global search finds opens its own page wherever the search was opened from: inside the shell
// (the timeline's scope is in reach), from a page pushed above that scope (a workspace's Learning page, which carries
// the tabs' controllers but not the timeline's) through the site router the shell binds (`_wireShell` in
// `lib/app.dart`), and, when neither can open the post page, on the discussion page: never nothing
// (docs/timeline/HOME_TIMELINE.md §1.11).
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/app_screens.dart' show inAppSiteRoute;
import 'package:icr_mobile/app_search.dart' show appSearchEnvironment;
import 'package:icr_mobile/core/theme/app_theme.dart';
import 'package:icr_mobile/core/util/links.dart' show SiteRoutes;
import 'package:icr_mobile/features/feed/demo_feed_repository.dart';
import 'package:icr_mobile/features/feed/feed_controller.dart';
import 'package:icr_mobile/features/feed/forum_json.dart';
import 'package:icr_mobile/features/forum/thread_screen.dart' show ThreadScreen;
import 'package:icr_mobile/features/search/search_models.dart';
import 'package:icr_mobile/features/timeline/post/timeline_post_screen.dart' show TimelinePostScreen;
import 'package:icr_mobile/features/timeline/timeline_controller.dart';
import 'package:icr_mobile/features/timeline/timeline_scope.dart';
import 'package:provider/provider.dart';

import 'helpers/feed_fixtures.dart';
import 'helpers/fonts.dart';
import 'helpers/timeline_harness.dart';

void main() {
  setUpAll(loadAppFonts);
  tearDown(() => SiteRoutes.resolver = null);

  const json = ForumJson(apiBase: 'http://api.test/api/v1', viewerId: timelineViewerId);
  const viewer = DemoFeedRepository.me;
  final open = appSearchEnvironment(viewer: viewer).openers[SearchKind.discussion]!;
  final hit = SearchHit(
    kind: SearchKind.discussion,
    id: 'p1',
    slug: 'slug-p1',
    title: 'Found by the search',
    payload: json.post(timelineCard('p1', author: member('u-author', 'Post Author'), words: 'Found by the search.')),
  );

  late FakeForum api;

  /// The signed-in app as `lib/app.dart` builds it: the forum and the timeline above the shell, the site router bound
  /// to the shell when [bindRouter]. Answers the shell's context.
  Future<BuildContext> pumpApp(WidgetTester tester, {required bool bindRouter}) async {
    api = FakeForum({
      ...timelineQuietRoutes(),
      'GET /forum/threads/slug-p1': (_) => {
        ...timelineCard('p1', author: member('u-author', 'Post Author'), words: 'Found by the search.'),
        'bodyHtml': '<p>Found by the search.</p>',
      },
      'GET /forum/threads/slug-p1/replies': (_) => page(const []),
      'POST /forum/threads/p1/view': (_) => {'success': true},
    });
    final timeline = TimelineController(timelineRepositoryOn(api), timers: HandTimers(), seen: SeenPosts());
    addTearDown(timeline.dispose);
    late BuildContext shell;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: ChangeNotifierProvider<FeedController>(
          create: (_) => FeedController(DemoFeedRepository()),
          child: TimelineScope(
            controller: timeline,
            nav: NavSpy().nav,
            observeLifecycle: false,
            child: Builder(
              builder: (context) {
                shell = context;
                if (bindRouter) {
                  SiteRoutes.resolver = (uri) => inAppSiteRoute(uri, viewer: viewer, shell: context);
                }
                return const Scaffold(body: SizedBox.expand());
              },
            ),
          ),
        ),
      ),
    );
    return shell;
  }

  /// A page pushed on the app's navigator above the timeline's scope, carrying the forum only, as
  /// `openWorkspaceSection` carries the tabs' controllers. Answers its context.
  Future<BuildContext> pushWorkspacePage(WidgetTester tester, BuildContext shell) async {
    late BuildContext page;
    unawaited(
      Navigator.of(shell).push(
        MaterialPageRoute<void>(
          builder: (_) => ChangeNotifierProvider<FeedController>.value(
            value: shell.read<FeedController>(),
            child: Scaffold(
              body: Builder(
                builder: (context) {
                  page = context;
                  return const SizedBox.expand();
                },
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return page;
  }

  Future<void> openHit(WidgetTester tester, BuildContext from) async {
    unawaited(open(from, hit));
    await tester.pump();
    await settleTimeline(tester);
    await settleTimeline(tester);
  }

  testWidgets('from a page above the timeline scope, a post hit opens the post page through the site router', (
    tester,
  ) async {
    final shell = await pumpApp(tester, bindRouter: true);
    final workspace = await pushWorkspacePage(tester, shell);
    await openHit(tester, workspace);
    expect(find.byType(TimelinePostScreen), findsOneWidget);
    expect(api.to('GET', '/forum/threads/slug-p1'), hasLength(1));
  });

  testWidgets('inside the shell, a post hit opens the post page on the timeline at hand', (tester) async {
    final shell = await pumpApp(tester, bindRouter: false);
    await openHit(tester, shell);
    expect(find.byType(TimelinePostScreen), findsOneWidget);
  });

  testWidgets('with no way to the post page, the discussion page shows the post: never nothing', (tester) async {
    final shell = await pumpApp(tester, bindRouter: false);
    final workspace = await pushWorkspacePage(tester, shell);
    await openHit(tester, workspace);
    expect(find.byType(TimelinePostScreen), findsNothing);
    expect(find.byType(ThreadScreen), findsOneWidget);
  });
}
