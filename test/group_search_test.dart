// GROUPS.md §2.8 (the page builder's, §8.2): the search in a group: the two rows before a search, the query a search
// sends, the results in the group look under a card context with no pin offer, nothing found, a failure, paging,
// "Search all of ICR", a pin from a result, and the opener's website path. Real controllers over the real
// repositories on one fake API answering the samples of test/fixtures/groups/.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/util/screen_trail.dart' show SitePlace;
import 'package:icr_mobile/features/groups/data/group_json.dart';
import 'package:icr_mobile/features/groups/data/group_models.dart';
import 'package:icr_mobile/features/groups/groups_controller.dart';
import 'package:icr_mobile/features/groups/page/group_page_scope.dart';
import 'package:icr_mobile/features/groups/page/group_search_screen.dart';
import 'package:icr_mobile/features/groups/page/page_words.dart';
import 'package:icr_mobile/features/timeline/card/group_card_context.dart';
import 'package:icr_mobile/features/timeline/timeline_controller.dart';

import 'helpers/account_harness.dart';
import 'helpers/fonts.dart';
import 'helpers/groups_harness.dart';
import 'helpers/li_phone.dart';
import 'helpers/timeline_harness.dart' show NavSpy;

const _pune = puneSlug;
const _json = GroupJson(apiBase: 'http://api.test/api/v1');

/// The pinned post the search sample holds.
const _chiller = 'cmwuf3mbl0056mygkjn6s5mvd';

Finder _key(String key) => find.byKey(ValueKey(key));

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

GroupDetail get _member => _json.detail(_offline(groupsMap('group-member-public.json')));

class _Search {
  _Search(this.api, this.groups, this.timeline);

  final FakeApi api;
  final GroupsController groups;
  final TimelineController timeline;
  final nav = GroupsNavSpy();
  final links = NavSpy();
}

/// The search in Pune as the app's only page, its results answered by [threads].
Future<_Search> _pumpSearch(WidgetTester tester, {ApiHandler? threads, GroupDetail? group}) async {
  useLinkedInPhone(tester);
  final api = groupsApi({
    'GET /forum/threads': threads ?? (_) => _offline(groupsMap('forum-threads-group-search.json')),
  });
  final timeline = groupsTimelineController(api);
  final groups = groupsControllerOn(api, timeline: timeline);
  final search = _Search(api, groups, timeline);
  await tester.pumpWidget(
    groupsApp(
      timeline,
      groups,
      GroupSearchScreen(group: group ?? _member),
      nav: search.nav.nav,
      timelineNav: search.links.nav,
    ),
  );
  await _settle(tester);
  return search;
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 3; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
    await tester.pumpAndSettle();
  }
}

/// Types [words] and runs the search with "Search posts in this group".
Future<void> _search(WidgetTester tester, String words) async {
  await tester.enterText(_key('group-search-input'), words);
  await tester.pumpAndSettle();
  await tester.tap(_key('group-search-posts'));
  await _settle(tester);
}

