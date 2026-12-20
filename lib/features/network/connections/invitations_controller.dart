import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/api/api_error.dart';
import '../../account/members/block_events.dart';
import '../my_network/my_network_controller.dart' show MnTileState, MyNetworkController;
import '../network_events.dart';
import 'connection_models.dart';
import 'connection_words.dart';
import 'connections_repository.dart';

/// One tab of the Invitation manager: its rows, a page at a time.
class _Tab {
  List<ConnectionInvitation> rows = const [];
  int total = 0;
  int page = 0;
  bool hasNext = false;
  bool started = false;
  bool loading = false;
  bool more = false;
  bool failed = false;

  /// The last read of the next page failed: it is not asked for again until the reader scrolls, pulls or presses
  /// Try again.
  bool moreFailed = false;

  /// Something changed it elsewhere (an invitation sent from a suggestion): read again the next time it shows.
  bool stale = false;
  int generation = 0;
}

/// The Invitation manager's state (the website's `ManageInvitations`, LinkedIn's Invitation manager, NETWORK.md D6):
/// Received and Sent, each read the first time it is shown and kept, a page at a time ([NetworkLimits.pageSize]); the
/// answers; every invitation accepted on this visit kept where it stood, saying so, with Message as the next step
/// (`useKeptAccepted`), whatever a re-read says; and, under Received, "Suggestions for you" (the website's
/// `SuggestionsForYou`, LinkedIn's n19): up to [suggestionRows] of the first page of People you may know, read once,
/// each with a Connect that sends at once with no note (D5). Each answer gives back the sentence to show.
///
/// The repository tells [NetworkEvents] after every answer the API accepts, so the My Network tab's badge and its
/// invitations preview follow an Accept or Ignore here at once. This controller hears the same events, so an answer
/// given elsewhere (the landing's preview, a member page, Home) moves its rows too, with no read; [BlockEvents] take a
/// blocked member off every list.
class InvitationsController extends ChangeNotifier {
  InvitationsController({
    required ConnectionsRepository repository,
    InvitationDirection direction = InvitationDirection.received,
    this.withSuggestions = true,
  }) : _repository = repository,
       _direction = direction {
    _subscriptions = [
      NetworkEvents.stream.listen(_onNetwork),
      BlockEvents.stream.listen((change) {
        if (change.blocked) _blocked(change.memberId);
      }),
    ];
  }

  final ConnectionsRepository _repository;

  /// Whether Received carries "Suggestions for you" under its list.
  final bool withSuggestions;

  /// How many suggestions Received lists at most (the website's 20 of its first 24).
  static const suggestionRows = 20;

  late final List<StreamSubscription<Object?>> _subscriptions;

  InvitationDirection _direction;
  final Map<InvitationDirection, _Tab> _tabs = {for (final d in InvitationDirection.values) d: _Tab()};
  final List<({ConnectionInvitation invitation, int at})> _accepted = [];
  final Set<String> _busy = {};
  bool _disposed = false;

  _Tab get _tab => _tabs[_direction]!;

  InvitationDirection get direction => _direction;

  /// How many are waiting (or open) on the open tab: the API's own count.
  int get total => _tab.total;
  bool get hasNext => _tab.hasNext;

  /// The open tab is being read for the first time (or again after a failure).
  bool get loading => _tab.loading || !_tab.started;
  bool get loadingMore => _tab.more;
  bool get failed => _tab.failed;

  /// The open tab's next page could not be read; [retryMore] (a scroll by the reader, or Try again) lets [loadMore]
  /// try again.
  bool get moreFailed => _tab.moreFailed;

  /// An answer to this invitation is on its way: both its buttons wait.
  bool isBusy(String id) => _busy.contains(id);

