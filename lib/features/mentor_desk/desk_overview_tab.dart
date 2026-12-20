import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/theme/app_colors.dart';
import '../../core/util/links.dart';
import '../mentorship_my/mentoring_links.dart';
import '../mentorship_my/widgets/kit.dart';
import 'mentor_desk_controller.dart';
import 'mentor_desk_models.dart';

// What is left of the Mentor Dashboard's Overview tab, which My Mentoring's Overview replaced on 10 Dec 2026 (its
// Directory Listing and Reputation cards and the Settings tab use these): the directory switch, the profile editor's
// address, where each missing item is fixed, and how complete the profile is.

/// Lists or hides the profile in the directory and says how it went: My Mentoring's Overview "Open to New Mentees".
Future<void> toggleListing(BuildContext context, MentorDeskController controller, bool discoverable) async {
  final refusal = await controller.setVisibility(discoverable);
  if (context.mounted) {
    showMessage(context, refusal ?? (discoverable ? 'You are listed again.' : 'Hidden from the directory.'));
  }
}

/// The mentor's profile editor: the website's `/mentorship/become-a-mentor`, which the app opens natively. Every
/// item the completeness score counts is set there, except education, which is the person's own profile's.
const mentorProfilePath = '/mentorship/become-a-mentor';

/// Where one of the API's missing items is fixed. The API sends only its sentence (`CHECKS` in the portal's
/// `mentor-dashboard.service.ts`), so the sentence is the key, written here exactly as the API sends it; one this
/// table does not know opens the editor. The years and free-time lines also keep the words an earlier copy pass gave
/// them, which the API never sent.
String fixPathFor(String missing) => switch (missing) {
  'Add a profile photo' => '$mentorProfilePath?fix=photo',
  'Add your current role' ||
  'State your years of experience' ||
  'Add your years of experience' => '$mentorProfilePath?fix=intro',
  'Describe how you mentor' => '$mentorProfilePath?fix=bio',
  'Add areas of expertise' || 'Add conversation topics' => '$mentorProfilePath?fix=expertise',
  'List your certifications' => '$mentorProfilePath?fix=certifications',
  'Say when you are free' || 'Add your availability' => '$mentorProfilePath?fix=availability',
  'Add the languages you speak' => '$mentorProfilePath?fix=languages',
  'Add your work history' => '$mentorProfilePath?fix=experience',
  'Add your education' => '/profile?tab=education',
  _ => mentorProfilePath,
};

/// How complete the mentor profile is, under the rating in the Overview's Reputation card (the website's
/// `ReputationCard`): the score and its bar, then "To strengthen your profile:" over the first [shown] missing items in
/// the API's order, each opening the form that fixes it, and Improve Profile, which opens the editor. Nothing once no
/// item is missing: a card with nothing left to do goes (owner, 14 Nov 2026). It draws no rule of its own: it closes
/// the Reputation card, and on the Overview a hairline closes a row of a list, never a card (the recheck of 10 Dec
/// 2026).
class DeskCompleteness extends StatelessWidget {
  const DeskCompleteness({super.key, required this.dashboard, required this.links});

  /// How many missing items are named: the website's three (`missing.slice(0, 3)`).
  static const shown = 3;

  final DeskDashboard dashboard;
  final MentorshipLinks links;

  @override
  Widget build(BuildContext context) {
    final d = dashboard;
    if (d.missing.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text('Profile Completeness', style: MentoringText.cardTitle)),
              Text('${d.completenessScore}%', key: const ValueKey('completeness'), style: MentoringText.statValue),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: LinearProgressIndicator(
              value: d.completenessScore / 100,
              minHeight: 6,
              backgroundColor: AppColors.surfaceContainer,
              color: d.completenessScore >= 100 ? MentoringColors.green : AppColors.primary,
            ),
          ),
          const SizedBox(height: 8),
          Text('To strengthen your profile:', style: MentoringText.meta),
          // Each line opens the form that fixes it; one the app does not know opens the whole profile.
          for (final m in d.missing.take(shown))
            InkWell(
              key: ValueKey('missing-$m'),
              onTap: () => links.openSite(context, fixPathFor(m)),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(
                  children: [
                    const Icon(LucideIcons.circle, size: 13, color: AppColors.outline),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(m, style: MentoringText.meta.copyWith(color: AppColors.onSurfaceVariant)),
                    ),
                    const Icon(LucideIcons.chevronRight, size: 15, color: AppColors.outline),
                  ],
                ),
              ),
            ),
          ActionWrap(
            children: [
              QuietButton(
                label: 'Improve Profile',
                icon: LucideIcons.pencil,
                onPressed: () => links.openSite(context, mentorProfilePath),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
