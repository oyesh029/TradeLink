import 'package:flutter_test/flutter_test.dart';
import 'package:tradelink/models/trade_codecs.dart';
import 'package:tradelink/models/trade_models.dart';
import 'package:tradelink/services/sync/trade_sync.dart';
import 'package:tradelink/state/trade_state.dart';

/// Feeds a [MemorySyncSink]'s stored documents back into [state], the way the
/// Firestore listeners do in production.
void replay(MemorySyncSink sink, TradeState state) {
  for (final name in TradeCollections.all) {
    state.applyRemote(name, Map<String, Json>.from(sink.collections[name] ?? {}));
  }
  if (sink.workspace.isNotEmpty) state.applyWorkspace(sink.workspace);
}

void main() {
  group('Cloud workspace sync', () {
    test('every collection survives an encode → cloud → decode round trip', () async {
      final demo = TradeState();
      final sink = MemorySyncSink();
      demo.exportWorkspace().forEach((name, docs) {
        sink.collections[name] = {for (final e in docs.entries) e.key: e.value};
      });
      sink.workspace = demo.workspaceJson();

      final restored = TradeState()..applyRemote(TradeCollections.orders, {});
      replay(sink, restored);

      expect(restored.orders.map((o) => o.orderNumber), demo.orders.map((o) => o.orderNumber));
      expect(restored.orders.first.milestones.length, demo.orders.first.milestones.length);
      expect(restored.rfqs.map((r) => r.rfqNumber), demo.rfqs.map((r) => r.rfqNumber));
      expect(restored.invoices.map((i) => i.amount), demo.invoices.map((i) => i.amount));
      expect(restored.documents.length, demo.documents.length);
      expect(restored.notifications.length, demo.notifications.length);
      expect(restored.disputes.map((d) => d.claimAmount), demo.disputes.map((d) => d.claimAmount));
      expect(restored.sanctionsRecords.length, demo.sanctionsRecords.length);
      expect(restored.lettersOfCredit.first.discrepancies, demo.lettersOfCredit.first.discrepancies);
      expect(restored.qualityInspections.length, demo.qualityInspections.length);
      expect(restored.chatMessages.length, demo.chatMessages.length);
      expect(
        restored.chatMessages.where((m) => m.counterOffer != null).length,
        demo.chatMessages.where((m) => m.counterOffer != null).length,
      );
      expect(restored.currentQuotation.grandTotal, closeTo(demo.currentQuotation.grandTotal, 0.001));
      expect(restored.activeShipment.containerNumber, demo.activeShipment.containerNumber);
      expect(restored.selectedPaymentMethod, demo.selectedPaymentMethod);
      expect(restored.customsChecklist.length, demo.customsChecklist.length);
    });

    test('mutations are written to the attached backend', () async {
      final state = TradeState();
      final sink = MemorySyncSink();
      state.attachSync(sink, uid: 'uid-1');

      state.markInvoicePaid(state.invoices.first.invoiceId);
      state.sendChatMessage('Can you confirm the ETA?');
      state.advanceOrderMilestone(state.orders.first.orderId);
      state.setPaymentMethod('Letter of Credit');
      state.addQuotationItem(QuotationItem(title: 'LED panel', quantity: 10, unitPrice: 12));
      state.markAllNotificationsRead();
      await Future<void>.delayed(Duration.zero);

      final invoice = sink.collections[TradeCollections.invoices]![state.invoices.first.invoiceId]!;
      expect(invoice['status'], 'Paid');
      final chat = sink.collections[TradeCollections.chatMessages]!.values.single;
      expect(chat['text'], 'Can you confirm the ETA?');
      expect(chat['sortKey'], isA<int>(), reason: 'new records carry a sort key');
      expect(sink.collections[TradeCollections.orders], isNotEmpty);
      expect(sink.workspace['selectedPaymentMethod'], 'Letter of Credit');
      final quote = sink.collections[TradeCollections.quotations]!.values.single;
      expect((quote['items'] as List).last['title'], 'LED panel');
      expect(
        sink.collections[TradeCollections.notifications]!.values.every((n) => n['isRead'] == true),
        isTrue,
      );
    });

    test('nothing is written while offline (no backend attached)', () {
      final state = TradeState();
      final sink = MemorySyncSink();
      state.markInvoicePaid(state.invoices.first.invoiceId);
      expect(sink.log, isEmpty);
      expect(state.isCloudWorkspace, isFalse);
    });

    test('an empty cloud account shows an empty workspace, detaching restores demo data', () {
      final state = TradeState();
      state.attachSync(MemorySyncSink(), uid: 'new-user');
      replay(MemorySyncSink(), state);

      expect(state.cloudReady, isTrue);
      expect(state.hasWorkspaceData, isFalse);
      expect(state.hasShipment, isFalse);
      expect(state.totalMonthlyEarnings, 0);
      expect(state.currentQuotation.items, isEmpty);

      state.detachSync();
      expect(state.isCloudWorkspace, isFalse);
      expect(state.hasWorkspaceData, isTrue);
      expect(state.hasShipment, isTrue);
    });

    test('earnings are recomputed from the cloud ledger', () {
      final state = TradeState();
      state.applyRemote(TradeCollections.ledger, {
        'a': {'clientName': 'A', 'commissionAmount': 1000, 'status': 'Paid', 'sortKey': 2},
        'b': {'clientName': 'B', 'commissionAmount': 250.5, 'status': 'Pending', 'sortKey': 1},
      });
      expect(state.totalReceived, 1000);
      expect(state.totalPending, 250.5);
      expect(state.totalMonthlyEarnings, 1250.5);
      expect(state.ledgerEntries.first.clientName, 'A', reason: 'newest (highest sortKey) first');
    });

    test('decoders tolerate missing and mistyped fields', () {
      final order = TradeCodecs.orderFrom('o1', {'orderValue': 5, 'milestones': 'oops'});
      expect(order.orderValue, 5.0);
      expect(order.milestones, isEmpty);
      final doc = TradeCodecs.documentFrom('d1', {'storagePath': 'uid/file.pdf'});
      expect(doc.storagePath, 'uid/file.pdf');
      expect(doc.status, 'Pending');
    });

    test('offline HS code search matches code prefix and description', () {
      final state = TradeState();
      expect(state.searchLocalHsCodes('8517').single.description, 'Smartphones');
      expect(state.searchLocalHsCodes('rice').single.hsCode, '1006.30');
      expect(state.searchLocalHsCodes(''), hasLength(state.hsCatalog.length));
    });

    test('composite sink fans out to every backend', () async {
      final a = MemorySyncSink();
      final b = MemorySyncSink();
      final sink = CompositeSyncSink([a, b]);
      await sink.upsert('orders', 'x', {'status': 'Shipped'}, sortKey: 1);
      await sink.remove('orders', 'x');
      expect(a.log, ['upsert orders/x', 'remove orders/x']);
      expect(b.log, a.log);
    });
  });
}
