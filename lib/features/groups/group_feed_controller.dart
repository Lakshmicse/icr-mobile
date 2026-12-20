import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../../core/api/api_error.dart';
import '../feed/feed_models.dart';
import '../timeline/timeline_controller.dart';
import 'data/group_models.dart';
import 'data/groups_repository.dart';

/// One group's list of posts (GROUPS.md §4.2): one per open group page, and one per search in a group ([search]).
/// The page that makes it disposes it.
///
/// It holds only the list: the ids in the API's order (the pinned post first), its paging, its sort and its words.
/// The posts themselves live in the session's one [TimelineController] ([TimelineController.adopt]), so a Like, a
/// comment, a vote or a deletion anywhere shows on the group's cards at once and the reverse (decision 5): [posts]
/// draws each id as the timeline holds it, and an id whose post has left (deleted, its author blocked) is dropped
/// when the timeline next tells its listeners. A member the reader blocked this session stays out of every page read
/// after it, though a moderator's list still carries them ([_unblocked]). No signals, no polling, no rows between
/// posts; never re-sorted.
///
/// The API pages the list by offset over the posts listed now (the forum's `skip`), so a post that left it moved every
/// later post one place up: the next page is the one that now holds the first post not read ([_dropped]), merged by
/// id, and a page asked before a post left is set aside and asked again. No post is skipped or drawn twice (the
/// review's api-1).
class GroupFeedController extends ChangeNotifier {
  GroupFeedController({
    required this.repository,
    required this.timeline,
    required this.slug,
    this.search = '',
    this.pageSize = 10,
    DateTime Function()? clock,
  }) : _now = clock ?? DateTime.now {
    timeline.addListener(_onTimeline);
  }

  final GroupsRepository repository;
  final TimelineController timeline;
  final String slug;

  /// The words of a search in the group (one substring of a post's title or words); empty for the group's feed.
  final String search;

  /// How many posts a page asks for (the website's 10).
  final int pageSize;

  final DateTime Function() _now;

  /// How long a failed next page waits before the scroll may ask again.
  static const loadMoreRetryAfter = Duration(seconds: 10);

  GroupFeedSort _sort = GroupFeedSort.all;
  List<String> _ids = const [];
  bool _loading = false;
  bool _loadingMore = false;
  bool _hasMore = false;
  bool _loadedOnce = false;
  bool _started = false;
  bool _disposed = false;
  String? _error;

  /// The pages read, of [pageSize] each: the posts held run to `_page * pageSize` in the list, less [_dropped].
  int _page = 0;

  /// Posts held that have left the list since the last page was read: each moved every later post one place up, so
  /// the next page starts that many posts sooner.
  int _dropped = 0;

  /// Posts that have left the list since this controller was made: a next page asked before one left may have been
  /// answered across it, and is set aside.
  int _drops = 0;
  int _generation = 0;
  DateTime? _loadMoreBlockedUntil;

  /// Authors this controller's reads marked `group.authorIsAdmin == true` (a read marking one false takes it away).
  final Set<String> _readAdmins = {};

  /// Authors the page noted last ([noteAdmins]): the group's admins, and the reader while they run it.
  final Set<String> _notedAdmins = {};

  /// All (`newest`, the default) or Recommended (`top`).
  GroupFeedSort get sort => _sort;

  /// Page 1 is being read (the first read, a refresh, a new sort).
  bool get loading => _loading;

  /// The next page is being read (the spinner row under the last post).
  bool get loadingMore => _loadingMore;

  /// More pages follow.
  bool get hasMore => _hasMore;

  /// Page 1 has been read at least once.
  bool get loadedOnce => _loadedOnce;

  /// The API's sentence when page 1 could not be read.
  String? get error => _error;

  /// Read, nothing to show and nothing wrong: the empty state.
  bool get isEmpty => _loadedOnce && !_loading && _error == null && posts.isEmpty;

