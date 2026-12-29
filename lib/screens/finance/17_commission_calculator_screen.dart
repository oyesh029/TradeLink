import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../state/trade_state.dart';
import '../../theme/app_colors.dart';
import '../../widgets/glass/glass.dart';
import '../../widgets/layout/responsive_layout.dart';

/// Module 17: Commission calculator — executive hero breakdown, preset chips,
/// live proportion bar, and responsive sliders.
class CommissionCalculatorScreen extends StatelessWidget {
  const CommissionCalculatorScreen({super.key});

  static const _presets = <double>[10000, 50000, 100000, 250000, 500000];

  @override
  Widget build(BuildContext context) {
    final state = TradeStateInherited.of(context);
    final gross = state.calcGrossCommission;
    final fee = state.calcPlatformFee;
    final net = state.calcNetCommission;
    final safeGross = gross > 0 ? gross : 1.0;
    final netFlex = (net / safeGross * 1000).round().clamp(0, 1000);
    final feeFlex = (fee / safeGross * 1000).round().clamp(0, 1000);

    return GlassScaffold(
      title: 'Calculator',
      subtitle: 'Live agent fee & margin estimator',
      actions: [
        GlassIconButton(
          icon: Icons.refresh_rounded,
          tooltip: 'Reset',
          onPressed: () {
            HapticFeedback.selectionClick();
            state.updateCalculator(dealValue: 42000, rate: 3.0);
          },
        ),
      ],
      body: AdaptiveContentFrame(
        maxWidth: 820,
        child: ListView(
          padding: Glass.pagePadding,
          children: [
            // Executive Net Commission Hero Card
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(26),
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFF06162D), Color(0xFF0B355F), Color(0xFF0E807D)],
                ),
                border: Border.all(color: const Color(0xFF5EEAD4).withValues(alpha: 0.36)),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF00D4C4).withValues(alpha: 0.18),
                    blurRadius: 28,
                    offset: const Offset(0, 12),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'YOUR NET COMMISSION',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.3,
                            color: Color(0xFF99F6E4),
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: Text(
                          '${state.calcCommissionRate.toStringAsFixed(1)}% rate',
                          style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Colors.white),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    money(net, decimals: 2),
                    style: const TextStyle(
                      fontSize: 38,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -1.3,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 16),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: SizedBox(
                      height: 9,
                      child: gross <= 0
                          ? ColoredBox(color: Colors.white.withValues(alpha: 0.16))
                          : Row(
                              children: [
                                if (netFlex > 0)
                                  Expanded(flex: netFlex, child: const ColoredBox(color: Color(0xFF2DD4BF))),
                                if (feeFlex > 0)
                                  Expanded(flex: feeFlex, child: const ColoredBox(color: AppColors.gold)),
                              ],
                            ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Gross ${money(gross, decimals: 2)}',
                          style: TextStyle(fontSize: 12.5, color: Colors.white.withValues(alpha: 0.85), fontWeight: FontWeight.w600),
                        ),
                      ),
                      Text(
                        'Fee (10%) − ${money(fee, decimals: 2)}',
                        style: const TextStyle(fontSize: 12.5, color: Color(0xFFFDE68A), fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            // Quick deal-value presets
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final preset in _presets)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(compactMoney(preset), style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                        selected: (state.calcDealValue - preset).abs() < 1,
                        onSelected: (_) {
                          HapticFeedback.selectionClick();
                          state.updateCalculator(dealValue: preset);
                        },
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            GlassCard(
              radius: 24,
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text('Deal value', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: Glass.text(context))),
                      ),
                      Text(
                        money(state.calcDealValue),
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: Glass.accent(context)),
                      ),
                    ],
                  ),
                  Slider(
                    value: state.calcDealValue.clamp(1000, 500000).toDouble(),
                    min: 1000,
                    max: 500000,
                    divisions: 499,
                    activeColor: AppColors.tradeTeal,
                    onChanged: (v) => state.updateCalculator(dealValue: v.roundToDouble()),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: Text('Commission rate', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: Glass.text(context))),
                      ),
                      Text(
                        '${state.calcCommissionRate.toStringAsFixed(1)}%',
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: Glass.accent(context)),
                      ),
                    ],
                  ),
                  Slider(
                    value: state.calcCommissionRate.clamp(0.5, 10).toDouble(),
                    min: 0.5,
                    max: 10,
                    divisions: 19,
                    activeColor: AppColors.oceanBlue,
                    onChanged: (v) => state.updateCalculator(rate: v),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            StatRow([
              StatTile(label: 'Take-home', value: gross <= 0 ? '0%' : '90%', color: AppColors.successGreen),
              StatTile(label: 'Annual (12 deals)', value: compactMoney(net * 12), color: AppColors.oceanBlue),
            ]),
          ],
        ),
      ),
    );
  }
}
