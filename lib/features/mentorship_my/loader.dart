import 'package:flutter/foundation.dart';

import '../../core/api/api_error.dart';
import 'mentoring_models.dart' show PageOf;

/// One read a screen shows: the data, whether it is loading, and the API's
/// refusal as a sentence. A newer [load] wins over an older one still in flight.
class Loader<T> {
  Loader(this._fetch, this._changed);

  final Future<T> Function() _fetch;
  final VoidCallback _changed;

  T? data;
  String? error;
  bool loading = false;
  bool loaded = false;
  int _generation = 0;

  /// Reads again. A failure keeps what was already shown and records [error].
  Future<void> load() async {
    final mine = ++_generation;
    loading = true;
    error = null;
    _changed();
    try {
      final value = await _fetch();
      if (mine != _generation) return;
      data = value;
      loaded = true;
    } catch (e) {
      if (mine != _generation) return;
      error = ApiError.from(e).message;
    }
    loading = false;
    _changed();
  }

  /// Reads once; later calls do nothing while it holds data or is in flight.
  Future<void> ensure() => loaded || loading ? Future.value() : load();

  /// Forgets the data, so the next [ensure] reads again.
  void reset() {
    _generation++;
    data = null;
    error = null;
    loading = false;
    loaded = false;
  }
}

/// A list the API pages (`{ data, meta }`), read a page at a time as the screen scrolls: [load] reads the first page
/// again and replaces the rows, [loadMore] appends the next one. As [Loader], a newer [load] wins over any older read
/// still in flight, so a page that answers after a reload never lands on the new list.
class PagedLoader<T> {
  PagedLoader(this._fetch, this._changed, {this.limit = 20});

  final Future<PageOf<T>> Function(int page, int limit) _fetch;
  final VoidCallback _changed;
  final int limit;

  List<T> items = <T>[];

  /// The API's count of every row, across the pages.
  int total = 0;
  bool hasMore = false;

  /// The first page is being read.
  bool loading = false;

  /// A further page is being read.
  bool loadingMore = false;
  bool loaded = false;
  String? error;

  int _page = 0;
  int _generation = 0;

  /// Reads the first page and replaces the rows. A failure keeps what was shown and records [error].
  Future<void> load() async {
    final mine = ++_generation;
    loading = true;
    loadingMore = false;
    error = null;
    _changed();
    try {
      final page = await _fetch(1, limit);
      if (mine != _generation) return;
      items = [...page.items];
      total = page.total;
      hasMore = page.hasNext;
      _page = 1;
      loaded = true;
    } catch (e) {
      if (mine != _generation) return;
      error = ApiError.from(e).message;
    }
    loading = false;
    _changed();
  }

  /// Reads the first page once; later calls do nothing while it holds rows or is in flight.
  Future<void> ensure() => loaded || loading ? Future.value() : load();

  /// Reads the next page and appends it. Does nothing while a read is in flight, before the first page, or once the
  /// API said there is no more.
  Future<void> loadMore() async {
    if (loading || loadingMore || !loaded || !hasMore) return;
    final mine = _generation;
    loadingMore = true;
    error = null;
    _changed();
    try {
      final page = await _fetch(_page + 1, limit);
      if (mine != _generation) return;
      items = [...items, ...page.items];
      total = page.total;
      hasMore = page.hasNext;
      _page++;
    } catch (e) {
      if (mine != _generation) return;
      error = ApiError.from(e).message;
    }
    loadingMore = false;
    _changed();
  }

  /// Forgets the rows, so the next [ensure] reads the first page again.
  void reset() {
    _generation++;
    items = <T>[];
    total = 0;
    hasMore = false;
    loading = false;
    loadingMore = false;
    loaded = false;
    error = null;
    _page = 0;
  }
}
