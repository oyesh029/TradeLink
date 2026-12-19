import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tradelink/models/firestore_records.dart';
import 'package:tradelink/screens/core/07_supplier_directory_screen.dart';
import 'package:tradelink/screens/insights/24_calendar_tasks_screen.dart';
import 'package:tradelink/services/user_collection_repository.dart';
import 'package:tradelink/state/trade_state.dart';
import 'package:tradelink/theme/app_theme.dart';

SupplierRecord _supplier(String name) => SupplierRecord(
      companyName: name,
      country: 'Pakistan',
      city: 'Karachi',
      category: 'Textiles',
      minOrderValue: 2500,
      leadTimeDays: 10,
    );

Widget _host(TradeState state, Widget child) => TradeStateInherited(
      notifier: state,
      child: MaterialApp(theme: AppTheme.lightTheme, home: child),
    );

void main() {
  group('LocalUserCollection (offline backend)', () {
    test('create, update, delete with newest-first ordering', () async {
      final repo = LocalUserCollection<SupplierRecord>(fromFirestore: SupplierRecord.fromFirestore);
      final first = await repo.create('u1', _supplier('Alpha Cotton'));
      await repo.create('u1', _supplier('Beta Steel'));

      var items = await repo.watch('u1').first;
      expect(items.map((s) => s.companyName), ['Beta Steel', 'Alpha Cotton']);
      expect(items.every((s) => s.id.isNotEmpty && s.createdAt != null), isTrue);

      final alpha = items.firstWhere((s) => s.id == first);
      await repo.update('u1', alpha.copyWith(badge: 'GOLD'));
      items = await repo.watch('u1').first;
      expect(items.firstWhere((s) => s.id == first).badge, 'GOLD');

      await repo.delete('u1', first);
      items = await repo.watch('u1').first;
      expect(items.map((s) => s.companyName), ['Beta Steel']);
    });

    test('keeps each user isolated', () async {
      final repo = LocalUserCollection<TaskRecord>(fromFirestore: TaskRecord.fromFirestore);
      await repo.create('alice', const TaskRecord(title: 'Send LC draft'));
      expect(await repo.watch('bob').first, isEmpty);
      expect((await repo.watch('alice').first).single.title, 'Send LC draft');
    });

    test('streams live changes', () async {
      final repo = LocalUserCollection<TaskRecord>(fromFirestore: TaskRecord.fromFirestore);
      final counts = <int>[];
      final sub = repo.watch('u').listen((items) => counts.add(items.length));
      await Future<void>.delayed(Duration.zero);
      await repo.create('u', const TaskRecord(title: 'Book PSI'));
      await Future<void>.delayed(Duration.zero);
      await sub.cancel();
      expect(counts, [0, 1]);
    });

    test('updating a missing record throws a friendly error', () async {
      final repo = LocalUserCollection<TaskRecord>(fromFirestore: TaskRecord.fromFirestore);
      expect(
        () => repo.update('u', const TaskRecord(id: 'nope', title: 'Ghost')),
        throwsA(isA<RepositoryException>()),
      );
    });
  });

  group('Record mapping', () {
    test('SupplierRecord round-trips through Firestore fields', () {
      final map = _supplier('Gamma Foods').toFirestore();
      expect(map['companyNameLower'], 'gamma foods');
      final back = SupplierRecord.fromFirestore('id-1', map);
      expect(back.companyName, 'Gamma Foods');
      expect(back.leadTimeDays, 10);
      expect(back.minOrderValue, 2500);
    });

    test('validators mirror the security rules', () {
      expect(SupplierRecord.validateName('A'), isNotNull);
      expect(SupplierRecord.validateName('Acme'), isNull);
      expect(SupplierRecord.validateLeadTime('0'), isNotNull);
      expect(SupplierRecord.validateLeadTime('30'), isNull);
      expect(TaskRecord.validateTitle(''), isNotNull);
      expect(const TaskRecord(title: 'x').toggled().isDone, isTrue);
    });
  });

  group('Screens on the repository', () {
    testWidgets('Suppliers screen seeds offline data and removes a supplier', (tester) async {
      final state = TradeState();
      final repo = LocalUserCollection<SupplierRecord>(fromFirestore: SupplierRecord.fromFirestore);

      await tester.pumpWidget(_host(state, SupplierDirectoryScreen(repository: repo, userIdOverride: 'u')));
      await tester.pumpAndSettle();

      final firstName = state.suppliers.first.companyName;
      expect(find.text('Suppliers'), findsOneWidget);
      expect(find.text(firstName), findsOneWidget);

      await tester.tap(find.text(firstName));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Remove supplier'));
      await tester.pumpAndSettle();

      expect(find.text(firstName), findsNothing);
      expect(find.text('Remove supplier'), findsNothing);
    });

    testWidgets('Tasks screen toggles a task through the repository', (tester) async {
      final state = TradeState();
      final repo = LocalUserCollection<TaskRecord>(fromFirestore: TaskRecord.fromFirestore);
      await repo.create('u', const TaskRecord(title: 'Call Hamburg Goods'));

      await tester.pumpWidget(_host(state, CalendarTasksScreen(repository: repo, userIdOverride: 'u')));
      await tester.pumpAndSettle();
      expect(find.text('0 of 1 done'), findsOneWidget);

      await tester.tap(find.text('Call Hamburg Goods'));
      await tester.pumpAndSettle();
      expect(find.text('1 of 1 done'), findsOneWidget);
    });
  });
}
