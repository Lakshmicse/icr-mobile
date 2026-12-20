import 'package:flutter/material.dart';

import '../../../../core/api/api_error.dart';
import '../../../../core/theme/app_colors.dart';
import '../../account_labels.dart';
import '../../account_models.dart';
import '../../account_rules.dart';
import '../../widgets/account_kit.dart';
import '../profile_controller.dart';
import '../profile_fields.dart' show DateSelectField;
import 'preference_fields.dart';

/// "Job Preferences": whether they are ready for their next role and who may see it, and what they want next (the
/// website's `JobPreferencesDialog`). True when it saved.
Future<bool> showJobPreferencesSheet(BuildContext context, MyProfileController controller) async =>
    await showEditSheet<bool>(context, builder: (_) => JobPreferencesSheet(controller: controller)) ?? false;

/// The "Availability" choice for someone who has resigned and names their last day.
const _serving = 'SERVING';

/// The sheet behind [showJobPreferencesSheet]. Seeded once from the profile, when it opens.
class JobPreferencesSheet extends StatefulWidget {
  const JobPreferencesSheet({super.key, required this.controller});

  final MyProfileController controller;

  @override
  State<JobPreferencesSheet> createState() => _JobPreferencesSheetState();
}

class _JobPreferencesSheetState extends State<JobPreferencesSheet> {
  late final JobPreferences _initial = widget.controller.profile.value?.preferences ?? JobPreferences.none;

  late String _status = _initial.status ?? 'OFF';
  late String _visibility = _initial.visibility;
  late List<String> _roles = [..._initial.roles];
  late List<String> _places = [..._initial.locations];
  late bool _relocate = _initial.relocate;
  late List<String> _modes = [..._initial.workModes];
  late List<String> _kinds = [..._initial.employmentTypes];
  late List<String> _industries = [..._initial.industries];
  late List<String> _functions = [..._initial.functions];
  late String? _shift = _initial.shift;
  late String? _start = _initial.lastWorkingDay != null ? _serving : _initial.noticePeriodDays?.toString();
  late DateTime? _lastDay = _initial.lastWorkingDay == null ? null : DateTime.tryParse(_initial.lastWorkingDay!);
  late final _salary = TextEditingController(text: _initial.expectedSalary?.toString() ?? '');
  late bool _showSalary = _initial.showExpectedSalary;

  /// What the sheet held when it opened, to tell a change.
  late final String _seed = _draft.toPatch().toString();

