import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/config.dart';
import '../../../core/theme/app_colors.dart';
import '../../career/career_styles.dart' show StarRow;
import '../../marketplace/marketplace_models.dart';
import '../company_page_controller.dart';
import '../company_page_models.dart';
import 'join_request.dart';
import 'page_parts.dart';

/// What the heroes' buttons and links do; the screen fills it in.
class CompanyActions {
  const CompanyActions({
    required this.message,
    required this.inbox,
    required this.join,
    required this.acceptInvite,
    required this.review,
    required this.contact,
    required this.people,
    required this.editImage,
    required this.enquiry,
    required this.website,
    required this.phone,
    required this.email,
    required this.editListing,
  });

  final void Function(MessageTopic topic) message;
  final VoidCallback inbox;
  final VoidCallback join;
  final VoidCallback acceptInvite;
  final VoidCallback review;
  final VoidCallback contact;
  final VoidCallback people;
  final void Function({required bool banner}) editImage;
  final VoidCallback enquiry;
  final void Function(String website) website;
  final void Function(String phone) phone;
  final void Function(String email) email;
  final VoidCallback editListing;
}

/// The 4:1 banner: the company's first gallery picture, else its duotone plate (`plates.ts`).
class CompanyBanner extends StatelessWidget {
  const CompanyBanner({super.key, required this.companyId, this.picture, this.onEdit, this.saving = false});

  final String companyId;
  final String? picture;

  /// "Edit Banner": only for the company's editors.
  final VoidCallback? onEdit;

  /// A new banner is being saved: the pencil is a spinner.
  final bool saving;

  @override
  Widget build(BuildContext context) {
    final (from, to) = companyPlate(companyId);
    final plate = DecoratedBox(
      key: const ValueKey('company-plate'),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: const Alignment(-0.37, -0.93),
          end: const Alignment(0.37, 0.93),
          colors: [from, to],
        ),
      ),
    );
    final url = AppConfig.absoluteUrl(picture);
    return AspectRatio(
      aspectRatio: 4,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (url == null)
            plate
          else
            Image.network(
              url,
              key: const ValueKey('company-banner'),
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => plate,
            ),
          if (onEdit != null)
            Positioned(
              right: 10,
              top: 10,
              child: _EditDot(
                key: const ValueKey('edit-banner'),
                icon: LucideIcons.camera,
                label: 'Edit Banner',
                busy: saving,
                onTap: onEdit!,
              ),
            ),
        ],
      ),
    );
  }
}

/// The round logo that hangs half over the banner, with a white ring; the first letter when there is none.
class CompanyHeroLogo extends StatelessWidget {
  const CompanyHeroLogo({super.key, required this.name, this.logo, this.size = 72, this.onEdit, this.saving = false});

  final String name;
  final String? logo;
  final double size;
  final VoidCallback? onEdit;

  /// A new logo is being saved: the pencil is a spinner.
  final bool saving;

  @override
  Widget build(BuildContext context) {
    final initial = name.trim().isEmpty ? '?' : name.trim().characters.first.toUpperCase();
    final letter = Container(
      color: AppColors.surfaceContainer,
      alignment: Alignment.center,
      child: Text(
        initial,
        style: PageText.sectionTitle.copyWith(fontSize: size * 0.4, color: AppColors.outline),
      ),
    );
    final url = AppConfig.absoluteUrl(logo);
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: size,
            height: size,
            padding: const EdgeInsets.all(3),
            decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
            child: ClipOval(
              child: url == null
                  ? letter
                  : Image.network(
                      url,
                      key: const ValueKey('company-logo'),
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => letter,
                    ),
            ),
          ),
          if (onEdit != null)
            Positioned(
              right: -4,
              bottom: -2,
              child: _EditDot(
                key: const ValueKey('edit-logo'),
                icon: LucideIcons.pencil,
                label: 'Edit Logo',
                busy: saving,
                onTap: onEdit!,
              ),
            ),
        ],
      ),
    );
  }
}

