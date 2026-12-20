// GROUPS.md §2.12, §4.7, §9.2 ("Invite: one POST per person in order; INVITE_LIMIT stops the loop; failures named
// together; 'Asked to join' inert for a member, tickable for a manager; 50 at a time"): the invite page over the real
// GroupsController and InvitePickerController on a fake API.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/features/groups/data/group_json.dart';
import 'package:icr_mobile/features/groups/data/group_models.dart';
import 'package:icr_mobile/features/groups/people/invite_picker_controller.dart';
import 'package:icr_mobile/features/groups/people/invite_screen.dart';
import 'package:icr_mobile/features/timeline/look/li_group_kit.dart';
import 'package:icr_mobile/features/timeline/look/li_look.dart';

import 'helpers/account_harness.dart';
import 'helpers/groups_harness.dart';
import 'helpers/paged_rows.dart';

const _fh = facilityHeadsSlug;
const _json = GroupJson(apiBase: 'http://api.test/api/v1');
final _bina = groupsPersonas['branchadmin@icr.test']!;

/// Facility Heads as [file] reads it (a member's page unless named), with [patch] laid over it.
GroupDetail _page([String file = 'group-member-private-postsheld.json', Map<String, Object?> patch = const {}]) =>
    _json.detail({...groupsMap(file), ...patch});

/// The candidates most tests offer: two connections, one who asked to join, one invited already, one stranger.
final _people = [
  candidateJson('u-asha', 'Asha Menon', connected: true, headline: 'Facilities Director'),
  candidateJson('u-kiran', 'Kiran Rao', connected: true, company: 'Harbourline Estates'),
  candidateJson('u-hema', 'Hema HiringManager', standing: 'REQUESTED', company: 'E2E Test Vendor Co'),
  candidateJson('u-rohan', 'Rohan Gupta', standing: 'INVITED', headline: 'Site Engineer'),
  candidateJson('u-meera', 'Meera Pillai', headline: 'Property Manager'),
];

/// The candidates route answering [rows] (one page) unless the test answers it itself.
Map<String, ApiHandler> _candidates([List<Map<String, Object?>>? rows]) => {
  'GET /groups/$_fh/invite-candidates': (_) => groupsPageJson(rows ?? _people, limit: 100),
  'GET /groups/$_fh/invite-candidates/facets': (_) => groupsFixture('invite-candidates-facets.json'),
};

class _Invite {
  _Invite(this.api);

  final FakeApi api;

  /// The people invited, in the order the invitations went out.
  List<String> get sent => [for (final c in api.where('POST /groups/$_fh/invitations')) c.json['userId'] as String];
}

Future<void> _settle(WidgetTester tester, [int rounds = 16]) async {
  for (var i = 0; i < rounds; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
    await tester.pump(const Duration(milliseconds: 16));
  }
  // A page's way in and out takes up to 800 ms (Material 3's fade-forwards transition); one that finished leaving is
  // taken away on the next frame.
  await tester.pump(const Duration(seconds: 1));
  await tester.pump();
}

/// The invite page of [group] opened from a page of the app, as [viewerId].
Future<_Invite> _openInvite(
  WidgetTester tester,
  Map<String, ApiHandler> routes,
  GroupDetail group, {
  String viewerId = groupsViewerId,
}) async {
  final api = groupsApi(routes);
  final timeline = groupsTimelineController(api, viewerId: viewerId);
  final groups = groupsControllerOn(api, timeline: timeline, viewerId: viewerId);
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
  unawaited(openGroupInvite(home, group));
  await _settle(tester);
  return _Invite(api);
}

Finder _key(String key) => find.byKey(ValueKey(key));

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
  await tester.pump();
}

Color? _actionColour(WidgetTester tester) =>
    tester.widget<Text>(find.descendant(of: _key('invite-send'), matching: find.byType(Text))).style?.color;

bool _ticked(WidgetTester tester, String id) =>
    tester.widget<LiCheckbox>(find.descendant(of: _key('invite-check:$id'), matching: find.byType(LiCheckbox))).value;

double? _opacity(WidgetTester tester, String id) {
  final dimmed = find.descendant(of: _key('invite-row:$id'), matching: find.byType(Opacity));
  return dimmed.evaluate().isEmpty ? null : tester.widget<Opacity>(dimmed.first).opacity;
}

Finder _toast(String words) => find.descendant(of: _key('li-toast'), matching: find.text(words));

/// Taps [finder] and lets the sheet it opens come up (its first frame starts the animation, the next ends it).
Future<void> _openSheet(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 600));
}

