import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../mentorship_my/widgets/kit.dart' show MentoringColors;
import 'become_mentor_models.dart';

/// The pieces of the become-a-mentor page as the website draws it since 7 Dec 2026: the standing as a plain word with
/// a dot (no chip, no banner), the two halves as white groups with a title and hairlines, and each section a row with a
/// smaller title whose "+ Add" sits on the title's own line while it is empty.

/// The words and type sizes of the page's groups and sections (the profile's own scale, so both halves read alike).
class MentorPageText {
  MentorPageText._();

  /// A group's title ("Profile Information"): the website's 20 px, weight 500.
  static final group = AppText.workSans(18, FontWeight.w600, AppColors.slate900, lineHeight: 24);

  /// A section's title inside a group ("Experience"): the website's 16 px, weight 600.
  static final section = AppText.workSans(15, FontWeight.w600, AppColors.slate900, lineHeight: 22);

  static final body = AppText.plexSans(13.5, FontWeight.w400, AppColors.slate700, lineHeight: 20);
  static final bodyStrong = AppText.plexSans(13.5, FontWeight.w600, AppColors.slate900, lineHeight: 20);
  static final meta = AppText.plexSans(12.5, FontWeight.w400, AppColors.slate500, lineHeight: 18);

  /// A list's small label over its chips ("Main Areas").
  static final listLabel = AppText.plexSans(12.5, FontWeight.w600, AppColors.slate600, lineHeight: 18);
  static final pill = AppText.workSans(13, FontWeight.w600, AppColors.slate700, lineHeight: 18);
  static final link = AppText.workSans(13.5, FontWeight.w600, AppColors.primary, lineHeight: 18);
}

/// The colour each standing is written in (the website's `STATUS_TEXT_COLOR`): Draft grey, Being Checked blue,
/// Listed green, Paused and Turned Down a dark amber.
Color mentorStatusColor(MentorStatus status) => switch (status) {
  MentorStatus.draft => AppColors.slate500,
  MentorStatus.pending => const Color(0xFF0277BD),
  MentorStatus.approved => MentoringColors.green,
  MentorStatus.paused || MentorStatus.rejected => AppColors.amber800,
};

/// What a standing means, said when the word is tapped (the website's `StatusBanner` sentences, on hover there). No
/// sentence promises a review: nobody at ICR reviews a profile since 30 Nov 2026, and one ICR is holding is never told
/// why.
String mentorStatusHelp(MentorStatus status) => switch (status) {
  MentorStatus.approved => 'Members can find you in the directory. Changes go live as soon as you save them.',
  MentorStatus.pending => 'Your profile is not in the directory yet. We will let you know as soon as it is.',
  MentorStatus.rejected => 'ICR turned this profile down and asked for changes.',
  MentorStatus.paused =>
    'Your profile is hidden from the directory and is not taking new requests. Your current mentorships carry on.',
  MentorStatus.draft =>
    'Complete each section, agree to the code of conduct and submit. Your profile goes into the directory straight '
        'away.',
};

/// Where a mentor profile stands: an 8 dp dot and the word, in the standing's colour (the website's
/// `MentorStatusText`). With [help], a tap shows the sentence that explains it for six seconds, as the website's
/// tooltip does on a touch screen.
class MentorStatusLine extends StatelessWidget {
  const MentorStatusLine({super.key, required this.status, required this.label, this.help});

  final MentorStatus status;
  final String label;
  final String? help;

  @override
  Widget build(BuildContext context) {
    final color = mentorStatusColor(status);
    final line = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(label, style: MentorPageText.bodyStrong.copyWith(color: color)),
      ],
    );
    final message = help;
    if (message == null) return line;
    return Tooltip(
      message: message,
      triggerMode: TooltipTriggerMode.tap,
      showDuration: const Duration(seconds: 6),
      child: Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: line),
    );
  }
}

/// One half of the page as one white block (the website's `SectionGroup`): its title as the heading with an optional
/// action on the same line, a hairline under it, then its sections as rows split by hairlines.
class MentorSectionGroup extends StatelessWidget {
  const MentorSectionGroup({super.key, required this.title, this.action, required this.children});

  final String title;
  final Widget? action;
  final List<Widget> children;

  static const _rule = Divider(height: 1, thickness: 1, color: AppColors.cardRule);

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 12, 12),
          child: Row(
            children: [
              Expanded(
                child: Semantics(header: true, child: Text(title, style: MentorPageText.group)),
              ),
              ?action,
            ],
          ),
        ),
        _rule,
        for (final (i, child) in children.indexed) ...[if (i > 0) _rule, child],
        _rule,
        const SizedBox(height: 12),
      ],
    );
  }
}

