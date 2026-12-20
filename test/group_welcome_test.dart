// GROUPS.md §2.10.2 (the page builder's, §8.2): the welcome note screen: the picture, "Welcome to <group name>",
// "Group admin sent you this note" and the note whole, its line breaks kept, under the group's logo and name; the
// toast right after a join (join/join_flows.dart adds none of its own); Continue, the X and Back closing it; Continue
// opening the group's page in its place when it was opened from a list; and the opener's website path.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/util/screen_trail.dart' show SitePlace;
import 'package:icr_mobile/features/groups/data/group_json.dart';
import 'package:icr_mobile/features/groups/data/group_models.dart';
import 'package:icr_mobile/features/groups/join/join_flows.dart' show GroupFlowWords;
import 'package:icr_mobile/features/groups/page/page_words.dart';
import 'package:icr_mobile/features/groups/page/welcome_note_screen.dart';
import 'package:icr_mobile/features/timeline/look/li_group_art.dart';

import 'helpers/fonts.dart';
import 'helpers/groups_harness.dart';
import 'helpers/li_phone.dart';

const _pune = puneSlug;
const _json = GroupJson(apiBase: 'http://api.test/api/v1');

/// A note of three paragraphs, its line breaks the admin's.
const _note =
    'Welcome, and thank you for joining.\n\nSay hello in a post and tell us which sites you look after.\n'
    'Please read the rules before your first post.';

Finder _key(String key) => find.byKey(ValueKey(key));

Finder _toast(String text) => find.descendant(of: _key('li-toast'), matching: find.text(text));

/// The group with every photo taken out (a widget test has no network to fetch one).
GroupDetail get _group {
  final json = groupsMap('group-member-public.json');
  final group = Map<String, dynamic>.of(json)..['logoUrl'] = null;
  return _json.detail(group);
}

GroupWelcome _welcome([String note = _note]) => GroupWelcome(note: note, receivedAt: DateTime.utc(2026, 12, 4, 5));

class _Home {
  _Home(this.nav);

  final GroupsNavSpy nav;
  late BuildContext context;
}

/// A page standing in for the one the screen is opened over, under the groups' scope.
Future<_Home> _pumpHome(WidgetTester tester) async {
  useLinkedInPhone(tester);
  final api = groupsApi({});
  final timeline = groupsTimelineController(api);
  final groups = groupsControllerOn(api, timeline: timeline);
  final home = _Home(GroupsNavSpy());
  await tester.pumpWidget(
    groupsApp(
      timeline,
      groups,
      Builder(
        builder: (context) {
          home.context = context;
          return const Text('the page under it');
        },
      ),
      nav: home.nav.nav,
    ),
  );
  return home;
}

Future<void> _settle(WidgetTester tester) async {
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
  await tester.pumpAndSettle();
}

/// The screen opened over the home page, as the join flow and the welcome card open it.
Future<_Home> _open(
  WidgetTester tester, {
  bool justJoined = false,
  bool openGroupAfter = false,
  GroupWelcome? welcome,
}) async {
  final home = await _pumpHome(tester);
  unawaited(
    openGroupWelcome(
      home.context,
      _group,
      welcome ?? _welcome(),
      justJoined: justJoined,
      openGroupAfter: openGroupAfter,
    ),
  );
  await _settle(tester);
  return home;
}

