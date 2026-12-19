import '../models/trade_models.dart';

/// JSON shape used for every cloud document.
typedef Json = Map<String, dynamic>;

/// Names of the per-user cloud collections that mirror [TradeState].
///
/// Every collection lives under `users/{uid}/{name}` in Cloud Firestore and
/// is guarded by owner-only security rules (see `firestore.rules`).
class TradeCollections {
  static const rfqs = 'rfqs';
  static const quotations = 'quotations';
  static const chatMessages = 'chat_messages';
  static const orders = 'orders';
  static const shipments = 'shipments';
  static const documents = 'documents';
  static const ledger = 'ledger_entries';
  static const invoices = 'invoices';
  static const notifications = 'notifications';
  static const disputes = 'disputes';
  static const sanctions = 'sanctions_screenings';
  static const lettersOfCredit = 'letters_of_credit';
  static const inspections = 'inspections';

  /// Single-document collection holding scalar workspace settings
  /// (escrow, payment method, calculator, customs checklist).
  static const workspace = 'workspace';
  static const workspaceStateDoc = 'state';

  static const all = <String>[
    rfqs,
    quotations,
    chatMessages,
    orders,
    shipments,
    documents,
    ledger,
    invoices,
    notifications,
    disputes,
    sanctions,
    lettersOfCredit,
    inspections,
  ];
}

// ---------------------------------------------------------------------------
// Tolerant readers: cloud data may be missing fields or hold ints for doubles.
// ---------------------------------------------------------------------------
String _s(Json j, String k, [String d = '']) => j[k] is String ? j[k] as String : d;
double _d(Json j, String k, [double d = 0]) => j[k] is num ? (j[k] as num).toDouble() : d;
int _i(Json j, String k, [int d = 0]) => j[k] is num ? (j[k] as num).toInt() : d;
bool _b(Json j, String k, [bool d = false]) => j[k] is bool ? j[k] as bool : d;
List<String> _ls(Json j, String k) =>
    j[k] is List ? (j[k] as List).whereType<String>().toList() : <String>[];
List<Json> _lj(Json j, String k) => j[k] is List
    ? (j[k] as List).whereType<Map>().map((m) => Map<String, dynamic>.from(m)).toList()
    : <Json>[];
DateTime _dt(Json j, String k) {
  final v = j[k];
  if (v is int) return DateTime.fromMillisecondsSinceEpoch(v);
  if (v is String) return DateTime.tryParse(v) ?? DateTime.now();
  return DateTime.now();
}

/// Encoders / decoders for every synced trade record.
class TradeCodecs {
  // RFQs -------------------------------------------------------------------
  static Json rfq(RfqModel m) => {
        'rfqNumber': m.rfqNumber,
        'buyerName': m.buyerName,
        'productName': m.productName,
        'targetQuantity': m.targetQuantity,
        'urgency': m.urgency,
        'deadlineText': m.deadlineText,
        'status': m.status,
        'createdAtMs': m.createdAt.millisecondsSinceEpoch,
      };
  static RfqModel rfqFrom(String id, Json j) => RfqModel(
        rfqId: id,
        rfqNumber: _s(j, 'rfqNumber'),
        buyerName: _s(j, 'buyerName'),
        productName: _s(j, 'productName'),
        targetQuantity: _s(j, 'targetQuantity'),
        urgency: _s(j, 'urgency', 'Normal'),
        deadlineText: _s(j, 'deadlineText'),
        status: _s(j, 'status', 'Open'),
        createdAt: _dt(j, 'createdAtMs'),
      );

  // Quotations -------------------------------------------------------------
  static Json quotation(QuotationModel m) => {
        'quotationNumber': m.quotationNumber,
        'clientName': m.clientName,
        'rfqNumber': m.rfqNumber,
        'incoterm': m.incoterm,
        'validityDays': m.validityDays,
        'items': [
          for (final it in m.items)
            {'title': it.title, 'quantity': it.quantity, 'unitPrice': it.unitPrice},
        ],
        'freightInsurance': m.freightInsurance,
        'commissionRatePct': m.commissionRatePct,
        'status': m.status,
      };
  static QuotationModel quotationFrom(String id, Json j) => QuotationModel(
        quotationId: id,
        quotationNumber: _s(j, 'quotationNumber'),
        clientName: _s(j, 'clientName'),
        rfqNumber: _s(j, 'rfqNumber'),
        incoterm: _s(j, 'incoterm', 'FOB'),
        validityDays: _i(j, 'validityDays', 15),
        items: [
          for (final it in _lj(j, 'items'))
            QuotationItem(
              title: _s(it, 'title'),
              quantity: _i(it, 'quantity', 1),
              unitPrice: _d(it, 'unitPrice'),
            ),
        ],
        freightInsurance: _d(j, 'freightInsurance'),
        commissionRatePct: _d(j, 'commissionRatePct', 3),
        status: _s(j, 'status', 'Draft'),
      );

