import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/theme/app_colors.dart';
import 'page_parts.dart';

/// The link at the foot of every tab (`GetHelpButton`): "Report a Problem with This Supplier" on a seller's page,
/// "…This Company" on any other.
class ReportProblemLink extends StatelessWidget {
  const ReportProblemLink({super.key, required this.sells, required this.onTap});

  final bool sells;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.centerRight,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
      child: TextButton.icon(
        key: const ValueKey('report-company'),
        onPressed: onTap,
        icon: const Icon(LucideIcons.flag, size: 14, color: AppColors.onSurfaceVariant),
        label: Text(
          sells ? 'Report a Problem with This Supplier' : 'Report a Problem with This Company',
          style: PageText.meta.copyWith(color: AppColors.onSurfaceVariant, fontWeight: FontWeight.w600),
        ),
      ),
    ),
  );
}
