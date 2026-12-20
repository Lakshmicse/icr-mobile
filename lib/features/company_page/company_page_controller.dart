import 'dart:async' show unawaited;

import 'package:flutter/foundation.dart';

import '../../core/api/api_error.dart';
import '../account/account_models.dart' show PickedPhoto;
import '../career/career_repository.dart';
import '../career/company_insights_controller.dart';
import '../career/insights_models.dart' show CompanyPerson;
import '../jobs/job_models.dart' show JobCompany;
import '../marketplace/marketplace_controller.dart';
import '../marketplace/marketplace_filters.dart';
import '../marketplace/marketplace_models.dart';
import '../marketplace/marketplace_repository.dart';
import '../marketplace/supplier_controller.dart';
import 'company_page_models.dart';
import 'company_page_repository.dart';

/// The state of one company page (`/companies/<id>`): the public careers profile, who is looking, the selling half
/// when it sells (the listing, its services and products, the bookmark), the workplace reviews and open jobs, the
/// people listed there, and what the viewer does from here (ask to join, change the logo or banner).
class CompanyPageController extends ChangeNotifier {
  CompanyPageController({
    required this.companyId,
    required this.repository,
    this.career,
    this.marketplace,
    this.market,
    this.ownMarket = false,
    CompanyProfile? seed,
    Supplier? supplier,
    CompanyTab tab = CompanyTab.overview,
    String? actingCompanyId,
    String? actingRole,
  }) : _profile = seed ?? (supplier == null ? null : CompanyProfile.ofSupplier(supplier)),
       _tab = tab,
       _viewer = CompanyViewer(
         companyId: companyId,
         actingCompanyId: actingCompanyId,
         actingRole: actingRole,
         canAsk: repository.reads,
       ) {
    final source = career;
    if (source != null) {
      insights = CompanyInsightsController(
        repository: source,
        company: JobCompany(id: companyId, name: _profile?.name ?? ''),
        tab: _insightsTab(tab),
      )..addListener(_relay);
    }
    if (supplier != null) _sell(supplier);
  }

  final String companyId;
  final CompanyPageRepository repository;

  /// Reviews and jobs; none on a page opened with no career source (the Marketplace's own tests).
  final CareerRepository? career;

  /// The selling half's source; none where nothing can read the Marketplace.
  final MarketplaceRepository? marketplace;

  /// The Marketplace behind the page, whose list follows a bookmark made here.
  final MarketplaceController? market;

  /// The page made [market] itself (a career door, `/companies/<id>`, a notification): nothing has read the member's
  /// bookmarks into it, so the page reads them before the seller's bookmark is drawn.
  final bool ownMarket;

  CompanyInsightsController? insights;
  SupplierController? seller;

  CompanyProfile? _profile;
  Supplier? _seededFrom;
  bool _profileLoading = false;
  String? _profileError;
  CompanyTab _tab;
  CompanyViewer _viewer;
  VendorExtras _extras = VendorExtras.none;
  List<Supplier> _similar = const [];
  bool _disposed = false;
  bool _joining = false;
  bool _savingImage = false;
  bool _savingBanner = false;

  /// The people listed at the company, 24 a page, and the words they are searched by.
  final people = InsightList<CompanyPerson>();
  String _peopleSearch = '';
  int _peopleAsk = 0;

  CompanyProfile? get profile => _profile;
  bool get profileLoading => _profileLoading;
  String? get profileError => _profileError;
  CompanyTab get tab => _tab;
  CompanyViewer get viewer => _viewer;
  VendorExtras get extras => _extras;
  List<Supplier> get similar => _similar;
  bool get joining => _joining;
  bool get savingImage => _savingImage;

  /// The banner (true) or the logo (false) is being saved: its pencil shows the spinner.
  bool savingImageOf({required bool banner}) => _savingImage && _savingBanner == banner;
  String get peopleSearch => _peopleSearch;

  /// It sells on ICR: the seller hero, Services and Products.
  bool get sells => seller != null || (_profile?.sells ?? false);

  /// The company's name, as far as it is known.
  String get name => _profile?.name ?? seller?.supplier.name ?? '';

  /// The tabs this company shows, in the website's order.
  List<CompanyTab> get tabs => [
    for (final t in CompanyTab.values)
      if (t.shownWhen(sells: sells)) t,
  ];

