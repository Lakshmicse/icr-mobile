import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/api/api_error.dart';
import '../data/group_models.dart';
import '../groups_controller.dart';
import 'group_people_controller.dart' show GroupFacetSource, GroupPeopleController;

/// What sending the ticked invitations did (GROUPS.md §4.7): how many went out, who could not be invited and why
/// (the API's sentence), and whether the day's limit (`GROUP.INVITE_LIMIT`) stopped the rest.
class InviteResult {
  const InviteResult({this.sent = 0, this.failures = const [], this.limitReached = false});

  final int sent;
  final List<(GroupInviteCandidate, String)> failures;
  final bool limitReached;

  /// Every ticked invitation went out: the page closes.
  bool get allSent => failures.isEmpty && !limitReached;
}

/// The invite page's state (GROUPS.md §2.12, §4.7): the people the reader may invite (anyone on ICR with a public
/// profile, the reader's connections first, 20 a page), the words searched and the filters set, the filters' values,
/// who is ticked (at most [batchMax] at a time), and the sending.
///
/// Who may be ticked is the API's rule as the website draws it, with one change (decision 13): someone already
/// invited stays ticked and inert; someone who asked to join may be ticked only by those who run the group (a plain
/// member's invitation would swallow the request). Sending is one `POST /groups/:slug/invitations` per ticked person,
/// in the list's order, one after another, through [GroupsController.invite]; `GROUP.INVITE_LIMIT` stops the loop.
/// A person invited reads "Invited" at once, one let in (ADMITTED) leaves the list, and every failure is kept with
/// its reason to be named together. The page that makes it disposes it; a send still running then stops.
///
/// Someone let in leaves the API's candidates too, which it pages by offset, so every later person moved up a place:
/// the next page is the one that now holds the first person not read yet ([_dropped]), none is read while the
/// invitations go out (one asked before is set aside), and someone let in while page 1 was being read is left out of
/// that page's answer. When everyone held was let in while more wait ([drained]), the controller asks for the next
/// page itself, since nothing on screen can scroll to ask for it. Nobody is skipped or drawn twice (the review's
/// admin-1).
class InvitePickerController extends ChangeNotifier implements GroupFacetSource {
  InvitePickerController(this.groups, this.group, {DateTime Function()? clock}) : _now = clock ?? DateTime.now;

  final GroupsController groups;
  final GroupDetail group;
  final DateTime Function() _now;

  /// A page of candidates (the website's 20).
  static const pageSize = 20;

  /// People ticked at once at most (`GROUP_LIMITS.invitesPerBatch`).
  static const batchMax = 50;

  static const _limitCode = 'GROUP.INVITE_LIMIT';

  List<GroupInviteCandidate> _candidates = const [];

  /// The pages read, of [pageSize] each: the people held run to `_page * pageSize` on the server, less [_dropped].
  int _page = 0;

  /// People held who have left the candidates since the last page was read (let in): each moved every later person
  /// one place up, so the next page starts that many people sooner.
  int _dropped = 0;

  /// Sends started: a next page asked before one may have been answered across the people it let in.
  int _sendsStarted = 0;

  /// The people let in since page 1 was last asked for: an answer read before they left still holds them.
  final Set<String> _admittedSinceRead = {};

  /// Page 1 for the words and filters set could not be read, so the people held answer others: no next page is
  /// counted from them, and the next read ("Try again", or the scroll once the 10 s pause is over) is page 1 again.
  bool _firstFailed = false;

  int _total = 0;
  bool _hasMore = false;
  bool _loading = false;
  bool _loadingMore = false;
  bool _loadedOnce = false;
  bool _started = false;
  String? _error;
  String? _moreError;
  int _generation = 0;
  DateTime? _blockedUntil;

  String _search = '';
  Map<GroupPeopleFilter, List<String>> _filters = const {};
  GroupFacets? _facets;
  bool _facetsLoading = false;

  /// Who is ticked, in the order they were ticked (each kept whole, so a person ticked before a new search is still
  /// sent and named).
  final Map<String, GroupInviteCandidate> _selected = {};
  bool _sending = false;
  List<(GroupInviteCandidate, String)> _failures = const [];
  bool _disposed = false;

  // --- what the page draws -----------------------------------------------------------------------------------------

  String get slug => group.slug;

  /// The people offered, the API's order (connections first).
  List<GroupInviteCandidate> get candidates => _candidates;
  int get total => _total;
  bool get hasMore => _hasMore;
  bool get loading => _loading;
  bool get loadingMore => _loadingMore;
  bool get loadedOnce => _loadedOnce;

  /// The API's sentence when page 1 could not be read.
  String? get error => _error;

  /// Everyone held was let in while more wait on the server: the next page is asked by the controller itself (once
  /// the invitations have gone out), and the page draws the spinner while it is due or on its way, or [moreError]
  /// with "Try again" ([retryMore]) when it failed; never the empty words.
  bool get drained => _loadedOnce && _candidates.isEmpty && _hasMore;

  /// The API's sentence when a read failed since page 1 first came: the next page, or page 1 for new words or filters
  /// (the people of the old ones stay); cleared as the next read starts.
  String? get moreError => _moreError;

