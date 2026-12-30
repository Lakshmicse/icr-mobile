import 'package:flutter/widgets.dart';

import 'conversation_controller.dart' show DraftStore;
import 'messaging_launcher.dart';
import 'widgets/new_message_sheet.dart';

/// A conversation's draft with [words] in it (the website's `draftWith`, `composeDraft.ts`): the words alone when
/// nothing is written yet, on a line of their own under what is, and the draft unchanged when it already holds them.
String draftWith(String? draft, String? words) {
  final written = draft ?? '';
  final added = words?.trim() ?? '';
  if (added.isEmpty || written.contains(added)) return written;
  final kept = written.trimRight();
  return kept.isEmpty ? added : '$kept\n$added';
}

/// "Send in a private message", as a group's and a mentor's Share offer it: the New message sheet, where the member
/// picks anyone on ICR; the conversation it starts (or the one the two already share) opens with [text] waiting in
/// its box ([draftWith], so words already waiting there are kept), for the member to add to and send. A link to a
/// record ICR draws as a card (a mentor's page) is drawn as one once it is sent. Answers whether a conversation
/// opened; closing the sheet opens none.
Future<bool> sendInPrivateMessage(BuildContext context, String text) async {
  final id = await showNewMessage(context, MessagingLauncher.repositoryOf(context));
  if (id == null || id.isEmpty || !context.mounted) return false;
  DraftStore.save(id, draftWith(DraftStore.of(id), text));
  await MessagingLauncher.openConversation(context, id);
  return true;
}
