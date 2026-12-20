@Tags(['golden'])
library;

import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/theme/app_theme.dart';
import 'package:icr_mobile/features/groups/data/demo_groups_repository.dart';
import 'package:icr_mobile/features/groups/data/group_models.dart';
import 'package:icr_mobile/features/groups/data/groups_repository.dart';
import 'package:icr_mobile/features/groups/data/post_places.dart';
import 'package:icr_mobile/features/groups/directory/groups_screen.dart';
import 'package:icr_mobile/features/groups/group_tips_store.dart';
import 'package:icr_mobile/features/groups/groups_controller.dart';
import 'package:icr_mobile/features/groups/groups_scope.dart';
import 'package:icr_mobile/features/timeline/look/li_look.dart';
import 'package:icr_mobile/features/timeline/timeline_scope.dart';

import '../helpers/account_harness.dart' show FakeApi;
import '../helpers/fonts.dart';
import '../helpers/groups_harness.dart';
import '../helpers/li_phone.dart';
import '../helpers/timeline_harness.dart' show NavSpy;

/// The Groups page (docs/groups/GROUPS.md §2.1) on LinkedIn's reference phone (1080 x 2400 px at 2.625 px per dp, a
/// 24 dp status bar and a 24 dp gesture bar), so each golden lies over the capture it was built to: My groups over
/// `li/groups/m13-your-groups.png`, its empty state over `g02-mygroups.png`, Discover over `g04-discover.png`, the
/// row's sheet over `m14-row-more.png`. The groups and people are the demo's invented ones, with its bundled
/// pictures; nothing of the captures' people or groups is used.
/// Refresh with `flutter test --update-goldens --tags golden test/golden/groups_directory_golden_test.dart`.
void main() {
  setUpAll(loadAppFonts);

  _golden('My groups: two invitations over the groups the reader is in, and the footer', (tester) async {
    final groups = _demo(tester, _GoldenDemo());
    await _pumpPage(tester, groups, const GroupsScreen(clock: _clock));
    await expectLater(await _shot(tester), matchesGoldenFile('goldens/groups_mine.png'));
  });

  _golden("My groups with nothing in it: LinkedIn's \"Discover groups\" (g02)", (tester) async {
    final api = groupsApi({'GET /groups/mine': (_) => groupsFixture('groups-mine-empty.json')});
    await _pumpPage(tester, _api(api), const GroupsScreen(clock: _clock), live: true);
    await expectLater(await _shot(tester), matchesGoldenFile('goldens/groups_mine_empty.png'));
  });

  _golden('Requested: two requests, each with Withdraw', (tester) async {
    final groups = _demo(tester, _GoldenDemo());
    await _pumpPage(tester, groups, const GroupsScreen(tab: GroupsTab.requested, clock: _clock));
    await expectLater(await _shot(tester), matchesGoldenFile('goldens/groups_requested.png'));
  });

  _golden("Requested with nothing waiting: LinkedIn's layout in the website's words", (tester) async {
    final api = groupsApi({'GET /groups/mine': (_) => groupsFixture('groups-mine-owner-manager.json')});
    await _pumpPage(tester, _api(api), const GroupsScreen(tab: GroupsTab.requested, clock: _clock), live: true);
    await expectLater(await _shot(tester), matchesGoldenFile('goldens/groups_requested_empty.png'));
  });

  _golden('Discover: the count and the grid, every pill state (g04)', (tester) async {
    final groups = _demo(tester, DemoGroupsRepository(now: _clock()));
    await _pumpPage(tester, groups, const GroupsScreen(tab: GroupsTab.discover, clock: _clock));
    await expectLater(await _shot(tester), matchesGoldenFile('goldens/groups_discover.png'));
  });

  _golden('Discover searching "chiller": the words in the field, what they found', (tester) async {
    final groups = _demo(tester, DemoGroupsRepository(now: _clock()));
    await _pumpPage(tester, groups, const GroupsScreen(search: 'chiller', clock: _clock));
    await expectLater(await _shot(tester), matchesGoldenFile('goldens/groups_discover_search.png'));
  });

  _golden("A My groups row's ⋮ sheet (m14)", (tester) async {
    final groups = _demo(tester, DemoGroupsRepository(now: _clock()));
    await _pumpPage(tester, groups, const GroupsScreen(clock: _clock));
    await tester.tap(find.byKey(const ValueKey('groups-row-more:pune-site-heads')));
    await tester.pumpAndSettle();
    await expectLater(await _shot(tester), matchesGoldenFile('goldens/groups_row_sheet.png'));
  });
}

