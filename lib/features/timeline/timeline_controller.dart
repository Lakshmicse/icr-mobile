import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../core/api/api_error.dart';
import '../account/members/block_events.dart';
import '../feed/feed_models.dart';
import '../feed/post_reactions.dart';
import '../forum/follow_events.dart';
import '../forum/forum_models.dart' show ForumAttachment, ReportReason;
import '../forum/mentions/mention_text.dart' show mentionedHtml;
import '../forum/reply_tree.dart' show findReply;
import '../groups/data/group_models.dart' show GroupRole, GroupStanding;
import '../groups/group_events.dart';
import '../network/network_events.dart';
import 'card/legacy_repost.dart';
import 'data/timeline_models.dart';
import 'data/timeline_repository.dart';

/// What takes a card's place on the timeline: the reader hid it (the X, "Not interested"), hid its author's posts
/// (`Hide posts by <name>`), or reported it. The first two have Undo; a report does not.
enum PostPanel { hidden, muted, reported }

/// The rows LinkedIn draws between posts, in the website's places ([timelineModuleSlots]).
enum TimelineModuleKind { jobs, people, learning, groups, marketplace, mentors }

/// After which post (0-based, counting the posts in the list) each row sits (`TimelinePage.tsx`, HOME_TIMELINE §1.7):
/// Popular jobs after the first, People you may know after the third, Popular in Learning after the fifth, Groups you
/// may like after the seventh, the Market Place after the tenth and mentors after the fourteenth. A row appears only
/// once that post is there, and only with something in it.
const timelineModuleSlots = <int, TimelineModuleKind>{
  0: TimelineModuleKind.jobs,
  2: TimelineModuleKind.people,
  4: TimelineModuleKind.learning,
  6: TimelineModuleKind.groups,
  9: TimelineModuleKind.marketplace,
  13: TimelineModuleKind.mentors,
};

/// One line of the timeline as the screen draws it: a post (or the panel in its place) or a row between posts.
sealed class TimelineEntry {
  const TimelineEntry();
}

final class TimelinePostEntry extends TimelineEntry {
  const TimelinePostEntry(this.post, this.index);

  /// The item as the feed holds it (a wordless repost's [FeedPost.original] is inside it).
  final FeedPost post;

  /// Its place among the posts, from 0.
  final int index;
}

final class TimelineModuleEntry extends TimelineEntry {
  const TimelineModuleEntry(this.kind, {this.rail});

  final TimelineModuleKind kind;

  /// The records of a jobs, learning, Market Place or mentors row; null for people and groups, which the controller
  /// holds itself ([TimelineController.people], [TimelineController.groups]).
  final RailRow? rail;
}

/// A post's comments as the comments sheet and the post page draw them.
class ReplyState {
  const ReplyState({
    this.replies = const [],
    this.sort = ReplySort.relevant,
    this.loading = false,
    this.loadingMore = false,
    this.hasMore = false,
    this.page = 0,
    this.total = 0,
    this.error,
  });

  /// The comments, each with its replies nested. A comment the reader hid before this read is left out; one hidden
  /// now stays, marked [FeedReply.hiddenByMe], for the screen's folded line with Undo.
  final List<FeedReply> replies;
  final ReplySort sort;
  final bool loading;
  final bool loadingMore;
  final bool hasMore;

  /// The last page read; 0 before the first.
  final int page;

  /// How many comments the server counts in the list's unit (top-level comments when sorted).
  final int total;

  /// The API's sentence when the last read failed.
  final String? error;

  bool get loaded => page > 0;

  ReplyState copyWith({
    List<FeedReply>? replies,
    ReplySort? sort,
    bool? loading,
    bool? loadingMore,
    bool? hasMore,
    int? page,
    int? total,
    String? error,
    bool clearError = false,
  }) => ReplyState(
    replies: replies ?? this.replies,
    sort: sort ?? this.sort,
    loading: loading ?? this.loading,
    loadingMore: loadingMore ?? this.loadingMore,
    hasMore: hasMore ?? this.hasMore,
    page: page ?? this.page,
    total: total ?? this.total,
    error: clearError ? null : (error ?? this.error),
  );
}

/// The clocks the controller runs on: the signals' 5 s flush, the 60 s check for new posts and the 10 ms window that
/// gathers relations into one request. Tests replace them to tick by hand.
class TimelineTimers {
  const TimelineTimers();

  Timer periodic(Duration every, void Function() tick) => Timer.periodic(every, (_) => tick());

  Timer once(Duration after, void Function() fire) => Timer(after, fire);
}

/// The posts the reader has been shown in this run of the app: `seen` is sent once per post per session (the
/// website keeps the last 300 ids in its session storage, `useTimelineSignals.ts`).
class SeenPosts {
  SeenPosts({this.capacity = 300});

  /// The app's one record, kept for as long as the app runs (a company switch builds a new controller over it).
  static final session = SeenPosts();

  final int capacity;
  // A set literal keeps insertion order (a LinkedHashSet): the oldest key is the first.
  final _keys = <String>{};

  /// Notes [key]; true when it was new.
  bool add(String key) {
    if (!_keys.add(key)) return false;
    if (_keys.length > capacity) _keys.remove(_keys.first);
    return true;
  }

  bool contains(String key) => _keys.contains(key);
}

/// A relation read that failed ([TimelineController.relationFailed]): when it may be asked again, and how many reads
/// of it in a row failed (each doubles the wait).
class _FailedRelation {
  const _FailedRelation(this.retryAt, this.streak);

  final DateTime retryAt;
  final int streak;
}

class _SignalRow {
  bool seen = false;
  int dwellMs = 0;
  bool expanded = false;
  bool photoOpened = false;

  bool get worthSending => seen || expanded || photoOpened || dwellMs >= TimelineController.signalWorthMs;
}

/// Home's timeline (HOME_TIMELINE.md §1.6–§1.15, `web_behaviour.md` §2–§13): the ranked feed, the rows between its
/// posts, the reader's actions on cards, the panels that take a card's place, the degrees beside names, the "New
/// posts" pill and the signals the ranking learns from. The one place the timeline's screens, sheets and post page
/// act through (read with `context.read/watch`, provided by `TimelineScope`).
///
/// Every action answers null when it worked or the API's sentence when it did not ([ApiError.message]), never an
/// exception. A card action patches the posts on screen in place and never reads the list again: a re-read re-ranks
/// the feed under the reader's thumb (owner, 26 Nov 2026, on the website).
class TimelineController extends ChangeNotifier {
  TimelineController(
    this.repository, {
    DateTime Function()? clock,
    this.timers = const TimelineTimers(),
    SeenPosts? seen,
    this.pageSize = 10,
  }) : _now = clock ?? DateTime.now,
       _seen = seen ?? SeenPosts.session {
    // A member blocked anywhere leaves at once: their posts, their comments, their reposted originals. Who is blocked
    // is kept ([blockedThisSession]) until an unblock.
    _blocks = BlockEvents.stream.listen((change) {
      if (change.blocked) {
        _blocked.add(change.memberId);
        _dropMember(change.memberId);
      } else {
        _blocked.remove(change.memberId);
      }
    });
    // A follow made anywhere (a profile, the Forums tab) shows on every card by that member.
    _follows = FollowEvents.stream.listen((change) => _markFollowing(change.memberId, change.follows));
    // A membership changed in the groups feature: Home's "Groups you may like" row of that group follows it.
    _groupChanges = GroupEvents.stream.listen(_onGroupChange);
    // A connection changed elsewhere (My Network, a member page, the search): the people module and the degrees follow.
    _networkChanges = NetworkEvents.stream.listen(_onNetworkChange);
  }

  final TimelineRepository repository;
  final TimelineTimers timers;

  /// How many posts a page asks for (the website's 10); kept the same on every page of one ranking.
  final int pageSize;

  final DateTime Function() _now;
  final SeenPosts _seen;
  late final StreamSubscription<BlockChange> _blocks;
  late final StreamSubscription<FollowChange> _follows;
  late final StreamSubscription<GroupStandingChange> _groupChanges;
  late final StreamSubscription<NetworkChange> _networkChanges;

  /// How often what the reader did on screen is sent (`FLUSH_EVERY_MS`).
  static const signalFlushEvery = Duration(seconds: 5);

  /// How often the server is asked whether new posts went up while Home is on screen.
  static const updatesEvery = Duration(seconds: 60);

  /// The window in which relation asks gather into one request (`relationLoader.ts`).
  static const relationWindow = Duration(milliseconds: 10);

  /// At most this many ids a relations request, and signals a signals request (the API refuses more).
  static const batchMax = 50;

  /// One stretch of a post on screen counts at most this long (`STRETCH_CAP_MS`).
  static const stretchCapMs = 30000;

  /// A post's dwell is reported at most this long at once (`dwellReportCapMs`).
  static const dwellReportCapMs = 60000;

  /// A post only seen for less than this keeps adding up before it is sent (`WORTH_SENDING_MS`).
  static const signalWorthMs = 3000;

  /// How long a failed "load the next page" waits before the scroll may ask again.
  static const loadMoreRetryAfter = Duration(seconds: 10);

  /// The People you may know row asks for this many (it shows three; "Show all" lists them).
  static const peopleLimit = 8;

  /// The Groups you may like row's.
  static const groupsLimit = 3;

  /// The most people a post may be sent to at once (`MAX_RECIPIENTS`).
  static const sendMax = 15;

  /// What a failed hide, mute or their Undo says (the website's `hideFailed`, HOME_TIMELINE §1.8).
  static const hideFailed = 'The post could not be removed from your timeline. Try again.';

  /// What reacting to the reader's own post awaiting review says (`reactionsOpenAfterApproval`).
  static const reactionsOpenAfterApproval = 'Reactions open once a moderator approves this post.';

  /// What a repost of a post that may not be reposted says (`feed.RepostDialog.failed`).
  static const repostFailed = 'The post could not be reposted. Try again.';

  /// After a relation read fails, how long before that member's relation is asked again ([loadRelation]; a build
  /// never asks again, and a pull to refresh forgets every failure). Each failure in a row doubles it, up to
  /// [relationRetryMax], so a phone offline or a busy server is not asked in a loop (the route allows 120 a minute).
  static const relationRetryAfter = Duration(seconds: 30);

  /// The longest wait after failed relation reads.
  static const relationRetryMax = Duration(minutes: 5);

  // What an action only the LinkedIn pass's API takes says on portal `main` (dev.icr.org.in), where the controller
  // refuses it before any request; the screens do not offer it there (HOME_TIMELINE §1.14).

  /// The poll's Undo: `main` has no `DELETE …/poll/vote` (a vote there stays, as on the website).
  static const voteUndoUnavailable = 'Taking back a vote is not available yet.';

  /// A comment of only a picture: `main` refuses an empty comment, in these words.
  static const writeSomething = 'Write something before posting.';

