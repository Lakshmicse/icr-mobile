import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/api/api_client.dart';
import 'package:icr_mobile/core/api/api_error.dart';
import 'package:icr_mobile/core/auth/auth_controller.dart';
import 'package:icr_mobile/core/auth/session_user.dart';
import 'package:icr_mobile/core/theme/app_theme.dart';
import 'package:icr_mobile/core/widgets/chips.dart';
import 'package:icr_mobile/features/account/account_models.dart' show MyCompanies, PickedPhoto;
import 'package:icr_mobile/features/career/career_models.dart' show EmployerReview, RatingSummary;
import 'package:icr_mobile/features/career/company_insights_controller.dart';
import 'package:icr_mobile/features/career/company_insights_screen.dart';
import 'package:icr_mobile/features/career/demo_career_repository.dart';
import 'package:icr_mobile/features/career/insights_models.dart' show CompanyPerson;
import 'package:icr_mobile/features/company_page/company_page_controller.dart';
import 'package:icr_mobile/features/company_page/company_page_models.dart';
import 'package:icr_mobile/features/company_page/company_page_repository.dart';
import 'package:icr_mobile/features/company_page/company_page_screen.dart';
import 'package:icr_mobile/features/company_page/demo_company_page_repository.dart';
import 'package:icr_mobile/features/company_page/widgets/company_hero.dart' show CompanyHeroLogo;
import 'package:icr_mobile/features/company_page/widgets/contact_info_sheet.dart' show contactRowsFor;
import 'package:icr_mobile/features/company_page/widgets/reviews_tab.dart' show MyReviewNote;
import 'package:icr_mobile/features/jobs/jobs_navigation.dart';
import 'package:icr_mobile/features/marketplace/catalog_models.dart' show CatalogService;
import 'package:icr_mobile/features/marketplace/marketplace_filters.dart' show SupplierPage;
import 'package:icr_mobile/features/marketplace/marketplace_models.dart';
import 'package:icr_mobile/features/marketplace/marketplace_repository.dart';
import 'package:icr_mobile/features/marketplace/supplier_controller.dart';
import 'package:icr_mobile/features/marketplace/supplier_sheet.dart';
import 'package:icr_mobile/features/messaging/demo_messaging_repository.dart';
import 'package:icr_mobile/features/messaging/messaging_repository.dart';
import 'package:provider/provider.dart';

import 'career_fakes.dart' show FakeApi, fakeClient;
import 'helpers/account_harness.dart' show MemoryTokenStore;
import 'helpers/fonts.dart';
import 'marketplace_fakes.dart';

/// The company page (`/companies/<id>`, MART-1 / JOBS-10 / MART-13): one page for a company that hires and one that
/// sells, its six tabs, and what the viewer does from it. Demo sources, with spies where a call must be seen.

const _globalInfra = DemoCompanyPageRepository.globalInfraId;
const _sellerCompany = 'co-v7';

/// The signed-in person, acting for [companyId] (or as themselves) in [role].
SessionUser _member({String? companyId, String role = 'PROFESSIONAL'}) => SessionUser(
  id: 'me',
  email: 'member@icr.test',
  firstName: 'Test',
  lastName: 'Member',
  role: role,
  companyId: companyId,
);

class _Session extends AuthController {
  _Session(this._who)
    : super(
        api: ApiClient(tokens: MemoryTokenStore(), baseUrl: 'http://api.test/api/v1'),
        tokens: MemoryTokenStore(),
      );

  final SessionUser? _who;

  @override
  SessionUser? get user => _who;
}

/// Records "Message" and opens nothing.
class _Messaging extends DemoMessagingRepository {
  final started = <String>[];

  @override
  Future<String> startWithCompany(String companyId, String topic, {String? message}) async {
    started.add('$companyId $topic $message');
    throw ApiError('Recorded.');
  }
}

/// The sample pages, with a seller of the test's own and as many people as a test wants.
class _Pages extends DemoCompanyPageRepository {
  _Pages({
    super.mine,
    this.crowd = 0,
    this.seller = _sellerProfile,
    this.headOffice,
    this.careersGate,
    this.extrasGate,
    this.uploadGate,
  });

  /// How many people are listed (0: the sample's two).
  final int crowd;

  /// The seller's careers profile, and its listing's head office.
  final CompanyProfile seller;
  final HeadOfficeAddress? headOffice;

  /// While set, the careers read, the listing's extras and an upload wait for them.
  final Completer<void>? careersGate;
  final Completer<void>? extrasGate;
  final Completer<void>? uploadGate;
  int careersReads = 0;
  final peopleAsked = <({int page, String? search})>[];

  @override
  Future<CompanyProfile> careers(String companyId) async {
    careersReads++;
    await careersGate?.future;
    return companyId == _sellerCompany ? seller : super.careers(companyId);
  }