/// The moment every age is counted from.
DateTime _clock() => DateTime(2026, 12, 3, 12);

const _frame = ValueKey('frame');

/// A golden drawn with real shadows (flutter_test draws every shadow hard-edged unless told otherwise), the flag put
/// back before the test ends, as the framework checks.
void _golden(String description, Future<void> Function(WidgetTester tester) body) {
  testWidgets(description, (tester) async {
    debugDisableShadows = false;
    try {
      await body(tester);
    } finally {
      debugDisableShadows = true;
    }
  });
}

/// The session's controllers over the demo's invented groups (its bundled pictures); the timeline's is never started.
GroupsController _demo(WidgetTester tester, GroupsRepository repository) {
  final timeline = groupsTimelineController(groupsApi(const {}));
  final groups = GroupsController(repository, timeline: timeline, tips: MemoryGroupTipsStore(), clock: _clock);
  addTearDown(groups.dispose);
  return groups;
}

/// The session's controllers over [api] (the samples).
GroupsController _api(FakeApi api) => groupsControllerOn(api, timeline: groupsTimelineController(api), clock: _clock);

/// [page] as the app's home on the reference phone (its status and gesture bars), inside the groups' and the
/// timeline's scopes; the frame is the whole app, so a sheet or a toast is in the shot. [live] lets the fake API's
/// answers (on the real event loop) arrive.
Future<void> _pumpPage(WidgetTester tester, GroupsController groups, Widget page, {bool live = false}) async {
  useLinkedInPhone(tester);
  tester.view.padding = const FakeViewPadding(top: 63, bottom: 63);
  tester.view.viewPadding = const FakeViewPadding(top: 63, bottom: 63);
  final timeline = groups.timeline;
  await tester.pumpWidget(
    RepaintBoundary(
      key: _frame,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildAppTheme(),
        home: GroupsScope(
          groups: groups,
          nav: GroupsNavSpy().nav,
          places: GroupPostPlaces(groups),
          child: TimelineScope(controller: timeline, nav: NavSpy().nav, observeLifecycle: false, child: page),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  if (live) {
    await settleGroups(tester);
    await settleGroups(tester);
  }
  await _precache(tester);
}

Future<void> _precache(WidgetTester tester) async {
  await tester.runAsync(() async {
    for (final element in find.byType(Image).evaluate()) {
      await precacheImage((element.widget as Image).image, element);
    }
  });
  await tester.pumpAndSettle();
}

/// The frame at the reference density (1080 px wide), so the file can be laid over a capture.
Future<ui.Image> _shot(WidgetTester tester) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(_frame));
  late ui.Image image;
  await tester.runAsync(() async => image = await boundary.toImage(pixelRatio: LiLook.refDpr));
  return image;
}

/// The demo's world with one more invitation (no inviter, one that only asks: both of the row's other forms) and one
/// more request, so the goldens show two of each.
class _GoldenDemo extends DemoGroupsRepository {
  _GoldenDemo() : super(now: _clock());

  Future<GroupSummary> _one(String words) async => (await directory(search: words)).items.first;

  @override
  Future<List<GroupInvitation>> invitations() async => [
    GroupInvitation(
      group: (await _one('workplace')).copyWith(viewerStatus: GroupStanding.invited),
      invitedAt: now.subtract(const Duration(hours: 3)),
      needsApproval: true,
    ),
    ...await super.invitations(),
  ];

  @override
  Future<GroupListPage<GroupSummary>> mine({int page = 1, int limit = 100}) async {
    final read = await super.mine(page: page, limit: limit);
    final asked = (await _one('net-zero')).copyWith(viewerStatus: GroupStanding.requested);
    final rows = [...read.items, asked]..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return GroupListPage(items: rows, page: 1, total: rows.length);
  }
}
