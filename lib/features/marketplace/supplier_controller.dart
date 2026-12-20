import 'dart:async' show unawaited;

import 'package:flutter/foundation.dart';

import '../../core/api/api_error.dart';
import 'catalog_models.dart';
import 'marketplace_models.dart';
import 'marketplace_repository.dart';

/// The tabs the supplier openers name (`showSupplierSheet…(tab:)`). The company page maps them onto its own
/// (`CompanyTab.fromSupplier`): Products & Services opens Services, Compliances & Proofs opens Reviews.
enum SupplierTab {
  overview('Overview'),
  catalog('Products & Services'),
  proofs('Compliances & Proofs');

  const SupplierTab(this.label);

  final String label;
}

/// One part of a profile that loads on its own: what it holds, whether it is on
/// its way, and why it could not be read.
class Loadable<T> {
  Loadable({this.value, this.loading = false, this.error});

  T? value;
  bool loading;
  String? error;

  bool get loaded => value != null;
}

/// The selling half of a company page. The card the member tapped seeds it (name, rating, headline);
/// `GET /vendors/:id` fills in the offices and the ratings, and the company's services and products are read beside
/// it, because the page's tab counts and its "what it does" line need them at once.
class SupplierController extends ChangeNotifier {
  SupplierController({
    required this.repository,
    required Supplier seed,
    bool saved = false,
    this.onSaved,
    this.onLoaded,
    SupplierTab tab = SupplierTab.overview,
  }) : _supplier = seed,
       _saved = saved,
       _tab = tab;

  final MarketplaceRepository repository;

  /// The list behind the sheet follows what the member does here.
  final void Function(String id, bool saved)? onSaved;

  /// The full listing was read: the card keeps the rating it shows.
  final ValueChanged<Supplier>? onLoaded;

  Supplier _supplier;
  bool _saved;

  /// The member has pressed the bookmark here: a late reading of their bookmarks no longer moves it.
  bool _savePressed = false;
  SupplierTab _tab;
  bool _disposed = false;

  /// The company the person acts for, and every company they belong to; read once, apart from the listing.
  String? _actingCompanyId;
  Set<String> _memberOf = const {};

  /// The listing's own read: offices, registration, ratings.
  final detail = Loadable<Supplier>();
  final services = Loadable<List<CatalogService>>();
  final products = Loadable<List<CatalogProduct>>();

  Supplier get supplier => _supplier;
  bool get saved => _saved;
  SupplierTab get tab => _tab;

  /// Whether the full listing has been read (the offices, the ratings).
  bool get hasDetail => _supplier.detailed;

  /// The listing is the one of the company the person is acting for: they sell here, and nobody asks themselves
  /// for a quote (the website swaps the quote form for a note and the listing's actions for "Edit listing").
  bool get ownListing {
    final acting = _actingCompanyId;
    return acting != null && _supplier.companyId.isNotEmpty && acting == _supplier.companyId;
  }

  /// The person works at the listing's company, whichever company they act for now: the API refuses their
  /// message to it and their rating of it, and the website offers the company's inbox in place of Message.
  bool get onTeam => ownListing || (_supplier.companyId.isNotEmpty && _memberOf.contains(_supplier.companyId));

  /// The company the person acts for, as the Marketplace knows it (null until read, or signed out).
  String? get actingCompanyId => _actingCompanyId;

  /// Every company the person belongs to, as the Marketplace knows it.
  Set<String> get memberOf => _memberOf;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  // ---- Loading -----------------------------------------------------------------------------

  /// Reads the listing, its services and its products. A seed that knows only the listing's id has no company to
  /// read the catalogue with yet, so the listing is read first.
  Future<void> load() async {
    unawaited(_loadStanding());
    if (_supplier.companyId.isEmpty) {
      await _loadDetail();
      await _loadCatalogue();
      return;
    }
    await Future.wait([_loadDetail(), _loadCatalogue()]);
  }

  /// Which companies are the person's. A source that cannot tell (signed out, offline) leaves every action on
  /// offer, and the API refuses the one it should.
  Future<void> _loadStanding() async {
    try {
      final results = await Future.wait([repository.myCompanyId(), repository.myCompanyIds()]);
      _actingCompanyId = results[0] as String?;
      _memberOf = results[1] as Set<String>;
    } catch (_) {
      return;
    }
    _notify();
  }

  Future<void> retry() => load();

  Future<void> _loadDetail() async {
    if (detail.loading) return;
    detail
      ..loading = true
      ..error = null;
    _notify();
    try {
      final full = await repository.supplier(_supplier.id);
      // The card's brand colour and logo asset stay with the supplier the member tapped.
      _supplier = Supplier.merged(full, card: _supplier);
      detail.value = _supplier;
      onLoaded?.call(_supplier);
    } catch (e) {
      detail.error = ApiError.from(e).message;
    } finally {
      detail.loading = false;
      _notify();
    }
  }

  /// Moves to a tab. Everything a tab shows is read on load.
  Future<void> select(SupplierTab tab) async {
    if (tab == _tab) return;
    _tab = tab;
    _notify();
    await _loadCatalogue();
  }

  Future<void> _loadCatalogue() {
    if (_supplier.companyId.isEmpty) return Future.value();
    return Future.wait([
      _part(services, () => repository.servicesOf(_supplier.companyId)),
      _part(products, () => repository.productsOf(_supplier.companyId)),
    ]);
  }

  Future<void> _part<T>(Loadable<T> part, Future<T> Function() read) async {
    if (part.loading || part.loaded) return;
    part
      ..loading = true
      ..error = null;
    _notify();
    try {
      part.value = await read();
    } catch (e) {
      part.error = ApiError.from(e).message;
    } finally {
      part.loading = false;
      _notify();
    }
  }

  /// Reads one part again (the "Try again" under an error): the listing, or the catalogue.
  Future<void> reload(SupplierTab tab) async {
    switch (tab) {
      case SupplierTab.overview:
      case SupplierTab.proofs:
        return _loadDetail();
      case SupplierTab.catalog:
        services.error = products.error = null;
        return _loadCatalogue();
    }
  }

  // ---- What the member does -----------------------------------------------------------------

  /// The member's bookmarks, read after the page opened (`GET /vendors/saved/ids`): the bookmark takes their word,
  /// unless the member has pressed it since.
  void adoptSaved(bool saved) {
    if (_savePressed || saved == _saved) return;
    _saved = saved;
    _notify();
  }

  /// Bookmarks the supplier, or takes the bookmark back; a sentence when the API refuses.
  Future<String?> toggleSave() async {
    _savePressed = true;
    final next = !_saved;
    _saved = next;
    onSaved?.call(_supplier.id, next);
    _notify();
    try {
      await repository.setSaved(_supplier.id, next);
      return null;
    } catch (e) {
      _saved = !next;
      onSaved?.call(_supplier.id, !next);
      _notify();
      return ApiError.from(e).message;
    }
  }

  /// The member's rating of the supplier, then the listing read again for the new
  /// average; a sentence when the API refuses (the supplier's own team may not rate it).
  Future<String?> rate({required int score, String? comment}) async {
    try {
      await repository.rate(_supplier.id, score: score, comment: comment);
    } catch (e) {
      return ApiError.from(e).message;
    }
    unawaited(_loadDetail());
    return null;
  }

  /// Opens a conversation with the supplier's team; its id, or a sentence on a refusal.
  Future<({String? conversationId, String? error})> startConversation({String? message}) async {
    try {
      final id = await repository.startConversation(_supplier.id, message: message);
      return (conversationId: id, error: null);
    } catch (e) {
      return (conversationId: null, error: ApiError.from(e).message);
    }
  }
}
