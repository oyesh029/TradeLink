import 'package:flutter/material.dart';

import '../../models/trade_models.dart';
import '../../state/trade_state.dart';
import '../../theme/app_colors.dart';
import '../../widgets/glass/glass.dart';

/// Module 19: Invoices — totals by status, list, create, mark paid.
class InvoicesScreen extends StatefulWidget {
  const InvoicesScreen({super.key});

  @override
  State<InvoicesScreen> createState() => _InvoicesScreenState();
}

class _InvoicesScreenState extends State<InvoicesScreen> {
  String _filter = 'All';

  void _create() {
    final client = TextEditingController();
    final amount = TextEditingController();
    final formKey = GlobalKey<FormState>();

    showGlassSheet<void>(
      context,
      title: 'New invoice',
      builder: (sheetContext) => Form(
        key: formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextFormField(
              controller: client,
              decoration: const InputDecoration(labelText: 'Client'),
              validator: (v) => (v ?? '').trim().length < 2 ? 'Enter the client name.' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: amount,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'Amount (USD)'),
              validator: (v) => (double.tryParse(v ?? '') ?? 0) > 0 ? null : 'Enter a valid amount.',
            ),
            const SizedBox(height: 20),
            GlassButton(
              label: 'Create invoice',
              onPressed: () {
                if (!formKey.currentState!.validate()) return;
                final now = DateTime.now();
                final due = now.add(const Duration(days: 30));
                String fmt(DateTime d) => '${d.day}/${d.month}/${d.year}';
                TradeStateInherited.of(context).addInvoice(InvoiceModel(
                  invoiceId: 'inv-${now.millisecondsSinceEpoch}',
                  invoiceNumber: 'INV-${now.millisecondsSinceEpoch % 10000}',
                  clientName: client.text.trim(),
                  amount: double.parse(amount.text),
                  issueDate: fmt(now),
                  dueDate: fmt(due),
                  status: 'Unpaid',
                ));
                Navigator.pop(sheetContext);
                showGlassToast(context, 'Invoice created');
              },
            ),
          ],
        ),
      ),
    );
  }

  void _details(InvoiceModel inv) {
    showGlassSheet<void>(
      context,
      title: inv.invoiceNumber,
      builder: (sheetContext) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InfoRow('Client', inv.clientName),
          InfoRow('Amount', money(inv.amount, decimals: 2)),
          InfoRow('Issued', inv.issueDate),
          InfoRow('Due', inv.dueDate),
          InfoRow('Status', inv.status),
          const SizedBox(height: 20),
          if (inv.status != 'Paid')
            GlassButton(
              label: 'Mark as paid',
              icon: Icons.check_rounded,
              onPressed: () {
                TradeStateInherited.of(context).markInvoicePaid(inv.invoiceId);
                Navigator.pop(sheetContext);
              },
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final invoices = TradeStateInherited.of(context).invoices;
    double total(String s) => invoices.where((i) => i.status == s).fold(0, (sum, i) => sum + i.amount);
    final list = invoices.where((i) => _filter == 'All' || i.status == _filter).toList();

    return GlassScaffold(
      title: 'Invoices',
      actions: [GlassIconButton(icon: Icons.add_rounded, tooltip: 'New invoice', onPressed: _create)],
      body: ListView(
        padding: Glass.pagePadding,
        children: [
          StatRow([
            StatTile(label: 'Paid', value: compactMoney(total('Paid')), color: AppColors.successGreen),
            StatTile(label: 'Unpaid', value: compactMoney(total('Unpaid')), color: AppColors.gold),
            StatTile(label: 'Overdue', value: compactMoney(total('Overdue')), color: AppColors.alertRed),
          ]),
          const SizedBox(height: 18),
          PillTabs(
            options: const ['All', 'Paid', 'Unpaid', 'Overdue'],
            selected: _filter,
            onChanged: (v) => setState(() => _filter = v),
          ),
          const SizedBox(height: 14),
          if (list.isEmpty)
            const EmptyState(icon: Icons.description_outlined, message: 'No invoices')
          else
            for (final inv in list)
              GlassTile(
                icon: Icons.description_outlined,
                title: inv.clientName,
                subtitle: '${inv.invoiceNumber} · due ${inv.dueDate}',
                color: statusColor(inv.status),
                trailing: Text(
                  money(inv.amount),
                  style: TextStyle(fontWeight: FontWeight.w600, color: Glass.text(context)),
                ),
                onTap: () => _details(inv),
              ),
        ],
      ),
    );
  }
}