  /// Deleting someone else's comment on the reader's own post: `main` lets only its writer or a moderator.
  static const deleteOwnCommentsOnly = 'You can only delete your own comments.';

  /// "I don't want to see this" on a comment.
  static const commentHidingUnavailable = 'Hiding a comment is not available yet.';

  /// `Hide posts by <name>`.
  static const mutingUnavailable = 'Hiding posts by a member is not available yet.';

  /// Love and Funny ([linkedinOnlyReactions]; `main` answers 400).
  static const reactionUnavailable = 'This reaction is not available yet.';

  // --- state -----------------------------------------------------------------------------------------------------

  List<FeedPost> _posts = const [];
  bool _loading = false;
  bool _loadingMore = false;
  bool _hasMore = false;
  bool _started = false;
  bool _loadedOnce = false;
  bool _disposed = false;
  DateTime? _pageReadAt;
  int _page = 0;
  int _generation = 0;
  DateTime? _asOf;
  DateTime? _loadMoreBlockedUntil;
  String? _error;
  TimelineSort _sort = TimelineSort.top;
  int _unread = 0;

  List<RailRow> _rails = const [];
  List<PersonSuggestion> _people = const [];
  List<GroupSuggestion> _groups = const [];

  TimelineCapabilities _caps = const TimelineCapabilities();

  int _newPosts = 0;
  Timer? _updatesTimer;
  DateTime? _lastUpdatesCheck;

  bool _visible = true;
  bool _appActive = true;

  final Set<String> _hidden = {};
  final Set<String> _reported = {};
  final Map<String, FeedAuthor> _muted = {};
  final Set<String> _busy = {};

  final Map<String, Relation?> _relations = {};

  /// Members whose last relation read failed: not asked again from a build, nor by [loadRelation] before their wait
  /// is over; a pull to refresh forgets them.
  final Map<String, _FailedRelation> _relationsFailed = {};
  final List<String> _relationQueue = [];

  /// Ids queued or on their way: a card rebuilt while its relation is being read must not ask again.
  final Set<String> _relationsAsked = {};
  final Map<String, Completer<Relation?>> _relationWaiters = {};
  Timer? _relationTimer;

  final Map<String, ReplyState> _threads = {};
  final Map<String, int> _threadGeneration = {};

  /// The posts read whole by their slug (`GET /forum/threads/:slug`): the post page's copy of a post opened from a
  /// link, a notification, search or a repost's box, which the loaded pages may not hold, and the whole words of a
  /// feed post. Live copies: every action changes them as it changes the feed's ([_patch]), [postById] answers from
  /// them after the feed, and a post deleted (or whose author is blocked) leaves them.
  final Map<String, FeedPost?> _whole = {};

  /// The posts read outside Home's feed and handed in by [adopt] (a group's list), by id: live copies as [_whole]'s
  /// are, so a card on a group's page follows every action as Home's does. Home never draws them ([entries] reads
  /// the feed's posts only).
  final Map<String, FeedPost> _adopted = {};

  /// The members the reader blocked this session and has not unblocked since ([BlockEvents]).
  final Set<String> _blocked = {};

  final Map<String, _SignalRow> _signalRows = {};
  final Set<String> _onScreen = {};
  final Map<String, DateTime> _since = {};
  Timer? _flushTimer;

  // --- reading -----------------------------------------------------------------------------------------------------

  /// The reader.
  String? get viewerId => repository.viewerId;

  /// Every item the feed holds, in the server's order (a hidden one keeps its place for its panel).
  List<FeedPost> get posts => _posts;

  /// True while page 1 is being read (the first load, a pull to refresh, the "New posts" pill).
  bool get loading => _loading;

  /// True while the next page is being read (the spinner under the last post).
  bool get loadingMore => _loadingMore;

  /// More pages follow; false once the end is reached ("You have seen every post on your timeline.").
  bool get hasMore => _hasMore;

  /// The API's sentence when page 1 could not be read: the error state when there are no posts, else a snackbar.
  String? get error => _error;

  /// Nothing to show and nothing wrong: the empty state.
  bool get isEmpty => !_loading && _error == null && _posts.isEmpty && _loadedOnce;

  /// The moment page 1 fixed, which every later page and the new-posts check send back.
  DateTime? get asOf => _asOf;

  /// The order asked for. Home offers no choice (LinkedIn Android has none); it stays for later.
  TimelineSort get sort => _sort;

  /// The reader's unread notifications, for the bell when the live count has not come yet.
  int get unread => _unread;

  /// The four rows of records, as the API ranked them for the reader.
  List<RailRow> get rails => _rails;

  /// People you may know (the row shows three; "Show all" lists them all).
  List<PersonSuggestion> get people => _people;

  /// Groups you may like.
  List<GroupSuggestion> get groups => _groups;

  /// What the server can do.
  TimelineCapabilities get capabilities => _caps;

  /// Posts that went up since page 1 was read: the "N new posts" pill while above 0.
  int get newPostsCount => _newPosts;

  /// The row of records of [kind], when it has any.
  RailRow? railOf(RailKind kind) {
    for (final row in _rails) {
      if (row.kind == kind && row.items.isNotEmpty) return row;
    }
    return null;
  }

  /// The posts with the rows between them, as the screen draws them ([timelineModuleSlots]).
  List<TimelineEntry> get entries {
    final out = <TimelineEntry>[];
    for (var i = 0; i < _posts.length; i++) {
      out.add(TimelinePostEntry(_posts[i], i));
      final slot = timelineModuleSlots[i];
      if (slot == null) continue;
      final module = _moduleEntry(slot);
      if (module != null) out.add(module);
    }
    return out;
  }

  TimelineModuleEntry? _moduleEntry(TimelineModuleKind kind) {
    RailRow? rail(RailKind k) => railOf(k);
    return switch (kind) {
      TimelineModuleKind.people => _people.isEmpty ? null : const TimelineModuleEntry(TimelineModuleKind.people),
      TimelineModuleKind.groups => _groups.isEmpty ? null : const TimelineModuleEntry(TimelineModuleKind.groups),
      TimelineModuleKind.jobs => _railEntry(kind, rail(RailKind.jobs)),
      TimelineModuleKind.learning => _railEntry(kind, rail(RailKind.learning)),
      TimelineModuleKind.marketplace => _railEntry(kind, rail(RailKind.marketplace)),
      TimelineModuleKind.mentors => _railEntry(kind, rail(RailKind.mentors)),
    };
  }

  static TimelineModuleEntry? _railEntry(TimelineModuleKind kind, RailRow? row) =>
      row == null ? null : TimelineModuleEntry(kind, rail: row);

  /// The post with [id] as the controller holds it now: a feed item, an original inside a wordless repost, a post
  /// read by its slug for its own page (a link's, a notification's, a repost box's) that the feed does not hold, or a
  /// post a group's list read ([adopt]), so that page's card follows every action as a feed card does. The feed's copy
  /// comes first. Null once it has left (deleted, its author blocked).
  FeedPost? postById(String id) {
    for (final p in _posts) {
      if (p.id == id) return p;
    }
    for (final p in _posts) {
      if (p.original?.id == id) return p.original;
    }
    for (final p in _whole.values) {
      if (p == null) continue;
      if (p.id == id) return p;
      if (p.original?.id == id) return p.original;
    }
    final adopted = _adopted[id];
    if (adopted != null) return adopted;
    for (final p in _adopted.values) {
      if (p.original?.id == id) return p.original;
    }
    return null;
  }

  /// The members the reader blocked this session and has not unblocked since, as a copy. Their posts left every list
  /// at the block; a list whose later reads may still carry them (a group's, which the forum fills for a moderator
  /// without its block clause) leaves them out with this.
  Set<String> get blockedThisSession => Set.unmodifiable(_blocked);

  /// Keeps [posts] read outside Home's feed (a group's list) so postById answers them, every card action patches
  /// them and the post page opens on them, as on Home's own. One copy of each post: a post the controller already
  /// holds (a feed item, an original inside a wordless repost, a copy read by its slug, an earlier adopted copy)
  /// takes the fresh copy whole, keeping only that copy's `reason` (Home's ranking) and its whole words when the
  /// fresh one holds only the excerpt. A post the reader deleted this session is skipped. Notifies once.
  void adopt(Iterable<FeedPost> posts) {
    final incoming = [
      for (final p in posts)
        if (!_gone.contains(p.id)) p,
    ];
    if (incoming.isEmpty) return;
    // Every post the read carries: the originals inside wordless reposts are fresh copies of those posts too.
    final fresh = <String, FeedPost>{};
    for (final p in incoming) {
      fresh[p.id] = p;
      final original = p.original;
      if (original != null && !_gone.contains(original.id)) fresh.putIfAbsent(original.id, () => original);
    }
    // What the controller held of each before the read: the adopted copy keeps what only that copy knew.
    final before = {for (final p in incoming) p.id: postById(p.id)};
    FeedPost renew(FeedPost held) {
      final read = fresh[held.id];
      if (read != null) return _kept(held, read);
      final original = held.original;
      final readOriginal = original == null ? null : fresh[original.id];
      return readOriginal == null ? held : held.copyWith(original: _kept(original!, readOriginal));
    }

    _posts = [for (final p in _posts) renew(p)];
    _whole.updateAll((_, p) => p == null ? null : renew(p));
    _adopted.updateAll((_, p) => renew(p));
    for (final p in incoming) {
      final old = before[p.id];
      _adopted[p.id] = old == null ? p : _kept(old, p);
    }
    notifyListeners();
  }

  /// [fresh] (a new read of the post [old] is a copy of) whole, keeping only what the read cannot know: [old]'s
  /// reason (Home's ranking) and its whole words when [fresh] holds only the list's excerpt; the same for the
  /// original inside a wordless repost.
  static FeedPost _kept(FeedPost old, FeedPost fresh) {
    var out = fresh.copyWith(reason: old.reason);
    if (!fresh.hasWholeText && old.hasWholeText) {
      out = out.copyWith(bodyHtml: old.bodyHtml, body: old.body, mentions: old.mentions);
    }
    final oldOriginal = old.original;
    final freshOriginal = fresh.original;
    if (oldOriginal != null && freshOriginal != null && oldOriginal.id == freshOriginal.id) {
      out = out.copyWith(original: _kept(oldOriginal, freshOriginal));
    }
    return out;
  }

  /// Whether [item] is the reader's own (no line above it, no X, no "Not interested", no signals).
  bool isOwn(FeedPost item) => viewerId != null && item.author.id == viewerId;

  /// What takes [item]'s place, if anything: a report first, then its author's posts hidden, then the post hidden.
  PostPanel? panelOf(FeedPost item) {
    if (_reported.contains(item.id)) return PostPanel.reported;
    if (_muted.containsKey(item.author.id)) return PostPanel.muted;
    if (_hidden.contains(item.id)) return PostPanel.hidden;
    return null;
  }

