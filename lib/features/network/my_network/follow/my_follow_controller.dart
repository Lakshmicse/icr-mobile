import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../../core/api/api_error.dart';
import '../../../account/members/block_events.dart';
import '../../../forum/follow_events.dart';
import '../../connections/connection_models.dart';
import '../../connections/connections_repository.dart';
import '../../network_events.dart';
import '../my_network_words.dart' show mnFailedSentence;

/// The page's two lists (NETWORK.md D8).
enum MnFollowTab {
  /// The people the reader follows outside their connections (`GET /members/me/following?outside=connections`):
  /// LinkedIn's Following, and the summary's figure.
  following,

  /// Everyone following the reader, connections included (`GET /members/<reader id>/followers`).
  followers,
}

/// One tab's list as the page draws it: its rows (each with the reader's follow as it stands now), the count the
/// line over them says, and its paging.
class MnFollowList {
  MnFollowList._(this.tab);

  final MnFollowTab tab;

  List<FollowListPerson> _rows = const [];
  int? _total;
  int _lastPage = 0;
  bool _hasNext = false;
  bool _started = false;
  bool _loading = false;
  bool _failed = false;
  bool _more = false;
  bool _moreFailed = false;

  /// The last next page re-read an earlier page (people had left the API's list) and added nobody: the next asks a
  /// new page.
  bool _repeatIdle = false;

  /// Bumped by every first read and refresh, so a next page asked before one is dropped when it lands.
  int _generation = 0;

  /// The rows, once read; every row shown is kept for the visit (an unfollowed person stays, offering Follow, so a
  /// mistake is undone in place), until a pull to refresh reads the list afresh.
  List<FollowListPerson> get rows => _rows;

  /// The count the line over the rows says: the API's `total`, kept in step with what was changed since; null
  /// before the first page.
  int? get total => _total;

  /// The first page has been asked for.
  bool get started => _started;

  /// The first page is on its way (the rows stay drawn on a pull to refresh, which does not set this).
  bool get loading => _loading;

  /// The first page could not be had: "Try again".
  bool get failed => _failed;

  /// More rows wait on the API.
  bool get hasNext => _hasNext;

  /// A next page is on its way.
  bool get loadingMore => _more;

  /// The last next page failed: its foot offers "Try again" (a drag also tries again).
  bool get moreFailed => _moreFailed;

  bool _has(String id) => _rows.any((p) => p.id == id);

  void _replace(String id, FollowListPerson Function(FollowListPerson p) change) {
    if (!_has(id)) return;
    _rows = List.unmodifiable([for (final p in _rows) p.id == id ? change(p) : p]);
  }
}

/// The state of My Network's Following and followers page (NETWORK.md D8; the website's `FollowingPanel`), one per
/// page: two lists, each read the first time its tab is shown and a page of 20 at a time as its foot nears, and each
/// row's Follow and Following.
///
/// * **Follow** sends at once; **unfollow** is called once the reader confirmed. Both change the row at once and back
///   again, with the API's sentence, if refused; a 404 (the person went private or blocked the reader) takes the row
///   away (api_contract.md §13.5). A press while one is on its way does nothing, since every re-follow notifies the
///   other person (§12 item 3).
/// * Follows go through the connections repository, which tells [FollowEvents] once the API said yes, so a caller
///   never tells it again. This page hears [FollowEvents] (a follow anywhere in the app), [NetworkEvents] (a new
///   connection is no longer "outside your connections" and follows the reader; a removed one does neither) and
///   [BlockEvents] (a blocked person leaves both lists), and changes rows and counts in place, never re-reading.
/// * Rows once shown are kept, as the website's are, so the API's list may hold fewer people than the page draws. A
///   next page is therefore asked where the API's list now continues ([_nextPage]), never by counting pages, which
///   would skip one person for every unfollow above it.
class MyFollowController extends ChangeNotifier {
  MyFollowController({required ConnectionsRepository? repository, required this.viewerId}) : _repository = repository {
    _subscriptions = [
      FollowEvents.stream.listen(
        (change) => _change(change.memberId, () => _setFollows(change.memberId, change.follows)),
      ),
      NetworkEvents.stream.listen(_onNetwork),
      BlockEvents.stream.listen((change) {
        if (change.blocked) _drop(change.memberId);
      }),
    ];
  }

