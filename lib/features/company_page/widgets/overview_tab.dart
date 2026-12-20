import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/theme/app_colors.dart';
import '../../account/account_labels.dart' show industryLabel;
import '../../marketplace/marketplace_models.dart';
import '../../marketplace/supplier_controller.dart' show SupplierTab;
import '../../marketplace/widgets/supplier_overview_tab.dart' show StatTiles;
import '../company_page_controller.dart';
import '../company_page_models.dart';
import 'company_hero.dart' show CompanyActions;
import 'page_parts.dart';
import 'reviews_tab.dart' show BuyerRecommendations, RatingSummaryBlock;
import 'similar_suppliers.dart';

/// "About {name}": the company's own description, clamped, and the year it was founded.
class _About extends StatelessWidget {
  const _About({required this.name, this.text, this.founded});

  final String name;
  final String? text;
  final int? founded;

  @override
  Widget build(BuildContext context) {
    final words = text?.trim() ?? '';
    return PageSection(
      key: const ValueKey('about'),
      title: 'About $name',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (words.isEmpty)
            Text('$name has not written a description yet.', style: PageText.body)
          else
            ClampedAbout(text: words),
          if (founded != null) ...[
            const SizedBox(height: 6),
            Text('Founded $founded', key: const ValueKey('founded'), style: PageText.meta),
          ],
        ],
      ),
    );
  }
}

/// Overview of a company that sells: the stat strip, About, the highlights, the buyers' recommendations, similar
/// suppliers, then the hubs and the support desk (the website's right rail, under the main column on a phone).
class SellerOverview extends StatelessWidget {
  const SellerOverview({super.key, required this.c, required this.actions, required this.onOpenSupplier});

  final CompanyPageController c;

  /// The Support Desk's phone, email and website open the dialler, the mail app and the site.
  final CompanyActions actions;
  final void Function(Supplier supplier) onOpenSupplier;

  @override
  Widget build(BuildContext context) {
    final seller = c.seller!;
    final s = seller.supplier;
    final p = c.profile;
    final tiles = statTilesFor(s);
    final highlights = highlightsFor(s, c.extras, industryLabel: industryLabel);
    final hubs = [...s.hubs]..sort((a, b) => (b.headOffice ? 1 : 0) - (a.headOffice ? 1 : 0));
    final head = s.headOffice;
    final website = p?.website ?? s.website;
    final reply = responseTimeWords(s.responseTime);
    // The head office's street first, as the website's desk (`SupplierContactCard`).
    final street = c.extras.headOffice?.addressLine ?? (head != null && head.headOffice ? head.address : null);
    final where = [?street, ?(head?.city ?? p?.city ?? s.city), ?(head?.state ?? p?.state ?? s.state)].join(', ');
    final phone = p?.phone ?? c.extras.headOffice?.phone ?? s.phone;
    final email = p?.email;
    final desk = <({String key, String label, String value, VoidCallback? onTap})>[
      if (reply != null) (key: 'desk-response', label: 'Response Time:', value: reply, onTap: null),
      if (where.isNotEmpty) (key: 'desk-hq', label: 'Headquarters:', value: where, onTap: null),
      if (phone != null) (key: 'desk-phone', label: 'Phone:', value: phone, onTap: () => actions.phone(phone)),
      if (email != null) (key: 'desk-email', label: 'Email:', value: email, onTap: () => actions.email(email)),
      if (website != null)
        (key: 'desk-website', label: 'Website:', value: hostOf(website), onTap: () => actions.website(website)),
    ];
    final failed = seller.hasDetail ? null : seller.detail.error;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (failed != null) ...[
          // The card drew the page; the rest of the listing could not be read.
          PageNotice(
            key: const ValueKey('listing-error'),
            icon: LucideIcons.cloudOff,
            title: 'Unable to Load This Listing',
            body: failed,
            action: 'Try Again',
            onAction: () => seller.reload(SupplierTab.overview),
          ),
          const PageRule(),
        ],
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 2),
          child: tiles.isEmpty ? Text(newListingNote, style: PageText.meta) : StatTiles(tiles: tiles),
        ),
        _About(name: c.name, text: p?.description ?? s.about, founded: p?.foundedYear ?? s.foundedYear),
        for (final h in highlights) ...[
          const PageRule(indent: 16),
          Padding(
            key: ValueKey('highlight-${h.title}'),
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(h.title, style: PageText.bodyStrong),
                const SizedBox(height: 2),
                Text(h.text, style: PageText.body),
              ],
            ),
          ),
        ],
        const PageRule(),
        BuyerRecommendations(supplier: s),
        if (c.similar.isNotEmpty) ...[const PageRule(), SimilarSuppliers(suppliers: c.similar, onOpen: onOpenSupplier)],
        if (hubs.isNotEmpty) ...[
          const PageRule(),
          PageSection(
            key: const ValueKey('operating-hubs'),
            title: 'Active Operating Hubs',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final h in hubs)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 5),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            // A hub named after its city says the city once.
                            h.city == null || h.city == h.name ? h.name : '${h.name} (${h.city})',
                            style: PageText.bodyStrong,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(h.headOffice ? 'Head Office' : (h.state ?? 'Office'), style: PageText.meta),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
        if (desk.isNotEmpty) ...[
          const PageRule(),
          PageSection(
            key: const ValueKey('support-desk'),
            title: 'Support Desk',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final row in desk)
                  LabelValue(key: ValueKey(row.key), label: row.label, value: row.value, onTap: row.onTap),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

/// Overview of a company that does not sell: its workplace rating, About, its offices.
class EmployerOverview extends StatelessWidget {
  const EmployerOverview({super.key, required this.c});

  final CompanyPageController c;

  @override
  Widget build(BuildContext context) {
    final p = c.profile;
    final summary = c.insights?.summary ?? p?.ratingSummary;
    final offices = p?.branches ?? const <CompanyOffice>[];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (summary != null && summary.count > 0) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
            child: RatingSummaryBlock(summary: summary),
          ),
          const PageRule(),
        ],
        _About(name: c.name, text: p?.description, founded: p?.foundedYear),
        if (offices.isNotEmpty) ...[
          const PageRule(),
          PageSection(
            key: const ValueKey('offices'),
            title: 'Offices',
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final o in offices)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.blockRule),
                    ),
                    child: Text(o.label, style: PageText.meta.copyWith(color: AppColors.onSurface)),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
