import 'package:flutter/material.dart';

import '../../state/trade_state.dart';
import '../../widgets/glass/glass.dart';

/// Module 17: Commission calculator — two inputs, one answer.
class CommissionCalculatorScreen extends StatelessWidget {
  const CommissionCalculatorScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = TradeStateInherited.of(context);

    return GlassScaffold(
      title: 'Calculator',
      body: ListView(
        padding: Glass.pagePadding,
        children: [
          GlassCard(
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Your net commission', style: TextStyle(fontSize: 13, color: Glass.muted(context))),
                const SizedBox(height: 6),
                Text(
                  money(state.calcNetCommission, decimals: 2),
                  style: TextStyle(fontSize: 36, fontWeight: FontWeight.w700, letterSpacing: -1.2, color: Glass.text(context)),
                ),
                const SizedBox(height: 12),
                InfoRow('Gross (${state.calcCommissionRate.toStringAsFixed(1)}%)', money(state.calcGrossCommission, decimals: 2)),
                InfoRow('Platform fee (10%)', '− ${money(state.calcPlatformFee, decimals: 2)}'),
              ],
            ),
          ),
          const SizedBox(height: 16),
          GlassCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Deal value · ${money(state.calcDealValue)}', style: TextStyle(fontSize: 13, color: Glass.muted(context))),
                Slider(
                  value: state.calcDealValue.clamp(1000, 500000).toDouble(),
                  min: 1000,
                  max: 500000,
                  divisions: 499,
                  onChanged: (v) => state.updateCalculator(dealValue: v.roundToDouble()),
                ),
                const SizedBox(height: 4),
                Text(
                  'Commission rate · ${state.calcCommissionRate.toStringAsFixed(1)}%',
                  style: TextStyle(fontSize: 13, color: Glass.muted(context)),
                ),
                Slider(
                  value: state.calcCommissionRate.clamp(0.5, 10).toDouble(),
                  min: 0.5,
                  max: 10,
                  divisions: 19,
                  onChanged: (v) => state.updateCalculator(rate: v),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
