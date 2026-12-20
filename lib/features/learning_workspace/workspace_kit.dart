import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';

/// Type for the learner's course page and class calendar, on the app's scale (`AppText.sp` snaps each size).
class WorkspaceText {
  WorkspaceText._();

  static final pageTitle = AppText.workSans(20, FontWeight.w700, AppColors.onSurface, lineHeight: 26);
  static final heading = AppText.workSans(16, FontWeight.w800, AppColors.onSurface, lineHeight: 21);
  static final rowTitle = AppText.workSans(15, FontWeight.w600, AppColors.onSurface, lineHeight: 20);
  static final classTitle = AppText.workSans(15, FontWeight.w700, AppColors.onSurface, lineHeight: 20);
  static final body = AppText.plexSans(13.5, FontWeight.w400, AppColors.onSurfaceVariant, lineHeight: 19);
  static final bodyInk = AppText.plexSans(13.5, FontWeight.w400, AppColors.onSurface, lineHeight: 19);
  static final meta = AppText.plexSans(12.5, FontWeight.w400, AppColors.onSurfaceVariant, lineHeight: 17);
  static final small = AppText.plexSans(12, FontWeight.w400, AppColors.onSurfaceVariant, lineHeight: 16);
  static final link = AppText.plexSans(14, FontWeight.w600, AppColors.primary, lineHeight: 19);
  static final chip = AppText.plexSans(12, FontWeight.w600, AppColors.onSurfaceVariant, lineHeight: 16);
  static final tab = AppText.plexSans(14, FontWeight.w600, AppColors.onSurfaceVariant, lineHeight: 18);
  static final tabOn = AppText.plexSans(14, FontWeight.w700, AppColors.primary, lineHeight: 18);
  static final button = AppText.plexSans(14, FontWeight.w600, Colors.white, lineHeight: 18);
  static final buttonQuiet = AppText.plexSans(14, FontWeight.w600, AppColors.primary, lineHeight: 18);
  static final stat = AppText.workSans(28, FontWeight.w800, AppColors.onSurface, lineHeight: 32);
  static final statLabel = AppText.plexSans(14, FontWeight.w600, AppColors.onSurface, lineHeight: 18);
  static final stateTitle = AppText.workSans(16, FontWeight.w700, AppColors.onSurface, lineHeight: 21);
  static final error = AppText.plexSans(13, FontWeight.w500, AppColors.error, lineHeight: 18);
}

/// The page's side margin.
const workspaceGutter = 16.0;

/// The grey of a 1 dp rule between rows.
const workspaceRule = AppColors.outlineVariant;

/// A 1 dp rule across the page.
class WorkspaceHairline extends StatelessWidget {
  const WorkspaceHairline({super.key, this.indent = 0});

  final double indent;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(left: indent),
    child: const SizedBox(
      height: 1,
      width: double.infinity,
      child: ColoredBox(color: workspaceRule),
    ),
  );
}

/// Equal tabs of words, a 2 dp primary rule under the open one and a hairline under the row.
class WorkspaceTabs<T> extends StatelessWidget {
  const WorkspaceTabs({super.key, required this.tabs, required this.selected, required this.onSelect});