  // Negotiation chat -------------------------------------------------------
  static Json chat(ChatMessageModel m) => {
        'senderName': m.senderName,
        'isFromMe': m.isFromMe,
        'text': m.text,
        'timestampMs': m.timestamp.millisecondsSinceEpoch,
        if (m.counterOffer != null)
          'counterOffer': {
            'offerId': m.counterOffer!.offerId,
            'productName': m.counterOffer!.productName,
            'revisedQuantity': m.counterOffer!.revisedQuantity,
            'revisedUnitPrice': m.counterOffer!.revisedUnitPrice,
            'revisedTotal': m.counterOffer!.revisedTotal,
            'status': m.counterOffer!.status,
          },
      };
  static ChatMessageModel chatFrom(String id, Json j) {
    final co = j['counterOffer'] is Map ? Map<String, dynamic>.from(j['counterOffer'] as Map) : null;
    return ChatMessageModel(
      messageId: id,
      senderName: _s(j, 'senderName'),
      isFromMe: _b(j, 'isFromMe'),
      text: _s(j, 'text'),
      timestamp: _dt(j, 'timestampMs'),
      counterOffer: co == null
          ? null
          : CounterOfferCard(
              offerId: _s(co, 'offerId'),
              productName: _s(co, 'productName'),
              revisedQuantity: _i(co, 'revisedQuantity'),
              revisedUnitPrice: _d(co, 'revisedUnitPrice'),
              revisedTotal: _d(co, 'revisedTotal'),
              status: _s(co, 'status', 'Pending'),
            ),
    );
  }

  // Orders -----------------------------------------------------------------
  static Json order(TradeOrderModel m) => {
        'orderNumber': m.orderNumber,
        'buyerName': m.buyerName,
        'sellerName': m.sellerName,
        'productSummary': m.productSummary,
        'orderValue': m.orderValue,
        'agentCommission': m.agentCommission,
        'status': m.status,
        'progressPct': m.progressPct,
        'milestones': [
          for (final ms in m.milestones)
            {
              'step': ms.step,
              'title': ms.title,
              'dateText': ms.dateText,
              'isCompleted': ms.isCompleted,
              'remarks': ms.remarks,
            },
        ],
      };
  static TradeOrderModel orderFrom(String id, Json j) => TradeOrderModel(
        orderId: id,
        orderNumber: _s(j, 'orderNumber'),
        buyerName: _s(j, 'buyerName'),
        sellerName: _s(j, 'sellerName'),
        productSummary: _s(j, 'productSummary'),
        orderValue: _d(j, 'orderValue'),
        agentCommission: _d(j, 'agentCommission'),
        status: _s(j, 'status', 'Processing'),
        progressPct: _i(j, 'progressPct'),
        milestones: [
          for (final ms in _lj(j, 'milestones'))
            OrderMilestone(
              step: _i(ms, 'step'),
              title: _s(ms, 'title'),
              dateText: _s(ms, 'dateText'),
              isCompleted: _b(ms, 'isCompleted'),
              remarks: _s(ms, 'remarks'),
            ),
        ],
      );

