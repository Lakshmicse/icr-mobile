@Tags(['golden'])
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/theme/app_theme.dart';
import 'package:icr_mobile/features/career/demo_career_repository.dart';
import 'package:icr_mobile/features/company_page/company_page_models.dart';
import 'package:icr_mobile/features/company_page/company_page_screen.dart';
import 'package:icr_mobile/features/company_page/demo_company_page_repository.dart';
import 'package:icr_mobile/features/marketplace/demo_marketplace_repository.dart';
import 'package:icr_mobile/features/marketplace/marketplace_controller.dart';
import 'package:icr_mobile/features/marketplace/marketplace_filters.dart';
import 'package:icr_mobile/features/marketplace/marketplace_screen.dart';
import 'package:provider/provider.dart';

import '../helpers/fonts.dart';

/// The Marketplace screens at the designs' frames, exported at 2x to build/screens/.
/// `--dart-define=GOLDEN_SCALE=4` also exports a 4x picture (the designs' own scale) to measure with.
const _measureScale = int.fromEnvironment('GOLDEN_SCALE', defaultValue: 2);

void main() {
  setUpAll(() async {
    await loadAppFonts();
    // The licence number is set in `Courier` on a phone; a test has no such font, so it borrows Roboto.
    final courier = FontLoader('Courier')..addFont(rootBundle.load('assets/fonts/Roboto-Regular.ttf'));
    await courier.load();
  });

  Future<void> precacheAll(WidgetTester tester) async {
    await tester.runAsync(() async {
      for (final element in find.byType(Image).evaluate()) {
        await precacheImage((element.widget as Image).image, element);
      }
    });
    await tester.pumpAndSettle();
  }

  Future<void> export(WidgetTester tester, Finder finder, String name) async {
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.ancestor(of: finder, matching: find.byType(RepaintBoundary)).first,
    );
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 2);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      Directory('build/screens').createSync(recursive: true);
      File('build/screens/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
      if (_measureScale != 2) {
        final big = await boundary.toImage(pixelRatio: _measureScale.toDouble());
        final data = await big.toByteData(format: ui.ImageByteFormat.png);
        File('build/screens/${name}_${_measureScale}x.png').writeAsBytesSync(data!.buffer.asUint8List());
      }
    });
  }

  Future<void> board(
    WidgetTester tester, {
    required Size size,
    required DemoMarketplaceRepository repo,
    int? columns,
    required String name,
    MarketplaceFilters? initial,
  }) async {
    tester.view.physicalSize = Size(size.width * 2, size.height * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final market = MarketplaceController(repo, initial: initial ?? const MarketplaceFilters());
    await tester.runAsync(market.start);
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildAppTheme(),
        home: ChangeNotifierProvider.value(
          value: market,
          child: MarketplaceScreen(onBack: () {}, forceColumns: columns),
        ),
      ),
    );
    await precacheAll(tester);
    await export(tester, find.byType(MarketplaceScreen), name);
    await expectLater(find.byType(MarketplaceScreen), matchesGoldenFile('goldens/$name.png'));
  }

  testWidgets('marketplace, phone: two columns (demo content) at 390 x 1143', (tester) async {
    await board(
      tester,
      size: const Size(390, 1143),
      repo: DemoMarketplaceRepository(),
      name: 'marketplace',
      // The design reads "Filters (3)": two categories and a city.
      initial: const MarketplaceFilters(categories: {'PHYSICAL_SECURITY', 'ELECTRONIC_SECURITY'}, city: 'Bengaluru'),
    );
  });

  testWidgets('marketplace, tablet comp: three columns (demo content) at 390 x 1530', (tester) async {
    await board(
      tester,
      size: const Size(390, 1530),
      repo: DemoMarketplaceRepository(cards: DemoMarketplaceRepository.tabletCards()),
      columns: 3,
      name: 'marketplace_3col',
      initial: const MarketplaceFilters(categories: {'PHYSICAL_SECURITY', 'ELECTRONIC_SECURITY'}, city: 'Bengaluru'),
    );
  });

  /// A company page at its full height (the 56 dp title bar plus the page's own length, measured on 11 Dec 2026): the
  /// seller (the demo Vikasha, as the Marketplace opens it) on [tab], or a
  /// company that only hires (Global Infra Solutions) when [seller] is false.
  Future<void> page(
    WidgetTester tester, {
    required CompanyTab tab,
    required double height,
    required String name,
    bool seller = true,
  }) async {
    tester.view.physicalSize = Size(780, height * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final repo = DemoMarketplaceRepository();
    final market = MarketplaceController(repo);
    addTearDown(market.dispose);
    await tester.runAsync(market.start);
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildAppTheme(),
        home: CompanyPageScreen(
          companyId: seller ? DemoMarketplaceRepository.vikasha.companyId : DemoCompanyPageRepository.globalInfraId,
          tab: tab,
          supplier: seller ? DemoMarketplaceRepository.vikasha : null,
          repository: DemoCompanyPageRepository(),
          career: DemoCareerRepository(),
          market: market,
          thisYear: 2026,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await precacheAll(tester);
    await export(tester, find.byType(CompanyPageScreen), name);
    await expectLater(find.byType(CompanyPageScreen), matchesGoldenFile('goldens/$name.png'));
  }

  testWidgets('company page, a seller on Overview (demo content) at 390 x 1555', (tester) async {
    await page(tester, tab: CompanyTab.overview, height: 1555, name: 'supplier_overview');
  });

  testWidgets('company page, a seller on Services (demo content) at 390 x 1288', (tester) async {
    await page(tester, tab: CompanyTab.services, height: 1288, name: 'supplier_services');
  });

  testWidgets('company page, a seller on Reviews (demo content) at 390 x 1637', (tester) async {
    await page(tester, tab: CompanyTab.reviews, height: 1637, name: 'supplier_reviews');
  });

  testWidgets('company page, a company that only hires, on Overview (demo content) at 390 x 926', (tester) async {
    await page(tester, tab: CompanyTab.overview, height: 926, name: 'company_overview', seller: false);
  });
}
