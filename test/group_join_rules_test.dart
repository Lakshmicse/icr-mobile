/// Automatic approval, how members join (GROUPS.md §2.16): the page opens on the saved rules; each setting sends its
/// own body (ADMIN alone, ANYONE with the limits, CRITERIA with both, an unticked limit null, an empty number 0); the
/// criteria sheets; NO_CRITERIA and a lost connection said at the top. On the real controllers over one fake API
/// (settlement S5).
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/features/groups/data/group_models.dart';
import 'package:icr_mobile/features/groups/groups_controller.dart';
import 'package:icr_mobile/features/groups/manage/join_rules_screen.dart';

import 'helpers/account_harness.dart';
import 'helpers/groups_harness.dart';

const _fh = facilityHeadsSlug;
const _put = 'PUT /groups/$_fh/join-rules';

/// The owner's page with the join rules [rules] (the saved setting is ADMIN when none is given).
Map<String, Object?> _owner([Map<String, Object?>? rules]) {
  final page = groupsMap('group-owner-private.json');
  final saved = {...(page['joinRules'] as Map<String, dynamic>), ...?rules};
  return {...page, 'joinApproval': saved['approval'], 'joinRules': saved};
}

/// The API's answer to a PUT: the group with the rules as sent (the API keeps what it was sent here).
Object? _saved(ApiCall call) => _owner({
  'approval': call.json['approval'],
  'industries': call.json['industries'] ?? <Object>[],
  'jobTitles': call.json['jobTitles'] ?? <Object>[],
  'skills': call.json['skills'] ?? <Object>[],
  'needsPhoto': call.json['needsPhoto'] ?? false,
  'minConnections': call.json['minConnections'],
  'maxGroups': call.json['maxGroups'],
});

class _Page {
  _Page(this.api);

  final FakeApi api;
  late final GroupsController groups;
  GroupDetail? popped;
  bool closed = false;

  Future<void> open(WidgetTester tester) async {
    final timeline = groupsTimelineController(api);
    groups = groupsControllerOn(api, timeline: timeline);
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
    unawaited(
      openGroupJoinRules(home, groups.viewOf(_fh).group!).then((g) {
        popped = g;
        closed = true;
      }),
    );
    await settleGroups(tester);
  }
}

FakeApi _api({Map<String, Object?>? rules, ApiHandler? put}) => groupsApi({
  'GET /groups/$_fh': (_) => _owner(rules),
  _put: put ?? _saved,
  'GET /job-titles': (_) => [
    {'id': 't1', 'name': 'Facility Manager', 'active': true},
    {'id': 't2', 'name': 'Head of Facilities', 'active': true},
    {'id': 't3', 'name': 'Energy Manager', 'active': true},
    {'id': 't4', 'name': 'Retired title', 'active': false},
  ],
});

/// The page's own list (a sheet has one of its own).
final _list = find.descendant(of: find.byKey(const ValueKey('rules-page')), matching: find.byType(Scrollable)).first;

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _save(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('rules-save')));
  await settleGroups(tester);
}

/// A radio option's chosen state (its semantics).
void _expectChosen(WidgetTester tester, String id, bool chosen) =>
    expect(tester.getSemantics(find.byKey(ValueKey('rules-option:$id'))), isSemantics(isChecked: chosen));

