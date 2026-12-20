@Tags(['golden'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/theme/app_theme.dart';
import 'package:icr_mobile/features/feed/demo_feed_repository.dart';
import 'package:icr_mobile/features/feed/widgets/home_header.dart';
import 'package:icr_mobile/features/mentorship/demo_mentorship_repository.dart';
import 'package:icr_mobile/features/mentorship/find_mentors_screen.dart';
import 'package:icr_mobile/features/mentorship/mentorship_controller.dart';
import 'package:icr_mobile/features/mentorship/mentorship_models.dart';
import 'package:icr_mobile/features/mentorship/mentorship_screen.dart';
import 'package:icr_mobile/features/mentorship/widgets/mentor_card.dart';
import 'package:provider/provider.dart';

import '../helpers/fonts.dart';
import '../mentor_directory_fakes.dart';

/// Find Mentors and the Mentorship landing as the website's directory (11 Dec 2026): the full Filters sheet, "Matched
/// to My Goals", the cards' ribbons, standing lines and hearts at 360 dp, and the landing from its second grid down.
void main() {
  setUpAll(loadAppFonts);

  Future<void> precacheAll(WidgetTester tester) async {
    await tester.runAsync(() async {
      for (final element in find.byType(Image).evaluate()) {
        await precacheImage((element.widget as Image).image, element);
      }
    });
    await tester.pumpAndSettle();
  }

  Future<void> pumpFind(WidgetTester tester, FindMentorsController controller) async {
    await tester.runAsync(controller.start);
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildAppTheme(),
        home: FindMentorsScreen(onBack: () {}, onOpenMentor: (context, id) {}, controller: controller, autoLoad: false),
      ),
    );
    await precacheAll(tester);
  }

  // Tall enough for the whole sheet (it takes at most 90% of the screen), every section with a choice made.
  testWidgets('the Filters sheet, every section, at 390 wide', (tester) async {
    windowOf(tester, const Size(390, 1500));
    await pumpFind(
      tester,
      FindMentorsController(
        RecordingDirectory(),
        initial: const MentorFilters(
          topOnly: true,
          audience: 'EARLY_CAREER',
          maxPlanPaisa: 2500000,
          minExperience: 10,
          companies: ['JLL', 'Colliers'],
          certifications: ['LEED AP', 'PMP'],
          mode: 'VIDEO',
          language: 'Hindi',
        ),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('filters-chip')));
    await tester.pumpAndSettle();
    await expectLater(find.byType(BottomSheet), matchesGoldenFile('goldens/find_mentors_sheet_full.png'));
  });

  // The directory as it opens: Matched to My Goals over the list, nothing narrowing it.
  testWidgets('find mentors with Matched to My Goals at 390 × 937', (tester) async {
    windowOf(tester, const Size(390, 937));
    await pumpFind(tester, FindMentorsController(DemoMentorshipRepository()));
    await expectLater(find.byType(FindMentorsScreen), matchesGoldenFile('goldens/find_mentors_matched.png'));
  });

  // Every ribbon and standing line, a saved heart and an unsaved one, at the narrowest phone width.
  testWidgets('the cards\' ribbons, standing lines and hearts at 360 wide', (tester) async {
    windowOf(tester, const Size(360, 800));
    Mentor m(
      String id,
      String name, {
      bool featured = false,
      bool topMentor = false,
      int ratingCount = 0,
      int sessions = 0,
      bool saved = false,
    }) => Mentor(
      id: id,
      userId: 'u-$id',
      name: name,
      role: 'Head of Facilities @ CBRE',
      expertise: const ['Energy Management', 'HVAC', 'ESG Reporting'],
      featured: featured,
      topMentor: topMentor,
      rating: ratingCount > 0 ? 4.8 : 0,
      ratingCount: ratingCount,
      sessionsCompleted: sessions,
      saved: saved,
    );
    final rows = [
      (
        m('a', 'Aarav Khanna', featured: true, ratingCount: 12, saved: true),
        m('b', 'Chetan Iyer', topMentor: true, ratingCount: 1),
      ),
      (m('c', 'Divya Menon', sessions: 3), m('d', 'Farah Siddiqui', sessions: 1)),
      (
        m('e', 'Gopal Rao'),
        m('f', 'Hema Krishnamurthy-Venkataraman', featured: true, topMentor: true, ratingCount: 40),
      ),
    ];
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildAppTheme(),
        home: Scaffold(
          backgroundColor: Colors.white,
          body: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(17, 16, 17, 16),
            child: Column(
              key: const ValueKey('standing-cards'),
              children: [
                for (final (left, right) in rows)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 5),
                    child: MentorRow(
                      left: left,
                      right: right,
                      onOpen: (_) {},
                      onMessage: (_) {},
                      showStanding: true,
                      onSave: (_) {},
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    await precacheAll(tester);
    expect(tester.takeException(), isNull);
    await expectLater(find.byType(Scaffold), matchesGoldenFile('goldens/mentor_cards_standing.png'));
  });

  // The landing from its second grid down: the numbers, New to ICR, the banner, Featured Sessions and the programmes.
  testWidgets('mentorship landing, its lower half, at 390 wide', (tester) async {
    windowOf(tester, const Size(390, 2600));
    final mentorship = MentorshipController(DemoMentorshipRepository());
    await tester.runAsync(mentorship.start);
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildAppTheme(),
        home: ChangeNotifierProvider.value(
          value: mentorship,
          child: MentorshipScreen(
            onBack: () {},
            onOpenMentor: (context, id) {},
            viewer: DemoFeedRepository.me,
            onAccount: () {},
          ),
        ),
      ),
    );
    await precacheAll(tester);
    final grid2 = find.byKey(const ValueKey('view-more-network-2'));
    final position = tester.state<ScrollableState>(find.byType(Scrollable).first).position;
    position.jumpTo(position.pixels + tester.getTopLeft(grid2).dy - HomeHeader.height - 16);
    await tester.pumpAndSettle();
    await precacheAll(tester);
    await expectLater(find.byType(MentorshipScreen), matchesGoldenFile('goldens/mentorship_landing_lower.png'));
  });
}
