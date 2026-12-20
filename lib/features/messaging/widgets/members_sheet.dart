import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../messaging_context.dart';
import '../messaging_models.dart';
import '../messaging_styles.dart';
import 'chat_avatar.dart';

/// Who is in a room (a group session's, a course batch's, a group of members), opened from the thread's header or
/// its menu: the people, the reader first and the host next, then any company taking part as a company. A person
/// opens their profile and a company its page; the reader's own row only says "You". The thread's own read names
/// each person by photo and name alone (`MessagingPersonDto` has no headline), so that is what a row shows.
Future<void> showConversationMembers(
  BuildContext context, {
  required Conversation conversation,
  required String? meId,
  String? hostId,
  required ValueChanged<String> onOpen,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
    builder: (sheet) => ConversationMembersSheet(
      conversation: conversation,
      meId: meId,
      hostId: hostId,
      onOpen: (href) {
        Navigator.of(sheet).pop();
        onOpen(href);
      },
    ),
  );
}

class ConversationMembersSheet extends StatelessWidget {
  const ConversationMembersSheet({
    super.key,
    required this.conversation,
    required this.meId,
    this.hostId,
    required this.onOpen,
  });

  final Conversation conversation;
  final String? meId;
  final String? hostId;

  /// Opens an ICR page: a member's profile, a company's page.
  final ValueChanged<String> onOpen;

  /// The reader first, then the host, then everyone else by name.
  List<ChatPerson> get _people {
    int rank(ChatPerson p) => p.id == meId ? 0 : (p.id == hostId ? 1 : 2);
    return [...conversation.participants]..sort((a, b) {
      final byRank = rank(a).compareTo(rank(b));
      return byRank != 0 ? byRank : a.fullName.toLowerCase().compareTo(b.fullName.toLowerCase());
    });
  }

  @override
  Widget build(BuildContext context) {
    final people = _people;
    final companies = conversation.parties;
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.85),
      // The sheet's own `useSafeArea` keeps only the top and the sides clear, and Android 15 and later draw the app
      // behind the navigation bar: this keeps every row above it, the last one too.
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 10),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(color: AppColors.slate300, borderRadius: BorderRadius.circular(2)),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text('Members (${people.length})', style: ChatText.sheetTitle),
              ),
            ),
            const Divider(height: 1, color: ChatColors.rule),
            Flexible(
              child: ListView(
                key: const ValueKey('members-list'),
                shrinkWrap: true,
                padding: const EdgeInsets.symmetric(vertical: 4),
                children: [
                  for (final p in people)
                    ListTile(
                      key: ValueKey('member-${p.id}'),
                      leading: ChatAvatar(picture: p.photo, name: p.fullName, size: 40),
                      title: Text(p.fullName, maxLines: 1, overflow: TextOverflow.ellipsis, style: ChatText.rowName),
                      subtitle: _line(p) == null ? null : Text(_line(p)!, style: ChatText.rowAbout),
                      onTap: p.id == meId || p.id.isEmpty ? null : () => onOpen(memberHref(p.id)),
                    ),
                  if (companies.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                      child: Text('Companies', style: ChatText.section),
                    ),
                  for (final c in companies)
                    ListTile(
                      key: ValueKey('member-company-${c.companyId}'),
                      leading: ChatAvatar(picture: c.logo, name: c.name, size: 40, company: true),
                      title: Text(c.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: ChatText.rowName),
                      subtitle: Text('Company · ${messageTopicLabels[c.topic] ?? c.topic}', style: ChatText.rowAbout),
                      onTap: () => onOpen(companyHref(c.companyId)),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// "You", "Host", or both; null for anyone else.
  String? _line(ChatPerson p) {
    final words = [if (p.id == meId) 'You', if (p.id == hostId) 'Host'];
    return words.isEmpty ? null : words.join(' · ');
  }
}
