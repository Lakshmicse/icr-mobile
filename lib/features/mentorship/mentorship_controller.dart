import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../core/api/api_error.dart';
import 'mentor_saves.dart';
import 'mentorship_models.dart';
import 'mentorship_repository.dart';

/// The Mentorship tab's state: the landing's shelves and bands, the selected
/// category, and the member's saved mentors (applied at once, rolled back if
/// the API refuses; a save made on another screen is followed, [MentorSaves]).
class MentorshipController extends ChangeNotifier {
  MentorshipController(this.repository) {
    _stopHearing = MentorSaves.instance.listen(_heard);
  }

  final MentorshipRepository repository;
  late final VoidCallback _stopHearing;
  bool _disposed = false;

  MentorshipOverview? _overview;
  String? _category;
  bool _loading = false;
  String? _error;
  int _unread = 0;
  int _generation = 0;
  bool _started = false;

  bool get started => _started;
  MentorshipOverview? get overview => _overview;
  bool get loading => _loading;
  String? get error => _error;
  int get unread => _unread;

  /// The category chip that is on, if any.
  String? get selectedCategory => _category ?? _overview?.selectedCategory;

  Future<void> start() async {
    _started = true;
    await Future.wait([_load(notify: false), _loadUnread()]);
  }

  Future<void> refresh() => _load(notify: true);

  /// [notify] is false for the first load: `start()` runs from `initState`,
  /// before the first build reads `loading`, and a notification there lands in
  /// the middle of a build (a provider made with its screen asserts on it).
  Future<void> _load({required bool notify}) async {
    final generation = ++_generation;
    _loading = true;
    _error = null;
    if (notify) notifyListeners();
    try {
      final overview = await repository.overview(category: _category);
      if (generation != _generation) return;
      _overview = overview;
    } catch (e) {
      if (generation != _generation) return;
      _error = ApiError.from(e).message;
    } finally {
      if (generation == _generation) {
        _loading = false;
        notifyListeners();
      }
    }
  }

  /// Scopes the mentor shelves to a domain; the same chip again clears it.
  Future<void> selectCategory(String? label) async {
    _category = label == selectedCategory ? null : label;
    await refresh();
  }

  /// The hearts' taps on their way to the API, in order ([MentorSaveQueue]).
  final _saves = MentorSaveQueue();

  /// Saves the mentor (or takes the save back), and tells the other screens once the last of quick taps is answered
  /// ([MentorSaveQueue]); a sentence when it fails.
  Future<String?> toggleSave(Mentor mentor) => _saves.toggle(
    mentor.id,
    shown: mentor.saved,
    draw: (saved) {
      if (!_disposed) _apply(mentor.id, saved);
    },
    send: (saved) => repository.setSaved(mentor, saved),
  );

  /// A save made on another screen (a mentor's page, Find Mentors, My Mentoring): the shelves' hearts follow.
  void _heard(String id, bool saved) {
    final shown = find(id);
    if (_disposed || shown == null || shown.saved == saved) return;
    _apply(id, saved);
  }

  @override
  void dispose() {
    _disposed = true;
    _stopHearing();
    super.dispose();
  }

  Mentor? find(String id) {
    for (final shelf in _overview?.shelves ?? const <MentorShelf>[]) {
      for (final m in shelf.mentors) {
        if (m.id == id) return m;
      }
    }
    return null;
  }

  void _apply(String id, bool saved) {
    final overview = _overview;
    if (overview == null) return;
    _overview = overview.copyWith(
      shelves: [
        for (final s in overview.shelves)
          s.copyWith(mentors: [for (final m in s.mentors) m.id == id ? m.copyWith(saved: saved) : m]),
      ],
    );
    notifyListeners();
  }

  Future<void> _loadUnread() async {
    try {
      _unread = await repository.unreadNotifications();
      notifyListeners();
    } catch (_) {}
  }
}

/// The Find Mentors screen's state: the filters, the pages read so far and the
/// directory's total; the directory's facets; the mentors matched to the
/// member's goals; and what the search box suggests while the member types
/// (the website's `DirectorySearchBar`).
class FindMentorsController extends ChangeNotifier {
  /// [initial] is what a link carries (`MentorFilters.fromQuery`); [category], [search], [company], [minExperience]
  /// and [city], when given, are laid over it. [companyOnAccount] is accepted and ignored: every company is the
  /// directory's `companies` filter since the API matches career history too.
  FindMentorsController(
    this.repository, {
    MentorFilters? initial,
    String? category,
    String search = '',
    String? company,
    bool companyOnAccount = false,
    int? minExperience,
    String? city,
    this.suggestDelay = const Duration(milliseconds: 250),
  }) : _filters = _opening(initial, category, search, company, minExperience, city),
       _draft = search.isNotEmpty ? search : initial?.search ?? '' {
    _stopHearing = MentorSaves.instance.listen(_heard);
  }