void main() {
  testWidgets('the bar, the reads, the rows; Invite grey and inert until someone is ticked; the X closes', (
    tester,
  ) async {
    final page = await _openInvite(tester, _candidates(), _page());
    expect(_key('invite-page'), findsOneWidget);
    expect(find.text('Invite people'), findsOneWidget);
    expect(find.text('Search by name'), findsOneWidget);
    expect(page.api.last('GET /groups/$_fh/invite-candidates').query, {'page': 1, 'limit': 20});
    expect(page.api.count('GET /groups/$_fh/invite-candidates/facets'), 1);
    // The rows: the connections' " • 1st", the line (headline, else company), the standings.
    expect(find.descendant(of: _key('invite-row:u-asha'), matching: find.text(' • 1st')), findsOneWidget);
    expect(find.descendant(of: _key('invite-row:u-kiran'), matching: find.text('Harbourline Estates')), findsOneWidget);
    expect(find.descendant(of: _key('invite-row:u-meera'), matching: find.text(' • 1st')), findsNothing);
    expect(find.descendant(of: _key('invite-row:u-hema'), matching: find.text('Asked to join')), findsOneWidget);
    expect(find.descendant(of: _key('invite-row:u-rohan'), matching: find.text('Invited')), findsOneWidget);
    // "Invite" grey and inert.
    expect(_actionColour(tester), LiLook.inviteOff);
    await tester.tap(_key('invite-send'));
    await _settle(tester);
    expect(page.sent, isEmpty);
    expect(_key('invite-selected'), findsNothing);
    // The X closes the page and sends nothing.
    await tester.tap(_key('invite-close'));
    await _settle(tester);
    expect(_key('invite-page'), findsNothing);
    expect(page.sent, isEmpty);
  });

  testWidgets("ticking: the selected line and Unselect all; invited ticked and inert at 60 %; a member cannot tick "
      'someone who asked; the approval note', (tester) async {
    await _openInvite(tester, _candidates(), _page());
    expect(find.text('People you invite join once a manager approves.'), findsOneWidget);
    await _tap(tester, _key('invite-row:u-asha'));
    expect(find.text('1 selected'), findsOneWidget);
    expect(_ticked(tester, 'u-asha'), isTrue);
    expect(_actionColour(tester), LiLook.blue);
    // Rohan, invited already: ticked, inert, at 60 %.
    expect(_ticked(tester, 'u-rohan'), isTrue);
    expect(_opacity(tester, 'u-rohan'), 0.6);
    await _tap(tester, _key('invite-row:u-rohan'));
    expect(find.text('1 selected'), findsOneWidget);
    // Hema asked to join: a member's invitation would swallow the request (decision 13).
    expect(_opacity(tester, 'u-hema'), 0.6);
    expect(_ticked(tester, 'u-hema'), isFalse);
    await _tap(tester, _key('invite-row:u-hema'));
    expect(find.text('1 selected'), findsOneWidget);
    expect(_opacity(tester, 'u-meera'), isNull);
    await _tap(tester, _key('invite-row:u-meera'));
    expect(find.text('2 selected'), findsOneWidget);
    // A tick undone, then all of them.
    await _tap(tester, _key('invite-row:u-meera'));
    expect(find.text('1 selected'), findsOneWidget);
    await _tap(tester, _key('invite-unselect-all'));
    expect(_key('invite-selected'), findsNothing);
    expect(_actionColour(tester), LiLook.inviteOff);
  });

  testWidgets('those who run the group may tick someone who asked, and read no approval note', (tester) async {
    await _openInvite(tester, _candidates(), _page('group-owner-private.json'), viewerId: _bina);
    expect(_key('invite-approval-note'), findsNothing);
    expect(_opacity(tester, 'u-hema'), isNull);
    await _tap(tester, _key('invite-row:u-hema'));
    expect(find.text('1 selected'), findsOneWidget);
    expect(_ticked(tester, 'u-hema'), isTrue);
  });

  testWidgets("a member of a group that lets people meeting its rules in reads the criteria's note; ANYONE, none", (
    tester,
  ) async {
    await _openInvite(
      tester,
      _candidates(),
      _page('group-member-private-postsheld.json', {'joinApproval': 'CRITERIA'}),
    );
    expect(
      find.text("People you invite who do not meet this group's join rules join once a manager approves."),
      findsOneWidget,
    );
    await _openInvite(tester, _candidates(), _page('group-member-private-postsheld.json', {'joinApproval': 'ANYONE'}));
    expect(_key('invite-approval-note'), findsNothing);
  });

  testWidgets("Invite: one POST per ticked person in the list's order; all sent, the page closes with the count", (
    tester,
  ) async {
    final page = await _openInvite(tester, {
      ..._candidates(),
      'POST /groups/$_fh/invitations': (_) => groupsWritten('invite-invited.json'),
    }, _page());
    await _tap(tester, _key('invite-row:u-meera'));
    await _tap(tester, _key('invite-row:u-asha'));
    await tester.tap(_key('invite-send'));
    await _settle(tester);
    expect(page.sent, ['u-asha', 'u-meera'], reason: "the list's order, not the order ticked");
    expect(_key('invite-page'), findsNothing);
    expect(_toast('Invitations sent to 2 people.'), findsOneWidget);
  });

  testWidgets('while the invitations go out: "Inviting…", inert, and no row may be ticked', (tester) async {
    final page = await _openInvite(tester, {
      ..._candidates(),
      'POST /groups/$_fh/invitations': (_) => groupsWritten('invite-invited.json'),
    }, _page());
    await _tap(tester, _key('invite-row:u-asha'));
    final gate = Completer<void>();
    page.api.gate = gate;
    await tester.tap(_key('invite-send'));
    await tester.pump();
    expect(find.text('Inviting…'), findsOneWidget);
    expect(_actionColour(tester), LiLook.inviteOff);
    await _tap(tester, _key('invite-row:u-meera'));
    expect(find.text('1 selected'), findsOneWidget);
    await tester.tap(_key('invite-send'));
    page.api.gate = null;
    gate.complete();
    await _settle(tester);
    expect(page.sent, ['u-asha'], reason: 'one press, one invitation');
    expect(_key('invite-page'), findsNothing);
  });

  testWidgets('one invitation sent: "Invitation sent to 1 person."', (tester) async {
    await _openInvite(tester, {
      ..._candidates(),
      'POST /groups/$_fh/invitations': (_) => groupsWritten('invite-invited.json'),
    }, _page());
    await _tap(tester, _key('invite-row:u-kiran'));
    await tester.tap(_key('invite-send'));
    await _settle(tester);
    expect(_key('invite-page'), findsNothing);
    expect(_toast('Invitation sent to 1 person.'), findsOneWidget);
  });

  testWidgets('a failure keeps the page: the sent row reads Invited, every failure named together, the sent count '
      'toasted', (tester) async {
    final page = await _openInvite(tester, {
      ..._candidates(),
      'POST /groups/$_fh/invitations': (call) => switch (call.json['userId']) {
        'u-kiran' => ApiReply.refusal(400, 'This member cannot be invited.', code: 'GROUP.CANNOT_INVITE'),
        'u-meera' => ApiReply.refusal(409, 'Already a member of this group.', code: 'GROUP.ALREADY_MEMBER'),
        _ => groupsWritten('invite-invited.json'),
      },
    }, _page());
    for (final id in ['u-asha', 'u-kiran', 'u-meera']) {
      await _tap(tester, _key('invite-row:$id'));
    }
    await tester.tap(_key('invite-send'));
    await _settle(tester);
    expect(page.sent, ['u-asha', 'u-kiran', 'u-meera']);
    expect(_key('invite-page'), findsOneWidget);
    expect(_key('invite-failures'), findsOneWidget);
    expect(
      find.descendant(
        of: _key('invite-failures'),
        matching: find.text('Kiran Rao: This member cannot be invited.\nMeera Pillai: Already a member of this group.'),
      ),
      findsOneWidget,
    );
    expect(find.descendant(of: _key('invite-row:u-asha'), matching: find.text('Invited')), findsOneWidget);
    expect(_opacity(tester, 'u-asha'), 0.6);
    expect(find.text('2 selected'), findsOneWidget, reason: 'the two that failed stay ticked');
    expect(_toast('Invitation sent to 1 person.'), findsOneWidget);
  });

  testWidgets("the day's limit (INVITE_LIMIT) stops the loop: the rest are not sent", (tester) async {
    final page = await _openInvite(tester, {
      ..._candidates(),
      'POST /groups/$_fh/invitations': (call) => call.json['userId'] == 'u-kiran'
          ? ApiReply(groupsStatus('written/invite-limit-409.json'), groupsWritten('invite-limit-409.json'))
          : groupsWritten('invite-invited.json'),
    }, _page());
    for (final id in ['u-asha', 'u-kiran', 'u-meera']) {
      await _tap(tester, _key('invite-row:$id'));
    }
    await tester.tap(_key('invite-send'));
    await _settle(tester);
    expect(page.sent, ['u-asha', 'u-kiran'], reason: 'Meera is never sent');
    expect(
      find.text('Kiran Rao: You have sent 100 invitations for this group today. You can send more tomorrow.'),
      findsOneWidget,
    );
    expect(_key('invite-page'), findsOneWidget);
    expect(find.text('2 selected'), findsOneWidget);
    expect(_toast('Invitation sent to 1 person.'), findsOneWidget);
  });

  testWidgets('someone who asked, invited by a manager, is let in (ADMITTED): their row leaves', (tester) async {
    await _openInvite(
      tester,
      {
        ..._candidates(),
        'POST /groups/$_fh/invitations': (call) => call.json['userId'] == 'u-hema'
            ? groupsWritten('invite-admitted.json')
            : ApiReply.refusal(400, 'This member cannot be invited.', code: 'GROUP.CANNOT_INVITE'),
      },
      _page('group-owner-private.json'),
      viewerId: _bina,
    );
    await _tap(tester, _key('invite-row:u-hema'));
    await _tap(tester, _key('invite-row:u-meera'));
    await tester.tap(_key('invite-send'));
    await _settle(tester);
    expect(_key('invite-row:u-hema'), findsNothing);
    expect(find.text('Meera Pillai: This member cannot be invited.'), findsOneWidget);
  });

  testWidgets('at most 50 at a time: the line says so and every unticked row is inert', (tester) async {
    final many = [for (var i = 0; i < 55; i++) candidateJson('u-$i', 'Person ${i.toString().padLeft(2, '0')}')];
    await _openInvite(tester, _candidates(many), _page());
    for (var i = 0; i < 50; i++) {
      await _tap(tester, _key('invite-row:u-$i'));
    }
    expect(find.text('50 selected'), findsOneWidget);
    expect(_key('invite-limit'), findsOneWidget);
    expect(find.text('You can invite up to 50 people at a time.'), findsOneWidget);
    await _tap(tester, _key('invite-row:u-50'));
    expect(find.text('50 selected'), findsOneWidget);
    expect(_ticked(tester, 'u-50'), isFalse);
    // Unticking one frees a place.
    await _tap(tester, _key('invite-row:u-49'));
    expect(_key('invite-limit'), findsNothing);
    await _tap(tester, _key('invite-row:u-50'));
    expect(find.text('50 selected'), findsOneWidget);
  });

  testWidgets('the search: 300 ms after the last key; nobody found reads the words', (tester) async {
    final page = await _openInvite(tester, {
      'GET /groups/$_fh/invite-candidates': (call) =>
          call.query['search'] == null ? groupsPageJson(_people) : groupsPageJson(const []),
      'GET /groups/$_fh/invite-candidates/facets': (_) => groupsFixture('invite-candidates-facets.json'),
    }, _page());
    await tester.enterText(_key('invite-search'), ' zz  top ');
    await tester.pump(const Duration(milliseconds: 299));
    expect(page.api.count('GET /groups/$_fh/invite-candidates'), 1);
    await tester.pump(const Duration(milliseconds: 1));
    await _settle(tester);
    expect(page.api.last('GET /groups/$_fh/invite-candidates').query, {'page': 1, 'limit': 20, 'search': 'zz top'});
    expect(_key('invite-empty'), findsOneWidget);
    expect(find.text('No one matches "zz top".'), findsOneWidget);
  });

  testWidgets("the filters: four rows in LinkedIn's order, a filter's values, repeated keys, the count on the button", (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final page = await _openInvite(tester, {
      'GET /groups/$_fh/invite-candidates': (call) =>
          call.query['location'] == null ? groupsPageJson(_people) : groupsPageJson(const []),
      'GET /groups/$_fh/invite-candidates/facets': (_) => groupsFixture('invite-candidates-facets.json'),
    }, _page());
    expect(find.bySemanticsLabel('Invitee Suggestions Filters, 0 filters applied'), findsOneWidget);
    await _openSheet(tester, _key('invite-filters'));
    expect(find.text('Filters'), findsOneWidget);
    final order = [
      for (final f in ['location', 'company', 'school', 'industry']) tester.getTopLeft(_key('invite-filter:$f')).dy,
    ];
    expect(order, [...order]..sort());
    expect(find.text('Locations'), findsOneWidget);
    expect(find.text('Current company'), findsOneWidget);
    await _openSheet(tester, _key('invite-filter:location'));
    expect(_key('filter-sheet:location'), findsOneWidget);
    expect(find.text('Bengaluru (8)'), findsOneWidget);
    await tester.tap(_key('filter-value:Bengaluru'));
    await tester.tap(_key('filter-value:Pune'));
    await tester.pump();
    await tester.tap(_key('filter-show'));
    await _settle(tester);
    expect(page.api.last('GET /groups/$_fh/invite-candidates').query, {
      'page': 1,
      'limit': 20,
      'location': ['Bengaluru', 'Pune'],
    });
    expect(find.text('No one matches these filters.'), findsOneWidget);
    expect(find.bySemanticsLabel('Invitee Suggestions Filters, 1 filters applied'), findsOneWidget);
    expect(find.descendant(of: _key('invite-filters'), matching: find.text('1')), findsOneWidget);
    // The Filters sheet counts the values set.
    await _openSheet(tester, _key('invite-filters'));
    expect(find.descendant(of: _key('invite-filter:location'), matching: find.text('2')), findsOneWidget);
    expect(page.api.count('GET /groups/$_fh/invite-candidates/facets'), 1);
    semantics.dispose();
  });

  testWidgets('nobody to invite: the empty state with the invited art', (tester) async {
    await _openInvite(tester, _candidates(const []), _page());
    expect(_key('invite-empty'), findsOneWidget);
    expect(find.text('There is no one else on ICR to invite yet.'), findsOneWidget);
  });

  testWidgets('page after page: the next one near the end', (tester) async {
    final page = await _openInvite(tester, {
      'GET /groups/$_fh/invite-candidates': (call) {
        final n = call.query['page'] as int;
        return groupsPageJson(
          [for (var i = 0; i < 20; i++) candidateJson('p$n-$i', 'Person $n $i')],
          page: n,
          total: 60,
        );
      },
      'GET /groups/$_fh/invite-candidates/facets': (_) => groupsFixture('invite-candidates-facets.json'),
    }, _page());
    expect(page.api.count('GET /groups/$_fh/invite-candidates'), 1);
    await tester.drag(_key('invite-list'), const Offset(0, -2500));
    await _settle(tester);
    expect(page.api.last('GET /groups/$_fh/invite-candidates').query['page'], 2);
  });

  // Round 2 of the review's admin-1: a manager's invitations let everyone who asked in (ADMITTED), and they leave the
  // list; when they were everyone held, more people still wait on the next page.
  group('everyone on the list let in while more wait', () {
    /// Twenty who asked to join, then five others (a page is 20); Xavier only for the words "Xavier". An invitation
    /// lets an asker in and takes them off the list; Xavier's is refused once [xavier] completes. Reads of the list
    /// fail while [down] says so.
    Map<String, ApiHandler> routes(PagedRows server, {Future<void>? xavier, bool Function()? down}) => {
      'GET /groups/$_fh/invite-candidates': (call) {
        if (call.query['search'] == 'Xavier') return groupsPageJson([candidateJson('u-x', 'Xavier Fernandes')]);
        if (down?.call() ?? false) throwOffline();
        return server.page(call);
      },
      'GET /groups/$_fh/invite-candidates/facets': (_) => groupsFixture('invite-candidates-facets.json'),
      'POST /groups/$_fh/invitations': (call) async {
        final id = call.json['userId'] as String;
        if (id == 'u-x') {
          if (xavier != null) await xavier;
          return ApiReply.refusal(400, 'This member cannot be invited.', code: 'GROUP.CANNOT_INVITE');
        }
        server.remove(id);
        return groupsWritten('invite-admitted.json');
      },
    };

    PagedRows server() => PagedRows([
      for (var i = 1; i <= 20; i++) candidateJson('c$i', 'Asker $i', standing: 'REQUESTED'),
      for (var i = 21; i <= 25; i++) candidateJson('c$i', 'Person $i'),
    ]);

    /// Ticks Xavier under his name, clears the words, then ticks everyone on page 1.
    Future<void> tickEveryone(WidgetTester tester) async {
      await tester.enterText(_key('invite-search'), 'Xavier');
      await tester.pump(const Duration(milliseconds: 300));
      await _settle(tester);
      await _tap(tester, _key('invite-row:u-x'));
      await tester.enterText(_key('invite-search'), '');
      await tester.pump(const Duration(milliseconds: 300));
      await _settle(tester);
      for (var i = 1; i <= 20; i++) {
        await _tap(tester, _key('invite-row:c$i'));
      }
      expect(find.text('21 selected'), findsOneWidget);
    }

    testWidgets('while the last invitation is on its way: the spinner, never "There is no one else on ICR to invite '
        'yet."; then the next people', (tester) async {
      final xavier = Completer<void>();
      await _openInvite(
        tester,
        routes(server(), xavier: xavier.future),
        _page('group-owner-private.json'),
        viewerId: _bina,
      );
      await tickEveryone(tester);
      await tester.tap(_key('invite-send'));
      await _settle(tester);
      expect(_key('invite-row:c20'), findsNothing, reason: 'everyone who asked was let in');
      expect(_key('invite-empty'), findsNothing);
      expect(find.text('There is no one else on ICR to invite yet.'), findsNothing, reason: 'five people still wait');
      expect(find.byKey(const ValueKey('li-spinner')), findsOneWidget);
      xavier.complete();
      await _settle(tester);
      expect(find.text('Xavier Fernandes: This member cannot be invited.'), findsOneWidget);
      for (var i = 21; i <= 25; i++) {
        expect(_key('invite-row:c$i'), findsOneWidget);
      }
    });

    testWidgets('the next page failing once everyone held was let in: the sentence and "Try again" under the '
        'failures, never the empty words; "Try again" reads on', (tester) async {
      var down = false;
      final page = await _openInvite(
        tester,
        routes(server(), down: () => down),
        _page('group-owner-private.json'),
        viewerId: _bina,
      );
      await tickEveryone(tester);
      down = true;
      await tester.tap(_key('invite-send'));
      await _settle(tester);
      expect(page.sent, hasLength(21));
      expect(_key('invite-failures'), findsOneWidget);
      expect(_key('invite-empty'), findsNothing);
      expect(_key('invite-error'), findsOneWidget);
      expect(find.text("Can't reach ICR right now. Check your connection and try again."), findsOneWidget);
      down = false;
      await _tap(tester, _key('invite-retry'));
      await _settle(tester);
      expect(_key('invite-error'), findsNothing);
      for (var i = 21; i <= 25; i++) {
        expect(_key('invite-row:c$i'), findsOneWidget);
      }
    });

    // The review's last round: a list too short to scroll whose next page failed waited, with nothing on screen, for
    // a scroll that could not come. The sentence and "Try again" now stand under its rows.
    testWidgets('a list too short to scroll whose next page cannot be read: under its rows, the sentence and "Try '
        'again"; "Try again" reads on', (tester) async {
      var down = true;
      await _openInvite(tester, {
        'GET /groups/$_fh/invite-candidates': (call) {
          final n = call.query['page'] as int;
          if (n == 1) {
            return groupsPageJson(
              [for (var i = 0; i < 3; i++) candidateJson('s$i', 'Short $i')],
              limit: 100,
              hasNext: true,
            );
          }
          if (down) throwOffline();
          return groupsPageJson([candidateJson('s3', 'Short 3')], page: n, limit: 100, total: 101, hasNext: false);
        },
        'GET /groups/$_fh/invite-candidates/facets': (_) => groupsFixture('invite-candidates-facets.json'),
      }, _page());
      await _settle(tester);
      expect(_key('invite-row:s2'), findsOneWidget);
      expect(_key('invite-error'), findsOneWidget, reason: 'a list too short to scroll cannot ask again by itself');
      expect(
        tester.getTopLeft(_key('invite-error')).dy,
        greaterThan(tester.getBottomLeft(_key('invite-row:s2')).dy),
        reason: 'under the rows',
      );
      down = false;
      await _tap(tester, _key('invite-retry'));
      await _settle(tester);
      expect(_key('invite-error'), findsNothing);
      expect(_key('invite-row:s3'), findsOneWidget);
    });

    // The final review: page 1 for new words failed while the people of the old ones were held. "Try again" then read
    // the next page of the new words onto the old people; it reads their page 1 now, and the old people go.
    testWidgets('page 1 for new words cannot be read: the sentence and "Try again" under the people held; "Try again" '
        "reads the words' page 1 in their place", (tester) async {
      final people = PagedRows([for (var i = 0; i < 45; i++) candidateJson('p$i', 'Person $i')]);
      final zeds = PagedRows([for (var i = 0; i < 30; i++) candidateJson('z$i', 'Zed $i')]);
      var down = false;
      final page = await _openInvite(tester, {
        'GET /groups/$_fh/invite-candidates': (call) {
          final words = (call.query['search'] as String?) ?? '';
          if (words.isNotEmpty && down) throwOffline();
          return (words.isEmpty ? people : zeds).page(call);
        },
        'GET /groups/$_fh/invite-candidates/facets': (_) => groupsFixture('invite-candidates-facets.json'),
      }, _page());
      expect(_key('invite-row:p0'), findsOneWidget);
      down = true;
      await tester.enterText(_key('invite-search'), 'Zed');
      await tester.pump(const Duration(milliseconds: 400));
      await _settle(tester);
      await tester.scrollUntilVisible(_key('invite-error'), 300, scrollable: find.byType(Scrollable).last);
      await _settle(tester);
      expect(_key('invite-error'), findsOneWidget);
      List<Object?> searched() => [
        for (final c in page.api.where('GET /groups/$_fh/invite-candidates'))
          if ((c.query['search'] ?? '') != '') c.query['page'],
      ];
      final before = searched().length;
      down = false;
      await _tap(tester, _key('invite-retry'));
      await _settle(tester);
      expect(searched().length, greaterThan(before));
      expect(searched()[before], 1, reason: "the words' page 1, never their next page counted from the old people");
      expect(_key('invite-error'), findsNothing);
      await tester.drag(find.byType(Scrollable).last, const Offset(0, 20000));
      await _settle(tester);
      expect(_key('invite-row:z0'), findsOneWidget);
      expect(_key('invite-row:p0'), findsNothing, reason: 'someone the words do not match is not offered under them');
    });

    // The final re-check (N3): the same on a list with no next page, where the end of the list is checked after the
    // failed page 1, and the failure row needs no next page to be drawn.
    testWidgets('page 1 for new words cannot be read on a list with no next page: the sentence and "Try again" under '
        "the people held; \"Try again\" reads the words' page 1 in their place", (tester) async {
      final people = PagedRows([for (var i = 0; i < 12; i++) candidateJson('p$i', 'Person $i')]);
      final zeds = PagedRows([for (var i = 0; i < 5; i++) candidateJson('z$i', 'Zed $i')]);
      var down = false;
      final page = await _openInvite(tester, {
        'GET /groups/$_fh/invite-candidates': (call) {
          final words = (call.query['search'] as String?) ?? '';
          if (words.isNotEmpty && down) throwOffline();
          return (words.isEmpty ? people : zeds).page(call);
        },
        'GET /groups/$_fh/invite-candidates/facets': (_) => groupsFixture('invite-candidates-facets.json'),
      }, _page());
      down = true;
      await tester.enterText(_key('invite-search'), 'Zed');
      await tester.pump(const Duration(milliseconds: 400));
      await _settle(tester);
      await tester.scrollUntilVisible(_key('invite-error'), 300, scrollable: find.byType(Scrollable).last);
      await _settle(tester);
      expect(_key('invite-error'), findsOneWidget);
      List<Object?> searched() => [
        for (final c in page.api.where('GET /groups/$_fh/invite-candidates'))
          if ((c.query['search'] ?? '') != '') c.query['page'],
      ];
      final before = searched().length;
      down = false;
      await _tap(tester, _key('invite-retry'));
      await _settle(tester);
      expect(searched().length, greaterThan(before));
      expect(searched()[before], 1);
      await tester.drag(find.byType(Scrollable).last, const Offset(0, 20000));
      await _settle(tester);
      expect(_key('invite-row:z0'), findsOneWidget);
      expect(_key('invite-row:p0'), findsNothing);
    });
  });

  group('InvitePickerController', () {
    test('who may be ticked, the 50 limit, and the order invitations go out in', () async {
      final api = groupsApi({
        ..._candidates([for (var i = 0; i < 52; i++) candidateJson('u-$i', 'P $i')]),
        'POST /groups/$_fh/invitations': (_) => groupsWritten('invite-invited.json'),
      });
      final timeline = groupsTimelineController(api);
      final groups = groupsControllerOn(api, timeline: timeline);
      final picker = InvitePickerController(groups, _page());
      addTearDown(picker.dispose);
      await picker.start();
      expect(picker.candidates, hasLength(52));
      for (final c in picker.candidates.reversed) {
        picker.toggle(c);
      }
      expect(picker.selectedCount, InvitePickerController.batchMax);
      expect(picker.full, isTrue);
      expect(picker.canToggle(picker.candidates[0]), isFalse, reason: 'the last two were left unticked');
      expect(picker.canToggle(picker.candidates[51]), isTrue, reason: 'a ticked one may be unticked');
      final result = await picker.send();
      expect(result.sent, 50);
      expect(result.allSent, isTrue);
      final order = [for (final c in api.where('POST /groups/$_fh/invitations')) c.json['userId']];
      expect(order, [for (var i = 2; i < 52; i++) 'u-$i'], reason: "the list's order");
      expect(picker.selectedCount, 0);
      expect(picker.candidates.where((c) => c.standing == GroupInviteStanding.invited), hasLength(50));
    });

    // The review's admin-1: someone let in (ADMITTED) leaves the candidates on the server too, so every later person
    // moves up a place; the next page must still find them all.
    PagedRows candidates() => PagedRows([
      candidateJson('c1', 'Asker One', standing: 'REQUESTED'),
      for (var i = 2; i <= 25; i++) candidateJson('c$i', 'Person $i'),
    ]);

    /// The owner's picker over [server]: an invitation lets its person in (ADMITTED) and takes them off the list at
    /// once, answering once [answer] completes when one is given; a search's page waits on [search] when given.
    InvitePickerController pickerOn(PagedRows server, {Future<void>? answer, Future<void>? search}) {
      final api = groupsApi({
        'GET /groups/$_fh': (_) => groupsFixture('group-owner-private.json'),
        'GET /groups/$_fh/invite-candidates': (call) async {
          final page = server.page(call);
          if (search != null && call.query['search'] != null) await search;
          return page;
        },
        'GET /groups/$_fh/invite-candidates/facets': (_) => groupsFixture('invite-candidates-facets.json'),
        'POST /groups/$_fh/invitations': (call) async {
          server.remove(call.json['userId'] as String);
          if (answer != null) await answer;
          return groupsWritten('invite-admitted.json');
        },
      });
      final timeline = groupsTimelineController(api, viewerId: _bina);
      final groups = groupsControllerOn(api, timeline: timeline, viewerId: _bina);
      final picker = InvitePickerController(groups, _page('group-owner-private.json'));
      addTearDown(picker.dispose);
      return picker;
    }

    Future<void> readToEnd(InvitePickerController picker) async {
      for (var i = 0; i < 20 && picker.hasMore; i++) {
        await picker.loadMore();
      }
    }

    List<String> ids(InvitePickerController picker) => [for (final c in picker.candidates) c.id];
    final rest = [for (var i = 2; i <= 25; i++) 'c$i'];

    test('someone let in, then the next page: the person who moved up into page 1 is read', () async {
      final picker = pickerOn(candidates());
      await picker.start();
      picker.toggle(picker.candidates.first);
      expect((await picker.send()).sent, 1);
      expect(ids(picker), isNot(contains('c1')));
      await readToEnd(picker);
      expect(ids(picker), rest);
    });

    test('a next page asked while the invitations go out waits for them', () async {
      final answer = Completer<void>();
      final picker = pickerOn(candidates(), answer: answer.future);
      await picker.start();
      picker.toggle(picker.candidates.first);
      final sending = picker.send();
      await settleGroupsAsync();
      // The page asks after every redraw, and each invitation redraws it.
      await picker.loadMore();
      answer.complete();
      expect((await sending).sent, 1);
      await readToEnd(picker);
      expect(ids(picker), rest);
    });

    // Round 2 of the review's admin-1: everyone held may be let in while more wait, and nothing on screen can then
    // scroll to ask for the next page.
    test('everyone held let in while more wait: the picker reads on by itself, with nothing to scroll', () async {
      final picker = pickerOn(
        PagedRows([
          for (var i = 1; i <= 20; i++) candidateJson('c$i', 'Asker $i', standing: 'REQUESTED'),
          for (var i = 21; i <= 25; i++) candidateJson('c$i', 'Person $i'),
        ]),
      );
      await picker.start();
      for (final c in picker.candidates.toList()) {
        picker.toggle(c);
      }
      expect((await picker.send()).sent, 20);
      await settleGroupsAsync();
      expect(ids(picker), [for (var i = 21; i <= 25; i++) 'c$i']);
      expect(picker.hasMore, isFalse);
    });

    test(
      'words searched once everyone held was let in, their page failing: still drained, with its sentence',
      () async {
        final server = PagedRows([
          for (var i = 1; i <= 20; i++) candidateJson('c$i', 'Asker $i', standing: 'REQUESTED'),
          for (var i = 21; i <= 25; i++) candidateJson('c$i', 'Person $i'),
        ]);
        var down = false;
        final api = groupsApi({
          'GET /groups/$_fh': (_) => groupsFixture('group-owner-private.json'),
          'GET /groups/$_fh/invite-candidates': (call) {
            if (down) throwOffline();
            return server.page(call);
          },
          'GET /groups/$_fh/invite-candidates/facets': (_) => groupsFixture('invite-candidates-facets.json'),
          'POST /groups/$_fh/invitations': (call) {
            server.remove(call.json['userId'] as String);
            return groupsWritten('invite-admitted.json');
          },
        });
        final timeline = groupsTimelineController(api, viewerId: _bina);
        final groups = groupsControllerOn(api, timeline: timeline, viewerId: _bina);
        final picker = InvitePickerController(groups, _page('group-owner-private.json'));
        addTearDown(picker.dispose);
        await picker.start();
        for (final c in picker.candidates.toList()) {
          picker.toggle(c);
        }
        down = true;
        expect((await picker.send()).sent, 20);
        await settleGroupsAsync();
        expect(picker.drained, isTrue);
        await picker.setSearch('Person');
        expect(picker.drained, isTrue);
        expect(picker.moreError, "Can't reach ICR right now. Check your connection and try again.");
        down = false;
        await picker.retryMore();
        expect(ids(picker), [for (var i = 21; i <= 25; i++) 'c$i']);
      },
    );

    test('everyone on page 1 of a search let in while it was read: the picker reads on once it lands', () async {
      final search = Completer<void>();
      final picker = pickerOn(
        PagedRows([
          for (var i = 1; i <= 20; i++) candidateJson('c$i', 'Asker $i', standing: 'REQUESTED'),
          for (var i = 21; i <= 25; i++) candidateJson('c$i', 'Person $i'),
        ]),
        search: search.future,
      );
      await picker.start();
      for (final c in picker.candidates.toList()) {
        picker.toggle(c);
      }
      final searching = picker.setSearch('P');
      await settleGroupsAsync();
      expect((await picker.send()).sent, 20);
      search.complete();
      await searching;
      await settleGroupsAsync();
      expect(ids(picker), [for (var i = 21; i <= 25; i++) 'c$i']);
    });

    test('someone let in while page 1 of a search is read: they do not come back, and nobody is skipped', () async {
      final search = Completer<void>();
      final picker = pickerOn(candidates(), search: search.future);
      await picker.start();
      picker.toggle(picker.candidates.first);
      final searching = picker.setSearch('P');
      await settleGroupsAsync();
      expect((await picker.send()).sent, 1);
      search.complete();
      await searching;
      expect(ids(picker), isNot(contains('c1')));
      await readToEnd(picker);
      expect(ids(picker), rest);
    });
  });
}