  @override
  Future<VendorExtras> vendorExtras(String vendorId) async {
    await extrasGate?.future;
    return vendorId == 'v7'
        ? VendorExtras(createdAt: DateTime.utc(2026, 3, 4), headOffice: headOffice)
        : super.vendorExtras(vendorId);
  }

  @override
  Future<String> upload(PickedPhoto file, {required String purpose}) async {
    await uploadGate?.future;
    return super.upload(file, purpose: purpose);
  }

  @override
  Future<CompanyPeoplePage> people(String companyId, {int page = 1, String? search}) async {
    if (crowd == 0) return super.people(companyId, page: page, search: search);
    peopleAsked.add((page: page, search: search));
    final all = [
      for (var i = 1; i <= crowd; i++) CompanyPerson(id: 'p$i', name: 'Member $i', headline: 'Engineer', years: i),
    ];
    final words = search?.toLowerCase();
    final found = words == null ? all : all.where((p) => p.name.toLowerCase().contains(words)).toList();
    final start = (page - 1) * companyPeoplePage;
    final rows = found.skip(start).take(companyPeoplePage).toList();
    return CompanyPeoplePage(people: rows, total: found.length, hasMore: start + rows.length < found.length);
  }
}

const _sellerProfile = CompanyProfile(
  id: _sellerCompany,
  name: 'Vikasha Aero Tech',
  description: 'Drones for high-rise facades.',
  website: 'https://vikasha.example.in',
  city: 'Bengaluru',
  state: 'Karnataka',
  foundedYear: 2019,
  level: SupplierLevel.elite,
  size: '51-200',
  jobsCount: 1,
  peopleCount: 3,
  ratingSummary: RatingSummary(count: 2, average: 4.0),
  supplierListingId: 'v7',
);

/// A Marketplace whose search for similar suppliers also holds the seller itself and another of its listings.
SpyMarketplaceRepository _market() => SpyMarketplaceRepository()
  ..supplierAnswer = ((id) => fullSupplier(id))
  ..searchAnswer = ((filters, page) => SupplierPage(
    suppliers: [
      fullSupplier('v7'),
      const Supplier(id: 'v8', companyId: _sellerCompany, name: 'Vikasha Rentals'),
      fakeSupplier('a1', name: 'BlueDot'),
      fakeSupplier('a2', name: 'InnoWork'),
      fakeSupplier('a3', name: 'GreenGuard'),
      fakeSupplier('a4', name: 'SafeHome'),
    ],
    total: 6,
    page: 1,
    hasMore: false,
  ));

class _Harness {
  _Harness({required this.links, required this.pages, required this.market, required this.messaging});

  final RecordingLinks links;
  final _Pages pages;
  final SpyMarketplaceRepository market;
  final _Messaging messaging;
}

