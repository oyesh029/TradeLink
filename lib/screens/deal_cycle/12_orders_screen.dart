import 'package:flutter/material.dart';

import '../../models/trade_models.dart';
import '../../state/trade_state.dart';
import '../../widgets/glass/drag_drop.dart';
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
  static const _stages = ['Processing', 'Shipped', 'Delivered'];
  String _status = 'All';

  void _moveOrder(TradeOrderModel order, String targetStage) {
    if (order.status == targetStage) return;
    TradeStateInherited.of(context).updateOrderStatus(order.orderId, targetStage);
    showGlassToast(context, '${order.orderNumber} moved to $targetStage');
  }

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
      body: RefreshIndicator(
        onRefresh: () async => setState(() {}),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: Glass.pagePadding.copyWith(bottom: inShell ? 120 : 32),
          children: [
            StatRow([
              StatTile(
                label: 'Active deals',
                value: '${orders.where((o) => o.status != 'Delivered').length}',
                icon: Icons.handshake_outlined,
              ),
              StatTile(
                label: 'Pipeline value',
                value: compactMoney(orders.fold<double>(0, (s, o) => s + o.orderValue)),
                icon: Icons.payments_outlined,
              ),
            ]),
            const SizedBox(height: 14),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  DropTargetPill<TradeOrderModel>(
                    label: 'All',
                    selected: _status == 'All',
                    onTap: () => setState(() => _status = 'All'),
                    canAccept: (_) => false,
                    onAccept: (_) {},
                  ),
                  for (final stage in _stages)
                    DropTargetPill<TradeOrderModel>(
                      label: stage,
                      selected: _status == stage,
                      accent: statusColor(stage),
                      onTap: () => setState(() => _status = stage),
                      canAccept: (order) => order != null && order.status != stage,
                      onAccept: (order) => _moveOrder(order, stage),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            if (list.isEmpty)
              EmptyState(
                icon: Icons.receipt_long_outlined,
                title: _status == 'All' ? 'No deals yet' : 'No $_status orders',
                message: 'Create a quotation or move an order into this stage.',
                actionLabel: 'New quotation',
                onAction: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const QuotationBuilderScreen())),
              )
            else ...[
              Padding(
                padding: const EdgeInsets.only(bottom: 10, left: 2),
                child: Text(
                  'Drag the handle to move a deal between stages',
                  style: TextStyle(fontSize: 11.5, color: Glass.muted(context)),
                ),
              ),
              for (final o in list)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: GlassCard(
                    blur: false,
                    radius: 18,
                    padding: const EdgeInsets.fromLTRB(8, 16, 16, 16),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => OrderDetailsScreen(order: o)),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        GlassDragHandle<TradeOrderModel>(
                          data: o,
                          feedbackTitle: '${o.orderNumber} · ${o.productSummary}',
                          feedbackIcon: Icons.receipt_long_outlined,
                          accent: statusColor(o.status),
                          tooltip: 'Drag onto a stage pill to update status',
                        ),
                        Expanded(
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
                      ],
                    ),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}
