import 'package:flutter/material.dart';

import '../../core/intelligence/smart_insights.dart';
import '../../models/trade_models.dart';
import '../../state/trade_state.dart';
import '../../theme/app_colors.dart';
import '../../widgets/cloud/workspace_onboarding_card.dart';
import '../../widgets/glass/glass.dart';
import '../../widgets/glass/hover_fx.dart';
import '../../widgets/glass/smooth_motion.dart';
import '../../widgets/layout/responsive_layout.dart';
import '../../widgets/theme_toggle_button.dart';
import '../deal_cycle/09_inquiries_rfq_screen.dart';
import '../deal_cycle/10_quotation_builder_screen.dart';
import '../finance/18_earnings_ledger_screen.dart';
import '../finance/19_invoices_screen.dart';
import '../finance/21_currency_rates_screen.dart';
import '../insights/23_notifications_screen.dart';
import '../insights/25_settings_profile_screen.dart';
import '../insights/ai_assistant_screen.dart';
import '../insights/backend_ops_screen.dart';
import '../insights/global_search_screen.dart';
import '../insights/storage_inspector_screen.dart';
import '../logistics/14_shipment_tracking_screen.dart';
import '../logistics/logistics_story_screen.dart';
import '../logistics/visual_showcase_studio_screen.dart';
import '../shell/modules_directory_sheet.dart';
import '05_client_management_screen.dart';

