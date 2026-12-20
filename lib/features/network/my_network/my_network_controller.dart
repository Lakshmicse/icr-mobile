import 'dart:async';
import 'dart:collection';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import '../../../core/api/api_error.dart';
import '../../account/members/block_events.dart';
import '../../forum/follow_events.dart';
import '../connections/connection_models.dart';
import '../connections/connections_repository.dart';
import '../network_events.dart';
import 'my_network_words.dart';

/// A suggestion card's pill, as the website's `SuggestionConnectButton` follows it: Connect, then Pending (press to
/// withdraw, after the question), or Connected when they had already invited the reader.
enum MnTileState { connect, pending, connected }

/// What [mnGroupSuggestions] cut from the first page: the sections, then everyone else.
typedef MnSuggestionGroups = ({
  List<({MnSuggestionCohort cohort, List<MnSuggestion> people})> sections,
  List<MnSuggestion> rest,
});

/// The website's rule (`suggestionGroups.ts`, `groupSuggestions`): the first page of People you may know cut into at
/// most [maxSections] sections, each the people one named company, school or chapter/council explains, or the people
/// met through shared connections, in the order each first appears; a group is a section only when it has [row] or
/// more people. Everyone no section holds goes to the rest, in the API's order. Pure, for the controller and its
/// tests.
MnSuggestionGroups mnGroupSuggestions(
  List<MnSuggestion> people, {
  int row = MnLimits.minSection,
  int maxSections = MnLimits.maxSections,
}) {
  final candidates = <String, ({MnSuggestionCohort cohort, List<MnSuggestion> people})>{};
  for (final person in people) {
    final cohort = person.reason.cohort;
    if (cohort == null) continue;
    candidates.putIfAbsent(cohort.key, () => (cohort: cohort, people: <MnSuggestion>[])).people.add(person);
  }
  final sections = <({MnSuggestionCohort cohort, List<MnSuggestion> people})>[];
  final inSection = <String>{};
  for (final group in candidates.values) {
    if (sections.length >= maxSections || group.people.length < row) continue;
    sections.add(group);
    inSection.addAll(group.people.map((p) => p.id));
  }
  return (
    sections: sections,
    rest: [
      for (final p in people)
        if (!inSection.contains(p.id)) p,
    ],
  );
}

/// One list of cards on the landing: its people (as placed, less those closed), and its paging.
abstract class _MnCards {
  _MnCards(this._closed);

  final Set<String> _closed;
  final List<MnSuggestion> _all = [];
  List<MnSuggestion>? _shown;

  int _nextPage = 1;
  bool _finished = false;
  bool _loading = false;
  bool _error = false;

  /// Pages in a row that added nobody (they were drawn already elsewhere): the next is asked at once, up to a few.
  int _idle = 0;

  /// The people drawn here, in order: each placed here first, less anyone dismissed or blocked.
  List<MnSuggestion> get people => _shown ??= UnmodifiableListView([
    for (final p in _all)
      if (!_closed.contains(p.id)) p,
  ]);

  /// More may come: a foot (and a spinner while [loading]) belongs under the cards.
  bool get hasMore => !_finished;

  /// A next page is on its way.
  bool get loading => _loading;

  /// The last next page failed; asking again retries it ("Try again").
  bool get error => _error;

  bool get _settled => _finished || _error;

  void _touch() => _shown = null;
}

/// A section of People you may know (`SectionCard`): the people one cohort explains, running on in place through
/// `GET /network/suggestions/cohort` a page at a time as its foot nears ([MyNetworkController.loadMoreSection]).
class MnSuggestionSection extends _MnCards {
  MnSuggestionSection._(this.cohort, super.closed) : title = mnSectionTitle(cohort);

  final MnSuggestionCohort cohort;

  /// The website's words: "People you may know from Facility Partners Ltd" or "… through your connections".
  final String title;

  MnSignal get signal => cohort.signal;

  /// The place; null for the shared connections' section.
  String? get name => cohort.name;

  String get key => cohort.key;

