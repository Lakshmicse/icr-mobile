/// Growth and Engagement (GROUPS.md §2.15): the analytics read per range in the phone's zone, the figures, the native
/// chart with its tick boxes, "No data available", the failure, and Member demographics as ranked bars; the chart's
/// scale rules. On the real controllers over one fake API (settlement S5).
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/features/groups/groups_controller.dart';
import 'package:icr_mobile/features/groups/manage/analytics_chart.dart';
import 'package:icr_mobile/features/groups/manage/analytics_screen.dart';
import 'package:icr_mobile/features/groups/manage/group_analytics_controller.dart';
import 'package:icr_mobile/features/notifications/viewer_time_zone.dart';

import 'helpers/account_harness.dart';
import 'helpers/groups_harness.dart';

const _fh = facilityHeadsSlug;
const _analytics = 'GET /groups/$_fh/analytics';
const _facets = 'GET /groups/$_fh/members/facets';

/// The owner's page of the group: five members.
Map<String, Object?> _owner() => groupsMap('group-owner-private.json');

/// Routes for the group, its analytics (each range's answer from [answer]) and its facets.
FakeApi _api({Object? Function(ApiCall call)? answer, Object? Function(ApiCall call)? facets}) => groupsApi({
  'GET /groups/$_fh': (_) => _owner(),
  _analytics: (call) => answer?.call(call) ?? groupsFixture('analytics.json'),
  _facets: (call) => facets?.call(call) ?? groupsFixture('members-facets.json'),
});

/// The page pumped straight into the app, the group already read (Manage read it before opening the page).
Future<GroupsController> _pump(WidgetTester tester, FakeApi api, {required bool growth}) async {
  final timeline = groupsTimelineController(api);
  final groups = groupsControllerOn(api, timeline: timeline);
  await tester.runAsync(() => groups.loadGroup(_fh));
  await tester.pumpWidget(
    groupsApp(timeline, groups, GroupAnalyticsScreen(slug: _fh, growth: growth, timeZone: () => 'Asia/Kolkata')),
  );
  await settleGroups(tester);
  return groups;
}

Finder _inFigure(String figure, String text) =>
    find.descendant(of: find.byKey(ValueKey('analytics-figure:$figure')), matching: find.text(text));

/// The page's own list (the range pills scroll sideways in a scrollable of their own).
final _page = find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down);

/// Brings [finder] wholly on screen and taps it.
Future<void> _tapShown(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pump();
}

