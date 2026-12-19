import 'package:flutter/material.dart';

import '../../models/trade_models.dart';
import '../../state/trade_state.dart';
import '../../widgets/glass/glass.dart';

/// ISO 2859-1 (General II, AQL 2.5) sampling plan for a lot size.
({int sample, int maxMajor, int maxMinor}) aqlPlan(double lot) {
  if (lot <= 3200) return (sample: 125, maxMajor: 7, maxMinor: 10);
  if (lot <= 10000) return (sample: 200, maxMajor: 10, maxMinor: 14);
  if (lot <= 35000) return (sample: 315, maxMajor: 14, maxMinor: 21);
  return (sample: 500, maxMajor: 21, maxMinor: 21);
}

/// Module 31: Pre-shipment inspections with a tiny AQL calculator.
class QualityInspectionScreen extends StatefulWidget {
  const QualityInspectionScreen({super.key});

  @override
  State<QualityInspectionScreen> createState() => _QualityInspectionScreenState();
}

class _QualityInspectionScreenState extends State<QualityInspectionScreen> {
  double _lot = 20000;

  void _book() {
    final order = TextEditingController();
    final factory = TextEditingController();
    final product = TextEditingController();
    final formKey = GlobalKey<FormState>();
    var agency = 'SGS';
    String? required(String? v) => (v ?? '').trim().length < 2 ? 'Required' : null;

    showGlassSheet<void>(
      context,
      title: 'Book inspection',
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheet) => Form(
          key: formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(controller: order, decoration: const InputDecoration(labelText: 'Order number'), validator: required),
              const SizedBox(height: 12),
              TextFormField(controller: factory, decoration: const InputDecoration(labelText: 'Factory'), validator: required),
              const SizedBox(height: 12),
              TextFormField(controller: product, decoration: const InputDecoration(labelText: 'Product'), validator: required),
              const SizedBox(height: 14),
              PillTabs(
                options: const ['SGS', 'Bureau Veritas', 'Intertek'],
                selected: agency,
                onChanged: (v) => setSheet(() => agency = v),
              ),
              const SizedBox(height: 20),
              GlassButton(
                label: 'Book',
                onPressed: () {
                  if (!formKey.currentState!.validate()) return;
                  final plan = aqlPlan(_lot);
                  final now = DateTime.now().millisecondsSinceEpoch;
                  TradeStateInherited.of(context).addQualityInspection(QualityInspectionModel(
                    inspectionId: 'psi-$now',
                    orderNumber: order.text.trim(),
                    factory: factory.text.trim(),
                    product: product.text.trim(),
                    lotQuantity: _lot.round(),
                    sampleSize: plan.sample,
                    criticalDefects: 0,
                    majorDefects: 0,
                    minorDefects: 0,
                    agency: agency,
                    result: 'Scheduled',
                    inspectionDate: 'Scheduled',
                    certificateNumber: 'COI-PENDING-${now % 1000}',
                  ));
                  Navigator.pop(sheetContext);
                  showGlassToast(context, 'Inspection booked with $agency');
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _details(QualityInspectionModel p) {
    showGlassSheet<void>(
      context,
      title: p.product,
      builder: (_) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InfoRow('Order', p.orderNumber),
          InfoRow('Factory', p.factory),
          InfoRow('Agency', p.agency),
          InfoRow('Sample', '${p.sampleSize} of ${p.lotQuantity}'),
          InfoRow('Defects (crit/maj/min)', '${p.criticalDefects} / ${p.majorDefects} / ${p.minorDefects}'),
          InfoRow('Result', p.result),
          InfoRow('Certificate', p.certificateNumber),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final inspections = TradeStateInherited.of(context).qualityInspections;
    final plan = aqlPlan(_lot);

    return GlassScaffold(
      title: 'Inspections',
      actions: [GlassIconButton(icon: Icons.add_rounded, tooltip: 'Book inspection', onPressed: _book)],
      body: ListView(
        padding: Glass.pagePadding,
        children: [
          GlassCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('AQL 2.5 sampling', style: TextStyle(fontSize: 13, color: Glass.muted(context))),
                const SizedBox(height: 6),
                Text(
                  'Inspect ${plan.sample} units',
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700, letterSpacing: -0.5, color: Glass.text(context)),
                ),
                const SizedBox(height: 2),
                Text(
                  'Lot ${_lot.round()} · accept ≤ ${plan.maxMajor} major, ≤ ${plan.maxMinor} minor',
                  style: TextStyle(fontSize: 12.5, color: Glass.muted(context)),
                ),
                Slider(
                  value: _lot,
                  min: 1000,
                  max: 60000,
                  divisions: 59,
                  onChanged: (v) => setState(() => _lot = v),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          const SectionHeader('Recent inspections'),
          if (inspections.isEmpty)
            const EmptyState(icon: Icons.fact_check_outlined, message: 'No inspections yet')
          else
            for (final p in inspections)
              GlassTile(
                icon: Icons.fact_check_outlined,
                title: p.product,
                subtitle: '${p.factory} · ${p.agency}',
                color: statusColor(p.result),
                trailing: StatusPill(p.result.split(' ').first, color: statusColor(p.result)),
                onTap: () => _details(p),
              ),
        ],
      ),
    );
  }
}
