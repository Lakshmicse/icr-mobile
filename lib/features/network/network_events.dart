import 'dart:async';

import '../forum/follow_events.dart';

/// What changed between the reader and one member (NETWORK.md decision D10).
enum NetworkChangeKind {
  /// The reader invited them (the API's `SENT`).
  invited,

  /// The reader withdrew their invitation to them.
  withdrawn,

  /// The two are connected now: the reader accepted their invitation, or pressed Connect on someone who had invited
  /// them (the API's `CONNECTED`). Each now follows the other.
  accepted,

  /// The reader ignored their invitation (they are never told).
  ignored,

  /// The reader ended the connection. Both follows ended with it.
  removed,

  /// The reader closed them in People you may know: they are never suggested again.
  dismissed,
}

/// One change, told once the API said yes.
class NetworkChange {
  const NetworkChange(this.kind, this.userId, {this.invitationId, this.source});

  final NetworkChangeKind kind;

  /// The other member's account id. Empty only when the app never saw who an answered invitation was from, which a
  /// screen cannot do (every invitation it draws came through a read that names its person).
  final String userId;

  /// The invitation the change was about: the new one ([NetworkChangeKind.invited]), the one withdrawn, accepted or
  /// ignored. Null for a removal, a dismissal, and a Connect that accepted an invitation the app had not read.
  final String? invitationId;

  /// Who told it (a controller, a repository); a listener may skip what it said itself. Null when nobody said.
  final Object? source;

  @override
  String toString() => 'NetworkChange(${kind.name}, $userId, $invitationId)';
}

/// A connection changed somewhere in the app (a suggestion card, Manage invitations, a member page, Home's people
/// module): every place that draws that member's standing follows it without reading the network again. As
/// `FollowEvents`, `BlockEvents` and `GroupEvents`: a synchronous broadcast, told to every listener in the order they
/// listened.
///
/// The `ConnectionsRepository` implementations tell it after every successful write (`invite`, `withdraw`,
/// `accept`, `ignore`, `removeConnection`, `dismissSuggestion`), so a caller of that repository never tells it again.
/// Code that writes the network another way (the timeline's own repository) tells it itself, through the helpers
/// below, which also tell `FollowEvents` where a connection changes follows: accepting makes each follow the other,
/// removing ends both follows.
///
/// A listener must not write to the network synchronously from inside the event (the stream is synchronous).
abstract final class NetworkEvents {
  static final _changes = StreamController<NetworkChange>.broadcast(sync: true);

  static Stream<NetworkChange> get stream => _changes.stream;

  /// Tells [change] as it is; prefer the helpers, which keep the follows in step.
  static void changed(NetworkChange change) {
    if (change.invitationId != null && change.userId.isNotEmpty) remember(change.invitationId, change.userId);
    _changes.add(change);
  }

  static void invited(String userId, {String? invitationId, Object? source}) =>
      changed(NetworkChange(NetworkChangeKind.invited, userId, invitationId: invitationId, source: source));

  static void withdrawn(String userId, {String? invitationId, Object? source}) =>
      changed(NetworkChange(NetworkChangeKind.withdrawn, userId, invitationId: invitationId, source: source));

  /// The two connected; the reader now follows [userId] (and they the reader).
  static void accepted(String userId, {String? invitationId, Object? source}) {
    changed(NetworkChange(NetworkChangeKind.accepted, userId, invitationId: invitationId, source: source));
    if (userId.isNotEmpty) FollowEvents.note(userId, follows: true);
  }

  static void ignored(String userId, {String? invitationId, Object? source}) =>
      changed(NetworkChange(NetworkChangeKind.ignored, userId, invitationId: invitationId, source: source));

  /// The connection ended; neither follows the other any more.
  static void removed(String userId, {Object? source}) {
    changed(NetworkChange(NetworkChangeKind.removed, userId, source: source));
    if (userId.isNotEmpty) FollowEvents.note(userId, follows: false);
  }

  static void dismissed(String userId, {Object? source}) =>
      changed(NetworkChange(NetworkChangeKind.dismissed, userId, source: source));

  // --- Who an invitation is with ------------------------------------------------------------------------------------

  /// The member each invitation the app has read is with, newest last, so an answer given by the invitation's id
  /// (accept, ignore, withdraw) can name the member. At most [_remembered] of them, and only the session's own: it is
  /// cleared when a session's controller starts or stops ([clearSession]).
  static final _withWhom = <String, String>{};
  static const _remembered = 500;

  /// Forgets every invitation read so far, so a new member's session starts with none. An answer that falls back on
  /// a remembered invitation (`InvitationsController`) must never send the last member's id: the API refuses another
  /// member's invitation as not found. `MyNetworkController` calls it as a session's controller starts and stops.
  static void clearSession() => _withWhom.clear();

  /// Notes that [invitationId] is between the reader and [userId] (either way). Every read that names an invitation
  /// calls it: an invitations list, a relation, a people search, an invite's answer.
  static void remember(String? invitationId, String? userId) {
    if (invitationId == null || invitationId.isEmpty || userId == null || userId.isEmpty) return;
    _withWhom.remove(invitationId);
    _withWhom[invitationId] = userId;
    while (_withWhom.length > _remembered) {
      _withWhom.remove(_withWhom.keys.first);
    }
  }

  /// The member [invitationId] is with; null when the app never read it.
  static String? userOf(String invitationId) => _withWhom[invitationId];

  /// The newest invitation the app read between the reader and [userId], either way; null when none.
  static String? invitationWith(String userId) {
    String? found;
    _withWhom.forEach((invitation, member) {
      if (member == userId) found = invitation;
    });
    return found;
  }
}
