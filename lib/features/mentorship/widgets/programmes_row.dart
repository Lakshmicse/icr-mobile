import 'package:flutter/material.dart';

import '../mentorship_models.dart';
import '../mentorship_styles.dart';
import 'landing_blocks.dart';

/// Where Cohort Programmes' View More goes: every programme (a page the app opens).
const programmesPath = '/mentorship/programmes';

/// The website's lead line under "Cohort programmes" (`ProgrammesRail.tsx`).
const programmesLead =
    "A cohort has a fixed start and end date. ICR pairs the whole group, so you don't have to find a mentor yourself.";

/// How much narrower than the screen a card of the swipe row is, so the next card peeks in at the right and the row
/// reads as one that swipes.
const programmesPeek = 48.0;

/// The landing's "Cohort Programmes" (the website's `ProgrammesRail`, owner's Q3 of 11 Dec 2026): the heading with
/// View More, the website's lead line, then up to six open programmes on the app's "UPCOMING COHORT" card. One
/// programme stands full width; several swipe sideways, each card the screen's width less [programmesPeek]. Each card
/// opens its programme's page. With none there is no section.
class ProgrammesRow extends StatelessWidget {
  const ProgrammesRow({super.key, required this.cohorts, required this.onOpen, required this.onViewMore});

  final List<MentorCohort> cohorts;
  final void Function(MentorCohort) onOpen;
  final VoidCallback onViewMore;

  @override
  Widget build(BuildContext context) {
    if (cohorts.isEmpty) return const SizedBox.shrink();
    return Column(
      key: const ValueKey('cohort-programmes'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 16),
        LandingHeading(
          title: 'Cohort Programmes',
          left: 15.2,
          right: 27,
          trailing: ViewMore(key: const ValueKey('cohort-programmes-more'), onTap: onViewMore),
        ),
        const SizedBox(height: 6),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Text(programmesLead, style: MentorshipText.cohortMeta),
        ),
        const SizedBox(height: 12),
        if (cohorts.length == 1)
          CohortCard(
            key: ValueKey('cohort-${cohorts.first.id}'),
            cohort: cohorts.first,
            onOpen: () => onOpen(cohorts.first),
          )
        else
          LayoutBuilder(
            builder: (context, box) {
              final width = box.maxWidth - programmesPeek;
              return SingleChildScrollView(
                key: const ValueKey('cohort-programmes-row'),
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final (i, c) in cohorts.indexed) ...[
                      if (i > 0) const SizedBox(width: 8),
                      CohortCard(key: ValueKey('cohort-${c.id}'), cohort: c, width: width, onOpen: () => onOpen(c)),
                    ],
                  ],
                ),
              );
            },
          ),
        const SizedBox(height: 24),
      ],
    );
  }
}
