import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../../core/api/api_error.dart';
import '../../../account/members/block_events.dart';
import '../../connections/connection_models.dart';
import '../../connections/connections_repository.dart';
import '../../network_events.dart';
import '../my_network_controller.dart';
import '../my_network_words.dart' show mnFailedSentence;

/// The reader's own Connections (NETWORK.md D7; the website's `ConnectionsPanel`, `GET /network/connections`): the
/// rows, 20 to a page, read as the list nears its end; the order (recently added, first name, last name) and a name
/// search, both of which read the list again from its first page with the old rows dimmed until the answer comes;
/// Remove connection; and every change made elsewhere in the app, heard through [NetworkEvents] and [BlockEvents],
/// applied in place with no read.
///
/// The order is kept for the visit ([visitSort], web_behaviour.md §15.20), not in the address.
class MnConnectionsController extends ChangeNotifier {
  MnConnectionsController({
    required ConnectionsRepository repository,
    MyNetworkController? network,
    MnConnectionSort? sort,
    DateTime Function()? clock,
  }) : _repository = repository,
       _network = network,
       _sort = sort ?? visitSort,
       _clock = clock ?? DateTime.now {
    _subscriptions = [
      NetworkEvents.stream.listen(_onNetwork),
      BlockEvents.stream.listen((change) {
        if (change.blocked) _drop(change.memberId, countUnseen: false);
      }),
    ];
  }

  /// The order the reader last chose, for the rest of the visit (the app's run).
  static MnConnectionSort visitSort = MnConnectionSort.recent;

  final ConnectionsRepository _repository;
  final MyNetworkController? _network;
  final DateTime Function() _clock;
  late final List<StreamSubscription<Object?>> _subscriptions;
  bool _disposed = false;

  MnConnectionSort _sort;
  String _search = '';
  List<ConnectionPerson> _rows = const [];
  int? _total;
  int _page = 0;
  bool _hasNext = false;
  bool _loading = false;
  bool _failed = false;
  bool _reloading = false;
  bool _loadingMore = false;
  bool _moreFailed = false;
  final Set<String> _removing = {};

  /// Every first-page read (load, a new order or search, a refresh) starts a new one; an older answer is dropped.
  int _generation = 0;

  /// Rows removed since the last page was read: each moved the API's later rows up by one, so before the next page
  /// the last one is read again (else the person who moved up from the next page into it would be skipped).
  int _shifted = 0;

  /// The rows drawn, in the list's order; a person appears once.
  List<ConnectionPerson> get rows => _rows;

  /// How many the list holds (`meta.total`), less the removals since; null before the first answer.
  int? get total => _total;

  /// What the header line counts: the list's own figure once read, else the summary's while the first page is on its
  /// way (as the website). Null while neither is known.
  int? get headerCount => _total ?? _network?.summary?.connections;

  MnConnectionSort get sort => _sort;

  /// The name search the rows answer ('' for none).
  String get search => _search;

  /// The first page is on its way and nothing is drawn.
  bool get loading => _loading;

  /// The first page could not be read and nothing is drawn: say so, with Try again ([load]).
  bool get failed => _failed;

  /// A new order or search (or a refresh) is on its way; the rows drawn are the old answer's (drawn dimmed).
  bool get reloading => _reloading;

  bool get hasNext => _hasNext;
  bool get loadingMore => _loadingMore;

  /// The last next page could not be read; [loadMore] tries it again.
  bool get moreFailed => _moreFailed;

  /// Whether the list has been read at least once.
  bool get loaded => _page > 0;

  bool isRemoving(String userId) => _removing.contains(userId);

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  static String _sentence(Object e) {
    final error = ApiError.from(e);
    return error.message.trim().isEmpty ? mnFailedSentence : error.message;
  }

  /// Reads the first page (the page's first open, and Try again after a failure).
  Future<void> load() async {
    await _readFirst(keep: false);
  }

  /// Pull to refresh: the rows stay until the answer; null, or the sentence to show when it failed.
  Future<String?> refresh() => _readFirst(keep: true, sameQuery: true);

  /// Lists in [sort] from the first page again.
  void setSort(MnConnectionSort sort) {
    visitSort = sort;
    if (sort == _sort) return;
    _sort = sort;
    unawaited(_readFirst(keep: true));
  }

  /// Lists the connections whose first or last name holds every word of [text] (the API keeps four), from the first
  /// page again; '' lists everyone.
  void setSearch(String text) {
    final words = text.trim();
    if (words == _search) return;
    _search = words;
    unawaited(_readFirst(keep: true));
  }

  Future<String?> _readFirst({required bool keep, bool sameQuery = false}) async {
    if (_disposed) return null;
    final generation = ++_generation;
    final drawn = keep && _rows.isNotEmpty;
    _loading = !drawn;
    _reloading = drawn;
    _failed = false;
    _loadingMore = false;
    _moreFailed = false;
    _notify();
    PeoplePage<ConnectionPerson> page;
    try {
      page = await _repository.myConnections(search: _search, sort: _sort);
    } catch (e) {
      if (_disposed || generation != _generation) return null;
      _loading = false;
      _reloading = false;
      if (!(drawn && sameQuery)) {
        // The rows drawn answered another order or search: they are not this list.
        _rows = const [];
        _total = null;
        _page = 0;
        _hasNext = false;
        _failed = true;
      }
      _notify();
      return _sentence(e);
    }
    if (_disposed || generation != _generation) return null;
    _rows = List.unmodifiable(_unique(page.rows));
    _total = page.total;
    _page = 1;
    _hasNext = page.hasNext;
    _shifted = 0;
    _loading = false;
    _reloading = false;
    _failed = false;
    _notify();
    return null;
  }

