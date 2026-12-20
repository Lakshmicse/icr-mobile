// Join step of fix round 3 (10 Dec 2026): the line under a mentor's name on the Overview's My Mentors card is their
// title at their company, else the company, else the headline, as the website's MyMentorsCard draws it
// (`mentorPerson`: `designation: m.mentor.title`, `companyName: m.mentor.company?.name`, `fallbackLine:
// m.mentor.headline`). It is the same line the Mentors tab gives a mentor (DC1-6, `mentorRoleLine`). Pooja
// Professional's Overview, mentored by Aarav Khanna. Only ICR's local test personas.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/mentoring_cast.dart';
import 'helpers/overview_world.dart';

/// Pooja's Overview, Aarav's pairing sent with [mentor] laid over his person.
OverviewWorld _world(Map<String, Object?> mentor) {
  final w = menteeOverviewWorld();
  final pairing = w.pairings.single;
  pairing['mentor'] = {...(pairing['mentor']! as Map<String, Object?>), ...mentor};
  return w;
}

Finder _inCard(String text) =>
    find.descendant(of: find.byKey(const ValueKey('my-mentor-pair-aarav')), matching: find.text(text));

void main() {
  useDesignClock();

  testWidgets('a mentor as the API sends a pairing\'s (no title): the company, not the headline', (tester) async {
    await pumpOverview(
      tester,
      _world({
        'title': null,
        'company': {'name': 'Greenleaf Facility Services', 'logoUrl': null},
      }),
    );
    expect(find.byKey(const ValueKey('my-mentor-pair-aarav')), findsOneWidget);
    expect(_inCard('Greenleaf Facility Services'), findsOneWidget);
    expect(_inCard(Cast.aarav.headline), findsNothing);
  });

  testWidgets('a title and a company read "{title} at {company}"', (tester) async {
    await pumpOverview(
      tester,
      _world({
        'title': 'Head of Facilities',
        'company': {'name': 'Greenleaf Facility Services', 'logoUrl': null},
      }),
    );
    expect(_inCard('Head of Facilities at Greenleaf Facility Services'), findsOneWidget);
    expect(_inCard(Cast.aarav.headline), findsNothing);
  });

  testWidgets('neither: the headline, as before', (tester) async {
    await pumpOverview(tester, _world({'title': null, 'company': null}));
    expect(_inCard(Cast.aarav.headline), findsOneWidget);
  });
}
