// GROUPS.md §2.11, §4.7, §9: the people page for the five lists over the real GroupsController,
// GroupPeopleController and TimelineController on a fake API answering the live samples (test/fixtures/groups/):
// the reads per list (status, admins=true, search, repeated filter keys, facets once), the reader's own row, the
// rows and their buttons, the ⋮ sheet by rank and relation with the confirmations of decision 49, Approve / Decline /
// Withdraw / Unblock, the refusals, the empty, not-allowed and not-found states, paging, and the controller's rules.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/features/groups/data/group_models.dart';
import 'package:icr_mobile/features/groups/groups_controller.dart';
import 'package:icr_mobile/features/groups/people/group_people_controller.dart';
import 'package:icr_mobile/features/groups/people/people_screen.dart';
import 'package:icr_mobile/features/groups/people/person_row.dart' show groupDay;
import 'package:icr_mobile/features/groups/people/person_sheet.dart';
import 'package:icr_mobile/features/timeline/data/timeline_models.dart' show Relation, RelationState;
import 'package:icr_mobile/features/timeline/look/li_group_kit.dart' show LiGroupPill, LiSpinner;
import 'package:icr_mobile/features/timeline/timeline_controller.dart';

import 'helpers/account_harness.dart';
import 'helpers/groups_harness.dart';
import 'helpers/paged_rows.dart';
import 'helpers/timeline_harness.dart' show HandTimers, NavSpy, startedTimeline;

const _fh = facilityHeadsSlug;
final _bina = groupsPersonas['branchadmin@icr.test']!;
final _vivek = groupsPersonas['vendor@icr.test']!;
final _bhavna = groupsPersonas['buyer@icr.test']!;
final _rahul = groupsPersonas['recruiter@icr.test']!;
final _pooja = groupsPersonas['professional@icr.test']!;
final _hema = groupsPersonas['hiringmanager@icr.test']!;
final _staff = groupsPersonas['superadmin@icr.test']!;
final _outsider = groupsPersonas['companyadmin@icr.test']!;

/// A sample's body with every photo taken out (a widget test reads no network pictures; rows then draw the ghost).
Object? _offline(Object? json) => switch (json) {
  final Map<String, dynamic> map => {
    for (final e in map.entries) e.key: e.key == 'avatarUrl' ? null : _offline(e.value),
  },
  final List<dynamic> list => [for (final v in list) _offline(v)],
  _ => json,
};

Object? _sample(String file) => _offline(groupsFixture(file));

/// A group page sample read as Facility Heads (its slug made [_fh]: the session keeps a page under its own slug).
Object? _asFacilityHeads(String file) => _offline({...groupsMap(file), 'slug': _fh});

/// What `GroupsNavSpy` records for `openGroup` and `openGroups`.
typedef _GroupCall = ({String slug, GroupSummary? seed, GroupLegacyTab? tab, bool replace});
typedef _GroupsCall = ({GroupsTab tab, String? search, bool showInvitations, bool replace});

/// What every test of the page sees, and what it records.
class _Page {
  _Page(this.api, this.timeline, this.groups, this.spy, this.nav);

  final FakeApi api;
  final TimelineController timeline;
  final GroupsController groups;
  final GroupsNavSpy spy;
  final NavSpy nav;

  HandTimers get timers => timeline.timers as HandTimers;
}

/// Lets the fake API's answers arrive round after round (a page reads the group, then its list and the filters'
/// values), then finishes the page's way in. Never waits for a spinner to settle.
Future<void> _settle(WidgetTester tester, [int rounds = 12]) async {
  for (var i = 0; i < rounds; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
    await tester.pump(const Duration(milliseconds: 16));
  }
  // A page's way in and out takes up to 800 ms (Material 3's fade-forwards transition); one that finished leaving is
  // taken away on the next frame.
  await tester.pump(const Duration(seconds: 1));
  await tester.pump();
}

/// The people page of [slug] ([list]) opened from a page of the app, as [viewerId]; with [network] the timeline is
/// started (the server asked once: relations come in a batch).
Future<_Page> _openPeople(
  WidgetTester tester,
  Map<String, ApiHandler> routes, {
  String viewerId = groupsViewerId,
  GroupPeopleList list = GroupPeopleList.members,
  String slug = _fh,
  bool network = false,
}) async {
  final api = groupsApi(routes);
  final timeline = network
      ? await startedTimeline(tester, groupsTimelineOn(api, viewerId: viewerId))
      : groupsTimelineController(api, viewerId: viewerId);
  final groups = groupsControllerOn(api, timeline: timeline, viewerId: viewerId);
  final spy = GroupsNavSpy();
  final nav = NavSpy();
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
      nav: spy.nav,
      timelineNav: nav.nav,
    ),
  );
  unawaited(openGroupPeople(home, slug, list: list));
  await _settle(tester);
  return _Page(api, timeline, groups, spy, nav);
}

/// Facility Heads as [file] reads it to its reader.
Map<String, ApiHandler> _group(String file) => {'GET /groups/$_fh': (_) => _sample(file)};

/// The members list (`members.json`) and its facets.
Map<String, ApiHandler> _members() => {
  'GET /groups/$_fh/members': (_) => _sample('members.json'),
  'GET /groups/$_fh/members/facets': (_) => _sample('members-facets.json'),
};

/// The members list as the server holds it once a role change was saved: [_members] with each `PATCH …/role` the
/// page sends written into its row, as a re-read after the change then reads it.
Map<String, ApiHandler> _membersTakingRoles() {
  final roles = <String, Object?>{};
  return {
    ..._members(),
    'GET /groups/$_fh/members': (_) {
      final page = _sample('members.json')! as Map<String, dynamic>;
      return {
        ...page,
        'data': [
          for (final row in (page['data'] as List).cast<Map<String, dynamic>>())
            roles.containsKey(row['id']) ? {...row, 'role': roles[row['id']]} : row,
        ],
      };
    },
    for (final id in [_vivek, _bhavna, _rahul, _pooja, _hema])
      'PATCH /groups/$_fh/members/$id/role': (call) {
        roles[id] = call.json['role'];
        return {'role': call.json['role']};
      },
  };
}

Finder _key(String key) => find.byKey(ValueKey(key));

/// Taps [finder] after scrolling the list until it is drawn.
Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
  await tester.pump();
}

/// Opens [userId]'s ⋮ sheet.
Future<void> _more(WidgetTester tester, String userId) async {
  await _tap(tester, _key('people-row-more:$userId'));
  await tester.pump(const Duration(milliseconds: 400));
}

/// Presses the sheet's row [id], then lets its dialog open.
Future<void> _row(WidgetTester tester, String id) async {
  await tester.tap(_key('person-sheet-row:$id'));
  await tester.pump(const Duration(milliseconds: 400));
}

Finder _toast(String words) => find.descendant(of: _key('li-toast'), matching: find.text(words));

/// Lets a toast run its 4 s and go (it floats over a sheet's last rows while it shows).
Future<void> _toastGone(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 4));
  await tester.pump(const Duration(milliseconds: 100));
}

/// [count] people asking to join, newest first (the requests list's order): r1 … r[count].
List<Map<String, Object?>> _askers([int count = 25]) => [
  for (var i = 1; i <= count; i++) memberJson('r$i', 'Requester $i', status: 'REQUESTED'),
];

/// The owner's requests list held by [server]: each approval takes its row out of the list on the server at once,
/// and answers once [answer] completes when one is given.
Map<String, ApiHandler> _queue(PagedRows server, {Future<void>? answer}) => {
  ..._group('group-owner-private.json'),
  'GET /groups/$_fh/members': server.page,
  for (final id in server.ids)
    'POST /groups/$_fh/requests/$id/approve': (_) async {
      server.remove(id);
      if (answer != null) await answer;
      return groupsWritten('approve.json');
    },
};

/// r[from] … r[to].
List<String> _asked(int from, int to) => [for (var i = from; i <= to; i++) 'r$i'];

/// Removes [userId] from the members list as its ⋮ sheet does ("Remove from group", then the confirmation), and lets
/// the answers come (a few rounds: the removal, the group's quiet re-read and a next page the list asks for).
Future<void> _removeThroughSheet(WidgetTester tester, String userId) async {
  await _more(tester, userId);
  await _row(tester, 'remove');
  await tester.tap(_key('li-dialog-confirm'));
  await _settle(tester, 3);
}

