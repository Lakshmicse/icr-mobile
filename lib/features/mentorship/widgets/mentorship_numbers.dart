import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/section_heading.dart';
import '../mentorship_format.dart';
import '../mentorship_models.dart';
import '../mentorship_styles.dart';

/// What screen readers call the numbers line (the website's "ICR mentorship in numbers", in Title Case).
const mentorshipNumbersLabel = 'ICR Mentorship in Numbers';

/// The landing's numbers line (the website's `StatTiles`, owner's Q1 of 11 Dec 2026): one row of up to four plain
/// figures, each a number over its words, between two hairlines and with no boxes. A zero is left out, and with
/// every figure zero (or no figures read) there is no row at all.
class MentorshipNumbersLine extends StatelessWidget {
  const MentorshipNumbersLine({super.key, required this.numbers});

  final MentorshipNumbers? numbers;

  @override
  Widget build(BuildContext context) {
    final shown = numbers?.shown ?? const [];
    if (shown.isEmpty) return const SizedBox.shrink();
    return Semantics(
      key: const ValueKey('mentorship-numbers'),
      container: true,
      explicitChildNodes: true,
      label: mentorshipNumbersLabel,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Hairline(color: AppColors.blockRule),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final (value, words) in shown)
                  Expanded(
                    child: Column(
                      children: [
                        Text(groupDigits(value), style: MentorshipText.figure, maxLines: 1),
                        const SizedBox(height: 2),
                        Text(
                          words,
                          style: MentorshipText.figureWords,
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const Hairline(color: AppColors.blockRule),
        ],
      ),
    );
  }
}