  /// The next page, when the list's foot comes near; again after a failure. One at a time; never while a first page
  /// is on its way.
  Future<void> loadMore() async {
    if (_disposed || _loading || _reloading || _loadingMore || !_hasNext || _page == 0) return;
    final generation = _generation;
    final again = _shifted > 0;
    final asked = again ? _page : _page + 1;
    _loadingMore = true;
    _moreFailed = false;
    _notify();
    try {
      final page = await _repository.myConnections(search: _search, sort: _sort, page: asked);
      if (_disposed || generation != _generation) return;
      if (again) {
        _shifted = 0;
      } else {
        _page = asked;
      }
      _rows = List.unmodifiable([..._rows, ..._unique(page.rows, skip: _rows)]);
      _total = page.total;
      _hasNext = page.hasNext;
    } catch (_) {
      if (_disposed || generation != _generation) return;
      _moreFailed = true;
    } finally {
      if (!_disposed && generation == _generation) {
        _loadingMore = false;
        _notify();
      }
    }
  }

  static List<ConnectionPerson> _unique(List<ConnectionPerson> rows, {List<ConnectionPerson> skip = const []}) {
    final seen = {for (final r in skip) r.id};
    return [
      for (final r in rows)
        if (seen.add(r.id)) r,
    ];
  }

  /// Ends the connection with [person] (asked first by the screen). The row leaves once the API agrees (the
  /// repository tells [NetworkEvents], which this controller hears with everyone else). Null on success, else the
  /// sentence to show; a 404 (no longer connected) takes the row away too.
  Future<String?> remove(ConnectionPerson person) async {
    final id = person.id;
    if (_disposed || _removing.contains(id)) return null;
    _removing.add(id);
    _notify();
    try {
      await _repository.removeConnection(id);
      return null;
    } catch (e) {
      final error = ApiError.from(e);
      if (error.statusCode == 404) {
        // Not connected any more (removed on another device, or by them): the row was out of date.
        _drop(id, countUnseen: false);
        unawaited(_network?.refreshSummary(force: true));
      }
      return _sentence(e);
    } finally {
      _removing.remove(id);
      _notify();
    }
  }

  void _onNetwork(NetworkChange change) {
    if (_disposed || change.userId.isEmpty) return;
    switch (change.kind) {
      case NetworkChangeKind.removed:
        _drop(change.userId, countUnseen: true);
      case NetworkChangeKind.accepted:
        _added(change.userId);
      case NetworkChangeKind.invited:
      case NetworkChangeKind.withdrawn:
      case NetworkChangeKind.ignored:
      case NetworkChangeKind.dismissed:
        break;
    }
  }

  /// [userId] is no longer a connection: their row leaves. [countUnseen]: they were a connection the rows have not
  /// reached yet, which the count drops too (only when no search narrows the list, where they may not be in it).
  void _drop(String userId, {required bool countUnseen}) {
    if (_disposed) return;
    final at = _rows.indexWhere((r) => r.id == userId);
    final total = _total;
    if (at >= 0) {
      _rows = List.unmodifiable([..._rows]..removeAt(at));
      _shifted++;
      if (total != null && total > 0) _total = total - 1;
    } else if (countUnseen && _search.isEmpty && total != null && total > 0) {
      _total = total - 1;
    } else {
      return;
    }
    _notify();
  }

  /// [userId] became a connection somewhere else in the app: counted, and drawn at the top when the list is in the
  /// order it would stand in (recently added, no search) and the app already knows who they are (an invitation on
  /// the My Network tab). Anyone else appears on the next read.
  void _added(String userId) {
    if (_disposed || _page == 0 || _search.isNotEmpty || _rows.any((r) => r.id == userId)) return;
    final total = _total;
    if (total != null) _total = total + 1;
    if (_sort == MnConnectionSort.recent) {
      ConnectionPerson? known;
      for (final invitation in _network?.invitationsPreview ?? const <ConnectionInvitation>[]) {
        if (invitation.person.id == userId) known = invitation.person;
      }
      if (known != null) _rows = List.unmodifiable([_connectedNow(known), ..._rows]);
    }
    _notify();
  }

  ConnectionPerson _connectedNow(ConnectionPerson p) => ConnectionPerson(
    id: p.id,
    firstName: p.firstName,
    lastName: p.lastName,
    profileSlug: p.profileSlug,
    avatarUrl: p.avatarUrl,
    headline: p.headline,
    company: p.company,
    coverImage: p.coverImage,
    nextRole: p.nextRole,
    connectedAt: _clock(),
  );

  @override
  void dispose() {
    _disposed = true;
    for (final s in _subscriptions) {
      unawaited(s.cancel());
    }
    super.dispose();
  }
}
