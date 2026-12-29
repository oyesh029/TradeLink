import '../../state/trade_state.dart';
import 'rag_engine.dart';
import 'rag_models.dart';

/// Flutter-side bridge indexing live [TradeState] records into [HybridRagEngine].
///
/// Kept in its own file so `rag_engine.dart` remains **100% pure Dart** and can
/// run directly on the standalone server VM (`dart run bin/tradelink_server.dart`)
/// without pulling in `package:flutter` / `dart:ui`.
extension RagWorkspaceSync on HybridRagEngine {
  /// Indexes live records from the user's [TradeState] so the assistant can
  /// answer questions about their actual clients, orders, invoices, FX, etc.
  void syncWorkspace(TradeState state) {
    final docs = <RagDocument>[];

    // Summary metrics
    final activeDeals = state.orders
        .where((o) => o.status != 'Delivered' && o.status != 'Cancelled')
        .length;
    final openInvoices =
        state.invoices.where((i) => i.status != 'Paid').toList();
    final overdueInvoices =
        state.invoices.where((i) => i.status == 'Overdue').toList();
    final receivable = openInvoices.fold<double>(0, (s, i) => s + i.amount);

    docs.add(RagDocument(
      id: 'ws-summary',
      title: 'My Workspace Summary',
      category: 'Live Workspace',
      isLiveWorkspace: true,
      moduleRouteName: 'Reports',
      tags: ['dashboard', 'earnings', 'commission', 'overdue', 'summary', 'my', 'deals'],
      content:
          'Monthly earnings/commission: \$${state.totalMonthlyEarnings.toStringAsFixed(0)} '
          '(growth +${state.monthlyGrowthPct.toStringAsFixed(1)}%). '
          'Active deals: $activeDeals. Total clients: ${state.clients.length}. '
          'Open invoices: ${openInvoices.length} totaling \$${receivable.toStringAsFixed(0)}. '
          'Overdue invoices: ${overdueInvoices.length}'
          '${overdueInvoices.isNotEmpty ? " (${overdueInvoices.map((i) => "${i.invoiceNumber} ${i.clientName} \$${i.amount.toStringAsFixed(0)}").join(", ")})" : ""}.',
    ));

    if (state.clients.isNotEmpty) {
      final clientLines = state.clients
          .map((c) =>
              '${c.companyName} (${c.role}, ${c.country}, contact ${c.contactPerson}, volume \$${c.tradeVolumeUsd.toStringAsFixed(0)}, status ${c.status})')
          .join('. ');
      docs.add(RagDocument(
        id: 'ws-clients',
        title: 'My Clients & Partners',
        category: 'Live Workspace',
        isLiveWorkspace: true,
        moduleRouteName: 'Clients',
        tags: ['client', 'clients', 'partner', 'buyer', 'seller', 'importer', 'exporter', 'my'],
        content: clientLines,
      ));
    }

    if (state.orders.isNotEmpty) {
      final orderLines = state.orders
          .map((o) =>
              '${o.orderNumber}: ${o.productSummary} between ${o.buyerName} and ${o.sellerName}, value \$${o.orderValue.toStringAsFixed(0)}, status ${o.status}')
          .join('. ');
      docs.add(RagDocument(
        id: 'ws-orders',
        title: 'My Active & Past Orders',
        category: 'Live Workspace',
        isLiveWorkspace: true,
        moduleRouteName: 'Orders',
        tags: ['order', 'orders', 'deal', 'deals', 'po', 'my'],
        content: orderLines,
      ));
    }

    if (state.invoices.isNotEmpty) {
      final invLines = state.invoices
          .map((i) =>
              '${i.invoiceNumber} for ${i.clientName}: \$${i.amount.toStringAsFixed(0)}, status ${i.status}')
          .join('. ');
      docs.add(RagDocument(
        id: 'ws-invoices',
        title: 'My Invoices',
        category: 'Live Workspace',
        isLiveWorkspace: true,
        moduleRouteName: 'Invoices',
        tags: ['invoice', 'invoices', 'overdue', 'unpaid', 'paid', 'receivable', 'my'],
        content: invLines,
      ));
    }

    if (state.hasShipment) {
      final sh = state.activeShipment;
      docs.add(RagDocument(
        id: 'ws-shipment',
        title: 'My Active Shipment',
        category: 'Live Workspace',
        isLiveWorkspace: true,
        moduleRouteName: 'Shipments',
        tags: ['shipment', 'container', 'vessel', 'bl', 'tracking', 'eta', 'port', 'my'],
        content:
            'Container ${sh.containerNumber} on vessel ${sh.vesselName} (B/L ${sh.blNumber}) '
            'from ${sh.originPort} to ${sh.destinationPort}. Status: ${sh.status}. ETA: ${sh.etaDate}.',
      ));
    }

    if (state.currencyRates.isNotEmpty) {
      final fxLines = state.currencyRates
          .map((r) =>
              '1 USD = ${r.rateToUsd} ${r.code} (${r.name}, daily change ${r.dailyChangePct >= 0 ? "+" : ""}${r.dailyChangePct}%)')
          .join('. ');
      docs.add(RagDocument(
        id: 'ws-fx',
        title: 'Live FX Exchange Rates',
        category: 'Live Workspace',
        isLiveWorkspace: true,
        moduleRouteName: 'FX Rates',
        tags: ['fx', 'currency', 'rate', 'rates', 'exchange', 'usd', 'pkr', 'aed', 'eur', 'cny', 'sar'],
        content: fxLines,
      ));
    }

    if (state.suppliers.isNotEmpty) {
      final spLines = state.suppliers
          .map((s) =>
              '${s.companyName} (${s.city}, ${s.country}, ${s.category}, rating ${s.rating}, products: ${s.mainProducts})')
          .join('. ');
      docs.add(RagDocument(
        id: 'ws-suppliers',
        title: 'My Supplier Directory',
        category: 'Live Workspace',
        isLiveWorkspace: true,
        moduleRouteName: 'Suppliers',
        tags: ['supplier', 'suppliers', 'factory', 'manufacturer', 'my'],
        content: spLines,
      ));
    }

    if (state.lettersOfCredit.isNotEmpty) {
      final lcLines = state.lettersOfCredit
          .map((lc) =>
              '${lc.lcNumber} issued by ${lc.issuingBank} for \$${lc.amount.toStringAsFixed(0)}, status ${lc.status}')
          .join('. ');
      docs.add(RagDocument(
        id: 'ws-lc',
        title: 'My Letters of Credit',
        category: 'Live Workspace',
        isLiveWorkspace: true,
        moduleRouteName: 'Letters of Credit',
        tags: ['lc', 'letter', 'credit', 'bank', 'my'],
        content: lcLines,
      ));
    }

    setWorkspaceDocuments(docs);
  }
}
