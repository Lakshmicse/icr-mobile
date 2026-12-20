import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../core/api/api_error.dart';
import 'library_models.dart';
import 'library_repository.dart';

/// The Digital Library list's state: the documents the query narrows to, a page at a time, the filter
/// chips' facets (categories and formats in use), the tiles' numbers, and the member's own uploads.
/// The query's parts are the API's parameters, so every change reads the first page again (a stale
/// answer is dropped by a generation count).
///
/// The chips describe what the list can show: the whole library's for All Resources, and the member's own
/// documents for My Contributions ([chipCategories], [chipFileTypes]; owner, 15 Dec 2026: "I don't have the
/// Uploads but the numbers are showing"), so a member who has shared nothing sees no one else's numbers.
class LibraryController extends ChangeNotifier {
  LibraryController(this.repository, {LibraryQuery initial = const LibraryQuery()})
    : _query = initial,
      _carriedCategory = initial.category != null,
      _carriedFileType = initial.fileType != null;

  final LibraryRepository repository;

  LibraryQuery _query;

  /// The selected category and format came from elsewhere, not from a chip tapped in the row on screen: carried
  /// over from the other view by [setMine], or in the query the list opened with. Each leads its row until a chip
  /// of that row is tapped or the filters are cleared.
  bool _carriedCategory;
  bool _carriedFileType;
  List<LibraryDocument> _documents = const [];
  int _total = 0;
  bool _hasNext = false;
  bool _started = false;
  bool _loading = false;
  bool _loadingMore = false;
  bool _disposed = false;
  String? _error;
  String? _moreError;
  int _generation = 0;
  int _unread = 0;

  List<String> _categories = const [];
  List<FileTypeFacet> _fileTypes = const [];
  int? _libraryTotal;
  LibraryViewer? _viewer;

  /// The member's own documents as chips, whether a read has answered, and the two numbers that keep an old
  /// answer from replacing a newer one: the reads asked so far, and the read (or the change made here) that
  /// [_own] reflects.
  LibraryFacets _own = LibraryFacets.empty;
  bool _ownRead = false;
  int _ownAsked = 0;
  int _ownHeld = 0;

  LibraryQuery get query => _query;
  bool get started => _started;
  bool get loading => _loading;
  bool get loadingMore => _loadingMore;
  String? get error => _error;

  /// A "Show more" that failed (the documents already read stay).
  String? get moreError => _moreError;
  int get unread => _unread;

  /// The documents read so far for the query.
  List<LibraryDocument> get documents => _documents;

  /// How many documents match the query (the API's `meta.total`).
  int get total => _total;
  bool get hasNext => _hasNext;

  /// The whole library's categories in use, most used first (`GET /documents/categories`): All Resources'
  /// chips, and the names the upload form offers after the platform's own.
  List<String> get categories => _categories;

  /// The whole library's formats, each with how many documents hold it (`GET /documents/file-types`).
  List<FileTypeFacet> get fileTypes => _fileTypes;

  /// The whole library's size, read while no filter is on (null until it has been).
  int? get libraryTotal => _libraryTotal;

  /// The member's own documents as chips ([LibraryRepository.myFacets]): empty until a read answers, and
  /// signed out.
  LibraryFacets get myFacets => _own;

  /// How many documents the member shared, in any status (from the read that gives My Contributions its chips).
  int get myUploads => _own.total;

  /// The member has shared nothing at all, as the last read of their own documents said (false until one
  /// answers).
  bool get sharedNothing => _ownRead && _own.total == 0;
  LibraryViewer? get viewer => _viewer;

  // --- the chips ---------------------------------------------------------------

  /// The category chips after "All Categories". All Resources: the whole library's, as always. My Contributions:
  /// the member's own. A selected category the row lacks leads it, so it stays in sight and can be turned off: in
  /// My Contributions one the member has none of; in All Resources one picked in My Contributions that the
  /// library's chips lack (a document of theirs that is not published, or a failed read of the library's chips),
  /// since switching keeps what is selected, as on the website. One carried over from the other view leads it too
  /// when the row has it further along (18 Dec 2026: out of sight at 360 dp), moved from its place; a chip tapped
  /// in the row on screen stays where it is.
  List<String> get chipCategories {
    final row = _query.mine ? _own.categories : _categories;
    final selected = _query.category;
    if (selected == null) return row;
    final at = row.indexOf(selected);
    if (at < 0) return [selected, ...row];
    if (at == 0 || !_carriedCategory) return row;
    return [selected, ...row.take(at), ...row.skip(at + 1)];
  }

