import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/util/links.dart' show showMessage;
import '../hire_rules.dart';
import '../hire_words.dart';
import 'hire_kit.dart';

/// Asks for a pair of days, starting from [initial]; null when the person cancels.
typedef RangePicker = Future<DateTimeRange?> Function(BuildContext context, DateTimeRange initial, DateTime lastDay);

/// Flutter's own date range picker in the website's words ("Custom Period", "From", "To", "Apply", "Cancel").
Future<DateTimeRange?> pickCustomPeriod(BuildContext context, DateTimeRange initial, DateTime lastDay) =>
    showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: lastDay,
      initialDateRange: initial,
      helpText: customPeriod,
      saveText: periodApply,
      cancelText: periodCancel,
      fieldStartLabelText: periodFrom,
      fieldEndLabelText: periodTo,
    );

/// The dashboard's period (the website's `RangeSelector` as a phone draws it, a menu): the last 7, 30 or 90 days,
/// the last 12 months, or a custom pair of days, which may not run past today nor over three years.
class PeriodPicker extends StatelessWidget {
  const PeriodPicker({super.key, required this.value, required this.onChanged, required this.today, this.pickRange});

  final HirePeriod value;
  final ValueChanged<HirePeriod> onChanged;

  /// Today, on the dashboard's clock: the last day a custom period may end on.
  final DateTime today;

  /// Asks for a custom pair of days; Flutter's date range picker when null.
  final RangePicker? pickRange;

  Future<void> _custom(BuildContext context) async {
    final last = DateTime(today.year, today.month, today.day);
    final from = value.from;
    final to = value.to;
    final initial = value.range == HireRange.custom && from != null && to != null
        ? DateTimeRange(start: from, end: to)
        : DateTimeRange(start: last.subtract(const Duration(days: 29)), end: last);
    final picked = await (pickRange ?? pickCustomPeriod)(context, initial, last);
    if (picked == null || !context.mounted) return;
    final problem = customPeriodProblem(picked.start, picked.end);
    if (problem != null) {
      showMessage(context, problem);
      return;
    }
    onChanged(HirePeriod.custom(picked.start, picked.end));
  }

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<HireRange>(
      key: const ValueKey('period-picker'),
      tooltip: '',
      position: PopupMenuPosition.under,
      color: Colors.white,
      onSelected: (r) {
        if (r == HireRange.custom) {
          _custom(context);
        } else {
          onChanged(HirePeriod(r));
        }
      },
      itemBuilder: (_) => [
        for (final r in HireRange.values)
          PopupMenuItem<HireRange>(
            key: ValueKey('period-${r.name}'),
            value: r,
            child: Text(r.label, style: HireText.body.copyWith(color: AppColors.onSurface)),
          ),
      ],
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppColors.outlineVariant),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(LucideIcons.calendarRange, size: 15, color: AppColors.onSurfaceVariant),
            const SizedBox(width: 6),
            Flexible(
              child: Text(value.label, key: const ValueKey('period-label'), style: HireText.bodyStrong),
            ),
            const SizedBox(width: 4),
            const Icon(LucideIcons.chevronDown, size: 15, color: AppColors.onSurfaceVariant),
          ],
        ),
      ),
    );
  }
}
