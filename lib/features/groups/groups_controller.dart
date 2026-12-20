import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../../core/api/api_error.dart';
import '../account/account_models.dart' show CityOption;
import '../feed/feed_models.dart';
import '../timeline/timeline_controller.dart';
import 'data/group_models.dart';
import 'data/groups_repository.dart';
import 'group_events.dart';
import 'group_tips_store.dart';

/// One group's page as the session holds it: the list's card it was opened from ([seed], drawn until the page's own
/// read comes), the page as read ([group]), and whether it is being read, could not be found (unknown, deleted, or
/// the reader is blocked), was deleted by the reader this session (every page of it closes), or failed.
class GroupView {
  const GroupView({
    this.seed,
    this.group,
    this.loading = false,
    this.notFound = false,
    this.deleted = false,
    this.error,
  });

  final GroupSummary? seed;
  final GroupDetail? group;
  final bool loading;
  final bool notFound;
  final bool deleted;

  /// The API's sentence when the last read failed.
  final String? error;

  /// What to draw: the page as read, else the card it was opened from.
  GroupSummary? get shown => group ?? seed;

  GroupView copyWith({
    GroupSummary? seed,
    GroupDetail? group,
    bool? loading,
    bool? notFound,
    bool? deleted,
    String? error,
    bool clearGroup = false,
    bool clearError = false,
  }) => GroupView(
    seed: seed ?? this.seed,
    group: clearGroup ? null : (group ?? this.group),
    loading: loading ?? this.loading,
    notFound: notFound ?? this.notFound,
    deleted: deleted ?? this.deleted,
    error: clearError ? null : (error ?? this.error),
  );
}

/// The groups feature for one signed-in member (GROUPS.md §4.1): the Groups page's lists (My groups, Requested,
/// the invitations, Discover, suggestions), every group page read this session, the reader's memberships, the welcome
/// note and the setup tips they closed, and everything those who run a group do. One per session, made lazily by
/// `app.dart` (nothing is read until a group screen asks).
///
/// Every action answers null (or a record with no `error`) when it worked and the API's sentence when it did not
/// (already in the reader's language), never an exception. Nothing is optimistic: every change waits for the answer.
/// A membership change is told to the rest of the app ([GroupEvents], source `groups`), and the lists, the post box's
/// places and Home's "Groups you may like" follow; a change Home's row made (source `timeline`) is followed here.
class GroupsController extends ChangeNotifier {
  GroupsController(this.repository, {required this.timeline, required GroupTipsStore tips, DateTime Function()? clock})
    : _store = tips,
      _now = clock ?? DateTime.now {
    _events = GroupEvents.stream.listen(_onGroupChange);
    // What the phone remembers (the tips closed, the welcome note) is local: read it now, not a network call.
    unawaited(loadTips());
  }

  final GroupsRepository repository;

  /// The session's one timeline controller: a group's posts are adopted there ([TimelineController.adopt]), so a pin
  /// shows on every card at once.
  final TimelineController timeline;

  final GroupTipsStore _store;
  final DateTime Function() _now;
  late final StreamSubscription<GroupStandingChange> _events;
  bool _disposed = false;

  /// My groups is read this many at a time (the website's `limit=100`), page after page.
  static const minePageSize = 100;

  /// Discover's page (the website's 12).
  static const discoverPageSize = 12;

  /// Suggestions asked for (the website's right rail asks 6 and shows 5, this group left out).
  static const suggestionsLimit = 6;
  static const suggestionsShown = 5;

  /// The faces on a group page's members row.
  static const facesLimit = 3;

  /// How long a failed next page waits before the scroll may ask again.
  static const loadMoreRetryAfter = Duration(seconds: 10);

  /// How long suggestions, a glance and the post box's places are kept.
  static const suggestionsFor = Duration(minutes: 5);
  static const glanceFor = Duration(minutes: 5);
  static const placesFor = Duration(minutes: 5);

  /// How long after it was received the "Welcome to the group" card shows (decision 39 d).
  static const welcomeShownFor = Duration(days: 14);

  /// The tip id of the welcome card, among the setup tips' ids ([dismissTip]).
  static const welcomeTip = 'welcome';

  // --- state -------------------------------------------------------------------------------------------------------

  List<GroupSummary> _mine = const [];
  List<GroupSummary> _requested = const [];
  bool _mineLoading = false;
  bool _mineLoaded = false;
  String? _mineError;
  int _mineGeneration = 0;
  Future<void>? _mineReading;

  List<GroupInvitation> _invitations = const [];
  bool _invitationsLoaded = false;
  int _invitationsGeneration = 0;
  Future<void>? _invitationsReading;

  List<GroupSummary> _discover = const [];
  String _discoverSearch = '';
  int _discoverTotal = 0;

  /// The directory's pages read, of [discoverPageSize] each: Discover's cards run to `_discoverPage * 12` in it, less
  /// [_discoverDropped].
  int _discoverPage = 0;

  /// Discover's cards taken out since its last page was read ([_dropEverywhere]: deleted, or no longer found): the API
  /// pages the directory by offset over the groups listed now, so each moved every later group one place up and the
  /// next page starts that many groups sooner.
  int _discoverDropped = 0;
  bool _discoverLoading = false;
  bool _discoverLoadingMore = false;
  bool _discoverHasMore = false;
  bool _discoverLoaded = false;
  String? _discoverError;
  int _discoverGeneration = 0;
  DateTime? _discoverBlockedUntil;

  List<SuggestedGroup> _suggestions = const [];
  DateTime? _suggestionsAt;
  Future<void>? _suggestionsReading;

  final Map<String, GroupView> _views = {};
  final Map<String, int> _viewGeneration = {};

