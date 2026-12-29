import 'package:flutter/material.dart';

import '../../models/trade_models.dart';
import '../../services/csv_export.dart';
import '../../state/trade_state.dart';
import '../../theme/app_colors.dart';
import '../../widgets/glass/glass.dart';
import '../../widgets/glass/hover_fx.dart';
import '../../widgets/layout/responsive_layout.dart';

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
    final paid = total('Paid');
    final unpaid = total('Unpaid');
    final overdue = total('Overdue');
    final grandTotal = paid + unpaid + overdue;
    final list = invoices.where((i) => _filter == 'All' || i.status == _filter).toList();

    return GlassScaffold(
      title: 'Invoices',
      actions: [
        GlassIconButton(
          icon: Icons.ios_share_rounded,
          tooltip: 'Export invoices',
          onPressed: () => exportCsv(
            context,
            title: 'Invoices',
            fileName: 'tradelink_invoices.csv',
            header: const ['Invoice', 'Client', 'Amount (USD)', 'Issued', 'Due', 'Status'],
            rows: [for (final i in list) [i.invoiceNumber, i.clientName, i.amount, i.issueDate, i.dueDate, i.status]],
          ),
        ),
        GlassIconButton(icon: Icons.add_rounded, tooltip: 'New invoice', onPressed: _create),
      ],
      body: AdaptiveContentFrame(
        maxWidth: 960,
        child: ListView(
          padding: Glass.pagePadding,
          children: [
            _ReceivableHeroCard(
              paid: paid,
              unpaid: unpaid,
              overdue: overdue,
              grandTotal: grandTotal,
              invoiceCount: invoices.length,
            ),
            const SizedBox(height: 16),
            StatRow([
              StatTile(label: 'Paid', value: compactMoney(paid), color: AppColors.successGreen),
              StatTile(label: 'Unpaid', value: compactMoney(unpaid), color: AppColors.gold),
              StatTile(label: 'Overdue', value: compactMoney(overdue), color: AppColors.alertRed),
            ]),
            const SizedBox(height: 18),
            PillTabs(
              options: const ['All', 'Paid', 'Unpaid', 'Overdue'],
              selected: _filter,
              onChanged: (v) => setState(() => _filter = v),
            ),
            const SizedBox(height: 14),
            if (list.isEmpty)
              EmptyState(
                icon: Icons.description_outlined,
                title: _filter == 'All' ? 'No invoices yet' : 'No $_filter invoices',
                message: _filter == 'All'
                    ? 'Create your first commercial invoice to track receivables.'
                    : 'Switch filter or issue a new invoice for your clients.',
                actionLabel: 'Create invoice',
                onAction: _create,
              )
            else
              for (final inv in list)
                HoverLift(
                  lift: -1.5,
                  scale: 1.005,
                  child: GlassTile(
                    icon: Icons.description_outlined,
                    title: inv.clientName,
                    subtitle: '${inv.invoiceNumber} · due ${inv.dueDate}',
                    color: statusColor(inv.status),
                    trailing: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          money(inv.amount),
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                            color: Glass.text(context),
                          ),
                        ),
                        const SizedBox(height: 4),
                        StatusPill(inv.status, color: statusColor(inv.status)),
                      ],
                    ),
                    onTap: () => _details(inv),
                  ),
                ),
          ],
        ),
      ),
    );
  }
}

class _ReceivableHeroCard extends StatelessWidget {
  const _ReceivableHeroCard({
    required this.paid,
    required this.unpaid,
    required this.overdue,
    required this.grandTotal,
    required this.invoiceCount,
  });

  final double paid;
  final double unpaid;
  final double overdue;
  final double grandTotal;
  final int invoiceCount;

  @override
  Widget build(BuildContext context) {
    final safeTotal = grandTotal > 0 ? grandTotal : 1.0;
    final collectedPct = grandTotal > 0 ? (paid / safeTotal * 100).round() : 0;
    final paidFlex = (paid / safeTotal * 1000).round();
    final unpaidFlex = (unpaid / safeTotal * 1000).round();
    final overdueFlex = (overdue / safeTotal * 1000).round();

    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF0B1F3A), Color(0xFF103A63), Color(0xFF0E7C7B)],
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0B2545).withValues(alpha: 0.25),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 6,
            children: [
              const Text(
                'RECEIVABLE LEDGER',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.3,
                  color: Color(0xFF99F6E4),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
                ),
                child: Text(
                  '$invoiceCount invoices · $collectedPct% collected',
                  style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: Colors.white),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            money(grandTotal),
            style: const TextStyle(
              fontSize: 32,
              fontWeight: FontWeight.w800,
              letterSpacing: -1,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 16),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: SizedBox(
              height: 10,
              child: grandTotal <= 0
                  ? ColoredBox(color: Colors.white.withValues(alpha: 0.18))
                  : Row(
                      children: [
                        if (paidFlex > 0)
                          Expanded(flex: paidFlex, child: const ColoredBox(color: AppColors.successGreen)),
                        if (unpaidFlex > 0)
                          Expanded(flex: unpaidFlex, child: const ColoredBox(color: AppColors.gold)),
                        if (overdueFlex > 0)
                          Expanded(flex: overdueFlex, child: const ColoredBox(color: AppColors.alertRed)),
                      ],
                    ),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 16,
            runSpacing: 6,
            children: [
              _LegendDot('Paid', AppColors.successGreen, compactMoney(paid)),
              _LegendDot('Unpaid', AppColors.gold, compactMoney(unpaid)),
              _LegendDot('Overdue', AppColors.alertRed, compactMoney(overdue)),
            ],
          ),
        ],
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot(this.label, this.color, this.value);

  final String label;
  final Color color;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(
          '$label · $value',
          style: TextStyle(fontSize: 12, color: Colors.white.withValues(alpha: 0.88), fontWeight: FontWeight.w500),
        ),
      ],
    );
  }
}
