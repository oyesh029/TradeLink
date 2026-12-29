import 'package:flutter/material.dart';

import '../../state/trade_state.dart';
import '../../theme/app_colors.dart';
import '../../widgets/glass/glass.dart';
import '../../widgets/glass/hover_fx.dart';
import '../../widgets/layout/responsive_layout.dart';
import '../core/05_client_management_screen.dart';
import '../core/07_supplier_directory_screen.dart';
import '../core/08_product_catalog_screen.dart';
import '../deal_cycle/09_inquiries_rfq_screen.dart';
import '../deal_cycle/10_quotation_builder_screen.dart';
import '../deal_cycle/11_negotiation_chat_screen.dart';
import '../deal_cycle/12_orders_screen.dart';
import '../deal_cycle/26_dispute_arbitration_screen.dart';
import '../deal_cycle/31_quality_inspection_screen.dart';
import '../finance/17_commission_calculator_screen.dart';
import '../finance/18_earnings_ledger_screen.dart';
import '../finance/19_invoices_screen.dart';
import '../finance/20_payments_screen.dart';
import '../finance/21_currency_rates_screen.dart';
import '../finance/29_letter_of_credit_screen.dart';
import '../insights/22_reports_analytics_screen.dart';
import '../insights/23_notifications_screen.dart';
import '../insights/24_calendar_tasks_screen.dart';
import '../insights/25_settings_profile_screen.dart';
import '../insights/ai_assistant_screen.dart';
import '../logistics/14_shipment_tracking_screen.dart';
import '../logistics/15_documents_screen.dart';
import '../logistics/16_customs_hs_screen.dart';
import '../logistics/logistics_story_screen.dart';
import '../logistics/visual_showcase_studio_screen.dart';
import '../logistics/27_maritime_weather_radar_screen.dart';
import '../logistics/28_sanctions_compliance_screen.dart';
import '../logistics/30_container_freight_screen.dart';

/// One entry of the module registry.
class TradeModule {
  final String group;
  final String title;
  final IconData icon;
  final WidgetBuilder builder;

  const TradeModule(this.group, this.title, this.icon, this.builder);

  void open(BuildContext context) =>
      Navigator.push(context, MaterialPageRoute(builder: builder));
}

/// Single source of truth for every module, grouped for the directory.
final List<TradeModule> kTradeModules = [
  TradeModule('Core', 'Clients', Icons.people_outline_rounded, (_) => const ClientManagementScreen()),
  TradeModule('Core', 'Suppliers', Icons.factory_outlined, (_) => const SupplierDirectoryScreen()),
  TradeModule('Core', 'Products', Icons.inventory_2_outlined, (_) => const ProductCatalogScreen()),
  TradeModule('Deals', 'Inquiries', Icons.mark_email_unread_outlined, (_) => const InquiriesRfqScreen()),
  TradeModule('Deals', 'Quotations', Icons.request_quote_outlined, (_) => const QuotationBuilderScreen()),
  TradeModule('Deals', 'Negotiation', Icons.forum_outlined, (_) => const NegotiationChatScreen()),
  TradeModule('Deals', 'Orders', Icons.receipt_long_outlined, (_) => const OrdersScreen()),
  TradeModule('Deals', 'Inspections', Icons.fact_check_outlined, (_) => const QualityInspectionScreen()),
  TradeModule('Deals', 'Disputes', Icons.gavel_rounded, (_) => const DisputeArbitrationScreen()),
  TradeModule('Logistics', 'Shipments', Icons.directions_boat_outlined, (_) => const ShipmentTrackingScreen()),
  TradeModule('Logistics', 'Trade Journey', Icons.movie_filter_outlined, (_) => const LogisticsStoryScreen()),
  TradeModule('Logistics', 'Render Studio', Icons.blur_on_rounded, (_) => const VisualShowcaseStudioScreen()),
  TradeModule('Logistics', 'Documents', Icons.folder_outlined, (_) => const DocumentsScreen()),
  TradeModule('Logistics', 'Customs', Icons.policy_outlined, (_) => const CustomsHsScreen()),
  TradeModule('Logistics', 'Freight', Icons.view_in_ar_outlined, (_) => const ContainerFreightScreen()),
  TradeModule('Logistics', 'Ports', Icons.radar_rounded, (_) => const MaritimeWeatherRadarScreen()),
  TradeModule('Logistics', 'Compliance', Icons.verified_user_outlined, (_) => const SanctionsComplianceScreen()),
  TradeModule('Finance', 'Earnings', Icons.account_balance_wallet_outlined, (_) => const EarningsLedgerScreen()),
  TradeModule('Finance', 'Calculator', Icons.calculate_outlined, (_) => const CommissionCalculatorScreen()),
  TradeModule('Finance', 'Invoices', Icons.description_outlined, (_) => const InvoicesScreen()),
  TradeModule('Finance', 'Payments', Icons.swap_horiz_rounded, (_) => const PaymentsScreen()),
  TradeModule('Finance', 'FX Rates', Icons.currency_exchange_rounded, (_) => const CurrencyRatesScreen()),
  TradeModule('Finance', 'Letters of Credit', Icons.account_balance_outlined, (_) => const LetterOfCreditScreen()),
  TradeModule('Insights', 'TradeLink AI', Icons.auto_awesome_rounded, (_) => const AiAssistantScreen()),
  TradeModule('Insights', 'Reports', Icons.insights_rounded, (_) => const ReportsAnalyticsScreen()),
  TradeModule('Insights', 'Calendar', Icons.event_note_outlined, (_) => const CalendarTasksScreen()),
  TradeModule('Insights', 'Alerts', Icons.notifications_none_rounded, (_) => const NotificationsScreen()),
  TradeModule('Insights', 'Settings', Icons.tune_rounded, (_) => const SettingsProfileScreen()),
];