  @override
  String toString() => 'MnSuggestionSection($key, ${people.length})';
}

/// "Suggestions for you" (`SuggestionsGrid`): everyone no section holds, paging `GET /network/suggestions` once every
/// section has drawn everyone it stands for (the pages hold the sections' people too).
class MnSuggestionList extends _MnCards {
  MnSuggestionList._(super.closed) {
    _nextPage = 2;
  }

  final String title = mnSuggestionsForYou;
}

/// My Network's state for one signed-in session (NETWORK.md "Seams"; D4, D5, D10, D11): the summary and the tab's
/// badge, the landing's invitations preview, People you may know in the website's sections and "Suggestions for
/// you", and each card's Connect, Pending, withdraw and dismiss.
///
/// The website's rules, kept: the first page is cut into sections once ([mnGroupSuggestions]) and stands for the
/// visit; a person is drawn once, in the first list that took them; a section runs on through its cohort until the
/// API's last page; "Suggestions for you" runs on only once every section has (or failed); a page holding nobody new
/// ends it; one request at a time per list; nothing is read again after an action: a card changes in place.
///
/// Every change made anywhere in the app arrives through [NetworkEvents] (the repositories tell it once the API said
/// yes, this controller's own calls included), so the badge, the invitations and the cards follow a Connect on a
/// profile, an accept in the Invitation manager or a dismiss here alike. [FollowEvents] and [BlockEvents] are heard
/// too.
class MyNetworkController extends ChangeNotifier with WidgetsBindingObserver {
  MyNetworkController({
    required ConnectionsRepository repository,
    DateTime Function()? clock,
    this.summaryEvery = const Duration(minutes: 1),
  }) : _repository = repository,
       _clock = clock ?? DateTime.now {
    _rest = MnSuggestionList._(_closed);
    _subscriptions = [
      NetworkEvents.stream.listen(_onNetwork),
      FollowEvents.stream.listen((_) => _followsChanged()),
      BlockEvents.stream.listen((change) {
        if (change.blocked) _blocked(change.memberId);
      }),
    ];
  }

  final ConnectionsRepository _repository;
  final DateTime Function() _clock;

  /// The session's connections source, which the pages pushed from My Network read too (Connections, Following and
  /// followers), so a page and the controller never ask two different sources.
  ConnectionsRepository get repository => _repository;

  /// The summary is read again at most this often (on resume, on the tab opening), unless forced or stale.
  final Duration summaryEvery;

  /// The session's controller, for a screen outside its provider (a notification's handler, a route pushed beside
  /// the shell). Set by [start], cleared by [stop] and [dispose].
  static MyNetworkController? current;

  /// The controller above [context], else [current].
  static MyNetworkController? of(BuildContext context) => context.read<MyNetworkController?>() ?? current;

  late final List<StreamSubscription<Object?>> _subscriptions;
  bool _disposed = false;
  bool _observing = false;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  static String _sentence(Object e) => e is ApiError && e.message.trim().isNotEmpty ? e.message : mnFailedSentence;

  /// The API answered that the member is not there for the reader (404: "Member not found", or
  /// `NETWORK.NOT_CONNECTABLE` on an invitation): no longer active and public, or a block stands between the two.
  static bool _isGone(Object e) => e is ApiError && (e.statusCode == 404 || e.code == 'NETWORK.NOT_CONNECTABLE');

  // --- The summary and the badge ---------------------------------------------------------------------------------------

  MnNetworkSummary? _summary;
  final ValueNotifier<int> _badge = ValueNotifier<int>(0);
  DateTime? _summaryAt;
  Future<void>? _summaryRead;
  bool _summaryAgain = false;

  /// Local changes to the figures; a read that was on its way meanwhile is read again rather than believed.
  int _summaryEdits = 0;

  /// A follow changed the figures (Following, Followers) in a way the app cannot count: the next
  /// [refreshSummary] reads, however recent the last read.
  bool _summaryStale = false;

  /// `GET /network/summary` as last read, with the changes the app made since; null before the first answer.
  MnNetworkSummary? get summary => _summary;

