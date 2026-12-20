// GROUPS.md §2.9.2, §2.9.3 and §2.10 (the foundation's flows and sheets, §8.1): join, ask to join with a note,
// accept, withdraw, ignore and leave, each with its dialog (or none), its call and its toast; the join pill in every
// look and standing; the bell sheet (All / Off, read first from a list's row) and the share sheet (four ways, two for a
// private unlisted group). Every test runs the real controllers over the real repositories on one fake API answering
// the samples of test/fixtures/groups/ (decision 67's hand-written ones under written/), and asserts the route, the
// body and what the reader is told. Home's "Groups you may like" joins, leaves and withdraws through the same flows
// from Home's context (settlement S2).
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/config.dart';
import 'package:icr_mobile/features/groups/data/group_json.dart';
import 'package:icr_mobile/features/groups/data/group_models.dart';
import 'package:icr_mobile/features/groups/directory/group_rows.dart' show showGroupRowSheet;
import 'package:icr_mobile/features/groups/group_events.dart';
import 'package:icr_mobile/features/groups/groups_controller.dart';
import 'package:icr_mobile/features/groups/groups_scope.dart';
import 'package:icr_mobile/features/groups/join/group_join_pill.dart';
import 'package:icr_mobile/features/groups/join/join_flows.dart';
import 'package:icr_mobile/features/groups/sheets/group_sheets.dart';
import 'package:icr_mobile/features/timeline/data/timeline_models.dart' show GroupJoinState;
import 'package:icr_mobile/features/timeline/look/li_group_kit.dart';
import 'package:icr_mobile/features/timeline/look/li_icons.dart';
import 'package:icr_mobile/features/timeline/look/li_look.dart';
import 'package:icr_mobile/features/timeline/timeline_controller.dart';
import 'package:icr_mobile/features/timeline/timeline_nav.dart';

import 'helpers/account_harness.dart';
import 'helpers/groups_harness.dart';
import 'helpers/li_phone.dart';
import 'helpers/timeline_harness.dart' show NavSpy;

const _json = GroupJson(apiBase: 'http://api.test/api/v1');
const _fh = facilityHeadsSlug;
const _pune = puneSlug;

/// The suggestion the samples offer that anyone may join (`suggestions.json`, PUBLIC, ANYONE).
const _ai = 'ai-development-group-61d439';

/// Facility Heads as an invitation of `written/invitations-two.json` (PRIVATE, ADMIN, INVITED, no approval needed).
GroupSummary get _invitedFh =>
    _json.invitation((groupsWritten('invitations-two.json') as List).first as Map<String, dynamic>).group;

/// Pune as a list draws it to someone with no standing (PUBLIC, its managers decide: ADMIN).
GroupSummary get _punePlain => _json.summary({...groupsMap('group-outsider-public.json')});

/// The AI group of the suggestions sample, no standing.
Map<String, dynamic> get _aiCard =>
    (groupsFixture('suggestions.json') as List).cast<Map<String, dynamic>>().firstWhere((g) => g['slug'] == _ai);

/// The AI group's page after a join that let the reader in.
Map<String, Object?> get _aiJoined => {
  'outcome': 'JOINED',
  'group': groupDetailJson(
    _aiCard['id'] as String,
    _aiCard['name'] as String,
    slug: _ai,
    members: (_aiCard['memberCount'] as int) + 1,
    role: 'MEMBER',
    status: 'ACTIVE',
    viewer: groupMemberViewerJson(),
  ),
};

/// The AI group's page after the reader left it.
Map<String, Object?> get _aiLeft => groupDetailJson(
  _aiCard['id'] as String,
  _aiCard['name'] as String,
  slug: _ai,
  members: _aiCard['memberCount'] as int,
);

/// A hand-written refusal sample as the fake API answers it.
ApiReply _refusal(String file) => ApiReply(groupsStatus('written/$file'), groupsWritten(file));

/// `groups-mine.json` as the server holds it once the reader has no row in [slug] (what the controller's quiet
/// re-read after a membership change then reads).
Map<String, Object?> _mineWithout(String slug) => groupsPageJson([
  for (final g in groupsMap('groups-mine.json')['data'] as List)
    if ((g as Map)['slug'] != slug) g,
], limit: 100);

/// The page a flow or sheet starts on: the groups' and the timeline's scopes as `app.dart` gives them, the spies of
/// both navs, and the context of [body] (or of an empty page).
class _Page {
  _Page(this.api, this.groups, this.timeline);

  final FakeApi api;
  final GroupsController groups;
  final TimelineController timeline;
  final nav = GroupsNavSpy();
  final links = NavSpy();
  late BuildContext context;
}

Future<_Page> _pumpPage(
  WidgetTester tester,
  Map<String, ApiHandler> routes, {
  Future<void> Function(GroupsController groups, TimelineController timeline)? prepare,
  Widget Function(_Page page)? body,
  TimelineNav? timelineNav,
}) async {
  useLinkedInPhone(tester);
  final api = groupsApi(routes);
  final timeline = groupsTimelineController(api);
  final groups = groupsControllerOn(api, timeline: timeline);
  final page = _Page(api, groups, timeline);
  if (prepare != null) await tester.runAsync(() => prepare(groups, timeline));
  await tester.pumpWidget(
    groupsApp(
      timeline,
      groups,
      Builder(
        builder: (context) {
          page.context = context;
          return body?.call(page) ?? const SizedBox.expand();
        },
      ),
      nav: page.nav.nav,
      timelineNav: timelineNav ?? page.links.nav,
    ),
  );
  await settleGroups(tester);
  return page;
}

Finder _key(String key) => find.byKey(ValueKey(key));

/// The toast on screen with [text].
Finder _toast(String text) => find.descendant(of: _key('li-toast'), matching: find.text(text));

/// The join pill drawn for [slug].
LiGroupPill _pill(WidgetTester tester, String slug) => tester.widget<LiGroupPill>(_key('group-pill:$slug'));

