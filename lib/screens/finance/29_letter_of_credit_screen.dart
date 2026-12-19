import 'package:flutter/material.dart';

import '../../models/trade_models.dart';
import '../../state/trade_state.dart';
import '../../theme/app_colors.dart';
import '../../widgets/glass/glass.dart';

/// Module 29: Letters of credit — list, discrepancies, status updates.
class LetterOfCreditScreen extends StatelessWidget {
  const LetterOfCreditScreen({super.key});

  static const _statuses = ['Active / Clean', 'Awaiting Amendment', 'Negotiated'];

  void _details(BuildContext context, LetterOfCreditModel lc) {
    showGlassSheet<void>(
      context,
      title: lc.lcNumber,
      builder: (sheetContext) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InfoRow('Amount', money(lc.amount)),
          InfoRow('Issuing bank', lc.issuingBank),
          InfoRow('Applicant', lc.applicant),
          InfoRow('Beneficiary', lc.beneficiary),
          InfoRow('Latest shipment', lc.latestShipmentDate),
          InfoRow('Expiry', lc.expiryDate),
          InfoRow('Incoterm', lc.incoterm),
          if (lc.discrepancies.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text('Discrepancies', style: TextStyle(fontWeight: FontWeight.w600, color: Glass.text(sheetContext))),
            const SizedBox(height: 6),
            for (final d in lc.discrepancies)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.error_outline_rounded, size: 16, color: AppColors.alertRed),
                    const SizedBox(width: 8),
                    Expanded(child: Text(d, style: TextStyle(fontSize: 13, color: Glass.muted(sheetContext)))),
                  ],
                ),
              ),
          ],
          const SizedBox(height: 16),
          Text('Update status', style: TextStyle(fontSize: 13, color: Glass.muted(sheetContext))),
          const SizedBox(height: 8),
          PillTabs(
            options: _statuses,
            selected: _statuses.contains(lc.status) ? lc.status : '',
            onChanged: (v) {
              TradeStateInherited.of(context).updateLcStatus(lc.lcId, v);
              Navigator.pop(sheetContext);
            },
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final lcs = TradeStateInherited.of(context).lettersOfCredit;
    final exposure = lcs.fold<double>(0, (sum, lc) => sum + lc.amount);
    final issues = lcs.where((lc) => lc.discrepancies.isNotEmpty).length;

    return GlassScaffold(
      title: 'Letters of Credit',
      body: ListView(
        padding: Glass.pagePadding,
        children: [
          StatRow([
            StatTile(label: 'Total value', value: compactMoney(exposure)),
            StatTile(label: 'With discrepancies', value: '$issues', color: AppColors.alertRed),
          ]),
          const SizedBox(height: 18),
          if (lcs.isEmpty)
            const EmptyState(icon: Icons.account_balance_outlined, message: 'No letters of credit')
          else
            for (final lc in lcs)
              GlassTile(
                icon: Icons.account_balance_outlined,
                title: lc.lcNumber,
                subtitle: '${lc.issuingBank} · ${compactMoney(lc.amount)}',
                color: statusColor(lc.status),
                trailing: StatusPill(lc.status.split(' /').first, color: statusColor(lc.status)),
                onTap: () => _details(context, lc),
              ),
        ],
      ),
    );
  }
}