  /// The received invitations still open: the My Network tab's red count (0 draws none).
  ValueListenable<int> get badge => _badge;

  void _setBadge(int n) {
    if (_disposed) return;
    _badge.value = n < 0 ? 0 : n;
  }

  /// Reads the summary: at most once per [summaryEvery] unless [force] (or a follow made it stale). One read at a
  /// time; a forced one asked while another runs reads again after it. A failure keeps the figures drawn. A page
  /// that shows the figures (Manage my network) calls it when it opens.
  Future<void> refreshSummary({bool force = false}) {
    if (_disposed) return Future<void>.value();
    final running = _summaryRead;
    if (running != null) {
      if (force) _summaryAgain = true;
      return running;
    }
    final at = _summaryAt;
    if (!force && !_summaryStale && at != null && _clock().difference(at) < summaryEvery) {
      return Future<void>.value();
    }
    return _summaryRead = _readSummary().whenComplete(() => _summaryRead = null);
  }

  Future<void> _readSummary() async {
    var rounds = 0;
    do {
      _summaryAgain = false;
      _summaryAt = _clock();
      final edits = _summaryEdits;
      MnNetworkSummary? read;
      try {
        read = await _repository.summary();
      } catch (_) {
        read = null;
      }
      if (_disposed) return;
      if (read != null) {
        if (edits != _summaryEdits) {
          // A change landed while the read was on its way: the answer may be from before it.
          _summaryAgain = true;
        } else {
          _summary = read;
          _summaryStale = false;
          _setBadge(read.invitationsReceived);
          _notify();
        }
      }
      rounds++;
    } while (_summaryAgain && rounds < 3);
  }

  /// A change the API agreed to, applied to the figures at once.
  void _edit({int received = 0, int sent = 0, int connections = 0, int left = 0}) {
    _summaryEdits++;
    final s = _summary;
    if (s != null) {
      _summary = s.copyWith(
        invitationsReceived: s.invitationsReceived + received,
        invitationsSent: s.invitationsSent + sent,
        connections: s.connections + connections,
        invitationsLeft: s.invitationsLeft + left,
      );
    }
    if (received != 0) _setBadge(_badge.value + received);
  }

  void _followsChanged() {
    if (!_disposed) _summaryStale = true;
  }

  /// A network notification arrived (an invitation, an acceptance): the badge and the invitations are read again.
  void noteNetworkNotice() {
    if (_disposed) return;
    unawaited(refreshSummary(force: true));
    if (_loaded || _invitationsRead) unawaited(_readInvitations());
  }

  /// The My Network tab came on screen: the landing is read the first time (or after a failure); after that the
  /// summary and the invitations under "Invites received" are read again, together, at most once a minute
  /// ([_refreshDue]).
  void tabShown() {
    if (_disposed) return;
    if (!_loaded && !_loading) {
      unawaited(load());
    } else {
      _refreshDue();
    }
  }

  /// The tab coming back on screen and the app coming back: the summary, at most once per [summaryEvery] (sooner
  /// after a follow), and, when that minute has passed, the received invitations too once the landing has read them.
  /// The two go together so the badge and the rows under "Invites received" never disagree: an invitation its sender
  /// withdrew, or that the reader answered on another device, leaves both (the API only takes its notice back).
  void _refreshDue() {
    final at = _summaryAt;
    final due = at == null || _clock().difference(at) >= summaryEvery;
    if (due && (_loaded || _invitationsRead)) unawaited(_readInvitations());
    unawaited(refreshSummary());
  }

  /// Reads the summary now and again when the app comes back (at most once a minute, with the landing's invitations
  /// once it has read them: [_refreshDue]); makes this [current]. A new session's controller first forgets the
  /// invitations the last session read ([NetworkEvents.clearSession]), before any read of its own can land.
  void start() {
    if (!identical(current, this)) NetworkEvents.clearSession();
    current = this;
    if (!_observing) {
      WidgetsBinding.instance.addObserver(this);
      _observing = true;
    }
    unawaited(refreshSummary(force: true));
  }