/// Executive responsive command center dashboard.
/// Adapts from a rich single-column mobile feed to a multi-column web/desktop layout.
class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  static const _demoTrend = <double>[6200, 8100, 7400, 9800, 10800, 12430];

  List<double> _sparklineFor(TradeState state) {
    if (state.totalMonthlyEarnings <= 0 && state.ledgerEntries.isEmpty) {
      return const [0, 0, 0, 0, 0, 0];
    }
    if (TradeState.isDemoAccount(state.currentUser) &&
        state.ledgerEntries.length >= 4) {
      return _demoTrend;
    }
    final fromLedger = state.ledgerEntries
        .reversed
        .take(6)
        .map((e) => e.commissionAmount)
        .toList();
    if (fromLedger.length >= 2) return fromLedger;
    final val = state.totalMonthlyEarnings;
    return [0, val * 0.25, val * 0.45, val * 0.65, val * 0.82, val];
  }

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
    final activeDeals = state.orders
        .where((o) => o.status != 'Delivered' && o.status != 'Cancelled')
        .length;
    final firstName = user.fullName.trim().split(' ').first;
    final isImporter = user.role == UserRole.importer;
    final openInvoices = state.invoices.where((i) => i.status != 'Paid').toList();
    final receivable = openInvoices.fold<double>(0, (sum, i) => sum + i.amount);
    final overdue = openInvoices.where((i) => i.status == 'Overdue').length;
    final isWide = MediaQuery.sizeOf(context).width >= 960;

    final smartInsights = SmartInsightsEngine.analyze(state);

    void handleInsightAction(SmartInsight insight) {
      switch (insight.kind) {
        case InsightKind.onboarding:
          _push(context, const AiAssistantScreen());
        case InsightKind.overdueInvoice:
          _push(context, const InvoicesScreen());
        case InsightKind.shipment:
          _push(context, const ShipmentTrackingScreen());
        case InsightKind.openRfq:
          _push(context, const InquiriesRfqScreen());
        case InsightKind.pendingCommission:
          _push(context, const EarningsLedgerScreen());
        case InsightKind.fxMove:
          _push(context, const CurrencyRatesScreen());
      }
    }

    final heroCard = SmoothReveal(
      child: _HeroRevenueCard(
        label: isImporter ? 'Trade spend · this month' : 'Commission · this month',
        amountValue: state.totalMonthlyEarnings,
        growth: state.monthlyGrowthPct == 0
            ? '0.0%'
            : '+${state.monthlyGrowthPct.toStringAsFixed(1)}%',
        hasActivity: state.totalMonthlyEarnings > 0 || state.ledgerEntries.isNotEmpty,
        sparkline: _sparklineFor(state),
        onAskAi: () => _push(context, const AiAssistantScreen()),
      ),
    );

    final fxTicker = _FxTickerStrip(
      rates: state.currencyRates,
      onTap: () => _push(context, const CurrencyRatesScreen()),
    );

    final statsGrid = Column(
      children: [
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
        const SizedBox(height: 12),
        StatRow([
          StatTile(
            label: isImporter ? 'Payable' : 'Receivable',
            value: compactMoney(receivable),
            icon: Icons.account_balance_wallet_outlined,
            color: AppColors.gold,
            onTap: () => _push(context, const InvoicesScreen()),
          ),
          StatTile(
            label: 'Overdue invoices',
            value: '$overdue',
            icon: Icons.schedule_rounded,
            color: overdue == 0 ? AppColors.successGreen : AppColors.alertRed,
            onTap: () => _push(context, const InvoicesScreen()),
          ),
        ]),
      ],
    );

    final quickActions = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHeader('Quick Actions'),
        GlassCard(
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
          child: Row(
            children: [
              _QuickAction(
                icon: Icons.request_quote_outlined,
                label: 'Quote',
                gradient: const [Color(0xFF0EA5E9), Color(0xFF2563EB)],
                onTap: () => _push(context, const QuotationBuilderScreen()),
              ),
              _QuickAction(
                icon: Icons.people_outline_rounded,
                label: 'Partners',
                gradient: const [Color(0xFF13A89E), Color(0xFF0F766E)],
                onTap: () => _push(context, const ClientManagementScreen()),
              ),
              _QuickAction(
                icon: Icons.near_me_outlined,
                label: 'Track',
                gradient: const [Color(0xFFF59E0B), Color(0xFFD97706)],
                onTap: () => _push(context, const ShipmentTrackingScreen()),
              ),
              _QuickAction(
                icon: Icons.apps_rounded,
                label: 'Modules',
                gradient: const [Color(0xFF6366F1), Color(0xFF4338CA)],
                onTap: () => _push(context, const ModulesDirectoryScreen()),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _CinemaChip(
                icon: Icons.movie_filter_rounded,
                label: '4-Act Journey',
                color: AppColors.oceanBlue,
                onTap: () => _push(context, const LogisticsStoryScreen()),
              ),
              const SizedBox(width: 8),
              _CinemaChip(
                icon: Icons.blur_on_rounded,
                label: 'Render Studio',
                color: AppColors.gold,
                onTap: () => _push(context, const VisualShowcaseStudioScreen()),
              ),
              const SizedBox(width: 8),
              _CinemaChip(
                icon: Icons.auto_awesome_rounded,
                label: 'AI Copilot',
                color: AppColors.tradeTeal,
                onTap: () => _push(context, const AiAssistantScreen()),
              ),
              const SizedBox(width: 8),
              _CinemaChip(
                icon: Icons.storage_rounded,
                label: 'Data Inspector',
                color: AppColors.successGreen,
                onTap: () => _push(context, const StorageInspectorScreen()),
              ),
              const SizedBox(width: 8),
              _CinemaChip(
                icon: Icons.monitor_heart_outlined,
                label: 'Server Console',
                color: const Color(0xFF6366F1),
                onTap: () => _push(context, const BackendOpsScreen()),
              ),
            ],
          ),
        ),
      ],
    );

    final shipmentSpotlight = state.hasShipment
        ? _ActiveShipmentCard(
            shipment: state.activeShipment,
            onTap: () => _push(context, const ShipmentTrackingScreen()),
            onPlayJourney: () => _push(context, const LogisticsStoryScreen()),
          )
        : const SizedBox.shrink();

    final recentSection = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
          'Recent',
          actionLabel: 'See all',
          onAction: () => _push(context, const NotificationsScreen()),
        ),
        if (state.notifications.isEmpty)
          const EmptyState(icon: Icons.inbox_outlined, message: 'Nothing new yet')
        else
          for (final n in state.notifications.take(3))
            HoverLift(
              lift: -1.5,
              scale: 1.005,
              child: GlassTile(
                icon: _iconFor(n.category),
                title: n.title,
                subtitle: n.timeAgo,
                color: n.isRead ? Glass.muted(context) : null,
                onTap: () => _push(context, const NotificationsScreen()),
              ),
            ),
      ],
    );

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        bottom: false,
        child: AdaptiveContentFrame(
          maxWidth: 1180,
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
                          Text(
                            _greeting(),
                            style: TextStyle(fontSize: 13.5, color: Glass.muted(context)),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            firstName.isEmpty ? 'Welcome' : firstName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 27,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.8,
                              color: Glass.text(context),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  GlassIconButton(
                    icon: Icons.auto_awesome_rounded,
                    tooltip: 'TradeLink AI',
                    color: AppColors.tradeTeal,
                    size: 38,
                    onPressed: () => _push(context, const AiAssistantScreen()),
                  ),
                  const SizedBox(width: 5),
                  GlassIconButton(
                    icon: Icons.search_rounded,
                    tooltip: 'Search',
                    size: 38,
                    onPressed: () => _push(context, const GlobalSearchScreen()),
                  ),
                  const SizedBox(width: 5),
                  const ThemeToggleButton(size: 38),
                  const SizedBox(width: 5),
                  GlassIconButton(
                    icon: Icons.notifications_none_rounded,
                    tooltip: 'Notifications',
                    size: 38,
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
              const SizedBox(height: 18),

              // Live FX Ticker
              if (state.currencyRates.isNotEmpty) ...[
                fxTicker,
                const SizedBox(height: 14),
              ],

              // Smart Proactive Trade Brief
              if (smartInsights.isNotEmpty) ...[
                SmoothReveal(
                  duration: const Duration(milliseconds: 300),
                  offsetY: 10,
                  child: SmartBriefBanner(
                    insights: smartInsights,
                    onAction: handleInsightAction,
                  ),
                ),
                const SizedBox(height: 14),
              ],

              // Main Dashboard Grid (2-column on web/desktop, stacked on phone)
              if (isWide)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 12,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          heroCard,
                          const SizedBox(height: 14),
                          statsGrid,
                          const SizedBox(height: 18),
                          quickActions,
                        ],
                      ),
                    ),
                    const SizedBox(width: 22),
                    Expanded(
                      flex: 9,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const WorkspaceOnboardingCard(),
                          if (state.hasShipment) ...[
                            shipmentSpotlight,
                            const SizedBox(height: 18),
                          ],
                          recentSection,
                        ],
                      ),
                    ),
                  ],
                )
              else ...[
                heroCard,
                const SizedBox(height: 12),
                statsGrid,
                const SizedBox(height: 18),
                quickActions,
                const SizedBox(height: 18),
                const WorkspaceOnboardingCard(),
                if (state.hasShipment) ...[
                  shipmentSpotlight,
                  const SizedBox(height: 18),
                ],
                recentSection,
              ],
            ],
          ),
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

