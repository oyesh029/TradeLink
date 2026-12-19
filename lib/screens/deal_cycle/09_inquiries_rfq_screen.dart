import 'package:flutter/material.dart';

import '../../models/trade_models.dart';
import '../../state/trade_state.dart';
import '../../widgets/glass/glass.dart';
import '10_quotation_builder_screen.dart';

/// Module 09: Buyer inquiries (RFQs) with a status filter.
class InquiriesRfqScreen extends StatefulWidget {
  const InquiriesRfqScreen({super.key});

  @override
  State<InquiriesRfqScreen> createState() => _InquiriesRfqScreenState();
}

class _InquiriesRfqScreenState extends State<InquiriesRfqScreen> {
  String _status = 'All';

  void _openDetails(RfqModel rfq) {
    showGlassSheet<void>(
      context,
      title: rfq.productName,
      builder: (sheetContext) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InfoRow('Reference', rfq.rfqNumber),
          InfoRow('Buyer', rfq.buyerName),
          InfoRow('Quantity', rfq.targetQuantity),
          InfoRow('Urgency', rfq.urgency),
          InfoRow('Deadline', rfq.deadlineText),
          InfoRow('Status', rfq.status),
          const SizedBox(height: 20),
          GlassButton(
            label: 'Prepare quotation',
            onPressed: () {
              Navigator.pop(sheetContext);
              Navigator.push(context, MaterialPageRoute(builder: (_) => const QuotationBuilderScreen()));
            },
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final rfqs = TradeStateInherited.of(context).rfqs;
    final list = rfqs.where((r) => _status == 'All' || r.status == _status).toList();

    return GlassScaffold(
      title: 'Inquiries & RFQs',
      body: ListView(
        padding: Glass.pagePadding,
        children: [
          StatRow([
            StatTile(label: 'Open', value: '${rfqs.where((r) => r.status == 'Open').length}'),
            StatTile(label: 'Quoted', value: '${rfqs.where((r) => r.status == 'Quoted').length}'),
            StatTile(label: 'Won', value: '${rfqs.where((r) => r.status == 'Won').length}'),
          ]),
          const SizedBox(height: 18),
          PillTabs(
            options: const ['All', 'Open', 'Quoted', 'Won', 'Closed'],
            selected: _status,
            onChanged: (v) => setState(() => _status = v),
          ),
          const SizedBox(height: 16),
          if (list.isEmpty)
            const EmptyState(icon: Icons.mark_email_read_outlined, message: 'No inquiries here')
          else
            for (final r in list)
              GlassTile(
                icon: Icons.mark_email_unread_outlined,
                title: r.productName,
                subtitle: '${r.buyerName} · ${r.targetQuantity}',
                trailing: StatusPill(r.status, color: statusColor(r.status)),
                onTap: () => _openDetails(r),
              ),
        ],
      ),
    );
  }
}