  /// The request that put [item]'s panel there (or takes it away) is still out: its Undo waits.
  bool panelBusy(FeedPost item) => _busy.contains(item.id) || _busy.contains('author:${item.author.id}');

  // --- loading -----------------------------------------------------------------------------------------------------

  /// Reads the feed for the first time: what the server can do, page 1 with its rows, and the bell's count.
  Future<void> start() async {
    if (_started) return;
    _started = true;
    _applyVisibility(wasLive: false);
    await Future.wait([_probe(), refresh(), _loadUnread()]);
  }

  /// Pull to refresh: page 1 afresh (a new ranking), its rows, the bell, and the server check if it never answered.
  Future<void> pullToRefresh() async {
    _relationsFailed.clear();
    await Future.wait([if (!_caps.probed) _probe(), refresh(), _loadUnread()]);
  }

  /// The "N new posts" pill: page 1 again (the screen then scrolls to the top).
  Future<void> showNewPosts() => refresh();

  /// Changes the order and reads page 1 in it. Home offers no choice; kept for later.
  Future<void> setSort(TimelineSort sort) async {
    if (sort == _sort) return;
    _sort = sort;
    await refresh();
  }

  /// Reads page 1: a new ranking and a new [asOf]. What is on screen stays until it comes (a refresh does not blank
  /// the list); an answer that arrives after a newer read began is dropped.
  Future<void> refresh() async {
    final generation = ++_generation;
    _loading = true;
    _loadingMore = false;
    _error = null;
    _newPosts = 0;
    _stopUpdates();
    notifyListeners();
    unawaited(_loadModules(generation));
    try {
      final page = await repository.page(page: 1, limit: pageSize, sort: _sort);
      if (generation != _generation) return;
      _posts = _fresh(page.posts, const {});
      _page = 1;
      _asOf = page.asOf;
      _hasMore = page.hasNext;
      _loadMoreBlockedUntil = null;
      _loadedOnce = true;
      _pageReadAt = _now();
      _lastUpdatesCheck = null;
    } catch (e) {
      if (generation != _generation) return;
      _error = ApiError.from(e).message;
    } finally {
      if (generation == _generation) {
        _loading = false;
        notifyListeners();
        _startUpdates();
      }
    }
  }

  /// Reads the next page of the same ranking (page 1's [asOf], the same size), adds the posts not already there (a
  /// server on portal `main` ranks each page afresh and can repeat one) and drops what the reader took off their
  /// timeline (a frozen ranking still carries those). A failed read lets the scroll ask again after a pause.
  Future<void> loadMore() async {
    if (_loading || _loadingMore || !_hasMore || _asOf == null) return;
    final blocked = _loadMoreBlockedUntil;
    if (blocked != null && _now().isBefore(blocked)) return;
    final generation = _generation;
    _loadingMore = true;
    notifyListeners();
    try {
      final page = await repository.page(page: _page + 1, limit: pageSize, sort: _sort, asOf: _asOf);
      if (generation != _generation) return;
      _posts = [
        ..._posts,
        ..._fresh(page.posts, {for (final p in _posts) p.id}),
      ];
      _page += 1;
      _hasMore = page.hasNext;
    } catch (_) {
      if (generation != _generation) return;
      _loadMoreBlockedUntil = _now().add(loadMoreRetryAfter);
    } finally {
      if (generation == _generation) {
        _loadingMore = false;
        notifyListeners();
      }
    }
  }

  /// [incoming] without the posts already held ([held]), repeats, and what the reader took off their timeline.
  List<FeedPost> _fresh(List<FeedPost> incoming, Set<String> held) {
    final seen = {...held};
    return [
      for (final p in incoming)
        if (seen.add(p.id) && !_hidden.contains(p.id) && !_reported.contains(p.id) && !_muted.containsKey(p.author.id))
          p,
    ];
  }

  /// The rows between posts, read with each page 1. A row that fails is left out; nothing else waits for them.
  Future<void> _loadModules(int generation) async {
    final rails = _quietly(repository.rails, const <RailRow>[]);
    final people = _quietly(() => repository.suggestions(limit: peopleLimit), const <PersonSuggestion>[]);
    final groups = _quietly(() => repository.groupSuggestions(limit: groupsLimit), const <GroupSuggestion>[]);
    final read = (await rails, await people, await groups);
    if (generation != _generation) return;
    _rails = read.$1;
    _people = read.$2;
    _groups = read.$3;
    notifyListeners();
  }

  static Future<T> _quietly<T>(Future<T> Function() read, T fallback) async {
    try {
      return await read();
    } catch (_) {
      return fallback;
    }
  }

  Future<void> _loadUnread() async {
    try {
      _unread = await repository.unreadNotifications();
      notifyListeners();
    } catch (_) {
      // The bell keeps the live count it has.
    }
  }

  /// Asks once a session which server this is: the batch relations route exists only with the LinkedIn pass, so a
  /// 404 for the reader's own id means portal `main` (dev.icr.org.in). Any other failure leaves the question open;
  /// the next pull to refresh asks again.
  Future<void> _probe() async {
    final me = viewerId;
    if (me == null || _caps.probed) return;
    try {
      await repository.relations([me]);
      _caps = _caps.copyWith(linkedinPass: true, probed: true);
    } on ApiError catch (e) {
      if (e.statusCode != 404) return;
      _caps = _caps.copyWith(linkedinPass: false, probed: true);
    } catch (_) {
      return;
    }
    notifyListeners();
  }

  // --- on screen: visibility, new posts, signals --------------------------------------------------------------------

  bool get _live => _visible && _appActive && !_disposed;

  /// Home is on screen (true) or another tab or page covers it (false). Only while it shows are new posts checked for
  /// and time on screen counted; leaving sends what the reader did.
  void setVisible(bool visible) {
    if (visible == _visible) return;
    final was = _live;
    _visible = visible;
    _applyVisibility(wasLive: was);
  }

  /// The app came to the front (true) or went to the background (false): `TimelineScope` tells it.
  void setAppActive(bool active) {
    if (active == _appActive) return;
    final was = _live;
    _appActive = active;
    _applyVisibility(wasLive: was);
  }

  void _applyVisibility({required bool wasLive}) {
    if (!_started) return;
    final live = _live;
    if (live && !wasLive) {
      final now = _now();
      for (final id in _onScreen) {
        _since[id] = now;
      }
      _flushTimer ??= timers.periodic(signalFlushEvery, () => unawaited(flushSignals()));
      _startUpdates();
      // Back after a minute or more away: ask now rather than a minute from now.
      final last = _lastUpdatesCheck ?? _pageReadAt;
      if (last != null && _now().difference(last) >= updatesEvery) unawaited(checkForNewPosts());
    } else if (!live && wasLive) {
      _closeStretches();
      unawaited(flushSignals());
      _flushTimer?.cancel();
      _flushTimer = null;
      _stopUpdates();
    }
  }

  void _startUpdates() {
    if (!_caps.updates || _asOf == null || !_live || _updatesTimer != null) return;
    _updatesTimer = timers.periodic(updatesEvery, () => unawaited(checkForNewPosts()));
  }

  void _stopUpdates() {
    _updatesTimer?.cancel();
    _updatesTimer = null;
  }

  /// Asks how many posts went up since page 1 (`GET /timeline/updates?since=<asOf>`): the pill shows them. A 404
  /// (a server without the route) turns the pill off for the session; any other failure waits for the next check.
  Future<void> checkForNewPosts() async {
    final since = _asOf;
    if (since == null || !_caps.updates) return;
    final generation = _generation;
    _lastUpdatesCheck = _now();
    try {
      final n = await repository.updates(since);
      if (generation != _generation || _disposed) return;
      if (n != _newPosts) {
        _newPosts = n;
        notifyListeners();
      }
    } on ApiError catch (e) {
      if (e.statusCode != 404) return;
      _caps = _caps.copyWith(updates: false);
      _stopUpdates();
      notifyListeners();
    } catch (_) {
      // The next minute asks again.
    }
  }

  /// A card is on screen (at least half of it, or a stretch of it 45 % of the screen tall, `web_behaviour.md` §11):
  /// the first time in this session it is "seen", and its time on screen counts while Home shows. Never for the
  /// reader's own posts.
  void noteOnScreen(FeedPost item) {
    if (isOwn(item) || !_onScreen.add(item.id)) return;
    final key = '${viewerId ?? ''}|${item.id}';
    if (_seen.add(key)) _row(item.id).seen = true;
    if (_live) _since[item.id] = _now();
  }

  /// A card left the screen: its stretch is added (at most [stretchCapMs]).
  void noteOffScreen(FeedPost item) {
    if (!_onScreen.remove(item.id)) return;
    _closeStretch(item.id);
  }

  /// "… more" opened the rest of a post's words.
  void noteExpanded(FeedPost item) {
    if (!isOwn(item)) _row(item.id).expanded = true;
  }

  /// A photo of a post was opened full size.
  void notePhotoOpened(FeedPost item) {
    if (!isOwn(item)) _row(item.id).photoOpened = true;
  }

  _SignalRow _row(String id) => _signalRows.putIfAbsent(id, _SignalRow.new);

  void _closeStretch(String id) {
    final since = _since.remove(id);
    if (since == null) return;
    final ms = _now().difference(since).inMilliseconds;
    if (ms > 0) _row(id).dwellMs += ms > stretchCapMs ? stretchCapMs : ms;
  }

  void _closeStretches() {
    for (final id in _since.keys.toList()) {
      _closeStretch(id);
    }
  }

  /// Sends what the reader did (every 5 s while Home shows, and when it stops showing): the open stretches are added
  /// and started again, then every post seen, opened or looked at for [signalWorthMs] or more goes, at most
  /// [batchMax] a request; a shorter look keeps adding up. Fire and forget: a failed batch is not sent again.
  Future<void> flushSignals() async {
    if (_live) {
      final now = _now();
      for (final id in _since.keys.toList()) {
        _closeStretch(id);
        _since[id] = now;
      }
    }
    final batch = <TimelineSignal>[];
    for (final e in _signalRows.entries.toList()) {
      final row = e.value;
      if (!row.worthSending) continue;
      batch.add(
        TimelineSignal(
          threadId: e.key,
          seen: row.seen,
          dwellMs: row.dwellMs > dwellReportCapMs ? dwellReportCapMs : row.dwellMs,
          expanded: row.expanded,
          photoOpened: row.photoOpened,
        ),
      );
      _signalRows.remove(e.key);
    }
    for (var i = 0; i < batch.length; i += batchMax) {
      final chunk = batch.sublist(i, i + batchMax > batch.length ? batch.length : i + batchMax);
      try {
        await repository.signals(chunk);
      } catch (_) {
        // Signals only tune the ranking: a lost batch is not worth the reader's attention.
      }
    }
  }

  // --- degrees and relations ------------------------------------------------------------------------------------------

