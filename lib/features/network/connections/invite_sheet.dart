import 'package:flutter/material.dart';

import '../../timeline/look/li_group_kit.dart';
import '../../timeline/look/li_look.dart';
import 'connection_models.dart';
import 'connection_words.dart';

/// The invitation's note, as the website's Connect dialog asks for it (`ConnectButton`): optional, up to
/// [NetworkLimits.noteMax] characters. Answers the note ('' for none), or null when the reader cancels. A profile's and
/// a people-search result's Connect open it (NETWORK.md D5); a suggestion card's Connect sends at once, with no note.
/// Its words are My Network's, in sentence case: "Invite Asha to connect", "Send without a note".
Future<String?> showInviteSheet(BuildContext context, String firstName) =>
    showGroupSheet<String>(context, builder: (_) => _InviteSheet(firstName: firstName));

class _InviteSheet extends StatefulWidget {
  const _InviteSheet({required this.firstName});

  final String firstName;

  @override
  State<_InviteSheet> createState() => _InviteSheetState();
}

class _InviteSheetState extends State<_InviteSheet> {
  final _note = TextEditingController();

  @override
  void initState() {
    super.initState();
    _note.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final hasNote = _note.text.trim().isNotEmpty;
    return SingleChildScrollView(
      // The sheet's frame (`showGroupSheet`) already ends above the keyboard; adding it again left an empty band.
      key: const Key('connect.inviteSheet'),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          GroupSheetTitle(inviteTitle(widget.firstName)),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
            child: Text(inviteBody, style: LiType.body),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: LiUnderlineField(
              key: const Key('connect.note'),
              controller: _note,
              label: noteLabel,
              hint: notePlaceholder,
              helper: noteCountLine(_note.text.length, NetworkLimits.noteMax),
              maxLength: NetworkLimits.noteMax,
              counter: false,
              maxLines: null,
              minLines: 3,
              textCapitalization: TextCapitalization.sentences,
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            // A Wrap, not a Row: on a narrow phone with large text the two no longer fit side by side, and Send moves
            // under Cancel instead of running off the screen. When both fit it draws as a Row would.
            child: Wrap(
              alignment: WrapAlignment.end,
              spacing: 8,
              runSpacing: 4,
              children: [
                LiGroupPill(
                  key: const Key('connect.cancel'),
                  label: cancelWord,
                  look: LiPillLook.textGrey,
                  onTap: () => Navigator.of(context).pop(),
                ),
                LiGroupPill(
                  key: const Key('connect.send'),
                  label: hasNote ? sendInvitation : sendWithoutNote,
                  look: LiPillLook.filled,
                  shadow: false,
                  onTap: () => Navigator.of(context).pop(_note.text.trim()),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
