import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../marketplace/catalog_models.dart';
import '../../marketplace/supplier_controller.dart';
import '../../marketplace/widgets/supplier_catalog_tab.dart' show CatalogRow, ProductImage, ServiceImage;
import 'page_parts.dart';

/// "Services & Solutions" (`SupplierServices`): the first six, then "View All {n}" / "Show Fewer". A row opens the
/// service; "Enquire Service" asks for a quote (never on the company's own listing).
class ServicesTab extends StatefulWidget {
  const ServicesTab({
    super.key,
    required this.seller,
    required this.own,
    required this.onOpen,
    required this.onEnquire,
  });

  final SupplierController seller;
  final bool own;
  final void Function(CatalogService service) onOpen;
  final void Function(CatalogService service) onEnquire;

  static const initial = 6;

  @override
  State<ServicesTab> createState() => _ServicesTabState();
}

class _ServicesTabState extends State<ServicesTab> {
  bool _all = false;

  @override
  Widget build(BuildContext context) {
    final part = widget.seller.services;
    final rows = part.value ?? const <CatalogService>[];
    final shown = _all ? rows : rows.take(ServicesTab.initial).toList();
    // The heading sits on the page's 16 dp margin; the rows carry their own.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageSection(
          title: 'Services & Solutions',
          subtitle: part.loaded ? (rows.length == 1 ? '1 listed service.' : '${rows.length} listed services.') : null,
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          child: const SizedBox.shrink(),
        ),
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: _part(
            loading: part.loading && !part.loaded,
            error: part.loaded ? null : part.error,
            onRetry: () => widget.seller.reload(SupplierTab.catalog),
            empty: rows.isEmpty ? 'No services listed yet.' : null,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final s in shown)
                  CatalogRow(
                    key: ValueKey('service-${s.id}'),
                    image: ServiceImage(service: s),
                    title: s.name,
                    body: s.description,
                    meta: s.rateLabel == null ? 'Ask the supplier for scope and pricing.' : 'From ${s.rateLabel}',
                    action: 'Enquire Service',
                    onOpen: () => widget.onOpen(s),
                    onAction: widget.own ? null : () => widget.onEnquire(s),
                  ),
                if (rows.length > ServicesTab.initial)
                  Center(
                    child: TextButton(
                      key: const ValueKey('services-all'),
                      onPressed: () => setState(() => _all = !_all),
                      child: Text(_all ? 'Show Fewer' : 'View All ${rows.length}', style: PageText.link),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// The products (`SupplierProducts`): price or "Price on Request", and "Enquiry" (never on the company's own).
class ProductsTab extends StatelessWidget {
  const ProductsTab({
    super.key,
    required this.seller,
    required this.own,
    required this.onOpen,
    required this.onEnquire,
  });

  final SupplierController seller;
  final bool own;
  final void Function(CatalogProduct product) onOpen;
  final void Function(CatalogProduct product) onEnquire;

  @override
  Widget build(BuildContext context) {
    final part = seller.products;
    final rows = part.value ?? const <CatalogProduct>[];
    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 8),
      child: _part(
        loading: part.loading && !part.loaded,
        error: part.loaded ? null : part.error,
        onRetry: () => seller.reload(SupplierTab.catalog),
        empty: rows.isEmpty ? 'No products listed yet.' : null,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final p in rows)
              CatalogRow(
                key: ValueKey('product-${p.id}'),
                image: ProductImage(product: p),
                title: p.name,
                body: p.description,
                meta: [p.priceLabel ?? 'Price on Request', ?p.stock?.label].join(' • '),
                action: 'Enquiry',
                onOpen: () => onOpen(p),
                onAction: own ? null : () => onEnquire(p),
              ),
          ],
        ),
      ),
    );
  }
}

Widget _part({
  required bool loading,
  required String? error,
  required VoidCallback onRetry,
  required String? empty,
  required Widget child,
}) {
  if (loading) return const PageLoading();
  if (error != null) {
    return PageNotice(
      key: const ValueKey('tab-error'),
      icon: LucideIcons.cloudOff,
      title: 'Unable to Load This Section',
      body: error,
      action: 'Try Again',
      onAction: onRetry,
    );
  }
  if (empty != null) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
      child: Text(empty, style: PageText.body),
    );
  }
  return child;
}
