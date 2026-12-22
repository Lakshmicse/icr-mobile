// What the App Store build offers of plans (lib/core/store_rules.dart, `offersPlans`): the plan a member holds and
// what it includes, never another plan, a price or a "See Plans" / "Upgrade" button. Run under both rule sets:
//
//   flutter test test/plan_offers_store_rules_test.dart --dart-define=STORE_RULES=ios
//   flutter test test/plan_offers_store_rules_test.dart --dart-define=STORE_RULES=none
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/store_rules.dart';
import 'package:icr_mobile/core/theme/app_theme.dart';
import 'package:icr_mobile/features/assistant/assistant_models.dart';
import 'package:icr_mobile/features/membership/demo_membership_repository.dart';
import 'package:icr_mobile/features/membership/membership_screen.dart';
import 'package:icr_mobile/features/mentorship/widgets/matched_shelf.dart';
import 'package:icr_mobile/features/search/feature_catalogue.dart';

import 'helpers/fonts.dart';

void main() {
  setUpAll(loadAppFonts);

  test('a plans page is a plan offer; the member\'s own Membership pages are not', () {
    expect(StoreRules.isPlanOffer('/pricing'), isTrue);
    expect(StoreRules.isPlanOffer('/pricing/supplier'), isTrue);
    expect(StoreRules.isPlanOffer('/career/plans?from=jobs'), isTrue);
    expect(StoreRules.isPlanOffer('/membership'), isFalse);
    expect(StoreRules.isPlanOffer('/membership/history'), isFalse);
    expect(StoreRules.isPlanOffer('/pricingx'), isFalse);
  });

  test('Saathi offers no plans chip in the App Store build', () {
    final chips = suggestionsFor(const AssistantContext(path: '/vendors'));
    final plans = chips.where((c) => c.href != null && StoreRules.isPlanOffer(c.href!));
    expect(plans, StoreRules.offersPlans ? isNotEmpty : isEmpty);
    expect(chips, isNotEmpty);
  });

  test('search offers Membership & Plans only where plans are offered; plan history either way', () {
    final ids = matchFeatures('plans', limit: 20).map((m) => m.feature.id).toList();
    expect(ids.contains('plans'), StoreRules.offersPlans);
    expect(suggestedFeatures().any((f) => f.id == 'plans'), StoreRules.offersPlans && _plansSuggested);
    expect(matchFeatures('receipts', limit: 20).map((m) => m.feature.id), contains('plan_history'));
  });

  test('the "Career Pro ranks…" line shows only where plans are offered', () {
    expect(MatchedShelf.shows(mentors: const [], locked: true), StoreRules.offersPlans);
    expect(MatchedShelf.shows(mentors: const [], locked: false), isFalse);
  });

  testWidgets('Membership: every plan with prices, or only the plan held with no price and no button', (tester) async {
    tester.view.physicalSize = const Size(1080, 4000);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: MembershipScreen(
          repository: DemoMembershipRepository(clock: () => DateTime(2026, 10, 27)),
          onBack: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    final rupee = find.textContaining('₹');
    final perYear = find.textContaining('Prices are per year');
    final buttons = find.byWidgetPredicate(
      (w) => w.key is ValueKey && '${(w.key! as ValueKey).value}'.startsWith('plan-choose-'),
    );
    final cards = find.byWidgetPredicate(
      (w) => w.key is ValueKey && RegExp(r'^plan-[^c]').hasMatch('${(w.key! as ValueKey).value}'),
    );
    if (StoreRules.offersPlans) {
      expect(rupee, findsWidgets);
      expect(perYear, findsOneWidget);
      expect(cards.evaluate().length, greaterThan(1));
    } else {
      expect(rupee, findsNothing);
      expect(perYear, findsNothing);
      expect(buttons, findsNothing);
      expect(find.text('Contact Us'), findsNothing);
      expect(find.textContaining('Select '), findsNothing);
      expect(find.text(StoreRules.notSoldInApp), findsNothing);
      expect(cards, findsOneWidget, reason: 'only the plan the member holds (Silver in the demo)');
      expect(find.text('YOURS'), findsOneWidget);
      expect(find.text('Gold'), findsNothing);
      expect(find.text('Enterprise'), findsNothing);
      expect(find.text('Plan History & Receipts'), findsOneWidget);
    }
  });
}

/// Whether the catalogue marks Membership & Plans as a suggestion at all (so the test follows the catalogue).
final _plansSuggested = featureCatalogue.any((f) => f.id == 'plans' && f.suggested);
