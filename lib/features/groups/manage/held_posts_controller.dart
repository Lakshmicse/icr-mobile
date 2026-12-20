import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/api/api_error.dart';
import '../data/group_models.dart';
import '../groups_controller.dart';

/// One group's posts waiting for its managers (GROUPS.md §2.14, §4.7): the queue a page at a time, oldest first
/// (`GET /groups/:slug/held-posts?page=N&limit=50`), and Approve / Decline through the [GroupsController], which marks
/// the group's feed stale and reads the group's counts again.
///
/// A decision that worked takes its post out of the queue at once. One that was refused (a post no longer waiting
/// answers 404 "This post is not waiting for review.") reads the queue again quietly, so a post that is not waiting
/// any more leaves it too; the screen says the API's sentence. When that read fails, the posts held stay (that 404
/// carries no code, so nothing tells it from a lost connection, after which the post still waits), but they may no
/// longer be the start of the queue: the next page is not counted from them, and page 1 is read again first ([_stale]).
///
/// The API pages the queue by offset over the posts still waiting, so a decided post moved every later one up a
/// place: the next page is the one that now holds the first post not read yet ([_dropped]), none is read while a
/// decision or a read of page 1 (the quiet one after a refusal included) is on its way (one asked before it is set
/// aside), and a post decided while page 1 was being read is left out of that page's answer. When every post held has
/// been decided while more wait ([drained]), the controller asks for the next page itself, since nothing on screen can
/// scroll to ask for it. No post is skipped or drawn twice (the review's admin-1).
class HeldPostsController extends ChangeNotifier {
  HeldPostsController(this.groups, this.slug, {this.pageSize = 50, DateTime Function()? clock})
    : _now = clock ?? DateTime.now;

  final GroupsController groups;
  final String slug;

  /// Posts read a page at a time (the website's 50; the app pages, WEB §21.8).
  final int pageSize;
  final DateTime Function() _now;

  /// How long a failed next page waits before the scroll may ask again.
  static const loadMoreRetryAfter = Duration(seconds: 10);

  List<GroupHeldPost> _posts = const [];

  /// The pages read, of [pageSize] each: the posts held run to `_page * pageSize` in the queue, less [_dropped].
  int _page = 0;

  /// Posts held that have left the queue since the last page was read: each moved every later post one place up, so
  /// the next page starts that many posts sooner.
  int _dropped = 0;

  /// Decisions started: a next page asked before one may have been answered across the post it took out.
  int _decisionsStarted = 0;

  /// The posts decided since page 1 was last asked for: an answer read before they left still holds them.
  final Set<String> _decidedSinceRead = {};

  bool _loading = false;

  /// Page 1 is being read, quietly or not: no next page is read until it has come, as the queue it answers may have
  /// moved since the pages held were read.
  bool _rereading = false;

  /// A quiet read of page 1 failed after page 1 had come (the one after a refused decision): the posts held may no
  /// longer be the start of the queue as the server holds it (a 404 means a post left it), so a next page counted
  /// from them could skip a post. [loadMore] reads page 1 again first, once the pause after the failure is over.
  bool _stale = false;
  bool _loadingMore = false;
  bool _hasMore = false;
  bool _loaded = false;
  String? _error;
  String? _moreError;
  int _generation = 0;
  DateTime? _blockedUntil;
  String? _deciding;
  bool _disposed = false;

  /// The posts waiting, oldest first (the API's order).
  List<GroupHeldPost> get posts => _posts;

  /// Page 1 is being read (the first read draws the spinner: `loading && !loaded`).
  bool get loading => _loading;
  bool get loadingMore => _loadingMore;
  bool get hasMore => _hasMore;
  bool get loaded => _loaded;

  /// The API's sentence when the first read failed.
  String? get error => _error;

  /// Read, and nothing waits.
  bool get isEmpty => _loaded && _posts.isEmpty && !_hasMore;

  /// Every post held has been decided while more wait on the server (faster than the next pages came): the next page
  /// is asked by the controller itself, and the page draws the spinner while it is due or on its way, or [moreError]
  /// with "Try again" ([retryMore]) when it failed; never "No pending posts".
  bool get drained => _loaded && _posts.isEmpty && _hasMore;

  /// The API's sentence when the next page (or a quiet read of page 1) could not be read; cleared as the next read
  /// starts.
  String? get moreError => _moreError;

  /// The post whose Approve or Decline is on its way; every decision waits for it (as the website's).
  String? get deciding => _deciding;

  /// Reads page 1 once.
  Future<void> start() => _loaded || _loading ? Future.value() : _readFirst(quietly: false);

  /// Reads page 1 again; [quietly] keeps the list on screen while it reads, and keeps it when the read fails.
  Future<void> refresh({bool quietly = false}) => _readFirst(quietly: quietly);

