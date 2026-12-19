import 'package:flutter/material.dart';

import '../../state/trade_state.dart';
import '../../theme/app_colors.dart';
import '../../widgets/glass/glass.dart';

/// Module 22: Reports — period switch, two headline figures, deal bars,
/// and a short country breakdown. Built from live state where available.
class ReportsAnalyticsScreen extends StatefulWidget {
  const ReportsAnalyticsScreen({super.key});

  @override
  State<ReportsAnalyticsScreen> createState() => _ReportsAnalyticsScreenState();
}

class _ReportsAnalyticsScreenState extends State<ReportsAnalyticsScreen> {
  String _period = 'Month';

  static const _deals = [('May', 18), ('Jun', 24), ('Jul', 22), ('Aug', 31), ('Sep', 35), ('Oct', 48)];
  static const _countries = [
    ('UAE', 0.38, AppColors.tradeTeal),
    ('China', 0.24, AppColors.oceanBlue),
    ('Germany', 0.18, AppColors.gold),
    ('Others', 0.20, Color(0xFF94A3B8)),
  ];

  @override
  Widget build(BuildContext context) {
    final state = TradeStateInherited.of(context);
    final won = state.rfqs.where((r) => r.status == 'Won').length;
    final conversion = state.rfqs.isEmpty ? 0 : (won / state.rfqs.length * 100).round();
    final gmv = state.orders.fold<double>(0, (sum, o) => sum + o.orderValue);
    final maxDeals = _deals.map((d) => d.$2).reduce((a, b) => a > b ? a : b);

    return GlassScaffold(
      title: 'Reports',
      actions: [
        GlassIconButton(
          icon: Icons.ios_share_rounded,
          tooltip: 'Export report',
          onPressed: () => showGlassToast(context, 'Report exported for $_period'),
        ),
      ],
      body: ListView(
        padding: Glass.pagePadding,
        children: [
          PillTabs(
            options: const ['Week', 'Month', 'Quarter', 'Year'],
            selected: _period,
            onChanged: (v) => setState(() => _period = v),
          ),
          const SizedBox(height: 16),
          StatRow([
            StatTile(label: 'Order volume', value: compactMoney(gmv), icon: Icons.trending_up_rounded),
            StatTile(label: 'RFQ conversion', value: '$conversion%', icon: Icons.percent_rounded, color: AppColors.oceanBlue),
          ]),
          const SizedBox(height: 18),
          const SectionHeader('Deals closed'),
          GlassCard(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 14),
            child: SizedBox(
              height: 140,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (var i = 0; i < _deals.length; i++)
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Text('${_deals[i].$2}', style: TextStyle(fontSize: 11, color: Glass.muted(context))),
                          const SizedBox(height: 4),
                          Container(
                            height: 90 * _deals[i].$2 / maxDeals,
                            width: 18,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(8),
                              color: i == _deals.length - 1
                                  ? Glass.accent(context)
                                  : Glass.accent(context).withValues(alpha: 0.25),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(_deals[i].$1, style: TextStyle(fontSize: 11.5, color: Glass.muted(context))),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),
          const SectionHeader('By country'),
          GlassCard(
            child: Column(
              children: [
                for (final (country, share, color) in _countries)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 7),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 72,
                          child: Text(country, style: TextStyle(fontSize: 13.5, color: Glass.text(context))),
                        ),
                        Expanded(child: GlassProgress(value: share, color: color)),
                        const SizedBox(width: 12),
                        SizedBox(
                          width: 36,
                          child: Text(
                            '${(share * 100).round()}%',
                            textAlign: TextAlign.right,
                            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Glass.text(context)),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
