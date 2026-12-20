import 'package:flutter/material.dart';

import '../../../core/api/api_error.dart';
import '../../../core/theme/app_colors.dart';
import '../../support/raise_ticket_sheet.dart' show showRaiseTicketSheet;
import '../account_labels.dart';
import '../account_models.dart';
import '../account_rules.dart';
import '../widgets/account_kit.dart';
import 'profile_controller.dart';
import 'profile_fields.dart' show DateSelectField;
import 'profile_kit.dart';

/// Diversity and Inclusion: the person's voluntary, private declaration of their gender and the groups a posting
/// may be reserved for (the website's `DiversitySection` and `DiversityDialog`). A posting restricted to a group or
/// to one gender accepts an application only from someone whose declaration matches; this is where it is reviewed
/// or cleared. Never shown to employers, on the public profile or in talent search.

/// Opens a support request about the profile (the gender, once set, is corrected only by ICR support).
typedef RaiseTicket = Future<void> Function(BuildContext context, {required String category, required String subject});

/// The app's own support form.
Future<void> raiseSupportTicket(BuildContext context, {required String category, required String subject}) =>
    showRaiseTicketSheet(context, category: category, subject: subject);

/// The card: the gender and groups declared and when they were last confirmed, or an invitation to declare.
class DiversitySection extends StatelessWidget {
  const DiversitySection({super.key, required this.declaration, required this.onEdit});

  final DiversityDeclaration declaration;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final d = declaration;
    final confirmed = d.confirmedAt;
    return SectionCard(
      title: 'Diversity and Inclusion',
      note: 'Private to You',
      onEdit: d.isEmpty ? null : onEdit,
      editLabel: 'Edit Diversity and Inclusion',
      editKey: const Key('profile.diversity.edit'),
      child: d.isEmpty
          ? ProfileEmptyPrompt(
              text:
                  'Optional. A few job openings are for a certain group or gender. Declaring here lets you apply to '
                  'them without being asked each time.',
              action: 'Add a Declaration',
              actionKey: const Key('profile.diversity.add'),
              onAction: onEdit,
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (d.gender != null) Text('Gender: ${genderLabels[d.gender] ?? d.gender}', style: AccountText.body),
                for (final g in d.groups) Text(diversityGroupLabels[g] ?? g, style: AccountText.body),
                if (confirmed != null) ...[
                  const SizedBox(height: 4),
                  Text('Last confirmed ${DateSelectField.format(confirmed)}.', style: AccountText.meta),
                ],
              ],
            ),
    );
  }
}

/// "Diversity and Inclusion": the gender (shown, not chosen, once it is locked) and the groups. True when it saved.
Future<bool> showDiversitySheet(
  BuildContext context,
  MyProfileController controller, {
  RaiseTicket raiseTicket = raiseSupportTicket,
}) async =>
    await showEditSheet<bool>(
      context,
      builder: (_) => DiversitySheet(controller: controller, raiseTicket: raiseTicket),
    ) ??
    false;

class DiversitySheet extends StatefulWidget {
  const DiversitySheet({super.key, required this.controller, this.raiseTicket = raiseSupportTicket});

  final MyProfileController controller;
  final RaiseTicket raiseTicket;

  @override
  State<DiversitySheet> createState() => _DiversitySheetState();
}

class _DiversitySheetState extends State<DiversitySheet> {
  late final DiversityDeclaration _initial = widget.controller.profile.value?.declaration ?? DiversityDeclaration.none;
  late String? _gender = _initial.gender;
  late final List<String> _groups = [..._initial.groups];
  bool _saving = false;
  String? _error;

  bool get _genderChanged => _gender != _initial.gender;
  bool get _groupsChanged =>
      _groups.toSet().difference(_initial.groups.toSet()).isNotEmpty ||
      _initial.groups.toSet().difference(_groups.toSet()).isNotEmpty;
  bool get _dirty => _genderChanged || _groupsChanged;

  /// Why it cannot be saved as it stands, shown the moment the contradiction is made.
  String? get _problem => diversityProblem(_gender, _groups, _initial.groups);

  /// "Contact ICR Support" for a gender that is wrong: the one call a later round gives its context.
  void _contactSupport() => widget.raiseTicket(context, category: 'OTHER', subject: 'Correct the gender on my profile');

  Future<void> _save() async {
    if (_saving || _problem != null) return;
    if (!_dirty) {
      Navigator.of(context).pop(false);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.controller.saveDeclaration(gender: _gender, groups: [..._groups]);
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) setState(() => _error = ApiError.from(e).message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _heading(String text) => Padding(
    padding: const EdgeInsets.only(bottom: 4),
    child: Text(text, style: AccountText.label.copyWith(fontSize: 14)),
  );

  @override
  Widget build(BuildContext context) {
    final problem = _problem;
    final locked = genderIsLocked(_initial.gender);
    return EditSheet(
      key: const Key('diversitySheet'),
      title: 'Diversity and Inclusion',
      saving: _saving,
      error: _error,
      dirty: _dirty,
      onSave: problem == null ? _save : null,
      children: [
        _heading('Gender'),
        if (locked) ...[
          Text(genderLabels[_initial.gender] ?? _initial.gender!, style: AccountText.body),
          const SizedBox(height: 4),
          Text(
            'Your gender cannot be changed here once it is set, so roles open to one gender stay fair to everyone. '
            'If it is wrong, contact ICR support.',
            key: const Key('diversity.locked'),
            style: AccountText.meta,
          ),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton(
              key: const Key('profile.diversity.support'),
              onPressed: _contactSupport,
              style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: const Size(0, 36)),
              child: Text('Contact ICR Support', style: AccountText.link),
            ),
          ),
        ] else ...[
          RadioGroup<String>(
            groupValue: _gender ?? '',
            onChanged: (v) => setState(() => _gender = v == null || v.isEmpty ? null : v),
            child: Column(
              children: [
                for (final (key, label) in [
                  for (final e in genderLabels.entries) (e.key, e.value),
                  ('', genderNotStated),
                ])
                  RadioListTile<String>(
                    key: Key('diversity.gender.${key.isEmpty ? 'NONE' : key}'),
                    value: key,
                    title: Text(label, style: AccountText.body.copyWith(color: AppColors.onSurface)),
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    activeColor: AppColors.primary,
                  ),
              ],
            ),
          ),
          Text(
            'Some postings are open only to female, male or non-binary candidates. Only you can see this. Once set, '
            'only ICR support can change it.',
            style: AccountText.meta,
          ),
        ],
        const SizedBox(height: 16),
        _heading('Groups'),
        for (final MapEntry(key: key, value: label) in diversityGroupLabels.entries)
          AccountCheck(
            key: Key('diversity.group.$key'),
            value: _groups.contains(key),
            label: label,
            onChanged: (on) => setState(() => on ? _groups.add(key) : _groups.remove(key)),
          ),
        if (problem != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(problem, key: const Key('diversity.problem'), style: AccountText.error),
          ),
        const SizedBox(height: 4),
        Text(
          'Never shown to employers, on your public profile or in talent search. Ticking a box lets you apply to '
          'postings reserved for that group. Clear every box to remove the declaration.',
          style: AccountText.meta,
        ),
      ],
    );
  }
}