/// A small outlined pill: "+ Add", "Career Break", "Open My Profile". [semanticLabel] is what a screen reader says
/// ("Add Education").
class MentorPill extends StatelessWidget {
  const MentorPill({super.key, required this.label, required this.onPressed, this.icon, this.semanticLabel});

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    final ink = enabled ? AppColors.slate700 : AppColors.slate400;
    const shape = StadiumBorder(side: BorderSide(color: AppColors.slate400));
    final spoken = semanticLabel != null;
    return Semantics(
      // Its own node: beside a group's heading it would otherwise be read as part of the heading.
      container: true,
      button: true,
      enabled: enabled,
      label: semanticLabel,
      // A spoken name replaces the words drawn, which also drops the InkWell's own tap from what a screen reader can
      // press: the node carries the tap itself then (P01-R1).
      excludeSemantics: spoken,
      onTap: spoken ? onPressed : null,
      child: Material(
        color: Colors.white,
        shape: shape,
        child: InkWell(
          customBorder: shape,
          onTap: onPressed,
          child: Padding(
            padding: EdgeInsets.fromLTRB(icon == null ? 14 : 10, 6, 14, 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[Icon(icon, size: 18, color: ink), const SizedBox(width: 4)],
                Text(label, style: MentorPageText.pill.copyWith(color: ink)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A round grey icon button on a section's title line: the + and the pencil of a filled section.
class MentorIconButton extends StatelessWidget {
  const MentorIconButton({super.key, required this.icon, required this.tooltip, required this.onPressed});

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      visualDensity: VisualDensity.compact,
      icon: Icon(icon, size: 22, color: AppColors.slate600),
    );
  }
}

/// A second way in beside an empty section's "+ Add" (the Experience section's "Career Break").
class MentorSecondaryAdd {
  const MentorSecondaryAdd({required this.label, required this.semanticLabel, required this.onPressed, this.key});

  final String label;
  final String semanticLabel;
  final VoidCallback? onPressed;
  final Key? key;
}

/// One section inside a group (the website's grouped `ProfileSectionCard`): the title at 15/600 and, owner's rule of
/// 7 Dec 2026 ("one way to add at a time"), an empty section shows only its "+ Add" pill on the title's line and no
/// sentence; once it holds something, its content sits under the title, with the + for a list and the pencil for a
/// section edited whole.
///
/// Keys: the section carries [sectionKey] (`card-<id>`), the pill `add-<id>`, the + `plus-<id>` and the pencil
/// `edit-<id>`, where `<id>` is [id].
class MentorGroupedSection extends StatelessWidget {
  const MentorGroupedSection({
    super.key,
    required this.id,
    required this.title,
    this.empty = false,
    this.onAdd,
    this.addLabel,
    this.onEdit,
    this.editLabel,
    this.secondaryAdd,
    this.extraAction,
    this.trailing,
    this.child,
  });

  final String id;
  final String title;

  /// Nothing to show yet: the title line carries the "+ Add" pill and the section draws no body.
  final bool empty;
  final VoidCallback? onAdd;

  /// What a screen reader says for the + or the pill ("Add Education").
  final String? addLabel;
  final VoidCallback? onEdit;
  final String? editLabel;

  /// Another pill beside "+ Add" while empty.
  final MentorSecondaryAdd? secondaryAdd;

  /// Another icon beside the + once filled (Experience's career break).
  final Widget? extraAction;

  /// Something of the section's own at the end of its title line (Mentor Training's count).
  final Widget? trailing;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final second = secondaryAdd;
    return Padding(
      key: ValueKey('card-$id'),
      padding: const EdgeInsets.fromLTRB(16, 8, 8, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 40),
            child: Row(
              children: [
                Expanded(
                  child: Semantics(header: true, child: Text(title, style: MentorPageText.section)),
                ),
                if (empty) ...[
                  if (onAdd != null)
                    MentorPill(
                      key: ValueKey('add-$id'),
                      label: 'Add',
                      icon: Icons.add_rounded,
                      semanticLabel: addLabel,
                      onPressed: onAdd,
                    ),
                  if (second != null) ...[
                    const SizedBox(width: 6),
                    MentorPill(
                      key: second.key,
                      label: second.label,
                      semanticLabel: second.semanticLabel,
                      onPressed: second.onPressed,
                    ),
                  ],
                  const SizedBox(width: 8),
                ] else ...[
                  ?trailing,
                  ?extraAction,
                  // A list (Experience, Education) adds an item with the +; a section edited whole has only its pencil.
                  if (onAdd != null && onEdit == null)
                    MentorIconButton(
                      key: ValueKey('plus-$id'),
                      icon: Icons.add_rounded,
                      tooltip: addLabel ?? 'Add',
                      onPressed: onAdd,
                    ),
                  if (onEdit != null)
                    MentorIconButton(
                      key: ValueKey('edit-$id'),
                      icon: Symbols.edit,
                      tooltip: editLabel ?? 'Edit',
                      onPressed: onEdit,
                    ),
                ],
              ],
            ),
          ),
          if (!empty && child != null) Padding(padding: const EdgeInsets.only(top: 4, right: 8), child: child),
        ],
      ),
    );
  }
}

/// A small label over a list or a fact ("Main Areas", "Meeting Format") and what it holds.
class MentorFact extends StatelessWidget {
  const MentorFact({super.key, required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: MentorPageText.listLabel),
          const SizedBox(height: 4),
          child,
        ],
      ),
    );
  }
}

/// Outlined chips (areas of expertise, languages); [tone] tints them (a held certification green, a stale one amber).
class MentorChips extends StatelessWidget {
  const MentorChips(this.items, {super.key, this.toneOf});

  final List<String> items;

  /// The fill and ink of one chip, or null for the plain outline.
  final (Color, Color, IconData?)? Function(String item)? toneOf;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final s in items)
          Builder(
            builder: (context) {
              final tone = toneOf?.call(s);
              return Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: tone?.$1 ?? Colors.white,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: tone?.$2.withValues(alpha: 0.5) ?? AppColors.slate300),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (tone?.$3 != null) ...[Icon(tone!.$3, size: 14, color: tone.$2), const SizedBox(width: 4)],
                    Text(
                      s,
                      style: MentorPageText.meta.copyWith(
                        color: tone?.$2 ?? AppColors.slate700,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
      ],
    );
  }
}
