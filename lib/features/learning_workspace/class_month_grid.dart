import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import 'workspace_format.dart';
import 'workspace_kit.dart';
import 'workspace_rules.dart';

/// Six Monday-started weeks (`MonthGrid.tsx` on a phone): each day a 24 dp number (today filled, the picked day
/// tinted with a ring, days of the months either side grey) with one dot per class, up to four. Tapping a day of
/// another month moves to it.
class ClassMonthGrid extends StatelessWidget {
  const ClassMonthGrid({
    super.key,
    required this.month,
    required this.today,
    required this.selected,
    required this.classesOn,
    required this.onSelect,
  });

  /// The first day of the month on screen.
  final DateTime month;
  final DateTime today;
  final DateTime selected;

  /// How many classes a day holds (under the tab on screen).
  final int Function(DateTime day) classesOn;
  final ValueChanged<DateTime> onSelect;

  @override
  Widget build(BuildContext context) {
    final days = monthGridDays(month.year, month.month);
    return Semantics(
      label: monthYear(month),
      container: true,
      child: Column(
        children: [
          Row(
            children: [
              for (final d in const ['M', 'T', 'W', 'T', 'F', 'S', 'S'])
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Text(d, textAlign: TextAlign.center, style: WorkspaceText.small),
                  ),
                ),
            ],
          ),
          const WorkspaceHairline(),
          for (var week = 0; week < 6; week++) ...[
            Row(children: [for (var col = 0; col < 7; col++) Expanded(child: _cell(days[week * 7 + col]))]),
            const WorkspaceHairline(),
          ],
        ],
      ),
    );
  }

  Widget _cell(DateTime d) {
    final inMonth = d.month == month.month && d.year == month.year;
    final isToday = sameDay(d, today);
    final isSelected = sameDay(d, selected);
    final count = classesOn(d);
    final ink = isToday ? Colors.white : (inMonth ? AppColors.onSurface : AppColors.outline.withValues(alpha: 0.7));
    return Semantics(
      button: true,
      selected: isSelected,
      label: '${longDay(d)}${count == 0 ? '' : ', ${classCount(count)}'}',
      child: InkWell(
        key: ValueKey('day-${d.year}-${d.month}-${d.day}'),
        onTap: () => onSelect(d),
        child: Container(
          height: 44,
          decoration: BoxDecoration(
            color: isSelected ? AppColors.primary.withValues(alpha: 0.08) : null,
            border: isSelected ? Border.all(color: AppColors.primary, width: 2) : null,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 24,
                height: 24,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: isToday ? AppColors.primary : null, shape: BoxShape.circle),
                child: Text(
                  '${d.day}',
                  style: AppText.plexSans(12.5, isToday || isSelected ? FontWeight.w800 : FontWeight.w600, ink),
                ),
              ),
              const SizedBox(height: 3),
              SizedBox(
                height: 6,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (var i = 0; i < count.clamp(0, 4); i++)
                      Container(
                        key: ValueKey('dot-${d.month}-${d.day}-$i'),
                        width: 6,
                        height: 6,
                        margin: const EdgeInsets.symmetric(horizontal: 1),
                        decoration: const BoxDecoration(color: AppColors.primary, shape: BoxShape.circle),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