void main() {
  late List<GroupStandingChange> events;
  late StreamSubscription<GroupStandingChange> listening;

  setUp(() {
    events = [];
    listening = GroupEvents.stream.listen(events.add);
  });

  tearDown(() => listening.cancel());

  group('joinGroupFlow', () {
    testWidgets('a group anyone may join: POST {} at once, the welcome note looked for, none found: the toast', (
      tester,
    ) async {
      final page = await _pumpPage(tester, {'POST /groups/$_ai/join': (_) => _aiJoined});
      final outcome = joinGroupFlow(page.context, _json.summary(_aiCard), fromList: true);
      await settleGroups(tester);
      expect(find.byKey(const ValueKey('group-join-note')), findsNothing, reason: 'no note for ANYONE');
      expect(await outcome, GroupJoinOutcome.joined);
      expect(page.api.last('POST /groups/$_ai/join').json, isEmpty);
      // Decision 39 a: one read of the reader's notices for the group's welcome note.
      expect(page.api.last('GET /notifications').query, {'page': 1, 'limit': 20});
      expect(_toast('Group successfully joined.'), findsOneWidget);
      expect(page.nav.of('welcome'), isEmpty);
      expect(page.groups.viewOf(_ai).group?.viewerStatus, GroupStanding.active);
      expect(events.single.slug, _ai);
      expect(events.single.standing, GroupStanding.active);
      expect(events.single.source, GroupEventSource.groups);
    });

    testWidgets('a JOINED answer that finds a welcome note opens the welcome screen, which says it was joined', (
      tester,
    ) async {
      final page = await _pumpPage(tester, {
        'POST /groups/$_fh/join': (_) => groupsWritten('join-joined.json'),
        'GET /notifications': (_) => groupsWritten('notifications-welcome.json'),
      });
      // From a list (an invitation, Discover, a suggestion): "Continue to group" opens the page.
      expect(
        await _run(tester, () => joinGroupFlow(page.context, _invitedFh, accept: true, fromList: true)),
        isNotNull,
      );
      final welcome = page.nav.of('welcome').single! as dynamic;
      expect(welcome.slug, _fh);
      expect(welcome.note, 'Welcome to Facility Heads Bengaluru! Say hello and tell us which campus you look after.');
      expect(welcome.justJoined, isTrue);
      expect(welcome.openGroupAfter, isTrue);
      // The welcome screen says "Group successfully joined." over its own foot: the flow adds no second toast.
      expect(find.byKey(const ValueKey('li-toast')), findsNothing);
      expect(page.groups.viewOf(_fh).group?.viewerStatus, GroupStanding.active);
    });

    testWidgets("from the group's own page the welcome screen just closes onto it", (tester) async {
      final page = await _pumpPage(tester, {
        'POST /groups/$_fh/join': (_) => groupsWritten('join-joined.json'),
        'GET /notifications': (_) => groupsWritten('notifications-welcome.json'),
      });
      await _run(tester, () => joinGroupFlow(page.context, _invitedFh, accept: true));
      expect((page.nav.of('welcome').single! as dynamic).openGroupAfter, isFalse);
    });

    testWidgets('a group whose managers decide asks for a note: Cancel sends nothing; the note goes trimmed', (
      tester,
    ) async {
      final page = await _pumpPage(tester, {'POST /groups/$_pune/join': (_) => groupsWritten('join-requested.json')});
      var outcome = joinGroupFlow(page.context, _punePlain, fromList: true);
      await tester.pumpAndSettle();
      expect(find.text('Ask to join Pune Site Heads (preview)'), findsOneWidget);
      await tester.tap(_key('group-join-cancel'));
      await settleGroups(tester);
      expect(await outcome, isNull);
      expect(page.api.count('POST /groups/$_pune/join'), 0);
      expect(find.byKey(const ValueKey('li-toast')), findsNothing);

      outcome = joinGroupFlow(page.context, _punePlain, fromList: true);
      await tester.pumpAndSettle();
      await tester.enterText(_key('group-join-note'), '  I look after two campuses in Hinjewadi.  ');
      await tester.tap(_key('group-join-send'));
      await settleGroups(tester);
      expect(await outcome, GroupJoinOutcome.requested);
      expect(page.api.last('POST /groups/$_pune/join').json, {'note': 'I look after two campuses in Hinjewadi.'});
      expect(_toast('Your request to join Pune Site Heads (preview) has been sent to its managers.'), findsOneWidget);
      expect(page.api.count('GET /notifications'), 0, reason: 'a request finds no welcome note');
      expect(page.groups.viewOf(_pune).group?.viewerStatus, GroupStanding.requested);
      expect(events.single.standing, GroupStanding.requested);
    });

    testWidgets('an empty note sends {}', (tester) async {
      final page = await _pumpPage(tester, {'POST /groups/$_pune/join': (_) => groupsWritten('join-requested.json')});
      final outcome = joinGroupFlow(page.context, _punePlain);
      await tester.pumpAndSettle();
      await tester.enterText(_key('group-join-note'), '   ');
      await tester.tap(_key('group-join-send'));
      await settleGroups(tester);
      expect(await outcome, GroupJoinOutcome.requested);
      expect(page.api.last('POST /groups/$_pune/join').json, isEmpty);
    });

    testWidgets('accepting never asks for a note; one the managers still decide says the request was sent', (
      tester,
    ) async {
      final page = await _pumpPage(tester, {'POST /groups/$_pune/join': (_) => groupsWritten('join-requested.json')});
      final invited = _punePlain.copyWith(viewerStatus: GroupStanding.invited);
      final outcome = joinGroupFlow(page.context, invited, accept: true);
      await settleGroups(tester);
      expect(find.byKey(const ValueKey('group-join-note')), findsNothing);
      expect(await outcome, GroupJoinOutcome.requested);
      expect(page.api.last('POST /groups/$_pune/join').json, isEmpty);
      expect(_toast('Your request to join Pune Site Heads (preview) has been sent to its managers.'), findsOneWidget);
    });

    testWidgets("a refusal says the API's sentence and answers null", (tester) async {
      final page = await _pumpPage(tester, {'POST /groups/$_ai/join': (_) => _refusal('join-limit-409.json')});
      expect(await _run(tester, () => joinGroupFlow(page.context, _json.summary(_aiCard))), isNull);
      expect(_toast('You belong to 100 groups, the most allowed. Leave one to join another.'), findsOneWidget);
      expect(events, isEmpty);
      expect(page.groups.busy(_ai), isFalse);
    });

    testWidgets('a group that is gone turns its page into the not-found state', (tester) async {
      final page = await _pumpPage(tester, {
        'POST /groups/$_ai/join': (_) => ApiReply.refusal(404, 'Group not found', code: 'GROUP.NOT_FOUND'),
      });
      expect(await _run(tester, () => joinGroupFlow(page.context, _json.summary(_aiCard))), isNull);
      expect(page.groups.viewOf(_ai).notFound, isTrue);
      expect(_toast('Group not found'), findsOneWidget);
    });

    testWidgets('a second press while the first is on its way sends nothing', (tester) async {
      final answer = Completer<void>();
      final page = await _pumpPage(tester, {
        'POST /groups/$_ai/join': (_) async {
          await answer.future;
          return _aiJoined;
        },
      });
      final first = joinGroupFlow(page.context, _json.summary(_aiCard));
      await tester.pump();
      expect(page.groups.busy(_ai), isTrue);
      expect(await joinGroupFlow(page.context, _json.summary(_aiCard)), isNull);
      answer.complete();
      await settleGroups(tester);
      expect(await first, GroupJoinOutcome.joined);
      expect(page.api.count('POST /groups/$_ai/join'), 1);
    });
  });

  group('withdraw, ignore, leave', () {
    testWidgets('withdraw asks first; Cancel sends nothing; Withdraw takes the request back and says so', (
      tester,
    ) async {
      var withdrawn = false;
      final page = await _pumpPage(tester, {
        'GET /groups/mine': (_) => withdrawn ? _mineWithout(_pune) : groupsFixture('groups-mine.json'),
        'POST /groups/$_pune/leave': (_) {
          withdrawn = true;
          return groupsWritten('leave.json');
        },
      }, prepare: (groups, _) => groups.loadMine());
      final requested = page.groups.requested.single;
      var done = withdrawRequestFlow(page.context, requested);
      await tester.pumpAndSettle();
      expect(find.text('Withdraw your request?'), findsOneWidget);
      expect(
        find.text('Your request to join Pune Site Heads (preview) will be taken back. You can ask again later.'),
        findsOneWidget,
      );
      expect(find.descendant(of: _key('li-dialog-confirm'), matching: find.text('Withdraw')), findsOneWidget);
      await tester.tap(_key('li-dialog-cancel'));
      await settleGroups(tester);
      expect(await done, isFalse);
      expect(page.api.count('POST /groups/$_pune/leave'), 0);

      done = withdrawRequestFlow(page.context, requested);
      await tester.pumpAndSettle();
      await tester.tap(_key('li-dialog-confirm'));
      await settleGroups(tester);
      expect(await done, isTrue);
      expect(page.api.count('POST /groups/$_pune/leave'), 1);
      expect(_toast('Request withdrawn.'), findsOneWidget);
      expect(page.groups.requested, isEmpty, reason: 'the row leaves Requested');
      expect(page.groups.viewOf(_pune).group?.viewerStatus, isNull);
      expect(events.single.standing, isNull);
    });

    testWidgets('ignoring an invitation asks nothing, leaves the list and says so', (tester) async {
      var ignored = false;
      final page = await _pumpPage(tester, {
        'GET /groups/invitations': (_) => [
          for (final i in groupsWritten('invitations-two.json') as List)
            if (!ignored || ((i as Map)['group'] as Map)['slug'] != _pune) i,
        ],
        'POST /groups/$_pune/leave': (_) {
          ignored = true;
          return groupsWritten('leave.json');
        },
      }, prepare: (groups, _) => groups.loadInvitations());
      final invitation = page.groups.invitationFor(_pune)!;
      expect(await _run(tester, () => ignoreInvitationFlow(page.context, invitation.group)), isTrue);
      expect(find.byKey(const ValueKey('li-dialog')), findsNothing);
      expect(page.api.count('POST /groups/$_pune/leave'), 1);
      expect(_toast('Invitation ignored.'), findsOneWidget);
      expect(page.groups.invitationFor(_pune), isNull);
      expect(page.groups.invitations, hasLength(1));
    });

    testWidgets("leave asks LinkedIn's question; Leave sends it, the row leaves My groups, the toast says so", (
      tester,
    ) async {
      var left = false;
      final page = await _pumpPage(tester, {
        'GET /groups/mine': (_) => groupsPageJson([
          if (!left)
            groupCardJson('g-pune', 'Pune Site Heads (preview)', slug: _pune, role: 'MEMBER', status: 'ACTIVE'),
        ], limit: 100),
        'POST /groups/$_pune/leave': (_) {
          left = true;
          return groupsWritten('leave.json');
        },
      }, prepare: (groups, _) => groups.loadMine());
      final member = page.groups.mine.single;
      var done = leaveGroupFlow(page.context, member);
      await tester.pumpAndSettle();
      expect(find.text('Leave Pune Site Heads (preview)?'), findsOneWidget);
      expect(
        find.text('You will no longer receive updates from this group. Would you still like to leave this group?'),
        findsOneWidget,
      );
      expect(find.descendant(of: _key('li-dialog-cancel'), matching: find.text('Cancel')), findsOneWidget);
      expect(find.descendant(of: _key('li-dialog-confirm'), matching: find.text('Leave')), findsOneWidget);
      await tester.tap(_key('li-dialog-cancel'));
      await settleGroups(tester);
      expect(await done, isFalse);
      expect(page.api.count('POST /groups/$_pune/leave'), 0);

      done = leaveGroupFlow(page.context, member);
      await tester.pumpAndSettle();
      await tester.tap(_key('li-dialog-confirm'));
      await settleGroups(tester);
      expect(await done, isTrue);
      expect(_toast('You have left the group.'), findsOneWidget);
      expect(page.groups.mine, isEmpty);
      expect(page.groups.viewOf(_pune).group?.viewerStatus, isNull, reason: 'the page redraws from the answer');
    });

    testWidgets("the last owner is refused with the API's sentence", (tester) async {
      final page = await _pumpPage(tester, {'POST /groups/$_fh/leave': (_) => _refusal('last-owner-409.json')});
      final owner = _json.summary(groupsMap('group-owner-private.json'));
      final done = leaveGroupFlow(page.context, owner);
      await tester.pumpAndSettle();
      await tester.tap(_key('li-dialog-confirm'));
      await settleGroups(tester);
      expect(await done, isFalse);
      expect(
        _toast('This group would be left with no owner. Make another member an owner first, or delete the group.'),
        findsOneWidget,
      );
      expect(events, isEmpty);
    });

    testWidgets('the toast shows over whatever page is on top when the answer comes', (tester) async {
      final answer = Completer<void>();
      var withdrawn = false;
      final page = await _pumpPage(tester, {
        'GET /groups/mine': (_) => withdrawn ? _mineWithout(_pune) : groupsFixture('groups-mine.json'),
        'POST /groups/$_pune/leave': (_) async {
          await answer.future;
          withdrawn = true;
          return groupsWritten('leave.json');
        },
      }, prepare: (groups, _) => groups.loadMine());
      late BuildContext pushed;
      unawaited(
        GroupsScope.push<void>(page.context, (context) {
          pushed = context;
          return const Scaffold(body: SizedBox.expand());
        }),
      );
      await tester.pumpAndSettle();
      final done = withdrawRequestFlow(pushed, page.groups.requested.single);
      await tester.pumpAndSettle();
      await tester.tap(_key('li-dialog-confirm'));
      await tester.pump();
      // The reader goes back while the answer is on its way: the page that asked is gone when it comes.
      Navigator.of(page.context).pop();
      await tester.pumpAndSettle();
      expect(pushed.mounted, isFalse);
      answer.complete();
      await settleGroups(tester);
      expect(await done, isTrue);
      expect(page.groups.requested, isEmpty);
      expect(_toast('Request withdrawn.'), findsOneWidget);
    });

    testWidgets('a flow handed the page it was drawn from does nothing once a read since gives another standing', (
      tester,
    ) async {
      // The more sheet and the top card hand the flow the page they were drawn from. A read that answered after it was
      // drawn and says the managers let the reader in (withdrawing would be leaving), or that a manager removed them
      // (there is nothing to leave), asks nothing, sends nothing and says nothing.
      var file = 'group-requested-public.json';
      final page = await _pumpPage(tester, {
        'GET /groups/$_pune': (_) => groupsFixture(file),
        'POST /groups/$_pune/leave': (_) => groupsWritten('leave.json'),
      }, prepare: (groups, _) => groups.loadGroup(_pune));
      final requested = page.groups.viewOf(_pune).group!;
      file = 'group-member-public.json';
      await tester.runAsync(() => page.groups.loadGroup(_pune, quietly: true));
      final withdrawn = withdrawRequestFlow(page.context, requested);
      await tester.pumpAndSettle();
      expect(find.text('Withdraw your request?'), findsNothing);
      expect(await withdrawn, isFalse);
      final member = page.groups.viewOf(_pune).group!;
      file = 'group-outsider-public.json';
      await tester.runAsync(() => page.groups.loadGroup(_pune, quietly: true));
      final left = leaveGroupFlow(page.context, member);
      await tester.pumpAndSettle();
      expect(find.text('Leave Pune Site Heads (preview)?'), findsNothing);
      expect(await left, isFalse);
      expect(page.api.count('POST /groups/$_pune/leave'), 0);
      expect(find.byKey(const ValueKey('li-toast')), findsNothing);
      // A read since that gives the same standing changes nothing: the question, then the call.
      file = 'group-requested-public.json';
      await tester.runAsync(() => page.groups.loadGroup(_pune, quietly: true));
      final drawn = page.groups.viewOf(_pune).group!;
      await tester.runAsync(() => page.groups.loadGroup(_pune, quietly: true));
      expect(page.groups.viewOf(_pune).group, isNot(same(drawn)));
      final again = withdrawRequestFlow(page.context, drawn);
      await tester.pumpAndSettle();
      expect(find.text('Withdraw your request?'), findsOneWidget);
      await tester.tap(_key('li-dialog-confirm'));
      await settleGroups(tester);
      expect(await again, isTrue);
      expect(page.api.count('POST /groups/$_pune/leave'), 1);
    });
  });

  group('GroupJoinPill', () {
    Future<_Page> pumpPill(
      WidgetTester tester,
      GroupSummary group, {
      GroupPillLook look = GroupPillLook.discover,
      double? width,
      Map<String, ApiHandler> routes = const {},
    }) => _pumpPage(
      tester,
      routes,
      body: (_) => Center(
        child: GroupJoinPill(group: group, look: look, width: width),
      ),
    );

    testWidgets('each standing in each look: its words, outline and glyph', (tester) async {
      final none = _json.summary(_aiCard);
      final cases = <(GroupSummary, GroupPillLook, String, LiPillLook, LiGlyph?, String)>[
        (none, GroupPillLook.discover, 'Join', LiPillLook.primary, null, 'Join AI Development Group group'),
        (none, GroupPillLook.search, 'Join', LiPillLook.primary, null, 'Join AI Development Group group'),
        (none, GroupPillLook.secondary, 'Join', LiPillLook.secondary, LiGlyph.plus, 'Join AI Development Group group'),
        for (final look in GroupPillLook.values) ...[
          (
            none.copyWith(viewerStatus: GroupStanding.requested),
            look,
            'Requested',
            LiPillLook.secondary,
            LiGlyph.clock,
            'Requested to join AI Development Group',
          ),
          (
            none.copyWith(viewerStatus: GroupStanding.active, viewerRole: GroupRole.member),
            look,
            'Joined',
            LiPillLook.secondary,
            LiGlyph.check,
            'Joined AI Development Group',
          ),
          (
            none.copyWith(viewerStatus: GroupStanding.invited),
            look,
            'Accept',
            LiPillLook.primary,
            null,
            'Accept the invitation to join AI Development Group',
          ),
        ],
      ];
      for (final (group, look, label, pillLook, glyph, semantics) in cases) {
        await pumpPill(tester, group, look: look, width: LiLook.groupPillHalf);
        final pill = _pill(tester, _ai);
        final what = '${group.viewerStatus} as $look';
        expect(pill.label, label, reason: what);
        expect(pill.look, pillLook, reason: what);
        expect(pill.glyph, glyph, reason: what);
        expect(pill.semanticLabel, semantics, reason: what);
        // The suggested-group row's pill is LinkedIn's 88 dp for "+ Join" alone: with a standing it hugs its words,
        // or "Joined" and "Requested" would be cut to "Join…" and "Req…" (§2.2.4 item 4).
        final hugs = look == GroupPillLook.secondary && group.viewerStatus != null;
        expect(pill.width, hugs ? isNull : LiLook.groupPillHalf, reason: what);
        expect(pill.enabled, isTrue, reason: what);
      }
    });

    testWidgets(
      "a search hit read since the managers let the reader in: the page held is read again, the pill follows",
      (tester) async {
        // The page held says the request still waits; the hit, read later, says the reader is in. The pill asks the
        // server once and then says "Joined", whose tap is the leave dialog, never the withdraw one.
        var file = 'group-requested-public.json';
        final page = await _pumpPage(
          tester,
          {'GET /groups/$_pune': (_) => groupsFixture(file)},
          prepare: (groups, _) async {
            await groups.loadGroup(_pune);
            file = 'group-member-public.json';
          },
          body: (_) => Center(
            child: GroupJoinPill(
              group: _punePlain.copyWith(viewerStatus: GroupStanding.active, viewerRole: GroupRole.member),
              look: GroupPillLook.search,
            ),
          ),
        );
        await settleGroups(tester);
        expect(page.api.count('GET /groups/$_pune'), 2);
        expect(_pill(tester, _pune).label, 'Joined');
        await tester.tap(_key('group-pill:$_pune'));
        await tester.pumpAndSettle();
        expect(find.text('Withdraw your request?'), findsNothing);
        expect(find.text('Leave Pune Site Heads (preview)?'), findsOneWidget);
        await tester.tap(_key('li-dialog-cancel'));
        await settleGroups(tester);
        expect(page.api.count('POST /groups/$_pune/leave'), 0);
      },
    );

    testWidgets('a hit and a page that keep disagreeing are read once, not in a loop', (tester) async {
      final page = await _pumpPage(
        tester,
        {'GET /groups/$_pune': (_) => groupsFixture('group-requested-public.json')},
        prepare: (groups, _) => groups.loadGroup(_pune),
        body: (_) => Center(
          child: GroupJoinPill(
            group: _punePlain.copyWith(viewerStatus: GroupStanding.active, viewerRole: GroupRole.member),
            look: GroupPillLook.search,
          ),
        ),
      );
      for (var i = 0; i < 3; i++) {
        await settleGroups(tester);
      }
      expect(page.api.count('GET /groups/$_pune'), 2);
      expect(_pill(tester, _pune).label, 'Requested', reason: "the page's word, read fresh");
    });

    testWidgets('while its call is on its way the pill keeps a second tap: the row around it does not open', (
      tester,
    ) async {
      // A search hit's row (`HitRow`, search_widgets.dart) and a suggested group's row both hold the pill inside the
      // row's own InkWell, which opens the group.
      final answer = Completer<void>();
      var opened = 0;
      final page = await _pumpPage(
        tester,
        {
          'POST /groups/$_ai/join': (_) async {
            await answer.future;
            return _aiJoined;
          },
        },
        body: (_) => Align(
          alignment: Alignment.topCenter,
          child: InkWell(
            onTap: () => opened++,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  const Expanded(child: Text('AI Development Group')),
                  GroupJoinPill(group: _json.summary(_aiCard), look: GroupPillLook.search),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.tap(_key('group-pill:$_ai'));
      await tester.pump();
      expect(page.groups.busy(_ai), isTrue);
      await tester.tap(_key('group-pill:$_ai'));
      await tester.pump();
      expect(opened, 0, reason: "the pill's second tap is its own");
      answer.complete();
      await settleGroups(tester);
      expect(opened, 0);
      expect(page.api.count('POST /groups/$_ai/join'), 1);
      expect(_toast('Group successfully joined.'), findsOneWidget);
      // Once answered, a tap on the row still opens it.
      await tester.tap(find.text('AI Development Group'));
      await tester.pump();
      expect(opened, 1);
    });

    testWidgets('a dialog about a standing a fresher read has since changed sends nothing', (tester) async {
      // The pill said "Requested" from the page held; while its dialog was open a read said the managers had let the
      // reader in. Withdrawing now would be leaving.
      var file = 'group-requested-public.json';
      final page = await _pumpPage(
        tester,
        {
          'GET /groups/$_pune': (_) => groupsFixture(file),
          'POST /groups/$_pune/leave': (_) => groupsWritten('leave.json'),
        },
        prepare: (groups, _) => groups.loadGroup(_pune),
        body: (_) => Center(
          child: GroupJoinPill(
            group: _punePlain.copyWith(viewerStatus: GroupStanding.requested),
            look: GroupPillLook.search,
          ),
        ),
      );
      expect(_pill(tester, _pune).label, 'Requested');
      await tester.tap(_key('group-pill:$_pune'));
      await tester.pumpAndSettle();
      expect(find.text('Withdraw your request?'), findsOneWidget);
      file = 'group-member-public.json';
      await tester.runAsync(() => page.groups.loadGroup(_pune, quietly: true));
      await tester.tap(_key('li-dialog-confirm'));
      await settleGroups(tester);
      expect(page.api.count('POST /groups/$_pune/leave'), 0);
      expect(find.byKey(const ValueKey('li-toast')), findsNothing);
      expect(_pill(tester, _pune).label, 'Joined');
    });

    testWidgets('with no width the pill hugs its words', (tester) async {
      await pumpPill(tester, _json.summary(_aiCard), look: GroupPillLook.secondary);
      expect(_pill(tester, _ai).width, isNull);
    });

    testWidgets('Join runs the join and the pill reads Joined, disabled with its words kept while it waits', (
      tester,
    ) async {
      final answer = Completer<void>();
      final page = await pumpPill(
        tester,
        _json.summary(_aiCard),
        routes: {
          'POST /groups/$_ai/join': (_) async {
            await answer.future;
            return _aiJoined;
          },
        },
      );
      await tester.tap(_key('group-pill:$_ai'));
      await tester.pump();
      expect(_pill(tester, _ai).label, 'Join');
      expect(_pill(tester, _ai).enabled, isFalse);
      answer.complete();
      await settleGroups(tester);
      expect(page.api.count('POST /groups/$_ai/join'), 1);
      // The card it was drawn from still says no standing (a search hit): the pill reads the session's answer.
      expect(_pill(tester, _ai).label, 'Joined');
      expect(_pill(tester, _ai).enabled, isTrue);
      expect(_toast('Group successfully joined.'), findsOneWidget);
    });

    testWidgets('Joined leaves after the dialog; Requested withdraws after its dialog', (tester) async {
      final page = await pumpPill(
        tester,
        _json.summary(_aiCard).copyWith(viewerStatus: GroupStanding.active, viewerRole: GroupRole.member),
        routes: {'POST /groups/$_ai/leave': (_) => _aiLeft},
      );
      await tester.tap(_key('group-pill:$_ai'));
      await tester.pumpAndSettle();
      expect(find.text('Leave AI Development Group?'), findsOneWidget);
      await tester.tap(_key('li-dialog-confirm'));
      await settleGroups(tester);
      expect(page.api.count('POST /groups/$_ai/leave'), 1);
      expect(_pill(tester, _ai).label, 'Join');
      expect(_toast('You have left the group.'), findsOneWidget);

      final requested = await pumpPill(
        tester,
        _punePlain.copyWith(viewerStatus: GroupStanding.requested),
        routes: {'POST /groups/$_pune/leave': (_) => groupsWritten('leave.json')},
      );
      await tester.tap(_key('group-pill:$_pune'));
      await tester.pumpAndSettle();
      expect(find.text('Withdraw your request?'), findsOneWidget);
      await tester.tap(_key('li-dialog-confirm'));
      await settleGroups(tester);
      expect(requested.api.count('POST /groups/$_pune/leave'), 1);
      expect(_pill(tester, _pune).label, 'Join');
      expect(_toast('Request withdrawn.'), findsOneWidget);
    });

    testWidgets('Accept joins with no note asked, as a list does', (tester) async {
      final page = await pumpPill(
        tester,
        _invitedFh,
        routes: {
          'POST /groups/$_fh/join': (_) => groupsWritten('join-joined.json'),
          'GET /notifications': (_) => groupsWritten('notifications-welcome.json'),
        },
      );
      await tester.tap(_key('group-pill:$_fh'));
      await settleGroups(tester);
      expect(find.byKey(const ValueKey('group-join-note')), findsNothing);
      expect(page.api.last('POST /groups/$_fh/join').json, isEmpty);
      expect((page.nav.of('welcome').single! as dynamic).openGroupAfter, isTrue);
      expect(_pill(tester, _fh).label, 'Joined');
    });
  });

  group('the bell sheet', () {
    Future<_Page> pumpMember(WidgetTester tester, Map<String, ApiHandler> routes) => _pumpPage(tester, {
      'GET /groups/$_pune': (_) => groupsFixture('group-member-public.json'),
      ...routes,
    }, prepare: (groups, _) => groups.loadGroup(_pune));

    testWidgets("LinkedIn's sheet with ICR's two choices, the bell's own chosen; Off sends it, closes, says so", (
      tester,
    ) async {
      final page = await pumpMember(tester, {
        'PUT /groups/$_pune/notifications': (_) => groupsWritten('bell-off.json'),
      });
      unawaited(showGroupBellSheet(page.context, _pune));
      await tester.pumpAndSettle();
      expect(_key('group-bell-sheet'), findsOneWidget);
      expect(find.text('Manage notifications about Pune Site Heads (preview)'), findsOneWidget);
      final all = tester.widget<GroupChoiceRow>(_key('group-bell:all'));
      final off = tester.widget<GroupChoiceRow>(_key('group-bell:off'));
      expect(
        (all.label, all.sub, all.glyph, all.selected),
        ('All', 'Be told when someone posts in this group.', LiGlyph.bellRinging, true),
      );
      expect(
        (off.label, off.sub, off.glyph, off.selected),
        ('Off', 'No notifications about new posts.', LiGlyph.bellOff, false),
      );
      expect(find.text('Most relevant'), findsNothing, reason: 'decision 9');
      expect(page.api.count('GET /groups/$_pune'), 1, reason: 'the page already read it');

      await tester.tap(_key('group-bell:off'));
      await settleGroups(tester);
      expect(page.api.last('PUT /groups/$_pune/notifications').json, {'posts': false});
      expect(_key('group-bell-sheet'), findsNothing);
      expect(_toast('You will no longer be told of new posts in this group.'), findsOneWidget);
      expect(page.groups.viewOf(_pune).group!.viewer.postNotices, isFalse, reason: 'the bell follows');
    });

    testWidgets('All sends posts true; the chosen choice only closes the sheet', (tester) async {
      final page = await pumpMember(tester, {'PUT /groups/$_pune/notifications': (_) => groupsWritten('bell-on.json')});
      unawaited(showGroupBellSheet(page.context, _pune));
      await tester.pumpAndSettle();
      await tester.tap(_key('group-bell:all'));
      await settleGroups(tester);
      expect(_key('group-bell-sheet'), findsNothing);
      expect(page.api.count('PUT /groups/$_pune/notifications'), 0);
      expect(find.byKey(const ValueKey('li-toast')), findsNothing);

      // Off on the page, then All from the sheet.
      page.api.routes['PUT /groups/$_pune/notifications'] = (_) => groupsWritten('bell-off.json');
      await tester.runAsync(() => page.groups.setPostNotices(page.groups.viewOf(_pune).group!, false));
      page.api.routes['PUT /groups/$_pune/notifications'] = (_) => groupsWritten('bell-on.json');
      unawaited(showGroupBellSheet(page.context, _pune));
      await tester.pumpAndSettle();
      expect(tester.widget<GroupChoiceRow>(_key('group-bell:off')).selected, isTrue);
      await tester.tap(_key('group-bell:all'));
      await settleGroups(tester);
      expect(page.api.last('PUT /groups/$_pune/notifications').json, {'posts': true});
      expect(_toast('You will be told of new posts in this group.'), findsOneWidget);
      expect(page.groups.viewOf(_pune).group!.viewer.postNotices, isTrue);
    });

    testWidgets("a refusal keeps the sheet open and says the API's sentence", (tester) async {
      const sentence = 'Only members of this group can do that. Join the group first.';
      final page = await pumpMember(tester, {
        'PUT /groups/$_pune/notifications': (_) => ApiReply.refusal(403, sentence, code: 'GROUP.NOT_MEMBER'),
      });
      unawaited(showGroupBellSheet(page.context, _pune));
      await tester.pumpAndSettle();
      await tester.tap(_key('group-bell:off'));
      await settleGroups(tester);
      expect(_key('group-bell-sheet'), findsOneWidget);
      expect(_toast(sentence), findsOneWidget);
      expect(tester.widget<GroupChoiceRow>(_key('group-bell:all')).selected, isTrue, reason: 'nothing optimistic');
    });

    testWidgets("from a list's row the group is read first, a spinner row until it answers", (tester) async {
      final answer = Completer<void>();
      final page = await _pumpPage(tester, {
        'GET /groups/mine': (_) => groupsFixture('groups-mine.json'),
        'GET /groups/$_fh': (_) async {
          await answer.future;
          return groupsFixture('group-member-private-postsheld.json');
        },
      }, prepare: (groups, _) => groups.loadMine());
      unawaited(showGroupBellSheet(page.context, _fh));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Manage notifications about Facility Heads Bengaluru'), findsOneWidget);
      expect(find.descendant(of: _key('group-bell-sheet'), matching: _key('li-spinner')), findsOneWidget);
      expect(_key('group-bell:all'), findsNothing);
      answer.complete();
      await settleGroups(tester);
      expect(page.api.count('GET /groups/$_fh'), 1);
      expect(_key('li-spinner'), findsNothing);
      expect(tester.widget<GroupChoiceRow>(_key('group-bell:all')).selected, isTrue);
    });

    testWidgets("from a My groups row the group is read again even when its page was read: the server's choice", (
      tester,
    ) async {
      // The page was read earlier with the bell on; it was turned off on the website since. The row's sheet reads the
      // group first (§2.9.2), so "All" is no longer drawn as chosen and tapping it sends the PUT.
      Completer<void>? gate;
      var notices = true;
      final page = await _pumpPage(tester, {
        'GET /groups/$_pune': (_) async {
          final waiting = gate;
          if (waiting != null) await waiting.future;
          final member = groupsMap('group-member-public.json');
          return {
            ...member,
            'viewer': {...member['viewer'] as Map<String, dynamic>, 'postNotices': notices},
          };
        },
        'PUT /groups/$_pune/notifications': (_) => groupsWritten('bell-on.json'),
      }, prepare: (groups, _) => groups.loadGroup(_pune));
      expect(page.groups.viewOf(_pune).group!.viewer.postNotices, isTrue);
      notices = false;
      gate = Completer<void>();
      unawaited(showGroupRowSheet(page.context, _json.summary(groupsMap('group-member-public.json'))));
      await tester.pumpAndSettle();
      await tester.tap(_key('group-sheet-row:notifications'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(page.api.count('GET /groups/$_pune'), 2);
      expect(find.descendant(of: _key('group-bell-sheet'), matching: _key('li-spinner')), findsOneWidget);
      expect(_key('group-bell:all'), findsNothing, reason: 'the choice held is not drawn until the read answers');
      gate.complete();
      await settleGroups(tester);
      expect(tester.widget<GroupChoiceRow>(_key('group-bell:off')).selected, isTrue);
      await tester.tap(_key('group-bell:all'));
      await settleGroups(tester);
      expect(page.api.last('PUT /groups/$_pune/notifications').json, {'posts': true});
      expect(_toast('You will be told of new posts in this group.'), findsOneWidget);
    });

    testWidgets("a failed read says the API's sentence with Try again; a group that is gone says so", (tester) async {
      var fail = true;
      final page = await _pumpPage(tester, {
        'GET /groups/$_fh': (_) =>
            fail ? ApiReply.refusal(500, 'The server is busy.') : groupsFixture('group-member-private-postsheld.json'),
        'GET /groups/gone': (_) => ApiReply.refusal(404, 'Group not found', code: 'GROUP.NOT_FOUND'),
      });
      unawaited(showGroupBellSheet(page.context, _fh));
      await settleGroups(tester);
      expect(find.text('The server is busy.'), findsOneWidget);
      fail = false;
      await tester.tap(_key('group-bell-retry'));
      await settleGroups(tester);
      expect(tester.widget<GroupChoiceRow>(_key('group-bell:all')).selected, isTrue);
      expect(page.api.count('GET /groups/$_fh'), 2);

      Navigator.of(page.context).pop();
      await tester.pumpAndSettle();
      unawaited(showGroupBellSheet(page.context, 'gone'));
      await settleGroups(tester);
      expect(find.text('This group is not available'), findsOneWidget);
      expect(_key('group-bell-retry'), findsNothing);
    });
  });

  group('the share sheet', () {
    GroupSummary pune() => _json.summary(groupsMap('group-member-public.json'));

    testWidgets("four ways, in LinkedIn's order, each closing the sheet first", (tester) async {
      final page = await _pumpPage(tester, const {});
      final group = pune();
      final address = '${AppConfig.siteUrl}/groups/$_pune';
      expect(group.address.toString(), address);

      Future<void> choose(String row) async {
        unawaited(showGroupShareSheet(page.context, group));
        await tester.pumpAndSettle();
        await tester.tap(_key('group-share:$row'));
        await tester.pumpAndSettle();
        expect(_key('group-share-sheet'), findsNothing);
      }

      unawaited(showGroupShareSheet(page.context, group));
      await tester.pumpAndSettle();
      final rows = tester.widgetList<GroupSheetRow>(
        find.descendant(of: _key('group-share-sheet'), matching: find.byType(GroupSheetRow)),
      );
      expect(
        [for (final r in rows) (r.key, r.glyph, r.label)],
        [
          (const ValueKey('group-share:post'), LiGlyph.edit, 'Share in a post'),
          (const ValueKey('group-share:message'), LiGlyph.send, 'Send in a private message'),
          (const ValueKey('group-share:via'), LiGlyph.share, 'Share via…'),
          (const ValueKey('group-share:copy'), LiGlyph.link, 'Copy link'),
        ],
      );
      Navigator.of(page.context).pop();
      await tester.pumpAndSettle();

      await choose('post');
      expect(page.nav.of('shareInPost'), ['Pune Site Heads (preview)\n$address']);
      await choose('message');
      expect(page.nav.of('message'), [address]);
      await choose('via');
      expect(page.links.of('share'), [address]);
      await choose('copy');
      await settleGroups(tester);
      expect(page.links.of('copy'), ['$address?utm_source=share_via&utm_medium=copy_link&utm_content=group']);
      expect(_toast('Link copied to the clipboard.'), findsOneWidget);
    });

    testWidgets('a link that cannot be copied says so', (tester) async {
      final page = await _pumpPage(
        tester,
        const {},
        timelineNav: TimelineNav.app(copyLink: (context, link) async => throw StateError('no clipboard')),
      );
      unawaited(showGroupShareSheet(page.context, pune()));
      await tester.pumpAndSettle();
      await tester.tap(_key('group-share:copy'));
      await settleGroups(tester);
      expect(_toast('The link could not be copied.'), findsOneWidget);
    });

    testWidgets('a private unlisted group, for its members too, offers Share via and Copy link alone', (tester) async {
      final page = await _pumpPage(tester, const {});
      final outsider = _json.summary(groupsWritten('group-unlisted-outsider.json') as Map<String, dynamic>);
      final member = outsider.copyWith(viewerStatus: GroupStanding.active, viewerRole: GroupRole.member);
      for (final group in [outsider, member]) {
        unawaited(showGroupShareSheet(page.context, group));
        await tester.pumpAndSettle();
        final rows = tester.widgetList<GroupSheetRow>(
          find.descendant(of: _key('group-share-sheet'), matching: find.byType(GroupSheetRow)),
        );
        expect([for (final r in rows) r.label], ['Share via…', 'Copy link'], reason: '${group.viewerStatus}');
        Navigator.of(page.context).pop();
        await tester.pumpAndSettle();
      }
    });
  });

  group("Home's Groups you may like (settlement S2)", () {
    testWidgets('a suggestion joins, leaves and withdraws through the flows, and its row follows', (tester) async {
      final page = await _pumpPage(
        tester,
        {
          'GET /groups/suggestions': (_) => groupsFixture('suggestions.json'),
          'POST /groups/$_ai/join': (_) => _aiJoined,
          'POST /groups/$_ai/leave': (_) => _aiLeft,
          'POST /groups/$_pune/join': (_) => groupsWritten('join-requested.json'),
          'POST /groups/$_pune/leave': (_) => groupsWritten('leave.json'),
        },
        prepare: (_, timeline) async {
          await timeline.refresh();
          await settleGroupsAsync();
        },
      );
      GroupJoinState stateOf(String slug) => page.timeline.groups.firstWhere((g) => g.slug == slug).state;
      GroupSummary summaryOf(String slug) =>
          GroupSummary.fromSuggestion(page.timeline.groups.firstWhere((g) => g.slug == slug));
      expect(stateOf(_ai), GroupJoinState.none);

      // Join: the groups feature's call (not the timeline's), its toast, and Home's row reads Joined.
      expect(await _run(tester, () => joinGroupFlow(page.context, summaryOf(_ai), fromList: true)), isNotNull);
      expect(page.api.count('POST /groups/$_ai/join'), 1);
      expect(_toast('Group successfully joined.'), findsOneWidget);
      expect(stateOf(_ai), GroupJoinState.joined);

      // Leave: LinkedIn's dialog (not the module's own sentences), then the row reads Join again.
      final left = leaveGroupFlow(page.context, summaryOf(_ai));
      await tester.pumpAndSettle();
      expect(find.text('Leave AI Development Group?'), findsOneWidget);
      await tester.tap(_key('li-dialog-confirm'));
      await settleGroups(tester);
      expect(await left, isTrue);
      expect(stateOf(_ai), GroupJoinState.none);

      // A group whose managers decide: the note, Requested, then the request withdrawn.
      final asked = joinGroupFlow(page.context, summaryOf(_pune), fromList: true);
      await tester.pumpAndSettle();
      await tester.tap(_key('group-join-send'));
      await settleGroups(tester);
      expect(await asked, GroupJoinOutcome.requested);
      expect(stateOf(_pune), GroupJoinState.requested);
      final withdrawn = withdrawRequestFlow(page.context, summaryOf(_pune));
      await tester.pumpAndSettle();
      await tester.tap(_key('li-dialog-confirm'));
      await settleGroups(tester);
      expect(await withdrawn, isTrue);
      expect(stateOf(_pune), GroupJoinState.none);
      expect(
        [for (final e in events) (e.slug, e.standing, e.source)],
        [
          (_ai, GroupStanding.active, GroupEventSource.groups),
          (_ai, null, GroupEventSource.groups),
          (_pune, GroupStanding.requested, GroupEventSource.groups),
          (_pune, null, GroupEventSource.groups),
        ],
      );
    });
  });
}

/// Runs [flow] and lets its answers arrive.
Future<T> _run<T>(WidgetTester tester, Future<T> Function() flow) async {
  final running = flow();
  await settleGroups(tester);
  return running;
}
