import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/theme/app_colors.dart';
import '../../mentorship/widgets/mentor_save_button.dart';

/// Share, Copy Link and Save: the three round buttons top right of the hero, beside the photo and under the cover, in
/// the website's order (`MentorHero.tsx`). White circles with a hairline, as the website's `ICON_BTN_SX`. Save is the
/// cards' heart ([MentorSaveButton], as `MentorHero` mounts the website's one), filled once the mentor is saved.
class HeroIconButtons extends StatelessWidget {
  const HeroIconButtons({
    super.key,
    required this.saved,
    required this.onShare,
    required this.onCopyLink,
    required this.onSave,
  });

  static const size = MentorSaveButton.roundSize;

  final bool saved;
  final VoidCallback onShare;
  final VoidCallback onCopyLink;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        MentorRoundIcon(icon: LucideIcons.share2, label: 'Share', onTap: onShare),
        const SizedBox(width: 8),
        MentorRoundIcon(icon: LucideIcons.link, label: 'Copy Link', onTap: onCopyLink),
        const SizedBox(width: 8),
        MentorSaveButton(key: const ValueKey('mentor-save'), saved: saved, onTap: onSave, look: MentorSaveLook.round),
      ],
    );
  }
}

/// One of the hero's round buttons: a white circle inside a hairline with a grey glyph. An offering's sheet puts
/// its Share on its photo in the same circle.
class MentorRoundIcon extends StatelessWidget {
  const MentorRoundIcon({super.key, required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    // A node of its own: on an offering's photo the kicker and the rating would otherwise be read as part of it.
    return Semantics(
      container: true,
      button: true,
      label: label,
      excludeSemantics: true,
      child: Material(
        color: Colors.white,
        shape: const CircleBorder(side: BorderSide(color: AppColors.outlineVariant)),
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: SizedBox.square(
            dimension: HeroIconButtons.size,
            child: Icon(icon, size: 16, color: AppColors.onSurfaceVariant),
          ),
        ),
      ),
    );
  }
}
