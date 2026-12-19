import 'package:flutter/material.dart';

import '../../state/trade_state.dart';
import '../../theme/app_colors.dart';
import '../../widgets/glass/glass.dart';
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
import '../logistics/14_shipment_tracking_screen.dart';
import '../logistics/15_documents_screen.dart';
import '../logistics/16_customs_hs_screen.dart';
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

/// All modules, grouped, as a calm icon grid.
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
      body: ListView(
        padding: Glass.pagePadding,
        children: [
          for (final entry in groups.entries) ...[
            SectionHeader(entry.key),
            GlassCard(
              padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
              child: Wrap(
                runSpacing: 14,
                children: [
                  for (final m in entry.value) _ModuleIcon(module: m),
                ],
              ),
            ),
            const SizedBox(height: 10),
          ],
        ],
      ),
    );
  }
}

class _ModuleIcon extends StatelessWidget {
  final TradeModule module;

  const _ModuleIcon({required this.module});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, _) {
      final width = (MediaQuery.of(context).size.width - 40 - 12) / 4;
      return SizedBox(
        width: width.clamp(64, 110),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => module.open(context),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: Glass.accent(context).withValues(alpha: Glass.dark(context) ? 0.16 : 0.07),
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: Icon(module.icon, size: 22, color: Glass.accent(context)),
                ),
                const SizedBox(height: 8),
                Text(
                  module.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, color: Glass.text(context)),
                ),
              ],
            ),
          ),
        ),
      );
    });
  }
}

/// Finance tab: one balance card and the six finance modules.
class FinanceHubScreen extends StatelessWidget {
  const FinanceHubScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = TradeStateInherited.of(context);
    final finance = kTradeModules.where((m) => m.group == 'Finance').toList();

    return GlassScaffold(
      title: 'Finance',
      showBack: Navigator.of(context).canPop(),
      body: ListView(
        padding: Glass.pagePadding.copyWith(bottom: 120),
        children: [
          GlassCard(
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Received this month', style: TextStyle(fontSize: 13, color: Glass.muted(context))),
                const SizedBox(height: 6),
                Text(
                  money(state.totalReceived),
                  style: TextStyle(
                    fontSize: 32,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -1,
                    color: Glass.text(context),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    StatusPill('Pending ${compactMoney(state.totalPending)}', color: AppColors.gold),
                    const SizedBox(width: 8),
                    StatusPill('Escrow ${compactMoney(state.escrowBalance)}', color: AppColors.oceanBlue),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          for (final m in finance)
            GlassTile(
              icon: m.icon,
              title: m.title,
              trailing: Icon(Icons.chevron_right_rounded, color: Glass.muted(context)),
              onTap: () => m.open(context),
            ),
        ],
      ),
    );
  }
}
