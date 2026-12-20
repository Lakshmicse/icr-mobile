import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../account/phone/phone_sheets.dart' show TestCodeNote;
import 'work_email_controller.dart';

/// "Work Email": the address at the company the person works for now, proven by a code mailed to it (the website's
/// `WorkEmailField`). An enquiry sent for no company needs it verified, so the requirement composer and the quote
/// sheet ask for it in place.
///
/// With an address on file it shows it with a Verified or Not Verified chip, Verify (a code to that address) and
/// Change; otherwise the box, Send Code (Send Again once a code is out), and the code with its own Verify. [error] is
/// the form's sentence when the request cannot go until it is verified. No panel: words, hairlines and white.
///
/// It reads like the fields around it: no star (the forms mark no required field), and the host's label type, box
/// type and box look when it gives them ([labelStyle], [inputStyle], [decoration]), else the composer's.
class WorkEmailField extends StatelessWidget {
  const WorkEmailField({
    super.key,
    required this.controller,
    this.error,
    this.enabled = true,
    this.labelStyle,
    this.inputStyle,
    this.decoration,
  });

  final WorkEmailController controller;

  /// The form's own sentence ("Confirm your business email with the code we send to it").
  final String? error;
  final bool enabled;

  /// The host form's label type ("Work Email"); else the composer's.
  final TextStyle? labelStyle;

  /// The host form's type inside a box, and for the address on file; else the composer's.
  final TextStyle? inputStyle;

  /// The host form's box look, given the hint and the error; else the composer's.
  final InputDecoration Function({String? hint, String? error})? decoration;

  Widget get _label => Text('Work Email', style: labelStyle ?? WorkEmailText.label);

  InputDecoration _box({String? hint, String? error}) =>
      decoration?.call(hint: hint, error: error) ?? _decoration(hint: hint, error: error);

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final c = controller;
        final outside = c.refusal ?? error;
        final children = c.saved.isNotEmpty && !c.editing ? _onFile(c, outside) : _editing(c, outside);
        return Column(
          key: const ValueKey('work-email'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ...children,
            if (c.problem != null) ...[
              const SizedBox(height: 6),
              Text(c.problem!, key: const ValueKey('work-email-problem'), style: WorkEmailText.error),
            ],
          ],
        );
      },
    );
  }

  /// The address on file: its state, and what can be done with it.
  List<Widget> _onFile(WorkEmailController c, String? outside) => [
    _label,
    const SizedBox(height: 6),
    Wrap(
      spacing: 8,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(c.saved, style: inputStyle ?? WorkEmailText.value),
        if (c.verified)
          const _Chip(key: ValueKey('work-email-verified'), label: 'Verified', verified: true)
        else
          const _Chip(key: ValueKey('work-email-unverified'), label: 'Not Verified', verified: false),
      ],
    ),
    const SizedBox(height: 2),
    Row(
      children: [
        if (!c.verified && c.sentTo == null)
          _Link(
            key: const ValueKey('work-email-verify'),
            label: 'Verify',
            onTap: enabled && !c.busy ? () => c.send(c.saved) : null,
          ),
        _Link(key: const ValueKey('work-email-change'), label: 'Change', onTap: enabled && !c.busy ? c.change : null),
      ],
    ),
    ..._code(c),
    if (!c.verified && c.sentTo == null && outside != null)
      Text(outside, key: const ValueKey('work-email-error'), style: WorkEmailText.error),
  ];

  /// The box, for an address not on file yet or being changed.
  List<Widget> _editing(WorkEmailController c, String? outside) {
    final shape = c.shapeError;
    final shown = shape ?? (c.sentTo == null ? outside : null);
    return [
      _label,
      const SizedBox(height: 6),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: TextField(
              key: const ValueKey('work-email-input'),
              controller: c.email,
              enabled: enabled,
              keyboardType: TextInputType.emailAddress,
              autocorrect: false,
              maxLength: 254,
              buildCounter: (context, {required currentLength, required isFocused, maxLength}) => null,
              onChanged: (_) => c.typedChanged(),
              style: inputStyle ?? WorkEmailText.input,
              decoration: _box(hint: 'you@yourcompany.com', error: shown),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            height: 44,
            child: OutlinedButton(
              key: const ValueKey('work-email-send'),
              onPressed: enabled && c.canSend ? () => c.send() : null,
              style: _outlined(_box()),
              child: Text(c.sentTo != null ? 'Send Again' : 'Send Code'),
            ),
          ),
        ],
      ),
      ..._code(c),
      if (c.saved.isNotEmpty)
        Align(
          alignment: Alignment.centerLeft,
          child: _Link(key: const ValueKey('work-email-cancel'), label: 'Cancel', onTap: c.busy ? null : c.cancel),
        ),
    ];
  }

  /// The code that went out: where to, the box and Verify, and the test-mode code.
  List<Widget> _code(WorkEmailController c) {
    final to = c.sentTo;
    if (to == null) return const [];
    return [
      const SizedBox(height: 10),
      Text('We sent a 6-digit code to $to.', key: const ValueKey('work-email-sent'), style: WorkEmailText.help),
      const SizedBox(height: 6),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 160,
            child: TextField(
              key: const ValueKey('work-email-code'),
              controller: c.code,
              enabled: enabled,
              keyboardType: TextInputType.number,
              autofillHints: const [AutofillHints.oneTimeCode],
              inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
              onChanged: (_) => c.codeChanged(),
              style: (inputStyle ?? WorkEmailText.input).copyWith(letterSpacing: 2),
              decoration: _codeBox(),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            height: 44,
            child: FilledButton(
              key: const ValueKey('work-email-verify'),
              onPressed: enabled && c.canVerify ? () => c.verify() : null,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primary,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              child: const Text('Verify'),
            ),
          ),
        ],
      ),
      const SizedBox(height: 6),
      TestCodeNote(
        code: c.devCode,
        onUse: (value) {
          c.code.text = value;
          c.verify(value);
        },
      ),
    ];
  }

  /// The code box: the host's look, labelled "6-Digit Code" in its hint type.
  InputDecoration _codeBox() {
    final base = _box();
    return base.copyWith(labelText: '6-Digit Code', labelStyle: base.hintStyle ?? WorkEmailText.hint);
  }

  /// Send Code's outline follows the boxes' own.
  static ButtonStyle _outlined(InputDecoration box) => OutlinedButton.styleFrom(
    foregroundColor: AppColors.primary,
    side: BorderSide(color: box.enabledBorder?.borderSide.color ?? AppColors.slate200),
    padding: const EdgeInsets.symmetric(horizontal: 12),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
  );

  static InputDecoration _decoration({String? hint, String? error}) => InputDecoration(
    isDense: true,
    hintText: hint,
    hintStyle: WorkEmailText.hint,
    errorText: error,
    errorMaxLines: 3,
    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
    filled: true,
    fillColor: Colors.white,
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: const BorderSide(color: AppColors.slate200),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: const BorderSide(color: AppColors.slate200),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: const BorderSide(color: AppColors.primary, width: 1.4),
    ),
  );
}