  /// The words searched, as sent (trimmed, single-spaced, at most four words).
  String get search => _search;
  Map<GroupPeopleFilter, List<String>> get filters => _filters;
  List<String> valuesOf(GroupPeopleFilter filter) => _filters[filter] ?? const [];

  /// How many filters hold a value (the filters button's count and its "{n} filters applied").
  int get filtersApplied => _filters.values.where((v) => v.isNotEmpty).length;

  /// The filters' values (`GET …/invite-candidates/facets`, no `title`), once read.
  @override
  GroupFacets? get facets => _facets;
  @override
  bool get facetsLoading => _facetsLoading;

  /// Who is ticked, in the order ticked.
  List<GroupInviteCandidate> get selected => List.unmodifiable(_selected.values);
  int get selectedCount => _selected.length;
  bool isSelected(String userId) => _selected.containsKey(userId);

  /// [batchMax] are ticked: every unticked row is inert.
  bool get full => _selected.length >= batchMax;

  /// The reader runs the group: someone who asked to join may be ticked (their invitation lets them in).
  bool get manages => group.viewer.canManage;

  bool get sending => _sending;

  /// The invitations of the last send that did not go out, with the API's sentence for each.
  List<(GroupInviteCandidate, String)> get failures => _failures;

  /// [candidate] was invited already (by anyone): drawn ticked and inert.
  static bool invitedAlready(GroupInviteCandidate candidate) => candidate.standing == GroupInviteStanding.invited;

  /// [candidate] is drawn inert at 60 %: invited already, or (for a reader who does not run the group) asked to join.
  bool dimmed(GroupInviteCandidate candidate) =>
      invitedAlready(candidate) || (candidate.standing == GroupInviteStanding.requested && !manages);

  /// [candidate] may be ticked or unticked now.
  bool canToggle(GroupInviteCandidate candidate) {
    if (_sending || dimmed(candidate)) return false;
    return isSelected(candidate.id) || !full;
  }

  // --- reading -------------------------------------------------------------------------------------------------------

  /// Page 1 and the filters' values (once per page). Once.
  Future<void> start() async {
    if (_started) return;
    _started = true;
    await Future.wait([_readFirst(), loadFacets()]);
  }

  /// Page 1 again ("Try again").
  Future<void> refresh() => _readFirst();

  /// Searches [words] (300 ms after the last key): page 1 for them.
  Future<void> setSearch(String words) {
    final cleaned = GroupPeopleController.cleanSearch(words);
    if (cleaned == _search) return Future.value();
    _search = cleaned;
    return _readFirst();
  }

  /// Sets [filter] to [values] (at most ten, once each): page 1 again.
  Future<void> setFilter(GroupPeopleFilter filter, List<String> values) {
    final kept = <String>[];
    for (final v in values) {
      if (!kept.contains(v)) kept.add(v);
      if (kept.length == GroupPeopleController.maxFilterValues) break;
    }
    if (listEquals(kept, valuesOf(filter))) return Future.value();
    _filters = {
      for (final e in _filters.entries)
        if (e.key != filter && e.value.isNotEmpty) e.key: e.value,
      if (kept.isNotEmpty) filter: kept,
    };
    return _readFirst();
  }

  /// The next page (near the end of the list): the one that now holds the first person not read yet. It waits while
  /// the invitations go out, and reads page 1 first when it could not be read for the words and filters set; a
  /// failure waits 10 s before the scroll may ask again.
  Future<void> loadMore() async {
    if (_loading || _loadingMore || _sending || !_loadedOnce) return;
    final blocked = _blockedUntil;
    if (blocked != null && _now().isBefore(blocked)) return;
    if (_firstFailed) return _readFirst();
    if (!_hasMore) return;
    final generation = _generation;
    final started = _sendsStarted;
    final page = (_page * pageSize - _dropped) ~/ pageSize + 1;
    _loadingMore = true;
    _moreError = null;
    _notify();
    try {
      final read = await groups.repository.inviteCandidates(
        slug,
        search: _search,
        filters: _filters,
        page: page,
        limit: pageSize,
      );
      if (generation != _generation || started != _sendsStarted) return;
      final held = {for (final c in _candidates) c.id};
      _candidates = [
        ..._candidates,
        for (final c in read.items)
          if (held.add(c.id)) c,
      ];
      _page = page;
      _dropped = 0;
      _total = read.total;
      _hasMore = read.hasNext && read.items.isNotEmpty;
      _blockedUntil = null;
    } catch (e) {
      if (generation != _generation || started != _sendsStarted) return;
      _blockedUntil = _now().add(GroupsController.loadMoreRetryAfter);
      _moreError = ApiError.from(e).message;
    } finally {
      if (generation == _generation && started == _sendsStarted) {
        _loadingMore = false;
        _notify();
      }
    }
  }

  /// "Try again" after a read failed ([moreError]): asks for it now (page 1 first when it was page 1 that failed),
  /// without waiting out the 10 s pause.
  Future<void> retryMore() {
    _blockedUntil = null;
    return loadMore();
  }