  /// For each group, the card standing its page was last read again for ([settle]) and the page that read kept: a
  /// card giving that standing again says nothing new while that page is still the one held. A read that fails or
  /// keeps nothing drops its mark, so the next list read asks again; the reader's own next change forgets it.
  final Map<String, _Settling> _settled = {};

  /// The reader's standing (and role) in each group as the rest of the app was last told it ([GroupEvents]: the
  /// reader's own changes, here or through Home's row, and what a read found someone else had changed).
  final Map<String, (GroupStanding?, GroupRole?)> _told = {};

  /// Every group taken out of the lists this session ([_dropEverywhere]), in order: a directory read sent before one
  /// of them left may still hold it.
  final List<String> _gone = [];

  /// How many changes the reader made to a membership this session (here or through Home's row), and the count each
  /// group last changed at ([changes]).
  int _changes = 0;
  final Map<String, int> _changedAt = {};
  final Map<String, (GroupGlance, DateTime)> _glances = {};
  final Map<String, List<GroupMember>> _faces = {};
  final Set<String> _busy = {};
  final Set<String> _stale = {};

  GroupTips _tips = const GroupTips();
  Future<void>? _tipsReading;
  final Set<String> _welcomeChecking = {};

  List<FeedGroupRef>? _places;
  DateTime? _placesAt;
  int _placesGeneration = 0;
  Future<List<FeedGroupRef>>? _placesReading;

  List<String>? _jobTitles;
  List<CityOption>? _cities;

  String? _lastRefusalCode;

  // --- reading: the Groups page -------------------------------------------------------------------------------------

  /// The reader.
  String? get viewerId => repository.viewerId;

  /// The groups the reader is an ACTIVE member of, the API's order (by name).
  List<GroupSummary> get mine => _mine;

  /// The groups the reader asked to join, the API's order.
  List<GroupSummary> get requested => _requested;

  /// A read of My groups is on its way (the first one draws the spinner: `mineLoading && !mineLoaded`).
  bool get mineLoading => _mineLoading;
  bool get mineLoaded => _mineLoaded;

  /// The API's sentence when My groups could not be read.
  String? get mineError => _mineError;

  /// Invitations waiting for the reader, newest first.
  List<GroupInvitation> get invitations => _invitations;
  bool get invitationsLoaded => _invitationsLoaded;

  /// The invitation to [slug] waiting for the reader, if one is known.
  GroupInvitation? invitationFor(String slug) {
    for (final i in _invitations) {
      if (i.group.slug == slug) return i;
    }
    return null;
  }

  /// Discover's groups for [discoverSearch], the API's order.
  List<GroupSummary> get discover => _discover;
  String get discoverSearch => _discoverSearch;

  /// How many groups the search found ("{N} groups found").
  int get discoverTotal => _discoverTotal;
  bool get discoverLoading => _discoverLoading;
  bool get discoverLoadingMore => _discoverLoadingMore;
  bool get discoverHasMore => _discoverHasMore;
  bool get discoverLoaded => _discoverLoaded;
  String? get discoverError => _discoverError;

  /// Up to five groups suggested to the reader, without [slug] (a private group's outsider page).
  List<SuggestedGroup> suggestionsExcept(String slug) => [
    for (final s in _suggestions)
      if (s.slug != slug) s,
  ].take(suggestionsShown).toList();

  /// Reads My groups and Requested (`GET /groups/mine?limit=100`, page after page while more follow). Once read it
  /// is kept until [refresh] (the screen asks on each open) or a membership change reads it again quietly.
  Future<void> loadMine({bool refresh = false}) {
    final reading = _mineReading;
    if (reading != null) return reading;
    if (_mineLoaded && !refresh) return Future.value();
    return _mineReading = _readMine(quiet: false).whenComplete(() => _mineReading = null);
  }

  Future<void> _readMine({required bool quiet}) async {
    final generation = ++_mineGeneration;
    final sentAt = _changes;
    if (!quiet) {
      _mineLoading = true;
      _mineError = null;
      notifyListeners();
    }
    try {
      final rows = <GroupSummary>[];
      var page = 1;
      while (true) {
        final read = await repository.mine(page: page, limit: minePageSize);
        rows.addAll(read.items);
        if (!read.hasNext || read.items.isEmpty) break;
        page += 1;
      }
      if (generation != _mineGeneration) return;
      _mine = [
        for (final g in rows)
          if (g.viewerStatus == GroupStanding.active) g,
      ];
      _requested = [
        for (final g in rows)
          if (g.viewerStatus == GroupStanding.requested) g,
      ];
      _mineLoaded = true;
      _mineError = null;
      _settleAll(rows, readAt: sentAt);
    } catch (e) {
      if (generation != _mineGeneration) return;
      // A quiet re-read that fails leaves the lists as they were.
      if (!quiet || !_mineLoaded) _mineError = ApiError.from(e).message;
    } finally {
      if (generation == _mineGeneration) {
        _mineLoading = false;
        notifyListeners();
      }
    }
  }

  /// Reads the invitations waiting for the reader (`GET /groups/invitations`), kept until [refresh].
  Future<void> loadInvitations({bool refresh = false}) {
    final reading = _invitationsReading;
    if (reading != null) return reading;
    if (_invitationsLoaded && !refresh) return Future.value();
    return _invitationsReading = _readInvitations().whenComplete(() => _invitationsReading = null);
  }

  Future<void> _readInvitations() async {
    final generation = ++_invitationsGeneration;
    final sentAt = _changes;
    try {
      final read = await repository.invitations();
      if (generation != _invitationsGeneration) return;
      _invitations = read;
      _invitationsLoaded = true;
      _settleAll([for (final i in read) i.group], readAt: sentAt);
      notifyListeners();
    } catch (_) {
      // Invitations are a section above the list: a failed read leaves it as it was.
    }
  }

