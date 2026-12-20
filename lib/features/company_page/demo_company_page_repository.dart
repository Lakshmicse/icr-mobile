import '../account/account_models.dart' show MyCompanies, PickedPhoto;
import '../career/career_models.dart' show RatingSummary;
import '../career/career_repository.dart';
import '../../core/api/api_error.dart';
import '../career/insights_models.dart' show CompanyPerson, InsightPage;
import '../jobs/job_models.dart' show JobPage;
import '../marketplace/marketplace_models.dart' show SupplierLevel;
import 'company_page_models.dart';
import 'company_page_repository.dart';

/// The sample company pages: Global Infra Solutions (it hires, it does not sell) and Vikasha Aero Tech (it sells as
/// `demo-vikasha`). A join request and a new logo or banner are kept in memory.
class DemoCompanyPageRepository extends CompanyPageRepository {
  DemoCompanyPageRepository({this.career, this.mine});

  /// Where the people come from, so a page opened beside the job board lists the board's people.
  final CareerRepository? career;

  /// The viewer's companies, when a test names them.
  MyCompanies? mine;

  /// What was sent, newest last.
  final joinRequests = <({String companyId, String? note})>[];
  final uploads = <String>[];
  String? logo;
  String? banner;
  bool bannerSet = false;
  bool logoSet = false;

  static const globalInfraId = 'global-infra';
  static const vikashaCompanyId = 'demo-vikasha-company';
  static const vikashaListingId = 'demo-vikasha';

  @override
  Future<CompanyProfile> careers(String companyId) async {
    final known = companyId == vikashaCompanyId || companyId == globalInfraId;
    final source = career;
    if (!known && source != null) return _ofCareer(source, companyId);
    final base = companyId == vikashaCompanyId ? _vikasha : _globalInfra(companyId);
    return CompanyProfile(
      id: base.id,
      name: base.name,
      type: base.type,
      description: base.description,
      logoUrl: logoSet ? logo : base.logoUrl,
      gallery: bannerSet ? [?banner] : base.gallery,
      website: base.website,
      city: base.city,
      state: base.state,
      country: base.country,
      email: base.email,
      phone: base.phone,
      foundedYear: base.foundedYear,
      createdAt: base.createdAt,
      level: base.level,
      size: base.size,
      industry: base.industry,
      messagingEnabled: base.messagingEnabled,
      branches: base.branches,
      jobsCount: base.jobsCount,
      ratingSummary: base.ratingSummary,
      peopleCount: base.peopleCount,
      supplierListingId: base.supplierListingId,
    );
  }

  /// Another company of the career source's: what it knows of the company, its rating and its people.
  static Future<CompanyProfile> _ofCareer(CareerRepository source, String id) async {
    final company = await source.company(id);
    if (company == null) throw ApiError('Company not found', statusCode: 404);
    final results = await Future.wait<Object?>([
      source.ratingSummary(id).then<Object?>((r) => r, onError: (_) => null),
      source.people(id).then<Object?>((r) => r, onError: (_) => null),
      source.companyJobs(id).then<Object?>((r) => r, onError: (_) => null),
    ]);
    final summary = results[0] as RatingSummary?;
    final people = results[1] as InsightPage<CompanyPerson>?;
    final jobs = results[2] as JobPage?;
    return CompanyProfile(
      id: id,
      name: company.name,
      description: company.description,
      logoUrl: company.logo?.url,
      website: company.website,
      city: company.city,
      size: company.size,
      level: company.verified ? SupplierLevel.verified : SupplierLevel.registered,
      ratingSummary: summary ?? const RatingSummary(),
      peopleCount: people?.total ?? people?.items.length,
      jobsCount: jobs?.jobs.length,
    );
  }