  /// The reader's relation to [userId] as far as it is known; null while it is being read ([relationPending]), when
  /// its read failed ([relationFailed]) or was answered with nothing (a profile that is not public), for the reader
  /// themselves, or on a server without the batch route (portal `main`). Asking gathers the ids asked within
  /// [relationWindow] into one request of at most [batchMax] (`relationLoader.ts`), and each answer is kept. Made to
  /// be called from build: an id on its way is not asked again, nor one whose read failed.
  Relation? relationOf(String userId) {
    if (userId.isEmpty || userId == viewerId) return null;
    if (_relations.containsKey(userId)) return _relations[userId];
    if (_caps.linkedinPass && !_relationsFailed.containsKey(userId)) _queueRelation(userId);
    return null;
  }

  /// [userId]'s relation is queued or on its way.
  bool relationPending(String userId) => _relationsAsked.contains(userId);

  /// The last read of [userId]'s relation failed (offline, a busy server) and none is on its way: it stays unknown —
  /// no degree, and [canComment] leaves the API to decide — until [loadRelation] asks again once its wait
  /// ([relationRetryAfter]) is over, or a pull to refresh.
  bool relationFailed(String userId) => _relationsFailed.containsKey(userId) && !_relationsAsked.contains(userId);

  /// "1st", "2nd" or "3rd+" beside [userId]'s name (the card adds " • "): [Relation.degreeLabel] once known. Only with
  /// the LinkedIn pass: portal `main` draws no degrees (HOME_TIMELINE §1.14), not even for a member whose relation a
  /// comment's Connect or an invitation put in the cache there.
  String? degreeLabelOf(String userId) => _caps.linkedinPass ? relationOf(userId)?.degreeLabel : null;

  /// [userId]'s relation, read now if it is not known: through the batch on the LinkedIn pass, else the single route
  /// (`GET /network/relation/:id`, on both servers). For a one-off question (a comment's Connect, who may comment).
  /// A read that failed is not repeated before its wait is over: null until then, so even a caller that asks on
  /// every build sends at most one request a wait.
  Future<Relation?> loadRelation(String userId) async {
    if (userId.isEmpty || userId == viewerId) return null;
    if (_relations.containsKey(userId)) return _relations[userId];
    final failed = _relationsFailed[userId];
    if (failed != null && _now().isBefore(failed.retryAt)) return null;
    if (_caps.linkedinPass) {
      final waiter = _relationWaiters.putIfAbsent(userId, Completer<Relation?>.new);
      _queueRelation(userId);
      return waiter.future;
    }
    try {
      final relation = await repository.relation(userId);
      _relations[userId] = relation;
      _relationsFailed.remove(userId);
      notifyListeners();
      return relation;
    } catch (_) {
      _failRelations([userId]);
      return null;
    }
  }

  void _queueRelation(String userId) {
    if (!_relationsAsked.add(userId)) return;
    _relationQueue.add(userId);
    _relationTimer ??= timers.once(relationWindow, () => unawaited(_flushRelations()));
  }

  Future<void> _flushRelations() async {
    _relationTimer = null;
    final ids = [..._relationQueue];
    _relationQueue.clear();
    for (var i = 0; i < ids.length; i += batchMax) {
      final chunk = ids.sublist(i, i + batchMax > ids.length ? ids.length : i + batchMax);
      try {
        final answer = await repository.relations(chunk);
        for (final id in chunk) {
          _relations[id] = answer[id];
          _relationsFailed.remove(id);
          _relationsAsked.remove(id);
          _relationWaiters.remove(id)?.complete(answer[id]);
        }
      } on ApiError catch (e) {
        if (e.statusCode == 404) {
          // No batch route: this is portal `main`. No degrees from here on, and the server reads as such. The members
          // are not marked failed: the single route still answers a one-off question about them.
          _caps = _caps.copyWith(linkedinPass: false, probed: true);
          _settleRelations(chunk);
        } else {
          _failRelations(chunk);
        }
      } catch (_) {
        _failRelations(chunk);
      }
    }
    if (!_disposed) notifyListeners();
  }

  /// [ids] are no longer on their way; whoever waits for one hears nothing.
  void _settleRelations(List<String> ids) {
    for (final id in ids) {
      _relationsAsked.remove(id);
      _relationWaiters.remove(id)?.complete(null);
    }
  }

  /// The read of [ids] failed: each waits [relationRetryAfter] before it is asked again, twice as long for each
  /// failure in a row before it (30 s, 1, 2, 4, then 5 min).
  void _failRelations(List<String> ids) {
    final now = _now();
    for (final id in ids) {
      final streak = (_relationsFailed[id]?.streak ?? 0) + 1;
      final wait = relationRetryAfter * (1 << (streak > 5 ? 4 : streak - 1));
      _relationsFailed[id] = _FailedRelation(now.add(wait > relationRetryMax ? relationRetryMax : wait), streak);
    }
    _settleRelations(ids);
  }

  // --- the reader's actions on a post ---------------------------------------------------------------------------------

  /// Like, or takes the reader's reaction back when they have one (the Like button's tap).
  Future<String?> toggleLike(FeedPost item) {
    final target = _target(item);
    return react(item, target.myReaction == null ? ReactionKind.like : null);
  }

  /// Reacts with [kind] (changing an earlier reaction), or takes the reaction back when it is null. The card shows it
  /// at once, LinkedIn's way (the total moves only when a reaction is added or taken back; the kind's count moves),
  /// and the API's refusal puts it back. A wordless repost's original is what is reacted to.
  Future<String?> react(FeedPost item, ReactionKind? kind) async {
    final before = _target(item);
    if (before.myReaction == kind) return null;
    if (before.pending) return reactionsOpenAfterApproval;
    if (!_offers(kind)) return reactionUnavailable;
    final moved = withReaction(before, kind);
    // A kind nobody gives any more leaves the counts, so the reactions sheet draws no empty tab for it.
    final after = moved.copyWith(
      reactionCounts: {
        for (final e in moved.reactionCounts.entries)
          if (e.value > 0) e.key: e.value,
      },
    );
    _patch(before.id, (p) => _withReactionOf(p, after));
    try {
      await repository.react(before.id, kind);
      return null;
    } catch (e) {
      _patch(before.id, (p) => _withReactionOf(p, before));
      return ApiError.from(e).message;
    }
  }

  /// Love and Funny are the LinkedIn pass's ([linkedinOnlyReactions]): portal `main` refuses them, so they are not
  /// sent there (its pickers leave them out).
  bool _offers(ReactionKind? kind) => kind == null || _caps.linkedinPass || !linkedinOnlyReactions.contains(kind);

  static FeedPost _withReactionOf(FeedPost p, FeedPost source) => p.copyWith(
    reactions: source.reactions,
    reactionKinds: source.reactionKinds,
    reactionCounts: source.reactionCounts,
    myReaction: source.myReaction,
    clearMyReaction: source.myReaction == null,
  );

  /// Saves the post, or takes it off the reader's saved posts; shown at once, put back on a refusal.
  Future<String?> toggleSave(FeedPost item) async {
    final target = _target(item);
    final saved = !target.saved;
    _patch(target.id, (p) => p.copyWith(saved: saved));
    try {
      await repository.setSaved(target.id, saved);
      return null;
    } catch (e) {
      _patch(target.id, (p) => p.copyWith(saved: !saved));
      return ApiError.from(e).message;
    }
  }

  /// Follows [author], or stops: every card by them shows it at once (the menu's `Follow <name>`/`Unfollow <name>`).
  Future<String?> setFollowing(FeedAuthor author, bool follow) async {
    if (author.id == viewerId) return null;
    _markFollowing(author.id, follow);
    try {
      await repository.setFollowing(author.id, follow);
      return null;
    } catch (e) {
      _markFollowing(author.id, !follow);
      return ApiError.from(e).message;
    }
  }

  /// `Follow <name>` on [item]'s author (the original's, on a wordless repost).
  Future<String?> follow(FeedPost item) => setFollowing(_target(item).author, true);

  /// `Unfollow <name>`.
  Future<String?> unfollow(FeedPost item) => setFollowing(_target(item).author, false);

  /// Every card by [memberId] shows the follow, the post page's too (its ⋮ offers `Unfollow <name>` at once), and so
  /// does the box of a repost with words that carries their post (the group card's "+ Follow" there leaves).
  void _markFollowing(String memberId, bool follows) {
    if (memberId == viewerId) return;
    RepostedPost? boxed(RepostedPost? r) =>
        r != null && r.author.id == memberId && r.showFollow == follows ? r.copyWith(showFollow: !follows) : null;
    FeedPost mark(FeedPost p) {
      var out = p;
      if (p.author.id == memberId && p.showFollow == follows) out = out.copyWith(showFollow: !follows);
      final box = boxed(p.repostOf);
      if (box != null) out = out.copyWith(repostOf: box);
      final original = p.original;
      if (original != null) {
        var marked = original;
        if (original.author.id == memberId && original.showFollow == follows) {
          marked = marked.copyWith(showFollow: !follows);
        }
        final originalBox = boxed(original.repostOf);
        if (originalBox != null) marked = marked.copyWith(repostOf: originalBox);
        if (!identical(marked, original)) out = out.copyWith(original: marked);
      }
      return out;
    }

    _rewrite(mark);
  }

  /// "X" and "Not interested": the card turns at once into its panel with Undo (`POST /timeline/hides`); a failure
  /// brings the card back and says [hideFailed]. Never on the reader's own post.
  Future<String?> hide(FeedPost item) async {
    if (isOwn(item) || _hidden.contains(item.id)) return null;
    _hidden.add(item.id);
    _busy.add(item.id);
    notifyListeners();
    try {
      await repository.hide(item.id);
      return null;
    } catch (_) {
      _hidden.remove(item.id);
      return hideFailed;
    } finally {
      _busy.remove(item.id);
      notifyListeners();
    }
  }

  /// "Not interested" in the menu: the same as the X.
  Future<String?> notInterested(FeedPost item) => hide(item);

  /// The hidden panel's Undo: the card comes back (`DELETE /timeline/hides/:id`).
  Future<String?> undoHide(FeedPost item) async {
    if (!_hidden.contains(item.id)) return null;
    _hidden.remove(item.id);
    _busy.add(item.id);
    notifyListeners();
    try {
      await repository.unhide(item.id);
      return null;
    } catch (_) {
      _hidden.add(item.id);
      return hideFailed;
    } finally {
      _busy.remove(item.id);
      notifyListeners();
    }
  }

