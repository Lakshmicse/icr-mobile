import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/util/links.dart';
import '../../../core/widgets/picture_viewer.dart';
import '../../account/widgets/account_kit.dart' show CoverBand;
import '../../mentorship_my/mentoring_models.dart' show meetingModes;
import '../mentor_profile_format.dart';
import '../mentor_profile_models.dart';
import '../mentor_profile_styles.dart';
import 'hero_icon_buttons.dart';
import 'mentor_picture.dart';
import 'mentor_ring.dart';

/// What the hero's two buttons do for this viewer.
class HeroActions {
  const HeroActions({
    required this.primaryLabel,
    required this.barLabel,
    this.primaryIcon,
    this.quiet = false,
    this.onPrimary,
    this.onMessage,
    this.messageEnabled = true,
    this.note,
  });

  /// "Request Mentoring".
  final String primaryLabel;

  /// The same, on the pinned bar. Null draws no bar (the mentor's own profile: its one Edit My Profile is in the
  /// hero — owner, 7 Nov 2026, "the edit profile is shown in two places").
  final String? barLabel;

  /// The glyph before the words; null for none. The website gives one only to Request Mentoring (the calendar).
  final IconData? primaryIcon;

  /// The quiet button, white inside a hairline, for an ask already made ("Request Pending"): still a button, never
  /// the filled one that reads as a fresh call to action (the website's `quietSx`).
  final bool quiet;

  /// Null greys the button out (the API says the viewer may not ask).
  final VoidCallback? onPrimary;

  /// Null hides "Send Message" (the mentor's own profile).
  final VoidCallback? onMessage;

  /// False greys "Send Message" and the bar's chat glyph out, and they do nothing: no pairing and no right to ask, as
  /// on the website.
  final bool messageEnabled;

  /// Why the viewer cannot ask, in the API's own words (`viewer.blockedReason`), under the buttons. Never for the
  /// mentor's own profile.
  final String? note;
}

/// Cover, photo in its MENTOR ring, Share / Copy Link / Save, name and rating,
/// role line, the facts, the next free slot, the two asks and the note under
/// them: the top of the Mentor Profile design. The photo and a chosen cover
/// open full size.
class ProfileHero extends StatelessWidget {
  const ProfileHero({
    super.key,
    required this.profile,
    required this.actions,
    this.saved = false,
    this.onShare,
    this.onCopyLink,
    this.onSave,
  });

  static const coverHeight = 112.3;
  static const _gutter = 12.5;

  final MentorProfile profile;
  final HeroActions actions;

  /// Whether the member saved this mentor (the heart fills).
  final bool saved;
  final VoidCallback? onShare;
  final VoidCallback? onCopyLink;
  final VoidCallback? onSave;