  /// Stops following saves made on other screens ([MentorSaves]).
  late final VoidCallback _stopHearing;

  static MentorFilters _opening(
    MentorFilters? initial,
    String? category,
    String search,
    String? company,
    int? minExperience,
    String? city,
  ) {
    final base = initial ?? const MentorFilters();
    final name = company?.trim();
    return base.copyWith(
      category: category,
      search: search.isNotEmpty ? search : null,
      companies: name == null || name.isEmpty || base.companies.contains(name) ? null : [...base.companies, name],
      minExperience: minExperience,
      city: _clean(city),
      clearCity: base.city != null && _clean(base.city) == null,
    );
  }

  final MentorshipRepository repository;

  /// How long typing pauses before the server is asked for mentors (the website's `SUGGEST_SETTLE_MS`).
  final Duration suggestDelay;

  /// Domains and companies suggested per kind (the website's `SUGGEST_PER_FACET`); mentors are the repository's
  /// four.
  static const suggestedPerFacet = 3;
  static const suggestedMentors = 4;

  /// How many empty pages one read passes over before it stops to draw. The API applies a budget after it reads a
  /// page (`maxPlanPaisa`), while `hasNext` still counts every mentor, so a page can come back empty with matches on
  /// the pages after it; the list asks on from there (the website's list carries on by `hasNext` too).
  static const emptyPagesPassed = 10;

  MentorFilters _filters;
  MentorFacets _facets = const MentorFacets();
  List<Mentor> _mentors = const [];
  int _total = 0;
  bool _hasMore = false;
  int _page = 1;
  bool _loading = false;
  bool _loadingMore = false;
  String? _error;
  int _unread = 0;
  int _generation = 0;
  MatchedMentors _matched = const MatchedMentors();

  /// The words in the search box, searched or not.
  String _draft;

  /// The mentors last suggested: kept while new words are typed, until the answer for them arrives.
  List<Mentor> _suggested = const [];
  int _suggestGeneration = 0;
  Timer? _suggestTimer;
  bool _disposed = false;

  MentorFilters get filters => _filters;

  /// The directory's domains, cities and employers, with their counts.
  MentorFacets get facets => _facets;

  /// The category chips: every domain a listed mentor has.
  List<MentorCategory> get categories => _facets.competencies;
  List<Mentor> get mentors => _mentors;
  int get total => _total;
  bool get hasMore => _hasMore;
  bool get loading => _loading;
  bool get loadingMore => _loadingMore;
  String? get error => _error;
  int get unread => _unread;

  /// Whether anything narrows the list: the words or any filter (the website's `hasAnyFilter`). The sort is no
  /// filter.
  bool get narrowed => _filters.count > 0 || _filters.search.isNotEmpty;

  /// "Matched to My Goals": up to four mentors, shown while nothing narrows the list.
  List<Mentor> get matched => _matched.mentors;

  /// Whether the member's plan lacks the matching (the "Career Pro ranks…" line).
  bool get matchedLocked => _matched.locked;

  /// The words in the search box as they stand (the searched words are `filters.search`).
  String get draft => _draft;

  /// What the box suggests for [draft]: from the second letter the three domains and three companies of the facets
  /// that hold the words (those starting with them first), at once, and the mentors the server last found.
  MentorSuggestions get suggestions {
    if (_draft.trim().length < 2) return const MentorSuggestions();
    return MentorSuggestions(
      domains: rankFacets(_facets.competencies, _draft, take: suggestedPerFacet),
      companies: rankFacets(_facets.companies, _draft, take: suggestedPerFacet),
      mentors: _suggested,
    );
  }

  Future<void> start() async {
    await Future.wait([_load(notify: false), _loadUnread(), _loadFacets(), _loadMatched()]);
  }

  /// "Matched to My Goals". An aid: a read that fails leaves it out (and not locked).
  Future<void> _loadMatched() async {
    try {
      _matched = await repository.matched();
    } catch (_) {
      _matched = const MatchedMentors();
    }
    _notify();
  }

