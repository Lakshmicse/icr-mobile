import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../mentor_desk/mentor_desk_models.dart';
import '../mentoring_models.dart';
import '../widgets/kit.dart';

/// Which sides the header card speaks for (the website's `reading`).
enum HubReading { mentor, mentee, both }

/// The header card's mentor side: the profile's state and whether it is listed (the website's `HeaderMentor`, less the
/// headline, which the card does not show). Present while the member mentors and their profile has loaded.
class HubHeaderMentor {
  const HubHeaderMentor({required this.status, required this.isListed});

  final DeskStatus status;
  final bool isListed;
}

/// What the header card says (the website's `MentoringHeader`, its rules ported): the chips under the name and which
/// buttons it offers. Nothing else is written under the name (owner, 15 Dec 2026).
class HubHeaderFacts {
  const HubHeaderFacts({required this.reading, this.mentorChip, this.mentorChipTone = PillTone.grey, this.menteeChip});

  final HubReading reading;

  /// "Open to New Mentees", "Not Taking New Mentees", or the profile's state ("Draft", "Being Checked"…).
  final String? mentorChip;
  final PillTone mentorChipTone;

  /// "Mentee · 2 Mentors", while the member has a mentor.
  final String? menteeChip;
}

/// The header card's words by whichever sides the member holds: [mentor] when they mentor and their profile has
/// loaded; [mentee] when they are a mentee (or nothing yet), with their [mentorCount].
HubHeaderFacts hubHeaderFacts({HubHeaderMentor? mentor, required bool mentee, int mentorCount = 0}) {
  String? chip;
  var tone = PillTone.grey;
  if (mentor != null) {
    if (mentor.isListed) {
      chip = 'Open to New Mentees';
      tone = PillTone.mint;
    } else if (mentor.status == DeskStatus.approved) {
      chip = 'Not Taking New Mentees';
    } else {
      chip = mentor.status.label;
      if (mentor.status == DeskStatus.pending) tone = PillTone.blue;
    }
  }
  return HubHeaderFacts(
    reading: mentor == null ? HubReading.mentee : (mentee ? HubReading.both : HubReading.mentor),
    mentorChip: chip,
    mentorChipTone: tone,
    menteeChip: mentee && mentorCount > 0 ? 'Mentee · $mentorCount ${mentorCount == 1 ? 'Mentor' : 'Mentors'}' : null,
  );
}

/// The top of My Mentoring (the website's `MentoringHeader`, without its "My mentoring" eyebrow, which the title bar
/// already says): the member's photo and, beside it, their name, a chip for each side they hold, and right under those
/// the two buttons of their reading. A mentor manages availability and edits the mentor profile; a mentee edits goals
/// and finds a mentor; someone on both sides finds a mentor and edits the mentor profile. Never three buttons.
///
/// Nothing else is written under the name, in any reading: the website's headline, goal, focus and listing lines are
/// left out, so the buttons come up beside the photo and the space is used (owner, 15 Dec 2026: "remove the content …
/// showing below the name and its below the Buttons should come"). White, full width, no box; the page draws the
/// hairline under it.
class HubHeaderCard extends StatelessWidget {
  const HubHeaderCard({
    super.key,
    required this.person,
    required this.facts,
    required this.onFindMentor,
    required this.onEditMentorProfile,
    required this.onManageAvailability,
    this.onEditGoals,
  });

  final Person person;
  final HubHeaderFacts facts;
  final VoidCallback onFindMentor;
  final VoidCallback onEditMentorProfile;
  final VoidCallback onManageAvailability;

  /// Mentoring Sessions on Goals; null on that tab itself, where the button is not drawn.
  final VoidCallback? onEditGoals;

  /// The photo, and the gap between it and the column beside it.
  static const _photo = 56.0;
  static const _photoGap = 12.0;

