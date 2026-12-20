import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/chips.dart';
import '../mentorship_models.dart';
import '../mentorship_styles.dart';

export '../mentorship_models.dart' show ActiveMentorFilter, MentorFilterKind, activeMentorFilters;

/// "Filtered By", under Find Mentors' filter row while anything narrows the list: one chip per filter in force (one per
/// company and per certification), each taken off by a tap on it or its circled ×, then "Clear All", which takes every
/// filter and the words off and keeps the sort. The row wraps onto a second line when it needs one. Draws nothing
/// while nothing filters. The first chip of a kind is keyed `filtered-by-<kind>`, a later one `filtered-by-<kind>-<i>`.
class FilteredByRow extends StatelessWidget {
  const FilteredByRow({super.key, required this.filters, required this.onRemove, required this.onClearAll});

  final MentorFilters filters;
  final ValueChanged<ActiveMentorFilter> onRemove;
  final VoidCallback onClearAll;

  @override
  Widget build(BuildContext context) {
    final active = activeMentorFilters(filters);
    if (active.isEmpty) return const SizedBox.shrink();
    final seen = <MentorFilterKind, int>{};
    String keyOf(ActiveMentorFilter f) {
      final i = seen[f.kind] = (seen[f.kind] ?? -1) + 1;
      return i == 0 ? 'filtered-by-${f.kind.name}' : 'filtered-by-${f.kind.name}-$i';
    }

    return Padding(
      key: const ValueKey('filtered-by'),
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 0),
      child: Wrap(
        spacing: 5.5,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Padding(
            padding: const EdgeInsets.only(right: 1),
            child: Text('Filtered By', style: MentorshipText.filterPrefix),
          ),
          for (final f in active)
            IcrChip(
              key: ValueKey(keyOf(f)),
              label: f.label,
              tone: ChipTone.tinted,
              fill: Colors.white,
              border: MentorshipColors.chipBorder,
              leading: f.kind == MentorFilterKind.words
                  ? const Icon(LucideIcons.search, size: 14, color: AppColors.onSurface)
                  : null,
              gap: 6,
              trailing: const Icon(LucideIcons.circleX, size: 14, color: AppColors.onSurface),
              trailingGap: 3.6,
              padding: EdgeInsets.only(left: f.kind == MentorFilterKind.words ? 10.9 : 13.5, right: 10.9),
              textStyle: MentorshipText.filterChip,
              onTap: () => onRemove(f),
            ),
          Semantics(
            button: true,
            child: InkWell(
              key: const ValueKey('filtered-by-clear'),
              onTap: onClearAll,
              borderRadius: BorderRadius.circular(6),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                child: Text('Clear All', style: MentorshipText.message),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