  final ConnectionsRepository? _repository;

  /// The reader's account id, which the Followers list is read for; with none it cannot be read.
  final String? viewerId;

  late final List<StreamSubscription<Object?>> _subscriptions;
  bool _disposed = false;

  final Map<MnFollowTab, MnFollowList> _lists = {for (final tab in MnFollowTab.values) tab: MnFollowList._(tab)};

  /// The list behind [tab].
  MnFollowList listOf(MnFollowTab tab) => _lists[tab]!;

  /// A counter for the changes heard, so a read can tell which of them it may not know about.
  int _seq = 0;

  /// The last change heard about each person.
  final Map<String, int> _touched = {};

  /// The reader's follow of each person, as last read or changed.
  final Map<String, bool> _follows = {};

  /// People who became the reader's connections on this visit: no longer "outside your connections".
  final Set<String> _connected = {};

  /// People who stopped following the reader on this visit (a connection the reader removed).
  final Set<String> _leftReader = {};

  /// People never drawn again on this visit (blocked, or gone private: a 404).
  final Set<String> _gone = {};

  final Set<String> _busy = {};

  /// A follow or unfollow of [userId] is on its way.
  bool isBusy(String userId) => _busy.contains(userId);

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  static String _sentence(Object e) => e is ApiError && e.message.trim().isNotEmpty ? e.message : mnFailedSentence;

  // --- Reading --------------------------------------------------------------------------------------------------------

  /// [tab] came on screen: its first page is read the first time.
  void show(MnFollowTab tab) {
    final list = listOf(tab);
    if (!list._started) unawaited(_readFirst(list));
  }

  /// The first page again, after it failed ("Try again").
  Future<void> retry(MnFollowTab tab) {
    final list = listOf(tab);
    if (list._loading) return Future<void>.value();
    return _readFirst(list);
  }

  /// Pull to refresh: the first page read afresh, the rows kept until it lands; null, or the sentence to show.
  Future<String?> refresh(MnFollowTab tab) async {
    final list = listOf(tab);
    if (!list._started || list._loading || list._failed) {
      await _readFirst(list);
      return list._failed ? mnFailedSentence : null;
    }
    try {
      await _readFirst(list, quiet: true);
      return null;
    } catch (e) {
      return _sentence(e);
    }
  }

  Future<PeoplePage<FollowListPerson>> _read(ConnectionsRepository repository, MnFollowTab tab, int page) {
    switch (tab) {
      case MnFollowTab.following:
        return repository.myFollowing(page: page);
      case MnFollowTab.followers:
        final me = viewerId;
        if (me == null || me.isEmpty) return Future.error(ApiError(mnFailedSentence));
        return repository.myFollowers(me, page: page);
    }
  }

  /// Page 1 of [list]: in place of what it held. [quiet] (a refresh) keeps the rows drawn meanwhile and throws a
  /// failure to the caller instead of drawing it.
  Future<void> _readFirst(MnFollowList list, {bool quiet = false}) async {
    final repository = _repository;
    final generation = ++list._generation;
    final since = _seq;
    list._started = true;
    if (!quiet) {
      list
        .._loading = true
        .._failed = false;
      _notify();
    }
    if (repository == null) {
      if (quiet) throw ApiError(mnFailedSentence);
      list
        .._loading = false
        .._failed = true;
      _notify();
      return;
    }
    try {
      final page = await _read(repository, list.tab, 1);
      if (_disposed || generation != list._generation) return;
      final rows = _arrived(list.tab, page.rows, since);
      list
        .._rows = List.unmodifiable(rows)
        .._total = _countOf(list.tab, rows, page.total, since)
        .._lastPage = 1
        .._hasNext = page.hasNext
        .._repeatIdle = false
        .._loading = false
        .._failed = false
        .._more = false
        .._moreFailed = false;
    } catch (e) {
      if (_disposed || generation != list._generation) return;
      if (quiet) rethrow;
      list
        .._loading = false
        .._failed = true;
    }
    _notify();
  }

