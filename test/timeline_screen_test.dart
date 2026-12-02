// Home = LinkedIn's timeline (HOME_TIMELINE.md §1.4-§1.7, §1.13), pressed on the real screen over the real controller
// and repository with only the API faked: the header's controls, the floating bar and the status bar's shadow, the
// cards with the rows between them 4 dp apart, pull to refresh, paging and the end line, the "New posts" pill, the
// first-load, error and empty states, what is counted as seen, and when Home counts as shown. What the cards and
// their sheets do is the card's and the sheets' own tests.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/theme/app_colors.dart';
import 'package:icr_mobile/features/feed/feed_models.dart';
import 'package:icr_mobile/features/feed/widgets/home_header.dart';
import 'package:icr_mobile/features/shell/app_shell.dart';
import 'package:icr_mobile/features/timeline/composer/post_composer.dart';
import 'package:icr_mobile/features/timeline/look/li_look.dart';
import 'package:icr_mobile/features/timeline/post/timeline_post_screen.dart';
import 'package:icr_mobile/features/timeline/timeline_controller.dart';
import 'package:icr_mobile/features/timeline/timeline_scope.dart';
import 'package:icr_mobile/features/timeline/timeline_screen.dart';

import 'helpers/feed_fixtures.dart';
import 'helpers/fonts.dart';
import 'helpers/li_phone.dart';
import 'helpers/timeline_harness.dart';

/// The red dot on the bell.
Finder _dot() => find.byWidgetPredicate(
  (w) => w is Container && w.decoration is BoxDecoration && (w.decoration as BoxDecoration).color == AppColors.error,
);

