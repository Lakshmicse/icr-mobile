import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/theme/app_colors.dart';
import '../../become_mentor/become_mentor_models.dart' show MentorReadiness;
import '../widgets/kit.dart';
import 'settings_models.dart';

// The parts of My Mentoring's Settings tab that only show what is so (the website's `JourneyStrip` and
// `SettingsSidebar.tsx`): the journey strip, My Listing, Profile Strength, Listing and Conduct and How Mentees Find
// You, with the frame every section of the tab is drawn in. The tab reads; these draw and call back.

/// A section of the tab: a glyph and a title, a grey line under it, its rows, then a hairline (the owner's rule: rows
/// and hairlines, never an outlined box).
class SettingsSection extends StatelessWidget {
  const SettingsSection({super.key, required this.icon, required this.title, required this.children, this.subtitle});

  final IconData icon;
  final String title;
  final String? subtitle;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 18, bottom: 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(icon, size: 16, color: AppColors.primary),
                  const SizedBox(width: 8),
                  Expanded(child: Text(title, style: MentoringText.section)),
                ],
              ),
              if (subtitle != null) ...[const SizedBox(height: 3), Text(subtitle!, style: MentoringText.meta)],
              const SizedBox(height: 12),
              ...children,
            ],
          ),
        ),
        const Divider(height: 1, thickness: 1, color: AppColors.cardRule),
      ],
    );
  }
}

/// A label over a part of a section, with a grey line under it (the website's bold caption and its caption).
class SettingsLabel extends StatelessWidget {
  const SettingsLabel({super.key, required this.text, this.note});

  final String text;
  final String? note;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(text, style: MentoringText.bodyStrong),
          if (note != null) Text(note!, style: MentoringText.meta),
        ],
      ),
    );
  }
}

// --- the journey strip -------------------------------------------------------------------------------------------

/// Profile › Listed › Requests › Sessions: where the mentor is. A line of words and chevrons, not a stepper (the
/// website's reading: orientation, nothing here gates the next step). The current beat is a filled pill, the ones
/// behind it ticked, the rest grey; no outlines, so it never reads as a row of tabs.
class JourneyStrip extends StatelessWidget {
  const JourneyStrip({super.key, required this.current, required this.done});

  final JourneyStage current;
  final List<JourneyStage> done;

  @override
  Widget build(BuildContext context) {
    final stages = JourneyStage.values;
    return Semantics(
      container: true,
      label: 'Mentoring journey',
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 2,
        runSpacing: 6,
        children: [
          for (final (i, s) in stages.indexed) ...[
            JourneyStep(key: ValueKey('journey-${s.name}'), stage: s, current: s == current, done: done.contains(s)),
            if (i < stages.length - 1) const Icon(LucideIcons.chevronRight, size: 15, color: AppColors.slate400),
          ],
        ],
      ),
    );
  }
}

/// One beat of [JourneyStrip].
class JourneyStep extends StatelessWidget {
  const JourneyStep({super.key, required this.stage, required this.current, required this.done});

  final JourneyStage stage;
  final bool current;
  final bool done;

  @override
  Widget build(BuildContext context) {
    final ink = current
        ? Colors.white
        : done
        ? AppColors.onSurface
        : AppColors.slate400;
    return Semantics(
      selected: current,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: current ? AppColors.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (done && !current) ...[
              const Icon(LucideIcons.check, size: 13, color: MentoringColors.green),
              const SizedBox(width: 4),
            ],
            Text(
              stage.label,
              style: MentoringText.pill.copyWith(
                fontSize: 11,
                height: 15 / 11,
                color: ink,
                fontWeight: current ? FontWeight.w700 : FontWeight.w600,
                letterSpacing: 0,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// --- the cards beside the form ------------------------------------------------------------------------------------

/// A card of the side column: its title (with something at the right), its rows, then a hairline unless [rule] is
/// off.
class _SideCard extends StatelessWidget {
  const _SideCard({required this.title, required this.children, this.trailing, this.rule = true});

  final String title;
  final Widget? trailing;
  final List<Widget> children;
  final bool rule;

  @override
  Widget build(BuildContext context) {
    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: Text(title, style: MentoringText.cardTitle)),
            ?trailing,
          ],
        ),
        ...children,
      ],
    );
    if (!rule) {
      return ColoredBox(
        color: Colors.white,
        child: Padding(padding: const EdgeInsets.symmetric(vertical: 16), child: body),
      );
    }
    return MentoringCard(padding: const EdgeInsets.symmetric(vertical: 16), child: body);
  }
}