  // Shipments --------------------------------------------------------------
  static Json shipment(ShipmentModel m) => {
        'containerNumber': m.containerNumber,
        'blNumber': m.blNumber,
        'vesselName': m.vesselName,
        'containerType': m.containerType,
        'originPort': m.originPort,
        'destinationPort': m.destinationPort,
        'departedDate': m.departedDate,
        'etaDate': m.etaDate,
        'status': m.status,
        'progressPct': m.progressPct,
        'routeCheckpoints': m.routeCheckpoints,
      };
  static ShipmentModel shipmentFrom(String id, Json j) => ShipmentModel(
        shipmentId: id,
        containerNumber: _s(j, 'containerNumber'),
        blNumber: _s(j, 'blNumber'),
        vesselName: _s(j, 'vesselName'),
        containerType: _s(j, 'containerType'),
        originPort: _s(j, 'originPort'),
        destinationPort: _s(j, 'destinationPort'),
        departedDate: _s(j, 'departedDate'),
        etaDate: _s(j, 'etaDate'),
        status: _s(j, 'status', 'In Transit'),
        progressPct: _i(j, 'progressPct'),
        routeCheckpoints: _ls(j, 'routeCheckpoints'),
      );

  // Documents --------------------------------------------------------------
  static Json document(TradeDocumentModel m) => {
        'title': m.title,
        'fileName': m.fileName,
        'category': m.category,
        'sizeKb': m.sizeKb,
        'status': m.status,
        'uploadDate': m.uploadDate,
        'orderNumber': m.orderNumber,
        'storagePath': m.storagePath,
      };
  static TradeDocumentModel documentFrom(String id, Json j) => TradeDocumentModel(
        docId: id,
        title: _s(j, 'title'),
        fileName: _s(j, 'fileName'),
        category: _s(j, 'category', 'Invoices'),
        sizeKb: _i(j, 'sizeKb'),
        status: _s(j, 'status', 'Pending'),
        uploadDate: _s(j, 'uploadDate'),
        orderNumber: _s(j, 'orderNumber'),
        storagePath: j['storagePath'] is String ? j['storagePath'] as String : null,
      );

  // Ledger -----------------------------------------------------------------
  static Json ledger(LedgerEntryModel m) => {
        'orderNumber': m.orderNumber,
        'clientName': m.clientName,
        'commissionAmount': m.commissionAmount,
        'status': m.status,
        'paymentMethod': m.paymentMethod,
        'dateText': m.dateText,
      };
  static LedgerEntryModel ledgerFrom(String id, Json j) => LedgerEntryModel(
        entryId: id,
        orderNumber: _s(j, 'orderNumber'),
        clientName: _s(j, 'clientName'),
        commissionAmount: _d(j, 'commissionAmount'),
        status: _s(j, 'status', 'Pending'),
        paymentMethod: _s(j, 'paymentMethod'),
        dateText: _s(j, 'dateText'),
      );

  // Invoices ---------------------------------------------------------------
  static Json invoice(InvoiceModel m) => {
        'invoiceNumber': m.invoiceNumber,
        'clientName': m.clientName,
        'amount': m.amount,
        'issueDate': m.issueDate,
        'dueDate': m.dueDate,
        'status': m.status,
      };
  static InvoiceModel invoiceFrom(String id, Json j) => InvoiceModel(
        invoiceId: id,
        invoiceNumber: _s(j, 'invoiceNumber'),
        clientName: _s(j, 'clientName'),
        amount: _d(j, 'amount'),
        issueDate: _s(j, 'issueDate'),
        dueDate: _s(j, 'dueDate'),
        status: _s(j, 'status', 'Unpaid'),
      );

  // Notifications ----------------------------------------------------------
  static Json notification(NotificationModel m) => {
        'title': m.title,
        'detail': m.detail,
        'category': m.category,
        'group': m.group,
        'timeAgo': m.timeAgo,
        'isRead': m.isRead,
      };
  static NotificationModel notificationFrom(String id, Json j) => NotificationModel(
        notificationId: id,
        title: _s(j, 'title'),
        detail: _s(j, 'detail'),
        category: _s(j, 'category', 'System'),
        group: _s(j, 'group', 'Earlier'),
        timeAgo: _s(j, 'timeAgo'),
        isRead: _b(j, 'isRead'),
      );