  bool _tried = false;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _seed; // Taken before anything is changed.
    // Master Data's names, once: read after the first frame (it tells the page, which is mid-build now), and the
    // sheet, which listens to nothing, draws them when they come.
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await widget.controller.loadMasters();
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _salary.dispose();
    super.dispose();
  }

  bool get _looking => _status != 'OFF';
  bool get _servingNotice => _start == _serving;
  DateTime get _today {
    final now = widget.controller.clock();
    return DateTime(now.year, now.month, now.day);
  }

  static String _dayKey(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  JobPreferences get _draft {
    final salary = salaryOf(_salary.text);
    return JobPreferences(
      status: _looking ? _status : null,
      visibility: _visibility,
      since: _initial.since,
      roles: _roles,
      locations: _places,
      relocate: _relocate,
      workModes: _modes,
      employmentTypes: _kinds,
      industries: _industries,
      functions: _functions,
      shift: _shift,
      noticePeriodDays: _servingNotice || _start == null ? null : int.tryParse(_start!),
      lastWorkingDay: _servingNotice && _lastDay != null ? _dayKey(_lastDay!) : null,
      expectedSalary: salary == null || salary < 0 ? null : salary,
      showExpectedSalary: _showSalary,
    );
  }

  bool get _dirty => _draft.toPatch().toString() != _seed;

  ({String? salary, String? lastDay}) get _problems =>
      preferenceProblems(salary: _salary.text, serving: _servingNotice, lastDay: _lastDay, today: _today);

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _tried = true);
    final p = _problems;
    if (p.salary != null || p.lastDay != null) return;
    if (!_dirty) {
      Navigator.of(context).pop(false);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.controller.savePreferences(_draft);
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) setState(() => _error = ApiError.from(e).message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _pickShift() async {
    final picked = await showAccountPicker<String>(
      context,
      title: 'Shift Preference',
      items: ['', ...shiftLabels.keys],
      labelOf: (k) => k.isEmpty ? 'No Preference' : shiftLabels[k]!,
      selected: _shift ?? '',
    );
    if (picked != null && mounted) setState(() => _shift = picked.isEmpty ? null : picked);
  }

  Future<void> _pickStart() async {
    final picked = await showAccountPicker<String>(
      context,
      title: 'Availability',
      items: ['', for (final d in noticePeriodLabels.keys) '$d', _serving],
      labelOf: _startLabel,
      selected: _start ?? '',
    );
    if (picked != null && mounted) setState(() => _start = picked.isEmpty ? null : picked);
  }

  static String _startLabel(String k) => switch (k) {
    '' => 'No Preference',
    _serving => 'Serving Notice',
    _ => noticePeriodLabels[int.tryParse(k)] ?? k,
  };

  Widget _heading(String text) => Padding(
    padding: const EdgeInsets.only(bottom: 4),
    child: Text(text, style: AccountText.label.copyWith(fontSize: 14)),
  );

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final masters = c.masters.value;
    final problems = _problems;
    final today = _today;
    final latest = today.add(const Duration(days: lastWorkingDayMaxDays));
    final lastDay = _lastDay;
    return EditSheet(
      key: const Key('prefsSheet'),
      title: 'Job Preferences',
      saving: _saving,
      error: _error,
      dirty: _dirty,
      onSave: _save,
      children: [
        _heading('Are You Looking?'),
        RadioGroup<String>(
          groupValue: _status,
          onChanged: (v) => setState(() => _status = v ?? _status),
          child: Column(
            children: [
              for (final (key, label) in nextRoleStatusOptions)
                RadioListTile<String>(
                  key: Key('prefs.status.$key'),
                  value: key,
                  title: Text(label, style: AccountText.body.copyWith(color: AppColors.onSurface)),
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  activeColor: AppColors.primary,
                ),
            ],
          ),
        ),
        if (_looking) ...[
          const SizedBox(height: 8),
          _heading('Who Can See It?'),
          RadioGroup<String>(
            groupValue: _visibility,
            onChanged: (v) => setState(() => _visibility = v ?? _visibility),
            child: Column(
              children: [
                for (final MapEntry(key: key, value: (label, hint)) in nextRoleVisibilityLabels.entries)
                  RadioListTile<String>(
                    key: Key('prefs.visibility.$key'),
                    value: key,
                    title: Text(label, style: AccountText.body.copyWith(color: AppColors.onSurface)),
                    subtitle: Text(hint, style: AccountText.meta),
                    isThreeLine: true,
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    activeColor: AppColors.primary,
                  ),
              ],
            ),
          ),
          Text('This also keeps you findable in talent search.', style: AccountText.meta),
        ],
        const SizedBox(height: 16),
        TagSearchField(
          keyPrefix: 'prefs.roles',
          label: 'Roles',
          hint: 'e.g. Facility Manager',
          items: _roles,
          onChanged: (v) => setState(() => _roles = v),
          load: c.repository.jobTitles,
          max: maxPreferences,
          maxLength: maxPreferenceLength,
        ),
        TagSearchField(
          keyPrefix: 'prefs.locations',
          label: 'Locations',
          hint: 'Search cities',
          items: _places,
          onChanged: (v) => setState(() => _places = v),
          load: () async => [for (final city in await c.repository.cities()) city.name],
          max: maxPreferences,
          maxLength: maxPreferenceLength,
        ),
        SwitchListTile(
          key: const Key('prefs.relocate'),
          value: _relocate,
          onChanged: (v) => setState(() => _relocate = v),
          title: Text(
            'Open to Relocating for the Right Job',
            style: AccountText.body.copyWith(color: AppColors.onSurface),
          ),
          contentPadding: EdgeInsets.zero,
          dense: true,
        ),
        const SizedBox(height: 8),
        MultiChoiceChips(
          keyPrefix: 'prefs.mode',
          label: 'Work Mode',
          options: [for (final e in workModeLabels.entries) (e.key, e.value)],
          selected: _modes,
          onChanged: (v) => setState(() => _modes = v),
          emptyText: 'No Preference',
        ),
        MultiChoiceChips(
          keyPrefix: 'prefs.type',
          label: 'Job Types',
          options: employmentTypes,
          selected: _kinds,
          onChanged: (v) => setState(() => _kinds = v),
          emptyText: 'Any kind of job',
        ),
        PickManyField(
          keyPrefix: 'prefs.industries',
          label: 'Industry',
          options: masters?.industries ?? industries,
          selected: _industries,
          onChanged: (v) => setState(() => _industries = v),
          max: maxDesiredIndustries,
          emptyText: 'Any industry',
        ),
        PickManyField(
          keyPrefix: 'prefs.functions',
          label: 'Job Functions',
          options: masters?.jobFunctions ?? jobFunctions,
          selected: _functions,
          onChanged: (v) => setState(() => _functions = v),
          max: maxDesiredFunctions,
          emptyText: 'Any function',
        ),
        AccountSelectField(
          key: const Key('prefs.shift'),
          label: 'Shift Preference',
          hint: 'No Preference',
          value: _shift == null ? null : shiftLabels[_shift] ?? _shift,
          onTap: _pickShift,
          onClear: () => setState(() => _shift = null),
        ),
        AccountSelectField(
          key: const Key('prefs.start'),
          label: 'Availability',
          hint: 'No Preference',
          value: _start == null ? null : _startLabel(_start!),
          onTap: _pickStart,
          onClear: () => setState(() => _start = null),
        ),
        if (_servingNotice)
          DateSelectField(
            fieldKey: const Key('prefs.lastDay'),
            label: 'Last Working Day',
            value: lastDay,
            // A day saved before today, or past the window, still opens the picker on it.
            first: lastDay != null && lastDay.isBefore(today) ? lastDay : today,
            last: lastDay != null && lastDay.isAfter(latest) ? lastDay : latest,
            helper: 'Your last day at your current employer. Recruiters see when you are free to join.',
            error: _tried ? problems.lastDay : null,
            onChanged: (d) => setState(() => _lastDay = d),
          ),
        AccountField(
          fieldKey: const Key('prefs.salary'),
          label: 'Expected Salary (Yearly ₹)',
          controller: _salary,
          keyboardType: TextInputType.number,
          error: problems.salary,
          onChanged: (_) => setState(() {}),
        ),
        SwitchListTile(
          key: const Key('prefs.showSalary'),
          value: _showSalary,
          onChanged: (v) => setState(() => _showSalary = v),
          title: Text(
            'Show My Expected Salary to Recruiters',
            style: AccountText.body.copyWith(color: AppColors.onSurface),
          ),
          subtitle: Text(
            _showSalary
                ? 'Recruiters see your expected salary on talent search. It also sharpens your “Recommended for You” '
                      'jobs.'
                : 'Only you see your expected salary. Recruiters can still find you by it, and it sharpens your '
                      '“Recommended for You” jobs.',
            style: AccountText.meta,
          ),
          contentPadding: EdgeInsets.zero,
          dense: true,
        ),
      ],
    );
  }
}
