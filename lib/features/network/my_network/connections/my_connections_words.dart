/// The Connections page's words (NETWORK.md D7): LinkedIn's English in sentence case where LinkedIn has words (n02:
/// the title, "0 connections"; its sort sheet and the "Connected 2 weeks ago" line), else the website's
/// (`frontend/messages/en/community.json`, `ConnectionsPanel`). The app-wide Title Case pass does not apply here (L3).
library;

import '../../connections/connection_words.dart' show groupedCount;

/// The page's title (n02).
const mnConnectionsTitle = 'Connections';

/// The search field's hint and name (`ConnectionsPanel.searchPlaceholder`).
const mnSearchByName = 'Search by name';

/// The search glyph's and the sort glyph's names for a screen reader.
const mnSearchConnections = 'Search connections';
const mnSortBy = 'Sort by';

/// The sort sheet's name for a screen reader with the order in use: "Sort by, Recently added".
String mnSortByValue(String value) => '$mnSortBy, $value';

/// The row's menu (`removeConnection`).
const mnRemoveConnection = 'Remove connection';

/// The question before a removal (`ConnectionsPanel.removeTitle`, the full name), in sentence case.
String mnRemoveTitle(String fullName) => 'Remove $fullName from your connections?';

/// The question's button (`ConnectionsPanel.remove`).
const mnRemove = 'Remove';

/// After a removal (`ConnectionsPanel.removed`, the full name, as LinkedIn names people in its toasts).
String mnRemovedToast(String fullName) => '$fullName is no longer a connection.';

/// The first page or a next page could not be read (`ConnectionsPanel.couldNotLoad` without its "Try again.", which
/// the button under it says).
const mnCouldNotLoadConnections = 'We could not load your connections.';

/// Nobody yet (`ConnectionsPanel.title` at 0 and `none`, split into the empty state's title and sentence).
const mnNoConnectionsYet = 'No connections yet';
const mnNoConnectionsBody = 'You will find people you may know on My Network.';

/// The empty state's button: the My Network tab, where the suggestions are (web_behaviour.md §15.16).
const mnFindPeople = 'People you may know';

/// A search that found nobody (`ConnectionsPanel.noneFound`, straight quotes as stored).
String mnNoneFound(String search) => 'No connection matches "$search".';

/// "Connected 2 weeks ago": how long the two have been connected, in LinkedIn's words on its Connections rows. Null
/// when the API did not say when.
String? mnConnectedAgo(DateTime? at, {DateTime? now}) {
  if (at == null) return null;
  final current = now ?? DateTime.now();
  final diff = current.difference(at);
  String unit(int n, String one) => '${groupedCount(n)} ${n == 1 ? one : '${one}s'} ago';
  if (diff.inMinutes < 1) return 'Connected just now';
  if (diff.inMinutes < 60) return 'Connected ${unit(diff.inMinutes, 'minute')}';
  if (diff.inHours < 24) return 'Connected ${unit(diff.inHours, 'hour')}';
  if (diff.inDays < 7) return 'Connected ${unit(diff.inDays, 'day')}';
  if (diff.inDays < 30) return 'Connected ${unit(diff.inDays ~/ 7, 'week')}';
  if (diff.inDays < 365) return 'Connected ${unit(diff.inDays ~/ 30 < 1 ? 1 : diff.inDays ~/ 30, 'month')}';
  return 'Connected ${unit(diff.inDays ~/ 365, 'year')}';
}
