import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/api/api_error.dart';
import 'package:icr_mobile/core/theme/app_theme.dart';
import 'package:icr_mobile/features/mentorship/mentorship_models.dart';
import 'package:icr_mobile/features/mentorship/widgets/mentor_card.dart';
import 'package:icr_mobile/features/mentorship/widgets/mentor_save_button.dart';

import 'helpers/fonts.dart';
import 'mentor_directory_fakes.dart';

/// The mentor card's opt-in parts, as the website's `MentorShelfCard` draws them: the ribbon ("FEATURED", else "TOP
/// MENTOR"), the standing line ("★ 4.8 (12 reviews)", "3 sessions delivered", "New to the directory") and the save
/// heart. My Mentoring draws the card without them, so its look must not move.
void main() {
  setUpAll(loadAppFonts);

  Mentor mentor({
    String id = 'm1',
    String? userId = 'u-m1',
    String name = 'Asha Rao',
    bool featured = false,
    bool topMentor = false,
    double rating = 4.8,
    int ratingCount = 12,
    int sessionsCompleted = 18,
    bool saved = false,
  }) => Mentor(
    id: id,
    userId: userId,
    name: name,
    role: 'Head of Facilities @ CBRE',
    expertise: const ['Energy Management', 'HVAC'],
    featured: featured,
    topMentor: topMentor,
    rating: rating,
    ratingCount: ratingCount,
    sessionsCompleted: sessionsCompleted,
    saved: saved,
  );

  Future<void> pumpCard(WidgetTester tester, Widget card, {double width = 170}) async {
    windowOf(tester, const Size(390, 600));
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            // As a row draws it: as tall as its content (the card's column would fill the window otherwise).
            child: SizedBox(
              width: width,
              child: IntrinsicHeight(child: card),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  final ribbon = find.byKey(const ValueKey('mentor-card-ribbon'));
  final standing = find.byKey(const ValueKey('mentor-card-standing'));
  final heart = find.byKey(const ValueKey('mentor-card-save'));

  group('the ribbon', () {
    testWidgets('reads FEATURED over TOP MENTOR, with the website\'s sentence for it', (tester) async {
      await pumpCard(
        tester,
        MentorCard(mentor: mentor(featured: true, topMentor: true), onTap: () {}, showStanding: true),
      );
      expect(find.text('FEATURED'), findsOneWidget);
      expect(find.text('TOP MENTOR'), findsNothing);
      expect(find.bySemanticsLabel('A featured placement on ICR'), findsOneWidget);
    });

    testWidgets('reads TOP MENTOR for a Top Mentor', (tester) async {
      await pumpCard(tester, MentorCard(mentor: mentor(topMentor: true), onTap: () {}, showStanding: true));
      expect(find.text('TOP MENTOR'), findsOneWidget);
      expect(
        find.bySemanticsLabel('Rated 4.5 or higher by three or more mentees across ten or more sessions.'),
        findsOneWidget,
      );
    });

    testWidgets('is not drawn when neither applies', (tester) async {
      await pumpCard(tester, MentorCard(mentor: mentor(), onTap: () {}, showStanding: true));
      expect(ribbon, findsNothing);
    });
  });

  group('the standing line', () {
    Future<String> lineOf(WidgetTester tester, Mentor m) async {
      await pumpCard(tester, MentorCard(mentor: m, onTap: () {}, showStanding: true));
      final texts = tester.widgetList<Text>(find.descendant(of: standing, matching: find.byType(Text)));
      return texts.map((t) => t.data).join(' ');
    }

    testWidgets('with reviews: the star, the rating to one place and the reviews', (tester) async {
      expect(await lineOf(tester, mentor(rating: 4.83, ratingCount: 12)), '4.8 (12 reviews)');
      expect(find.descendant(of: standing, matching: find.byIcon(Icons.star_rounded)), findsOneWidget);
      expect(await lineOf(tester, mentor(rating: 5, ratingCount: 1)), '5.0 (1 review)');
    });

    testWidgets('without reviews: the sessions delivered, in the singular for one', (tester) async {
      expect(await lineOf(tester, mentor(ratingCount: 0, rating: 0, sessionsCompleted: 3)), '3 sessions delivered');
      expect(find.descendant(of: standing, matching: find.byIcon(Icons.star_rounded)), findsNothing);
      expect(await lineOf(tester, mentor(ratingCount: 0, rating: 0, sessionsCompleted: 1)), '1 session delivered');
    });

    testWidgets('with neither: New to the directory', (tester) async {
      expect(await lineOf(tester, mentor(ratingCount: 0, rating: 0, sessionsCompleted: 0)), 'New to the directory');
    });
  });

  group('the heart', () {
    testWidgets('saves from Find Mentors\' list and fills', (tester) async {
      final repo = RecordingDirectory(matchedAnswer: const MatchedMentors());
      await pumpDirectory(tester, repo, SiteCalls());
      final first = find.byType(MentorCard).first;
      final firstHeart = find.descendant(of: first, matching: heart);
      expect(find.descendant(of: firstHeart, matching: find.byIcon(Icons.favorite_border)), findsOneWidget);
      // One pair of words wherever the heart is drawn, in Title Case as on the mentor's page (X1).
      expect(find.descendant(of: first, matching: find.bySemanticsLabel('Save Mentor')), findsOneWidget);

      await tester.tap(firstHeart);
      await tester.pumpAndSettle();

      expect(repo.saves, [('rajesh', true)]);
      expect(find.descendant(of: firstHeart, matching: find.byIcon(Icons.favorite)), findsOneWidget);
      expect(find.descendant(of: first, matching: find.bySemanticsLabel('Remove Saved Mentor')), findsOneWidget);
      // The profile under it was not opened.
      expect(find.byType(SnackBar), findsNothing);
    });

    testWidgets('a refused save takes the heart back and says why', (tester) async {
      final repo = RecordingDirectory(
        matchedAnswer: const MatchedMentors(),
        saveError: ApiError('Staff accounts cannot save mentors.', statusCode: 403),
      );
      final calls = SiteCalls();
      await pumpDirectory(tester, repo, calls);
      final firstHeart = find.descendant(of: find.byType(MentorCard).first, matching: heart);

      await tester.tap(firstHeart);
      await tester.pumpAndSettle();

      expect(repo.saves, [('rajesh', true)]);
      expect(find.descendant(of: firstHeart, matching: find.byIcon(Icons.favorite_border)), findsOneWidget);
      expect(find.text('Staff accounts cannot save mentors.'), findsOneWidget);
      expect(calls.mentors, isEmpty);
    });

    testWidgets('is left off the viewer\'s own card', (tester) async {
      windowOf(tester, const Size(390, 600));
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(),
          home: Scaffold(
            body: Align(
              alignment: Alignment.topCenter,
              child: MentorRow(
                left: mentor(id: 'me', userId: 'u-me', name: 'Pooja Professional'),
                right: mentor(id: 'other', userId: 'u-other', name: 'Asha Rao'),
                onOpen: (_) {},
                viewerId: 'u-me',
                showStanding: true,
                onSave: (_) {},
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      final cards = find.byType(MentorCard);
      expect(find.descendant(of: cards.at(0), matching: find.byType(MentorSaveButton)), findsNothing);
      expect(find.descendant(of: cards.at(1), matching: find.byType(MentorSaveButton)), findsOneWidget);
    });
  });

  group('My Mentoring\'s card (no ribbon, no standing line, no heart)', () {
    testWidgets('draws none of them and keeps its height', (tester) async {
      await pumpCard(tester, MentorCard(mentor: mentor(featured: true), onTap: () {}));
      expect(ribbon, findsNothing);
      expect(standing, findsNothing);
      expect(heart, findsNothing);
      expect(find.byType(MentorSaveButton), findsNothing);

      // The name stands where it always did: inside the 1 dp border, under the 81 dp head (the photo's top, the photo
      // and 3 dp).
      final card = tester.getRect(find.byType(MentorCard));
      final name = tester.getRect(find.text('Asha Rao'));
      expect(name.top - card.top, closeTo(1 + 81, 0.01));
      final plain = card.height;

      // The same card with the parts is taller by the head's growth and the standing line, and only then.
      await pumpCard(tester, MentorCard(mentor: mentor(featured: true), onTap: () {}, showStanding: true));
      final grown = tester.getRect(find.byType(MentorCard));
      expect(
        tester.getRect(find.text('Asha Rao')).top - grown.top,
        closeTo(1 + 81 + MentorCard.standingHeadGrowth, 0.01),
      );
      expect(grown.height, greaterThan(plain));

      await pumpCard(
        tester,
        MentorCard(mentor: mentor(featured: true), onTap: () {}, showStanding: false, onSave: null),
      );
      expect(tester.getRect(find.byType(MentorCard)).height, plain);
    });
  });

  group('at 360 by 800', () {
    testWidgets('Find Mentors lays out its cards with nothing overflowing, the ribbon clear of the name', (
      tester,
    ) async {
      await pumpDirectory(tester, RecordingDirectory(), SiteCalls(), size: const Size(360, 800));
      expect(tester.takeException(), isNull);
      final scroll = find.descendant(of: find.byType(CustomScrollView), matching: find.byType(Scrollable)).first;
      var checked = 0;
      // Lisa (featured) and David (a Top Mentor) are in the list; the matched shelf has none with a ribbon.
      for (final name in ['Lisa Cheng', 'David Kim']) {
        await tester.scrollUntilVisible(find.text(name), 200, scrollable: scroll);
        await tester.pumpAndSettle();
        final card = find.ancestor(of: find.text(name), matching: find.byType(MentorCard));
        final pill = find.descendant(of: card, matching: ribbon);
        expect(pill, findsOneWidget, reason: name);
        final pillRect = tester.getRect(pill);
        final nameRect = tester.getRect(find.text(name));
        expect(pillRect.overlaps(nameRect), isFalse, reason: '$name: $pillRect against $nameRect');
        expect(pillRect.bottom, lessThanOrEqualTo(nameRect.top), reason: name);
        checked++;
      }
      expect(checked, 2);
      expect(tester.takeException(), isNull);
    });
  });
}
