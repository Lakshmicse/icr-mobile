// GROUPS.md §2.1 (the directory builder, §8.2): the Groups page. Its toolbar and tabs; My groups with the invitations
// received above it (Ignore, Accept, the group opened from its logo and name), the rows, a row's ⋮ sheet (share, bell,
// leave) and the footer; Requested with Withdraw; Discover's search (300 ms after the last key, the clear X, the words
// of a link searched at once), its count, its grid and the next page; the empty, loading and failed states; ?tab= and
// q. Every test runs the real controllers over the real repositories on one fake API answering the samples of
// test/fixtures/groups/ (decision 67's hand-written ones under written/), and asserts the route, the query or the
// body each control sent and what the reader then sees.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/util/screen_trail.dart' show SitePlace;
import 'package:icr_mobile/features/groups/data/group_json.dart';
import 'package:icr_mobile/features/groups/data/group_models.dart';
import 'package:icr_mobile/features/groups/directory/directory_words.dart';
import 'package:icr_mobile/features/groups/directory/groups_screen.dart';
import 'package:icr_mobile/features/groups/groups_controller.dart';
import 'package:icr_mobile/features/timeline/look/li_group_art.dart';
import 'package:icr_mobile/features/timeline/look/li_group_kit.dart';

import 'helpers/account_harness.dart';
import 'helpers/groups_harness.dart';
import 'helpers/li_phone.dart';
import 'helpers/timeline_harness.dart' show NavSpy;

const _fh = facilityHeadsSlug;
const _pune = puneSlug;
const _json = GroupJson(apiBase: 'http://api.test/api/v1');

/// The one group of the directory sample anyone may join (PUBLIC, ANYONE, no standing).
const _ai = 'ai-development-group-61d439';

/// The moment the samples' ages are read on: a day after the newest invitation of `written/invitations-two.json`.
DateTime _clock() => DateTime.utc(2026, 12, 3, 11, 20);

Finder _key(String key) => find.byKey(ValueKey(key));

/// Lets the fake API's answers (on the real event loop) arrive and what they start run, a few hops deep (My groups'
/// next page, the quiet re-reads after a membership change), then draws until nothing moves.
Future<void> _settle(WidgetTester tester) async {
  await _hops(tester);
  await tester.pumpAndSettle();
}

/// Lets a request sent now reach the fake API and its answer arrive (each hop a frame and a moment of real time), the
/// fake clock standing still, so a timer of the page (the search's 300 ms) does not fire.
Future<void> _hops(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    // A zero-length pump fires the zero-length timers the HTTP client's steps schedule; a bare pump fires none.
    await tester.pump(Duration.zero);
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
  }
}

/// The toast on screen with [text].
Finder _toast(String text) => find.descendant(of: _key('li-toast'), matching: find.text(text));

/// The rows of a sample of `GET /groups/mine` (the cards of its `data`).
List<Map<String, dynamic>> _rows(String file) => [
  for (final row in groupsMap(file)['data'] as List) (row as Map).cast<String, dynamic>(),
];

/// What `GET /groups/mine` answers for [rows] (one page).
Map<String, Object?> _minePage(List<Map<String, dynamic>> rows) => groupsPageJson(rows, limit: 100);

/// The invitations of `written/invitations-two.json`.
List<Map<String, dynamic>> get _twoInvitations => [
  for (final row in groupsWritten('invitations-two.json') as List) (row as Map).cast<String, dynamic>(),
];

/// [slug]'s page as the reader sees it once they have no place in it (what `POST /groups/:slug/leave` answers).
Map<String, Object?> _left(Map<String, dynamic> card) => groupDetailJson(
  card['id'] as String,
  card['name'] as String,
  slug: card['slug'] as String,
  visibility: card['visibility'] as String,
  members: card['memberCount'] as int,
  joinApproval: card['joinApproval'] as String,
);

/// The Groups page open over the session's scopes, the spies of both navs, and the fake API it reads.
class _Page {
  _Page(this.api, this.groups);

  final FakeApi api;
  final GroupsController groups;
  final nav = GroupsNavSpy();
  final links = NavSpy();
}

Future<_Page> _open(
  WidgetTester tester,
  Map<String, ApiHandler> routes, {
  GroupsTab tab = GroupsTab.mine,
  String? search,
  bool showInvitations = false,
  Future<void> Function(GroupsController groups)? prepare,
}) async {
  useLinkedInPhone(tester);
  final api = groupsApi(routes);
  final timeline = groupsTimelineController(api);
  final page = _Page(api, groupsControllerOn(api, timeline: timeline, clock: _clock));
  // What the session did before the page opened (a page read, a request sent).
  if (prepare != null) await tester.runAsync(() => prepare(page.groups));
  await tester.pumpWidget(
    groupsApp(
      timeline,
      page.groups,
      GroupsScreen(tab: tab, search: search, showInvitations: showInvitations, clock: _clock),
      nav: page.nav.nav,
      timelineNav: page.links.nav,
    ),
  );
  await _settle(tester);
  return page;
}

/// The directory sample (`GET /groups`) with Pune's card carrying [status] and [role] (none by default).
Map<String, Object?> _directoryWithPune({String? status, String? role}) {
  final directory = groupsMap('groups-directory-member.json');
  return {
    ...directory,
    'data': [
      for (final g in directory['data'] as List)
        (g as Map)['slug'] == _pune ? {...g, 'viewerStatus': status, 'viewerRole': role} : g,
    ],
  };
}

/// A directory of [count] invented groups (`GET /groups`), page [page] of [total].
Map<String, Object?> _directory(int count, {int from = 0, int page = 1, int? total, bool? hasNext}) => groupsPageJson(
  [
    for (var i = from; i < from + count; i++)
      groupCardJson('g$i', 'Group number $i', slug: 'group-$i', members: 100 - i),
  ],
  page: page,
  limit: 12,
  total: total ?? count,
  hasNext: hasNext,
);

