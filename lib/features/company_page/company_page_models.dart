/// What the company page reads and draws: one page for `/companies/<id>` and `/vendors/<id>`, as the website's
/// `CompanyPage.tsx` (Overview, Services, Products, Jobs, People, Reviews), and who is looking at it.
library;

import 'dart:ui' show Color;

import '../account/account_models.dart' show MyCompanies;
import '../career/career_models.dart' show RatingSummary;
import '../career/company_insights_controller.dart' show InsightsTab;
import '../career/insights_models.dart' show CompanyPerson, reviewSubRatings;
import '../company/company_fields.dart' show companyProfileEditors;
import '../marketplace/marketplace_models.dart' show Supplier, SupplierLevel;
import '../marketplace/supplier_controller.dart' show SupplierTab;

/// The page's tabs (`COMPANY_TABS` less Credentials, which never shows; Salaries and Interviews were removed on
/// 22 Oct 2026). Services and Products show only while the company sells.
enum CompanyTab {
  overview('Overview'),
  services('Services'),
  products('Products'),
  jobs('Jobs'),
  people('People'),
  reviews('Reviews');

  const CompanyTab(this.word);

  /// The tab's name with no count.
  final String word;

  /// A `?tab=` value: an unknown or retired one (credentials, salaries, interviews) opens Overview, as on the website.
  static CompanyTab fromName(String? name) {
    for (final t in values) {
      if (t.name == name) return t;
    }
    return overview;
  }

  /// The career screens' tab, as the company page has it.
  static CompanyTab fromInsights(InsightsTab tab) => switch (tab) {
    InsightsTab.overview => overview,
    InsightsTab.services => services,
    InsightsTab.products => products,
    InsightsTab.jobs => jobs,
    InsightsTab.people => people,
    InsightsTab.reviews => reviews,
    InsightsTab.salaries || InsightsTab.interviews => overview,
  };

  /// The old supplier sheet's tab: its catalogue is Services, its proofs (the buyers' ratings) are on Reviews.
  static CompanyTab fromSupplier(SupplierTab tab) => switch (tab) {
    SupplierTab.overview => overview,
    SupplierTab.catalog => services,
    SupplierTab.proofs => reviews,
  };

  /// Shown on this company: Services and Products only while it sells.
  bool shownWhen({required bool sells}) => sells || (this != services && this != products);
}

/// A tab's label with its count (`jobs.json` `CompanyPage`): "Services" with none listed, "Services (3)",
/// "Products (0)", "Jobs (2)", "People (5)", "Reviews (7)". A count not read yet shows the bare word.
String companyTabLabel(CompanyTab tab, {int? services, int? products, int? jobs, int? people, int? reviews}) {
  String counted(int? n) => n == null ? tab.word : '${tab.word} ($n)';
  return switch (tab) {
    CompanyTab.overview => tab.word,
    CompanyTab.services => (services ?? 0) == 0 ? tab.word : counted(services),
    CompanyTab.products => counted(products),
    CompanyTab.jobs => counted(jobs),
    CompanyTab.people => counted(people),
    CompanyTab.reviews => counted(reviews),
  };
}

/// One of the company's offices (`branches`).
class CompanyOffice {
  const CompanyOffice({required this.id, required this.name, this.city, this.state, this.headOffice = false});

  final String id;
  final String name;
  final String? city;
  final String? state;
  final bool headOffice;

  /// The Offices chip: "{name} · {city}" and " (HQ)" for the head office.
  String get label => '$name${city == null ? '' : ' · $city'}${headOffice ? ' (HQ)' : ''}';

  factory CompanyOffice.fromJson(Map<String, dynamic> j) => CompanyOffice(
    id: '${j['id'] ?? ''}',
    name: _text(j['name']) ?? '',
    city: _text(j['city']),
    state: _text(j['state']),
    headOffice: j['isHeadOffice'] == true,
  );
}

