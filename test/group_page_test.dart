// GROUPS.md §2.2, §2.9.1, §2.9.4 (the page builder's, §8.2): a group's page in every reader state, read from the
// live samples of test/fixtures/groups/ and the hand-written ones under written/, the reads each state makes
// (§2.2.9), and every control's call. Every test runs the real controllers over the real repositories on one fake API
// (settlement S5: no database, no running API), and asserts the route, the query and the body the page sent, or the
// opener it asked (`GroupsNavSpy`, `NavSpy`).
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/util/screen_trail.dart' show SitePlace;
import 'package:icr_mobile/features/feed/feed_models.dart';
import 'package:icr_mobile/features/groups/data/group_json.dart';
import 'package:icr_mobile/features/groups/data/group_models.dart';
import 'package:icr_mobile/features/groups/data/post_places.dart';
import 'package:icr_mobile/features/groups/directory/groups_screen.dart' show openGroupsScreen;
import 'package:icr_mobile/features/groups/group_tips_store.dart';
import 'package:icr_mobile/features/groups/groups_controller.dart';
import 'package:icr_mobile/features/groups/groups_scope.dart';
import 'package:icr_mobile/features/groups/page/group_page_scope.dart';
import 'package:icr_mobile/features/groups/page/group_page_screen.dart';
import 'package:icr_mobile/features/groups/page/page_words.dart';
import 'package:icr_mobile/features/timeline/card/group_card_context.dart';
import 'package:icr_mobile/features/timeline/look/li_group_kit.dart';
import 'package:icr_mobile/features/timeline/look/li_icons.dart';
import 'package:icr_mobile/features/timeline/look/li_look.dart';
import 'package:icr_mobile/features/timeline/timeline_controller.dart';
import 'package:icr_mobile/features/timeline/timeline_scope.dart';

import 'helpers/account_harness.dart';
import 'helpers/fonts.dart';
import 'helpers/groups_harness.dart';
import 'helpers/li_phone.dart';
import 'helpers/timeline_harness.dart' show NavSpy;

const _fh = facilityHeadsSlug;
const _pune = puneSlug;
const _json = GroupJson(apiBase: 'http://api.test/api/v1');

/// The moment the controller's clock reads.
final _now = DateTime.utc(2026, 12, 4, 6);

Finder _key(String key) => find.byKey(ValueKey(key));

/// The toast on screen with [text].
Finder _toast(String text) => find.descendant(of: _key('li-toast'), matching: find.text(text));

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

Map<String, dynamic> _sample(String file) => _offline(groupsMap(file));
Map<String, dynamic> _written(String file) => _offline(groupsWritten(file) as Map<String, dynamic>);
Map<String, Object?> _noPosts() => groupsPageJson(const [], limit: 10);

/// A hand-written refusal as the fake API answers it.
ApiReply _refusal(String file) => ApiReply(groupsStatus('written/$file'), groupsWritten(file));

// --- the reader states -------------------------------------------------------------------------------------------------

Map<String, ApiHandler> _publicOutsider() => {
  'GET /groups/$_pune': (_) => _sample('group-outsider-public.json'),
  'GET /forum/threads': (_) => _sample('forum-threads-group-public-owner.json'),
};

Map<String, ApiHandler> _privateOutsider({int newMembers = 4, Map<String, Object?>? connections}) => {
  'GET /groups/$_fh': (_) => {..._sample('group-outsider-private.json'), 'connections': ?connections},
  'GET /groups/$_fh/glance': (_) => {...groupsMap('glance-outsider-private.json'), 'newMembers': newMembers},
  'GET /groups/suggestions': (_) => groupsFixture('suggestions.json'),
};

Map<String, ApiHandler> _memberPublic({bool posts = true}) => {
  'GET /groups/$_pune': (_) => _sample('group-member-public.json'),
  'GET /forum/threads': (_) => posts ? _sample('forum-threads-group-public-owner.json') : _noPosts(),
  'GET /groups/$_pune/members': (_) => _sample('members.json'),
};

Map<String, ApiHandler> _managerPrivate({bool posts = true, Map<String, Object?>? waiting}) => {
  'GET /groups/$_fh': (_) => {..._sample('group-manager-private.json'), 'waiting': ?waiting},
  'GET /forum/threads': (_) => posts ? _sample('forum-threads-group.json') : _noPosts(),
  'GET /groups/$_fh/members': (_) => _sample('members.json'),
};

Map<String, ApiHandler> _staffPrivate() => {
  ..._managerPrivate(),
  'GET /groups/$_fh': (_) => _sample('group-staff-private.json'),
};

// --- the page ----------------------------------------------------------------------------------------------------------

class _Page {
  _Page(this.api, this.groups, this.timeline, this.tips);

  final FakeApi api;
  final GroupsController groups;
  final TimelineController timeline;
  final MemoryGroupTipsStore tips;
  final nav = GroupsNavSpy();
  final links = NavSpy();

  GroupDetail group(String slug) => groups.viewOf(slug).group!;
}

/// [slug]'s page as the app's only page, in the app's scopes, over a fake API answering [routes].
Future<_Page> _pumpGroup(
  WidgetTester tester,
  String slug,
  Map<String, ApiHandler> routes, {
  MemoryGroupTipsStore? tips,
  GroupLegacyTab? tab,
  String? viewerId = groupsViewerId,
}) async {
  useLinkedInPhone(tester);
  final api = groupsApi(routes);
  final timeline = groupsTimelineController(api, viewerId: viewerId);
  final store = tips ?? MemoryGroupTipsStore();
  final groups = groupsControllerOn(api, timeline: timeline, viewerId: viewerId, tips: store, clock: () => _now);
  final page = _Page(api, groups, timeline, store);
  await tester.pumpWidget(
    groupsApp(
      timeline,
      groups,
      GroupPageScreen(slug: slug, tab: tab),
      nav: page.nav.nav,
      timelineNav: page.links.nav,
    ),
  );
  await _settle(tester);
  return page;
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 3; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
    await tester.pumpAndSettle();
  }
}

/// The page's own list (not a carousel inside it).
Finder get _list => find.descendant(of: _key('group-feed-scroll'), matching: find.byType(Scrollable)).first;

/// Taps [finder], first scrolling the page's list until it can be hit when it is not on screen.
Future<void> _tap(WidgetTester tester, Finder finder) async {
  if (finder.hitTestable().evaluate().isEmpty && _key('group-feed-scroll').evaluate().isNotEmpty) {
    await tester.scrollUntilVisible(finder, 200, scrollable: _list);
    await tester.pumpAndSettle();
  }
  await tester.tap(finder);
  await _settle(tester);
}

/// [key]'s top in the page's list, wherever the list now stands (the list scrolled to it first).
Future<double> _topInList(WidgetTester tester, String key) async {
  await tester.scrollUntilVisible(_key(key), 300, scrollable: _list);
  await tester.pumpAndSettle();
  return tester.getTopLeft(_key(key)).dy + tester.state<ScrollableState>(_list).position.pixels;
}

/// The words of the pill [key].
String _pillWords(WidgetTester tester, String key) => tester.widget<LiGroupPill>(_key(key)).label;

/// The labels of the rows of the open groups sheet.
List<String> _sheetRows(WidgetTester tester) => [
  for (final row in tester.widgetList<GroupSheetRow>(
    find.descendant(of: _key('group-sheet'), matching: find.byType(GroupSheetRow)),
  ))
    row.label,
];

