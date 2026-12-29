import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/trade_models.dart';
import '../../services/csv_export.dart';
import '../../state/trade_state.dart';
import '../../theme/app_colors.dart';
import '../../widgets/glass/glass.dart';
import '../../widgets/glass/smooth_motion.dart';

/// Module 18: Earnings — month total, received vs pending, ledger rows.
class EarningsLedgerScreen extends StatefulWidget {
  const EarningsLedgerScreen({super.key});

  @override
  State<EarningsLedgerScreen> createState() => _EarningsLedgerScreenState();
}

class _EarningsLedgerScreenState extends State<EarningsLedgerScreen> {
  String _filter = 'All';

  List<double> _sparklineFrom(List<LedgerEntryModel> ledger) {
    if (ledger.isEmpty) return const <double>[0, 0, 0, 0, 0, 0];
    if (ledger.length == 1) {
      final v = ledger.first.commissionAmount;
      return <double>[0, v * 0.4, v * 0.7, v];
    }
    double running = 0;
    return [
      for (final e in ledger.reversed) running += e.commissionAmount,
    ];
  }

  @override
  Widget build(BuildContext context) {
    final state = TradeStateInherited.of(context);
    final entries = state.ledgerEntries.where((e) => _filter == 'All' || e.status == _filter).toList();
    final isFreshZero = state.ledgerEntries.isEmpty && state.totalMonthlyEarnings == 0;
    final sparkline = _sparklineFrom(state.ledgerEntries);

    return GlassScaffold(
      title: 'Earnings',
      actions: [
        GlassIconButton(
          icon: Icons.ios_share_rounded,
          tooltip: 'Export earnings',
          onPressed: () {
            HapticFeedback.selectionClick();
            exportCsv(
              context,
              title: 'Earnings',
              fileName: 'tradelink_earnings.csv',
              header: const ['Date', 'Order / invoice', 'Client', 'Commission (USD)', 'Status', 'Payment method'],
              rows: [
                for (final e in entries)
                  [e.dateText, e.orderNumber, e.clientName, e.commissionAmount, e.status, e.paymentMethod],
              ],
            );
          },
        ),
      ],
      body: ListView(
        padding: Glass.pagePadding,
        children: [
          SmoothReveal(
            child: GlassCard(
              tint: isFreshZero ? Glass.accent(context) : AppColors.successGreen,
              padding: const EdgeInsets.fromLTRB(22, 22, 22, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      Text('This month', style: TextStyle(fontSize: 13, color: Glass.muted(context))),
                      StatusPill(
                        isFreshZero ? 'Fresh account' : '+${state.monthlyGrowthPct.toStringAsFixed(1)}%',
                        color: isFreshZero ? Glass.accent(context) : AppColors.successGreen,
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  AnimatedMoneyCounter(
                    value: state.totalMonthlyEarnings,
                    style: TextStyle(
                      fontSize: 34,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -1.1,
                      color: Glass.text(context),
                    ),
                  ),
                  const SizedBox(height: 12),
                  GlassSparkline(
                    values: sparkline,
                    color: isFreshZero ? Glass.muted(context) : AppColors.successGreen,
                    height: 48,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          SmoothReveal(
            duration: const Duration(milliseconds: 390),
            child: StatRow([
              StatTile(label: 'Received', value: money(state.totalReceived), color: AppColors.successGreen),
              StatTile(label: 'Pending', value: money(state.totalPending), color: AppColors.gold),
            ]),
          ),
          const SizedBox(height: 18),
          PillTabs(
            options: const ['All', 'Paid', 'Pending'],
            selected: _filter,
            onChanged: (v) {
              HapticFeedback.selectionClick();
              setState(() => _filter = v);
            },
          ),
          const SizedBox(height: 14),
          if (entries.isEmpty)
            EmptyState(
              icon: Icons.account_balance_wallet_outlined,
              message: _filter == 'All'
                  ? 'No commission entries yet. Close a deal to start tracking earnings.'
                  : 'No $_filter ledger entries yet.',
            )
          else
            for (final e in entries)
              GlassTile(
                icon: Icons.south_west_rounded,
                title: e.clientName,
                subtitle: '${e.orderNumber} · ${e.dateText}',
                color: statusColor(e.status),
                trailing: Text(
                  money(e.commissionAmount),
                  style: TextStyle(fontWeight: FontWeight.w600, color: Glass.text(context)),
                ),
              ),
        ],
      ),
    );
  }
}
