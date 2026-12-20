// GROUPS.md §2.7 (the page builder's, §8.2): "About this group" from the samples of test/fixtures/groups/: its cards
// in order and only when they apply, the Details' sentences per group type, Activity from the glance, the admin rows
// and "Show more admins", and the opener's website path. Real controllers over the real repositories on one fake API.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/util/screen_trail.dart' show SitePlace;
import 'package:icr_mobile/features/groups/data/group_json.dart';
import 'package:icr_mobile/features/groups/groups_controller.dart';
import 'package:icr_mobile/features/groups/page/about_screen.dart';
import 'package:icr_mobile/features/groups/page/page_words.dart';

import 'helpers/account_harness.dart';
import 'helpers/fonts.dart';
import 'helpers/groups_harness.dart';
import 'helpers/li_phone.dart';
import 'helpers/timeline_harness.dart' show NavSpy;

const _fh = facilityHeadsSlug;
const _pune = puneSlug;
const _json = GroupJson(apiBase: 'http://api.test/api/v1');

Finder _key(String key) => find.byKey(ValueKey(key));

/// A sample with every person's photo taken out (a widget test has no network to fetch one).
Map<String, dynamic> _offline(Map<String, dynamic> json) {
  Object? strip(Object? value) {
    if (value is Map) {
      return {for (final e in value.entries) e.key as String: e.key == 'avatarUrl' ? null : strip(e.value)};
    }
    if (value is List) return [for (final v in value) strip(v)];
    return value;
  }

  return (strip(json) as Map).cast<String, dynamic>();
}

class _About {
  _About(this.api, this.groups);

  final FakeApi api;
  final GroupsController groups;
  final nav = GroupsNavSpy();
  final links = NavSpy();
}

/// About for [group] (a `GroupDto` sample) as the app's only page; the glance answered by [glance].
Future<_About> _pumpAbout(
  WidgetTester tester,
  Map<String, dynamic> group, {
  ApiHandler? glance,
  Map<String, ApiHandler> routes = const {},
  String? viewerId = groupsViewerId,
}) async {
  useLinkedInPhone(tester);
  final slug = group['slug'] as String;
  final api = groupsApi({
    'GET /groups/$slug/glance': glance ?? (_) => {...groupsMap('glance-member.json'), 'newMembers': 4},
    ...routes,
  });
  final timeline = groupsTimelineController(api, viewerId: viewerId);
  final groups = groupsControllerOn(api, timeline: timeline, viewerId: viewerId);
  final about = _About(api, groups);
  await tester.pumpWidget(
    groupsApp(
      timeline,
      groups,
      GroupAboutScreen(group: _json.detail(_offline(group))),
      nav: about.nav.nav,
      timelineNav: about.links.nav,
    ),
  );
  await _settle(tester);
  return about;
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 3; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
    await tester.pumpAndSettle();
  }
}

/// Brings [finder] into view in About's list.
Future<void> _reach(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(finder, 300, scrollable: find.byType(Scrollable).first);
  await tester.pumpAndSettle();
}

/// The words of the Details card's value for [label].
String _detail(WidgetTester tester, String label) => tester.widget<Text>(_key('about-detail:$label')).data!;