  /// What "All Categories (n)" counts: the categories the chips stand for (the member's own in My Contributions).
  int get categoryCount => _query.mine ? _own.categories.length : _categories.length;

  /// The format chips after "All Formats". All Resources: the whole library's, as always. My Contributions: the
  /// member's own, each with how many of their documents hold it. A selected format the row lacks leads it,
  /// counted 0, and one carried over that the row has further along leads it with the row's own count, as
  /// [chipCategories] places a selected category.
  List<FileTypeFacet> get chipFileTypes {
    final row = _query.mine ? _own.fileTypes : _fileTypes;
    final selected = _query.fileType;
    if (selected == null) return row;
    final at = row.indexWhere((f) => f.type == selected);
    if (at < 0) return [FileTypeFacet(type: selected, label: selected.label, count: 0), ...row];
    if (at == 0 || !_carriedFileType) return row;
    return [row[at], ...row.take(at), ...row.skip(at + 1)];
  }

  /// Whether the category chips are drawn: always for All Resources; for My Contributions while the member has
  /// documents of their own or a category is selected (an empty shelf shows no chips, so no numbers).
  bool get showCategoryChips => !_query.mine || _own.total > 0 || _query.category != null;

  /// The same for the format chips.
  bool get showFileTypeChips => !_query.mine || _own.total > 0 || _query.fileType != null;

  bool get filtered => _query.filtered;

  /// The kind chip the search currently equals, if any.
  LibraryKind? get activeKind {
    final s = _query.search.trim().toLowerCase();
    for (final k in libraryKinds) {
      if (k.term.toLowerCase() == s) return k;
    }
    return null;
  }

  Future<void> start() async {
    _started = true;
    await Future.wait([_load(notify: false), _loadFacets(), _loadUnread()]);
  }

  /// Pull to refresh: the list, the facets and the bell again.
  Future<void> refresh() => Future.wait([_load(notify: true), _loadFacets(), _loadUnread()]);

  Future<void> _load({required bool notify}) async {
    final generation = ++_generation;
    _loading = true;
    _error = null;
    _moreError = null;
    if (notify) _notify();
    try {
      final page = await repository.documents(_query.copyWith(page: 1));
      if (generation != _generation) return;
      _documents = page.documents;
      _total = page.total;
      _hasNext = page.hasNext;
      _query = _query.copyWith(page: 1);
      if (!_query.filtered) _libraryTotal = page.total;
    } catch (e) {
      if (generation != _generation) return;
      _error = ApiError.from(e).message;
    } finally {
      if (generation == _generation) {
        _loading = false;
        _notify();
      }
    }
  }

  /// Categories, formats, the member's own documents as chips (and so their count) and who they are. The chips
  /// are a nicety: a failure leaves the old ones.
  Future<void> _loadFacets() async {
    await Future.wait([
      () async {
        try {
          _categories = await repository.categories();
        } catch (_) {}
      }(),
      () async {
        try {
          _fileTypes = await repository.fileTypes();
        } catch (_) {}
      }(),
      _loadOwnFacets(notify: false),
      () async {
        try {
          _viewer = await repository.viewer();
        } catch (_) {}
      }(),
    ]);
    _notify();
  }

  /// The member's own documents as chips. An answer is kept only when nothing newer is held: a read asked after
  /// it, or an upload or deletion made here since it was asked. A failed read keeps the last answer, as the
  /// other chips do. Signed out the repository answers an empty shelf.
  Future<void> _loadOwnFacets({bool notify = true}) async {
    final asked = ++_ownAsked;
    try {
      final facets = await repository.myFacets();
      if (asked <= _ownHeld) return;
      _ownHeld = asked;
      _own = facets;
      _ownRead = true;
      if (notify) _notify();
    } catch (_) {}
  }

  /// The member's shelf changed here: an answer to a read asked before now no longer describes it.
  void _ownChanged() => _ownHeld = ++_ownAsked;

  Future<void> _loadUnread() async {
    try {
      _unread = await repository.unreadNotifications();
      _notify();
    } catch (_) {}
  }