/// A company's public page (`GET /companies/:id/careers`).
class CompanyProfile {
  const CompanyProfile({
    required this.id,
    required this.name,
    this.type,
    this.description,
    this.logoUrl,
    this.website,
    this.city,
    this.state,
    this.country,
    this.email,
    this.phone,
    this.foundedYear,
    this.createdAt,
    this.level = SupplierLevel.registered,
    this.size,
    this.industry,
    this.gallery = const [],
    this.messagingEnabled = true,
    this.branches = const [],
    this.jobsCount,
    this.ratingSummary = const RatingSummary(),
    this.peopleCount,
    this.supplierListingId,
    this.seeded = false,
  });

  final String id;
  final String name;
  final String? type;
  final String? description;

  /// Full URLs.
  final String? logoUrl;
  final List<String> gallery;
  final String? website;
  final String? city;
  final String? state;
  final String? country;
  final String? email;
  final String? phone;
  final int? foundedYear;
  final DateTime? createdAt;
  final SupplierLevel level;
  final String? size;
  final String? industry;

  /// False when the company has switched off messages from members.
  final bool messagingEnabled;
  final List<CompanyOffice> branches;

  /// Open jobs (`jobs.length`); null while not read.
  final int? jobsCount;
  final RatingSummary ratingSummary;

  /// ACTIVE members with a public profile; null while not read.
  final int? peopleCount;

  /// The company's supplier listing, when it sells.
  final String? supplierListingId;

  /// Built from what the opener knew (a job's company block, a supplier card), not read from the API.
  final bool seeded;

  bool get sells => supplierListingId != null;

  /// The banner: the first gallery picture.
  String? get banner => gallery.isEmpty ? null : gallery.first;

  CompanyOffice? get headOffice {
    for (final b in branches) {
      if (b.headOffice) return b;
    }
    return null;
  }

  /// [absolute] turns a stored `/uploads/...` path into a URL.
  factory CompanyProfile.fromJson(Map<String, dynamic> j, {String? Function(String?)? absolute}) {
    String? abs(String? p) => absolute == null ? p : absolute(p);
    final rs = j['ratingSummary'] is Map ? (j['ratingSummary'] as Map).cast<String, dynamic>() : const {};
    final dist = rs['distribution'] is Map ? rs['distribution'] as Map : const {};
    final subs = rs['subRatings'] is Map ? rs['subRatings'] as Map : const {};
    final listing = _text(j['supplierListingId']);
    return CompanyProfile(
      id: '${j['id'] ?? ''}',
      name: _text(j['name']) ?? '',
      type: _text(j['type']),
      description: _text(j['description']),
      logoUrl: abs(_text(j['logoUrl'])),
      website: _text(j['website']),
      city: _text(j['city']),
      state: _text(j['state']),
      country: _text(j['country']),
      email: _text(j['email']),
      phone: _text(j['phone']),
      foundedYear: _int(j['foundedYear']),
      createdAt: DateTime.tryParse('${j['createdAt'] ?? ''}'),
      level: SupplierLevel.parse(j['verificationLevel']),
      size: _text(j['size']),
      industry: _text(j['industry']),
      gallery: [
        for (final g in (j['gallery'] is List ? j['gallery'] as List : const []))
          if (abs(_text(g)) case final String url) url,
      ],
      messagingEnabled: j['messagingEnabled'] != false,
      branches: [
        for (final b in (j['branches'] is List ? j['branches'] as List : const []))
          if (b is Map) CompanyOffice.fromJson(b.cast<String, dynamic>()),
      ],
      jobsCount: j['jobs'] is List ? (j['jobs'] as List).length : null,
      ratingSummary: RatingSummary(
        count: _int(rs['count']) ?? 0,
        average: (rs['average'] as num?)?.toDouble(),
        distribution: {
          for (final e in dist.entries)
            if (int.tryParse('${e.key}') case final int star) star: (e.value as num?)?.toInt() ?? 0,
        },
        subRatings: {
          for (final e in reviewSubRatings.entries)
            if (subs[e.key] is num) e.value: (subs[e.key] as num).toDouble(),
        },
      ),
      peopleCount: _int(j['peopleCount']),
      supplierListingId: listing == null || listing.isEmpty ? null : listing,
    );
  }

