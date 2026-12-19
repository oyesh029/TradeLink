import 'package:flutter/material.dart';

import '../../state/trade_state.dart';
import '../../theme/app_colors.dart';
import '../../widgets/glass/glass.dart';

/// Module 18: Earnings — month total, received vs pending, ledger rows.
class EarningsLedgerScreen extends StatefulWidget {
  const EarningsLedgerScreen({super.key});

  @override
  State<EarningsLedgerScreen> createState() => _EarningsLedgerScreenState();
}

class _EarningsLedgerScreenState extends State<EarningsLedgerScreen> {
  String _filter = 'All';

  @override
  Widget build(BuildContext context) {
    final state = TradeStateInherited.of(context);
    final entries = state.ledgerEntries.where((e) => _filter == 'All' || e.status == _filter).toList();

    return GlassScaffold(
      title: 'Earnings',
      body: ListView(
        padding: Glass.pagePadding,
        children: [
          GlassCard(
            padding: const EdgeInsets.fromLTRB(22, 22, 22, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text('This month', style: TextStyle(fontSize: 13, color: Glass.muted(context))),
                    const Spacer(),
                    StatusPill('+${state.monthlyGrowthPct.toStringAsFixed(1)}%', color: AppColors.successGreen),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  money(state.totalMonthlyEarnings),
                  style: TextStyle(fontSize: 34, fontWeight: FontWeight.w700, letterSpacing: -1.1, color: Glass.text(context)),
                ),
                const SizedBox(height: 12),
                const GlassSparkline(values: <double>[6200, 8100, 7400, 9800, 10800, 12430], height: 48),
              ],
            ),
          ),
          const SizedBox(height: 12),
          StatRow([
            StatTile(label: 'Received', value: money(state.totalReceived), color: AppColors.successGreen),
            StatTile(label: 'Pending', value: money(state.totalPending), color: AppColors.gold),
          ]),
          const SizedBox(height: 18),
          PillTabs(options: const ['All', 'Paid', 'Pending'], selected: _filter, onChanged: (v) => setState(() => _filter = v)),
          const SizedBox(height: 14),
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