/// Kept for backwards compatibility with older imports.
class ModulesDirectorySheet extends StatelessWidget {
  const ModulesDirectorySheet({super.key});

  @override
  Widget build(BuildContext context) => const ModulesDirectoryScreen();
}

Color _groupAccent(String group) => switch (group) {
      'Core' => AppColors.oceanBlue,
      'Deals' => AppColors.tradeTeal,
      'Logistics' => const Color(0xFF0EA5E9),
      'Finance' => AppColors.gold,
      'Insights' => const Color(0xFF6366F1),
      _ => AppColors.tradeTeal,
    };

/// All modules, grouped, as a color-coded responsive icon grid.
class ModulesDirectoryScreen extends StatelessWidget {
  const ModulesDirectoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final groups = <String, List<TradeModule>>{};
    for (final m in kTradeModules) {
      groups.putIfAbsent(m.group, () => []).add(m);
    }

    return GlassScaffold(
      title: 'All modules',
      subtitle: '${kTradeModules.length} connected trade tools',
      body: AdaptiveContentFrame(
        maxWidth: 1080,
        child: ListView(
          padding: Glass.pagePadding,
          children: [
            for (final entry in groups.entries) ...[
              SectionHeader(entry.key),
              GlassCard(
                radius: 22,
                padding: const EdgeInsets.all(14),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final cols = constraints.maxWidth >= 720
                        ? 6
                        : (constraints.maxWidth >= 480 ? 4 : 3);
                    final tileWidth = (constraints.maxWidth - (cols - 1) * 10) / cols;
                    final accent = _groupAccent(entry.key);
                    return Wrap(
                      spacing: 10,
                      runSpacing: 14,
                      children: [
                        for (final m in entry.value)
                          SizedBox(
                            width: tileWidth,
                            child: _ModuleIcon(module: m, accent: accent),
                          ),
                      ],
                    );
                  },
                ),
              ),
              const SizedBox(height: 12),
            ],
          ],
        ),
      ),
    );
  }
}

class _ModuleIcon extends StatelessWidget {
  final TradeModule module;
  final Color accent;

  const _ModuleIcon({required this.module, required this.accent});

  @override
  Widget build(BuildContext context) {
    final isDark = Glass.dark(context);
    return HoverLift(
      lift: -2,
      scale: 1.03,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => module.open(context),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
          child: Column(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: isDark ? 0.20 : 0.10),
                  borderRadius: BorderRadius.circular(15),
                  border: Border.all(color: accent.withValues(alpha: isDark ? 0.34 : 0.22)),
                ),
                child: Icon(module.icon, size: 22, color: accent),
              ),
              const SizedBox(height: 8),
              Text(
                module.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Glass.text(context),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Finance tab: executive treasury balance card and the six finance modules.
class FinanceHubScreen extends StatelessWidget {
  const FinanceHubScreen({super.key});

  static const _financeDescriptions = <String, (String, Color)>{
    'Earnings': ('Commission ledger, payouts & monthly splits', AppColors.successGreen),
    'Calculator': ('Instant agent fee & margin estimator', AppColors.tradeTeal),
    'Invoices': ('Receivables, aging summary & CSV exports', AppColors.oceanBlue),
    'Payments': ('Wire transfers, receipts & settlement status', Color(0xFF0EA5E9)),
    'FX Rates': ('Live multi-currency conversion desk', AppColors.gold),
    'Letters of Credit': ('Issuance tracking, UCP 600 & bank terms', Color(0xFF6366F1)),
  };

  @override
  Widget build(BuildContext context) {
    final state = TradeStateInherited.of(context);
    final finance = kTradeModules.where((m) => m.group == 'Finance').toList();

    return GlassScaffold(
      title: 'Finance',
      showBack: Navigator.of(context).canPop(),
      body: AdaptiveContentFrame(
        maxWidth: 960,
        child: ListView(
          padding: Glass.pagePadding.copyWith(bottom: 120),
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(24),
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFF091A32), Color(0xFF10375C), Color(0xFF0F766E)],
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
                      const Expanded(
                        child: Text(
                          'TREASURY & SETTLEMENT',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.3,
                            color: Color(0xFF99F6E4),
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Text(
                          'USD Ledger',
                          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Colors.white),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    money(state.totalReceived),
                    style: const TextStyle(
                      fontSize: 34,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -1.1,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Received this month',
                    style: TextStyle(fontSize: 13, color: Colors.white.withValues(alpha: 0.78)),
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 10,
                    runSpacing: 8,
                    children: [
                      _TreasuryPill('Pending', compactMoney(state.totalPending), AppColors.gold),
                      _TreasuryPill('Escrow', compactMoney(state.escrowBalance), const Color(0xFF38BDF8)),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            const SectionHeader('Finance desk'),
            for (final m in finance)
              HoverLift(
                lift: -1.5,
                scale: 1.005,
                child: GlassTile(
                  icon: m.icon,
                  title: m.title,
                  subtitle: _financeDescriptions[m.title]?.$1,
                  color: _financeDescriptions[m.title]?.$2 ?? AppColors.gold,
                  trailing: Icon(Icons.chevron_right_rounded, color: Glass.muted(context)),
                  onTap: () => m.open(context),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _TreasuryPill extends StatelessWidget {
  const _TreasuryPill(this.label, this.value, this.color);

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.20),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.45)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(width: 7, height: 7, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
          const SizedBox(width: 7),
          Text(
            '$label $value',
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Colors.white),
          ),
        ],
      ),
    );
  }
}