  /// The open tab's rows: the list as the API has it, with the invitations accepted on this visit kept where they
  /// stood.
  List<ConnectionInvitation> get rows {
    final list = [..._tab.rows];
    if (_direction == InvitationDirection.received) {
      for (final kept in _accepted) {
        if (!list.any((r) => r.id == kept.invitation.id)) {
          list.insert(kept.at.clamp(0, list.length), kept.invitation);
        }
      }
    }
    return list;
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  /// Reads the open tab's first page.
  Future<void> load() async {
    final tab = _tab;
    final direction = _direction;
    final generation = ++tab.generation;
    tab
      ..started = true
      ..loading = true
      ..failed = false
      ..moreFailed = false
      ..stale = false;
    _notify();
    try {
      final page = await _repository.invitations(direction);
      if (generation != tab.generation) return;
      tab
        ..rows = page.rows
        ..total = page.total
        ..page = page.page
        ..hasNext = page.hasNext;
    } catch (_) {
      if (generation != tab.generation) return;
      tab.failed = true;
    }
    tab.loading = false;
    _notify();
  }

  /// Received or Sent: the other tab, read the first time it is shown (and again when something changed it since).
  Future<void> setDirection(InvitationDirection next) async {
    if (next == _direction) return;
    _direction = next;
    _notify();
    if (!_tab.started || _tab.failed) return load();
    if (_tab.stale) return refresh();
  }

  /// The open tab's next page, as the list nears its end. Once a read of it has failed it waits for [retryMore], so a
  /// page that keeps failing (offline, or past the API's limit) is not asked for again on every frame.
  Future<void> loadMore() async {
    final tab = _tab;
    final direction = _direction;
    if (!tab.hasNext || tab.more || tab.loading || tab.moreFailed) return;
    final generation = tab.generation;
    tab.more = true;
    _notify();
    try {
      final page = await _repository.invitations(direction, page: tab.page + 1);
      if (generation == tab.generation) {
        final seen = {for (final r in tab.rows) r.id};
        tab
          ..rows = [...tab.rows, ...page.rows.where((r) => !seen.contains(r.id))]
          ..page = page.page
          ..hasNext = page.hasNext
          ..total = page.total;
      }
    } catch (_) {
      // Quiet until the reader scrolls again, pulls, or presses Try again.
      if (generation == tab.generation) tab.moreFailed = true;
    }
    tab.more = false;
    _notify();
  }

  /// The reader scrolled (or pressed Try again under the list): a next page that failed may be asked for once more.
  void retryMore() => _tab.moreFailed = false;

  /// The open tab read again without a wait, every page loaded so far, as the website's list follows the bell (an
  /// invitation withdrawn by its sender, a new one arriving). A failure keeps what is drawn.
  Future<void> refresh() async {
    final tab = _tab;
    final direction = _direction;
    if (tab.loading) return;
    if (!tab.started || tab.failed) return load();
    tab
      ..moreFailed = false
      ..stale = false;
    final generation = tab.generation;
    final pages = tab.page < 1 ? 1 : tab.page;
    try {
      final rows = <ConnectionInvitation>[];
      var total = tab.total;
      var hasNext = false;
      var last = 1;
      for (var p = 1; p <= pages; p++) {
        final page = await _repository.invitations(direction, page: p);
        final seen = {for (final r in rows) r.id};
        rows.addAll(page.rows.where((r) => !seen.contains(r.id)));
        total = page.total;
        hasNext = page.hasNext;
        last = page.page;
        if (!page.hasNext) break;
      }
      if (generation != tab.generation) return;
      tab
        ..rows = rows
        ..total = total
        ..hasNext = hasNext
        ..page = last;
      _notify();
    } catch (_) {
      // Keep the list on screen.
    }
  }

  // --- The answers -----------------------------------------------------------------------------------------------------

  /// The codes that mean the invitation was settled somewhere else.
  static const _settled = {'NETWORK.INVITATION_CLOSED', 'NETWORK.ALREADY_CONNECTED'};

  Future<String?> _answer(ConnectionInvitation invitation, Future<String> Function() body) async {
    if (_busy.contains(invitation.id)) return null;
    _busy.add(invitation.id);
    _notify();
    try {
      return await body();
    } on ApiError catch (e) {
      // Answered or withdrawn elsewhere: the row goes, the tab's badge is read again (the API refused, so nobody was
      // told), and the list says what is left after a read.
      if (_settled.contains(e.code) || e.statusCode == 404) {
        _drop(invitation.direction, invitation.id);
        MyNetworkController.current?.noteNetworkNotice();
      }
      await refresh();
      return e.message.trim().isEmpty ? failedSentence : e.message;
    } catch (_) {
      return failedSentence;
    } finally {
      _busy.remove(invitation.id);
      _notify();
    }
  }

  /// Takes the invitation [id] off [direction]'s list, and one off its count when it was there.
  void _drop(InvitationDirection direction, String id) {
    final tab = _tabs[direction]!;
    final had = tab.rows.length;
    tab.rows = [
      for (final r in tab.rows)
        if (r.id != id) r,
    ];
    if (tab.rows.length < had && tab.total > 0) tab.total -= 1;
  }

  /// Keeps [invitation] where it stood on Received, accepted. Done once, whoever says it first: this controller's
  /// Accept, or the event the repository tells while it runs.
  void _keepAccepted(ConnectionInvitation invitation) {
    if (_accepted.any((k) => k.invitation.id == invitation.id)) return;
    final at = _tabs[InvitationDirection.received]!.rows.indexWhere((r) => r.id == invitation.id);
    _accepted.add((invitation: invitation.asAccepted(), at: at < 0 ? 0 : at));
    _drop(InvitationDirection.received, invitation.id);
  }

  /// Accept: the row stays, saying "You and Asha are now connected", with Message. The toast is the website's.
  Future<String?> accept(ConnectionInvitation invitation) => _answer(invitation, () async {
    await _repository.accept(invitation.id);
    _keepAccepted(invitation);
    return nowConnectedToast(invitation.person.fullName);
  });

  /// Ignore: the row goes; the sender is never told.
  Future<String?> ignore(ConnectionInvitation invitation) => _answer(invitation, () async {
    await _repository.ignore(invitation.id);
    _drop(InvitationDirection.received, invitation.id);
    return ignoredToast;
  });

  /// Withdraw (after the reader confirmed): the row goes, with the days before they may be invited again.
  Future<String?> withdraw(ConnectionInvitation invitation) => _answer(invitation, () async {
    final days = await _repository.withdraw(invitation.id);
    _drop(InvitationDirection.sent, invitation.id);
    return withdrawnToast(invitation.person.fullName, days);
  });

  // --- Suggestions for you (under Received) ------------------------------------------------------------------------------

  List<MnSuggestion> _suggestions = const [];
  final Set<String> _closed = {};
  bool _suggestionsStarted = false;
  bool _suggestionsRead = false;
  final Map<String, MnTileState> _tiles = {};
  final Map<String, String> _tileInvitations = {};
  final Set<String> _tileBusy = {};

  /// The people under Received: the first page of People you may know as it was when it was read, less anyone
  /// dismissed or blocked since; people invited stay, saying Pending. Empty while unread, on a failure (the website
  /// draws nothing then) or when there is nobody.
  List<MnSuggestion> get suggestions => [
    for (final s in _suggestions)
      if (!_closed.contains(s.id)) s,
  ];

  /// The suggestions have been read (whatever they held).
  bool get suggestionsRead => _suggestionsRead;

  /// Reads them, once per visit; the screen asks when Received's list has ended. A failure draws nothing.
  Future<void> loadSuggestions() async {
    if (!withSuggestions || _suggestionsStarted || _disposed) return;
    _suggestionsStarted = true;
    try {
      final page = await _repository.suggestions();
      if (_disposed) return;
      _suggestions = page.people.take(suggestionRows).toList();
    } catch (_) {
      _suggestions = const [];
    }
    _suggestionsRead = true;
    _notify();
  }

  /// A suggestion's pill.
  MnTileState tileStateOf(String userId) => _tiles[userId] ?? MnTileState.connect;

  /// A step for [userId] is on its way: their pill waits.
  bool isSuggestionBusy(String userId) => _tileBusy.contains(userId);

  /// Connect on a suggestion: sent at once with no note (D5), Pending from the press (Connected when they had invited
  /// the reader). Null on success, else the API's sentence, and the pill says Connect again.
  Future<String?> connect(String userId) async {
    if (_disposed || _tileBusy.contains(userId) || tileStateOf(userId) != MnTileState.connect) return null;
    _tileBusy.add(userId);
    _tiles[userId] = MnTileState.pending;
    _notify();
    try {
      final result = await _repository.invite(userId);
      if (result.outcome == InviteOutcome.connected) {
        _tiles[userId] = MnTileState.connected;
      } else {
        _tiles[userId] = MnTileState.pending;
        final id = result.relation?.invitationId ?? NetworkEvents.invitationWith(userId);
        if (id != null) _tileInvitations[userId] = id;
      }
      return null;
    } on ApiError catch (e) {
      switch (e.code) {
        case 'NETWORK.ALREADY_INVITED':
          // The row was stale: it waits already.
          _tiles[userId] = MnTileState.pending;
          return null;
        case 'NETWORK.ALREADY_CONNECTED':
          _tiles[userId] = MnTileState.connected;
          return null;
      }
      _tiles.remove(userId);
      return e.message.trim().isEmpty ? failedSentence : e.message;
    } catch (_) {
      _tiles.remove(userId);
      return failedSentence;
    } finally {
      _tileBusy.remove(userId);
      _notify();
    }
  }

  /// Pending pressed and the reader confirmed: the invitation is withdrawn and the pill says Connect again (they
  /// cannot be invited for 21 days). Null on success, else the sentence to show.
  Future<String?> withdrawSuggestion(String userId) async {
    if (_disposed || _tileBusy.contains(userId)) return null;
    _tileBusy.add(userId);
    _notify();
    try {
      var id = _tileInvitations[userId] ?? NetworkEvents.invitationWith(userId);
      if (id == null) {
        final relation = await _repository.relation(userId);
        id = relation?.state == LinkState.invitedByMe ? relation?.invitationId : null;
      }
      if (id == null) return failedSentence;
      await _repository.withdraw(id);
      _tiles.remove(userId);
      _tileInvitations.remove(userId);
      return null;
    } on ApiError catch (e) {
      if (e.code == 'NETWORK.INVITATION_CLOSED') {
        // Answered meanwhile: the pill shows what is true now.
        try {
          final relation = await _repository.relation(userId);
          if (relation?.state == LinkState.connected) {
            _tiles[userId] = MnTileState.connected;
          } else if (relation?.state != LinkState.invitedByMe) {
            _tiles.remove(userId);
          }
        } catch (_) {
          // Keep the pill as it is.
        }
      }
      return e.message.trim().isEmpty ? failedSentence : e.message;
    } catch (_) {
      return failedSentence;
    } finally {
      _tileBusy.remove(userId);
      _notify();
    }
  }

  // --- What happened elsewhere (and here) --------------------------------------------------------------------------------

  ConnectionInvitation? _find(InvitationDirection direction, String? invitationId, String userId) {
    for (final r in _tabs[direction]!.rows) {
      if ((invitationId != null && r.id == invitationId) || (userId.isNotEmpty && r.person.id == userId)) return r;
    }
    return null;
  }

  bool _suggested(String userId) => userId.isNotEmpty && _suggestions.any((s) => s.id == userId);

  void _onNetwork(NetworkChange change) {
    if (_disposed) return;
    final userId = change.userId;
    final sent = _tabs[InvitationDirection.sent]!;
    switch (change.kind) {
      case NetworkChangeKind.invited:
        if (_suggested(userId)) {
          _tiles[userId] = MnTileState.pending;
          final id = change.invitationId;
          if (id != null) _tileInvitations[userId] = id;
        }
        // A new invitation the Sent list has not read: read again when it shows (now, if it is showing).
        if (sent.started) {
          sent.stale = true;
          if (_direction == InvitationDirection.sent) unawaited(refresh());
        }
      case NetworkChangeKind.withdrawn:
        final row = _find(InvitationDirection.sent, change.invitationId, userId);
        if (row != null) _drop(InvitationDirection.sent, row.id);
        if (userId.isNotEmpty) {
          _tiles.remove(userId);
          _tileInvitations.remove(userId);
        }
      case NetworkChangeKind.accepted:
        final row = _find(InvitationDirection.received, change.invitationId, userId);
        if (row != null) _keepAccepted(row);
        if (_suggested(userId)) _tiles[userId] = MnTileState.connected;
      case NetworkChangeKind.ignored:
        final row = _find(InvitationDirection.received, change.invitationId, userId);
        if (row != null) _drop(InvitationDirection.received, row.id);
      case NetworkChangeKind.removed:
        // "You and Asha are now connected" is no longer true.
        _accepted.removeWhere((k) => k.invitation.person.id == userId);
        _tiles.remove(userId);
      case NetworkChangeKind.dismissed:
        if (userId.isNotEmpty) _closed.add(userId);
    }
    _notify();
  }

  void _blocked(String userId) {
    if (_disposed || userId.isEmpty) return;
    for (final direction in InvitationDirection.values) {
      for (final r in [..._tabs[direction]!.rows]) {
        if (r.person.id == userId) _drop(direction, r.id);
      }
    }
    _accepted.removeWhere((k) => k.invitation.person.id == userId);
    _closed.add(userId);
    _notify();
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
