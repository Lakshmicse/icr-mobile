import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/theme/app_colors.dart';
import '../profile/profile_kit.dart' show PillAction;
import '../widgets/account_kit.dart';
import 'member_extras_repository.dart';

/// "₹1,500", "₹1,25,000": a price in rupees with India's grouping, paise only when there are any (the website's
/// `inr`).
String offeringPrice(int paisa) {
  final rupees = paisa ~/ 100;
  final paise = paisa % 100;
  final digits = rupees.toString();
  final grouped = digits.length <= 3
      ? digits
      : '${digits.substring(0, digits.length - 3).replaceAllMapped(RegExp(r'(\d)(?=(\d{2})+$)'), (m) => '${m[1]},')},'
            '${digits.substring(digits.length - 3)}';
  return paise == 0 ? '₹$grouped' : '₹$grouped.${paise.toString().padLeft(2, '0')}';
}

/// A mentor's offerings on their member page (the website's `MentorOfferings` rail, kept compact; owner's choice
/// Q2): "Mentor Offerings" with how many are available, the first three (the kind, the title, the price or Free),
/// and Mentor Profile. Every row and the button open the mentor's page, where booking and paying already live.
///
/// Keys: `member.offerings`, `member.offerings.count`, `member.offering.<i>`, `member.offerings.open`.
class MemberOfferingsCard extends StatelessWidget {
  const MemberOfferingsCard({super.key, required this.offerings, required this.onOpenMentor});

  final MemberOfferings offerings;
  final VoidCallback onOpenMentor;

  /// How many rows the card shows.
  static const shown = 3;

  @override
  Widget build(BuildContext context) {
    final rows = offerings.rows.take(shown).toList();
    return KeyedSubtree(
      key: const Key('member.offerings'),
      child: AccountCard(
        title: 'Mentor Offerings',
        trailing: AccountChip(
          key: const Key('member.offerings.count'),
          label: '${offerings.count} Available',
          color: const Color(0xFFDCFCE7),
          ink: const Color(0xFF166534),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < rows.length; i++) ...[
              if (i > 0) const Divider(height: 1, thickness: 1, color: AppColors.slate100),
              _row(rows[i], i),
            ],
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerLeft,
              child: PillAction(
                key: const Key('member.offerings.open'),
                label: 'Mentor Profile',
                icon: Symbols.school,
                onPressed: onOpenMentor,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _row(MemberOffering o, int i) {
    final free = o.pricePaisa == 0;
    return InkWell(
      key: Key('member.offering.$i'),
      onTap: onOpenMentor,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AccountChip(label: o.kind.label, color: const Color(0xFFE8F1F8), ink: AppColors.primary),
                  const SizedBox(height: 6),
                  Text(o.title, style: AccountText.itemTitle, maxLines: 2, overflow: TextOverflow.ellipsis),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Text(
              free ? 'Free' : offeringPrice(o.pricePaisa),
              style: AccountText.itemTitle.copyWith(color: free ? const Color(0xFF15803D) : AppColors.slate900),
            ),
          ],
        ),
      ),
    );
  }
}