  /// What a supplier card knows of its company, until the page is read.
  factory CompanyProfile.ofSupplier(Supplier s) => CompanyProfile(
    id: s.companyId,
    name: s.name,
    description: s.about,
    logoUrl: s.logoUrl,
    website: s.website,
    city: s.city,
    state: s.state,
    foundedYear: s.foundedYear,
    level: s.level,
    size: s.size,
    branches: [
      for (final h in s.hubs)
        CompanyOffice(id: h.id, name: h.name, city: h.city, state: h.state, headOffice: h.headOffice),
    ],
    supplierListingId: s.id,
    seeded: true,
  );

  /// A company known by its name and little else (a job's company block).
  factory CompanyProfile.named({
    required String id,
    required String name,
    String? description,
    String? logoUrl,
    String? city,
    String? size,
  }) => CompanyProfile(
    id: id,
    name: name,
    description: description,
    logoUrl: logoUrl,
    city: city,
    size: size,
    seeded: true,
  );
}

/// A page of the People tab (`GET /companies/:id/people`).
class CompanyPeoplePage {
  const CompanyPeoplePage({required this.people, required this.total, this.hasMore = false});

  final List<CompanyPerson> people;
  final int total;
  final bool hasMore;

  static const empty = CompanyPeoplePage(people: [], total: 0);
}

/// The People tab reads 24 a page, as the website (`PEOPLE_PAGE`); it shows a search box past one page.
const companyPeoplePage = 24;

/// What `GET /vendors/:id` carries that [Supplier] does not yet: the industries it serves, when it joined ICR, the
/// company's industry and its head office's address and phone. Read quietly: empty when it cannot be read.
class VendorExtras {
  const VendorExtras({this.verticals = const [], this.createdAt, this.industry, this.headOffice});

  final List<String> verticals;
  final DateTime? createdAt;
  final String? industry;
  final HeadOfficeAddress? headOffice;

  static const none = VendorExtras();

  factory VendorExtras.fromJson(Map<String, dynamic> j) {
    final company = j['company'] is Map ? (j['company'] as Map).cast<String, dynamic>() : const <String, dynamic>{};
    HeadOfficeAddress? head;
    for (final b in (company['branches'] is List ? company['branches'] as List : const [])) {
      if (b is Map && b['isHeadOffice'] == true) head = HeadOfficeAddress.fromJson(b.cast<String, dynamic>());
    }
    return VendorExtras(
      verticals: [
        for (final v in (j['verticals'] is List ? j['verticals'] as List : const []))
          if (v is String) v,
      ],
      createdAt: DateTime.tryParse('${j['createdAt'] ?? ''}'),
      industry: _text(company['industry']),
      headOffice: head,
    );
  }
}

/// The head office's street address and line (`company.branches[isHeadOffice]`).
class HeadOfficeAddress {
  const HeadOfficeAddress({this.addressLine, this.phone, this.city, this.state});

  final String? addressLine;
  final String? phone;
  final String? city;
  final String? state;

  factory HeadOfficeAddress.fromJson(Map<String, dynamic> j) => HeadOfficeAddress(
    addressLine: _text(j['addressLine']),
    phone: _text(j['phone']),
    city: _text(j['city']),
    state: _text(j['state']),
  );
}

/// Where the viewer stands on joining the company (`RequestToJoinButton`).
enum JoinState {
  /// Nothing to offer: a member, ICR staff, or nobody to ask.
  none,

  /// "Work Here?".
  offer,

  /// "Request Sent".
  requested,

  /// An admin added them: "Accept From My Companies".
  invited,
}

/// Who is looking at the page, from the session (the company they act for and their role there), every company they
/// belong to (`GET /me/companies`) and what the Marketplace knows of them. Pure.
class CompanyViewer {
  const CompanyViewer({
    required this.companyId,
    this.actingCompanyId,
    this.actingRole,
    this.myCompanies,
    this.memberOf = const {},
    this.requested = false,
    this.canAsk = true,
  });

  /// The page's company.
  final String companyId;
  final String? actingCompanyId;
  final String? actingRole;
  final MyCompanies? myCompanies;

  /// Companies the person belongs to, as another source knows them (the Marketplace's `myCompanyIds`).
  final Set<String> memberOf;

  /// A request sent from this page, before `/me/companies` is read again.
  final bool requested;

  /// False when the page has nothing to send a request through (no server above it).
  final bool canAsk;

