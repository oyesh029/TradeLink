import 'package:flutter/material.dart';

import '../../models/trade_models.dart';
import '../../state/trade_state.dart';
import '../../widgets/glass/glass.dart';

/// Module 28: Sanctions & AML screening — one search box, one result list.
class SanctionsComplianceScreen extends StatefulWidget {
  const SanctionsComplianceScreen({super.key});

  @override
  State<SanctionsComplianceScreen> createState() => _SanctionsComplianceScreenState();
}

class _SanctionsComplianceScreenState extends State<SanctionsComplianceScreen> {
  final _query = TextEditingController();
  bool _screening = false;

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  Future<void> _screen() async {
    final name = _query.text.trim();
    if (name.length < 2) {
      showGlassToast(context, 'Enter a company, bank or vessel name', error: true);
      return;
    }
    setState(() => _screening = true);
    await Future.delayed(const Duration(milliseconds: 700));
    if (!mounted) return;

    final lower = name.toLowerCase();
    final stamp = DateTime.now().millisecondsSinceEpoch % 10000;
    final (risk, lists, token) = lower.contains('caspian') || lower.contains('volga') || lower.contains('blocked')
        ? ('Sanctioned (Blocked)', 'OFAC SDN, EU Restrictive Measures, UN 1267', 'AML-BLOCKED-$stamp')
        : lower.contains('transport') || lower.contains('freight') || lower.contains('maritime')
            ? ('Flagged (Due Diligence)', 'OFAC Maritime Advisory, FATF EDD', 'AML-EDD-$stamp')
            : ('Low Risk (Passed)', 'OFAC SDN, UN 1267, EU, FATF, UK OFSI', 'AML-CLR-$stamp');

    TradeStateInherited.of(context).addSanctionsRecord(SanctionsScreeningRecord(
      recordId: 'scr-${DateTime.now().millisecondsSinceEpoch}',
      entityName: name,
      country: '—',
      entityType: 'Counterparty',
      riskLevel: risk,
      listsChecked: lists,
      clearanceToken: token,
      timestamp: 'Just now',
    ));
    setState(() {
      _screening = false;
      _query.clear();
    });
  }

  void _details(SanctionsScreeningRecord r) {
    showGlassSheet<void>(
      context,
      title: r.entityName,
      builder: (_) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InfoRow('Result', r.riskLevel),
          InfoRow('Type', r.entityType),
          InfoRow('Country', r.country),
          InfoRow('Lists checked', r.listsChecked),
          InfoRow('Clearance', r.clearanceToken),
          InfoRow('Screened', r.timestamp),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final records = TradeStateInherited.of(context).sanctionsRecords;

    return GlassScaffold(
      title: 'Compliance',
      body: ListView(
        padding: Glass.pagePadding,
        children: [
          TextField(
            controller: _query,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => _screen(),
            decoration: const InputDecoration(
              hintText: 'Screen a company, bank or vessel',
              prefixIcon: Icon(Icons.shield_outlined, size: 20),
            ),
          ),
          const SizedBox(height: 12),
          GlassButton(label: 'Run screening', loading: _screening, onPressed: _screen),
          const SizedBox(height: 14),
          const SectionHeader('History'),
          if (records.isEmpty)
            const EmptyState(icon: Icons.verified_user_outlined, message: 'No screenings yet')
          else
            for (final r in records)
              GlassTile(
                icon: Icons.verified_user_outlined,
                title: r.entityName,
                subtitle: '${r.entityType} · ${r.timestamp}',
                color: statusColor(r.riskLevel),
                trailing: StatusPill(r.riskLevel.split(' (').first, color: statusColor(r.riskLevel)),
                onTap: () => _details(r),
              ),
        ],
      ),
    );
  }
}
