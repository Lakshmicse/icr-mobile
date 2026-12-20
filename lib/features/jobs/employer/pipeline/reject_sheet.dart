import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/buttons.dart';
import '../../../career/career_styles.dart';
import '../../../career/career_widgets.dart';
import '../../jobs_styles.dart';
import '../hiring_sheets.dart';
import 'pipeline_models.dart';

/// The most a rejection's message may hold (the API's `REJECTION_MESSAGE_MAX`).
const rejectionMessageMax = 4000;

/// Rejects one applicant, as the website's `RejectDialog`: a reason is always asked, and a message to the candidate
/// is offered, ticked, with the website's words. [onSubmit] sends it and hands back the API's sentence when it is
/// refused (the sheet stays open with what was set) or null when it went through (the sheet closes). The frame's X is
/// Cancel.
Future<void> showRejectSheet(
  BuildContext context, {
  required String name,
  required Future<String?> Function(RejectDecision decision) onSubmit,
  String? jobTitle,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(18))),
    builder: (_) =>
        RejectSheet(key: const ValueKey('reject-sheet'), name: name, jobTitle: jobTitle, onSubmit: onSubmit),
  );
}

class RejectSheet extends StatefulWidget {
  const RejectSheet({super.key, required this.name, required this.onSubmit, this.jobTitle});

  final String name;
  final String? jobTitle;
  final Future<String?> Function(RejectDecision decision) onSubmit;

  @override
  State<RejectSheet> createState() => _RejectSheetState();
}

class _RejectSheetState extends State<RejectSheet> {
  late final _message = TextEditingController(text: rejectionMessageFor(widget.jobTitle));
  RejectionReason? _reason;
  bool _send = true;
  bool _busy = false;
  String? _problem;

  @override
  void dispose() {
    _message.dispose();
    super.dispose();
  }

  Future<void> _reject() async {
    final reason = _reason;
    if (reason == null) return;
    final text = _message.text.trim();
    setState(() {
      _busy = true;
      _problem = null;
    });
    final error = await widget.onSubmit(RejectDecision(reason, message: _send && text.isNotEmpty ? text : null));
    if (!mounted) return;
    if (error == null) {
      Navigator.of(context).pop();
    } else {
      setState(() {
        _busy = false;
        _problem = error;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    // While the rejection is on its way the sheet stays, as the website's dialog does (no `onClose` while pending),
    // so its answer is never lost: the X is off, the back button and a tap outside are refused, and a swipe down is
    // taken here before the sheet's own drag can close it.
    final swallow = _busy ? (Object _) {} : null;
    return PopScope(
      canPop: !_busy,
      child: GestureDetector(
        behavior: _busy ? HitTestBehavior.opaque : null,
        onVerticalDragStart: swallow,
        onVerticalDragUpdate: swallow,
        onVerticalDragEnd: swallow,
        child: _sheet(),
      ),
    );
  }

  Widget _sheet() {
    return HiringSheetFrame(
      title: 'Reject ${widget.name}?',
      canClose: !_busy,
      action: PrimaryButton(
        key: const ValueKey('reject-confirm'),
        label: _busy ? 'Rejecting…' : 'Reject',
        color: AppColors.error,
        onPressed: _reason == null || _busy ? null : _reject,
      ),
      children: [
        const HiringLabel('Reason'),
        HiringChoices(
          keyPrefix: 'reject-reason',
          options: [for (final r in RejectionReason.values) (r.api, r.chip)],
          value: _reason?.api ?? '',
          onPick: (v) => setState(() => _reason = RejectionReason.fromApi(v)),
        ),
        const SizedBox(height: 6),
        CheckboxListTile(
          key: const ValueKey('reject-send'),
          dense: true,
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          value: _send,
          title: Text('Send Them a Message', style: CareerText.bodyStrong),
          onChanged: (v) => setState(() => _send = v ?? false),
        ),
        if (_send) ...[
          const HiringLabel('Message'),
          TextField(
            key: const ValueKey('reject-message'),
            controller: _message,
            minLines: 5,
            maxLines: 12,
            maxLength: rejectionMessageMax,
            style: JobsText.formInput,
            decoration: hiringDecoration().copyWith(
              helperText: '{first name} becomes each candidate’s name.',
              helperMaxLines: 2,
            ),
          ),
        ],
        if (_problem != null) KeyedSubtree(key: const ValueKey('reject-problem'), child: FormProblem(_problem!)),
      ],
    );
  }
}
