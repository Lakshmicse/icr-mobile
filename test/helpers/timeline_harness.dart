import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/theme/app_theme.dart';
import 'package:icr_mobile/features/feed/feed_models.dart';
import 'package:icr_mobile/features/timeline/data/demo_timeline_repository.dart';
import 'package:icr_mobile/features/timeline/data/timeline_models.dart';
import 'package:icr_mobile/features/timeline/data/timeline_repository.dart';
import 'package:icr_mobile/features/timeline/timeline_controller.dart';
import 'package:icr_mobile/features/timeline/timeline_nav.dart';
import 'package:icr_mobile/features/timeline/timeline_scope.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';

/// What the Home screen's and the modules' tests share: the timeline's ways out recorded instead of followed, timers
/// ticked by hand, the controller started over a fake API, and the JSON of the rows between posts.

/// Every way out of the timeline, recorded: `(what, argument)` in the order they were asked.
class NavSpy {
  final calls = <(String, Object?)>[];

  /// The arguments of one kind of call (`'path'`, `'profile'`, `'railTab'`…).
  List<Object?> of(String what) => [
    for (final c in calls)
      if (c.$1 == what) c.$2,
  ];

  late final TimelineNav nav = TimelineNav(
    openProfile: (context, id) async => calls.add(('profile', id)),
    openCompany: (context, id) async => calls.add(('company', id)),
    openPath: (context, path) async => calls.add(('path', path)),
    openLink: (context, href) async => calls.add(('link', href)),
    openMessages: (context, {userId}) async => calls.add(('messages', userId)),
    openVideo: (context, url) async => calls.add(('video', url)),
    openNotifications: (context) async => calls.add(('notifications', null)),
    openSearch: (context) async => calls.add(('search', null)),
    openAccount: (context) async => calls.add(('account', null)),
    openRailTab: (context, kind) => calls.add(('railTab', kind)),
    report: (context, post, {reply}) async {
      calls.add(('report', post.id));
      return false;
    },
    confirmBlock: (context, member) async {
      calls.add(('block', member.id));
      return false;
    },
    share: (context, text, link) async => calls.add(('share', link.toString())),
    copyLink: (context, link) async => calls.add(('copy', link.toString())),
  );
}

/// The 5 s signals flush, the 60 s new-posts check and the 10 ms window that gathers relation asks, each run only
/// when the test ticks it ([tick]): a widget test's clock is fake, and a real timer still pending when it ends fails
/// it.
class HandTimers extends TimelineTimers {
  final made = <HandTimer>[];

  @override
  Timer periodic(Duration every, void Function() tick) {
    final timer = HandTimer(every, tick);
    made.add(timer);
    return timer;
  }

  @override
  Timer once(Duration after, void Function() fire) {
    late final HandTimer timer;
    timer = HandTimer(after, () {
      timer.cancel();
      fire();
    });
    made.add(timer);
    return timer;
  }

  /// Runs every live timer of [every] once.
  void tick(Duration every) {
    for (final t in [...made]) {
      if (t.every == every && t.isActive) t.callback();
    }
  }

  /// Whether a timer of [every] is running (polling for new posts, flushing signals).
  bool running(Duration every) => made.any((t) => t.every == every && t.isActive);
}

class HandTimer implements Timer {
  HandTimer(this.every, this.callback);

  final Duration every;
  final void Function() callback;
  bool _active = true;

  @override
  void cancel() => _active = false;

  @override
  bool get isActive => _active;

  @override
  int get tick => 0;
}

/// A controller over [repository], started (page 1, the rows, the probe and the bell read) on the real event loop,
/// disposed when the test ends.
Future<TimelineController> startedTimeline(
  WidgetTester tester,
  TimelineRepository repository, {
  HandTimers? timers,
  DateTime Function()? clock,
}) async {
  final controller = TimelineController(repository, timers: timers ?? HandTimers(), seen: SeenPosts(), clock: clock);
  addTearDown(controller.dispose);
  await tester.runAsync(() async {
    await controller.start();
    await Future<void>.delayed(const Duration(milliseconds: 30));
  });
  return controller;
}

