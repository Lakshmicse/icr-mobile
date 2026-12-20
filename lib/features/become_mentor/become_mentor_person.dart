import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/theme/app_colors.dart';
import '../../core/util/links.dart';
import '../account/account_labels.dart';
import '../account/account_models.dart';
import '../account/account_rules.dart';
import '../account/profile/career_gap_row.dart';
import '../account/profile/profile_controller.dart';
import '../account/profile/profile_kit.dart'
    show CareerBreakTile, EducationTile, ExperienceTile, ItemRow, ProfileHeader, SectionLoadError;
import '../account/profile/sheets/contact_info_sheet.dart' show ContactInfoSheet;
import '../account/widgets/account_kit.dart' show AccountChip;
import 'become_mentor_sections.dart';

/// The PERSON's half of the become-a-mentor page: the member's own ICR profile, the very cards `/profile` shows and
/// edited through the profile's own sheets, so a change here changes it there (the website's `ProfileHero`,
/// `ExperienceSection`, `EducationSection`, `LanguagesSection` and `ContactSection`). Each widget reads a
/// [MyProfileController] and leaves every action to the page, which opens the sheet and reads the checklist again.

/// While the person's account row is out, or when it failed: a spinner, or the website's sentence.
class _PersonState extends StatelessWidget {
  const _PersonState({required this.controller});

  final MyProfileController controller;

  @override
  Widget build(BuildContext context) {
    if (controller.profile.loading) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 28),
        child: Center(child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2))),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      child: Text(
        'Your profile did not load. Pull down to try again.',
        key: const ValueKey('person-error'),
        style: MentorPageText.body.copyWith(color: AppColors.error),
      ),
    );
  }
}

/// The profile's head (cover, photo, name, headline, place and Contact Information, the years), with the profile's
/// own pencils and cameras. No buttons under it and no chips (the website's `showNextRole={false}`), and no "Joined"
/// (the app's profile has no date to say it from).
class MentorPersonHero extends StatelessWidget {
  const MentorPersonHero({
    super.key,
    required this.controller,
    required this.onEditCover,
    required this.onEditPhoto,
    required this.onEditIntro,
    required this.onContactInfo,
    this.verified = false,
  });

  final MyProfileController controller;
  final VoidCallback onEditCover;
  final VoidCallback onEditPhoto;
  final VoidCallback onEditIntro;
  final VoidCallback onContactInfo;

  /// The sign-in address is confirmed: the tick beside the name.
  final bool verified;

  @override
  Widget build(BuildContext context) {
    final me = controller.profile.value;
    if (me == null) return _PersonState(controller: controller);
    final place = me.hasResume ? me.location?.trim() ?? '' : '';
    final years = me.yearsExperience;
    return KeyedSubtree(
      key: const ValueKey('mentor-hero'),
      child: ProfileHeader(
        name: me.fullName,
        initials: me.initials,
        avatarUrl: me.avatarUrl,
        coverImage: me.coverImage,
        verified: verified,
        headline: me.headline,
        affiliation: controller.introAffiliation,
        place: place.isEmpty ? null : place,
        facts: [if (years != null) '$years ${years == 1 ? 'year' : 'years'} in the profession'],
        onEditCover: onEditCover,
        onEditPhoto: onEditPhoto,
        onEditIntro: onEditIntro,
        onContactInfo: onContactInfo,
      ),
    );
  }
}

/// A section the person's lists fill: its spinner while the list is out, the profile's "Try Again" when it failed.
Widget? _listState(Section<Object?> s, String what, MyProfileController controller) {
  if (s.ready) return null;
  if (s.loading) {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 12),
      child: Center(child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))),
    );
  }
  if (s.error != null) return SectionLoadError(what: what, message: s.error!, onRetry: () => controller.retry(s));
  return null;
}

/// Experience: the roles and career breaks newest first, and, for the owner only, the gaps between them (the website's
/// `ExperienceSection`). Empty, it shows "+ Add" and the quieter "Career Break" on its title line.
class MentorExperienceSection extends StatelessWidget {
  const MentorExperienceSection({
    super.key,
    required this.controller,
    required this.onAddRole,
    required this.onEditRole,
    required this.onAddBreak,
    required this.onEditBreak,
    required this.onGapBreak,
    this.onNextRole,
    this.now,
  });

  final MyProfileController controller;
  final VoidCallback onAddRole;
  final ValueChanged<Experience> onEditRole;
  final VoidCallback onAddBreak;
  final ValueChanged<CareerBreak> onEditBreak;

  /// A gap's "Add a Career Break": a break over those dates.
  final ValueChanged<CareerGap> onGapBreak;