  /// Discover's search (`GET /groups?page=1&limit=12[&search=]`): page 1 for [words]; an answer to an older search is
  /// dropped, and a group taken out while it was on its way (deleted, no longer found) is left out of it. The screen
  /// asks 300 ms after the last key.
  Future<void> searchDirectory(String words) async {
    final generation = ++_discoverGeneration;
    final sentAt = _changes;
    final gone = _gone.length;
    _discoverSearch = words;
    _discoverLoading = true;
    _discoverLoadingMore = false;
    _discoverError = null;
    notifyListeners();
    try {
      final read = await repository.directory(search: words.trim(), page: 1, limit: discoverPageSize);
      if (generation != _discoverGeneration) return;
      // The directory may have been read before such a group left it.
      final left = _gone.sublist(gone).toSet();
      _discover = [
        for (final g in read.items)
          if (!left.contains(g.slug)) g,
      ];
      _discoverDropped = read.items.length - _discover.length;
      _discoverTotal = math.max(0, read.total - _discoverDropped);
      _discoverHasMore = read.hasNext;
      _discoverPage = 1;
      _discoverLoaded = true;
      _discoverBlockedUntil = null;
      _settleAll(read.items, readAt: sentAt);
    } catch (e) {
      if (generation != _discoverGeneration) return;
      _discoverError = ApiError.from(e).message;
    } finally {
      if (generation == _discoverGeneration) {
        _discoverLoading = false;
        notifyListeners();
      }
    }
  }

  /// Discover's next page (when the grid nears its end): the one that now holds the first group not read, since the
  /// API pages the directory by offset over the groups listed now and a group taken out moved every later one up a
  /// place ([_discoverDropped]); the cards are merged by slug, so none is skipped or drawn twice. A page on its way
  /// when a group is taken out is set aside (the scroll asks again); a failure waits [loadMoreRetryAfter] before the
  /// scroll may ask again.
  Future<void> loadMoreDirectory() async {
    if (_discoverLoading || _discoverLoadingMore || !_discoverHasMore) return;
    final blocked = _discoverBlockedUntil;
    if (blocked != null && _now().isBefore(blocked)) return;
    final generation = _discoverGeneration;
    final sentAt = _changes;
    final gone = _gone.length;
    final next = math.max(1, (_discoverPage * discoverPageSize - _discoverDropped) ~/ discoverPageSize + 1);
    _discoverLoadingMore = true;
    notifyListeners();
    try {
      final read = await repository.directory(search: _discoverSearch.trim(), page: next, limit: discoverPageSize);
      // A group taken out meanwhile may have moved the directory under this page.
      if (generation != _discoverGeneration || _gone.length != gone) return;
      final held = {for (final g in _discover) g.slug};
      _discover = [
        ..._discover,
        for (final g in read.items)
          if (held.add(g.slug)) g,
      ];
      _discoverPage = next;
      _discoverDropped = 0;
      _discoverTotal = read.total;
      _discoverHasMore = read.hasNext;
      _settleAll(read.items, readAt: sentAt);
    } catch (_) {
      if (generation != _discoverGeneration || _gone.length != gone) return;
      _discoverBlockedUntil = _now().add(loadMoreRetryAfter);
    } finally {
      if (generation == _discoverGeneration) {
        _discoverLoadingMore = false;
        notifyListeners();
      }
    }
  }

  /// Reads the suggestions (`GET /groups/suggestions?limit=6`), kept [suggestionsFor] unless [refresh].
  Future<void> loadSuggestions({bool refresh = false}) {
    final reading = _suggestionsReading;
    if (reading != null) return reading;
    final at = _suggestionsAt;
    if (!refresh && at != null && _now().difference(at) < suggestionsFor) return Future.value();
    return _suggestionsReading = _readSuggestions().whenComplete(() => _suggestionsReading = null);
  }

  Future<void> _readSuggestions() async {
    final sentAt = _changes;
    try {
      _suggestions = await repository.suggestions(limit: suggestionsLimit);
      _suggestionsAt = _now();
      _settleAll(_suggestions, readAt: sentAt);
      notifyListeners();
    } catch (_) {
      // No suggestions is no card.
    }
  }

  // --- reading: one group -------------------------------------------------------------------------------------------

  /// [slug]'s page as held now.
  GroupView viewOf(String slug) => _views[slug] ?? const GroupView();

  /// The card a list opened [group]'s page from, drawn until the page is read. A page held that agrees with the card
  /// is drawn instead (and read again quietly); one whose standing the card contradicts (someone else let the reader
  /// in, turned their request down, removed or invited them since) is put aside, so its buttons are never live: the
  /// card is drawn, without them, until the page's own read answers. Call it before the page is built: it tells no
  /// listener.
  void seed(GroupSummary group) {
    final view = viewOf(group.slug);
    final held = view.group;
    if (held != null && sameStanding(held, group)) return;
    _views[group.slug] = view.copyWith(seed: group, notFound: false, deleted: false, clearGroup: true);
  }

  /// Whether two cards of a group give the reader the same standing (and, as a member, the same role).
  static bool sameStanding(GroupSummary a, GroupSummary b) =>
      a.viewerStatus == b.viewerStatus && a.viewerRole == b.viewerRole;

  /// How many changes the reader has made to a membership this session (a join, leave, request, withdrawal or answer
  /// here, or through Home's row): a card is stamped with it when it is read or first drawn ([settle]'s `readAt`).
  int get changes => _changes;

