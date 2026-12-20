import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text.dart';

/// The lesson player's look: LinkedIn-like, all white, dark and light grey text, hairlines between full-width
/// blocks rather than boxes (owner).
abstract final class LessonStyle {
  static const hairline = AppColors.cardRule;
  static const success = Color(0xFF2E7D32);
  static const successTint = Color(0x142E7D32);
  static const warning = Color(0xFFB45309);
  static const warningTint = Color(0x14B45309);
  static const errorTint = Color(0x0FBA1A1A);
  static const currentTint = Color(0x141D63A3);
  static const skeleton = Color(0xFFEDEFF2);

  static final heading = AppText.workSans(22, FontWeight.w700, AppColors.onSurface, lineHeight: 28);
  static final sectionHeading = AppText.workSans(16, FontWeight.w700, AppColors.onSurface, lineHeight: 22);
  static final where = AppText.plexSans(13, FontWeight.w600, AppColors.inkMuted, lineHeight: 18);
  static final body = AppText.plexSans(14, FontWeight.w400, AppColors.onSurface, lineHeight: 21);
  static final muted = AppText.plexSans(14, FontWeight.w400, AppColors.inkSoft, lineHeight: 20);
  static final small = AppText.plexSans(12, FontWeight.w400, AppColors.inkSoft, lineHeight: 16);
  static final rowTitle = AppText.plexSans(14, FontWeight.w600, AppColors.onSurface, lineHeight: 20);
  static final chip = AppText.plexSans(12, FontWeight.w600, AppColors.onSurfaceVariant, lineHeight: 16);
  static final button = AppText.plexSans(14, FontWeight.w600, Colors.white, lineHeight: 18);
  static final clock = AppText.plexSans(13, FontWeight.w700, AppColors.onSurface, lineHeight: 18);

  /// A full-width line between two blocks.
  static const rule = Divider(height: 1, thickness: 1, color: hairline);
}

/// The player's buttons: filled (the one thing to do), outlined, or text, in the app's blue unless told.
class LessonButton extends StatelessWidget {
  const LessonButton.filled({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.trailingIcon,
    this.color = AppColors.primary,
    this.expand = false,
  }) : _kind = _Kind.filled;

  const LessonButton.outlined({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.trailingIcon,
    this.color = AppColors.primary,
    this.expand = false,
  }) : _kind = _Kind.outlined;

  const LessonButton.text({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.trailingIcon,
    this.color = AppColors.primary,
    this.expand = false,
  }) : _kind = _Kind.text;

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final IconData? trailingIcon;
  final Color color;

  /// As wide as it is given.
  final bool expand;
  final _Kind _kind;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    final ink = switch (_kind) {
      _Kind.filled => Colors.white,
      _ => enabled ? color : AppColors.outline,
    };
    final text = Text(
      label,
      style: LessonStyle.button.copyWith(color: ink),
      textAlign: TextAlign.center,
      overflow: TextOverflow.ellipsis,
      maxLines: 2,
    );
    final child = Row(
      mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (icon != null) ...[Icon(icon, size: 18, color: ink), const SizedBox(width: 6)],
        Flexible(child: text),
        if (trailingIcon != null) ...[const SizedBox(width: 6), Icon(trailingIcon, size: 18, color: ink)],
      ],
    );
    final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(10));
    const padding = EdgeInsets.symmetric(horizontal: 14, vertical: 10);
    final size = Size(expand ? double.infinity : 0, 40);
    return switch (_kind) {
      _Kind.filled => FilledButton(
        onPressed: onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: color,
          disabledBackgroundColor: color.withValues(alpha: 0.45),
          shape: shape,
          padding: padding,
          minimumSize: size,
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
        child: child,
      ),
      _Kind.outlined => OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          foregroundColor: color,
          side: BorderSide(color: enabled ? color.withValues(alpha: 0.6) : AppColors.outlineVariant),
          shape: shape,
          padding: padding,
          minimumSize: size,
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
        child: child,
      ),
      _Kind.text => TextButton(
        onPressed: onPressed,
        style: TextButton.styleFrom(
          foregroundColor: color,
          shape: shape,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          minimumSize: Size(expand ? double.infinity : 0, 40),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
        child: child,
      ),
    };
  }
}

enum _Kind { filled, outlined, text }

/// A small outlined chip with an icon (the lesson's kind, its length, Free Preview, Completed).
class LessonChip extends StatelessWidget {
  const LessonChip({super.key, required this.label, this.icon, this.color});

  final String label;
  final IconData? icon;

  /// A filled chip in this colour (Completed); else outlined in grey.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final filled = color != null;
    final ink = filled ? Colors.white : AppColors.onSurfaceVariant;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(16),
        border: filled ? null : Border.all(color: AppColors.outlineVariant),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[Icon(icon, size: 15, color: ink), const SizedBox(width: 5)],
          Flexible(
            child: Text(label, style: LessonStyle.chip.copyWith(color: ink)),
          ),
        ],
      ),
    );
  }
}

/// A grey block where something is still loading.
class SkeletonBlock extends StatelessWidget {
  const SkeletonBlock({super.key, this.height = 16, this.width, this.radius = 6});

  final double height;
  final double? width;
  final double radius;

  @override
  Widget build(BuildContext context) => Container(
    height: height,
    width: width,
    decoration: BoxDecoration(color: LessonStyle.skeleton, borderRadius: BorderRadius.circular(radius)),
  );
}

/// A full-width line of a message with its one button under it, between hairlines (a course or lesson that
/// would not open).
class LessonMessage extends StatelessWidget {
  const LessonMessage({super.key, required this.text, this.action, this.onAction});

  final String text;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(text, style: LessonStyle.body),
          if (action != null) ...[
            const SizedBox(height: 12),
            LessonButton.outlined(label: action!, onPressed: onAction),
          ],
        ],
      ),
    );
  }
}
