import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/api/api_error.dart';
import 'package:icr_mobile/core/widgets/chips.dart';
import 'package:icr_mobile/features/company_page/company_page_screen.dart';
import 'package:icr_mobile/features/company_page/widgets/reviews_tab.dart' show RecommendationRow;
import 'package:icr_mobile/features/marketplace/catalog_models.dart';
import 'package:icr_mobile/features/marketplace/marketplace_models.dart';
import 'package:icr_mobile/features/marketplace/marketplace_navigation.dart';
import 'package:icr_mobile/features/marketplace/widgets/supplier_card.dart';

import 'helpers/fonts.dart';
import 'marketplace_fakes.dart';
import 'marketplace_harness.dart';

/// The seller half of the company page (`/companies/<id>`, MART-1), opened from a Marketplace card: every control,
/// tapped, and where it leaves the app. The employer half, Message and Request to Join are in
/// `test/company_page_screen_test.dart`; what the API does with a tap is proved in
/// `test/live/marketplace_live_test.dart`.

const _supplierId = 'v1';

/// A repository whose one listing is [full], opened from its card.
SpyMarketplaceRepository repoWith(Supplier full, {List<CatalogService>? services, List<CatalogProduct>? products}) {
  final repo = SpyMarketplaceRepository()
    ..searchAnswer = ((f, p) => pageWith([fakeSupplier(full.id, name: full.name)]))
    ..supplierAnswer = ((id) => full)
    ..servicesAnswer = ((id) => services ?? const [])
    ..productsAnswer = ((id) => products ?? const []);
  return repo;
}

/// Opens the first card's company page.
Future<MartUnderTest> openSheet(
  WidgetTester tester, {
  SpyMarketplaceRepository? repo,
  bool wire = false,
  MarketplaceNavigation navigation = MarketplaceNavigation.none,
}) async {
  final mart = await pumpMart(
    tester,
    repo: repo ?? repoWith(fullSupplier(_supplierId)),
    size: const Size(390, 1000),
    wireNavigation: wire,
    navigation: navigation,
  );
  await tester.tap(find.byType(SupplierCard).first);
  await tester.pumpAndSettle();
  return mart;
}

/// A finder limited to the open company page (the list behind it has the same names).
Finder inSheet(Finder finder) => find.descendant(of: find.byType(CompanyPageScreen), matching: finder);

Finder get _sheetScroll =>
    find.descendant(of: find.byKey(const ValueKey('company-page')), matching: find.byType(Scrollable)).first;

Future<void> scrollSheetTo(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(finder, 200, scrollable: _sheetScroll);
  await tester.pumpAndSettle();
}

Future<void> openTab(WidgetTester tester, String name) async {
  final chip = find.byKey(ValueKey('tab-$name'));
  await tester.ensureVisible(chip);
  await tester.pumpAndSettle();
  await tester.tap(chip);
  await tester.pumpAndSettle();
}

/// The tab chips' words, in order.
List<String> tabWords(WidgetTester tester) => [
  for (final chip in tester.widgetList<IcrChip>(
    find.byWidgetPredicate((w) => w is IcrChip && '${(w.key as ValueKey?)?.value}'.startsWith('tab-')),
  ))
    chip.label,
];

const _service = CatalogService(
  id: 'sv1',
  companyId: 'co-v1',
  name: 'Drone Facade Cleaning',
  category: 'FACILITY_MANAGEMENT',
  subcategory: 'HOUSEKEEPING',
  description: 'AI-guided dual-rotor precision wash for high-rise glass commercial towers up to 150m.',
  turnaround: 'SLA: 24h Setup',
);
const _bookable = CatalogService(
  id: 'sv2',
  companyId: 'co-v1',
  name: 'Robotic HVAC Inspection',
  category: 'FACILITY_MANAGEMENT',
  subcategory: 'HVAC',
  description: 'Remote camera crawler with HEPA extraction.',
  rate: 18000,
  rateUnit: 'per inspection',
);
const _product = CatalogProduct(
  id: 'p1',
  companyId: 'co-v1',
  name: 'Biometric Access Terminal',
  description: 'Fingerprint and card terminal.',
  price: 18500,
  unit: 'piece',
  stock: ProductStock.inStock,
);