  /// [card] is a card of a group whose page the session holds (a list's, a search hit's), read or first drawn when
  /// [changes] stood at [readAt]: when it gives the reader another standing than the page, someone else changed it
  /// since (a manager let them in, turned their request down, removed them, invited them or took the invitation back),
  /// and the page is read again quietly, so every pill and an open page follow the server while what is on screen
  /// stays. A card from before the reader's own last change to the group is older than the page that change answered,
  /// and says nothing; so does a card that agrees with the page.
  ///
  /// One mark per group holds the standing last asked about ([_settled]): a card giving it again reads nothing while
  /// that read is on its way, or while the page it kept is still the one held, so a list and a page that keep
  /// disagreeing cannot set off a loop. A card with another standing (invited, the invitation taken back, invited
  /// again), or the same one once the page held has been read again since, reads again; a read that fails or keeps
  /// nothing drops the mark, so the next list read asks again (a failed read starts no list read); the reader's own
  /// next change for the group forgets it. Nothing while a call of the reader's for the group is on its way (its
  /// answer is fresher still).
  void settle(GroupSummary card, {required int readAt}) {
    final slug = card.slug;
    final view = _views[slug];
    final held = view?.group;
    if (_disposed || view == null || held == null || view.deleted || _busy.contains(slug)) return;
    if ((_changedAt[slug] ?? 0) > readAt || sameStanding(held, card)) return;
    final asked = _settled[slug];
    if (asked != null && asked.asks(card) && (asked.page == null || identical(asked.page, held))) return;
    final settling = _settled[slug] = _Settling(card.viewerStatus, card.viewerRole);
    unawaited(_settleRead(slug, settling));
  }

  /// [settle]'s quiet read of [slug]: its mark holds the page it kept, or goes when the read kept nothing.
  Future<void> _settleRead(String slug, _Settling settling) async {
    final kept = await _readGroup(slug, quietly: true);
    // The reader's own change, or a card with another standing, has taken the mark's place since.
    if (!identical(_settled[slug], settling)) return;
    if (kept == null) {
      _settled.remove(slug);
    } else {
      settling.page = kept;
    }
  }

  /// [settle] for every card a list read sent at [readAt] brought.
  void _settleAll(Iterable<GroupSummary> cards, {required int readAt}) {
    for (final card in cards) {
      settle(card, readAt: readAt);
    }
  }

  /// Reads [slug]'s page (`GET /groups/:slug`, on every open: decision 30). A 404 `GROUP.NOT_FOUND` is the not-found
  /// state, and the group leaves every list; [quietly] keeps what is on screen while it reads (a re-read after a
  /// manage action). An answer to an older read is dropped. A page that gives the reader another standing than the
  /// app last knew (what the rest of the app was told, else the page held before) means someone else changed it: that
  /// is told ([GroupEvents]), so Home's "Groups you may like" stops offering Withdraw on a request the managers have
  /// approved.
  Future<void> loadGroup(String slug, {bool quietly = false}) => _readGroup(slug, quietly: quietly);

  /// [loadGroup]: the page it kept, or null when it failed (a not-found included) or a fresher read or write answered
  /// first.
  Future<GroupDetail?> _readGroup(String slug, {required bool quietly}) async {
    final generation = (_viewGeneration[slug] ?? 0) + 1;
    _viewGeneration[slug] = generation;
    if (!quietly) {
      _views[slug] = viewOf(slug).copyWith(loading: true, clearError: true);
      notifyListeners();
    }
    GroupDetail? kept;
    try {
      final group = await repository.group(slug);
      if (_viewGeneration[slug] != generation) return null;
      final before = viewOf(slug).group;
      _keepGroup(group);
      _tellIfMoved(group, before);
      kept = group;
    } catch (e) {
      if (_viewGeneration[slug] != generation) return null;
      final error = ApiError.from(e);
      if (_isNotFound(error)) {
        _markNotFound(slug);
      } else {
        final view = viewOf(slug);
        _views[slug] = view.copyWith(
          loading: false,
          // A quiet re-read that fails keeps the page that is drawn.
          error: quietly && view.group != null ? null : error.message,
        );
      }
    }
    notifyListeners();
    return kept;
  }

  /// [page] was just read: when it gives the reader another standing (or role) than the app last knew, what the rest
  /// of the app was told ([_told]) or else the page held before it ([before]), someone else changed it (a manager let
  /// the reader in, turned the request down, removed or invited them): it is told ([GroupEvents], source `groups`).
  void _tellIfMoved(GroupDetail page, GroupDetail? before) {
    final now = (page.viewerStatus, page.viewerRole);
    final known = _told[page.slug] ?? (before == null ? null : (before.viewerStatus, before.viewerRole));
    if (known == null || known == now) return;
    _told[page.slug] = now;
    GroupEvents.changed(
      GroupStandingChange(slug: page.slug, standing: now.$1, role: now.$2, source: GroupEventSource.groups),
    );
  }

  /// Activity and Member highlights for someone outside [slug], once read.
  GroupGlance? glanceOf(String slug) => _glances[slug]?.$1;

  /// Reads [slug]'s glance (`GET /groups/:slug/glance`), kept [glanceFor]; a 404 is an empty glance.
  Future<void> loadGlance(String slug) async {
    final kept = _glances[slug];
    if (kept != null && _now().difference(kept.$2) < glanceFor) return;
    try {
      _glances[slug] = (await repository.glance(slug), _now());
      notifyListeners();
    } catch (_) {
      // Activity and highlights are drawn only when there is something.
    }
  }

  /// The first three members of [slug] (the members row's faces), once read.
  List<GroupMember>? facesOf(String slug) => _faces[slug];

  /// Reads the faces (`GET /groups/:slug/members?status=ACTIVE&page=1&limit=3`).
  Future<void> loadFaces(String slug) async {
    try {
      final read = await repository.people(slug, const GroupPeopleQuery(), page: 1, limit: facesLimit);
      _faces[slug] = read.items;
      notifyListeners();
    } catch (_) {
      // Ghost faces stay.
    }
  }

  /// A join, leave, bell or pin call for [slug] is on its way: every membership button of it waits.
  bool busy(String slug) => _busy.contains(slug);

