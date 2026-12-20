import 'package:flutter/material.dart';

import '../../../../core/config.dart';
import '../../../../core/util/time_ago.dart';
import '../../../feed/feed_models.dart' show FeedPicture;
import '../../my_network/look/mn_kit.dart';
import '../connection_models.dart';
import '../connection_words.dart';

/// A stored `/uploads/...` path or a full address as a picture; null draws the initials.
FeedPicture? connectionPicture(String? path) {
  final url = AppConfig.absoluteUrl(path);
  return url == null ? null : FeedPicture.network(url);
}

/// One invitation in the Invitation manager, drawn as LinkedIn's rows are (n19's people rows; NETWORK.md D6), with
/// the website's content (`InvitationsPanel`'s `InvitationRow`):
///
/// * received: the photo, the name, the headline (two lines at most), the shared connections ("4 mutual
///   connections") or, when the two share nobody, when it came ("5d ago"), the note in its grey box, and at the end
///   LinkedIn's circled Ignore (X) then Accept (tick). Both wait while either runs ([busy]).
/// * sent: the same with "Sent 3d ago" and the sender's own note, and Withdraw at the end.
/// * accepted on this visit: "You and Asha are now connected" with Message (the website's; [MnAcceptedRow]).
///
/// [focused] is the invitation a notification opened on: LinkedIn's unread tint ([MnLook.tint]), not a ring. The part
/// of the row that is not a button opens the member ([onOpen]).
///
/// Keys: `invitation.<id>` on the row, `invitation.<accept|ignore|withdraw|message>.<id>` on its buttons. Screen
/// readers hear the website's sentences: "Accept Asha Rao's invitation", "Ignore Asha Rao's invitation", "Withdraw
/// invitation sent to Asha Rao", "Send a message to Asha Rao".
class InvitationRow extends StatelessWidget {
  const InvitationRow({
    super.key,
    required this.invitation,
    this.focused = false,
    this.busy = false,
    this.now,
    this.onOpen,
    this.onAccept,
    this.onIgnore,
    this.onWithdraw,
    this.onMessage,
    this.divider = true,
  });

  final ConnectionInvitation invitation;

  /// The invitation a notification opened on: drawn in the unread tint.
  final bool focused;

  /// An answer to this row is on its way.
  final bool busy;
  final DateTime? now;
  final VoidCallback? onOpen;
  final VoidCallback? onAccept;
  final VoidCallback? onIgnore;
  final VoidCallback? onWithdraw;
  final VoidCallback? onMessage;

  /// A hairline under the row, from the words' start (LinkedIn's lists).
  final bool divider;

  /// LinkedIn's list photo (n19: 72 dp, as the website's row).
  static const photoSize = MnLook.rowPhoto;

  /// The note's box: LinkedIn's warm grey.
  static const noteFill = MnLook.noteFill;

  /// The line under the headline: the shared connections, else when it was sent.
  String? _subLine() {
    final sentAt = invitation.sentAt;
    if (invitation.direction == InvitationDirection.sent) {
      return sentAt == null ? null : sentAgo(timeAgo(sentAt, now: now));
    }
    if (invitation.mutualCount > 0) return mutualCount(invitation.mutualCount);
    return sentAt == null ? null : receivedAgo(timeAgo(sentAt, now: now));
  }

  @override
  Widget build(BuildContext context) {
    final id = invitation.id;
    final person = invitation.person;
    final name = person.fullName;
    if (invitation.accepted) {
      return MnAcceptedRow(
        key: Key('invitation.$id'),
        name: name,
        sentence: nowConnectedRow(name),
        photoUrl: person.avatarUrl,
        onMessage: onMessage,
        messageSemanticLabel: messageTo(name),
        messageKey: Key('invitation.message.$id'),
        onTap: onOpen,
        tinted: focused,
        divider: divider,
      );
    }
    final received = invitation.direction == InvitationDirection.received;
    final line = person.line;
    final Widget trailing = received
        ? Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              MnCircleButton(
                key: Key('invitation.ignore.$id'),
                kind: MnCircleKind.ignore,
                semanticLabel: ignoreName(name),
                busy: busy,
                onTap: onIgnore,
              ),
              const SizedBox(width: MnLook.circleGap),
              MnCircleButton(
                key: Key('invitation.accept.$id'),
                kind: MnCircleKind.accept,
                semanticLabel: acceptName(name),
                busy: busy,
                onTap: onAccept,
              ),
            ],
          )
        : MnPill(
            key: Key('invitation.withdraw.$id'),
            kind: MnPillKind.withdraw,
            semanticLabel: withdrawName(name),
            busy: busy,
            onTap: onWithdraw,
          );
    return MnPersonRow(
      key: Key('invitation.$id'),
      name: name,
      headline: line.isEmpty ? null : line,
      subLine: _subLine(),
      note: invitation.note,
      photoUrl: person.avatarUrl,
      trailing: trailing,
      onTap: onOpen,
      tinted: focused,
      divider: divider,
    );
  }
}
