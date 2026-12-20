import 'package:flutter/material.dart';

import '../../marketplace/marketplace_models.dart';
import '../../marketplace/widgets/supplier_card.dart';
import 'page_parts.dart';

/// "Suggested Similar Suppliers": up to three cards of the first category's suppliers; nothing while it has none.
class SimilarSuppliers extends StatelessWidget {
  const SimilarSuppliers({super.key, required this.suppliers, required this.onOpen});

  final List<Supplier> suppliers;
  final void Function(Supplier supplier) onOpen;

  @override
  Widget build(BuildContext context) {
    if (suppliers.isEmpty) return const SizedBox.shrink();
    return PageSection(
      key: const ValueKey('similar-suppliers'),
      title: 'Suggested Similar Suppliers',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, s) in suppliers.take(3).indexed) ...[
            if (i > 0) const SizedBox(height: 10),
            SupplierCard(key: ValueKey('similar-${s.id}'), supplier: s, onTap: () => onOpen(s)),
          ],
        ],
      ),
    );
  }
}