  // Disputes ---------------------------------------------------------------
  static Json dispute(TradeDisputeModel m) => {
        'disputeCode': m.disputeCode,
        'orderNumber': m.orderNumber,
        'complainant': m.complainant,
        'respondent': m.respondent,
        'claimAmount': m.claimAmount,
        'reason': m.reason,
        'status': m.status,
        'filedDate': m.filedDate,
        'escrowFrozenAmount': m.escrowFrozenAmount,
        'evidenceDocsCount': m.evidenceDocsCount,
      };
  static TradeDisputeModel disputeFrom(String id, Json j) => TradeDisputeModel(
        disputeId: id,
        disputeCode: _s(j, 'disputeCode'),
        orderNumber: _s(j, 'orderNumber'),
        complainant: _s(j, 'complainant'),
        respondent: _s(j, 'respondent'),
        claimAmount: _d(j, 'claimAmount'),
        reason: _s(j, 'reason'),
        status: _s(j, 'status', 'Active'),
        filedDate: _s(j, 'filedDate'),
        escrowFrozenAmount: _d(j, 'escrowFrozenAmount'),
        evidenceDocsCount: _i(j, 'evidenceDocsCount'),
      );

  // Sanctions screenings ---------------------------------------------------
  static Json sanctions(SanctionsScreeningRecord m) => {
        'entityName': m.entityName,
        'country': m.country,
        'entityType': m.entityType,
        'riskLevel': m.riskLevel,
        'listsChecked': m.listsChecked,
        'clearanceToken': m.clearanceToken,
        'timestamp': m.timestamp,
      };
  static SanctionsScreeningRecord sanctionsFrom(String id, Json j) => SanctionsScreeningRecord(
        recordId: id,
        entityName: _s(j, 'entityName'),
        country: _s(j, 'country'),
        entityType: _s(j, 'entityType'),
        riskLevel: _s(j, 'riskLevel'),
        listsChecked: _s(j, 'listsChecked'),
        clearanceToken: _s(j, 'clearanceToken'),
        timestamp: _s(j, 'timestamp'),
      );

  // Letters of credit ------------------------------------------------------
  static Json letterOfCredit(LetterOfCreditModel m) => {
        'lcNumber': m.lcNumber,
        'issuingBank': m.issuingBank,
        'applicant': m.applicant,
        'beneficiary': m.beneficiary,
        'amount': m.amount,
        'currency': m.currency,
        'expiryDate': m.expiryDate,
        'latestShipmentDate': m.latestShipmentDate,
        'status': m.status,
        'discrepancies': m.discrepancies,
        'incoterm': m.incoterm,
      };
  static LetterOfCreditModel letterOfCreditFrom(String id, Json j) => LetterOfCreditModel(
        lcId: id,
        lcNumber: _s(j, 'lcNumber'),
        issuingBank: _s(j, 'issuingBank'),
        applicant: _s(j, 'applicant'),
        beneficiary: _s(j, 'beneficiary'),
        amount: _d(j, 'amount'),
        currency: _s(j, 'currency', 'USD'),
        expiryDate: _s(j, 'expiryDate'),
        latestShipmentDate: _s(j, 'latestShipmentDate'),
        status: _s(j, 'status', 'Active / Clean'),
        discrepancies: _ls(j, 'discrepancies'),
        incoterm: _s(j, 'incoterm'),
      );

  // Quality inspections ----------------------------------------------------
  static Json inspection(QualityInspectionModel m) => {
        'orderNumber': m.orderNumber,
        'factory': m.factory,
        'product': m.product,
        'lotQuantity': m.lotQuantity,
        'sampleSize': m.sampleSize,
        'criticalDefects': m.criticalDefects,
        'majorDefects': m.majorDefects,
        'minorDefects': m.minorDefects,
        'agency': m.agency,
        'result': m.result,
        'inspectionDate': m.inspectionDate,
        'certificateNumber': m.certificateNumber,
      };
  static QualityInspectionModel inspectionFrom(String id, Json j) => QualityInspectionModel(
        inspectionId: id,
        orderNumber: _s(j, 'orderNumber'),
        factory: _s(j, 'factory'),
        product: _s(j, 'product'),
        lotQuantity: _i(j, 'lotQuantity'),
        sampleSize: _i(j, 'sampleSize'),
        criticalDefects: _i(j, 'criticalDefects'),
        majorDefects: _i(j, 'majorDefects'),
        minorDefects: _i(j, 'minorDefects'),
        agency: _s(j, 'agency'),
        result: _s(j, 'result'),
        inspectionDate: _s(j, 'inspectionDate'),
        certificateNumber: _s(j, 'certificateNumber'),
      );
}
