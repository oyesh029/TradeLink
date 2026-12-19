import 'package:flutter/material.dart';

import '../../state/trade_state.dart';
import '../../theme/app_colors.dart';
import '../../widgets/glass/glass.dart';

/// Module 20: Payments & escrow — balance, release progress, method.
class PaymentsScreen extends StatelessWidget {
  const PaymentsScreen({super.key});

  static const _methods = ['Escrow Payment', 'Letter of Credit', 'Telegraphic Transfer'];

  @override
  Widget build(BuildContext context) {
    final state = TradeStateInherited.of(context);
    final released = state.escrowReleasedPct / 100;

    return GlassScaffold(
      title: 'Payments',
      body: ListView(
        padding: Glass.pagePadding,
        children: [
          GlassCard(
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Escrow balance', style: TextStyle(fontSize: 13, color: Glass.muted(context))),
                const SizedBox(height: 6),
                Text(
                  money(state.escrowBalance),
                  style: TextStyle(fontSize: 34, fontWeight: FontWeight.w700, letterSpacing: -1.1, color: Glass.text(context)),
                ),
                const SizedBox(height: 16),
                GlassProgress(value: released, color: AppColors.successGreen),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Text(
                      'Released ${state.escrowReleasedPct.toStringAsFixed(0)}%',
                      style: TextStyle(fontSize: 12.5, color: Glass.muted(context)),
                    ),
                    const Spacer(),
                    Text(
                      'Held ${state.escrowHeldPct.toStringAsFixed(0)}%',
                      style: TextStyle(fontSize: 12.5, color: Glass.muted(context)),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          const SectionHeader('Payment method'),
          GlassCard(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: RadioGroup<String>(
              groupValue: state.selectedPaymentMethod,
              onChanged: (v) {
                if (v != null) state.setPaymentMethod(v);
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
          const SizedBox(height: 20),
          if (state.escrowHeldPct > 0)
            GlassButton(
              label: 'Release next milestone',
              icon: Icons.lock_open_rounded,
              onPressed: () {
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