  /// Each tab's value and words.
  final List<(T, String)> tabs;
  final T selected;
  final ValueChanged<T> onSelect;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: workspaceRule)),
      ),
      child: Row(
        children: [
          for (final (value, label) in tabs)
            Expanded(
              child: Semantics(
                button: true,
                selected: value == selected,
                child: InkWell(
                  key: ValueKey('tab-$label'),
                  onTap: () => onSelect(value),
                  child: Container(
                    height: 46,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      border: Border(
                        bottom: BorderSide(color: value == selected ? AppColors.primary : Colors.transparent, width: 2),
                      ),
                    ),
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: value == selected ? WorkspaceText.tabOn : WorkspaceText.tab,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// The tint of a callout: no edge, a soft fill and its own ink.
enum CalloutTone { success, info, warning }

/// A tinted block with no edge: the finished line, feedback, a work sent back.
class WorkspaceCallout extends StatelessWidget {
  const WorkspaceCallout({super.key, required this.tone, this.icon, this.title, required this.text, this.action});

  final CalloutTone tone;
  final IconData? icon;
  final String? title;
  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final (fill, ink) = switch (tone) {
      CalloutTone.success => (AppColors.emerald50, AppColors.emerald700),
      CalloutTone.info => (const Color(0xFFEFF5FC), AppColors.primary),
      CalloutTone.warning => (AppColors.amber50, AppColors.amber800),
    };
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(color: fill, borderRadius: BorderRadius.circular(8)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (icon != null) ...[
            Padding(
              padding: const EdgeInsets.only(top: 1),
              child: Icon(icon, size: 18, color: ink),
            ),
            const SizedBox(width: 10),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (title != null) ...[
                  Text(
                    title!,
                    style: WorkspaceText.bodyInk.copyWith(color: ink, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 2),
                ],
                Text(text, style: WorkspaceText.bodyInk.copyWith(color: ink)),
                if (action != null) ...[const SizedBox(height: 4), action!],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A centred heading, a sentence under it and buttons: an empty list, a refusal or a failure.
class WorkspaceState extends StatelessWidget {
  const WorkspaceState({
    super.key,
    required this.icon,
    required this.title,
    required this.body,
    this.actions = const [],
  });

  final IconData icon;
  final String title;
  final String body;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(28, 40, 28, 40),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 32, color: AppColors.outline),
          const SizedBox(height: 10),
          Text(title, textAlign: TextAlign.center, style: WorkspaceText.stateTitle),
          const SizedBox(height: 6),
          Text(body, textAlign: TextAlign.center, style: WorkspaceText.body),
          if (actions.isNotEmpty) ...[
            const SizedBox(height: 16),
            Wrap(alignment: WrapAlignment.center, spacing: 8, runSpacing: 8, children: actions),
          ],
        ],
      ),
    );
  }
}

/// The colours a small chip comes in.
enum PillTone { grey, primary, primarySolid, success, warning, error }

/// A small pill: "90 min", "Done", "8/10", "Day 3", "Present". Words wider than the line are cut short with "…",
/// as the website's chip does (a module's topic can run to a whole sentence).
class WorkspacePill extends StatelessWidget {
  const WorkspacePill({super.key, required this.label, this.tone = PillTone.grey, this.icon});

  final String label;
  final PillTone tone;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final (fill, edge, ink) = switch (tone) {
      PillTone.grey => (Colors.white, AppColors.outlineVariant, AppColors.onSurfaceVariant),
      PillTone.primary => (const Color(0xFFEFF5FC), const Color(0xFFCFE0F2), AppColors.primary),
      PillTone.primarySolid => (AppColors.primary, AppColors.primary, Colors.white),
      PillTone.success => (AppColors.emerald50, AppColors.emerald200, AppColors.emerald700),
      PillTone.warning => (AppColors.amber50, const Color(0xFFFCD9A0), AppColors.amber800),
      PillTone.error => (Colors.white, const Color(0xFFF5B5B0), AppColors.error),
    };
    return Container(
      height: 24,
      padding: const EdgeInsets.symmetric(horizontal: 9),
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: edge),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[Icon(icon, size: 13, color: ink), const SizedBox(width: 4)],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: WorkspaceText.chip.copyWith(color: ink),
            ),
          ),
        ],
      ),
    );
  }
}

/// The page's solid button (Hand In, Join Class).
class WorkspaceButton extends StatelessWidget {
  const WorkspaceButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.outline = false,
    this.busy = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;

  /// White with a grey edge and blue words (Change My Answer, an early Join).
  final bool outline;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !busy;
    final ink = outline ? (enabled ? AppColors.primary : AppColors.outline) : Colors.white;
    final fill = outline ? Colors.white : (enabled ? AppColors.primary : AppColors.primary.withValues(alpha: 0.45));
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(18),
      side: outline ? const BorderSide(color: AppColors.outlineVariant) : BorderSide.none,
    );
    return Semantics(
      button: true,
      enabled: enabled,
      child: Material(
        color: fill,
        shape: shape,
        child: InkWell(
          customBorder: shape,
          onTap: enabled ? onPressed : null,
          child: SizedBox(
            height: 36,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (busy)
                    SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: ink))
                  else if (icon != null)
                    Icon(icon, size: 16, color: ink),
                  if (busy || icon != null) const SizedBox(width: 7),
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: (outline ? WorkspaceText.buttonQuiet : WorkspaceText.button).copyWith(color: ink),
                    ),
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

/// The centred 24 dp spinner a page or tab shows while it reads.
class WorkspaceSpinner extends StatelessWidget {
  const WorkspaceSpinner({super.key, this.top = 0});

  final double top;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(top: top),
    child: const Center(
      child: SizedBox(
        width: 24,
        height: 24,
        child: CircularProgressIndicator(strokeWidth: 2.4, color: AppColors.primary),
      ),
    ),
  );
}

/// A line with a small grey glyph in front: the time, the venue, "On ICR Meet".
class IconLine extends StatelessWidget {
  const IconLine({super.key, required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Padding(
        padding: const EdgeInsets.only(top: 1.5),
        child: Icon(icon, size: 14, color: AppColors.outline),
      ),
      const SizedBox(width: 6),
      Expanded(child: Text(text, style: WorkspaceText.meta)),
    ],
  );
}