/// "My Listing · Live": whether the directory lists the mentor, and how many mentees they have, which opens them. It
/// only reports: the switch that changes it is How You Mentor's.
class SettingsListingCard extends StatelessWidget {
  const SettingsListingCard({
    super.key,
    required this.isListed,
    required this.discoverable,
    this.activeMentees,
    this.onOpenMentees,
  });

  final bool isListed;
  final bool discoverable;

  /// Null until the dashboard is read.
  final int? activeMentees;
  final VoidCallback? onOpenMentees;

  @override
  Widget build(BuildContext context) {
    final state = listingStateOf(isListed: isListed, discoverable: discoverable);
    return _SideCard(
      title: 'My Listing',
      trailing: StatusPill(state.label, tone: state == ListingState.live ? PillTone.mint : PillTone.grey),
      children: [
        if (activeMentees != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: InkWell(
              key: const ValueKey('active-mentees'),
              onTap: onOpenMentees,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    Expanded(child: Text('Active Mentees', style: MentoringText.body)),
                    Text('$activeMentees', style: MentoringText.bodyStrong),
                    if (onOpenMentees != null) ...[
                      const SizedBox(width: 4),
                      const Icon(LucideIcons.chevronRight, size: 15, color: AppColors.outline),
                    ],
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// How complete the public profile is, and up to four of the things still missing; each opens the form that adds
/// it (the Mentor Dashboard's lines did the same), and Edit Public Profile opens My Mentor Profile. Drawn only while
/// something is missing: a card with nothing left to do goes (owner, 14 Nov 2026), and comes back when an item does.
class SettingsStrengthCard extends StatelessWidget {
  const SettingsStrengthCard({
    super.key,
    required this.score,
    required this.missing,
    required this.onFix,
    required this.onEdit,
  });

  final int score;
  final List<String> missing;
  final ValueChanged<String> onFix;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    if (missing.isEmpty) return const SizedBox.shrink();
    return _SideCard(
      title: 'Profile Strength',
      children: [
        const SizedBox(height: 10),
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text('$score%', style: MentoringText.statValue),
            const SizedBox(width: 6),
            Text('complete', style: MentoringText.body),
          ],
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: (score / 100).clamp(0, 1).toDouble(),
            minHeight: 6,
            semanticsLabel: 'Profile $score% complete',
            backgroundColor: AppColors.surfaceContainer,
            color: score >= 80 ? MentoringColors.green : AppColors.primary,
          ),
        ),
        const SizedBox(height: 10),
        Text('A fuller profile ranks higher and gets more requests.', style: MentoringText.meta),
        const SizedBox(height: 4),
        for (final m in missing.take(4))
          InkWell(
            key: ValueKey('missing-$m'),
            onTap: () => onFix(m),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(
                children: [
                  const Icon(LucideIcons.circle, size: 13, color: AppColors.outline),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(m, style: MentoringText.body.copyWith(color: AppColors.onSurface)),
                  ),
                  const Icon(LucideIcons.chevronRight, size: 15, color: AppColors.outline),
                ],
              ),
            ),
          ),
        ActionWrap(
          top: 8,
          children: [QuietButton(label: 'Edit Public Profile', icon: LucideIcons.pencil, onPressed: onEdit)],
        ),
      ],
    );
  }
}

const _shortMonths = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

/// "12 Mar 2028": the website's `day: 2-digit, month: short, year: numeric`, always with the year.
String listedUntilLabel(DateTime at) {
  final d = at.toLocal();
  return '${d.day} ${_shortMonths[d.month - 1]} ${d.year}';
}