  /// The posts to draw, in the API's order (the pinned post first): each held id as the timeline holds it now.
  List<FeedPost> get posts => [for (final id in _ids) ?timeline.postById(id)];

  /// The pinned post: the first post when it carries `groupPinned`.
  FeedPost? get pinned {
    for (final id in _ids) {
      final post = timeline.postById(id);
      if (post == null) continue;
      return post.groupPinned ? post : null;
    }
    return null;
  }

  /// Whether [authorId] runs the group, as far as this list knows: a read of it marked their post
  /// `group.authorIsAdmin`, or the page noted them ([noteAdmins]). A Home read of the same post (which never carries
  /// the mark) cannot take "★ Admin" away (decision 32).
  bool isAdminAuthor(String authorId) => _readAdmins.contains(authorId) || _notedAdmins.contains(authorId);

  /// Notes [ids] as the people who run the group (the page passes the group's `admins`, and the reader's own id while
  /// their role is OWNER or MANAGER, so their new post shows "★ Admin" before any re-read). Replaces what was noted:
  /// the page passes the whole set on every read of the group, so a manager made a member (or the reader who stopped
  /// running it) is noted no more, and keeps the mark only until a read of the posts says otherwise.
  void noteAdmins(Iterable<String> ids) {
    final next = {
      for (final id in ids)
        if (id.isNotEmpty) id,
    };
    if (setEquals(next, _notedAdmins)) return;
    _notedAdmins
      ..clear()
      ..addAll(next);
    notifyListeners();
  }

  /// Reads page 1, once (the page's first build).
  Future<void> start() async {
    if (_started) return;
    _started = true;
    await refresh();
  }