  /// Stops hearing the app come back. The session's own controller also forgets the session's invitations (a
  /// sign-out disposes it, which stops it). A controller already replaced leaves them: on a company switch the next
  /// session's controller starts before this one stops, so what is remembered by then is the new session's.
  void stop() {
    if (_observing) {
      WidgetsBinding.instance.removeObserver(this);
      _observing = false;
    }
    if (identical(current, this)) {
      current = null;
      NetworkEvents.clearSession();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && !_disposed) _refreshDue();
  }

  // --- The landing ------------------------------------------------------------------------------------------------------

  bool _loaded = false;
  bool _loading = false;
  bool _failed = false;

  /// First-page reads: only the newest one's answer is cut.
  int _readGeneration = 0;

  /// The cut the lists belong to: a page asked before the cards were cut again is dropped.
  int _generation = 0;
  Future<String?>? _firstRead;

  /// The first page has been read and cut: [sections] and [suggestionsForYou] hold it.
  bool get loaded => _loaded;

  /// The first page is being read and nothing is drawn yet.
  bool get loading => _loading;

  /// The first page could not be read and nothing is drawn: say so, with Try again ([load]).
  bool get failed => _failed;

  /// The first open of the tab: the summary (once a minute), the invitations and the first page of suggestions.
  /// Again after a failure; nothing when it is loaded or loading.
  Future<void> load() async {
    if (_loaded) return;
    final running = _firstRead;
    if (running != null) {
      await running;
      return;
    }
    unawaited(refreshSummary());
    unawaited(_readInvitations());
    await _readFirstPage();
  }

  /// Pull to refresh: everything read afresh, the cards cut again from a new first page. What is drawn stays until
  /// the new page arrives; null on success, else the sentence to show (the old cards stay).
  Future<String?> reload() async {
    unawaited(refreshSummary(force: true));
    unawaited(_readInvitations(fresh: true));
    return _readFirstPage();
  }

  Future<String?> _readFirstPage() {
    final read = _cutFirstPage();
    _firstRead = read;
    return read.whenComplete(() {
      if (identical(_firstRead, read)) _firstRead = null;
    });
  }

  Future<String?> _cutFirstPage() async {
    final generation = ++_readGeneration;
    if (!_loaded) {
      _loading = true;
      _failed = false;
      _notify();
    }
    try {
      final page = await _repository.suggestions();
      if (generation != _readGeneration || _disposed) return null;
      _cut(page);
      _loaded = true;
      _failed = false;
      _loading = false;
      _notify();
      return null;
    } catch (e) {
      if (generation != _readGeneration || _disposed) return null;
      _loading = false;
      if (!_loaded) _failed = true;
      _notify();
      return _sentence(e);
    }
  }

  // --- The invitations preview ----------------------------------------------------------------------------------------

  List<ConnectionInvitation> _invitations = [];
  final List<({ConnectionInvitation invitation, int at})> _kept = [];
  bool _invitationsRead = false;
  bool _invitationsLoading = false;
  bool _invitationsFailed = false;
  bool _invitationsAgain = false;
  int _invitationsGeneration = 0;
  final Set<String> _invitationBusy = {};

  /// The received invitations' first page as read, with those accepted on this visit kept where they stood.
  List<ConnectionInvitation> get _invitationRows {
    final rows = [..._invitations];
    for (final kept in _kept) {
      if (!rows.any((r) => r.id == kept.invitation.id)) rows.insert(kept.at.clamp(0, rows.length), kept.invitation);
    }
    return rows;
  }

  /// The landing's rows under "Invites received" (D4 b): the first three received, an accepted one kept in place
  /// (`accepted`: "You and Asha are now connected", with Message) until the landing is read again or that connection
  /// is removed.
  List<ConnectionInvitation> get invitationsPreview => _invitationRows.take(MnLimits.invitationsPreview).toList();

  /// How many invitations wait for the reader's answer (the badge's number).
  int get invitationsTotal => _badge.value;

  /// The received invitations are being read the first time.
  bool get invitationsLoading => _invitationsLoading && !_invitationsRead;

