import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/config.dart';
import 'package:icr_mobile/core/util/share_link.dart';
import 'package:icr_mobile/features/account/account_models.dart';
import 'package:icr_mobile/features/career/company_insights_controller.dart';
import 'package:icr_mobile/features/company_page/company_links.dart';
import 'package:icr_mobile/features/company_page/company_page_models.dart';
import 'package:icr_mobile/features/marketplace/marketplace_models.dart';
import 'package:icr_mobile/features/marketplace/supplier_controller.dart';

/// A careers answer as `GET /companies/:id/careers` gives it (trimmed to what the page reads).
Map<String, dynamic> careersJson({String? listing = 'v1', bool? messaging}) => {
  'id': 'c1',
  'name': 'Vikasha Aero Tech',
  'type': 'SUPPLIER',
  'description': 'Drones for facades.',
  'logoUrl': '/uploads/logo.png',
  'website': 'https://www.vikasha.example.in',
  'city': 'Bengaluru',
  'state': 'Karnataka',
  'country': 'India',
  'email': 'hello@vikasha.example.in',
  'foundedYear': 2019,
  'createdAt': '2026-03-04T10:00:00.000Z',
  'verificationLevel': 'CERTIFIED',
  'size': '51-200',
  'gallery': ['/uploads/banner.jpg', '/uploads/second.jpg'],
  'messagingEnabled': ?messaging,
  'branches': [
    {'id': 'b1', 'name': 'Head Office', 'city': 'Bengaluru', 'state': 'Karnataka', 'isHeadOffice': true},
    {'id': 'b2', 'name': 'West', 'city': 'Pune', 'state': 'Maharashtra', 'isHeadOffice': false},
  ],
  'jobs': [
    {'id': 'j1'},
    {'id': 'j2'},
  ],
  'ratingSummary': {
    'count': 4,
    'average': 4.25,
    'distribution': {'5': 2, '4': 1, '3': 1},
    'subRatings': {'workLife': 4.5, 'compensation': 3.0, 'culture': null},
  },
  'peopleCount': 5,
  'supplierListingId': listing,
};

MyCompanies mine({
  List<Map<String, dynamic>> companies = const [],
  List<Map<String, dynamic>> requests = const [],
  List<Map<String, dynamic>> invitations = const [],
  bool canJoin = true,
}) => MyCompanies.fromJson({
  'personalRole': 'PROFESSIONAL',
  'canJoinCompanies': canJoin,
  'companies': companies,
  'requests': requests,
  'invitations': invitations,
});

Supplier seller({
  int? projects,
  int? clients,
  double rating = 4.6,
  int ratingCount = 0,
  List<String> areas = const [],
  String? size,
  String? response,
}) => Supplier(
  id: 'v1',
  companyId: 'c1',
  name: 'Vikasha Aero Tech',
  rating: rating,
  ratingCount: ratingCount,
  projectsCompleted: projects,
  clientsServed: clients,
  serviceAreas: areas,
  size: size,
  responseTime: response,
);

