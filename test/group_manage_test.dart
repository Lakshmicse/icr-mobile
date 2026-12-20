/// Manage group (GROUPS.md §2.13), its pending posts and "Review new posts" (§2.14) and the delete dialog: every row's
/// call and what the page shows after the answer, on the real controllers over one fake API (settlement S5).
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/features/feed/feed_models.dart';
import 'package:icr_mobile/features/groups/data/group_models.dart';
import 'package:icr_mobile/features/groups/groups_controller.dart';
import 'package:icr_mobile/features/groups/groups_scope.dart';
import 'package:icr_mobile/features/groups/manage/held_posts_controller.dart';
import 'package:icr_mobile/features/groups/manage/manage_kit.dart';
import 'package:icr_mobile/features/groups/manage/manage_screen.dart';
import 'package:icr_mobile/features/groups/manage/pending_posts_screen.dart';
import 'package:icr_mobile/features/timeline/card/post_media.dart' show PostVideoTile;
import 'package:icr_mobile/features/timeline/card/video_frame.dart' show VideoFrames;
import 'package:video_player/video_player.dart' show VideoPlayerController;

import 'helpers/account_harness.dart';
import 'helpers/groups_harness.dart';
import 'helpers/paged_rows.dart';

const _fh = facilityHeadsSlug;
const _group = 'GET /groups/$_fh';
const _held = 'GET /groups/$_fh/held-posts';

/// The owner's page of the private group (`group-owner-private.json`) with [patch] laid over it.
Map<String, Object?> _owner([Map<String, Object?> patch = const {}]) => {
  ...groupsMap('group-owner-private.json'),
  ...patch,
};

/// The app around a home page; [home] is set to its context.
class _App {
  _App(this.api) : spy = GroupsNavSpy();

  final FakeApi api;
  final GroupsNavSpy spy;
  late final GroupsController groups;
  late BuildContext home;

  Future<void> pump(WidgetTester tester) async {
    final timeline = groupsTimelineController(api);
    groups = groupsControllerOn(api, timeline: timeline);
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
      ),
    );
  }
}

/// A stand-in for the group's own page (the page builder's), carrying its website path as `GroupsScope.push` gives it.
Future<BuildContext> _pushGroupPage(WidgetTester tester, BuildContext from) async {
  unawaited(GroupsScope.push<void>(from, (_) => const Text('the group page'), place: '/groups/$_fh'));
  await tester.pumpAndSettle();
  return tester.element(find.text('the group page'));
}

Future<void> _openManage(WidgetTester tester, BuildContext from, {GroupManageSection? section}) async {
  unawaited(openGroupManage(from, _fh, section: section));
  await settleGroups(tester);
}

Future<void> _tapRow(WidgetTester tester, String id) async {
  final row = find.byKey(ValueKey('manage-row:$id'));
  await tester.scrollUntilVisible(row, 120, scrollable: find.byType(Scrollable).last);
  // Wholly on screen.
  await tester.ensureVisible(row);
  await tester.pumpAndSettle();
  await tester.tap(row);
  await settleGroups(tester);
}

/// The top page's back button (the kit's toolbar, not a Material `BackButton`).
Future<void> _back(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('li-toolbar-back')).last);
  await settleGroups(tester);
}

/// A video player that reads nothing (a test has no player): the tile keeps its dark picture.
class _NoVideo extends VideoPlayerController {
  _NoVideo(super.url) : super.networkUrl();

  @override
  Future<void> initialize() async => throw Exception('no video in a test');
}

/// The queue of [ids] held on the server, each decision taking its post out at once (and answering once [answer]
/// completes, when one is given).
Map<String, ApiHandler> _queueOn(PagedRows server, {Future<void>? answer}) => {
  _group: (_) => _owner(),
  _held: server.page,
  for (final id in server.ids) ...{
    'POST /groups/$_fh/held-posts/$id/release': (_) async {
      server.remove(id);
      if (answer != null) await answer;
      return groupsWritten('release.json');
    },
    'POST /groups/$_fh/held-posts/$id/reject': (_) async {
      server.remove(id);
      if (answer != null) await answer;
      return groupsWritten('reject.json');
    },
  },
};

/// Asks for the queue's next page until it has none.
Future<void> _readQueue(HeldPostsController queue) async {
  for (var i = 0; i < 20 && queue.hasMore; i++) {
    await queue.loadMore();
  }
}

List<String> _heldIds(HeldPostsController queue) => [for (final p in queue.posts) p.id];