void main() {
  group('the members list', () {
    testWidgets("as its owner: the title, the reads, the owner's own row first, every other row with its buttons", (
      tester,
    ) async {
      final page = await _openPeople(tester, {..._group('group-owner-private.json'), ..._members()}, viewerId: _bina);
      expect(_key('people-page:members'), findsOneWidget);
      expect(find.text('5 members'), findsOneWidget);
      expect(page.api.last('GET /groups/$_fh/members').query, {'status': 'ACTIVE', 'page': 1, 'limit': 20});
      expect(page.api.last('GET /groups/$_fh/members/facets').query, {'status': 'ACTIVE'});
      expect(page.api.count('GET /groups/$_fh/members/facets'), 1);
      // The reader's own row first, with the owner's chip and no buttons; their id is not drawn again below.
      final me = _key('people-me');
      expect(find.descendant(of: me, matching: find.text('Bina BranchAdmin')), findsOneWidget);
      expect(find.descendant(of: me, matching: find.text('Owner')), findsOneWidget);
      expect(find.descendant(of: me, matching: find.text('E2E Test Vendor Co')), findsOneWidget);
      expect(_key('people-row:$_bina'), findsNothing);
      expect(_key('people-row-message:$_bina'), findsNothing);
      expect(
        tester.getTopLeft(me).dy,
        lessThan(tester.getTopLeft(_key('people-row:$_vivek')).dy),
        reason: 'the own row comes first',
      );
      // The others in the API's order, the manager with a chip, each with Message and (an owner outranks them) ⋮.
      final order = [_vivek, _bhavna, _rahul, _pooja].map((id) => tester.getTopLeft(_key('people-row:$id')).dy);
      expect(order.toList(), [...order]..sort());
      expect(find.descendant(of: _key('people-row:$_vivek'), matching: find.text('Manager')), findsOneWidget);
      expect(
        find.descendant(
          of: _key('people-row:$_vivek'),
          matching: find.text('Hard services and vendor management across mixed-use portfolios'),
        ),
        findsOneWidget,
      );
      for (final id in [_vivek, _bhavna, _rahul, _pooja]) {
        expect(_key('people-row-message:$id'), findsOneWidget);
        expect(_key('people-row-more:$id'), findsOneWidget);
      }
      // No degree on this page, and a person with neither headline nor company has no line.
      expect(find.textContaining('1st'), findsNothing);
      expect(find.byKey(const ValueKey('people-filter:location')), findsOneWidget);
    });

    testWidgets('a row opens the profile, Message the conversation; the own row opens the reader\'s profile', (
      tester,
    ) async {
      final page = await _openPeople(tester, {..._group('group-owner-private.json'), ..._members()}, viewerId: _bina);
      await _tap(tester, find.text('Rahul Recruiter'));
      expect(page.nav.of('profile'), [_rahul]);
      await _tap(tester, _key('people-row-message:$_vivek'));
      expect(page.nav.of('messages'), [_vivek]);
      await _tap(tester, find.text('Bina BranchAdmin'));
      expect(page.nav.of('profile'), [_rahul, _bina]);
    });

    testWidgets('a member sees no ⋮ where the sheet would be empty; the network adds Connect and Withdraw invitation', (
      tester,
    ) async {
      final page = await _openPeople(tester, {
        ..._group('group-member-private-postsheld.json'),
        ..._members(),
        'GET /network/relations': (call) => {
          'relations': {
            for (final id in (call.query['ids'] as String).split(','))
              id: {
                'state': switch (id) {
                  _ when id == _vivek => 'INVITED_BY_ME',
                  _ when id == _rahul => 'CONNECTED',
                  _ => 'NONE',
                },
                'degree': id == _rahul ? 1 : 3,
                'mutualCount': 0,
                'mutuals': const <Object>[],
                'invitationId': id == _vivek ? 'inv-vivek' : null,
                'connections': 0,
              },
          },
        },
        'POST /network/invitations': (call) => {'outcome': 'SENT'},
        'DELETE /network/invitations/inv-vivek': (_) => {'withdrawn': true},
      }, network: true);
      // The relations come in one batch once the rows are drawn.
      page.timers.tick(TimelineController.relationWindow);
      await _settle(tester);
      expect(_key('people-me'), findsOneWidget, reason: 'Bhavna, a member, is first');
      expect(_key('people-row-more:$_bina'), findsOneWidget, reason: 'Connect');
      expect(_key('people-row-more:$_vivek'), findsOneWidget, reason: 'Withdraw invitation');
      expect(_key('people-row-more:$_rahul'), findsNothing, reason: 'connected, and a member removes nobody');
      expect(_key('people-row-message:$_rahul'), findsOneWidget);

      await _more(tester, _bina);
      expect(_key('person-sheet-row:connect'), findsOneWidget);
      expect(find.text('Make owner'), findsNothing);
      expect(find.text('Remove from group'), findsNothing);
      await _row(tester, 'connect');
      await _settle(tester);
      expect(page.api.last('POST /network/invitations').json, {'userId': _bina});
      expect(_toast('Invitation sent to Bina BranchAdmin.'), findsOneWidget);
      await _toastGone(tester);

      await _more(tester, _vivek);
      expect(find.text('Withdraw invitation'), findsOneWidget);
      expect(_key('person-sheet-row:connect'), findsNothing);
      await _row(tester, 'withdraw-invitation');
      expect(find.text('Withdraw invitation?'), findsOneWidget);
      expect(
        find.text('If you withdraw your invitation to Vivek Vendor, you cannot invite them again for 21 days.'),
        findsOneWidget,
      );
      await tester.tap(_key('li-dialog-confirm'));
      await _settle(tester);
      expect(page.api.count('DELETE /network/invitations/inv-vivek'), 1);
      expect(_toast('Invitation withdrawn.'), findsOneWidget);
    });

    testWidgets("an owner's sheet: one row per role the person does not hold, then removal when they outrank them", (
      tester,
    ) async {
      await _openPeople(tester, {..._group('group-owner-private.json'), ..._members()}, viewerId: _bina);
      await _more(tester, _vivek);
      final rows = find.byWidgetPredicate(
        (w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('person-sheet-row:'),
      );
      expect(tester.widgetList(rows).map((w) => (w.key! as ValueKey<String>).value).toList(), [
        'person-sheet-row:make-owner',
        'person-sheet-row:make-member',
        'person-sheet-row:remove',
        'person-sheet-row:block',
      ]);
      expect(find.text('Make owner'), findsOneWidget);
      expect(find.text('Make member'), findsOneWidget);
      expect(find.text('Remove from group'), findsOneWidget);
      expect(find.text('Remove and block'), findsOneWidget);
    });

    testWidgets('Make owner asks first, then PATCHes the role, redraws the chip and re-reads the group quietly', (
      tester,
    ) async {
      final page = await _openPeople(tester, {
        ..._group('group-owner-private.json'),
        ..._membersTakingRoles(),
      }, viewerId: _bina);
      final reads = page.api.count('GET /groups/$_fh');
      await _more(tester, _vivek);
      await _row(tester, 'make-owner');
      expect(find.text('Make Vivek Vendor an owner?'), findsOneWidget);
      expect(find.text("Owners can change anyone's role, remove managers and delete the group."), findsOneWidget);
      // Cancel sends nothing.
      await tester.tap(_key('li-dialog-cancel'));
      await tester.pump(const Duration(milliseconds: 400));
      expect(page.api.count('PATCH /groups/$_fh/members/$_vivek/role'), 0);
      await _more(tester, _vivek);
      await _row(tester, 'make-owner');
      expect(find.descendant(of: _key('li-dialog-confirm'), matching: find.text('Make owner')), findsOneWidget);
      await tester.tap(_key('li-dialog-confirm'));
      await _settle(tester);
      expect(page.api.last('PATCH /groups/$_fh/members/$_vivek/role').json, {'role': 'OWNER'});
      expect(_toast('Vivek Vendor is now Owner.'), findsOneWidget);
      expect(find.descendant(of: _key('people-row:$_vivek'), matching: find.text('Owner')), findsOneWidget);
      expect(page.api.count('GET /groups/$_fh'), reads + 1, reason: 'the group is read again quietly');
    });

    testWidgets('Make manager on a member asks nothing', (tester) async {
      final page = await _openPeople(tester, {
        ..._group('group-owner-private.json'),
        ..._membersTakingRoles(),
      }, viewerId: _bina);
      await _more(tester, _bhavna);
      await _row(tester, 'make-manager');
      expect(_key('li-dialog'), findsNothing);
      await _settle(tester);
      expect(page.api.last('PATCH /groups/$_fh/members/$_bhavna/role').json, {'role': 'MANAGER'});
      expect(_toast('Bhavna Buyer is now Manager.'), findsOneWidget);
      expect(find.descendant(of: _key('people-row:$_bhavna'), matching: find.text('Manager')), findsOneWidget);
      // Members are listed by role: the rows held are read again, in the server's order (admin-1).
      expect(page.api.count('GET /groups/$_fh/members'), 2);
    });

    // The final re-check (N1): the quiet re-read after a role change failed on a list with no next page. Its sentence
    // and "Try again" were drawn, but "Try again" read nothing: the next read stopped at the end of the list before it
    // looked at the rows held being out of the server's order.
    testWidgets('a role change whose quiet re-read fails on a one-page list: the sentence and "Try again"; "Try '
        'again" reads the rows again', (tester) async {
      var down = false;
      final routes = _membersTakingRoles();
      final members = routes['GET /groups/$_fh/members']!;
      final patch = routes['PATCH /groups/$_fh/members/$_bhavna/role']!;
      final page = await _openPeople(tester, {
        ..._group('group-owner-private.json'),
        ...routes,
        'GET /groups/$_fh/members': (call) {
          if (down) throwOffline();
          return members(call);
        },
        'PATCH /groups/$_fh/members/$_bhavna/role': (call) {
          final answer = patch(call);
          // The network drops right after the change is saved: the quiet re-read of the rows held fails.
          down = true;
          return answer;
        },
      }, viewerId: _bina);
      await _more(tester, _bhavna);
      await _row(tester, 'make-manager');
      await _settle(tester);
      expect(_key('people-error'), findsOneWidget);
      // The toast goes, and the network comes back.
      await tester.pump(const Duration(seconds: 5));
      final reads = page.api.count('GET /groups/$_fh/members');
      down = false;
      await _tap(tester, _key('people-retry'));
      await _settle(tester);
      expect(page.api.count('GET /groups/$_fh/members'), greaterThan(reads), reason: '"Try again" reads the rows');
      expect(_key('people-error'), findsNothing);
      expect(find.descendant(of: _key('people-row:$_bhavna'), matching: find.text('Manager')), findsOneWidget);
    });

    testWidgets(
      'demoting a co-owner asks first; a refusal (LAST_OWNER) toasts the API\'s sentence and changes nothing',
      (tester) async {
        var refuse = false;
        final page = await _openPeople(tester, {
          'GET /groups/$_fh': (_) => _asFacilityHeads('group-owner-public.json'),
          'GET /groups/$_fh/members': (_) => groupsPageJson([
            memberJson(_pooja, 'Pooja Professional', role: 'OWNER'),
            memberJson(_vivek, 'Vivek Vendor', role: 'OWNER'),
            memberJson(_bhavna, 'Bhavna Buyer'),
          ]),
          'GET /groups/$_fh/members/facets': (_) => _sample('members-facets.json'),
          'PATCH /groups/$_fh/members/$_pooja/role': (call) => refuse
              ? ApiReply(groupsStatus('written/last-owner-409.json'), groupsWritten('last-owner-409.json'))
              : {'role': call.json['role']},
        }, viewerId: _vivek);
        await _more(tester, _pooja);
        expect(find.text('Make manager'), findsOneWidget);
        expect(find.text('Make member'), findsOneWidget);
        expect(find.text('Remove from group'), findsNothing, reason: 'an owner never removes a co-owner');
        await _row(tester, 'make-member');
        expect(find.text('Remove Pooja Professional as an owner?'), findsOneWidget);
        expect(find.text('They will no longer be able to change roles or delete the group.'), findsOneWidget);
        expect(find.descendant(of: _key('li-dialog-confirm'), matching: find.text('Make member')), findsOneWidget);
        refuse = true;
        await tester.tap(_key('li-dialog-confirm'));
        await _settle(tester);
        expect(page.api.last('PATCH /groups/$_fh/members/$_pooja/role').json, {'role': 'MEMBER'});
        expect(
          _toast('This group would be left with no owner. Make another member an owner first, or delete the group.'),
          findsOneWidget,
        );
        expect(find.descendant(of: _key('people-row:$_pooja'), matching: find.text('Owner')), findsOneWidget);
      },
    );

    testWidgets('Remove asks, DELETEs, takes the row away and the title follows the re-read', (tester) async {
      var count = 5;
      final page = await _openPeople(tester, {
        'GET /groups/$_fh': (_) => {...groupsMap('group-owner-private.json'), 'memberCount': count},
        ..._members(),
        'DELETE /groups/$_fh/members/$_rahul': (call) {
          count = 4;
          return groupsWritten(call.query['block'] == 'true' ? 'remove-block.json' : 'remove.json');
        },
      }, viewerId: _bina);
      await _more(tester, _rahul);
      await _row(tester, 'remove');
      expect(find.text('Remove Rahul Recruiter?'), findsOneWidget);
      expect(
        find.text(
          'Rahul Recruiter will leave Facility Heads Bengaluru. Their posts stay in the group, and they can join again.',
        ),
        findsOneWidget,
      );
      await tester.tap(_key('li-dialog-confirm'));
      await _settle(tester);
      expect(page.api.last('DELETE /groups/$_fh/members/$_rahul').query, isEmpty);
      expect(_toast('Rahul Recruiter was removed from the group.'), findsOneWidget);
      expect(_key('people-row:$_rahul'), findsNothing);
      expect(find.text('4 members'), findsOneWidget);
    });

    testWidgets('Remove and block asks, DELETEs with block=true', (tester) async {
      final page = await _openPeople(tester, {
        ..._group('group-owner-private.json'),
        ..._members(),
        'DELETE /groups/$_fh/members/$_rahul': (_) => groupsWritten('remove-block.json'),
      }, viewerId: _bina);
      await _more(tester, _rahul);
      await _row(tester, 'block');
      expect(find.text('Remove and block Rahul Recruiter?'), findsOneWidget);
      expect(
        find.text(
          'Rahul Recruiter will leave Facility Heads Bengaluru and cannot find it, join it or be invited until you '
          'lift the block. Their posts stay in the group.',
        ),
        findsOneWidget,
      );
      await tester.tap(_key('li-dialog-confirm'));
      await _settle(tester);
      expect(page.api.last('DELETE /groups/$_fh/members/$_rahul').query, {'block': 'true'});
      expect(_toast('Rahul Recruiter was removed and cannot rejoin.'), findsOneWidget);
      expect(_key('people-row:$_rahul'), findsNothing);
    });

    testWidgets('a refusal to remove (CANNOT_REMOVE) is toasted and the row stays', (tester) async {
      await _openPeople(tester, {
        ..._group('group-owner-private.json'),
        ..._members(),
        'DELETE /groups/$_fh/members/$_rahul': (_) =>
            ApiReply.refusal(403, 'You cannot remove this member.', code: 'GROUP.CANNOT_REMOVE'),
      }, viewerId: _bina);
      await _more(tester, _rahul);
      await _row(tester, 'remove');
      await tester.tap(_key('li-dialog-confirm'));
      await _settle(tester);
      expect(_toast('You cannot remove this member.'), findsOneWidget);
      expect(_key('people-row:$_rahul'), findsOneWidget);
    });

    testWidgets('a manager removes members only and changes no role', (tester) async {
      await _openPeople(tester, {..._group('group-manager-private.json'), ..._members()}, viewerId: _vivek);
      expect(_key('people-me'), findsOneWidget);
      expect(find.descendant(of: _key('people-me'), matching: find.text('Manager')), findsOneWidget);
      expect(_key('people-row-more:$_bina'), findsNothing, reason: 'a manager does not outrank the owner');
      await _more(tester, _rahul);
      expect(find.text('Make owner'), findsNothing);
      expect(find.text('Make manager'), findsNothing);
      expect(find.text('Remove from group'), findsOneWidget);
      expect(find.text('Remove and block'), findsOneWidget);
    });

    testWidgets('ICR staff, not a member: no own row; every row, the owner\'s included, may be changed and removed', (
      tester,
    ) async {
      await _openPeople(tester, {..._group('group-staff-private.json'), ..._members()}, viewerId: _staff);
      expect(_key('people-me'), findsNothing);
      expect(_key('people-row:$_bina'), findsOneWidget);
      await _more(tester, _bina);
      expect(find.text('Make owner'), findsNothing);
      expect(find.text('Make manager'), findsOneWidget);
      expect(find.text('Make member'), findsOneWidget);
      expect(find.text('Remove from group'), findsOneWidget);
      expect(find.text('Remove and block'), findsOneWidget);
    });

    testWidgets('the search: 300 ms after the last key, up to four words; the own row leaves while words are typed', (
      tester,
    ) async {
      final page = await _openPeople(tester, {
        ..._group('group-member-private-postsheld.json'),
        'GET /groups/$_fh/members': (call) =>
            _sample(call.query['search'] == null ? 'members.json' : 'members-search.json'),
        'GET /groups/$_fh/members/facets': (_) => _sample('members-facets.json'),
      });
      expect(find.text('Search members'), findsOneWidget);
      await tester.enterText(_key('people-search'), 'v');
      await tester.pump(const Duration(milliseconds: 100));
      await tester.enterText(_key('people-search'), '  vi  ');
      await tester.pump(const Duration(milliseconds: 299));
      expect(page.api.count('GET /groups/$_fh/members'), 1, reason: 'still typing');
      await tester.pump(const Duration(milliseconds: 1));
      await _settle(tester);
      expect(page.api.count('GET /groups/$_fh/members'), 2);
      expect(page.api.last('GET /groups/$_fh/members').query, {
        'status': 'ACTIVE',
        'search': 'vi',
        'page': 1,
        'limit': 20,
      });
      expect(_key('people-me'), findsNothing);
      expect(_key('people-row:$_vivek'), findsOneWidget);
      expect(_key('people-row:$_rahul'), findsNothing);
      await tester.enterText(_key('people-search'), 'one two three four five');
      await tester.pump(const Duration(milliseconds: 300));
      await _settle(tester);
      expect(page.api.last('GET /groups/$_fh/members').query['search'], 'one two three four');
      // The X clears the words and reads the whole list at once.
      await tester.tap(_key('people-search-clear'));
      await _settle(tester);
      expect(page.api.last('GET /groups/$_fh/members').query.containsKey('search'), isFalse);
      expect(_key('people-me'), findsOneWidget);
    });

    testWidgets('nobody matching the words reads the website\'s sentence', (tester) async {
      await _openPeople(tester, {
        ..._group('group-member-private-postsheld.json'),
        'GET /groups/$_fh/members': (call) =>
            call.query['search'] == null ? _sample('members.json') : groupsPageJson(const []),
        'GET /groups/$_fh/members/facets': (_) => _sample('members-facets.json'),
      });
      await tester.enterText(_key('people-search'), 'zz');
      await tester.pump(const Duration(milliseconds: 300));
      await _settle(tester);
      expect(_key('people-none-found'), findsOneWidget);
      expect(find.text('Nobody matches your search and filters.'), findsOneWidget);
      expect(_key('people-empty'), findsNothing);
    });

    testWidgets('a filter pill opens its sheet of values; Show results sends repeated keys; Reset clears them', (
      tester,
    ) async {
      final page = await _openPeople(tester, {
        ..._group('group-member-private-postsheld.json'),
        'GET /groups/$_fh/members': (call) =>
            _sample(call.query['location'] == null ? 'members.json' : 'members-filter-location.json'),
        'GET /groups/$_fh/members/facets': (_) => _sample('members-facets.json'),
      });
      expect(find.text('Locations'), findsOneWidget);
      expect(find.text('Current company'), findsOneWidget);
      expect(find.text('Industry'), findsOneWidget);
      expect(find.text('School'), findsOneWidget);
      expect(_key('people-filter-reset'), findsNothing);
      await _tap(tester, _key('people-filter:location'));
      await tester.pump(const Duration(milliseconds: 400));
      expect(_key('filter-sheet:location'), findsOneWidget);
      expect(find.text('Bengaluru (3)'), findsOneWidget);
      expect(find.text('Pune (1)'), findsOneWidget);
      await tester.tap(_key('filter-value:Bengaluru'));
      await tester.tap(_key('filter-value:Pune'));
      await tester.pump();
      // Reset unticks them here; nothing is sent until Show results.
      await tester.tap(_key('filter-reset'));
      await tester.pump();
      await tester.tap(_key('filter-value:Bengaluru'));
      await tester.pump();
      await tester.tap(_key('filter-show'));
      await _settle(tester);
      expect(page.api.last('GET /groups/$_fh/members').query, {
        'status': 'ACTIVE',
        'location': ['Bengaluru'],
        'page': 1,
        'limit': 20,
      });
      expect(find.text('Locations (1)'), findsOneWidget);
      expect(_key('people-me'), findsNothing, reason: 'a filter is set');
      expect(_key('people-row:$_pooja'), findsNothing);
      // The industries read by their labels.
      await _tap(tester, _key('people-filter:industry'));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Facility management services (3)'), findsOneWidget);
      await tester.tap(_key('filter-value:FM_SERVICES'));
      await tester.tap(_key('filter-show'));
      await _settle(tester);
      expect(page.api.last('GET /groups/$_fh/members').query['industry'], ['FM_SERVICES']);
      expect(page.api.last('GET /groups/$_fh/members').query['location'], ['Bengaluru']);
      await _tap(tester, _key('people-filter-reset'));
      await _settle(tester);
      expect(page.api.last('GET /groups/$_fh/members').query, {'status': 'ACTIVE', 'page': 1, 'limit': 20});
      expect(find.text('Locations'), findsOneWidget);
      expect(_key('people-me'), findsOneWidget);
      expect(page.api.count('GET /groups/$_fh/members/facets'), 1, reason: 'the values are read once per page');
    });

    testWidgets('at most ten values are ticked; a filter with none says nobody has said it', (tester) async {
      await _openPeople(tester, {
        ..._group('group-member-private-postsheld.json'),
        'GET /groups/$_fh/members': (_) => _sample('members.json'),
        'GET /groups/$_fh/members/facets': (_) => {
          'location': [
            for (var i = 0; i < 12; i++) {'value': 'City $i', 'count': 12 - i},
          ],
          'company': const <Object>[],
          'industry': const <Object>[],
          'school': const <Object>[],
          'title': const <Object>[],
        },
      });
      await _tap(tester, _key('people-filter:company'));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Nobody in this list has said this yet.'), findsOneWidget);
      await tester.tapAt(const Offset(200, 40));
      await tester.pump(const Duration(milliseconds: 400));
      await _tap(tester, _key('people-filter:location'));
      await tester.pump(const Duration(milliseconds: 400));
      for (var i = 0; i < 11; i++) {
        await tester.ensureVisible(_key('filter-value:City $i'));
        await tester.pump();
        await tester.tap(_key('filter-value:City $i'));
        await tester.pump();
      }
      await tester.tap(_key('filter-show'));
      await _settle(tester);
      expect(find.text('Locations (10)'), findsOneWidget);
    });

    testWidgets('page after page: the next one near the end of the list', (tester) async {
      final page = await _openPeople(tester, {
        ..._group('group-member-private-postsheld.json'),
        'GET /groups/$_fh/members': (call) {
          final n = call.query['page'] as int;
          return groupsPageJson(
            [for (var i = 0; i < 20; i++) memberJson('p$n-$i', 'Person $n$i', company: 'Acme FM')],
            page: n,
            total: 45,
          );
        },
        'GET /groups/$_fh/members/facets': (_) => _sample('members-facets.json'),
      });
      expect(page.api.count('GET /groups/$_fh/members'), 1);
      await tester.drag(_key('people-list'), const Offset(0, -2000));
      await _settle(tester);
      expect(page.api.last('GET /groups/$_fh/members').query['page'], 2);
      await tester.drag(_key('people-list'), const Offset(0, -3000));
      await _settle(tester);
      expect(page.api.last('GET /groups/$_fh/members').query['page'], 3);
    });

    // The review's last round: a list too short to scroll whose next page failed waited, with nothing on screen, for a
    // scroll that could not come. The sentence and "Try again" now stand under its rows, whoever's rows they are.
    testWidgets('a list too short to scroll whose next page cannot be read: under its rows, the sentence and "Try '
        'again"; "Try again" reads on', (tester) async {
      var down = true;
      final page = await _openPeople(tester, {
        ..._group('group-member-private-postsheld.json'),
        'GET /groups/$_fh/members': (call) {
          final n = call.query['page'] as int;
          if (n == 1) {
            return groupsPageJson([for (var i = 0; i < 3; i++) memberJson('a$i', 'Person A$i')], hasNext: true);
          }
          if (down) throwOffline();
          return groupsPageJson([memberJson('b0', 'Person B0')], page: n, total: 21, hasNext: false);
        },
        'GET /groups/$_fh/members/facets': (_) => _sample('members-facets.json'),
      });
      await _settle(tester);
      expect(page.api.count('GET /groups/$_fh/members'), greaterThan(1), reason: 'a short page asks for the next');
      expect(_key('people-row:a2'), findsOneWidget);
      expect(_key('people-error'), findsOneWidget, reason: 'a list too short to scroll cannot ask again by itself');
      expect(
        tester.getTopLeft(_key('people-error')).dy,
        greaterThan(tester.getBottomLeft(_key('people-row:a2')).dy),
        reason: 'under the rows',
      );
      down = false;
      await _tap(tester, _key('people-retry'));
      await _settle(tester);
      expect(_key('people-error'), findsNothing);
      expect(_key('people-row:b0'), findsOneWidget);
    });

    // The final review: page 1 for new words failed while the rows of the old ones were held. "Try again" then read
    // the next page of the new words onto the old rows; it reads their page 1 now, and the old rows go.
    for (final (held, more) in [(45, true), (12, false)]) {
      testWidgets('page 1 for new words cannot be read ($held rows held, ${more ? 'more' : 'none'} waiting): the '
          'sentence and "Try again" under the rows held; "Try again" reads the words\' page 1 in their place', (
        tester,
      ) async {
        final people = PagedRows([for (var i = 0; i < held; i++) memberJson('p$i', 'Person $i')]);
        final zeds = PagedRows([for (var i = 0; i < 30; i++) memberJson('z$i', 'Zed $i')]);
        var down = false;
        final page = await _openPeople(tester, {
          ..._group('group-member-private-postsheld.json'),
          'GET /groups/$_fh/members': (call) {
            final words = (call.query['search'] as String?) ?? '';
            if (words.isNotEmpty && down) throwOffline();
            return (words.isEmpty ? people : zeds).page(call);
          },
          'GET /groups/$_fh/members/facets': (_) => _sample('members-facets.json'),
        });
        expect(_key('people-row:p0'), findsOneWidget);
        down = true;
        await tester.enterText(_key('people-search'), 'Zed');
        await tester.pump(const Duration(milliseconds: 400));
        await _settle(tester);
        await tester.scrollUntilVisible(_key('people-error'), 300, scrollable: find.byType(Scrollable).last);
        await _settle(tester);
        expect(_key('people-error'), findsOneWidget);
        List<Object?> searched() => [
          for (final c in page.api.where('GET /groups/$_fh/members'))
            if ((c.query['search'] ?? '') != '') c.query['page'],
        ];
        final before = searched().length;
        down = false;
        await _tap(tester, _key('people-retry'));
        await _settle(tester);
        expect(searched().length, greaterThan(before));
        expect(searched()[before], 1, reason: "the words' page 1, never their next page counted from the old rows");
        expect(_key('people-error'), findsNothing);
        await tester.drag(find.byType(Scrollable).last, const Offset(0, 20000));
        await _settle(tester);
        expect(_key('people-row:z0'), findsOneWidget);
        expect(_key('people-row:p0'), findsNothing, reason: 'a row the words do not match is not drawn under them');
      });
    }

    // The final re-check (N3): with page 1 for the words failing, the next read is page 1 again; on a list too short
    // to scroll, with more waiting, the page asks after every rebuild, so the 10 s pause is what keeps that one read.
    testWidgets('page 1 for new words cannot be read on a list too short to scroll: it is asked once, then waits out '
        'the pause; "Try again" asks at once', (tester) async {
      var down = false;
      // Every next page stays on its way (no failure, so no pause from it): the list stays short with more waiting.
      final never = Completer<void>();
      final page = await _openPeople(tester, {
        ..._group('group-member-private-postsheld.json'),
        'GET /groups/$_fh/members': (call) async {
          final words = (call.query['search'] as String?) ?? '';
          final n = call.query['page'] as int;
          if (n >= 2) await never.future;
          if (words.isNotEmpty && down) throwOffline();
          return groupsPageJson(
            [for (var i = 0; i < 3; i++) memberJson('$words$n-$i', 'Person $words $n $i')],
            page: n,
            total: 60,
            hasNext: true,
          );
        },
        'GET /groups/$_fh/members/facets': (_) => _sample('members-facets.json'),
      });
      down = true;
      await tester.enterText(_key('people-search'), 'Zed');
      await tester.pump(const Duration(milliseconds: 400));
      for (var i = 0; i < 150; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 2)));
        await tester.pump(const Duration(milliseconds: 16));
      }
      List<Object?> searched() => [
        for (final c in page.api.where('GET /groups/$_fh/members'))
          if ((c.query['search'] ?? '') != '') c.query['page'],
      ];
      expect(searched(), [1], reason: 'one read of page 1, then the pause');
      expect(_key('people-error'), findsOneWidget);
      down = false;
      await _tap(tester, _key('people-retry'));
      await _settle(tester);
      expect(searched().sublist(0, 2), [1, 1]);
      expect(_key('people-row:Zed1-0'), findsOneWidget);
    });

    // Round 3 of the review's admin-1: the reader's own row is drawn first, apart from the rows the list reads, so a
    // list whose every other row held has left is not drawn empty. With the next page failing, the own row stood
    // alone, with nothing under it, and a list of one row cannot be scrolled to ask again.
    testWidgets("a sole owner removes every other row held while the next page fails: under the reader's own row, the "
        'sentence and "Try again"; "Try again" reads on', (tester) async {
      // Page 1 holds the owner's own row and m1-m19; five more wait.
      final server = PagedRows([
        memberJson(_bina, 'Bina BranchAdmin', role: 'OWNER'),
        for (var i = 1; i <= 24; i++) memberJson('m$i', 'Member $i'),
      ]);
      var down = true;
      var reads = 0;
      final page = await _openPeople(tester, {
        ..._group('group-owner-private.json'),
        'GET /groups/$_fh/members': (call) {
          reads += 1;
          // Every read after page 1 finds no connection until the test says so.
          if (reads > 1 && down) throwOffline();
          return server.page(call);
        },
        'GET /groups/$_fh/members/facets': (_) => _sample('members-facets.json'),
        for (var i = 1; i <= 24; i++)
          'DELETE /groups/$_fh/members/m$i': (_) {
            server.remove('m$i');
            return groupsWritten('remove.json');
          },
      }, viewerId: _bina);
      for (var i = 1; i <= 19; i++) {
        await _removeThroughSheet(tester, 'm$i');
      }
      await _settle(tester);
      expect(page.api.count('GET /groups/$_fh/members'), greaterThan(1), reason: 'the next page was asked');
      expect(_key('people-me'), findsOneWidget);
      expect(find.byKey(const ValueKey('people-row:m19')), findsNothing);
      expect(_key('people-error'), findsOneWidget, reason: 'the own row never stands alone while more wait');
      expect(find.text("Can't reach ICR right now. Check your connection and try again."), findsOneWidget);
      expect(
        tester.getTopLeft(_key('people-error')).dy,
        greaterThan(tester.getBottomLeft(_key('people-me')).dy),
        reason: 'under the own row',
      );
      down = false;
      await _tap(tester, _key('people-retry'));
      await _settle(tester);
      expect(_key('people-error'), findsNothing);
      for (var i = 20; i <= 24; i++) {
        expect(_key('people-row:m$i'), findsOneWidget);
      }
    });

    // The same with the reader's own row on a later page (a staffer who is a member, ranked under twenty managers):
    // the rows held run out, the list reads on by itself, and the own row is all that is drawn meanwhile.
    testWidgets("the reader's own row on a later page, every row held removed: the spinner under it while the next "
        'page is on its way; when that fails, the sentence and "Try again"', (tester) async {
      final server = PagedRows([
        for (var i = 1; i <= 20; i++) memberJson('m$i', 'Manager $i', role: 'MANAGER'),
        memberJson(_bina, 'Bina BranchAdmin'),
        for (var i = 21; i <= 24; i++) memberJson('m$i', 'Member $i'),
      ]);
      var down = true;
      Completer<void>? slow;
      var reads = 0;
      final staffMember = groupsMap('group-owner-private.json');
      final page = await _openPeople(tester, {
        // ICR staff who is also a plain member of the group: staff outrank every manager.
        'GET /groups/$_fh': (_) => _offline({
          ...staffMember,
          'viewer': {...(staffMember['viewer']! as Map<String, dynamic>), 'role': 'MEMBER'},
        }),
        'GET /groups/$_fh/members': (call) async {
          reads += 1;
          if (reads > 1 && down) throwOffline();
          if (reads > 1 && slow != null) await slow.future;
          return server.page(call);
        },
        'GET /groups/$_fh/members/facets': (_) => _sample('members-facets.json'),
        for (var i = 1; i <= 20; i++)
          'DELETE /groups/$_fh/members/m$i': (_) {
            server.remove('m$i');
            return groupsWritten('remove.json');
          },
      }, viewerId: _bina);
      for (var i = 1; i <= 20; i++) {
        await _removeThroughSheet(tester, 'm$i');
      }
      await _settle(tester);
      expect(page.api.count('GET /groups/$_fh/members'), greaterThan(1), reason: 'the list read on by itself');
      expect(_key('people-me'), findsOneWidget);
      expect(_key('people-empty'), findsNothing);
      expect(_key('people-error'), findsOneWidget, reason: 'the own row never stands alone while more wait');
      // "Try again" on a slow network: the spinner under the own row until the page comes.
      down = false;
      slow = Completer<void>();
      await _tap(tester, _key('people-retry'));
      await _settle(tester);
      expect(_key('people-error'), findsNothing);
      expect(find.descendant(of: _key('people-list'), matching: find.byType(LiSpinner)), findsOneWidget);
      slow.complete();
      await _settle(tester);
      expect(find.descendant(of: _key('people-list'), matching: find.byType(LiSpinner)), findsNothing);
      for (var i = 21; i <= 24; i++) {
        expect(_key('people-row:m$i'), findsOneWidget);
      }
      expect(_key('people-row:$_bina'), findsNothing, reason: 'the own row is drawn once, first');
    });
  });

  group('the admins list', () {
    testWidgets('admins=true for the list and its values; the reader in place, without buttons', (tester) async {
      final page = await _openPeople(
        tester,
        {
          ..._group('group-owner-private.json'),
          'GET /groups/$_fh/members': (_) => _sample('members-admins.json'),
          'GET /groups/$_fh/members/facets': (_) => _sample('members-facets-admins.json'),
        },
        viewerId: _bina,
        list: GroupPeopleList.admins,
      );
      expect(find.text('Admins'), findsOneWidget);
      expect(find.text('Search group admins'), findsOneWidget);
      expect(page.api.last('GET /groups/$_fh/members').query, {
        'status': 'ACTIVE',
        'admins': 'true',
        'page': 1,
        'limit': 20,
      });
      expect(page.api.last('GET /groups/$_fh/members/facets').query, {'status': 'ACTIVE', 'admins': 'true'});
      expect(_key('people-me'), findsNothing);
      expect(_key('people-row:$_bina'), findsOneWidget);
      expect(_key('people-row-message:$_bina'), findsNothing);
      expect(_key('people-row-more:$_vivek'), findsOneWidget);
    });

    testWidgets('a manager made a member leaves the admins list', (tester) async {
      await _openPeople(
        tester,
        {
          ..._group('group-owner-private.json'),
          'GET /groups/$_fh/members': (_) => _sample('members-admins.json'),
          'GET /groups/$_fh/members/facets': (_) => _sample('members-facets-admins.json'),
          'PATCH /groups/$_fh/members/$_vivek/role': (call) => {'role': call.json['role']},
        },
        viewerId: _bina,
        list: GroupPeopleList.admins,
      );
      await _more(tester, _vivek);
      await _row(tester, 'make-member');
      expect(_key('li-dialog'), findsNothing, reason: 'Vivek is a manager, not an owner');
      await _settle(tester);
      expect(_toast('Vivek Vendor is now Member.'), findsOneWidget);
      expect(_key('people-row:$_vivek'), findsNothing);
    });

    testWidgets('an empty admins list (a staffer\'s view)', (tester) async {
      await _openPeople(
        tester,
        {
          ..._group('group-staff-private.json'),
          'GET /groups/$_fh/members': (_) => groupsPageJson(const []),
          'GET /groups/$_fh/members/facets': (_) => _sample('members-facets-requests.json'),
        },
        viewerId: _staff,
        list: GroupPeopleList.admins,
      );
      expect(_key('people-empty'), findsOneWidget);
      expect(find.text('No admins to show'), findsOneWidget);
      expect(find.text("The group's owners and managers appear here."), findsOneWidget);
    });
  });

  group('requests', () {
    Map<String, ApiHandler> requests({
      Object? Function(ApiCall call)? approve,
      Object? Function(ApiCall call)? decline,
    }) => {
      ..._group('group-owner-private.json'),
      'GET /groups/$_fh/members': (_) => _sample('members-requests.json'),
      'POST /groups/$_fh/requests/$_hema/approve': approve ?? (_) => groupsWritten('approve.json'),
      'POST /groups/$_fh/requests/$_hema/decline': decline ?? (_) => groupsWritten('decline.json'),
    };

    testWidgets('the date asked, the note, Decline and Approve; no filters', (tester) async {
      final page = await _openPeople(tester, requests(), viewerId: _bina, list: GroupPeopleList.requests);
      expect(find.text('Requests'), findsOneWidget);
      expect(find.text('Search requests'), findsOneWidget);
      expect(page.api.last('GET /groups/$_fh/members').query, {'status': 'REQUESTED', 'page': 1, 'limit': 20});
      expect(page.api.count('GET /groups/$_fh/members/facets'), 0);
      expect(_key('people-filter:location'), findsNothing);
      final row = _key('people-row:$_hema');
      expect(find.descendant(of: row, matching: find.text('Hema HiringManager')), findsOneWidget);
      expect(
        find.descendant(of: row, matching: find.text('Asked on ${groupDay(DateTime.utc(2026, 11, 22, 6, 49))}')),
        findsOneWidget,
      );
      expect(find.descendant(of: row, matching: find.text('I look after two campuses in Whitefield.')), findsOneWidget);
      expect(_key('people-decline:$_hema'), findsOneWidget);
      expect(_key('people-approve:$_hema'), findsOneWidget);
      expect(_key('people-row-message:$_hema'), findsNothing);
      expect(find.text('Owner'), findsNothing, reason: 'no chip on a request');
    });

    testWidgets('Approve: no question, the row leaves, the toast, then the empty state with its way to the posts', (
      tester,
    ) async {
      final page = await _openPeople(tester, requests(), viewerId: _bina, list: GroupPeopleList.requests);
      await _tap(tester, _key('people-approve:$_hema'));
      expect(_key('li-dialog'), findsNothing);
      await _settle(tester);
      expect(page.api.count('POST /groups/$_fh/requests/$_hema/approve'), 1);
      expect(_toast('Hema HiringManager is now a member.'), findsOneWidget);
      expect(_key('people-row:$_hema'), findsNothing);
      expect(find.text('No requests to review'), findsOneWidget);
      expect(find.text('Nice job! Check back later for new requests to join your group.'), findsOneWidget);
      await _tap(tester, find.text('View group posts'));
      final call = page.spy.of('group').single! as _GroupCall;
      expect(call.slug, _fh);
      expect(call.replace, isFalse);
    });

    testWidgets('a screen reader reads the row by its words and reaches Decline and Approve', (tester) async {
      final semantics = tester.ensureSemantics();
      await _openPeople(tester, requests(), viewerId: _bina, list: GroupPeopleList.requests);
      expect(
        find.bySemanticsLabel(
          'Hema HiringManager, E2E Test Vendor Co, Asked on ${groupDay(DateTime.utc(2026, 11, 22, 6, 49))}',
        ),
        findsOneWidget,
      );
      expect(find.bySemanticsLabel("Approve Hema HiringManager's request"), findsOneWidget);
      expect(find.bySemanticsLabel("Decline Hema HiringManager's request"), findsOneWidget);
      semantics.dispose();
    });

    testWidgets("an answer on its way: the row's buttons wait", (tester) async {
      final page = await _openPeople(tester, requests(), viewerId: _bina, list: GroupPeopleList.requests);
      final gate = Completer<void>();
      page.api.gate = gate;
      await _tap(tester, _key('people-approve:$_hema'));
      expect(tester.widget<LiGroupPill>(_key('people-approve:$_hema')).enabled, isFalse);
      expect(tester.widget<LiGroupPill>(_key('people-decline:$_hema')).enabled, isFalse);
      await tester.tap(_key('people-decline:$_hema'), warnIfMissed: false);
      page.api.gate = null;
      gate.complete();
      await _settle(tester);
      expect(page.api.count('POST /groups/$_fh/requests/$_hema/approve'), 1);
      expect(page.api.count('POST /groups/$_fh/requests/$_hema/decline'), 0);
    });

    testWidgets('Decline: the row leaves with the website\'s sentence', (tester) async {
      final page = await _openPeople(tester, requests(), viewerId: _bina, list: GroupPeopleList.requests);
      await _tap(tester, _key('people-decline:$_hema'));
      await _settle(tester);
      expect(page.api.count('POST /groups/$_fh/requests/$_hema/decline'), 1);
      expect(_toast("Hema HiringManager's request was declined."), findsOneWidget);
      expect(_key('people-row:$_hema'), findsNothing);
    });

    testWidgets('a request no longer waiting (NO_REQUEST): its sentence, and the row leaves too', (tester) async {
      await _openPeople(
        tester,
        requests(
          approve: (_) =>
              ApiReply.refusal(404, 'This member has no request to join waiting.', code: 'GROUP.NO_REQUEST'),
        ),
        viewerId: _bina,
        list: GroupPeopleList.requests,
      );
      await _tap(tester, _key('people-approve:$_hema'));
      await _settle(tester);
      expect(_toast('This member has no request to join waiting.'), findsOneWidget);
      expect(_key('people-row:$_hema'), findsNothing);
    });

    testWidgets('another refusal keeps the row', (tester) async {
      await _openPeople(
        tester,
        requests(
          decline: (_) =>
              ApiReply.refusal(403, "Only this group's owners and managers can do that.", code: 'GROUP.NOT_MANAGER'),
        ),
        viewerId: _bina,
        list: GroupPeopleList.requests,
      );
      await _tap(tester, _key('people-decline:$_hema'));
      await _settle(tester);
      expect(_toast("Only this group's owners and managers can do that."), findsOneWidget);
      expect(_key('people-row:$_hema'), findsOneWidget);
    });

    testWidgets('approving from the top of a long queue: the page reads on, and nobody still waiting is skipped', (
      tester,
    ) async {
      // The review's admin-1: 25 requests, the top eleven approved one after another, then the end of the list.
      final server = PagedRows(_askers());
      await _openPeople(tester, _queue(server), viewerId: _bina, list: GroupPeopleList.requests);
      for (var i = 1; i <= 11; i++) {
        await _tap(tester, _key('people-approve:r$i'));
        await _settle(tester);
      }
      for (var i = 0; i < 3; i++) {
        await tester.drag(_key('people-list'), const Offset(0, -3000));
        await _settle(tester);
      }
      expect(_key('people-empty'), findsNothing);
      expect(find.text('No requests to review'), findsNothing);
      await tester.drag(_key('people-list'), const Offset(0, 8000));
      await tester.pump();
      final list = find.descendant(of: _key('people-list'), matching: find.byType(Scrollable)).first;
      final missing = <String>[];
      for (final id in _asked(12, 25)) {
        try {
          await tester.scrollUntilVisible(_key('people-row:$id'), 120, scrollable: list, maxScrolls: 30);
        } on StateError {
          missing.add(id);
        }
      }
      expect(missing, isEmpty, reason: 'every request still waiting is in the list');
    });

    // Round 2 of the review's admin-1: an approval started while the next page is on its way sets that read aside,
    // so on a slow network every next page may be set aside until the rows held run out with more still waiting.
    testWidgets('each approval started while the next page is on its way: once the last row held leaves, the spinner, '
        'then the requests still waiting; never "No requests to review"', (tester) async {
      final server = PagedRows(_askers());
      // Page 1 answers at once; every later read waits until the network catches up.
      final network = Completer<void>();
      var reads = 0;
      await _openPeople(
        tester,
        {
          ..._queue(server),
          'GET /groups/$_fh/members': (call) async {
            reads += 1;
            if (reads > 1 && !network.isCompleted) await network.future;
            return server.page(call);
          },
        },
        viewerId: _bina,
        list: GroupPeopleList.requests,
      );
      for (var i = 1; i <= 20; i++) {
        await _tap(tester, _key('people-approve:r$i'));
        await _settle(tester);
      }
      expect(_key('people-empty'), findsNothing);
      expect(find.text('No requests to review'), findsNothing, reason: 'five requests still wait');
      expect(_key('people-loading'), findsOneWidget, reason: 'the next page is on its way');
      network.complete();
      await _settle(tester);
      for (final id in _asked(21, 25)) {
        expect(_key('people-row:$id'), findsOneWidget);
      }
    });

    testWidgets('a next page that failed, then the last rows held answered: the sentence and "Try again", never the '
        'empty words; "Try again" reads on', (tester) async {
      final server = PagedRows(_askers());
      var down = true;
      var reads = 0;
      final page = await _openPeople(
        tester,
        {
          ..._queue(server),
          'GET /groups/$_fh/members': (call) {
            reads += 1;
            // Every read after page 1 finds no connection until the test says so.
            if (reads > 1 && down) throwOffline();
            return server.page(call);
          },
        },
        viewerId: _bina,
        list: GroupPeopleList.requests,
      );
      for (var i = 1; i <= 20; i++) {
        await _tap(tester, _key('people-approve:r$i'));
        await _settle(tester);
      }
      expect(page.api.count('GET /groups/$_fh/members'), greaterThan(1), reason: 'the next page was asked');
      expect(find.text('No requests to review'), findsNothing);
      expect(_key('people-error'), findsOneWidget);
      expect(find.text("Can't reach ICR right now. Check your connection and try again."), findsOneWidget);
      down = false;
      await _tap(tester, _key('people-retry'));
      await _settle(tester);
      expect(_key('people-error'), findsNothing);
      for (final id in _asked(21, 25)) {
        expect(_key('people-row:$id'), findsOneWidget);
      }
    });
  });

  group('invited', () {
    testWidgets(
      'empty for someone who may invite: "Build your community" and its Invite people; the toolbar\'s Invite',
      (tester) async {
        final page = await _openPeople(
          tester,
          {..._group('group-owner-private.json'), 'GET /groups/$_fh/members': (_) => _sample('members-invited.json')},
          viewerId: _bina,
          list: GroupPeopleList.invited,
        );
        expect(find.text('Invited'), findsOneWidget);
        expect(find.text('Search invited people'), findsOneWidget);
        expect(page.api.last('GET /groups/$_fh/members').query, {'status': 'INVITED', 'page': 1, 'limit': 20});
        expect(find.text('Build your community'), findsOneWidget);
        expect(find.text('Invite people to join the group'), findsOneWidget);
        await _tap(tester, find.text('Invite people'));
        await _settle(tester);
        expect(page.spy.of('invite'), [_fh]);
        // Back from the invite page, the list is read again (the new invitations).
        expect(page.api.count('GET /groups/$_fh/members'), 2);
        await _tap(tester, _key('people-invite'));
        await _settle(tester);
        expect(page.spy.of('invite'), [_fh, _fh]);
        expect(page.api.count('GET /groups/$_fh/members'), 3);
      },
    );

    testWidgets('empty for someone who may not invite (staff): no Invite anywhere', (tester) async {
      await _openPeople(
        tester,
        {..._group('group-staff-private.json'), 'GET /groups/$_fh/members': (_) => _sample('members-invited.json')},
        viewerId: _staff,
        list: GroupPeopleList.invited,
      );
      expect(find.text('No pending invitations'), findsOneWidget);
      expect(find.text('People invited to the group appear here until they answer.'), findsOneWidget);
      expect(_key('people-invite'), findsNothing);
    });

    testWidgets('a row: the date invited and Withdraw, which asks nothing', (tester) async {
      final page = await _openPeople(
        tester,
        {
          ..._group('group-owner-private.json'),
          'GET /groups/$_fh/members': (_) => groupsPageJson([
            memberJson(_pooja, 'Pooja Professional', status: 'INVITED', since: '2026-12-02T06:00:00.000Z'),
          ]),
          'DELETE /groups/$_fh/members/$_pooja': (_) => groupsWritten('remove.json'),
        },
        viewerId: _bina,
        list: GroupPeopleList.invited,
      );
      expect(find.text('Invited on ${groupDay(DateTime.utc(2026, 12, 2, 6))}'), findsOneWidget);
      await _tap(tester, _key('people-withdraw:$_pooja'));
      expect(_key('li-dialog'), findsNothing);
      await _settle(tester);
      expect(page.api.count('DELETE /groups/$_fh/members/$_pooja'), 1);
      expect(_toast('The invitation to Pooja Professional was withdrawn.'), findsOneWidget);
      expect(_key('people-row:$_pooja'), findsNothing);
      expect(find.text('Build your community'), findsOneWidget);
    });
  });

  group('blocked', () {
    testWidgets('empty: LinkedIn\'s empty state with the website\'s words', (tester) async {
      final page = await _openPeople(
        tester,
        {..._group('group-owner-private.json'), 'GET /groups/$_fh/members': (_) => _sample('members-blocked.json')},
        viewerId: _bina,
        list: GroupPeopleList.blocked,
      );
      expect(find.text('Blocked'), findsOneWidget);
      expect(page.api.last('GET /groups/$_fh/members').query, {'status': 'BLOCKED', 'page': 1, 'limit': 20});
      expect(find.text('No blocked members'), findsOneWidget);
      expect(
        find.text(
          'Once you block a member from a group, they will be removed from the group and will no longer be able to '
          'request to join.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('a row: the date blocked, the role chip, and Unblock, which asks nothing', (tester) async {
      final page = await _openPeople(
        tester,
        {
          ..._group('group-owner-private.json'),
          'GET /groups/$_fh/members': (_) => groupsPageJson([
            memberJson(
              _rahul,
              'Rahul Recruiter',
              role: 'MANAGER',
              status: 'BLOCKED',
              since: '2026-11-30T06:00:00.000Z',
              company: 'Acme FM',
            ),
          ]),
          'POST /groups/$_fh/members/$_rahul/unblock': (_) => groupsWritten('unblock.json'),
        },
        viewerId: _bina,
        list: GroupPeopleList.blocked,
      );
      expect(find.text('Blocked on ${groupDay(DateTime.utc(2026, 11, 30, 6))}'), findsOneWidget);
      expect(find.text('Acme FM'), findsOneWidget);
      expect(find.descendant(of: _key('people-row:$_rahul'), matching: find.text('Manager')), findsOneWidget);
      await _tap(tester, _key('people-unblock:$_rahul'));
      expect(_key('li-dialog'), findsNothing);
      await _settle(tester);
      expect(page.api.count('POST /groups/$_fh/members/$_rahul/unblock'), 1);
      expect(_toast('Rahul Recruiter can join again.'), findsOneWidget);
      expect(find.text('No blocked members'), findsOneWidget);
    });
  });

  group('who may see a list', () {
    testWidgets(
      'an outsider of a private group: the website\'s state, nothing read; Go to the group replaces the page',
      (tester) async {
        final page = await _openPeople(tester, {
          ..._group('group-outsider-private.json'),
          ..._members(),
        }, viewerId: _outsider);
        expect(_key('people-not-allowed'), findsOneWidget);
        expect(find.text('Only members can see who is in this group'), findsOneWidget);
        expect(find.text('Join the group to see its members.'), findsOneWidget);
        expect(page.api.count('GET /groups/$_fh/members'), 0);
        expect(_key('people-search'), findsNothing);
        await _tap(tester, find.text('Go to the group'));
        final call = page.spy.of('group').single! as _GroupCall;
        expect(call.slug, _fh);
        expect(call.replace, isTrue);
      },
    );

    testWidgets('the API refusing the list (MEMBERS_PRIVATE) is the same state', (tester) async {
      await _openPeople(tester, {
        'GET /groups/$_fh': (_) => _asFacilityHeads('group-member-public.json'),
        'GET /groups/$_fh/members': (_) => ApiReply(
          groupsStatus('members-outsider-public-403.json'),
          groupsFixture('members-outsider-public-403.json'),
        ),
        'GET /groups/$_fh/members/facets': (_) => _sample('members-facets.json'),
      });
      expect(_key('people-not-allowed'), findsOneWidget);
    });

    testWidgets("a member asking for a manager's list: not allowed, nothing read", (tester) async {
      final page = await _openPeople(tester, {
        ..._group('group-member-private-postsheld.json'),
        'GET /groups/$_fh/members': (_) => _sample('members-requests.json'),
      }, list: GroupPeopleList.requests);
      expect(_key('people-not-allowed'), findsOneWidget);
      expect(page.api.count('GET /groups/$_fh/members'), 0);
    });

    testWidgets('a group that is gone: the not-found state; See all groups replaces the page', (tester) async {
      final page = await _openPeople(tester, {
        'GET /groups/$_fh': (_) =>
            ApiReply(groupsStatus('group-not-found-404.json'), groupsFixture('group-not-found-404.json')),
      });
      expect(_key('people-not-found'), findsOneWidget);
      expect(find.text('This group is not available'), findsOneWidget);
      expect(find.text('It may have been removed, or the link may be wrong.'), findsOneWidget);
      await _tap(tester, find.text('See all groups'));
      final call = page.spy.of('groups').single! as _GroupsCall;
      expect(call.replace, isTrue);
    });

    testWidgets('the group read failing: its sentence and Try again', (tester) async {
      var fail = true;
      final page = await _openPeople(tester, {
        'GET /groups/$_fh': (_) => fail
            ? ApiReply.refusal(500, 'Something went wrong on our side.')
            : _sample('group-member-private-postsheld.json'),
        ..._members(),
      });
      expect(_key('people-error'), findsOneWidget);
      expect(find.text('Something went wrong on our side.'), findsOneWidget);
      fail = false;
      await _tap(tester, _key('people-retry'));
      await _settle(tester);
      expect(_key('people-me'), findsOneWidget);
      expect(page.api.count('GET /groups/$_fh/members'), 1);
    });

    testWidgets('a group held by the session is not read again', (tester) async {
      final api = groupsApi({..._group('group-member-private-postsheld.json'), ..._members()});
      final timeline = groupsTimelineController(api);
      final groups = groupsControllerOn(api, timeline: timeline);
      await tester.runAsync(() => groups.loadGroup(_fh));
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
      unawaited(openGroupPeople(home, _fh));
      await _settle(tester);
      expect(api.count('GET /groups/$_fh'), 1);
      expect(find.text('5 members'), findsOneWidget);
    });
  });

  group('GroupPeopleController', () {
    test('a search sends at most four words, trimmed and single-spaced', () {
      expect(GroupPeopleController.cleanSearch('  a   b c\td e  '), 'a b c d');
      expect(GroupPeopleController.cleanSearch('   '), '');
    });

    test('a filter keeps ten values at most, once each; an answer to an older read is dropped', () async {
      final slow = Completer<void>();
      final api = groupsApi({
        'GET /groups/$_fh/members': (call) async {
          if (call.query['location'] == null) await slow.future;
          return _sample(call.query['location'] == null ? 'members.json' : 'members-filter-location.json');
        },
        'GET /groups/$_fh/members/facets': (_) => _sample('members-facets.json'),
      });
      final timeline = groupsTimelineController(api);
      final groups = groupsControllerOn(api, timeline: timeline);
      final people = GroupPeopleController(groups, _fh, GroupPeopleList.members);
      addTearDown(people.dispose);
      final first = people.start();
      await settleGroupsAsync();
      final second = people.setFilter(GroupPeopleFilter.location, [for (var i = 0; i < 12; i++) 'City ${i % 11}']);
      await second;
      slow.complete();
      await first;
      expect(people.valuesOf(GroupPeopleFilter.location), [for (var i = 0; i < 10; i++) 'City $i']);
      expect(people.rows.length, 3, reason: "the filtered answer, not the older one's five");
      expect(people.filtered, isTrue);
    });

    test('a failed next page waits ten seconds before the list may ask again', () async {
      var now = DateTime.utc(2026, 12, 3, 8);
      var fail = false;
      final api = groupsApi({
        'GET /groups/$_fh/members': (call) => fail
            ? ApiReply.refusal(500, 'Down.')
            : groupsPageJson(
                [for (var i = 0; i < 20; i++) memberJson('p$i', 'P $i')],
                page: call.query['page'] as int,
                total: 60,
              ),
      });
      final timeline = groupsTimelineController(api);
      final groups = groupsControllerOn(api, timeline: timeline);
      final people = GroupPeopleController(groups, _fh, GroupPeopleList.requests, clock: () => now);
      addTearDown(people.dispose);
      await people.start();
      fail = true;
      await people.loadMore();
      expect(api.count('GET /groups/$_fh/members'), 2);
      await people.loadMore();
      expect(api.count('GET /groups/$_fh/members'), 2, reason: 'still waiting');
      now = now.add(const Duration(seconds: 11));
      fail = false;
      await people.loadMore();
      expect(api.count('GET /groups/$_fh/members'), 3);
      expect(api.last('GET /groups/$_fh/members').query['page'], 2);
    });
  });

  // The review's admin-1 (api-1, state-2): the API pages by offset over the table as it stands, so a row that left
  // the list (or moved in it) since a page was read moves every later row; the next page must still find them all.
  group('GroupPeopleController: the next page after rows left or moved', () {
    GroupPeopleController listOn(FakeApi api, GroupPeopleList list) {
      final timeline = groupsTimelineController(api, viewerId: _bina);
      final groups = groupsControllerOn(api, timeline: timeline, viewerId: _bina);
      final people = GroupPeopleController(groups, _fh, list);
      addTearDown(people.dispose);
      return people;
    }

    /// Asks for the next page until the list has none, letting a read started meanwhile land.
    Future<void> readToEnd(GroupPeopleController people) async {
      for (var i = 0; i < 20 && people.hasMore; i++) {
        await people.loadMore();
        await settleGroupsAsync();
      }
    }

    List<String> ids(GroupPeopleController people) => [for (final m in people.rows) m.id];

    test('the top eleven of 25 approved, then the next pages: the fourteen still waiting, once each', () async {
      final server = PagedRows(_askers());
      final people = listOn(groupsApi(_queue(server)), GroupPeopleList.requests);
      await people.start();
      for (final m in people.rows.take(11).toList()) {
        expect(await people.approve(m), isNull);
      }
      await readToEnd(people);
      expect(ids(people), _asked(12, 25));
      expect(people.total, 14);
      expect(people.hasMore, isFalse);
    });

    test('one approved, then the next page: the request that moved up into page 1 is read', () async {
      final server = PagedRows(_askers());
      final people = listOn(groupsApi(_queue(server)), GroupPeopleList.requests);
      await people.start();
      expect(await people.approve(people.rows.first), isNull);
      await people.loadMore();
      expect(ids(people), contains('r21'));
      await readToEnd(people);
      expect(ids(people), _asked(2, 25));
    });

    test(
      'a next page asked while an approval is on its way: read once it has landed, from where the list stands',
      () async {
        final server = PagedRows(_askers());
        final answer = Completer<void>();
        final people = listOn(groupsApi(_queue(server, answer: answer.future)), GroupPeopleList.requests);
        await people.start();
        final approving = people.approve(people.rows.first);
        await settleGroupsAsync();
        // The page asks after every redraw, and the row's buttons redraw as the approval goes out.
        await people.loadMore();
        answer.complete();
        expect(await approving, isNull);
        await readToEnd(people);
        expect(ids(people), _asked(2, 25));
      },
    );

    test('a next page on its way when an approval starts is set aside and asked again', () async {
      final server = PagedRows(_askers());
      final pageTwo = Completer<void>();
      final people = listOn(
        groupsApi({
          ..._queue(server),
          'GET /groups/$_fh/members': (call) async {
            // Page 2 is read from the list as it stands once the gate opens: after the approval.
            if (call.query['page'] == 2 && !pageTwo.isCompleted) await pageTwo.future;
            return server.page(call);
          },
        }),
        GroupPeopleList.requests,
      );
      await people.start();
      final more = people.loadMore();
      await settleGroupsAsync();
      expect(await people.approve(people.rows.first), isNull);
      pageTwo.complete();
      await more;
      await readToEnd(people);
      expect(ids(people), _asked(2, 25));
    });

    test(
      'an approval landing while page 1 of a search is read: its row does not come back, and nobody is skipped',
      () async {
        final server = PagedRows(_askers());
        final answer = Completer<void>();
        final people = listOn(
          groupsApi({
            ..._queue(server),
            'GET /groups/$_fh/members': (call) async {
              // Read as the list stands when asked; a search's page is answered only once the approval has landed.
              final page = server.page(call);
              if (call.query['search'] != null && !answer.isCompleted) await answer.future;
              return page;
            },
          }),
          GroupPeopleList.requests,
        );
        await people.start();
        final searching = people.setSearch('Requester');
        await settleGroupsAsync();
        expect(await people.approve(people.rows.first), isNull);
        answer.complete();
        await searching;
        await settleGroupsAsync();
        expect(ids(people), isNot(contains('r1')));
        await readToEnd(people);
        expect(ids(people), _asked(2, 25));
      },
    );

    test("a role change moving a member below the rows read: they are read again in the API's order, nobody "
        'skipped', () async {
      // Members are listed by role, then by when each joined; the manager m1 joined last.
      const rank = {'OWNER': 0, 'MANAGER': 1, 'MEMBER': 2};
      final joined = {'m0': 0, for (var i = 2; i < 25; i++) 'm$i': i, 'm1': 99};
      final server = PagedRows(
        [
          memberJson('m0', 'Owner Person', role: 'OWNER'),
          memberJson('m1', 'Manager Person', role: 'MANAGER'),
          for (var i = 2; i < 25; i++) memberJson('m$i', 'Member $i'),
        ],
        order: (a, b) {
          final byRole = rank[a['role']]!.compareTo(rank[b['role']]!);
          return byRole != 0 ? byRole : joined[a['id']]!.compareTo(joined[b['id']]!);
        },
      );
      final people = listOn(
        groupsApi({
          ..._group('group-owner-private.json'),
          'GET /groups/$_fh/members': server.page,
          'PATCH /groups/$_fh/members/m1/role': (call) {
            server.rows.firstWhere((row) => row['id'] == 'm1')['role'] = call.json['role'];
            return {'role': call.json['role']};
          },
        }),
        GroupPeopleList.members,
      );
      await people.start();
      expect(ids(people).take(3), ['m0', 'm1', 'm2']);
      expect(await people.setRole(people.rows[1], GroupRole.member), isNull);
      await settleGroupsAsync();
      expect(ids(people), ['m0', for (var i = 2; i <= 20; i++) 'm$i'], reason: "the first page as it now stands");
      await readToEnd(people);
      expect(ids(people), server.ids);
      expect(people.rows.last.role, GroupRole.member);
    });

    // Round 2: the rows held may run out while more wait (every next page set aside by the approval after it, or a
    // next page that failed); nothing on screen can then scroll to ask for the next one.
    test('the last row held answered while more wait: the list reads on by itself, with nothing to scroll', () async {
      final server = PagedRows(_askers());
      final people = listOn(groupsApi(_queue(server)), GroupPeopleList.requests);
      await people.start();
      for (final m in people.rows.toList()) {
        expect(await people.approve(m), isNull);
      }
      await settleGroupsAsync();
      expect(ids(people), _asked(21, 25));
      expect(people.hasMore, isFalse);
    });

    test('a next page that failed, then the last row held answered: drained with its sentence; "Try again" reads at '
        'once', () async {
      final now = DateTime.utc(2026, 12, 4, 9);
      final server = PagedRows(_askers());
      var down = false;
      final api = groupsApi({
        ..._queue(server),
        'GET /groups/$_fh/members': (call) {
          if (down) throwOffline();
          return server.page(call);
        },
      });
      final timeline = groupsTimelineController(api, viewerId: _bina);
      final groups = groupsControllerOn(api, timeline: timeline, viewerId: _bina);
      final people = GroupPeopleController(groups, _fh, GroupPeopleList.requests, clock: () => now);
      addTearDown(people.dispose);
      await people.start();
      down = true;
      await people.loadMore();
      expect(people.moreError, "Can't reach ICR right now. Check your connection and try again.");
      for (final m in people.rows.toList()) {
        expect(await people.approve(m), isNull);
      }
      await settleGroupsAsync();
      expect(people.rows, isEmpty);
      expect(people.drained, isTrue);
      expect(people.moreError, isNotNull, reason: 'the pause after the failure holds: nothing was read again');
      down = false;
      final reads = api.count('GET /groups/$_fh/members');
      await people.loadMore();
      expect(api.count('GET /groups/$_fh/members'), reads, reason: 'still within the 10 s pause');
      await people.retryMore();
      expect(ids(people), _asked(21, 25));
      expect(people.moreError, isNull);
      expect(people.drained, isFalse);
    });

    test('words searched while the list is drained, their page failing: still drained, with its sentence (no endless '
        'spinner)', () async {
      final server = PagedRows(_askers());
      var down = false;
      final api = groupsApi({
        ..._queue(server),
        'GET /groups/$_fh/members': (call) {
          if (down) throwOffline();
          return server.page(call);
        },
      });
      final people = listOn(api, GroupPeopleList.requests);
      await people.start();
      down = true;
      for (final m in people.rows.toList()) {
        expect(await people.approve(m), isNull);
      }
      await settleGroupsAsync();
      expect(people.drained, isTrue);
      await people.setSearch('Requester');
      expect(people.drained, isTrue);
      expect(people.moreError, "Can't reach ICR right now. Check your connection and try again.");
      down = false;
      await people.retryMore();
      expect(ids(people), _asked(21, 25));
    });

    test('a next page asked while the rows held are read again after a role change waits for that read: nobody '
        'skipped', () async {
      // Members are listed by role, then by when each joined; the manager m1 joined last.
      const rank = {'OWNER': 0, 'MANAGER': 1, 'MEMBER': 2};
      final joined = {'m0': 0, for (var i = 2; i < 45; i++) 'm$i': i, 'm1': 99};
      final server = PagedRows(
        [
          memberJson('m0', 'Owner Person', role: 'OWNER'),
          memberJson('m1', 'Manager Person', role: 'MANAGER'),
          for (var i = 2; i < 45; i++) memberJson('m$i', 'Member $i'),
        ],
        order: (a, b) {
          final byRole = rank[a['role']]!.compareTo(rank[b['role']]!);
          return byRole != 0 ? byRole : joined[a['id']]!.compareTo(joined[b['id']]!);
        },
      );
      final again = Completer<void>();
      var reads = 0;
      final people = listOn(
        groupsApi({
          ..._group('group-owner-private.json'),
          'GET /groups/$_fh/members': (call) async {
            reads += 1;
            // Read 3 reads page 1 again after the role change; it answers once a next page has been asked.
            if (reads == 3) await again.future;
            return server.page(call);
          },
          'PATCH /groups/$_fh/members/m1/role': (call) {
            server.rows.firstWhere((row) => row['id'] == 'm1')['role'] = call.json['role'];
            return {'role': call.json['role']};
          },
        }),
        GroupPeopleList.members,
      );
      await people.start();
      await people.loadMore();
      expect(ids(people), hasLength(40));
      expect(await people.setRole(people.rows[1], GroupRole.member), isNull);
      await settleGroupsAsync();
      // The page asks once it is drawn again, and it is drawn again as the role changes.
      await people.loadMore();
      again.complete();
      await settleGroupsAsync();
      await readToEnd(people);
      expect(ids(people), server.ids);
    });
  });

  group('the ⋮ rules (personActions)', () {
    const owner = GroupViewer(
      role: GroupRole.owner,
      status: GroupStanding.active,
      canManage: true,
      canAdminister: true,
    );
    const manager = GroupViewer(role: GroupRole.manager, status: GroupStanding.active, canManage: true);
    const member = GroupViewer(role: GroupRole.member, status: GroupStanding.active);
    const staff = GroupViewer(canManage: true, canAdminister: true);
    const someone = GroupMember(id: 'x', firstName: 'A', lastName: 'B', role: GroupRole.member);
    const aManager = GroupMember(id: 'y', firstName: 'C', lastName: 'D', role: GroupRole.manager);
    const anOwner = GroupMember(id: 'z', firstName: 'E', lastName: 'F', role: GroupRole.owner);
    const none = Relation(state: RelationState.none);
    const mine = Relation(state: RelationState.invitedByMe, invitationId: 'i');
    const connected = Relation(state: RelationState.connected, degree: 1);
    const theirs = Relation(state: RelationState.invitedMe, invitationId: 'j');

    test('the network first: Connect, Withdraw invitation, or nothing', () {
      expect(personActions(member, someone, none), [PersonAction.connect]);
      expect(personActions(member, someone, mine), [PersonAction.withdrawInvitation]);
      expect(personActions(member, someone, connected), isEmpty);
      expect(personActions(member, someone, theirs), isEmpty);
      expect(personActions(member, someone, null), isEmpty);
    });

    test('roles for owners and staff, removal by rank', () {
      expect(personActions(owner, someone, null), [
        PersonAction.makeOwner,
        PersonAction.makeManager,
        PersonAction.remove,
        PersonAction.block,
      ]);
      expect(personActions(owner, anOwner, null), [PersonAction.makeManager, PersonAction.makeMember]);
      expect(personActions(manager, someone, null), [PersonAction.remove, PersonAction.block]);
      expect(personActions(manager, aManager, null), isEmpty);
      expect(personActions(staff, anOwner, none), [
        PersonAction.connect,
        PersonAction.makeManager,
        PersonAction.makeMember,
        PersonAction.remove,
        PersonAction.block,
      ]);
    });

    test('ICR staff who also hold a role in the group outrank everyone, whatever that role (admin-3)', () {
      // `viewerOf` gives staff canAdminister whatever their role, so a member or manager who may administer is staff;
      // the API lets staff remove anyone (`decideRemoval`).
      const staffMember = GroupViewer(
        role: GroupRole.member,
        status: GroupStanding.active,
        canManage: true,
        canAdminister: true,
      );
      const staffManager = GroupViewer(
        role: GroupRole.manager,
        status: GroupStanding.active,
        canManage: true,
        canAdminister: true,
      );
      expect(personActions(staffMember, aManager, null), [
        PersonAction.makeOwner,
        PersonAction.makeMember,
        PersonAction.remove,
        PersonAction.block,
      ]);
      expect(personActions(staffMember, anOwner, null), [
        PersonAction.makeManager,
        PersonAction.makeMember,
        PersonAction.remove,
        PersonAction.block,
      ]);
      expect(personActions(staffManager, aManager, null), [
        PersonAction.makeOwner,
        PersonAction.makeMember,
        PersonAction.remove,
        PersonAction.block,
      ]);
      expect(personActions(staffMember, someone, null), [
        PersonAction.makeOwner,
        PersonAction.makeManager,
        PersonAction.remove,
        PersonAction.block,
      ]);
      // An owner who is staff cannot be told from one who is not: ranked as an owner (never a co-owner).
      expect(personActions(owner, anOwner, null), [PersonAction.makeManager, PersonAction.makeMember]);
    });
  });
}
