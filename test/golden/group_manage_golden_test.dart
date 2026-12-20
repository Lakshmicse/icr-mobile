@Tags(['golden'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/features/feed/feed_models.dart';
import 'package:icr_mobile/features/groups/data/demo_groups_repository.dart';
import 'package:icr_mobile/features/groups/data/group_models.dart';
import 'package:icr_mobile/features/groups/data/groups_repository.dart';
import 'package:icr_mobile/features/groups/data/post_places.dart';
import 'package:icr_mobile/features/groups/group_tips_store.dart';
import 'package:icr_mobile/features/groups/groups_controller.dart';
import 'package:icr_mobile/features/groups/groups_scope.dart';
import 'package:icr_mobile/features/groups/manage/analytics_screen.dart';
import 'package:icr_mobile/features/groups/manage/join_rules_screen.dart';
import 'package:icr_mobile/features/groups/manage/manage_screen.dart';
import 'package:icr_mobile/features/groups/manage/pending_posts_screen.dart';
import 'package:icr_mobile/features/groups/manage/welcome_note_editor.dart';
import 'package:icr_mobile/features/timeline/timeline_controller.dart';
import 'package:icr_mobile/features/timeline/timeline_scope.dart';

import '../helpers/fonts.dart';
import '../helpers/groups_harness.dart';
import '../helpers/timeline_harness.dart' show NavSpy;
import 'groups_kit_golden_test.dart' show pumpScreen, shadowedGolden, shot;

/// Manage group and its pages (GROUPS.md §2.13-§2.17) on LinkedIn's reference phone (1080 x 2400 px at 2.625 px per
/// dp, a 24 dp status bar and a 24 dp gesture bar). LinkedIn shows none of these screens: they are the website's
/// functions in LinkedIn's captured vocabulary (the toolbar of `g02`, the sheet of `m04`, the dialog of `m15`, the
/// form's options of `g12`, the cards of `g07`), drawn from the demo groups (bundled pictures, invented people).
/// Refresh with `flutter test --update-goldens --tags golden test/golden/group_manage_golden_test.dart`.
void main() {
  setUpAll(loadAppFonts);

  final now = DateTime(2026, 12, 3, 12);
  const heads = 'facility-heads-bengaluru';

  /// The demo's groups as the reader (the owner of Facility Heads Bengaluru) sees them, on a fixed clock.
  GroupsController demoGroups(TimelineController timeline, {GroupsRepository? repository}) {
    final groups = GroupsController(
      repository ?? DemoGroupsRepository(now: now),
      timeline: timeline,
      tips: MemoryGroupTipsStore(),
      clock: () => now,
    );
    addTearDown(groups.dispose);
    return groups;
  }

  /// The session's scopes above the app (what `app.dart` provides), so the pages and their sheets read them.
  Widget Function(Widget) scopes(GroupsController groups) =>
      (app) => GroupsScope(
        groups: groups,
        nav: GroupsNavSpy().nav,
        places: GroupPostPlaces(groups),
        child: TimelineScope(controller: groups.timeline, nav: NavSpy().nav, observeLifecycle: false, child: app),
      );

  TimelineController timeline() => groupsTimelineController(groupsApi(const {}));

  shadowedGolden('Manage group: its four cards, the waiting counts and the settings', (tester) async {
    final groups = demoGroups(timeline());
    await pumpScreen(tester, const GroupManageScreen(slug: heads), around: scopes(groups));
    await expectLater(await shot(tester), matchesGoldenFile('goldens/group_manage.png'));
  });

  shadowedGolden('Manage group for a member: only those who run the group may manage it', (tester) async {
    final groups = demoGroups(timeline());
    await pumpScreen(tester, const GroupManageScreen(slug: 'pune-site-heads'), around: scopes(groups));
    await expectLater(await shot(tester), matchesGoldenFile('goldens/group_manage_not_allowed.png'));
  });

  shadowedGolden('"Review new posts" over Manage', (tester) async {
    final groups = demoGroups(timeline());
    await pumpScreen(
      tester,
      const GroupManageScreen(slug: heads),
      around: scopes(groups),
      open: (context) => showReviewPostsSheet(context, groups.viewOf(heads).group!),
    );
    await expectLater(await shot(tester), matchesGoldenFile('goldens/group_review_sheet.png'));
  });

  shadowedGolden('"Delete this group?" over Manage', (tester) async {
    final groups = demoGroups(timeline());
    await pumpScreen(tester, const GroupManageScreen(slug: heads), around: scopes(groups));
    final delete = find.byKey(const ValueKey('manage-row:delete'));
    await tester.scrollUntilVisible(delete, 200, scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    await tester.tap(delete);
    await tester.pumpAndSettle();
    await expectLater(await shot(tester), matchesGoldenFile('goldens/group_delete_dialog.png'));
  });

  shadowedGolden('Pending posts: a post with its photo, and one with its poll and its file', (tester) async {
    final groups = demoGroups(timeline(), repository: _HeldPhotosDemo(now));
    await pumpScreen(
      tester,
      GroupPendingPostsScreen(slug: heads, clock: () => now),
      around: scopes(groups),
    );
    await expectLater(await shot(tester), matchesGoldenFile('goldens/group_pending.png'));
  });

  shadowedGolden('Pending posts with nothing waiting', (tester) async {
    final groups = demoGroups(timeline(), repository: _NothingHeldDemo(now));
    await pumpScreen(
      tester,
      GroupPendingPostsScreen(slug: heads, clock: () => now),
      around: scopes(groups),
    );
    await expectLater(await shot(tester), matchesGoldenFile('goldens/group_pending_empty.png'));
  });

  shadowedGolden('Growth: the range, the figures, the chart and its tick boxes', (tester) async {
    final groups = demoGroups(timeline());
    await pumpScreen(
      tester,
      GroupAnalyticsScreen(slug: heads, growth: true, timeZone: () => 'Asia/Kolkata'),
      around: scopes(groups),
    );
    await expectLater(await shot(tester), matchesGoldenFile('goldens/group_growth.png'));
  });

  shadowedGolden('Engagement: posts and post views', (tester) async {
    final groups = demoGroups(timeline());
    await pumpScreen(
      tester,
      GroupAnalyticsScreen(slug: heads, growth: false, timeZone: () => 'Asia/Kolkata'),
      around: scopes(groups),
    );
    await expectLater(await shot(tester), matchesGoldenFile('goldens/group_engagement.png'));
  });

  shadowedGolden('Growth with nothing in the period: "No data available"', (tester) async {
    final groups = demoGroups(timeline(), repository: _QuietDemo(now));
    await pumpScreen(
      tester,
      GroupAnalyticsScreen(slug: heads, growth: true, timeZone: () => 'Asia/Kolkata'),
      around: scopes(groups),
    );
    await expectLater(await shot(tester), matchesGoldenFile('goldens/group_analytics_no_data.png'));
  });

  shadowedGolden('Automatic approval: members require admin approval (the saved setting)', (tester) async {
    final groups = demoGroups(timeline());
    await pumpScreen(
      tester,
      GroupJoinRulesScreen(group: _group(const GroupJoinRules(approval: GroupJoinApproval.admin))),
      around: scopes(groups),
    );
    await expectLater(await shot(tester), matchesGoldenFile('goldens/group_rules_admin.png'));
  });

  shadowedGolden('Automatic approval: only members who meet the criteria, with chosen values and limits', (
    tester,
  ) async {
    final groups = demoGroups(timeline());
    await pumpScreen(
      tester,
      GroupJoinRulesScreen(
        group: _group(
          const GroupJoinRules(
            approval: GroupJoinApproval.criteria,
            industries: ['FM_SERVICES', 'DATA_CENTRE'],
            jobTitles: ['Facility Manager'],
            skills: ['BMS', 'HVAC'],
            needsPhoto: true,
            minConnections: 50,
          ),
        ),
      ),
      around: scopes(groups),
    );
    // The criteria and the first limits, as the page reads after a scroll past the three options.
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -300));
    await tester.pumpAndSettle();
    await expectLater(await shot(tester), matchesGoldenFile('goldens/group_rules_criteria.png'));
  });

  shadowedGolden('Automatic approval: anyone can join, with the profile limits', (tester) async {
    final groups = demoGroups(timeline());
    await pumpScreen(
      tester,
      GroupJoinRulesScreen(
        group: _group(const GroupJoinRules(approval: GroupJoinApproval.anyone, needsPhoto: true, maxGroups: 20)),
      ),
      around: scopes(groups),
    );
    await expectLater(await shot(tester), matchesGoldenFile('goldens/group_rules_anyone.png'));
  });

  shadowedGolden('Welcome new members: the saved note in the editor', (tester) async {
    final groups = demoGroups(timeline());
    // Unfocused for a still picture: a field focused with words in it draws the platform's caret handle.
    await pumpScreen(
      tester,
      GroupWelcomeEditorScreen(
        autofocus: false,
        group: _group(
          const GroupJoinRules(approval: GroupJoinApproval.admin),
          welcomeNote:
              'Welcome to Facility Heads Bengaluru! Say hello, and tell us which campus you look after and what keeps '
              'you up at night: chillers, vendors or audits.',
        ),
      ),
      around: scopes(groups),
    );
    await expectLater(await shot(tester), matchesGoldenFile('goldens/group_welcome_editor.png'));
  });
}

/// A group the pages are handed (as Manage and the group page hand them theirs): one the controller has not read, so
/// the page draws what it was given.
GroupDetail _group(GroupJoinRules rules, {String? welcomeNote}) => GroupDetail(
  id: 'golden-group',
  slug: 'golden-group',
  name: 'Facility Heads Bengaluru',
  visibility: GroupVisibility.private,
  memberCount: 12,
  joinApproval: rules.approval,
  viewerRole: GroupRole.owner,
  viewerStatus: GroupStanding.active,
  joinRules: rules,
  welcomeNote: welcomeNote,
  viewer: const GroupViewer(
    role: GroupRole.owner,
    status: GroupStanding.active,
    canReadPosts: true,
    canPost: true,
    canSeeMembers: true,
    canInvite: true,
    canManage: true,
    canAdminister: true,
  ),
);

/// The demo, with a post holding a photo waiting before the demo's own (its poll, and a file added).
class _HeldPhotosDemo extends DemoGroupsRepository {
  _HeldPhotosDemo(DateTime now) : super(now: now);

  @override
  Future<GroupListPage<GroupHeldPost>> heldPosts(String slug, {int page = 1, int limit = 50}) async {
    final demo = await super.heldPosts(slug, page: page, limit: limit);
    final poll = demo.items.first;
    return GroupListPage(
      items: [
        GroupHeldPost(
          id: 'golden-held-photo',
          slug: 'golden-held-photo',
          title: 'Rooftop units after the monsoon',
          author: const GroupPerson(
            id: 'demo-asha',
            firstName: 'Asha',
            lastName: 'Menon',
            headline: 'Facilities Director',
            avatar: FeedPicture.asset('assets/images/demo/avatar_sarah.jpg'),
          ),
          createdAt: now.subtract(const Duration(minutes: 42)),
          bodyHtml:
              '<p>Rooftop units after the monsoon: two condensers needed new fins. <strong>Check yours before '
              'December.</strong> #hvac</p>',
          images: const [FeedPicture.asset('assets/images/demo/post_rooftop_hvac.jpg')],
        ),
        GroupHeldPost(
          id: poll.id,
          slug: poll.slug,
          title: poll.title,
          excerpt: poll.excerpt,
          author: poll.author,
          createdAt: poll.createdAt,
          bodyHtml: poll.bodyHtml,
          pollQuestion: poll.pollQuestion,
          pollOptions: poll.pollOptions,
          fileName: 'BMS shortlist.pdf',
        ),
      ],
      total: 2,
    );
  }
}

/// The demo with no post waiting.
class _NothingHeldDemo extends DemoGroupsRepository {
  _NothingHeldDemo(DateTime now) : super(now: now);

  @override
  Future<GroupListPage<GroupHeldPost>> heldPosts(String slug, {int page = 1, int limit = 50}) async =>
      const GroupListPage();
}

/// The demo with nothing happening in the period.
class _QuietDemo extends DemoGroupsRepository {
  _QuietDemo(DateTime now) : super(now: now);

  @override
  Future<GroupAnalytics> analytics(String slug, {int days = 15, String? timeZone}) async {
    final read = await super.analytics(slug, days: days, timeZone: timeZone);
    return GroupAnalytics(
      days: read.days,
      timeZone: read.timeZone,
      series: [for (final d in read.series) GroupDay(day: d.day, figures: const GroupFigures())],
    );
  }
}
