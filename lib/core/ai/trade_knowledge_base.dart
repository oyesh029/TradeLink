import 'rag_models.dart';

/// Compact, high-signal, offline RAG knowledge base covering:
/// * TradeLink platform workflows, architecture, and security
/// * Import / export brokerage & commission agents
/// * Incoterms 2020 (all 11 rules)
/// * Trade finance (LC UCP 600, TT, D/P, D/A, Open Account)
/// * Shipping & customs documents
/// * Global & regional legislation, laws, rules, and sanctions
/// * Products, HS tariff codes, duties & quality inspections
/// * Containers, freight, insurance, demurrage & disputes
const List<RagDocument> kTradeKnowledgeBase = [
  // ===========================================================================
  // 1. TradeLink Platform
  // ===========================================================================
  RagDocument(
    id: 'tl-overview',
    title: 'TradeLink Platform Overview',
    category: 'TradeLink',
    moduleRouteName: 'All modules',
    tags: ['tradelink', 'platform', 'app', 'features', 'offline', 'sync', 'modules'],
    content:
        'TradeLink is an offline-first import/export commission agent platform covering the complete deal cycle: '
        'clients and suppliers, product catalog, RFQs/inquiries, quotations, negotiation chat, orders, quality inspections, '
        'disputes, shipments, documents, customs/HS codes, maritime weather radar, sanctions compliance, container freight, '
        'invoices, payments, commission calculator, earnings ledger, FX rates, letters of credit, reports, tasks, and alerts. '
        'Every record saves locally first and syncs to Cloud Firestore and the Supabase audit trail when online.',
  ),
  RagDocument(
    id: 'tl-money-flow',
    title: 'TradeLink Commissions, Invoices & CSV Export',
    category: 'TradeLink',
    moduleRouteName: 'Invoices',
    tags: ['invoice', 'commission', 'earnings', 'csv', 'export', 'excel'],
    content:
        'In TradeLink, marking an invoice as Paid automatically books the agent commission into the Earnings Ledger, '
        'updates dashboard KPIs, and raises a payment notification. You can export Clients, Invoices, and Earnings as '
        'formula-injection-safe CSV files for Excel or Google Sheets directly from the share icon in each module.',
  ),
  RagDocument(
    id: 'tl-security',
    title: 'TradeLink Security & RBAC Controls',
    category: 'TradeLink',
    moduleRouteName: 'Settings',
    tags: ['security', 'rbac', 'argon2id', 'firestore', 'rls', 'biometric', 'privacy'],
    content:
        'TradeLink enforces defense-in-depth security: Firebase Auth with biometric lock and 15-minute idle session timeout, '
        'Argon2id password hashing (backward-compatible with PBKDF2), brute-force login rate limiting, owner-only Firestore '
        'security rules with custom-claim RBAC, Supabase Row Level Security, magic-byte file upload validation (PDF, PNG, JPG, WebP, DOCX, XLSX), '
        'parameterized SQL preventing SQL injection, and a tamper-evident SHA-256 audit hash chain.',
  ),

  // ===========================================================================
  // 2. Import / Export Brokerage & Deal Cycle
  // ===========================================================================
  RagDocument(
    id: 'broker-role',
    title: 'Import / Export Commission Agent & Broker Role',
    category: 'Brokerage',
    moduleRouteName: 'Orders',
    tags: ['broker', 'agent', 'commission', 'brokerage', 'intermediary', 'middleman', 'deal'],
    content:
        'A commission agent or trade broker connects verified buyers (importers) with suppliers (exporters) without taking '
        'ownership of the cargo, earning a percentage commission (typically 1% to 5% of FOB/CIF value) or fixed fee per container. '
        'A customs broker (clearing agent) is licensed by national customs authorities to prepare and lodge declarations, classify HS codes, '
        'pay duties, and obtain release orders. Always sign an NCNDA and Commission Protection Agreement (IMFPA) before disclosing buyers or factories.',
  ),
  RagDocument(
    id: 'deal-cycle',
    title: 'Standard Import / Export Deal Cycle',
    category: 'Brokerage',
    moduleRouteName: 'Inquiries',
    tags: ['workflow', 'steps', 'rfq', 'quote', 'po', 'lifecycle', 'import', 'export'],
    content:
        'The standard international trade cycle follows 10 stages: (1) Buyer sends RFQ with specs, quantity, destination port, and Incoterm; '
        '(2) Agent sources & screens suppliers; (3) Proforma Invoice (PI) / Quotation issued; (4) Price, payment term & lead-time negotiation; '
        '(5) Sales Contract / PO signed; (6) Payment instrument opened (TT advance or LC); (7) Production & pre-shipment inspection; '
        '(8) Booking container, export customs clearance & loading; (9) Shipping docs dispatched & ocean/air transit; '
        '(10) Import customs clearance, duty payment, delivery & commission settlement.',
  ),

  // ===========================================================================
  // 3. Incoterms 2020 (ICC)
  // ===========================================================================
  RagDocument(
    id: 'incoterms-fob-cif',
    title: 'FOB vs CIF vs CFR (Sea & Inland Waterway)',
    category: 'Incoterms 2020',
    moduleRouteName: 'Calculator',
    tags: ['fob', 'cif', 'cfr', 'fas', 'incoterms', 'risk', 'insurance', 'compare'],
    content:
        'FOB (Free On Board): Seller handles export clearance and delivers goods on board the vessel at the named loading port; '
        'risk transfers to buyer once on board. Buyer pays ocean freight and insurance. '
        'CFR (Cost & Freight): Seller pays ocean freight to destination port, but risk STILL transfers once loaded on board at origin. '
        'CIF (Cost, Insurance & Freight): Same as CFR plus seller buys minimum marine insurance (ICC Clause C) for the buyer. '
        'FOB is preferred when the buyer wants control over freight forwarders and rates.',
  ),
  RagDocument(
    id: 'incoterms-multimodal',
    title: 'EXW, FCA, CPT, CIP, DAP, DPU & DDP (All Modes)',
    category: 'Incoterms 2020',
    moduleRouteName: 'Calculator',
    tags: ['exw', 'fca', 'cpt', 'cip', 'dap', 'dpu', 'ddp', 'incoterms', '2020'],
    content:
        'EXW (Ex Works): Minimum seller duty; buyer picks up at factory and handles export clearance. '
        'FCA (Free Carrier): Seller clears export and hands goods to buyer’s carrier (best for containerized cargo). '
        'CPT/CIP: Seller pays carriage to destination; CIP requires higher ICC Clause A all-risk insurance. '
        'DAP (Delivered At Place): Seller delivers ready for unloading; buyer handles import customs & duties. '
        'DPU (Delivered at Place Unloaded): Only rule where seller unloads cargo. '
        'DDP (Delivered Duty Paid): Maximum seller responsibility including import customs clearance, tariffs, and taxes.',
  ),

  // ===========================================================================
  // 4. Trade Finance & Payments
  // ===========================================================================
  RagDocument(
    id: 'finance-lc-ucp600',
    title: 'Letters of Credit (LC) & UCP 600 Rules',
    category: 'Trade Finance',
    moduleRouteName: 'Letters of Credit',
    tags: ['lc', 'ucp', '600', 'letter', 'credit', 'discrepancy', 'sight', 'usance', 'sblc'],
    content:
        'A Letter of Credit (LC) is an irrevocable bank undertaking governed by ICC UCP 600 (and ISBP 821 for document checking). '
        'The issuing bank promises to pay the exporter once strictly compliant documents are presented within the validity period. '
        'Types: Sight LC (paid immediately on compliant docs), Usance/Deferred LC (paid after 30/60/90/180 days), Confirmed LC '
        '(second bank adds its guarantee against country/bank risk), Revolving LC, Transferable LC (ideal for brokers), and Standby LC (SBLC). '
        'Under UCP 600 banks deal strictly in documents, not goods, and have 5 banking days to examine presentations for discrepancies.',
  ),
  RagDocument(
    id: 'finance-payment-methods',
    title: 'TT vs D/P vs D/A vs Open Account',
    category: 'Trade Finance',
    moduleRouteName: 'Payments',
    tags: ['tt', 'dp', 'da', 'wire', 'open', 'account', 'urc', '522', 'payment', 'advance'],
    content:
        'Risk spectrum from safest for exporter to safest for importer: Cash in Advance / TT 100% -> TT Split (common: 30% advance, 70% against copy of B/L) '
        '-> Irrevocable LC (balanced) -> Documentary Collection D/P (Documents against Payment, governed by ICC URC 522; bank releases title docs only when buyer pays) '
        '-> D/A (Documents against Acceptance; buyer signs a time draft and receives cargo before paying) -> Open Account (highest risk for exporter).',
  ),

  // ===========================================================================
  // 5. Required Trade & Customs Documents
  // ===========================================================================
  RagDocument(
    id: 'docs-core',
    title: 'Core Export & Import Shipping Documents Checklist',
    category: 'Documents',
    moduleRouteName: 'Documents',
    tags: ['documents', 'checklist', 'invoice', 'packing', 'list', 'bl', 'coo', 'certificate'],
    content:
        'Essential set for almost every international shipment: (1) Commercial Invoice (seller/buyer, HS code, Incoterm, unit price, total, currency); '
        '(2) Packing List (gross/net weights, dimensions, carton counts, marks & numbers); (3) Bill of Lading (B/L) or Air Waybill (AWB); '
        '(4) Certificate of Origin (CoO) from Chamber of Commerce (or preferential Form A/E/EUR.1/FTA); (5) Insurance Certificate (for CIF/CIP); '
        '(6) Export/Import Goods Declaration (GD / Form E / EEI); and when applicable: Pre-shipment Inspection Certificate (SGS/BV/Intertek), '
        'Phytosanitary Certificate (agri/food), Health/Halal Certificate, Fumigation Certificate (ISPM-15 wood pallets), and MSDS (chemicals).',
  ),
  RagDocument(
    id: 'docs-bl',
    title: 'Bill of Lading (B/L) Types & Title Rules',
    category: 'Documents',
    moduleRouteName: 'Documents',
    tags: ['bl', 'bill', 'lading', 'original', 'telex', 'seaway', 'carrier', 'title'],
    content:
        'A Bill of Lading performs 3 legal roles: receipt of cargo, contract of carriage, and negotiable document of title. '
        'Original B/L (usually set of 3): Must surrender an original to claim cargo (used with LCs). '
        'Telex Release / Surrendered B/L: Shipper surrenders originals at origin so buyer clears quickly without couriering paper (common with TT balance paid). '
        'Sea Waybill (SWB): Non-negotiable, fastest release for trusted sister companies. '
        'Always verify Shipped on Board date, Clean vs Claused status, notify party, container/seal numbers, and HS code.',
  ),

  // ===========================================================================
  // 6. Legislation, Laws, Rules & Compliance
  // ===========================================================================
  RagDocument(
    id: 'law-international',
    title: 'International Trade Laws: CISG, WTO TFA & ICC Rules',
    category: 'Legislation & Law',
    moduleRouteName: 'Compliance',
    tags: ['law', 'legislation', 'cisg', 'wto', 'icc', 'convention', 'contract', 'rules'],
    content:
        'Global trade contracts rely on key legal frameworks: '
        '• **UN CISG (Vienna Convention 1980):** Default international law for sale of goods across 95+ countries covering formation, delivery, remedies, and risk (can be opted out explicitly). '
        '• **WTO Trade Facilitation Agreement (TFA):** Mandates transparent customs rules, advance rulings, electronic single windows, and expedited release. '
        '• **WCO Harmonized System (HS) Convention:** Global 6-digit product coding system for tariffs and statistics. '
        '• **ICC Private Law Rules:** Incoterms 2020 (delivery/risk), UCP 600 (LCs), URC 522 (collections), and URDG 758 (demand guarantees).',
  ),
  RagDocument(
    id: 'law-pakistan',
    title: 'Pakistan Import / Export Laws: Customs Act 1969, WeBOC, PSW & FBR',
    category: 'Legislation & Law',
    moduleRouteName: 'Customs',
    tags: ['pakistan', 'customs', 'act', '1969', 'weboc', 'psw', 'fbr', 'sbp', 'sro', 'gd', 'e-form'],
    content:
        'In Pakistan, cross-border trade is regulated under the **Customs Act 1969**, **Import Policy Order (IPO)**, **Export Policy Order (EPO)** (Ministry of Commerce), '
        'and **SBP Foreign Exchange Manual**. Key requirements: NTN/STRN registration with FBR, **Pakistan Single Window (PSW)** / **WeBOC** Goods Declaration (GD), '
        'electronic **E-Form / Form-E** (exports) and **Electronic Import Form (EIF)** via Authorized Dealer banks, and PCT/HS 8-digit classification. '
        'Typical import taxes stack cumulatively: Customs Duty (CD) + Additional Customs Duty (ACD) + Regulatory Duty (RD, if SRO applies) + Sales Tax (GST, standard 18%) + Advance Withholding Income Tax (typically 5.5%–6% commercial importers).',
  ),
  RagDocument(
    id: 'law-global-regions',
    title: 'Regional Customs Rules: UAE/GCC, USA (CBP) & EU (UCC/CBAM)',
    category: 'Legislation & Law',
    moduleRouteName: 'Compliance',
    tags: ['uae', 'dubai', 'gcc', 'usa', 'cbp', 'htsus', 'isf', 'eu', 'ucc', 'eori', 'cbam', 'law'],
    content:
        '• **UAE / GCC:** Regulated by Federal Customs Authority & Dubai Trade (Mirsal-2); standard GCC Common External Tariff is 5% CIF plus 5% UAE VAT; prohibited/restricted items require MOIAT/ECAS or Municipality approval. '
        '• **USA (CBP):** Governed by 19 CFR & HTSUS. Ocean imports require **ISF 10+2** filing 24 hours before vessel loading; food/pharma need FDA Prior Notice; watch Section 301/232/AD-CVD duties and Uyghur Forced Labor Prevention Act (UFLPA). '
        '• **European Union:** Union Customs Code (UCC) requires an **EORI** number, TARIC code, CE marking/REACH compliance for industrial/consumer goods, and **CBAM** carbon reporting on steel, aluminum, cement, fertilizers, electricity, and hydrogen.',
  ),
  RagDocument(
    id: 'law-sanctions',
    title: 'Sanctions, Embargoes, AML/KYC & Export Controls',
    category: 'Legislation & Law',
    moduleRouteName: 'Compliance',
    tags: ['sanctions', 'ofac', 'un', 'eu', 'aml', 'kyc', 'embargo', 'dual-use', 'compliance'],
    content:
        'Always screen buyers, sellers, beneficial owners (50% rule), vessels (IMO number), and banks against **OFAC SDN**, **UN Security Council**, '
        '**EU Consolidated**, and **UK HMT** sanctions lists before accepting a deal or moving money. '
        'Verify end-use and end-user for **dual-use goods** (EAR/BIS in US, EU Dual-Use Regulation). '
        'Keep KYC records (incorporation certificate, trade license, passport/ID of directors, bank reference) to satisfy AML regulations and avoid frozen wire transfers.',
  ),

  // ===========================================================================
  // 7. Products, HS Codes & Inspections
  // ===========================================================================
  RagDocument(
    id: 'products-hs-guide',
    title: 'Common Products & HS Tariff Codes Reference',
    category: 'Products & HS Codes',
    moduleRouteName: 'Customs',
    tags: ['hs', 'code', 'product', 'products', 'rice', 'cotton', 'steel', 'led', 'laptop', 'smartphone', 'medicine', 'duty'],
    content:
        'Reference HS codes & typical tariff baseline (always verify country-specific 8–10 digit schedule before shipping): '
        '• `1006.30` Semi/wholly milled Basmati & white rice (low/zero duty, requires Phytosanitary Certificate). '
        '• `5208.12` Woven cotton fabrics; `6109.10` Knitted cotton T-shirts (often eligible for preferential FTA/GSP+ zero/reduced EU duty with proof of origin). '
        '• `9405.42` LED lamps & lighting fittings. '
        '• `7208.51` Hot-rolled flat iron/steel >10mm (subject to CBAM in EU and anti-dumping duties in several markets). '
        '• `8517.13` Smartphones; `8471.30` Laptops (check telecom type-approval / PTA / FCC / CE certs). '
        '• `3004.90` Packaged medicaments (requires drug regulatory authority registration, GMP & cold-chain if needed).',
  ),
  RagDocument(
    id: 'products-inspection',
    title: 'Quality Inspection & AQL Sampling Standards',
    category: 'Products & HS Codes',
    moduleRouteName: 'Inspections',
    tags: ['inspection', 'quality', 'aql', 'sgs', 'bv', 'intertek', 'psi', 'defects'],
    content:
        'Third-party inspections (SGS, Bureau Veritas, Intertek, TÜV) prevent costly quality disputes. '
        'Stages: DUPRO (During Production at 30–50% complete), PSI (Pre-Shipment Inspection at 80–100% packed), and Container Loading Supervision (CLS). '
        'Standard **ISO 2859-1 / AQL** tolerances: Critical defects = 0, Major defects = 2.5, Minor defects = 4.0. Tie final balance payment (TT or LC) to a passing PSI report.',
  ),

  // ===========================================================================
  // 8. Freight, Containers, Insurance & Disputes
  // ===========================================================================
  RagDocument(
    id: 'freight-containers',
    title: 'Container Sizes, CBM & FCL vs LCL Freight',
    category: 'Logistics & Freight',
    moduleRouteName: 'Freight',
    tags: ['container', '20ft', '40ft', '40hc', 'reefer', 'cbm', 'fcl', 'lcl', 'freight', 'weight'],
    content:
        'Standard ocean containers: **20ft Dry** (~33 CBM, max payload ~28 MT, 10–11 Euro pallets); '
        '**40ft Dry** (~67 CBM, ~26–27 MT); **40ft High Cube (40HC)** (~76 CBM, extra height for light bulky cargo); '
        '**Reefer** (temp-controlled -25°C to +25°C for food/pharma). '
        'Use **LCL** (Less than Container Load, charged per W/M ton or CBM) under ~12–15 CBM; switch to **FCL** above that for lower damage risk and better unit cost. '
        'Air freight bills on chargeable weight = max(actual gross kg, L×W×H cm ÷ 6000).',
  ),
  RagDocument(
    id: 'freight-demurrage-insurance',
    title: 'Demurrage, Detention & Marine Insurance (ICC A/B/C)',
    category: 'Logistics & Freight',
    moduleRouteName: 'Shipments',
    tags: ['demurrage', 'detention', 'free', 'time', 'insurance', 'icc', 'clause', 'general', 'average'],
    content:
        '**Demurrage** is the fee for leaving a full container inside the port terminal past free time (usually 3–7 days). '
        '**Detention** is the fee for holding the carrier’s empty container outside the port beyond free days. Always negotiate 14–21 combined free days on booking. '
        '**Marine Cargo Insurance (Institute Cargo Clauses):** Clause **A** = All-risk (widest, recommended for high-value/fragile cargo); '
        'Clause **B** = Named perils including seawater entry; Clause **C** = Minimum cover (fire, stranding, collision, general average).',
  ),
  RagDocument(
    id: 'disputes-arbitration',
    title: 'Trade Disputes, Claims & International Arbitration',
    category: 'Disputes & Legal',
    moduleRouteName: 'Disputes',
    tags: ['dispute', 'arbitration', 'icc', 'siac', 'lcia', 'claim', 'force', 'majeure', 'default'],
    content:
        'Cross-border court judgments are hard to enforce internationally; instead include a **New York Convention-enforceable arbitration clause** '
        '(e.g., **ICC**, **SIAC**, **LCIA**, or **DIAC**), specifying seat, governing law, language, and number of arbitrators. '
        'For damaged/short cargo: note exceptions directly on the delivery receipt/B/L, file written notice to carrier within 3 days (sea) or 14 days (air), '
        'appoint a licensed marine surveyor, and preserve photos/seals. Define **Force Majeure** events (war, port closure, pandemic, export ban) clearly with notice deadlines.',
  ),
];
