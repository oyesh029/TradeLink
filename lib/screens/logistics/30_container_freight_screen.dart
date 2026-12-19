import 'package:flutter/material.dart';

import '../../state/trade_state.dart';
import '../../widgets/glass/glass.dart';

/// Module 30: Container load (CBM) estimate and freight benchmarks.
class ContainerFreightScreen extends StatefulWidget {
  const ContainerFreightScreen({super.key});

  @override
  State<ContainerFreightScreen> createState() => _ContainerFreightScreenState();
}

class _ContainerFreightScreenState extends State<ContainerFreightScreen> {
  double _length = 60;
  double _width = 40;
  double _height = 40;
  double _cartons = 150;

  static String _container(double cbm) {
    if (cbm <= 15) return 'LCL (shared)';
    if (cbm <= 28) return "20' standard";
    if (cbm <= 58) return "40' standard";
    if (cbm <= 68) return "40' high cube";
    return "${(cbm / 68).ceil()} × 40' high cube";
  }

  @override
  Widget build(BuildContext context) {
    final routes = TradeStateInherited.of(context).freightRoutes;
    final cbm = _length * _width * _height / 1000000 * _cartons;

    Widget slider(String label, double value, double min, double max, ValueChanged<double> onChanged) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(label, style: TextStyle(fontSize: 12.5, color: Glass.muted(context))),
            ),
            Slider(value: value, min: min, max: max, onChanged: onChanged),
          ],
        );

    return GlassScaffold(
      title: 'Freight',
      body: ListView(
        padding: Glass.pagePadding,
        children: [
          GlassCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Shipment volume', style: TextStyle(fontSize: 13, color: Glass.muted(context))),
                const SizedBox(height: 6),
                Text(
                  '${cbm.toStringAsFixed(1)} CBM',
                  style: TextStyle(fontSize: 30, fontWeight: FontWeight.w700, letterSpacing: -1, color: Glass.text(context)),
                ),
                const SizedBox(height: 8),
                StatusPill('Best fit: ${_container(cbm)}'),
                const SizedBox(height: 6),
                slider('Cartons · ${_cartons.round()}', _cartons, 1, 2000, (v) => setState(() => _cartons = v)),
                slider(
                  'Carton ${_length.round()} × ${_width.round()} × ${_height.round()} cm',
                  _length,
                  10,
                  150,
                  (v) => setState(() => _length = v),
                ),
                Row(
                  children: [
                    Expanded(child: Slider(value: _width, min: 10, max: 120, onChanged: (v) => setState(() => _width = v))),
                    Expanded(child: Slider(value: _height, min: 10, max: 120, onChanged: (v) => setState(() => _height = v))),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          const SectionHeader('Rate benchmarks'),
          for (final r in routes)
            GlassTile(
              icon: r.mode.contains('Air') ? Icons.flight_rounded : Icons.directions_boat_outlined,
              title: '${r.origin} → ${r.destination}',
              subtitle: '${r.carrier} · ${r.transitDays} days',
              trailing: Text(
                '${money(r.ratePerTeu)}/TEU',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Glass.text(context)),
              ),
            ),
        ],
      ),
    );
  }
}
