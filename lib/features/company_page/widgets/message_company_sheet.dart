import 'package:flutter/material.dart';

import '../../../core/widgets/chips.dart';
import '../../account/widgets/account_kit.dart' show AccountField, EditSheet, showEditSheet;
import '../company_page_models.dart';
import 'page_parts.dart';

/// What "Message" sends: the topic and the words.
typedef CompanyMessage = ({MessageTopic topic, String body});

/// "Message {company}" (`MessageCompanyDialog`): what it is about, then the message. Returns what to send, or null
/// when closed; the caller opens the conversation (`MessagingLauncher.withCompany`).
Future<CompanyMessage?> showMessageCompanySheet(
  BuildContext context, {
  required String company,
  required bool sells,
  MessageTopic topic = MessageTopic.general,
}) => showEditSheet<CompanyMessage>(
  context,
  builder: (_) => MessageCompanySheet(company: company, sells: sells, topic: topic),
);

class MessageCompanySheet extends StatefulWidget {
  const MessageCompanySheet({super.key, required this.company, required this.sells, required this.topic});

  final String company;
  final bool sells;
  final MessageTopic topic;

  @override
  State<MessageCompanySheet> createState() => _MessageCompanySheetState();
}

class _MessageCompanySheetState extends State<MessageCompanySheet> {
  final _body = TextEditingController();
  late MessageTopic _topic = MessageTopic.offered(sells: widget.sells).contains(widget.topic)
      ? widget.topic
      : MessageTopic.general;
  String? _error;

  @override
  void dispose() {
    _body.dispose();
    super.dispose();
  }

  void _send() {
    final text = _body.text.trim();
    if (text.isEmpty) {
      setState(() => _error = 'Write your message first.');
      return;
    }
    if (text.length > companyMessageMax) {
      setState(() => _error = 'Keep your message to $companyMessageMax characters.');
      return;
    }
    Navigator.of(context).pop<CompanyMessage>((topic: _topic, body: text));
  }

  @override
  Widget build(BuildContext context) => EditSheet(
    title: 'Message ${widget.company}',
    saveLabel: 'Send',
    onSave: _body.text.trim().isEmpty ? null : _send,
    error: _error,
    dirty: _body.text.isNotEmpty,
    children: [
      Text('What Is It About?', style: PageText.bodyStrong),
      const SizedBox(height: 8),
      Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final t in MessageTopic.offered(sells: widget.sells))
            IcrChip(
              key: ValueKey('topic-${t.name}'),
              label: t.label,
              height: 30,
              tone: _topic == t ? ChipTone.primary : ChipTone.outlined,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              onTap: () => setState(() => _topic = t),
            ),
        ],
      ),
      const SizedBox(height: 16),
      AccountField(
        label: 'My Message',
        controller: _body,
        fieldKey: const ValueKey('company-message-body'),
        required: true,
        maxLength: companyMessageMax,
        counter: true,
        minLines: 4,
        maxLines: 8,
        helper: 'It goes to the people at the company who answer this kind of message.',
        onChanged: (_) => setState(() => _error = null),
      ),
    ],
  );
}