  /// The `code` of the last refusal a manage action answered (`GROUP.NO_REQUEST`, `GROUP.LAST_OWNER`…), null after a
  /// success: for a screen that treats one refusal its own way (a request no longer waiting leaves the list).
  String? get lastRefusalCode => _lastRefusalCode;

  // --- membership ---------------------------------------------------------------------------------------------------

  /// Join, ask to join (with [note]) or accept an invitation (`POST /groups/:slug/join`). On JOINED the welcome note
  /// is looked for and kept (decision 39 a): only one newer than the note the phone holds is the welcome just sent (a
  /// member who left and came back finds their first join's row again, whether or not the group still sends one).
  /// The answer's group is kept, every list's card follows, the lists are read again quietly, the post box's places
  /// are dropped and the change is told ([GroupEvents]).
  Future<GroupJoinAnswer> join(GroupSummary group, {String? note}) async {
    final slug = group.slug;
    _busy.add(slug);
    notifyListeners();
    try {
      final answer = await repository.join(slug, note: note);
      final joined = answer.outcome == GroupJoinOutcome.joined;
      final welcome = joined ? await _readWelcome(slug, onlyNewer: true) : null;
      final page = answer.group;
      if (page != null) _keepGroup(page, rereadLists: false);
      final standing = page?.viewerStatus ?? (joined ? GroupStanding.active : GroupStanding.requested);
      final role = page?.viewerRole ?? (standing == GroupStanding.active ? GroupRole.member : null);
      _invitations = _without(_invitations, slug);
      _patchStanding(slug, standing, role);
      _lastRefusalCode = null;
      _membershipChanged(slug, standing, role);
      return GroupJoinAnswer(outcome: answer.outcome, group: page, welcome: welcome);
    } catch (e) {
      final error = _refused(e, slug);
      return GroupJoinAnswer(error: error.message);
    } finally {
      _busy.remove(slug);
      notifyListeners();
    }
  }

  /// Leave, withdraw a request or ignore an invitation (one call, `POST /groups/:slug/leave`): the group as the reader
  /// now sees it, which the page redraws from; the row leaves My groups, Requested or the invitations at once.
  Future<({GroupDetail? group, String? error})> leave(GroupSummary group) async {
    final slug = group.slug;
    _busy.add(slug);
    notifyListeners();
    try {
      final page = await repository.leave(slug);
      _keepGroup(page, rereadLists: false);
      _mine = _without(_mine, slug);
      _requested = _without(_requested, slug);
      _invitations = _without(_invitations, slug);
      _patchStanding(slug, null, null);
      _lastRefusalCode = null;
      _membershipChanged(slug, null, null);
      return (group: page, error: null);
    } catch (e) {
      return (group: null, error: _refused(e, slug).message);
    } finally {
      _busy.remove(slug);
      notifyListeners();
    }
  }

  /// The bell (`PUT /groups/:slug/notifications`): the page's `viewer.postNotices` becomes the answer.
  Future<String?> setPostNotices(GroupDetail group, bool on) async {
    final slug = group.slug;
    _busy.add(slug);
    notifyListeners();
    try {
      final posts = await repository.setPostNotices(slug, on);
      final page = viewOf(slug).group ?? group;
      // A read of the page already on its way was answered before this: it must not turn the bell back.
      _supersedeReads(slug);
      _views[slug] = viewOf(slug).copyWith(
        group: page.copyWith(viewer: page.viewer.copyWith(postNotices: posts)),
      );
      _lastRefusalCode = null;
      return null;
    } catch (e) {
      return _refused(e, slug).message;
    } finally {
      _busy.remove(slug);
      notifyListeners();
    }
  }

  /// Pins or unpins [post] (`POST|DELETE /groups/:slug/posts/:threadId/pin`); every card of it shows the answer at
  /// once ([TimelineController.adopt]). The page then reads its feed again (decision 33).
  Future<String?> setPinned(GroupDetail group, FeedPost post, {required bool pinned}) async {
    final slug = group.slug;
    _busy.add(slug);
    notifyListeners();
    try {
      final answered = await repository.setPinned(slug, post.id, pinned);
      final latest = timeline.postById(post.id) ?? post;
      timeline.adopt([latest.copyWith(groupPinned: answered)]);
      _lastRefusalCode = null;
      return null;
    } catch (e) {
      return _refused(e, slug).message;
    } finally {
      _busy.remove(slug);
      notifyListeners();
    }
  }

  // --- the welcome note and the setup tips (decision 39) -------------------------------------------------------------

  /// Reads what the phone remembers (once; every later call waits for the same read).
  Future<void> loadTips() => _tipsReading ??= _readTips();

  Future<void> _readTips() async {
    try {
      _tips = await _store.load();
    } catch (_) {
      _tips = const GroupTips();
    }
    notifyListeners();
  }

  /// The welcome note kept for [slug], while it was received in the last [welcomeShownFor] and its card was not
  /// closed. The page shows it only to an ACTIVE member who does not run the group.
  GroupWelcome? welcomeOf(String slug) {
    final state = _tips.of(slug);
    final welcome = state.welcome;
    if (welcome == null || state.dismissed.contains(welcomeTip)) return null;
    if (_now().difference(welcome.receivedAt) > welcomeShownFor) return null;
    return welcome;
  }

  /// Looks for [group]'s welcome note once on this device (decision 39 b): for an ACTIVE member who does not run it,
  /// with no note kept and the group never looked at; what is found (or that nothing was) is kept.
  Future<void> checkWelcome(GroupDetail group) async {
    final slug = group.slug;
    if (group.viewer.status != GroupStanding.active || group.viewer.canManage) return;
    if (!_welcomeChecking.add(slug)) return;
    try {
      await loadTips();
      final state = _tips.of(slug);
      if (state.welcome != null || state.welcomeChecked) return;
      await _readWelcome(slug);
    } finally {
      _welcomeChecking.remove(slug);
    }
  }

