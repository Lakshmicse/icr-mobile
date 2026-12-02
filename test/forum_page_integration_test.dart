// The fix round's integration on the Forums side (review R0, R3, R33, 2 Dec 2026): the discussion page knows which
// server it is on when the Home timeline opens it, it gives a timeline post with nothing else to draw a heading, and a
// repost of a post that may not be reposted never starts.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/theme/app_theme.dart';
import 'package:icr_mobile/features/feed/feed_models.dart';
import 'package:icr_mobile/features/feed/forum_json.dart';
import 'package:icr_mobile/features/forum/repost.dart';
import 'package:icr_mobile/features/forum/thread_screen.dart';
import 'package:icr_mobile/features/timeline/timeline_controller.dart';
import 'package:provider/provider.dart';

import 'helpers/feed_fixtures.dart';
import 'helpers/fonts.dart';
import 'helpers/forum_fakes.dart';

const _reader = FeedAuthor(id: 'me', name: 'Rahul Mehta');

void main() {
  setUpAll(loadAppFonts);

  Future<void> settle(WidgetTester tester) async {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
    await tester.pumpAndSettle();
  }

  /// The Home timeline's controller after its server check: the LinkedIn pass unless [main] (portal main answers the
  /// check with 404).
  Future<TimelineController> timelineOn(WidgetTester tester, {required bool main}) async {
    final controller = TimelineController(
      timelineRepositoryOn(
        FakeForum({
          ...timelineQuietRoutes(),
          'GET /timeline': (_) => timelinePage(const []),
          if (main) 'GET /network/relations': (_) => (404, '{"statusCode":404,"message":"Not found"}'),
        }),
      ),
      timers: const _QuietTimers(),
    );
    addTearDown(controller.dispose);
    await tester.runAsync(controller.start);
    expect(controller.capabilities.linkedinPass, !main);
    return controller;
  }

  /// Opens the discussion page the way the app does ([openThreadPage]) from a place under [timeline] (none: a page
  /// pushed above the tabs' providers).
  Future<void> openPage(WidgetTester tester, {TimelineController? timeline, ForumWorld? world}) async {
    tester.view.physicalSize = const Size(780, 6000);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final w = world ?? ForumWorld();
    final api = FakeForum(w.routes());
    Widget home = Builder(
      builder: (context) => Scaffold(
        body: Center(
          child: TextButton(
            key: const ValueKey('open'),
            onPressed: () => openThreadPage(context, repository: forumOn(api), viewer: _reader, slug: ForumWorld.slug),
            child: const Text('Open'),
          ),
        ),
      ),
    );
    if (timeline != null) home = ChangeNotifierProvider<TimelineController>.value(value: timeline, child: home);
    await tester.pumpWidget(MaterialApp(debugShowCheckedModeBanner: false, theme: buildAppTheme(), home: home));
    await tester.tap(find.byKey(const ValueKey('open')));
    await settle(tester);
  }

  Finder key(String k) => find.byKey(ValueKey(k));

  group('the discussion page opened from the app (R0)', () {
    testWidgets('on the LinkedIn pass, handed the timeline by its opener, it offers all six reactions', (tester) async {
      final timeline = await timelineOn(tester, main: false);
      await openPage(tester, timeline: timeline);
      await tester.longPress(key('thread-like'));
      await tester.pumpAndSettle();
      for (final kind in ['LIKE', 'CELEBRATE', 'SUPPORT', 'LOVE', 'INSIGHTFUL', 'FUNNY']) {
        expect(key('reaction:$kind'), findsOneWidget, reason: kind);
      }
    });

    testWidgets('on portal main it offers the four main takes (Love and Funny answer 400 there)', (tester) async {
      final timeline = await timelineOn(tester, main: true);
      await openPage(tester, timeline: timeline);
      await tester.longPress(key('thread-like'));
      await tester.pumpAndSettle();
      for (final kind in ['LIKE', 'CELEBRATE', 'SUPPORT', 'INSIGHTFUL']) {
        expect(key('reaction:$kind'), findsOneWidget, reason: kind);
      }
      expect(key('reaction:LOVE'), findsNothing);
      expect(key('reaction:FUNNY'), findsNothing);
    });
  });

  group('the heading of a timeline post on the discussion page (R33)', () {
    testWidgets('a post with nothing else the page draws keeps its title as a heading', (tester) async {
      await openPage(
        tester,
        world: ForumWorld(kind: 'POST', bodyHtml: ''),
      );
      expect(key('thread-title'), findsOneWidget);
      expect(find.text('Implementing IoT sensors for HVAC efficiency: Best practices?'), findsOneWidget);
    });

    testWidgets('a post with words of its own draws no title (its title is only its opening line)', (tester) async {
      await openPage(
        tester,
        world: ForumWorld(kind: 'POST', bodyHtml: '<p>Our chiller checklist.</p>'),
      );
      expect(key('thread-title'), findsNothing);
    });
  });

  group('repost guard (R3)', () {
    testWidgets('a followers-only post never opens the repost choice, whoever calls', (tester) async {
      const json = ForumJson(apiBase: 'http://api.test/api/v1', viewerId: timelineViewerId);
      final post = json.post(timelineCard('a', audience: 'FOLLOWERS'));
      expect(post.repostable, isFalse);
      late BuildContext place;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) {
              place = context;
              return const Scaffold();
            },
          ),
        ),
      );
      unawaited(
        repostDiscussion(
          place,
          post: post,
          link: Uri.parse('https://icr.org.in/community/a'),
          repository: forumOn(FakeForum(const {})),
          viewer: _reader,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(BottomSheet), findsNothing);
      expect(key('repost-instant'), findsNothing);
    });
  });
}

/// Timers that never fire: the timeline's controller here only says which server this is.
class _QuietTimers extends TimelineTimers {
  const _QuietTimers();

  @override
  Timer periodic(Duration every, void Function() tick) => Timer(const Duration(days: 365), () {});
}