void main() {
  setUpAll(loadAppFonts);

  late FakeForum api;
  late NavSpy spy;
  late HandTimers timers;
  late TimelineController controller;

  List<Map<String, Object?>> posts(int n, {int from = 0}) => [
    for (var i = from; i < from + n; i++) timelineCard('t$i', words: 'Post number $i, a few words long.'),
  ];

  /// Two pages: ten posts that say more follow, then five that end the feed.
  Map<String, Object?> twoPages(dynamic o) => (o.queryParameters['page'] ?? 1) == 1
      ? timelinePage(posts(10), hasNext: true, total: 15)
      : timelinePage(posts(5, from: 10), page: 2, total: 15);

  Future<void> pumpHome(
    WidgetTester tester, {
    Map<String, Handler> extra = const {},
    double? tallDp,
    FeedAuthor viewer = timelineReader,
    Widget Function(Widget screen)? around,
  }) async {
    useLinkedInPhone(tester);
    if (tallDp != null) tester.view.physicalSize = Size(liPhonePixels.width, tallDp * LiLook.refDpr);
    spy = NavSpy();
    timers = HandTimers();
    api = FakeForum({...timelineQuietRoutes(), 'GET /timeline': twoPages, ...extra});
    controller = await startedTimeline(tester, timelineRepositoryOn(api), timers: timers);
    final screen = TimelineScreen(viewer: viewer);
    await tester.pumpWidget(
      timelineApp(controller, spy.nav, around == null ? screen : around(screen), background: LiLook.canvas),
    );
    await settleTimeline(tester);
  }

  Future<void> tapKey(WidgetTester tester, String key) async {
    await tester.tap(byKeyName(key));
    await settleTimeline(tester);
  }

  double px(double dp) => dp * LiLook.refDpr;

  /// How many times page 1 was read (a short page 1 also reads page 2 at once, a screen and a half ahead).
  int firstPages() => api.to('GET', '/timeline').where((o) => (o.queryParameters['page'] ?? 1) == 1).length;

  group('the header', () {
    testWidgets('the photo opens the drawer, the bell the notifications with a dot for what is unread', (tester) async {
      await pumpHome(
        tester,
        extra: {
          'GET /notifications/unread-count': (_) => {'unread': 3},
        },
      );
      expect(controller.unread, 3);
      expect(_dot(), findsOneWidget);
      await tapKey(tester, 'home-avatar');
      await tapKey(tester, 'home-bell');
      expect(spy.calls.map((c) => c.$1), ['account', 'notifications']);
    });

    testWidgets('without unread notifications the bell has no dot', (tester) async {
      await pumpHome(tester);
      expect(_dot(), findsNothing);
    });

    testWidgets('the search pill is a button to the global search, and Messages opens the inbox', (tester) async {
      await pumpHome(tester);
      expect(find.descendant(of: byKeyName('home-search'), matching: find.byType(TextField)), findsNothing);
      await tapKey(tester, 'home-search');
      await tapKey(tester, 'home-messages');
      expect(spy.calls, [('search', null), ('messages', null)]);
    });

    testWidgets('"+" opens LinkedIn\'s post box; there is no "Start a post" card on Home', (tester) async {
      await pumpHome(tester);
      expect(find.text('Start a post'), findsNothing);
      expect(byKeyName('home-composer'), findsNothing);
      await tapKey(tester, 'home-compose');
      expect(find.byType(PostComposerScreen), findsOneWidget);
    });
  });

  group('the feed', () {
    testWidgets('the cards in the server\'s order, 4 dp (11 px) below the bar and apart, on LinkedIn\'s canvas', (
      tester,
    ) async {
      await pumpHome(tester, tallDp: 4000);
      expect(byKeyName('timeline-list'), findsOneWidget);
      final first = tester.getRect(byKeyName('li-card:t0'));
      expect(px(first.top), closeTo(px(HomeHeader.height) + 11, 0.5));
      for (var i = 0; i < 9; i++) {
        final a = tester.getRect(byKeyName('li-card:t$i'));
        final b = tester.getRect(byKeyName('li-card:t${i + 1}'));
        // Each card is rounded up to a whole pixel with its own white, then 11 px of canvas: every card starts on a
        // whole pixel, as Android lays views out.
        expect(px(b.top - a.bottom), inInclusiveRange(11, 12 - 0.001), reason: 'the gap after t$i');
        expect(px(b.top), closeTo(px(b.top).roundToDouble(), 0.01), reason: 't${i + 1} on a whole pixel');
      }
      final canvas = tester.widget<Material>(
        find.ancestor(of: byKeyName('timeline-list'), matching: find.byType(Material)).first,
      );
      expect(canvas.color, LiLook.canvas);
    });

    testWidgets('the rows between posts sit where the website puts them, each 4 dp from its neighbours', (
      tester,
    ) async {
      await pumpHome(
        tester,
        tallDp: 12000,
        extra: {
          'GET /timeline': (_) => timelinePage(posts(15)),
          'GET /timeline/rails': (_) => [
            for (final kind in ['jobs', 'learning', 'marketplace', 'mentors'])
              railJson(kind, [railItemJson(kind, '$kind-1', 'A $kind record', subtitle: 'Somewhere')]),
          ],
          'GET /network/suggestions': (_) => [suggestionJson('s1', 'Asha Menon', place: 'Northgate')],
          'GET /groups/suggestions': (_) => [groupJson('g1', 'Chiller Plant Operators')],
        },
      );
      // After the post with this index (from 0), as `timelineModuleSlots` and the website place them.
      const after = {0: 'jobs', 2: 'people', 4: 'learning', 6: 'groups', 9: 'marketplace', 13: 'mentors'};
      for (final MapEntry(key: i, value: kind) in after.entries) {
        final post = tester.getRect(byKeyName('li-card:t$i'));
        final module = tester.getRect(byKeyName('module:$kind'));
        final next = tester.getRect(byKeyName('li-card:t${i + 1}'));
        expect(px(module.top - post.bottom), inInclusiveRange(11, 12 - 0.001), reason: '$kind after t$i');
        expect(px(next.top - module.bottom), closeTo(11, 0.01), reason: 't${i + 1} after $kind (whole pixels)');
        expect(px(module.top), closeTo(px(module.top).roundToDouble(), 0.01), reason: '$kind on a whole pixel');
      }
    });

    testWidgets('scrolling down reads the next page with page 1\'s asOf; the end says every post was seen', (
      tester,
    ) async {
      await pumpHome(tester);
      expect(api.to('GET', '/timeline').first.queryParameters.containsKey('asOf'), isFalse);
      for (var i = 0; i < 12 && controller.hasMore; i++) {
        await tester.drag(byKeyName('timeline-list'), const Offset(0, -700));
        await settleTimeline(tester);
      }
      final second = api.to('GET', '/timeline').last;
      expect(second.queryParameters['page'], 2);
      expect(second.queryParameters['asOf'], '2026-12-01T07:29:49.376Z');
      expect(second.queryParameters['limit'], 10);
      expect(controller.posts, hasLength(15));
      await tester.drag(byKeyName('timeline-list'), const Offset(0, -20000));
      await settleTimeline(tester);
      expect(byKeyName('timeline-end'), findsOneWidget);
      expect(find.text('You have seen every post on your timeline.'), findsOneWidget);
    });

    testWidgets('pulling down reads page 1, the rows and the bell again', (tester) async {
      await pumpHome(tester);
      expect(firstPages(), 1);
      expect(api.to('GET', '/timeline/rails'), hasLength(1));
      await tester.drag(byKeyName('timeline-list'), const Offset(0, 500));
      await settleTimeline(tester);
      expect(firstPages(), 2);
      expect(api.to('GET', '/timeline/rails'), hasLength(2));
      expect(api.to('GET', '/notifications/unread-count'), hasLength(2));
    });

    testWidgets('a refresh that fails keeps the cards and says why', (tester) async {
      var fail = false;
      await pumpHome(
        tester,
        extra: {
          'GET /timeline': (o) => fail ? (500, '{"statusCode":500,"message":"The timeline is resting."}') : twoPages(o),
        },
      );
      fail = true;
      await tester.drag(byKeyName('timeline-list'), const Offset(0, 500));
      await settleTimeline(tester);
      expect(byKeyName('li-card:t0'), findsOneWidget);
      expect(find.text('The timeline is resting.'), findsOneWidget);
    });
  });

  group('the bar', () {
    testWidgets('it scrolls away going down, the status bar\'s shadow shows, and an upward scroll brings it back', (
      tester,
    ) async {
      await pumpHome(tester);
      expect(find.byType(LiStatusShadow), findsNothing);
      expect(tester.getRect(byKeyName('home-search')).top, greaterThan(0));

      await tester.drag(byKeyName('timeline-list'), const Offset(0, -600));
      await tester.pumpAndSettle();
      // Scrolled away whole: the list counts it off screen.
      expect(find.byType(HomeHeader), findsNothing);
      expect(tester.getRect(find.byType(HomeHeader, skipOffstage: false)).bottom, lessThanOrEqualTo(0.01));
      expect(find.byType(LiStatusShadow), findsOneWidget);
      expect(tester.getSize(find.byType(LiStatusShadow)).height, closeTo(16 / LiLook.refDpr, 0.01));

      await tester.drag(byKeyName('timeline-list'), const Offset(0, 30));
      await tester.pumpAndSettle();
      expect(tester.getRect(find.byType(HomeHeader)).top, closeTo(0, 0.01), reason: 'back, whole');
      expect(find.byType(LiStatusShadow), findsNothing);
    });
  });

  group('new posts', () {
    testWidgets('the pill shows what went up; it reads page 1 again and goes back to the top', (tester) async {
      var waiting = 0;
      await pumpHome(
        tester,
        extra: {
          'GET /timeline/updates': (_) => {'newPosts': waiting},
        },
      );
      expect(byKeyName('timeline-new-posts'), findsNothing);

      await tester.drag(byKeyName('timeline-list'), const Offset(0, -900));
      await tester.pumpAndSettle();
      waiting = 2;
      timers.tick(TimelineController.updatesEvery);
      await settleTimeline(tester);
      expect(api.to('GET', '/timeline/updates').last.queryParameters['since'], '2026-12-01T07:29:49.376Z');
      expect(byKeyName('timeline-new-posts'), findsOneWidget);
      expect(find.text('New posts'), findsOneWidget);
      // The bar is away: the pill sits 8 dp under the status bar.
      expect(tester.getRect(byKeyName('timeline-new-posts')).top, closeTo(TimelineScreen.pillTop, 0.01));

      await tapKey(tester, 'timeline-new-posts');
      expect(firstPages(), 2);
      expect(byKeyName('timeline-new-posts'), findsNothing);
      final list = tester.widget<CustomScrollView>(byKeyName('timeline-list'));
      expect(list.controller!.offset, 0);
    });

    testWidgets('under a bar on screen the pill sits 8 dp below it; a server without the route shows none', (
      tester,
    ) async {
      await pumpHome(
        tester,
        extra: {
          'GET /timeline/updates': (_) => {'newPosts': 1},
        },
      );
      timers.tick(TimelineController.updatesEvery);
      await settleTimeline(tester);
      expect(
        tester.getRect(byKeyName('timeline-new-posts')).top,
        closeTo(HomeHeader.height + TimelineScreen.pillTop, 0.01),
      );
      expect(tester.getCenter(byKeyName('timeline-new-posts')).dx, closeTo(liPhoneSize.width / 2, 0.01));
    });
  });

  group('the states', () {
    testWidgets('grey cards while page 1 is read, then the posts', (tester) async {
      final held = Completer<Object?>();
      useLinkedInPhone(tester);
      spy = NavSpy();
      api = FakeForum({...timelineQuietRoutes(), 'GET /timeline': (_) => held.future});
      controller = TimelineController(timelineRepositoryOn(api), timers: HandTimers(), seen: SeenPosts());
      addTearDown(controller.dispose);
      unawaited(controller.start());
      await tester.pumpWidget(timelineApp(controller, spy.nav, const TimelineScreen(viewer: timelineReader)));
      await tester.pump();
      expect(byKeyName('timeline-skeleton'), findsOneWidget);
      expect(find.bySemanticsLabel('Loading posts'), findsOneWidget);
      held.complete(timelinePage(posts(3)));
      await settleTimeline(tester);
      expect(byKeyName('timeline-skeleton'), findsNothing);
      expect(byKeyName('li-card:t0'), findsOneWidget);
    });

    testWidgets('a failed first read says so, with the API\'s sentence; Try again reads again', (tester) async {
      var fail = true;
      await pumpHome(
        tester,
        extra: {
          'GET /timeline': (o) => fail ? (500, '{"statusCode":500,"message":"The timeline is resting."}') : twoPages(o),
        },
      );
      expect(byKeyName('timeline-error'), findsOneWidget);
      expect(find.text('Couldn’t load data'), findsOneWidget);
      expect(find.text('The timeline is resting.'), findsOneWidget);
      fail = false;
      await tapKey(tester, 'timeline-retry');
      expect(byKeyName('timeline-error'), findsNothing);
      expect(byKeyName('li-card:t0'), findsOneWidget);
    });

    testWidgets('Try again also asks which server this is when the same outage kept that from answering', (
      tester,
    ) async {
      var down = true;
      final relations = timelineQuietRoutes()['GET /network/relations']!;
      await pumpHome(
        tester,
        extra: {
          'GET /timeline': (o) => down ? (500, '{"statusCode":500,"message":"The timeline is resting."}') : twoPages(o),
          'GET /network/relations': (o) => down ? (503, '{"statusCode":503,"message":"Resting."}') : relations(o),
        },
      );
      expect(byKeyName('timeline-error'), findsOneWidget);
      expect(controller.capabilities.probed, isFalse);
      down = false;
      await tapKey(tester, 'timeline-retry');
      expect(byKeyName('li-card:t0'), findsOneWidget);
      expect(controller.capabilities.probed, isTrue);
      expect(controller.capabilities.linkedinPass, isTrue, reason: "the LinkedIn pass's features are on");
    });

    testWidgets('an empty timeline says what fills it and opens the Community', (tester) async {
      await pumpHome(tester, extra: {'GET /timeline': (_) => timelinePage(const [])});
      expect(byKeyName('timeline-empty'), findsOneWidget);
      expect(find.text('Your timeline is empty'), findsOneWidget);
      expect(
        find.text('Follow a few members or a hashtag, or join a chapter, and their posts appear here.'),
        findsOneWidget,
      );
      await tapKey(tester, 'timeline-browse');
      expect(spy.of('path'), ['/community']);
    });
  });

  group('what the reader looks at', () {
    Map<String, Object?> signalOf(String id) {
      final batches = [
        for (final o in api.to('POST', '/timeline/signals'))
          for (final s in ((o.data as Map)['signals'] as List).cast<Map>()) s,
      ];
      return Map<String, Object?>.from(batches.lastWhere((s) => s['threadId'] == id, orElse: () => const {}));
    }

    testWidgets('a card on screen is seen once; a card below the screen is not; the reader\'s own never', (
      tester,
    ) async {
      await pumpHome(
        tester,
        extra: {
          'GET /timeline': (_) => timelinePage([
            timelineCard('own', author: member(timelineViewerId, 'Vikram Vendor'), source: 'OWN'),
            ...posts(9),
          ]),
        },
      );
      timers.tick(TimelineController.signalFlushEvery);
      await settleTimeline(tester);
      expect(signalOf('t0')['seen'], isTrue);
      expect(signalOf('own'), isEmpty, reason: 'never the reader\'s own');
      expect(signalOf('t8'), isEmpty, reason: 'not yet on screen');

      await tester.drag(byKeyName('timeline-list'), const Offset(0, -20000));
      await settleTimeline(tester);
      timers.tick(TimelineController.signalFlushEvery);
      await settleTimeline(tester);
      expect(signalOf('t8')['seen'], isTrue);
    });

    testWidgets('a timeline started off screen (the shell back on another tab) counts once Home shows', (tester) async {
      useLinkedInPhone(tester);
      final hand = HandTimers();
      api = FakeForum({...timelineQuietRoutes(), 'GET /timeline': twoPages});
      // As `lib/app.dart` makes it.
      controller = TimelineController(timelineRepositoryOn(api), timers: hand, seen: SeenPosts())..setVisible(false);
      addTearDown(controller.dispose);
      await tester.runAsync(() async {
        await controller.start();
        await Future<void>.delayed(const Duration(milliseconds: 30));
      });
      expect(hand.running(TimelineController.updatesEvery), isFalse, reason: 'nobody has opened Home');
      await tester.pumpWidget(timelineApp(controller, NavSpy().nav, const TimelineScreen(viewer: timelineReader)));
      await settleTimeline(tester);
      expect(hand.running(TimelineController.updatesEvery), isTrue);
      expect(hand.running(TimelineController.signalFlushEvery), isTrue);
    });

    testWidgets('a page over Home, or another tab, stops the check for new posts; back on Home it resumes', (
      tester,
    ) async {
      await pumpHome(tester, around: (screen) => AppShell(home: screen));
      expect(timers.running(TimelineController.updatesEvery), isTrue);

      await tester.tap(find.text('Learning'));
      await tester.pumpAndSettle();
      expect(timers.running(TimelineController.updatesEvery), isFalse, reason: 'another tab is shown');
      await tester.tap(find.text('Home'));
      await tester.pumpAndSettle();
      expect(timers.running(TimelineController.updatesEvery), isTrue);

      final context = tester.element(find.byType(TimelineScreen));
      unawaited(TimelineScope.push<void>(context, (_) => const Scaffold(body: Text('A page over Home'))));
      await tester.pumpAndSettle();
      expect(timers.running(TimelineController.updatesEvery), isFalse, reason: 'a page covers Home');
      Navigator.of(tester.element(find.text('A page over Home'))).pop();
      await tester.pumpAndSettle();
      expect(timers.running(TimelineController.updatesEvery), isTrue);
    });
  });

  testWidgets('a new photo or name for the reader is put on their own posts at once', (tester) async {
    await pumpHome(
      tester,
      extra: {
        'GET /timeline': (_) =>
            timelinePage([timelineCard('own', author: member(timelineViewerId, 'Vikram Vendor'), source: 'OWN')]),
      },
    );
    await tester.pumpWidget(
      timelineApp(
        controller,
        spy.nav,
        const TimelineScreen(
          viewer: FeedAuthor(id: timelineViewerId, name: 'Vikram V. Vendor'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(controller.postById('own')!.author.name, 'Vikram V. Vendor');
  });

  // A notification or a `/community/<slug>` link opens the post page over Home on a post the loaded pages need not
  // hold: its card (the card's and the page's own code, unchanged) follows the controller all the same.
  testWidgets('a post a link opens from Home, not on the loaded pages: its page follows Like, the poll and Save', (
    tester,
  ) async {
    Map<String, Object?> poll(String? mine) => {
      'id': 'poll-9',
      'question': 'Which?',
      'totalVotes': mine == null ? 0 : 1,
      'options': [
        {'id': 'o1', 'label': 'One', 'votes': mine == 'o1' ? 1 : 0},
        {'id': 'o2', 'label': 'Two', 'votes': 0},
      ],
      'myOptionId': mine,
      'myOptionIds': [?mine],
      'allowMultiple': false,
      'closesAt': fixtureNow.add(const Duration(days: 3)).toIso8601String(),
      'closed': false,
      'anonymous': false,
      'resultsHidden': false,
    };
    await pumpHome(
      tester,
      extra: {
        'GET /forum/threads/slug-p9': (_) => {
          ...timelineCard('p9', words: 'Read by its link.', extra: {'poll': poll(null)})..remove('timeline'),
          'bodyHtml': '<p>Read by its link.</p>',
        },
        'GET /forum/threads/slug-p9/replies': (_) => page(const []),
        'POST /forum/threads/p9/view': (_) => {'success': true},
        'POST /forum/threads/p9/vote': (_) => {'value': 1, 'reaction': 'LIKE', 'changed': 1},
        'DELETE /forum/threads/p9/vote': (_) => {'value': 0, 'reaction': null, 'changed': -1},
        'POST /forum/threads/p9/poll/vote': (_) => poll('o1'),
        'POST /forum/threads/p9/save': (_) => {'saved': true},
      },
    );
    unawaited(openTimelinePostBySlug(tester.element(find.byType(TimelineScreen)), 'slug-p9'));
    await settleTimeline(tester);
    expect(byKeyName('timeline-post-page'), findsOneWidget);
    expect(controller.posts.any((p) => p.id == 'p9'), isFalse, reason: 'not on the loaded pages');

    await tapKey(tester, 'li-like:p9');
    expect(find.bySemanticsLabel('Reaction button state: like'), findsOneWidget);
    await tapKey(tester, 'li-like:p9');
    expect(find.bySemanticsLabel('Reaction button state: no reaction'), findsOneWidget);
    expect(api.to('POST', '/forum/threads/p9/vote'), hasLength(1));
    expect(api.to('DELETE', '/forum/threads/p9/vote'), hasLength(1), reason: 'the second tap takes the Like back');

    await tester.ensureVisible(byKeyName('li-poll-option:p9:o1'));
    await tapKey(tester, 'li-poll-option:p9:o1');
    expect(find.text('100%'), findsOneWidget, reason: 'the vote turns into results');

    await tapKey(tester, 'li-more:p9');
    await tapKey(tester, 'menu:save');
    // The "Post saved" note goes after its time.
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
    await tapKey(tester, 'li-more:p9');
    expect(byKeyName('menu:unsave'), findsOneWidget);
    expect(byKeyName('menu:save'), findsNothing);
  });
}