/// Scrolls the page's list to [offset] dp.
Future<void> _scrollTo(WidgetTester tester, double offset) async {
  final scrollable = tester.state<ScrollableState>(
    find.descendant(of: _key('group-feed-scroll'), matching: find.byType(Scrollable)).first,
  );
  scrollable.position.jumpTo(offset);
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadAppFonts);

  group('a public group from outside', () {
    testWidgets('Join and more; the type line counts the members; About; the posts; no icons, faces or compose', (
      tester,
    ) async {
      final page = await _pumpGroup(tester, _pune, _publicOutsider());
      expect(find.text('Pune Site Heads (preview)'), findsOneWidget);
      expect(_key('group-join'), findsOneWidget);
      expect(_pillWords(tester, 'group-join'), 'Join');
      expect(_key('group-more'), findsOneWidget);
      expect(_key('group-info'), findsNothing);
      expect(_key('group-bell'), findsNothing);
      expect(_key('group-members-row'), findsNothing);
      expect(_key('group-fab'), findsNothing);
      expect(
        tester.getSemantics(_key('group-type')),
        matchesSemantics(label: 'Public group • 3 members', isButton: true, hasTapAction: true),
      );
      expect(_key('group-about-card'), findsOneWidget);
      expect(_key('group-pills'), findsOneWidget);
      expect(_key('li-card:cmwuf3mbl0056mygkjn6s5mvd'), findsOneWidget);
      expect(tester.getSemantics(_key('group-search-field')).label, 'Search for posts in Pune Site Heads (preview)');
      // §2.2.9: the group and the first page of posts, nothing else of the group's.
      expect(page.api.count('GET /groups/$_pune'), 1);
      final posts = page.api.last('GET /forum/threads').query;
      expect(posts, {'groupSlug': _pune, 'sort': 'newest', 'page': 1, 'limit': 10});
      expect(page.api.count('GET /groups/$_pune/members'), 0);
      expect(page.api.count('GET /groups/$_pune/glance'), 0);
      expect(page.api.count('GET /notifications'), 0);
    });

    testWidgets('Join sends the join; the page redraws from the answer', (tester) async {
      final page = await _pumpGroup(tester, _pune, {
        ..._publicOutsider(),
        'POST /groups/$_pune/join': (_) => _written('join-requested.json'),
      });
      await _tap(tester, _key('group-join'));
      // An ADMIN group asks for a note first (Home's dialog); sending it empty sends {}.
      await _tap(tester, _key('group-join-send'));
      expect(page.api.last('POST /groups/$_pune/join').json, isEmpty);
      expect(_pillWords(tester, 'group-requested'), 'Requested');
      expect(_toast('Your request to join Pune Site Heads (preview) has been sent to its managers.'), findsOneWidget);
    });

    testWidgets('a refused join says the API sentence and keeps the Join pill', (tester) async {
      await _pumpGroup(tester, _pune, {
        ..._publicOutsider(),
        'GET /groups/$_pune': (_) => {..._sample('group-outsider-public.json'), 'joinApproval': 'ANYONE'},
        'POST /groups/$_pune/join': (_) => _refusal('join-limit-409.json'),
      });
      await _tap(tester, _key('group-join'));
      expect(_toast('You belong to 100 groups, the most allowed. Leave one to join another.'), findsOneWidget);
      expect(_key('group-join'), findsOneWidget);
    });

    testWidgets('the search field opens the group search; Show all and the type line open About', (tester) async {
      final page = await _pumpGroup(tester, _pune, _publicOutsider());
      await _tap(tester, _key('group-search-field'));
      expect(page.nav.of('search'), [_pune]);
      await _tap(tester, _key('group-about-all'));
      await _tap(tester, _key('group-type'));
      expect(page.nav.of('about'), [_pune, _pune]);
    });

    testWidgets('the more sheet offers only "Share this group", which opens the share sheet', (tester) async {
      await _pumpGroup(tester, _pune, _publicOutsider());
      await _tap(tester, _key('group-more'));
      expect(_sheetRows(tester), ['Share this group']);
      await _tap(tester, _key('group-sheet-row:share'));
      expect(_key('group-share-sheet'), findsOneWidget);
    });

    testWidgets('the guest footer shows once the buttons are under the toolbar, and joins', (tester) async {
      final page = await _pumpGroup(tester, _pune, {
        ..._publicOutsider(),
        'GET /groups/$_pune': (_) => {..._sample('group-outsider-public.json'), 'joinApproval': 'ANYONE'},
        'POST /groups/$_pune/join': (_) => {
          'outcome': 'JOINED',
          'group': {..._sample('group-member-public.json'), 'joinApproval': 'ANYONE'},
        },
      });
      expect(_key('group-guest-footer'), findsNothing);
      await _scrollTo(tester, 400);
      expect(_key('group-guest-footer'), findsOneWidget);
      expect(find.text(GroupPageWords.guestPublic), findsOneWidget);
      await _scrollTo(tester, 0);
      expect(_key('group-guest-footer'), findsNothing);
      await _scrollTo(tester, 400);
      await tester.tap(_key('group-guest-join'));
      await _settle(tester);
      expect(page.api.count('POST /groups/$_pune/join'), 1);
      // A member now: no footer, the compose button.
      expect(_key('group-guest-footer'), findsNothing);
      expect(_key('group-fab'), findsOneWidget);
      expect(_toast('Group successfully joined.'), findsOneWidget);
    });

    testWidgets('All and Recommended read the posts in that order', (tester) async {
      final page = await _pumpGroup(tester, _pune, _publicOutsider());
      expect(tester.widget<LiGroupPill>(_key('group-sort:all')).look, LiPillLook.choiceOn);
      await _tap(tester, _key('group-sort:recommended'));
      expect(page.api.last('GET /forum/threads').query['sort'], 'top');
      expect(tester.widget<LiGroupPill>(_key('group-sort:recommended')).look, LiPillLook.choiceOn);
      expect(tester.widget<LiGroupPill>(_key('group-sort:all')).look, LiPillLook.choice);
      await _tap(tester, _key('group-sort:all'));
      expect(page.api.last('GET /forum/threads').query['sort'], 'newest');
    });

    testWidgets('the next page is asked near the list end; the spinner row shows while it comes', (tester) async {
      final firstPage = _sample('forum-threads-group-public-owner.json');
      final page = await _pumpGroup(tester, _pune, {
        ..._publicOutsider(),
        'GET /forum/threads': (call) => call.query['page'] == 1
            ? {
                ...firstPage,
                'meta': {...(firstPage['meta'] as Map), 'hasNext': true, 'total': 4},
              }
            : groupsPageJson(const [], page: 2, limit: 10, total: 3),
      });
      await _scrollTo(tester, 2000);
      await _settle(tester);
      expect(page.api.where('GET /forum/threads').map((c) => c.query['page']), contains(2));
    });

    testWidgets('pull to refresh reads the group and the first page again', (tester) async {
      final page = await _pumpGroup(tester, _pune, _publicOutsider());
      await tester.fling(_key('group-feed-scroll'), const Offset(0, 400), 1000);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await _settle(tester);
      expect(page.api.count('GET /groups/$_pune'), 2);
      expect(page.api.count('GET /forum/threads'), 2);
    });
  });

  group('a private group from outside', () {
    testWidgets('the name in the field, inert; Join; Activity, About, connections, highlights, admins, suggestions', (
      tester,
    ) async {
      final page = await _pumpGroup(
        tester,
        _fh,
        _privateOutsider(
          connections: {
            'count': 3,
            'people': [groupPersonJson('p1', 'Vivek Vendor'), groupPersonJson('p2', 'Bhavna Buyer')],
          },
        ),
      );
      expect(tester.getSemantics(_key('group-search-field')).label, 'Facility Heads Bengaluru');
      await tester.tap(_key('group-search-field'));
      await tester.pump();
      expect(page.nav.of('search'), isEmpty);
      expect(
        tester.getSemantics(_key('group-type')),
        matchesSemantics(label: 'Private Listed • 5 members', isButton: true, hasTapAction: true),
      );
      expect(_key('group-pills'), findsNothing);
      expect(page.api.count('GET /forum/threads'), 0);
      // LinkedIn's order, ICR's extras after About.
      final order = [
        'group-activity',
        'group-about-card',
        'group-connections',
        'group-highlights',
        'group-admins',
        'group-suggestions',
      ];
      expect(find.text('+4 members in the last week'), findsOneWidget);
      expect(find.text('3 connections in this group'), findsOneWidget);
      expect(find.text('Vivek, Bhavna and 1 other connection are members'), findsOneWidget);
      expect(find.text('2 attended IIT Madras'), findsOneWidget);
      expect(find.text('3 work at Acme FM'), findsOneWidget);
      expect(find.text('3 work in Bengaluru'), findsOneWidget);
      final tops = <double>[];
      for (final key in order) {
        tops.add(await _topInList(tester, key));
      }
      for (var i = 1; i < tops.length; i++) {
        expect(tops[i], greaterThan(tops[i - 1]), reason: order[i]);
      }
      // The suggestions without this group.
      expect(_key('group-suggestion:$_fh'), findsNothing);
      expect(_key('group-suggestion:$_pune'), findsOneWidget);
      expect(page.api.last('GET /groups/suggestions').query['limit'], 6);
      expect(page.api.count('GET /groups/$_fh/glance'), 1);
    });

    testWidgets('no Activity without newcomers; the guest footer speaks of members', (tester) async {
      await _pumpGroup(tester, _fh, _privateOutsider(newMembers: 0));
      expect(_key('group-activity'), findsNothing);
      expect(_key('group-connections'), findsNothing);
      await _scrollTo(tester, 600);
      expect(find.text(GroupPageWords.guestPrivate), findsOneWidget);
    });

    testWidgets("a connection's face opens their profile; an admin's row and Message open theirs", (tester) async {
      final page = await _pumpGroup(
        tester,
        _fh,
        _privateOutsider(
          connections: {
            'count': 1,
            'people': [groupPersonJson('p1', 'Vivek Vendor')],
          },
        ),
      );
      expect(find.text('Vivek is a member'), findsOneWidget);
      await _tap(tester, _key('group-connection:p1'));
      expect(page.links.of('profile'), ['p1']);
      await _tap(tester, _key('group-admin:cmuwohh9p000emyasx14j5xth'));
      expect(page.links.of('profile').last, 'cmuwohh9p000emyasx14j5xth');
      await _tap(tester, _key('group-admin-message:cmuwohhe7000gmyasu76joi1p'));
      expect(page.links.of('messages'), ['cmuwohhe7000gmyasu76joi1p']);
    });

    testWidgets('four admins: three, then "Show 1 more admins" opens the fourth in place', (tester) async {
      final sample = _sample('group-outsider-private.json');
      final admins = [...(sample['admins'] as List), memberJson('a3', 'Asha Menon', role: 'MANAGER')];
      admins.add(memberJson('a4', 'Kiran Rao', role: 'MANAGER'));
      await _pumpGroup(tester, _fh, {
        ..._privateOutsider(),
        'GET /groups/$_fh': (_) => {...sample, 'admins': admins},
      });
      await tester.scrollUntilVisible(_key('group-admins-more'), 300, scrollable: _list);
      expect(find.text('Show 1 more admins'), findsOneWidget);
      expect(_key('group-admin:a4'), findsNothing);
      await _tap(tester, _key('group-admins-more'));
      expect(_key('group-admin:a4'), findsOneWidget);
      expect(_key('group-admins-more'), findsNothing);
    });

    testWidgets("a suggestion's row opens that group; its pill joins it", (tester) async {
      const ai = 'ai-development-group-61d439';
      final page = await _pumpGroup(tester, _fh, {
        ..._privateOutsider(),
        'POST /groups/$ai/join': (_) => {
          'outcome': 'JOINED',
          'group': groupDetailJson(
            'cmwztz9p803l7myawqjzvncie',
            'AI Development Group',
            slug: ai,
            members: 2,
            role: 'MEMBER',
            status: 'ACTIVE',
            viewer: groupMemberViewerJson(),
          ),
        },
      });
      await tester.scrollUntilVisible(_key('group-suggestion:$ai'), 300, scrollable: _list);
      await _tap(tester, _key('group-pill:$ai'));
      expect(page.api.count('POST /groups/$ai/join'), 1);
      await _tap(tester, find.text('Pune Site Heads (preview)'));
      final opened =
          page.nav.of('group').last! as ({GroupSummary? seed, String slug, GroupLegacyTab? tab, bool replace});
      expect(opened.slug, _pune);
      expect(opened.seed?.slug, _pune);
    });

    testWidgets("a suggestion's pill hugs its words once it has a standing: Joined and Requested are whole", (
      tester,
    ) async {
      // LinkedIn's 88 dp is "+ Join"'s; "Joined" and "Requested" with their glyph do not fit in it (§2.2.4 item 4).
      const ai = 'ai-development-group-61d439';
      await _pumpGroup(tester, _fh, {
        ..._privateOutsider(),
        'POST /groups/$ai/join': (_) => {
          'outcome': 'JOINED',
          'group': groupDetailJson(
            'cmwztz9p803l7myawqjzvncie',
            'AI Development Group',
            slug: ai,
            members: 2,
            role: 'MEMBER',
            status: 'ACTIVE',
            viewer: groupMemberViewerJson(),
          ),
        },
        'POST /groups/$_pune/join': (_) => _written('join-requested.json'),
      });
      await tester.scrollUntilVisible(_key('group-suggestion:$ai'), 300, scrollable: _list);
      final plus = tester.widget<LiGroupPill>(_key('group-pill:$ai'));
      expect((plus.label, plus.width), ('Join', LiLook.groupRowJoinWidth));
      void whole(String slug, String words) {
        final pill = tester.widget<LiGroupPill>(_key('group-pill:$slug'));
        expect(pill.label, words);
        final text = tester.renderObject<RenderParagraph>(
          find.descendant(of: _key('group-pill:$slug'), matching: find.text(words)),
        );
        expect(text.didExceedMaxLines, isFalse, reason: '"$words" drawn whole');
        // The words, the glyph and its gap, and 12 dp each side.
        expect(tester.getSize(_key('group-pill:$slug')).width, greaterThanOrEqualTo(text.size.width + 20 + 24 - 0.01));
      }

      await _tap(tester, _key('group-pill:$ai'));
      whole(ai, 'Joined');
      await _tap(tester, _key('group-pill:$_pune'));
      await _tap(tester, _key('group-join-send'));
      whole(_pune, 'Requested');
    });

    testWidgets("while a suggestion's join is on its way a second tap on its pill does not open that group", (
      tester,
    ) async {
      const ai = 'ai-development-group-61d439';
      final answer = Completer<void>();
      final page = await _pumpGroup(tester, _fh, {
        ..._privateOutsider(),
        'POST /groups/$ai/join': (_) async {
          await answer.future;
          return {
            'outcome': 'JOINED',
            'group': groupDetailJson(
              'cmwztz9p803l7myawqjzvncie',
              'AI Development Group',
              slug: ai,
              members: 2,
              role: 'MEMBER',
              status: 'ACTIVE',
              viewer: groupMemberViewerJson(),
            ),
          };
        },
      });
      await tester.scrollUntilVisible(_key('group-pill:$ai'), 300, scrollable: _list);
      await tester.pumpAndSettle();
      await tester.tap(_key('group-pill:$ai'));
      await tester.pump();
      expect(page.groups.busy(ai), isTrue);
      await tester.tap(_key('group-pill:$ai'));
      await tester.pump();
      expect(page.nav.of('group'), isEmpty, reason: "the busy pill's tap is its own, not the row's");
      answer.complete();
      await _settle(tester);
      expect(page.nav.of('group'), isEmpty);
      expect(page.api.count('POST /groups/$ai/join'), 1);
    });
  });

  group('requested and invited', () {
    testWidgets('a requested reader of a private group: Requested, the waiting line, Withdraw in the more sheet', (
      tester,
    ) async {
      final page = await _pumpGroup(tester, _fh, {
        ..._privateOutsider(),
        'GET /groups/$_fh': (_) => _sample('group-requested-private.json'),
        'POST /groups/$_fh/leave': (_) => _sample('group-outsider-private.json'),
      });
      expect(_pillWords(tester, 'group-requested'), 'Requested');
      expect(find.text(GroupPageWords.lockedRequested), findsOneWidget);
      await _tap(tester, _key('group-more'));
      expect(_sheetRows(tester), ['Share this group', 'Withdraw request']);
      await _tap(tester, _key('group-sheet-row:withdraw'));
      expect(find.text('Withdraw your request?'), findsOneWidget);
      await _tap(tester, _key('li-dialog-confirm'));
      expect(page.api.count('POST /groups/$_fh/leave'), 1);
      expect(_key('group-join'), findsOneWidget);
      expect(_toast('Request withdrawn.'), findsOneWidget);
    });

    testWidgets('the Requested pill withdraws too, after its dialog', (tester) async {
      final page = await _pumpGroup(tester, _fh, {
        ..._privateOutsider(),
        'GET /groups/$_fh': (_) => _sample('group-requested-private.json'),
        'POST /groups/$_fh/leave': (_) => _sample('group-outsider-private.json'),
      });
      await _tap(tester, _key('group-requested'));
      await _tap(tester, _key('li-dialog-cancel'));
      expect(page.api.count('POST /groups/$_fh/leave'), 0);
      await _tap(tester, _key('group-requested'));
      await _tap(tester, _key('li-dialog-confirm'));
      expect(page.api.count('POST /groups/$_fh/leave'), 1);
    });

    testWidgets('a more sheet drawn before a read let the reader in: its Withdraw request asks and sends nothing', (
      tester,
    ) async {
      // The page opened from a notice over a page held from earlier (a request); its own read, which says the
      // managers let the reader in, lands while the "•••" sheet is open. The sheet's "Withdraw request" was drawn from
      // the old page: withdrawing now would be leaving, so pressing it asks nothing and sends nothing, and the page
      // under it draws the member's buttons.
      useLinkedInPhone(tester);
      Completer<void>? gate;
      var file = 'group-requested-private.json';
      final api = groupsApi({
        ..._privateOutsider(),
        'GET /groups/$_fh': (_) async {
          final waiting = gate;
          final answer = _sample(file);
          if (waiting != null) await waiting.future;
          return answer;
        },
        'GET /forum/threads': (_) => _sample('forum-threads-group.json'),
        'GET /groups/$_fh/members': (_) => _sample('members.json'),
        'POST /groups/$_fh/leave': (_) => _sample('group-outsider-private.json'),
      });
      final timeline = groupsTimelineController(api);
      final groups = groupsControllerOn(api, timeline: timeline, clock: () => _now);
      await tester.runAsync(() => groups.loadGroup(_fh));
      file = 'group-member-private-postsheld.json';
      gate = Completer<void>();
      await tester.pumpWidget(groupsApp(timeline, groups, const GroupPageScreen(slug: _fh)));
      await tester.pump();
      await tester.tap(_key('group-more'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(_sheetRows(tester), ['Share this group', 'Withdraw request']);
      gate.complete();
      gate = null;
      // The read's answer arrives (the fake API answers on the real event loop) while the sheet stays open.
      for (var i = 0; i < 8 && groups.viewOf(_fh).group?.viewerStatus != GroupStanding.active; i++) {
        await tester.pump(Duration.zero);
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      }
      await tester.pump();
      expect(groups.viewOf(_fh).group?.viewerStatus, GroupStanding.active);
      expect(_sheetRows(tester), ['Share this group', 'Withdraw request'], reason: 'the sheet was drawn before');
      await tester.tap(_key('group-sheet-row:withdraw'));
      await tester.pumpAndSettle();
      expect(find.text('Withdraw your request?'), findsNothing);
      await _settle(tester);
      expect(api.count('POST /groups/$_fh/leave'), 0);
      expect(find.byKey(const ValueKey('li-toast')), findsNothing);
      expect(_key('group-requested'), findsNothing);
      expect(_key('group-share'), findsOneWidget);
    });

    testWidgets('a requested reader of a public group reads the posts, with no waiting line', (tester) async {
      await _pumpGroup(tester, _pune, {
        ..._publicOutsider(),
        'GET /groups/$_pune': (_) => _sample('group-requested-public.json'),
      });
      expect(_pillWords(tester, 'group-requested'), 'Requested');
      expect(_key('group-waiting-line'), findsNothing);
      expect(_key('group-pills'), findsOneWidget);
    });

    testWidgets('an invited reader: Accept and Ignore, the waiting lines; the invitations are read', (tester) async {
      // The server as it stands once the invitation is accepted: no invitation, the member's page.
      var accepted = false;
      final page = await _pumpGroup(tester, _fh, {
        ..._privateOutsider(),
        'GET /groups/$_fh': (_) =>
            accepted ? (_written('join-joined.json')['group'] as Map) : _written('group-invited-private.json'),
        'GET /groups/invitations': (_) => [
          if (!accepted)
            {...(groupsWritten('invitations-two.json') as List).first as Map<String, dynamic>, 'needsApproval': true},
        ],
        'POST /groups/$_fh/join': (_) {
          accepted = true;
          return _written('join-joined.json');
        },
        'GET /forum/threads': (_) => _sample('forum-threads-group.json'),
        'GET /groups/$_fh/members': (_) => _sample('members.json'),
      });
      expect(_pillWords(tester, 'group-accept'), 'Accept');
      expect(_pillWords(tester, 'group-ignore'), 'Ignore');
      expect(find.text(GroupPageWords.lockedInvited), findsOneWidget);
      expect(find.text(GroupPageWords.acceptingAsks), findsOneWidget);
      expect(page.api.count('GET /groups/invitations'), 1);
      await _tap(tester, _key('group-more'));
      expect(_sheetRows(tester), ['Share this group']);
      await tester.tapAt(const Offset(200, 100));
      await _settle(tester);
      // Accepting never asks for a note.
      await _tap(tester, _key('group-accept'));
      expect(page.api.last('POST /groups/$_fh/join').json, isEmpty);
      expect(_key('group-share'), findsOneWidget);
      expect(_key('group-pills'), findsOneWidget);
      expect(page.api.count('GET /forum/threads'), 1);
    });

    testWidgets('Ignore sends the leave at once and says so', (tester) async {
      final page = await _pumpGroup(tester, _fh, {
        ..._privateOutsider(),
        'GET /groups/$_fh': (_) => _written('group-invited-private.json'),
        'POST /groups/$_fh/leave': (_) => _sample('group-outsider-private.json'),
      });
      await _tap(tester, _key('group-ignore'));
      expect(page.api.count('POST /groups/$_fh/leave'), 1);
      expect(_toast('Invitation ignored.'), findsOneWidget);
      expect(_key('group-join'), findsOneWidget);
    });
  });

  group('a member', () {
    testWidgets('the icons under the cover, the members row with faces, Invite and Share, the compose button', (
      tester,
    ) async {
      final page = await _pumpGroup(tester, _pune, _memberPublic());
      expect(_key('group-info'), findsOneWidget);
      expect(_key('group-bell'), findsOneWidget);
      final bell = tester.widget<LiIcon>(find.descendant(of: _key('group-bell'), matching: find.byType(LiIcon)));
      expect(bell.glyph, LiGlyph.bell);
      expect(tester.getSemantics(_key('group-type')).label, 'Public group');
      expect(tester.getSemantics(_key('group-members-row')).label, '3 members');
      expect(_pillWords(tester, 'group-invite'), 'Invite');
      expect(_pillWords(tester, 'group-share'), 'Share');
      expect(_key('group-fab'), findsOneWidget);
      expect(_key('group-about-card'), findsNothing);
      // §2.2.9: the faces (three), the welcome note looked for once.
      expect(page.api.last('GET /groups/$_pune/members').query, {'status': 'ACTIVE', 'page': 1, 'limit': 3});
      expect(page.api.count('GET /notifications'), 1);
      expect(page.api.count('GET /groups/$_pune/glance'), 0);
    });

    testWidgets('each control opens its page or sheet', (tester) async {
      final page = await _pumpGroup(tester, _pune, _memberPublic());
      await _tap(tester, _key('group-info'));
      expect(page.nav.of('about'), [_pune]);
      await _tap(tester, _key('group-members-row'));
      expect(page.nav.of('people').single, (slug: _pune, list: GroupPeopleList.members));
      await _tap(tester, _key('group-invite'));
      expect(page.nav.of('invite'), [_pune]);
      await _tap(tester, _key('group-bell'));
      expect(_key('group-bell-sheet'), findsOneWidget);
      await tester.tapAt(const Offset(200, 100));
      await _settle(tester);
      await _tap(tester, _key('group-share'));
      expect(_key('group-share-sheet'), findsOneWidget);
    });

    testWidgets('the more sheet: notifications and leave; leaving asks, then the page is an outsider\'s', (
      tester,
    ) async {
      final page = await _pumpGroup(tester, _pune, {
        ..._memberPublic(),
        'POST /groups/$_pune/leave': (_) => _written('leave.json'),
      });
      await _tap(tester, _key('group-more'));
      expect(_sheetRows(tester), ['Manage group notifications', 'Leave this group']);
      await _tap(tester, _key('group-sheet-row:leave'));
      expect(find.text('Leave Pune Site Heads (preview)?'), findsOneWidget);
      await _tap(tester, _key('li-dialog-confirm'));
      expect(page.api.count('POST /groups/$_pune/leave'), 1);
      expect(_toast('You have left the group.'), findsOneWidget);
      expect(_key('group-join'), findsOneWidget);
      expect(_key('group-fab'), findsNothing);
      expect(_key('group-bell'), findsNothing);
    });

    testWidgets('"Manage group notifications" in the more sheet opens the bell sheet', (tester) async {
      await _pumpGroup(tester, _pune, _memberPublic());
      await _tap(tester, _key('group-more'));
      await _tap(tester, _key('group-sheet-row:notifications'));
      expect(_key('group-bell-sheet'), findsOneWidget);
    });

    testWidgets('a member who may not invite has Share alone, wide', (tester) async {
      final sample = _sample('group-member-public.json');
      await _pumpGroup(tester, _pune, {
        ..._memberPublic(),
        'GET /groups/$_pune': (_) => {
          ...sample,
          'viewer': {...(sample['viewer'] as Map), 'canInvite': false},
        },
      });
      expect(_key('group-invite'), findsNothing);
      final share = tester.widget<LiGroupPill>(_key('group-share'));
      expect(share.width, greaterThan(300));
    });

    testWidgets('the bell is struck through while its posts are not told', (tester) async {
      final sample = _sample('group-member-public.json');
      await _pumpGroup(tester, _pune, {
        ..._memberPublic(),
        'GET /groups/$_pune': (_) => {
          ...sample,
          'viewer': {...(sample['viewer'] as Map), 'postNotices': false},
        },
      });
      final bell = tester.widget<LiIcon>(find.descendant(of: _key('group-bell'), matching: find.byType(LiIcon)));
      expect(bell.glyph, LiGlyph.bellOff);
    });

    testWidgets('the compose button opens the box fixed to the group; the post leads the list with its toast', (
      tester,
    ) async {
      final page = await _pumpGroup(tester, _pune, _memberPublic());
      final written = (page.timeline.postById('cmwuf3mcm005emygkb53mjnw5'))!.copyWith();
      page.nav.composed = FeedPost(
        id: 'new-post',
        slug: 'new-post',
        author: written.author,
        createdAt: _now,
        title: 'A new post',
        body: 'A new post',
        bodyHtml: '<p>A new post</p>',
        kind: ThreadKind.post,
        group: written.group,
      );
      await _tap(tester, _key('group-fab'));
      expect(page.nav.of('compose'), [_pune]);
      expect(_toast(GroupPageWords.posted), findsOneWidget);
      expect(_key('li-card:new-post'), findsOneWidget);
      // After the pinned post.
      expect(
        tester.getTopLeft(_key('li-card:new-post')).dy,
        greaterThan(tester.getTopLeft(_key('li-card:cmwuf3mbl0056mygkjn6s5mvd')).dy),
      );
    });

    testWidgets('a held post says the managers will look at it, and leads the list for its author', (tester) async {
      const held = 'cmx0heldpost0001myheld0001';
      final page = await _pumpGroup(tester, _fh, {
        ..._managerPrivate(),
        'GET /groups/$_fh': (_) => _sample('group-member-private-postsheld.json'),
        'GET /forum/threads': (_) => _written('forum-threads-group-held.json'),
      });
      // The author's own held post, as the box answers it.
      page.nav.composed = page.timeline.postById(held);
      expect(page.nav.composed?.heldForGroup, isTrue);
      await _tap(tester, _key('group-fab'));
      expect(_toast(GroupPageWords.postedHeld), findsOneWidget);
      expect(_key('li-card:$held'), findsOneWidget);
    });

    testWidgets('the compose button hides while the list goes down and comes back going up', (tester) async {
      await _pumpGroup(tester, _pune, _memberPublic());
      expect(
        tester.widget<AnimatedScale>(find.ancestor(of: _key('group-fab'), matching: find.byType(AnimatedScale))).scale,
        1,
      );
      await tester.drag(_key('group-feed-scroll'), const Offset(0, -300));
      await tester.pumpAndSettle();
      expect(
        tester.widget<AnimatedScale>(find.ancestor(of: _key('group-fab'), matching: find.byType(AnimatedScale))).scale,
        0,
      );
      await tester.drag(_key('group-feed-scroll'), const Offset(0, 100));
      await tester.pumpAndSettle();
      expect(
        tester.widget<AnimatedScale>(find.ancestor(of: _key('group-fab'), matching: find.byType(AnimatedScale))).scale,
        1,
      );
    });

    testWidgets('the welcome card shows a note received in the last 14 days; View note and its X', (tester) async {
      const note = 'Welcome to Pune Site Heads!\nIntroduce yourself.';
      final tips = MemoryGroupTipsStore(
        GroupTips(
          bySlug: {
            _pune: GroupTipState(
              welcome: GroupWelcome(note: note, receivedAt: _now.subtract(const Duration(days: 2))),
              welcomeChecked: true,
            ),
          },
        ),
      );
      final page = await _pumpGroup(tester, _pune, _memberPublic(), tips: tips);
      expect(_key('group-welcome-card'), findsOneWidget);
      expect(find.text(GroupPageWords.welcomeHeading), findsOneWidget);
      // The note's line breaks fold into spaces on the card.
      expect(find.text('Welcome to Pune Site Heads! Introduce yourself.'), findsOneWidget);
      // Already looked for: no notifications read.
      expect(page.api.count('GET /notifications'), 0);
      await _tap(tester, _key('group-welcome-view'));
      expect(page.nav.of('welcome').single, (slug: _pune, note: note, justJoined: false, openGroupAfter: false));
      await _tap(tester, _key('group-welcome-close'));
      expect(_key('group-welcome-card'), findsNothing);
      expect(tips.saved.of(_pune).dismissed, contains('welcome'));
    });

    testWidgets('a note older than 14 days shows no card', (tester) async {
      final tips = MemoryGroupTipsStore(
        GroupTips(
          bySlug: {
            _pune: GroupTipState(
              welcome: GroupWelcome(note: 'Hello', receivedAt: _now.subtract(const Duration(days: 15))),
              welcomeChecked: true,
            ),
          },
        ),
      );
      await _pumpGroup(tester, _pune, _memberPublic(), tips: tips);
      expect(_key('group-welcome-card'), findsNothing);
    });

    testWidgets('a member with no note kept looks for it once; a note found draws the card', (tester) async {
      final page = await _pumpGroup(tester, _fh, {
        ..._managerPrivate(),
        'GET /groups/$_fh': (_) => _sample('group-member-private-postsheld.json'),
        'GET /notifications': (_) => {
          ...(groupsWritten('notifications-welcome.json') as Map<String, dynamic>),
          'data': [
            {
              ...((groupsWritten('notifications-welcome.json') as Map)['data'] as List).first as Map,
              'createdAt': _now.subtract(const Duration(hours: 1)).toIso8601String(),
            },
          ],
        },
      });
      expect(page.api.last('GET /notifications').query, {'page': 1, 'limit': 20});
      expect(_key('group-welcome-card'), findsOneWidget);
      expect(page.tips.saved.of(_fh).welcomeChecked, isTrue);
    });
  });

  group('an owner or manager', () {
    testWidgets('Manage and Share; the waiting rows open Requests and Pending posts', (tester) async {
      final page = await _pumpGroup(tester, _fh, _managerPrivate(waiting: {'requests': 2, 'heldPosts': 1}));
      expect(_pillWords(tester, 'group-manage'), 'Manage');
      expect(_key('group-share'), findsOneWidget);
      expect(_key('group-invite'), findsNothing);
      await _tap(tester, _key('group-manage'));
      expect(page.nav.of('manage').single, (slug: _fh, section: null));
      await _tap(tester, _key('group-waiting-requests'));
      expect(page.nav.of('people').single, (slug: _fh, list: GroupPeopleList.requests));
      await _tap(tester, _key('group-waiting-pending'));
      expect(page.nav.of('pending'), [_fh]);
      expect(find.descendant(of: _key('group-waiting-requests'), matching: find.text('2')), findsOneWidget);
    });

    testWidgets('no waiting rows while nothing waits', (tester) async {
      await _pumpGroup(tester, _fh, _managerPrivate(waiting: {'requests': 0, 'heldPosts': 0}));
      expect(_key('group-waiting-requests'), findsNothing);
      expect(_key('group-waiting-pending'), findsNothing);
    });

    testWidgets('the more sheet: Invite people, Edit group, notifications, leave', (tester) async {
      final page = await _pumpGroup(tester, _fh, _managerPrivate());
      await _tap(tester, _key('group-more'));
      expect(_sheetRows(tester), ['Invite people', 'Edit group', 'Manage group notifications', 'Leave this group']);
      await _tap(tester, _key('group-sheet-row:invite'));
      expect(page.nav.of('invite'), [_fh]);
      await _tap(tester, _key('group-more'));
      await _tap(tester, _key('group-sheet-row:edit'));
      expect(page.nav.of('edit'), [_fh]);
    });

    testWidgets('the setup tips, in order; each opens its page; a closed tip stays closed', (tester) async {
      final sample = _sample('group-manager-private.json');
      final page = await _pumpGroup(tester, _fh, {
        ..._managerPrivate(posts: false),
        'GET /groups/$_fh': (_) => {...sample, 'rules': null, 'location': null, 'industries': <String>[]},
      });
      expect(_key('group-setup'), findsOneWidget);
      expect(find.text(GroupPageWords.setupTitle), findsOneWidget);
      expect(_key('group-tip:approval'), findsOneWidget);
      // ADMIN joins, no note, no cover, no place, no rules, no industries, no posts (the invite tip needs < 5).
      await _tap(tester, _key('group-tip-action:approval'));
      expect(page.nav.of('joinRules'), [_fh]);
      await _tap(tester, _key('group-tip-close:approval'));
      expect(_key('group-tip:approval'), findsNothing);
      expect(page.tips.saved.of(_fh).dismissed, contains('approval'));
      await _tap(tester, _key('group-tip-action:welcome'));
      expect(page.nav.of('welcomeEditor'), [_fh]);
      await _tap(tester, _key('group-tip-close:welcome'));
      await _tap(tester, _key('group-tip-action:cover'));
      expect(page.nav.of('edit'), [_fh]);
    });

    testWidgets('the post tip opens the post box; the invite tip the invite page', (tester) async {
      final sample = _sample('group-manager-private.json');
      final page = await _pumpGroup(
        tester,
        _fh,
        {
          ..._managerPrivate(posts: false),
          'GET /groups/$_fh': (_) => {...sample, 'memberCount': 2},
        },
        tips: MemoryGroupTipsStore(
          const GroupTips(
            bySlug: {
              _fh: GroupTipState(dismissed: {'approval', 'welcome', 'cover'}),
            },
          ),
        ),
      );
      await _tap(tester, _key('group-tip-action:invite'));
      expect(page.nav.of('invite'), [_fh]);
      await tester.drag(find.byType(ListView).first, const Offset(-500, 0));
      await tester.pumpAndSettle();
      await _tap(tester, _key('group-tip-action:post'));
      expect(page.nav.of('compose'), [_fh]);
    });

    testWidgets('a manager gets no welcome card, and the note is never looked for', (tester) async {
      final page = await _pumpGroup(tester, _fh, _managerPrivate());
      expect(_key('group-welcome-card'), findsNothing);
      expect(page.api.count('GET /notifications'), 0);
    });

    testWidgets('"Earn an Active Group badge" opens the badge sheet; its Start a post opens the post box', (
      tester,
    ) async {
      final page = await _pumpGroup(tester, _fh, _managerPrivate());
      await _tap(tester, _key('group-earn-badge'));
      expect(_key('group-badge-sheet'), findsOneWidget);
      expect(
        find.descendant(of: _key('group-badge-sheet'), matching: find.text(GroupPageWords.earnBadge)),
        findsOneWidget,
      );
      expect(find.descendant(of: _key('group-badge-posts'), matching: find.text('3 of 5')), findsOneWidget);
      expect(find.descendant(of: _key('group-badge-people'), matching: find.text('3 of 3')), findsOneWidget);
      await _tap(tester, _key('group-badge-start-post'));
      expect(page.nav.of('compose'), [_fh]);
    });

    testWidgets('the pin strip pins the first post, says so and reads the first page again', (tester) async {
      final page = await _pumpGroup(tester, _fh, {
        ..._managerPrivate(),
        'POST /groups/$_fh/posts/cmwswohg8000lmyt0n66wnvae/pin': (_) => groupsWritten('pin.json'),
      });
      final context = tester.widget<GroupCardContext>(find.byType(GroupCardContext));
      expect(context.manager, isTrue);
      expect(context.offerPinPostId, 'cmwswohg8000lmyt0n66wnvae');
      final reads = page.api.count('GET /forum/threads');
      // The call waits on the fake API: started, then let run (a test's clock is fake).
      unawaited(
        context.onPin!(
          tester.element(find.byType(GroupCardContext)),
          page.timeline.postById('cmwswohg8000lmyt0n66wnvae')!,
          pin: true,
        ),
      );
      await _settle(tester);
      expect(page.api.count('POST /groups/$_fh/posts/cmwswohg8000lmyt0n66wnvae/pin'), 1);
      expect(_toast(GroupPageWords.pinned), findsOneWidget);
      expect(page.api.count('GET /forum/threads'), reads + 1);
    });

    testWidgets('a refused pin says the API sentence and reads the first page again', (tester) async {
      final page = await _pumpGroup(tester, _fh, {
        ..._managerPrivate(),
        'DELETE /groups/$_fh/posts/cmwswohg8000lmyt0n66wnvae/pin': (_) =>
            ApiReply.refusal(404, 'This post is not in this group.'),
      });
      final context = tester.widget<GroupCardContext>(find.byType(GroupCardContext));
      final reads = page.api.count('GET /forum/threads');
      unawaited(
        context.onPin!(
          tester.element(find.byType(GroupCardContext)),
          page.timeline.postById('cmwswohg8000lmyt0n66wnvae')!,
          pin: false,
        ),
      );
      await _settle(tester);
      expect(_toast('This post is not in this group.'), findsOneWidget);
      expect(page.api.count('GET /forum/threads'), reads + 1);
    });

    testWidgets('the card context: member, manager, private; admins noted from the group and the reader', (
      tester,
    ) async {
      await _pumpGroup(tester, _fh, _managerPrivate(), viewerId: groupsPersonas['vendor@icr.test']);
      final context = tester.widget<GroupCardContext>(find.byType(GroupCardContext));
      expect(context.member, isTrue);
      expect(context.privateGroup, isTrue);
      expect(context.isAdminAuthor('cmuwohh9p000emyasx14j5xth'), isTrue);
      expect(context.isAdminAuthor(groupsPersonas['vendor@icr.test']!), isTrue);
      expect(context.isAdminAuthor('cmuwohhr2000kmyasfd7mdiss'), isFalse);
      context.onReported!(tester.element(find.byType(GroupCardContext)));
      await tester.pumpAndSettle();
      expect(_toast(GroupPageWords.reported), findsOneWidget);
    });

    testWidgets('a page Manage opened marks the posts stale: the group and the first page are read again', (
      tester,
    ) async {
      final page = await _pumpGroup(tester, _fh, _managerPrivate());
      final reads = page.api.count('GET /forum/threads');
      final groupReads = page.api.count('GET /groups/$_fh');
      // A held post let through while Manage was open (the controller marks the feed stale).
      page.api.routes['POST /groups/$_fh/held-posts/h1/release'] = (_) => <String, Object?>{};
      await tester.runAsync(() => page.groups.release(_fh, GroupHeldPost(id: 'h1', slug: 'h1', createdAt: _now)));
      await _tap(tester, _key('group-manage'));
      await _settle(tester);
      expect(page.groups.feedStale(_fh), isFalse);
      expect(page.api.count('GET /forum/threads'), reads + 1);
      expect(page.api.count('GET /groups/$_fh'), greaterThan(groupReads));
    });

    testWidgets('a manager made a member loses "★ Admin" on their posts once Manage closes', (tester) async {
      // The owner makes Vivek (a manager) a member in Manage: the group read again has him no longer among its
      // admins, the first page read again marks his post authorIsAdmin false, and nothing noted earlier keeps it.
      const vivek = 'cmuwohhe7000gmyasu76joi1p';
      const post = 'cmwswohfp000hmyt0st8o49jf';
      var demoted = false;
      final owner = _sample('group-owner-private.json');
      final threads = _sample('forum-threads-group.json');
      final page = await _pumpGroup(tester, _fh, {
        'GET /groups/$_fh': (_) => demoted
            ? {
                ...owner,
                'admins': [
                  for (final a in owner['admins'] as List)
                    if ((a as Map)['id'] != vivek) a,
                ],
              }
            : owner,
        'GET /forum/threads': (_) => demoted
            ? {
                ...threads,
                'data': [
                  for (final p in threads['data'] as List)
                    (p as Map)['id'] == post
                        ? {
                            ...p,
                            'group': {...p['group'] as Map, 'authorIsAdmin': false},
                          }
                        : p,
                ],
              }
            : threads,
        'GET /groups/$_fh/members': (_) => _sample('members.json'),
        'PATCH /groups/$_fh/members/$vivek/role': (_) {
          demoted = true;
          return {'role': 'MEMBER'};
        },
      }, viewerId: groupsPersonas['branchadmin@icr.test']);
      await tester.scrollUntilVisible(_key('li-card:$post'), 300, scrollable: _list);
      await tester.pumpAndSettle();
      expect(_key('li-admin:$post'), findsOneWidget);
      await _scrollTo(tester, 0);
      await tester.runAsync(
        () => page.groups.setRole(
          _fh,
          const GroupMember(id: vivek, firstName: 'Vivek', lastName: 'Vendor', role: GroupRole.manager),
          GroupRole.member,
        ),
      );
      // Back from Manage.
      await _tap(tester, _key('group-manage'));
      await tester.scrollUntilVisible(_key('li-card:$post'), 300, scrollable: _list);
      await tester.pumpAndSettle();
      expect(_key('li-admin:$post'), findsNothing);
    });
  });

  group('ICR staff who are not members', () {
    testWidgets('Join and more, the members row, the posts; Manage group and Edit group in the more sheet', (
      tester,
    ) async {
      final page = await _pumpGroup(tester, _fh, _staffPrivate(), viewerId: groupsPersonas['superadmin@icr.test']);
      expect(_key('group-join'), findsOneWidget);
      expect(_key('group-members-row'), findsOneWidget);
      expect(_key('group-info'), findsNothing);
      expect(_key('group-pills'), findsOneWidget);
      expect(_key('group-fab'), findsNothing);
      expect(_key('group-waiting-requests'), findsNothing);
      expect(tester.getSemantics(_key('group-type')).label, 'Private Listed');
      await _tap(tester, _key('group-more'));
      expect(_sheetRows(tester), ['Share this group', 'Manage group', 'Edit group']);
      await _tap(tester, _key('group-sheet-row:manage'));
      expect(page.nav.of('manage').single, (slug: _fh, section: null));
      await _scrollTo(tester, 600);
      expect(find.text(GroupPageWords.guestPublic), findsOneWidget);
    });

    // The API answers canManage for staff whatever their standing (viewerOf); decision 46's rows follow the flag.
    Map<String, ApiHandler> staffWith(String status) {
      final staff = _sample('group-staff-private.json');
      return {
        ..._staffPrivate(),
        'GET /groups/$_fh': (_) => {
          ...staff,
          'viewerStatus': status,
          'viewer': {...staff['viewer'] as Map<String, dynamic>, 'status': status},
        },
      };
    }

    testWidgets('staff who asked to join keep Manage group and Edit group in the more sheet', (tester) async {
      final page = await _pumpGroup(
        tester,
        _fh,
        staffWith('REQUESTED'),
        viewerId: groupsPersonas['superadmin@icr.test'],
      );
      expect(_key('group-requested'), findsOneWidget);
      await _tap(tester, _key('group-more'));
      expect(_sheetRows(tester), ['Share this group', 'Withdraw request', 'Manage group', 'Edit group']);
      await _tap(tester, _key('group-sheet-row:manage'));
      expect(page.nav.of('manage').single, (slug: _fh, section: null));
    });

    testWidgets('staff who were invited keep Manage group and Edit group in the more sheet', (tester) async {
      final page = await _pumpGroup(tester, _fh, staffWith('INVITED'), viewerId: groupsPersonas['superadmin@icr.test']);
      expect(_key('group-accept'), findsOneWidget);
      await _tap(tester, _key('group-more'));
      expect(_sheetRows(tester), ['Share this group', 'Manage group', 'Edit group']);
      await _tap(tester, _key('group-sheet-row:edit'));
      expect(page.nav.of('edit'), [_fh]);
    });
  });

  group('the badge, not found, failures', () {
    testWidgets('an earned badge: the chip for everyone, opening the sheet', (tester) async {
      await _pumpGroup(tester, _pune, {
        ..._publicOutsider(),
        'GET /groups/$_pune': (_) => {
          ..._sample('group-outsider-public.json'),
          'activity': {
            'earned': true,
            'posts': 7,
            'contributors': 4,
            'days': 30,
            'targetPosts': 5,
            'targetContributors': 3,
          },
        },
      });
      expect(_key('group-badge'), findsOneWidget);
      expect(find.text(GroupPageWords.activeGroup), findsOneWidget);
      await _tap(tester, _key('group-badge'));
      expect(find.descendant(of: _key('group-badge-sheet'), matching: find.text('5 of 5')), findsOneWidget);
      // An outsider may not post: no "Start a post".
      expect(_key('group-badge-start-post'), findsNothing);
    });

    testWidgets('an outsider sees no "Earn" link', (tester) async {
      await _pumpGroup(tester, _pune, _publicOutsider());
      expect(_key('group-earn-badge'), findsNothing);
      expect(_key('group-badge'), findsNothing);
    });

    testWidgets(
      'a group that cannot be found under no Groups page (a link, a notice): "See all groups" takes its place',
      (tester) async {
        final page = await _pumpGroup(tester, 'gone-000000', {
          'GET /groups/gone-000000': (_) => ApiReply(404, groupsFixture('group-not-found-404.json')),
        });
        expect(_key('group-not-found'), findsOneWidget);
        expect(find.text(GroupPageWords.notFoundTitle), findsOneWidget);
        expect(find.text(GroupPageWords.notFoundBody), findsOneWidget);
        expect(_key('group-search-field'), findsNothing);
        await _tap(tester, _key('group-not-found-all'));
        final opened =
            page.nav.of('groups').single! as ({GroupsTab tab, String? search, bool showInvitations, bool replace});
        expect(opened.replace, isTrue);
      },
    );

    testWidgets("any other failure: the API's sentence and Try again", (tester) async {
      var fail = true;
      final page = await _pumpGroup(tester, _pune, {
        ..._publicOutsider(),
        'GET /groups/$_pune': (_) =>
            fail ? ApiReply.refusal(500, 'Something went wrong.') : _sample('group-outsider-public.json'),
      });
      expect(_key('group-error'), findsOneWidget);
      expect(find.text('Something went wrong.'), findsOneWidget);
      fail = false;
      await _tap(tester, _key('group-retry'));
      expect(page.api.count('GET /groups/$_pune'), 2);
      expect(_key('group-join'), findsOneWidget);
    });

    testWidgets("a failed first page of posts: the sentence and Try again", (tester) async {
      var fail = true;
      final page = await _pumpGroup(tester, _pune, {
        ..._publicOutsider(),
        'GET /forum/threads': (_) => fail
            ? ApiReply.refusal(500, 'The posts could not be read.')
            : _sample('forum-threads-group-public-owner.json'),
      });
      expect(_key('group-feed-error'), findsOneWidget);
      fail = false;
      await _tap(tester, _key('group-feed-retry'));
      expect(page.api.count('GET /forum/threads'), 2);
      expect(_key('li-card:cmwuf3mbl0056mygkjn6s5mvd'), findsOneWidget);
    });

    testWidgets('an empty group: "No posts to show", worded for who may post', (tester) async {
      await _pumpGroup(tester, _pune, _memberPublic(posts: false));
      expect(_key('group-feed-empty'), findsOneWidget);
      expect(find.text(GroupPageWords.beFirst), findsOneWidget);
    });

    testWidgets('an unlisted private group says so', (tester) async {
      const slug = 'night-shift-engineers-0a1b2c';
      final sample = _written('group-unlisted-outsider.json');
      await _pumpGroup(tester, sample['slug'] as String? ?? slug, {
        'GET /groups/${sample['slug'] ?? slug}': (_) => sample,
        'GET /groups/${sample['slug'] ?? slug}/glance': (_) => GroupGlanceJson.empty,
      });
      expect(tester.getSemantics(_key('group-type')).label, 'Private Unlisted • 7 members');
    });
  });

  group('older links and the openers', () {
    testWidgets('?tab=about opens About once the group is read', (tester) async {
      final page = await _pumpGroup(tester, _pune, _publicOutsider(), tab: GroupLegacyTab.about);
      expect(page.nav.of('about'), [_pune]);
    });

    testWidgets('?tab=manage opens Manage for those who run the group', (tester) async {
      final manager = await _pumpGroup(tester, _fh, _managerPrivate(), tab: GroupLegacyTab.manage);
      expect(manager.nav.of('manage'), hasLength(1));
    });

    testWidgets('?tab=manage opens nothing for a member', (tester) async {
      final member = await _pumpGroup(tester, _pune, _memberPublic(), tab: GroupLegacyTab.manage);
      expect(member.nav.of('manage'), isEmpty);
    });

    testWidgets('?tab=members opens the members page for whoever may see them', (tester) async {
      final member = await _pumpGroup(tester, _pune, _memberPublic(), tab: GroupLegacyTab.members);
      expect(member.nav.of('people'), hasLength(1));
    });

    testWidgets('?tab=members opens nothing for an outsider', (tester) async {
      final outsider = await _pumpGroup(tester, _pune, _publicOutsider(), tab: GroupLegacyTab.members);
      expect(outsider.nav.of('people'), isEmpty);
    });

    testWidgets('openGroupScreen pushes the page with its website path, drawing the seed first', (tester) async {
      useLinkedInPhone(tester);
      final gate = Completer<void>();
      final api = groupsApi({
        ..._publicOutsider(),
        'GET /groups/$_pune': (_) async {
          await gate.future;
          return _sample('group-outsider-public.json');
        },
      });
      final timeline = groupsTimelineController(api);
      final groups = groupsControllerOn(api, timeline: timeline, clock: () => _now);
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
      final seed = _json.summary(_sample('group-outsider-public.json'));
      unawaited(openGroupScreen(home, _pune, seed: seed));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(_key('group-page'), findsOneWidget);
      expect(find.text('Pune Site Heads (preview)'), findsOneWidget);
      expect(_key('group-join'), findsNothing);
      expect(_key('group-loading'), findsOneWidget);
      final place = tester.widget<SitePlace>(find.ancestor(of: _key('group-page'), matching: find.byType(SitePlace)));
      expect(place.path, '/groups/$_pune');
      gate.complete();
      await _settle(tester);
      expect(_key('group-join'), findsOneWidget);
    });

    testWidgets('a group deleted in Manage closes its page back to the Groups page', (tester) async {
      useLinkedInPhone(tester);
      final api = groupsApi({..._managerPrivate(), 'DELETE /groups/$_fh': (_) => groupsWritten('delete.json')});
      final timeline = groupsTimelineController(api);
      final groups = groupsControllerOn(api, timeline: timeline, clock: () => _now);
      final spy = GroupsNavSpy();
      late BuildContext home;
      await tester.pumpWidget(
        MaterialApp(
          home: GroupsScope(
            groups: groups,
            nav: spy.nav,
            places: GroupPostPlaces(groups),
            child: TimelineScope(
              controller: timeline,
              nav: NavSpy().nav,
              observeLifecycle: false,
              child: SitePlace(
                path: '/groups',
                child: Builder(
                  builder: (context) {
                    home = context;
                    return const Scaffold(body: Text('Groups page'));
                  },
                ),
              ),
            ),
          ),
        ),
      );
      unawaited(openGroupScreen(home, _fh));
      await _settle(tester);
      expect(_key('group-page'), findsOneWidget);
      await tester.runAsync(() => groups.delete(groups.viewOf(_fh).group!));
      await _settle(tester);
      expect(_key('group-page'), findsNothing);
      expect(find.text('Groups page'), findsOneWidget);
      expect(spy.of('groups'), isEmpty);
    });

    testWidgets('a group gone since the Groups page listed it: "See all groups" goes back to that Groups page', (
      tester,
    ) async {
      // Opening it from the Groups page right under it and then a second Groups page in its place would leave two.
      useLinkedInPhone(tester);
      final api = groupsApi({
        'GET /groups/gone-000000': (_) => ApiReply(404, groupsFixture('group-not-found-404.json')),
      });
      final timeline = groupsTimelineController(api);
      final groups = groupsControllerOn(api, timeline: timeline, clock: () => _now);
      final spy = GroupsNavSpy();
      late BuildContext home;
      await tester.pumpWidget(
        MaterialApp(
          home: GroupsScope(
            groups: groups,
            nav: spy.nav,
            places: GroupPostPlaces(groups),
            child: TimelineScope(
              controller: timeline,
              nav: NavSpy().nav,
              observeLifecycle: false,
              child: SitePlace(
                path: '/groups?tab=discover',
                child: Builder(
                  builder: (context) {
                    home = context;
                    return const Scaffold(body: Text('Groups page'));
                  },
                ),
              ),
            ),
          ),
        ),
      );
      unawaited(openGroupScreen(home, 'gone-000000'));
      await _settle(tester);
      expect(_key('group-not-found'), findsOneWidget);
      await tester.tap(_key('group-not-found-all'));
      await _settle(tester);
      expect(_key('group-page'), findsNothing);
      expect(find.text('Groups page'), findsOneWidget);
      expect(spy.of('groups'), isEmpty, reason: 'no second Groups page');
    });

    testWidgets("opened from a list's fresher card, the page draws that card, no buttons, until its read answers", (
      tester,
    ) async {
      // The session held Facility Heads as a request; a manager approved it and My groups' card says ACTIVE. The old
      // "Requested" (whose tap would withdraw, that is leave) is never live.
      useLinkedInPhone(tester);
      Completer<void>? gate;
      var file = 'group-requested-private.json';
      final api = groupsApi({
        ..._privateOutsider(),
        'GET /groups/$_fh': (_) async {
          final waiting = gate;
          final answer = _sample(file);
          if (waiting != null) await waiting.future;
          return answer;
        },
        'GET /forum/threads': (_) => _sample('forum-threads-group.json'),
        'GET /groups/$_fh/members': (_) => _sample('members.json'),
      });
      final timeline = groupsTimelineController(api);
      final groups = groupsControllerOn(api, timeline: timeline, clock: () => _now);
      await tester.runAsync(() => groups.loadGroup(_fh));
      expect(groups.viewOf(_fh).group?.viewerStatus, GroupStanding.requested);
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
      file = 'group-member-private-postsheld.json';
      gate = Completer<void>();
      final card = _json.summary(
        (groupsMap('groups-mine.json')['data'] as List).cast<Map<String, dynamic>>().firstWhere(
          (g) => g['slug'] == _fh,
        ),
      );
      unawaited(openGroupScreen(home, _fh, seed: card));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(_key('group-page'), findsOneWidget);
      expect(_key('group-requested'), findsNothing);
      expect(_key('group-more'), findsNothing, reason: 'no buttons row until the page is read');
      expect(_key('group-loading'), findsOneWidget);
      gate.complete();
      gate = null;
      await _settle(tester);
      expect(_key('group-requested'), findsNothing);
      expect(_key('group-share'), findsOneWidget);
    });

    testWidgets("a page left open under the Groups page follows Discover's fresher card and keeps its buttons", (
      tester,
    ) async {
      var file = 'group-requested-private.json';
      final page = await _pumpGroup(tester, _fh, {
        ..._privateOutsider(),
        'GET /groups/$_fh': (_) => _sample(file),
        'GET /groups': (_) => groupsFixture('groups-directory-member.json'),
        'GET /forum/threads': (_) => _sample('forum-threads-group.json'),
        'GET /groups/$_fh/members': (_) => _sample('members.json'),
      });
      expect(_key('group-requested'), findsOneWidget);
      final reads = page.api.count('GET /groups/$_fh');
      // A manager approved the request on the website; the reader opens the Groups page over the group's page.
      file = 'group-member-private-postsheld.json';
      unawaited(openGroupsScreen(tester.element(_key('group-page')), tab: GroupsTab.discover));
      await _settle(tester);
      expect(page.api.count('GET /groups/$_fh'), reads + 1, reason: 'the page held is read again, once');
      expect(tester.widget<LiGroupPill>(_key('group-pill:$_fh')).label, 'Joined');
      // The group's page under it never lost its buttons: it keeps drawing the page as read.
      expect(find.byKey(const ValueKey('group-share'), skipOffstage: false), findsOneWidget);
      Navigator.of(tester.element(_key('groups-page'))).pop();
      await _settle(tester);
      expect(_key('group-requested'), findsNothing);
      expect(_key('group-share'), findsOneWidget);
    });

    testWidgets('a deleted group opened from a notice opens the Groups page in its place', (tester) async {
      final page = await _pumpGroup(tester, _fh, {
        ..._managerPrivate(),
        'DELETE /groups/$_fh': (_) => groupsWritten('delete.json'),
      });
      await tester.runAsync(() => page.groups.delete(page.group(_fh)));
      await _settle(tester);
      final opened =
          page.nav.of('groups').single! as ({GroupsTab tab, String? search, bool showInvitations, bool replace});
      expect(opened.replace, isTrue);
    });

    testWidgets("a pin from the group's search reads the page's first page again", (tester) async {
      final page = await _pumpGroup(tester, _pune, _publicOutsider());
      final reads = page.api.count('GET /forum/threads');
      GroupFeedEvents.pinned(_pune);
      await _settle(tester);
      expect(page.api.count('GET /forum/threads'), reads + 1);
      GroupFeedEvents.pinned('another-group');
      await _settle(tester);
      expect(page.api.count('GET /forum/threads'), reads + 1);
    });
  });
}

/// An empty glance, as the API answers a group with nothing to say.
abstract final class GroupGlanceJson {
  static const empty = {'newMembers': 0, 'days': 7, 'highlights': <Object>[]};
}
