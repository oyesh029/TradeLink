import 'package:flutter/material.dart';

import '../../models/trade_models.dart';
import '../../state/trade_state.dart';
import '../../widgets/glass/glass.dart';
import '../deal_cycle/10_quotation_builder_screen.dart';

/// Module 08: Traded products, one quiet row each; details in a sheet.
class ProductCatalogScreen extends StatefulWidget {
  const ProductCatalogScreen({super.key});

  @override
  State<ProductCatalogScreen> createState() => _ProductCatalogScreenState();
}

class _ProductCatalogScreenState extends State<ProductCatalogScreen> {
  String _category = 'All';
  String _query = '';

  void _openDetails(ProductModel p) {
    showGlassSheet<void>(
      context,
      title: p.productName,
      builder: (sheetContext) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InfoRow('Price', '${money(p.indicativePrice, decimals: 2)} / ${p.unit}'),
          InfoRow('HS code', p.hsCode),
          InfoRow('SKU', p.sku),
          InfoRow('Supplier', p.supplierName),
          const SizedBox(height: 20),
          GlassButton(
            label: 'Add to quotation',
            onPressed: () {
              Navigator.pop(sheetContext);
              Navigator.push(context, MaterialPageRoute(builder: (_) => const QuotationBuilderScreen()));
            },
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = TradeStateInherited.of(context);
    final categories = ['All', ...{for (final p in state.products) p.category}];
    final q = _query.toLowerCase();
    final products = state.products.where((p) {
      if (_category != 'All' && p.category != _category) return false;
      return q.isEmpty ||
          p.productName.toLowerCase().contains(q) ||
          p.hsCode.contains(q) ||
          p.supplierName.toLowerCase().contains(q);
    }).toList();

    return GlassScaffold(
      title: 'Products',
      body: ListView(
        padding: Glass.pagePadding,
        children: [
          TextField(
            onChanged: (v) => setState(() => _query = v),
            decoration: const InputDecoration(
              hintText: 'Search products or HS code',
              prefixIcon: Icon(Icons.search_rounded, size: 20),
            ),
          ),
          const SizedBox(height: 12),
          PillTabs(options: categories, selected: _category, onChanged: (v) => setState(() => _category = v)),
          const SizedBox(height: 16),
          if (products.isEmpty)
            const EmptyState(icon: Icons.inventory_2_outlined, message: 'No products found')
          else
            for (final p in products)
              GlassTile(
                icon: Icons.inventory_2_outlined,
                title: p.productName,
                subtitle: '${p.supplierName} · HS ${p.hsCode}',
                color: p.cardTint,
                trailing: Text(
                  money(p.indicativePrice, decimals: 2),
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Glass.text(context)),
                ),
                onTap: () => _openDetails(p),
              ),
        ],
      ),
    );
  }
}
