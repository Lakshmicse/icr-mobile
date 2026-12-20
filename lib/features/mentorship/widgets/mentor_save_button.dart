import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';

/// Where the heart is drawn, which decides only its look.
enum MentorSaveLook {
  /// On a mentor card's cover: a white heart on navy at a quarter (the website's `MentorCard` and `MentorShelf`).
  cover,

  /// Beside Share and Copy Link on a mentor's page: a white circle inside a hairline, as the two buttons beside it (the
  /// website's `ICON_BTN_SX` on `MentorHero`).
  round,
}

/// The save-mentor heart, the website's `MentorSaveButton`: the app's one Save Mentor control, on Find Mentors' cards
/// and on a mentor's page alike. Outlined until the mentor is saved and filled once they are. Its own tap: a press on a
/// card's heart never opens the profile under it. A long press (and a screen reader) gives its words, "Save Mentor",
/// or "Remove Saved Mentor" once saved. The state it draws is its screen's, which follows a save made on any other
/// screen (`MentorSaves`).
class MentorSaveButton extends StatelessWidget {
  const MentorSaveButton({super.key, required this.saved, required this.onTap, this.look = MentorSaveLook.cover});

  /// The cover heart's tap target, and the navy circle inside it.
  static const target = 40.0;
  static const visual = 24.0;

  /// The round heart, the size of Share and Copy Link beside it.
  static const roundSize = 32.0;

  /// `rgba(15,42,74,0.25)`, the website's.
  static const backdrop = Color(0x400F2A4A);

  final bool saved;
  final VoidCallback onTap;
  final MentorSaveLook look;

  /// The one pair of words, wherever the heart is drawn.
  String get label => saved ? 'Remove Saved Mentor' : 'Save Mentor';

  IconData get _glyph => saved ? Icons.favorite : Icons.favorite_border;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: label,
      excludeFromSemantics: true,
      child: Semantics(
        container: true,
        button: true,
        selected: saved,
        label: label,
        onTap: onTap,
        excludeSemantics: true,
        child: switch (look) {
          MentorSaveLook.cover => _cover(),
          MentorSaveLook.round => _round(),
        },
      ),
    );
  }

  Widget _cover() => Material(
    type: MaterialType.transparency,
    child: InkResponse(
      key: const ValueKey('mentor-card-save'),
      onTap: onTap,
      radius: target / 2,
      child: SizedBox(
        width: target,
        height: target,
        child: Center(
          child: Container(
            width: visual,
            height: visual,
            decoration: const BoxDecoration(color: backdrop, shape: BoxShape.circle),
            child: Icon(_glyph, size: 15, color: Colors.white),
          ),
        ),
      ),
    ),
  );

  // The saved heart is filled in the app's blue, as the round buttons' saved state was.
  Widget _round() => Material(
    color: Colors.white,
    shape: const CircleBorder(side: BorderSide(color: AppColors.outlineVariant)),
    child: InkWell(
      onTap: onTap,
      customBorder: const CircleBorder(),
      child: SizedBox.square(
        dimension: roundSize,
        child: Icon(_glyph, size: 16, color: saved ? AppColors.primary : AppColors.onSurfaceVariant),
      ),
    ),
  );
}
