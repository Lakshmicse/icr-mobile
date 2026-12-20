import 'dart:async';

import 'data/group_models.dart';

/// Who changed a membership: Home's "Groups you may like" (the timeline's controller) or the groups feature.
enum GroupEventSource { timeline, groups }

/// The reader's standing in one group changed: joined ([GroupStanding.active]), asked ([GroupStanding.requested]),
/// left, withdrew, ignored an invitation or the group was deleted (null).
class GroupStandingChange {
  const GroupStandingChange({required this.slug, this.standing, this.role, required this.source});

  final String slug;

  /// The reader's standing now; null for none.
  final GroupStanding? standing;

  /// The reader's role now, while ACTIVE.
  final GroupRole? role;
  final GroupEventSource source;

  @override
  String toString() => 'GroupStandingChange($slug, $standing, $role, $source)';
}

/// A membership changed somewhere (the group page, a list, Home's "Groups you may like"): every place holding that
/// group draws it again. As `FollowEvents` and `BlockEvents`: told synchronously, to every listener, in the order
/// they listened; a listener skips what it said itself by [GroupStandingChange.source].
abstract final class GroupEvents {
  static final _changes = StreamController<GroupStandingChange>.broadcast(sync: true);

  static Stream<GroupStandingChange> get stream => _changes.stream;

  static void changed(GroupStandingChange change) => _changes.add(change);
}