class _HeroRevenueCard extends StatelessWidget {
  const _HeroRevenueCard({
    required this.label,
    required this.amountValue,
    required this.growth,
    required this.hasActivity,
    required this.sparkline,
    required this.onAskAi,
  });

  final String label;
  final double amountValue;
  final String growth;
  final bool hasActivity;
  final List<double> sparkline;
  final VoidCallback onAskAi;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF06162D), Color(0xFF0B355F), Color(0xFF0E807D)],
        ),
        border: Border.all(
          color: const Color(0xFF5EEAD4).withValues(alpha: 0.38),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF00D4C4).withValues(alpha: 0.20),
            blurRadius: 34,
            offset: const Offset(0, 14),
          ),
          BoxShadow(
            color: const Color(0xFF0B2545).withValues(alpha: 0.32),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      padding: const EdgeInsets.fromLTRB(22, 22, 22, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: Colors.white.withValues(alpha: 0.78),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: (hasActivity ? const Color(0xFF22C55E) : Colors.white)
                      .withValues(alpha: hasActivity ? 0.22 : 0.14),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: (hasActivity ? const Color(0xFF4ADE80) : Colors.white)
                        .withValues(alpha: hasActivity ? 0.4 : 0.24),
                  ),
                ),
                child: Text(
                  hasActivity ? growth : 'Fresh account',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: hasActivity ? const Color(0xFF86EFAC) : Colors.white70,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: AnimatedMoneyCounter(
                  value: amountValue,
                  style: const TextStyle(
                    fontSize: 38,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -1.4,
                    color: Colors.white,
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: onAskAi,
                icon: const Icon(Icons.auto_awesome_rounded, size: 15, color: Color(0xFF5EEAD4)),
                label: const Text(
                  'Ask AI',
                  style: TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w600),
                ),
                style: TextButton.styleFrom(
                  backgroundColor: Colors.white.withValues(alpha: 0.14),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                    side: BorderSide(color: Colors.white.withValues(alpha: 0.2)),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          GlassSparkline(
            values: sparkline,
            color: const Color(0xFF5EEAD4),
            height: 60,
          ),
        ],
      ),
    );
  }
}

