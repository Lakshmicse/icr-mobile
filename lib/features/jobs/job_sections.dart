/// The job page's sections below the description, as the website's `JobDetailPane` lays them out: Skills,
/// Qualifications & Experience, Diversity & Inclusion and Perks & Benefits, then Similar Jobs at the foot
/// (`app/jobs/[id]/page.tsx`).
library;

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/widgets/chips.dart';
import '../../core/widgets/section_heading.dart';
import 'apply_rules.dart';
import 'job_format.dart';
import 'job_models.dart';
import 'job_requirements.dart';
import 'jobs_styles.dart';
import 'widgets/job_row.dart';

/// "Required", "Nice to Have": the small grey line over a list inside a section.
final _caption = AppText.plexSans(9.5, FontWeight.w600, AppColors.onSurfaceVariant, lineHeight: 13);

/// The muted words of a preferred qualification.
final _mutedBullet = JobsText.bullet.copyWith(color: AppColors.inkSoft);

/// A section's top: a hairline, then its title.
class JobSectionFrame extends StatelessWidget {
  const JobSectionFrame({super.key, required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 6.5),
        const Hairline(color: AppColors.cardRule),
        const SizedBox(height: 15),
        Text(title, style: JobsText.section),
        const SizedBox(height: 9),
        ...children,
        const SizedBox(height: 4),
      ],
    );
  }
}

/// One chip of the job page: grey by default, white with a hairline for what is only preferred, blue for "Only for".
class JobFactChip extends StatelessWidget {
  const JobFactChip({super.key, required this.label, this.tone = ChipTone.filled, this.icon});

  final String label;
  final ChipTone tone;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return IcrChip(
      label: label,
      tone: tone,
      height: 24,
      icon: icon,
      iconSize: 12,
      iconColor: AppColors.onSurfaceVariant,
      gap: 5,
      padding: EdgeInsets.only(left: icon == null ? 11 : 9, right: 11),
      textStyle: JobsText.skill,
    );
  }
}

/// A row of chips that wraps.
class JobChipWrap extends StatelessWidget {
  const JobChipWrap({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Wrap(spacing: 8, runSpacing: 6, children: children);
}

Widget _captioned(String caption, Widget child, {Key? key}) => Column(
  key: key,
  crossAxisAlignment: CrossAxisAlignment.start,
  children: [
    const SizedBox(height: 10),
    Text(caption, style: _caption),
    const SizedBox(height: 6),
    child,
  ],
);

/// One line with the tick the description's lists use; [muted] for what is only preferred.
class JobTickLine extends StatelessWidget {
  const JobTickLine({super.key, required this.text, this.muted = false});

  final String text;
  final bool muted;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 1.5),
          child: SizedBox(
            width: 15,
            height: 16,
            child: OverflowBox(
              maxWidth: 18,
              maxHeight: 18,
              child: Icon(
                Symbols.task_alt,
                size: 18,
                weight: 500,
                color: muted ? AppColors.outline : AppColors.primary,
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(right: 23),
            child: Text(text, style: muted ? _mutedBullet : JobsText.bullet),
          ),
        ),
      ],
    );
  }
}

/// "Skills": the skills the job needs, then "Nice to Have" and the ones it would like.
class JobSkillsSection extends StatelessWidget {
  const JobSkillsSection({super.key, required this.job});

  final Job job;

  static bool shows(Job job) => job.skills.isNotEmpty || job.preferredSkills.isNotEmpty;

  @override
  Widget build(BuildContext context) {
    final preferred = job.preferredSkills.where((s) => !job.skills.contains(s)).toList();
    return JobSectionFrame(
      key: const ValueKey('skills-section'),
      title: 'Skills',
      children: [
        if (job.skills.isNotEmpty) JobChipWrap(children: [for (final s in job.skills) JobFactChip(label: s)]),
        if (preferred.isNotEmpty)
          _captioned(
            'Nice to Have',
            JobChipWrap(
              children: [for (final s in preferred) JobFactChip(label: s, tone: ChipTone.outlined)],
            ),
          ),
      ],
    );
  }
}

/// "Qualifications & Experience": who the job is for in chips (a diversity group, the years, the degrees, a gender,
/// relocation), then the qualifications required and preferred, and the industries the employer would like.
class JobQualificationsSection extends StatelessWidget {
  const JobQualificationsSection({super.key, required this.job});

  final Job job;

  static bool _diversityOnly(Job job) => job.diversityOnly && job.diversityCategories.isNotEmpty;

  /// The chips at the top, as the website's `eligibility` list.
  static List<String> eligibility(Job job) => [
    ?experienceChip(job),
    ...jobEducationChips(job),
    ?jobGenderOnlyChip(job.genderPreference),
    if (job.relocationRequired) 'Must Be Willing to Relocate',
  ];

  static List<String> _industries(Job job) => [for (final k in job.preferredIndustries) companyIndustryLabel(k) ?? k];

  static bool shows(Job job) =>
      job.qualifications.isNotEmpty ||
      job.preferredQualifications.isNotEmpty ||
      job.preferredIndustries.isNotEmpty ||
      eligibility(job).isNotEmpty ||
      _diversityOnly(job);

