import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../../../core/api/api_error.dart';
import '../data/group_models.dart';
import '../groups_controller.dart';

/// Where a filter sheet reads its values from: the people page's list (`GET …/members/facets`) or the invite page's
/// candidates (`GET …/invite-candidates/facets`), read once per page and asked again by a sheet that finds them
/// unread.
abstract interface class GroupFacetSource implements Listenable {
  /// The values each filter offers, once read.
  GroupFacets? get facets;

  /// They are being read.
  bool get facetsLoading;

  /// Reads them (again).
  Future<void> loadFacets();
}

/// One of the people page's five lists (GROUPS.md §2.11, §4.7): the members, the admins, the requests to join, the
/// invitations waiting and the people blocked, a page of 20 at a time in the API's order (never sorted on the
/// phone), the words searched, the filters set (members and admins only) and their values, and what the people who
/// run the group do to each row.
///
/// Every read goes through the groups' repository (`GET /groups/:slug/members`, `…/members/facets`); every action
/// through [GroupsController], which re-reads the group quietly afterwards (its member count and `waiting`). An action
/// answers null when it worked and the API's sentence when it did not, never an exception; its row leaves the list
/// at once when the person left it (approved, declined, removed, withdrawn, unblocked, demoted out of the admins), or
/// is drawn again with its new role. Nothing is optimistic. The page that makes it disposes it.
///
/// The API pages by offset over the list as it stands, so a row that left it since a page was read moved every later
/// row one place up, and a role change moves its row (members are listed by role, then by when they joined): the
/// next page is the one that now holds the first row not read yet ([_dropped]), no page is read while an action is on
/// its way (one asked before it is set aside), and after a role change, or an action that landed while page 1 was
/// being read, the rows held are read again from the top before the next page ([_reread]). Nobody is skipped or
/// drawn twice (the review's admin-1). When every row held has left while more wait ([drained]), the controller asks
/// for the next page itself, since nothing on screen can scroll to ask for it.
class GroupPeopleController extends ChangeNotifier implements GroupFacetSource {
  GroupPeopleController(this.groups, this.slug, this.list, {DateTime Function()? clock}) : _now = clock ?? DateTime.now;

  final GroupsController groups;
  final String slug;
  final GroupPeopleList list;
  final DateTime Function() _now;

  /// A page of people (the website's 20).
  static const pageSize = 20;

  /// The values one filter may hold at once (`GROUP_LIMITS.filterValuesMax`).
  static const maxFilterValues = 10;

  /// The words a search sends: the API matches up to four, each in a first or last name.
  static const maxSearchWords = 4;

  /// How long a failed next page waits before the scroll may ask again.
  static const loadMoreRetryAfter = GroupsController.loadMoreRetryAfter;

  /// The refusals that mean the reader may not see this list (`GROUP.MEMBERS_PRIVATE` for a non-member, or a member
  /// asking for a manager's list; `GROUP.NOT_MANAGER` / `GROUP.NOT_MEMBER` from an older answer).
  static const refusals = {'GROUP.MEMBERS_PRIVATE', 'GROUP.NOT_MANAGER', 'GROUP.NOT_MEMBER'};

  List<GroupMember> _rows = const [];
  GroupMember? _own;
  int _total = 0;

  /// The pages read, of [pageSize] each: the rows held run to `_page * pageSize` on the server, less [_dropped].
  int _page = 0;

  /// Rows held that have left the list on the server since the last page was read: each moved every later row one
  /// place up, so the next page starts that many rows sooner.
  int _dropped = 0;

  /// The rows held may no longer be the start of the list as the server holds it (a role change moved a row, or an
  /// action landed while page 1 was being read): they are read again before the next page.
  bool _stale = false;

  /// The rows held are being read again from the top ([_reread]).
  bool _rereading = false;

  /// Page 1 for the words and filters set could not be read, so the rows held answer others: no next page is counted
  /// from them, and the next read ("Try again", or the scroll once [loadMoreRetryAfter] is over) is page 1 again.
  bool _firstFailed = false;

  /// Actions started and landed: a read that an action overlapped may have been answered across the row it moved.
  int _actionsStarted = 0;
  int _actionsLanded = 0;

  bool _hasMore = false;
  bool _loading = false;
  bool _loadingMore = false;
  bool _loadedOnce = false;
  bool _started = false;
  String? _error;
  String? _errorCode;
  String? _moreError;
  int _generation = 0;
  DateTime? _blockedUntil;

  String _search = '';
  Map<GroupPeopleFilter, List<String>> _filters = const {};

  GroupFacets? _facets;
  bool _facetsLoading = false;

  final Set<String> _busy = {};
  bool _disposed = false;

  // --- what the page draws -----------------------------------------------------------------------------------------

