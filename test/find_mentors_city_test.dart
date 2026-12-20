import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/features/mentorship/api_mentorship_repository.dart';
import 'package:icr_mobile/features/mentorship/mentorship_controller.dart';

import 'helpers/find_mentors_world.dart';
import 'helpers/fonts.dart';

/// Find Mentors' City pill and sheet (design 13; the website's `CitySearchField`, 4 Dec 2026).
void main() {
  setUpAll(loadAppFonts);

  Finder key(String k) => find.byKey(ValueKey(k));
  final cityField = find.byKey(const ValueKey('city-field'));
  const placesWait = Duration(milliseconds: 300);

  /// A phone tall enough for both lists to be laid out whole (the golden keeps the design's 914).
  Future<void> pump(WidgetTester tester, CastDirectory repo, {String? city}) =>
      pumpFindMentors(tester, repo, FindCalls(), city: city, height: 1400);

  Future<void> openCity(WidgetTester tester) async {
    await tester.tap(key('city-chip'));
    await tester.pumpAndSettle();
  }

  Future<void> typeCity(WidgetTester tester, String words) async {
    await tester.enterText(cityField, words);
    await tester.pump();
  }

  /// The pill's words: "City" alone, or "City:" and the city on the tint.
  List<String> pillWords(WidgetTester tester) => [
    for (final t in tester.widgetList<Text>(find.descendant(of: key('city-chip'), matching: find.byType(Text))))
      t.data ?? '',
  ];

  group('the sheet', () {
    testWidgets('at rest it lists the eight cities most mentors are in, each with its count', (tester) async {
      await pump(tester, CastDirectory());
      expect(pillWords(tester), ['City']);
      await openCity(tester);

      expect(find.text('City'), findsNWidgets(2), reason: 'the pill and the sheet\'s title');
      expect(find.text('Search city'), findsOneWidget);
      expect(find.text('Cities With Mentors'), findsOneWidget);
      for (final city in ['Pune', 'Mumbai', 'Bengaluru', 'Hyderabad', 'Chennai', 'Jaipur', 'Nagpur', 'Puducherry']) {
        expect(key('city-known-$city'), findsOneWidget, reason: city);
      }
      expect(key('city-known-Kanpur'), findsNothing, reason: 'the ninth');
      expect(find.descendant(of: key('city-known-Pune'), matching: find.text('9 mentors')), findsOneWidget);
      expect(find.descendant(of: key('city-known-Puducherry'), matching: find.text('1 mentor')), findsOneWidget);
      expect(find.text('Other Places'), findsNothing);
      expect(find.byTooltip('Clear City'), findsNothing, reason: 'no words and no city yet');
    });

    testWidgets('typing narrows them, those starting with the words first, then the busiest', (tester) async {
      await pump(tester, CastDirectory());
      await openCity(tester);
      await typeCity(tester, 'Pu');
      final order = ['Pune', 'Puducherry', 'Jaipur', 'Nagpur', 'Kanpur'];
      final tops = [for (final c in order) tester.getTopLeft(key('city-known-$c')).dy];
      expect(tops, orderedEquals([...tops]..sort()));
      expect(key('city-known-Mumbai'), findsNothing);
    });

    testWidgets('Other Places come from two letters once typing pauses, without the listed cities, with a hint', (
      tester,
    ) async {
      final repo = CastDirectory();
      await pump(tester, repo);
      await openCity(tester);
      await typeCity(tester, 'P');
      await tester.pump(placesWait);
      expect(repo.placesAsked, isEmpty, reason: 'one letter asks nothing');

      await typeCity(tester, 'Pu');
      await tester.pump(const Duration(milliseconds: 299));
      expect(repo.placesAsked, isEmpty);
      await tester.pump(const Duration(milliseconds: 1));
      expect(repo.placesAsked, ['Pu']);

      expect(find.text('Other Places'), findsOneWidget);
      for (final (place, hint) in [
        ('Pudukkottai', 'Tamil Nadu, India'),
        ('Puri', 'Odisha, India'),
        ('Purnia', 'Bihar, India'),
        ('Pusad', 'Maharashtra, India'),
      ]) {
        expect(
          find.descendant(of: key('city-place-$place'), matching: find.text(hint)),
          findsOneWidget,
          reason: place,
        );
      }
      // Pune and Puducherry, which the search also found, are already under Cities With Mentors.
      expect(key('city-place-Pune'), findsNothing);
      expect(key('city-place-Puducherry'), findsNothing);
      expect(
        tester.getTopLeft(find.text('Other Places')).dy,
        greaterThan(tester.getTopLeft(key('city-known-Kanpur')).dy),
      );
    });

    testWidgets('six places at most', (tester) async {
      await pump(tester, CastDirectory());
      await openCity(tester);
      await typeCity(tester, 'Pa');
      await tester.pump(placesWait);
      final shown = find.byWidgetPredicate((w) {
        final k = w.key;
        return k is ValueKey<String> && k.value.startsWith('city-place-');
      });
      expect(shown, findsNWidgets(6));
    });

    testWidgets('an answer to older words is dropped', (tester) async {
      final repo = CastDirectory(holdPlaces: true);
      await pump(tester, repo);
      await openCity(tester);
      await typeCity(tester, 'Pu');
      await tester.pump(placesWait);
      await typeCity(tester, 'Pur');
      await tester.pump(placesWait);
      expect(repo.placesAsked, ['Pu', 'Pur']);

      repo.heldPlaces[1].complete(castPlaces.where((p) => p.label.startsWith('Pur')).toList());
      await tester.pump();
      await tester.pump();
      repo.heldPlaces[0].complete(castPlaces.where((p) => p.label.startsWith('Pu')).toList());
      await tester.pump();
      await tester.pump();
      expect(key('city-place-Purnia'), findsOneWidget);
      expect(key('city-place-Pudukkottai'), findsNothing, reason: 'the answer to "Pu" came last and was ignored');
    });
  });

  group('what a choice does', () {
    testWidgets('a place filters on its bare city: `city=Dubai`, "City: Dubai" on the pill, a "Dubai" chip', (
      tester,
    ) async {
      final repo = CastDirectory();
      await pump(tester, repo);
      await openCity(tester);
      await typeCity(tester, 'Dub');
      await tester.pump(placesWait);
      expect(
        find.descendant(of: key('city-place-Dubai, United Arab Emirates'), matching: find.byType(Text)),
        findsOneWidget,
        reason: 'a place abroad already names its country: nothing under it',
      );
      await tester.tap(key('city-place-Dubai, United Arab Emirates'));
      await tester.pumpAndSettle();

      expect(find.text('Cities With Mentors'), findsNothing, reason: 'the sheet closed');
      expect(repo.lastFilters.city, 'Dubai');
      expect(ApiMentorshipRepository.directoryQuery(repo.lastFilters)['city'], 'Dubai');
      expect(repo.searches.last.$2, 1);
      expect(pillWords(tester), ['City:', 'Dubai']);
      expect(find.descendant(of: key('filtered-by-city'), matching: find.text('Dubai')), findsOneWidget);
      expect(find.text('Filters (1)'), findsOneWidget);
    });

    testWidgets('a listed city filters in the directory\'s own spelling', (tester) async {
      final repo = CastDirectory();
      await pump(tester, repo);
      await openCity(tester);
      await tester.tap(key('city-known-Pune'));
      await tester.pumpAndSettle();
      expect(repo.lastFilters.city, 'Pune');
      expect(find.text('3 matches'), findsOneWidget);
      expect(pillWords(tester), ['City:', 'Pune']);
    });

    testWidgets('the keyboard\'s Search sets the typed words, in the directory\'s spelling when it holds the city', (
      tester,
    ) async {
      final repo = CastDirectory();
      await pump(tester, repo);
      await openCity(tester);
      await typeCity(tester, 'pune ');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
      expect(repo.lastFilters.city, 'Pune');

      await openCity(tester);
      await typeCity(tester, 'Lonavala');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
      expect(repo.lastFilters.city, 'Lonavala', reason: 'a city the directory does not hold, as typed');
    });

    testWidgets('the field\'s × lifts the city at once', (tester) async {
      final repo = CastDirectory();
      await pump(tester, repo, city: 'Pune');
      expect(repo.lastFilters.city, 'Pune');
      await openCity(tester);
      await tester.tap(find.byTooltip('Clear City'));
      await tester.pumpAndSettle();
      expect(find.text('Cities With Mentors'), findsNothing);
      expect(repo.lastFilters.city, isNull);
      expect(pillWords(tester), ['City']);
      expect(key('filtered-by-city'), findsNothing);
    });

    testWidgets('the field\'s × with words but no city only empties the field', (tester) async {
      final repo = CastDirectory();
      await pump(tester, repo);
      await openCity(tester);
      await typeCity(tester, 'Mum');
      final reads = repo.searches.length;
      await tester.tap(find.byTooltip('Clear City'));
      await tester.pumpAndSettle();
      expect(find.text('Cities With Mentors'), findsOneWidget, reason: 'still open');
      expect(tester.widget<TextField>(cityField).controller!.text, isEmpty);
      expect(key('city-known-Mumbai'), findsOneWidget, reason: 'the busiest are back');
      expect(repo.searches.length, reads);
    });

    // No × on the sheet (design 13, as the head-office picker): the scrim, a drag down and Back close it.
    testWidgets('a tap above the sheet closes it and changes nothing', (tester) async {
      final repo = CastDirectory();
      await pump(tester, repo, city: 'Pune');
      await openCity(tester);
      expect(find.byTooltip('Close'), findsNothing, reason: 'nothing beside the title');
      expect(key('city-close'), findsNothing);
      await typeCity(tester, 'Mum');
      final reads = repo.searches.length;
      final sheetTop = tester.getTopLeft(find.byType(BottomSheet)).dy;
      await tester.tapAt(Offset(200, sheetTop / 2));
      await tester.pumpAndSettle();
      expect(find.text('Cities With Mentors'), findsNothing);
      expect(repo.searches.length, reads);
      expect(repo.lastFilters.city, 'Pune');
      expect(pillWords(tester), ['City:', 'Pune']);
    });

    testWidgets('the city in force is ticked in the list', (tester) async {
      await pump(tester, CastDirectory(), city: 'Pune');
      await openCity(tester);
      expect(find.descendant(of: key('city-known-Pune'), matching: find.byIcon(Icons.check_rounded)), findsOneWidget);
      expect(find.byIcon(Icons.check_rounded), findsOneWidget);
    });

    testWidgets('Find Mentors opened on a city reads it at once', (tester) async {
      final repo = CastDirectory();
      await pump(tester, repo, city: 'Pune');
      expect(repo.searches.single.$1.city, 'Pune');
      expect(find.text('Filters (1)'), findsOneWidget);
    });
  });

  group('the controller', () {
    testWidgets('a blank city lifts it, the same city reads nothing again, and the words are trimmed', (tester) async {
      final repo = CastDirectory();
      final c = FindMentorsController(repo, city: '  ');
      await tester.runAsync(c.start);
      expect(c.filters.city, isNull);
      await tester.runAsync(() => c.setCity(' Pune '));
      expect(c.filters.city, 'Pune');
      final reads = repo.searches.length;
      await tester.runAsync(() => c.setCity('Pune'));
      expect(repo.searches.length, reads);
      await tester.runAsync(() => c.setCity(''));
      expect(c.filters.city, isNull);
      c.dispose();
    });
  });
}
