import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../state/trade_state.dart';
import '../../theme/app_colors.dart';
import '../../widgets/glass/glass.dart';
import '../../widgets/glass/smooth_motion.dart';

/// Module 20: Payments & escrow — balance, release progress, method.
class PaymentsScreen extends StatelessWidget {
  const PaymentsScreen({super.key});

  static const _methods = ['Escrow Payment', 'Letter of Credit', 'Telegraphic Transfer'];

  @override
  Widget build(BuildContext context) {
    final state = TradeStateInherited.of(context);
    final released = (state.escrowReleasedPct / 100).clamp(0.0, 1.0);
    final hasEscrow = state.escrowBalance > 0 || state.escrowHeldPct > 0 || state.escrowReleasedPct > 0;

    return GlassScaffold(
      title: 'Payments',
      body: ListView(
        padding: Glass.pagePadding,
        children: [
          SmoothReveal(
            child: GlassCard(
              tint: hasEscrow ? AppColors.successGreen : Glass.accent(context),
              padding: const EdgeInsets.all(22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      Text('Escrow balance', style: TextStyle(fontSize: 13, color: Glass.muted(context))),
                      StatusPill(
                        hasEscrow ? (state.escrowHeldPct > 0 ? 'Protected' : 'Settled') : 'Fresh account',
                        color: hasEscrow ? AppColors.successGreen : Glass.accent(context),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  AnimatedMoneyCounter(
                    value: state.escrowBalance,
                    style: TextStyle(
                      fontSize: 34,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -1.1,
                      color: Glass.text(context),
                    ),
                  ),
                  const SizedBox(height: 16),
                  GlassProgress(value: released, color: AppColors.successGreen),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Released ${state.escrowReleasedPct.toStringAsFixed(0)}%',
                          style: TextStyle(fontSize: 12.5, color: Glass.muted(context)),
                        ),
                      ),
                      Text(
                        'Held ${state.escrowHeldPct.toStringAsFixed(0)}%',
                        style: TextStyle(fontSize: 12.5, color: Glass.muted(context)),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          const SectionHeader('Payment method'),
          SmoothReveal(
            duration: const Duration(milliseconds: 390),
            child: GlassCard(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: RadioGroup<String>(
                groupValue: state.selectedPaymentMethod,
                onChanged: (v) {
                  if (v != null) {
                    HapticFeedback.selectionClick();
                    state.setPaymentMethod(v);
                  }
                },
                child: Column(
                  children: [
                    for (final m in _methods)
                      RadioListTile<String>(
                        value: m,
                        title: Text(m, style: const TextStyle(fontSize: 14.5)),
                      ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 20),
          if (!hasEscrow)
            const EmptyState(
              icon: Icons.account_balance_outlined,
              message: 'No active escrow funds yet. Confirm an order to fund escrow milestones.',
            )
          else if (state.escrowHeldPct > 0)
            GlassButton(
              label: 'Release next milestone',
              icon: Icons.lock_open_rounded,
              onPressed: () {
                HapticFeedback.mediumImpact();
                state.releaseEscrowMilestone();
                showGlassToast(context, 'Escrow milestone released');
              },
            )
          else
            const Center(child: StatusPill('All funds released', color: AppColors.successGreen)),
        ],
      ),
    );
  }
}
