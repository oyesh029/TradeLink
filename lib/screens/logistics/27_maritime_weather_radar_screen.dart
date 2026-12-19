import 'package:flutter/material.dart';

import '../../models/trade_models.dart';
import '../../state/trade_state.dart';
import '../../widgets/glass/glass.dart';

/// Module 27: Port conditions plus a simple demurrage estimate.
class MaritimeWeatherRadarScreen extends StatefulWidget {
  const MaritimeWeatherRadarScreen({super.key});

  @override
  State<MaritimeWeatherRadarScreen> createState() => _MaritimeWeatherRadarScreenState();
}

class _MaritimeWeatherRadarScreenState extends State<MaritimeWeatherRadarScreen> {
  static const _containers = 4;
  static const _dailyRate = 140.0;
  double _freeDays = 7;
  double _dwellDays = 11;

  void _details(PortCongestionModel p) {
    showGlassSheet<void>(
      context,
      title: p.portName,
      builder: (_) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InfoRow('Country', p.country),
          InfoRow('Congestion', p.congestionLevel),
          InfoRow('Average dwell', '${p.dwellDays.toStringAsFixed(1)} days'),
          InfoRow('Berth queue', '${p.berthQueueCount} vessels'),
          InfoRow('Bunker fuel', '${money(p.bunkerFuelPrice)} / t'),
          if (p.weatherWarning.isNotEmpty) InfoRow('Weather', p.weatherWarning),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ports = TradeStateInherited.of(context).ports;
    final excess = (_dwellDays - _freeDays).clamp(0, 60);
    final fee = excess * _dailyRate * _containers;

    return GlassScaffold(
      title: 'Ports',
      body: ListView(
        padding: Glass.pagePadding,
        children: [
          GlassCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Demurrage estimate · $_containers containers', style: TextStyle(fontSize: 13, color: Glass.muted(context))),
                const SizedBox(height: 6),
                Text(
                  money(fee),
                  style: TextStyle(fontSize: 30, fontWeight: FontWeight.w700, letterSpacing: -1, color: Glass.text(context)),
                ),
                const SizedBox(height: 8),
                _LabeledSlider(
                  label: 'Expected dwell · ${_dwellDays.round()} days',
                  value: _dwellDays,
                  max: 30,
                  onChanged: (v) => setState(() => _dwellDays = v),
                ),
                _LabeledSlider(
                  label: 'Free time · ${_freeDays.round()} days',
                  value: _freeDays,
                  max: 21,
                  onChanged: (v) => setState(() => _freeDays = v),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          const SectionHeader('Port conditions'),
          for (final p in ports)
            GlassTile(
              icon: Icons.anchor_rounded,
              title: p.portName,
              subtitle: '${p.dwellDays.toStringAsFixed(1)} day dwell · ${p.berthQueueCount} in queue',
              color: statusColor(p.congestionLevel),
              trailing: StatusPill(p.congestionLevel, color: statusColor(p.congestionLevel)),
              onTap: () => _details(p),
            ),
        ],
      ),
    );
  }
}

class _LabeledSlider extends StatelessWidget {
  final String label;
  final double value;
  final double max;
  final ValueChanged<double> onChanged;

  const _LabeledSlider({required this.label, required this.value, required this.max, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(label, style: TextStyle(fontSize: 12.5, color: Glass.muted(context))),
        ),
        Slider(value: value, min: 0, max: max, divisions: max.round(), onChanged: onChanged),
      ],
    );
  }
}
