// The rows between the timeline's posts (HOME_TIMELINE.md §1.7): the rails, People you may know with Connect and its
// full list, Groups you may like with Join; drawn as LinkedIn's modules (spec §4) over the real controller, with only
// the API faked.
import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/features/groups/data/api_groups_repository.dart';
import 'package:icr_mobile/features/groups/data/post_places.dart';
import 'package:icr_mobile/features/groups/group_tips_store.dart';
import 'package:icr_mobile/features/groups/groups_controller.dart';
import 'package:icr_mobile/features/groups/groups_scope.dart';
import 'package:icr_mobile/features/timeline/data/timeline_models.dart';
import 'package:icr_mobile/features/timeline/look/li_icons.dart';
import 'package:icr_mobile/features/timeline/look/li_look.dart';
import 'package:icr_mobile/features/timeline/modules/module_look.dart';
import 'package:icr_mobile/features/timeline/modules/people_module.dart';
import 'package:icr_mobile/features/timeline/modules/rail_module.dart';
import 'package:icr_mobile/features/timeline/modules/timeline_module.dart';
import 'package:icr_mobile/features/timeline/timeline_controller.dart';

import 'helpers/feed_fixtures.dart';
import 'helpers/fonts.dart';
import 'helpers/groups_harness.dart' show GroupsNavSpy, groupDetailJson;
import 'helpers/li_phone.dart';
import 'helpers/timeline_harness.dart';