  /// Everyone held was let in while more wait ([drained]): the next page is asked now, since nothing on screen can
  /// scroll to ask for it ([loadMore] waits while anything else is on its way, and for 10 s after a failure, when the
  /// page offers "Try again").
  void _readOnIfDrained() {
    if (!_disposed && drained) unawaited(loadMore());
  }

  Future<void> _readFirst() async {
    final generation = ++_generation;
    _admittedSinceRead.clear();
    _loading = true;
    _loadingMore = false;
    _error = null;
    _moreError = null;
    _notify();
    var answered = false;
    try {
      final read = await groups.repository.inviteCandidates(slug, search: _search, filters: _filters, limit: pageSize);
      if (generation != _generation) return;
      // Someone let in while this page was on its way may have been read before they left: not offered again, and
      // they moved everyone after them up a place.
      _candidates = [
        for (final c in read.items)
          if (!_admittedSinceRead.contains(c.id)) c,
      ];
      _page = 1;
      _dropped = read.items.length - _candidates.length;
      _total = read.total - _dropped;
      _hasMore = read.hasNext && read.items.isNotEmpty;
      _loadedOnce = true;
      _firstFailed = false;
      _blockedUntil = null;
      answered = true;
    } catch (e) {
      if (generation != _generation) return;
      _error = ApiError.from(e).message;
      // The people read before stay on screen, with the sentence and "Try again" under them; they answer the words
      // and filters set before, so the next read is page 1 again, after the pause a failed read waits ([_firstFailed]).
      if (_loadedOnce) {
        _moreError = _error;
        _firstFailed = true;
        _blockedUntil = _now().add(GroupsController.loadMoreRetryAfter);
      }
    } finally {
      if (generation == _generation) {
        _loading = false;
        _notify();
        // Everyone on page 1 was let in while it was read.
        if (answered) _readOnIfDrained();
      }
    }
  }

  /// Reads the filters' values; a failure leaves them unread, and the filter sheet asks again when it opens.
  @override
  Future<void> loadFacets() async {
    if (_facetsLoading) return;
    _facetsLoading = true;
    _notify();
    try {
      _facets = await groups.repository.inviteFacets(slug);
    } catch (_) {
      // Unread: the value sheet asks again.
    } finally {
      _facetsLoading = false;
      _notify();
    }
  }

  // --- ticking and sending -------------------------------------------------------------------------------------------

  /// Ticks [candidate], or unticks them.
  void toggle(GroupInviteCandidate candidate) {
    if (!canToggle(candidate)) return;
    if (_selected.remove(candidate.id) == null) _selected[candidate.id] = candidate;
    _notify();
  }

  /// Unticks everyone.
  void unselectAll() {
    if (_selected.isEmpty || _sending) return;
    _selected.clear();
    _notify();
  }

  /// Sends one invitation per ticked person, in the list's order (anyone ticked who is no longer listed after them,
  /// in the order ticked), one after another. A person invited leaves the ticked ones and reads "Invited"; one let in
  /// leaves the list; a failure stays ticked and is named in [failures]; `GROUP.INVITE_LIMIT` stops the loop, the
  /// rest staying ticked and unsent.
  Future<InviteResult> send() async {
    if (_sending || _selected.isEmpty) return const InviteResult();
    _sending = true;
    // A next page on its way may be answered across the people this lets in: set aside, asked again once it is done.
    _sendsStarted += 1;
    _loadingMore = false;
    _failures = const [];
    _notify();
    final listed = [
      for (final c in _candidates)
        if (_selected.containsKey(c.id)) _selected[c.id]!,
    ];
    final held = {for (final c in listed) c.id};
    final order = [
      ...listed,
      for (final c in _selected.values)
        if (!held.contains(c.id)) c,
    ];
    var sent = 0;
    var limitReached = false;
    final failures = <(GroupInviteCandidate, String)>[];
    for (final person in order) {
      if (_disposed) break;
      final answer = await groups.invite(slug, person.id);
      final error = answer.error;
      if (error == null) {
        sent += 1;
        _selected.remove(person.id);
        if (answer.outcome == GroupInviteOutcome.admitted) {
          _admit(person.id);
        } else {
          _candidates = [
            for (final c in _candidates) c.id == person.id ? c.copyWith(standing: GroupInviteStanding.invited) : c,
          ];
        }
      } else {
        failures.add((person, error));
        if (answer.code == _limitCode) limitReached = true;
      }
      _failures = List.unmodifiable(failures);
      _notify();
      if (limitReached) break;
    }
    _sending = false;
    _notify();
    _readOnIfDrained();
    return InviteResult(sent: sent, failures: List.unmodifiable(failures), limitReached: limitReached);
  }

  /// [id] was let in (ADMITTED) and is no longer a candidate: their row leaves, and a row held that left counts
  /// towards where the next page starts ([_dropped]).
  void _admit(String id) {
    _admittedSinceRead.add(id);
    final before = _candidates.length;
    _candidates = [
      for (final c in _candidates)
        if (c.id != id) c,
    ];
    if (_candidates.length == before) return;
    _dropped += 1;
    if (_total > 0) _total -= 1;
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
