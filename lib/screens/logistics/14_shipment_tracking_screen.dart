import 'package:flutter/material.dart';

import '../../state/trade_state.dart';
import '../../theme/app_colors.dart';
import '../../widgets/glass/glass.dart';
import '../../widgets/glass/hover_fx.dart';
import '../../widgets/layout/responsive_layout.dart';
import '15_documents_screen.dart';
import '16_customs_hs_screen.dart';
import '27_maritime_weather_radar_screen.dart';
import '28_sanctions_compliance_screen.dart';
import '30_container_freight_screen.dart';
import 'logistics_story_screen.dart';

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

    final isWide = MediaQuery.sizeOf(context).width >= 920;

    final toolsList = [
      ('Documents', 'Bills of lading, packing lists & certificates', Icons.folder_outlined, AppColors.tradeTeal, const DocumentsScreen()),
      ('Customs & duties', 'HS codes, tariff rates & landed cost calc', Icons.policy_outlined, AppColors.oceanBlue, const CustomsHsScreen()),
      ('Freight & containers', '20ft / 40ft HC quotes & load planning', Icons.view_in_ar_outlined, AppColors.gold, const ContainerFreightScreen()),
      ('Port conditions', 'Live maritime weather & congestion radar', Icons.radar_rounded, const Color(0xFF38BDF8), const MaritimeWeatherRadarScreen()),
      ('Sanctions screening', 'OFAC / EU entity & cargo compliance checks', Icons.verified_user_outlined, const Color(0xFF6366F1), const SanctionsComplianceScreen()),
    ];

    final heroCard = Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF061629), Color(0xFF0C3459), Color(0xFF0F766E)],
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0B2545).withValues(alpha: 0.28),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.directions_boat_filled_rounded, size: 18, color: Color(0xFF99F6E4)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  s.vesselName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFFCCFBF1),
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: statusColor(s.status).withValues(alpha: 0.22),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: statusColor(s.status).withValues(alpha: 0.55)),
                ),
                child: Text(
                  s.status,
                  style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Colors.white),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(child: _HeroPort(s.originPort, alignRight: false)),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Column(
                  children: [
                    Text(
                      '${s.progressPct.round()}%',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF99F6E4),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(width: 18, height: 2, color: Colors.white.withValues(alpha: 0.45)),
                        const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 4),
                          child: Icon(Icons.local_shipping_outlined, size: 15, color: Colors.white),
                        ),
                        Container(width: 18, height: 2, color: Colors.white.withValues(alpha: 0.45)),
                      ],
                    ),
                  ],
                ),
              ),
              Expanded(child: _HeroPort(s.destinationPort, alignRight: true)),
            ],
          ),
          const SizedBox(height: 16),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: (s.progressPct / 100).clamp(0.0, 1.0),
              minHeight: 8,
              backgroundColor: Colors.white.withValues(alpha: 0.16),
              valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFF2DD4BF)),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Departed ${s.departedDate}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12, color: Colors.white.withValues(alpha: 0.78)),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                'ETA ${s.etaDate}',
                style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: Colors.white),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _HeroChip(Icons.inventory_2_outlined, '${s.containerNumber} · ${s.containerType}'),
              _HeroChip(Icons.receipt_long_outlined, 'B/L ${s.blNumber}'),
            ],
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: TextButton.icon(
              style: TextButton.styleFrom(
                foregroundColor: Colors.white,
                backgroundColor: Colors.white.withValues(alpha: 0.14),
                padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(color: Colors.white.withValues(alpha: 0.24)),
                ),
              ),
              onPressed: () => open(const LogisticsStoryScreen()),
              icon: const Icon(Icons.movie_filter_outlined, size: 18),
              label: const Text(
                'Watch 4-Act Journey',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
              ),
            ),
          ),
        ],
      ),
    );

    final routeTimeline = GlassCard(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      child: Column(
        children: [
          for (var i = 0; i < s.routeCheckpoints.length; i++)
            _TimelineStep(
              label: s.routeCheckpoints[i],
              isCompleted: i < reached,
              isCurrent: i == (reached - 1).clamp(0, s.routeCheckpoints.length - 1) && s.progressPct < 100,
              isLast: i == s.routeCheckpoints.length - 1,
            ),
        ],
      ),
    );

    final toolsSection = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHeader('Tools'),
        for (final (title, sub, icon, color, screen) in toolsList)
          HoverLift(
            lift: -1.5,
            scale: 1.006,
            child: GlassTile(
              icon: icon,
              title: title,
              subtitle: sub,
              color: color,
              trailing: Icon(Icons.chevron_right_rounded, color: Glass.muted(context)),
              onTap: () => open(screen),
            ),
          ),
      ],
    );

    return GlassScaffold(
      title: 'Logistics',
      body: AdaptiveContentFrame(
        maxWidth: 1080,
        child: ListView(
          padding: Glass.pagePadding.copyWith(bottom: inShell ? 120 : 32),
          children: [
            if (!state.hasShipment)
              EmptyState(
                icon: Icons.directions_boat_outlined,
                title: 'No active shipments yet',
                message: 'Once an order ships, live vessel milestones and ETAs appear here.',
                actionLabel: 'Watch 4-Act Journey',
                onAction: () => open(const LogisticsStoryScreen()),
              )
            else if (isWide)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 11,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        heroCard,
                        const SizedBox(height: 12),
                        const SectionHeader('Route milestones'),
                        routeTimeline,
                      ],
                    ),
                  ),
                  const SizedBox(width: 24),
                  Expanded(flex: 9, child: toolsSection),
                ],
              )
            else ...[
              heroCard,
              const SizedBox(height: 10),
              const SectionHeader('Route milestones'),
              routeTimeline,
              const SizedBox(height: 10),
              toolsSection,
            ],
            if (!state.hasShipment) ...[
              const SizedBox(height: 12),
              toolsSection,
            ],
          ],
        ),
      ),
    );
  }
}