class _FxTickerStrip extends StatelessWidget {
  const _FxTickerStrip({required this.rates, required this.onTap});

  final List<CurrencyRateModel> rates;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 36,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: rates.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final r = rates[index];
          final up = r.dailyChangePct >= 0;
          final deltaColor = up ? AppColors.successGreen : AppColors.alertRed;
          return GestureDetector(
            onTap: onTap,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: Glass.fill(context),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Glass.stroke(context)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'USD/${r.code}',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: Glass.text(context),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    r.rateToUsd.toStringAsFixed(2),
                    style: TextStyle(fontSize: 11.5, color: Glass.muted(context)),
                  ),
                  const SizedBox(width: 5),
                  Text(
                    '${up ? '▲' : '▼'}${r.dailyChangePct.abs().toStringAsFixed(2)}%',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: deltaColor,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _ActiveShipmentCard extends StatelessWidget {
  const _ActiveShipmentCard({
    required this.shipment,
    required this.onTap,
    required this.onPlayJourney,
  });

  final ShipmentModel shipment;
  final VoidCallback onTap;
  final VoidCallback onPlayJourney;

  @override
  Widget build(BuildContext context) {
    final accent = statusColor(shipment.status);
    return HoverLift(
      lift: -2,
      child: GlassCard(
        onTap: onTap,
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppColors.tradeTeal.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: const Icon(Icons.directions_boat_rounded, size: 18, color: AppColors.tradeTeal),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Active Shipment',
                        style: TextStyle(fontSize: 12, color: Glass.muted(context)),
                      ),
                      Text(
                        shipment.vesselName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                          color: Glass.text(context),
                        ),
                      ),
                    ],
                  ),
                ),
                StatusPill(shipment.status, color: accent),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: Text(
                    shipment.originPort,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Glass.text(context)),
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 8),
                  child: Icon(Icons.arrow_forward_rounded, size: 14, color: AppColors.tradeTeal),
                ),
                Expanded(
                  child: Text(
                    shipment.destinationPort,
                    maxLines: 1,
                    textAlign: TextAlign.right,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Glass.text(context)),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            GlassProgress(value: shipment.progressPct / 100, color: AppColors.tradeTeal),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${shipment.containerNumber} · ETA ${shipment.etaDate}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11.5, color: Glass.muted(context)),
                  ),
                ),
                TextButton.icon(
                  onPressed: onPlayJourney,
                  icon: const Icon(Icons.play_circle_outline_rounded, size: 15),
                  label: const Text('3D Journey', style: TextStyle(fontSize: 11.5)),
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final List<Color> gradient;
  final VoidCallback onTap;

  const _QuickAction({
    required this.icon,
    required this.label,
    required this.gradient,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: HoverLift(
        lift: -2,
        scale: 1.03,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              children: [
                Container(
                  width: 50,
                  height: 50,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: gradient,
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: gradient.first.withValues(alpha: 0.30),
                        blurRadius: 12,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Icon(icon, size: 22, color: Colors.white),
                ),
                const SizedBox(height: 8),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: Glass.text(context),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CinemaChip extends StatelessWidget {
  const _CinemaChip({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Glass.dark(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: color.withValues(alpha: isDark ? 0.18 : 0.10),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: color.withValues(alpha: isDark ? 0.40 : 0.25)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 15, color: color),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: Glass.text(context),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
