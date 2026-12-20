import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/features/mentorship/api_mentorship_repository.dart';
import 'package:icr_mobile/features/mentorship/mentorship_controller.dart';
import 'package:icr_mobile/features/mentorship/widgets/category_chips.dart';
import 'package:icr_mobile/features/mentorship/widgets/mentor_card.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'helpers/find_mentors_world.dart';
import 'helpers/fonts.dart';

/// Find Mentors' search box suggests as the member types (design 12; the website's `DirectorySearchBar`, 4 Dec 2026).
void main() {
  setUpAll(loadAppFonts);

  Finder row(String key) => find.byKey(ValueKey(key));
  final panel = find.byKey(const ValueKey('mentor-suggestions'));
  const settleMs = Duration(milliseconds: 250);

  Future<void> type(WidgetTester tester, String words) async {
    await tester.enterText(mentorSearchBox, words);
    await tester.pump();
  }

  group('what the controller suggests', () {
    testWidgets('from the second letter, three domains and three companies of the facets, those starting first', (
      tester,
    ) async {
      final c = FindMentorsController(CastDirectory());
      await tester.runAsync(c.start);

      c.typed('e');
      expect(c.suggestions.isEmpty, isTrue, reason: 'one letter suggests nothing');

      c.typed('en');
      // "Energy Management" and "Engineering & Maintenance" start with the words, so they lead "Facility Management",
      // which more mentors hold; "Vendor Management", the fourth, is left out.
      expect(c.suggestions.domains.map((d) => d.label), [
        'Energy Management',
        'Engineering & Maintenance',
        'Facility Management',
      ]);
      expect(c.suggestions.companies.map((d) => d.label), [
        'Enervale Building Services',
        'Greenleaf Facility Services',
      ]);
      expect(c.suggestions.mentors, isEmpty, reason: 'the mentors wait for typing to pause');
      c.dispose(); // its wait is a timer, which must not outlive the test
    });

    testWidgets('the mentors come once typing has paused for the delay, and an answer to older words is dropped', (
      tester,
    ) async {
      final repo = CastDirectory(holdSuggestions: true);
      final c = FindMentorsController(repo);
      await tester.runAsync(c.start);

      c.typed('ene');
      await tester.pump(const Duration(milliseconds: 200));
      expect(repo.suggestionsAsked, isEmpty);
      c.typed('ener'); // typing again restarts the wait
      await tester.pump(const Duration(milliseconds: 200));
      expect(repo.suggestionsAsked, isEmpty);
      await tester.pump(const Duration(milliseconds: 50));
      expect(repo.suggestionsAsked, ['ener']);

      c.typed('enerv');
      await tester.pump(settleMs);
      expect(repo.suggestionsAsked, ['ener', 'enerv']);

      // The newer answer lands first; the older one, coming after, is ignored.
      repo.heldSuggestions[1].complete([castMentors[2]]);
      await tester.pump();
      expect(c.suggestions.mentors.map((m) => m.name), ['Vivek Vendor']);
      repo.heldSuggestions[0].complete([castMentors[0], castMentors[3]]);
      await tester.pump();
      expect(c.suggestions.mentors.map((m) => m.name), ['Vivek Vendor']);
      c.dispose();
    });

    testWidgets('a pick of the domain or the company already in force reads nothing again', (tester) async {
      final repo = CastDirectory();
      final c = FindMentorsController(
        repo,
        category: 'Energy Management',
        company: 'Enervale Building Services',
        companyOnAccount: true,
      );
      await tester.runAsync(c.start);
      final reads = repo.searches.length;
      await tester.runAsync(() => c.pickDomain('Energy Management'));
      await tester.runAsync(() => c.pickCompany('Enervale Building Services'));
      expect(repo.searches.length, reads);
      c.dispose();
    });
  });

  group('the panel', () {
    testWidgets('the box says what it searches', (tester) async {
      await pumpFindMentors(tester, CastDirectory(), FindCalls());
      expect(find.text('Name, company, domain or topic'), findsOneWidget);
      expect(panel, findsNothing);
    });

    testWidgets('from two letters the domains and companies show at once, the mentors 250 ms later, below them', (
      tester,
    ) async {
      final repo = CastDirectory();
      await pumpFindMentors(tester, repo, FindCalls());
      await type(tester, 'ener');

      expect(panel, findsOneWidget);
      expect(row('suggest-domain-Energy Management'), findsOneWidget);
      expect(row('suggest-company-Enervale Building Services'), findsOneWidget);
      expect(find.text('Domain'), findsOneWidget);
      expect(find.text('Company'), findsOneWidget);
      expect(find.text('Mentor'), findsNothing, reason: 'not yet');

      await tester.pump(const Duration(milliseconds: 249));
      expect(find.text('Mentor'), findsNothing);
      await tester.pump(const Duration(milliseconds: 1));
      expect(repo.suggestionsAsked, ['ener']);
      expect(find.text('Mentor'), findsNWidgets(3));

      // Domains, then companies, then mentors: the rows already there do not move.
      final tops = [
        for (final key in [
          'suggest-domain-Energy Management',
          'suggest-company-Enervale Building Services',
          'suggest-mentor-mp-aarav',
          'suggest-mentor-mp-vivek',
          'suggest-mentor-mp-bina',
        ])
          tester.getTopLeft(row(key)).dy,
      ];
      expect(tops, orderedEquals([...tops]..sort()));
      // A mentor's headline sits under the name.
      expect(find.text('Head of Facilities & Sustainability · Greenleaf Facility Services'), findsOneWidget);
    });

    testWidgets('four mentors at most', (tester) async {
      await pumpFindMentors(tester, CastDirectory(), FindCalls());
      await type(tester, 'management');
      await tester.pump(settleMs);
      expect(CastDirectory.matching('management').length, greaterThan(4));
      expect(find.text('Mentor'), findsNWidgets(4));
      expect(row('suggest-mentor-mp-rahul'), findsNothing);
    });

    testWidgets('the mentors already shown stay while newer words wait for theirs', (tester) async {
      final repo = CastDirectory(holdSuggestions: true);
      await pumpFindMentors(tester, repo, FindCalls());
      await type(tester, 'ener');
      await tester.pump(settleMs);
      repo.heldSuggestions.single.complete([castMentors[2]]);
      await tester.pump(); // the answer lands
      await tester.pump(); // and is drawn
      expect(row('suggest-mentor-mp-vivek'), findsOneWidget);

      await type(tester, 'enerv');
      await tester.pump(const Duration(milliseconds: 100));
      expect(row('suggest-mentor-mp-vivek'), findsOneWidget, reason: 'kept until the answer for "enerv"');
    });

    testWidgets('a Domain lights its chip and joins Filtered By; the box goes back to the searched words', (
      tester,
    ) async {
      final repo = CastDirectory();
      await pumpFindMentors(tester, repo, FindCalls(), search: 'chiller');
      await type(tester, 'ener');
      await tester.tap(row('suggest-domain-Energy Management'));
      await tester.pumpAndSettle();

      expect(repo.lastFilters.category, 'Energy Management');
      expect(repo.lastFilters.search, 'chiller', reason: 'the words searched before stay');
      expect(searchBoxText(tester), 'chiller');
      expect(panel, findsNothing, reason: 'a pick leaves the box');
      final lit = find.descendant(of: find.byType(CategoryChipRow), matching: find.text('Energy Management'));
      expect(tester.widget<Text>(lit).style?.color, Colors.white, reason: 'its category chip is the one on');
      expect(find.descendant(of: row('filtered-by-domain'), matching: find.text('Energy Management')), findsOneWidget);
    });

    testWidgets('a Company sends `companies=` and shows "Company: …"', (tester) async {
      final repo = CastDirectory();
      await pumpFindMentors(tester, repo, FindCalls());
      await type(tester, 'ener');
      await tester.tap(row('suggest-company-Enervale Building Services'));
      await tester.pumpAndSettle();

      // One way to send a company since the API matches careers too: `companies`, on an account or not.
      expect(repo.lastFilters.companies, ['Enervale Building Services']);
      expect(ApiMentorshipRepository.directoryQuery(repo.lastFilters)['companies'], 'Enervale Building Services');
      expect(find.text('Company: Enervale Building Services'), findsOneWidget);
      expect(searchBoxText(tester), isEmpty);
      expect(panel, findsNothing);
    });

    testWidgets('a Mentor opens their profile', (tester) async {
      final calls = FindCalls();
      final repo = CastDirectory();
      await pumpFindMentors(tester, repo, calls);
      await type(tester, 'ener');
      await tester.pump(settleMs);
      final reads = repo.searches.length;
      await tester.tap(row('suggest-mentor-mp-aarav'));
      await tester.pumpAndSettle();
      expect(calls.opened, ['mp-aarav']);
      expect(repo.searches.length, reads, reason: 'the list is not narrowed');
      expect(panel, findsNothing);
    });

    testWidgets('the keyboard\'s Search searches the words, shown in Filtered By with a magnifier', (tester) async {
      final repo = CastDirectory();
      await pumpFindMentors(tester, repo, FindCalls());
      await type(tester, 'chiller');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();

      expect(repo.lastFilters.search, 'chiller');
      expect(find.text('3 matches'), findsOneWidget);
      expect(panel, findsNothing);
      final chip = row('filtered-by-words');
      expect(find.descendant(of: chip, matching: find.text('chiller')), findsOneWidget);
      expect(find.descendant(of: chip, matching: find.byIcon(LucideIcons.search)), findsOneWidget);
    });

    testWidgets('the × empties the box and lifts the search', (tester) async {
      final repo = CastDirectory();
      await pumpFindMentors(tester, repo, FindCalls(), search: 'chiller');
      expect(find.text('3 matches'), findsOneWidget);
      await tester.tap(find.byTooltip('Clear Search'));
      await tester.pumpAndSettle();
      expect(searchBoxText(tester), isEmpty);
      expect(repo.lastFilters.search, isEmpty);
      expect(row('filtered-by-words'), findsNothing);
      expect(find.text('48 matches'), findsOneWidget);
    });

    testWidgets('no panel without rows: one letter, or words nothing holds', (tester) async {
      final repo = CastDirectory();
      await pumpFindMentors(tester, repo, FindCalls());
      await type(tester, 'e');
      await tester.pump(settleMs);
      expect(panel, findsNothing);
      expect(repo.suggestionsAsked, isEmpty, reason: 'one letter asks nothing');

      await type(tester, 'zq');
      await tester.pump(settleMs);
      expect(repo.suggestionsAsked, ['zq']);
      expect(panel, findsNothing, reason: 'no "no results" row');
    });

    testWidgets('typed letter by letter, the box keeps the keyboard as the panel comes and goes', (tester) async {
      await pumpFindMentors(tester, CastDirectory(), FindCalls());
      // The keyboard opens once, as a tap opens it; from here every letter comes from the keyboard alone, with no
      // tap and no showKeyboard in between (enterText on the tester opens it again before every entry).
      await tester.showKeyboard(mentorSearchBox);
      final keyboard = tester.testTextInput;

      void stillTyping(String when) {
        expect(keyboard.hasAnyClients, isTrue, reason: 'the box still takes letters $when');
        expect(keyboard.isVisible, isTrue, reason: 'the keyboard stays open $when');
      }

      Future<void> key(String words) async {
        keyboard.enterText(words);
        await tester.pump();
      }

      await key('e');
      expect(panel, findsNothing);
      await key('en');
      expect(panel, findsOneWidget, reason: 'the panel comes with the second letter');
      stillTyping('once the panel is up');
      await key('ene');
      expect(searchBoxText(tester), 'ene', reason: 'the third letter is not lost');
      await tester.pump(settleMs);
      expect(find.text('Mentor'), findsWidgets, reason: 'the mentors land');
      stillTyping('once the mentors land');

      // Back to one letter: the panel goes, and the box still has the keyboard.
      await key('e');
      expect(panel, findsNothing);
      stillTyping('once the panel has gone');
      await key('en');
      expect(searchBoxText(tester), 'en', reason: 'the next letter is not lost');
      expect(panel, findsOneWidget, reason: 'the panel comes back with it');
      stillTyping('once the panel is back');
      await tester.pump(settleMs);
    });

    testWidgets('the panel shows only while the box is in use, and comes back with it', (tester) async {
      final repo = CastDirectory();
      await pumpFindMentors(tester, repo, FindCalls());
      await type(tester, 'ener');
      expect(panel, findsOneWidget);

      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pump();
      expect(panel, findsNothing);

      await tester.tap(mentorSearchBox);
      await tester.pump();
      expect(panel, findsOneWidget);
      await tester.pump(settleMs);
      expect(find.text('Mentor'), findsNWidgets(3));
    });
  });

  group('review D2: leaving the page while the box has the keyboard', () {
    /// Opens the box with the keyboard up (no words, so the page stays in view), does [leave], comes back, and says
    /// whether the box took the keyboard again.
    Future<bool> keyboardBack(WidgetTester tester, Future<void> Function() leave) async {
      await tester.showKeyboard(mentorSearchBox);
      await tester.pump();
      expect(tester.testTextInput.isVisible, isTrue, reason: 'the keyboard is up before leaving');
      await leave();
      await tester.pumpAndSettle();
      tester.state<NavigatorState>(find.byType(Navigator)).pop();
      await tester.pumpAndSettle();
      return tester.widget<TextField>(mentorSearchBox).focusNode!.hasFocus || tester.testTextInput.isVisible;
    }

    testWidgets('back from a mentor\'s profile opened from a card, the keyboard stays shut', (tester) async {
      final calls = _ProfileCalls();
      await pumpFindMentors(tester, CastDirectory(), calls);
      final back = await keyboardBack(tester, () async {
        // The middle of the card (its name and role): the cover's top-left corner is the save heart now, as on the
        // website's directory.
        final card = find.byType(MentorCard).first;
        await tester.tapAt(tester.getCenter(card));
      });
      expect(calls.opened, hasLength(1), reason: 'the card opened the profile');
      expect(back, isFalse);
    });

    testWidgets('so it does once the Filters sheet closes', (tester) async {
      await pumpFindMentors(tester, CastDirectory(), FindCalls());
      final back = await keyboardBack(tester, () => tester.tap(find.byKey(const ValueKey('filters-chip'))));
      expect(back, isFalse);
    });
  });
}

/// Opens a mentor's profile as the app does: a page pushed over Find Mentors.
class _ProfileCalls extends FindCalls {
  @override
  void openMentor(BuildContext context, String id) {
    super.openMentor(context, id);
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const Scaffold(body: Text('Profile'))));
  }
}