  @override
  Widget build(BuildContext context) {
    final chips = eligibility(job);
    final diversityOnly = _diversityOnly(job);
    return JobSectionFrame(
      key: const ValueKey('qualifications-section'),
      title: 'Qualifications & Experience',
      children: [
        if (chips.isNotEmpty || diversityOnly)
          JobChipWrap(
            children: [
              if (diversityOnly)
                JobFactChip(
                  label: 'Only for ${diversityAudienceSentence(job.diversityCategories)}',
                  tone: ChipTone.primary,
                ),
              for (final c in chips) JobFactChip(label: c, tone: ChipTone.outlined),
            ],
          ),
        if (job.qualifications.isNotEmpty)
          _captioned(
            'Required',
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final (i, q) in job.qualifications.indexed) ...[
                  if (i > 0) const SizedBox(height: 8),
                  JobTickLine(text: q),
                ],
              ],
            ),
          ),
        if (job.preferredQualifications.isNotEmpty)
          _captioned(
            'Preferred',
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final (i, q) in job.preferredQualifications.indexed) ...[
                  if (i > 0) const SizedBox(height: 8),
                  JobTickLine(text: q, muted: true),
                ],
              ],
            ),
          ),
        if (job.preferredIndustries.isNotEmpty)
          _captioned(
            'Preferred Industry',
            JobChipWrap(
              children: [for (final i in _industries(job)) JobFactChip(label: i, tone: ChipTone.outlined)],
            ),
          ),
      ],
    );
  }
}

/// "Diversity & Inclusion": the groups the job is opened to, the disability types (only for a job opened to persons
/// with disabilities alone) and the perks for each group.
class JobDiversitySection extends StatelessWidget {
  const JobDiversitySection({super.key, required this.job});

  final Job job;

  static bool shows(Job job) => job.diversityCategories.isNotEmpty;

  @override
  Widget build(BuildContext context) {
    final groups = job.diversityCategories;
    return JobSectionFrame(
      key: const ValueKey('diversity-section'),
      title: 'Diversity & Inclusion',
      children: [
        JobChipWrap(
          children: [for (final c in groups) JobFactChip(label: diversityLabels[c] ?? c, tone: ChipTone.outlined)],
        ),
        if (showsDisabilityTypes(groups)) ...[
          const SizedBox(height: 8),
          Text(
            job.disabilityTypes.isEmpty ? 'Any disability type' : 'Disability types: ${job.disabilityTypes.join(', ')}',
            key: const ValueKey('disability-types'),
            style: JobsText.body.copyWith(color: AppColors.onSurfaceVariant),
          ),
        ],
        for (final g in groupDiversityPerks(job.diversityPerks, groups))
          _captioned(
            g.category == null
                ? 'Perks for These Candidates'
                : 'Perks for ${diversityLabels[g.category] ?? g.category}',
            JobChipWrap(
              children: [for (final p in g.perks) JobFactChip(label: p, tone: ChipTone.outlined)],
            ),
          ),
      ],
    );
  }
}

/// "Perks & Benefits": the employer's perks, and relocation assistance, each a line with a green tick, hairlines
/// between.
class JobBenefitsSection extends StatelessWidget {
  const JobBenefitsSection({super.key, required this.job});

  final Job job;

  static List<String> benefitsOf(Job job) => [...job.benefits, if (job.relocationAssistance) 'Relocation assistance'];

  static bool shows(Job job) => benefitsOf(job).isNotEmpty;

  @override
  Widget build(BuildContext context) {
    final benefits = benefitsOf(job);
    return JobSectionFrame(
      key: const ValueKey('benefits-section'),
      title: 'Perks & Benefits',
      children: [
        for (final (i, b) in benefits.indexed) ...[
          if (i > 0) const Hairline(color: AppColors.cardRule),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 9),
            child: Row(
              children: [
                const Icon(LucideIcons.circleCheck, size: 16, color: AppColors.success),
                const SizedBox(width: 10),
                Expanded(child: Text(b, style: JobsText.body)),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

/// "Similar Jobs": up to four open jobs like this one, as the board's rows, hairlines between.
class SimilarJobsSection extends StatelessWidget {
  const SimilarJobsSection({super.key, required this.jobs, required this.onOpen, required this.onSave});

  final List<Job> jobs;
  final ValueChanged<Job> onOpen;
  final ValueChanged<Job> onSave;

  @override
  Widget build(BuildContext context) {
    return Column(
      key: const ValueKey('similar-jobs'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Hairline(color: AppColors.blockRule),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 15, 16, 8),
          child: Text('Similar Jobs', style: JobsText.section),
        ),
        for (final (i, job) in jobs.take(4).indexed) ...[
          if (i > 0) const Hairline(color: AppColors.cardRule, indent: 16, endIndent: 16),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: JobRow(job: job, onTap: () => onOpen(job), onSave: () => onSave(job)),
          ),
        ],
        const SizedBox(height: 16),
      ],
    );
  }
}