  /// `Hide posts by <name>` (the LinkedIn pass): every card by [item]'s author turns into
  /// `You won’t see posts by <name> on your timeline.` with Undo, and their posts in later pages are left out
  /// (`POST /timeline/mutes`). Portal `main` has no such route: [mutingUnavailable], nothing sent.
  Future<String?> mute(FeedPost item) async {
    final author = item.author;
    if (isOwn(item) || _muted.containsKey(author.id)) return null;
    if (!_caps.linkedinPass) return mutingUnavailable;
    final key = 'author:${author.id}';
    _muted[author.id] = author;
    _busy.add(key);
    notifyListeners();
    try {
      await repository.mute(author.id);
      return null;
    } catch (_) {
      _muted.remove(author.id);
      return hideFailed;
    } finally {
      _busy.remove(key);
      notifyListeners();
    }
  }

  /// The muted panel's Undo: every card by the author comes back (`DELETE /timeline/mutes/:authorId`).
  Future<String?> undoMute(FeedPost item) async {
    final author = item.author;
    if (!_muted.containsKey(author.id)) return null;
    final key = 'author:${author.id}';
    _muted.remove(author.id);
    _busy.add(key);
    notifyListeners();
    try {
      await repository.unmute(author.id);
      return null;
    } catch (_) {
      _muted[author.id] = author;
      return hideFailed;
    } finally {
      _busy.remove(key);
      notifyListeners();
    }
  }

  /// The muted author whose panel [item] shows, for its sentence.
  FeedAuthor? mutedAuthorOf(FeedPost item) => _muted[item.author.id];

  /// The reader reported [item]: the card becomes "Thanks for reporting this post…", with no Undo.
  void markReported(FeedPost item) {
    if (_reported.add(item.id)) notifyListeners();
  }

  /// Sends the report form for [item] (the original, on a wordless repost) and, once sent, puts the reported panel in
  /// its place. The API's refusal stays in the form.
  Future<String?> reportPost(FeedPost item, ReportReason reason, {String? note}) async {
    try {
      await repository.report(threadId: _target(item).id, reason: reason, note: note);
      markReported(item);
      return null;
    } catch (e) {
      return ApiError.from(e).message;
    }
  }

  /// Sends the report form for a comment. The comment stays; the screen thanks the reader.
  Future<String?> reportReply(FeedReply reply, ReportReason reason, {String? note}) async {
    try {
      await repository.report(replyId: reply.id, reason: reason, note: note);
      return null;
    } catch (e) {
      return ApiError.from(e).message;
    }
  }

  /// "Repost instantly" (`POST /forum/threads`, a wordless POST): the original (the first post, for a repost of a
  /// repost) is marked as the reader's repost and its count goes up, as the website's `settleRepost` does; the feed
  /// is not read again. Only a [FeedPost.repostable] post.
  Future<String?> repostInstantly(FeedPost item) async {
    final card = _target(item);
    if (!card.repostable) return repostFailed;
    final originalId = card.repostOf?.id ?? card.id;
    try {
      final made = await repository.repost(card);
      _patch(originalId, (p) => p.copyWith(myRepostId: made.id, shares: (p.shares ?? 0) + 1));
      return null;
    } catch (e) {
      return ApiError.from(e).message;
    }
  }

  /// "Undo repost": deletes the reader's instant repost of [item]'s post (`myRepostId`, or the item itself when it
  /// is the reader's own "reposted this"); the count goes down and the reader's own repost leaves the feed.
  Future<String?> undoRepost(FeedPost item) async {
    final card = _target(item);
    final repostId = card.myRepostId ?? (item.original != null && isOwn(item) ? item.id : null);
    if (repostId == null) return null;
    try {
      await repository.deleteThread(repostId);
      _patch(card.id, (p) {
        final shares = (p.shares ?? 1) - 1;
        return p.copyWith(clearMyRepostId: true, shares: shares < 0 ? 0 : shares);
      });
      _posts = [
        for (final p in _posts)
          if (p.id != repostId) p,
      ];
      _keepWhole((p) => p.id == repostId ? null : p);
      notifyListeners();
      return null;
    } catch (e) {
      return ApiError.from(e).message;
    }
  }

  /// Votes in [item]'s poll ([optionIds]: one, or several on a multiple-choice poll): the server's poll replaces the
  /// card's. Not on a closed poll or thread.
  Future<String?> vote(FeedPost item, List<String> optionIds) async {
    final target = _target(item);
    final poll = target.poll;
    if (poll == null || !poll.acceptsVotes || optionIds.isEmpty) return null;
    try {
      final updated = await repository.vote(target.id, optionIds, open: poll.open);
      _patch(target.id, (p) => p.copyWith(poll: updated));
      return null;
    } catch (e) {
      return ApiError.from(e).message;
    }
  }

  /// The poll's "Undo" is offered for [item]: its poll holds the reader's vote and still takes votes, and the server
  /// can take a vote back (the LinkedIn pass; portal `main` has no `DELETE …/poll/vote`, and a vote there stays, as
  /// on the website, where a press never takes away the last pick either).
  bool canUndoVote(FeedPost item) {
    final poll = _target(item).poll;
    return _caps.linkedinPass && poll != null && poll.voted && poll.acceptsVotes;
  }

  /// The poll's "Undo" (the LinkedIn pass): the reader's vote is taken back while the poll is open. With nothing to
  /// take back, null; on portal `main`, [voteUndoUnavailable] and nothing sent.
  Future<String?> undoVote(FeedPost item) async {
    final target = _target(item);
    final poll = target.poll;
    if (poll == null || !poll.voted || !poll.acceptsVotes) return null;
    if (!_caps.linkedinPass) return voteUndoUnavailable;
    try {
      final updated = await repository.unvote(target.id, open: poll.open);
      _patch(target.id, (p) => p.copyWith(poll: updated));
      return null;
    } catch (e) {
      return ApiError.from(e).message;
    }
  }

  /// Deletes the reader's own [post] (`DELETE /forum/threads/:id`): it leaves the feed and the copies read by its
  /// slug (a link or a notification about it reads it again, and finds it gone), and reposts of it on screen say it
  /// is no longer available.
  Future<String?> deletePost(FeedPost post) async {
    try {
      await repository.deleteThread(post.id);
      _gone.add(post.id);
      FeedPost? kept(FeedPost p) {
        if (p.id == post.id) return null;
        if (p.original?.id == post.id) return p.copyWith(clearOriginal: true, repostGone: true);
        if (p.repostOf?.id == post.id) return p.copyWith(clearRepostOf: true, repostGone: true);
        return p;
      }

      _posts = [for (final p in _posts) ?kept(p)];
      _keepWhole(kept);
      _threads.remove(post.id);
      notifyListeners();
      return null;
    } catch (e) {
      return ApiError.from(e).message;
    }
  }

  /// "Who can comment on this post?" on the reader's own post. Portal `main` knows only on or off ([CommentScope.
  /// connections] is refused there without a request).
  Future<String?> setCommentScope(FeedPost post, CommentScope scope) async {
    if (scope == CommentScope.connections && !_caps.linkedinPass) {
      return 'Could not change who can comment. Try again.';
    }
    try {
      await repository.setCommentScope(post.id, scope, linkedinPass: _caps.linkedinPass);
      _patch(post.id, (p) => p.copyWith(commentScope: scope));
      return null;
    } catch (e) {
      return ApiError.from(e).message;
    }
  }

  /// What the post box says when the reader schedules a post on a server that cannot hold one (portal `main` would
  /// drop `scheduledFor` and post it at once).
  static const scheduleUnavailable = 'Scheduling is not available yet. Post it now, or try again later.';

  /// The post box's "Post" (and "Repost with thoughts"): writes it (`POST /forum/threads`) and, unless it is scheduled,
  /// puts it at the top of the feed ([insertOwnPost]). The post, or the API's sentence.
  Future<({FeedPost? post, String? error})> createPost(PostDraft draft) async {
    if (draft.scheduledFor != null && !_caps.linkedinPass) return (post: null, error: scheduleUnavailable);
    try {
      final post = await repository.createPost(draft, linkedinPass: _caps.linkedinPass);
      if (draft.scheduledFor == null) insertOwnPost(post);
      if (draft.repostOfId != null) {
        _patch(draft.repostOfId!, (p) => p.copyWith(shares: (p.shares ?? 0) + 1));
      }
      return (post: post, error: null);
    } catch (e) {
      return (post: null, error: ApiError.from(e).message);
    }
  }

  /// The post box's edit of the reader's own [post] (`PATCH /forum/threads/:id`): every card showing it changes
  /// ([replacePost]). [removeDocument] takes its document off.
  Future<({FeedPost? post, String? error})> updatePost(
    FeedPost post,
    PostDraft draft, {
    bool removeDocument = false,
  }) async {
    try {
      final saved = await repository.updatePost(
        post.id,
        draft,
        linkedinPass: _caps.linkedinPass,
        removeDocument: removeDocument,
      );
      replacePost(saved);
      // A copy read by its slug changed with the feed's, keeping the reader's own reaction and save (which the answer
      // lacks); a post never read whole keeps one now, so its "… more" and a link to it need no read. That copy is the
      // one the controller holds, just changed with the answer's words: [postById] answers it before a group list's
      // copy, and the answer lacks the reader's reaction and save as well as what only a list knows (the previewed
      // comment, the impressions, the reader's repost; decision 5 of GROUPS.md). The answer itself when none is held.
      final held = postById(saved.id);
      _whole.putIfAbsent(saved.slug, () => held == null ? saved : held.copyWith(detailLoaded: true));
      return (post: saved, error: null);
    } catch (e) {
      return (post: null, error: ApiError.from(e).message);
    }
  }

  /// A post the reader just wrote (the post box's answer): it leads the feed at once, without a re-read (the server
  /// leads Top with the reader's posts of the last hour anyway). It is the reader's own, whatever came with it.
  void insertOwnPost(FeedPost post) {
    _posts = [
      post.copyWith(reason: const TimelineReason(source: TimelineSource.own)),
      for (final p in _posts)
        if (p.id != post.id) p,
    ];
    notifyListeners();
  }

  /// The reader edited their post (the post box's answer): its words, media, audience and comment setting change on
  /// every card that shows it; what only the feed knows (why it was ranked, its impressions, the latest comment, the
  /// reader's repost) stays.
  void replacePost(FeedPost edited) {
    _patch(
      edited.id,
      (old) => old.copyWith(
        title: edited.title,
        body: edited.body,
        bodyHtml: edited.bodyHtml,
        tags: edited.tags,
        images: edited.images,
        imageAlts: edited.imageAlts,
        videos: edited.videos,
        mentions: edited.mentions,
        audience: edited.audience,
        commentScope: edited.commentScope,
        file: edited.file,
        clearFile: edited.file == null,
        poll: edited.poll,
      ),
    );
  }

  /// [item]'s post read whole (`GET /forum/threads/:slug`), read once and kept: for a discussion's "… more", a post on
  /// a server without `postHtml`, and the post page. Null when it cannot be read.
  Future<FeedPost?> fullPost(FeedPost item) => postBySlug(_target(item).slug);

