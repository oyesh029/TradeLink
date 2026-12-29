import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tradelink/models/trade_models.dart';
import 'package:tradelink/screens/core/04_dashboard_screen.dart';
import 'package:tradelink/screens/deal_cycle/11_negotiation_chat_screen.dart';
import 'package:tradelink/screens/finance/18_earnings_ledger_screen.dart';
import 'package:tradelink/screens/finance/20_payments_screen.dart';
import 'package:tradelink/screens/insights/22_reports_analytics_screen.dart';
import 'package:tradelink/state/trade_state.dart';

void main() {
  test('Fresh non-demo user starts from zero across all account metrics', () {
    final state = TradeState();
    // Pre-existing demo account starts with showcase numbers
    expect(state.orders, isNotEmpty);
    expect(state.totalMonthlyEarnings, greaterThan(0));

    final freshUser = UserProfile(
      userId: 'usr-fresh-999',
      fullName: 'Sara Malik',
      email: 'sara@freshcorp.pk',
      companyName: 'Fresh Corp',
      phone: '+923001234567',
      role: UserRole.agent,
      accountTier: 'Standard',
    );

    state.setCurrentUser(freshUser);

    expect(state.clients, isEmpty);
    expect(state.suppliers, isEmpty);
    expect(state.products, isEmpty);
    expect(state.rfqs, isEmpty);
    expect(state.orders, isEmpty);
    expect(state.invoices, isEmpty);
    expect(state.documents, isEmpty);
    expect(state.ledgerEntries, isEmpty);
    expect(state.notifications, isEmpty);
    expect(state.tasks, isEmpty);
    expect(state.disputes, isEmpty);
    expect(state.sanctionsRecords, isEmpty);
    expect(state.lettersOfCredit, isEmpty);
    expect(state.qualityInspections, isEmpty);
    expect(state.chatMessages, isEmpty);
    expect(state.hasShipment, isFalse);

    expect(state.totalMonthlyEarnings, 0.0);
    expect(state.monthlyGrowthPct, 0.0);
    expect(state.totalReceived, 0.0);
    expect(state.totalPending, 0.0);
    expect(state.escrowBalance, 0.0);
    expect(state.escrowReleasedPct, 0.0);
    expect(state.escrowHeldPct, 0.0);
    expect(state.calcDealValue, 0.0);

    // Public market reference data stays available
    expect(state.currencyRates, isNotEmpty);
    expect(state.hsCatalog, isNotEmpty);
    expect(state.ports, isNotEmpty);

    // Switching back to a running demo account restores its data
    state.setCurrentUser(
      UserProfile(
        userId: 'usr-001',
        fullName: 'Awais Ahmad',
        email: 'awais@tradelink.pk',
        companyName: 'Noor Trader',
        phone: '03000000000',
        role: UserRole.agent,
        accountTier: 'Premium Agent',
      ),
    );
    expect(state.orders, isNotEmpty);
    expect(state.invoices, isNotEmpty);
    expect(state.totalMonthlyEarnings, greaterThan(0));
  });

  testWidgets('Dashboard and Reports show real zeros for a freshly registered account', (tester) async {
    final state = TradeState();
    state.setCurrentUser(
      UserProfile(
        userId: 'usr-new-account-1',
        fullName: 'Ali Raza',
        email: 'ali@newtrade.pk',
        companyName: 'New Trade',
        phone: '+923009998877',
        role: UserRole.agent,
        accountTier: 'Standard',
      ),
    );

    await tester.pumpWidget(
      TradeStateInherited(
        notifier: state,
        child: const MaterialApp(home: DashboardScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('\$0'), findsWidgets);
    expect(find.text('Fresh account'), findsOneWidget);
    expect(find.text('\$12,430'), findsNothing);
    expect(find.text('+14.2%'), findsNothing);

    await tester.pumpWidget(
      TradeStateInherited(
        notifier: state,
        child: const MaterialApp(home: ReportsAnalyticsScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Zero'), findsOneWidget);
    expect(find.textContaining('No closed deals yet'), findsOneWidget);
    expect(find.text('UAE · Dubai / Jebel Ali'), findsNothing);
  });

  testWidgets('Earnings, Payments, and Negotiation show truthful empty zero states on fresh accounts', (tester) async {
    final state = TradeState();
    state.setCurrentUser(
      UserProfile(
        userId: 'usr-new-account-2',
        fullName: 'Hina Tariq',
        email: 'hina@newtrade.pk',
        companyName: 'New Trade 2',
        phone: '+923001112233',
        role: UserRole.agent,
        accountTier: 'Standard',
      ),
    );

    // Earnings Ledger
    await tester.pumpWidget(
      TradeStateInherited(
        notifier: state,
        child: const MaterialApp(home: EarningsLedgerScreen()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Fresh account'), findsOneWidget);
    expect(find.text('\$0'), findsWidgets);
    expect(find.textContaining('No commission entries yet'), findsOneWidget);
    expect(find.text('+14.2%'), findsNothing);

    // Payments / Escrow
    await tester.pumpWidget(
      TradeStateInherited(
        notifier: state,
        child: const MaterialApp(home: PaymentsScreen()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Fresh account'), findsOneWidget);
    expect(find.text('All funds released'), findsNothing);
    expect(find.textContaining('No active escrow funds yet'), findsOneWidget);

    // Negotiation Chat
    await tester.pumpWidget(
      TradeStateInherited(
        notifier: state,
        child: const MaterialApp(home: NegotiationChatScreen()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('No active quote'), findsOneWidget);
    expect(find.textContaining('No messages yet'), findsOneWidget);
  });

  test('3-scenario lifecycle: New=Zero, Existing=Real Live Data, Demo=Big Numbers', () {
    final state = TradeState();

    // Scenario 1: Fresh account starts strictly at zero
    final existingUser = UserProfile(
      userId: 'usr-real-existing-1',
      fullName: 'Bilal Ahmed',
      email: 'bilal@realtrade.pk',
      companyName: 'Real Trade Co',
      phone: '+923001230000',
      role: UserRole.agent,
      accountTier: 'Standard',
    );
    state.setCurrentUser(existingUser);
    expect(state.totalMonthlyEarnings, 0.0);
    expect(state.orders, isEmpty);
    expect(state.invoices, isEmpty);

    // Existing account accumulates real live numbers
    state.invoices.add(
      InvoiceModel(
        invoiceId: 'inv-real-1',
        invoiceNumber: 'INV-9001',
        clientName: 'Gulf Partner',
        amount: 4500.0,
        issueDate: '27 Dec',
        dueDate: '10 Jan',
        status: 'Unpaid',
      ),
    );
    state.markInvoicePaid('inv-real-1');
    final expectedCommission = double.parse((4500.0 * state.calcCommissionRate / 100).toStringAsFixed(2));
    expect(state.totalPending, expectedCommission);
    expect(state.totalMonthlyEarnings, expectedCommission);

    // Logout & switch to Demo via loginAsRole -> big showcase numbers restored!
    state.logout();
    state.loginAsRole(UserRole.agent);
    expect(state.totalMonthlyEarnings, greaterThan(10000.0));
    expect(state.orders.length, greaterThan(1));

    // Log back into the already-existing account -> exact real live numbers restored!
    state.logout();
    state.setCurrentUser(existingUser);
    expect(state.totalPending, expectedCommission);
    expect(state.totalMonthlyEarnings, expectedCommission);
    expect(state.invoices.length, 1);
    expect(state.invoices.first.invoiceNumber, 'INV-9001');

    // Switch to a brand-new account -> strictly zero again (zero cross-account leak!)
    state.setCurrentUser(
      UserProfile(
        userId: 'usr-brand-new-2',
        fullName: 'Sana Noor',
        email: 'sana@brandnew.pk',
        companyName: 'Brand New Co',
        phone: '+923009990001',
        role: UserRole.agent,
        accountTier: 'Standard',
      ),
    );
    expect(state.totalMonthlyEarnings, 0.0);
    expect(state.totalReceived, 0.0);
    expect(state.invoices, isEmpty);
    expect(state.orders, isEmpty);
  });
}