void main() {
  setUpAll(loadAppFonts);

  testWidgets('a private group as its owner reads it: every card, in order, and the details', (tester) async {
    final about = await _pumpAbout(tester, {
      ...groupsMap('group-owner-private.json'),
      'createdAt': '2026-11-03T06:49:47.794Z',
    });
    expect(_key('group-about-page'), findsOneWidget);
    expect(find.text(GroupPageWords.aboutTitle), findsOneWidget);
    expect(
      find.descendant(
        of: _key('about-description'),
        matching: find.text(
          'For people who run facilities across Bengaluru: hard and soft services, vendors, audits and the odd 2 a.m. '
          'chiller call.',
        ),
      ),
      findsOneWidget,
    );
    expect(_detail(tester, 'Private'), 'Only members can see posts in the group.');
    expect(_detail(tester, 'Listed'), 'It appears in search and suggestions.');
    expect(_detail(tester, 'Industry'), 'Facility management services');
    expect(_detail(tester, 'Location'), 'Bengaluru, India');
    expect(_detail(tester, 'Topics'), '#hvac · #audits');
    expect(_detail(tester, 'Created'), 'Nov 2026');
    expect(_key('about-detail:Public'), findsNothing);
    final order = [
      'about-description',
      'about-details',
      'about-activity',
      'about-rules',
      'about-approval',
      'about-admins',
    ];
    final tops = <double>[];
    for (final key in order) {
      await _reach(tester, _key(key));
      tops.add(
        tester.getTopLeft(_key(key)).dy + tester.state<ScrollableState>(find.byType(Scrollable).first).position.pixels,
      );
    }
    for (var i = 1; i < tops.length; i++) {
      expect(tops[i], greaterThan(tops[i - 1]), reason: order[i]);
    }
    expect(find.text('+4 members in the last week'), findsOneWidget);
    expect(find.text('Be kind. No selling in posts. Share what worked and what did not.'), findsOneWidget);
    expect(find.text(GroupPageWords.approvalBody), findsOneWidget);
    // The glance, once; nothing else of the group's.
    expect(about.api.count('GET /groups/$_fh/glance'), 1);
    expect(about.api.count('GET /groups/$_fh'), 0);
  });

  testWidgets('a public group: "Public" and its sentence, no Listed row; no approval card when posts go up at once', (
    tester,
  ) async {
    await _pumpAbout(tester, groupsMap('group-outsider-public.json'));
    expect(_detail(tester, 'Public'), 'Anyone, on or off ICR, can see posts in the group.');
    expect(_key('about-detail:Listed'), findsNothing);
    expect(_key('about-detail:Unlisted'), findsNothing);
    expect(_key('about-detail:Location'), findsNothing);
    expect(_key('about-detail:Topics'), findsNothing);
    expect(_detail(tester, 'Created'), 'Nov 2026');
    expect(_key('about-approval'), findsNothing);
    await _reach(tester, _key('about-rules'));
    expect(_key('about-rules'), findsOneWidget);
  });

  testWidgets('an unlisted private group says who can find it', (tester) async {
    await _pumpAbout(tester, groupsWritten('group-unlisted-outsider.json') as Map<String, dynamic>);
    expect(_detail(tester, 'Private'), 'Only members can see posts in the group.');
    expect(_detail(tester, 'Unlisted'), 'Only people with the link or an invitation can find it.');
  });

  testWidgets('no description, no rules, nobody new: the stand-in sentence, no Rules card, no Activity', (
    tester,
  ) async {
    await _pumpAbout(tester, {
      ...groupsMap('group-outsider-public.json'),
      'description': null,
      'rules': null,
    }, glance: (_) => {...groupsMap('glance-member.json'), 'newMembers': 0});
    expect(find.text(GroupPageWords.noDescription), findsOneWidget);
    expect(_key('about-rules'), findsNothing);
    expect(_key('about-activity'), findsNothing);
  });

  testWidgets('a glance the API cannot give (404) draws no Activity', (tester) async {
    await _pumpAbout(
      tester,
      groupsMap('group-outsider-public.json'),
      glance: (_) => ApiReply.refusal(404, 'Group not found', code: 'GROUP.NOT_FOUND'),
    );
    expect(_key('about-activity'), findsNothing);
    expect(_key('about-details'), findsOneWidget);
  });

  testWidgets("an admin's row opens their profile and Message their conversation; the reader's own row has none", (
    tester,
  ) async {
    final about = await _pumpAbout(
      tester,
      groupsMap('group-owner-private.json'),
      viewerId: groupsPersonas['branchadmin@icr.test'],
    );
    await _reach(tester, _key('about-admin:cmuwohhe7000gmyasu76joi1p'));
    expect(_key('about-admin-message:cmuwohh9p000emyasx14j5xth'), findsNothing);
    await tester.tap(_key('about-admin-message:cmuwohhe7000gmyasu76joi1p'));
    await _settle(tester);
    expect(about.links.of('messages'), ['cmuwohhe7000gmyasu76joi1p']);
    await tester.tap(_key('about-admin:cmuwohhe7000gmyasu76joi1p'));
    await _settle(tester);
    expect(about.links.of('profile'), ['cmuwohhe7000gmyasu76joi1p']);
    expect(
      tester.getSemantics(_key('about-admin:cmuwohhe7000gmyasu76joi1p')).label,
      'Vivek Vendor, Manager, Hard services and vendor management across mixed-use portfolios · E2E Test Vendor Co',
    );
  });

  testWidgets('six admins sent: "Show more admins" reads the whole list for a member, and shows every row', (
    tester,
  ) async {
    final sample = groupsMap('group-owner-private.json');
    final admins = [
      for (var i = 0; i < 6; i++) memberJson('a$i', 'Admin Number$i', role: i == 0 ? 'OWNER' : 'MANAGER'),
    ];
    final about = await _pumpAbout(
      tester,
      {...sample, 'admins': admins},
      routes: {
        'GET /groups/$_fh/members': (_) => groupsPageJson([
          ...admins,
          memberJson('a6', 'Admin Number6', role: 'MANAGER'),
          memberJson('a7', 'Admin Number7', role: 'MANAGER'),
        ], limit: 100),
      },
    );
    await _reach(tester, _key('about-admins-more'));
    expect(find.text('Show more admins'), findsOneWidget);
    expect(_key('about-admin:a3'), findsNothing);
    await tester.tap(_key('about-admins-more'));
    await _settle(tester);
    expect(about.api.last('GET /groups/$_fh/members').query, {
      'status': 'ACTIVE',
      'admins': 'true',
      'page': 1,
      'limit': 100,
    });
    await _reach(tester, _key('about-admin:a7'));
    expect(_key('about-admin:a7'), findsOneWidget);
    expect(_key('about-admins-more'), findsNothing);
  });

  testWidgets('for a reader who may not see the members, the six are all it shows', (tester) async {
    final sample = groupsMap('group-outsider-private.json');
    final admins = [
      for (var i = 0; i < 6; i++) memberJson('a$i', 'Admin Number$i', role: i == 0 ? 'OWNER' : 'MANAGER'),
    ];
    final about = await _pumpAbout(tester, {...sample, 'admins': admins});
    await _reach(tester, _key('about-admins-more'));
    await tester.tap(_key('about-admins-more'));
    await _settle(tester);
    expect(about.api.count('GET /groups/$_fh/members'), 0);
    await _reach(tester, _key('about-admin:a5'));
    expect(_key('about-admin:a5'), findsOneWidget);
  });

  testWidgets('openGroupAbout pushes About with its website path; back closes it', (tester) async {
    useLinkedInPhone(tester);
    final api = groupsApi({'GET /groups/$_pune/glance': (_) => groupsMap('glance-member.json')});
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
            return const Text('the group page');
          },
        ),
      ),
    );
    unawaited(openGroupAbout(home, _json.detail(_offline(groupsMap('group-outsider-public.json')))));
    await _settle(tester);
    final place = tester.widget<SitePlace>(
      find.ancestor(of: _key('group-about-page'), matching: find.byType(SitePlace)),
    );
    expect(place.path, '/groups/$_pune?tab=about');
    await tester.tap(_key('li-toolbar-back'));
    await _settle(tester);
    expect(_key('group-about-page'), findsNothing);
    expect(find.text('the group page'), findsOneWidget);
  });
}
