import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/theme/app_theme.dart';
import 'package:icr_mobile/features/career/career_models.dart' show RatingSummary;
import 'package:icr_mobile/features/career/demo_career_repository.dart';
import 'package:icr_mobile/features/career/insights_models.dart' show CompanyPerson;
import 'package:icr_mobile/features/company_page/company_page_models.dart';
import 'package:icr_mobile/features/company_page/company_page_screen.dart';
import 'package:icr_mobile/features/company_page/demo_company_page_repository.dart';
import 'package:icr_mobile/features/marketplace/marketplace_filters.dart' show SupplierPage;
import 'package:icr_mobile/features/marketplace/marketplace_models.dart';

import 'helpers/fonts.dart';
import 'marketplace_fakes.dart';

/// The company page at a small phone, the design's phone and a tablet, on every tab: a seller with long names, four
/// facts in its strip, four industries and three similar suppliers, and a company that only hires. Nothing may
/// overflow.

const _long = 'Vikasha Aero Tech Robotic Facade Maintenance and Drone Engineering Services Private Limited';
const _sellerCompany = 'co-v7';

class _LongPages extends DemoCompanyPageRepository {
  @override
  Future<CompanyProfile> careers(String companyId) async => companyId == _sellerCompany
      ? CompanyProfile(
          id: _sellerCompany,
          name: _long,
          description: List.filled(12, 'Robotic and drone-based facade cleaning for high-rise glass towers.').join(' '),
          website: 'https://www.vikasha-aero-tech-robotic-facade-maintenance.example.in',
          city: 'Thiruvananthapuram',
          state: 'Kerala',
          email: 'enquiries.and.partnerships@vikasha-aero-tech.example.in',
          foundedYear: 2019,
          createdAt: DateTime.utc(2026, 3, 4),
          level: SupplierLevel.elite,
          size: '1001-5000',
          jobsCount: 12,
          peopleCount: 1234,
          ratingSummary: const RatingSummary(
            count: 1200,
            average: 4.4,
            distribution: {1: 10, 2: 40, 3: 150, 4: 400, 5: 600},
            subRatings: {'Work-Life Balance': 4.0, 'Compensation & Benefits': 3.5, 'Career Growth': 4.5},
          ),
          supplierListingId: 'v7',
        )
      : super.careers(companyId);

  @override
  Future<VendorExtras> vendorExtras(String vendorId) async => VendorExtras(
    verticals: const ['CORPORATE_OFFICES', 'IT_ITES', 'DATA_CENTERS', 'HEALTHCARE'],
    createdAt: DateTime.utc(2026, 3, 4),
    industry: 'FACILITY_MANAGEMENT',
    headOffice: const HeadOfficeAddress(
      addressLine: 'Tower 4, Embassy Tech Village, Outer Ring Road, Devarabisanahalli',
      phone: '+91 80 4000 1100',
      city: 'Thiruvananthapuram',
      state: 'Kerala',
    ),
  );

  @override
  Future<CompanyPeoplePage> people(String companyId, {int page = 1, String? search}) async => CompanyPeoplePage(
    people: [
      for (var i = 1; i <= 24; i++)
        CompanyPerson(
          id: 'p$i',
          name: 'Venkataramanan Subrahmanyam Iyer-Krishnamurthy $i',
          headline: 'Head of Integrated Facilities Management and Workplace Experience, South Asia and Middle East',
          years: 27,
        ),
    ],
    total: 1234,
    hasMore: true,
  );
}

SpyMarketplaceRepository _market() => SpyMarketplaceRepository()
  ..supplierAnswer = ((id) => fullSupplier(id, name: _long, ratingCount: 12345))
  ..searchAnswer = ((filters, page) => SupplierPage(
    suppliers: [
      for (var i = 1; i <= 3; i++)
        fakeSupplier(
          'a$i',
          name: 'Greenguard Integrated Pest Control and Hygiene Services Number $i',
          headline: 'Integrated pest control, hygiene, sanitation and deep-cleaning for commercial campuses',
        ),
    ],
    total: 3,
    page: 1,
    hasMore: false,
  ));

Future<void> pumpAt(WidgetTester tester, double width, {required String companyId, required CompanyTab tab}) async {
  tester.view.physicalSize = Size(width, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: buildAppTheme(),
      home: CompanyPageScreen(
        companyId: companyId,
        tab: tab,
        supplier: companyId == _sellerCompany ? fullSupplier('v7', name: _long, ratingCount: 12345) : null,
        career: DemoCareerRepository(),
        repository: _LongPages(),
        marketplace: _market(),
        links: RecordingLinks(),
        thisYear: 2026,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadAppFonts);

  for (final width in [360.0, 390.0, 1000.0]) {
    for (final tab in CompanyTab.values) {
      testWidgets('a seller with long names, ${tab.name}, at ${width.toInt()} dp', (tester) async {
        await pumpAt(tester, width, companyId: _sellerCompany, tab: tab);
        expect(tester.takeException(), isNull);
        final chip = find.byKey(ValueKey('tab-${tab.name}'));
        expect(chip, findsOneWidget);
        // The open tab is brought into view in its row.
        final box = tester.getRect(chip);
        expect(box.left, greaterThanOrEqualTo(0));
        expect(box.right, lessThanOrEqualTo(width));
      });
    }
    for (final tab in [CompanyTab.overview, CompanyTab.jobs, CompanyTab.people, CompanyTab.reviews]) {
      testWidgets('a company that only hires, ${tab.name}, at ${width.toInt()} dp', (tester) async {
        await pumpAt(tester, width, companyId: DemoCompanyPageRepository.globalInfraId, tab: tab);
        expect(tester.takeException(), isNull);
      });
    }
  }
}