  /// The next page of [tab]'s list, when its foot nears. One at a time; nothing while the first page is on its way
  /// or failed, nothing past the last.
  Future<void> loadMore(MnFollowTab tab) async {
    final list = listOf(tab);
    final repository = _repository;
    if (repository == null || !list._started || list._loading || list._failed) return;
    if (list._more || list._moreFailed || !list._hasNext) return;
    final generation = list._generation;
    final since = _seq;
    final pageNo = _nextPage(list);
    list._more = true;
    _notify();
    try {
      final page = await _read(repository, tab, pageNo);
      if (_disposed || generation != list._generation) return;
      final known = {for (final p in list._rows) p.id};
      final added = _arrived(tab, page.rows, since).where((p) => !known.contains(p.id)).toList();
      list
        .._repeatIdle = added.isEmpty && pageNo <= list._lastPage
        .._rows = List.unmodifiable([...list._rows, ...added])
        .._lastPage = pageNo
        .._hasNext = page.hasNext
        .._more = false;
    } catch (_) {
      if (_disposed || generation != list._generation) return;
      list
        .._more = false
        .._moreFailed = true;
    }
    _notify();
  }

  /// After a failed next page: the next [loadMore] asks again (its "Try again", or a drag of the list).
  void retryMore(MnFollowTab tab) {
    final list = listOf(tab);
    if (!list._moreFailed) return;
    list._moreFailed = false;
    _notify();
  }

  /// The page the API's list now continues on: the rows still in it come first there (newest first), so the first
  /// person not yet drawn is at their count. A re-read of an earlier page that added nobody moves on.
  int _nextPage(MnFollowList list) {
    final inList = list._rows.where((p) => _counted(list.tab, p)).length;
    var next = inList ~/ MnLimits.listPage + 1;
    if (next <= list._lastPage && list._repeatIdle) next = list._lastPage + 1;
    return next < 1 ? 1 : next;
  }

  /// Rows as they arrive from a read asked at [since]: what the read says stands, except for a person changed since
  /// it was asked, whose change it may not know. Following's rows are followed by definition.
  List<FollowListPerson> _arrived(MnFollowTab tab, List<FollowListPerson> rows, int since) {
    final out = <FollowListPerson>[];
    for (final row in rows) {
      final id = row.id;
      if (_gone.contains(id) || out.any((p) => p.id == id)) continue;
      final read = tab == MnFollowTab.following ? true : row.viewerFollows;
      if ((_touched[id] ?? 0) > since) {
        out.add(row.withFollows(_follows[id] ?? read));
        continue;
      }
      // The read is newer than anything heard about them.
      if (tab == MnFollowTab.following) _connected.remove(id);
      if (tab == MnFollowTab.followers) _leftReader.remove(id);
      _follows[id] = read;
      for (final other in _lists.values) {
        if (other.tab != tab) other._replace(id, (p) => p.withFollows(read));
      }
      out.add(row.withFollows(read));
    }
    return out;
  }

  /// A first page's `total` ([read], asked at [since]): the API counted every row it sent, so a row changed since
  /// it was asked that no longer belongs in the list (unfollowed, connected, no longer following) comes off it.
  int _countOf(MnFollowTab tab, List<FollowListPerson> rows, int read, int since) {
    var total = read;
    for (final row in rows) {
      if ((_touched[row.id] ?? 0) > since && !_counted(tab, row)) total--;
    }
    return total < 0 ? 0 : total;
  }

