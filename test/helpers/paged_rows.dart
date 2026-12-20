/// A list on the server as the groups API pages every list (GROUPS.md §2.11, §2.12, §2.14; the portal's
/// `skip: (page - 1) * limit` over the table as it stands, `meta.total` the rows held now, `hasNext` while rows remain
/// past the page), whose rows leave it or move between the app's reads: what a list on the phone must page over
/// without skipping or doubling anyone (the review's admin-1).
library;

import 'dart:math' as math;

import 'account_harness.dart' show ApiCall;
import 'groups_harness.dart' show groupsPageJson;

class PagedRows {
  PagedRows(Iterable<Map<String, Object?>> rows, {this.order}) : rows = [...rows];

  /// The rows, in the server's order once [order] has sorted them.
  final List<Map<String, Object?>> rows;

  /// The list's own order, applied before every page (the members list: role, then when each joined). A total order,
  /// so two reads of the same rows agree.
  final Comparator<Map<String, Object?>>? order;

  /// The answer to [call]'s `page` and `limit`, read from the rows as they are now.
  Map<String, Object?> page(ApiCall call) {
    _sort();
    final page = call.query['page'] as int;
    final limit = call.query['limit'] as int;
    final from = math.min((page - 1) * limit, rows.length);
    final to = math.min(from + limit, rows.length);
    return groupsPageJson(rows.sublist(from, to), page: page, limit: limit, total: rows.length);
  }

  /// The row [id] leaves the list (approved, declined, removed, decided, let in).
  void remove(String id) => rows.removeWhere((row) => row['id'] == id);

  /// The ids, in the server's order.
  List<String> get ids {
    _sort();
    return [for (final row in rows) row['id']! as String];
  }

  void _sort() {
    final sorter = order;
    if (sorter != null) rows.sort(sorter);
  }
}