  /// A tab's words with its count.
  String labelOf(CompanyTab t) {
    final s = seller;
    final p = _profile;
    final read = p != null && !p.seeded ? p : null;
    final workplace = read?.ratingSummary.count ?? insights?.summary?.count;
    return companyTabLabel(
      t,
      services: s?.services.value?.length,
      products: s?.products.value?.length,
      jobs: read?.jobsCount,
      people: read?.peopleCount,
      reviews: workplace == null && s == null ? null : (workplace ?? 0) + (s?.supplier.ratingCount ?? 0),
    );
  }

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  void _relay() {
    // A page drawn from a Marketplace card stands on the card until the full listing is read; then on the listing,
    // unless the careers profile has arrived.
    final s = seller;
    final p = _profile;
    if (s != null && s.hasDetail && p != null && p.seeded && !identical(_seededFrom, s.supplier)) {
      _seededFrom = s.supplier;
      _profile = CompanyProfile.ofSupplier(s.supplier);
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    insights?.removeListener(_relay);
    insights?.dispose();
    seller?.removeListener(_relay);
    seller?.dispose();
    super.dispose();
  }

  static InsightsTab _insightsTab(CompanyTab tab) => switch (tab) {
    CompanyTab.jobs => InsightsTab.jobs,
    CompanyTab.reviews => InsightsTab.reviews,
    _ => InsightsTab.overview,
  };

  void _sell(Supplier supplier) {
    final source = marketplace;
    if (source == null || seller != null) return;
    final m = market;
    seller = SupplierController(
      repository: source,
      seed: supplier,
      saved: m?.isSaved(supplier.id) ?? false,
      onSaved: m?.markSaved,
      onLoaded: m?.updateSupplier,
    )..addListener(_relay);
  }

  // ---- Loading -----------------------------------------------------------------------------

  /// Reads the careers profile and the viewer's companies together (and the member's bookmarks, when the page made
  /// its own Marketplace), then the selling half when it sells, and the reviews and the open tab.
  Future<void> start() async {
    final s = seller;
    await Future.wait([
      _loadProfile(),
      _loadViewer(),
      ?insights?.start(),
      if (ownMarket) _loadSavedIds(),
      if (s != null) _loadSelling(),
      if (_tab == CompanyTab.people) _loadPeople(),
    ]);
    // Closed while the first reads ran: nothing more is read, and no seller is made that nobody would dispose.
    if (_disposed) return;
    // The careers profile names a listing the page was not handed.
    final listing = _profile?.supplierListingId;
    if (seller == null && listing != null && marketplace != null) {
      _sell(_seedOf(listing));
      notifyListeners();
      await _loadSelling();
    }
  }

  Supplier _seedOf(String listingId) {
    final p = _profile;
    return Supplier(
      id: listingId,
      companyId: companyId,
      name: p?.name ?? '',
      logoUrl: p?.logoUrl,
      city: p?.city,
      state: p?.state,
      website: p?.website,
      size: p?.size,
      foundedYear: p?.foundedYear,
      level: p?.level ?? SupplierLevel.registered,
    );
  }

  Future<void> _loadProfile() async {
    _profileLoading = true;
    _profileError = null;
    notifyListeners();
    try {
      final read = await repository.careers(companyId);
      _profile = read;
      insights?.adopt(name: read.name);
    } catch (e) {
      // With a seed the page stands on what it was handed.
      if (_profile == null || repository.reads) _profileError = ApiError.from(e).message;
    } finally {
      _profileLoading = false;
      notifyListeners();
    }
  }

  Future<void> _loadViewer() async {
    final mine = await repository.myCompanies();
    var memberOf = _viewer.memberOf;
    var acting = _viewer.actingCompanyId;
    final s = seller;
    if (s != null) {
      // The Marketplace's own reading of the person's companies, when the session named none.
      memberOf = {...memberOf, ...s.memberOf};
      acting ??= s.actingCompanyId;
    }
    _viewer = _viewer.copyWith(myCompanies: mine, memberOf: memberOf, actingCompanyId: acting);
    notifyListeners();
  }

  /// Which suppliers the member has bookmarked; a seller drawn before they arrived takes their word.
  Future<void> _loadSavedIds() async {
    final m = market;
    if (m == null) return;
    await m.loadSavedIds();
    final s = seller;
    if (!_disposed && s != null) s.adoptSaved(m.isSaved(s.supplier.id));
  }

  /// The category names the seller's "what it does" line reads (`GET /categories`, once per Marketplace): a page
  /// opened outside the Mart has none yet, and a key would show as itself.
  Future<void> _loadNames() async {
    final m = market;
    if (m == null || m.tree != null) return;
    await m.loadCategories();
    notifyListeners();
  }

  Future<void> _loadSelling() async {
    final s = seller;
    if (s == null) return;
    await Future.wait([s.load(), _loadExtras(s.supplier.id), _loadNames()]);
    if (_disposed) return;
    // The standing the listing read gives what the session did not.
    _viewer = _viewer.copyWith(
      memberOf: {..._viewer.memberOf, ...s.memberOf},
      actingCompanyId: _viewer.actingCompanyId ?? s.actingCompanyId,
    );
    notifyListeners();
    await _loadSimilar();
  }

  Future<void> _loadExtras(String vendorId) async {
    _extras = await repository.vendorExtras(vendorId);
    notifyListeners();
  }

  /// "Suggested Similar Suppliers": the first category's suppliers, never this one or its company, three at most.
  Future<void> _loadSimilar() async {
    final s = seller;
    final source = marketplace;
    if (s == null || source == null || s.supplier.categories.isEmpty) return;
    try {
      final page = await source.suppliers(
        MarketplaceFilters(categories: {s.supplier.categories.first}, minLevel: null),
      );
      _similar = [
        for (final other in page.suppliers)
          if (other.id != s.supplier.id && (other.companyId.isEmpty || other.companyId != companyId)) other,
      ].take(3).toList();
    } catch (_) {
      _similar = const [];
    }
    notifyListeners();
  }

  /// Pull to refresh.
  Future<void> refresh() async {
    await Future.wait([
      _loadProfile(),
      _loadViewer(),
      ?insights?.refresh(),
      if (seller != null) seller!.load(),
      if (_tab == CompanyTab.people) _loadPeople(),
    ]);
  }

  /// Moves to a tab, reading what it shows the first time.
  Future<void> select(CompanyTab tab) async {
    if (tab == _tab) return;
    _tab = tab;
    notifyListeners();
    final i = insights;
    switch (tab) {
      case CompanyTab.jobs:
      case CompanyTab.reviews:
        if (i != null) await i.select(_insightsTab(tab));
      case CompanyTab.people:
        if (!people.loaded && !people.loading) await _loadPeople();
      default:
        break;
    }
  }

  // ---- People --------------------------------------------------------------------------------

  Future<void> _loadPeople({bool more = false}) async {
    if (more && (people.loadingMore || !people.hasMore)) return;
    final ask = ++_peopleAsk;
    final words = _peopleSearch;
    if (more) {
      people.loadingMore = true;
    } else {
      people.loading = true;
      people.error = null;
    }
    notifyListeners();
    try {
      final next = more ? people.page + 1 : 1;
      final page = await repository.people(companyId, page: next, search: words.isEmpty ? null : words);
      if (ask != _peopleAsk) return;
      final seen = {
        if (more)
          for (final p in people.items) p.id,
      };
      people.items = [
        if (more) ...people.items,
        for (final p in page.people)
          if (!seen.contains(p.id)) p,
      ];
      people
        ..page = next
        ..hasMore = page.hasMore
        ..total = page.total
        ..loaded = true;
    } catch (e) {
      if (ask != _peopleAsk) return;
      if (!more) people.error = ApiError.from(e).message;
    } finally {
      if (ask == _peopleAsk) {
        people
          ..loading = false
          ..loadingMore = false;
        notifyListeners();
      }
    }
  }

  /// "View More" under the people.
  Future<void> morePeople() => _loadPeople(more: true);

  Future<void> retryPeople() => _loadPeople();

  /// The people search (the screen waits 300 ms after the last key).
  Future<void> searchPeople(String words) async {
    final next = words.trim();
    if (next == _peopleSearch) return;
    _peopleSearch = next;
    await _loadPeople();
  }

  // ---- What the viewer does ----------------------------------------------------------------

  /// Asks to join the company's team; null when sent, else the sentence to show.
  Future<String?> requestToJoin({String? note}) async {
    if (_joining) return null;
    _joining = true;
    notifyListeners();
    try {
      await repository.requestToJoin(companyId, note: note);
      _viewer = _viewer.copyWith(requested: true);
      return null;
    } catch (e) {
      final error = ApiError.from(e);
      return error.message.isEmpty ? 'Could not send your request.' : error.message;
    } finally {
      _joining = false;
      notifyListeners();
    }
  }

  /// A new logo or banner ([file]) or none (null), then the profile read again. Null when saved, else the sentence.
  Future<String?> setImage({required bool banner, PickedPhoto? file}) async {
    if (_savingImage) return null;
    _savingImage = true;
    _savingBanner = banner;
    notifyListeners();
    try {
      String? url;
      if (file != null) url = await repository.upload(file, purpose: banner ? 'company-banner' : 'company-logo');
      if (banner) {
        await repository.setBanner(url);
      } else {
        await repository.setLogo(url);
      }
    } catch (e) {
      final error = ApiError.from(e);
      return error.message.isEmpty ? 'Could not save the image. Try again.' : error.message;
    } finally {
      _savingImage = false;
      notifyListeners();
    }
    unawaited(_loadProfile());
    return null;
  }
}
