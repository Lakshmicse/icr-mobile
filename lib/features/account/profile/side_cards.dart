import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text.dart';
import '../account_labels.dart';
import '../account_models.dart';
import '../widgets/account_kit.dart';
import 'profile_controller.dart';
import 'profile_kit.dart';

/// The cards the website's profile sets beside its sections (`ProfileExtraCards`, `ResumeInsightsCard`), stacked
/// into the page on a phone as the website stacks them: Analytics, Recommended Mentors and AI Résumé Insights. Each
/// reads on its own; one that cannot be read leaves the page rather than showing an error.

/// "Analytics and Performance": profile views and search appearances in the last 30 days, private to the person.
/// "–" while they are read; nothing at all when they cannot be.
class AnalyticsCard extends StatelessWidget {
  const AnalyticsCard({super.key, required this.stats});

  final Section<ProfileStats> stats;

  @override
  Widget build(BuildContext context) {
    if (stats.error != null && !stats.ready) return const SizedBox.shrink();
    final s = stats.value;
    return SectionCard(
      key: const Key('profile.analytics'),
      title: 'Analytics and Performance',
      note: 'Private to You',
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: _Tile(
                key: const Key('profile.analytics.views'),
                icon: Symbols.visibility,
                value: s?.profileViews30d,
                label: 'Profile views in 30 days',
              ),
            ),
            const VerticalDivider(width: 17, thickness: 1, color: AppColors.slate100),
            Expanded(
              child: _Tile(
                key: const Key('profile.analytics.search'),
                icon: Symbols.manage_search,
                value: s?.searchAppearances30d,
                label: 'Search appearances in 30 days',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({super.key, required this.icon, required this.value, required this.label});

  final IconData icon;
  final int? value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 3),
          child: Icon(icon, size: 22, color: AppColors.primary),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                value == null ? '–' : groupedNumber(value!),
                style: AppText.workSans(20, FontWeight.w700, AppColors.slate900, lineHeight: 26),
              ),
              Text(label, style: AccountText.meta),
            ],
          ),
        ),
      ],
    );
  }
}

/// "Recommended Mentors": up to three mentors (matched to the person when their plan includes it, else the
/// directory's best), each with "View Profile", and "Explore All Mentors" at the foot. Hidden while it is read, when
/// it cannot be, and when there is nobody to show. [onOpen] opens a page of the website by its path (the app's own
/// screen for it).
class RecommendedMentorsCard extends StatelessWidget {
  const RecommendedMentorsCard({super.key, required this.mentors, required this.onOpen});

  final Section<List<ProfileMentor>> mentors;
  final void Function(String path) onOpen;