  /// Reads [slug]'s welcome notice and keeps it (and that it was looked for); null when none was found or the read
  /// failed (a failed read is tried again another time). [onlyNewer] (after a join): a notice no newer than the note
  /// held counts as none and leaves the held note as it is, so an old row is never shown as just received.
  Future<GroupWelcome?> _readWelcome(String slug, {bool onlyNewer = false}) async {
    await loadTips();
    GroupWelcome? found;
    try {
      found = await repository.welcomeNotice(slug);
    } catch (_) {
      return null;
    }
    final state = _tips.of(slug);
    final held = state.welcome;
    if (onlyNewer && found != null && held != null && !found.receivedAt.isAfter(held.receivedAt)) found = null;
    _tips = _tips.withState(slug, state.copyWith(welcome: found, welcomeChecked: true));
    notifyListeners();
    await _store.save(_tips);
    return found;
  }

  /// The tip ids the reader closed for [slug] (the setup tips' and [welcomeTip]).
  Set<String> dismissedTips(String slug) => _tips.of(slug).dismissed;

  /// Closes tip [id] of [slug] for good on this device.
  Future<void> dismissTip(String slug, String id) async {
    await loadTips();
    final state = _tips.of(slug);
    if (state.dismissed.contains(id)) return;
    _tips = _tips.withState(slug, state.copyWith(dismissed: {...state.dismissed, id}));
    notifyListeners();
    await _store.save(_tips);
  }

  // --- create, edit, delete ---------------------------------------------------------------------------------------------

  /// Starts a group (`POST /groups`): the reader is its owner; My groups is read again.
  Future<({GroupDetail? group, String? error})> create(GroupDraft draft) async {
    try {
      final group = await repository.create(draft);
      _keepGroup(group, rereadLists: false);
      _lastRefusalCode = null;
      _membershipChanged(group.slug, GroupStanding.active, group.viewerRole ?? GroupRole.owner);
      return (group: group, error: null);
    } catch (e) {
      return (group: null, error: _refused(e).message);
    }
  }

  /// Changes [group] (`PATCH /groups/:slug` with only [changes]): the answer replaces the page and every card.
  Future<({GroupDetail? group, String? error})> update(GroupDetail group, Map<String, Object> changes) async {
    try {
      final saved = await repository.update(group.slug, changes);
      _keepGroup(saved);
      _dropPlaces();
      _lastRefusalCode = null;
      notifyListeners();
      return (group: saved, error: null);
    } catch (e) {
      return (group: null, error: _refused(e, group.slug).message);
    }
  }

  /// Deletes [group] (`DELETE /groups/:slug`): it leaves every list, and its view is marked deleted, so every open
  /// page of it closes.
  Future<String?> delete(GroupDetail group) async {
    final slug = group.slug;
    try {
      await repository.delete(slug);
      _supersedeReads(slug);
      _views[slug] = viewOf(slug).copyWith(deleted: true, loading: false);
      _dropEverywhere(slug);
      _lastRefusalCode = null;
      _membershipChanged(slug, null, null);
      notifyListeners();
      return null;
    } catch (e) {
      return _refused(e, slug).message;
    }
  }

  /// Uploads a cover or a logo the picture editor drew (`POST /uploads?purpose=…`): its stored path.
  Future<({String? path, String? error})> uploadPicture(
    Uint8List png,
    String fileName,
    GroupPicturePurpose purpose,
  ) async {
    try {
      return (path: await repository.uploadPicture(png, fileName, purpose), error: null);
    } catch (e) {
      return (path: null, error: ApiError.from(e).message);
    }
  }

  // --- managing (each re-reads the group quietly afterwards: its member count and `waiting` are the server's) -----

  /// Approves a request to join.
  Future<String?> approve(String slug, GroupMember member) => _manage(slug, () => repository.approve(slug, member.id));

  /// Declines a request to join.
  Future<String?> decline(String slug, GroupMember member) => _manage(slug, () => repository.decline(slug, member.id));

  /// Removes a member (or clears a request or an invitation); [block] keeps them out.
  Future<String?> remove(String slug, GroupMember member, {bool block = false}) =>
      _manage(slug, () => repository.remove(slug, member.id, block: block), stale: true);

  /// Lifts a block.
  Future<String?> unblock(String slug, GroupMember member) => _manage(slug, () => repository.unblock(slug, member.id));

  /// Changes a member's role (owners and staff): the feed under it is stale, since who carries "★ Admin" changed.
  Future<String?> setRole(String slug, GroupMember member, GroupRole role) =>
      _manage(slug, () => repository.setRole(slug, member.id, role), stale: true);

  /// Lets a held post through: the feed under it is stale ([feedStale]).
  Future<String?> release(String slug, GroupHeldPost post) =>
      _manage(slug, () => repository.release(slug, post.id), stale: true);

  /// Turns a held post down (it is removed).
  Future<String?> reject(String slug, GroupHeldPost post) => _manage(slug, () => repository.reject(slug, post.id));

  Future<String?> _manage(String slug, Future<Object?> Function() call, {bool stale = false}) async {
    try {
      await call();
      _lastRefusalCode = null;
      if (stale) _stale.add(slug);
      return null;
    } catch (e) {
      return _refused(e, slug).message;
    } finally {
      // The counts move either way (a refusal like NO_REQUEST means the list already changed).
      if (!viewOf(slug).notFound) unawaited(loadGroup(slug, quietly: true));
    }
  }

