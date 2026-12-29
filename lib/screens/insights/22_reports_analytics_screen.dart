import 'package:flutter/material.dart';

import '../../state/trade_state.dart';
import '../../theme/app_colors.dart';
import '../../widgets/glass/glass.dart';
import '../../widgets/glass/hover_fx.dart';
import '../../widgets/layout/responsive_layout.dart';

/// Module 22: Reports — period switch, live KPI summary, animated gradient
/// deal chart, and country breakdown. Built from live state where available.
class ReportsAnalyticsScreen extends StatefulWidget {
  const ReportsAnalyticsScreen({super.key});

  @override
  State<ReportsAnalyticsScreen> createState() => _ReportsAnalyticsScreenState();
}

class _ReportsAnalyticsScreenState extends State<ReportsAnalyticsScreen> {
  String _period = 'Month';

  static const _seriesByPeriod = <String, List<(String, int)>>{
    'Week': [('Mon', 5), ('Tue', 8), ('Wed', 6), ('Thu', 11), ('Fri', 14), ('Sat', 9)],
    'Month': [('May', 18), ('Jun', 24), ('Jul', 22), ('Aug', 31), ('Sep', 35), ('Oct', 48)],
    'Quarter': [('Q1 \'25', 52), ('Q2 \'25', 68), ('Q3 \'25', 74), ('Q4 \'25', 89), ('Q1 \'26', 96), ('Q2 \'26', 112)],
    'Year': [('2021', 120), ('2022', 165), ('2023', 210), ('2024', 268), ('2025', 314), ('2026', 382)],
  };

  static const _countries = [
    ('UAE', 0.38, AppColors.tradeTeal, 'Dubai / Jebel Ali'),
    ('China', 0.24, AppColors.oceanBlue, 'Shanghai / Ningbo'),
    ('Germany', 0.18, AppColors.gold, 'Hamburg'),
    ('Others', 0.20, Color(0xFF94A3B8), 'EU & APAC corridors'),
  ];