void main() {
  setUpAll(loadAppFonts);

  testWidgets("the picture, the welcome with the group's name, and the note whole under the group's logo and name", (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await _open(tester);
    expect(_key('group-welcome-page'), findsOneWidget);
    expect(find.byWidgetPredicate((w) => w is GroupIllustration && w.kind == GroupArtKind.members), findsOneWidget);
    final headline = find.text('Welcome to Pune Site Heads (preview)');
    expect(headline, findsOneWidget);
    expect(tester.getSemantics(headline), isSemantics(isHeader: true));
    expect(find.text(GroupPageWords.adminSentNote), findsOneWidget);
    final card = _key('group-welcome-note');
    final note = find.descendant(of: card, matching: find.text(_note));
    expect(note, findsOneWidget);
    expect(tester.widget<Text>(note).maxLines, isNull);
    expect(find.descendant(of: card, matching: find.text('Pune Site Heads (preview)')), findsOneWidget);
    expect(find.descendant(of: card, matching: find.byType(GroupLogoArt)), findsOneWidget);
    // The card holds the whole note: its last line ends inside the card, and the card under the sub-heading.
    expect(tester.getRect(note).bottom, lessThanOrEqualTo(tester.getRect(card).bottom));
    expect(tester.getRect(card).top, greaterThan(tester.getRect(find.text(GroupPageWords.adminSentNote)).bottom));
    expect(tester.getRect(find.text(GroupPageWords.adminSentNote)).top, greaterThan(tester.getRect(headline).bottom));
    expect(find.text(GroupPageWords.continueToGroup), findsOneWidget);
    expect(find.bySemanticsLabel(GroupPageWords.close), findsOneWidget);
    // No toast unless the screen follows a join.
    expect(_key('li-toast'), findsNothing);
    semantics.dispose();
  });

  testWidgets('right after a join, "Group successfully joined." shows over the foot until it goes', (tester) async {
    await _open(tester, justJoined: true);
    expect(_toast(GroupFlowWords.joined), findsOneWidget);
    expect(
      tester.getRect(_key('li-toast')).bottom,
      greaterThan(tester.getRect(_key('group-welcome-continue')).top),
      reason: 'the toast covers the foot',
    );
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    expect(_key('li-toast'), findsNothing);
    expect(_key('group-welcome-page'), findsOneWidget);
  });

  testWidgets('Continue closes it back to the page it was opened over', (tester) async {
    final home = await _open(tester);
    await tester.tap(_key('group-welcome-continue'));
    await _settle(tester);
    expect(_key('group-welcome-page'), findsNothing);
    expect(find.text('the page under it'), findsOneWidget);
    expect(home.nav.of('group'), isEmpty);
  });

  testWidgets("opened from a list, Continue opens the group's page in its place", (tester) async {
    final home = await _open(tester, openGroupAfter: true);
    await tester.tap(_key('group-welcome-continue'));
    await _settle(tester);
    final call = home.nav.of('group').single! as ({GroupSummary? seed, String slug, GroupLegacyTab? tab, bool replace});
    expect(call.slug, _pune);
    expect(call.replace, isTrue);
    expect(call.tab, isNull);
    expect(call.seed?.slug, _pune);
    expect(call.seed?.name, 'Pune Site Heads (preview)');
  });

  testWidgets('the X closes it', (tester) async {
    final home = await _open(tester, openGroupAfter: true);
    await tester.tap(_key('group-welcome-close'));
    await _settle(tester);
    expect(_key('group-welcome-page'), findsNothing);
    expect(find.text('the page under it'), findsOneWidget);
    expect(home.nav.of('group'), isEmpty);
  });

  testWidgets('Back closes it', (tester) async {
    final home = await _open(tester, openGroupAfter: true);
    await tester.binding.handlePopRoute();
    await _settle(tester);
    expect(_key('group-welcome-page'), findsNothing);
    expect(home.nav.of('group'), isEmpty);
  });

  testWidgets('a long note scrolls whole between the bar and the foot, which stays put', (tester) async {
    final long = [for (var i = 1; i <= 40; i++) 'Line $i of the house rules.'].join('\n');
    await _open(tester, welcome: _welcome(long));
    final pill = tester.getRect(_key('group-welcome-continue'));
    final card = _key('group-welcome-note');
    expect(tester.getRect(card).bottom, greaterThan(pill.top), reason: 'the note runs under the foot at first');
    await tester.drag(find.byType(SingleChildScrollView), const Offset(0, -3000));
    await tester.pumpAndSettle();
    expect(tester.getRect(_key('group-welcome-continue')), pill);
    expect(tester.getRect(card).bottom, lessThan(pill.top));
    final note = find.descendant(of: card, matching: find.text(long));
    expect(tester.getRect(note).bottom, lessThanOrEqualTo(tester.getRect(card).bottom));
  });

  testWidgets("openGroupWelcome pushes it with the group's website path", (tester) async {
    await _open(tester);
    final place = tester.widget<SitePlace>(
      find.ancestor(of: _key('group-welcome-page'), matching: find.byType(SitePlace)),
    );
    expect(place.path, '/groups/$_pune');
  });
}