  /// They could not be read (the landing says so, with Try again: [retryInvitations]).
  bool get invitationsFailed => _invitationsFailed;

  /// An answer to this invitation is on its way: both its buttons wait.
  bool isInvitationBusy(String invitationId) => _invitationBusy.contains(invitationId);

  Future<void> retryInvitations() => _readInvitations();

  Future<void> _readInvitations({bool fresh = false}) async {
    if (_invitationsLoading) {
      _invitationsAgain = true;
      return;
    }
    final generation = ++_invitationsGeneration;
    _invitationsLoading = true;
    _invitationsFailed = false;
    _notify();
    try {
      final page = await _repository.invitations(InvitationDirection.received);
      if (generation != _invitationsGeneration || _disposed) return;
      _invitations = [...page.rows];
      if (fresh) _kept.clear();
      _invitationsRead = true;
      // The list's own count is as fresh as the summary's.
      final s = _summary;
      if (s != null) _summary = s.copyWith(invitationsReceived: page.total);
      _setBadge(page.total);
    } catch (_) {
      if (generation != _invitationsGeneration || _disposed) return;
      _invitationsFailed = !_invitationsRead;
    } finally {
      if (generation == _invitationsGeneration && !_disposed) {
        _invitationsLoading = false;
        _notify();
        if (_invitationsAgain) {
          _invitationsAgain = false;
          unawaited(_readInvitations());
        }
      }
    }
  }

  ConnectionInvitation? _receivedRow(String? invitationId, String userId) {
    for (final r in _invitations) {
      if ((invitationId != null && r.id == invitationId) || (userId.isNotEmpty && r.person.id == userId)) return r;
    }
    return null;
  }

  /// Accepts a received invitation (the landing's Accept): null on success, else the sentence to show. The row stays,
  /// accepted; the badge goes down at once.
  Future<String?> accept(String invitationId) => _answer(invitationId, () => _repository.accept(invitationId));

  /// Ignores one (the landing's Ignore): the row goes, the badge goes down at once.
  Future<String?> ignore(String invitationId) => _answer(invitationId, () => _repository.ignore(invitationId));

  Future<String?> _answer(String invitationId, Future<Object?> Function() call) async {
    if (_invitationBusy.contains(invitationId)) return null;
    _invitationBusy.add(invitationId);
    _notify();
    try {
      // The repository tells NetworkEvents, which moves the row and the badge (_onNetwork).
      await call();
      return null;
    } catch (e) {
      if (e is ApiError && (e.code == 'NETWORK.INVITATION_CLOSED' || e.statusCode == 404)) {
        // Answered or withdrawn elsewhere: the row goes and the count is read again (web_behaviour.md §15.12).
        _invitations.removeWhere((r) => r.id == invitationId);
        unawaited(refreshSummary(force: true));
      }
      return _sentence(e);
    } finally {
      _invitationBusy.remove(invitationId);
      _notify();
    }
  }

  // --- People you may know ----------------------------------------------------------------------------------------------

  final Set<String> _closed = {};
  List<MnSuggestionSection> _sections = const [];
  late MnSuggestionList _rest;

  /// Which list each person was placed in (`place`): nobody moves once drawn, nobody is drawn twice.
  final Map<String, _MnCards> _owner = {};

  /// The ids of every page of "Suggestions for you" read so far (a page holding nobody new ends the list).
  final Set<String> _seenPages = {};

  /// "Suggestions for you" was asked to run on while a section had not finished: it does once they have.
  bool _wantRest = false;

  final Map<String, MnTileState> _tiles = {};
  final Map<String, String> _tileInvitations = {};
  final Set<String> _busy = {};

  /// The sections (0 to 3), in the order the first page gave them.
  List<MnSuggestionSection> get sections => List.unmodifiable(_sections);

  /// "Suggestions for you".
  MnSuggestionList get suggestionsForYou => _rest;

  /// Every section has drawn everyone it stands for (or failed): "Suggestions for you" may run on.
  bool get suggestionsReady => _sections.every((s) => s._settled);