  /// Invites one person (`POST /groups/:slug/invitations`); [code] lets the invite page stop at
  /// `GROUP.INVITE_LIMIT`. An ADMITTED person changes the member count: the group is read again quietly.
  Future<({GroupInviteOutcome? outcome, String? error, String? code})> invite(String slug, String userId) async {
    try {
      final outcome = await repository.invite(slug, userId);
      _lastRefusalCode = null;
      if (outcome == GroupInviteOutcome.admitted) unawaited(loadGroup(slug, quietly: true));
      return (outcome: outcome, error: null, code: null);
    } catch (e) {
      final error = _refused(e, slug);
      return (outcome: null, error: error.message, code: error.code);
    }
  }

  /// A manage action changed what the group's feed shows (a post released, a member removed, a role changed, the review
  /// switch): the group page reads its group and page 1 again when the page it opened closes ([clearFeedStale]).
  bool feedStale(String slug) => _stale.contains(slug);
  void clearFeedStale(String slug) => _stale.remove(slug);

  /// How members join (`PUT /groups/:slug/join-rules`): the answer replaces the page.
  Future<({GroupDetail? group, String? error})> setJoinRules(GroupDetail group, GroupJoinRules rules) async {
    try {
      final saved = await repository.setJoinRules(group.slug, rules);
      _keepGroup(saved);
      _lastRefusalCode = null;
      notifyListeners();
      return (group: saved, error: null);
    } catch (e) {
      return (group: null, error: _refused(e, group.slug).message);
    }
  }

  /// The welcome note (`PATCH /groups/:slug { welcomeNote }`); `''` removes it.
  Future<String?> setWelcomeNote(GroupDetail group, String note) async =>
      (await update(group, {'welcomeNote': note})).error;

  /// "Review new posts" (`PATCH /groups/:slug { postApproval }`): the feed under it is stale.
  Future<String?> setPostApproval(GroupDetail group, bool on) async {
    final error = (await update(group, {'postApproval': on})).error;
    if (error == null) _stale.add(group.slug);
    return error;
  }

  // --- around ---------------------------------------------------------------------------------------------------------

  /// The places the reader may post to (`GET /forum/groups/mine`), kept [placesFor] and dropped on any membership
  /// change; none when they cannot be read (the post box then offers no "Group" row).
  Future<List<FeedGroupRef>> places() {
    final kept = _places;
    final at = _placesAt;
    if (kept != null && at != null && _now().difference(at) < placesFor) return Future.value(kept);
    return _placesReading ??= _readPlaces().whenComplete(() => _placesReading = null);
  }

  Future<List<FeedGroupRef>> _readPlaces() async {
    final generation = _placesGeneration;
    try {
      final read = await repository.places();
      if (generation == _placesGeneration) {
        _places = read;
        _placesAt = _now();
      }
      return read;
    } catch (_) {
      return const [];
    }
  }

  void _dropPlaces() {
    _places = null;
    _placesAt = null;
    _placesGeneration += 1;
  }

  /// [slug]'s logo (the post box's badge): the page's or the card's when held, else the page read once. That read's
  /// page is kept, and a standing someone else changed told ([GroupEvents]), only while the answer is still current:
  /// no read or write of the page since it was sent ([loadGroup]'s guard, [_supersedeReads]), and no change of the
  /// reader's to the membership since (here or through Home's row, which keeps no page). An older answer gives the
  /// badge its logo and nothing else. It takes no turn of its own, so the page's own read is never set aside for it.
  Future<FeedPicture?> logoOf(String slug) async {
    final held = viewOf(slug).shown;
    if (held != null) return held.logo;
    final generation = _viewGeneration[slug] ?? 0;
    final sentAt = _changes;
    try {
      final group = await repository.group(slug);
      if ((_viewGeneration[slug] ?? 0) == generation && (_changedAt[slug] ?? 0) <= sentAt) {
        _keepGroup(group);
        _tellIfMoved(group, null);
        notifyListeners();
      }
      return group.logo;
    } catch (_) {
      return null;
    }
  }

  /// The suggested job titles (the join criteria's), read once a session; none when they cannot be read.
  Future<List<String>> jobTitles() async {
    final kept = _jobTitles;
    if (kept != null) return kept;
    try {
      return _jobTitles = await repository.jobTitles();
    } catch (_) {
      return const [];
    }
  }

  /// ICR's cities (the form's location), read once a session; none when they cannot be read.
  Future<List<CityOption>> cities() async {
    final kept = _cities;
    if (kept != null) return kept;
    try {
      return _cities = await repository.cities();
    } catch (_) {
      return const [];
    }
  }

  // --- bookkeeping ------------------------------------------------------------------------------------------------------

  /// A page as read or as a write answered it: kept, and every list's card of it follows. A read of it still on its way
  /// was answered before this and is dropped when it lands ([_supersedeReads]). A standing that moved out of a list
  /// leaves it at once; one that moved into a list arrives with the quiet re-read ([rereadLists]).
  void _keepGroup(GroupDetail group, {bool rereadLists = true}) {
    final slug = group.slug;
    _supersedeReads(slug);
    _views[slug] = viewOf(slug).copyWith(group: group, loading: false, notFound: false, clearError: true);
    final card = group.summary;
    final standing = card.viewerStatus;
    final wasMine = _mine.any((g) => g.slug == slug);
    final wasRequested = _requested.any((g) => g.slug == slug);
    _mine = [
      for (final g in _mine)
        if (g.slug != slug) g else if (standing == GroupStanding.active) card,
    ];
    _requested = [
      for (final g in _requested)
        if (g.slug != slug) g else if (standing == GroupStanding.requested) card,
    ];
    if (standing != GroupStanding.invited) _invitations = _without(_invitations, slug);
    _discover = [for (final g in _discover) g.slug == slug ? card : g];
    _suggestions = [for (final s in _suggestions) s.slug == slug ? s.withStandingFrom(card) : s];
    final arrives =
        (standing == GroupStanding.active && !wasMine) || (standing == GroupStanding.requested && !wasRequested);
    if (rereadLists && _mineLoaded && arrives) unawaited(_readMine(quiet: true));
  }