/// The field's type.
class WorkEmailText {
  WorkEmailText._();

  static final label = AppText.plexSans(12, FontWeight.w600, AppColors.slate900, lineHeight: 16);
  static final value = AppText.plexSans(14, FontWeight.w600, AppColors.slate900, lineHeight: 20);
  static final input = AppText.plexSans(14, FontWeight.w400, AppColors.onSurface, lineHeight: 20);
  static final hint = AppText.plexSans(14, FontWeight.w400, AppColors.slate400, lineHeight: 20);
  static final help = AppText.plexSans(11, FontWeight.w400, AppColors.slate500, lineHeight: 15);
  static final error = AppText.plexSans(11, FontWeight.w500, AppColors.error, lineHeight: 15);
  static final link = AppText.plexSans(11.5, FontWeight.w600, AppColors.primary, lineHeight: 15);
  static final chip = AppText.plexSans(10.5, FontWeight.w600, AppColors.slate700, lineHeight: 14);
}

/// "Verified" in green with its seal, or "Not Verified" in amber.
class _Chip extends StatelessWidget {
  const _Chip({super.key, required this.label, required this.verified});

  final String label;
  final bool verified;

  @override
  Widget build(BuildContext context) {
    final ink = verified ? AppColors.emerald700 : AppColors.amber800;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: verified ? AppColors.emerald50 : Colors.white,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: verified ? AppColors.emerald200 : AppColors.amber500),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (verified) ...[Icon(LucideIcons.badgeCheck, size: 13, color: ink), const SizedBox(width: 4)],
          Text(label, style: WorkEmailText.chip.copyWith(color: ink)),
        ],
      ),
    );
  }
}

class _Link extends StatelessWidget {
  const _Link({super.key, required this.label, required this.onTap});

  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: onTap,
    style: TextButton.styleFrom(
      minimumSize: const Size(44, 36),
      padding: const EdgeInsets.symmetric(horizontal: 8),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    ),
    child: Text(label, style: WorkEmailText.link.copyWith(color: onTap == null ? AppColors.slate400 : null)),
  );
}