  void _cut(MnSuggestionPage page) {
    final groups = mnGroupSuggestions(page.people);
    _generation++;
    _owner.clear();
    _seenPages
      ..clear()
      ..addAll(page.people.map((p) => p.id));
    _wantRest = false;
    _sections = [for (final g in groups.sections) MnSuggestionSection._(g.cohort, _closed)];
    for (var i = 0; i < _sections.length; i++) {
      _place(_sections[i], groups.sections[i].people);
    }
    _rest = MnSuggestionList._(_closed);
    _place(_rest, groups.rest);
    _rest._finished = page.isLast;
  }

  /// Adds everyone in [people] not yet drawn anywhere to the end of [list] (`place`); how many it added.
  int _place(_MnCards list, Iterable<MnSuggestion> people) {
    var added = 0;
    for (final p in people) {
      if (_owner.containsKey(p.id)) continue;
      _owner[p.id] = list;
      list._all.add(p);
      added++;
    }
    if (added > 0) list._touch();
    return added;
  }

  /// The person on a card, wherever they are drawn; null when on none.
  MnSuggestion? suggestionOf(String userId) {
    final list = _owner[userId];
    if (list == null) return null;
    for (final p in list._all) {
      if (p.id == userId) return p;
    }
    return null;
  }

  /// The section's foot came near: its cohort's next page (the first time, its first). One request at a time; a
  /// failed page sets [MnSuggestionSection.error], and asking again retries it. A cohort the API cannot list (404,
  /// an API from before the route) ends where the first page left the section.
  Future<void> loadMoreSection(MnSuggestionSection section) async {
    if (_disposed || !_sections.contains(section) || section._finished || section._loading) return;
    final generation = _generation;
    section
      .._loading = true
      .._error = false;
    _notify();
    try {
      final page = await _repository.suggestionCohort(section.cohort, page: section._nextPage);
      if (generation != _generation || _disposed) return;
      final added = _place(section, page.people);
      section
        .._nextPage += 1
        .._loading = false
        .._finished = page.isLast || page.people.isEmpty;
      section._idle = added == 0 ? section._idle + 1 : 0;
      _sectionsMoved();
      _notify();
      // A page of people drawn already elsewhere moved no foot: the next is asked at once.
      if (!section._finished && added == 0 && section._idle < 5) unawaited(loadMoreSection(section));
    } catch (e) {
      if (generation != _generation || _disposed) return;
      section._loading = false;
      if (e is ApiError && e.statusCode == 404) {
        section._finished = true;
      } else {
        section._error = true;
      }
      _sectionsMoved();
      _notify();
    }
  }

  /// A section finished (or failed): if every one has and "Suggestions for you" was waiting, it runs on.
  void _sectionsMoved() {
    if (_wantRest && suggestionsReady) {
      _wantRest = false;
      unawaited(loadMoreSuggestions());
    }
  }

  /// "Suggestions for you"'s foot came near: its next page, once every section has finished; before that the first
  /// unfinished section runs on instead. Stops at the API's last page, 50 pages, or a page holding nobody new. A
  /// failed page sets [MnSuggestionList.error]; asking again retries it.
  Future<void> loadMoreSuggestions() async {
    if (_disposed || !_loaded || _rest._finished || _rest._loading) return;
    if (!suggestionsReady) {
      _wantRest = true;
      return _continueSections();
    }
    final generation = _generation;
    final list = _rest
      .._loading = true
      .._error = false;
    _notify();
    try {
      final page = await _repository.suggestions(page: list._nextPage);
      if (generation != _generation || _disposed) return;
      final nobodyNew = page.people.every((p) => _seenPages.contains(p.id));
      _seenPages.addAll(page.people.map((p) => p.id));
      final added = _place(list, page.people);
      list
        .._nextPage += 1
        .._loading = false
        .._finished = page.isLast || nobodyNew;
      list._idle = added == 0 ? list._idle + 1 : 0;
      _notify();
      if (!list._finished && added == 0 && list._idle < 5) unawaited(loadMoreSuggestions());
    } catch (_) {
      if (generation != _generation || _disposed) return;
      list
        .._loading = false
        .._error = true;
      _notify();
    }
  }

