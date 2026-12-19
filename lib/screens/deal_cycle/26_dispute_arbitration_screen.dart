import 'package:flutter/material.dart';

import '../../models/trade_models.dart';
import '../../state/trade_state.dart';
import '../../theme/app_colors.dart';
import '../../widgets/glass/glass.dart';

/// Module 26: Trade disputes — frozen escrow total, list, file & settle.
class DisputeArbitrationScreen extends StatefulWidget {
  const DisputeArbitrationScreen({super.key});

  @override
  State<DisputeArbitrationScreen> createState() => _DisputeArbitrationScreenState();
}

class _DisputeArbitrationScreenState extends State<DisputeArbitrationScreen> {
  void _fileDispute() {
    final order = TextEditingController();
    final amount = TextEditingController();
    final reason = TextEditingController();
    final formKey = GlobalKey<FormState>();

    showGlassSheet<void>(
      context,
      title: 'File a dispute',
      builder: (sheetContext) => Form(
        key: formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextFormField(
              controller: order,
              decoration: const InputDecoration(labelText: 'Order number', hintText: 'ORD-5531'),
              validator: (v) => (v ?? '').trim().isEmpty ? 'Enter the order number.' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: amount,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Claim amount (USD)'),
              validator: (v) => (double.tryParse(v ?? '') ?? 0) > 0 ? null : 'Enter a valid amount.',
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: reason,
              maxLines: 3,
              decoration: const InputDecoration(labelText: 'Reason'),
              validator: (v) => (v ?? '').trim().length < 5 ? 'Describe the issue briefly.' : null,
            ),
            const SizedBox(height: 20),
            GlassButton(
              label: 'Submit claim',
              onPressed: () {
                if (!formKey.currentState!.validate()) return;
                final state = TradeStateInherited.of(context);
                final amt = double.parse(amount.text.trim());
                final now = DateTime.now().millisecondsSinceEpoch;
                state.fileDispute(TradeDisputeModel(
                  disputeId: 'disp-$now',
                  disputeCode: 'DISP-${now % 1000}',
                  orderNumber: order.text.trim(),
                  complainant: state.currentUser.fullName,
                  respondent: 'Counterparty',
                  claimAmount: amt,
                  reason: reason.text.trim(),
                  status: 'Active',
                  filedDate: 'Today',
                  escrowFrozenAmount: amt,
                  evidenceDocsCount: 0,
                ));
                Navigator.pop(sheetContext);
                showGlassToast(context, 'Claim filed · ${money(amt)} held in escrow');
              },
            ),
          ],
        ),
      ),
    );
  }

  void _openDetails(TradeDisputeModel d) {
    showGlassSheet<void>(
      context,
      title: d.disputeCode,
      builder: (sheetContext) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InfoRow('Order', d.orderNumber),
          InfoRow('Claim', money(d.claimAmount)),
          InfoRow('Respondent', d.respondent),
          InfoRow('Filed', d.filedDate),
          InfoRow('Status', d.status),
          const SizedBox(height: 8),
          Text(d.reason, style: TextStyle(fontSize: 14, height: 1.4, color: Glass.muted(context))),
          const SizedBox(height: 20),
          if (d.status != 'Resolved')
            GlassButton(
              label: 'Mark as settled',
              icon: Icons.handshake_outlined,
              onPressed: () {
                TradeStateInherited.of(context).resolveDispute(d.disputeId, 'Resolved');
                Navigator.pop(sheetContext);
                showGlassToast(context, '${d.disputeCode} settled');
              },
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final disputes = TradeStateInherited.of(context).disputes;
    final open = disputes.where((d) => d.status != 'Resolved');
    final frozen = open.fold<double>(0, (sum, d) => sum + d.escrowFrozenAmount);

    return GlassScaffold(
      title: 'Disputes',
      actions: [GlassIconButton(icon: Icons.add_rounded, tooltip: 'File dispute', onPressed: _fileDispute)],
      body: ListView(
        padding: Glass.pagePadding,
        children: [
          StatRow([
            StatTile(label: 'Open cases', value: '${open.length}', color: AppColors.alertRed),
            StatTile(label: 'Escrow held', value: compactMoney(frozen), color: AppColors.gold),
          ]),
          const SizedBox(height: 18),
          if (disputes.isEmpty)
            const EmptyState(icon: Icons.gavel_rounded, message: 'No disputes — all clear')
          else
            for (final d in disputes)
              GlassTile(
                icon: Icons.gavel_rounded,
                title: '${d.disputeCode} · ${d.orderNumber}',
                subtitle: d.reason,
                color: statusColor(d.status),
                trailing: StatusPill(d.status, color: statusColor(d.status)),
                onTap: () => _openDetails(d),
              ),
        ],
      ),
    );
  }
}
