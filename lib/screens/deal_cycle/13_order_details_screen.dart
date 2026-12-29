import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/trade_models.dart';
import '../../state/trade_state.dart';
import '../../theme/app_colors.dart';
import '../../widgets/glass/glass.dart';
import '../../widgets/glass/smooth_motion.dart';
import '../logistics/14_shipment_tracking_screen.dart';

/// Module 13: One order — value, progress and a clean milestone timeline.
class OrderDetailsScreen extends StatelessWidget {
  final TradeOrderModel order;

  const OrderDetailsScreen({super.key, required this.order});

  @override
  Widget build(BuildContext context) {
    final state = TradeStateInherited.of(context);
    // Always render the latest copy (it may have been refreshed from the cloud).
    final order = state.orders.firstWhere((o) => o.orderId == this.order.orderId, orElse: () => this.order);
    final done = order.milestones.where((m) => m.isCompleted).length;

    return GlassScaffold(
      title: order.orderNumber,
      subtitle: order.productSummary,
      actions: [
        GlassIconButton(
          icon: Icons.directions_boat_outlined,
          tooltip: 'Track shipment',
          onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ShipmentTrackingScreen())),
        ),
      ],
      body: ListView(
        padding: Glass.pagePadding,
        children: [
          SmoothReveal(
            child: GlassCard(
              tint: statusColor(order.status),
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
                      Text('Order value', style: TextStyle(fontSize: 13, color: Glass.muted(context))),
                      StatusPill(order.status, color: statusColor(order.status)),
                    ],
                  ),
                  const SizedBox(height: 6),
                  AnimatedMoneyCounter(
                    value: order.orderValue,
                    style: TextStyle(
                      fontSize: 32,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -1,
                      color: Glass.text(context),
                    ),
                  ),
                  const SizedBox(height: 14),
                  GlassProgress(value: (order.progressPct / 100).clamp(0.0, 1.0)),
                  const SizedBox(height: 8),
                  Text(
                    '$done of ${order.milestones.length} milestones · ${order.progressPct}%',
                    style: TextStyle(fontSize: 12.5, color: Glass.muted(context)),
                  ),
                  const SizedBox(height: 10),
                  InfoRow('Buyer', order.buyerName),
                  InfoRow('Seller', order.sellerName),
                  InfoRow('Commission', money(order.agentCommission)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          const SectionHeader('Milestones'),
          SmoothReveal(
            duration: const Duration(milliseconds: 390),
            child: GlassCard(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 6),
              child: Column(
                children: [
                  for (var i = 0; i < order.milestones.length; i++)
                    _MilestoneRow(milestone: order.milestones[i], isLast: i == order.milestones.length - 1),
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),
          if (order.progressPct < 100)
            GlassButton(
              label: 'Complete next milestone',
              icon: Icons.check_rounded,
              onPressed: () {
                HapticFeedback.mediumImpact();
                state.advanceOrderMilestone(order.orderId);
                showGlassToast(context, 'Order milestone completed');
              },
            ),
        ],
      ),
    );
  }
}

class _MilestoneRow extends StatelessWidget {
  final OrderMilestone milestone;
  final bool isLast;

  const _MilestoneRow({required this.milestone, required this.isLast});

  @override
  Widget build(BuildContext context) {
    final color = milestone.isCompleted ? AppColors.successGreen : Glass.muted(context).withValues(alpha: 0.5);
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Column(
            children: [
              Icon(
                milestone.isCompleted ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                size: 20,
                color: color,
              ),
              if (!isLast)
                Expanded(child: Container(width: 1.5, margin: const EdgeInsets.symmetric(vertical: 2), color: color)),
            ],
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    milestone.title,
                    style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: Glass.text(context)),
                  ),
                  const SizedBox(height: 2),
                  Text(milestone.dateText, style: TextStyle(fontSize: 12.5, color: Glass.muted(context))),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