  @override
  Widget build(BuildContext context) {
    final f = facts;
    final buttons = switch (f.reading) {
      HubReading.mentor => [
        _HeaderButton(
          'hub-manage-availability',
          'Manage Availability',
          LucideIcons.calendarCheck,
          onManageAvailability,
        ),
        _HeaderButton(
          'hub-edit-mentor-profile',
          'Edit Mentor Profile',
          LucideIcons.pencil,
          onEditMentorProfile,
          solid: true,
        ),
      ],
      HubReading.mentee => [
        if (onEditGoals != null) _HeaderButton('hub-edit-goals', 'Edit Goals', LucideIcons.pencil, onEditGoals!),
        _HeaderButton('hub-find-mentor', 'Find a Mentor', LucideIcons.search, onFindMentor, solid: true),
      ],
      HubReading.both => [
        _HeaderButton('hub-find-mentor', 'Find a Mentor', LucideIcons.search, onFindMentor),
        _HeaderButton(
          'hub-edit-mentor-profile',
          'Edit Mentor Profile',
          LucideIcons.pencil,
          onEditMentorProfile,
          solid: true,
        ),
      ],
    };
    return Padding(
      key: const ValueKey('hub-header'),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
      child: LayoutBuilder(
        builder: (context, box) {
          final needs = [for (final b in buttons) b.widthIn(context)];
          // The buttons stay in the column beside the photo while each fits its width; only when one alone is wider
          // (a very large text size) do they go under the photo row, across the card.
          final inColumn = needs.every((w) => w <= box.maxWidth - _photo - _photoGap);
          final group = _HeaderButtons(buttons, needs, stacked: !inColumn);
          final top = Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              PersonAvatar(person: person, size: _photo),
              const SizedBox(width: _photoGap),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(person.name, style: MentoringText.hero, maxLines: 2, overflow: TextOverflow.ellipsis),
                    if (f.mentorChip != null || f.menteeChip != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            if (f.mentorChip != null)
                              StatusPill(f.mentorChip!, key: const ValueKey('hub-mentor-chip'), tone: f.mentorChipTone),
                            if (f.menteeChip != null) StatusPill(f.menteeChip!, key: const ValueKey('hub-mentee-chip')),
                          ],
                        ),
                      ),
                    if (inColumn) Padding(padding: const EdgeInsets.only(top: 10), child: group),
                  ],
                ),
              ),
            ],
          );
          if (inColumn) return top;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [top, const SizedBox(height: 12), group],
          );
        },
      ),
    );
  }
}

/// One of the header's buttons: the outlined one, or the [solid] one the reading leads with.
class _HeaderButton {
  const _HeaderButton(this.key, this.label, this.icon, this.onPressed, {this.solid = false});

  final String key;
  final String label;
  final IconData icon;
  final VoidCallback onPressed;
  final bool solid;

  Widget build() => solid
      ? SolidButton(key: ValueKey(key), label: label, icon: icon, onPressed: onPressed)
      : QuietButton(key: ValueKey(key), label: label, icon: icon, onPressed: onPressed);

  /// The width it needs: its words (in the reader's text size, rounded up to a whole dp), its icon and gap, its padding
  /// and border.
  double widthIn(BuildContext context) {
    final painter = TextPainter(
      text: TextSpan(text: label, style: solid ? MentoringText.button : MentoringText.buttonQuiet),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final width = painter.width;
    painter.dispose();
    return width.ceilToDouble() + 15 + (solid ? 7 + 28 : 6 + 24 + 2);
  }
}

/// The header's buttons across the width they are given (owner, 15 Dec 2026). Two sit side by side: in equal halves
/// while each one's words fit half, else each as wide as its words with the rest shared between them, while the two
/// together fit; else one under the other, each across the width, as the website's row wraps. One button alone goes
/// across the width. [stacked] puts them one under the other whatever the width: under the photo row, where they go
/// only when one of them is wider than the column beside the photo.
class _HeaderButtons extends StatelessWidget {
  const _HeaderButtons(this.buttons, this.needs, {this.stacked = false});

  final List<_HeaderButton> buttons;

  /// What each of [buttons] needs ([_HeaderButton.widthIn]), in the same order.
  final List<double> needs;
  final bool stacked;

  static const _gap = 8.0;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        if (!stacked && buttons.length == 2) {
          final half = (box.maxWidth - _gap) / 2;
          if (needs.every((w) => w <= half)) {
            return Row(
              children: [
                Expanded(child: buttons.first.build()),
                const SizedBox(width: _gap),
                Expanded(child: buttons.last.build()),
              ],
            );
          }
          final spare = box.maxWidth - _gap - needs.first - needs.last;
          if (spare >= 0) {
            return Row(
              children: [
                SizedBox(width: needs.first + spare / 2, child: buttons.first.build()),
                const SizedBox(width: _gap),
                Expanded(child: buttons.last.build()),
              ],
            );
          }
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (i, b) in buttons.indexed) ...[if (i > 0) const SizedBox(height: _gap), b.build()],
          ],
        );
      },
    );
  }
}
