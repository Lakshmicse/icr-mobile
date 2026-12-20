import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../account/profile/profile_kit.dart' show PillAction;
import '../../timeline/look/li_group_kit.dart' show showGroupToast, showLiDialog;
import 'connect_controller.dart';
import 'connection_models.dart';
import 'connection_words.dart';
import 'invite_sheet.dart';

/// The profile head's network button, as the website's `ConnectButton` draws it in a profile: Connect (filled),
/// Pending (asks before withdrawing), Accept then Ignore, or Connected (asks before removing). Nothing on the
/// reader's own page or before the relation is known. Connect asks for a note first ([showInviteSheet], D5); the
/// questions are worded in sentence case ("Withdraw invitation?", "Remove Asha from your connections?"). The pills
/// follow a change made anywhere else in the app through the controller, which hears `NetworkEvents`.
///
/// Keys: `member.connect`, `member.pending`, `member.accept`, `member.ignore`, `member.connected`.
class ConnectPills extends StatelessWidget {
  const ConnectPills({super.key, required this.controller, required this.firstName, this.toast = showGroupToast});

  final ConnectController controller;

  /// The member's first name, for the questions the sheets ask.
  final String firstName;

  /// Shows a step's sentence.
  final void Function(BuildContext context, String text) toast;

  Future<void> _say(BuildContext context, Future<String?> step) async {
    final text = await step;
    if (text != null && context.mounted) toast(context, text);
  }

  Future<void> _invite(BuildContext context) async {
    final note = await showInviteSheet(context, firstName);
    if (note == null || !context.mounted) return;
    await _say(context, controller.invite(firstName, note: note));
  }

  Future<void> _withdraw(BuildContext context) async {
    final yes = await showLiDialog(
      context,
      title: withdrawTitle,
      message: withdrawBody(firstName, NetworkLimits.reinviteDays),
      action: withdrawWord,
      cancel: cancelWord,
    );
    if (!yes || !context.mounted) return;
    await _say(context, controller.withdraw());
  }

  Future<void> _remove(BuildContext context) async {
    final yes = await showLiDialog(
      context,
      title: removeTitle(firstName),
      message: removeBody(firstName),
      action: removeConnectionWord,
      cancel: cancelWord,
    );
    if (!yes || !context.mounted) return;
    await _say(context, controller.remove(firstName));
  }

  @override
  Widget build(BuildContext context) {
    final relation = controller.relation;
    if (relation == null) return const SizedBox.shrink();
    final busy = controller.busy;
    return switch (relation.state) {
      LinkState.self => const SizedBox.shrink(),
      LinkState.none => PillAction(
        key: const Key('member.connect'),
        label: 'Connect',
        icon: Symbols.person_add,
        filled: true,
        busy: busy,
        onPressed: () => _invite(context),
      ),
      LinkState.invitedByMe => PillAction(
        key: const Key('member.pending'),
        label: 'Pending',
        icon: Symbols.schedule,
        busy: busy,
        onPressed: relation.invitationId == null ? null : () => _withdraw(context),
      ),
      LinkState.invitedMe when relation.invitationId != null => Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          PillAction(
            key: const Key('member.accept'),
            label: 'Accept',
            filled: true,
            busy: busy,
            onPressed: () => _say(context, controller.accept(firstName)),
          ),
          PillAction(
            key: const Key('member.ignore'),
            label: 'Ignore',
            onPressed: busy ? null : () => _say(context, controller.ignore()),
          ),
        ],
      ),
      LinkState.invitedMe => const SizedBox.shrink(),
      LinkState.connected => PillAction(
        key: const Key('member.connected'),
        label: 'Connected',
        icon: Icons.check_rounded,
        busy: busy,
        onPressed: () => _remove(context),
      ),
    };
  }
}
