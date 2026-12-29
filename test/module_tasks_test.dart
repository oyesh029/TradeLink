// Each module does its job: device fallback for the cloud-backed modules,
// the full client flow without a cloud account, and the main action of
// every other module.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tradelink/database/local_database_service.dart';
import 'package:tradelink/models/firestore_client_model.dart';
import 'package:tradelink/models/firestore_records.dart';
import 'package:tradelink/models/trade_models.dart';
import 'package:tradelink/screens/core/05_client_management_screen.dart';
import 'package:tradelink/services/client_firestore_repository.dart';
import 'package:tradelink/services/local_client_repository.dart';
import 'package:tradelink/services/user_collection_repository.dart';
import 'package:tradelink/state/trade_state.dart';
import 'package:tradelink/theme/app_theme.dart';

/// A cloud that refuses everything, like Firestore with rules not published.
class _DeniedClients implements ClientRepository {
  static const _error = ClientRepositoryException('Permission denied.', code: 'permission-denied');
  @override
  Stream<List<FirestoreClient>> watchClients(String uid) => Stream.error(_error);
  @override
  Future<FirestoreClient> createClient(String uid, FirestoreClient client) async => throw _error;
  @override
  Future<void> updateClient(String uid, FirestoreClient client) async => throw _error;
  @override
  Future<void> deleteClient(String uid, String clientId) async => throw _error;
}

class _DeniedTasks implements UserCollectionRepository<TaskRecord> {
  static const _error = RepositoryException('Permission denied.', code: 'permission-denied');
  @override
  Stream<List<TaskRecord>> watch(String uid) => Stream.error(_error);
  @override
  Future<String> create(String uid, TaskRecord item) async => throw _error;
  @override
  Future<void> update(String uid, TaskRecord item) async => throw _error;
  @override
  Future<void> delete(String uid, String id) async => throw _error;
}

FirestoreClient _client(String name, String phone) => FirestoreClient(
      companyName: name,
      contactPerson: 'Sara Khan',
      email: 'sara@example.com',
      phone: phone,
      country: 'Karachi, Pakistan',
      role: ClientRole.exporter,
      status: ClientStatus.active,
      tradeVolumeUsd: 90000,
      totalDeals: 3,
      rating: 4.6,
      isVerified: true,
    );

Future<void> _save(WidgetTester tester, String label) async {
  final button = find.text(label);
  await tester.pumpAndSettle();
  await tester.ensureVisible(button);
  await tester.pumpAndSettle();
  await tester.tap(button);
  await tester.pumpAndSettle();
}

