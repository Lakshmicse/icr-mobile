import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/theme/app_theme.dart';
import 'package:icr_mobile/features/account/saved/saved_models.dart';
import 'package:icr_mobile/features/account/saved/widgets/saved_cards.dart';
import 'package:icr_mobile/features/marketplace/demo_marketplace_repository.dart';
import 'package:icr_mobile/features/search/repository_sources.dart';
import 'package:material_symbols_icons/symbols.dart';

import 'helpers/find_mentors_world.dart';
import 'helpers/fonts.dart';

/// Mentors list themselves and nobody at ICR checks them first (since 1 Dec 2026), so no blue tick sits beside a
/// mentor anywhere in the app (decision 14). Companies and suppliers keep theirs: ICR does check those.
void main() {
  setUpAll(loadAppFonts);

  Future<void> pumpCard(WidgetTester tester, Widget card) => tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      home: Scaffold(body: ListView(children: [card])),
    ),
  );

  testWidgets('a saved mentor\'s card has no tick, listed as they are', (tester) async {
    const aarav = SavedMentor(
      id: 'mp-aarav',
      name: 'Aarav Khanna',
      role: 'Head of Facilities & Sustainability @ Greenleaf Facility Services',
      expertise: ['Energy Management', 'Sustainability & ESG'],
      rating: 4.9,
      ratingCount: 23,
      topMentor: true,
      approved: true,
      city: 'Pune',
    );
    await pumpCard(tester, SavedMentorCard(mentor: aarav, onOpen: () {}, onUnsave: () {}));
    expect(find.text('Aarav Khanna'), findsOneWidget);
    expect(find.byIcon(Symbols.verified), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a saved supplier still carries its level\'s seal', (tester) async {
    const enervale = SavedSupplier(
      id: 'v-enervale',
      companyId: 'c-enervale',
      name: 'Enervale Building Services',
      headline: 'Chiller plant operations and building services',
      city: 'Pune',
      level: 'Verified',
    );
    await pumpCard(tester, SavedSupplierCard(supplier: enervale, onOpen: () {}, onUnsave: () {}));
    expect(find.byIcon(Symbols.verified), findsOneWidget);
  });

  test('the app search\'s mentor hits are never verified, even for listed mentors', () async {
    expect(castMentors.every((m) => m.approved), isTrue, reason: 'every mentor in the directory is listed');
    final page = await MentorsSource(CastDirectory()).search('energy');
    expect(page.hits, isNotEmpty);
    expect(page.hits.map((h) => h.title), contains('Aarav Khanna'));
    expect(page.hits.every((h) => !h.verified), isTrue);
  });

  test('a supplier hit can still be verified', () async {
    final page = await SuppliersSource(DemoMarketplaceRepository()).search('');
    expect(page.hits.any((h) => h.verified), isTrue);
  });
}