  /// The post at `/community/<slug>` read whole, kept once read (a link's or a notification's post, the post page);
  /// null when it cannot be read, which is asked again next time. The copy kept follows every action as the feed's
  /// do ([postById] answers from it), so a page opened on it again shows the reader's latest Like, save or vote.
  ///
  /// [fresh] reads it again even when a copy is kept (a post page opening: others' comments and reactions since the
  /// first read show, verification of R30, 2 Dec 2026); the kept copy answers when that read fails. A read that lands
  /// after the reader deleted the post keeps nothing (a deleted post is not cached again).
  Future<FeedPost?> postBySlug(String slug, {bool fresh = false}) async {
    final kept = _whole[slug];
    if (kept != null && !fresh) return kept;
    try {
      final read = await repository.post(slug);
      if (_gone.contains(read.id)) return null;
      // Taken before the copy is kept, while [postById] still answers the copy the cards drew.
      final whole = _withListFacts(read);
      _whole[slug] = whole;
      if (kept != null && !_disposed) notifyListeners();
      return whole;
    } catch (_) {
      return kept;
    }
  }

  /// [read] (a post read by its slug, `GET /forum/threads/:slug`) with what only a list's copy of it knows, from the
  /// copy the controller holds ([postById]): the newest comment a card previews, the reader's instant repost (the
  /// repost sheet's "Undo repost"), its impressions and Home's reason. The read carries none of them, and [postById]
  /// answers the copy kept by its slug before a group list's ([adopt]), so the group's card would lose them after
  /// "Edit post", "… more" or the post page (GROUPS.md decision 5, §2.3.6, §2.3.7). Where the held copy has none, the
  /// read's own stays: nothing is invented.
  FeedPost _withListFacts(FeedPost read) {
    final held = postById(read.id);
    if (held == null) return read;
    return read.copyWith(
      latestReply: held.latestReply,
      myRepostId: held.myRepostId,
      impressions: held.impressions,
      reason: held.reason,
    );
  }

  /// Posts the reader deleted this session: a read of one still on its way when it was deleted is not kept.
  final _gone = <String>{};

  /// "… more" on a card that holds only an excerpt: reads the whole words and puts them on the card
  /// ([FeedPost.bodyHtml]), so they stay open. The sentence when they could not be read.
  Future<String?> loadWholeText(FeedPost item) async {
    final target = _target(item);
    if (target.hasWholeText) return null;
    final whole = await fullPost(item);
    if (whole == null) return 'Could not load the whole post. Try again.';
    _patch(target.id, (p) => p.copyWith(bodyHtml: whole.bodyHtml ?? '', body: whole.body, mentions: whole.mentions));
    return null;
  }

  /// Reposts older app builds wrote as words ([legacyQuoteOf]), by the repost's id: what each one quotes, once read.
  /// One not read yet has no entry (its box waits), nor has one whose read failed for want of a connection, which is
  /// asked again the next time its box is built.
  final Map<String, LegacyRepost> _legacy = {};
  final Map<String, Future<void>> _legacyReads = {};

  /// What [item], a repost an older app build wrote as words, quotes; null until [readLegacyRepost] has read it.
  LegacyRepost? legacyRepostOf(FeedPost item) => _legacy[item.id];

  /// Reads the original [item] quotes, once (owner, 29 Dec 2026: "the Repost should show like the LinkedIn Style"):
  /// first [item]'s whole words when the list's excerpt cut the quote's link off (the card then holds them, so the
  /// reposter's own words after the quote show too), then the original by its slug, kept as a post page's copy is
  /// ([postBySlug]) so the box opens on it at once. One since removed, or not the reader's to read, is gone.
  Future<void> readLegacyRepost(FeedPost item) {
    if (_legacy.containsKey(item.id)) return Future.value();
    return _legacyReads.putIfAbsent(item.id, () => _readLegacy(item).whenComplete(() => _legacyReads.remove(item.id)));
  }

  Future<void> _readLegacy(FeedPost item) async {
    var quote = legacyQuoteOf(item);
    if (quote != null && quote.slug == null && !item.hasWholeText) {
      if (await loadWholeText(item) != null) return;
      quote = legacyQuoteOf(postById(item.id) ?? item);
    }
    if (_disposed || quote == null) return;
    final slug = quote.slug;
    if (slug == null) {
      _settleLegacy(item.id, const LegacyRepost.gone());
      return;
    }
    try {
      final read = await repository.post(slug);
      if (_gone.contains(read.id)) {
        _settleLegacy(item.id, const LegacyRepost.gone());
        return;
      }
      if (!_disposed) _whole[slug] ??= _withListFacts(read);
      _settleLegacy(item.id, LegacyRepost.found(repostedFrom(read)));
    } catch (e) {
      // Not found or refused: removed, or not the reader's to read. Anything else is asked again later.
      final status = ApiError.from(e).statusCode;
      if (status == 403 || status == 404 || status == 410) _settleLegacy(item.id, const LegacyRepost.gone());
    }
  }

  void _settleLegacy(String id, LegacyRepost what) {
    if (_disposed) return;
    _legacy[id] = what;
    notifyListeners();
  }

  /// The post page opened on [item]: one view for its author's count (not the reader's own post).
  void recordView(FeedPost item) {
    final target = _target(item);
    if (target.author.id == viewerId) return;
    unawaited(repository.recordView(target.id).then((_) {}, onError: (_) {}));
  }

  /// A page of who reacted to [item] (newest first; one [kind] for a tab), for the reactions sheet, which reads a
  /// page at a time as it scrolls. Never throws: a failure is a page with [ReactorsPage.error].
  Future<ReactorsPage> reactors(FeedPost item, {ReactionKind? kind, int page = 1}) async {
    try {
      return await repository.reactors(_target(item).id, kind: kind, page: page);
    } catch (e) {
      return ReactorsPage.failed(ApiError.from(e).message);
    }
  }

  /// Who reacted to a comment.
  Future<ReactorsPage> replyReactors(FeedReply reply, {ReactionKind? kind, int page = 1}) async {
    try {
      return await repository.replyReactors(reply.id, kind: kind, page: page);
    } catch (e) {
      return ReactorsPage.failed(ApiError.from(e).message);
    }
  }

  // --- the network: connect, people you may know, groups ------------------------------------------------------------

  /// "Connect" (`POST /network/invitations`): the suggestion reads "Pending" at once, the relation is the API's answer
  /// ("Connected" when they had already invited the reader). An invitation already waiting counts as sent.
  Future<String?> connect(String userId, {String? note}) async {
    _setPersonState(userId, ConnectState.pending);
    try {
      final result = await repository.invite(userId, note: note);
      final connected = result.outcome == ConnectOutcome.connected;
      _relations[userId] =
          result.relation ?? Relation(state: connected ? RelationState.connected : RelationState.invitedByMe);
      _setPersonState(
        userId,
        connected ? ConnectState.connected : ConnectState.pending,
        invitationId: result.relation?.invitationId,
      );
      // The rest of the app follows (NETWORK.md D10): this repository writes the network without telling anyone.
      if (connected) {
        NetworkEvents.accepted(userId, source: this);
      } else {
        NetworkEvents.invited(userId, invitationId: result.relation?.invitationId, source: this);
      }
      return null;
    } on ApiError catch (e) {
      if (e.code == 'NETWORK.ALREADY_INVITED') return null;
      if (e.code == 'NETWORK.ALREADY_CONNECTED') {
        _relations[userId] = const Relation(state: RelationState.connected, degree: 1);
        _setPersonState(userId, ConnectState.connected);
        return null;
      }
      _setPersonState(userId, ConnectState.none);
      return e.message;
    } catch (e) {
      _setPersonState(userId, ConnectState.none);
      return ApiError.from(e).message;
    }
  }

  /// Withdraws the reader's invitation to [userId] (the "Pending" pill's dialog).
  Future<String?> withdraw(String userId) async {
    String? invitationId;
    for (final p in _people) {
      if (p.id == userId) invitationId = p.invitationId;
    }
    invitationId ??= _relations[userId]?.invitationId;
    if (invitationId == null) return null;
    try {
      await repository.withdrawInvitation(invitationId);
      _relations[userId] = const Relation(state: RelationState.none);
      _setPersonState(userId, ConnectState.none, clearInvitation: true);
      NetworkEvents.withdrawn(userId, invitationId: invitationId, source: this);
      return null;
    } catch (e) {
      return ApiError.from(e).message;
    }
  }

  /// `Do not suggest <name>`: the person leaves the row at once; a refusal brings them back.
  Future<String?> dismissPerson(PersonSuggestion person) async {
    final before = _people;
    _people = [
      for (final p in _people)
        if (p.id != person.id) p,
    ];
    notifyListeners();
    try {
      await repository.dismissSuggestion(person.id);
      NetworkEvents.dismissed(person.id, source: this);
      return null;
    } catch (e) {
      _people = before;
      notifyListeners();
      return ApiError.from(e).message;
    }
  }

  /// A connection changed elsewhere in the app (NETWORK.md D10; this controller's own steps set their state
  /// themselves): the people module's pill and the relation behind the degrees move in place. A removal forgets the
  /// relation, read again when a card asks, since the degree it leaves is the server's to say.
  void _onNetworkChange(NetworkChange change) {
    final id = change.userId;
    if (identical(change.source, this) || id.isEmpty || id == viewerId) return;
    if (change.kind == NetworkChangeKind.dismissed) {
      if (!_people.any((p) => p.id == id)) return;
      _people = [
        for (final p in _people)
          if (p.id != id) p,
      ];
      notifyListeners();
      return;
    }
    final known = _relations[id];
    if (known != null) {
      Relation moved(RelationState state, {int? degree, String? invitationId}) => Relation(
        state: state,
        degree: degree ?? known.degree,
        mutualCount: known.mutualCount,
        mutuals: known.mutuals,
        invitationId: invitationId,
        connections: known.connections,
      );
      switch (change.kind) {
        case NetworkChangeKind.invited:
          _relations[id] = moved(RelationState.invitedByMe, invitationId: change.invitationId);
        case NetworkChangeKind.accepted:
          _relations[id] = moved(RelationState.connected, degree: 1);
        case NetworkChangeKind.withdrawn:
        case NetworkChangeKind.ignored:
          _relations[id] = moved(RelationState.none);
        case NetworkChangeKind.removed:
          _relations.remove(id);
          _relationsFailed.remove(id);
        case NetworkChangeKind.dismissed:
          break;
      }
    }
    switch (change.kind) {
      case NetworkChangeKind.invited:
        _setPersonState(id, ConnectState.pending, invitationId: change.invitationId);
      case NetworkChangeKind.accepted:
        _setPersonState(id, ConnectState.connected, clearInvitation: true);
      case NetworkChangeKind.withdrawn:
      case NetworkChangeKind.ignored:
      case NetworkChangeKind.removed:
        _setPersonState(id, ConnectState.none, clearInvitation: true);
      case NetworkChangeKind.dismissed:
        break;
    }
  }