  /// The people read so far, the API's order. The reader's own row is among them when the API sent it (the page
  /// draws it first on the members list and leaves it out here).
  List<GroupMember> get rows => _rows;

  /// The reader's own row as the API sent it, once a page held it (kept when the page draws it apart).
  GroupMember? get own => _own;

  /// How many people the list holds for the words and filters (`meta.total`).
  int get total => _total;
  bool get hasMore => _hasMore;

  /// Page 1 is being read (the first read draws the spinner: `loading && !loadedOnce`).
  bool get loading => _loading;
  bool get loadingMore => _loadingMore;
  bool get loadedOnce => _loadedOnce;

  /// The API's sentence when page 1 could not be read.
  String? get error => _error;

  /// The refusal's code when page 1 was refused.
  String? get errorCode => _errorCode;

  /// Every row held has left the list while more wait on the server (approved, removed… faster than the next pages
  /// came): the next page is asked by the controller itself, and the page draws the spinner while it is due or on its
  /// way, or [moreError] with "Try again" ([retryMore]) when it failed; never the list's empty words.
  bool get drained => _loadedOnce && _rows.isEmpty && _hasMore;

  /// The API's sentence when a read failed since page 1 first came: the next page, a quiet read of the rows held, or
  /// page 1 for new words or filters (the rows of the old ones stay); cleared as the next read starts.
  String? get moreError => _moreError;

  /// The reader may not see this list (the not-allowed state).
  bool get refused => refusals.contains(_errorCode);

  /// The group is gone, or the reader was blocked (the not-found state).
  bool get notFound => _errorCode == 'GROUP.NOT_FOUND';

  /// The words searched, as sent (trimmed, single-spaced, at most four words).
  String get search => _search;

  /// The filters set, each with its values (members and admins only).
  Map<GroupPeopleFilter, List<String>> get filters => _filters;

  /// The values set for [filter].
  List<String> valuesOf(GroupPeopleFilter filter) => _filters[filter] ?? const [];

  /// Words are typed or a filter is set: the reader's own row is not drawn first, and an empty answer reads "Nobody
  /// matches your search and filters.".
  bool get filtered => _search.isNotEmpty || _filters.values.any((v) => v.isNotEmpty);

  /// This list has the four filter pills (members and admins, GROUPS.md §2.11).
  bool get filterable => list == GroupPeopleList.members || list == GroupPeopleList.admins;

  /// The values each filter offers, once read (null before, or after a failed read).
  @override
  GroupFacets? get facets => _facets;
  @override
  bool get facetsLoading => _facetsLoading;

  /// An action on [userId]'s row is on its way: its buttons wait.
  bool busy(String userId) => _busy.contains(userId);

  /// What the members route is asked for now.
  GroupPeopleQuery get query => GroupPeopleQuery(list: list, search: _search, filters: _filters);

  // --- reading -------------------------------------------------------------------------------------------------------

  /// Reads page 1 (and, for members and admins, the filters' values: once per page open). Once.
  Future<void> start() async {
    if (_started) return;
    _started = true;
    await Future.wait([_readFirst(), if (filterable) loadFacets()]);
  }

  /// Page 1 again for the words and filters set ("Try again", an invitation sent from the Invited list). What is on
  /// screen stays until the answer comes.
  Future<void> refresh() => _readFirst();

  /// Searches [words] (the page asks 300 ms after the last key): page 1 for them. The same words read nothing again.
  Future<void> setSearch(String words) {
    final cleaned = cleanSearch(words);
    if (cleaned == _search) return Future.value();
    _search = cleaned;
    return _readFirst();
  }

  /// Sets [filter] to [values] (at most [maxFilterValues], once each): page 1 again.
  Future<void> setFilter(GroupPeopleFilter filter, List<String> values) {
    final kept = <String>[];
    for (final v in values) {
      if (!kept.contains(v)) kept.add(v);
      if (kept.length == maxFilterValues) break;
    }
    if (listEquals(kept, valuesOf(filter))) return Future.value();
    _filters = {
      for (final e in _filters.entries)
        if (e.key != filter && e.value.isNotEmpty) e.key: e.value,
      if (kept.isNotEmpty) filter: kept,
    };
    return _readFirst();
  }

  /// Clears every filter: page 1 again.
  Future<void> resetFilters() {
    if (!_filters.values.any((v) => v.isNotEmpty)) return Future.value();
    _filters = const {};
    return _readFirst();
  }

