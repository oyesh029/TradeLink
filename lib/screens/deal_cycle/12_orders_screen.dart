import 'package:flutter/material.dart';

import '../../state/trade_state.dart';
import '../../widgets/glass/glass.dart';
import '09_inquiries_rfq_screen.dart';
import '10_quotation_builder_screen.dart';
import '13_order_details_screen.dart';

/// Module 12: Orders (the "Deals" tab) — status filter and progress rows.
class OrdersScreen extends StatefulWidget {
  const OrdersScreen({super.key});

  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen> {
  String _status = 'All';

  @override
  Widget build(BuildContext context) {
    final orders = TradeStateInherited.of(context).orders;
    final list = orders.where((o) => _status == 'All' || o.status == _status).toList();
    final inShell = !Navigator.of(context).canPop();

    return GlassScaffold(
      title: 'Deals',
      actions: [
        GlassIconButton(
          icon: Icons.mark_email_unread_outlined,
          tooltip: 'Inquiries',
          onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const InquiriesRfqScreen())),
        ),
        GlassIconButton(
          icon: Icons.add_rounded,
          tooltip: 'New quotation',
          onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const QuotationBuilderScreen())),
        ),
      ],
      body: ListView(
        padding: Glass.pagePadding.copyWith(bottom: inShell ? 120 : 32),
        children: [
          PillTabs(
            options: const ['All', 'Processing', 'Shipped', 'Delivered'],
            selected: _status,
            onChanged: (v) => setState(() => _status = v),
          ),
          const SizedBox(height: 16),
          if (list.isEmpty)
            const EmptyState(icon: Icons.receipt_long_outlined, message: 'No orders here')
          else
            for (final o in list)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: GlassCard(
                  blur: false,
                  radius: 18,
                  padding: const EdgeInsets.all(16),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => OrderDetailsScreen(order: o)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              o.productSummary,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: Glass.text(context),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          StatusPill(o.status, color: statusColor(o.status)),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${o.orderNumber} · ${o.buyerName} · ${compactMoney(o.orderValue)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12.5, color: Glass.muted(context)),
                      ),
                      const SizedBox(height: 12),
                      GlassProgress(value: o.progressPct / 100, color: statusColor(o.status)),
                    ],
                  ),
                ),
              ),
        ],
      ),
    );
  }
}