/// The Home timeline's controller (the demo content, timers by hand) and a recording nav, as `lib/app.dart` provides
/// them above the shell: for a test whose shell opens a post (a `/community/<slug>` link, a forum notification).
List<SingleChildWidget> timelineProviders() => [
  ChangeNotifierProvider<TimelineController>(
    create: (_) => TimelineController(DemoTimelineRepository(), timers: HandTimers(), seen: SeenPosts()),
  ),
  Provider<TimelineNav>.value(value: NavSpy().nav),
];

/// [child] under the timeline's scope in the app's theme, inside a white page (the shell's own `Scaffold` in the
/// app).
Widget timelineApp(TimelineController controller, TimelineNav nav, Widget child, {Color background = Colors.white}) =>
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      home: TimelineScope(
        controller: controller,
        nav: nav,
        observeLifecycle: false,
        child: Scaffold(backgroundColor: background, body: child),
      ),
    );

/// Lets answers that wait on the real event loop (the fake API's) arrive, then draws.
Future<void> settleTimeline(WidgetTester tester) async {
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
  await tester.pumpAndSettle();
}

// --- the rows between posts, as the API sends them ---------------------------------------------------------------

/// A person in `GET /network/suggestions` (`ConnectionSuggestionDto`).
Map<String, Object?> suggestionJson(
  String id,
  String name, {
  String? headline,
  String? company,
  String signal = 'COMPANY',
  int? count,
  String? place,
  List<Map<String, Object?>> mutuals = const [],
  int mutualCount = 0,
}) {
  final parts = name.split(' ');
  return {
    'id': id,
    'profileSlug': null,
    'firstName': parts.first,
    'lastName': parts.skip(1).join(' '),
    'avatarUrl': null,
    'headline': headline,
    'company': company,
    'coverImage': null,
    'score': 50,
    'reason': {'signal': signal, 'count': ?count, 'name': ?place},
    'mutualCount': mutualCount,
    'mutuals': mutuals,
  };
}

/// A group in `GET /groups/suggestions` (`GroupSuggestionDto`).
Map<String, Object?> groupJson(
  String id,
  String name, {
  int members = 12,
  bool private = false,
  String joinApproval = 'ANYONE',
  String signal = 'POPULAR',
  int? count,
  String? topic,
}) => {
  'id': id,
  'slug': 'slug-$id',
  'name': name,
  'description': 'About $name.',
  'logoUrl': null,
  'coverUrl': null,
  'visibility': private ? 'PRIVATE' : 'PUBLIC',
  'listed': true,
  'topics': const <String>[],
  'industries': const <String>[],
  'location': null,
  'memberCount': members,
  'joinApproval': joinApproval,
  'viewerRole': null,
  'viewerStatus': null,
  'score': 10,
  'reason': {'signal': signal, 'count': ?count, 'name': ?topic},
};

/// One record of `GET /timeline/rails`.
Map<String, Object?> railItemJson(
  String kind,
  String id,
  String title, {
  String? subtitle,
  String? meta,
  Map<String, Object?>? stat,
  Map<String, Object?> reason = const {'signal': 'POPULAR'},
}) => {
  'id': id,
  'kind': kind,
  'title': title,
  'subtitle': subtitle,
  'meta': meta,
  'imageUrl': null,
  'href': switch (kind) {
    'jobs' => '/jobs/$id',
    'learning' => '/learning/professional-development/$id',
    'marketplace' => '/companies/$id',
    _ => '/mentorship/mentors/$id',
  },
  'stat': stat,
  'reason': reason,
};

/// A row of `GET /timeline/rails`.
Map<String, Object?> railJson(String kind, List<Map<String, Object?>> items) => {'kind': kind, 'items': items};

/// The reader as a test's header draws them.
const timelineReader = FeedAuthor(id: 'cmuwohhe7000gmyasu76joi1p', name: 'Vikram Vendor');

/// Keys every test finds by.
Finder byKeyName(String key) => find.byKey(ValueKey(key));

/// A person's suggestion the way the module's rows hold it (for a test of a row alone).
PersonSuggestion personOf(String id, String name, {String? headline}) => PersonSuggestion(
  person: FeedAuthor(id: id, name: name, headline: headline),
  reason: const SuggestionReason(signal: SuggestionSignal.followsYou),
);
