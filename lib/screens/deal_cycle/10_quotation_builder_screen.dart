import 'package:flutter/material.dart';

import '../../models/trade_models.dart';
import '../../state/trade_state.dart';
import '../../theme/app_colors.dart';
import '../../widgets/glass/glass.dart';
import '11_negotiation_chat_screen.dart';

/// Module 10: Quotation builder — total up top, line items, one slider,
/// one send button.
class QuotationBuilderScreen extends StatefulWidget {
  const QuotationBuilderScreen({super.key});

  @override
  State<QuotationBuilderScreen> createState() => _QuotationBuilderScreenState();
}

class _QuotationBuilderScreenState extends State<QuotationBuilderScreen> {
  void _addItem(QuotationModel quote) {
    final title = TextEditingController();
    final qty = TextEditingController(text: '1000');
    final price = TextEditingController(text: '1.00');
    final formKey = GlobalKey<FormState>();

    showGlassSheet<void>(
      context,
      title: 'Add line item',
      builder: (sheetContext) => Form(
        key: formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextFormField(
              controller: title,
              decoration: const InputDecoration(labelText: 'Product'),
              validator: (v) => (v ?? '').trim().length < 2 ? 'Enter a product name.' : null,
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: qty,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Quantity'),
                    validator: (v) => (int.tryParse(v ?? '') ?? 0) > 0 ? null : 'Invalid',
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: price,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(labelText: 'Unit price (USD)'),
                    validator: (v) => (double.tryParse(v ?? '') ?? 0) > 0 ? null : 'Invalid',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            GlassButton(
              label: 'Add item',
              onPressed: () {
                if (!formKey.currentState!.validate()) return;
                TradeStateInherited.of(context).addQuotationItem(QuotationItem(
                  title: title.text.trim(),
                  quantity: int.parse(qty.text),
                  unitPrice: double.parse(price.text),
                ));
                Navigator.pop(sheetContext);
              },
            ),
          ],
        ),
      ),
    );
  }

  void _send(QuotationModel quote) {
    showGlassToast(context, '${quote.quotationNumber} sent to ${quote.clientName}');
    Navigator.push(context, MaterialPageRoute(builder: (_) => const NegotiationChatScreen()));
  }

  @override
  Widget build(BuildContext context) {
    final state = TradeStateInherited.of(context);
    final quote = state.currentQuotation;

    return GlassScaffold(
      title: 'Quotation',
      subtitle: '${quote.quotationNumber} · ${quote.clientName}',
      body: ListView(
        padding: Glass.pagePadding,
        children: [
          GlassCard(
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text('Grand total', style: TextStyle(fontSize: 13, color: Glass.muted(context))),
                    const Spacer(),
                    StatusPill(quote.incoterm, color: AppColors.oceanBlue),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  money(quote.grandTotal, decimals: 2),
                  style: TextStyle(
                    fontSize: 32,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -1,
                    color: Glass.text(context),
                  ),
                ),
                const SizedBox(height: 12),
                InfoRow('Subtotal', money(quote.subtotal, decimals: 2)),
                InfoRow('Freight & insurance', money(quote.freightInsurance, decimals: 2)),
                InfoRow(
                  'Commission (${quote.commissionRatePct.toStringAsFixed(1)}%)',
                  money(quote.commissionAmount, decimals: 2),
                ),
                Slider(
                  value: quote.commissionRatePct.clamp(1, 10).toDouble(),
                  min: 1,
                  max: 10,
                  divisions: 18,
                  onChanged: state.updateQuotationCommission,
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          SectionHeader('Items', actionLabel: 'Add', onAction: () => _addItem(quote)),
          if (quote.items.isEmpty)
            const EmptyState(icon: Icons.list_alt_rounded, message: 'No items yet')
          else
            for (var i = 0; i < quote.items.length; i++)
              Dismissible(
                key: ValueKey('${quote.items[i].title}-$i'),
                direction: DismissDirection.endToStart,
                onDismissed: (_) => state.removeQuotationItem(i),
                child: GlassTile(
                  icon: Icons.inventory_2_outlined,
                  title: quote.items[i].title,
                  subtitle: '${quote.items[i].quantity} × ${money(quote.items[i].unitPrice, decimals: 2)}',
                  trailing: Text(
                    money(quote.items[i].lineTotal),
                    style: TextStyle(fontWeight: FontWeight.w600, color: Glass.text(context)),
                  ),
                ),
              ),
          const SizedBox(height: 16),
          GlassButton(
            label: 'Send quotation',
            icon: Icons.send_rounded,
            onPressed: quote.items.isEmpty ? null : () => _send(quote),
          ),
        ],
      ),
    );
  }
}
