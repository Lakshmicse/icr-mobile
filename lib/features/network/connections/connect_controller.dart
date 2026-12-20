import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/api/api_error.dart';
import '../network_events.dart';
import 'connection_models.dart';
import 'connection_words.dart';
import 'connections_repository.dart';

/// How the reader stands to one member, and the steps that change it, as the website's `ConnectButton` follows a
/// connection through its life: Connect → Pending → (Accept or Ignore on the other side) → Connected.
///
/// Each step answers the sentence to show (the website's snackbar), its own on success and the API's when it is
/// refused; after a refusal the relation is read again, so a button left over from a stale page (an invitation
/// already answered, a member already connected) shows the truth.
///
/// A change to the two made anywhere else in the app (an accept in the Invitation manager, a Connect on a suggestion
/// card, a removal from the Connections page) arrives through [NetworkEvents] and moves the relation in place, with no
/// read (NETWORK.md D10). The repository tells those events for this controller's own steps too; they are left to the
/// step, which sets the relation itself.
class ConnectController extends ChangeNotifier {
  ConnectController({required ConnectionsRepository repository, required this.userId, this.onTieChanged})
    : _repository = repository {
    _changes = NetworkEvents.stream.listen(_onNetwork);
  }

  late final StreamSubscription<NetworkChange> _changes;

  final ConnectionsRepository _repository;

  /// The member's account id.
  final String userId;

  /// Called when the two connect or stop being connected, which changes the member's counts (connections, and the
  /// follows a connection brings), so the page can read the member again.
  final VoidCallback? onTieChanged;

  /// Refusals that only mean the page was out of date; the relation is read again and nothing is said.
  static const staleCodes = {'NETWORK.ALREADY_INVITED', 'NETWORK.ALREADY_CONNECTED', 'NETWORK.INVITATION_CLOSED'};

  MemberRelation? _relation;
  bool _loading = false;
  bool _failed = false;
  bool _busy = false;
  bool _disposed = false;

  /// What the API said; null before it answered, when it failed, or when the member is hidden from the reader.
  MemberRelation? get relation => _relation;
  bool get loading => _loading;

  /// The relation could not be read; the page carries on without the network's parts.
  bool get failed => _failed;

  /// A step is on its way: every network button waits.
  bool get busy => _busy;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  /// What changed elsewhere between the reader and this member, applied to the relation as drawn. Nothing before the
  /// relation is known (the read will say), and nothing while a step of this controller runs (the step decides).
  void _onNetwork(NetworkChange change) {
    final relation = _relation;
    if (_disposed || _busy || relation == null || change.userId != userId) return;
    if (relation.state == LinkState.self) return;
    final MemberRelation next;
    switch (change.kind) {
      case NetworkChangeKind.invited:
        next = relation.copyWith(state: LinkState.invitedByMe, invitationId: change.invitationId);
      case NetworkChangeKind.withdrawn:
      case NetworkChangeKind.ignored:
        next = relation.copyWith(state: LinkState.none, clearInvitation: true);
      case NetworkChangeKind.removed:
        next = _unconnected(relation);
      case NetworkChangeKind.accepted:
        next = MemberRelation(
          state: LinkState.connected,
          degree: 1,
          mutualCount: relation.mutualCount,
          mutuals: relation.mutuals,
          connections: relation.connections,
        );
      case NetworkChangeKind.dismissed:
        return;
    }
    _relation = next;
    _notify();
  }

  /// [relation] once the two are no longer connected, here or elsewhere: how far the member is stays unknown until the
  /// next read says (`copyWith` would keep "1st" beside Connect); the counts and the shared connections are kept.
  static MemberRelation _unconnected(MemberRelation relation) => MemberRelation(
    state: LinkState.none,
    mutualCount: relation.mutualCount,
    mutuals: relation.mutuals,
    connections: relation.connections,
  );

  Future<void> load() async {
    _loading = true;
    _notify();
    try {
      _relation = await _repository.relation(userId);
      _failed = false;
    } catch (_) {
      _failed = true;
    }
    _loading = false;
    _notify();
  }

  /// Read the relation again without showing a wait; a failure keeps what is drawn.
  Future<void> refresh() async {
    try {
      _relation = await _repository.relation(userId);
      _failed = false;
    } catch (_) {
      // Keep the relation on screen.
    }
    _notify();
  }

  /// The relation after a step went through: read again (the counts and degree move with it), or [fallback], the
  /// step's own result, when the read fails.
  Future<MemberRelation?> _after(MemberRelation? fallback) async {
    try {
      return await _repository.relation(userId) ?? fallback;
    } catch (_) {
      return fallback;
    }
  }

  Future<String?> _step(Future<String> Function() body) async {
    if (_busy) return null;
    _busy = true;
    _notify();
    try {
      return await body();
    } on ApiError catch (e) {
      await refresh();
      // The page was stale (they had invited first, or answered already): the relation just read is the answer.
      if (staleCodes.contains(e.code)) return null;
      return e.message.trim().isEmpty ? failedSentence : e.message;
    } catch (_) {
      await refresh();
      return failedSentence;
    } finally {
      _busy = false;
      _notify();
    }
  }

  /// [name] is the member's first name, as the website's profile words it.
  Future<String?> invite(String name, {String? note}) => _step(() async {
    final result = await _repository.invite(userId, note: note);
    final connected = result.outcome == InviteOutcome.connected;
    _relation =
        result.relation ??
        await _after(_relation?.copyWith(state: connected ? LinkState.connected : LinkState.invitedByMe));
    if (connected) {
      onTieChanged?.call();
      return nowConnectedToast(name);
    }
    return invitationSentToast(name);
  });

  Future<String?> accept(String name) => _step(() async {
    final id = _relation?.invitationId;
    if (id == null) return failedSentence;
    final given = await _repository.accept(id);
    _relation = await _after(_relation?.copyWith(state: LinkState.connected, clearInvitation: true)) ?? given;
    onTieChanged?.call();
    return nowConnectedToast(name);
  });

  Future<String?> ignore() => _step(() async {
    final id = _relation?.invitationId;
    if (id == null) return failedSentence;
    await _repository.ignore(id);
    _relation = await _after(_relation?.copyWith(state: LinkState.none, clearInvitation: true));
    return ignoredToast;
  });

  Future<String?> withdraw() => _step(() async {
    final id = _relation?.invitationId;
    if (id == null) return failedSentence;
    await _repository.withdraw(id);
    _relation = await _after(_relation?.copyWith(state: LinkState.none, clearInvitation: true));
    return profileWithdrawnToast;
  });

  Future<String?> remove(String name) => _step(() async {
    await _repository.removeConnection(userId);
    final before = _relation;
    _relation = await _after(before == null ? null : _unconnected(before));
    onTieChanged?.call();
    return removedToast(name);
  });

  @override
  void dispose() {
    _disposed = true;
    unawaited(_changes.cancel());
    super.dispose();
  }
}