void main() {
  group('CompanyTab', () {
    test('fromName: an unknown or retired tab opens Overview; each of the six opens itself', () {
      for (final name in [null, '', 'credentials', 'salaries', 'interviews', 'nonsense']) {
        expect(CompanyTab.fromName(name), CompanyTab.overview, reason: '$name');
      }
      for (final t in CompanyTab.values) {
        expect(CompanyTab.fromName(t.name), t);
      }
      expect(CompanyTab.fromInsights(InsightsTab.salaries), CompanyTab.overview);
      expect(CompanyTab.fromInsights(InsightsTab.interviews), CompanyTab.overview);
      expect(CompanyTab.fromInsights(InsightsTab.people), CompanyTab.people);
      expect(CompanyTab.fromSupplier(SupplierTab.catalog), CompanyTab.services);
      expect(CompanyTab.fromSupplier(SupplierTab.proofs), CompanyTab.reviews);
    });

    test('Services and Products show only while the company sells', () {
      expect(CompanyTab.values.where((t) => t.shownWhen(sells: false)).map((t) => t.word), [
        'Overview',
        'Jobs',
        'People',
        'Reviews',
      ]);
      expect(CompanyTab.values.where((t) => t.shownWhen(sells: true)), hasLength(6));
    });

    test('the labels carry their counts as the website words them', () {
      expect(companyTabLabel(CompanyTab.services), 'Services');
      expect(companyTabLabel(CompanyTab.services, services: 0), 'Services');
      expect(companyTabLabel(CompanyTab.services, services: 3), 'Services (3)');
      expect(companyTabLabel(CompanyTab.products, products: 0), 'Products (0)');
      expect(companyTabLabel(CompanyTab.jobs, jobs: 2), 'Jobs (2)');
      expect(companyTabLabel(CompanyTab.people, people: 5), 'People (5)');
      expect(companyTabLabel(CompanyTab.reviews, reviews: 4 + 3), 'Reviews (7)');
      expect(companyTabLabel(CompanyTab.jobs), 'Jobs', reason: 'a count not read yet shows the bare word');
      expect(companyTabLabel(CompanyTab.overview, jobs: 9), 'Overview');
    });
  });

  group('CompanyProfile.fromJson', () {
    test('reads the careers answer', () {
      final p = CompanyProfile.fromJson(careersJson());
      expect(p.sells, isTrue);
      expect(p.supplierListingId, 'v1');
      expect(p.peopleCount, 5);
      expect(p.jobsCount, 2);
      expect(p.ratingSummary.count, 4);
      expect(p.ratingSummary.subRatings, {'Work-Life Balance': 4.5, 'Compensation & Benefits': 3.0});
      expect(p.branches.map((b) => b.headOffice), [true, false]);
      expect(p.headOffice!.label, 'Head Office · Bengaluru (HQ)');
      expect(p.banner, '/uploads/banner.jpg');
      expect(p.level, SupplierLevel.certified);
      expect(p.messagingEnabled, isTrue, reason: 'missing reads as true');
      expect(p.createdAt, DateTime.utc(2026, 3, 4, 10));
    });

    test('a company that does not sell, and one that takes no messages', () {
      final p = CompanyProfile.fromJson(careersJson(listing: null, messaging: false));
      expect(p.sells, isFalse);
      expect(p.messagingEnabled, isFalse);
    });
  });

  group('CompanyViewer', () {
    test('acting for the company as its admin: owner, member, admin, edits images, no Message', () {
      const v = CompanyViewer(companyId: 'c1', actingCompanyId: 'c1', actingRole: 'COMPANY_ADMIN');
      expect((v.isOwner, v.isMember, v.isCompanyAdmin, v.canEditImages), (true, true, true, true));
      expect(v.canMessage(null), isFalse);
      expect(v.joinState, JoinState.none);
    });

    test('acting for it as a recruiter: a member, not an admin (so may review it), no image edits', () {
      const v = CompanyViewer(companyId: 'c1', actingCompanyId: 'c1', actingRole: 'RECRUITER');
      expect((v.isMember, v.isCompanyAdmin, v.canEditImages), (true, false, false));
    });

    test('acting for another company, listed here as its admin: an admin, not the owner', () {
      final v = CompanyViewer(
        companyId: 'c1',
        actingCompanyId: 'c2',
        actingRole: 'COMPANY_ADMIN',
        myCompanies: mine(
          companies: [
            {'companyId': 'c1', 'name': 'Vikasha', 'role': 'COMPANY_ADMIN'},
          ],
        ),
      );
      expect((v.isOwner, v.isMember, v.isCompanyAdmin, v.canEditImages), (false, true, true, false));
    });

    test('listed as a professional: a member, not an admin', () {
      final v = CompanyViewer(
        companyId: 'c1',
        myCompanies: mine(
          companies: [
            {'companyId': 'c1', 'name': 'Vikasha', 'role': 'PROFESSIONAL'},
          ],
        ),
      );
      expect((v.isMember, v.isCompanyAdmin), (true, false));
    });

    test('a stranger may message a company that takes messages, and may ask to join', () {
      const v = CompanyViewer(companyId: 'c1');
      expect(v.canMessage(CompanyProfile.fromJson(careersJson())), isTrue);
      expect(v.canMessage(CompanyProfile.fromJson(careersJson(messaging: false))), isFalse);
      expect(v.joinState, JoinState.offer);
    });

    test('where they stand with the team: staff none, requested, invited', () {
      expect(CompanyViewer(companyId: 'c1', myCompanies: mine(canJoin: false)).joinState, JoinState.none);
      expect(
        CompanyViewer(
          companyId: 'c1',
          myCompanies: mine(
            requests: [
              {'companyId': 'c1', 'name': 'Vikasha', 'role': 'PROFESSIONAL'},
            ],
          ),
        ).joinState,
        JoinState.requested,
      );
      expect(
        CompanyViewer(
          companyId: 'c1',
          myCompanies: mine(
            invitations: [
              {'companyId': 'c1', 'name': 'Vikasha', 'role': 'PROFESSIONAL'},
            ],
          ),
        ).joinState,
        JoinState.invited,
      );
      expect(const CompanyViewer(companyId: 'c1').copyWith(requested: true).joinState, JoinState.requested);
      expect(const CompanyViewer(companyId: 'c1', canAsk: false).joinState, JoinState.none);
    });
  });

  group('the seller\'s numbers', () {
    test('the stat strip drops zeros, keeps four, in the website\'s order and words', () {
      expect(statTilesFor(seller()), isEmpty);
      final tiles = statTilesFor(
        seller(
          projects: 1200,
          clients: 40,
          ratingCount: 3,
          areas: ['Bengaluru', 'Pune', 'Chennai', 'Hyderabad', 'Mumbai'],
          size: '51-200 employees',
        ),
      );
      expect(tiles.map((t) => t.label), ['Services Delivered', 'Customers Served', 'Rating', 'Locations']);
      expect(tiles.first.value, '1,200');
      expect(tiles[2].value, '4.6');
      expect(tiles[2].suffix, '/ 5.0');
      expect(tiles[2].note, '3 verified ratings');
      expect(tiles[3].note, 'Bengaluru, Pune, Chennai, Hyderabad');
      final team = statTilesFor(seller(size: '51-200 employees')).single;
      expect((team.label, team.value, team.note), ('Team Size', '51-200', 'Employees'));
      expect(statTilesFor(seller(size: '51-200')).single.value, '51–200');
    });

    test('the plate is stable for an id and walks the six bases', () {
      expect(companyPlate('c1'), companyPlate('c1'));
      final seen = {
        for (final id in ['a', 'b', 'c', 'd', 'e', 'f']) companyPlate(id),
      };
      expect(seen, hasLength(6));
    });

    test('the highlights: four industries, five places, how fast it replies; else the industry', () {
      final extras = VendorExtras(
        verticals: const ['CORPORATE_OFFICES', 'IT_ITES', 'NOT_A_KEY', 'DATA_CENTERS', 'HOSPITALS', 'AIRPORTS'],
      );
      final h = highlightsFor(seller(areas: ['A', 'B', 'C', 'D', 'E', 'F'], response: 'WITHIN_4H'), extras);
      expect(h.map((x) => x.title), ['Industries Segment', 'Locations', 'Replies within 4 hours']);
      expect(h.first.text.split(', '), hasLength(4));
      expect(h.first.text, isNot(contains('NOT_A_KEY')));
      expect(h[1].text, 'A, B, C, D, E');
      expect(h[2].text, 'How quickly they usually answer a new enquiry.');
      final bare = highlightsFor(
        seller(),
        const VendorExtras(industry: 'FACILITY_MANAGEMENT'),
        industryLabel: (k) => k == 'FACILITY_MANAGEMENT' ? 'Facility Management' : k,
      );
      expect(bare, [const Highlight('Industry', 'Facility Management')]);
    });
  });

  group('links', () {
    test("the page's address, which a share tags as a company (the website's `shareLink`)", () {
      expect(companyPageUri('c1').toString(), '${AppConfig.siteUrl}/companies/c1');
      expect(companyPageUri('c1', tab: CompanyTab.people).toString(), '${AppConfig.siteUrl}/companies/c1?tab=people');
      expect(
        shareLink(companyPageUri('c1', tab: CompanyTab.people), ShareChannel.native).toString(),
        '${AppConfig.siteUrl}/companies/c1?tab=people&utm_source=share_via&utm_medium=native&utm_content=company',
      );
    });
  });
}
