import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/section_heading.dart';
import '../mentor_profile_models.dart';
import '../mentor_profile_styles.dart';
import 'mentor_picture.dart';

/// The website's light blue behind "View" (`#EEF4FB`).
const _viewFill = Color(0xFFEEF4FB);

/// "Similar Mentors", as the website's side column lists them (`RailSimilarMentors`): at most four rows of a 40 dp
/// photo (the first initial without one), the name, the headline on one line and a "View" pill, with "Explore All" to
/// Find Mentors. Hairlines between the rows, no card. Nothing when there are none or the list could not be read.
class SimilarMentorsSection extends StatelessWidget {
  const SimilarMentorsSection({super.key, required this.mentors, required this.onView, required this.onExploreAll});

  final List<SimilarMentor> mentors;
  final void Function(SimilarMentor mentor) onView;
  final VoidCallback onExploreAll;

  @override
  Widget build(BuildContext context) {
    if (mentors.isEmpty) return const SizedBox.shrink();
    final shown = mentors.take(4).toList();
    return Padding(
      padding: const EdgeInsets.fromLTRB(10.2, 12.7, 10.2, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text('Similar Mentors', style: MentorText.sectionWide)),
              Semantics(
                button: true,
                child: InkWell(
                  onTap: onExploreAll,
                  borderRadius: BorderRadius.circular(6),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                    child: Text('Explore All', style: MentorText.viewAll.copyWith(color: AppColors.onSurface)),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          for (final (i, m) in shown.indexed) ...[
            if (i > 0) const Hairline(color: AppColors.cardRule, indent: 61.4),
            _SimilarRow(mentor: m, onView: () => onView(m)),
          ],
          const SizedBox(height: 6),
        ],
      ),
    );
  }
}

class _SimilarRow extends StatelessWidget {
  const _SimilarRow({required this.mentor, required this.onView});

  final SimilarMentor mentor;
  final VoidCallback onView;

  @override
  Widget build(BuildContext context) {
    final m = mentor;
    final first = m.name.trim().split(RegExp(r'\s+')).first;
    return Padding(
      padding: const EdgeInsets.fromLTRB(11.4, 10, 0, 10),
      child: Row(
        children: [
          ClipOval(
            child: SizedBox.square(
              dimension: 40,
              child: MentorPicture(
                picture: m.photo,
                fallback: InitialsTile(
                  name: first,
                  style: MentorText.reviewer.copyWith(color: AppColors.primary),
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(m.name, style: MentorText.reviewer, maxLines: 1, overflow: TextOverflow.ellipsis),
                if (m.headline != null) ...[
                  const SizedBox(height: 2),
                  Text(m.headline!, style: MentorText.body, maxLines: 1, overflow: TextOverflow.ellipsis),
                ],
              ],
            ),
          ),
          const SizedBox(width: 10),
          Semantics(
            button: true,
            label: 'View ${m.name}',
            excludeSemantics: true,
            child: Material(
              color: _viewFill,
              borderRadius: BorderRadius.circular(8),
              child: InkWell(
                onTap: onView,
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  child: Text('View', style: MentorText.pill),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// "Report a Problem with This Mentor": the website's `GetHelpButton` as a link, under Similar Mentors.
class ReportProblemLink extends StatelessWidget {
  const ReportProblemLink({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(17.6, 10, 10.2, 0),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Semantics(
          button: true,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(6),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Text('Report a Problem with This Mentor', style: MentorText.viewAll),
            ),
          ),
        ),
      ),
    );
  }
}