  @override
  Widget build(BuildContext context) {
    final p = profile;
    final slot = p.slotLabel ?? nextSlot(p.availability, p.timezone)?.label;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              height: coverHeight,
              width: double.infinity,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  // The mentor's own picture, else the ready-made cover they chose (drawn as their profile draws
                  // it), else the navy band.
                  MentorPicture(
                    picture: p.cover,
                    alignment: Alignment.bottomCenter,
                    fallback: p.coverPreset == null ? const NavyFallback() : CoverBand(cover: p.coverPreset),
                  ),
                  // A cover the mentor chose (their picture or a ready-made one) opens full size; the navy band is
                  // no picture. Under the pill, which keeps its own note.
                  if (p.cover != null || p.coverPreset != null)
                    Positioned.fill(
                      child: Semantics(
                        button: true,
                        label: "View ${p.name}'s cover image",
                        excludeSemantics: true,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => showPictureViewer(
                            context,
                            round: false,
                            label: "${p.name}'s cover image",
                            picture: MentorPicture(
                              picture: p.cover,
                              fallback: p.coverPreset == null ? const NavyFallback() : CoverBand(cover: p.coverPreset),
                            ),
                          ),
                        ),
                      ),
                    ),
                  if (p.verified) Positioned(right: 37.5, top: 5.4, child: _MentorPill(firstName: p.firstName)),
                ],
              ),
            ),
            const SizedBox(height: 3.4),
            // Share, Copy Link and Save, right of the photo (the website's three round buttons).
            SizedBox(
              height: HeroIconButtons.size,
              child: Padding(
                padding: const EdgeInsets.only(right: 13),
                child: Align(
                  alignment: Alignment.centerRight,
                  child: HeroIconButtons(
                    saved: saved,
                    onShare: onShare ?? () {},
                    onCopyLink: onCopyLink ?? () {},
                    onSave: onSave ?? () {},
                  ),
                ),
              ),
            ),
            const SizedBox(height: 9.7),
            // The name, then the rating beside it, as the website draws them.
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: _gutter),
              child: SizedBox(
                height: 22,
                child: Row(
                  children: [
                    Flexible(
                      child: Text(p.name, style: MentorText.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                    ),
                    if (p.ratingCount > 0) ...[
                      const SizedBox(width: 8),
                      _RatingChip(rating: p.rating, count: p.ratingCount),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 7.2),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: _gutter),
              child: Text.rich(
                TextSpan(style: MentorText.headline, children: roleLineSpans(p)),
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(height: 6.3),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: _gutter),
              child: Wrap(
                spacing: 5.7,
                runSpacing: 3.4,
                children: [
                  if (p.yearsExperience != null && p.yearsExperience! > 0)
                    _FactChip(icon: Symbols.work_history, label: '${p.yearsExperience}+ Yrs Exp'),
                  // The pin is for a place: the city, with how they meet ("Pune (Hybrid)", design 16). With no city,
                  // each way of meeting is a chip with its own glyph, as the website's hero draws them (MODE_ICON), in
                  // the words of the page's request sheet ("Video Call", the app's one map).
                  if (p.city != null)
                    _FactChip(icon: LucideIcons.mapPin, label: p.placeLabel!)
                  else
                    for (final key in p.modeKeys)
                      if (meetingModes[key] case final word?) _FactChip(icon: _modeGlyph(key), label: word),
                ],
              ),
            ),
            if (slot != null) ...[
              const SizedBox(height: 2.2),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: _gutter),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: _SlotPill(label: slot),
                ),
              ),
            ],
            const SizedBox(height: 11.4),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                children: [
                  Expanded(
                    flex: 2035,
                    child: _HeroButton(
                      label: actions.primaryLabel,
                      icon: actions.primaryIcon,
                      onTap: actions.onPrimary,
                      primary: !actions.quiet,
                      quiet: actions.quiet,
                    ),
                  ),
                  if (actions.onMessage != null) ...[
                    const SizedBox(width: 9),
                    Expanded(
                      flex: 1535,
                      child: _HeroButton(
                        label: 'Send Message',
                        icon: LucideIcons.messageSquare,
                        onTap: actions.messageEnabled ? actions.onMessage : null,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (actions.note != null) ...[
              const SizedBox(height: 9),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: _gutter),
                child: _Note(text: actions.note!),
              ),
            ],
          ],
        ),
        Positioned(left: 13.5, top: 63.2, child: _photo(context, p)),
      ],
    );
  }

  /// The photo in its ring; a photo (never the initials) opens full size.
  Widget _photo(BuildContext context, MentorProfile p) {
    final ring = MentorRing(
      child: MentorPicture(
        picture: p.photo,
        alignment: Alignment.topCenter,
        fallback: InitialsTile(name: p.name),
      ),
    );
    if (p.photo == null) return ring;
    return Semantics(
      button: true,
      label: "View ${p.name}'s photo",
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => showPictureViewer(
          context,
          label: "${p.name}'s photo",
          picture: MentorPicture(
            picture: p.photo,
            alignment: Alignment.topCenter,
            fallback: InitialsTile(name: p.name),
          ),
        ),
        child: ring,
      ),
    );
  }
}

/// The API's reason the viewer cannot ask, under the buttons: one muted sentence beside an info glyph, no box.
class _Note extends StatelessWidget {
  const _Note({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.only(top: 2),
          child: Icon(LucideIcons.info, size: 13, color: AppColors.onSurfaceVariant),
        ),
        const SizedBox(width: 6),
        Expanded(child: Text(text, style: MentorText.body)),
      ],
    );
  }
}

/// The line under the name: "Supply Chain Leader at **Microsoft** • Ex-Tata
/// Aerospace • BITS Pilani • IIT KGP".
///
/// It is the current role ("title at organisation") followed by the mentor's
/// own headline. A headline that already says where they work is drawn alone,
/// with that organisation set in bold, rather than repeating "Microsoft" after
/// "at Microsoft".
List<InlineSpan> roleLineSpans(MentorProfile p) {
  final role = p.roleTitle;
  final org = p.roleOrganisation;
  final headline = p.headline?.trim();
  // A bullet stays with the word after it, so a line never ends on one.
  String tie(String text) => text.replaceAll(' • ', ' • ');
  if (org != null && org.isNotEmpty && headline != null && headline.isNotEmpty) {
    final at = headline.toLowerCase().indexOf(org.toLowerCase());
    if (at >= 0) {
      final end = at + org.length;
      return [
        if (at > 0) TextSpan(text: tie(headline.substring(0, at))),
        TextSpan(text: headline.substring(at, end), style: MentorText.headlineStrong),
        if (end < headline.length) TextSpan(text: tie(headline.substring(end))),
      ];
    }
  }
  return [
    if (role != null) TextSpan(text: '$role at '),
    if (org != null) TextSpan(text: org, style: MentorText.headlineStrong),
    if (headline != null && headline.isNotEmpty)
      TextSpan(text: tie(role == null && org == null ? headline : ' • $headline')),
  ];
}

