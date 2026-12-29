import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/trade_models.dart';
import '../../state/trade_state.dart';
import '../../theme/app_colors.dart';
import '../../widgets/glass/glass.dart';
import '../../widgets/layout/responsive_layout.dart';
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
      body: AdaptiveContentFrame(
        maxWidth: 920,
        child: ListView(
          padding: Glass.pagePadding,
          children: [
            Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(26),
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFF06162D), Color(0xFF0B355F), Color(0xFF0E807D)],
                ),
                border: Border.all(color: const Color(0xFF5EEAD4).withValues(alpha: 0.34)),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF0B2545).withValues(alpha: 0.28),
                    blurRadius: 26,
                    offset: const Offset(0, 12),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'GRAND TOTAL',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.3,
                            color: Color(0xFF99F6E4),
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
                        ),
                        child: Text(
                          quote.incoterm,
                          style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Colors.white),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    money(quote.grandTotal, decimals: 2),
                    style: const TextStyle(
                      fontSize: 34,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -1.1,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 14,
                    runSpacing: 6,
                    children: [
                      Text('Subtotal ${money(quote.subtotal, decimals: 2)}', style: TextStyle(fontSize: 12, color: Colors.white.withValues(alpha: 0.82))),
                      Text('Freight ${money(quote.freightInsurance, decimals: 2)}', style: TextStyle(fontSize: 12, color: Colors.white.withValues(alpha: 0.82))),
                      Text('Fee (${quote.commissionRatePct.toStringAsFixed(1)}%) ${money(quote.commissionAmount, decimals: 2)}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF5EEAD4))),
                    ],
                  ),
                  const SizedBox(height: 8),
                  SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                      activeTrackColor: const Color(0xFF2DD4BF),
                      inactiveTrackColor: Colors.white24,
                      thumbColor: Colors.white,
                    ),
                    child: Slider(
                      value: quote.commissionRatePct.clamp(1, 10).toDouble(),
                      min: 1,
                      max: 10,
                      divisions: 18,
                      onChanged: state.updateQuotationCommission,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            SectionHeader('Items (${quote.items.length})', actionLabel: 'Add', onAction: () => _addItem(quote)),
            if (quote.items.isEmpty)
              EmptyState(
                icon: Icons.list_alt_rounded,
                title: 'No line items yet',
                message: 'Add products to build a ready-to-send buyer quotation.',
                actionLabel: 'Add item',
                onAction: () => _addItem(quote),
              )
            else
              for (var i = 0; i < quote.items.length; i++)
                Dismissible(
                  key: ValueKey('${quote.items[i].title}-$i'),
                  direction: DismissDirection.endToStart,
                  background: Container(
                    alignment: Alignment.centerRight,
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.only(right: 20),
                    decoration: BoxDecoration(
                      color: AppColors.alertRed.withValues(alpha: 0.85),
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: const Icon(Icons.delete_outline_rounded, color: Colors.white),
                  ),
                  onDismissed: (_) {
                    HapticFeedback.mediumImpact();
                    state.removeQuotationItem(i);
                  },
                  child: GlassTile(
                    icon: Icons.inventory_2_outlined,
                    title: quote.items[i].title,
                    subtitle: '${quote.items[i].quantity} × ${money(quote.items[i].unitPrice, decimals: 2)}',
                    trailing: Text(
                      money(quote.items[i].lineTotal),
                      style: TextStyle(fontWeight: FontWeight.w700, color: Glass.text(context)),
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
      ),
    );
  }
}
