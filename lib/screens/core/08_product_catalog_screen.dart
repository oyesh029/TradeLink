import 'package:flutter/material.dart';

import '../../core/performance/debouncer.dart';
import '../../models/trade_models.dart';
import '../../state/trade_state.dart';
import '../../theme/app_colors.dart';
import '../../widgets/glass/glass.dart';
import '../../widgets/layout/responsive_layout.dart';
import '../deal_cycle/10_quotation_builder_screen.dart';

/// Module 08: Traded products catalog with debounced HS/SKU search,
/// category pills, add-product sheet, and quotation shortcut.
class ProductCatalogScreen extends StatefulWidget {
  const ProductCatalogScreen({super.key});

  @override
  State<ProductCatalogScreen> createState() => _ProductCatalogScreenState();
}

class _ProductCatalogScreenState extends State<ProductCatalogScreen> {
  final _debouncer = Debouncer(delay: const Duration(milliseconds: 220));
  String _category = 'All';
  String _query = '';

  @override
  void dispose() {
    _debouncer.dispose();
    super.dispose();
  }

  void _addProduct() {
    final name = TextEditingController();
    final hs = TextEditingController();
    final price = TextEditingController();
    final supplier = TextEditingController();
    final unit = TextEditingController(text: 'pcs');
    final formKey = GlobalKey<FormState>();
    String category = 'Electronics';

    showGlassSheet<void>(
      context,
      title: 'Add product',
      builder: (sheetCtx) => StatefulBuilder(
        builder: (sheetCtx, setSheet) => Form(
          key: formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                controller: name,
                decoration: const InputDecoration(labelText: 'Product name'),
                validator: (v) => (v ?? '').trim().length < 2 ? 'Enter a product name.' : null,
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: hs,
                      decoration: const InputDecoration(labelText: 'HS code (e.g. 9405.42)'),
                      validator: (v) => (v ?? '').trim().length < 4 ? 'Enter HS code.' : null,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFormField(
                      controller: price,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(labelText: 'Price (USD)'),
                      validator: (v) => (double.tryParse(v ?? '') ?? 0) > 0 ? null : 'Invalid price.',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: TextFormField(
                      controller: supplier,
                      decoration: const InputDecoration(labelText: 'Supplier name'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFormField(
                      controller: unit,
                      decoration: const InputDecoration(labelText: 'Unit'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              PillTabs(
                options: const ['Electronics', 'Textiles', 'Food', 'Steel', 'Chemicals'],
                selected: category,
                onChanged: (v) => setSheet(() => category = v),
              ),
              const SizedBox(height: 18),
              GlassButton(
                label: 'Save product',
                onPressed: () {
                  if (!formKey.currentState!.validate()) return;
                  final state = TradeStateInherited.of(context);
                  final now = DateTime.now().millisecondsSinceEpoch;
                  state.products.insert(
                    0,
                    ProductModel(
                      productId: 'prd-$now',
                      productName: name.text.trim(),
                      hsCode: hs.text.trim(),
                      category: category,
                      unit: unit.text.trim().isEmpty ? 'pcs' : unit.text.trim(),
                      indicativePrice: double.parse(price.text.trim()),
                      supplierName: supplier.text.trim().isEmpty ? 'Direct Supplier' : supplier.text.trim(),
                      sku: 'SKU-${now % 10000}',
                      cardTint: AppColors.tradeTeal,
                    ),
                  );
                  Navigator.pop(sheetCtx);
                  setState(() {});
                  showGlassToast(context, 'Product added');
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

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
          InfoRow('Category', p.category),
          InfoRow('Supplier', p.supplierName),
          const SizedBox(height: 20),
          GlassButton(
            label: 'Add to quotation',
            icon: Icons.request_quote_outlined,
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
          p.hsCode.toLowerCase().contains(q) ||
          p.sku.toLowerCase().contains(q) ||
          p.supplierName.toLowerCase().contains(q);
    }).toList();

    return GlassScaffold(
      title: 'Products',
      subtitle: '${state.products.length} catalog item${state.products.length == 1 ? '' : 's'}',
      actions: [
        GlassIconButton(
          icon: Icons.add_rounded,
          tooltip: 'Add product',
          onPressed: _addProduct,
        ),
      ],
      body: AdaptiveContentFrame(
        maxWidth: 960,
        child: ListView(
          padding: Glass.pagePadding,
          children: [
            TextField(
              onChanged: (v) {
                if (v.isEmpty) {
                  _debouncer.cancel();
                  setState(() => _query = '');
                } else {
                  _debouncer.run(() {
                    if (mounted) setState(() => _query = v);
                  });
                }
              },
              decoration: const InputDecoration(
                hintText: 'Search products, SKU, or HS code',
                prefixIcon: Icon(Icons.search_rounded, size: 20),
              ),
            ),
            const SizedBox(height: 12),
            if (categories.length > 1) ...[
              PillTabs(
                options: categories,
                selected: categories.contains(_category) ? _category : 'All',
                onChanged: (v) => setState(() => _category = v),
              ),
              const SizedBox(height: 16),
            ],
            if (products.isEmpty)
              EmptyState(
                icon: Icons.inventory_2_outlined,
                title: state.products.isEmpty ? 'No products yet' : 'No matching products',
                message: state.products.isEmpty
                    ? 'Add products with HS codes to quote buyers faster.'
                    : 'Try a different keyword or category.',
                actionLabel: 'Add product',
                onAction: _addProduct,
              )
            else
              for (final p in products)
                GlassTile(
                  icon: Icons.inventory_2_outlined,
                  title: p.productName,
                  subtitle: '${p.supplierName} · ${p.category}',
                  color: p.cardTint,
                  trailing: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        money(p.indicativePrice, decimals: 2),
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: Glass.text(context),
                        ),
                      ),
                      const SizedBox(height: 3),
                      StatusPill('HS ${p.hsCode}', color: AppColors.oceanBlue),
                    ],
                  ),
                  onTap: () => _openDetails(p),
                ),
          ],
        ),
      ),
    );
  }
}