class _HeroPort extends StatelessWidget {
  const _HeroPort(this.name, {required this.alignRight});

  final String name;
  final bool alignRight;

  @override
  Widget build(BuildContext context) {
    return Text(
      name,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      textAlign: alignRight ? TextAlign.right : TextAlign.left,
      style: const TextStyle(
        fontSize: 17,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.3,
        color: Colors.white,
      ),
    );
  }
}

class _HeroChip extends StatelessWidget {
  const _HeroChip(this.icon, this.label);

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: const Color(0xFF99F6E4)),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }
}

class _TimelineStep extends StatelessWidget {
  const _TimelineStep({
    required this.label,
    required this.isCompleted,
    required this.isCurrent,
    required this.isLast,
  });

  final String label;
  final bool isCompleted;
  final bool isCurrent;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final activeColor = AppColors.tradeTeal;
    final mutedColor = Glass.muted(context).withValues(alpha: 0.35);

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 26,
            child: Column(
              children: [
                Container(
                  width: isCurrent ? 18 : 14,
                  height: isCurrent ? 18 : 14,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isCompleted ? activeColor : Colors.transparent,
                    border: Border.all(
                      color: isCompleted ? activeColor : mutedColor,
                      width: isCurrent ? 3 : 2,
                    ),
                    boxShadow: isCurrent
                        ? [
                            BoxShadow(
                              color: activeColor.withValues(alpha: 0.4),
                              blurRadius: 10,
                              spreadRadius: 2,
                            ),
                          ]
                        : null,
                  ),
                  child: isCompleted && !isCurrent
                      ? const Icon(Icons.check, size: 9, color: Colors.white)
                      : null,
                ),
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: 2,
                      margin: const EdgeInsets.symmetric(vertical: 2),
                      color: isCompleted ? activeColor.withValues(alpha: 0.65) : mutedColor,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: isLast ? 0 : 18),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      label,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: isCurrent ? FontWeight.w700 : (isCompleted ? FontWeight.w600 : FontWeight.w400),
                        color: isCompleted ? Glass.text(context) : Glass.muted(context),
                      ),
                    ),
                  ),
                  if (isCurrent)
                    const StatusPill('Current', color: AppColors.tradeTeal),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