  /// Acting for this company now.
  bool get isOwner => actingCompanyId != null && companyId.isNotEmpty && actingCompanyId == companyId;

  /// On its team, whichever company they act for now: they read its inbox and never message it from outside.
  bool get isMember =>
      isOwner || memberOf.contains(companyId) || (myCompanies?.companies.any((c) => c.companyId == companyId) ?? false);

  /// One of its admins (acting as COMPANY_ADMIN, or listed so on `/me/companies`): they do not review it.
  bool get isCompanyAdmin =>
      (isOwner && actingRole == 'COMPANY_ADMIN') ||
      (myCompanies?.companies.any((c) => c.companyId == companyId && c.role == 'COMPANY_ADMIN') ?? false);

  /// May change its logo and banner (`COMPANY_PROFILE_EDITORS`, acting for it).
  bool get canEditImages => isOwner && actingRole != null && companyProfileEditors.contains(actingRole);

  JoinState get joinState {
    final mine = myCompanies;
    if (!canAsk || isMember) return JoinState.none;
    if (mine != null && !mine.canJoinCompanies) return JoinState.none;
    if (mine != null && mine.invitations.any((i) => i.companyId == companyId)) return JoinState.invited;
    if (requested || (mine?.requests.any((r) => r.companyId == companyId) ?? false)) return JoinState.requested;
    return JoinState.offer;
  }

  /// "Message" is offered while the company takes messages and the viewer is not on its team.
  bool canMessage(CompanyProfile? profile) => (profile?.messagingEnabled ?? true) && !isMember;

  CompanyViewer copyWith({
    String? actingCompanyId,
    String? actingRole,
    MyCompanies? myCompanies,
    Set<String>? memberOf,
    bool? requested,
  }) => CompanyViewer(
    companyId: companyId,
    actingCompanyId: actingCompanyId ?? this.actingCompanyId,
    actingRole: actingRole ?? this.actingRole,
    myCompanies: myCompanies ?? this.myCompanies,
    memberOf: memberOf ?? this.memberOf,
    requested: requested ?? this.requested,
    canAsk: canAsk,
  );
}

/// What a message to the company is about (`MEMBER_MESSAGE_TOPICS`, `company-inbox.ts`).
enum MessageTopic {
  sales('SALES', 'Sales & Quotes'),
  careers('CAREERS', 'Careers'),
  partnership('PARTNERSHIP', 'Partnerships'),
  general('GENERAL', 'General');

  const MessageTopic(this.api, this.label);

  final String api;
  final String label;

  /// Sales & Quotes only while the company sells.
  static List<MessageTopic> offered({required bool sells}) => [
    for (final t in values)
      if (sells || t != sales) t,
  ];
}

/// The longest message the sheet takes (`MESSAGE_BODY_MAX`).
const companyMessageMax = 4000;

/// The longest note a join request takes.
const joinNoteMax = 500;

// ---- The seller's Overview ----------------------------------------------------------------------------------

/// Which icon a stat tile carries.
enum StatGlyph { projects, clients, rating, areas, team }

/// One tile of the stat strip (`SupplierStatStrip.tsx`).
class StatTile {
  const StatTile({required this.label, required this.value, required this.note, required this.glyph, this.suffix});

  final String label;
  final String value;

  /// After the number, muted: "/ 5.0".
  final String? suffix;
  final String note;
  final StatGlyph glyph;
}

/// The strip under a seller's hero: each tile only when it has a number, the first four kept (`MAX_TILES`), in the
/// website's order.
List<StatTile> statTilesFor(Supplier s) {
  final projects = s.projectsCompleted ?? 0;
  final clients = s.clientsServed ?? 0;
  final areas = [
    for (final a in s.serviceAreas)
      if (a.trim().isNotEmpty) a,
  ];
  final team = teamSizeWords(s.size);
  return [
    if (projects > 0)
      StatTile(
        label: 'Services Delivered',
        value: groupDigits(projects),
        note: 'Declared and awarded on ICR',
        glyph: StatGlyph.projects,
      ),
    if (clients > 0)
      StatTile(
        label: 'Customers Served',
        value: groupDigits(clients),
        note: 'Buyers who awarded work',
        glyph: StatGlyph.clients,
      ),
    if (s.ratingCount > 0)
      StatTile(
        label: 'Rating',
        value: s.rating.toStringAsFixed(1),
        suffix: '/ 5.0',
        note: s.ratingCount == 1 ? '1 verified rating' : '${groupDigits(s.ratingCount)} verified ratings',
        glyph: StatGlyph.rating,
      ),
    if (areas.isNotEmpty)
      StatTile(
        label: 'Locations',
        value: groupDigits(areas.length),
        note: areas.take(4).join(', '),
        glyph: StatGlyph.areas,
      ),
    if (team != null) StatTile(label: 'Team Size', value: team, note: 'Employees', glyph: StatGlyph.team),
  ].take(4).toList();
}