  // --- What the count holds -------------------------------------------------------------------------------------------

  /// Whether [person], drawn on [tab]'s list, is still in the API's list (and so in its count): on Following, a
  /// person the reader follows who is not their connection; on Followers, anyone still following them.
  bool _counted(MnFollowTab tab, FollowListPerson person) => switch (tab) {
    MnFollowTab.following => person.viewerFollows && !_connected.contains(person.id),
    MnFollowTab.followers => !_leftReader.contains(person.id),
  };

  Map<MnFollowTab, bool> _countedNow(String id) => {
    for (final list in _lists.values) list.tab: list._rows.any((p) => p.id == id && _counted(list.tab, p)),
  };

  /// Applies [mutate], a change about [userId], and moves each list's count by what it changed for the rows drawn.
  /// The count of someone not drawn is not known, so it stays.
  void _change(String userId, void Function() mutate) {
    if (_disposed || userId.isEmpty) return;
    _seq++;
    _touched[userId] = _seq;
    final before = _countedNow(userId);
    mutate();
    final after = _countedNow(userId);
    for (final list in _lists.values) {
      final delta = (after[list.tab]! ? 1 : 0) - (before[list.tab]! ? 1 : 0);
      if (delta == 0) continue;
      final total = list._total;
      if (total != null) list._total = total + delta < 0 ? 0 : total + delta;
    }
    _notify();
  }

  void _setFollows(String userId, bool follows) {
    _follows[userId] = follows;
    for (final list in _lists.values) {
      list._replace(userId, (p) => p.viewerFollows == follows ? p : p.withFollows(follows));
    }
  }

  /// Takes [userId] off both lists for the visit.
  void _drop(String userId) => _change(userId, () {
    _gone.add(userId);
    for (final list in _lists.values) {
      if (list._has(userId)) list._rows = List.unmodifiable(list._rows.where((p) => p.id != userId));
    }
  });

  void _onNetwork(NetworkChange change) {
    final id = change.userId;
    switch (change.kind) {
      case NetworkChangeKind.accepted:
        // Connected: no longer outside the reader's connections, and following the reader. FollowEvents says the
        // reader follows them.
        _change(id, () {
          _connected.add(id);
          _leftReader.remove(id);
        });
      case NetworkChangeKind.removed:
        // Neither follows the other now; FollowEvents says the reader's half.
        _change(id, () {
          _connected.remove(id);
          _leftReader.add(id);
        });
      case NetworkChangeKind.invited:
      case NetworkChangeKind.withdrawn:
      case NetworkChangeKind.ignored:
      case NetworkChangeKind.dismissed:
        break;
    }
  }

  // --- Follow and unfollow ---------------------------------------------------------------------------------------------

  /// Follows [userId] at once (a Follow pill); null, or the sentence to show.
  Future<String?> follow(String userId) => _toggle(userId, true);

  /// Unfollows [userId], once the reader confirmed; null, or the sentence to show.
  Future<String?> unfollow(String userId) => _toggle(userId, false);

  Future<String?> _toggle(String userId, bool next) async {
    final repository = _repository;
    if (repository == null) return mnFailedSentence;
    if (_disposed || _busy.contains(userId)) return null;
    final was = _follows[userId] ?? !next;
    _busy.add(userId);
    _change(userId, () => _setFollows(userId, next));
    try {
      final state = next ? await repository.follow(userId) : await repository.unfollow(userId);
      if (state.viewerFollows != next) _change(userId, () => _setFollows(userId, state.viewerFollows));
      return null;
    } catch (e) {
      if (e is ApiError && e.statusCode == 404) {
        // They went private or blocked the reader: the API hides them from now on.
        _drop(userId);
        return null;
      }
      _change(userId, () => _setFollows(userId, was));
      return _sentence(e);
    } finally {
      _busy.remove(userId);
      _notify();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    for (final s in _subscriptions) {
      unawaited(s.cancel());
    }
    super.dispose();
  }
}