/// A pencil on the banner or the logo; a small spinner, taking no tap, while its picture is saved
/// (`CompanyImageEdit`'s busy state).
class _EditDot extends StatelessWidget {
  const _EditDot({super.key, required this.icon, required this.label, required this.onTap, this.busy = false});

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool busy;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    enabled: !busy,
    label: label,
    child: Tooltip(
      message: label,
      child: Material(
        color: Colors.white,
        shape: const CircleBorder(side: BorderSide(color: AppColors.blockRule)),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: busy ? null : onTap,
          child: SizedBox(
            width: 30,
            height: 30,
            child: busy
                ? const Padding(
                    padding: EdgeInsets.all(8),
                    child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary),
                  )
                : Icon(icon, size: 15, color: AppColors.onSurface),
          ),
        ),
      ),
    ),
  );
}

/// The banner with the logo hanging over its foot, as LinkedIn's company page.
class _BannerAndLogo extends StatelessWidget {
  const _BannerAndLogo({required this.c, required this.actions});

  final CompanyPageController c;
  final CompanyActions actions;

  @override
  Widget build(BuildContext context) {
    final p = c.profile;
    final edit = c.viewer.canEditImages;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Column(
          children: [
            CompanyBanner(
              companyId: c.companyId,
              picture: p?.banner,
              onEdit: edit ? () => actions.editImage(banner: true) : null,
              saving: c.savingImageOf(banner: true),
            ),
            const SizedBox(height: 40),
          ],
        ),
        Positioned(
          left: 16,
          bottom: 0,
          child: CompanyHeroLogo(
            name: c.name,
            logo: p?.logoUrl ?? c.seller?.supplier.logoUrl,
            onEdit: edit ? () => actions.editImage(banner: false) : null,
            saving: c.savingImageOf(banner: false),
          ),
        ),
      ],
    );
  }
}

/// The name, and the level seal with its word for Verified and up.
class _NameLine extends StatelessWidget {
  const _NameLine({required this.name, required this.level});

  final String name;
  final SupplierLevel level;

  @override
  Widget build(BuildContext context) => Wrap(
    crossAxisAlignment: WrapCrossAlignment.center,
    spacing: 6,
    runSpacing: 2,
    children: [
      // A plain Text, so the name is found and read as itself; the badge wraps under a long one.
      Text(
        name,
        key: const ValueKey('company-name'),
        style: PageText.sectionTitle.copyWith(fontSize: 19, height: 24 / 19),
      ),
      if (level.isVerified)
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(LucideIcons.badgeCheck, size: 17, color: AppColors.primary),
            const SizedBox(width: 3),
            Text(
              level.label,
              key: const ValueKey('company-level'),
              style: PageText.meta.copyWith(color: AppColors.primary),
            ),
          ],
        ),
    ],
  );
}

/// One wrapping muted line of facts, dot-separated; some are links.
class _FactsLine extends StatelessWidget {
  const _FactsLine({required this.items});

  final List<Widget> items;

  @override
  Widget build(BuildContext context) {
    final out = <Widget>[];
    for (final (i, w) in items.indexed) {
      if (i > 0) out.add(Text(' · ', style: PageText.meta));
      out.add(w);
    }
    return Wrap(crossAxisAlignment: WrapCrossAlignment.center, runSpacing: 2, children: out);
  }
}

Widget _link(String text, VoidCallback onTap, {required String keyName}) => GestureDetector(
  key: ValueKey(keyName),
  behavior: HitTestBehavior.opaque,
  onTap: onTap,
  child: Text(text, style: PageText.link.copyWith(fontSize: 11)),
);

Widget _rating(double average, int count) => Row(
  key: const ValueKey('hero-rating'),
  mainAxisSize: MainAxisSize.min,
  children: [
    StarRow(value: average, size: 12),
    const SizedBox(width: 4),
    Text('${average.toStringAsFixed(1)} ($count)', style: PageText.meta),
  ],
);

/// The buttons under a hero, wrapping on a narrow phone.
class _Buttons extends StatelessWidget {
  const _Buttons({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 12),
    child: Wrap(spacing: 8, runSpacing: 8, children: children),
  );
}

/// A pill button in the page's three weights: contained, outlined, quiet.
class PillButton extends StatelessWidget {
  const PillButton({super.key, required this.label, required this.onTap, this.icon, this.weight = PillWeight.outlined});

  final String label;
  final IconData? icon;
  final VoidCallback? onTap;
  final PillWeight weight;

