/// The harness of the quote sheet's tests: the Marketplace, or the sheet on its own, with a work-email source provided
/// above it (as the app provides one per signed-in API client).
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/theme/app_theme.dart';
import 'package:icr_mobile/features/marketplace/catalog_models.dart';
import 'package:icr_mobile/features/marketplace/marketplace_controller.dart';
import 'package:icr_mobile/features/marketplace/marketplace_navigation.dart';
import 'package:icr_mobile/features/marketplace/marketplace_screen.dart';
import 'package:icr_mobile/features/marketplace/quote_models.dart';
import 'package:icr_mobile/features/marketplace/widgets/request_quote_sheet.dart';
import 'package:icr_mobile/features/marketplace/widgets/supplier_card.dart';
import 'package:icr_mobile/features/work_email/work_email_repository.dart';
import 'package:provider/provider.dart';

import 'marketplace_fakes.dart';

const quoteFacade = CatalogService(
  id: 'sv1',
  companyId: 'co-v1',
  name: 'Drone Facade Cleaning',
  category: 'FACILITY_MANAGEMENT',
  subcategory: 'HOUSEKEEPING',
  description: 'Precision wash for high-rise glass towers.',
);
const quoteDuct = CatalogService(
  id: 'sv2',
  companyId: 'co-v1',
  name: 'HVAC Duct Care',
  category: 'FACILITY_MANAGEMENT',
  subcategory: 'HVAC',
  rate: 45000,
  rateUnit: 'per visit',
);
const quoteTerminal = CatalogProduct(
  id: 'p1',
  companyId: 'co-v1',
  name: 'Biometric Access Terminal',
  price: 18500,
  unit: 'piece',
  stock: ProductStock.inStock,
);

/// One supplier, Vikasha Aero Tech (`v1`), with two services and a product.
SpyMarketplaceRepository quoteRepo({
  List<CatalogService> services = const [quoteFacade, quoteDuct],
  List<CatalogProduct> products = const [quoteTerminal],
}) => SpyMarketplaceRepository()
  ..searchAnswer = ((f, p) => pageWith([fakeSupplier('v1', name: 'Vikasha Aero Tech')]))
  ..supplierAnswer = ((id) => fullSupplier('v1'))
  ..supplierOfCompanyAnswer = ((id) => fullSupplier('v1'))
  ..productAnswer = ((id) => quoteTerminal)
  ..servicesAnswer = ((id) => services)
  ..productsAnswer = ((id) => products)
  ..treeAnswer = (() => sampleTree);

Finder key(String k) => find.byKey(ValueKey(k));

/// The window the sheet's tests run in: a tall one, unless a test asks for a phone's.
const quoteWindow = Size(390, 1000);

/// A small phone's screen, where the card is taller than the sheet.
const smallPhone = Size(360, 640);

void _sized(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

/// The Marketplace with [emails] provided above it, on the first supplier's profile.
Future<SpyMarketplaceRepository> openProfile(
  WidgetTester tester,
  WorkEmailRepository emails, {
  SpyMarketplaceRepository? repo,
  MarketplaceNavigation navigation = MarketplaceNavigation.none,
  RecordingLinks? links,
  Size size = quoteWindow,
}) async {
  _sized(tester, size);
  final spy = repo ?? quoteRepo();
  final market = MarketplaceController(spy);
  addTearDown(market.dispose);
  await tester.runAsync(market.start);
  await tester.pumpWidget(
    Provider<WorkEmailRepository>.value(
      value: emails,
      child: MaterialApp(
        theme: buildAppTheme(),
        home: ChangeNotifierProvider.value(
          value: market,
          child: MarketplaceScreen(onBack: () {}, navigation: navigation, links: links ?? RecordingLinks()),
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.tap(find.byType(SupplierCard).first);
  await tester.pumpAndSettle();
  return spy;
}

/// The profile's "Request for Quote (RFQ)".
Future<SpyMarketplaceRepository> openCard(
  WidgetTester tester,
  WorkEmailRepository emails, {
  SpyMarketplaceRepository? repo,
  MarketplaceNavigation navigation = MarketplaceNavigation.none,
  RecordingLinks? links,
  Size size = quoteWindow,
}) async {
  final spy = await openProfile(tester, emails, repo: repo, navigation: navigation, links: links, size: size);
  await tester.tap(key('request-quote'));
  await tester.pumpAndSettle();
  expect(find.text('Request a Quote'), findsOneWidget);
  return spy;
}

/// The sheet opened straight, as a lead's screen opens it.
Future<SpyMarketplaceRepository> openSheet(
  WidgetTester tester,
  WorkEmailRepository emails, {
  SpyMarketplaceRepository? repo,
  CatalogService? service,
  CatalogProduct? product,
  QuoteMode? mode,
  String? enquiryAbout,
  List<QuoteItem> items = const [],
  List<QuoteRecipient> alsoTo = const [],
  Size size = quoteWindow,
}) async {
  _sized(tester, size);
  final spy = repo ?? quoteRepo();
  final market = MarketplaceController(spy);
  addTearDown(market.dispose);
  await tester.pumpWidget(
    Provider<WorkEmailRepository>.value(
      value: emails,
      child: MaterialApp(
        theme: buildAppTheme(),
        home: ChangeNotifierProvider.value(
          value: market,
          child: Scaffold(
            body: Builder(
              builder: (context) => Center(
                child: TextButton(
                  key: const ValueKey('open'),
                  onPressed: () => showRequestQuoteSheet(
                    context,
                    fullSupplier('v1'),
                    service: service,
                    product: product,
                    mode: mode,
                    enquiryAbout: enquiryAbout,
                    items: items,
                    alsoTo: alsoTo,
                  ),
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(key('open'));
  await tester.pumpAndSettle();
  expect(find.text('Request a Quote'), findsOneWidget);
  return spy;
}

Future<void> tapKey(WidgetTester tester, String k) async {
  await tester.ensureVisible(key(k));
  await tester.tap(key(k));
  await tester.pumpAndSettle();
}

/// Taps the sheet's send button (Submit, or Send Request).
Future<void> sendQuote(WidgetTester tester) => tapKey(tester, 'quote-send');

/// What a box of the sheet holds.
String typed(WidgetTester tester, String k) => tester.widget<TextField>(key(k)).controller!.text;

/// Whether the card's tab is the one chosen.
bool tabOn(WidgetTester tester, String k) =>
    tester.widget<Semantics>(find.ancestor(of: key(k), matching: find.byType(Semantics)).first).properties.selected ??
    false;

/// Scrolls the sheet until [finder] is built and on screen (the form is a lazy list).
Future<void> scrollSheetTo(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(
    finder,
    120,
    scrollable: find.descendant(of: find.byType(RequestQuoteSheet), matching: find.byType(Scrollable)).first,
  );
  await tester.pumpAndSettle();
}