void main() {
  setUpAll(loadAppFonts);

  late FakeForum api;
  late NavSpy spy;
  late TimelineController controller;
  late GroupsNavSpy groupsSpy;

  List<Map<String, Object?>> people(int n, {int from = 0}) => [
    for (var i = from; i < from + n; i++)
      suggestionJson('p$i', 'Person Number$i', headline: 'Facilities Manager $i', place: 'Northgate Campus'),
  ];

  Future<void> pumpModules(WidgetTester tester, {Map<String, Handler> extra = const {}}) async {
    useLinkedInPhone(tester);
    tester.view.physicalSize = Size(liPhonePixels.width, 6000);
    spy = NavSpy();
    api = FakeForum({
      ...timelineQuietRoutes(),
      'GET /timeline': (_) => timelinePage([for (var i = 0; i < 8; i++) timelineCard('t$i')]),
      'GET /network/suggestions': (o) => (o.queryParameters['page'] ?? 1) == 1 ? people(8) : const <Object>[],
      'GET /groups/suggestions': (_) => [
        groupJson('g1', 'Chiller Plant Operators', members: 1204, signal: 'CONNECTIONS', count: 3),
        groupJson('g2', 'Net-Zero Buildings', private: true, joinApproval: 'ADMIN', signal: 'TOPIC', topic: 'ESG'),
      ],
      'GET /timeline/rails': (_) => [
        railJson('jobs', [
          railItemJson(
            'jobs',
            'j1',
            'Facilities Manager',
            subtitle: 'Northgate Campus',
            meta: 'Hyderabad',
            stat: {'kind': 'applicants', 'value': 2},
            reason: {'signal': 'FOLLOWERS', 'count': 2},
          ),
          railItemJson('jobs', 'j2', 'Energy Engineer', subtitle: 'Harbourline Estates'),
          railItemJson('jobs', 'j3', 'Soft Services Lead', subtitle: 'Bluestone FM', reason: {'signal': 'NEW'}),
          railItemJson('jobs', 'j4', 'Fourth Job', subtitle: 'Not shown'),
        ]),
      ],
      'POST /network/invitations': (o) => {
        'outcome': 'SENT',
        'relation': {
          'state': 'INVITED_BY_ME',
          'degree': null,
          'mutualCount': 0,
          'mutuals': const <Object>[],
          'invitationId': 'inv-${(o.data as Map)['userId']}',
          'connections': 0,
        },
      },
      'DELETE /network/invitations/inv-p0': (_) => {'withdrawn': true, 'reinviteInDays': 21},
      'POST /groups/slug-g1/join': (_) => {'outcome': 'JOINED'},
      'POST /groups/slug-g2/join': (_) => {'outcome': 'REQUESTED'},
      ...extra,
    });
    controller = await startedTimeline(tester, timelineRepositoryOn(api));
    // The groups feature over the same API, as `app.dart` provides it above Home: the module's Join runs its flows.
    final groups = GroupsController(
      ApiGroupsRepository(api: clientOn(api), viewerId: timelineViewerId),
      timeline: controller,
      tips: MemoryGroupTipsStore(),
    );
    addTearDown(groups.dispose);
    groupsSpy = GroupsNavSpy();
    await tester.pumpWidget(
      timelineApp(
        controller,
        spy.nav,
        GroupsScope(
          groups: groups,
          nav: groupsSpy.nav,
          places: GroupPostPlaces(groups),
          child: ListView(
            children: [
              for (final entry in controller.entries.whereType<TimelineModuleEntry>()) TimelineModule(entry: entry),
            ],
          ),
        ),
      ),
    );
    await settleTimeline(tester);
  }

  group('People you may know', () {
    testWidgets('three of the eight people, each with name, headline, reason and Connect; Show all opens the list', (
      tester,
    ) async {
      await pumpModules(tester);
      expect(byKeyName('module:people'), findsOneWidget);
      expect(find.text('People you may know'), findsOneWidget);
      for (final id in ['p0', 'p1', 'p2']) {
        expect(byKeyName('module-row:people:$id'), findsOneWidget);
        expect(byKeyName('module-action:people:$id'), findsOneWidget);
      }
      expect(byKeyName('module-row:people:p3'), findsNothing, reason: 'LinkedIn shows three');
      expect(find.text('Person Number0'), findsOneWidget);
      expect(find.text('Facilities Manager 0'), findsOneWidget);
      expect(find.text('Also at Northgate Campus'), findsNWidgets(3));
      expect(find.text('Connect'), findsNWidgets(3));
      expect(find.text('Show all'), findsWidgets);
    });

    testWidgets('Connect sends the invitation and reads Pending at once; Pending asks, then withdraws it', (
      tester,
    ) async {
      await pumpModules(tester);
      await tester.tap(byKeyName('module-action:people:p0'));
      await settleTimeline(tester);
      final sent = api.to('POST', '/network/invitations').single;
      expect(jsonDecode(jsonEncode(sent.data)), {'userId': 'p0'});
      expect(find.descendant(of: byKeyName('module-action:people:p0'), matching: find.text('Pending')), findsOneWidget);
      expect(controller.people.first.state, ConnectState.pending);

      await tester.tap(byKeyName('module-action:people:p0'));
      await tester.pumpAndSettle();
      expect(find.text('Withdraw invitation?'), findsOneWidget);
      expect(
        find.text('If you withdraw your invitation to Person Number0, you cannot invite them again for 21 days.'),
        findsOneWidget,
      );
      await tester.tap(byKeyName('confirm-yes'));
      await settleTimeline(tester);
      expect(api.to('DELETE', '/network/invitations/inv-p0'), hasLength(1));
      expect(find.descendant(of: byKeyName('module-action:people:p0'), matching: find.text('Connect')), findsOneWidget);
    });

    testWidgets("a refused Connect puts Connect back and says the API's sentence", (tester) async {
      await pumpModules(
        tester,
        extra: {
          'POST /network/invitations': (_) => (
            403,
            '{"statusCode":403,"message":"Make your profile public before you invite people to connect, so they can see '
                'who is asking.","code":"NETWORK.PROFILE_PRIVATE"}',
          ),
        },
      );
      await tester.tap(byKeyName('module-action:people:p1'));
      await settleTimeline(tester);
      expect(find.descendant(of: byKeyName('module-action:people:p1'), matching: find.text('Connect')), findsOneWidget);
      expect(find.textContaining('Make your profile public'), findsOneWidget);
    });

    // The whole list is My Network's (docs/network/NETWORK.md D15): the title row and Show all go to its tab.
    testWidgets('a row opens the person; the title row and Show all go to the My Network tab', (tester) async {
      await pumpModules(tester);
      await tester.tap(byKeyName('module-row:people:p2'));
      await tester.pumpAndSettle();
      expect(spy.of('profile'), ['p2']);

      await tester.tap(byKeyName('module-all:people'));
      await settleTimeline(tester);
      expect(spy.of('path'), ['/network']);

      await tester.tap(find.text('People you may know'));
      await settleTimeline(tester);
      expect(spy.of('path'), ['/network', '/network']);
    });

    testWidgets('a mutual connection reads as the website words it, with their face; "Active" with the clock', (
      tester,
    ) async {
      await pumpModules(
        tester,
        extra: {
          'GET /network/suggestions': (_) => [
            suggestionJson(
              'm1',
              'Leela Varghese',
              headline: 'Workplace Strategy Lead',
              signal: 'MUTUAL',
              count: 4,
              mutualCount: 4,
              mutuals: [suggestionJson('a1', 'Asha Menon')],
            ),
            suggestionJson('m2', 'Ravi Shah', signal: 'ACTIVE'),
          ],
        },
      );
      expect(find.text('Asha and 3 other mutual connections'), findsOneWidget);
      expect(find.text('Active in the Community'), findsOneWidget);
    });
  });

  group('Groups you may like', () {
    Finder toast(String text) => find.descendant(of: byKeyName('li-toast'), matching: find.text(text));
    Finder pillWord(String id, String word) =>
        find.descendant(of: byKeyName('module-action:groups:$id'), matching: find.text(word));

    testWidgets('each group with its logo, members, type and reason; a row opens the group; no Show all, no arrow', (
      tester,
    ) async {
      await pumpModules(tester);
      expect(byKeyName('module:groups'), findsOneWidget);
      expect(find.text('Groups you may like'), findsOneWidget);
      expect(find.text('1,204 members • Public group'), findsOneWidget);
      expect(find.text('12 members • Private group'), findsOneWidget);
      expect(find.text('3 of your connections are members'), findsOneWidget);
      expect(find.text('About ESG, which you follow'), findsOneWidget);
      // GROUPS.md decision 58: the Groups page is the drawer's row, so the module has no way to "show all".
      expect(byKeyName('module-all:groups'), findsNothing);
      expect(find.text('Show all'), findsNWidgets(2), reason: "the people's and the jobs' modules keep theirs");
      final arrows = find.descendant(
        of: byKeyName('module:groups'),
        matching: find.byWidgetPredicate((w) => w is LiIcon && w.glyph == LiGlyph.arrowRight),
      );
      expect(arrows, findsNothing, reason: 'no title arrow');
      await tester.tap(find.text('Groups you may like'));
      await tester.pumpAndSettle();
      expect(spy.of('path'), isEmpty, reason: 'the title row leads nowhere');

      await tester.tap(byKeyName('module-row:groups:g1'));
      await tester.pumpAndSettle();
      expect(spy.of('path'), ['/groups/slug-g1'], reason: "the site router opens the app's own group page");
    });

    testWidgets(
      'Join runs the groups flow: "Group successfully joined." and Joined; a group whose managers decide asks '
      'for a note, says the request was sent and reads Requested',
      (tester) async {
        await pumpModules(tester);
        await tester.tap(byKeyName('module-action:groups:g1'));
        await settleTimeline(tester);
        expect(api.to('POST', '/groups/slug-g1/join'), hasLength(1));
        expect(jsonDecode(jsonEncode(api.to('POST', '/groups/slug-g1/join').single.data)), <String, Object?>{});
        expect(toast('Group successfully joined.'), findsOneWidget);
        expect(pillWord('g1', 'Joined'), findsOneWidget);

        await tester.tap(byKeyName('module-action:groups:g2'));
        await tester.pumpAndSettle();
        expect(find.text('Ask to join Net-Zero Buildings'), findsOneWidget);
        expect(
          find.text("This group's managers decide who joins. You can tell them a little about yourself."),
          findsOneWidget,
        );
        await tester.enterText(byKeyName('group-join-note'), 'I run two chiller plants.');
        await tester.tap(byKeyName('group-join-send'));
        await settleTimeline(tester);
        final asked = api.to('POST', '/groups/slug-g2/join').single;
        expect(jsonDecode(jsonEncode(asked.data)), {'note': 'I run two chiller plants.'});
        expect(toast('Your request to join Net-Zero Buildings has been sent to its managers.'), findsOneWidget);
        expect(pillWord('g2', 'Requested'), findsOneWidget);
      },
    );

    testWidgets("the note's field is a line, not a box", (tester) async {
      await pumpModules(tester);
      await tester.tap(byKeyName('module-action:groups:g2'));
      await tester.pumpAndSettle();
      final field = tester.widget<TextField>(byKeyName('group-join-note'));
      final rest = field.decoration!.enabledBorder! as UnderlineInputBorder;
      final focused = field.decoration!.focusedBorder! as UnderlineInputBorder;
      expect(rest.borderSide.color, const Color(0xFF404040));
      expect(rest.borderSide.width, 1);
      expect(focused.borderSide.color, const Color(0xFF0A66C2));
      expect(focused.borderSide.width, 2);
      await tester.tap(byKeyName('group-join-cancel'));
      await tester.pumpAndSettle();
    });

    testWidgets("cancelling the note sends nothing; Joined leaves and Requested withdraws, each in LinkedIn's dialog", (
      tester,
    ) async {
      await pumpModules(
        tester,
        extra: {
          'POST /groups/slug-g1/leave': (_) => groupDetailJson('g1', 'Chiller Plant Operators', members: 1203),
          'POST /groups/slug-g2/leave': (_) => groupDetailJson('g2', 'Net-Zero Buildings', visibility: 'PRIVATE'),
        },
      );
      await tester.tap(byKeyName('module-action:groups:g2'));
      await tester.pumpAndSettle();
      await tester.tap(byKeyName('group-join-cancel'));
      await settleTimeline(tester);
      expect(api.to('POST', '/groups/slug-g2/join'), isEmpty);
      expect(pillWord('g2', 'Join'), findsOneWidget);

      await tester.tap(byKeyName('module-action:groups:g1'));
      await settleTimeline(tester);
      await tester.tap(byKeyName('module-action:groups:g1'));
      await tester.pumpAndSettle();
      expect(find.text('Leave Chiller Plant Operators?'), findsOneWidget);
      expect(
        find.text('You will no longer receive updates from this group. Would you still like to leave this group?'),
        findsOneWidget,
      );
      await tester.tap(byKeyName('li-dialog-confirm'));
      await settleTimeline(tester);
      expect(api.to('POST', '/groups/slug-g1/leave'), hasLength(1));
      expect(toast('You have left the group.'), findsOneWidget);
      expect(pillWord('g1', 'Join'), findsOneWidget);

      await tester.tap(byKeyName('module-action:groups:g2'));
      await tester.pumpAndSettle();
      await tester.enterText(byKeyName('group-join-note'), '');
      await tester.tap(byKeyName('group-join-send'));
      await settleTimeline(tester);
      expect(pillWord('g2', 'Requested'), findsOneWidget);
      await tester.tap(byKeyName('module-action:groups:g2'));
      await tester.pumpAndSettle();
      expect(find.text('Withdraw your request?'), findsOneWidget);
      expect(
        find.text('Your request to join Net-Zero Buildings will be taken back. You can ask again later.'),
        findsOneWidget,
      );
      // Cancel first: nothing is sent and the request stands.
      await tester.tap(byKeyName('li-dialog-cancel'));
      await settleTimeline(tester);
      expect(api.to('POST', '/groups/slug-g2/leave'), isEmpty);
      await tester.tap(byKeyName('module-action:groups:g2'));
      await tester.pumpAndSettle();
      await tester.tap(byKeyName('li-dialog-confirm'));
      await settleTimeline(tester);
      expect(api.to('POST', '/groups/slug-g2/leave'), hasLength(1));
      expect(toast('Request withdrawn.'), findsOneWidget);
      expect(pillWord('g2', 'Join'), findsOneWidget);
    });

    testWidgets('while the call is on its way the pill waits with its words kept, and a second tap sends nothing', (
      tester,
    ) async {
      final answer = Completer<Object?>();
      await pumpModules(tester, extra: {'POST /groups/slug-g1/join': (_) => answer.future});
      await tester.tap(byKeyName('module-action:groups:g1'));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
      await tester.pump();
      expect(pillWord('g1', 'Join'), findsOneWidget, reason: 'nothing optimistic');
      expect(tester.widget<LiPill>(byKeyName('module-action:groups:g1')).onTap, isNull);
      await tester.tap(byKeyName('module-action:groups:g1'));
      await tester.pump();
      expect(spy.of('path'), isEmpty, reason: 'the waiting pill keeps the tap: it does not open the row');
      answer.complete({'outcome': 'JOINED'});
      await settleTimeline(tester);
      expect(api.to('POST', '/groups/slug-g1/join'), hasLength(1));
      expect(pillWord('g1', 'Joined'), findsOneWidget);
      expect(groupsSpy.calls, isEmpty, reason: 'no welcome note was found, so no welcome screen');
    });
  });

  group('the rails', () {
    testWidgets('three records, each its name, a description and why; a row opens it, Show all its tab', (
      tester,
    ) async {
      await pumpModules(tester);
      expect(byKeyName('module:jobs'), findsOneWidget);
      expect(find.text('Popular jobs'), findsOneWidget);
      expect(byKeyName('module-row:jobs:j4'), findsNothing, reason: 'three, as LinkedIn shows');
      expect(find.text('Northgate Campus • Hyderabad'), findsOneWidget);
      expect(find.text('Chosen by 2 members • Applied by 2 members'), findsOneWidget);
      expect(find.text('Popular on ICR'), findsOneWidget);
      expect(find.text('New on ICR'), findsOneWidget);

      await tester.tap(byKeyName('module-row:jobs:j1'));
      await tester.tap(byKeyName('module-all:jobs'));
      await tester.tap(find.text('Popular jobs'));
      await tester.pumpAndSettle();
      expect(spy.of('path'), ['/jobs/j1']);
      expect(spy.of('railTab'), [RailKind.jobs, RailKind.jobs]);
    });

    test('the description and the reason line join their parts as LinkedIn does', () {
      const item = RailItem(
        id: 'c1',
        kind: RailKind.learning,
        title: 'Certificate in Facility Operations',
        href: '/learning/professional-development/c1',
        subtitle: 'ICR',
        meta: '5 days · 35 hours',
        stat: RailStat(kind: RailStatKind.learners, value: 128),
        reason: RailReason(signal: RailSignal.interest, topic: 'Facility Management'),
      );
      expect(RailRowTile.descriptionOf(item), 'ICR • 5 days · 35 hours');
      expect(RailRowTile.reasonOf(item), 'Because you follow Facility Management • 128 learners');
      expect(
        RailRowTile.descriptionOf(const RailItem(id: 'x', kind: RailKind.jobs, title: 'T', href: '/jobs/x')),
        isNull,
      );
    });
  });

  group('the module frame', () {
    testWidgets("LinkedIn's lengths: title row, rows, dividers inset 32 px, a full divider, the 48 dp footer", (
      tester,
    ) async {
      await pumpModules(
        tester,
        extra: {
          'GET /network/suggestions': (_) => [
            suggestionJson('a', 'Ravi Kumar', headline: 'Facilities Manager at Northgate'),
            suggestionJson(
              'b',
              'Leela Varghese',
              headline:
                  'Group Manager - Supply Chain Global Ops | Strategic, Technical Purchasing & Project Management',
              signal: 'ACTIVE',
            ),
          ],
        },
      );
      final module = tester.getRect(byKeyName('module:people'));
      final row0 = tester.getRect(byKeyName('module-row:people:a'));
      final row1 = tester.getRect(byKeyName('module-row:people:b'));
      // home-00 (px): the title row 117, a row with a one-line headline and a plain reason 182, with a two-line
      // headline and a reason row 233; 3 px between rows; the footer 126 after a 3 px divider.
      double px(double dp) => dp * LiLook.refDpr;
      expect(px(row0.top - module.top), closeTo(117, 0.5));
      expect(px(row0.height), closeTo(182, 0.5));
      expect(px(row1.top - row0.bottom), closeTo(3, 0.5));
      expect(px(row1.height), closeTo(233, 0.5));
      final footer = tester.getRect(byKeyName('module-all:people'));
      expect(px(footer.top - row1.bottom), closeTo(3, 0.5));
      expect(px(footer.height), closeTo(126, 0.5));
      expect(footer.bottom, closeTo(module.bottom, 0.01));
      // The pill: 32 dp, its right edge 16 dp from the screen's, its top level with the photo's.
      final pill = tester.getRect(byKeyName('module-action:people:a'));
      expect(pill.height, LiLook.pillButton);
      expect(pill.right, closeTo(liPhoneSize.width - LiLook.moduleRight, 0.01));
      expect(pill.top, closeTo(row0.top + LiLook.moduleRowPad, 0.01));
      final dividers = tester.widgetList<ModuleDivider>(find.byType(ModuleDivider)).toList();
      expect(dividers.where((d) => d.inset), isNotEmpty);
    });

    testWidgets('a row alone draws as the module does', (tester) async {
      await pumpModules(tester);
      await tester.pumpWidget(
        timelineApp(
          controller,
          spy.nav,
          ListView(
            children: [
              PersonRow(
                person: personOf('x', 'Solo Person', headline: 'Head of FM'),
                kind: 'test',
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Follows you'), findsOneWidget);
      expect(byKeyName('module-action:test:x'), findsOneWidget);
    });
  });
}