  /// The next page (when the list nears its end): the one that now holds the first row not read yet. It waits while
  /// an action is on its way, reads page 1 first when it could not be read for the words and filters set, and reads
  /// the rows held again first when they may be out of the server's order. A failure waits [loadMoreRetryAfter]
  /// before the scroll may ask again.
  Future<void> loadMore() async {
    if (_loading || _loadingMore || _rereading || !_loadedOnce || _busy.isNotEmpty) return;
    final blocked = _blockedUntil;
    if (blocked != null && _now().isBefore(blocked)) return;
    if (_firstFailed) return _readFirst();
    // Before the end of the list is checked: a list with no next page reads its rows again too.
    if (_stale) return _reread();
    if (!_hasMore) return;
    final generation = _generation;
    final started = _actionsStarted;
    final page = (_page * pageSize - _dropped) ~/ pageSize + 1;
    _loadingMore = true;
    _moreError = null;
    _notify();
    try {
      final read = await groups.repository.people(slug, query, page: page, limit: pageSize);
      if (generation != _generation || started != _actionsStarted) return;
      final held = {for (final m in _rows) m.id};
      _rows = [
        ..._rows,
        for (final m in read.items)
          if (held.add(m.id)) m,
      ];
      _keepOwn(read.items);
      _page = page;
      _dropped = 0;
      _total = read.total;
      _hasMore = read.hasNext && read.items.isNotEmpty;
      _blockedUntil = null;
    } catch (e) {
      if (generation != _generation || started != _actionsStarted) return;
      _blockedUntil = _now().add(loadMoreRetryAfter);
      _moreError = ApiError.from(e).message;
    } finally {
      if (generation == _generation && started == _actionsStarted) {
        _loadingMore = false;
        _notify();
      }
    }
  }

  /// "Try again" after a read failed ([moreError]): asks for it now (page 1 first when it was page 1 that failed),
  /// without waiting out [loadMoreRetryAfter].
  Future<void> retryMore() {
    _blockedUntil = null;
    return loadMore();
  }

  Future<void> _readFirst() async {
    final generation = ++_generation;
    final landed = _actionsLanded;
    _loading = true;
    _loadingMore = false;
    _rereading = false;
    _error = null;
    _errorCode = null;
    _moreError = null;
    _notify();
    try {
      final read = await groups.repository.people(slug, query, page: 1, limit: pageSize);
      if (generation != _generation) return;
      _rows = read.items;
      _keepOwn(read.items);
      _page = 1;
      _dropped = 0;
      // An action that landed meanwhile may have been answered after this page was read: its row may still be here.
      _stale = _actionsLanded != landed;
      _firstFailed = false;
      _total = read.total;
      _hasMore = read.hasNext && read.items.isNotEmpty;
      _loadedOnce = true;
      _blockedUntil = null;
    } catch (e) {
      if (generation != _generation) return;
      final error = ApiError.from(e);
      _error = error.message;
      _errorCode = error.code;
      // The rows read before stay on screen, with the sentence and "Try again" under them; they answer the words and
      // filters set before, so the next read is page 1 again, after the pause a failed read waits ([_firstFailed]).
      if (_loadedOnce) {
        _moreError = error.message;
        _firstFailed = true;
        _blockedUntil = _now().add(loadMoreRetryAfter);
      }
      // A list of a group that is gone: the groups' page of it reads the not-found state too, and it leaves every
      // list (GROUPS.md §2.2.8).
      if (notFound) unawaited(groups.loadGroup(slug, quietly: true));
    } finally {
      if (generation == _generation) {
        _loading = false;
        _notify();
        _settle();
      }
    }
  }

  /// Reads the rows held again from the top, a page at a time, and puts the server's rows in their place (as the
  /// website's lists read every page again after an action). Quiet: what is on screen stays until every page has
  /// come, and stays when a read fails, with [moreError] ("Try again", or the next read once [loadMoreRetryAfter] is
  /// over, reads the rows again, on a list with no next page too). An action starting
  /// meanwhile sets it aside ([_settle] asks again once the actions land); page 1 read for new words or filters
  /// takes its place.
  Future<void> _reread() async {
    final generation = _generation;
    final started = _actionsStarted;
    final pages = math.max(1, (_page * pageSize - _dropped + pageSize - 1) ~/ pageSize);
    _rereading = true;
    _moreError = null;
    _notify();
    try {
      final rows = <GroupMember>[];
      final held = <String>{};
      GroupListPage<GroupMember> read;
      var page = 0;
      do {
        page += 1;
        read = await groups.repository.people(slug, query, page: page, limit: pageSize);
        if (generation != _generation || started != _actionsStarted) return;
        for (final m in read.items) {
          if (held.add(m.id)) rows.add(m);
        }
      } while (page < pages && read.hasNext);
      _rows = rows;
      _keepOwn(rows);
      _page = page;
      _dropped = 0;
      _stale = false;
      _firstFailed = false;
      _total = read.total;
      _hasMore = read.hasNext && read.items.isNotEmpty;
      _blockedUntil = null;
    } catch (e) {
      if (generation != _generation || started != _actionsStarted) return;
      _blockedUntil = _now().add(loadMoreRetryAfter);
      _moreError = ApiError.from(e).message;
    } finally {
      if (generation == _generation && started == _actionsStarted) {
        _rereading = false;
        _notify();
      }
    }
  }