  /// Reads page 1 again (pull to refresh, after a pin, after a manage page closes). What is on screen stays until the
  /// answer; an answer that arrives after a newer read began is dropped.
  Future<void> refresh() async {
    _started = true;
    final generation = ++_generation;
    final blockedWhenAsked = timeline.blockedThisSession;
    _loading = true;
    _loadingMore = false;
    _error = null;
    notifyListeners();
    try {
      final page = await repository.posts(slug, sort: _sort, page: 1, limit: pageSize, search: search);
      if (generation != _generation) return;
      _page = 1;
      _dropped = 0;
      final shown = _unblocked(page.items, blockedWhenAsked);
      _take(shown);
      _ids = _distinct(shown.map((p) => p.id));
      // A post deleted while this page was on its way may be in it: it is not drawn, and it moved the rest up.
      _prune();
      _hasMore = page.hasNext;
      _loadMoreBlockedUntil = null;
      _loadedOnce = true;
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

  /// Reads the next page (when the list nears its end), the one that now holds the first post not read, and adds the
  /// posts not already listed. A page on its way when a post leaves is set aside (the scroll asks again); a failed
  /// read lets the scroll ask again after [loadMoreRetryAfter].
  Future<void> loadMore() async {
    if (_loading || _loadingMore || !_hasMore || !_loadedOnce) return;
    final blocked = _loadMoreBlockedUntil;
    if (blocked != null && _now().isBefore(blocked)) return;
    final generation = _generation;
    final drops = _drops;
    final blockedWhenAsked = timeline.blockedThisSession;
    final next = math.max(1, (_page * pageSize - _dropped) ~/ pageSize + 1);
    _loadingMore = true;
    notifyListeners();
    try {
      final page = await repository.posts(slug, sort: _sort, page: next, limit: pageSize, search: search);
      // A post that left meanwhile may have moved the list under this page.
      if (generation != _generation || drops != _drops) return;
      _page = next;
      _dropped = 0;
      final shown = _unblocked(page.items, blockedWhenAsked);
      _take(shown);
      _ids = _distinct([..._ids, ...shown.map((p) => p.id)]);
      _prune();
      _hasMore = page.hasNext;
    } catch (_) {
      if (generation != _generation || drops != _drops) return;
      _loadMoreBlockedUntil = _now().add(loadMoreRetryAfter);
    } finally {
      if (generation == _generation) {
        _loadingMore = false;
        notifyListeners();
      }
    }
  }

  /// All or Recommended: page 1 in that order (what is on screen stays until the answer).
  Future<void> setSort(GroupFeedSort sort) async {
    if (sort == _sort) return;
    _sort = sort;
    await refresh();
  }

  /// The reader's post from this group's box: kept by the timeline and listed first after the pinned post.
  void insertOwn(FeedPost post) {
    timeline.adopt([post]);
    final rest = [
      for (final id in _ids)
        if (id != post.id) id,
    ];
    final first = rest.isEmpty ? null : timeline.postById(rest.first);
    final at = first != null && first.groupPinned ? 1 : 0;
    _ids = [...rest.take(at), post.id, ...rest.skip(at)];
    _loadedOnce = true;
    notifyListeners();
  }

  /// [read] without what the reader blocked this session ([TimelineController.blockedThisSession]), as the block left
  /// Home's cards ([_seenPast]). The server leaves a blocked member's posts out of any other reader's list, but a
  /// moderator's still carries them (the forum's moderator view has no block clause), so a post of someone blocked
  /// before the page was asked for keeps its place in the list. One of someone blocked while the page was on its way
  /// may have been served before the block and have left the list since: it is counted ([_dropped]), so the next page
  /// starts no later than it should (a post it repeats is merged away).
  List<FeedPost> _unblocked(List<FeedPost> read, Set<String> blockedWhenAsked) {
    final blocked = timeline.blockedThisSession;
    if (blocked.isEmpty) return read;
    final kept = <FeedPost>[];
    for (final post in read) {
      final shown = _seenPast(post, blocked);
      if (shown != null) {
        kept.add(shown);
      } else if (!blockedWhenAsked.contains(post.author.id)) {
        _dropped += 1;
        _drops += 1;
      }
    }
    return kept;
  }

  /// [post] as the block of [blocked] left Home's cards (`TimelineController`'s own block): none for a post of
  /// theirs; a wordless repost of theirs reads as no longer available; their comment is not previewed.
  static FeedPost? _seenPast(FeedPost post, Set<String> blocked) {
    FeedPost withoutPreview(FeedPost p) =>
        blocked.contains(p.latestReply?.author.id) ? p.copyWith(clearLatestReply: true) : p;
    if (blocked.contains(post.author.id)) return null;
    final original = post.original;
    if (original == null) return withoutPreview(post);
    if (blocked.contains(original.author.id)) return post.copyWith(clearOriginal: true, repostGone: true);
    return post.copyWith(original: withoutPreview(original));
  }

  /// A read's posts: the timeline keeps them, and the admin marks they carry are noted.
  void _take(List<FeedPost> posts) {
    for (final p in posts) {
      switch (p.group?.authorIsAdmin) {
        case true:
          _readAdmins.add(p.author.id);
        case false:
          _readAdmins.remove(p.author.id);
        case null:
          break;
      }
    }
    timeline.adopt(posts);
  }

  static List<String> _distinct(Iterable<String> ids) {
    final seen = <String>{};
    return [
      for (final id in ids)
        if (seen.add(id)) id,
    ];
  }

  /// The timeline changed: an id whose post has left (deleted, its author blocked) leaves the list.
  void _onTimeline() {
    if (_disposed) return;
    if (_prune()) notifyListeners();
  }

  /// Takes out the ids whose post the timeline no longer holds (the reader deleted it, blocked its author): each has
  /// left the group's list on the server too, and is counted ([_dropped]). True when any left.
  bool _prune() {
    final kept = [
      for (final id in _ids)
        if (timeline.postById(id) != null) id,
    ];
    final left = _ids.length - kept.length;
    if (left == 0) return false;
    _ids = kept;
    _dropped += left;
    _drops += left;
    return true;
  }

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    timeline.removeListener(_onTimeline);
    super.dispose();
  }
}