  // --- the query ------------------------------------------------------------

  void _change(LibraryQuery next) {
    _query = next;
    _load(notify: true);
  }

  void setSearch(String text) {
    final t = text.trim();
    if (t == _query.search) return;
    _change(_query.copyWith(search: t, page: 1));
  }

  void setCategory(String? category) {
    if (category == _query.category) return;
    _carriedCategory = false;
    _change(
      category == null ? _query.copyWith(clearCategory: true, page: 1) : _query.copyWith(category: category, page: 1),
    );
  }

  void setFileType(LibraryFileType? type) {
    if (type == _query.fileType) return;
    _carriedFileType = false;
    _change(type == null ? _query.copyWith(clearFileType: true, page: 1) : _query.copyWith(fileType: type, page: 1));
  }

  /// All Resources or My Contributions. The search, the category and the format stay, as on the website; a selected
  /// category or format is carried over, so it leads its row in the new view ([chipCategories], [chipFileTypes]).
  void setMine(bool mine) {
    if (mine == _query.mine) return;
    _carriedCategory = _query.category != null;
    _carriedFileType = _query.fileType != null;
    _change(_query.copyWith(mine: mine, page: 1));
  }

  void setSort(LibrarySort sort) {
    if (sort == _query.sort) return;
    _change(_query.copyWith(sort: sort, page: 1));
  }

  /// A kind chip: types its word into the search; the same chip again takes it out.
  void toggleKind(LibraryKind kind) {
    if (activeKind == kind) return setSearch('');
    setSearch(kind.term);
  }

  void clearFilters() {
    _carriedCategory = false;
    _carriedFileType = false;
    _change(LibraryQuery(sort: _query.sort, limit: _query.limit));
  }

  /// "Show more documents": the next page appended.
  Future<void> loadMore() async {
    if (!_hasNext || _loadingMore || _loading) return;
    _loadingMore = true;
    _moreError = null;
    _notify();
    final generation = _generation;
    try {
      final page = await repository.documents(_query.copyWith(page: _query.page + 1));
      if (generation != _generation) return;
      final seen = {for (final d in _documents) d.id};
      _documents = [
        ..._documents,
        for (final d in page.documents)
          if (!seen.contains(d.id)) d,
      ];
      _total = page.total;
      _hasNext = page.hasNext;
      _query = _query.copyWith(page: page.page);
    } catch (e) {
      if (generation != _generation) return;
      _moreError = ApiError.from(e).message;
    } finally {
      _loadingMore = false;
      _notify();
    }
  }

  // --- changes made on a document's page ---------------------------------------

  /// A document's page changed it (a view, a download, a file added or dropped): the list follows. A file that
  /// brought in or took away a format can change the member's own format chips, so those are read again.
  void documentChanged(LibraryDocument changed) {
    final before = _documents.where((d) => d.id == changed.id).firstOrNull;
    _documents = [for (final d in _documents) d.id == changed.id ? changed : d];
    _notify();
    if (before != null && !setEquals(_formatsOf(before), _formatsOf(changed))) {
      _ownChanged();
      unawaited(_loadOwnFacets());
    }
  }

  static Set<LibraryFileType> _formatsOf(LibraryDocument d) => {for (final f in d.files) f.fileType};

  /// A document was deleted on its page. The list and the counts follow at once (the member's own count when it
  /// was theirs), and the member's own chips are read again: a deletion can empty a category or a format.
  void documentRemoved(String id) {
    final gone = _documents.where((d) => d.id == id).firstOrNull;
    _documents = [
      for (final d in _documents)
        if (d.id != id) d,
    ];
    if (gone != null) _total = (_total - 1).clamp(0, 1 << 30);
    if (_libraryTotal != null) _libraryTotal = (_libraryTotal! - 1).clamp(0, 1 << 30);
    final viewer = _viewer;
    if (gone != null && viewer != null && gone.uploaderId == viewer.id) {
      _own = _own.withTotal((_own.total - 1).clamp(0, 1 << 30));
    }
    _ownChanged();
    _notify();
    unawaited(_loadOwnFacets());
  }

  /// A document was shared: the list and the facets are read again (it may open a new category or format), the
  /// member's own chips with them.
  Future<void> documentAdded() {
    _ownChanged();
    return Future.wait([_load(notify: true), _loadFacets()]);
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