  void _setPersonState(String userId, ConnectState state, {String? invitationId, bool clearInvitation = false}) {
    _people = [
      for (final p in _people)
        p.id == userId ? p.copyWith(state: state, invitationId: invitationId, clearInvitation: clearInvitation) : p,
    ];
    notifyListeners();
  }

  /// "Join" (`POST /groups/:slug/join`): "Joined", or "Requested" for a group whose managers decide, at once; the
  /// API's outcome settles it. [note] goes to the managers.
  Future<String?> joinGroup(GroupSuggestion group, {String? note}) async {
    final guess = group.joinApproval == GroupJoinApproval.admin ? GroupJoinState.requested : GroupJoinState.joined;
    _setGroupState(group.id, guess);
    try {
      final outcome = await repository.joinGroup(group.slug, note: note);
      final requested = outcome == GroupJoinOutcome.requested;
      _setGroupState(group.id, requested ? GroupJoinState.requested : GroupJoinState.joined);
      // The groups feature's lists and pages follow (GROUPS.md §4.3 item 8).
      GroupEvents.changed(
        GroupStandingChange(
          slug: group.slug,
          standing: requested ? GroupStanding.requested : GroupStanding.active,
          role: requested ? null : GroupRole.member,
          source: GroupEventSource.timeline,
        ),
      );
      return null;
    } catch (e) {
      _setGroupState(group.id, group.state);
      return ApiError.from(e).message;
    }
  }

  /// Leaves a group the reader just joined, or takes the request back (`POST /groups/:slug/leave`).
  Future<String?> leaveGroup(GroupSuggestion group) async {
    final before = group.state;
    _setGroupState(group.id, GroupJoinState.none);
    try {
      await repository.leaveGroup(group.slug);
      GroupEvents.changed(GroupStandingChange(slug: group.slug, source: GroupEventSource.timeline));
      return null;
    } catch (e) {
      _setGroupState(group.id, before);
      return ApiError.from(e).message;
    }
  }

  void _setGroupState(String id, GroupJoinState state) {
    _groups = [for (final g in _groups) g.id == id ? g.copyWith(state: state) : g];
    notifyListeners();
  }

  /// A membership changed in the groups feature (a group's page, a list, the flows Home's row runs): that group's
  /// "Groups you may like" row reads it (ACTIVE joined, REQUESTED requested, anything else none). What this controller
  /// said itself is skipped.
  void _onGroupChange(GroupStandingChange change) {
    if (change.source == GroupEventSource.timeline) return;
    final state = switch (change.standing) {
      GroupStanding.active => GroupJoinState.joined,
      GroupStanding.requested => GroupJoinState.requested,
      _ => GroupJoinState.none,
    };
    if (!_groups.any((g) => g.slug == change.slug && g.state != state)) return;
    _groups = [for (final g in _groups) g.slug == change.slug ? g.copyWith(state: state) : g];
    notifyListeners();
  }

  // --- sending a post -----------------------------------------------------------------------------------------------

  /// A page of the reader's connections for the Send sheet (newest first, [search] over their names). Never throws.
  Future<ConnectionsPage> connections({String search = '', int page = 1}) async {
    try {
      return await repository.connections(search: search, page: page);
    } catch (e) {
      return ConnectionsPage.failed(ApiError.from(e).message);
    }
  }

  /// "Send": [item]'s post goes to each of [personIds] (at most [sendMax]) as a message, the reader's [note] on the
  /// first line and the post's plain address on the next (`POST /messaging/conversations` per person, as the
  /// website's Send does). Says who got it, who did not, and the API's last refusal.
  Future<SendResult> send(FeedPost item, List<String> personIds, {String note = ''}) async {
    final link = postUrl(_target(item)).toString();
    final message = note.trim().isEmpty ? link : '${note.trim()}\n$link';
    final sent = <String>[];
    final failed = <String>[];
    String? error;
    for (final id in personIds.take(sendMax)) {
      try {
        await repository.sendMessage(id, message);
        sent.add(id);
      } catch (e) {
        failed.add(id);
        error = ApiError.from(e).message;
      }
    }
    return SendResult(sent: sent, failed: failed, error: error);
  }

  // --- comments ----------------------------------------------------------------------------------------------------------

  /// [item]'s comments as last read (the original's, on a wordless repost).
  ReplyState repliesOf(FeedPost item) => _threads[_target(item).id] ?? const ReplyState();

  /// Reads [item]'s comments from the first page, in [sort] (or the order last asked). With the LinkedIn pass the
  /// server sorts and pages top-level comments; portal `main` has no sort, so one page of every reply is read and
  /// sorted here ("Most relevant": most liked first, newest breaking ties; "Most recent": newest first).
  Future<void> loadReplies(FeedPost item, {ReplySort? sort}) async {
    final post = _target(item);
    final current = _threads[post.id] ?? const ReplyState();
    final order = sort ?? current.sort;
    final generation = (_threadGeneration[post.id] ?? 0) + 1;
    _threadGeneration[post.id] = generation;
    _threads[post.id] = current.copyWith(
      sort: order,
      loading: true,
      loadingMore: false,
      replies: order == current.sort ? null : const [],
      clearError: true,
    );
    notifyListeners();
    try {
      final serverSorts = _caps.linkedinPass;
      final page = await repository.replies(
        post.slug,
        sort: serverSorts ? order : null,
        page: 1,
        limit: serverSorts ? 10 : 100,
      );
      if (_threadGeneration[post.id] != generation) return;
      final replies = _visibleReplies(page.replies);
      _threads[post.id] = ReplyState(
        replies: serverSorts ? replies : sortReplies(replies, order),
        sort: order,
        page: 1,
        total: page.total,
        hasMore: serverSorts && page.hasMore,
      );
    } catch (e) {
      if (_threadGeneration[post.id] != generation) return;
      _threads[post.id] = (_threads[post.id] ?? const ReplyState()).copyWith(
        loading: false,
        error: ApiError.from(e).message,
      );
    }
    notifyListeners();
  }

  /// The next page of [item]'s comments (the LinkedIn pass pages them; `main`'s one page holds them all).
  Future<void> loadMoreReplies(FeedPost item) async {
    final post = _target(item);
    final current = _threads[post.id];
    if (current == null || !current.hasMore || current.loading || current.loadingMore) return;
    final generation = _threadGeneration[post.id] ?? 0;
    final next = current.page + 1;
    _threads[post.id] = current.copyWith(loadingMore: true);
    notifyListeners();
    try {
      final page = await repository.replies(post.slug, sort: current.sort, page: next, limit: 10);
      if (_threadGeneration[post.id] != generation) return;
      // Added to the comments as they are now, not as they were when the page was asked for: one sent, liked,
      // edited, deleted or hidden meanwhile stays so (and one pushed from page 1 into this page is not drawn twice).
      final latest = _threads[post.id];
      if (latest == null) return; // the post was deleted meanwhile
      final held = {for (final r in latest.replies) r.id};
      _threads[post.id] = latest.copyWith(
        replies: [
          ...latest.replies,
          for (final r in _visibleReplies(page.replies))
            if (!held.contains(r.id)) r,
        ],
        page: next,
        hasMore: page.hasMore,
        total: page.total,
        loadingMore: false,
      );
    } catch (e) {
      if (_threadGeneration[post.id] != generation) return;
      final latest = _threads[post.id];
      if (latest == null) return;
      _threads[post.id] = latest.copyWith(loadingMore: false, error: ApiError.from(e).message);
    }
    notifyListeners();
  }

  /// [replies] in [sort], top-level comments only (each one's replies keep the server's order): what the comments
  /// sheet shows on a server that cannot sort.
  static List<FeedReply> sortReplies(List<FeedReply> replies, ReplySort sort) {
    final sorted = [...replies];
    int newest(FeedReply a, FeedReply b) {
      final byTime = b.createdAt.compareTo(a.createdAt);
      return byTime != 0 ? byTime : a.id.compareTo(b.id);
    }

    sorted.sort(
      sort == ReplySort.recent
          ? newest
          : (a, b) {
              final byLikes = b.likes.compareTo(a.likes);
              return byLikes != 0 ? byLikes : newest(a, b);
            },
    );
    return sorted;
  }

  /// A read's comments without the ones the reader hid before (and their replies): the screens never draw those.
  static List<FeedReply> _visibleReplies(List<FeedReply> replies) => [
    for (final r in replies)
      if (!r.hiddenByMe) r.children.isEmpty ? r : r.copyWith(children: _visibleReplies(r.children)),
  ];

  /// Whether the reader may comment on [item]'s post, as far as the app can tell; the comment bar draws the box when
  /// true. False for comments off, a locked discussion or a post awaiting review. With Connections only: true for
  /// the author and a connection; false once the author's relation is known to be anything else (the bar says
  /// LinkedIn's sentence instead); and true while it is not known — still on its way ([relationPending]), failed
  /// ([relationFailed]), answered with nothing, or a server that cannot say — as the website's `useCommentAccess`
  /// shows the box then: the API has the last word, and its 403 `FORUM.COMMENTS_CONNECTIONS` sentence is shown
  /// ([sendReply]). Safe to call on every build: the relation is asked once, batched, and never again after a failure.
  bool canComment(FeedPost item) {
    final post = _target(item);
    if (post.locked || post.pending) return false;
    return switch (post.commentScope) {
      CommentScope.anyone => true,
      CommentScope.nobody => false,
      CommentScope.connections => post.author.id == viewerId || (relationOf(post.author.id)?.isConnected ?? true),
    };
  }

  /// Whether the reader may delete [reply] under [item]'s post: its writer (or a moderator, `canEdit`), and with the
  /// LinkedIn pass the post's author, who may delete anyone's comment on their post (portal `main` lets only the
  /// writer or a moderator: 403 "You can only delete your own replies.").
  bool canDeleteReply(FeedPost item, FeedReply reply) =>
      reply.canEdit || (_caps.linkedinPass && _target(item).author.id == viewerId);

  /// A comment may be only a picture (the LinkedIn pass): the comment box sends a photo with no words only while
  /// this holds; portal `main` refuses an empty comment ([sendReply] answers [writeSomething] there, nothing sent).
  bool get offersPictureOnlyComments => _caps.linkedinPass;