  /// [slug]'s page is being written with something fresher than any read of it on its way: [loadGroup] drops those
  /// when they land (a slow read served before a join, a bell or a switch would otherwise put the old page back).
  void _supersedeReads(String slug) => _viewGeneration[slug] = (_viewGeneration[slug] ?? 0) + 1;

  /// The reader's standing in [slug] changed: the cards of it in Discover and the suggestions, and a page's seed.
  void _patchStanding(String slug, GroupStanding? standing, GroupRole? role) {
    final active = standing == GroupStanding.active;
    GroupSummary patch(GroupSummary g) => g.copyWith(
      viewerStatus: standing,
      viewerRole: active ? role : null,
      clearViewerStatus: standing == null,
      clearViewerRole: !active || role == null,
    );
    _discover = [for (final g in _discover) g.slug == slug ? patch(g) : g];
    _suggestions = [
      for (final s in _suggestions)
        s.slug == slug
            ? s.copyWith(
                viewerStatus: standing,
                viewerRole: active ? role : null,
                clearViewerStatus: standing == null,
                clearViewerRole: !active || role == null,
              )
            : s,
    ];
    final view = _views[slug];
    final seeded = view?.seed;
    if (view != null && seeded != null && view.group == null) _views[slug] = view.copyWith(seed: patch(seeded));
  }

  /// A membership changed here: the post box's places go, the lists are read again quietly, and the rest of the app
  /// is told. What cards of the group said before the change is forgotten ([settle] may read the page again).
  void _membershipChanged(String slug, GroupStanding? standing, GroupRole? role) {
    _changedAt[slug] = ++_changes;
    _settled.remove(slug);
    _told[slug] = (standing, role);
    _dropPlaces();
    unawaited(_rereadLists());
    GroupEvents.changed(
      GroupStandingChange(slug: slug, standing: standing, role: role, source: GroupEventSource.groups),
    );
  }

  /// My groups and the invitations again, quietly: only the lists already read.
  Future<void> _rereadLists() =>
      Future.wait([if (_mineLoaded) _readMine(quiet: true), if (_invitationsLoaded) _readInvitations()]);

  /// Home's "Groups you may like" joined, asked or left (source `timeline`): every card of that group, the lists, the
  /// post box's places and an open page follow. What this controller told itself is skipped.
  void _onGroupChange(GroupStandingChange change) {
    if (change.source == GroupEventSource.groups || _disposed) return;
    final slug = change.slug;
    _changedAt[slug] = ++_changes;
    _settled.remove(slug);
    _told[slug] = (change.standing, change.role);
    _patchStanding(slug, change.standing, change.role);
    if (change.standing != GroupStanding.active) _mine = _without(_mine, slug);
    if (change.standing != GroupStanding.requested) _requested = _without(_requested, slug);
    _dropPlaces();
    unawaited(_rereadLists());
    if (viewOf(slug).group != null) unawaited(loadGroup(slug, quietly: true));
    notifyListeners();
  }

  /// [slug] cannot be found (unknown, deleted, or the reader is blocked): the not-found state, and it leaves every
  /// list.
  void _markNotFound(String slug) {
    _views[slug] = viewOf(slug).copyWith(loading: false, notFound: true, clearGroup: true, clearError: true);
    _dropEverywhere(slug);
  }

  void _dropEverywhere(String slug) {
    _gone.add(slug);
    _mine = _without(_mine, slug);
    _requested = _without(_requested, slug);
    final before = _discover.length;
    _discover = _without(_discover, slug);
    if (_discover.length < before) {
      // It left the directory too: the next page starts a group sooner ([loadMoreDirectory]).
      _discoverDropped += 1;
      if (_discoverTotal > 0) _discoverTotal -= 1;
    }
    _invitations = _without(_invitations, slug);
    _suggestions = [
      for (final s in _suggestions)
        if (s.slug != slug) s,
    ];
    _faces.remove(slug);
    _glances.remove(slug);
  }

  /// A refusal: its code is kept ([lastRefusalCode]), and `GROUP.NOT_FOUND` turns [slug]'s page into the not-found
  /// state.
  ApiError _refused(Object e, [String? slug]) {
    final error = ApiError.from(e);
    _lastRefusalCode = error.code;
    if (slug != null && _isNotFound(error)) _markNotFound(slug);
    return error;
  }

  static bool _isNotFound(ApiError e) => e.code == 'GROUP.NOT_FOUND';

  static List<T> _without<T>(List<T> list, String slug) => [
    for (final item in list)
      if (_slugOf(item) != slug) item,
  ];

  static String? _slugOf(Object? item) => switch (item) {
    GroupSummary(:final slug) => slug,
    GroupInvitation(:final group) => group.slug,
    _ => null,
  };

  /// A read or a write still on its way when the session ends must not wake a controller that is gone.
  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _events.cancel();
    super.dispose();
  }
}

/// One [GroupsController.settle] read of a group's page: the card standing it asked about, and the page it kept once
/// it answered.
class _Settling {
  _Settling(this.standing, this.role);

  final GroupStanding? standing;
  final GroupRole? role;

  /// The page the read kept; null while it is on its way.
  GroupDetail? page;

  /// [card] gives the standing this read asked about.
  bool asks(GroupSummary card) => card.viewerStatus == standing && card.viewerRole == role;
}

extension on SuggestedGroup {
  /// This suggestion with [card]'s standing and member count (a fresher read of the same group).
  SuggestedGroup withStandingFrom(GroupSummary card) => copyWith(
    viewerRole: card.viewerRole,
    viewerStatus: card.viewerStatus,
    memberCount: card.memberCount,
    clearViewerRole: card.viewerRole == null,
    clearViewerStatus: card.viewerStatus == null,
  );
}