/// Said in place of the strip when a listing has no numbers yet.
const newListingNote = 'New listing — projects, clients and ratings will appear here as work completes through ICR.';

/// A company's size as the tile shows it: the range alone ("51–200"), from the API's key or a label.
String? teamSizeWords(String? size) {
  final raw = size?.trim();
  if (raw == null || raw.isEmpty) return null;
  const ranges = {'1-10': '1–10', '11-50': '11–50', '51-200': '51–200', '201-500': '201–500', '500+': '500+'};
  return ranges[raw] ?? raw.replaceAll(RegExp(r'\s*employees$', caseSensitive: false), '');
}

/// 12345 as "12,345".
String groupDigits(int n) {
  final digits = n.abs().toString();
  final out = StringBuffer(n < 0 ? '-' : '');
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) out.write(',');
    out.write(digits[i]);
  }
  return out.toString();
}

/// A heading and its line under a seller's About (`SupplierOverview`'s highlights).
class Highlight {
  const Highlight(this.title, this.text);

  final String title;
  final String text;

  @override
  bool operator ==(Object other) => other is Highlight && other.title == title && other.text == text;

  @override
  int get hashCode => Object.hash(title, text);

  @override
  String toString() => 'Highlight($title, $text)';
}

/// The three highlights: the industries it serves (up to four, unknown keys dropped), where it works (up to five)
/// and how fast it replies. With none of those, the company's industry under "Industry".
List<Highlight> highlightsFor(Supplier s, VendorExtras extras, {String? Function(String? key)? industryLabel}) {
  final verticals = [
    for (final k in extras.verticals)
      if (industryVerticalLabels[k] case final String label) label,
  ];
  final areas = [
    for (final a in s.serviceAreas)
      if (a.trim().isNotEmpty) a,
  ];
  final reply = responseTimeWords(s.responseTime);
  final out = [
    if (verticals.isNotEmpty) Highlight('Industries Segment', verticals.take(4).join(', ')),
    if (areas.isNotEmpty) Highlight('Locations', areas.take(5).join(', ')),
    if (reply != null) Highlight('Replies ${reply.toLowerCase()}', 'How quickly they usually answer a new enquiry.'),
  ];
  if (out.isEmpty && extras.industry != null) {
    final label = industryLabel == null ? extras.industry : industryLabel(extras.industry);
    if (label != null && label.isNotEmpty) out.add(Highlight('Industry', label));
  }
  return out;
}

/// `RESPONSE_TIME_LABELS`: "Within 4 hours".
String? responseTimeWords(String? bucket) => switch (bucket) {
  'WITHIN_1H' => 'Within 1 hour',
  'WITHIN_4H' => 'Within 4 hours',
  'WITHIN_24H' => 'Within 24 hours',
  'WITHIN_48H' => 'Within 2 days',
  'WITHIN_WEEK' => 'Within a week',
  null || '' => null,
  _ => bucket,
};