  /// A gap running up to today's "Ready for My Next Role": the job preferences, as on My Profile. Null leaves it out.
  final VoidCallback? onNextRole;
  final DateTime? now;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final s = c.experience;
    final waiting = _listState(s, 'experience', c);
    final entries = c.timeline;
    final full = (s.value?.length ?? 0) >= maxExperienceRows;
    final breaks = c.breaks;
    final breaksFull = (breaks.value?.length ?? 0) >= maxCareerBreakRows;
    final breaksFailed = !breaks.ready && breaks.error != null;
    final empty = waiting == null && entries.isEmpty;
    return MentorGroupedSection(
      id: 'experience',
      title: 'Experience',
      empty: empty,
      onAdd: waiting != null || full ? null : onAddRole,
      addLabel: empty ? 'Add Experience' : 'Add Role',
      // As the website's: empty, "Career Break" shows only once the breaks are read and there is room for one; filled,
      // its icon waits (disabled) while they are read and goes when the read failed or the list is full (P01-R4).
      secondaryAdd: !breaks.ready || breaksFull
          ? null
          : MentorSecondaryAdd(
              key: const ValueKey('add-break'),
              label: 'Career Break',
              semanticLabel: 'Add a Career Break',
              onPressed: onAddBreak,
            ),
      extraAction: waiting != null || breaksFailed || breaksFull
          ? null
          : MentorIconButton(
              key: const ValueKey('plus-break'),
              icon: Symbols.more_time,
              tooltip: 'Add a Career Break',
              onPressed: breaks.ready ? onAddBreak : null,
            ),
      child:
          waiting ??
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (i, e) in entries.indexed)
                if (e.gap != null)
                  CareerGapRow(
                    gap: e.gap!,
                    onBreak: () => onGapBreak(e.gap!),
                    onRole: onAddRole,
                    onNextRole: onNextRole,
                  )
                else if (e.pause != null)
                  ItemRow(
                    key: Key('break.${e.pause!.id}'),
                    divider: i > 0 && entries[i - 1].gap == null,
                    editLabel: 'Edit Career Break',
                    onEdit: () => onEditBreak(e.pause!),
                    child: CareerBreakTile(pause: e.pause!, now: now),
                  )
                else
                  ItemRow(
                    key: Key('role.${e.role!.id}'),
                    divider: i > 0 && entries[i - 1].gap == null,
                    editLabel: 'Edit ${e.role!.title} at ${e.role!.organisation}',
                    onEdit: () => onEditRole(e.role!),
                    child: ExperienceTile(role: e.role!, now: now),
                  ),
            ],
          ),
    );
  }
}

/// Education: the qualifications in date order (the website's `EducationSection`).
class MentorEducationSection extends StatelessWidget {
  const MentorEducationSection({super.key, required this.controller, required this.onAdd, required this.onEdit});

  final MyProfileController controller;
  final VoidCallback onAdd;
  final ValueChanged<Education> onEdit;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final waiting = _listState(c.education, 'education', c);
    final rows = c.educationOrdered;
    final empty = waiting == null && rows.isEmpty;
    return MentorGroupedSection(
      id: 'education',
      title: 'Education',
      empty: empty,
      onAdd: waiting != null || rows.length >= maxEducationRows ? null : onAdd,
      addLabel: 'Add Education',
      child:
          waiting ??
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (i, e) in rows.indexed)
                ItemRow(
                  key: Key('degree.${e.id}'),
                  divider: i > 0,
                  editLabel: 'Edit ${e.institution}',
                  onEdit: () => onEdit(e),
                  child: EducationTile(education: e),
                ),
            ],
          ),
    );
  }
}

/// Languages: the person's own list as chips (the website's `LanguagesSection`).
class MentorLanguagesSection extends StatelessWidget {
  const MentorLanguagesSection({super.key, required this.controller, required this.onEdit});

  final MyProfileController controller;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final me = controller.profile.value;
    final langs = me?.languages ?? const <String>[];
    return MentorGroupedSection(
      id: 'languages',
      title: 'Languages',
      empty: langs.isEmpty,
      onAdd: me == null ? null : onEdit,
      addLabel: 'Add Languages',
      onEdit: me == null ? null : onEdit,
      editLabel: 'Edit Languages',
      child: MentorChips(langs),
    );
  }
}

/// Contact and Links: how to reach the person and where else they are online (the website's `ContactSection`). It has
/// no empty state: the sign-in email is always there.
class MentorContactSection extends StatelessWidget {
  const MentorContactSection({super.key, required this.controller, required this.onEdit, required this.onPhone});

