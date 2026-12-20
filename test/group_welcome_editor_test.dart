/// Welcome new members, the welcome note editor (GROUPS.md §2.17): Save only for new words, PATCH { welcomeNote } with
/// the trimmed words or '' to remove, the cut at 1,000 and its count, a refusal said at the top. On the real
/// controllers over one fake API (settlement S5).
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/features/groups/data/group_models.dart';
import 'package:icr_mobile/features/groups/groups_controller.dart';
import 'package:icr_mobile/features/groups/manage/welcome_note_editor.dart';

import 'helpers/account_harness.dart';
import 'helpers/groups_harness.dart';

const _fh = facilityHeadsSlug;
const _patch = 'PATCH /groups/$_fh';

/// A manager's page of the group with a welcome note (`written/group-welcome-note-manager.json`), or the owner's
/// without one.
Map<String, Object?> _page({bool note = true}) => note
    ? groupsWritten('group-welcome-note-manager.json') as Map<String, Object?>
    : groupsMap('group-owner-private.json');

class _Editor {
  _Editor(this.api);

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
      openGroupWelcomeEditor(home, groups.viewOf(_fh).group!).then((g) {
        popped = g;
        closed = true;
      }),
    );
    await settleGroups(tester);
  }
}

FakeApi _api({bool note = true, ApiHandler? patch}) => groupsApi({
  'GET /groups/$_fh': (_) => _page(note: note),
  _patch:
      patch ??
      (call) => {
        ..._page(note: note),
        'welcomeNote': (call.json['welcomeNote'] as String).isEmpty ? null : call.json['welcomeNote'],
      },
});

final _field = find.descendant(of: find.byKey(const ValueKey('welcome-field')), matching: find.byType(TextField));

String _typed(WidgetTester tester) => tester.widget<TextField>(_field).controller!.text;

Future<void> _save(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('welcome-save')));
  await settleGroups(tester);
}

void main() {
  const saved = 'Welcome to Facility Heads Bengaluru! Say hello and tell us which campus you look after.';

  testWidgets('opens on the saved note with its words, its count and "Remove note"; Save waits for new words', (
    tester,
  ) async {
    final editor = _Editor(_api());
    await editor.open(tester);

    expect(find.byKey(const ValueKey('welcome-editor')), findsOneWidget);
    expect(find.text('Welcome new members'), findsOneWidget);
    expect(find.text('Each new member of Facility Heads Bengaluru receives this note when they join.'), findsOneWidget);
    expect(_typed(tester), saved);
    expect(find.text('${saved.length}/1,000'), findsOneWidget);
    expect(find.byKey(const ValueKey('welcome-remove')), findsOneWidget);
    expect(find.text('Remove note'), findsOneWidget);
    await _save(tester);
    expect(editor.api.count(_patch), 0);

    // The same words with spaces around them are not new either.
    await tester.enterText(_field, '  $saved  ');
    await tester.pump();
    await _save(tester);
    expect(editor.api.count(_patch), 0);
  });

  testWidgets('Save sends the trimmed words, says so and closes with the group as saved', (tester) async {
    final editor = _Editor(_api());
    await editor.open(tester);
    await tester.enterText(_field, '  Welcome! Introduce yourself.\nTell us your campus.  ');
    await tester.pump();
    await _save(tester);
    expect(editor.api.last(_patch).json, {'welcomeNote': 'Welcome! Introduce yourself.\nTell us your campus.'});
    expect(find.text('Welcome note saved. New members will receive it when they join.'), findsOneWidget);
    expect(editor.closed, isTrue);
    expect(editor.popped?.welcomeNote, 'Welcome! Introduce yourself.\nTell us your campus.');
    expect(editor.groups.viewOf(_fh).group?.welcomeNote, 'Welcome! Introduce yourself.\nTell us your campus.');
  });

  testWidgets('"Remove note" sends an empty note, says so and closes', (tester) async {
    final editor = _Editor(_api());
    await editor.open(tester);
    await tester.tap(find.byKey(const ValueKey('welcome-remove')));
    await settleGroups(tester);
    expect(editor.api.last(_patch).json, {'welcomeNote': ''});
    expect(find.text('Welcome note removed.'), findsOneWidget);
    expect(editor.closed, isTrue);
    expect(editor.popped?.welcomeNote, isNull);
  });

  testWidgets('with no note: the hint, no "Remove note", and Save waits for words', (tester) async {
    final editor = _Editor(_api(note: false));
    await editor.open(tester);
    expect(find.text('E.g., Welcome! Introduce yourself and tell us which sites you look after.'), findsOneWidget);
    expect(find.byKey(const ValueKey('welcome-remove')), findsNothing);
    expect(find.text('0/1,000'), findsOneWidget);
    await tester.enterText(_field, '   ');
    await tester.pump();
    await _save(tester);
    expect(editor.api.count(_patch), 0);
    await tester.enterText(_field, 'Hello');
    await tester.pump();
    await _save(tester);
    expect(editor.api.last(_patch).json, {'welcomeNote': 'Hello'});
  });

  testWidgets('the note is cut at 1,000 characters and counted', (tester) async {
    final editor = _Editor(_api(note: false));
    await editor.open(tester);
    await tester.enterText(_field, 'a' * 1200);
    await tester.pump();
    expect(_typed(tester).length, 1000);
    expect(find.text('1,000/1,000'), findsOneWidget);
  });

  testWidgets("a refusal is said at the top in the API's words; a lost connection in the page's", (tester) async {
    var coded = true;
    final editor = _Editor(
      _api(
        patch: (_) => coded
            ? ApiReply.refusal(403, "Only this group's owners and managers can do that.", code: 'GROUP.NOT_MANAGER')
            : ApiReply.refusal(502, 'Bad gateway'),
      ),
    );
    await editor.open(tester);
    await tester.enterText(_field, 'New words');
    await tester.pump();
    await _save(tester);
    expect(find.byKey(const ValueKey('li-notice')), findsOneWidget);
    expect(find.text("Only this group's owners and managers can do that."), findsOneWidget);
    expect(editor.closed, isFalse);

    coded = false;
    await _save(tester);
    expect(find.text('The note could not be saved. Try again.'), findsOneWidget);
    expect(editor.closed, isFalse);
  });
}
