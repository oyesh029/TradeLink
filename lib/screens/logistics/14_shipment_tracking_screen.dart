import 'package:flutter/material.dart';

import '../../state/trade_state.dart';
import '../../theme/app_colors.dart';
import '../../widgets/glass/glass.dart';
import '15_documents_screen.dart';
import '16_customs_hs_screen.dart';
import '27_maritime_weather_radar_screen.dart';
import '28_sanctions_compliance_screen.dart';
import '30_container_freight_screen.dart';

/// Module 14 (Logistics tab): the active shipment, its route, and the
/// logistics tools one tap away.
class ShipmentTrackingScreen extends StatelessWidget {
  const ShipmentTrackingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = TradeStateInherited.of(context);
    final s = state.activeShipment;
    final inShell = !Navigator.of(context).canPop();
    final reached = (s.routeCheckpoints.length * s.progressPct / 100).ceil();

    void open(Widget screen) =>
        Navigator.push(context, MaterialPageRoute(builder: (_) => screen));

    return GlassScaffold(
      title: 'Logistics',
      body: ListView(
        padding: Glass.pagePadding.copyWith(bottom: inShell ? 120 : 32),
        children: [
          if (!state.hasShipment)
            const EmptyState(
              icon: Icons.directions_boat_outlined,
              message: 'No active shipments yet',
            )
          else ...[
            GlassCard(
              padding: const EdgeInsets.all(22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          s.vesselName,
                          style: TextStyle(
                            fontSize: 13,
                            color: Glass.muted(context),
                          ),
                        ),
                      ),
                      StatusPill(s.status, color: statusColor(s.status)),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Flexible(child: _Port(s.originPort)),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        child: Icon(
                          Icons.arrow_forward_rounded,
                          size: 18,
                          color: Glass.muted(context),
                        ),
                      ),
                      Flexible(child: _Port(s.destinationPort)),
                    ],
                  ),
                  const SizedBox(height: 16),
                  GlassProgress(value: s.progressPct / 100),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Text(
                        'Departed ${s.departedDate}',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: Glass.muted(context),
                        ),
                      ),
                      const Spacer(),
                      Text(
                        'ETA ${s.etaDate}',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: Glass.text(context),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  InfoRow(
                    'Container',
                    '${s.containerNumber} · ${s.containerType}',
                  ),
                  InfoRow('Bill of lading', s.blNumber),
                ],
              ),
            ),
            const SizedBox(height: 10),
            const SectionHeader('Route'),
            GlassCard(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
              child: Column(
                children: [
                  for (var i = 0; i < s.routeCheckpoints.length; i++)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 7),
                      child: Row(
                        children: [
                          Icon(
                            i < reached
                                ? Icons.check_circle_rounded
                                : Icons.radio_button_unchecked_rounded,
                            size: 18,
                            color: i < reached
                                ? AppColors.tradeTeal
                                : Glass.muted(context).withValues(alpha: 0.5),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              s.routeCheckpoints[i],
                              style: TextStyle(
                                fontSize: 14,
                                color: i < reached
                                    ? Glass.text(context)
                                    : Glass.muted(context),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 10),
          const SectionHeader('Tools'),
          GlassTile(
            icon: Icons.folder_outlined,
            title: 'Documents',
            trailing: Icon(
              Icons.chevron_right_rounded,
              color: Glass.muted(context),
            ),
            onTap: () => open(const DocumentsScreen()),
          ),
          GlassTile(
            icon: Icons.policy_outlined,
            title: 'Customs & duties',
            trailing: Icon(
              Icons.chevron_right_rounded,
              color: Glass.muted(context),
            ),
            onTap: () => open(const CustomsHsScreen()),
          ),
          GlassTile(
            icon: Icons.view_in_ar_outlined,
            title: 'Freight & containers',
            trailing: Icon(
              Icons.chevron_right_rounded,
              color: Glass.muted(context),
            ),
            onTap: () => open(const ContainerFreightScreen()),
          ),
          GlassTile(
            icon: Icons.radar_rounded,
            title: 'Port conditions',
            trailing: Icon(
              Icons.chevron_right_rounded,
              color: Glass.muted(context),
            ),
            onTap: () => open(const MaritimeWeatherRadarScreen()),
          ),
          GlassTile(
            icon: Icons.verified_user_outlined,
            title: 'Sanctions screening',
            trailing: Icon(
              Icons.chevron_right_rounded,
              color: Glass.muted(context),
            ),
            onTap: () => open(const SanctionsComplianceScreen()),
          ),
        ],
      ),
    );
  }
}

class _Port extends StatelessWidget {
  final String name;

  const _Port(this.name);

  @override
  Widget build(BuildContext context) {
    return Text(
      name,
      maxLines: 2,
      style: TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.3,
        color: Glass.text(context),
      ),
    );
  }
}