  @override
  Widget build(BuildContext context) {
    final state = TradeStateInherited.of(context);
    final won = state.rfqs.where((r) => r.status == 'Won').length;
    final conversion = state.rfqs.isEmpty ? 0 : (won / state.rfqs.length * 100).round();
    final gmv = state.orders.fold<double>(0, (sum, o) => sum + o.orderValue);
    final hasActivity = state.orders.isNotEmpty || state.ledgerEntries.isNotEmpty;
    final isDemo = TradeState.isDemoAccount(state.currentUser);
    final deals = hasActivity
        ? (isDemo
            ? _seriesByPeriod[_period]!
            : [
                ('Now', state.orders.length),
                ('Won', won),
                ('Open', state.orders.where((o) => o.status != 'Delivered').length),
                ('Paid', state.invoices.where((i) => i.status == 'Paid').length),
              ])
        : const [('-', 0), ('-', 0), ('-', 0), ('-', 0), ('-', 0), ('-', 0)];
    final totalDeals = hasActivity
        ? (isDemo ? deals.fold<int>(0, (sum, d) => sum + d.$2) : state.orders.length)
        : 0;
    final rawMax = deals.map((d) => d.$2).reduce((a, b) => a > b ? a : b);
    final maxDeals = rawMax <= 0 ? 1 : rawMax;
    final isWide = MediaQuery.sizeOf(context).width >= 920;
    final reducedMotion = MediaQuery.disableAnimationsOf(context);

    final countries = hasActivity
        ? (isDemo
            ? _countries
            : [
                for (final c in state.clients.take(4))
                  (
                    c.country.split(',').last.trim(),
                    state.clients.isEmpty ? 0.0 : 1.0 / state.clients.take(4).length,
                    AppColors.tradeTeal,
                    c.companyName,
                  ),
              ])
        : const <(String, double, Color, String)>[];

    final chartCard = GlassCard(
      radius: 24,
      padding: const EdgeInsets.fromLTRB(18, 20, 18, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Deals closed · $_period',
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Glass.text(context)),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      hasActivity
                          ? '$totalDeals total transactions'
                          : 'No closed deals yet — create your first order to unlock trends',
                      style: TextStyle(fontSize: 12.5, color: Glass.muted(context)),
                    ),
                  ],
                ),
              ),
              StatusPill(hasActivity ? 'Peak $rawMax' : 'Zero', color: hasActivity ? AppColors.tradeTeal : Glass.muted(context)),
            ],
          ),
          const SizedBox(height: 20),
          SizedBox(
            height: 176,
            child: Stack(
              children: [
                Positioned.fill(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      for (var g = 0; g < 4; g++)
                        Divider(
                          height: 1,
                          color: Glass.muted(context).withValues(alpha: 0.14),
                        ),
                      const SizedBox(height: 22),
                    ],
                  ),
                ),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    for (var i = 0; i < deals.length; i++)
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            Container(
                              padding: EdgeInsets.symmetric(
                                horizontal: deals[i].$2 == maxDeals ? 6 : 2,
                                vertical: 2,
                              ),
                              decoration: deals[i].$2 == maxDeals
                                  ? BoxDecoration(
                                      color: AppColors.tradeTeal.withValues(alpha: 0.16),
                                      borderRadius: BorderRadius.circular(8),
                                    )
                                  : null,
                              child: Text(
                                '${deals[i].$2}',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: deals[i].$2 == maxDeals ? FontWeight.w800 : FontWeight.w600,
                                  color: deals[i].$2 == maxDeals ? AppColors.tradeTeal : Glass.muted(context),
                                ),
                              ),
                            ),
                            const SizedBox(height: 6),
                            AnimatedContainer(
                              duration: reducedMotion ? Duration.zero : const Duration(milliseconds: 360),
                              curve: Curves.easeOutCubic,
                              height: 112 * deals[i].$2 / maxDeals,
                              width: 24,
                              decoration: BoxDecoration(
                                borderRadius: const BorderRadius.vertical(
                                  top: Radius.circular(10),
                                  bottom: Radius.circular(4),
                                ),
                                gradient: deals[i].$2 == maxDeals
                                    ? const LinearGradient(
                                        begin: Alignment.bottomCenter,
                                        end: Alignment.topCenter,
                                        colors: [AppColors.oceanBlue, AppColors.tradeTeal],
                                      )
                                    : LinearGradient(
                                        begin: Alignment.bottomCenter,
                                        end: Alignment.topCenter,
                                        colors: [
                                          Glass.accent(context).withValues(alpha: 0.18),
                                          Glass.accent(context).withValues(alpha: 0.42),
                                        ],
                                      ),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              deals[i].$1,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: deals[i].$2 == maxDeals ? Glass.text(context) : Glass.muted(context),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );

    final countryCard = GlassCard(
      radius: 24,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Volume by corridor',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Glass.text(context)),
          ),
          const SizedBox(height: 4),
          Text(
            'Top trade lanes across active orders',
            style: TextStyle(fontSize: 12.5, color: Glass.muted(context)),
          ),
          const SizedBox(height: 16),
          if (countries.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: EmptyState(
                icon: Icons.public_outlined,
                message: 'No trade lanes yet. Add clients or orders to see your corridor share.',
              ),
            )
          else
            for (final (country, share, color, ports) in countries)
              HoverLift(
              lift: -1,
              scale: 1.005,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '$country · $ports',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              color: Glass.text(context),
                            ),
                          ),
                        ),
                        Text(
                          '${(share * 100).round()}%',
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: color),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    GlassProgress(value: share, color: color),
                  ],
                ),
              ),
            ),
        ],
      ),
    );

    return GlassScaffold(
      title: 'Reports',
      actions: [
        GlassIconButton(
          icon: Icons.ios_share_rounded,
          tooltip: 'Export report',
          onPressed: () => showGlassToast(context, 'Report exported for $_period'),
        ),
      ],
      body: AdaptiveContentFrame(
        maxWidth: 1080,
        child: ListView(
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
              StatTile(label: 'Closed ($_period)', value: '$totalDeals', icon: Icons.check_circle_outline_rounded, color: AppColors.successGreen),
            ]),
            const SizedBox(height: 18),
            if (isWide)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 11, child: chartCard),
                  const SizedBox(width: 20),
                  Expanded(flex: 9, child: countryCard),
                ],
              )
            else ...[
              const SectionHeader('Deals closed'),
              chartCard,
              const SizedBox(height: 18),
              const SectionHeader('By country'),
              countryCard,
            ],
          ],
        ),
      ),
    );
  }
}
