import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tradelink/core/intelligence/smart_insights.dart';
import 'package:tradelink/screens/core/04_dashboard_screen.dart';
import 'package:tradelink/state/trade_state.dart';

void main() {
  test('SmartInsightsEngine gives onboarding tips for fresh zero accounts', () {
    final state = TradeState();
    state.resetToEmptyWorkspace();

    final insights = SmartInsightsEngine.analyze(state);
    expect(insights, isNotEmpty);
    expect(insights.first.kind, InsightKind.onboarding);
    expect(insights.first.title, contains('\$0'));
  });

  test('SmartInsightsEngine prioritizes overdue invoices on active accounts', () {
    final state = TradeState();
    final insights = SmartInsightsEngine.analyze(state);
    expect(insights, isNotEmpty);
    expect(insights.first.kind, InsightKind.overdueInvoice);
    expect(insights.any((i) => i.kind == InsightKind.shipment), isTrue);
  });

  testWidgets('Dashboard renders SmartBriefBanner and cycles insights smoothly', (tester) async {
    final state = TradeState();
    await tester.pumpWidget(
      TradeStateInherited(
        notifier: state,
        child: const MaterialApp(home: DashboardScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('ACTION NEEDED'), findsOneWidget);
    final nextBtn = find.byTooltip('Next insight');
    expect(nextBtn, findsOneWidget);

    await tester.tap(nextBtn);
    await tester.pumpAndSettle();
    expect(find.text('LIVE VOYAGE'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
