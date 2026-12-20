import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/widgets/search_field.dart';
import 'package:icr_mobile/core/widgets/section_heading.dart';
import 'package:icr_mobile/features/mentorship/mentorship_models.dart';
import 'package:icr_mobile/features/mentorship/widgets/matched_shelf.dart';
import 'package:icr_mobile/features/mentorship/widgets/mentor_card.dart';
import 'package:icr_mobile/features/mentorship/widgets/mentor_save_button.dart';

import 'helpers/fonts.dart';
import 'mentor_directory_fakes.dart';

/// "Matched to My Goals" (the website's "Matched to your goals", `MentorDiscovery.tsx`): up to four mentors the API
/// ranks against the member's goals, over the directory while nothing narrows it; on a plan without the matching, the
/// website's line and See Plans.
void main() {
  setUpAll(loadAppFonts);

  group('the repository', () {
    Map<String, Object Function(dynamic)> routes({
      Object Function(dynamic)? access,
      Object Function(dynamic)? recommended,
    }) => {
      'GET /mentorship/mentors/saved/ids': (_) => {
        'ids': ['m2'],
      },
      'GET /mentorship/mentees/me/access': ?access,
      'GET /mentorship/mentors/recommended': ?recommended,
    };

    Object allowed(dynamic _) => {
      'tier': 'GOLD',
      'capabilities': {'mentorshipUnlimited': true, 'mentorshipSmartMatch': true},
    };

    test('a plan without the matching is locked, and the ranking is never asked', () async {
      final api = DirectoryApi(
        routes(
          access: (_) => {
            'tier': 'FREE',
            'capabilities': {'mentorshipUnlimited': false, 'mentorshipSmartMatch': false},
          },
          recommended: (_) => [mentorRow('m1', 'Asha', 'Rao')],
        ),
      );
      final matched = await directoryRepo(api).matched();
      expect(matched.locked, isTrue);
      expect(matched.mentors, isEmpty);
      expect(api.asked('GET /mentorship/mentors/recommended'), isFalse);
    });

    test('a 403 from the ranking is locked too', () async {
      final api = DirectoryApi(routes(access: allowed, recommended: (_) => (403, '{"message":"Career Pro only"}')));
      final matched = await directoryRepo(api).matched();
      expect(matched.locked, isTrue);
      expect(matched.mentors, isEmpty);
    });

    test('any other failure is no shelf and no lock', () async {
      final failing = DirectoryApi(routes(access: allowed, recommended: (_) => (500, '{"message":"Down"}')));
      final a = await directoryRepo(failing).matched();
      expect(a.locked, isFalse);
      expect(a.mentors, isEmpty);

      // The access read failing (here: not routed) is the same.
      final noAccess = DirectoryApi(routes(recommended: (_) => [mentorRow('m1', 'Asha', 'Rao')]));
      final b = await directoryRepo(noAccess).matched();
      expect(b.locked, isFalse);
      expect(b.mentors, isEmpty);
      expect(noAccess.asked('GET /mentorship/mentors/recommended'), isFalse);
    });

    test('the first four, with their standing and the hearts painted from the saved ids', () async {
      final api = DirectoryApi(
        routes(
          access: allowed,
          recommended: (_) => [
            for (var i = 1; i <= 6; i++)
              {
                ...mentorRow('m$i', 'Mentor', 'Number$i', sessionsCompleted: i, ratingCount: 0),
                'matchScore': 90 - i,
                'signals': <String>[],
              },
          ],
        ),
      );
      final matched = await directoryRepo(api).matched();
      expect(matched.locked, isFalse);
      expect(matched.mentors.map((m) => m.id), ['m1', 'm2', 'm3', 'm4']);
      expect(matched.mentors.map((m) => m.saved), [false, true, false, false]);
      expect(matched.mentors[2].sessionsCompleted, 3);
      expect(matched.mentors[2].standing.text, '3 sessions delivered');
    });
  });

  group('Find Mentors', () {
    final shelf = find.byType(MatchedShelf);

    testWidgets('shows four matched mentors with their hearts while nothing narrows the list', (tester) async {
      await pumpDirectory(tester, RecordingDirectory(), SiteCalls());
      expect(find.text('Matched to My Goals'), findsOneWidget);
      final cards = find.descendant(of: shelf, matching: find.byType(MentorCard));
      expect(cards, findsNWidgets(4));
      expect(find.descendant(of: shelf, matching: find.byType(MentorSaveButton)), findsNWidgets(4));
      expect(
        find.descendant(of: shelf, matching: find.byKey(const ValueKey('mentor-card-standing'))),
        findsNWidgets(4),
      );
      // Above the list.
      final list = find.byType(MentorCard).at(4);
      expect(tester.getRect(cards.last).bottom, lessThan(tester.getRect(list).top));
    });

    testWidgets('a heart in the shelf saves that mentor', (tester) async {
      final repo = RecordingDirectory();
      await pumpDirectory(tester, repo, SiteCalls());
      await tester.tap(find.descendant(of: shelf, matching: find.byType(MentorSaveButton)).first);
      await tester.pumpAndSettle();
      expect(repo.saves, [('sophia', true)]);
      expect(find.descendant(of: shelf, matching: find.byIcon(Icons.favorite)), findsOneWidget);
    });

    testWidgets('leaves once a domain narrows the list', (tester) async {
      await pumpDirectory(tester, RecordingDirectory(), SiteCalls());
      await tester.tap(find.text('Energy Management'));
      await tester.pumpAndSettle();
      expect(shelf, findsNothing);
    });

    testWidgets('leaves once words are searched', (tester) async {
      await pumpDirectory(tester, RecordingDirectory(), SiteCalls());
      final box = find.descendant(of: find.byType(IcrSearchField), matching: find.byType(TextField));
      await tester.enterText(box, 'Lisa');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
      expect(shelf, findsNothing);
    });

    testWidgets('leaves once a city is chosen', (tester) async {
      await pumpDirectory(tester, RecordingDirectory(), SiteCalls());
      await tester.tap(find.byKey(const ValueKey('city-chip')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('city-known-Pune')));
      await tester.pumpAndSettle();
      expect(shelf, findsNothing);
    });

    testWidgets('leaves once the sheet filters, and comes back when the filters go', (tester) async {
      await pumpDirectory(tester, RecordingDirectory(), SiteCalls());
      await tester.tap(find.byKey(const ValueKey('filters-chip')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('filter-top')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Show Mentors'));
      await tester.pumpAndSettle();
      expect(shelf, findsNothing);

      await tester.tap(find.byKey(const ValueKey('filtered-by-clear')));
      await tester.pumpAndSettle();
      expect(shelf, findsOneWidget);
    });

    testWidgets('stays when only the sort changes', (tester) async {
      final repo = RecordingDirectory();
      await pumpDirectory(tester, repo, SiteCalls());
      await tester.tap(find.byKey(const ValueKey('sort-chip')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Newest'));
      await tester.pumpAndSettle();
      expect(repo.last.sort, MentorSort.createdAt);
      expect(shelf, findsOneWidget);
    });

    testWidgets('on a plan without the matching: the website\'s line, and See Plans opens the plans', (tester) async {
      final calls = SiteCalls();
      await pumpDirectory(tester, RecordingDirectory(matchedAnswer: const MatchedMentors(locked: true)), calls);
      // A lone line, as the website's: no heading promising matches over it.
      expect(find.text('Matched to My Goals'), findsNothing);
      expect(find.text('Career Pro ranks the whole directory against your goals.'), findsOneWidget);
      expect(find.descendant(of: shelf, matching: find.byType(Hairline)), findsOneWidget);
      expect(find.descendant(of: shelf, matching: find.byType(MentorCard)), findsNothing);
      await tester.tap(find.text('See Plans'));
      await tester.pumpAndSettle();
      expect(calls.sites, ['/career/plans']);
    });

    testWidgets('with nothing matched and no lock there is no shelf', (tester) async {
      await pumpDirectory(tester, RecordingDirectory(matchedAnswer: const MatchedMentors()), SiteCalls());
      expect(find.text('Matched to My Goals'), findsNothing);
      expect(find.byType(MentorCard), findsWidgets);
    });
  });
}