void main() {
  group('the chart\'s rules', () {
    test('the y axis runs from 0 to a round top in at most five gridlines', () {
      expect(chartScale(0), (step: 1, top: 1));
      expect(chartScale(2), (step: 1, top: 2));
      expect(chartScale(4), (step: 1, top: 4));
      expect(chartScale(5), (step: 2, top: 6));
      expect(chartScale(9), (step: 5, top: 10));
      expect(chartScale(10), (step: 5, top: 10));
      expect(chartScale(37), (step: 10, top: 40));
      expect(chartScale(100), (step: 50, top: 100));
      expect(chartScale(1234), (step: 500, top: 1500));
      for (final highest in [1, 3, 7, 11, 19, 23, 99, 101, 999, 4001]) {
        final scale = chartScale(highest);
        expect(scale.top, greaterThanOrEqualTo(highest));
        expect(scale.top ~/ scale.step + 1, lessThanOrEqualTo(5), reason: '$highest');
      }
    });

    test('at most six days carry a label, spread from the first to the last', () {
      expect(chartLabelDays(1), [0]);
      expect(chartLabelDays(5), [0, 1, 2, 3, 4]);
      expect(chartLabelDays(15), [0, 3, 6, 8, 11, 14]);
      expect(chartLabelDays(30), [0, 6, 12, 17, 23, 29]);
      expect(chartLabelDays(90), [0, 18, 36, 53, 71, 89]);
    });
  });

  group('GroupAnalyticsController', () {
    test("reads a range in the phone's zone, again on each range, and drops an older range's answer", () async {
      final gate = Completer<void>();
      final api = _api(
        answer: (call) async {
          if (call.query['days'] == 30) await gate.future;
          return call.query['days'] == 90 ? groupsFixture('analytics-90-london.json') : groupsFixture('analytics.json');
        },
      );
      final groups = groupsControllerOn(api, timeline: groupsTimelineController(api));
      final controller = GroupAnalyticsController(groups, _fh, growth: true, timeZone: () => 'Europe/London');
      addTearDown(controller.dispose);

      await controller.load(15);
      expect(api.last(_analytics).query, {'days': 15, 'tz': 'Europe/London'});
      expect(controller.analytics!.totals.newMembers, 2);
      expect(controller.figures, [GroupFigure.newMembers, GroupFigure.activeMembers]);

      // 30 is slow; 90 answers first and stays.
      final slow = controller.load(30);
      expect(controller.analytics, isNull);
      await controller.load(90);
      gate.complete();
      await slow;
      expect(controller.days, 90);
      expect(controller.analytics!.days, 90);
      expect(controller.analytics!.timeZone, 'Europe/London');
    });

    test('leaves tz out when the phone\'s zone has no name; the default is the phone\'s', () async {
      final api = _api();
      final groups = groupsControllerOn(api, timeline: groupsTimelineController(api));
      final controller = GroupAnalyticsController(groups, _fh, growth: false, timeZone: () => null);
      addTearDown(controller.dispose);
      await controller.load(30);
      expect(api.last(_analytics).query, {'days': 30});
      expect(controller.figures, [GroupFigure.posts, GroupFigure.postViews]);

      final phone = GroupAnalyticsController(groups, _fh, growth: true);
      addTearDown(phone.dispose);
      await phone.load(15);
      final zone = viewerTimeZone();
      expect(api.last(_analytics).query, {'days': 15, 'tz': ?zone});
    });

    test('a refused read keeps the error; no data when every day is 0 for the page\'s figures', () async {
      var refuse = true;
      final api = _api(
        answer: (_) => refuse
            ? ApiReply(groupsStatus('analytics-member-403.json'), groupsFixture('analytics-member-403.json'))
            : analyticsJson(day: (i) => {'activeMembers': 0, 'newMembers': 0, 'posts': i == 3 ? 1 : 0, 'postViews': 0}),
      );
      final groups = groupsControllerOn(api, timeline: groupsTimelineController(api));
      final growth = GroupAnalyticsController(groups, _fh, growth: true, timeZone: () => null);
      addTearDown(growth.dispose);
      await growth.load(15);
      expect(growth.error, "Only this group's owners and managers can do that.");
      expect(growth.analytics, isNull);
      refuse = false;
      await growth.load(15);
      expect(growth.error, isNull);
      // Growth counts members only: a post alone is "no data" there, and data on Engagement.
      expect(growth.noData, isTrue);
      final engagement = GroupAnalyticsController(groups, _fh, growth: false, timeZone: () => null);
      addTearDown(engagement.dispose);
      await engagement.load(15);
      expect(engagement.noData, isFalse);
    });

    test('Member demographics: Job title first when the API sends titles, ten values at most', () async {
      var titles = true;
      final api = _api(
        facets: (_) => titles
            ? {
                ...groupsMap('members-facets.json'),
                'location': [
                  for (var i = 0; i < 14; i++) {'value': 'City $i', 'count': 14 - i},
                ],
              }
            : {...groupsMap('members-facets.json'), 'title': <Object>[]},
      );
      final groups = groupsControllerOn(api, timeline: groupsTimelineController(api));
      await groups.loadGroup(_fh);
      final controller = GroupAnalyticsController(groups, _fh, growth: true, timeZone: () => null);
      addTearDown(controller.dispose);
      await controller.loadFacets();
      expect(api.last(_facets).query, {'status': 'ACTIVE'});
      expect(controller.facetChoices, GroupDemographic.values);
      expect(controller.facet, GroupDemographic.title);
      expect(controller.demographics.map((v) => v.value), [
        'Facility Manager',
        'Head of Facilities',
        'Procurement Lead',
        'Talent Partner',
      ]);
      controller.setFacet(GroupDemographic.location);
      expect(controller.demographics, hasLength(GroupAnalyticsController.demographicsShown));
      expect(controller.memberCount, 5);
      // Read once.
      await controller.loadFacets();
      expect(api.count(_facets), 1);

      titles = false;
      final without = GroupAnalyticsController(groups, _fh, growth: true, timeZone: () => null);
      addTearDown(without.dispose);
      await without.loadFacets();
      expect(without.facetChoices, isNot(contains(GroupDemographic.title)));
      expect(without.facet, GroupDemographic.location);
    });
  });

  group('the Growth page', () {
    testWidgets('draws the range, the period\'s days, both figures, the chart and its tick boxes', (tester) async {
      final api = _api();
      await _pump(tester, api, growth: true);

      expect(find.byKey(const ValueKey('analytics-page:growth')), findsOneWidget);
      expect(find.text('Growth'), findsOneWidget);
      expect(api.last(_analytics).query, {'days': 15, 'tz': 'Asia/Kolkata'});
      for (final days in [15, 30, 90]) {
        expect(find.byKey(ValueKey('analytics-range:$days')), findsOneWidget);
        expect(find.text('Last $days days'), findsOneWidget);
      }
      expect(find.text('19 Nov 2026 - 3 Dec 2026 · Asia/Kolkata'), findsOneWidget);
      expect(_inFigure('newMembers', '2'), findsOneWidget);
      expect(_inFigure('newMembers', 'New members'), findsOneWidget);
      expect(_inFigure('activeMembers', '3'), findsOneWidget);
      expect(_inFigure('activeMembers', 'Active members'), findsOneWidget);
      expect(find.text('Growth details'), findsOneWidget);
      expect(find.byKey(const ValueKey('analytics-chart')), findsOneWidget);
      expect(find.byKey(const ValueKey('analytics-line:newMembers')), findsOneWidget);
      expect(find.byKey(const ValueKey('analytics-line:activeMembers')), findsOneWidget);
    });

    testWidgets('a range pill reads that range again', (tester) async {
      final api = _api(
        answer: (call) => analyticsJson(days: call.query['days'] as int, last: DateTime.utc(2026, 12, 3)),
      );
      await _pump(tester, api, growth: true);
      await tester.tap(find.byKey(const ValueKey('analytics-range:30')));
      await settleGroups(tester);
      expect(api.last(_analytics).query, {'days': 30, 'tz': 'Asia/Kolkata'});
      expect(find.text('4 Nov 2026 - 3 Dec 2026 · Asia/Kolkata'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('analytics-range:90')));
      await settleGroups(tester);
      expect(api.last(_analytics).query['days'], 90);
      expect(find.text('5 Sep 2026 - 3 Dec 2026 · Asia/Kolkata'), findsOneWidget);
    });

    testWidgets('each tick box hides its line; with both hidden, "Tick a line below to show it."', (tester) async {
      final api = _api();
      await _pump(tester, api, growth: true);
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('analytics-line:activeMembers')),
        120,
        scrollable: _page,
      );
      await _tapShown(tester, find.byKey(const ValueKey('analytics-line:newMembers')));
      expect(find.byKey(const ValueKey('analytics-chart')), findsOneWidget);
      await _tapShown(tester, find.byKey(const ValueKey('analytics-line:activeMembers')));
      expect(find.byKey(const ValueKey('analytics-chart')), findsNothing);
      expect(find.text('Tick a line below to show it.'), findsOneWidget);
      await _tapShown(tester, find.byKey(const ValueKey('analytics-line:newMembers')));
      expect(find.byKey(const ValueKey('analytics-chart')), findsOneWidget);
    });

    testWidgets('nothing happened: "No data available" in the chart\'s place and no tick boxes', (tester) async {
      final api = _api(answer: (_) => analyticsJson());
      await _pump(tester, api, growth: true);
      expect(find.byKey(const ValueKey('analytics-no-data')), findsOneWidget);
      expect(find.text('No data available'), findsOneWidget);
      expect(find.text('Nothing happened in the group in these days.'), findsOneWidget);
      expect(find.byKey(const ValueKey('analytics-line:newMembers')), findsNothing);
      expect(_inFigure('newMembers', '0'), findsOneWidget);
    });

    testWidgets('a failed read says "The analytics could not be loaded. Try again." and Try again reads it', (
      tester,
    ) async {
      var refuse = true;
      final api = _api(
        answer: (_) => refuse
            ? ApiReply(groupsStatus('analytics-outsider-403.json'), groupsFixture('analytics-outsider-403.json'))
            : groupsFixture('analytics.json'),
      );
      await _pump(tester, api, growth: true);
      expect(find.byKey(const ValueKey('analytics-error')), findsOneWidget);
      expect(find.text('The analytics could not be loaded. Try again.'), findsOneWidget);
      expect(_inFigure('newMembers', '–'), findsOneWidget);
      refuse = false;
      await tester.tap(find.text('Try again'));
      await settleGroups(tester);
      expect(find.byKey(const ValueKey('analytics-error')), findsNothing);
      expect(_inFigure('newMembers', '2'), findsOneWidget);
    });

    testWidgets('Member demographics counts the members by job title, then by the chosen filter', (tester) async {
      final api = _api();
      await _pump(tester, api, growth: true);
      final card = find.byKey(const ValueKey('analytics-demographics'));
      await tester.scrollUntilVisible(card, 200, scrollable: _page);
      expect(find.text('Member demographics'), findsOneWidget);
      expect(find.text('Show members by: Job title'), findsOneWidget);
      await tester.ensureVisible(find.byKey(const ValueKey('analytics-demo-row:0')));
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('analytics-demo-row:0')),
          matching: find.text('Facility Manager'),
        ),
        findsOneWidget,
      );
      // One of the group's five members: 20 %.
      expect(
        find.descendant(of: find.byKey(const ValueKey('analytics-demo-row:0')), matching: find.text('1 member · 20%')),
        findsOneWidget,
      );

      await tester.ensureVisible(find.byKey(const ValueKey('analytics-by')));
      await tester.tap(find.byKey(const ValueKey('analytics-by')));
      await tester.pumpAndSettle();
      for (final id in ['title', 'location', 'company', 'industry', 'school']) {
        expect(find.byKey(ValueKey('analytics-by:$id')), findsOneWidget);
      }
      await tester.tap(find.byKey(const ValueKey('analytics-by:industry')));
      await tester.pumpAndSettle();
      expect(find.text('Show members by: Industry'), findsOneWidget);
      expect(find.text('Facility management services'), findsOneWidget);
      expect(find.text('3 members · 60%'), findsOneWidget);
      expect(find.text('Commercial real estate services'), findsOneWidget);
    });

    testWidgets('no values: "Members have not said this on their profiles yet."', (tester) async {
      final api = _api(facets: (_) => const <String, Object>{});
      await _pump(tester, api, growth: true);
      final card = find.byKey(const ValueKey('analytics-demographics'));
      await tester.scrollUntilVisible(card, 200, scrollable: _page);
      expect(find.text('Show members by: Locations'), findsOneWidget);
      expect(find.text('Members have not said this on their profiles yet.'), findsOneWidget);
    });

    testWidgets("an info button opens its help in a sheet", (tester) async {
      final api = _api();
      await _pump(tester, api, growth: true);
      await tester.tap(find.byKey(const ValueKey('analytics-help:newMembers')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('group-sheet')), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('group-sheet')),
          matching: find.text('People who joined in this period and are still members.'),
        ),
        findsOneWidget,
      );
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('analytics-help:chart')));
      await tester.pumpAndSettle();
      expect(find.text('New members joining, and members taking part, day by day.'), findsOneWidget);
    });
  });

  group('the Engagement page', () {
    testWidgets('posts and post views, its own details and no demographics', (tester) async {
      final api = _api();
      await _pump(tester, api, growth: false);
      expect(find.byKey(const ValueKey('analytics-page:engagement')), findsOneWidget);
      expect(find.text('Engagement'), findsOneWidget);
      expect(_inFigure('posts', '2'), findsOneWidget);
      expect(_inFigure('postViews', '10'), findsOneWidget);
      expect(find.text('Engagement details'), findsOneWidget);
      expect(find.byKey(const ValueKey('analytics-line:posts')), findsOneWidget);
      expect(find.byKey(const ValueKey('analytics-line:postViews')), findsOneWidget);
      expect(find.byKey(const ValueKey('analytics-demographics')), findsNothing);
      expect(api.count(_facets), 0);
      await tester.tap(find.byKey(const ValueKey('analytics-help:posts')));
      await tester.pumpAndSettle();
      expect(
        find.text('Posts that reached the group. A reviewed post counts on the day it was approved.'),
        findsOneWidget,
      );
    });
  });

  testWidgets('openGroupAnalytics pushes the page with its website path', (tester) async {
    final api = _api();
    final timeline = groupsTimelineController(api);
    final groups = groupsControllerOn(api, timeline: timeline);
    late BuildContext home;
    await tester.pumpWidget(
      groupsApp(
        timeline,
        groups,
        Builder(
          builder: (context) {
            home = context;
            return const SizedBox.expand();
          },
        ),
      ),
    );
    unawaited(openGroupAnalytics(home, _fh, growth: false));
    await settleGroups(tester);
    expect(find.byKey(const ValueKey('analytics-page:engagement')), findsOneWidget);
    final zone = viewerTimeZone();
    expect(api.last(_analytics).query, {'days': 15, 'tz': ?zone});
  });
}
