// My Mentoring's Overview as it is drawn (owner, 10 Dec 2026), in the app's own fonts on the design's phone: where a
// card heading's words sit, and the rating's stars, as the website draws them.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/fonts.dart';
import 'helpers/mentoring_cast.dart';
import 'helpers/overview_world.dart';

/// How far [text]'s right side stands from [card]'s right edge.
double _gap(WidgetTester tester, String card, String text) {
  final box = find.byKey(ValueKey(card));
  return tester.getRect(box).right - tester.getRect(find.descendant(of: box, matching: find.text(text)).first).right;
}

void main() {
  setUpAll(loadAppFonts);
  useDesignClock();

  testWidgets("a heading's note and link sit at the card's right edge, and a long title keeps one line", (
    tester,
  ) async {
    await pumpOverview(tester, menteeOverviewWorld(), designHeight: 6000);
    // A note sits on the edge; a link keeps only its own 4 dp of touch padding from it.
    expect(_gap(tester, 'overview-figures', 'Private to You'), moreOrLessEquals(0, epsilon: 0.5));
    expect(_gap(tester, 'overview-up-next', 'View Calendar'), moreOrLessEquals(4, epsilon: 0.5));
    expect(_gap(tester, 'overview-my-mentors', 'Find Another'), moreOrLessEquals(4, epsilon: 0.5));
    expect(_gap(tester, 'overview-saved', '1'), moreOrLessEquals(0, epsilon: 0.5));
    // "Development Goals" beside "1 of 2 Achieved" and "Add Goal": one line, as tall as "My Mentors".
    expect(tester.getRect(find.text('Development Goals')).height, tester.getRect(find.text('My Mentors')).height);
  });

  testWidgets('the rating is drawn in filled stars, and the figure with one, as the website draws them', (
    tester,
  ) async {
    await pumpOverview(tester, mentorOverviewWorld(), designHeight: 6000);
    Finder stars(String card) =>
        find.descendant(of: find.byKey(ValueKey(card)), matching: find.byIcon(Icons.star_rounded));
    expect(stars('overview-reputation'), findsNWidgets(5));
    expect(stars('overview-figures'), findsOneWidget);
  });
}
