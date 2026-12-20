import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/theme/app_colors.dart';
import '../../marketplace/marketplace_links.dart' show websiteUri;
import '../company_links.dart';
import '../company_page_models.dart';
import 'page_parts.dart';

/// One row of "Contact Info": an icon, a bold label and its value; a link when it opens something.
typedef ContactRow = ({IconData icon, String label, String value, Uri? opens, String key});

/// The rows of "Contact Info" (`CompanyContactDialog`), each left out when it has nothing: the page on ICR, the
/// website, the head office (street, city, state and country), its phone, the year founded and when the company
/// joined ICR (its own date; the listing's only while the company's is not known).
List<ContactRow> contactRowsFor(CompanyProfile p, VendorExtras extras) {
  final head = extras.headOffice;
  final office = p.headOffice;
  final where = [
    ?head?.addressLine,
    ?(head?.city ?? office?.city ?? p.city),
    ?(head?.state ?? office?.state ?? p.state),
    ?p.country,
  ].join(', ');
  final phone = head?.phone;
  final site = websiteUri(p.website);
  final since = p.createdAt ?? extras.createdAt;
  return [
    (
      icon: LucideIcons.building2,
      label: '${p.name} on ICR',
      value: companyPageUri(p.id).toString().replaceFirst(RegExp(r'^https?://'), ''),
      opens: companyPageUri(p.id),
      key: 'contact-page',
    ),
    if (site != null && p.website != null)
      (icon: LucideIcons.globe, label: 'Website', value: hostOf(p.website!), opens: site, key: 'contact-website'),
    if (where.isNotEmpty)
      (icon: LucideIcons.mapPin, label: 'Headquarters', value: where, opens: null, key: 'contact-hq'),
    if (phone != null)
      (
        icon: LucideIcons.phone,
        label: 'Phone',
        value: phone,
        opens: Uri(scheme: 'tel', path: phone.replaceAll(RegExp(r'[^0-9+]'), '')),
        key: 'contact-phone',
      ),
    if (p.foundedYear != null)
      (icon: LucideIcons.flag, label: 'Founded', value: '${p.foundedYear}', opens: null, key: 'contact-founded'),
    if (since != null)
      (
        icon: LucideIcons.calendar,
        label: 'On ICR Since',
        value: monthDayYear(since),
        opens: null,
        key: 'contact-since',
      ),
  ];
}

Future<void> showContactInfoSheet(
  BuildContext context, {
  required List<ContactRow> rows,
  required void Function(Uri uri) onOpen,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  backgroundColor: Colors.white,
  shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
  builder: (sheet) => SafeArea(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 8, 16),
      child: Column(
        key: const ValueKey('contact-sheet'),
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text('Contact Info', style: PageText.sectionTitle.copyWith(fontSize: 17))),
              IconButton(
                tooltip: 'Close',
                onPressed: () => Navigator.of(sheet).pop(),
                icon: const Icon(Icons.close_rounded, color: AppColors.onSurfaceVariant),
              ),
            ],
          ),
          const SizedBox(height: 4),
          for (final r in rows)
            InkWell(
              key: ValueKey(r.key),
              onTap: r.opens == null
                  ? null
                  : () {
                      Navigator.of(sheet).pop();
                      onOpen(r.opens!);
                    },
              child: Padding(
                padding: const EdgeInsets.fromLTRB(0, 10, 12, 10),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(r.icon, size: 18, color: AppColors.onSurfaceVariant),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(r.label, style: PageText.bodyStrong),
                          const SizedBox(height: 1),
                          Text(r.value, style: r.opens == null ? PageText.body : PageText.link),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    ),
  ),
);
