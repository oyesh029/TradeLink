import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tradelink/models/firestore_records.dart';
import 'package:tradelink/screens/deal_cycle/12_orders_screen.dart';
import 'package:tradelink/screens/insights/24_calendar_tasks_screen.dart';
import 'package:tradelink/screens/logistics/15_documents_screen.dart';
import 'package:tradelink/services/user_collection_repository.dart';
import 'package:tradelink/state/trade_state.dart';
import 'package:tradelink/theme/app_theme.dart';
import 'package:tradelink/widgets/glass/drag_drop.dart';

Future<void> _dragTo(WidgetTester tester, Finder from, Finder to) async {
  final start = tester.getCenter(from);
  final end = tester.getCenter(to);
  final gesture = await tester.startGesture(start);
  await tester.pump(const Duration(milliseconds: 80));
  await gesture.moveTo(end);
  await tester.pump(const Duration(milliseconds: 80));
  await gesture.up();
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('OrdersScreen: drags an order onto Delivered pill to update status', (tester) async {
    final state = TradeState();
    final targetOrder = state.orders.firstWhere((o) => o.status != 'Delivered');

    await tester.pumpWidget(
      TradeStateInherited(
        notifier: state,
        child: MaterialApp(theme: AppTheme.lightTheme, home: const OrdersScreen()),
      ),
    );
    await tester.pumpAndSettle();

    final handle = find.byWidgetPredicate(
      (w) => w is GlassDragHandle && w.data == targetOrder,
    );
    final deliveredPill = find.text('Delivered').first;

    await _dragTo(tester, handle, deliveredPill);

    expect(targetOrder.status, 'Delivered');
    expect(targetOrder.progressPct, 100);
    state.dispose();
  });

  testWidgets('DocumentsScreen: drags a document onto Customs pill to recategorize', (tester) async {
    final state = TradeState();
    final doc = state.documents.firstWhere((d) => d.category != 'Customs');

    await tester.pumpWidget(
      TradeStateInherited(
        notifier: state,
        child: MaterialApp(theme: AppTheme.lightTheme, home: const DocumentsScreen()),
      ),
    );
    await tester.pumpAndSettle();

    final handle = find.byWidgetPredicate(
      (w) => w is GlassDragHandle && w.data == doc,
    );
    final customsPill = find.text('Customs').first;

    await _dragTo(tester, handle, customsPill);

    expect(state.documents.firstWhere((d) => d.docId == doc.docId).category, 'Customs');
    state.dispose();
  });

  testWidgets('DocumentsScreen: drags a document onto Drop to Approve zone', (tester) async {
    final state = TradeState();
    final doc = state.documents.first;

    await tester.pumpWidget(
      TradeStateInherited(
        notifier: state,
        child: MaterialApp(theme: AppTheme.lightTheme, home: const DocumentsScreen()),
      ),
    );
    await tester.pumpAndSettle();

    final handle = find.byWidgetPredicate(
      (w) => w is GlassDragHandle && w.data == doc,
    );
    final gesture = await tester.startGesture(tester.getCenter(handle));
    await tester.pump(const Duration(milliseconds: 250));
    final approveZone = find.text('Drop to Approve');
    expect(approveZone, findsOneWidget);
    await gesture.moveTo(tester.getCenter(approveZone));
    await tester.pump(const Duration(milliseconds: 100));
    await gesture.up();
    await tester.pumpAndSettle();

    expect(state.documents.firstWhere((d) => d.docId == doc.docId).status, 'Approved');
    state.dispose();
  });

  testWidgets('CalendarTasksScreen: drags a task from To do to Done', (tester) async {
    final state = TradeState();
    final repo = LocalUserCollection<TaskRecord>(fromFirestore: TaskRecord.fromFirestore);
    List<TaskRecord> latest = const [];
    final sub = repo.watch('u1').listen((items) => latest = items);
    addTearDown(sub.cancel);
    await repo.create('u1', TaskRecord(title: 'Send final B/L', dueText: '5 PM', priority: 'High'));

    await tester.pumpWidget(
      TradeStateInherited(
        notifier: state,
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: CalendarTasksScreen(repository: repo, userIdOverride: 'u1'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final handle = find.byType(GlassDragHandle<TaskRecord>).first;
    final gesture = await tester.startGesture(tester.getCenter(handle));
    await gesture.moveBy(const Offset(0, 24));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    final doneZone = find.text('Drop here to mark Done');
    expect(doneZone, findsOneWidget);
    await gesture.moveTo(tester.getCenter(doneZone));
    await tester.pump(const Duration(milliseconds: 100));
    await gesture.up();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    expect(latest.single.isDone, isTrue);
    state.dispose();
  }, timeout: const Timeout(Duration(seconds: 15)));
}
