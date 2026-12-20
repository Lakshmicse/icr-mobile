/// The application at the foot of the become-a-mentor page as the website draws it since 7 Dec 2026 (MENT-1, MENT-2):
/// the standing as a word with a dot (no chip), a bar with "{done} of {total}" beside it, the steps, what is still
/// needed, the code of conduct, the one caption the website keeps under Submit, and "raise it with ICR" under it all.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/features/account/widgets/account_kit.dart' show CoverBand;
import 'package:icr_mobile/features/mentorship_my/widgets/kit.dart' show MentoringColors, StatusPill;

import 'become_mentor_fakes.dart';
import 'helpers/fonts.dart';
import 'mentoring_fakes.dart';

final _application = find.byKey(const ValueKey('application'));
Finder _inApplication(Finder f) => find.descendant(of: _application, matching: f);

Future<void> _tapKey(WidgetTester tester, String key) async {
  final f = find.byKey(ValueKey(key));
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await settle(tester);
}

void main() {
  setUpAll(() async {
    await loadAppFonts();
    CoverBand.loadArt = false;
  });

  testWidgets('the steps: a held profile reads "Not Listed Yet"', (tester) async {
    await pumpBecomeMentor(tester, completeWorld(status: 'PENDING'));
    expect(_inApplication(find.text('Not Listed Yet')), findsOneWidget);
    expect(find.text('ICR Is Taking a Look'), findsNothing);
  });

  testWidgets('the steps: any other reads "Listed in the Directory"', (tester) async {
    await pumpBecomeMentor(tester, MentorWorld());
    expect(_inApplication(find.text('Listed in the Directory')), findsOneWidget);
    for (final step in ['My Profile', 'Code of Conduct']) {
      expect(_inApplication(find.text(step)), findsOneWidget, reason: step);
    }
  });

  testWidgets('a bar with "2 of 3" beside it, spoken as "2 of 3 steps completed"', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpBecomeMentor(tester, completeWorld());
    await _tapKey(tester, 'conduct-check');
    expect(find.byKey(const ValueKey('steps-bar')), findsOneWidget);
    final bar = tester.widget<LinearProgressIndicator>(find.byKey(const ValueKey('steps-bar')));
    expect(bar.value, closeTo(2 / 3, 0.001));
    expect(bar.semanticsLabel, '2 of 3 steps completed');
    expect(find.text('2 of 3'), findsOneWidget);
    expect(find.text('2 of 3 steps completed'), findsNothing, reason: 'spoken only, as the website\'s aria-label');
    expect(find.bySemanticsLabel(RegExp('2 of 3 steps completed')), findsOneWidget);
    handle.dispose();
  });

  testWidgets('the standing is a word with a dot, not a chip; with no profile it has not started', (tester) async {
    await pumpBecomeMentor(tester, MentorWorld());
    final status = find.byKey(const ValueKey('application-status'));
    expect(find.descendant(of: status, matching: find.text('Not Started')), findsOneWidget);
    expect(_inApplication(find.byType(StatusPill)), findsNothing);
    expect(_inApplication(find.text('My Application')), findsOneWidget);
  });

  testWidgets('a listed profile\'s application reads "Listed" beside its title', (tester) async {
    await pumpBecomeMentor(tester, completeWorld(status: 'APPROVED')..conductAccepted = true);
    final status = find.byKey(const ValueKey('application-status'));
    expect(find.descendant(of: status, matching: find.text('Listed')), findsOneWidget);
    expect(_inApplication(find.byType(StatusPill)), findsNothing);
  });

  testWidgets('"Still Needed to List My Profile" while it can be sent', (tester) async {
    await pumpBecomeMentor(tester, MentorWorld());
    expect(_inApplication(find.text('Still Needed to List My Profile')), findsOneWidget);
    expect(find.text('Required to List My Profile'), findsNothing);
  });

  testWidgets('"Still Missing from My Card" on a listed profile', (tester) async {
    final w = completeWorld(status: 'APPROVED')
      ..conductAccepted = true
      ..conductVersion = '2026.1'
      ..languages = [];
    await pumpBecomeMentor(tester, w);
    expect(_inApplication(find.text('Still Missing from My Card')), findsOneWidget);
    expect(find.text('Missing from My Card'), findsNothing);
  });

  testWidgets('an accepted code reads "Accepted · version" in green words, not a chip', (tester) async {
    await pumpBecomeMentor(
      tester,
      completeWorld(status: 'APPROVED')
        ..conductAccepted = true
        ..conductVersion = '2026.2',
    );
    final accepted = find.byKey(const ValueKey('conduct-accepted'));
    expect(tester.widget<Text>(accepted).data, 'Accepted · 2026.2');
    expect(tester.widget<Text>(accepted).style?.color, MentoringColors.green);
  });

  testWidgets('no caption under the button but the turned-down one (owner question Q2)', (tester) async {
    await pumpBecomeMentor(tester, MentorWorld());
    expect(find.byKey(const ValueKey('submit-hint')), findsNothing);
    for (final gone in [
      'Complete the items above to list your profile.',
      'Select the declaration to list your profile.',
      'Your profile goes live as soon as you list it. Your acceptance is recorded with it.',
    ]) {
      expect(find.text(gone), findsNothing, reason: gone);
    }
  });

  testWidgets('a ready profile that was not turned down has no caption under the button either', (tester) async {
    await pumpBecomeMentor(tester, completeWorld());
    await _tapKey(tester, 'conduct-check');
    expect(find.byKey(const ValueKey('submit-hint')), findsNothing, reason: 'ready, but not turned down');
  });

  testWidgets('a turned-down profile that is ready says ICR will look again before it is listed', (tester) async {
    await pumpBecomeMentor(
      tester,
      completeWorld(status: 'REJECTED')
        ..conductAccepted = true
        ..conductVersion = '2026.1',
    );
    expect(find.byKey(const ValueKey('submit-hint')), findsNothing, reason: 'not ready until declared');
    await _tapKey(tester, 'conduct-check');
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('submit-hint'))).data,
      'ICR turned this profile down, so the team will look at it again before it is listed.',
    );
  });

  testWidgets('under it all, "raise it with ICR" opens My Mentoring', (tester) async {
    final (_, rec) = await pumpBecomeMentor(tester, MentorWorld());
    final line = find.byKey(const ValueKey('raise-line'));
    expect(
      tester.widget<Text>(line).textSpan!.toPlainText(includePlaceholders: false),
      'Worried about something in a mentoring relationship? You can  from any pairing, and the other person is '
      'never told.',
    );
    expect(find.text('raise it with ICR'), findsOneWidget);
    expect(find.textContaining('The other person is never notified.'), findsNothing);
    await _tapKey(tester, 'raise-concern');
    expect(rec.sites, ['/mentorship/my']);
  });

  testWidgets('the old headings are gone: no "Check and List", no "My ICR Profile"', (tester) async {
    await pumpBecomeMentor(tester, MentorWorld());
    expect(find.text('Check and List'), findsNothing);
    expect(find.text('My ICR Profile'), findsNothing);
    expect(find.text('Mentoring'), findsNothing);
  });
}