void main() {
  setUpAll(loadAppFonts);

  group('opening a supplier', () {
    testWidgets('a tap on a card opens its company page over the list and reads the full listing', (tester) async {
      final mart = await openSheet(tester);
      expect(inSheet(find.text('Vikasha Aero Tech')), findsOneWidget);
      expect(find.text('Request for Quote (RFQ)'), findsOneWidget);
      expect(mart.repo.calls.where((c) => c == 'supplier'), hasLength(1));
      // The list is still behind it: nothing else was opened.
      expect(mart.links.opened, isEmpty);
    });

    testWidgets('the hero: the trust row, the name and its level, how to reach it, what it does, its facts', (
      tester,
    ) async {
      await openSheet(tester, repo: repoWith(fullSupplier(_supplierId), services: [_service, _bookable]));
      expect(find.text('ICR Verified Supplier'), findsOneWidget);
      expect(inSheet(find.text('Vikasha Aero Tech')), findsOneWidget);
      expect(find.byKey(const ValueKey('company-level')), findsOneWidget);
      expect(find.text('Elite'), findsOneWidget);
      expect(find.byKey(const ValueKey('company-phone')), findsOneWidget);
      expect(find.byKey(const ValueKey('contact-info')), findsOneWidget);
      // The services' category in words (the website counts `category`, never the sub-category).
      expect(tester.widget<Text>(find.byKey(const ValueKey('what-it-does'))).data, 'Integrated Facility Management');
      expect(find.byKey(const ValueKey('hero-facts')), findsOneWidget);
      for (final gone in ['84 Enterprise Reviews', 'Tier-1', 'Pvt Ltd • Reg. CIN-U74999KA2019PTC1']) {
        expect(find.text(gone), findsNothing, reason: '$gone is not on the website\'s page');
      }
    });

    testWidgets('a supplier that is only Registered has no seal and no "ICR Verified Supplier"', (tester) async {
      final plain = Supplier(
        id: _supplierId,
        companyId: 'co-v1',
        name: 'Plain Co',
        level: SupplierLevel.registered,
        detailed: true,
      );
      await openSheet(tester, repo: repoWith(plain));
      expect(inSheet(find.text('Plain Co')), findsOneWidget);
      expect(find.byKey(const ValueKey('company-level')), findsNothing);
      expect(find.text('ICR Verified Supplier'), findsNothing);
      expect(find.byKey(const ValueKey('request-quote')), findsOneWidget);
    });
  });

  group('the phone and the website', () {
    testWidgets('each goes where it says: the dialler, the supplier\'s own site', (tester) async {
      final mart = await openSheet(tester);
      await tester.tap(find.byKey(const ValueKey('company-phone')));
      await tester.tap(find.byKey(const ValueKey('website')));
      await tester.pump();
      expect(mart.links.outside, ['tel:+918040001100', 'https://vikasha.example.in']);
      expect(find.byKey(const ValueKey('whatsapp')), findsNothing, reason: 'the website has no WhatsApp button');
    });

    testWidgets('a supplier with no number or site shows neither', (tester) async {
      await openSheet(tester, repo: repoWith(fullSupplier(_supplierId, phone: null, website: null, hubs: const [])));
      expect(find.byKey(const ValueKey('company-phone')), findsNothing);
      expect(find.byKey(const ValueKey('website')), findsNothing);
    });

    testWidgets('a phone that cannot make the call is said so', (tester) async {
      final mart = await openSheet(tester);
      mart.links.opens = false;
      await tester.tap(find.byKey(const ValueKey('company-phone')));
      await tester.pump();
      expect(find.textContaining('Unable to open'), findsOneWidget);
    });
  });

  group('save and share', () {
    testWidgets('the bookmark saves the supplier (the API is asked, the list behind follows)', (tester) async {
      final mart = await openSheet(tester);
      expect(mart.market.isSaved(_supplierId), isFalse);
      await tester.tap(find.byKey(const ValueKey('supplier-save')));
      await tester.pumpAndSettle();
      expect(mart.repo.saves.single, (id: _supplierId, saved: true));
      expect(mart.market.isSaved(_supplierId), isTrue);
      expect(find.byIcon(Icons.bookmark), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('supplier-save')));
      await tester.pumpAndSettle();
      expect(mart.repo.saves.last, (id: _supplierId, saved: false));
      expect(find.byIcon(Icons.bookmark_border), findsOneWidget);
    });

    testWidgets('a bookmark the API refuses is taken back and says why', (tester) async {
      final repo = repoWith(fullSupplier(_supplierId))
        ..failing['setSaved'] = ApiError('Sign in to save suppliers.', statusCode: 401);
      final mart = await openSheet(tester, repo: repo);
      await tester.tap(find.byKey(const ValueKey('supplier-save')));
      await tester.pumpAndSettle();
      expect(find.text('Sign in to save suppliers.'), findsOneWidget);
      expect(mart.market.isSaved(_supplierId), isFalse);
      expect(find.byIcon(Icons.bookmark_border), findsOneWidget);
    });

    testWidgets('a supplier already saved opens with its bookmark filled', (tester) async {
      final repo = repoWith(fullSupplier(_supplierId));
      await repo.setSaved(_supplierId, true);
      await openSheet(tester, repo: repo);
      expect(find.byIcon(Icons.bookmark), findsOneWidget);
    });

    testWidgets('share hands the supplier\'s name and its company page, with the share tags, to the system', (
      tester,
    ) async {
      final mart = await openSheet(tester);
      await tester.tap(find.byKey(const ValueKey('supplier-share')));
      await tester.pump();
      final text = mart.links.shared.single;
      expect(text, startsWith('Vikasha Aero Tech — supplier on ICR\n'));
      final link = Uri.parse(text.split('\n').last);
      expect('${link.origin}${link.path}', 'https://icr.org.in/companies/co-$_supplierId');
      expect(link.queryParameters['utm_source'], 'share_via');
    });
  });

  group('the six tabs', () {
    testWidgets('Overview, Services, Products, Jobs, People, Reviews; services and products are read once, on load', (
      tester,
    ) async {
      final mart = await openSheet(
        tester,
        repo: repoWith(fullSupplier(_supplierId), services: [_service, _bookable], products: [_product]),
      );
      expect(tabWords(tester), ['Overview', 'Services (2)', 'Products (1)', 'Jobs', 'People', 'Reviews (84)']);
      expect(mart.repo.calls.where((c) => c == 'servicesOf'), hasLength(1));
      expect(mart.repo.calls.where((c) => c == 'productsOf'), hasLength(1));
      expect(mart.repo.calls, isNot(contains('compliances')));

      await openTab(tester, 'services');
      await openTab(tester, 'products');
      await openTab(tester, 'reviews');
      await openTab(tester, 'overview');
      expect(mart.repo.calls.where((c) => c == 'servicesOf'), hasLength(1));
      expect(mart.repo.calls.where((c) => c == 'productsOf'), hasLength(1));
      expect(find.textContaining('Compliances'), findsNothing);
    });
  });

  group('Overview', () {
    testWidgets('the stat strip: what the listing can back, in the website\'s words', (tester) async {
      await openSheet(tester);
      expect(find.byKey(const ValueKey('stat-projects')), findsOneWidget);
      expect(find.text('Services Delivered'), findsOneWidget);
      expect(find.text('150'), findsOneWidget);
      expect(find.byKey(const ValueKey('stat-rating')), findsOneWidget);
      expect(find.text('84 verified ratings'), findsOneWidget);
      expect(find.byKey(const ValueKey('stat-areas')), findsOneWidget);
      expect(find.byKey(const ValueKey('stat-clients')), findsNothing, reason: 'no customers served: dropped');
      expect(find.text('Enterprise Track Record'), findsNothing);
    });

    testWidgets('About: a short description is shown whole; a long one is clamped with Read More / Read Less', (
      tester,
    ) async {
      await openSheet(tester);
      await scrollSheetTo(tester, find.byKey(const ValueKey('about')));
      expect(find.text('About Vikasha Aero Tech'), findsOneWidget);
      expect(find.text('Founded 2019'), findsOneWidget);
      expect(find.byKey(const ValueKey('about-more')), findsNothing);

      final long =
          'Revolutionizing commercial facility maintenance through DGCA-licensed robotic and drone-based cleaning solutions, ' *
          6;
      await tester.pumpWidget(const SizedBox());
      await openSheet(tester, repo: repoWith(fullSupplier(_supplierId, about: long)));
      await scrollSheetTo(tester, find.byKey(const ValueKey('about-more')));
      final collapsed = tester.getSize(find.byKey(const ValueKey('about'))).height;
      expect(find.text('Read More'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('about-more')));
      await tester.pumpAndSettle();
      expect(tester.getSize(find.byKey(const ValueKey('about'))).height, greaterThan(collapsed * 1.5));
      expect(find.text('Read Less'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('about-more')));
      await tester.pumpAndSettle();
      expect(tester.getSize(find.byKey(const ValueKey('about'))).height, collapsed);
    });

    testWidgets('the highlights, then the hubs (head office first) and the Support Desk', (tester) async {
      await openSheet(tester);
      await scrollSheetTo(tester, find.byKey(const ValueKey('operating-hubs')));
      expect(find.text('Active Operating Hubs'), findsOneWidget);
      expect(find.text('Head Office'), findsOneWidget);
      final hq = tester.getTopLeft(find.textContaining('Bengaluru HQ')).dy;
      final pune = tester.getTopLeft(find.textContaining('Pune Hub')).dy;
      expect(hq, lessThan(pune));
      await scrollSheetTo(tester, find.byKey(const ValueKey('support-desk')));
      expect(find.text('Support Desk'), findsOneWidget);
      for (final label in ['Response Time:', 'Headquarters:', 'Phone:', 'Website:']) {
        expect(find.textContaining(label, findRichText: true), findsOneWidget, reason: label);
      }
      expect(find.textContaining('Within 4 hours', findRichText: true), findsWidgets);
    });

    testWidgets('a supplier with no offices has no hubs section', (tester) async {
      await openSheet(tester, repo: repoWith(fullSupplier(_supplierId, hubs: const [])));
      expect(find.byKey(const ValueKey('operating-hubs')), findsNothing);
    });

    testWidgets('a listing that cannot be read says why, keeps the card\'s page, and Try Again reads it', (
      tester,
    ) async {
      final repo = repoWith(fullSupplier(_supplierId))..failing['supplier'] = ApiError("Can't reach ICR right now.");
      final mart = await openSheet(tester, repo: repo);
      expect(find.text("Can't reach ICR right now."), findsOneWidget);
      expect(find.byKey(const ValueKey('request-quote')), findsOneWidget);
      repo.failing.clear();
      await tester.tap(find.byKey(const ValueKey('page-retry')));
      await tester.pumpAndSettle();
      expect(find.text("Can't reach ICR right now."), findsNothing);
      await scrollSheetTo(tester, find.byKey(const ValueKey('operating-hubs')));
      expect(mart.repo.calls.where((c) => c == 'supplier'), hasLength(2));
    });
  });

  group('Services and Products', () {
    testWidgets('Services & Solutions: the count, each row with its price or the website\'s sentence', (tester) async {
      await openSheet(
        tester,
        repo: repoWith(fullSupplier(_supplierId), services: [_service, _bookable], products: [_product]),
      );
      await openTab(tester, 'services');
      expect(find.text('Services & Solutions'), findsOneWidget);
      expect(find.text('2 listed services.'), findsOneWidget);
      expect(find.byKey(const ValueKey('service-sv1')), findsOneWidget);
      expect(find.byKey(const ValueKey('service-sv2')), findsOneWidget);
      expect(find.byKey(const ValueKey('product-p1')), findsNothing, reason: 'products have their own tab');
      expect(find.text('Ask the supplier for scope and pricing.'), findsOneWidget);
      expect(find.textContaining('From '), findsOneWidget);
      expect(find.text('Enquire Service'), findsNWidgets(2));
      for (final gone in ['All (3)', 'Get Quote', 'Book Service']) {
        expect(find.text(gone), findsNothing, reason: gone);
      }
    });

    testWidgets('more than six services: the first six, then View All and Show Fewer', (tester) async {
      final many = [
        for (var i = 1; i <= 8; i++)
          CatalogService(id: 's$i', companyId: 'co-v1', name: 'Service $i', category: 'FACILITY_MANAGEMENT'),
      ];
      await openSheet(tester, repo: repoWith(fullSupplier(_supplierId), services: many));
      await openTab(tester, 'services');
      await scrollSheetTo(tester, find.byKey(const ValueKey('services-all')));
      expect(find.byKey(const ValueKey('service-s7')), findsNothing);
      expect(find.text('View All 8'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('services-all')));
      await tester.pumpAndSettle();
      await scrollSheetTo(tester, find.byKey(const ValueKey('service-s8')));
      expect(find.text('Show Fewer'), findsOneWidget);
    });

    testWidgets('a row\'s button asks for a quote for that service or product', (tester) async {
      final asked = <(String, String?)>[];
      final mart = await openSheet(
        tester,
        repo: repoWith(fullSupplier(_supplierId), services: [_service], products: [_product]),
        navigation: MarketplaceNavigation(
          onRequestQuote: (s, {service, product}) => asked.add((s.id, service?.id ?? product?.id)),
        ),
      );
      await openTab(tester, 'services');
      await tester.tap(
        find.descendant(of: find.byKey(const ValueKey('service-sv1')), matching: find.text('Enquire Service')),
      );
      await openTab(tester, 'products');
      await tester.tap(find.descendant(of: find.byKey(const ValueKey('product-p1')), matching: find.text('Enquiry')));
      expect(asked, [(_supplierId, 'sv1'), (_supplierId, 'p1')]);
      expect(mart.links.opened, isEmpty);
    });

    testWidgets('with nothing wired, a product\'s Enquiry opens the card on Enquiry about it, not the product form', (
      tester,
    ) async {
      final mart = await openSheet(
        tester,
        repo: repoWith(fullSupplier(_supplierId), services: [_service], products: [_product]),
      );
      await openTab(tester, 'products');
      await tester.tap(find.descendant(of: find.byKey(const ValueKey('product-p1')), matching: find.text('Enquiry')));
      await tester.pumpAndSettle();
      // The website's `onProductEnquiry`: the card's Enquiry tab, its notes started with the product's name.
      final enquiry = find.byKey(const ValueKey('quote-tab-enquiry'));
      expect(enquiry, findsOneWidget);
      expect(
        tester
            .widget<Semantics>(find.ancestor(of: enquiry, matching: find.byType(Semantics)).first)
            .properties
            .selected,
        isTrue,
      );
      expect(
        tester.widget<TextField>(find.byKey(const ValueKey('quote-notes'))).controller!.text,
        'Enquiry about Biometric Access Terminal: ',
      );
      expect(find.byKey(const ValueKey('quote-quantity')), findsNothing, reason: 'not the product form');
      expect(mart.links.opened, isEmpty);
    });

    testWidgets('a row opens its service or product page (the lead\'s own, else the Marketplace\'s own)', (
      tester,
    ) async {
      final opened = <String>[];
      final mart = await openSheet(
        tester,
        repo: repoWith(fullSupplier(_supplierId), services: [_service], products: [_product])
          ..productAnswer = ((id) => _product),
        navigation: MarketplaceNavigation(onOpenService: (id) => opened.add('service:$id')),
      );
      await openTab(tester, 'services');
      await tester.tap(find.text('Drone Facade Cleaning'));
      await tester.pump();
      expect(opened, ['service:sv1']);
      await openTab(tester, 'products');
      await tester.tap(find.text('Biometric Access Terminal'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('item-title')), findsOneWidget);
      expect(find.text('Product'), findsOneWidget);
      expect(mart.links.opened, isEmpty);
    });

    testWidgets('nothing listed, and a failed read, say so', (tester) async {
      await openSheet(tester);
      await openTab(tester, 'services');
      expect(find.text('No services listed yet.'), findsOneWidget);
      await openTab(tester, 'products');
      expect(find.text('No products listed yet.'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      final repo = repoWith(fullSupplier(_supplierId))..failing['servicesOf'] = ApiError('Services are down.');
      await openSheet(tester, repo: repo);
      await openTab(tester, 'services');
      expect(find.text('Services are down.'), findsOneWidget);
      repo.failing.clear();
      await tester.tap(find.byKey(const ValueKey('page-retry')));
      await tester.pumpAndSettle();
      expect(find.text('Services are down.'), findsNothing);
    });
  });

  group('Reviews: what buyers said', () {
    testWidgets('a rating is anonymous: "Verified Buyer", what they are, the stars and what they said', (tester) async {
      await openSheet(tester);
      await openTab(tester, 'reviews');
      await scrollSheetTo(tester, find.byKey(const ValueKey('recommendations')));
      expect(find.text('Recommendations from the Customers'), findsOneWidget);
      expect(find.text('Verified Buyer'), findsNWidgets(2));
      expect(find.text('ICR member · Oct 2026'), findsOneWidget);
      expect(find.text('\u201cTransitioned our 14-tower facade cleaning to drones.\u201d'), findsOneWidget);
      expect(find.descendant(of: find.byType(RecommendationRow), matching: find.byIcon(Icons.star)), findsNWidgets(10));
    });

    testWidgets('the demo content keeps the design\'s own reviewers', (tester) async {
      final demo = fullSupplier(
        _supplierId,
        reviews: const [
          SupplierReview(
            id: 'r',
            score: 5,
            byline: 'Embassy TechZone (Pune SEZ Campus)',
            role: 'Facilities Director • 14 Towers Project',
            comment: 'Great.',
          ),
        ],
      );
      await openSheet(tester, repo: repoWith(demo));
      await openTab(tester, 'reviews');
      await scrollSheetTo(tester, find.byKey(const ValueKey('recommendations')));
      expect(find.text('Embassy TechZone (Pune SEZ Campus)'), findsOneWidget);
      expect(find.text('Facilities Director • 14 Towers Project'), findsOneWidget);
      expect(find.text('Verified Buyer'), findsNothing);
    });
  });

  group('rating a supplier', () {
    Future<MartUnderTest> openRate(WidgetTester tester, {SpyMarketplaceRepository? repo}) async {
      final mart = await openSheet(tester, repo: repo);
      await openTab(tester, 'reviews');
      await scrollSheetTo(tester, find.byKey(const ValueKey('rate-supplier')));
      await tester.tap(find.byKey(const ValueKey('rate-supplier')));
      await tester.pumpAndSettle();
      return mart;
    }

    testWidgets('stars are required; then the rating goes to the API with its comment, and the sheet says thanks', (
      tester,
    ) async {
      final mart = await openRate(tester);
      expect(find.text('Rate Vikasha Aero Tech'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('rating-send')));
      await tester.pump();
      expect(find.text('Select one to five stars first.'), findsOneWidget);
      expect(mart.repo.ratings, isEmpty);

      await tester.tap(find.byKey(const ValueKey('star-4')));
      await tester.enterText(find.byKey(const ValueKey('rating-comment')), 'Quick and tidy.');
      await tester.tap(find.byKey(const ValueKey('rating-send')));
      await tester.pumpAndSettle();
      expect(mart.repo.ratings.single, (id: _supplierId, score: 4, comment: 'Quick and tidy.'));
      expect(find.text('Rate Vikasha Aero Tech'), findsNothing);
      expect(find.text('Your rating is saved.'), findsOneWidget);
      // The listing is read again for the new average.
      expect(mart.repo.calls.where((c) => c == 'supplier').length, greaterThanOrEqualTo(2));
    });

    testWidgets('a refusal (your own listing, no sign-in) is shown as the API worded it and what was typed stays', (
      tester,
    ) async {
      final repo = repoWith(fullSupplier(_supplierId))
        ..failing['rate'] = ApiError('You cannot rate your own listing.', statusCode: 403);
      await openRate(tester, repo: repo);
      await tester.tap(find.byKey(const ValueKey('star-5')));
      await tester.enterText(find.byKey(const ValueKey('rating-comment')), 'Best in class');
      await tester.tap(find.byKey(const ValueKey('rating-send')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('rating-error')), findsOneWidget);
      expect(find.text('You cannot rate your own listing.'), findsOneWidget);
      expect(find.text('Best in class'), findsOneWidget);
      expect(find.text('Rate Vikasha Aero Tech'), findsOneWidget);
    });
  });

  group('Request for Quote and Message', () {
    testWidgets('Request for Quote calls the lead\'s screen with the supplier', (tester) async {
      final asked = <String>[];
      final mart = await openSheet(
        tester,
        navigation: MarketplaceNavigation(onRequestQuote: (s, {service, product}) => asked.add(s.id)),
      );
      await tester.tap(find.byKey(const ValueKey('request-quote')));
      expect(asked, [_supplierId]);
      expect(mart.links.opened, isEmpty);
    });

    testWidgets('with nothing wired, Request for Quote opens the Marketplace\'s own quote form', (tester) async {
      final mart = await openSheet(tester);
      await tester.tap(find.byKey(const ValueKey('request-quote')));
      await tester.pumpAndSettle();
      expect(find.text('Request a Quote'), findsOneWidget);
      expect(mart.links.opened, isEmpty);
    });

    testWidgets('Enquiry in the hero asks for a quote too', (tester) async {
      final asked = <String>[];
      await openSheet(
        tester,
        navigation: MarketplaceNavigation(onRequestQuote: (s, {service, product}) => asked.add(s.id)),
      );
      await tester.tap(find.byKey(const ValueKey('company-enquiry')));
      expect(asked, [_supplierId]);
    });

    testWidgets('the bar\'s message icon opens Message on Sales & Quotes (no longer the lead\'s supplier hook)', (
      tester,
    ) async {
      final mart = await openSheet(tester, wire: true);
      await tester.tap(find.byKey(const ValueKey('message-supplier')));
      await tester.pumpAndSettle();
      expect(find.text('Message Vikasha Aero Tech'), findsOneWidget);
      expect(tester.widget<IcrChip>(find.byKey(const ValueKey('topic-sales'))).tone, ChipTone.primary);
      expect(mart.events, isEmpty);
      expect(mart.repo.conversations, isEmpty);
    });
  });
}
