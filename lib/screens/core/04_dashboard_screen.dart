import 'package:flutter/material.dart';

import '../../models/trade_models.dart';
import '../../state/trade_state.dart';
import '../../theme/app_colors.dart';
import '../../widgets/cloud/workspace_onboarding_card.dart';
import '../../widgets/glass/glass.dart';
import '../../widgets/theme_toggle_button.dart';
import '../deal_cycle/10_quotation_builder_screen.dart';
import '../insights/23_notifications_screen.dart';
import '../insights/25_settings_profile_screen.dart';
import '../logistics/14_shipment_tracking_screen.dart';
import '../shell/modules_directory_sheet.dart';
import '05_client_management_screen.dart';

/// Home: greeting, one earnings card, two key figures, four quick actions
/// and the three most recent alerts. Everything else lives one tap away.
class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  static const _trend = <double>[6200, 8100, 7400, 9800, 10800, 12430];

  String _greeting() {
    final h = DateTime.now().hour;
    if (h < 12) return 'Good morning';
    if (h < 17) return 'Good afternoon';
    return 'Good evening';
  }

  void _push(BuildContext context, Widget screen) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => screen));

  @override
  Widget build(BuildContext context) {
    final state = TradeStateInherited.of(context);
    final user = state.currentUser;
    final unread = state.notifications.where((n) => !n.isRead).length;
    final activeDeals = state.orders.where((o) => o.status != 'Delivered' && o.status != 'Cancelled').length;
    final firstName = user.fullName.trim().split(' ').first;
    final isImporter = user.role == UserRole.importer;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 120),
          children: [
            // Header
            Row(
              children: [
                Expanded(
                  child: GestureDetector(
                    onTap: () => _push(context, const SettingsProfileScreen()),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(_greeting(), style: TextStyle(fontSize: 14, color: Glass.muted(context))),
                        const SizedBox(height: 2),
                        Text(
                          firstName.isEmpty ? 'Welcome' : firstName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 26,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.7,
                            color: Glass.text(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const ThemeToggleButton(size: 42),
                const SizedBox(width: 6),
                GlassIconButton(
                  icon: Icons.notifications_none_rounded,
                  tooltip: 'Notifications',
                  onPressed: () => _push(context, const NotificationsScreen()),
                  badge: unread == 0
                      ? null
                      : Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            color: AppColors.alertRed,
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 1.5),
                          ),
                        ),
                ),
              ],
            ),
            const SizedBox(height: 24),

            // Earnings card
            GlassCard(
              padding: const EdgeInsets.fromLTRB(22, 22, 22, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        isImporter ? 'Trade spend · this month' : 'Commission · this month',
                        style: TextStyle(fontSize: 13, color: Glass.muted(context)),
                      ),
                      const Spacer(),
                      StatusPill(
                        '+${state.monthlyGrowthPct.toStringAsFixed(1)}%',
                        color: AppColors.successGreen,
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    money(state.totalMonthlyEarnings),
                    style: TextStyle(
                      fontSize: 36,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -1.2,
                      color: Glass.text(context),
                    ),
                  ),
                  const SizedBox(height: 14),
                  const GlassSparkline(values: _trend),
                ],
              ),
            ),
            const SizedBox(height: 12),

            StatRow([
              StatTile(
                label: isImporter ? 'Active orders' : 'Active deals',
                value: '$activeDeals',
                icon: Icons.handshake_outlined,
                color: AppColors.oceanBlue,
              ),
              StatTile(
                label: 'In transit',
                value: !state.hasShipment || state.activeShipment.status == 'Delivered' ? '0' : '1',
                icon: Icons.directions_boat_outlined,
                color: AppColors.tradeTeal,
                onTap: () => _push(context, const ShipmentTrackingScreen()),
              ),
            ]),
            const SizedBox(height: 22),

            const WorkspaceOnboardingCard(),

            // Quick actions
            const SectionHeader('Quick Actions'),
            GlassCard(
              padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
              child: Row(
                children: [
                  _QuickAction(
                    icon: Icons.request_quote_outlined,
                    label: 'Quote',
                    onTap: () => _push(context, const QuotationBuilderScreen()),
                  ),
                  _QuickAction(
                    icon: Icons.people_outline_rounded,
                    label: 'Partners',
                    onTap: () => _push(context, const ClientManagementScreen()),
                  ),
                  _QuickAction(
                    icon: Icons.near_me_outlined,
                    label: 'Track',
                    onTap: () => _push(context, const ShipmentTrackingScreen()),
                  ),
                  _QuickAction(
                    icon: Icons.apps_rounded,
                    label: 'Modules',
                    onTap: () => _push(context, const ModulesDirectoryScreen()),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),

            // Recent activity
            SectionHeader(
              'Recent',
              actionLabel: 'See all',
              onAction: () => _push(context, const NotificationsScreen()),
            ),
            if (state.notifications.isEmpty)
              const EmptyState(icon: Icons.inbox_outlined, message: 'Nothing new yet')
            else
              for (final n in state.notifications.take(3))
                GlassTile(
                  icon: _iconFor(n.category),
                  title: n.title,
                  subtitle: n.timeAgo,
                  color: n.isRead ? Glass.muted(context) : null,
                  onTap: () => _push(context, const NotificationsScreen()),
                ),
          ],
        ),
      ),
    );
  }

  IconData _iconFor(String category) => switch (category) {
        'Payments' => Icons.payments_outlined,
        'Orders' => Icons.receipt_long_outlined,
        _ => Icons.notifications_none_rounded,
      };
}

class _QuickAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _QuickAction({required this.icon, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: Glass.accent(context).withValues(alpha: Glass.dark(context) ? 0.16 : 0.07),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(icon, size: 22, color: Glass.accent(context)),
              ),
              const SizedBox(height: 8),
              Text(label, style: TextStyle(fontSize: 12.5, color: Glass.text(context))),
            ],
          ),
        ),
      ),
    );
  }
}
