import 'package:flutter/material.dart';

import '../../state/trade_state.dart';
import '../../theme/app_colors.dart';

enum InsightKind {
  onboarding,
  overdueInvoice,
  shipment,
  openRfq,
  pendingCommission,
  fxMove,
}

class SmartInsight {
  const SmartInsight({
    required this.kind,
    required this.badge,
    required this.title,
    required this.subtitle,
    required this.actionLabel,
    required this.icon,
    required this.accent,
  });

  final InsightKind kind;
  final String badge;
  final String title;
  final String subtitle;
  final String actionLabel;
  final IconData icon;
  final Color accent;
}

/// Generates live, context-aware, zero-latency trade insights from [TradeState].
/// Never invents fake numbers on freshly registered accounts.
class SmartInsightsEngine {
  SmartInsightsEngine._();

  static List<SmartInsight> analyze(TradeState state) {
    final insights = <SmartInsight>[];

    // 1. Fresh account: smart guided setup
    final hasAnyData = state.orders.isNotEmpty ||
        state.invoices.isNotEmpty ||
        state.rfqs.isNotEmpty ||
        state.clients.isNotEmpty;
    if (!hasAnyData) {
      return const [
        SmartInsight(
          kind: InsightKind.onboarding,
          badge: 'SMART START',
          title: 'Your trade desk starts fresh at \$0',
          subtitle: 'Ask TradeLink AI for HS codes & Incoterms, or create your first quotation.',
          actionLabel: 'Ask AI',
          icon: Icons.auto_awesome_rounded,
          accent: AppColors.tradeTeal,
        ),
        SmartInsight(
          kind: InsightKind.fxMove,
          badge: 'LIVE FX',
          title: 'Track global exchange rates live',
          subtitle: 'Monitor USD/PKR, EUR, AED & CNY swings before quoting buyers.',
          actionLabel: 'View FX',
          icon: Icons.currency_exchange_rounded,
          accent: AppColors.oceanBlue,
        ),
      ];
    }

    // 2. Overdue invoices (highest priority)
    final overdue = state.invoices.where((i) => i.status == 'Overdue').toList();
    if (overdue.isNotEmpty) {
      final sum = overdue.fold<double>(0, (s, i) => s + i.amount);
      insights.add(SmartInsight(
        kind: InsightKind.overdueInvoice,
        badge: 'ACTION NEEDED',
        title: '${overdue.length} overdue invoice${overdue.length == 1 ? '' : 's'} (\$${sum.round()})',
        subtitle: 'Follow up with ${overdue.first.clientName} to unlock cash flow.',
        actionLabel: 'Review',
        icon: Icons.warning_amber_rounded,
        accent: AppColors.alertRed,
      ));
    }

    // 3. Active shipment milestone
    if (state.hasShipment && state.activeShipment.status != 'Delivered') {
      final s = state.activeShipment;
      insights.add(SmartInsight(
        kind: InsightKind.shipment,
        badge: 'LIVE VOYAGE',
        title: '${s.vesselName} · ${s.progressPct.round()}% complete',
        subtitle: '${s.originPort} → ${s.destinationPort} · ETA ${s.etaDate}.',
        actionLabel: 'Track',
        icon: Icons.directions_boat_filled_rounded,
        accent: AppColors.tradeTeal,
      ));
    }

    // 4. Open / urgent RFQs waiting for quotes
    final openRfqs = state.rfqs.where((r) => r.status == 'Open').toList();
    if (openRfqs.isNotEmpty) {
      insights.add(SmartInsight(
        kind: InsightKind.openRfq,
        badge: 'PIPELINE',
        title: '${openRfqs.length} open RFQ${openRfqs.length == 1 ? '' : 's'} awaiting quote',
        subtitle: 'Respond to ${openRfqs.first.buyerName} (${openRfqs.first.productName}).',
        actionLabel: 'Quote',
        icon: Icons.mark_email_unread_outlined,
        accent: AppColors.oceanBlue,
      ));
    }

    // 5. Pending commission payout
    if (state.totalPending > 0) {
      insights.add(SmartInsight(
        kind: InsightKind.pendingCommission,
        badge: 'EARNINGS',
        title: '\$${state.totalPending.round()} pending commission',
        subtitle: 'Review your ledger and mark settled payouts as paid.',
        actionLabel: 'Ledger',
        icon: Icons.account_balance_wallet_outlined,
        accent: AppColors.gold,
      ));
    }

    // 6. Notable FX movement
    final bigMove = state.currencyRates
        .where((r) => r.dailyChangePct.abs() >= 0.12)
        .toList();
    if (bigMove.isNotEmpty) {
      bigMove.sort((a, b) => b.dailyChangePct.abs().compareTo(a.dailyChangePct.abs()));
      final top = bigMove.first;
      final dir = top.dailyChangePct >= 0 ? 'up' : 'down';
      insights.add(SmartInsight(
        kind: InsightKind.fxMove,
        badge: 'FX ALERT',
        title: 'USD/${top.code} moved $dir ${top.dailyChangePct.abs().toStringAsFixed(2)}%',
        subtitle: 'Current rate ${top.rateToUsd.toStringAsFixed(2)} — check margins on open quotes.',
        actionLabel: 'Rates',
        icon: Icons.currency_exchange_rounded,
        accent: const Color(0xFF38BDF8),
      ));
    }

    return insights;
  }
}
