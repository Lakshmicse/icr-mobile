import 'dart:async';

import 'package:flutter/widgets.dart';

/// What a group's page offers the sheets it opens: its own post box flow (the compose button's: the box fixed to the
/// group, then "Posted to the group." and the post first in the list). The Active Group badge's "Start a post" runs it
/// (GROUPS.md §2.9.4); a sheet opened away from a group page finds none and opens the box itself.
class GroupPageActions extends InheritedWidget {
  const GroupPageActions({super.key, required this.compose, required super.child});

  final Future<void> Function() compose;

  /// The nearest group page above [context], without depending on it (a sheet reads it once).
  static GroupPageActions? maybeOf(BuildContext context) => context.getInheritedWidgetOfExactType<GroupPageActions>();

  @override
  bool updateShouldNotify(GroupPageActions old) => compose != old.compose;
}

/// A post of a group was pinned or unpinned from a screen over its page (the group search): the page under it reads
/// its first page again, so the pinned post leads its list (decision 33). Told synchronously, as `GroupEvents`.
abstract final class GroupFeedEvents {
  static final _pins = StreamController<String>.broadcast(sync: true);

  /// The slugs whose posts were pinned or unpinned.
  static Stream<String> get stream => _pins.stream;

  static void pinned(String slug) => _pins.add(slug);
}
