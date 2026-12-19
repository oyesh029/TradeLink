// Screenshot / preview entry point (no Firebase). Build for web:
//   flutter build web -t tool/preview_main.dart -o build/preview
// then open index.html?screen=<name>&dark=1
import 'package:flutter/material.dart';
import 'package:tradelink/screens/access/01_splash_screen.dart';
import 'package:tradelink/screens/access/02_account_type_screen.dart';
import 'package:tradelink/screens/access/02_login_screen.dart';
import 'package:tradelink/screens/core/06_client_profile_screen.dart';
import 'package:tradelink/screens/core/07_supplier_directory_screen.dart';
import 'package:tradelink/screens/deal_cycle/09_inquiries_rfq_screen.dart';
import 'package:tradelink/screens/deal_cycle/10_quotation_builder_screen.dart';
import 'package:tradelink/screens/deal_cycle/11_negotiation_chat_screen.dart';
import 'package:tradelink/screens/deal_cycle/13_order_details_screen.dart';
import 'package:tradelink/screens/finance/19_invoices_screen.dart';
import 'package:tradelink/screens/finance/21_currency_rates_screen.dart';
import 'package:tradelink/screens/finance/29_letter_of_credit_screen.dart';
import 'package:tradelink/screens/insights/22_reports_analytics_screen.dart';
import 'package:tradelink/screens/insights/25_settings_profile_screen.dart';
import 'package:tradelink/screens/insights/privacy_policy_screen.dart';
import 'package:tradelink/screens/logistics/14_shipment_tracking_screen.dart';
import 'package:tradelink/screens/logistics/15_documents_screen.dart';
import 'package:tradelink/screens/logistics/16_customs_hs_screen.dart';
import 'package:tradelink/screens/logistics/28_sanctions_compliance_screen.dart';
import 'package:tradelink/screens/shell/main_shell.dart';
import 'package:tradelink/screens/shell/modules_directory_sheet.dart';
import 'package:tradelink/state/trade_state.dart';
import 'package:tradelink/theme/app_theme.dart';
import 'package:tradelink/widgets/glass/glass.dart';

void main() {
  final params = Uri.base.queryParameters;
  final state = TradeState()..currentUser.darkMode = params['dark'] == '1';
  runApp(_Preview(state: state, screen: params['screen'] ?? 'shell'));
}

class _Preview extends StatelessWidget {
  final TradeState state;
  final String screen;
  const _Preview({required this.state, required this.screen});

  Widget _target() => switch (screen) {
        'splash' => const SplashScreen(),
        'account' => const AccountTypeScreen(),
        'login' => const LoginScreen(),
        'modules' => const ModulesDirectoryScreen(),
        'client' => ClientProfileScreen(client: state.clients.first),
        'suppliers' => const SupplierDirectoryScreen(),
        'rfq' => const InquiriesRfqScreen(),
        'quote' => const QuotationBuilderScreen(),
        'chat' => const NegotiationChatScreen(),
        'order' => OrderDetailsScreen(order: state.orders.first),
        'documents' => const DocumentsScreen(),
        'logistics' => const ShipmentTrackingScreen(),
        'finance' => const FinanceHubScreen(),
        'customs' => const CustomsHsScreen(),
        'compliance' => const SanctionsComplianceScreen(),
        'invoices' => const InvoicesScreen(),
        'fx' => const CurrencyRatesScreen(),
        'lc' => const LetterOfCreditScreen(),
        'reports' => const ReportsAnalyticsScreen(),
        'settings' => const SettingsProfileScreen(),
        'privacy' => const PrivacyPolicyScreen(),
        _ => const MainShell(),
      };

  @override
  Widget build(BuildContext context) {
    final standalone = {'splash', 'account', 'login', 'shell'}.contains(screen);
    return TradeStateInherited(
      notifier: state,
      child: AnimatedBuilder(
        animation: state,
        builder: (context, _) => MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: state.currentUser.darkMode ? ThemeMode.dark : ThemeMode.light,
          builder: (context, child) => GlassBackground(child: child ?? const SizedBox.shrink()),
          // A route factory is required for MaterialApp to create its Navigator.
          onGenerateRoute: (_) => MaterialPageRoute<void>(builder: (_) => _target()),
          onGenerateInitialRoutes: (_) => [
            if (!standalone) MaterialPageRoute<void>(builder: (_) => const SizedBox.shrink()),
            MaterialPageRoute<void>(builder: (_) => _target()),
          ],
        ),
      ),
    );
  }
}
