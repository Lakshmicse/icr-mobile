import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../account_labels.dart';
import '../account_rules.dart' show CareerGap;
import '../widgets/account_kit.dart';
import 'profile_kit.dart' show PillAction;

/// A stretch no role or break covers, in its place on the career timeline, with a way to account for it (the website's
/// `CareerGapRow`). Only the person sees it. My Profile and the become-a-mentor page draw this one row, as the website's
/// two pages share one Experience section: "A gap of 1 yr 6 mos · Jul 2025 — Present", "Only you see this.", then Add a
/// Career Break, Add a Role and, for a gap running up to today, Ready for My Next Role ([onNextRole], the job
/// preferences sheet; null leaves it out, as for someone acting for a company).
///
/// Keys: `career.gap`, `gap.addBreak`, `gap.addRole`, `gap.nextRole`.
class CareerGapRow extends StatelessWidget {
  const CareerGapRow({super.key, required this.gap, required this.onBreak, required this.onRole, this.onNextRole});

  final CareerGap gap;
  final VoidCallback onBreak;
  final VoidCallback onRole;
  final VoidCallback? onNextRole;

  @override
  Widget build(BuildContext context) {
    // The website's `formatRange`: an em dash between the two ends.
    final range = gap.ongoing
        ? '${careerDate(gap.fromYear, gap.fromMonth)} — Present'
        : '${careerDate(gap.fromYear, gap.fromMonth)} — ${careerDate(gap.toYear, gap.toMonth)}';
    return Container(
      key: const Key('career.gap'),
      margin: const EdgeInsets.symmetric(vertical: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: AppColors.slate50, borderRadius: BorderRadius.circular(10)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text.rich(
            TextSpan(
              style: AccountText.body.copyWith(fontWeight: FontWeight.w700, color: AppColors.slate900),
              children: [
                TextSpan(text: 'A gap of ${careerDuration(gap.months)}'),
                TextSpan(
                  text: ' · $range',
                  style: AccountText.body.copyWith(fontWeight: FontWeight.w400),
                ),
              ],
            ),
          ),
          const SizedBox(height: 2),
          Text('Only you see this.', style: AccountText.meta.copyWith(fontSize: 13)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              PillAction(key: const Key('gap.addBreak'), label: 'Add a Career Break', onPressed: onBreak),
              PillAction(key: const Key('gap.addRole'), label: 'Add a Role', onPressed: onRole),
              if (gap.ongoing && onNextRole != null)
                PillAction(key: const Key('gap.nextRole'), label: 'Ready for My Next Role', onPressed: onNextRole),
            ],
          ),
        ],
      ),
    );
  }
}