  /// Writes a comment on [item]'s post, or a reply to [parentId]: words ([text], its [mentions] as links) and/or one
  /// picture ([photo], uploaded through the forum first; alone only where [offersPictureOnlyComments]). The new
  /// comment is drawn first, a reply last under its comment, and the card's count goes up. A 403 about who may
  /// comment also settles the card's setting.
  Future<String?> sendReply(
    FeedPost item,
    String text, {
    String? parentId,
    List<Mention> mentions = const [],
    ForumAttachment? photo,
  }) async {
    final post = _target(item);
    if (text.trim().isEmpty && photo == null) return null;
    if (text.trim().isEmpty && !offersPictureOnlyComments) return writeSomething;
    final html = text.trim().isEmpty ? '' : mentionedHtml(text, mentions);
    try {
      final reply = await repository.reply(post.id, bodyHtml: html, parentId: parentId, attachment: photo);
      final state = _threads[post.id] ?? const ReplyState();
      _threads[post.id] = state.copyWith(
        replies: parentId == null
            ? [reply, ...state.replies]
            : mapReplies(state.replies, parentId, (r) => r.copyWith(children: [...r.children, reply])),
        total: parentId == null ? state.total + 1 : state.total,
      );
      // The count moves on every copy of the card; the comments are redrawn even where no copy holds the post.
      if (!_patch(post.id, (p) => p.copyWith(comments: p.comments + 1))) notifyListeners();
      return null;
    } on ApiError catch (e) {
      if (e.code == 'FORUM.COMMENTS_OFF') _patch(post.id, (p) => p.copyWith(commentScope: CommentScope.nobody));
      if (e.code == 'FORUM.COMMENTS_CONNECTIONS') {
        _patch(post.id, (p) => p.copyWith(commentScope: CommentScope.connections));
      }
      return e.message;
    } catch (e) {
      return ApiError.from(e).message;
    }
  }

  /// Changes the reader's comment: its new words replace the old ("(edited)" from the API's answer). Only the words
  /// are taken from the answer: the API builds it over no votes (no reaction of the reader's, every kind counted as
  /// Like), so the reactions, the reader's own and what else the list knows stay as read.
  Future<String?> editReply(FeedPost item, FeedReply reply, String text, {List<Mention> mentions = const []}) async {
    final post = _target(item);
    if (text.trim().isEmpty && reply.photo == null) return null;
    try {
      final edited = await repository.editReply(reply.id, text.trim().isEmpty ? '' : mentionedHtml(text, mentions));
      _mapReply(
        post.id,
        reply.id,
        (r) => r.copyWith(
          body: edited.body,
          bodyHtml: edited.bodyHtml,
          mentions: edited.mentions,
          editedAt: edited.editedAt,
          edited: true,
        ),
      );
      return null;
    } catch (e) {
      return ApiError.from(e).message;
    }
  }

  /// Deletes a comment (the reader's, or with the LinkedIn pass anyone's under the reader's own post): it leaves the
  /// list with its replies, and the card's count goes down. On portal `main` someone else's comment answers
  /// [deleteOwnCommentsOnly], nothing sent.
  Future<String?> deleteReply(FeedPost item, FeedReply reply) async {
    final post = _target(item);
    if (!_caps.linkedinPass && !reply.canEdit && reply.author.id != viewerId) return deleteOwnCommentsOnly;
    try {
      await repository.deleteReply(reply.id);
      final state = _threads[post.id];
      if (state != null) {
        _threads[post.id] = state.copyWith(
          replies: removeReply(state.replies, reply.id),
          total: reply.parentId == null && state.total > 0 ? state.total - 1 : state.total,
        );
      }
      final counted = _patch(post.id, (p) {
        final comments = p.comments - 1;
        return p.copyWith(comments: comments < 0 ? 0 : comments, clearLatestReply: p.latestReply?.id == reply.id);
      });
      if (!counted) notifyListeners();
      return null;
    } catch (e) {
      return ApiError.from(e).message;
    }
  }

  /// Likes a comment with [kind], or takes the reaction back when it is null: shown at once, put back on a refusal.
  Future<String?> likeReply(FeedPost item, FeedReply reply, ReactionKind? kind) async {
    final post = _target(item);
    final current = findReply(repliesOf(item).replies, reply.id) ?? reply;
    final before = current.myReaction;
    if (before == kind) return null;
    if (!_offers(kind)) return reactionUnavailable;
    final counts = {...current.reactionCounts};
    if (before != null) counts[before] = ((counts[before] ?? 1) - 1).clamp(0, 1 << 30);
    if (kind != null) counts[kind] = (counts[kind] ?? 0) + 1;
    counts.removeWhere((_, n) => n <= 0);
    final likes = (current.likes + (before == null ? 1 : 0) - (kind == null ? 1 : 0)).clamp(0, 1 << 30);
    _mapReply(
      post.id,
      reply.id,
      (r) => r.copyWith(
        likes: likes,
        liked: kind != null,
        myReaction: kind,
        clearMyReaction: kind == null,
        reactionCounts: counts,
      ),
    );
    try {
      await repository.reactToReply(reply.id, kind);
      return null;
    } catch (e) {
      _mapReply(
        post.id,
        reply.id,
        (r) => r.copyWith(
          likes: current.likes,
          liked: current.liked,
          myReaction: before,
          clearMyReaction: before == null,
          reactionCounts: current.reactionCounts,
        ),
      );
      return ApiError.from(e).message;
    }
  }

  /// "I don't want to see this" ([hidden]) and its Undo (the LinkedIn pass): the comment folds at once for the reader
  /// alone, and a card previewing it drops the preview. Put back on a refusal. Portal `main` has no such route:
  /// [commentHidingUnavailable], nothing sent (an Undo still goes: the comment was hidden while the server took it).
  Future<String?> hideReply(FeedPost item, FeedReply reply, {bool hidden = true}) async {
    if (hidden && !_caps.linkedinPass) return commentHidingUnavailable;
    final post = _target(item);
    _mapReply(post.id, reply.id, (r) => r.copyWith(hiddenByMe: hidden));
    final preview = hidden && post.latestReply?.id == reply.id ? post.latestReply : null;
    if (preview != null) _patch(post.id, (p) => p.copyWith(clearLatestReply: true));
    try {
      await repository.setReplyHidden(reply.id, hidden);
      return null;
    } catch (e) {
      _mapReply(post.id, reply.id, (r) => r.copyWith(hiddenByMe: !hidden));
      if (preview != null) _patch(post.id, (p) => p.copyWith(latestReply: preview));
      return ApiError.from(e).message;
    }
  }

  void _mapReply(String postId, String replyId, FeedReply Function(FeedReply) change) {
    final state = _threads[postId];
    if (state == null) return;
    _threads[postId] = state.copyWith(replies: mapReplies(state.replies, replyId, change));
    notifyListeners();
  }

  // --- the rest of the app ------------------------------------------------------------------------------------------

  /// The reader changed their photo or name: their own posts and comments show it at once.
  void restampViewer(FeedAuthor viewer) {
    FeedPost stamp(FeedPost p) => p.copyWith(
      author: p.author.id == viewer.id ? viewer.drawnOver(p.author) : null,
      original: p.original == null ? null : stamp(p.original!),
    );
    _posts = [for (final p in _posts) stamp(p)];
    _whole.updateAll((_, p) => p == null ? null : stamp(p));
    _adopted.updateAll((_, p) => stamp(p));
    for (final e in _threads.entries.toList()) {
      _threads[e.key] = e.value.copyWith(replies: restampReplies(e.value.replies, viewer));
    }
    notifyListeners();
  }

  /// A member the reader blocked: their posts leave, a wordless repost of theirs reads as no longer available, their
  /// comments leave every thread (their replies move up), and they leave the suggestions.
  void _dropMember(String memberId) {
    FeedPost withoutPreview(FeedPost p) =>
        p.latestReply?.author.id == memberId ? p.copyWith(clearLatestReply: true) : p;
    FeedPost? kept(FeedPost p) {
      if (p.author.id == memberId) return null;
      final original = p.original;
      if (original == null) return withoutPreview(p);
      // The server answers such a repost with `repostGone` from now on: the same here, at once.
      if (original.author.id == memberId) return p.copyWith(clearOriginal: true, repostGone: true);
      return p.copyWith(original: withoutPreview(original));
    }

    _posts = [for (final p in _posts) ?kept(p)];
    _keepWhole(kept);
    for (final e in _threads.entries.toList()) {
      _threads[e.key] = e.value.copyWith(replies: withoutAuthor(e.value.replies, memberId));
    }
    _people = [
      for (final p in _people)
        if (p.id != memberId) p,
    ];
    _relations[memberId] = null;
    notifyListeners();
  }

  /// The post a card's actions act on: the latest copy of a wordless repost's original, else of the item.
  FeedPost _target(FeedPost item) {
    final target = item.actionTarget;
    return postById(target.id) ?? target;
  }

  /// Changes every copy of the post [id] the controller holds — the feed's item, an original inside a wordless repost,
  /// a copy read by its slug ([_whole]: the post page's, which the feed may not hold) and a group list's ([_adopted])
  /// — and tells the screens. False when it holds none.
  bool _patch(String id, FeedPost Function(FeedPost) change) => _rewrite((p) {
    if (p.id == id) return change(p);
    final original = p.original;
    if (original != null && original.id == id) return p.copyWith(original: change(original));
    return p;
  });

  /// Puts [change] over every post the controller holds (the feed's, [_whole]'s and [_adopted]'s); [change] hands back
  /// the very post it was given when it does not concern it. Tells the screens, and answers true, when anything
  /// changed.
  bool _rewrite(FeedPost Function(FeedPost) change) {
    var changed = false;
    FeedPost apply(FeedPost p) {
      final next = change(p);
      if (!identical(next, p)) changed = true;
      return next;
    }

    final posts = [for (final p in _posts) apply(p)];
    if (changed) _posts = posts;
    _whole.updateAll((_, p) => p == null ? null : apply(p));
    _adopted.updateAll((_, p) => apply(p));
    if (changed) notifyListeners();
    return changed;
  }

  /// Puts [keep] over the copies read by their slug and the ones a group's list read ([_adopted]): one it drops
  /// leaves (a later link reads the post again; a group's list drops its id), one it changes is kept changed.
  void _keepWhole(FeedPost? Function(FeedPost) keep) {
    for (final e in _whole.entries.toList()) {
      final p = e.value;
      final kept = p == null ? null : keep(p);
      if (kept == null) {
        _whole.remove(e.key);
      } else {
        _whole[e.key] = kept;
      }
    }
    for (final e in _adopted.entries.toList()) {
      final kept = keep(e.value);
      if (kept == null) {
        _adopted.remove(e.key);
      } else {
        _adopted[e.key] = kept;
      }
    }
  }

  /// A read or a write still on its way when the screen goes away must not wake a controller that is gone.
  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    // What the reader did until now still goes (as the website flushes on leaving the page).
    _closeStretches();
    unawaited(flushSignals());
    _disposed = true;
    _flushTimer?.cancel();
    _updatesTimer?.cancel();
    _relationTimer?.cancel();
    for (final waiter in _relationWaiters.values) {
      waiter.complete(null);
    }
    _relationWaiters.clear();
    _blocks.cancel();
    _follows.cancel();
    _groupChanges.cancel();
    _networkChanges.cancel();
    super.dispose();
  }
}