void main() {
  setUp(() async {
    await LocalDatabaseService.instance.initialize();
  });

  group('Cloud modules fall back to the device', () {
    test('clients: a refused cloud switches reads and writes to the device', () async {
      final state = TradeState();
      final repo = FallbackClientRepository(primary: _DeniedClients(), fallback: LocalClientRepository(state));

      final first = await repo.watchClients('uid-1').first;
      expect(first.map((c) => c.companyName), contains('Al Noor Traders LLC'));
      expect(repo.offlineReason.value, isNotNull);

      final saved = await repo.createClient('uid-1', _client('Sindh Rice Mills', '+92 300 7654321'));
      expect(state.clients.first.companyName, 'Sindh Rice Mills');

      await repo.updateClient('uid-1', saved.copyWith(companyName: 'Sindh Rice Exports'));
      expect(state.clients.any((c) => c.companyName == 'Sindh Rice Exports'), isTrue);

      await repo.deleteClient('uid-1', saved.id);
      expect(state.clients.any((c) => c.clientId == saved.id), isFalse);
    });

    test('clients: duplicates are still rejected on the device', () async {
      final repo = LocalClientRepository(TradeState());
      expect(
        () => repo.createClient('u', _client('al noor traders llc', '+92 300 1111111')),
        throwsA(isA<ClientRepositoryException>().having((e) => e.code, 'code', 'duplicate-company')),
      );
    });

    test('clients: no cloud account goes straight to the device', () async {
      final repo = FallbackClientRepository(primary: _DeniedClients(), fallback: LocalClientRepository(TradeState()));
      final list = await repo.watchClients(localUserId).first;
      expect(list, isNotEmpty);
      expect(repo.offlineReason.value, contains('not signed in'));
    });

    test('tasks: a refused cloud keeps the module working', () async {
      final repo = FallbackUserCollection<TaskRecord>(
        primary: _DeniedTasks(),
        fallback: LocalUserCollection<TaskRecord>(fromFirestore: TaskRecord.fromFirestore),
      );
      final stream = repo.watch('uid-1');
      expect(await stream.first, isEmpty);
      expect(repo.isOffline, isTrue);

      final id = await repo.create('uid-1', TaskRecord.fromFirestore('', {'title': 'Call the bank', 'priority': 'High'}));
      final list = await repo.watch('uid-1').first;
      expect(list.single.id, id);
      expect(list.single.title, 'Call the bank');

      repo.retryCloud();
      expect(repo.isOffline, isFalse);
    });

    test('signing in after device mode tries the cloud again', () async {
      final cloud = LocalUserCollection<TaskRecord>(fromFirestore: TaskRecord.fromFirestore);
      final repo = FallbackUserCollection<TaskRecord>(
        primary: cloud,
        fallback: LocalUserCollection<TaskRecord>(fromFirestore: TaskRecord.fromFirestore),
      );
      await repo.watch(localUserId).first;
      expect(repo.isOffline, isTrue);

      await repo.create('real-uid', TaskRecord.fromFirestore('', {'title': 'Book freight'}));
      expect(repo.isOffline, isFalse);
      expect((await cloud.watch('real-uid').first).single.title, 'Book freight');
    });

    test('activeUserId is never empty', () {
      expect(activeUserId(), isNotEmpty);
    });
  });

  testWidgets('Clients: add, edit and delete without a cloud account', (tester) async {
    tester.view.physicalSize = const Size(1080, 2220);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final state = TradeState();

    await tester.pumpWidget(TradeStateInherited(
      notifier: state,
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const ClientManagementScreen()),
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    // Device data shows, and the Add button is there (it used to be hidden).
    expect(find.text('Al Noor Traders LLC'), findsOneWidget);
    await tester.tap(find.text('Add Client'));
    await tester.pumpAndSettle();

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Sindh Rice Mills');
    await tester.enterText(fields.at(1), 'Sara Khan');
    await tester.enterText(fields.at(2), 'sara@sindhrice.pk');
    await tester.enterText(fields.at(3), '+92 300 7654321');
    await tester.enterText(fields.at(4), 'Karachi, Pakistan');
    await tester.enterText(fields.at(5), '90000');
    await tester.enterText(fields.at(6), '3');
    await tester.enterText(fields.at(7), '4.6');
    await _save(tester, 'Save Client');

    expect(tester.takeException(), isNull);
    expect(find.text('Sindh Rice Mills'), findsOneWidget);
    expect(state.clients.first.companyName, 'Sindh Rice Mills');

    // Edit the new client (first row).
    await tester.tap(find.byTooltip('Edit Client').first);
    await tester.pumpAndSettle();
    expect(find.text('Edit Client Record'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).at(0), 'Sindh Rice Exports');
    await _save(tester, 'Update Client Record');
    expect(find.text('Sindh Rice Exports'), findsOneWidget);

    // Delete it.
    await tester.tap(find.byTooltip('Delete Client').first);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ElevatedButton, 'Delete'));
    await tester.pumpAndSettle();
    expect(find.text('Sindh Rice Exports'), findsNothing);
    expect(state.clients.any((c) => c.companyName == 'Sindh Rice Exports'), isFalse);
    await tester.pump(const Duration(seconds: 5));
  });

  group('Every module does its main task', () {
    late TradeState s;
    setUp(() => s = TradeState());

    test('Quotations: add and remove items, change commission', () {
      final before = s.currentQuotation.items.length;
      s.addQuotationItem(s.currentQuotation.items.first);
      expect(s.currentQuotation.items.length, before + 1);
      s.removeQuotationItem(before);
      expect(s.currentQuotation.items.length, before);
      s.updateQuotationCommission(4.5);
      expect(s.currentQuotation.commissionRatePct, 4.5);
    });

    test('Negotiation: send a message and accept a counter-offer', () {
      final before = s.chatMessages.length;
      s.sendChatMessage('  Can you ship by Friday?  ');
      expect(s.chatMessages.length, before + 1);
      expect(s.chatMessages.last.text, 'Can you ship by Friday?');
      s.sendChatMessage('   ');
      expect(s.chatMessages.length, before + 1);

      final offer = s.chatMessages.firstWhere((m) => m.counterOffer != null).counterOffer!;
      s.acceptCounterOffer(offer.offerId);
      expect(offer.status, 'Accepted');
    });

    test('Orders: milestones advance until delivered', () {
      final order = s.orders.firstWhere((o) => o.progressPct < 100);
      for (var i = 0; i < order.milestones.length; i++) {
        s.advanceOrderMilestone(order.orderId);
      }
      expect(order.progressPct, 100);
      expect(order.status, 'Delivered');
    });

    test('Documents: add, update and delete', () {
      final doc = s.documents.first;
      final copy = TradeDocumentModel(
        docId: 'doc-test',
        title: 'Packing List',
        fileName: 'packing_list.pdf',
        category: doc.category,
        sizeKb: 120,
        status: 'Pending',
        uploadDate: doc.uploadDate,
        orderNumber: doc.orderNumber,
      );
      s.addDocument(copy);
      expect(s.documents.any((d) => d.docId == 'doc-test'), isTrue);
      s.deleteDocument('doc-test');
      expect(s.documents.any((d) => d.docId == 'doc-test'), isFalse);
    });

    test('Customs: pick an HS code and tick the checklist', () {
      final item = s.customsChecklist[3].isChecked;
      s.toggleComplianceItem(3);
      expect(s.customsChecklist[3].isChecked, !item);
    });

    test('Calculator: net commission follows deal value and rate', () {
      s.updateCalculator(dealValue: 100000, rate: 2);
      expect(s.calcGrossCommission, 2000);
      expect(s.calcNetCommission, 1800);
    });

    test('Invoices: mark an unpaid invoice as paid', () {
      final inv = s.invoices.firstWhere((i) => i.status != 'Paid');
      s.markInvoicePaid(inv.invoiceId);
      expect(inv.status, 'Paid');
    });

    test('Payments: choose a method and release escrow', () {
      s.setPaymentMethod('Letter of Credit');
      expect(s.selectedPaymentMethod, 'Letter of Credit');
      s.releaseEscrowMilestone();
      expect(s.escrowReleasedPct, 100);
      expect(s.escrowHeldPct, 0);
    });

    test('Alerts: mark all notifications read', () {
      s.markAllNotificationsRead();
      expect(s.notifications.every((n) => n.isRead), isTrue);
    });

    test('Disputes: resolve a dispute', () {
      final d = s.disputes.first;
      s.resolveDispute(d.disputeId, 'Resolved');
      expect(d.status, 'Resolved');
    });

    test('Letters of credit: update status', () {
      final lc = s.lettersOfCredit.first;
      s.updateLcStatus(lc.lcId, 'Paid');
      expect(lc.status, 'Paid');
    });

    test('Clients: update keeps the same record', () async {
      final c = s.clients.first;
      final repo = LocalClientRepository(s);
      final record = LocalClientRepository.toRecord(c).copyWith(paymentTerms: 'TT 50% advance');
      await repo.updateClient('u', record);
      expect(s.clients.first.clientId, c.clientId);
      expect(s.clients.first.paymentTerms, 'TT 50% advance');
      expect(s.clients.first.notes, c.notes);
    });
  });
}