  Future<void> _continueSections() async {
    for (final s in _sections) {
      if (s._settled) continue;
      if (!s._loading) await loadMoreSection(s);
      return;
    }
  }

  /// The landing's foot came near, for a screen with one scroll listener: the first unfinished section runs on, else
  /// "Suggestions for you".
  Future<void> loadMore() {
    for (final s in _sections) {
      if (!s._settled) return s._loading ? Future<void>.value() : loadMoreSection(s);
    }
    return loadMoreSuggestions();
  }

  // --- A card's Connect, Pending and X ---------------------------------------------------------------------------------

  /// The card's pill for [userId].
  MnTileState tileStateOf(String userId) => _tiles[userId] ?? MnTileState.connect;

  /// A step for [userId] is on its way: the card's pill and X wait.
  bool isBusy(String userId) => _busy.contains(userId);

  /// Connect on a card: sends at once with no note (D5); the pill says Pending from the press (Connected when they had
  /// invited the reader). Null on success, else the API's sentence, and the pill says Connect again.
  Future<String?> connect(String userId) async {
    if (_disposed || _busy.contains(userId) || tileStateOf(userId) != MnTileState.connect) return null;
    _busy.add(userId);
    _tiles[userId] = MnTileState.pending;
    _notify();
    try {
      final result = await _repository.invite(userId);
      if (result.outcome == InviteOutcome.connected) {
        _tiles[userId] = MnTileState.connected;
      } else {
        _tiles[userId] = MnTileState.pending;
        final id = result.relation?.invitationId;
        if (id != null) _tileInvitations[userId] = id;
      }
      return null;
    } on ApiError catch (e) {
      switch (e.code) {
        case 'NETWORK.ALREADY_INVITED':
          // The card was stale: it waits already. Its invitation is learnt for a withdrawal.
          _tiles[userId] = MnTileState.pending;
          unawaited(_learnInvitation(userId));
          return null;
        case 'NETWORK.ALREADY_CONNECTED':
          _tiles[userId] = MnTileState.connected;
          return null;
      }
      _tiles.remove(userId);
      // `NETWORK.NOT_CONNECTABLE` (404): no longer active and public, or a block stands between the two. The card
      // leaves with the API's sentence, since its Connect and its X could only fail again; it is not dismissed, so a
      // later visit may suggest them again.
      if (_isGone(e)) _close(userId);
      return _sentence(e);
    } catch (e) {
      _tiles.remove(userId);
      return _sentence(e);
    } finally {
      _busy.remove(userId);
      _notify();
    }
  }

  Future<String?> _invitationTo(String userId) async => _tileInvitations[userId] ?? await _learnInvitation(userId);

  Future<String?> _learnInvitation(String userId) async {
    try {
      final relation = await _repository.relation(userId);
      final id = relation?.state == LinkState.invitedByMe ? relation?.invitationId : null;
      if (id != null) _tileInvitations[userId] = id;
      return id;
    } catch (_) {
      return null;
    }
  }

  /// Pending pressed and the reader confirmed (P08's `withdrawBody`): the invitation is withdrawn and the card says
  /// Connect again (they cannot be invited for 21 days). Null on success, else the sentence to show.
  Future<String?> withdraw(String userId) async {
    if (_disposed || _busy.contains(userId)) return null;
    _busy.add(userId);
    _notify();
    try {
      final id = await _invitationTo(userId);
      if (id == null) return mnFailedSentence;
      await _repository.withdraw(id);
      _tiles.remove(userId);
      _tileInvitations.remove(userId);
      return null;
    } catch (e) {
      if (e is ApiError && e.code == 'NETWORK.INVITATION_CLOSED') {
        // Answered meanwhile: the card shows what is true now.
        try {
          final relation = await _repository.relation(userId);
          if (relation?.state == LinkState.connected) {
            _tiles[userId] = MnTileState.connected;
          } else if (relation?.state != LinkState.invitedByMe) {
            _tiles.remove(userId);
          }
        } catch (_) {
          // Keep the card as it is.
        }
      }
      return _sentence(e);
    } finally {
      _busy.remove(userId);
      _notify();
    }
  }