  static CompanyProfile _globalInfra(String id) => CompanyProfile(
    id: id,
    name: 'Global Infra Solutions',
    type: 'BUYER',
    description:
        'Leading Indian commercial real estate management operator handling 42M+ sq.ft. of prime institutional tech '
        'parks and industrial hubs.',
    website: 'https://globalinfra.example.in',
    city: 'Bengaluru',
    state: 'Karnataka',
    country: 'India',
    foundedYear: 2004,
    createdAt: DateTime.utc(2026, 3, 4),
    level: SupplierLevel.verified,
    size: '500+',
    industry: 'REAL_ESTATE',
    branches: const [
      CompanyOffice(id: 'gi-hq', name: 'Head Office', city: 'Bengaluru', state: 'Karnataka', headOffice: true),
      CompanyOffice(id: 'gi-pune', name: 'West Region', city: 'Pune', state: 'Maharashtra'),
    ],
    jobsCount: 2,
    ratingSummary: const RatingSummary(
      count: 2,
      average: 4.5,
      distribution: {1: 0, 2: 0, 3: 0, 4: 1, 5: 1},
      subRatings: {'Work-Life Balance': 4.0, 'Compensation & Benefits': 3.5, 'Workplace Culture': 4.5},
    ),
    peopleCount: 2,
  );

  static final _vikasha = CompanyProfile(
    id: vikashaCompanyId,
    name: 'Vikasha Aero Tech',
    type: 'SUPPLIER',
    description:
        'Revolutionizing commercial facility maintenance through DGCA-licensed robotic and drone-based cleaning '
        'solutions, completely eliminating human rigging risk on high-rise glass facades.',
    website: 'https://vikasha.example.in',
    city: 'Bengaluru',
    state: 'Karnataka',
    country: 'India',
    email: 'hello@vikasha.example.in',
    foundedYear: 2019,
    createdAt: DateTime.utc(2026, 3, 4),
    level: SupplierLevel.elite,
    size: '51-200',
    industry: 'FACILITY_MANAGEMENT',
    branches: const [
      CompanyOffice(id: 'h1', name: 'Bengaluru HQ', city: 'Bengaluru', state: 'Karnataka', headOffice: true),
    ],
    jobsCount: 0,
    peopleCount: 0,
    supplierListingId: vikashaListingId,
  );

  @override
  Future<CompanyPeoplePage> people(String companyId, {int page = 1, String? search}) async {
    final source = career;
    var people = <CompanyPerson>[];
    var total = 0;
    var more = false;
    if (source != null) {
      final read = await source.people(companyId, page: page);
      people = read.items;
      total = read.total ?? read.items.length;
      more = read.hasMore;
    } else if (companyId != vikashaCompanyId) {
      people = const [
        CompanyPerson(id: 'priya', name: 'Priya Sharma', headline: 'Lead Talent Partner @ Global Infra', years: 9),
        CompanyPerson(id: 'nikhil', name: 'Nikhil Menon', headline: 'Head of Facilities Operations', years: 14),
      ];
      total = page == 1 ? people.length : 0;
      if (page > 1) people = const [];
    }
    final words = search?.trim().toLowerCase() ?? '';
    if (words.isEmpty) return CompanyPeoplePage(people: people, total: total, hasMore: more);
    final found = [
      for (final p in people)
        if (p.name.toLowerCase().contains(words)) p,
    ];
    return CompanyPeoplePage(people: found, total: found.length);
  }

  @override
  Future<MyCompanies?> myCompanies() async => mine;

  @override
  Future<void> requestToJoin(String companyId, {String? note}) async =>
      joinRequests.add((companyId: companyId, note: note));

  @override
  Future<VendorExtras> vendorExtras(String vendorId) async => vendorId == vikashaListingId
      ? VendorExtras(
          verticals: const ['CORPORATE_OFFICES', 'IT_ITES', 'DATA_CENTERS'],
          createdAt: DateTime.utc(2026, 3, 4),
          industry: 'FACILITY_MANAGEMENT',
          headOffice: const HeadOfficeAddress(
            addressLine: '12 Airport Road',
            phone: '+91 80 4000 1100',
            city: 'Bengaluru',
            state: 'Karnataka',
          ),
        )
      : VendorExtras.none;

  @override
  Future<String> upload(PickedPhoto file, {required String purpose}) async {
    final path = '/uploads/$purpose-${uploads.length + 1}.jpg';
    uploads.add(path);
    return path;
  }

  @override
  Future<void> setLogo(String? url) async {
    logo = url;
    logoSet = true;
  }

  @override
  Future<void> setBanner(String? url) async {
    banner = url;
    bannerSet = true;
  }
}