/// The industries a supplier serves (`INDUSTRY_VERTICALS`, `taxonomy-data.generated.ts`), by key.
const industryVerticalLabels = <String, String>{
  'CORPORATE_OFFICES': 'Corporate Offices',
  'IT_ITES': 'IT & ITES',
  'MANUFACTURING': 'Manufacturing',
  'AUTOMOTIVE': 'Automotive',
  'PHARMACEUTICALS': 'Pharmaceuticals',
  'HEALTHCARE': 'Healthcare',
  'HOSPITALS': 'Hospitals',
  'LIFE_SCIENCES': 'Life Sciences',
  'DATA_CENTERS': 'Data Centers',
  'BANKING_FINANCIAL_SERVICES': 'Banking & Financial Services',
  'RETAIL': 'Retail',
  'SHOPPING_MALLS': 'Shopping Malls',
  'AIRPORTS': 'Airports',
  'RAILWAYS_METRO': 'Railways & Metro',
  'PORTS': 'Ports',
  'WAREHOUSING_LOGISTICS': 'Warehousing & Logistics',
  'HOTELS': 'Hotels',
  'HOSPITALITY': 'Hospitality',
  'EDUCATION': 'Education',
  'UNIVERSITIES': 'Universities',
  'GOVERNMENT': 'Government',
  'SMART_CITIES': 'Smart Cities',
  'RESIDENTIAL_COMMUNITIES': 'Residential Communities',
  'MIXED_USE_DEVELOPMENTS': 'Mixed-Use Developments',
  'INDUSTRIAL_PARKS': 'Industrial Parks',
  'OIL_GAS': 'Oil & Gas',
  'POWER_UTILITIES': 'Power & Utilities',
  'TELECOM': 'Telecom',
  'MEDIA_ENTERTAINMENT': 'Media & Entertainment',
  'SEMICONDUCTOR': 'Semiconductor',
  'FOOD_PROCESSING': 'Food Processing',
  'AVIATION': 'Aviation',
  'DEFENSE_AEROSPACE': 'Defense & Aerospace',
};

/// The facts under a seller's hero (`SupplierHeroCard.tsx`): years, its first certification, GST, MSME, projects and
/// service areas. [thisYear] is passed so a test reads the same every year.
List<String> heroFactsFor(Supplier s, {required int thisYear, bool gstRegistered = false}) {
  final founded = s.foundedYear;
  final age = founded != null ? thisYear - founded : (s.yearsExperience ?? 0);
  final projects = s.projectsCompleted ?? 0;
  final areas = s.serviceAreas.length;
  return [
    if (age >= 1) age == 1 ? '1+ year of experience' : '$age+ years of experience',
    if (s.certificationNames.isNotEmpty) s.certificationNames.first,
    if (gstRegistered || s.gstRegistered) 'GST registered',
    if ((s.msmeNumber ?? '').isNotEmpty) 'MSME registered',
    if (projects > 0) projects == 1 ? '1 project delivered' : '${groupDigits(projects)} projects delivered',
    if (areas > 0) areas == 1 ? '1 service area' : '$areas service areas',
  ];
}

/// "Member Since Mar 2026".
String monthYear(DateTime at) {
  const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  final local = at.toLocal();
  return '${months[local.month - 1]} ${local.year}';
}

/// "Mar 4, 2026".
String monthDayYear(DateTime at) {
  const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  final local = at.toLocal();
  return '${months[local.month - 1]} ${local.day}, ${local.year}';
}

/// The duotone a company with no banner gets (`plates.ts`), the one its card shows: the sum of the id's character
/// codes, kept under 997, picks one of six at 158°.
(Color, Color) companyPlate(String id) {
  var n = 0;
  for (final c in id.codeUnits) {
    n = (n + c) % 997;
  }
  return _plates[n % _plates.length];
}

const _plates = <(Color, Color)>[
  (Color(0xFF1E4E7E), Color(0xFF0F2A4A)),
  (Color(0xFF13426D), Color(0xFF081D33)),
  (Color(0xFF2D6A4C), Color(0xFF123A2A)),
  (Color(0xFF274B72), Color(0xFF0C2540)),
  (Color(0xFF3A5F86), Color(0xFF132C46)),
  (Color(0xFF1B5A6B), Color(0xFF0A2B35)),
];

/// A website as its bare host ("vikasha.example.in").
String hostOf(String website) {
  final text = website.trim();
  final uri = Uri.tryParse(text.contains('://') ? text : 'https://$text');
  final host = uri?.host ?? text;
  return host.startsWith('www.') ? host.substring(4) : host;
}

String? _text(Object? v) {
  if (v == null) return null;
  final s = '$v'.trim();
  return s.isEmpty ? null : s;
}

int? _int(Object? v) => v is num ? v.toInt() : int.tryParse('${v ?? ''}');