  /// The card's X: the card leaves every list at once, then the API is told (never suggested again). When the API
  /// cannot be reached or fails, the card comes back where it was and the sentence is answered, so the X can be
  /// pressed again (web_behaviour.md §15.12). A 404 ("Member not found": the person is no longer active and public,
  /// or a block stands between the two) keeps the card gone and says nothing, as the website keeps its tile gone:
  /// such a card could only fail the same way again, X and Connect alike (api_contract.md §3.12).
  Future<String?> dismiss(String userId) async {
    if (_disposed || _busy.contains(userId) || _closed.contains(userId) || !_owner.containsKey(userId)) return null;
    _busy.add(userId);
    _close(userId);
    _notify();
    try {
      await _repository.dismissSuggestion(userId);
      return null;
    } catch (e) {
      if (_isGone(e)) return null;
      _closed.remove(userId);
      _touchAll();
      return _sentence(e);
    } finally {
      _busy.remove(userId);
      _notify();
    }
  }

  void _close(String userId) {
    if (_closed.add(userId)) _touchAll();
  }

  void _touchAll() {
    for (final s in _sections) {
      s._touch();
    }
    _rest._touch();
  }

  void _blocked(String userId) {
    if (_disposed || userId.isEmpty) return;
    _close(userId);
    _invitations.removeWhere((r) => r.person.id == userId);
    _kept.removeWhere((k) => k.invitation.person.id == userId);
    _tiles.remove(userId);
    _tileInvitations.remove(userId);
    unawaited(refreshSummary(force: true));
    _notify();
  }

  // --- What happened elsewhere (and here) ------------------------------------------------------------------------------

  void _onNetwork(NetworkChange change) {
    if (_disposed) return;
    final userId = change.userId;
    switch (change.kind) {
      case NetworkChangeKind.invited:
        if (userId.isNotEmpty) {
          _tiles[userId] = MnTileState.pending;
          final id = change.invitationId;
          if (id != null) _tileInvitations[userId] = id;
        }
        _edit(sent: 1, left: -1);
      case NetworkChangeKind.withdrawn:
        if (userId.isNotEmpty) {
          _tiles.remove(userId);
          _tileInvitations.remove(userId);
        }
        _edit(sent: -1);
      case NetworkChangeKind.accepted:
        if (userId.isNotEmpty) _tiles[userId] = MnTileState.connected;
        final row = _receivedRow(change.invitationId, userId);
        if (row != null) {
          final at = _invitationRows.indexWhere((r) => r.id == row.id);
          _invitations.remove(row);
          _kept.add((invitation: row.asAccepted(), at: at < 0 ? 0 : at));
        }
        if (change.invitationId != null || row != null) {
          _edit(received: -1, connections: 1);
        } else {
          // Their invitation was accepted by inviting them: it may have been one the reader had ignored, which the
          // badge never counted. The summary says.
          _edit(connections: 1);
          unawaited(refreshSummary(force: true));
        }
      case NetworkChangeKind.ignored:
        final row = _receivedRow(change.invitationId, userId);
        if (row != null) _invitations.remove(row);
        _edit(received: -1);
      case NetworkChangeKind.removed:
        // "You and Asha are now connected" is no longer true: an accepted row kept on the landing goes (BH-B1).
        _kept.removeWhere((entry) => entry.invitation.person.id == userId);
        if (userId.isNotEmpty) _tiles.remove(userId);
        _edit(connections: -1);
      case NetworkChangeKind.dismissed:
        if (userId.isNotEmpty && _owner.containsKey(userId)) _close(userId);
    }
    _notify();
  }

  @override
  void dispose() {
    _disposed = true;
    stop();
    for (final s in _subscriptions) {
      unawaited(s.cancel());
    }
    _badge.dispose();
    super.dispose();
  }
}