  @override
  Widget build(BuildContext context) {
    final (fill, ink, side) = switch (weight) {
      PillWeight.contained => (AppColors.primary, Colors.white, BorderSide.none),
      PillWeight.outlined => (Colors.white, AppColors.primary, const BorderSide(color: AppColors.primary)),
      PillWeight.quiet => (Colors.white, AppColors.onSurfaceVariant, const BorderSide(color: AppColors.blockRule)),
    };
    final shape = StadiumBorder(side: side);
    return Material(
      color: fill,
      shape: shape,
      child: InkWell(
        customBorder: shape,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[Icon(icon, size: 15, color: ink), const SizedBox(width: 6)],
              Flexible(
                child: Text(label, style: PageText.bodyStrong.copyWith(color: ink, fontSize: 12.5)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

enum PillWeight { contained, outlined, quiet }

/// A company that hires and does not sell (`EmployerHero`).
class EmployerHero extends StatelessWidget {
  const EmployerHero({super.key, required this.c, required this.actions});

  final CompanyPageController c;
  final CompanyActions actions;

  @override
  Widget build(BuildContext context) {
    final p = c.profile;
    final v = c.viewer;
    final summary = p?.ratingSummary;
    final jobs = p?.seeded == false ? p?.jobsCount : null;
    final people = p?.seeded == false ? p?.peopleCount ?? 0 : 0;
    final place = [?p?.city, ?p?.state].join(', ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _BannerAndLogo(c: c, actions: actions),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _NameLine(name: c.name, level: p?.level ?? SupplierLevel.registered),
              const SizedBox(height: 4),
              _FactsLine(
                items: [
                  if (summary != null && summary.count > 0 && summary.average != null)
                    _rating(summary.average!, summary.count),
                  if (place.isNotEmpty)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(LucideIcons.mapPin, size: 12, color: AppColors.outline),
                        const SizedBox(width: 2),
                        Text(place, style: PageText.meta),
                      ],
                    ),
                  _link('Contact Info', actions.contact, keyName: 'contact-info'),
                  if (jobs != null) Text(jobs == 1 ? '1 open job' : '$jobs open jobs', style: PageText.meta),
                  if (people > 0)
                    _link(
                      people == 1 ? '1 person on ICR' : '$people people on ICR',
                      actions.people,
                      keyName: 'people-on-icr',
                    ),
                ],
              ),
              _Buttons(
                children: [
                  if (v.canMessage(p))
                    PillButton(
                      key: const ValueKey('company-message'),
                      label: 'Message',
                      icon: LucideIcons.send,
                      weight: PillWeight.contained,
                      onTap: () => actions.message(MessageTopic.general),
                    ),
                  if (v.isMember)
                    PillButton(
                      key: const ValueKey('company-inbox'),
                      label: 'Company Inbox',
                      icon: LucideIcons.inbox,
                      onTap: actions.inbox,
                    ),
                  JoinRequestControl(
                    state: v.joinState,
                    sending: c.joining,
                    offerLabel: 'Work Here?',
                    onAsk: actions.join,
                    onAccept: actions.acceptInvite,
                  ),
                  if (!v.isCompanyAdmin)
                    PillButton(
                      key: const ValueKey('hero-write-review'),
                      label: 'Write a Review',
                      icon: LucideIcons.pencilLine,
                      weight: PillWeight.quiet,
                      onTap: actions.review,
                    ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// The line above a seller's banner: "ICR Verified Supplier" and "Member Since Mar 2026".
class SellerTrustRow extends StatelessWidget {
  const SellerTrustRow({super.key, required this.level, this.since});

  final SupplierLevel level;
  final DateTime? since;

  @override
  Widget build(BuildContext context) {
    if (!level.isVerified && since == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
      child: Wrap(
        spacing: 10,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          if (level.isVerified)
            Container(
              key: const ValueKey('verified-supplier'),
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppColors.tertiary.withValues(alpha: 0.4)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(LucideIcons.shieldCheck, size: 13, color: AppColors.tertiary),
                  const SizedBox(width: 4),
                  Text(
                    'ICR Verified Supplier',
                    style: PageText.meta.copyWith(color: AppColors.tertiary, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
          if (since != null)
            Text('Member Since ${monthYear(since!)}', key: const ValueKey('member-since'), style: PageText.meta),
        ],
      ),
    );
  }
}

/// A company that sells (`SupplierHeroCard`): where it is and how to reach it, what it does, its facts, and the
/// buyer's actions (the owner's "Edit Listing").
class SellerHero extends StatelessWidget {
  const SellerHero({super.key, required this.c, required this.actions, required this.categoryName, this.thisYear});

  final CompanyPageController c;
  final CompanyActions actions;

  /// A category key's words (the Marketplace's lookup).
  final String Function(String key) categoryName;

  /// For the "years of experience" fact; this year when null.
  final int? thisYear;

  @override
  Widget build(BuildContext context) {
    final p = c.profile;
    final seller = c.seller;
    final s = seller?.supplier;
    final v = c.viewer;
    final owner = v.isOwner || (seller?.ownListing ?? false);
    final place = [?(p?.city ?? s?.city), ?(p?.state ?? s?.state), ?p?.country].join(', ');
    final phone = p?.phone ?? c.extras.headOffice?.phone ?? s?.phone;
    final email = p?.email;
    final website = p?.website ?? s?.website;
    final does = _whatItDoes();
    final facts = s == null ? const <String>[] : heroFactsFor(s, thisYear: thisYear ?? DateTime.now().year);
    final summary = p?.ratingSummary;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _BannerAndLogo(c: c, actions: actions),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _NameLine(name: c.name, level: s?.level ?? p?.level ?? SupplierLevel.registered),
              const SizedBox(height: 4),
              _FactsLine(
                items: [
                  if (place.isNotEmpty) Text(place, style: PageText.meta),
                  if (phone != null) _link(phone, () => actions.phone(phone), keyName: 'company-phone'),
                  if (email != null) _link(email, () => actions.email(email), keyName: 'company-email'),
                  _link('Contact Info', actions.contact, keyName: 'contact-info'),
                ],
              ),
              if (does.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(does, key: const ValueKey('what-it-does'), style: PageText.body),
              ],
            ],
          ),
        ),
        if (facts.isNotEmpty) ...[
          const SizedBox(height: 10),
          const PageRule(),
          Padding(
            key: const ValueKey('hero-facts'),
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Wrap(
              spacing: 12,
              runSpacing: 4,
              children: [
                for (final f in facts)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(LucideIcons.check, size: 13, color: AppColors.tertiary),
                      const SizedBox(width: 3),
                      Text(f, style: PageText.meta),
                    ],
                  ),
              ],
            ),
          ),
          const PageRule(),
        ],
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (summary != null && summary.count > 0 && summary.average != null) ...[
                const SizedBox(height: 6),
                _rating(summary.average!, summary.count),
              ],
              _Buttons(
                children: [
                  if (owner)
                    PillButton(
                      key: const ValueKey('edit-listing'),
                      label: 'Edit Listing',
                      icon: LucideIcons.pencil,
                      weight: PillWeight.contained,
                      onTap: actions.editListing,
                    )
                  else ...[
                    PillButton(
                      key: const ValueKey('company-enquiry'),
                      label: 'Enquiry',
                      icon: LucideIcons.messageSquareText,
                      onTap: actions.enquiry,
                    ),
                    if (website != null)
                      PillButton(
                        key: const ValueKey('website'),
                        label: 'Website',
                        icon: LucideIcons.globe,
                        weight: PillWeight.quiet,
                        onTap: () => actions.website(website),
                      ),
                    if (v.canMessage(p) && !(seller?.onTeam ?? false))
                      PillButton(
                        key: const ValueKey('company-message'),
                        label: 'Message',
                        icon: LucideIcons.send,
                        weight: PillWeight.quiet,
                        onTap: () => actions.message(MessageTopic.sales),
                      ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// The top four service categories by how many services carry them (their `category`, never the sub-category, as
  /// the website counts them), else the listing's own categories; each in words.
  String _whatItDoes() {
    final s = c.seller;
    if (s == null) return '';
    final counts = <String, int>{};
    for (final service in s.services.value ?? const []) {
      final key = service.category;
      if (key == null || key.isEmpty) continue;
      counts[key] = (counts[key] ?? 0) + 1;
    }
    final keys = counts.isNotEmpty
        ? (counts.entries.toList()..sort((a, b) => b.value.compareTo(a.value))).map((e) => e.key).take(4).toList()
        : s.supplier.categories.take(4).toList();
    return keys.map(categoryName).join(' · ');
  }
}
