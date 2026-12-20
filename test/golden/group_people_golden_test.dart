@Tags(['golden'])
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/api/api_error.dart';
import 'package:icr_mobile/core/theme/app_theme.dart';
import 'package:icr_mobile/features/groups/data/demo_groups_repository.dart';
import 'package:icr_mobile/features/groups/data/group_models.dart';
import 'package:icr_mobile/features/groups/data/post_places.dart';
import 'package:icr_mobile/features/groups/group_tips_store.dart';
import 'package:icr_mobile/features/groups/groups_controller.dart';
import 'package:icr_mobile/features/groups/groups_nav.dart';
import 'package:icr_mobile/features/groups/people/invite_screen.dart';
import 'package:icr_mobile/features/groups/people/people_screen.dart';
import 'package:icr_mobile/features/timeline/data/demo_timeline_repository.dart';
import 'package:icr_mobile/features/timeline/timeline_controller.dart';
import 'package:icr_mobile/features/timeline/timeline_nav.dart';
import 'package:provider/provider.dart';

import '../helpers/fonts.dart';
import '../helpers/timeline_harness.dart' show HandTimers, NavSpy;
import 'groups_kit_golden_test.dart' show groupsPhone, shadowedGolden, shot;

/// The people page and the invite page (docs/groups/GROUPS.md §2.11-2.12) on LinkedIn's reference phone (1080 x 2400
/// px at 2.625 px per dp, a 24 dp status bar and a 24 dp gesture bar), drawn from the demo's invented groups and people
/// (bundled photos) on a fixed day, so each golden lies over the capture it was built to: `m07-members.png` for the
/// members list, `m08-member-row-menu.png` for a person's sheet, `m09-invite.png` for the invite page. The words are
/// ICR's; nothing of the captures' people or groups is used.
/// Refresh with `flutter test --update-goldens --tags golden test/golden/group_people_golden_test.dart`.
void main() {
  setUpAll(loadAppFonts);

  shadowedGolden("the members list as a member: the reader's own row first, then the API's order, ⋮ only where its "
      'sheet has a row', (tester) async {
    final world = await _World.make(tester);
    await world.openPeople(tester, _pune);
    await expectLater(await shot(tester), matchesGoldenFile('goldens/group_members.png'));
  });

  shadowedGolden('the members list with a filter set: the pill filled and counted, Reset, no own row', (tester) async {
    final world = await _World.make(tester);
    await world.openPeople(tester, _pune);
    await _openSheet(tester, _key('people-filter:location'));
    await tester.tap(_key('filter-value:Pune'));
    await tester.pump();
    await tester.tap(_key('filter-show'));
    await world.settle(tester);
    await expectLater(await shot(tester), matchesGoldenFile('goldens/group_members_filtered.png'));
  });

  shadowedGolden("a filter's sheet: its values with their counts, one ticked, Reset and Show results", (tester) async {
    final world = await _World.make(tester);
    await world.openPeople(tester, _pune);
    await _openSheet(tester, _key('people-filter:location'));
    await tester.tap(_key('filter-value:Pune'));
    await tester.pump();
    await expectLater(await shot(tester), matchesGoldenFile('goldens/group_filter_sheet.png'));
  });

  shadowedGolden("an owner's sheet on a member: Connect, the roles the person does not hold, removal", (tester) async {
    final world = await _World.make(tester);
    await world.openPeople(tester, _heads);
    await tester.ensureVisible(_key('people-row-more:demo-ishaan'));
    await tester.pump();
    await _openSheet(tester, _key('people-row-more:demo-ishaan'));
    await expectLater(await shot(tester), matchesGoldenFile('goldens/group_person_sheet_owner.png'));
  });

  shadowedGolden('the admins list as its owner: the reader in place without buttons', (tester) async {
    final world = await _World.make(tester);
    await world.openPeople(tester, _heads, list: GroupPeopleList.admins);
    await expectLater(await shot(tester), matchesGoldenFile('goldens/group_admins.png'));
  });

  shadowedGolden('the requests: the day asked, the note, Decline and Approve', (tester) async {
    final world = await _World.make(tester);
    await world.openPeople(tester, _heads, list: GroupPeopleList.requests);
    await expectLater(await shot(tester), matchesGoldenFile('goldens/group_requests.png'));
  });

  shadowedGolden('no invitation waiting, for someone who may invite: "Build your community"', (tester) async {
    final world = await _World.make(tester);
    await world.repository.remove(_heads, 'demo-rohan');
    await world.openPeople(tester, _heads, list: GroupPeopleList.invited);
    await expectLater(await shot(tester), matchesGoldenFile('goldens/group_invited_empty.png'));
  });

  shadowedGolden('nobody blocked', (tester) async {
    final world = await _World.make(tester);
    await world.openPeople(tester, _heads, list: GroupPeopleList.blocked);
    await expectLater(await shot(tester), matchesGoldenFile('goldens/group_blocked_empty.png'));
  });

  shadowedGolden("the invite page as an owner: connections first, someone who asked, someone invited already", (
    tester,
  ) async {
    final world = await _World.make(tester);
    await world.openInvite(tester, _heads);
    await expectLater(await shot(tester), matchesGoldenFile('goldens/group_invite.png'));
  });

  shadowedGolden('two people ticked: the line, Unselect all, Invite in blue', (tester) async {
    final world = await _World.make(tester);
    await world.openInvite(tester, _heads);
    await tester.tap(_key('invite-row:demo-meera'));
    await tester.tap(_key('invite-row:demo-sameer'));
    await tester.pump();
    await expectLater(await shot(tester), matchesGoldenFile('goldens/group_invite_selected.png'));
  });

  shadowedGolden('the Filters sheet, a filter set', (tester) async {
    final world = await _World.make(tester);
    await world.openInvite(tester, _heads);
    await _openSheet(tester, _key('invite-filters'));
    await _openSheet(tester, _key('invite-filter:location'));
    await tester.tap(_key('filter-value:Pune'));
    await tester.pump();
    await tester.tap(_key('filter-show'));
    await world.settle(tester);
    await _openSheet(tester, _key('invite-filters'));
    await expectLater(await shot(tester), matchesGoldenFile('goldens/group_invite_filters.png'));
  });

  shadowedGolden('one invitation refused: the page stays, the refusal named, the one sent reads Invited', (
    tester,
  ) async {
    final world = await _World.make(tester, repository: _RefusesSameer(now: _now));
    await world.openInvite(tester, _heads);
    await tester.tap(_key('invite-row:demo-meera'));
    await tester.tap(_key('invite-row:demo-sameer'));
    await tester.pump();
    await tester.tap(_key('invite-send'));
    await world.settle(tester);
    await expectLater(await shot(tester), matchesGoldenFile('goldens/group_invite_failures.png'));
  });
}

