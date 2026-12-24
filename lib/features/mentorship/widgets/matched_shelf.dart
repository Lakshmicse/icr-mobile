import 'package:flutter/material.dart';

import '../../../core/store_rules.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/section_heading.dart';
import '../mentorship_models.dart';
import '../mentorship_styles.dart';
import 'mentor_card.dart';

/// What the locked block says, in the website's words (`MentorDiscovery.tsx`, "Career Pro ranks the whole directory
/// against your goals. See plans").
const matchedLockedLine = 'Career Pro ranks the whole directory against your goals.';

/// Where See Plans goes: the Career Pro plans, a page the app already opens.
const matchedPlansPath = '/career/plans';

/// Find Mentors' "Matched to My Goals" (the website's "Matched to your goals"), over the list while nothing narrows
/// it: up to four mentors `GET /mentorship/mentors/recommended` ranks against the member's goals, in rows of two with
/// their standing lines and hearts. On a plan without the smart match, the website's line and See Plans alone, with no
/// heading (the website heads only the matched cards). Nothing at all when there is neither (a failed read, no goals,
/// no match). It ends with a hairline.
class MatchedShelf extends StatelessWidget {
  const MatchedShelf({
    super.key,
    required this.mentors,
    required this.locked,
    required this.onOpen,
    required this.onSeePlans,
    this.onMessage,
    this.onSave,
    this.viewerId,
  });

  final List<Mentor> mentors;
  final bool locked;
  final void Function(Mentor) onOpen;
  final VoidCallback onSeePlans;
  final void Function(Mentor)? onMessage;
  final void Function(Mentor)? onSave;
  final String? viewerId;

  /// Whether the block has anything to draw. The locked line is a plan upsell, which the App Store build leaves out
  /// (see [StoreRules.offersPlans]).
  static bool shows({required List<Mentor> mentors, required bool locked}) =>
      locked ? StoreRules.offersPlans : mentors.isNotEmpty;

  @override
  Widget build(BuildContext context) {
    if (!shows(mentors: mentors, locked: locked)) return const SizedBox.shrink();
    final shown = mentors.take(4).toList();
    return Column(
      key: const ValueKey('matched-shelf'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!locked)
          Padding(
            padding: const EdgeInsets.fromLTRB(17, 12, 17, 8),
            child: Text('Matched to My Goals', style: MentorshipText.heading),
          ),
        if (locked)
          Padding(
            key: const ValueKey('matched-locked'),
            padding: const EdgeInsets.fromLTRB(17, 6, 9, 0),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(child: Text(matchedLockedLine, style: MentorshipText.lead)),
                TextButton(
                  key: const ValueKey('matched-see-plans'),
                  onPressed: onSeePlans,
                  child: const Text('See Plans'),
                ),
              ],
            ),
          )
        else
          for (var i = 0; i < shown.length; i += 2)
            Padding(
              padding: const EdgeInsets.fromLTRB(17, 0, 17, 5),
              child: MentorRow(
                left: shown[i],
                right: i + 1 < shown.length ? shown[i + 1] : null,
                onOpen: onOpen,
                onMessage: onMessage,
                viewerId: viewerId,
                showStanding: true,
                onSave: onSave,
              ),
            ),
        const SizedBox(height: 7),
        const Hairline(color: AppColors.blockRule),
      ],
    );
  }
}