/// "ICR Mentor": tapping it says what the badge stands for. It read "Verified Mentor", with a tick beside the
/// name, until mentors began listing themselves (30 Nov 2026): nobody at ICR verifies one before they are listed.
class _MentorPill extends StatelessWidget {
  const _MentorPill({required this.firstName});

  final String firstName;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'ICR Mentor',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => showMessage(
          context,
          'ICR Mentor: $firstName is listed in the ICR mentor directory and has agreed to the mentor code of conduct.',
        ),
        child: Container(
          height: 22.6,
          padding: const EdgeInsets.only(left: 7, right: 9.7),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.94),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Symbols.diversity_3, fill: 1, size: 10, color: AppColors.primary),
              const SizedBox(width: 6.4),
              Text('ICR Mentor', style: MentorText.verifiedPill),
            ],
          ),
        ),
      ),
    );
  }
}

class _RatingChip extends StatelessWidget {
  const _RatingChip({required this.rating, required this.count});

  final double rating;
  final int count;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 22,
      padding: const EdgeInsets.only(left: 6.5, right: 7),
      decoration: BoxDecoration(color: AppColors.surfaceContainer, borderRadius: BorderRadius.circular(6)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Symbols.star, fill: 1, size: 13, color: MentorColors.star),
          const SizedBox(width: 5),
          Text(rating.toStringAsFixed(1), style: MentorText.ratingValue),
          const SizedBox(width: 6),
          Text('($count review${count == 1 ? '' : 's'})', style: MentorText.ratingCount),
        ],
      ),
    );
  }
}

/// A way of meeting's glyph by its code (`MentorshipMode`), as the website's `MODE_ICON` and the offering composer
/// draw it: a video camera, a phone, a speech bubble, and for meeting in person the place mark.
IconData _modeGlyph(String mode) => switch (mode) {
  'PHONE' => LucideIcons.phone,
  'CHAT' => LucideIcons.messageSquare,
  'IN_PERSON' => LucideIcons.mapPin,
  _ => LucideIcons.video,
};

class _FactChip extends StatelessWidget {
  const _FactChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 23.9,
      padding: const EdgeInsets.only(left: 8, right: 8),
      decoration: BoxDecoration(color: AppColors.surfaceContainer, borderRadius: BorderRadius.circular(12)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 11, color: AppColors.onSurfaceVariant),
          const SizedBox(width: 4),
          Text(label, style: MentorText.fact),
        ],
      ),
    );
  }
}

class _SlotPill extends StatelessWidget {
  const _SlotPill({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 25,
      padding: const EdgeInsets.only(left: 9.5, right: 9),
      decoration: BoxDecoration(color: MentorColors.mint, borderRadius: BorderRadius.circular(13)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(LucideIcons.zap, size: 11, color: MentorColors.mintInk),
          const SizedBox(width: 3.2),
          Text(label, style: MentorText.slot),
        ],
      ),
    );
  }
}

class _HeroButton extends StatelessWidget {
  const _HeroButton({
    required this.label,
    required this.icon,
    required this.onTap,
    this.primary = false,
    this.quiet = false,
  });

  final String label;
  final IconData? icon;
  final VoidCallback? onTap;
  final bool primary;

  /// White inside a pale blue hairline, dark blue words: an ask already made.
  final bool quiet;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    final fill = primary
        ? (enabled ? AppColors.primary : AppColors.primary.withValues(alpha: 0.5))
        : quiet
        ? Colors.white
        : AppColors.surfaceContainer;
    final soft = enabled ? MentorText.softButton : MentorText.softButton.copyWith(color: AppColors.outline);
    final style = primary
        ? MentorText.primaryButton
        : quiet
        ? MentorText.quietButton
        : soft;
    final radius = BorderRadius.circular(8);
    return Material(
      color: fill,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: quiet ? const BorderSide(color: MentorColors.quietBorder) : BorderSide.none,
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: radius,
        child: SizedBox(
          height: 33,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[Icon(icon, size: 11.5, color: style.color), const SizedBox(width: 6.7)],
              Flexible(
                child: Text(label, style: style, maxLines: 1, overflow: TextOverflow.ellipsis),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
