import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../../core/theme/app_colors.dart';
import '../../account_labels.dart';
import '../../account_models.dart';
import '../../widgets/account_kit.dart';
import '../profile_fields.dart' show DateSelectField;
import '../profile_kit.dart';

/// The green of "Ready for my next role" (LinkedIn's #OpenToWork green, the website's `NextRoleRing`).
const nextRoleGreen = Color(0xFF57A64A);

/// The words on the green chip: the same green, darker, so they read on its tint.
const _chipInk = Color(0xFF166534);
const _chipTint = Color(0xFFDCFCE7);

/// "Job Preferences": whether they are ready for their next role, who sees it, and what they want next (the
/// website's `JobPreferencesSection`). The pencil shows once something is set; until then the card offers
/// "Get Started". [masters] names the industries and functions when Master Data has been read.
class JobPreferencesSection extends StatelessWidget {
  const JobPreferencesSection({super.key, required this.preferences, required this.onEdit, this.masters});

  final JobPreferences preferences;
  final VoidCallback onEdit;
  final PreferenceMasters? masters;

  @override
  Widget build(BuildContext context) {
    final p = preferences;
    return SectionCard(
      title: 'Job Preferences',
      onEdit: p.isEmpty ? null : onEdit,
      editLabel: 'Edit Job Preferences',
      editKey: const Key('profile.nextRole.edit'),
      child: p.isEmpty
          ? ProfileEmptyPrompt(
              text:
                  'Tell recruiters you are ready for your next role, and set the roles, cities and way of working '
                  'you want. They also shape your “Recommended for You” jobs.',
              action: 'Get Started',
              actionKey: const Key('profile.nextRole.start'),
              onAction: onEdit,
            )
          : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [_status(p), ..._facts(p)]),
    );
  }

  Widget _status(JobPreferences p) {
    if (!p.looking) {
      return Padding(
        key: const Key('profile.nextRole.private'),
        padding: const EdgeInsets.only(bottom: 4),
        child: Row(
          children: [
            const Icon(Symbols.visibility_off, size: 16, color: AppColors.slate500),
            const SizedBox(width: 6),
            Expanded(child: Text('Not looking right now. Only you see these preferences.', style: AccountText.meta)),
          ],
        ),
      );
    }
    final line = [
      nextRoleStatusLabels[p.status] ?? p.status!,
      nextRoleSeenBy[p.visibility] ?? nextRoleSeenBy['RECRUITERS']!,
      if (monthYear(p.since).isNotEmpty) 'Since ${monthYear(p.since)}',
    ].join(' · ');
    return Padding(
      key: const Key('profile.nextRole.status'),
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 1),
            child: Icon(Symbols.work, size: 20, color: nextRoleGreen),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Ready for My Next Role', style: AccountText.itemTitle),
                Text(line, style: AccountText.meta),
              ],
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _facts(JobPreferences p) {
    final industryList = masters?.industries ?? industries;
    final functionList = masters?.jobFunctions ?? jobFunctions;
    final lastDay = p.lastWorkingDay == null ? null : DateTime.tryParse(p.lastWorkingDay!);
    final start = lastDay != null
        ? 'Serving notice. Last day ${DateSelectField.format(lastDay)}.'
        : p.noticePeriodDays == null
        ? null
        : noticePeriodLabels[p.noticePeriodDays] ?? 'Within ${p.noticePeriodDays} Days';
    final places = [if (p.locations.isNotEmpty) p.locations.join(', '), if (p.relocate) 'Open to relocating'];
    return [
      if (p.roles.isNotEmpty) _Fact(label: 'Roles', child: ChipWrap(p.roles)),
      if (places.isNotEmpty) _Fact(label: 'Locations', text: places.join(' · ')),
      if (p.workModes.isNotEmpty)
        _Fact(label: 'Work Mode', text: [for (final m in p.workModes) workModeLabels[m] ?? m].join(', ')),
      if (p.employmentTypes.isNotEmpty)
        _Fact(label: 'Job Types', text: [for (final k in p.employmentTypes) employmentTypeLabel(k) ?? k].join(', ')),
      if (p.industries.isNotEmpty)
        _Fact(
          label: 'Industry',
          text: [for (final k in p.industries) PreferenceMasters.nameOf(industryList, k)].join(', '),
        ),
      if (p.functions.isNotEmpty)
        _Fact(
          label: 'Job Functions',
          text: [for (final k in p.functions) PreferenceMasters.nameOf(functionList, k)].join(', '),
        ),
      if (p.shift != null) _Fact(label: 'Shift Preference', text: shiftLabels[p.shift] ?? p.shift!),
      if (start != null) _Fact(label: 'Availability', text: start),
      if (p.expectedSalary != null)
        _Fact(
          label: p.showExpectedSalary ? 'Expected Salary (Visible to Recruiters)' : 'Expected Salary (Private to You)',
          text: '₹${rupees(p.expectedSalary!)} a Year',
        ),
    ];
  }
}

/// A small label over its value, a line of the card.
class _Fact extends StatelessWidget {
  const _Fact({required this.label, this.text, this.child});

  final String label;
  final String? text;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: AccountText.meta.copyWith(fontWeight: FontWeight.w600)),
          const SizedBox(height: 3),
          child ?? Text(text ?? '', style: AccountText.body),
        ],
      ),
    );
  }
}

/// "Open To", first under the header: the preferences sheet, as the website's contained "Open to" button.
Widget openToAction({required VoidCallback onPressed}) => PillAction(
  key: const Key('profile.openTo'),
  label: 'Open To',
  icon: Symbols.work,
  filled: true,
  onPressed: onPressed,
);

/// The green chip under the header while they are ready for their next role: the status, then the roles and the
/// places they want, as the website joins them ("Ready to start now · Facility Manager · Pune"), on one line. Null
/// while they are not looking.
Widget? nextRoleChip(JobPreferences p, {required VoidCallback onTap}) {
  if (!p.looking) return null;
  final label = [nextRoleStatusLabels[p.status] ?? p.status!, ...p.roles, ...p.locations].join(' · ');
  return NextRoleChip(label: label, onTap: onTap);
}

/// The green chip itself: a dot and one line of words. On the person's own page it opens their job preferences
/// ([onTap]); on another member's page it is only read ("Ready for My Next Role", the website's chip there).
class NextRoleChip extends StatelessWidget {
  const NextRoleChip({super.key, required this.label, this.onTap});

  final String label;

  /// Opens the job preferences; null where the chip is only read.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final open = onTap;
    final words = Padding(
      padding: const EdgeInsets.fromLTRB(10, 5, 12, 5),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: const BoxDecoration(color: nextRoleGreen, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AccountText.chip.copyWith(color: _chipInk, fontWeight: FontWeight.w600, fontSize: 13),
            ),
          ),
        ],
      ),
    );
    return Semantics(
      button: open != null,
      label: open == null ? label : 'Edit next role: $label',
      excludeSemantics: true,
      child: Material(
        key: const Key('profile.nextRoleChip'),
        color: _chipTint,
        shape: const StadiumBorder(),
        child: open == null ? words : InkWell(customBorder: const StadiumBorder(), onTap: open, child: words),
      ),
    );
  }
}