void main() {
  group('My groups', () {
    testWidgets('opening reads My groups and the invitations once each; Discover waits until it shows', (tester) async {
      final page = await _open(tester, {'GET /groups/mine': (_) => groupsFixture('groups-mine-owner-manager.json')});
      expect(page.api.count('GET /groups/mine'), 1);
      expect(page.api.last('GET /groups/mine').query, {'page': 1, 'limit': 100});
      expect(page.api.count('GET /groups/invitations'), 1);
      expect(page.api.count('GET /groups'), 0, reason: 'Discover reads the directory when it first shows');
      expect(_key('groups-page'), findsOneWidget);
      expect(_key('groups-mine-list'), findsOneWidget);
      expect(_key('groups-invitations'), findsNothing, reason: 'drawn only while there is one');
    });

    testWidgets("the rows, in the API's order: logo, name, the role chip of those who run it, the member count", (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await _open(tester, {'GET /groups/mine': (_) => groupsFixture('groups-mine-owner-manager.json')});
      final fh = tester.getTopLeft(_key('groups-row:$_fh'));
      final pune = tester.getTopLeft(_key('groups-row:$_pune'));
      expect(pune.dy - fh.dy, closeTo(76.2, 0.05), reason: 'rows 76.2 dp tall, the API order kept');
      for (final (slug, name, members, chip) in [
        (_fh, 'Facility Heads Bengaluru', '5 members', 'Manager'),
        (_pune, 'Pune Site Heads (preview)', '3 members', 'Owner'),
      ]) {
        final row = _key('groups-row:$slug');
        expect(find.descendant(of: row, matching: find.text(name)), findsOneWidget);
        expect(find.descendant(of: row, matching: find.text(members)), findsOneWidget);
        expect(find.descendant(of: row, matching: find.text(chip)), findsOneWidget);
        expect(find.bySemanticsLabel('$name, $members'), findsOneWidget);
        expect(find.bySemanticsLabel('$name group more action'), findsOneWidget);
      }
      semantics.dispose();
    });

    testWidgets('a plain member has no chip; a single row has no divider; the footer sits under the last row', (
      tester,
    ) async {
      final only = _rows('groups-mine.json').where((g) => g['slug'] == _fh).toList();
      await _open(tester, {'GET /groups/mine': (_) => _minePage(only)});
      final row = _key('groups-row:$_fh');
      expect(find.descendant(of: row, matching: find.byType(RoleChip)), findsNothing);
      expect(find.text('Facility Heads Bengaluru'), findsOneWidget);
      final footer = _key('groups-footer-search');
      expect(footer, findsOneWidget);
      expect(tester.getTopLeft(footer).dy, closeTo(tester.getBottomLeft(row).dy, 0.05));
      expect(find.text('Search other trusted communities that share and support your goals.'), findsOneWidget);
    });

    testWidgets('My groups is read page after page while the API says more follow', (tester) async {
      final rows = _rows('groups-mine-owner-manager.json');
      final page = await _open(tester, {
        'GET /groups/mine': (call) => call.query['page'] == 1
            ? groupsPageJson([rows.first], limit: 100, total: 2, hasNext: true)
            : groupsPageJson([rows.last], page: 2, limit: 100, total: 2, hasNext: false),
      });
      expect([for (final c in page.api.where('GET /groups/mine')) c.query['page']], [1, 2]);
      expect(_key('groups-row:$_fh'), findsOneWidget);
      expect(_key('groups-row:$_pune'), findsOneWidget);
    });

    testWidgets("a row opens its group's page, seeded with the row's card", (tester) async {
      final page = await _open(tester, {'GET /groups/mine': (_) => groupsFixture('groups-mine-owner-manager.json')});
      await tester.tap(_key('groups-row:$_pune'));
      await tester.pump();
      final opened = page.nav.of('group').single! as dynamic;
      expect(opened.slug, _pune);
      expect((opened.seed as GroupSummary).name, 'Pune Site Heads (preview)');
      expect((opened.seed as GroupSummary).viewerRole, GroupRole.owner);
      expect(opened.replace, isFalse);
    });

    testWidgets("a row's ⋮ opens its sheet: Share this group, Manage group notifications, Leave this group", (
      tester,
    ) async {
      await _open(tester, {'GET /groups/mine': (_) => groupsFixture('groups-mine-owner-manager.json')});
      await tester.tap(_key('groups-row-more:$_fh'));
      await tester.pumpAndSettle();
      expect(_key('group-sheet'), findsOneWidget);
      for (final (id, words) in [
        ('share', 'Share this group'),
        ('notifications', 'Manage group notifications'),
        ('leave', 'Leave this group'),
      ]) {
        expect(find.descendant(of: _key('group-sheet-row:$id'), matching: find.text(words)), findsOneWidget);
      }
      expect(find.text('Report this group'), findsNothing, reason: 'no route reports a group (decision 10)');
      expect(find.text('Update your settings'), findsNothing);
    });

    testWidgets('Share this group closes the sheet and opens the share sheet', (tester) async {
      await _open(tester, {'GET /groups/mine': (_) => groupsFixture('groups-mine-owner-manager.json')});
      await tester.tap(_key('groups-row-more:$_fh'));
      await tester.pumpAndSettle();
      await tester.tap(_key('group-sheet-row:share'));
      await tester.pumpAndSettle();
      expect(_key('group-sheet-row:leave'), findsNothing);
      expect(_key('group-share-sheet'), findsOneWidget);
      expect(_key('group-share:copy'), findsOneWidget);
    });

    testWidgets('Manage group notifications opens the bell sheet, which reads the group first', (tester) async {
      final page = await _open(tester, {
        'GET /groups/mine': (_) => groupsFixture('groups-mine-owner-manager.json'),
        'GET /groups/$_fh': (_) => groupsFixture('group-manager-private.json'),
      });
      expect(page.api.count('GET /groups/$_fh'), 0);
      await tester.tap(_key('groups-row-more:$_fh'));
      await tester.pumpAndSettle();
      await tester.tap(_key('group-sheet-row:notifications'));
      await _settle(tester);
      expect(page.api.count('GET /groups/$_fh'), 1);
      expect(_key('group-bell-sheet'), findsOneWidget);
      expect(find.text('Manage notifications about Facility Heads Bengaluru'), findsOneWidget);
      expect(_key('group-bell:all'), findsOneWidget);
      expect(_key('group-bell:off'), findsOneWidget);
    });

    testWidgets('Leave this group asks first; Cancel sends nothing', (tester) async {
      final page = await _open(tester, {'GET /groups/mine': (_) => groupsFixture('groups-mine.json')});
      await tester.tap(_key('groups-row-more:$_fh'));
      await tester.pumpAndSettle();
      await tester.tap(_key('group-sheet-row:leave'));
      await tester.pumpAndSettle();
      expect(find.text('Leave Facility Heads Bengaluru?'), findsOneWidget);
      expect(
        find.text('You will no longer receive updates from this group. Would you still like to leave this group?'),
        findsOneWidget,
      );
      await tester.tap(_key('li-dialog-cancel'));
      await _settle(tester);
      expect(page.api.count('POST /groups/$_fh/leave'), 0);
      expect(_key('groups-row:$_fh'), findsOneWidget);
    });

    testWidgets('Leave sends POST …/leave; the row leaves at once, "You have left the group.", the empty state', (
      tester,
    ) async {
      var rows = _rows('groups-mine.json');
      final fh = rows.firstWhere((g) => g['slug'] == _fh);
      final page = await _open(tester, {
        'GET /groups/mine': (_) => _minePage(rows),
        'POST /groups/$_fh/leave': (_) {
          rows = [...rows.where((g) => g['slug'] != _fh)];
          return _left(fh);
        },
      });
      await tester.tap(_key('groups-row-more:$_fh'));
      await tester.pumpAndSettle();
      await tester.tap(_key('group-sheet-row:leave'));
      await tester.pumpAndSettle();
      await tester.tap(_key('li-dialog-confirm'));
      await _settle(tester);
      expect(page.api.count('POST /groups/$_fh/leave'), 1);
      expect(_key('groups-row:$_fh'), findsNothing);
      expect(_toast('You have left the group.'), findsOneWidget);
      // It was the only group the reader was in: LinkedIn's empty state (LI-MEM §11.4).
      expect(_key('groups-empty'), findsOneWidget);
      expect(find.text('Discover groups'), findsOneWidget);
      expect(_key('groups-footer-search'), findsNothing);
    });

    testWidgets("a refusal to leave says the API's sentence and keeps the row", (tester) async {
      final page = await _open(tester, {
        'GET /groups/mine': (_) => groupsFixture('groups-mine-owner-manager.json'),
        'POST /groups/$_fh/leave': (_) =>
            ApiReply(groupsStatus('written/last-owner-409.json'), groupsWritten('last-owner-409.json')),
      });
      await tester.tap(_key('groups-row-more:$_fh'));
      await tester.pumpAndSettle();
      await tester.tap(_key('group-sheet-row:leave'));
      await tester.pumpAndSettle();
      await tester.tap(_key('li-dialog-confirm'));
      await _settle(tester);
      expect(page.api.count('POST /groups/$_fh/leave'), 1);
      expect(
        _toast('This group would be left with no owner. Make another member an owner first, or delete the group.'),
        findsOneWidget,
      );
      expect(_key('groups-row:$_fh'), findsOneWidget);
    });

    testWidgets("with no group: LinkedIn's empty state; its Discover pill opens Discover", (tester) async {
      final page = await _open(tester, {'GET /groups/mine': (_) => groupsFixture('groups-mine-empty.json')});
      expect(_key('groups-empty'), findsOneWidget);
      expect(find.text('Discover groups'), findsOneWidget);
      expect(find.text('Discover trusted groups that share and support your goals.'), findsOneWidget);
      expect(_key('groups-footer-search'), findsNothing);
      await tester.tap(_key('groups-empty-discover'));
      await _settle(tester);
      expect(_key('groups-search'), findsOneWidget);
      expect(page.api.count('GET /groups'), 1);
    });

    testWidgets('the footer opens Discover with its field focused', (tester) async {
      final page = await _open(tester, {
        'GET /groups/mine': (_) => groupsFixture('groups-mine-owner-manager.json'),
        'GET /groups': (_) => groupsFixture('groups-directory-member.json'),
      });
      await tester.tap(_key('groups-footer-search'));
      await _settle(tester);
      final field = tester.widget<TextField>(_key('groups-search'));
      expect(field.focusNode!.hasFocus, isTrue);
      expect(page.api.count('GET /groups'), 1);
      expect(_key('groups-card:$_ai'), findsOneWidget);
    });

    testWidgets('the first read: the spinner; a failed one: the API\'s sentence and Try again, which reads again', (
      tester,
    ) async {
      var reads = 0;
      useLinkedInPhone(tester);
      final api = groupsApi({
        'GET /groups/mine': (_) => reads++ == 0
            ? ApiReply.refusal(500, 'My groups could not be read.')
            : groupsFixture('groups-mine-owner-manager.json'),
      });
      final timeline = groupsTimelineController(api);
      final groups = groupsControllerOn(api, timeline: timeline, clock: _clock);
      api.gate = Completer<void>();
      await tester.pumpWidget(groupsApp(timeline, groups, const GroupsScreen(clock: _clock)));
      await tester.pump();
      expect(_key('groups-loading'), findsOneWidget);
      api.gate!.complete();
      api.gate = null;
      await _settle(tester);
      expect(_key('groups-loading'), findsNothing);
      expect(tester.widget<Text>(_key('groups-error')).data, 'My groups could not be read.');
      await tester.tap(_key('groups-retry'));
      await _settle(tester);
      expect(api.count('GET /groups/mine'), 2);
      expect(_key('groups-error'), findsNothing);
      expect(_key('groups-row:$_fh'), findsOneWidget);
    });
  });

  group('Invitations', () {
    testWidgets('at the top of My groups while there is one: the count, each sentence, its age, the approval line', (
      tester,
    ) async {
      await _open(tester, {
        'GET /groups/mine': (_) => groupsFixture('groups-mine-empty.json'),
        'GET /groups/invitations': (_) => groupsWritten('invitations-two.json'),
      });
      expect(_key('groups-invitations'), findsOneWidget);
      expect(find.text('Invitations (2)'), findsOneWidget);
      final first = _key('groups-invitation:$_fh');
      final second = _key('groups-invitation:$_pune');
      expect(tester.getTopLeft(first).dy, lessThan(tester.getTopLeft(second).dy), reason: "the API's order");
      expect(
        find.descendant(
          of: first,
          matching: find.text('Bina BranchAdmin invited you to join Facility Heads Bengaluru'),
        ),
        findsOneWidget,
      );
      expect(find.descendant(of: first, matching: find.text('5 members · 1d ago')), findsOneWidget);
      expect(
        find.descendant(of: second, matching: find.text('Bhavna Buyer invited you to join Pune Site Heads (preview)')),
        findsOneWidget,
      );
      expect(find.descendant(of: second, matching: find.text('3 members · 3d ago')), findsOneWidget);
      // Only the second needs a manager's approval.
      expect(find.text(GroupsPageWords.needsApproval), findsOneWidget);
      expect(find.descendant(of: second, matching: find.text(GroupsPageWords.needsApproval)), findsOneWidget);
      // No group of the reader's own: the empty state under the invitations.
      expect(_key('groups-empty'), findsOneWidget);
    });

    testWidgets('an invitation whose inviter is gone reads "You were invited to join …"', (tester) async {
      final plain = {..._twoInvitations.first, 'invitedBy': null};
      await _open(tester, {
        'GET /groups/mine': (_) => groupsFixture('groups-mine-empty.json'),
        'GET /groups/invitations': (_) => [plain],
      });
      expect(find.text('Invitations (1)'), findsOneWidget);
      expect(find.text('You were invited to join Facility Heads Bengaluru'), findsOneWidget);
    });

    testWidgets('Ignore asks nothing: POST …/leave, "Invitation ignored.", the invitation leaves', (tester) async {
      var invitations = _twoInvitations;
      final page = await _open(tester, {
        'GET /groups/mine': (_) => groupsFixture('groups-mine-empty.json'),
        'GET /groups/invitations': (_) => invitations,
        'POST /groups/$_fh/leave': (_) {
          invitations = [...invitations.where((i) => (i['group'] as Map)['slug'] != _fh)];
          return _left((_twoInvitations.first['group'] as Map).cast<String, dynamic>());
        },
      });
      await tester.tap(_key('groups-ignore:$_fh'));
      await _settle(tester);
      expect(_key('li-dialog'), findsNothing);
      expect(page.api.count('POST /groups/$_fh/leave'), 1);
      expect(_toast('Invitation ignored.'), findsOneWidget);
      expect(_key('groups-invitation:$_fh'), findsNothing);
      expect(find.text('Invitations (1)'), findsOneWidget);
    });

    testWidgets('Accept: POST …/join {}, "Group successfully joined.", the invitation leaves, the group arrives', (
      tester,
    ) async {
      var invitations = _twoInvitations;
      var rows = <Map<String, dynamic>>[];
      final joined = (groupsWritten('join-joined.json')! as Map)['group'] as Map;
      final page = await _open(tester, {
        'GET /groups/mine': (_) => _minePage(rows),
        'GET /groups/invitations': (_) => invitations,
        'POST /groups/$_fh/join': (_) {
          invitations = [...invitations.where((i) => (i['group'] as Map)['slug'] != _fh)];
          rows = [
            {...joined.cast<String, dynamic>()},
          ];
          return groupsWritten('join-joined.json');
        },
      });
      await tester.tap(_key('groups-accept:$_fh'));
      await _settle(tester);
      expect(page.api.count('POST /groups/$_fh/join'), 1);
      expect(page.api.last('POST /groups/$_fh/join').json, isEmpty, reason: 'accepting never asks for a note');
      expect(_toast('Group successfully joined.'), findsOneWidget);
      expect(_key('groups-invitation:$_fh'), findsNothing);
      expect(_key('groups-row:$_fh'), findsOneWidget, reason: 'My groups is read again quietly');
      expect(find.descendant(of: _key('groups-row:$_fh'), matching: find.text('6 members')), findsOneWidget);
    });

    testWidgets('accepting one that only asks says the request was sent to the managers', (tester) async {
      var invitations = _twoInvitations;
      final page = await _open(tester, {
        'GET /groups/mine': (_) => groupsFixture('groups-mine-empty.json'),
        'GET /groups/invitations': (_) => invitations,
        'POST /groups/$_pune/join': (_) {
          invitations = [...invitations.where((i) => (i['group'] as Map)['slug'] != _pune)];
          return groupsWritten('join-requested.json');
        },
      });
      await tester.tap(_key('groups-accept:$_pune'));
      await _settle(tester);
      expect(page.api.last('POST /groups/$_pune/join').json, isEmpty);
      expect(_toast('Your request to join Pune Site Heads (preview) has been sent to its managers.'), findsOneWidget);
      expect(_key('groups-invitation:$_pune'), findsNothing);
    });

    testWidgets('both buttons wait while either call runs', (tester) async {
      final page = await _open(tester, {
        'GET /groups/mine': (_) => groupsFixture('groups-mine-empty.json'),
        'GET /groups/invitations': (_) => groupsWritten('invitations-two.json'),
        'POST /groups/$_fh/join': (_) => groupsWritten('join-joined.json'),
      });
      LiGroupPill pill(String key) => tester.widget<LiGroupPill>(_key(key));
      expect(pill('groups-ignore:$_fh').enabled, isTrue);
      page.api.gate = Completer<void>();
      await tester.tap(_key('groups-accept:$_fh'));
      await tester.pump();
      expect(pill('groups-ignore:$_fh').enabled, isFalse);
      expect(pill('groups-accept:$_fh').enabled, isFalse);
      expect(pill('groups-accept:$_pune').enabled, isTrue, reason: 'only that group waits');
      await tester.tap(_key('groups-ignore:$_fh'), warnIfMissed: false);
      await tester.pump();
      expect(page.api.count('POST /groups/$_fh/leave'), 0);
      page.api.gate!.complete();
      page.api.gate = null;
      await _settle(tester);
      expect(page.api.count('POST /groups/$_fh/join'), 1);
    });

    testWidgets("the logo and the group's name open the group, seeded with the invitation's card", (tester) async {
      final page = await _open(tester, {
        'GET /groups/mine': (_) => groupsFixture('groups-mine-empty.json'),
        'GET /groups/invitations': (_) => groupsWritten('invitations-two.json'),
      });
      final row = _key('groups-invitation:$_fh');
      await tester.tap(find.descendant(of: row, matching: find.byType(GroupLogoArt)));
      await tester.pump();
      await tester.tapOnText(find.textRange.ofSubstring('Facility Heads Bengaluru'));
      await tester.pump();
      final opened = page.nav.of('group');
      expect(opened, hasLength(2));
      for (final call in opened) {
        expect((call! as dynamic).slug, _fh);
        expect(((call as dynamic).seed as GroupSummary).viewerStatus, GroupStanding.invited);
      }
    });
  });

  group('Requested', () {
    testWidgets('the groups the reader asked to join, each with Withdraw and no chip', (tester) async {
      await _open(tester, {'GET /groups/mine': (_) => groupsFixture('groups-mine.json')}, tab: GroupsTab.requested);
      expect(_key('groups-requested-list'), findsOneWidget);
      final row = _key('groups-requested-row:$_pune');
      expect(find.descendant(of: row, matching: find.text('Pune Site Heads (preview)')), findsOneWidget);
      expect(find.descendant(of: row, matching: find.text('3 members')), findsOneWidget);
      expect(find.descendant(of: row, matching: find.byType(RoleChip)), findsNothing);
      expect(_key('groups-withdraw:$_pune'), findsOneWidget);
      expect(_key('groups-requested-row:$_fh'), findsNothing, reason: 'an ACTIVE group is not a request');
      // The pill sits 16 dp from the right edge, centred on the row.
      final pill = tester.getRect(find.descendant(of: _key('groups-withdraw:$_pune'), matching: find.byType(InkWell)));
      final rowRect = tester.getRect(row);
      expect(rowRect.right - pill.right, closeTo(16, 0.5));
      expect(pill.center.dy, closeTo(rowRect.center.dy, 0.5));
    });

    testWidgets('Withdraw asks first, sends POST …/leave, says "Request withdrawn." and the row leaves', (
      tester,
    ) async {
      var rows = _rows('groups-mine.json');
      final page = await _open(tester, {
        'GET /groups/mine': (_) => _minePage(rows),
        'POST /groups/$_pune/leave': (_) {
          rows = [...rows.where((g) => g['slug'] != _pune)];
          return groupsWritten('leave.json');
        },
      }, tab: GroupsTab.requested);
      await tester.tap(_key('groups-withdraw:$_pune'));
      await tester.pumpAndSettle();
      expect(find.text('Withdraw your request?'), findsOneWidget);
      expect(
        find.text('Your request to join Pune Site Heads (preview) will be taken back. You can ask again later.'),
        findsOneWidget,
      );
      await tester.tap(_key('li-dialog-confirm'));
      await _settle(tester);
      expect(page.api.count('POST /groups/$_pune/leave'), 1);
      expect(_toast('Request withdrawn.'), findsOneWidget);
      expect(_key('groups-requested-row:$_pune'), findsNothing);
      expect(find.text('You have no pending requests'), findsOneWidget);
    });

    testWidgets("with none waiting: LinkedIn's layout in the website's words, Discover opens Discover", (tester) async {
      final page = await _open(tester, {
        'GET /groups/mine': (_) => groupsFixture('groups-mine-owner-manager.json'),
      }, tab: GroupsTab.requested);
      expect(_key('groups-empty'), findsOneWidget);
      expect(find.text('You have no pending requests'), findsOneWidget);
      expect(
        find.text(
          'When you request to join a group, your request will appear here until it is reviewed by the group admins.',
        ),
        findsOneWidget,
      );
      await tester.tap(_key('groups-empty-discover'));
      await _settle(tester);
      expect(_key('groups-search'), findsOneWidget);
      expect(page.api.count('GET /groups'), 1);
    });
  });

  group('Discover', () {
    testWidgets("page 1 of the directory: the count, a card per group in the API's order, each pill its standing", (
      tester,
    ) async {
      final page = await _open(tester, {
        'GET /groups': (_) => groupsFixture('groups-directory-member.json'),
      }, tab: GroupsTab.discover);
      expect(page.api.count('GET /groups'), 1);
      expect(page.api.last('GET /groups').query, {'page': 1, 'limit': 12});
      expect(tester.widget<Text>(_key('groups-found')).data, '3 groups found');
      expect(_key('groups-grid'), findsOneWidget);
      final fh = tester.getRect(_key('groups-card:$_fh'));
      final pune = tester.getRect(_key('groups-card:$_pune'));
      final ai = tester.getRect(_key('groups-card:$_ai'));
      // Two columns 12.2 dp from the sides and 8 dp apart, rows 222.5 dp tall and 8 dp apart (LI-OUT §3.4).
      expect(fh.left, closeTo(12.19, 0.01));
      expect(fh.width, closeTo(189.71, 0.01));
      expect(pune.left, closeTo(209.9, 0.01));
      expect(pune.width, closeTo(189.33, 0.01));
      expect(fh.height, closeTo(222.48, 0.01));
      expect(pune.top, fh.top);
      expect(ai.left, fh.left);
      expect(ai.top - fh.bottom, closeTo(8, 0.01));
      String words(String slug) => tester.widget<LiGroupPill>(_key('group-pill:$slug')).label;
      expect(words(_fh), 'Joined');
      expect(words(_pune), 'Requested');
      expect(words(_ai), 'Join');
    });

    testWidgets("a card opens its group, seeded; its Join pill joins at once and reads Joined", (tester) async {
      final ai = (groupsFixture('groups-directory-member.json')! as Map)['data'] as List;
      final card = (ai.firstWhere((g) => (g as Map)['slug'] == _ai) as Map).cast<String, dynamic>();
      final page = await _open(tester, {
        'GET /groups': (_) => groupsFixture('groups-directory-member.json'),
        'POST /groups/$_ai/join': (_) => {
          'outcome': 'JOINED',
          'group': groupDetailJson(
            card['id'] as String,
            card['name'] as String,
            slug: _ai,
            members: 2,
            role: 'MEMBER',
            status: 'ACTIVE',
            viewer: groupMemberViewerJson(),
          ),
        },
      }, tab: GroupsTab.discover);
      await tester.tap(find.descendant(of: _key('groups-card:$_ai'), matching: find.text('AI Development Group')));
      await tester.pump();
      final opened = page.nav.of('group').single! as dynamic;
      expect(opened.slug, _ai);
      expect((opened.seed as GroupSummary).name, 'AI Development Group');

      await tester.tap(_key('group-pill:$_ai'));
      await _settle(tester);
      expect(page.api.last('POST /groups/$_ai/join').json, isEmpty);
      expect(tester.widget<LiGroupPill>(_key('group-pill:$_ai')).label, 'Joined');
      expect(_toast('Group successfully joined.'), findsOneWidget);
    });

    testWidgets("a request the managers have approved since: the card's word wins over the page held, Joined leaves", (
      tester,
    ) async {
      // The reader asked to join Pune earlier this session (the page held says REQUESTED); a manager approved it on
      // the website. Discover's card says ACTIVE: the page is read again and the pill reads "Joined", whose tap is the
      // leave dialog, never "Withdraw your request?" (which would leave all the same).
      final page = await _open(
        tester,
        {
          'POST /groups/$_pune/join': (_) => groupsWritten('join-requested.json'),
          'GET /groups': (_) => _directoryWithPune(status: 'ACTIVE', role: 'MEMBER'),
          'GET /groups/$_pune': (_) => groupsFixture('group-member-public.json'),
        },
        tab: GroupsTab.discover,
        prepare: (groups) => groups.join(_json.summary(groupsMap('group-outsider-public.json'))),
      );
      expect(page.api.count('GET /groups/$_pune'), 1);
      expect(page.groups.viewOf(_pune).group?.viewerStatus, GroupStanding.active);
      expect(tester.widget<LiGroupPill>(_key('group-pill:$_pune')).label, 'Joined');
      await tester.tap(_key('group-pill:$_pune'));
      await tester.pumpAndSettle();
      expect(find.text('Withdraw your request?'), findsNothing);
      expect(find.text('Leave Pune Site Heads (preview)?'), findsOneWidget);
    });

    testWidgets('a request the managers have turned down since: the pill reads Join and asks to join again', (
      tester,
    ) async {
      final page = await _open(
        tester,
        {
          'POST /groups/$_pune/join': (_) => groupsWritten('join-requested.json'),
          'GET /groups': (_) => _directoryWithPune(),
          'GET /groups/$_pune': (_) => groupsFixture('group-outsider-public.json'),
        },
        tab: GroupsTab.discover,
        prepare: (groups) => groups.join(_json.summary(groupsMap('group-outsider-public.json'))),
      );
      expect(page.api.count('GET /groups/$_pune'), 1);
      expect(tester.widget<LiGroupPill>(_key('group-pill:$_pune')).label, 'Join');
      await tester.tap(_key('group-pill:$_pune'));
      await tester.pumpAndSettle();
      expect(find.text('Ask to join Pune Site Heads (preview)'), findsOneWidget);
      await tester.tap(_key('group-join-cancel'));
      await _settle(tester);
      expect(page.api.count('POST /groups/$_pune/leave'), 0);
    });

    testWidgets("a read of the page that failed: the Groups page opened again asks again, and Joined leaves", (
      tester,
    ) async {
      // As above, but the read of the page that Discover's card set off fails (a 500, a timeout). The next time the
      // Groups page opens, the card asks again: the pill reads "Joined", whose tap is the leave question, never
      // "Withdraw your request?" (which would leave all the same).
      var fail = true;
      final page = await _open(
        tester,
        {
          'POST /groups/$_pune/join': (_) => groupsWritten('join-requested.json'),
          'GET /groups': (_) => _directoryWithPune(status: 'ACTIVE', role: 'MEMBER'),
          'GET /groups/$_pune': (_) =>
              fail ? ApiReply.refusal(500, 'Busy.') : groupsFixture('group-member-public.json'),
        },
        tab: GroupsTab.discover,
        prepare: (groups) => groups.join(_json.summary(groupsMap('group-outsider-public.json'))),
      );
      expect(page.api.count('GET /groups/$_pune'), 1);
      expect(page.groups.viewOf(_pune).group?.viewerStatus, GroupStanding.requested);
      // Later, the network back, the reader opens the Groups page again.
      fail = false;
      await tester.pumpWidget(
        groupsApp(
          page.groups.timeline,
          page.groups,
          GroupsScreen(key: const ValueKey('again'), tab: GroupsTab.discover, clock: _clock),
          nav: page.nav.nav,
          timelineNav: page.links.nav,
        ),
      );
      await _settle(tester);
      expect(page.api.count('GET /groups/$_pune'), 2, reason: 'asked again');
      expect(tester.widget<LiGroupPill>(_key('group-pill:$_pune')).label, 'Joined');
      await tester.tap(_key('group-pill:$_pune'));
      await tester.pumpAndSettle();
      expect(find.text('Withdraw your request?'), findsNothing);
      expect(find.text('Leave Pune Site Heads (preview)?'), findsOneWidget);
      await tester.tap(_key('li-dialog-cancel'));
      await _settle(tester);
      expect(page.api.count('POST /groups/$_pune/leave'), 0);
    });

    testWidgets('typing searches 300 ms after the last key; the X clears the words and searches at once', (
      tester,
    ) async {
      final page = await _open(tester, {
        'GET /groups': (call) => call.query['search'] == 'chiller'
            ? groupsFixture('groups-directory-search.json')
            : groupsFixture('groups-directory-member.json'),
      }, tab: GroupsTab.discover);
      expect(page.api.count('GET /groups'), 1);
      await tester.enterText(_key('groups-search'), 'chil');
      await tester.pump(const Duration(milliseconds: 200));
      await tester.enterText(_key('groups-search'), 'chiller ');
      await tester.pump(const Duration(milliseconds: 299));
      await _hops(tester);
      expect(page.api.count('GET /groups'), 1, reason: 'still typing');
      await tester.pump(const Duration(milliseconds: 2));
      await _settle(tester);
      expect(page.api.count('GET /groups'), 2);
      expect(page.api.last('GET /groups').query, {'page': 1, 'limit': 12, 'search': 'chiller'});
      expect(tester.widget<Text>(_key('groups-found')).data, '2 groups found');
      expect(_key('groups-card:$_ai'), findsNothing);

      await tester.tap(_key('groups-search-clear'));
      await _hops(tester);
      expect(page.api.count('GET /groups'), 3, reason: 'cleared: at once, not 300 ms later');
      expect(page.api.last('GET /groups').query, {'page': 1, 'limit': 12});
      await _settle(tester);
      expect(tester.widget<Text>(_key('groups-found')).data, '3 groups found');
      expect(tester.widget<TextField>(_key('groups-search')).controller!.text, isEmpty);
    });

    testWidgets('the same words again ask nothing; the keyboard\'s search key asks at once', (tester) async {
      final page = await _open(tester, {
        'GET /groups': (_) => groupsFixture('groups-directory-search.json'),
      }, tab: GroupsTab.discover);
      await tester.enterText(_key('groups-search'), 'chiller');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await _hops(tester);
      expect(page.api.count('GET /groups'), 2);
      expect(page.api.last('GET /groups').query['search'], 'chiller');
      await tester.pump(const Duration(milliseconds: 400));
      await _settle(tester);
      expect(page.api.count('GET /groups'), 2, reason: 'the wait after the key finds the same words');
    });

    testWidgets('nothing found: No group matches "…"; an empty directory: There are no groups yet', (tester) async {
      await _open(tester, {'GET /groups': (call) => groupsPageJson(const [], limit: 12)}, tab: GroupsTab.discover);
      expect(tester.widget<Text>(_key('groups-found')).data, 'No groups found');
      expect(tester.widget<Text>(_key('groups-discover-empty')).data, 'There are no groups yet. Start the first one.');
      await tester.enterText(_key('groups-search'), ' hvac  ');
      await tester.pump(const Duration(milliseconds: 300));
      await _settle(tester);
      expect(tester.widget<Text>(_key('groups-discover-empty')).data, 'No group matches "hvac".');
    });

    testWidgets("a failed read: the API's sentence and Try again, which reads the same words again", (tester) async {
      var reads = 0;
      final page = await _open(tester, {
        'GET /groups': (_) => reads++ == 0
            ? ApiReply.refusal(500, 'The directory could not be read.')
            : groupsFixture('groups-directory-member.json'),
      }, tab: GroupsTab.discover);
      expect(tester.widget<Text>(_key('groups-error')).data, 'The directory could not be read.');
      expect(_key('groups-found'), findsNothing);
      await tester.tap(_key('groups-retry'));
      await _settle(tester);
      expect(page.api.count('GET /groups'), 2);
      expect(tester.widget<Text>(_key('groups-found')).data, '3 groups found');
    });

    testWidgets('the next page is asked when the grid nears its end, and added to it', (tester) async {
      final page = await _open(tester, {
        'GET /groups': (call) => call.query['page'] == 1
            ? _directory(12, total: 14, hasNext: true)
            : _directory(2, from: 12, page: 2, total: 14, hasNext: false),
      }, tab: GroupsTab.discover);
      expect(page.api.count('GET /groups'), 1, reason: 'the first page reaches further than 600 dp');
      expect(tester.widget<Text>(_key('groups-found')).data, '14 groups found');
      await tester.drag(_key('groups-card:group-0'), const Offset(0, -300));
      await _settle(tester);
      expect(page.api.count('GET /groups'), 2);
      expect(page.api.last('GET /groups').query, {'page': 2, 'limit': 12});
      await tester.drag(_key('groups-card:group-6'), const Offset(0, -900));
      await _settle(tester);
      expect(_key('groups-card:group-13'), findsOneWidget);
      expect(page.api.count('GET /groups'), 2, reason: 'nothing more follows');
    });

    testWidgets('words in the link: Discover opens with them typed and searched at once', (tester) async {
      final page = await _open(tester, {
        'GET /groups': (_) => groupsFixture('groups-directory-search.json'),
      }, search: ' chiller ');
      expect(page.api.count('GET /groups'), 1);
      expect(page.api.last('GET /groups').query, {'page': 1, 'limit': 12, 'search': 'chiller'});
      expect(tester.widget<TextField>(_key('groups-search')).controller!.text, 'chiller');
      expect(tester.widget<TextField>(_key('groups-search')).focusNode!.hasFocus, isFalse);
      expect(tester.widget<Text>(_key('groups-found')).data, '2 groups found');
    });
  });

  group('The page', () {
    testWidgets('the toolbar: "Groups", and Create opening the form', (tester) async {
      final semantics = tester.ensureSemantics();
      final page = await _open(tester, {'GET /groups/mine': (_) => groupsFixture('groups-mine-empty.json')});
      expect(find.descendant(of: _key('li-toolbar'), matching: find.text('Groups')), findsOneWidget);
      expect(find.bySemanticsLabel('Create a new group'), findsOneWidget);
      await tester.tap(_key('groups-create'));
      await tester.pump();
      expect(page.nav.of('create'), [null]);
      semantics.dispose();
    });

    testWidgets('the tabs: words and order, a tap and a swipe change the page, they never come and go', (tester) async {
      final semantics = tester.ensureSemantics();
      await _open(tester, {
        'GET /groups/mine': (_) => groupsFixture('groups-mine.json'),
        'GET /groups': (_) => groupsFixture('groups-directory-member.json'),
      });
      expect(find.bySemanticsLabel('My groups, Tab 1 of 3'), findsOneWidget);
      expect(find.bySemanticsLabel('Requested, Tab 2 of 3'), findsOneWidget);
      expect(find.bySemanticsLabel('Discover, Tab 3 of 3'), findsOneWidget);
      expect(_key('groups-row:$_fh'), findsOneWidget);
      await tester.tap(_key('li-tab:1'));
      await tester.pumpAndSettle();
      expect(_key('groups-requested-row:$_pune'), findsOneWidget);
      expect(_key('groups-row:$_fh'), findsNothing);
      await tester.fling(_key('groups-requested-list'), const Offset(-300, 0), 1000);
      await _settle(tester);
      expect(_key('groups-search'), findsOneWidget);
      expect(tester.widget<LiTabRow>(find.byType(LiTabRow)).index, 2);
      for (final tab in ['My groups', 'Requested', 'Discover']) {
        expect(find.descendant(of: find.byType(LiTabRow), matching: find.text(tab)), findsOneWidget);
      }
      semantics.dispose();
    });

    testWidgets('?tab=requested opens Requested', (tester) async {
      await _open(tester, {'GET /groups/mine': (_) => groupsFixture('groups-mine.json')}, tab: GroupsTab.requested);
      expect(tester.widget<LiTabRow>(find.byType(LiTabRow)).index, 1);
      expect(_key('groups-requested-row:$_pune'), findsOneWidget);
    });

    testWidgets('?tab=invitations opens My groups with the invitations at its top', (tester) async {
      await _open(
        tester,
        {
          'GET /groups/mine': (_) => groupsFixture('groups-mine.json'),
          'GET /groups/invitations': (_) => groupsWritten('invitations-two.json'),
        },
        tab: GroupsTab.requested,
        showInvitations: true,
      );
      expect(tester.widget<LiTabRow>(find.byType(LiTabRow)).index, 0);
      expect(_key('groups-invitations'), findsOneWidget);
      expect(tester.getTopLeft(_key('groups-invitations')).dy, lessThan(tester.getTopLeft(_key('groups-row:$_fh')).dy));
    });

    testWidgets('openGroupsScreen pushes the page with its website path; replace takes the place of the one on top', (
      tester,
    ) async {
      useLinkedInPhone(tester);
      final api = groupsApi({'GET /groups/mine': (_) => groupsFixture('groups-mine.json')});
      final timeline = groupsTimelineController(api);
      final groups = groupsControllerOn(api, timeline: timeline, clock: _clock);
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
      unawaited(openGroupsScreen(home, tab: GroupsTab.requested));
      await _settle(tester);
      expect(find.byType(GroupsScreen), findsOneWidget);
      expect(tester.widget<SitePlace>(find.byType(SitePlace)).path, '/groups?tab=requested');
      expect(tester.widget<LiTabRow>(find.byType(LiTabRow)).index, 1);

      unawaited(openGroupsScreen(tester.element(find.byType(GroupsScreen)), search: 'hvac', replace: true));
      await _settle(tester);
      expect(find.byType(GroupsScreen, skipOffstage: false), findsOneWidget);
      expect(tester.widget<SitePlace>(find.byType(SitePlace)).path, '/groups?tab=discover&q=hvac');
      await tester.tap(_key('li-toolbar-back'));
      await tester.pumpAndSettle();
      expect(find.byType(GroupsScreen, skipOffstage: false), findsNothing, reason: 'the first page was replaced');
    });

    test("the page's website paths", () {
      expect(groupsPagePath(), '/groups');
      expect(groupsPagePath(tab: GroupsTab.requested), '/groups?tab=requested');
      expect(groupsPagePath(tab: GroupsTab.discover), '/groups?tab=discover');
      expect(groupsPagePath(showInvitations: true), '/groups?tab=invitations');
      expect(groupsPagePath(search: ' net zero '), '/groups?tab=discover&q=net+zero');
    });

    test('the words of the page', () {
      expect(GroupsPageWords.invitations(2), 'Invitations (2)');
      expect(GroupsPageWords.invitations(1204), 'Invitations (1,204)');
      expect(GroupsPageWords.found(0), 'No groups found');
      expect(GroupsPageWords.found(1), '1 group found');
      expect(GroupsPageWords.found(1204), '1,204 groups found');
      expect(GroupsPageWords.noneFound('hvac'), 'No group matches "hvac".');
      final now = DateTime.utc(2026, 12, 3, 12);
      expect(groupsTimeAgo(now.subtract(const Duration(seconds: 59)), now), 'just now');
      expect(groupsTimeAgo(now.subtract(const Duration(minutes: 4)), now), '4m ago');
      expect(groupsTimeAgo(now.subtract(const Duration(hours: 3, minutes: 59)), now), '3h ago');
      expect(groupsTimeAgo(now.subtract(const Duration(days: 6, hours: 23)), now), '6d ago');
      expect(groupsTimeAgo(DateTime(2026, 11, 26, 9), DateTime(2026, 12, 3, 12)), '26 Nov 2026');
    });
  });
}