/// The demo's groups: Pune Site Heads (the reader a member) and Facility Heads Bengaluru (the reader its owner).
const _pune = 'pune-site-heads';
const _heads = 'facility-heads-bengaluru';

/// The fixed day every demo date counts from (noon, so no zone moves a day).
final _now = DateTime(2026, 12, 3, 12);

Finder _key(String key) => find.byKey(ValueKey(key));

/// Taps [finder] and lets the sheet it opens come up (its first frame starts the animation, the next ends it).
Future<void> _openSheet(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 600));
}

/// The demo session: the groups' and the timeline's controllers over the designed sample, the timeline started (so
/// relations come in a batch), and the app's scopes around a blank first page.
class _World {
  _World(this.repository, this.timeline, this.groups);

  final DemoGroupsRepository repository;
  final TimelineController timeline;
  final GroupsController groups;
  late BuildContext home;

  HandTimers get timers => timeline.timers as HandTimers;

  static Future<_World> make(WidgetTester tester, {DemoGroupsRepository? repository}) async {
    final repo = repository ?? DemoGroupsRepository(now: _now);
    final timeline = TimelineController(
      DemoTimelineRepository(now: _now),
      timers: HandTimers(),
      seen: SeenPosts(),
      clock: () => _now,
    );
    addTearDown(timeline.dispose);
    await tester.runAsync(timeline.start);
    final groups = GroupsController(repo, timeline: timeline, tips: MemoryGroupTipsStore(), clock: () => _now);
    addTearDown(groups.dispose);
    final world = _World(repo, timeline, groups);
    groupsPhone(tester);
    await tester.pumpWidget(
      RepaintBoundary(
        key: const ValueKey('frame'),
        child: MultiProvider(
          providers: [
            ChangeNotifierProvider<GroupsController>.value(value: groups),
            Provider<GroupsNav>.value(value: GroupsNav.app()),
            Provider<PostPlaces>.value(value: GroupPostPlaces(groups)),
            ChangeNotifierProvider<TimelineController>.value(value: timeline),
            Provider<TimelineNav>.value(value: NavSpy().nav),
          ],
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: buildAppTheme(),
            home: Builder(
              builder: (context) {
                world.home = context;
                return const Scaffold(backgroundColor: Colors.white);
              },
            ),
          ),
        ),
      ),
    );
    return world;
  }

  /// [slug]'s [list] pushed over the first page, read, its relations answered, its photos decoded.
  Future<void> openPeople(WidgetTester tester, String slug, {GroupPeopleList list = GroupPeopleList.members}) async {
    unawaited(openGroupPeople(home, slug, list: list));
    await settle(tester);
  }

  /// The invite page of [slug] pushed over the first page.
  Future<void> openInvite(WidgetTester tester, String slug) async {
    await tester.runAsync(() => groups.loadGroup(slug));
    unawaited(openGroupInvite(home, groups.viewOf(slug).group!));
    await settle(tester);
  }

  /// Lets the reads answer, the relations asked by the rows come in one batch, the page's way in end and the photos
  /// decode.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
      await tester.pump(const Duration(milliseconds: 16));
    }
    timers.tick(TimelineController.relationWindow);
    for (var i = 0; i < 4; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    await tester.runAsync(() async {
      for (final element in find.byType(Image).evaluate()) {
        await precacheImage((element.widget as Image).image, element);
      }
    });
    await tester.pump();
  }
}

/// The demo, refusing Sameer's invitation as the API refuses a profile that cannot be invited.
class _RefusesSameer extends DemoGroupsRepository {
  _RefusesSameer({super.now});

  @override
  Future<GroupInviteOutcome> invite(String slug, String userId) async {
    if (userId == 'demo-sameer') {
      throw ApiError('This member cannot be invited.', statusCode: 400, code: 'GROUP.CANNOT_INVITE');
    }
    return super.invite(slug, userId);
  }
}
