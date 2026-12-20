import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/theme/app_colors.dart';
import '../../core/util/links.dart' show showMessage;
import '../../core/widgets/buttons.dart';
import '../jobs/jobs_styles.dart';
import 'career_models.dart';
import 'career_styles.dart';
import 'company_insights_controller.dart';

/// "Write a review": the member's say about working at the company. It is
/// anonymous and goes through moderation before it shows; sending it again
/// replaces the earlier one (the form opens with what they wrote).
Future<void> showReviewForm(BuildContext context, CompanyInsightsController controller) async {
  final sent = await _showForm(context, ReviewForm(controller: controller));
  if (sent == true && context.mounted) {
    showMessage(context, 'Thank you. Your review is anonymous and will appear once ICR has reviewed it.');
  }
}

Future<bool?> _showForm(BuildContext context, Widget form) => showModalBottomSheet<bool>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  backgroundColor: Colors.white,
  constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.92),
  builder: (_) => form,
);

const _employmentStatuses = [('CURRENT', 'Current Employee'), ('FORMER', 'Former Employee')];

/// The review form's frame: a title, the fields, the API's refusal, and the send button.
class _FormFrame extends StatelessWidget {
  const _FormFrame({
    required this.title,
    required this.lead,
    required this.children,
    required this.submitLabel,
    required this.sending,
    required this.onSubmit,
    this.problem,
  });

  final String title;
  final String lead;
  final List<Widget> children;
  final String submitLabel;
  final bool sending;
  final VoidCallback onSubmit;
  final String? problem;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + MediaQuery.viewInsetsOf(context).bottom),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(title, style: JobsText.formTitle),
            const SizedBox(height: 4),
            Text(lead, style: JobsText.formHelp),
            const SizedBox(height: 12),
            // The fields scroll; the refusal and the send button stay in reach.
            Flexible(
              child: SingleChildScrollView(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: children),
              ),
            ),
            if (problem != null) ...[
              const SizedBox(height: 4),
              Text(
                problem!,
                key: const ValueKey('form-problem'),
                style: JobsText.formHelp.copyWith(color: AppColors.error),
              ),
            ],
            const SizedBox(height: 12),
            PrimaryButton(
              label: sending ? 'Sending…' : submitLabel,
              icon: LucideIcons.send,
              onPressed: sending ? null : onSubmit,
            ),
          ],
        ),
      ),
    );
  }
}

Widget _field(
  String label,
  TextEditingController controller, {
  Key? fieldKey,
  int minLines = 1,
  int? maxLines,
  int? maxLength,
  TextInputType? keyboard,
  List<TextInputFormatter>? formatters,
  String? hint,
  String? prefix,
}) => Padding(
  padding: const EdgeInsets.only(bottom: 14),
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: JobsText.formLabel),
      const SizedBox(height: 4),
      TextField(
        key: fieldKey,
        controller: controller,
        minLines: minLines,
        maxLines: maxLines ?? (minLines > 1 ? minLines + 3 : 1),
        maxLength: maxLength,
        keyboardType: keyboard,
        inputFormatters: formatters,
        style: JobsText.formInput,
        decoration: InputDecoration(
          hintText: hint,
          prefixText: prefix,
          isDense: true,
          counterText: '',
          border: const OutlineInputBorder(),
        ),
      ),
    ],
  ),
);

Widget _stars(String label, int value, ValueChanged<int> onChanged, String keyPrefix, {double size = 28}) => Padding(
  padding: const EdgeInsets.only(bottom: 10),
  child: Row(
    children: [
      Expanded(child: Text(label, style: JobsText.formLabel)),
      StarPicker(value: value, onChanged: onChanged, size: size, keyPrefix: keyPrefix),
    ],
  ),
);