  final MyProfileController controller;

  /// The pencil and "Add My Work Email": the profile's contact sheet.
  final VoidCallback onEdit;

  /// "Add My Phone Number": the number's own sheet.
  final VoidCallback onPhone;

  @override
  Widget build(BuildContext context) {
    final me = controller.profile.value;
    return MentorGroupedSection(
      id: 'contact',
      title: 'Contact and Links',
      // The links are read before the sheet opens: seeding them blank would let Save clear them.
      onEdit: me != null && controller.links.ready ? onEdit : null,
      editLabel: 'Edit Contact Info',
      child: me == null
          ? const SizedBox.shrink()
          : MentorContactRows(controller: controller, onEdit: onEdit, onPhone: onPhone),
    );
  }
}

/// The lines of Contact and Links: the label in bold over its value.
class MentorContactRows extends StatelessWidget {
  const MentorContactRows({super.key, required this.controller, required this.onEdit, required this.onPhone});

  final MyProfileController controller;
  final VoidCallback onEdit;
  final VoidCallback onPhone;

  static Widget _verified(bool on) => on
      ? AccountChip(label: 'Verified', color: AccountChip.green.$1, ink: AccountChip.green.$2, icon: Symbols.verified)
      : AccountChip(label: 'Not Verified', color: AccountChip.amber.$1, ink: AccountChip.amber.$2);

  @override
  Widget build(BuildContext context) {
    final me = controller.profile.value!;
    final links = controller.links;
    final present = links.value?.present ?? const <String, String>{};
    final day = ContactInfoSheet.birthday(me.birthMonth, me.birthDay);
    final country = me.phone == null ? null : phoneCountryName(me.phone);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Line(
          key: const ValueKey('contact-email'),
          icon: Symbols.mail,
          label: 'Email',
          child: Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            children: [
              Text(me.email, style: MentorPageText.body),
              Text('my sign-in email', style: MentorPageText.meta),
            ],
          ),
        ),
        _Line(
          key: const ValueKey('contact-work-email'),
          icon: Symbols.work,
          label: 'Work Email',
          child: me.workEmail == null
              ? _Link('Add My Work Email', key: const ValueKey('contact-add-work-email'), onTap: onEdit)
              : Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    Text(me.workEmail!, style: MentorPageText.body),
                    _verified(me.workEmailVerified),
                  ],
                ),
        ),
        _Line(
          key: const ValueKey('contact-phone'),
          icon: Symbols.smartphone,
          label: 'Phone',
          child: me.phone == null
              ? _Link('Add My Phone Number', key: const ValueKey('contact-add-phone'), onTap: onPhone)
              : Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    Text(formatPhone(me.phone), style: MentorPageText.body),
                    if (country != null) Text(country, style: MentorPageText.meta),
                    // Only a number a code can reach is ever "not verified".
                    if (me.phoneVerified || canTextPhone(me.phone)) _verified(me.phoneVerified),
                  ],
                ),
        ),
        if (me.altPhone != null)
          _Line(
            key: const ValueKey('contact-alt-phone'),
            icon: Symbols.call,
            label: 'Alternative Number',
            child: Text(formatPhone(me.altPhone), style: MentorPageText.body),
          ),
        if (day != null)
          _Line(
            key: const ValueKey('contact-birthday'),
            icon: Symbols.cake,
            label: 'Birthday',
            child: Text(day, style: MentorPageText.body),
          ),
        for (final e in present.entries)
          _Line(
            key: ValueKey('contact-${e.key}'),
            icon: Symbols.link,
            label: ProfileLinks.labels[e.key] ?? 'Link',
            child: _Link(
              displayLink(e.value),
              onTap: () {
                final uri = Uri.tryParse(e.value);
                if (uri != null) openUrl(context, uri);
              },
            ),
          ),
        if (links.loading && !links.ready)
          const Padding(
            key: ValueKey('contact-links-loading'),
            padding: EdgeInsets.symmetric(vertical: 10),
            child: Center(child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))),
          )
        else if (links.error != null && !links.ready)
          SectionLoadError(what: 'links', message: links.error!, onRetry: () => controller.retry(links)),
      ],
    );
  }
}

class _Line extends StatelessWidget {
  const _Line({super.key, required this.icon, required this.label, required this.child});

  final IconData icon;
  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(icon, size: 19, color: AppColors.slate500),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: MentorPageText.bodyStrong),
                const SizedBox(height: 1),
                child,
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Link extends StatelessWidget {
  const _Link(this.text, {super.key, required this.onTap});

  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(4),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Text(text, style: MentorPageText.link),
        ),
      ),
    );
  }
}