void main() {
  group('the rules\' words', () {
    test('typed job titles and skills are trimmed, single-spaced, cut and kept once ignoring case', () {
      expect(cleanJoinWords(['  Chief   Engineer ', 'chief engineer', 'HVAC', ''], count: 20, max: 100), [
        'Chief Engineer',
        'HVAC',
      ]);
      expect(cleanJoinWords(['abcdef'], count: 20, max: 3), ['abc']);
      expect(cleanJoinWords(['a', 'b', 'c'], count: 2, max: 60), ['a', 'b']);
      expect(joinWordKey('  Head   OF Facilities '), 'head of facilities');
    });

    test('a typed number is held to 0..max; empty is 0', () {
      expect(wholeNumber('10', 500), 10);
      expect(wholeNumber('999', 500), 500);
      expect(wholeNumber('', 100), 0);
      expect(wholeNumber('abc', 100), 0);
    });
  });

  testWidgets('opens on the saved setting; ADMIN sends the approval alone and says so', (tester) async {
    final semantics = tester.ensureSemantics();
    final page = _Page(_api());
    await page.open(tester);

    expect(find.byKey(const ValueKey('rules-page')), findsOneWidget);
    expect(find.text('Automatic approval'), findsOneWidget);
    expect(find.text('Select how members join this group'), findsOneWidget);
    expect(find.text('Anyone can join without approval'), findsOneWidget);
    expect(find.text('People join as soon as they press Join.'), findsOneWidget);
    expect(find.text('Only members who meet the criteria'), findsOneWidget);
    expect(
      find.text(
        'People who match the industries, job titles or skills you choose join at once. Everyone else asks to join.',
      ),
      findsOneWidget,
    );
    expect(find.text('Members require admin approval'), findsOneWidget);
    expect(find.text('Every request to join waits for an owner or a manager to approve it.'), findsOneWidget);
    _expectChosen(tester, 'admin', true);
    _expectChosen(tester, 'anyone', false);
    expect(find.text('Criteria'), findsNothing);
    expect(find.text('Profile limits'), findsNothing);

    await _save(tester);
    expect(page.api.last(_put).json, {'approval': 'ADMIN'});
    expect(find.text('Requests to join now wait for an admin.'), findsOneWidget);
    expect(page.closed, isTrue);
    expect(page.popped?.joinRules?.approval, GroupJoinApproval.admin);
    semantics.dispose();
  });

  testWidgets('ANYONE sends the profile limits only; a limit is held to its most, an unticked one is null', (
    tester,
  ) async {
    final page = _Page(_api());
    await page.open(tester);
    await _tap(tester, find.byKey(const ValueKey('rules-option:anyone')));
    expect(find.text('Profile limits'), findsOneWidget);
    expect(find.text('Members must also meet these to join without approval.'), findsOneWidget);
    expect(find.text('Criteria'), findsNothing);
    expect(find.text('Profile photo'), findsOneWidget);
    expect(find.text('They have a profile photo.'), findsOneWidget);
    expect(find.text('Minimum number of connections'), findsOneWidget);
    expect(find.text('Limited number of group memberships'), findsOneWidget);
    // The numbers start at 10 and 20 and wait while their limit is not ticked.
    final connections = find.descendant(
      of: find.byKey(const ValueKey('rules-connections-field')),
      matching: find.byType(TextField),
    );
    expect(tester.widget<TextField>(connections).controller!.text, '10');
    expect(tester.widget<TextField>(connections).enabled, isFalse);

    await _tap(tester, find.byKey(const ValueKey('rules-photo')));
    await _tap(tester, find.byKey(const ValueKey('rules-connections')));
    expect(tester.widget<TextField>(connections).enabled, isTrue);
    await tester.enterText(connections, '999');
    await tester.pump();
    await _save(tester);
    expect(page.api.last(_put).json, {
      'approval': 'ANYONE',
      'needsPhoto': true,
      'minConnections': 500,
      'maxGroups': null,
    });
    expect(find.text('Anyone can now join the group without approval.'), findsOneWidget);
    expect(page.popped?.joinRules?.minConnections, 500);
  });

  testWidgets('an empty number box sends 0', (tester) async {
    final page = _Page(_api(rules: {'approval': 'ANYONE', 'maxGroups': 20}));
    await page.open(tester);
    expect(find.text('Profile limits'), findsOneWidget);
    final groupsBox = find.descendant(
      of: find.byKey(const ValueKey('rules-groups-field')),
      matching: find.byType(TextField),
    );
    expect(tester.widget<TextField>(groupsBox).controller!.text, '20');
    await tester.enterText(groupsBox, '');
    await tester.pump();
    await _save(tester);
    expect(page.api.last(_put).json, {
      'approval': 'ANYONE',
      'needsPhoto': false,
      'minConnections': null,
      'maxGroups': 0,
    });
  });

  testWidgets('CRITERIA: nothing to match waits; the sheets add industries, titles and skills; a chip removes', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final page = _Page(_api());
    await page.open(tester);
    await _tap(tester, find.byKey(const ValueKey('rules-option:criteria')));
    expect(find.text('Criteria'), findsOneWidget);
    expect(
      find.text(
        'Members who meet any of these criteria are approved automatically. Everyone else asks to join, and an admin '
        'decides.',
      ),
      findsOneWidget,
    );
    expect(find.text('Industries'), findsOneWidget);
    expect(find.text('Members who work in one of these industries. Up to 10.'), findsOneWidget);
    expect(find.text('Job titles'), findsOneWidget);
    expect(find.text('Members whose current job title includes one of these.'), findsOneWidget);
    expect(find.text('Skill keywords'), findsOneWidget);
    expect(find.text('Members with a skill that includes one of these words.'), findsOneWidget);
    expect(find.text('Add at least one industry, job title or skill keyword.'), findsOneWidget);
    // Profile limits come with criteria too.
    expect(find.text('Profile limits'), findsOneWidget);
    await _save(tester);
    expect(page.api.count(_put), 0);

    // Industries: ticked in the sheet, drawn at once.
    await _tap(tester, find.byKey(const ValueKey('rules-add-industry')));
    expect(find.byKey(const ValueKey('rules-industry-option:FM_SERVICES')), findsOneWidget);
    for (final key in ['FM_SERVICES', 'CRE_SERVICES']) {
      await tester.tap(find.byKey(ValueKey('rules-industry-option:$key')));
      await tester.pumpAndSettle();
    }
    expect(
      tester.getSemantics(find.byKey(const ValueKey('rules-industry-option:CRE_SERVICES'))),
      isSemantics(isChecked: true),
    );
    // The sheet fills the test's short screen: closed as the back button closes it.
    Navigator.of(tester.element(find.byKey(const ValueKey('group-sheet')))).pop();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('rules-industry:FM_SERVICES')), findsOneWidget);
    expect(find.text('Facility management services'), findsOneWidget);
    expect(find.text('Add at least one industry, job title or skill keyword.'), findsNothing);

    // A suggested title, then a typed one.
    await _tap(tester, find.byKey(const ValueKey('rules-add-title')));
    await settleGroups(tester);
    expect(find.text('Type a job title'), findsOneWidget);
    expect(find.text('Retired title'), findsNothing);
    await tester.enterText(find.byKey(const ValueKey('rules-title-field')), 'facil');
    await tester.pump();
    expect(find.text('Energy Manager'), findsNothing);
    await tester.tap(find.text('Facility Manager'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('rules-title:0')), findsOneWidget);
    await _tap(tester, find.byKey(const ValueKey('rules-add-title')));
    await settleGroups(tester);
    // A title already chosen is not offered again.
    expect(find.text('Facility Manager'), findsOneWidget);
    await tester.enterText(find.byKey(const ValueKey('rules-title-field')), '  Chief   Engineer ');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(find.text('Chief Engineer'), findsOneWidget);

    // A skill, then the same words again (kept once).
    for (final words in ['HVAC', 'hvac']) {
      await _tap(tester, find.byKey(const ValueKey('rules-add-skill')));
      expect(find.text('Type a skill and press Enter'), findsOneWidget);
      await tester.enterText(find.byKey(const ValueKey('rules-skill-field')), words);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
    }
    expect(find.byKey(const ValueKey('rules-skill:0')), findsOneWidget);
    expect(find.byKey(const ValueKey('rules-skill:1')), findsNothing);

    // A chip removes its value.
    await _tap(tester, find.byKey(const ValueKey('rules-industry:CRE_SERVICES')));
    expect(find.byKey(const ValueKey('rules-industry:CRE_SERVICES')), findsNothing);
    expect(find.bySemanticsLabel('Remove Facility management services'), findsOneWidget);

    await _save(tester);
    expect(page.api.last(_put).json, {
      'approval': 'CRITERIA',
      'industries': ['FM_SERVICES'],
      'jobTitles': ['Facility Manager', 'Chief Engineer'],
      'skills': ['HVAC'],
      'needsPhoto': false,
      'minConnections': null,
      'maxGroups': null,
    });
    expect(find.text('Members who meet your criteria now join without approval.'), findsOneWidget);
    expect(page.popped?.joinRules?.jobTitles, ['Facility Manager', 'Chief Engineer']);
    semantics.dispose();
  });

  testWidgets('ten industries: no "Add industry"; the saved criteria open as chips', (tester) async {
    final ten = ['CRE_SERVICES', 'FM_SERVICES', 'CORPORATE_OCCUPIER', 'DEVELOPER', 'REIT_INVESTOR'];
    final more = ['COWORKING', 'RETAIL_MALL', 'HOSPITALITY', 'HEALTHCARE', 'DATA_CENTRE'];
    final page = _Page(
      _api(
        rules: {
          'approval': 'CRITERIA',
          'industries': [...ten, ...more],
          'skills': ['BMS'],
        },
      ),
    );
    await page.open(tester);
    expect(find.byKey(const ValueKey('rules-industry:DATA_CENTRE')), findsOneWidget);
    expect(find.byKey(const ValueKey('rules-add-industry')), findsNothing);
    await tester.scrollUntilVisible(find.byKey(const ValueKey('rules-skill:0')), 120, scrollable: _list);
    expect(find.text('BMS'), findsOneWidget);
  });

  testWidgets("NO_CRITERIA is said at the top in the API's words; a lost connection in the page's", (tester) async {
    var coded = true;
    final page = _Page(
      _api(
        rules: {
          'approval': 'CRITERIA',
          'skills': ['BMS'],
        },
        put: (_) => coded
            ? ApiReply(groupsStatus('written/no-criteria-400.json'), groupsWritten('no-criteria-400.json'))
            : ApiReply.refusal(502, 'Bad gateway'),
      ),
    );
    await page.open(tester);
    await _save(tester);
    expect(find.byKey(const ValueKey('rules-error')), findsOneWidget);
    expect(
      find.text('Add at least one industry, job title or skill keyword, or choose another way for members to join.'),
      findsOneWidget,
    );
    expect(page.closed, isFalse);

    coded = false;
    await _save(tester);
    expect(find.text('Your changes could not be saved. Try again.'), findsOneWidget);
    expect(page.closed, isFalse);
  });

  testWidgets('back leaves without saving', (tester) async {
    final page = _Page(_api());
    await page.open(tester);
    await _tap(tester, find.byKey(const ValueKey('rules-option:anyone')));
    await tester.tap(find.byKey(const ValueKey('li-toolbar-back')).last);
    await tester.pumpAndSettle();
    expect(page.closed, isTrue);
    expect(page.popped, isNull);
    expect(page.api.count(_put), 0);
  });
}
