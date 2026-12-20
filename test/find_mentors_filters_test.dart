import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/widgets/chips.dart';
import 'package:icr_mobile/features/mentorship/api_mentorship_repository.dart';
import 'package:icr_mobile/features/mentorship/mentorship_controller.dart';
import 'package:icr_mobile/features/mentorship/mentorship_models.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'helpers/find_mentors_world.dart';
import 'helpers/fonts.dart';
import 'helpers/layout_audit.dart';

/// Find Mentors' "Filtered By" row (design 14; the website's `ActiveFilters`, 4 Dec 2026).
void main() {
  setUpAll(loadAppFonts);

  Finder key(String k) => find.byKey(ValueKey(k));

  /// Every filter the row draws, with words searched and a sort chosen. "Free slot only" left the website on
  /// 27 Oct 2026 and is no filter any more, so `availableOnly` draws nothing.
  const everything = MentorFilters(
    search: 'chiller',
    category: 'Energy Management',
    city: 'Pune',
    topOnly: true,
    audience: 'EARLY_CAREER',
    maxPlanPaisa: 2500000,
    minExperience: 10,
    companies: ['Greenleaf Facility Services'],
    certifications: ['LEED AP'],
    mode: 'VIDEO',
    language: 'Hindi',
    availableOnly: true,
    sort: MentorSort.sessionsCompleted,
  );

  /// Find Mentors drawn over a controller already on [filters].
  Future<FindMentorsController> pumpOn(
    WidgetTester tester,
    CastDirectory repo,
    MentorFilters filters, {
    double width = 411,
  }) async {
    final c = FindMentorsController(repo, search: filters.search);
    await tester.runAsync(() async {
      await c.start();
      await c.setFilters(filters);
    });
    await pumpFindMentors(tester, repo, FindCalls(), controller: c, width: width, height: 1000);
    return c;
  }

  /// The website's `ActiveFilters` order.
  const order = [
    'words',
    'domain',
    'city',
    'top',
    'audience',
    'budget',
    'experience',
    'company',
    'certification',
    'mode',
    'language',
  ];

  group('what it draws', () {
    test('the filters in force, in the design\'s order and words; the sort is none of them', () {
      expect(activeMentorFilters(everything).map((f) => (f.kind.name, f.label)), [
        ('words', 'chiller'),
        ('domain', 'Energy Management'),
        ('city', 'Pune'),
        ('top', 'Top Mentors'),
        ('audience', 'Early Career'),
        ('budget', 'Under ₹25,000'),
        ('experience', 'Exp: 10+ Yrs'),
        ('company', 'Company: Greenleaf Facility Services'),
        ('certification', 'LEED AP'),
        ('mode', 'Video Call'),
        ('language', 'Hindi'),
      ]);
      expect(activeMentorFilters(const MentorFilters(sort: MentorSort.createdAt)), isEmpty);
    });

    testWidgets('"Filtered By", a chip per filter with its circled ×, the words with a magnifier, then Clear All', (
      tester,
    ) async {
      final c = await pumpOn(tester, CastDirectory(), everything);
      expect(find.text('Filtered By'), findsOneWidget);
      // Reading order: line by line, left to right.
      final chips = [for (final k in order) key('filtered-by-$k')];
      final at = [for (final chip in chips) tester.getTopLeft(chip)];
      for (var i = 1; i < at.length; i++) {
        final before = at[i - 1];
        final now = at[i];
        expect(
          now.dy > before.dy + 1 || (now.dy - before.dy).abs() <= 1 && now.dx > before.dx,
          isTrue,
          reason: order[i],
        );
      }
      for (final chip in chips) {
        expect(find.descendant(of: chip, matching: find.byIcon(LucideIcons.circleX)), findsOneWidget);
      }
      expect(find.descendant(of: key('filtered-by-words'), matching: find.byIcon(LucideIcons.search)), findsOneWidget);
      expect(find.descendant(of: key('filtered-by-domain'), matching: find.byIcon(LucideIcons.search)), findsNothing);
      final clear = tester.getTopLeft(find.text('Clear All'));
      expect(clear.dy > at.last.dy + 1 || clear.dx > at.last.dx, isTrue, reason: 'Clear All comes last');
      expect(tester.getTopLeft(find.text('Filtered By')).dy, lessThanOrEqualTo(at.first.dy + 6));
      c.dispose();
    });

    testWidgets('nothing filters, no row; a sort alone is no filter', (tester) async {
      final c = await pumpOn(tester, CastDirectory(), const MentorFilters(sort: MentorSort.yearsExperience));
      expect(key('filtered-by'), findsNothing);
      expect(find.text('Filtered By'), findsNothing);
      c.dispose();
    });

    testWidgets('the filter row holds Filters, Sort and City; every other filter is in Filtered By', (tester) async {
      final c = await pumpOn(tester, CastDirectory(), everything);
      final inRow = find.descendant(of: find.byType(ChipRow), matching: find.byType(IcrChip));
      expect(inRow, findsNWidgets(3));
      expect(
        find.descendant(of: find.byType(ChipRow), matching: find.text('Pune')),
        findsOneWidget,
        reason: 'City',
      );
      expect(find.text('Free Slot'), findsNothing, reason: 'no such filter since 27 Oct 2026');
      for (final moved in ['Company: Greenleaf Facility Services', 'Exp: 10+ Yrs', 'Top Mentors', 'Under ₹25,000']) {
        expect(
          find.descendant(of: find.byType(ChipRow), matching: find.text(moved)),
          findsNothing,
          reason: moved,
        );
        expect(
          find.descendant(of: key('filtered-by'), matching: find.text(moved)),
          findsOneWidget,
          reason: moved,
        );
      }
      c.dispose();
    });

    testWidgets('"Filters (n)" counts one per chip in Filtered By, never the words', (tester) async {
      final c = await pumpOn(tester, CastDirectory(), everything);
      // The domain, city, Top Mentors, audience, budget, years, company, certification, format and language.
      expect(find.text('Filters (10)'), findsOneWidget);
      c.dispose();
    });

    testWidgets('the city alone is "Filters (1)"', (tester) async {
      await pumpFindMentors(tester, CastDirectory(), FindCalls(), city: 'Pune');
      expect(find.text('Filters (1)'), findsOneWidget);
      expect(key('filtered-by-city'), findsOneWidget);
    });

    testWidgets('the words alone leave it "Filters", with their chip in Filtered By', (tester) async {
      await pumpFindMentors(tester, CastDirectory(), FindCalls(), search: 'chiller');
      expect(find.text('Filters'), findsOneWidget);
      expect(key('filtered-by-words'), findsOneWidget);
    });

    testWidgets('on a narrow phone the row wraps onto more lines and cuts nothing', (tester) async {
      final c = await pumpOn(tester, CastDirectory(), everything, width: 360);
      final tops = {for (final k in order) tester.getTopLeft(key('filtered-by-$k')).dy.round()};
      expect(tops.length, greaterThan(1));
      expect(layoutProblems().where((p) => p.startsWith('clipped') || p.startsWith('uneven')), isEmpty);
      expect(tester.takeException(), isNull);
      c.dispose();
    });
  });

  group('what each does', () {
    for (final (i, kind) in order.indexed) {
      testWidgets('the $kind chip takes its own filter off, and the list reads its first page again', (tester) async {
        final repo = CastDirectory();
        final c = await pumpOn(tester, repo, everything);
        final reads = repo.searches.length;
        await tester.tap(find.descendant(of: key('filtered-by-$kind'), matching: find.byIcon(LucideIcons.circleX)));
        await tester.pumpAndSettle();

        expect(repo.searches.length, reads + 1);
        expect(repo.searches.last.$2, 1);
        final left = activeMentorFilters(repo.lastFilters).map((f) => f.kind.name).toList();
        expect(left, [...order]..removeAt(i));
        expect(repo.lastFilters.sort, MentorSort.sessionsCompleted);
        expect(key('filtered-by-$kind'), findsNothing);
        if (kind == 'words') expect(searchBoxText(tester), isEmpty, reason: 'the box empties with its chip');
        c.dispose();
      });
    }

    testWidgets('a tap on a chip itself takes it off too', (tester) async {
      final repo = CastDirectory();
      final c = await pumpOn(tester, repo, everything);
      await tester.tap(find.text('Exp: 10+ Yrs'));
      await tester.pumpAndSettle();
      expect(repo.lastFilters.minExperience, isNull);
      c.dispose();
    });

    testWidgets('Clear All takes every filter and the words off, keeps the sort, and asks for nothing else', (
      tester,
    ) async {
      final repo = CastDirectory();
      final c = await pumpOn(tester, repo, everything);
      await tester.tap(key('filtered-by-clear'));
      await tester.pumpAndSettle();

      expect(repo.lastFilters.count, 0);
      expect(repo.lastFilters.search, isEmpty);
      expect(repo.lastFilters.sort, MentorSort.sessionsCompleted);
      expect(ApiMentorshipRepository.directoryQuery(repo.lastFilters), {
        'page': 1,
        'limit': ApiMentorshipRepository.pageSize,
        'sortBy': 'sessionsCompleted',
        'sortDir': 'desc',
      });
      expect(searchBoxText(tester), isEmpty);
      expect(key('filtered-by'), findsNothing);
      expect(find.text('Most Sessions'), findsOneWidget, reason: 'the Sort pill still says it');
      expect(find.text('48 matches'), findsOneWidget);
      c.dispose();
    });

    testWidgets('the empty list\'s Clear Filters keeps the sort as well', (tester) async {
      final repo = CastDirectory();
      final c = await pumpOn(
        tester,
        repo,
        const MentorFilters(city: 'Lonavala', search: 'chiller', sort: MentorSort.yearsExperience),
      );
      expect(find.text('No Matching Mentors'), findsOneWidget);
      await tester.tap(find.text('Clear Filters'));
      await tester.pumpAndSettle();
      expect(repo.lastFilters.count, 0);
      expect(repo.lastFilters.search, isEmpty);
      expect(repo.lastFilters.sort, MentorSort.yearsExperience);
      expect(searchBoxText(tester), isEmpty);
      c.dispose();
    });
  });
}
