import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/theme/app_colors.dart';
import '../../account/widgets/account_kit.dart' show AccountField, EditSheet, showEditSheet;
import '../company_page_models.dart';
import 'company_hero.dart' show PillButton, PillWeight;
import 'page_parts.dart';

/// Where the viewer stands with the company's team (`RequestToJoinButton`): "Work Here?" (or "Request to Join"),
/// "Request Sent", "Accept From My Companies", or nothing for a member or ICR staff.
class JoinRequestControl extends StatelessWidget {
  const JoinRequestControl({
    super.key,
    required this.state,
    required this.onAsk,
    required this.onAccept,
    this.sending = false,
    this.offerLabel = 'Request to Join',
    this.contained = false,
  });

  final JoinState state;
  final VoidCallback onAsk;
  final VoidCallback onAccept;
  final bool sending;
  final String offerLabel;
  final bool contained;

  @override
  Widget build(BuildContext context) => switch (state) {
    JoinState.none => const SizedBox.shrink(),
    JoinState.invited => _Chip(
      key: const ValueKey('join-invited'),
      label: 'Accept From My Companies',
      icon: LucideIcons.mailOpen,
      onTap: onAccept,
    ),
    JoinState.requested => const _Chip(
      key: ValueKey('join-request-sent'),
      label: 'Request Sent',
      icon: LucideIcons.check,
    ),
    JoinState.offer => PillButton(
      key: const ValueKey('join-request'),
      label: offerLabel,
      icon: LucideIcons.userPlus,
      weight: contained ? PillWeight.contained : PillWeight.outlined,
      onTap: sending ? null : onAsk,
    ),
  };
}

class _Chip extends StatelessWidget {
  const _Chip({super.key, required this.label, required this.icon, this.onTap});

  final String label;
  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final shape = const StadiumBorder(side: BorderSide(color: AppColors.blockRule));
    return Material(
      color: Colors.white,
      shape: shape,
      child: InkWell(
        customBorder: shape,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 14, color: AppColors.onSurfaceVariant),
              const SizedBox(width: 5),
              Text(
                label,
                style: PageText.meta.copyWith(color: AppColors.onSurface, fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// "Ask to Join {company}": a note for the admins, then Send Request. [send] returns null when sent, else the
/// sentence to show; the sheet stays open with what was typed.
Future<bool> showJoinSheet(
  BuildContext context, {
  required String company,
  required Future<String?> Function(String note) send,
}) async {
  final sent = await showEditSheet<bool>(
    context,
    builder: (_) => _JoinSheet(company: company, send: send),
  );
  return sent ?? false;
}

class _JoinSheet extends StatefulWidget {
  const _JoinSheet({required this.company, required this.send});

  final String company;
  final Future<String?> Function(String note) send;

  @override
  State<_JoinSheet> createState() => _JoinSheetState();
}

class _JoinSheetState extends State<_JoinSheet> {
  final _note = TextEditingController();
  bool _sending = false;
  String? _error;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _sending = true;
      _error = null;
    });
    final problem = await widget.send(_note.text.trim());
    if (!mounted) return;
    if (problem == null) {
      Navigator.of(context).pop(true);
      return;
    }
    setState(() {
      _sending = false;
      _error = problem;
    });
  }

  @override
  Widget build(BuildContext context) => EditSheet(
    title: 'Ask to Join ${widget.company}',
    saveLabel: _sending ? 'Sending…' : 'Send Request',
    onSave: _sending ? null : _submit,
    error: _error,
    dirty: _note.text.isNotEmpty,
    children: [
      Text(
        'An admin at ${widget.company} decides. Until then nothing changes for you, and they choose the role you join '
        'with.',
        style: PageText.body,
      ),
      const SizedBox(height: 14),
      AccountField(
        label: 'Anything They Should Know (Optional)',
        controller: _note,
        fieldKey: const ValueKey('join-note'),
        maxLength: joinNoteMax,
        counter: true,
        minLines: 3,
        maxLines: 5,
        onChanged: (_) => setState(() {}),
      ),
    ],
  );
}
