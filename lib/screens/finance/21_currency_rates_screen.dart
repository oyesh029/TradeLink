import 'package:flutter/material.dart';

import '../../models/trade_models.dart';
import '../../state/trade_state.dart';
import '../../theme/app_colors.dart';
import '../../widgets/glass/glass.dart';

/// Module 21: FX — one converter and a clean rate list.
class CurrencyRatesScreen extends StatefulWidget {
  const CurrencyRatesScreen({super.key});

  @override
  State<CurrencyRatesScreen> createState() => _CurrencyRatesScreenState();
}

class _CurrencyRatesScreenState extends State<CurrencyRatesScreen> {
  final _amount = TextEditingController(text: '1000');
  String? _code;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final rates = TradeStateInherited.of(context).currencyRates;
    if (rates.isEmpty) {
      return const GlassScaffold(
        title: 'FX Rates',
        body: EmptyState(icon: Icons.currency_exchange_rounded, message: 'No rates available'),
      );
    }
    final selected = rates.firstWhere((r) => r.code == _code, orElse: () => rates.first);
    final usd = double.tryParse(_amount.text) ?? 0;

    return GlassScaffold(
      title: 'FX Rates',
      body: ListView(
        padding: Glass.pagePadding,
        children: [
          GlassCard(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: _amount,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(labelText: 'Amount in USD', prefixText: '\$ '),
                ),
                const SizedBox(height: 16),
                Text(
                  '${selected.symbol} ${(usd * selected.rateToUsd).toStringAsFixed(2)}',
                  style: TextStyle(fontSize: 30, fontWeight: FontWeight.w700, letterSpacing: -1, color: Glass.text(context)),
                ),
                const SizedBox(height: 2),
                Text(
                  '${selected.name} · 1 USD = ${selected.rateToUsd} ${selected.code}',
                  style: TextStyle(fontSize: 12.5, color: Glass.muted(context)),
                ),
                const SizedBox(height: 14),
                PillTabs(
                  options: [for (final r in rates) r.code],
                  selected: selected.code,
                  onChanged: (v) => setState(() => _code = v),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          const SectionHeader('Today'),
          for (final r in rates) _RateRow(rate: r, onTap: () => setState(() => _code = r.code)),
        ],
      ),
    );
  }
}

class _RateRow extends StatelessWidget {
  final CurrencyRateModel rate;
  final VoidCallback onTap;

  const _RateRow({required this.rate, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final up = rate.dailyChangePct >= 0;
    final color = up ? AppColors.successGreen : AppColors.alertRed;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: GlassCard(
        blur: false,
        radius: 18,
        onTap: onTap,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            SizedBox(
              width: 52,
              child: Text(rate.code, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Glass.text(context))),
            ),
            Expanded(child: GlassSparkline(values: rate.sparkline, color: color, height: 28)),
            const SizedBox(width: 16),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(rate.rateToUsd.toStringAsFixed(2), style: TextStyle(fontWeight: FontWeight.w600, color: Glass.text(context))),
                Text(
                  '${up ? '+' : ''}${rate.dailyChangePct.toStringAsFixed(2)}%',
                  style: TextStyle(fontSize: 12, color: color),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
