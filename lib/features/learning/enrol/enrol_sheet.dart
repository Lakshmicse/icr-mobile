/// The enrol sheet: the website's enrol dialog (`EnrollPanel.tsx:780-860`) as a bottom sheet. It names the course,
/// says what happens to the place, lists the run's facts as chips, offers the plan place and, for a place bought
/// here, the price line by line with a discount code; for a requested place, a note for the institute. It watches
/// the course sheet's controller, so the plan switch and the code change what it shows.
library;

import 'package:flutter/material.dart';

import '../../../core/store_rules.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/buttons.dart';
import '../../payments/checkout_start.dart';
import '../course_framework.dart';
import '../course_sheet_controller.dart';
import '../learning_format.dart';
import '../learning_styles.dart';
import 'course_offer.dart';
import 'price_breakdown.dart';

/// How the enrol sheet was left, when not by Cancel.
sealed class EnrolSheetResult {
  const EnrolSheetResult();
}

/// The place was requested (or the waitlist joined): the course sheet now shows it.
class EnrolSheetEnrolled extends EnrolSheetResult {
  const EnrolSheetEnrolled();
}

/// The checkout started; [start] is what the course sheet runs, and [covered] whether a plan place paid for it.
class EnrolSheetCheckout extends EnrolSheetResult {
  const EnrolSheetCheckout(this.start, {required this.covered});

  final CheckoutStart start;
  final bool covered;
}

Future<EnrolSheetResult?> showEnrolSheet(BuildContext context, CourseSheetController controller) {
  return showModalBottomSheet<EnrolSheetResult>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: Colors.white,
    builder: (_) => EnrolSheet(controller: controller),
  );
}

class EnrolSheet extends StatefulWidget {
  const EnrolSheet({super.key, required this.controller});

  final CourseSheetController controller;

  @override
  State<EnrolSheet> createState() => _EnrolSheetState();
}

class _EnrolSheetState extends State<EnrolSheet> {
  final _note = TextEditingController();
  String? _refusal;

  CourseSheetController get _controller => widget.controller;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  /// A second tap before the button has faded sends nothing.
  bool get _sending => _controller.enrolling || _controller.checkingOut;

  Future<void> _submit() async {
    if (_sending) return;
    setState(() => _refusal = null);
    final refusal = await _controller.enrol(note: _note.text);
    if (!mounted) return;
    if (refusal != null) {
      setState(() => _refusal = refusal);
      return;
    }
    Navigator.pop(context, const EnrolSheetEnrolled());
  }

  Future<void> _pay() async {
    if (_sending) return;
    setState(() => _refusal = null);
    final covered = _controller.covered;
    final start = await _controller.startCheckout();
    if (!mounted || start == null) return;
    Navigator.pop(context, EnrolSheetCheckout(start, covered: covered));
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        final c = _controller;
        final course = c.course;
        final quote = c.quote;
        final paying = c.payable && quote != null;
        final error = _refusal ?? c.checkoutError;
        final note = c.full
            ? 'This batch is full. We will contact you in order if a seat frees up.'
            : c.covered
            ? 'Your place is confirmed straight away, paid for by a course place your plan includes. You will be '
                  'contacted with joining details.'
            : c.payable
            ? 'Your place is confirmed as soon as the payment goes through. You will be contacted with joining '
                  'details.'
            : 'Your place is reserved once the ICR team confirms it. You will be contacted with joining details.';
        return SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + MediaQuery.viewInsetsOf(context).bottom),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    c.full ? 'Join the Waitlist — ${course.title}' : 'Enrol — ${course.title}',
                    style: LearningText.formTitle,
                  ),
                  const SizedBox(height: 10),
                  if (error != null) ...[
                    Text(error, key: const ValueKey('enrol-error'), style: LearningText.sheetError),
                    const SizedBox(height: 10),
                  ],
                  Text(note, style: LearningText.takeaway),
                  const SizedBox(height: 12),
                  Wrap(spacing: 6, runSpacing: 6, children: [for (final chip in _chips(c)) _Chip(chip)]),
                  if (!c.full && quote?.place != null) ...[const SizedBox(height: 12), PlanPlaceOption(controller: c)],
                  const SizedBox(height: 12),
                  if (paying)
                    PriceBreakdown(controller: c)
                  else if (c.sales != null)
                    TextField(
                      key: const ValueKey('enrol-note'),
                      controller: _note,
                      minLines: 3,
                      maxLines: 6,
                      style: LearningText.formInput,
                      decoration: const InputDecoration(
                        labelText: 'Anything We Should Know? (Optional)',
                        helperText: 'Employer sponsorship, accessibility needs, questions about the cohort.',
                        helperMaxLines: 2,
                        border: OutlineInputBorder(),
                      ),
                    ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
                      const SizedBox(width: 8),
                      Expanded(child: _action(c, paying)),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _action(CourseSheetController c, bool paying) {
    final waiting = c.quoting || c.checkingOut || c.enrolling || c.busy;
    if (paying) {
      final quote = c.quote!;
      if (c.covered) {
        return PrimaryButton(
          key: const ValueKey('enrol-pay'),
          label: c.checkingOut ? 'Confirming…' : 'Confirm My Place',
          onPressed: waiting ? null : _pay,
        );
      }
      if (!StoreRules.sellsDigitalGoods) {
        return const PrimaryButton(key: ValueKey('enrol-pay'), label: 'Not Available in the App');
      }
      return PrimaryButton(
        key: const ValueKey('enrol-pay'),
        label: c.checkingOut ? 'Starting Payment…' : 'Pay ${courseRupees(quote.totalPaisa)}',
        onPressed: waiting ? null : _pay,
      );
    }
    return PrimaryButton(
      key: const ValueKey('enrol-submit'),
      label: c.enrolling
          ? 'Submitting…'
          : c.full
          ? 'Join Waitlist'
          : 'Confirm Enrolment',
      onPressed: waiting ? null : _submit,
    );
  }

  /// The course's code, the run's title, its start, its length and how it is delivered.
  static List<String> _chips(CourseSheetController c) {
    final course = c.course;
    final run = c.selectedRun;
    final starts = run?.startsAt ?? course.batchStartsAt;
    final delivery = run == null ? deliveryModeText(course.deliveryMode) : deliveryModeText(runModeKey(run));
    return [
      course.code,
      ?run?.title,
      if (starts != null) longDay(starts),
      ?(run?.durationLabel ?? course.durationLabel),
      if (delivery != null) titleCase(delivery),
    ];
  }
}

class _Chip extends StatelessWidget {
  const _Chip(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.outlineVariant),
      ),
      child: Text(label, style: LearningText.sheetChip),
    );
  }
}