/// Listing and Conduct: how long the listing runs, and the code of conduct. When the code changed, or the listing is
/// due for renewal, it says so and offers Re-Accept.
class SettingsConductCard extends StatelessWidget {
  const SettingsConductCard({
    super.key,
    required this.readiness,
    required this.currentVersion,
    required this.onReaccept,
    required this.onOpenProfile,
  });

  /// Null until it is read.
  final MentorReadiness? readiness;

  /// The code of conduct now in force; null until it is read.
  final String? currentVersion;
  final VoidCallback? onReaccept;
  final VoidCallback onOpenProfile;

  @override
  Widget build(BuildContext context) {
    final r = readiness;
    final due = conductDueOf(r, currentVersion);
    final until = r?.approvalExpiresAt;
    return _SideCard(
      title: 'Listing and Conduct',
      children: [
        if (until != null && due == null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text.rich(
              key: const ValueKey('listed-until'),
              TextSpan(
                children: [
                  const TextSpan(text: 'Listed until '),
                  TextSpan(
                    text: listedUntilLabel(until),
                    style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.onSurface),
                  ),
                  const TextSpan(text: '. Renewed by re-accepting the code of conduct.'),
                ],
              ),
              style: MentoringText.body,
            ),
          ),
        if (due != null)
          Callout(
            key: const ValueKey('conduct-due'),
            tone: PillTone.amber,
            text: due == ConductDue.stale
                ? 'The code of conduct has changed. Please read and re-accept it to stay listed.'
                : 'Your renewal is due. Please re-accept the code of conduct to stay listed.',
            actions: [QuietButton(label: 'Re-Accept', icon: LucideIcons.fileCheck, onPressed: onReaccept)],
          )
        else if (r?.conductVersion != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Row(
              children: [
                const Icon(LucideIcons.circleCheck, size: 15, color: MentoringColors.green),
                const SizedBox(width: 6),
                Expanded(child: Text('Code of conduct v${r!.conductVersion} accepted.', style: MentoringText.meta)),
              ],
            ),
          ),
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Text('Supporting documents are kept in My Mentor Profile.', style: MentoringText.meta),
        ),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: InkWell(
            key: const ValueKey('open-mentor-profile'),
            onTap: onOpenProfile,
            borderRadius: BorderRadius.circular(6),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Text('Open My Mentor Profile', style: MentoringText.buttonQuiet),
            ),
          ),
        ),
      ],
    );
  }
}

/// What the directory matches on, in order (`HowMenteesFindYouCard`'s `MATCH_FACTORS`).
const matchFactors = [
  ('Expertise', 'Matched against what a mentee says they need help with.'),
  ('Cadence and Modes', 'Keeps you out of searches you cannot commit to.'),
  ('Weekly Hours', 'Mentees book from these. Leave them empty and any time can be requested.'),
];

/// How Mentees Find You: why the settings above matter, and the directory itself.
class SettingsFindCard extends StatelessWidget {
  const SettingsFindCard({super.key, required this.onSeeDirectory, this.rule = true});

  final VoidCallback onSeeDirectory;

  /// Whether a hairline closes the card. The tab draws it last and leaves it off: the pinned Save Settings bar right
  /// under it draws its own, and the two read as a double line (the recheck of 10 Dec 2026).
  final bool rule;

  @override
  Widget build(BuildContext context) {
    return _SideCard(
      title: 'How Mentees Find You',
      rule: rule,
      children: [
        const SizedBox(height: 3),
        Text('The directory filters on the settings above.', style: MentoringText.meta),
        const SizedBox(height: 6),
        for (final (title, detail) in matchFactors)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: MentoringText.bodyStrong),
                Text(detail, style: MentoringText.meta),
              ],
            ),
          ),
        ActionWrap(
          top: 10,
          children: [QuietButton(label: 'See How You Appear', icon: LucideIcons.search, onPressed: onSeeDirectory)],
        ),
      ],
    );
  }
}