Future<_Harness> _pumpPage(
  WidgetTester tester, {
  String companyId = _globalInfra,
  CompanyTab tab = CompanyTab.overview,
  Supplier? supplier,
  _Pages? pages,
  SessionUser? user,
  JobsNavigation jobsNavigation = JobsNavigation.none,
  FakeApi? api,
  Future<PickedPhoto?> Function()? pickImage,
  double height = 1600,
  SpyMarketplaceRepository? market,
}) async {
  tester.view.physicalSize = Size(390, height);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final session = _Session(user);
  addTearDown(session.dispose);
  final h = _Harness(
    links: RecordingLinks(),
    pages: pages ?? _Pages(),
    market: market ?? _market(),
    messaging: _Messaging(),
  );
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        Provider<MessagingRepository>.value(value: h.messaging),
        ChangeNotifierProvider<AuthController>.value(value: session),
        if (api != null) Provider<ApiClient>.value(value: fakeClient(api)),
      ],
      child: MaterialApp(
        theme: buildAppTheme(),
        home: CompanyPageScreen(
          companyId: companyId,
          tab: tab,
          supplier: supplier,
          career: DemoCareerRepository(),
          repository: h.pages,
          marketplace: h.market,
          links: h.links,
          jobsNavigation: jobsNavigation,
          pickImage: pickImage,
          thisYear: 2026,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return h;
}

Future<_Harness> _pumpSeller(
  WidgetTester tester, {
  SessionUser? user,
  CompanyTab tab = CompanyTab.overview,
  double height = 1600,
  FakeApi? api,
  _Pages? pages,
  SpyMarketplaceRepository? market,
  Supplier? supplier,
  Future<PickedPhoto?> Function()? pickImage,
}) => _pumpPage(
  tester,
  companyId: _sellerCompany,
  supplier: supplier ?? fullSupplier('v7'),
  user: user,
  tab: tab,
  height: height,
  api: api,
  pages: pages,
  market: market,
  pickImage: pickImage,
);

/// The tab chips' words, in order.
List<String> tabWords(WidgetTester tester) => [
  for (final chip in tester.widgetList<IcrChip>(
    find.byWidgetPredicate((w) => w is IcrChip && '${(w.key as ValueKey?)?.value}'.startsWith('tab-')),
  ))
    chip.label,
];

ChipTone toneOf(WidgetTester tester, CompanyTab tab) =>
    tester.widget<IcrChip>(find.byKey(ValueKey('tab-${tab.name}'))).tone;

Future<void> openTab(WidgetTester tester, CompanyTab tab) async {
  await tester.tap(find.byKey(ValueKey('tab-${tab.name}')));
  await tester.pumpAndSettle();
}

bool sendEnabled(WidgetTester tester) =>
    tester
        .widget<FilledButton>(
          find.descendant(of: find.byKey(const Key('sheet.save')), matching: find.byType(FilledButton)),
        )
        .onPressed !=
    null;

MyCompanies _mine({
  List<Map<String, dynamic>> companies = const [],
  List<Map<String, dynamic>> invitations = const [],
  bool canJoin = true,
}) => MyCompanies.fromJson({
  'personalRole': 'PROFESSIONAL',
  'canJoinCompanies': canJoin,
  'companies': companies,
  'requests': const <Object>[],
  'invitations': invitations,
});

void main() {
  setUpAll(loadAppFonts);

  group('13-15. the tabs and where the page opens', () {
    testWidgets('13. a company that does not sell opens on Overview with Overview, Jobs, People and Reviews', (
      tester,
    ) async {
      await _pumpPage(tester);
      expect(tabWords(tester), ['Overview', 'Jobs (2)', 'People (2)', 'Reviews (2)']);
      expect(toneOf(tester, CompanyTab.overview), ChipTone.primary);
      for (final gone in ['Salaries', 'Interviews', 'Compliances']) {
        expect(find.textContaining(gone), findsNothing);
      }
      expect(
        find.byKey(const ValueKey('request-quote')),
        findsNothing,
        reason: 'no bar for a company that does not sell',
      );
    });

    testWidgets('14. a seller opens on Overview with six tabs, the trust row, the stat strip, hubs, desk and three '
        'similar suppliers', (tester) async {
      await _pumpSeller(tester, height: 4200);
      final words = tabWords(tester);
      expect(words.first, 'Overview');
      expect(words[1], startsWith('Services ('));
      expect(words.sublist(2), ['Products (0)', 'Jobs (1)', 'People (3)', 'Reviews (86)']);
      expect(find.text('ICR Verified Supplier'), findsOneWidget);
      expect(find.text('Member Since Mar 2026'), findsOneWidget);
      for (final label in ['Services Delivered', 'Rating', 'Locations', 'Team Size']) {
        expect(find.text(label), findsWidgets, reason: label);
      }
      for (final glyph in ['projects', 'rating', 'areas', 'team']) {
        expect(find.byKey(ValueKey('stat-$glyph')), findsOneWidget, reason: glyph);
      }
      expect(find.byKey(const ValueKey('stat-clients')), findsNothing, reason: 'no customers served: dropped');
      expect(find.byKey(const ValueKey('operating-hubs')), findsOneWidget);
      expect(find.byKey(const ValueKey('support-desk')), findsOneWidget);
      expect(find.text('Suggested Similar Suppliers'), findsOneWidget);
      for (final id in ['a1', 'a2', 'a3']) {
        expect(find.byKey(ValueKey('similar-$id')), findsOneWidget, reason: id);
      }
      for (final id in ['v7', 'v8', 'a4']) {
        expect(find.byKey(ValueKey('similar-$id')), findsNothing, reason: id);
      }
      expect(find.byKey(const ValueKey('request-quote')), findsOneWidget);
    });

    testWidgets('15. the career openers\' Salaries opens Overview; the Marketplace\'s proofs open Reviews', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final market = _market();
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(),
          home: Builder(
            builder: (context) => Scaffold(
              body: Column(
                children: [
                  TextButton(
                    key: const ValueKey('by-id'),
                    onPressed: () => openCompanyInsightsById(
                      context,
                      companyId: _globalInfra,
                      repository: DemoCareerRepository(),
                      tab: InsightsTab.salaries,
                    ),
                    child: const Text('Company'),
                  ),
                  TextButton(
                    key: const ValueKey('proofs'),
                    onPressed: () => showSupplierSheetById(context, 'v7', tab: SupplierTab.proofs, repository: market),
                    child: const Text('Supplier'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.byKey(const ValueKey('by-id')));
      await tester.pumpAndSettle();
      expect(find.byType(CompanyInsightsScreen), findsOneWidget);
      expect(toneOf(tester, CompanyTab.overview), ChipTone.primary);
      expect(find.text('Global Infra Solutions'), findsWidgets);
      Navigator.of(tester.element(find.byType(CompanyInsightsScreen))).pop();
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('proofs')));
      await tester.pumpAndSettle();
      expect(toneOf(tester, CompanyTab.reviews), ChipTone.primary);
      expect(find.text('Rate This Supplier'), findsOneWidget);
    });
  });

  group('16-18. the employer hero', () {
    testWidgets('16. the banner plate, the logo, Contact Info\'s rows, the open jobs, and "2 people on ICR"', (
      tester,
    ) async {
      final h = await _pumpPage(tester);
      expect(find.byKey(const ValueKey('company-plate')), findsOneWidget);
      expect(find.byType(CompanyHeroLogo), findsOneWidget);
      expect(find.text('2 open jobs'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('contact-info')));
      await tester.pumpAndSettle();
      for (final row in ['contact-page', 'contact-website', 'contact-hq', 'contact-founded', 'contact-since']) {
        expect(find.byKey(ValueKey(row)), findsOneWidget, reason: row);
      }
      expect(find.text('Global Infra Solutions on ICR'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('contact-website')));
      await tester.pumpAndSettle();
      expect(h.links.outside, ['https://globalinfra.example.in']);
      expect(
        find.byKey(const ValueKey('contact-sheet')),
        findsNothing,
        reason: 'a row that opens something closes the sheet',
      );

      await tester.tap(find.byKey(const ValueKey('people-on-icr')));
      await tester.pumpAndSettle();
      expect(toneOf(tester, CompanyTab.people), ChipTone.primary);
      expect(find.text('Members from this organisation (2)'), findsOneWidget);
    });

    testWidgets('17. Message: a topic, a message of at most 4,000 characters, sent to the company\'s inbox', (
      tester,
    ) async {
      final h = await _pumpPage(tester);
      await tester.tap(find.byKey(const ValueKey('company-message')));
      await tester.pumpAndSettle();
      expect(find.text('Message Global Infra Solutions'), findsOneWidget);
      expect(tester.widget<IcrChip>(find.byKey(const ValueKey('topic-general'))).tone, ChipTone.primary);
      expect(find.byKey(const ValueKey('topic-sales')), findsNothing, reason: 'Sales & Quotes only while it sells');
      expect(sendEnabled(tester), isFalse);

      final field = find.descendant(
        of: find.byKey(const ValueKey('company-message-body')),
        matching: find.byType(EditableText),
      );
      await tester.enterText(find.byKey(const ValueKey('company-message-body')), 'x' * 4001);
      await tester.pumpAndSettle();
      expect(tester.widget<EditableText>(field.first).controller.text.length, 4000);

      await tester.enterText(find.byKey(const ValueKey('company-message-body')), 'Hello there');
      await tester.tap(find.byKey(const ValueKey('topic-careers')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('sheet.save')));
      await tester.pumpAndSettle();
      expect(h.messaging.started, ['$_globalInfra CAREERS Hello there']);
    });

    testWidgets('17b. a seller\'s bar opens Message on Sales & Quotes; a member gets the Company Inbox instead', (
      tester,
    ) async {
      await _pumpSeller(tester);
      await tester.tap(find.byKey(const ValueKey('message-supplier')));
      await tester.pumpAndSettle();
      expect(tester.widget<IcrChip>(find.byKey(const ValueKey('topic-sales'))).tone, ChipTone.primary);
      expect(find.text('Sales & Quotes'), findsOneWidget);
    });

    testWidgets('17c. someone on the team sees Company Inbox and no Message', (tester) async {
      await _pumpPage(
        tester,
        user: _member(companyId: _globalInfra, role: 'RECRUITER'),
      );
      expect(find.byKey(const ValueKey('company-inbox')), findsOneWidget);
      expect(find.byKey(const ValueKey('company-message')), findsNothing);
    });

    testWidgets('18. Work Here? sends the note; the hero and the People card then say Request Sent', (tester) async {
      final h = await _pumpPage(tester);
      expect(find.text('Work Here?'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('join-request')));
      await tester.pumpAndSettle();
      expect(find.text('Ask to Join Global Infra Solutions'), findsOneWidget);
      await tester.enterText(find.byKey(const ValueKey('join-note')), 'I run the Pune site.');
      await tester.tap(find.byKey(const Key('sheet.save')));
      await tester.pumpAndSettle();
      expect(h.pages.joinRequests, [(companyId: _globalInfra, note: 'I run the Pune site.')]);
      expect(find.byKey(const ValueKey('join-request-sent')), findsOneWidget);

      await openTab(tester, CompanyTab.people);
      expect(find.text('Are You Part of Global Infra Solutions?'), findsOneWidget);
      expect(
        find.descendant(of: find.byKey(const ValueKey('join-card')), matching: find.text('Request Sent')),
        findsOneWidget,
      );
    });

    testWidgets('18b. an invitation shows Accept From My Companies, which opens the invitations', (tester) async {
      final h = await _pumpPage(
        tester,
        pages: _Pages(
          mine: _mine(
            invitations: [
              {'companyId': _globalInfra, 'name': 'Global Infra Solutions', 'role': 'PROFESSIONAL'},
            ],
          ),
        ),
      );
      expect(find.text('Accept From My Companies'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('join-invited')));
      await tester.pumpAndSettle();
      expect(h.links.paths, ['/account/companies?focus=invitations']);
    });

    testWidgets('18c. a member and ICR staff are offered neither', (tester) async {
      await _pumpPage(
        tester,
        pages: _Pages(
          mine: _mine(
            companies: [
              {'companyId': _globalInfra, 'name': 'Global Infra Solutions', 'role': 'PROFESSIONAL'},
            ],
          ),
        ),
      );
      expect(find.byKey(const ValueKey('join-request')), findsNothing);
      expect(find.byKey(const ValueKey('join-invited')), findsNothing);
    });

    testWidgets('18d. staff, who cannot join companies, are offered neither', (tester) async {
      await _pumpPage(tester, pages: _Pages(mine: _mine(canJoin: false)));
      expect(find.byKey(const ValueKey('join-request')), findsNothing);
      await openTab(tester, CompanyTab.people);
      expect(find.byKey(const ValueKey('join-card')), findsNothing);
    });
  });

  group('19. MART-13: who may review the company', () {
    testWidgets('a recruiter acting for it may; the hero and the Reviews tab offer it', (tester) async {
      await _pumpPage(
        tester,
        user: _member(companyId: _globalInfra, role: 'RECRUITER'),
      );
      expect(find.byKey(const ValueKey('hero-write-review')), findsOneWidget);
      await openTab(tester, CompanyTab.reviews);
      expect(find.byKey(const ValueKey('write-review')), findsOneWidget);
      expect(find.textContaining('You work at'), findsNothing);
    });

    testWidgets('its admin, acting for it, is not asked, and is told nothing', (tester) async {
      await _pumpPage(
        tester,
        user: _member(companyId: _globalInfra, role: 'COMPANY_ADMIN'),
      );
      expect(find.byKey(const ValueKey('hero-write-review')), findsNothing);
      await openTab(tester, CompanyTab.reviews);
      expect(find.byKey(const ValueKey('write-review')), findsNothing);
      expect(find.textContaining('You work at'), findsNothing);
    });

    testWidgets('its admin acting for another company (listed by /me/companies) is not asked either', (tester) async {
      await _pumpPage(
        tester,
        user: _member(companyId: 'elsewhere', role: 'COMPANY_ADMIN'),
        pages: _Pages(
          mine: _mine(
            companies: [
              {'companyId': _globalInfra, 'name': 'Global Infra Solutions', 'role': 'COMPANY_ADMIN'},
            ],
          ),
        ),
      );
      expect(find.byKey(const ValueKey('hero-write-review')), findsNothing);
      await openTab(tester, CompanyTab.reviews);
      expect(find.byKey(const ValueKey('write-review')), findsNothing);
    });
  });

  group('21. People', () {
    testWidgets('30 people: the count, a search box, 24 a page, a search through the repository, and the profile', (
      tester,
    ) async {
      final opened = <String>[];
      final pages = _Pages(crowd: 30);
      await _pumpPage(
        tester,
        pages: pages,
        tab: CompanyTab.people,
        height: 4200,
        jobsNavigation: JobsNavigation(onOpenProfile: opened.add),
      );
      expect(find.text('Members from this organisation (30)'), findsOneWidget);
      expect(find.byKey(const ValueKey('people-search')), findsOneWidget);
      expect(find.byKey(const ValueKey('person-p24')), findsOneWidget);
      expect(find.byKey(const ValueKey('person-p25')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('view-more')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('person-p30')), findsOneWidget);
      expect(pages.peopleAsked.map((a) => a.page), [1, 2]);

      await tester.tap(find.byKey(const ValueKey('view-profile-p1')));
      await tester.pumpAndSettle();
      expect(opened, ['p1']);

      await tester.enterText(find.byKey(const ValueKey('people-search')), 'Member 3');
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      expect(pages.peopleAsked.last, (page: 1, search: 'Member 3'));
      expect(find.text('2 people on ICR matching "Member 3"'), findsOneWidget);

      await tester.enterText(find.byKey(const ValueKey('people-search')), 'zz');
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      expect(find.text('No One Called “zz”'), findsOneWidget);
      expect(find.text('Try another name.'), findsOneWidget);
    });
  });

  group('22. the owner', () {
    testWidgets('Edit Listing opens the company\'s identity; no Enquiry, no RFQ; the bar says it is theirs', (
      tester,
    ) async {
      final h = await _pumpSeller(
        tester,
        user: _member(companyId: _sellerCompany, role: 'COMPANY_ADMIN'),
      );
      expect(find.byKey(const ValueKey('company-enquiry')), findsNothing);
      expect(find.byKey(const ValueKey('request-quote')), findsNothing);
      expect(find.byKey(const ValueKey('own-listing')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('edit-listing')));
      await tester.pumpAndSettle();
      expect(h.links.paths, ['/company?tab=identity']);
    });

    testWidgets('an editor adds a banner: with none, the pencil goes straight to the pictures; then upload, save and '
        'read the page again', (tester) async {
      final pages = _Pages();
      var picks = 0;
      await _pumpPage(
        tester,
        pages: pages,
        user: _member(companyId: _globalInfra, role: 'COMPANY_ADMIN'),
        pickImage: () async {
          picks++;
          return const PickedPhoto(bytes: [1, 2, 3], name: 'banner.jpg');
        },
      );
      expect(find.byKey(const ValueKey('edit-logo')), findsOneWidget);
      final reads = pages.careersReads;
      await tester.tap(find.byKey(const ValueKey('edit-banner')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('image-remove')), findsNothing, reason: 'nothing to remove: no menu');
      expect(picks, 1);
      expect(pages.uploads, ['/uploads/company-banner-1.jpg']);
      expect((pages.bannerSet, pages.banner), (true, '/uploads/company-banner-1.jpg'));
      expect(pages.careersReads, greaterThan(reads));

      // Now there is a banner: the menu offers Upload a New Banner and Remove Banner.
      await tester.tap(find.byKey(const ValueKey('edit-banner')));
      await tester.pumpAndSettle();
      expect(find.text('Upload a New Banner'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('image-remove')));
      await tester.pumpAndSettle();
      expect(picks, 1, reason: 'Remove picks nothing');
      expect((pages.bannerSet, pages.banner), (true, null));
    });

    testWidgets('while a logo saves, its pencil turns into a spinner and the pencils take no tap', (tester) async {
      final gate = Completer<void>();
      final pages = _Pages(uploadGate: gate);
      var picks = 0;
      await _pumpPage(
        tester,
        pages: pages,
        user: _member(companyId: _globalInfra, role: 'COMPANY_ADMIN'),
        pickImage: () async {
          picks++;
          return const PickedPhoto(bytes: [1, 2, 3], name: 'logo.png');
        },
      );
      await tester.tap(find.byKey(const ValueKey('edit-logo')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(
        find.descendant(of: find.byKey(const ValueKey('edit-logo')), matching: find.byType(CircularProgressIndicator)),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('edit-banner')),
          matching: find.byType(CircularProgressIndicator),
        ),
        findsNothing,
      );
      await tester.tap(find.byKey(const ValueKey('edit-banner')));
      await tester.pump();
      expect(picks, 1, reason: 'a second tap while saving does nothing');
      gate.complete();
      await tester.pumpAndSettle();
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(pages.uploads, ['/uploads/company-logo-1.jpg']);
    });

    testWidgets('someone acting for it as a professional may not change the images', (tester) async {
      await _pumpPage(tester, user: _member(companyId: _globalInfra));
      expect(find.byKey(const ValueKey('edit-banner')), findsNothing);
      expect(find.byKey(const ValueKey('edit-logo')), findsNothing);
    });
  });

  group('23. Report a Problem', () {
    FakeApi desk() => FakeApi({
      'POST /support/tickets': (_) => {'id': 't9', 'reference': 9},
    });

    Future<void> raise(WidgetTester tester) async {
      await tester.enterText(find.byKey(const Key('raise.subject')), 'Wrong phone number');
      await tester.enterText(find.byKey(const Key('raise.body')), 'The number listed does not answer.');
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('sheet.save')));
      await tester.pumpAndSettle();
    }

    testWidgets('a seller\'s: a Market Place request about the listing, then the ticket opens', (tester) async {
      final api = desk();
      await _pumpSeller(tester, api: api, height: 4200);
      expect(find.text('Report a Problem with This Supplier'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('report-company')));
      await tester.pumpAndSettle();
      await raise(tester);
      final sent = api.last('POST /support/tickets').data as Map;
      expect((sent['category'], sent['contextType'], sent['contextId']), ('MARKETPLACE_RFQ', 'SUPPLIER', 'v7'));
      expect(api.calls, contains('GET /support/tickets/t9'));
    });

    testWidgets('any other company\'s: an Other request about the company', (tester) async {
      final api = desk();
      await _pumpPage(tester, api: api, height: 2400);
      expect(find.text('Report a Problem with This Company'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('report-company')));
      await tester.pumpAndSettle();
      await raise(tester);
      final sent = api.last('POST /support/tickets').data as Map;
      expect((sent['category'], sent['contextType'], sent['contextId']), ('OTHER', 'COMPANY', _globalInfra));
      expect(api.calls, contains('GET /support/tickets/t9'));
    });
  });

  testWidgets('24. with nothing to read the page from, a seller still draws its hero, six tabs and bar', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: CompanyPageScreen(
          companyId: _sellerCompany,
          supplier: fullSupplier('v7'),
          repository: EmptyCompanyPageRepository(),
          marketplace: _market(),
          links: RecordingLinks(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Vikasha Aero Tech'), findsOneWidget);
    expect(tabWords(tester), hasLength(6));
    expect(find.byKey(const ValueKey('request-quote')), findsOneWidget);
    expect(find.byKey(const ValueKey('company-not-found')), findsNothing);
  });

  testWidgets('25. Share hands over the page\'s link with the website\'s share tags', (tester) async {
    final h = await _pumpPage(tester);
    await tester.tap(find.byKey(const ValueKey('company-share')));
    await tester.pumpAndSettle();
    final text = h.links.shared.single;
    expect(text, startsWith('Global Infra Solutions on ICR\n'));
    final link = Uri.parse(text.split('\n').last);
    expect(link.path, '/companies/$_globalInfra');
    // The phone's share sheet is the website's `native` channel (`shareLink`); `share` is no channel it knows.
    expect(link.queryParameters, {'utm_source': 'share_via', 'utm_medium': 'native', 'utm_content': 'company'});
  });

  group('26-33. the review\'s fixes (12 Dec 2026)', () {
    testWidgets('26. a saved seller opened through the career doors shows its bookmark filled; a tap takes it back', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final market = _market();
      await market.setSaved('v7', true);
      market.saves.clear();
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            Provider<MarketplaceRepository>.value(value: market),
            Provider<CompanyPageRepository>.value(value: _Pages()),
            Provider<MessagingRepository>.value(value: _Messaging()),
          ],
          child: MaterialApp(
            theme: buildAppTheme(),
            home: Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  key: const ValueKey('by-id'),
                  onPressed: () =>
                      openCompanyInsightsById(context, companyId: _sellerCompany, repository: DemoCareerRepository()),
                  child: const Text('Company'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.byKey(const ValueKey('by-id')));
      await tester.pumpAndSettle();
      final save = find.byKey(const ValueKey('supplier-save'));
      expect(find.descendant(of: save, matching: find.byIcon(Icons.bookmark)), findsOneWidget);
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(market.saves, [
        (id: 'v7', saved: false),
      ], reason: 'the tap takes the bookmark back, it does not save again');
      expect(find.descendant(of: save, matching: find.byIcon(Icons.bookmark_border)), findsOneWidget);
    });

    testWidgets('26b. a seller handed to a page with no Marketplace behind it reads the bookmark too', (tester) async {
      final market = _market();
      await market.setSaved('v7', true);
      await _pumpSeller(tester, market: market);
      expect(
        find.descendant(of: find.byKey(const ValueKey('supplier-save')), matching: find.byIcon(Icons.bookmark)),
        findsOneWidget,
      );
    });

    testWidgets('27. "what it does" names its services\' categories in words, most listed first, on a page with its '
        'own Marketplace', (tester) async {
      final market = _market()
        ..servicesAnswer = ((_) => const [
          CatalogService(
            id: 'x1',
            companyId: _sellerCompany,
            name: 'Guarding',
            category: 'SECURITY',
            subcategory: 'PHYSICAL_SECURITY',
          ),
          CatalogService(
            id: 'x2',
            companyId: _sellerCompany,
            name: 'CCTV',
            category: 'SECURITY',
            subcategory: 'ELECTRONIC_SECURITY',
          ),
          CatalogService(
            id: 'x3',
            companyId: _sellerCompany,
            name: 'Soft Services',
            category: 'FACILITY_MANAGEMENT',
            subcategory: 'HOUSEKEEPING',
          ),
        ]);
      await _pumpSeller(tester, market: market);
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('what-it-does'))).data,
        'Security Services · Integrated Facility Management',
      );
    });

    testWidgets('28. the seller hero offers no Company Inbox to a member acting for another company', (tester) async {
      await _pumpSeller(
        tester,
        user: _member(companyId: 'elsewhere'),
        pages: _Pages(
          mine: _mine(
            companies: [
              {'companyId': _sellerCompany, 'name': 'Vikasha Aero Tech', 'role': 'PROFESSIONAL'},
            ],
          ),
        ),
      );
      expect(find.byKey(const ValueKey('company-enquiry')), findsOneWidget);
      expect(find.byKey(const ValueKey('company-inbox')), findsNothing);
      expect(find.byKey(const ValueKey('company-message')), findsNothing, reason: 'a member does not message it');
    });

    test('29. Contact Info: Headquarters ends with the country; On ICR Since is the company\'s own date', () {
      final p = CompanyProfile(
        id: 'c1',
        name: 'Acme',
        city: 'Pune',
        state: 'Maharashtra',
        country: 'India',
        createdAt: DateTime.utc(2025, 1, 9, 12),
      );
      final extras = VendorExtras(
        createdAt: DateTime.utc(2026, 3, 4, 12),
        headOffice: const HeadOfficeAddress(addressLine: '12 Airport Road', city: 'Bengaluru', state: 'Karnataka'),
      );
      final rows = {for (final r in contactRowsFor(p, extras)) r.key: r.value};
      expect(rows['contact-hq'], '12 Airport Road, Bengaluru, Karnataka, India');
      expect(rows['contact-since'], 'Jan 9, 2025', reason: 'the company joined then; the listing came later');
      final plain = {for (final r in contactRowsFor(p, VendorExtras.none)) r.key: r.value};
      expect(plain['contact-hq'], 'Pune, Maharashtra, India');
      final seeded = {
        for (final r in contactRowsFor(const CompanyProfile(id: 'c1', name: 'Acme', seeded: true), extras))
          r.key: r.value,
      };
      expect(seeded['contact-since'], 'Mar 4, 2026', reason: 'with no company date, the listing\'s');
    });

    testWidgets('30. the workplace rating sits on Overview for a company that only hires, on Reviews for a seller', (
      tester,
    ) async {
      await _pumpPage(tester, tab: CompanyTab.reviews);
      expect(find.byKey(const ValueKey('rating-card')), findsNothing);
      await openTab(tester, CompanyTab.overview);
      expect(find.byKey(const ValueKey('rating-card')), findsOneWidget);
    });

    testWidgets('30b. a seller\'s Reviews tab keeps the workplace rating', (tester) async {
      await _pumpSeller(tester, tab: CompanyTab.reviews, height: 4200);
      expect(find.byKey(const ValueKey('rating-card')), findsOneWidget);
    });

    testWidgets('31. the Support Desk: the head office\'s street first, the phone, email and website open, and a hub '
        'named after its city says it once', (tester) async {
      final listing = fullSupplier(
        'v7',
        hubs: const [
          SupplierHub(id: 'h1', name: 'Pune', city: 'Pune', state: 'Maharashtra', headOffice: true),
          SupplierHub(id: 'h2', name: 'Chennai Hub', city: 'Chennai', state: 'Tamil Nadu'),
        ],
      );
      final h = await _pumpSeller(
        tester,
        height: 4200,
        market: _market()..supplierAnswer = ((_) => listing),
        pages: _Pages(
          seller: CompanyProfile(
            id: _sellerCompany,
            name: 'Vikasha Aero Tech',
            website: 'https://vikasha.example.in',
            city: 'Pune',
            state: 'Maharashtra',
            email: 'sales@vikasha.example.in',
            phone: '+91 20 4000 1300',
            level: SupplierLevel.elite,
            supplierListingId: 'v7',
          ),
          headOffice: const HeadOfficeAddress(addressLine: '12 Airport Road', city: 'Pune', state: 'Maharashtra'),
        ),
        supplier: listing,
      );
      final hubs = find.byKey(const ValueKey('operating-hubs'));
      expect(find.descendant(of: hubs, matching: find.text('Pune')), findsOneWidget);
      expect(find.descendant(of: hubs, matching: find.text('Chennai Hub (Chennai)')), findsOneWidget);
      expect(find.textContaining('Pune (Pune)'), findsNothing);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('desk-hq')),
          matching: find.textContaining('12 Airport Road, Pune, Maharashtra', findRichText: true),
        ),
        findsOneWidget,
      );
      for (final row in ['desk-phone', 'desk-email', 'desk-website']) {
        await tester.ensureVisible(find.byKey(ValueKey(row)));
        await tester.tap(find.byKey(ValueKey(row)));
        await tester.pumpAndSettle();
      }
      expect(h.links.outside, ['tel:+912040001300', 'mailto:sales@vikasha.example.in', 'https://vikasha.example.in']);
    });

    testWidgets('32. a refused review says why when the moderator left a note', (tester) async {
      final refused = EmployerReview(id: 'r1', rating: 3, createdAt: DateTime.utc(2026, 12, 1), status: 'REJECTED');
      Future<void> show(String? note) => tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MyReviewNote(review: refused, note: note),
          ),
        ),
      );
      await show('Names are not allowed.');
      expect(
        find.text('Your review was not published: Names are not allowed. You can edit and resubmit.'),
        findsOneWidget,
      );
      await show('  ');
      expect(find.text('Your review was not published. You can edit and resubmit.'), findsOneWidget);
    });

    test('33. a page closed while its first reads run makes no seller and reads no listing', () async {
      final gate = Completer<void>();
      final market = _market();
      final c = CompanyPageController(
        companyId: _sellerCompany,
        repository: _Pages(careersGate: gate),
        marketplace: market,
      );
      final started = c.start();
      c.dispose();
      gate.complete();
      await started;
      expect(c.seller, isNull);
      expect(market.calls, isNot(contains('supplier')));
    });

    test('33b. a page closed while the listing is read asks for no similar suppliers', () async {
      final gate = Completer<void>();
      final market = _market();
      final c = CompanyPageController(
        companyId: _sellerCompany,
        repository: _Pages(extrasGate: gate),
        marketplace: market,
        supplier: fullSupplier('v7'),
      );
      final started = c.start();
      await Future<void>.delayed(Duration.zero);
      c.dispose();
      gate.complete();
      await started;
      expect(market.calls, contains('supplier'));
      expect(market.calls, isNot(contains('suppliers')));
    });
  });
}
