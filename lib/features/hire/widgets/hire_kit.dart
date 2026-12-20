import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text.dart';
import '../../career/career_styles.dart';

/// Type for the Hire screens: the Jobs area's faces ([CareerText]) with a section heading and a figure.
class HireText {
  HireText._();

  static final section = AppText.workSans(13, FontWeight.w700, AppColors.onSurface, lineHeight: 18);
  static final heading = AppText.workSans(15, FontWeight.w700, AppColors.slate900, lineHeight: 20);
  static final body = CareerText.body;
  static final bodyStrong = CareerText.bodyStrong;
  static final meta = AppText.plexSans(10.5, FontWeight.w500, AppColors.outline, lineHeight: 15);
  static final figure = AppText.workSans(20, FontWeight.w700, AppColors.primary, lineHeight: 26);
  static final button = AppText.plexSans(11.5, FontWeight.w600, AppColors.primary, lineHeight: 16);
  static final link = AppText.plexSans(11.5, FontWeight.w600, AppColors.primary, lineHeight: 16);
}

/// The side margin of every Hire page.
const hirePagePadding = EdgeInsets.symmetric(horizontal: 16);

/// A hairline across the page, between rows and sections.
class HireRule extends StatelessWidget {
  const HireRule({super.key});

  @override
  Widget build(BuildContext context) => const Divider(height: 1, thickness: 1, color: AppColors.cardRule);
}

/// A button of the Hire screens: filled blue (the one thing to do) or white with a grey outline; it grows with the
/// text rather than clipping it.
class HireButton extends StatelessWidget {
  const HireButton({super.key, required this.label, required this.onPressed, this.filled = false, this.icon});

  final String label;
  final VoidCallback? onPressed;
  final bool filled;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final ink = filled ? Colors.white : AppColors.primary;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(8),
      side: BorderSide(color: filled ? AppColors.primary : AppColors.outlineVariant),
    );
    return Semantics(
      button: true,
      enabled: onPressed != null,
      child: Material(
        color: filled ? AppColors.primary : Colors.white,
        shape: shape,
        child: InkWell(
          customBorder: shape,
          onTap: onPressed,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 34),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icon != null) ...[Icon(icon, size: 15, color: ink), const SizedBox(width: 6)],
                  Flexible(
                    child: Text(label, style: HireText.button.copyWith(color: ink)),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A small chip with a grey outline and no fill: a state, not a button ("Scorecard Opens After the Interview").
class OutlinedPill extends StatelessWidget {
  const OutlinedPill(this.label, {super.key});

  final String label;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(10),
      border: Border.all(color: AppColors.outlineVariant),
    ),
    child: Text(label, style: CareerText.pill.copyWith(color: AppColors.onSurfaceVariant, fontSize: 12)),
  );
}

/// A tinted square with a glyph: a row's kind at a glance.
class IconTile extends StatelessWidget {
  const IconTile({super.key, required this.icon, this.fill = AppColors.chipEmphasis, this.ink = AppColors.primary});

  final IconData icon;
  final Color fill;
  final Color ink;

  @override
  Widget build(BuildContext context) => Container(
    width: 34,
    height: 34,
    decoration: BoxDecoration(color: fill, borderRadius: BorderRadius.circular(8)),
    child: Icon(icon, size: 17, color: ink),
  );
}