  @override
  Widget build(BuildContext context) {
    final rows = mentors.value ?? const <ProfileMentor>[];
    if (rows.isEmpty) return const SizedBox.shrink();
    return SectionCard(
      key: const Key('profile.mentors'),
      title: 'Recommended Mentors',
      note: 'Industry Experts',
      noteIcon: null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, m) in rows.take(3).indexed) ...[
            if (i > 0) const Divider(height: 1, thickness: 1, color: AppColors.slate100),
            _MentorRow(mentor: m, onView: () => onOpen('/mentorship/mentors/${m.id}')),
          ],
          const Divider(height: 1, thickness: 1, color: AppColors.slate100),
          TextButton(
            key: const Key('profile.mentors.all'),
            onPressed: () => onOpen('/mentorship/mentors'),
            style: TextButton.styleFrom(minimumSize: const Size(0, 44)),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text('Explore All Mentors', style: AccountText.link),
                const SizedBox(width: 4),
                const Icon(Icons.arrow_forward_rounded, size: 18, color: AppColors.primary),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MentorRow extends StatelessWidget {
  const _MentorRow({required this.mentor, required this.onView});

  final ProfileMentor mentor;
  final VoidCallback onView;

  @override
  Widget build(BuildContext context) {
    final m = mentor;
    final years = m.yearsExperience ?? 0;
    final sessions = m.sessionsCompleted;
    final facts = [
      if (years > 0) '$years ${years == 1 ? 'yr' : 'yrs'} experience',
      if (m.city != null) m.city!,
      if (sessions > 0) '$sessions ${sessions == 1 ? 'session' : 'sessions'}',
    ];
    return Padding(
      key: Key('profile.mentors.row.${m.id}'),
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AccountAvatar(url: m.avatarUrl, initials: m.initials, size: 48),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        m.fullName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AccountText.itemTitle,
                      ),
                    ),
                    if (m.rating > 0) ...[
                      const Icon(Icons.star_rounded, size: 16, color: Color(0xFFF5A623)),
                      const SizedBox(width: 2),
                      Text(
                        m.rating.toStringAsFixed(1),
                        style: AccountText.meta.copyWith(fontWeight: FontWeight.w600, color: AppColors.slate700),
                      ),
                    ],
                  ],
                ),
                if (m.headline != null)
                  Text(m.headline!, maxLines: 2, overflow: TextOverflow.ellipsis, style: AccountText.meta),
                if (facts.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      facts.join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AccountText.meta.copyWith(color: AppColors.slate600),
                    ),
                  ),
                if (m.competencies.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [for (final c in m.competencies.take(2)) _CompetencyChip(label: c)],
                  ),
                ],
                const SizedBox(height: 8),
                PillAction(key: Key('profile.mentors.view.${m.id}'), label: 'View Profile', onPressed: onView),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A competency under a mentor, drawn as `AccountChip` is but never wider than the row: a long one ("Communication &
/// Stakeholder Management") ends in an ellipsis, as the website's chip does with `maxWidth: '100%'`. A `Wrap` hands
/// each child the row's width as its limit, so a flexible label inside is enough.
class _CompetencyChip extends StatelessWidget {
  const _CompetencyChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: AppColors.slate100, borderRadius: BorderRadius.circular(999)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              style: AccountText.chip.copyWith(color: AppColors.slate700, fontWeight: FontWeight.w600, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }
}

/// "AI Résumé Insights" (Career Pro): the AI completeness score and the tips. Hidden until the plan is read. Without
/// the plan it names Career Pro, except where the app may not sell it (the iOS App Store build), where it is hidden.
/// A failed read hides it.
class ResumeInsightsCard extends StatelessWidget {
  const ResumeInsightsCard({
    super.key,
    required this.allowed,
    required this.insights,
    required this.sellsDigitalGoods,
    required this.onOpenPlans,
  });

  final Section<bool> allowed;
  final Section<ResumeTips> insights;
  final bool sellsDigitalGoods;
  final VoidCallback onOpenPlans;

  @override
  Widget build(BuildContext context) {
    if (!allowed.ready) return const SizedBox.shrink();
    final Widget body;
    if (allowed.value != true) {
      if (!sellsDigitalGoods) return const SizedBox.shrink();
      body = Text.rich(
        key: const Key('profile.insights.upsell'),
        TextSpan(
          style: AccountText.body,
          children: [
            const TextSpan(text: 'Get an AI completeness score and personalised improvement tips with '),
            WidgetSpan(
              alignment: PlaceholderAlignment.baseline,
              baseline: TextBaseline.alphabetic,
              child: InkWell(
                key: const Key('profile.insights.careerPro'),
                onTap: onOpenPlans,
                child: Text('Career Pro', style: AccountText.link),
              ),
            ),
            const TextSpan(text: '.'),
          ],
        ),
      );
    } else if (insights.error != null && !insights.ready) {
      return const SizedBox.shrink();
    } else if (insights.loading && !insights.ready) {
      body = Text('Analysing your résumé…', style: AccountText.meta);
    } else {
      final r = insights.value!;
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AccountChip(
            key: const Key('profile.insights.score'),
            label: '${r.score}% Complete',
            color: AccountChip.blue.$1,
            ink: AccountChip.blue.$2,
          ),
          const SizedBox(height: 8),
          if (r.tips.isEmpty)
            Text('Your résumé looks complete. Nice work.', style: AccountText.body)
          else
            for (final tip in r.tips)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('•  ', style: AccountText.body),
                    Expanded(child: Text(tip, style: AccountText.body)),
                  ],
                ),
              ),
        ],
      );
    }
    return AccountCard(
      key: const Key('profile.insights'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Symbols.auto_awesome, size: 20, color: AppColors.primary),
              const SizedBox(width: 8),
              Expanded(child: Text('AI Résumé Insights', style: AccountText.cardTitle)),
            ],
          ),
          const SizedBox(height: 8),
          body,
        ],
      ),
    );
  }
}
