import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tradelink/database/local_database_service.dart';
import 'package:tradelink/models/firestore_records.dart';
import 'package:tradelink/screens/insights/global_search_screen.dart';
import 'package:tradelink/services/csv_export.dart';
import 'package:tradelink/services/user_collection_repository.dart';
import 'package:tradelink/state/trade_state.dart';
import 'package:tradelink/theme/app_theme.dart';

void main() {
  setUp(() async {
    await LocalDatabaseService.instance.initialize();
  });

  group('Paying an invoice', () {
    test('books the commission, updates earnings and raises an alert', () {
      final s = TradeState();
      final inv = s.invoices.firstWhere((i) => i.status != 'Paid');
      final pendingBefore = s.totalPending;
      final ledgerBefore = s.ledgerEntries.length;
      final expected = inv.amount * s.calcCommissionRate / 100;

      s.markInvoicePaid(inv.invoiceId);

      expect(inv.status, 'Paid');
      expect(s.ledgerEntries.length, ledgerBefore + 1);
      final entry = s.ledgerEntries.first;
      expect(entry.orderNumber, inv.invoiceNumber);
      expect(entry.commissionAmount, closeTo(expected, 0.01));
      expect(entry.status, 'Pending');
      expect(s.totalPending, closeTo(pendingBefore + expected, 0.01));
      expect(s.notifications.first.title, contains(inv.invoiceNumber));
      expect(s.notifications.first.isRead, isFalse);
    });

    test('twice books nothing new', () {
      final s = TradeState();
      final inv = s.invoices.firstWhere((i) => i.status != 'Paid');
      s.markInvoicePaid(inv.invoiceId);
      final ledger = s.ledgerEntries.length;
      final alerts = s.notifications.length;
      s.markInvoicePaid(inv.invoiceId);
      expect(s.ledgerEntries.length, ledger);
      expect(s.notifications.length, alerts);
    });
  });

  group('Global search', () {
    test('finds records of every kind, all words must match', () {
      final s = TradeState();
      final order = s.orders.first;
      final hits = searchTrade(s, '${order.buyerName.split(' ').first} ${order.orderNumber}');
      expect(hits.any((h) => h.kind == 'Order' && h.title.startsWith(order.orderNumber)), isTrue);

      expect(searchTrade(s, 'al noor').any((h) => h.kind == 'Client'), isTrue);
      expect(searchTrade(s, s.invoices.first.invoiceNumber).first.kind, 'Invoice');
      expect(searchTrade(s, s.activeShipment.containerNumber).single.kind, 'Shipment');
      expect(searchTrade(s, 'invoices').any((h) => h.kind == 'Module'), isTrue);
      expect(searchTrade(s, 'zzzz-nothing'), isEmpty);
      expect(searchTrade(s, '   '), isEmpty);
    });

    testWidgets('screen shows results and opens one', (tester) async {
      await tester.pumpWidget(TradeStateInherited(
        notifier: TradeState(),
        child: MaterialApp(theme: AppTheme.lightTheme, home: const GlobalSearchScreen()),
      ));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'al noor');
      await tester.pump(const Duration(milliseconds: 260));
      await tester.pumpAndSettle();
      expect(find.textContaining('result'), findsOneWidget);
      await tester.tap(find.text('Al Noor Traders LLC').first);
      await tester.pumpAndSettle();
      expect(find.text('Al Noor Traders LLC'), findsWidgets);
      expect(tester.takeException(), isNull);
    });
  });

  group('CSV export', () {
    test('quotes commas, quotes and line breaks; ends lines with CRLF', () {
      final csv = toCsv(['Name', 'Note'], [
        ['Al Noor, LLC', 'Said "hi"'],
        ['Plain', 'Two\nlines'],
        ['Num', 42.5],
      ]);
      expect(
        csv,
        'Name,Note\r\n"Al Noor, LLC","Said ""hi"""\r\nPlain,"Two\nlines"\r\nNum,42.5\r\n',
      );
    });
  });

  test('Device-mode records survive a restart', () async {
    final first = LocalUserCollection<TaskRecord>(fromFirestore: TaskRecord.fromFirestore, storageKey: 'tasks-test');
    await first.watch('u1').first;
    final id = await first.create('u1', TaskRecord.fromFirestore('', {'title': 'Renew import licence', 'priority': 'Urgent'}));

    // A new instance (the app restarted) reads the saved records.
    final second = LocalUserCollection<TaskRecord>(fromFirestore: TaskRecord.fromFirestore, storageKey: 'tasks-test');
    second.seedIfEmpty('u1', [TaskRecord.fromFirestore('', {'title': 'Starter task'})]);
    final restored = await second.watch('u1').skip(1).first;
    expect(restored.single.id, id);
    expect(restored.single.title, 'Renew import licence');
    expect(restored.single.priority, 'Urgent');

    await second.delete('u1', id);
    final third = LocalUserCollection<TaskRecord>(fromFirestore: TaskRecord.fromFirestore, storageKey: 'tasks-test');
    third.seedIfEmpty('u1', [TaskRecord.fromFirestore('', {'title': 'Starter task'})]);
    final afterDelete = await third.watch('u1').skip(1).first;
    expect(afterDelete, isEmpty, reason: 'a saved empty list must not bring the starter data back');
  });
}