Widget _choices(
  String label,
  List<(String, String)> options,
  String? value,
  ValueChanged<String?> onChanged,
  String keyPrefix,
) => Padding(
  padding: const EdgeInsets.only(bottom: 14),
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: JobsText.formLabel),
      const SizedBox(height: 6),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final (key, text) in options)
            ChoiceChip(
              key: ValueKey('$keyPrefix-$key'),
              label: Text(text),
              selected: value == key,
              // Tapping the chosen one again takes it back: "prefer not to say".
              onSelected: (on) => onChanged(on ? key : null),
            ),
        ],
      ),
    ],
  ),
);

class ReviewForm extends StatefulWidget {
  const ReviewForm({super.key, required this.controller});

  final CompanyInsightsController controller;

  @override
  State<ReviewForm> createState() => _ReviewFormState();
}

class _ReviewFormState extends State<ReviewForm> {
  late final EmployerReview? _earlier = widget.controller.mine;
  late int _overall = _earlier?.rating ?? 0;
  late final Map<String, int> _subs = {...?_earlier?.subRatings};
  late final _title = TextEditingController(text: _earlier?.title);
  late final _pros = TextEditingController(text: _earlier?.pros);
  late final _cons = TextEditingController(text: _earlier?.cons);
  late final _advice = TextEditingController(text: _earlier?.advice);
  late final _jobTitle = TextEditingController(text: _earlier?.jobTitle);
  late String? _status = _earlier?.employmentStatus;
  String? _problem;
  bool _sending = false;

  @override
  void dispose() {
    for (final c in [_title, _pros, _cons, _advice, _jobTitle]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    final draft = ReviewDraft(
      overall: _overall,
      title: _title.text,
      pros: _pros.text,
      cons: _cons.text,
      subRatings: {
        for (final e in _subs.entries)
          if (e.value > 0) e.key: e.value,
      },
      advice: _advice.text,
      jobTitle: _jobTitle.text,
      employmentStatus: _status,
    );
    final problem = draft.problem;
    if (problem != null) {
      setState(() => _problem = problem);
      return;
    }
    setState(() {
      _sending = true;
      _problem = null;
    });
    final refusal = await widget.controller.submitReview(draft);
    if (!mounted) return;
    if (refusal != null) {
      // What was typed stays: only the sentence is new.
      setState(() {
        _sending = false;
        _problem = refusal;
      });
      return;
    }
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final company = widget.controller.company.name;
    return _FormFrame(
      title: _earlier == null ? 'Review $company' : 'Update Your Review of $company',
      lead: 'Reviews are published anonymously after ICR has reviewed them.',
      submitLabel: _earlier == null ? 'Submit Review' : 'Replace My Review',
      sending: _sending,
      problem: _problem,
      onSubmit: _submit,
      children: [
        _stars('Overall Rating', _overall, (v) => setState(() => _overall = v), 'overall', size: 34),
        for (final e in reviewSubRatings.entries)
          _stars(e.value, _subs[e.key] ?? 0, (v) => setState(() => _subs[e.key] = v), 'sub-${e.key}', size: 22),
        const SizedBox(height: 4),
        _field('Headline', _title, fieldKey: const ValueKey('review-title'), maxLength: ReviewDraft.titleMax),
        _field(
          'Pros',
          _pros,
          fieldKey: const ValueKey('review-pros'),
          minLines: 2,
          maxLength: ReviewDraft.textMax,
          hint: 'What is good about working here',
        ),
        _field(
          'Cons',
          _cons,
          fieldKey: const ValueKey('review-cons'),
          minLines: 2,
          maxLength: ReviewDraft.textMax,
          hint: 'What could be better',
        ),
        _field('Advice to Management (Optional)', _advice, minLines: 2, maxLength: ReviewDraft.textMax),
        _field('My Job Title (Optional)', _jobTitle, maxLength: ReviewDraft.jobTitleMax),
        _choices('Employment Status', _employmentStatuses, _status, (v) => setState(() => _status = v), 'status'),
      ],
    );
  }
}
