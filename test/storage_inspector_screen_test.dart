import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tradelink/screens/insights/storage_inspector_screen.dart';
import 'package:tradelink/state/trade_state.dart';

void main() {
  testWidgets('StorageInspectorScreen displays all 4 storage layers and tabs cleanly', (tester) async {
    tester.view.physicalSize = const Size(390 * 2, 1200 * 2);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final state = TradeState();
    await tester.pumpWidget(
      TradeStateInherited(
        notifier: state,
        child: const MaterialApp(home: StorageInspectorScreen()),
      ),
    );
    await tester.pumpAndSettle();

    final mainScroll = find.byType(Scrollable).first;
    expect(find.text('Storage Inspector'), findsOneWidget);
    expect(find.text('Argon2id'), findsOneWidget);
    expect(find.text('Local SQLite Database'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Pure-Dart Backend Server'), 200, scrollable: mainScroll);
    expect(find.text('Pure-Dart Backend Server'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Firebase Firestore'), 200, scrollable: mainScroll);
    expect(find.text('Firebase Firestore'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Supabase Postgres & Storage'), 200, scrollable: mainScroll);
    expect(find.text('Supabase Postgres & Storage'), findsOneWidget);

    await tester.drag(find.byType(ListView).first, const Offset(0, 600));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Users'));
    await tester.pumpAndSettle();
    expect(find.text('SQLite · users (hashes redacted)'), findsOneWidget);

    await tester.tap(find.text('Clients'));
    await tester.pumpAndSettle();
    expect(find.text('SQLite · clients'), findsOneWidget);
  });
}