void main() {
  setUpAll(loadAppFonts);

  testWidgets('before a search: the field, focused, and the two rows', (tester) async {
    final search = await _pumpSearch(tester);
    expect(_key('group-search-page'), findsOneWidget);
    final field = tester.widget<TextField>(_key('group-search-input'));
    expect(field.autofocus, isTrue);
    expect(field.decoration?.hintText, GroupPageWords.searchHint);
    expect(find.text(GroupPageWords.searchPosts), findsOneWidget);
    expect(find.text('Search in Pune Site Heads (preview)'), findsOneWidget);
    expect(find.text(GroupPageWords.searchAll), findsOneWidget);
    expect(search.api.count('GET /forum/threads'), 0);
  });

  testWidgets("a search sends the group's slug and the words, and draws the group look under a card context", (
    tester,
  ) async {
    final search = await _pumpSearch(tester);
    await _search(tester, '  chiller ');
    expect(search.api.last('GET /forum/threads').query, {
      'groupSlug': _pune,
      'sort': 'newest',
      'page': 1,
      'limit': 10,
      'search': 'chiller',
    });
    expect(_key('group-search-results'), findsOneWidget);
    expect(_key('li-card:$_chiller'), findsOneWidget);
    expect(find.text(GroupPageWords.searchPosts), findsNothing);
    final context = tester.widget<GroupCardContext>(find.byType(GroupCardContext));
    expect(context.offerPinPostId, isNull);
    expect(context.member, isTrue);
    expect(context.manager, isFalse);
    expect(context.privateGroup, isFalse);
  });

  testWidgets("the keyboard's search key runs the search; no words, no search", (tester) async {
    final search = await _pumpSearch(tester);
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await _settle(tester);
    expect(search.api.count('GET /forum/threads'), 0);
    await tester.tap(_key('group-search-posts'));
    await _settle(tester);
    expect(search.api.count('GET /forum/threads'), 0);
    await tester.enterText(_key('group-search-input'), 'chiller');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await _settle(tester);
    expect(search.api.count('GET /forum/threads'), 1);
    expect(_key('li-card:$_chiller'), findsOneWidget);
  });

  testWidgets('nothing found: "No posts match" and the hint; changing the words brings the rows back', (tester) async {
    final search = await _pumpSearch(tester, threads: (_) => groupsPageJson(const [], limit: 10));
    await _search(tester, 'boilers');
    expect(_key('group-search-empty'), findsOneWidget);
    expect(find.text('No posts match “boilers”'), findsOneWidget);
    expect(find.text(GroupPageWords.noMatchesBody), findsOneWidget);
    await tester.enterText(_key('group-search-input'), 'boiler');
    await tester.pumpAndSettle();
    expect(_key('group-search-empty'), findsNothing);
    expect(find.text(GroupPageWords.searchPosts), findsOneWidget);
    await tester.tap(_key('group-search-posts'));
    await _settle(tester);
    expect(search.api.last('GET /forum/threads').query['search'], 'boiler');
  });

  testWidgets('"Search all of ICR" hands the words to the global search', (tester) async {
    final search = await _pumpSearch(tester);
    await tester.enterText(_key('group-search-input'), 'vendor audits');
    await tester.pumpAndSettle();
    await tester.tap(_key('group-search-all'));
    await _settle(tester);
    expect(search.nav.of('searchAll'), ['vendor audits']);
  });

  testWidgets("a failed search says the API's sentence; Try again reads it again", (tester) async {
    var fail = true;
    final search = await _pumpSearch(
      tester,
      threads: (_) => fail
          ? ApiReply.refusal(500, 'The search could not be run.')
          : _offline(groupsMap('forum-threads-group-search.json')),
    );
    await _search(tester, 'chiller');
    expect(find.text('The search could not be run.'), findsOneWidget);
    fail = false;
    await tester.tap(_key('group-search-retry'));
    await _settle(tester);
    expect(search.api.count('GET /forum/threads'), 2);
    expect(_key('li-card:$_chiller'), findsOneWidget);
  });

  testWidgets('the next page is read while the results end within reach, with the same words, and only once', (
    tester,
  ) async {
    final sample = _offline(groupsMap('forum-threads-group-search.json'));
    final search = await _pumpSearch(
      tester,
      threads: (call) => call.query['page'] == 1
          ? {
              ...sample,
              'meta': {...(sample['meta'] as Map), 'hasNext': true, 'total': 2},
            }
          : groupsPageJson(const [], page: 2, limit: 10, total: 1),
    );
    await _search(tester, 'chiller');
    final reads = search.api.where('GET /forum/threads').toList();
    expect(reads.map((c) => c.query['page']), [1, 2]);
    expect(reads.last.query['search'], 'chiller');
    expect(reads.last.query['groupSlug'], _pune);
    await tester.drag(_key('group-search-results'), const Offset(0, -200));
    await _settle(tester);
    expect(search.api.count('GET /forum/threads'), 2);
    expect(_key('li-card:$_chiller'), findsOneWidget);
  });

  testWidgets("a manager's pin from a result: the toast, the results again, and the group's page told", (tester) async {
    final owner = _json.detail(_offline(groupsMap('group-owner-public.json')));
    final told = <String>[];
    final listening = GroupFeedEvents.stream.listen(told.add);
    addTearDown(listening.cancel);
    final search = await _pumpSearch(tester, group: owner);
    search.api.routes['DELETE /groups/$_pune/posts/$_chiller/pin'] = (_) => groupsWritten('unpin.json');
    await _search(tester, 'chiller');
    final context = tester.widget<GroupCardContext>(find.byType(GroupCardContext));
    expect(context.manager, isTrue);
    expect(context.offerPinPostId, isNull);
    unawaited(
      context.onPin!(tester.element(find.byType(GroupCardContext)), search.timeline.postById(_chiller)!, pin: false),
    );
    await _settle(tester);
    expect(search.api.count('DELETE /groups/$_pune/posts/$_chiller/pin'), 1);
    expect(_toast(GroupPageWords.unpinned), findsOneWidget);
    expect(search.api.count('GET /forum/threads'), 2);
    expect(told, [_pune]);
  });

  testWidgets("a report from a result says the website's sentence", (tester) async {
    await _pumpSearch(tester);
    await _search(tester, 'chiller');
    final context = tester.widget<GroupCardContext>(find.byType(GroupCardContext));
    context.onReported!(tester.element(find.byType(GroupCardContext)));
    await tester.pumpAndSettle();
    expect(_toast(GroupPageWords.reported), findsOneWidget);
  });

  testWidgets("openGroupSearch pushes the search with the group's website path; back closes it", (tester) async {
    useLinkedInPhone(tester);
    final api = groupsApi({});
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
    unawaited(openGroupSearch(home, _member));
    await _settle(tester);
    final place = tester.widget<SitePlace>(
      find.ancestor(of: _key('group-search-page'), matching: find.byType(SitePlace)),
    );
    expect(place.path, '/groups/$_pune');
    await tester.tap(_key('li-toolbar-back'));
    await _settle(tester);
    expect(_key('group-search-page'), findsNothing);
  });
}