  Future<void> _readFirst({required bool quietly}) async {
    final generation = ++_generation;
    _decidedSinceRead.clear();
    // A next page asked now would be counted from the pages held, which this read replaces: it waits for it.
    _rereading = true;
    _moreError = null;
    if (!quietly) {
      _loading = true;
      _error = null;
    }
    // A quiet read is drawn too: a list emptied while more wait shows the spinner, not the failure it read before.
    _notify();
    var answered = false;
    try {
      final page = await groups.repository.heldPosts(slug, page: 1, limit: pageSize);
      if (generation != _generation) return;
      // A post decided while this page was on its way may have been read before it left: it is not drawn again, and
      // it moved the rest of the queue up a place.
      _posts = [
        for (final p in page.items)
          if (!_decidedSinceRead.contains(p.id)) p,
      ];
      _page = 1;
      _dropped = page.items.length - _posts.length;
      _stale = false;
      _hasMore = page.hasNext;
      _loaded = true;
      _error = null;
      _blockedUntil = null;
      answered = true;
    } catch (e) {
      if (generation != _generation) return;
      final message = ApiError.from(e).message;
      if (!quietly || !_loaded) {
        _error = message;
      } else {
        // The posts held stay; with none left ([drained]) the page says why nothing comes. The queue may have moved
        // under them, so the next page waits for page 1, and waits out the pause as a failed next page does.
        _moreError = message;
        _stale = true;
        _blockedUntil = _now().add(loadMoreRetryAfter);
      }
    } finally {
      if (generation == _generation) {
        _loading = false;
        _rereading = false;
        _loadingMore = false;
        _notify();
        // Every post on page 1 was decided while it was read.
        if (answered) _readOnIfDrained();
      }
    }
  }

  /// The next page, when the list nears its end: the one that now holds the first post not read yet. It waits while a
  /// decision or a read of page 1 is on its way, and reads page 1 again first when the posts held may no longer be
  /// the start of the queue ([_stale]); a failure waits [loadMoreRetryAfter] before the scroll may ask again.
  Future<void> loadMore() async {
    if (_loading || _rereading || _loadingMore || _deciding != null) return;
    final blocked = _blockedUntil;
    if (blocked != null && _now().isBefore(blocked)) return;
    // Before the end of the queue is checked: a queue that fits on one page reads page 1 again too.
    if (_stale) return _readFirst(quietly: true);
    if (!_hasMore) return;
    final generation = _generation;
    final started = _decisionsStarted;
    final next = (_page * pageSize - _dropped) ~/ pageSize + 1;
    _loadingMore = true;
    _moreError = null;
    _notify();
    try {
      final page = await groups.repository.heldPosts(slug, page: next, limit: pageSize);
      if (generation != _generation || started != _decisionsStarted) return;
      final held = {for (final p in _posts) p.id};
      _posts = [
        ..._posts,
        for (final p in page.items)
          if (held.add(p.id)) p,
      ];
      _page = next;
      _dropped = 0;
      _hasMore = page.hasNext;
      _blockedUntil = null;
    } catch (e) {
      if (generation != _generation || started != _decisionsStarted) return;
      _blockedUntil = _now().add(loadMoreRetryAfter);
      _moreError = ApiError.from(e).message;
    } finally {
      if (generation == _generation && started == _decisionsStarted) {
        _loadingMore = false;
        _notify();
      }
    }
  }

  /// "Try again" after the next page (or a quiet read of page 1) failed, under the posts held or in place of an
  /// emptied queue: asks for it now, without waiting out [loadMoreRetryAfter] (page 1 first when the posts held may be
  /// stale).
  Future<void> retryMore() {
    _blockedUntil = null;
    return loadMore();
  }

  /// Every post held has been decided while more wait ([drained]): the next page is asked now, since nothing on
  /// screen can scroll to ask for it ([loadMore] waits while anything else is on its way, and for
  /// [loadMoreRetryAfter] after a failure, when the page offers "Try again").
  void _readOnIfDrained() {
    if (!_disposed && drained) unawaited(loadMore());
  }

  /// Approve (`POST …/held-posts/:threadId/release`): null when the post went up, else the API's sentence.
  Future<String?> approve(GroupHeldPost post) => _decide(post, () => groups.release(slug, post));

  /// Decline (`POST …/held-posts/:threadId/reject`): null when the post was removed, else the API's sentence.
  Future<String?> decline(GroupHeldPost post) => _decide(post, () => groups.reject(slug, post));

  Future<String?> _decide(GroupHeldPost post, Future<String?> Function() call) async {
    if (_deciding != null) return null;
    _deciding = post.id;
    // A next page on its way may be answered across the post this takes out: set aside, asked again once it lands.
    _decisionsStarted += 1;
    _loadingMore = false;
    _notify();
    String? error;
    Future<void>? reread;
    try {
      error = await call();
      if (error == null) {
        _decidedSinceRead.add(post.id);
        final before = _posts.length;
        _posts = [
          for (final p in _posts)
            if (p.id != post.id) p,
        ];
        if (_posts.length < before) _dropped += 1;
      } else {
        // Refused: the queue as the server holds it (a post no longer waiting leaves it), read quietly. It starts
        // before the page hears the decision landed, so a next page the page asks then waits for it.
        reread = refresh(quietly: true);
      }
    } finally {
      _deciding = null;
      _notify();
    }
    if (reread != null) {
      await reread;
    } else {
      _readOnIfDrained();
    }
    return error;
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