  /// Reads the rows held again once nothing else is on its way, when they may be out of the server's order.
  void _settle() {
    if (!_stale || _disposed || _busy.isNotEmpty || _loading || _rereading || !_loadedOnce) return;
    final blocked = _blockedUntil;
    if (blocked != null && _now().isBefore(blocked)) return;
    unawaited(_reread());
  }

  /// Every row held has left while more wait ([drained]): the next page is asked now, since nothing on screen can
  /// scroll to ask for it ([loadMore] waits while anything else is on its way, and for [loadMoreRetryAfter] after a
  /// failure, when the page offers "Try again").
  void _readOnIfDrained() {
    if (!_disposed && drained) unawaited(loadMore());
  }

  /// Reads the filters' values (`GET /groups/:slug/members/facets?status=ACTIVE[&admins=true]`); a failure leaves
  /// them unread, and the filter sheet asks again when it opens.
  @override
  Future<void> loadFacets() async {
    if (_facetsLoading || !filterable) return;
    _facetsLoading = true;
    _notify();
    try {
      _facets = await groups.repository.facets(slug, list: list);
    } catch (_) {
      // No values: the sheet says nobody in the list has said this, or asks again when opened.
    } finally {
      _facetsLoading = false;
      _notify();
    }
  }

  void _keepOwn(List<GroupMember> read) {
    final me = groups.viewerId;
    if (me == null) return;
    for (final m in read) {
      if (m.id == me) _own = m;
    }
  }

  // --- what the people who run the group do (GROUPS.md §2.11's table) --------------------------------------------------

  /// Approves a request (`POST …/requests/:userId/approve`): the row leaves.
  Future<String?> approve(GroupMember member) => _act(member, () => groups.approve(slug, member), drop: true);

  /// Declines a request (`POST …/requests/:userId/decline`): the row leaves.
  Future<String?> decline(GroupMember member) => _act(member, () => groups.decline(slug, member), drop: true);

  /// Withdraws an invitation (`DELETE …/members/:userId`): the row leaves.
  Future<String?> withdraw(GroupMember member) => _act(member, () => groups.remove(slug, member), drop: true);

  /// Lifts a block (`POST …/members/:userId/unblock`): the row leaves.
  Future<String?> unblock(GroupMember member) => _act(member, () => groups.unblock(slug, member), drop: true);

  /// Removes a member (`DELETE …/members/:userId`), keeping them out when [block] (`?block=true`): the row leaves.
  Future<String?> remove(GroupMember member, {bool block = false}) =>
      _act(member, () => groups.remove(slug, member, block: block), drop: true);

  /// Changes a member's role (`PATCH …/members/:userId/role`): the row's chip follows; on the admins list a member
  /// made a plain member leaves it.
  Future<String?> setRole(GroupMember member, GroupRole role) => _act(
    member,
    () => groups.setRole(slug, member, role),
    drop: list == GroupPeopleList.admins && role == GroupRole.member,
    role: role,
  );

  Future<String?> _act(
    GroupMember member,
    Future<String?> Function() call, {
    required bool drop,
    GroupRole? role,
  }) async {
    final id = member.id;
    // The page asks only while the row is not [busy] (its buttons wait), so one call runs at a time per row.
    assert(!_busy.contains(id), 'an action on $id is already on its way');
    _busy.add(id);
    // A next page or a re-read on its way may be answered across this row's move: set aside, asked again once the
    // action lands (no page is read meanwhile).
    _actionsStarted += 1;
    _loadingMore = false;
    _rereading = false;
    _notify();
    try {
      final error = await call();
      if (error == null) {
        if (drop) {
          _drop(id);
        } else if (role != null) {
          _rows = [for (final m in _rows) m.id == id ? m.copyWith(role: role) : m];
          // Members are listed by role: the row moved in the server's order.
          _stale = true;
        }
      } else if (groups.lastRefusalCode == 'GROUP.NO_REQUEST') {
        // The request was already answered (by another manager, or it was withdrawn): it is no longer waiting.
        _drop(id);
      }
      return error;
    } finally {
      _actionsLanded += 1;
      _busy.remove(id);
      _notify();
      _settle();
      _readOnIfDrained();
    }
  }

  /// Takes [id]'s row away; a row held that left counts towards where the next page starts ([_dropped]).
  void _drop(String id) {
    final before = _rows.length;
    _rows = [
      for (final m in _rows)
        if (m.id != id) m,
    ];
    if (_rows.length == before) return;
    _dropped += 1;
    if (_total > 0) _total -= 1;
  }

  /// [words] as a search sends them: trimmed, single-spaced, at most [maxSearchWords] words.
  static String cleanSearch(String words) {
    final parts = words.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).take(maxSearchWords);
    return parts.join(' ');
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