  Future<void> _loadFacets() async {
    try {
      _facets = await repository.facets();
      _notify();
    } catch (_) {
      // The chips, the suggestions and the City sheet's counts are an aid; the list still works without them.
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _suggestTimer?.cancel();
    _stopHearing();
    super.dispose();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  static String? _clean(String? city) {
    final c = city?.trim();
    return c == null || c.isEmpty ? null : c;
  }

  // --- suggestions ----------------------------------------------------------------------------------------------

  /// The box's words changed: the domains and companies follow at once; the mentors are asked once typing has
  /// paused for [suggestDelay], from the second letter. An answer for words typed before is dropped.
  void typed(String words) {
    _draft = words;
    final generation = ++_suggestGeneration;
    _suggestTimer?.cancel();
    final q = words.trim();
    if (q.length < 2) {
      _suggested = const [];
    } else {
      _suggestTimer = Timer(suggestDelay, () => _suggest(q, generation));
    }
    _notify();
  }

  Future<void> _suggest(String words, int generation) async {
    try {
      final found = await repository.suggestMentors(words);
      if (_disposed || generation != _suggestGeneration) return;
      _suggested = found.take(suggestedMentors).toList();
      _notify();
    } catch (_) {
      // The mentors are a suggestion; the domains, the companies and the Search key still work.
    }
  }

  /// The box goes back to the searched words, and nothing waits to be suggested.
  void _settleDraft() {
    _draft = _filters.search;
    _suggestGeneration++;
    _suggestTimer?.cancel();
    _suggested = const [];
  }

  /// A Domain suggestion: the domain becomes the category (its chip lights, and a chip joins Filtered By).
  Future<void> pickDomain(String label) async {
    _settleDraft();
    if (label == _filters.category) return _notify();
    await _set(_filters.copyWith(category: label));
  }

  /// A Company suggestion: added to the directory's `companies` filter ("Company: Enervale Building Services"),
  /// beside any already chosen (the website's).
  Future<void> pickCompany(String name) async {
    _settleDraft();
    if (_filters.companies.contains(name)) return _notify();
    await _set(_filters.copyWith(companies: [..._filters.companies, name]));
  }

  /// The City sheet's choice; null (or blank) lifts the city.
  Future<void> setCity(String? city) async {
    final next = _clean(city);
    if (next == _filters.city) return;
    await _set(next == null ? _filters.copyWith(clearCity: true) : _filters.copyWith(city: next));
  }

  /// Filtered By's "Clear All" and the empty list's "Clear Filters": every filter and the words go; the sort the
  /// member chose stays (the website's `clear`).
  Future<void> clearAll() async {
    _filters = MentorFilters(sort: _filters.sort);
    _settleDraft();
    await _load(notify: true);
  }

  /// Pull to refresh and Try Again: the list and "Matched to My Goals" are read again.
  Future<void> refresh() async {
    await Future.wait([_load(notify: true), _loadMatched()]);
  }

  /// [notify] is false for the first load: `start()` runs from `initState`,
  /// before the first build reads `loading`, and a notification there lands in
  /// the middle of a build (a provider made with its screen asserts on it).
  Future<void> _load({required bool notify}) async {
    final generation = ++_generation;
    _loading = true;
    _error = null;
    if (notify) _notify();
    try {
      final read = await _read(1, generation);
      if (read == null) return;
      _mentors = read.$2.mentors;
      _total = read.$2.total;
      _hasMore = read.$2.hasMore;
      _page = read.$1;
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

  /// Page [from] of the current filters, or the first page after it that holds anyone, passing over at most
  /// [emptyPagesPassed] empty ones; with the number of the page read. Null when another search began meanwhile.
  Future<(int, MentorPage)?> _read(int from, int generation) async {
    var at = from;
    var page = await repository.search(_filters, page: at);
    while (page.mentors.isEmpty && page.hasMore && at - from < emptyPagesPassed) {
      if (generation != _generation) return null;
      page = await repository.search(_filters, page: ++at);
    }
    return generation == _generation ? (at, page) : null;
  }

  /// "Load more mentors": the next page that holds anyone, appended.
  Future<void> loadMore() async {
    if (_loading || _loadingMore || !_hasMore) return;
    _loadingMore = true;
    _notify();
    try {
      final read = await _read(_page + 1, _generation);
      if (read == null) return;
      final page = read.$2;
      _mentors = [..._mentors, ...page.mentors.where((m) => !_mentors.any((r) => r.id == m.id))];
      _total = page.total;
      _hasMore = page.hasMore;
      _page = read.$1;
    } catch (_) {
      // The next tap tries again.
    } finally {
      _loadingMore = false;
      _notify();
    }
  }

  Future<void> setCategory(String? label) => _set(
    label == null || label == _filters.category
        ? _filters.copyWith(clearCategory: true)
        : _filters.copyWith(category: label),
  );

  /// Searches by words (the keyboard's Search key, and the box's ×, which searches none). The companies are a filter
  /// of their own and stay beside the words.
  Future<void> setSearch(String query) async {
    final words = query.trim();
    if (words == _filters.search) {
      _settleDraft();
      return _notify();
    }
    _filters = _filters.copyWith(search: words);
    _settleDraft();
    await _load(notify: true);
  }

  /// Every company off.
  Future<void> clearCompany() => _set(_filters.copyWith(companies: const []));

  Future<void> setSort(MentorSort sort) => _set(_filters.copyWith(sort: sort));

  Future<void> setMinExperience(int? years) =>
      _set(years == null ? _filters.copyWith(clearExperience: true) : _filters.copyWith(minExperience: years));

  /// The Filters sheet's Show Mentors: everything it holds, as one search.
  Future<void> setFilters(MentorFilters filters) => _set(filters);

  /// The cross on one "Filtered By" chip: that filter alone goes (one company or certification of several), and the
  /// list reads its first page again.
  Future<void> removeFilter(ActiveMentorFilter filter) {
    final f = _filters;
    switch (filter.kind) {
      case MentorFilterKind.words:
        return setSearch('');
      case MentorFilterKind.domain:
        return _set(f.copyWith(clearCategory: true));
      case MentorFilterKind.city:
        return _set(f.copyWith(clearCity: true));
      case MentorFilterKind.top:
        return _set(f.copyWith(topOnly: false));
      case MentorFilterKind.audience:
        return _set(f.copyWith(clearAudience: true));
      case MentorFilterKind.budget:
        return _set(f.copyWith(clearBudget: true));
      case MentorFilterKind.experience:
        return _set(f.copyWith(clearExperience: true));
      case MentorFilterKind.company:
        return _set(
          f.copyWith(
            companies: [
              for (final c in f.companies)
                if (c != filter.value) c,
            ],
          ),
        );
      case MentorFilterKind.certification:
        return _set(
          f.copyWith(
            certifications: [
              for (final c in f.certifications)
                if (c != filter.value) c,
            ],
          ),
        );
      case MentorFilterKind.mode:
        return _set(f.copyWith(clearMode: true));
      case MentorFilterKind.language:
        return _set(f.copyWith(clearLanguage: true));
    }
  }

  Future<void> _set(MentorFilters filters) async {
    _filters = filters;
    await _load(notify: true);
  }

  /// The hearts' taps on their way to the API, in order ([MentorSaveQueue]).
  final _saves = MentorSaveQueue();

  /// The heart on a card: saved at once, then told to the other screens ([MentorSaves]) once the last of quick taps is
  /// answered; turned back, with the API's sentence, when it is refused ([MentorSaveQueue]).
  Future<String?> toggleSave(Mentor mentor) => _saves.toggle(
    mentor.id,
    shown: mentor.saved,
    draw: (saved) => _apply(mentor.id, saved),
    send: (saved) => repository.setSaved(mentor, saved),
  );

  /// A save made on another screen (the mentor's page, My Mentoring): the hearts follow, so coming back shows it.
  void _heard(String id, bool saved) {
    if (_disposed) return;
    if ([..._mentors, ..._matched.mentors].any((m) => m.id == id && m.saved != saved)) _apply(id, saved);
  }

  /// The heart on every card of that mentor, in the list and in "Matched to My Goals".
  void _apply(String id, bool saved) {
    _mentors = [for (final m in _mentors) m.id == id ? m.copyWith(saved: saved) : m];
    _matched = _matched.copyWith(
      mentors: [for (final m in _matched.mentors) m.id == id ? m.copyWith(saved: saved) : m],
    );
    _notify();
  }

  Future<void> _loadUnread() async {
    try {
      _unread = await repository.unreadNotifications();
      _notify();
    } catch (_) {}
  }
}