void main() {
  group('Manage group', () {
    testWidgets('reads the group fresh and draws its four cards with the counts and settings', (tester) async {
      final api = groupsApi({_group: (_) => _owner()});
      final app = _App(api);
      await app.pump(tester);
      await _openManage(tester, app.home);

      expect(api.count(_group), 1);
      expect(find.byKey(const ValueKey('manage-page')), findsOneWidget);
      expect(find.text('Manage group'), findsOneWidget);
      for (final title in ['Membership', 'Content', 'Analytics']) {
        expect(find.text(title), findsOneWidget);
      }
      // Members with the member count, Requests with the requests waiting; nothing held, so no count on Pending.
      Finder inRow(String id, String text) =>
          find.descendant(of: find.byKey(ValueKey('manage-row:$id')), matching: find.text(text));
      expect(inRow('members', 'Members'), findsOneWidget);
      expect(inRow('members', '5'), findsOneWidget);
      expect(inRow('requests', '1'), findsOneWidget);
      expect(inRow('pending', 'Pending posts'), findsOneWidget);
      expect(
        find.descendant(of: find.byKey(const ValueKey('manage-row:pending')), matching: find.text('0')),
        findsNothing,
      );
      expect(inRow('review', 'On'), findsOneWidget);
      for (final id in ['admins', 'invited', 'blocked', 'growth', 'engagement']) {
        expect(find.byKey(ValueKey('manage-row:$id')), findsOneWidget);
      }
      final settings = find.byKey(const ValueKey('manage-row:delete'));
      await tester.scrollUntilVisible(settings, 120, scrollable: find.byType(Scrollable).last);
      expect(find.text('Settings'), findsOneWidget);
      expect(inRow('edit', 'Edit group'), findsOneWidget);
      expect(inRow('join-rules', 'Automatic member approval'), findsOneWidget);
      expect(inRow('join-rules', 'Select members who can join this group without admin approval.'), findsOneWidget);
      expect(inRow('welcome-note', 'Off'), findsOneWidget);
      expect(inRow('delete', 'Delete this group'), findsOneWidget);
    });

    testWidgets("the approval row says each setting's sentence; the welcome note row reads On with a note", (
      tester,
    ) async {
      const rules = 'ANYONE';
      final api = groupsApi({
        _group: (_) => _owner({
          'joinApproval': rules,
          'joinRules': {...(groupsMap('group-owner-private.json')['joinRules'] as Map), 'approval': rules},
          'welcomeNote': 'Welcome! Say hello.',
        }),
      });
      final app = _App(api);
      await app.pump(tester);
      await _openManage(tester, app.home);
      final row = find.byKey(const ValueKey('manage-row:join-rules'));
      await tester.scrollUntilVisible(row, 120, scrollable: find.byType(Scrollable).last);
      expect(
        find.descendant(
          of: row,
          matching: find.text('People join as soon as they press Join, if they pass the profile limits you set.'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(of: find.byKey(const ValueKey('manage-row:welcome-note')), matching: find.text('On')),
        findsOneWidget,
      );
      expect(
        joinApprovalLine(GroupJoinApproval.criteria),
        'People who match your industries, job titles or skills join at once. Everyone else asks to join.',
      );
    });

    testWidgets('a manager has no "Delete this group"; staff who are not members have it', (tester) async {
      var fixture = 'group-manager-private.json';
      final api = groupsApi({_group: (_) => groupsFixture(fixture)});
      final app = _App(api);
      await app.pump(tester);
      await _openManage(tester, app.home);
      final edit = find.byKey(const ValueKey('manage-row:welcome-note'));
      await tester.scrollUntilVisible(edit, 120, scrollable: find.byType(Scrollable).last);
      expect(find.byKey(const ValueKey('manage-row:delete')), findsNothing);

      fixture = 'group-staff-private.json';
      await _back(tester);
      await tester.pumpAndSettle();
      await _openManage(tester, app.home);
      final delete = find.byKey(const ValueKey('manage-row:delete'));
      await tester.scrollUntilVisible(delete, 120, scrollable: find.byType(Scrollable).last);
      expect(delete, findsOneWidget);
    });

    testWidgets('a reader who may not manage gets "Only the people who run this group can manage it"', (tester) async {
      final api = groupsApi({_group: (_) => groupsFixture('group-member-private-postsheld.json')});
      final app = _App(api);
      await app.pump(tester);
      await _openManage(tester, app.home);

      expect(find.byKey(const ValueKey('manage-not-allowed')), findsOneWidget);
      expect(find.text('Only the people who run this group can manage it'), findsOneWidget);
      expect(find.text('Its owners and managers look after its members, posts and settings.'), findsOneWidget);
      expect(find.byKey(const ValueKey('manage-row:members')), findsNothing);
      // With no page of the group under it, "Go to the group" opens the group's page in Manage's place.
      await tester.tap(find.text('Go to the group'));
      await settleGroups(tester);
      final opened =
          app.spy.of('group').single as ({String slug, GroupSummary? seed, GroupLegacyTab? tab, bool replace});
      expect(opened.slug, _fh);
      expect(opened.replace, isTrue);
    });

    testWidgets('"Go to the group" goes back to the group page when Manage was opened from it', (tester) async {
      final api = groupsApi({_group: (_) => groupsFixture('group-member-private-postsheld.json')});
      final app = _App(api);
      await app.pump(tester);
      final page = await _pushGroupPage(tester, app.home);
      await _openManage(tester, page);
      await tester.tap(find.text('Go to the group'));
      await settleGroups(tester);
      expect(find.byKey(const ValueKey('manage-page')), findsNothing);
      expect(find.text('the group page'), findsOneWidget);
      expect(app.spy.of('group'), isEmpty);
    });

    testWidgets('a 404 is "This group is not available" and "See all groups" opens the Groups page in its place', (
      tester,
    ) async {
      final api = groupsApi({
        _group: (_) => ApiReply(groupsStatus('group-not-found-404.json'), groupsFixture('group-not-found-404.json')),
      });
      final app = _App(api);
      await app.pump(tester);
      await _openManage(tester, app.home);

      expect(find.byKey(const ValueKey('manage-not-found')), findsOneWidget);
      expect(find.text('This group is not available'), findsOneWidget);
      expect(find.text('It may have been removed, or the link may be wrong.'), findsOneWidget);
      await tester.tap(find.text('See all groups'));
      await settleGroups(tester);
      final opened =
          app.spy.of('groups').single as ({GroupsTab tab, String? search, bool showInvitations, bool replace});
      expect(opened.replace, isTrue);
    });

    testWidgets('another failure says the API\'s sentence, and "Try again" reads the group again', (tester) async {
      var fail = true;
      final api = groupsApi({_group: (_) => fail ? ApiReply.refusal(500, 'The server is resting.') : _owner()});
      final app = _App(api);
      await app.pump(tester);
      await _openManage(tester, app.home);
      expect(find.text('The server is resting.'), findsOneWidget);
      fail = false;
      await tester.tap(find.text('Try again'));
      await settleGroups(tester);
      expect(find.byKey(const ValueKey('manage-row:members')), findsOneWidget);
      expect(api.count(_group), 2);
    });

    testWidgets('each Membership row opens its people list, and coming back reads the group again', (tester) async {
      final api = groupsApi({_group: (_) => _owner()});
      final app = _App(api);
      await app.pump(tester);
      await _openManage(tester, app.home);

      final lists = {
        'members': GroupPeopleList.members,
        'admins': GroupPeopleList.admins,
        'requests': GroupPeopleList.requests,
        'invited': GroupPeopleList.invited,
        'blocked': GroupPeopleList.blocked,
      };
      for (final (i, MapEntry(key: id, value: list)) in lists.entries.indexed) {
        await _tapRow(tester, id);
        final opened = app.spy.of('people')[i] as ({String slug, GroupPeopleList list});
        expect(opened.slug, _fh);
        expect(opened.list, list);
        // The spy's page closes at once: the group is read again for its counts.
        expect(api.count(_group), 2 + i);
      }
    });

    testWidgets('Pending posts, Edit group, the approval and the welcome note rows open their pages', (tester) async {
      final api = groupsApi({_group: (_) => _owner()});
      final app = _App(api);
      await app.pump(tester);
      await _openManage(tester, app.home);

      await _tapRow(tester, 'pending');
      expect(app.spy.of('pending'), [_fh]);
      await _tapRow(tester, 'edit');
      expect(app.spy.of('edit'), [_fh]);
      await _tapRow(tester, 'join-rules');
      expect(app.spy.of('joinRules'), [_fh]);
      await _tapRow(tester, 'welcome-note');
      expect(app.spy.of('welcomeEditor'), [_fh]);
      expect(api.count(_group), 5);
    });

    testWidgets('Growth and Engagement open the analytics pages', (tester) async {
      final api = groupsApi({
        _group: (_) => _owner(),
        'GET /groups/$_fh/analytics': (_) => groupsFixture('analytics.json'),
        'GET /groups/$_fh/members/facets': (_) => groupsFixture('members-facets.json'),
      });
      final app = _App(api);
      await app.pump(tester);
      await _openManage(tester, app.home);

      await _tapRow(tester, 'growth');
      expect(find.byKey(const ValueKey('analytics-page:growth')), findsOneWidget);
      expect(api.count('GET /groups/$_fh/analytics'), 1);
      await _back(tester);
      await settleGroups(tester);
      await _tapRow(tester, 'engagement');
      expect(find.byKey(const ValueKey('analytics-page:engagement')), findsOneWidget);
      expect(api.count('GET /groups/$_fh/analytics'), 2);
    });

    testWidgets("a link's or a notice's section opens over Manage once the group is read", (tester) async {
      final api = groupsApi({
        _group: (_) => _owner(),
        'GET /groups/$_fh/analytics': (_) => groupsFixture('analytics.json'),
        'GET /groups/$_fh/members/facets': (_) => groupsFixture('members-facets.json'),
      });
      final app = _App(api);
      await app.pump(tester);

      await _openManage(tester, app.home, section: GroupManageSection.requests);
      expect((app.spy.of('people').single as ({String slug, GroupPeopleList list})).list, GroupPeopleList.requests);
      await _back(tester);
      await tester.pumpAndSettle();

      await _openManage(tester, app.home, section: GroupManageSection.pending);
      expect(app.spy.of('pending'), [_fh]);
      await _back(tester);
      await tester.pumpAndSettle();

      await _openManage(tester, app.home, section: GroupManageSection.analytics);
      expect(find.byKey(const ValueKey('analytics-page:growth')), findsOneWidget);
      await _back(tester);
      await settleGroups(tester);
      expect(find.byKey(const ValueKey('manage-page')), findsOneWidget);
      await _back(tester);
      await tester.pumpAndSettle();

      await _openManage(tester, app.home, section: GroupManageSection.engagement);
      expect(find.byKey(const ValueKey('analytics-page:engagement')), findsOneWidget);
    });

    testWidgets('a section is not opened for a reader who may not manage', (tester) async {
      final api = groupsApi({_group: (_) => groupsFixture('group-member-private-postsheld.json')});
      final app = _App(api);
      await app.pump(tester);
      await _openManage(tester, app.home, section: GroupManageSection.requests);
      expect(app.spy.of('people'), isEmpty);
      expect(find.byKey(const ValueKey('manage-not-allowed')), findsOneWidget);
    });
  });

  group('Review new posts', () {
    testWidgets('the sheet saves the switch with PATCH { postApproval } and says what changed', (tester) async {
      final api = groupsApi({
        _group: (_) => _owner(),
        'PATCH /groups/$_fh': (call) => _owner({'postApproval': call.json['postApproval']}),
      });
      final app = _App(api);
      await app.pump(tester);
      await _openManage(tester, app.home);
      await _tapRow(tester, 'review');

      expect(find.byKey(const ValueKey('review-sheet')), findsOneWidget);
      expect(find.text('Review new posts'), findsNWidgets(2));
      expect(find.text('Require new posts to be reviewed by managers'), findsOneWidget);
      expect(
        find.text(
          "Members' posts wait for an owner or manager before the group sees them. A post nobody answers within 14 "
          'days is removed.',
        ),
        findsOneWidget,
      );
      expect(find.text('Pending posts expire in 14 days from the posting date.'), findsOneWidget);
      // Nothing changed yet: Save waits.
      await tester.tap(find.byKey(const ValueKey('review-save')));
      await settleGroups(tester);
      expect(api.count('PATCH /groups/$_fh'), 0);

      await tester.tap(find.byKey(const ValueKey('review-check')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('review-save')));
      await settleGroups(tester);
      expect(api.last('PATCH /groups/$_fh').json, {'postApproval': false});
      expect(find.byKey(const ValueKey('review-sheet')), findsNothing);
      expect(find.text('New posts now appear in the group at once.'), findsOneWidget);
      expect(
        find.descendant(of: find.byKey(const ValueKey('manage-row:review')), matching: find.text('Off')),
        findsOneWidget,
      );
      // The group's feed is read again when its page comes back.
      expect(app.groups.feedStale(_fh), isTrue);
    });

    testWidgets('turning review on says so; a refusal keeps the sheet and says the API\'s sentence', (tester) async {
      var refuse = true;
      final api = groupsApi({
        _group: (_) => _owner({'postApproval': false}),
        'PATCH /groups/$_fh': (call) => refuse
            ? ApiReply.refusal(403, "Only this group's owners and managers can do that.", code: 'GROUP.NOT_MANAGER')
            : _owner({'postApproval': call.json['postApproval']}),
      });
      final app = _App(api);
      await app.pump(tester);
      await _openManage(tester, app.home);
      await _tapRow(tester, 'review');
      await tester.tap(find.byKey(const ValueKey('review-check')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('review-save')));
      await settleGroups(tester);
      expect(find.text("Only this group's owners and managers can do that."), findsOneWidget);
      expect(find.byKey(const ValueKey('review-sheet')), findsOneWidget);

      // The toast floats over the sheet's foot: closed first.
      await tester.tap(find.byKey(const ValueKey('li-toast-close')));
      await tester.pump();
      refuse = false;
      await tester.tap(find.byKey(const ValueKey('review-save')));
      await settleGroups(tester);
      expect(api.last('PATCH /groups/$_fh').json, {'postApproval': true});
      expect(find.text('New posts will now be reviewed before the group sees them.'), findsOneWidget);
    });
  });

  group('Delete this group', () {
    Future<_App> openDelete(WidgetTester tester, FakeApi api, {bool fromGroupPage = false}) async {
      final app = _App(api);
      await app.pump(tester);
      final from = fromGroupPage ? await _pushGroupPage(tester, app.home) : app.home;
      await _openManage(tester, from);
      await _tapRow(tester, 'delete');
      return app;
    }

    testWidgets('asks first; Cancel sends nothing', (tester) async {
      final api = groupsApi({_group: (_) => _owner(), 'DELETE /groups/$_fh': (_) => groupsWritten('delete.json')});
      await openDelete(tester, api);
      expect(find.byKey(const ValueKey('li-dialog')), findsOneWidget);
      expect(find.text('Delete Facility Heads Bengaluru?'), findsOneWidget);
      expect(
        find.text('The group and its posts will no longer be visible to anyone. This cannot be undone here.'),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('li-dialog-cancel')));
      await settleGroups(tester);
      expect(api.count('DELETE /groups/$_fh'), 0);
      expect(find.byKey(const ValueKey('manage-page')), findsOneWidget);
    });

    testWidgets('with no page of the group under it, the Groups page opens in Manage\'s place', (tester) async {
      final api = groupsApi({_group: (_) => _owner(), 'DELETE /groups/$_fh': (_) => groupsWritten('delete.json')});
      final app = await openDelete(tester, api);
      await tester.tap(find.byKey(const ValueKey('li-dialog-confirm')));
      await settleGroups(tester);
      expect(api.count('DELETE /groups/$_fh'), 1);
      expect(app.groups.viewOf(_fh).deleted, isTrue);
      final opened =
          app.spy.of('groups').single as ({GroupsTab tab, String? search, bool showInvitations, bool replace});
      expect(opened.replace, isTrue);
    });

    testWidgets('over the group page, Manage closes and leaves the group page to close itself', (tester) async {
      final api = groupsApi({_group: (_) => _owner(), 'DELETE /groups/$_fh': (_) => groupsWritten('delete.json')});
      final app = await openDelete(tester, api, fromGroupPage: true);
      await tester.tap(find.byKey(const ValueKey('li-dialog-confirm')));
      await settleGroups(tester);
      expect(find.byKey(const ValueKey('manage-page')), findsNothing);
      expect(find.text('the group page'), findsOneWidget);
      expect(app.spy.of('groups'), isEmpty);
    });

    testWidgets("a refusal says the API's sentence and keeps the page", (tester) async {
      final api = groupsApi({
        _group: (_) => _owner(),
        'DELETE /groups/$_fh': (_) =>
            ApiReply.refusal(403, 'Only an owner of this group can do that.', code: 'GROUP.NOT_OWNER'),
      });
      final app = await openDelete(tester, api);
      await tester.tap(find.byKey(const ValueKey('li-dialog-confirm')));
      await settleGroups(tester);
      expect(find.text('Only an owner of this group can do that.'), findsOneWidget);
      expect(find.byKey(const ValueKey('manage-page')), findsOneWidget);
      expect(app.groups.viewOf(_fh).deleted, isFalse);
      expect(app.spy.of('groups'), isEmpty);
    });
  });

  group('Pending posts', () {
    Map<String, Object?> held(String id, {String createdAt = '2026-12-03T03:40:00.000Z'}) => heldPostJson(
      id,
      title: 'Which BMS platform runs your sites?',
      bodyHtml: '<p>We are choosing one for the <strong>new block</strong>.</p>',
      author: groupPersonJson('kiran', 'Kiran Rao'),
      poll: {
        'question': 'Which BMS platform runs your sites?',
        'options': ['Honeywell', 'Siemens'],
      },
      fileName: 'bms-shortlist.pdf',
      createdAt: createdAt,
    );

    Future<_App> openPending(WidgetTester tester, FakeApi api, {DateTime? now}) async {
      final app = _App(api);
      await app.pump(tester);
      unawaited(
        GroupsScope.push<void>(
          app.home,
          (_) => GroupPendingPostsScreen(slug: _fh, clock: () => now ?? DateTime.utc(2026, 12, 3, 6, 40)),
          place: '/groups/$_fh/manage?tab=pending',
        ),
      );
      await settleGroups(tester);
      return app;
    }

    testWidgets('reads the queue (page 1, 50 a page) and draws each post whole', (tester) async {
      final api = groupsApi({
        _group: (_) => _owner(),
        _held: (_) => groupsPageJson([held('h1')], limit: 50),
      });
      await openPending(tester, api);

      final read = api.last(_held);
      expect(read.query, {'page': 1, 'limit': 50});
      expect(find.byKey(const ValueKey('pending-page')), findsOneWidget);
      expect(find.text('Pending posts'), findsOneWidget);
      expect(find.byKey(const ValueKey('pending-post:h1')), findsOneWidget);
      expect(find.text('Kiran Rao'), findsOneWidget);
      expect(find.text('Posted 3h ago'), findsOneWidget);
      expect(find.textContaining('We are choosing one for the new block.', findRichText: true), findsOneWidget);
      // The poll asks its question; the file shows its name.
      expect(find.text('Which BMS platform runs your sites?'), findsOneWidget);
      expect(find.text('Honeywell'), findsOneWidget);
      expect(find.text('Siemens'), findsOneWidget);
      expect(find.text('bms-shortlist.pdf'), findsOneWidget);
      expect(find.byKey(const ValueKey('pending-decline:h1')), findsOneWidget);
      expect(find.byKey(const ValueKey('pending-approve:h1')), findsOneWidget);
    });

    testWidgets('Approve lets the post through, says so and takes it away; the feed is marked stale', (tester) async {
      final api = groupsApi({
        _group: (_) => _owner(),
        _held: (_) => groupsPageJson([held('h1'), held('h2')], limit: 50),
        'POST /groups/$_fh/held-posts/h1/release': (_) => groupsWritten('release.json'),
      });
      final app = await openPending(tester, api);
      final groupReads = api.count(_group);

      await tester.tap(find.byKey(const ValueKey('pending-approve:h1')));
      await settleGroups(tester);
      expect(api.count('POST /groups/$_fh/held-posts/h1/release'), 1);
      expect(find.text('The post is now visible to the group.'), findsOneWidget);
      expect(find.byKey(const ValueKey('pending-post:h1')), findsNothing);
      expect(find.byKey(const ValueKey('pending-post:h2')), findsOneWidget);
      expect(app.groups.feedStale(_fh), isTrue);
      // The group's counts are read again.
      expect(api.count(_group), groupReads + 1);
    });

    testWidgets('Decline turns the post down; the last one leaves the empty state', (tester) async {
      final api = groupsApi({
        _group: (_) => _owner(),
        _held: (_) => groupsPageJson([held('h1')], limit: 50),
        'POST /groups/$_fh/held-posts/h1/reject': (_) => groupsWritten('reject.json'),
      });
      await openPending(tester, api);
      await tester.tap(find.byKey(const ValueKey('pending-decline:h1')));
      await settleGroups(tester);
      expect(api.count('POST /groups/$_fh/held-posts/h1/reject'), 1);
      expect(find.text('The post was declined and removed. Its author has been told.'), findsOneWidget);
      expect(find.byKey(const ValueKey('pending-empty')), findsOneWidget);
      expect(find.text('No pending posts'), findsOneWidget);
    });

    testWidgets('a post no longer waiting (404) says so and leaves the queue', (tester) async {
      var waiting = [held('h1')];
      final api = groupsApi({
        _group: (_) => _owner(),
        _held: (_) => groupsPageJson(waiting, limit: 50),
        'POST /groups/$_fh/held-posts/h1/release': (_) {
          waiting = [];
          return ApiReply(
            groupsStatus('written/held-not-waiting-404.json'),
            groupsWritten('held-not-waiting-404.json'),
          );
        },
      });
      await openPending(tester, api);
      await tester.tap(find.byKey(const ValueKey('pending-approve:h1')));
      await settleGroups(tester);
      expect(find.text('This post is not waiting for review.'), findsOneWidget);
      expect(find.byKey(const ValueKey('pending-post:h1')), findsNothing);
      expect(api.count(_held), 2);
    });

    testWidgets('nothing waiting: "No pending posts", and "View group feed" opens the group page', (tester) async {
      final api = groupsApi({_group: (_) => _owner(), _held: (_) => groupsFixture('held-posts.json')});
      final app = await openPending(tester, api);
      expect(find.byKey(const ValueKey('pending-empty')), findsOneWidget);
      expect(find.text('Check back for posts that need to be reviewed.'), findsOneWidget);
      await tester.tap(find.text('View group feed'));
      await settleGroups(tester);
      final opened =
          app.spy.of('group').single as ({String slug, GroupSummary? seed, GroupLegacyTab? tab, bool replace});
      expect(opened.slug, _fh);
      expect(opened.replace, isTrue);
    });

    testWidgets('"View group feed" goes back to the group page under Manage', (tester) async {
      final api = groupsApi({_group: (_) => _owner(), _held: (_) => groupsFixture('held-posts.json')});
      final app = _App(api);
      await app.pump(tester);
      final page = await _pushGroupPage(tester, app.home);
      await _openManage(tester, page);
      await _tapRow(tester, 'pending');
      // The spy recorded it; open the real page over Manage.
      final manage = tester.element(find.byKey(const ValueKey('manage-page')));
      unawaited(openGroupPendingPosts(manage, _fh));
      await settleGroups(tester);
      await tester.tap(find.text('View group feed'));
      await settleGroups(tester);
      expect(find.byKey(const ValueKey('pending-page')), findsNothing);
      expect(find.byKey(const ValueKey('manage-page')), findsNothing);
      expect(find.text('the group page'), findsOneWidget);
    });

    testWidgets('a refused read says the API\'s sentence with "Try again"', (tester) async {
      var refuse = true;
      final api = groupsApi({
        _group: (_) => _owner(),
        _held: (_) => refuse
            ? ApiReply(groupsStatus('held-posts-member-403.json'), groupsFixture('held-posts-member-403.json'))
            : groupsPageJson([held('h1')], limit: 50),
      });
      await openPending(tester, api);
      expect(find.text("Only this group's owners and managers can do that."), findsOneWidget);
      refuse = false;
      await tester.tap(find.text('Try again'));
      await settleGroups(tester);
      expect(find.byKey(const ValueKey('pending-post:h1')), findsOneWidget);
    });

    testWidgets('the next page is read near the end', (tester) async {
      final api = groupsApi({
        _group: (_) => _owner(),
        _held: (call) => call.query['page'] == 1
            ? groupsPageJson([held('h1')], limit: 50, total: 51)
            : groupsPageJson([held('h2')], page: 2, limit: 50, total: 51),
      });
      await openPending(tester, api);
      await settleGroups(tester);
      expect(api.count(_held), 2);
      expect(api.last(_held).query, {'page': 2, 'limit': 50});
      expect(find.byKey(const ValueKey('pending-post:h2')), findsOneWidget);
    });

    testWidgets('photos: one at its own shape, several in a grid, each named for a screen reader', (tester) async {
      final semantics = tester.ensureSemantics();
      final api = groupsApi(const {});
      final app = _App(api);
      await app.pump(tester);
      GroupHeldPost post(int photos) => GroupHeldPost(
        id: 'p$photos',
        slug: 'p$photos',
        createdAt: DateTime.utc(2026, 12, 3),
        excerpt: 'Photos from the plant room.',
        images: [for (var i = 0; i < photos; i++) const FeedPicture.asset('assets/images/demo/post_control_room.jpg')],
      );
      Future<void> show(int photos) async {
        await tester.pumpWidget(
          groupsApp(
            app.groups.timeline,
            app.groups,
            SingleChildScrollView(
              child: HeldPostBlock(
                post: post(photos),
                now: DateTime.utc(2026, 12, 3, 1),
                onApprove: () {},
                onDecline: () {},
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      await show(1);
      expect(find.bySemanticsLabel('Photo 1 of the post'), findsOneWidget);
      // The excerpt stands in for an older API's missing body.
      expect(find.textContaining('Photos from the plant room.', findRichText: true), findsOneWidget);
      await show(3);
      for (final i in [1, 2, 3]) {
        expect(find.bySemanticsLabel('Photo $i of the post'), findsOneWidget);
      }
      // Two squares a row: the third starts the second row.
      final first = tester.getRect(find.bySemanticsLabel('Photo 1 of the post'));
      final second = tester.getRect(find.bySemanticsLabel('Photo 2 of the post'));
      final third = tester.getRect(find.bySemanticsLabel('Photo 3 of the post'));
      expect(first.width, closeTo(first.height, 0.01));
      expect(second.left - first.right, closeTo(2, 0.01));
      expect(third.top - first.bottom, closeTo(2, 0.01));
      expect(third.left, first.left);
      semantics.dispose();
    });

    testWidgets("a post's video, set in its body, is drawn with the post, with words or alone (admin-2)", (
      tester,
    ) async {
      // A post's video is only in its body (`<video src>`, the post box's and the website's); a test reads none.
      VideoFrames.create = _NoVideo.new;
      addTearDown(VideoFrames.reset);
      final api = groupsApi({
        _group: (_) => _owner(),
        _held: (_) => groupsPageJson([
          heldPostJson(
            'h-walk',
            excerpt: 'Site walk',
            bodyHtml: '<p>Site walk</p><video src="/uploads/clip.mp4" controls></video>',
          ),
          heldPostJson('h-clip', excerpt: '', bodyHtml: '<video src="/uploads/only.mp4" controls></video>'),
        ], limit: 50),
      });
      await openPending(tester, api);
      Finder tileIn(String id) =>
          find.descendant(of: find.byKey(ValueKey('pending-post:$id')), matching: find.byType(PostVideoTile));

      expect(find.textContaining('Site walk', findRichText: true), findsOneWidget);
      expect(tester.widget<PostVideoTile>(tileIn('h-walk')).url, 'http://api.test/uploads/clip.mp4');
      expect(find.byKey(const ValueKey('pending-video:h-walk:0')), findsOneWidget);
      // The video sits under the words, the post's Decline and Approve under the video.
      final words = tester.getRect(find.textContaining('Site walk', findRichText: true));
      final video = tester.getRect(tileIn('h-walk'));
      expect(video.top, greaterThan(words.bottom));
      expect(tester.getRect(find.byKey(const ValueKey('pending-approve:h-walk'))).top, greaterThan(video.bottom));
      expect(video.width, tester.getSize(find.byKey(const ValueKey('pending-post:h-walk'))).width);

      final clip = find.byKey(const ValueKey('pending-post:h-clip'));
      await tester.scrollUntilVisible(clip, 200, scrollable: find.byType(Scrollable).last);
      await tester.pumpAndSettle();
      expect(tester.widget<PostVideoTile>(tileIn('h-clip')).url, 'http://api.test/uploads/only.mp4');
    });

    // Round 2 of the review's admin-1: every post held may be decided before the next page comes (a slow network sets
    // each next page aside, or the next page failed) while more still wait, and nothing on screen can scroll.
    PagedRows fiftyOne() => PagedRows([for (var i = 1; i <= 51; i++) heldPostJson('h$i')]);

    /// Lets answers arrive and draws, a frame at a time (a spinner never settles).
    Future<void> settleFrames(WidgetTester tester) async {
      for (var i = 0; i < 6; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await tester.pump(const Duration(milliseconds: 500));
    }

    /// Approves h[from] … h[to], one after another, each once its block is on screen.
    Future<void> approveAll(WidgetTester tester, int from, int to) async {
      for (var i = from; i <= to; i++) {
        final approve = find.byKey(ValueKey('pending-approve:h$i'));
        await tester.ensureVisible(approve);
        await tester.pump();
        await tester.tap(approve);
        await settleFrames(tester);
      }
    }

    testWidgets('each decision taken while the next page is on its way: once the last post held is decided, the '
        'spinner, then the posts still waiting; never "No pending posts"', (tester) async {
      final server = fiftyOne();
      // Page 1 answers at once; every later read waits until the network catches up.
      final network = Completer<void>();
      var reads = 0;
      final api = groupsApi({
        ..._queueOn(server),
        _held: (call) async {
          reads += 1;
          if (reads > 1 && !network.isCompleted) await network.future;
          return server.page(call);
        },
      });
      await openPending(tester, api);
      await approveAll(tester, 1, 50);
      expect(find.byKey(const ValueKey('pending-empty')), findsNothing);
      expect(find.text('No pending posts'), findsNothing, reason: 'one post still waits');
      expect(find.byKey(const ValueKey('li-spinner')), findsOneWidget, reason: 'the next page is on its way');
      network.complete();
      await settleFrames(tester);
      expect(find.byKey(const ValueKey('pending-post:h51')), findsOneWidget);
    });

    testWidgets('a next page that failed, then the last post held decided: the sentence and "Try again", never "No '
        'pending posts"; "Try again" reads on', (tester) async {
      final server = fiftyOne();
      var down = true;
      var reads = 0;
      final api = groupsApi({
        ..._queueOn(server),
        _held: (call) {
          reads += 1;
          // Every read after page 1 finds no connection until the test says so.
          if (reads > 1 && down) throwOffline();
          return server.page(call);
        },
      });
      await openPending(tester, api);
      await approveAll(tester, 1, 50);
      expect(api.count(_held), greaterThan(1), reason: 'the next page was asked');
      expect(find.text('No pending posts'), findsNothing);
      expect(find.text("Can't reach ICR right now. Check your connection and try again."), findsOneWidget);
      down = false;
      await tester.tap(find.text('Try again'));
      await settleFrames(tester);
      expect(find.text('Try again'), findsNothing);
      expect(find.byKey(const ValueKey('pending-post:h51')), findsOneWidget);
    });

    // The review's last round: a queue too short to scroll whose next page failed waited, with nothing on screen, for
    // a scroll that could not come. The sentence and "Try again" now stand under its posts.
    testWidgets('a queue too short to scroll whose next page cannot be read: under its posts, the sentence and "Try '
        'again"; "Try again" reads on', (tester) async {
      var down = true;
      final api = groupsApi({
        ..._queueOn(fiftyOne()),
        _held: (call) {
          final n = call.query['page'] as int;
          if (n == 1) return groupsPageJson([heldPostJson('s1'), heldPostJson('s2')], limit: 50, hasNext: true);
          if (down) throwOffline();
          return groupsPageJson([heldPostJson('s3')], page: n, limit: 50, total: 51, hasNext: false);
        },
      });
      await openPending(tester, api);
      await settleFrames(tester);
      expect(
        api.count(_held),
        greaterThan(1),
        reason: 'a page that does not fill the screen asks for the next at once',
      );
      expect(find.byKey(const ValueKey('pending-post:s2')), findsOneWidget);
      expect(find.text("Can't reach ICR right now. Check your connection and try again."), findsOneWidget);
      final retry = find.byKey(const ValueKey('pending-more-retry'));
      expect(retry, findsOneWidget);
      expect(
        tester.getTopLeft(retry).dy,
        greaterThan(tester.getBottomLeft(find.byKey(const ValueKey('pending-post:s2'))).dy),
        reason: 'under the posts',
      );
      down = false;
      await tester.tap(retry);
      await settleFrames(tester);
      expect(retry, findsNothing);
      expect(find.byKey(const ValueKey('pending-post:s3')), findsOneWidget);
    });

    // The final review: a queue that fits on one page (nothing more waits), a decision refused with the 404 "not
    // waiting", and its quiet re-read of page 1 failing. Nothing then ever read page 1 again and nothing said so: the
    // post another manager had decided stayed, its buttons live.
    testWidgets('a one-page queue, a refused decision whose quiet re-read fails: the sentence and "Try again" under '
        'the posts; "Try again" reads page 1, and the post decided elsewhere leaves', (tester) async {
      var down = false;
      var waiting = ['p1', 'p2', 'p3'];
      final api = groupsApi({
        _group: (_) => _owner(),
        _held: (_) {
          if (down) throwOffline();
          return groupsPageJson([for (final id in waiting) heldPostJson(id)], limit: 50);
        },
        'POST /groups/$_fh/held-posts/p2/release': (_) {
          // Another manager decided p2 a moment ago; the network drops right after this answer.
          waiting = ['p1', 'p3'];
          down = true;
          return ApiReply(
            groupsStatus('written/held-not-waiting-404.json'),
            groupsWritten('held-not-waiting-404.json'),
          );
        },
      });
      await openPending(tester, api);
      await tester.tap(find.byKey(const ValueKey('pending-approve:p2')));
      await settleFrames(tester);
      expect(find.text("Can't reach ICR right now. Check your connection and try again."), findsOneWidget);
      final retry = find.byKey(const ValueKey('pending-more-retry'));
      expect(retry, findsOneWidget, reason: 'nothing else would ever read page 1 again');
      // The refusal's toast has gone.
      await tester.pump(const Duration(seconds: 5));
      final reads = api.count(_held);
      down = false;
      await tester.ensureVisible(retry);
      await tester.pump();
      await tester.tap(retry);
      await settleFrames(tester);
      expect(api.count(_held), reads + 1);
      expect(api.last(_held).query['page'], 1);
      expect(retry, findsNothing);
      expect(find.byKey(const ValueKey('pending-post:p2')), findsNothing, reason: 'decided by another manager');
      expect(find.byKey(const ValueKey('pending-post:p3')), findsOneWidget);
    });

    test('the website\'s ages: "just now", minutes, hours, days, then the day', () {
      final now = DateTime.utc(2026, 12, 3, 12);
      expect(webAgo(now.subtract(const Duration(seconds: 30)), now), 'just now');
      expect(webAgo(now.subtract(const Duration(minutes: 4)), now), '4m ago');
      expect(webAgo(now.subtract(const Duration(hours: 3)), now), '3h ago');
      expect(webAgo(now.subtract(const Duration(days: 6)), now), '6d ago');
      expect(webAgo(DateTime(2026, 11, 3, 12), DateTime(2026, 12, 3, 12)), '3 Nov 2026');
      expect(webDay(DateTime(2026, 12, 3)), '3 Dec 2026');
    });
  });

  group('HeldPostsController', () {
    test('pages the queue, pauses after a failed next page, and keeps the API\'s order', () async {
      var failSecond = true;
      final api = groupsApi({
        _held: (call) {
          if (call.query['page'] == 1) {
            return groupsPageJson([heldPostJson('a'), heldPostJson('b')], limit: 2, total: 3);
          }
          if (failSecond) return ApiReply.refusal(500, 'Not now.');
          return groupsPageJson([heldPostJson('c'), heldPostJson('a')], page: 2, limit: 2, total: 3);
        },
      });
      final groups = groupsControllerOn(api, timeline: groupsTimelineController(api));
      var now = DateTime.utc(2026, 12, 3);
      final queue = HeldPostsController(groups, _fh, pageSize: 2, clock: () => now);
      addTearDown(queue.dispose);

      await queue.start();
      expect(queue.posts.map((p) => p.id), ['a', 'b']);
      expect(queue.hasMore, isTrue);
      await queue.loadMore();
      expect(queue.posts.map((p) => p.id), ['a', 'b']);
      // Paused: no read for ten seconds.
      failSecond = false;
      await queue.loadMore();
      expect(api.count(_held), 2);
      now = now.add(HeldPostsController.loadMoreRetryAfter);
      await queue.loadMore();
      expect(queue.posts.map((p) => p.id), ['a', 'b', 'c']);
      expect(queue.hasMore, isFalse);
    });

    test('a decision that worked drops its post; a refused one reads the queue again quietly', () async {
      var queueRows = [heldPostJson('a'), heldPostJson('b')];
      final api = groupsApi({
        _group: (_) => _owner(),
        _held: (_) => groupsPageJson(queueRows, limit: 50),
        'POST /groups/$_fh/held-posts/a/reject': (_) => groupsWritten('reject.json'),
        'POST /groups/$_fh/held-posts/b/release': (_) {
          queueRows = [];
          return ApiReply.refusal(404, 'This post is not waiting for review.');
        },
      });
      final groups = groupsControllerOn(api, timeline: groupsTimelineController(api));
      final queue = HeldPostsController(groups, _fh);
      addTearDown(queue.dispose);
      await queue.start();

      expect(await queue.decline(queue.posts.first), isNull);
      expect(queue.posts.map((p) => p.id), ['b']);
      expect(api.count(_held), 1);
      expect(await queue.approve(queue.posts.single), 'This post is not waiting for review.');
      expect(queue.posts, isEmpty);
      expect(queue.isEmpty, isTrue);
      expect(api.count(_held), 2);
      expect(queue.deciding, isNull);
    });

    // The review's admin-1: the queue is paged by offset over the posts still waiting, so a decided post moves every
    // later one up; the next page must still find them all.
    HeldPostsController queueOn(FakeApi api) {
      final groups = groupsControllerOn(api, timeline: groupsTimelineController(api));
      final queue = HeldPostsController(groups, _fh, pageSize: 2);
      addTearDown(queue.dispose);
      return queue;
    }

    PagedRows fivePosts() => PagedRows([
      for (final id in ['a', 'b', 'c', 'd', 'e']) heldPostJson(id),
    ]);

    test('a post approved, then the next pages: the four still waiting, once each', () async {
      final server = fivePosts();
      final queue = queueOn(groupsApi(_queueOn(server)));
      await queue.start();
      expect(await queue.approve(queue.posts.first), isNull);
      await _readQueue(queue);
      expect(_heldIds(queue), ['b', 'c', 'd', 'e']);
      expect(queue.hasMore, isFalse);
    });

    test('a next page asked while a decision is on its way: read once it has landed', () async {
      final server = fivePosts();
      final answer = Completer<void>();
      final queue = queueOn(groupsApi(_queueOn(server, answer: answer.future)));
      await queue.start();
      final declining = queue.decline(queue.posts.first);
      await settleGroupsAsync();
      // The page asks once it is drawn again, and it is drawn again as the decision goes out.
      await queue.loadMore();
      answer.complete();
      expect(await declining, isNull);
      await _readQueue(queue);
      expect(_heldIds(queue), ['b', 'c', 'd', 'e']);
    });

    test('a next page on its way when a decision starts is set aside and asked again', () async {
      final server = fivePosts();
      final pageTwo = Completer<void>();
      final queue = queueOn(
        groupsApi({
          ..._queueOn(server),
          _held: (call) async {
            // Page 2 is read from the queue as it stands once the gate opens: after the decision.
            if (call.query['page'] == 2 && !pageTwo.isCompleted) await pageTwo.future;
            return server.page(call);
          },
        }),
      );
      await queue.start();
      final more = queue.loadMore();
      await settleGroupsAsync();
      expect(await queue.approve(queue.posts.first), isNull);
      pageTwo.complete();
      await more;
      await _readQueue(queue);
      expect(_heldIds(queue), ['b', 'c', 'd', 'e']);
    });

    test(
      'a decision landing while the queue is read again: its post does not come back, and nothing is skipped',
      () async {
        final server = fivePosts();
        final again = Completer<void>();
        var reads = 0;
        final queue = queueOn(
          groupsApi({
            ..._queueOn(server),
            _held: (call) async {
              reads += 1;
              // Read as the queue stands when asked; the second read is answered once the decision has landed.
              final page = server.page(call);
              if (reads == 2) await again.future;
              return page;
            },
          }),
        );
        await queue.start();
        final reading = queue.refresh(quietly: true);
        await settleGroupsAsync();
        expect(await queue.approve(queue.posts.first), isNull);
        again.complete();
        await reading;
        expect(_heldIds(queue), isNot(contains('a')));
        await _readQueue(queue);
        expect(_heldIds(queue), ['b', 'c', 'd', 'e']);
      },
    );

    // Round 2 of the review's admin-1.
    test(
      'a refused decision while two pages are held, the next page asked during the quiet re-read: nothing skipped',
      () async {
        final server = PagedRows([
          for (final id in ['a', 'b', 'c', 'd', 'e', 'f', 'g']) heldPostJson(id),
        ]);
        final again = Completer<void>();
        final nextPage = Completer<void>();
        var reads = 0;
        final queue = queueOn(
          groupsApi({
            _group: (_) => _owner(),
            _held: (call) async {
              final read = reads += 1;
              // Read 3 is the quiet re-read after the refusal; a next page asked meanwhile (read 4) is read from the
              // queue as it stands and answered after it.
              if (read == 3) await again.future;
              final page = server.page(call);
              if (read == 4) await nextPage.future;
              return page;
            },
            // Another manager already decided c: it has left the queue, and this answer says so.
            'POST /groups/$_fh/held-posts/c/release': (_) {
              server.remove('c');
              return ApiReply.refusal(404, 'This post is not waiting for review.');
            },
          }),
        );
        await queue.start();
        await queue.loadMore();
        expect(_heldIds(queue), ['a', 'b', 'c', 'd']);
        final deciding = queue.approve(queue.posts[2]);
        await settleGroupsAsync();
        // The refusal landed and the queue is read again quietly; the page drew the decision's end and asks for more.
        expect(queue.deciding, isNull);
        final more = queue.loadMore();
        await settleGroupsAsync();
        again.complete();
        await settleGroupsAsync();
        nextPage.complete();
        await more;
        expect(await deciding, 'This post is not waiting for review.');
        await _readQueue(queue);
        expect(_heldIds(queue), ['a', 'b', 'd', 'e', 'f', 'g']);
      },
    );

    test('the last post held decided while more wait: the queue reads on by itself, and is not empty', () async {
      final server = fivePosts();
      final queue = queueOn(groupsApi(_queueOn(server)));
      await queue.start();
      expect(await queue.approve(queue.posts.first), isNull);
      expect(await queue.decline(queue.posts.single), isNull);
      expect(queue.isEmpty, isFalse, reason: 'three posts still wait');
      await settleGroupsAsync();
      expect(_heldIds(queue), ['c', 'd']);
      expect(queue.hasMore, isTrue);
    });

    test('every post of page 1 decided while it was read again: the queue reads on once it lands', () async {
      final server = fivePosts();
      final again = Completer<void>();
      var reads = 0;
      final queue = queueOn(
        groupsApi({
          ..._queueOn(server),
          _held: (call) async {
            reads += 1;
            // Read as the queue stands when asked; the second read is answered once both decisions have landed.
            final page = server.page(call);
            if (reads == 2) await again.future;
            return page;
          },
        }),
      );
      await queue.start();
      final reading = queue.refresh(quietly: true);
      await settleGroupsAsync();
      expect(await queue.approve(queue.posts.first), isNull);
      expect(await queue.decline(queue.posts.single), isNull);
      expect(queue.drained, isTrue);
      again.complete();
      await reading;
      await settleGroupsAsync();
      expect(_heldIds(queue), ['c', 'd']);
    });

    test('a next page that failed, then the last post held decided: drained with its sentence; "Try again" reads at '
        'once', () async {
      final now = DateTime.utc(2026, 12, 4, 9);
      final server = fivePosts();
      var down = false;
      final api = groupsApi({
        ..._queueOn(server),
        _held: (call) {
          if (down) throwOffline();
          return server.page(call);
        },
      });
      final groups = groupsControllerOn(api, timeline: groupsTimelineController(api));
      final queue = HeldPostsController(groups, _fh, pageSize: 2, clock: () => now);
      addTearDown(queue.dispose);
      await queue.start();
      down = true;
      await queue.loadMore();
      expect(queue.moreError, "Can't reach ICR right now. Check your connection and try again.");
      expect(await queue.approve(queue.posts.first), isNull);
      expect(await queue.approve(queue.posts.single), isNull);
      await settleGroupsAsync();
      expect(queue.drained, isTrue);
      expect(queue.isEmpty, isFalse);
      expect(queue.moreError, isNotNull, reason: 'the pause after the failure holds: nothing was read again');
      down = false;
      final reads = api.count(_held);
      await queue.loadMore();
      expect(api.count(_held), reads, reason: 'still within the 10 s pause');
      await queue.retryMore();
      expect(_heldIds(queue), ['c', 'd']);
      expect(queue.moreError, isNull);
      expect(queue.drained, isFalse);
    });

    // Round 3 of the review's admin-1: a refusal whose quiet read of page 1 fails. The 404 says the post left the
    // queue, so the posts held are no longer its start, and a next page counted from them skips one.
    test('a refused decision whose quiet re-read of page 1 fails: no next page from the pages held; once the pause is '
        'over, page 1 again first, and nothing skipped', () async {
      var now = DateTime.utc(2026, 12, 4, 9);
      final server = PagedRows([
        for (final id in ['a', 'b', 'c', 'd', 'e', 'f', 'g']) heldPostJson(id),
      ]);
      var reads = 0;
      final api = groupsApi({
        _group: (_) => _owner(),
        _held: (call) {
          reads += 1;
          // Read 3 is the quiet re-read after the refusal: the connection blips.
          if (reads == 3) throwOffline();
          return server.page(call);
        },
        // Another manager already decided c: it has left the queue, and this answer says so.
        'POST /groups/$_fh/held-posts/c/release': (_) {
          server.remove('c');
          return ApiReply.refusal(404, 'This post is not waiting for review.');
        },
      });
      final groups = groupsControllerOn(api, timeline: groupsTimelineController(api));
      final queue = HeldPostsController(groups, _fh, pageSize: 2, clock: () => now);
      addTearDown(queue.dispose);
      await queue.start();
      await queue.loadMore();
      expect(_heldIds(queue), ['a', 'b', 'c', 'd']);

      expect(await queue.approve(queue.posts[2]), 'This post is not waiting for review.');
      await settleGroupsAsync();
      expect(api.count(_held), 3, reason: 'the queue was read again quietly, and that read failed');
      // Nothing tells this 404 from a lost connection (neither carries a code), so the posts held stay until the
      // queue is read again.
      expect(_heldIds(queue), ['a', 'b', 'c', 'd']);
      // The page asks for more as soon as it is drawn again: no page is counted from the pages held.
      await queue.loadMore();
      expect(api.count(_held), 3, reason: 'the pause after the failed read holds');
      now = now.add(HeldPostsController.loadMoreRetryAfter);
      await queue.loadMore();
      expect(api.last(_held).query, {'page': 1, 'limit': 2}, reason: 'page 1 is read again first');
      expect(_heldIds(queue), ['a', 'b']);
      await _readQueue(queue);
      expect(_heldIds(queue), ['a', 'b', 'd', 'e', 'f', 'g']);
      expect(queue.hasMore, isFalse);
    });

    // Why a refusal never drops its post on trust: a decision that never reached the server is refused too, with no
    // code, and its post still waits.
    test('a decision that never reached the server, its quiet re-read failing too: the post stays, and reading on '
        'draws every post once, in order', () async {
      var now = DateTime.utc(2026, 12, 4, 9);
      final server = PagedRows([
        for (final id in ['a', 'b', 'c', 'd', 'e', 'f', 'g']) heldPostJson(id),
      ]);
      var down = false;
      final api = groupsApi({
        _group: (_) => _owner(),
        _held: (call) {
          if (down) throwOffline();
          return server.page(call);
        },
        'POST /groups/$_fh/held-posts/c/release': (_) => throwOffline(),
      });
      final groups = groupsControllerOn(api, timeline: groupsTimelineController(api));
      final queue = HeldPostsController(groups, _fh, pageSize: 2, clock: () => now);
      addTearDown(queue.dispose);
      await queue.start();
      await queue.loadMore();
      down = true;
      expect(await queue.approve(queue.posts[2]), "Can't reach ICR right now. Check your connection and try again.");
      await settleGroupsAsync();
      expect(_heldIds(queue), ['a', 'b', 'c', 'd'], reason: 'c still waits');
      down = false;
      now = now.add(HeldPostsController.loadMoreRetryAfter);
      await _readQueue(queue);
      expect(_heldIds(queue), ['a', 'b', 'c', 'd', 'e', 'f', 'g']);
    });
  });

  testWidgets('a page of a deleted group closes once it is on top (the pages over it go first)', (tester) async {
    final api = groupsApi({
      _group: (_) => _owner(),
      _held: (_) => groupsFixture('held-posts.json'),
      'DELETE /groups/$_fh': (_) => groupsWritten('delete.json'),
    });
    final app = _App(api);
    await app.pump(tester);
    final page = await _pushGroupPage(tester, app.home);
    await _openManage(tester, page);
    final manage = tester.element(find.byKey(const ValueKey('manage-page')));
    unawaited(openGroupPendingPosts(manage, _fh));
    await settleGroups(tester);
    // Deleted elsewhere in the session (the controller's own call): pending goes, then Manage, onto the group page.
    final group = app.groups.viewOf(_fh).group!;
    expect(await tester.runAsync(() => app.groups.delete(group)), isNull);
    await tester.pumpAndSettle();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('pending-page')), findsNothing);
    expect(find.byKey(const ValueKey('manage-page')), findsNothing);
    expect(find.text('the group page'), findsOneWidget);
    expect(app.spy.of('groups'), isEmpty);
  });
}
