import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tradelink/screens/insights/backend_ops_screen.dart';
import 'package:tradelink/services/api/tradelink_api_client.dart';
import 'package:tradelink/state/trade_state.dart';

void main() {
  testWidgets('BackendOpsScreen renders cleanly offline without errors', (tester) async {
    final offlineClient = TradeLinkApiClient(baseUrl: '');
    final state = TradeState();
    await tester.pumpWidget(
      TradeStateInherited(
        notifier: state,
        child: MaterialApp(home: BackendOpsScreen(clientOverride: offlineClient)),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Server Console'), findsOneWidget);
    expect(find.text('OFFLINE'), findsOneWidget);
    expect(find.text('Running on local offline engine'), findsOneWidget);
  });
}
