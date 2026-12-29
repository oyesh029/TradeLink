import 'dart:convert';
import 'dart:math';

import 'rag_models.dart';
import 'trade_knowledge_base.dart';

/// Ultra-lightweight, zero-dependency **Hybrid RAG Engine** running offline in
/// pure Dart (~a few milliseconds per query, <1 MB RAM).
///
/// Combines:
/// * **BM25** lexical ranking (`k1 = 1.5, b = 0.75`) over tokenized, stemmed text
/// * **Character trigram cosine similarity** (handles typos & partial product/law names)
/// * **Trade-domain synonym expansion** (`lc` <-> `letter of credit`, `bl` <-> `bill of lading`, etc.)
/// * **Dynamic live-workspace indexing** from [TradeState] (orders, invoices, clients, FX, HS, shipments)
/// * **User-added custom knowledge documents** indexed at runtime
/// * **Optional server-side hybrid LLM enrichment** via a stateless backend proxy (no API keys in client)
class HybridRagEngine {
  HybridRagEngine({
    List<RagDocument>? initialDocuments,
    this.chunkSizeChars = 760,
    this.chunkOverlapChars = 100,
  }) : _baseDocs = List.of(initialDocuments ?? kTradeKnowledgeBase) {
    _rebuildIndex();
  }

  final int chunkSizeChars;
  final int chunkOverlapChars;
  final List<RagDocument> _baseDocs;
  final List<RagDocument> _customDocs = [];
  List<RagDocument> _workspaceDocs = const [];

  final List<_IndexedChunk> _index = [];
  final Map<String, int> _docFreq = {};
  double _avgDocLen = 1.0;

  static const double _k1 = 1.5;
  static const double _b = 0.75;

  int get documentCount =>
      _baseDocs.length + _customDocs.length + _workspaceDocs.length;
  int get chunkCount => _index.length;
  List<RagDocument> get customDocuments => List.unmodifiable(_customDocs);

  /// Stopwords ignored during lexical matching so queries focus on intent.
  static const Set<String> _stopwords = {
    'a', 'an', 'the', 'is', 'are', 'was', 'were', 'be', 'been', 'being',
    'in', 'on', 'at', 'to', 'for', 'of', 'with', 'by', 'from', 'as', 'and',
    'or', 'but', 'if', 'then', 'than', 'that', 'this', 'these', 'those',
    'it', 'its', 'i', 'me', 'my', 'we', 'our', 'you', 'your', 'can', 'could',
    'should', 'would', 'will', 'do', 'does', 'did', 'have', 'has', 'had',
    'what', 'which', 'who', 'whom', 'where', 'when', 'why', 'how', 'tell',
    'explain', 'give', 'show', 'about', 'please', 'bro', 'hey', 'hi', 'hello',
    'need', 'want', 'know', 'any', 'all', 'some', 'much', 'many',
  };

  /// Domain synonym expansion so short trade acronyms retrieve full docs.
  static const Map<String, List<String>> _synonyms = {
    'lc': ['letter', 'credit', 'ucp', '600', 'bank'],
    'bl': ['bill', 'lading', 'shipping', 'carrier', 'title'],
    'bol': ['bill', 'lading'],
    'awb': ['air', 'waybill', 'airway'],
    'coo': ['certificate', 'origin'],
    'co': ['certificate', 'origin'],
    'hs': ['harmonized', 'tariff', 'customs', 'duty', 'code'],
    'hts': ['tariff', 'customs', 'duty', 'hs'],
    'gd': ['goods', 'declaration', 'customs', 'weboc', 'psw'],
    'tt': ['telegraphic', 'transfer', 'wire', 'payment'],
    'dp': ['documents', 'payment', 'collection', 'urc'],
    'da': ['documents', 'acceptance', 'collection', 'urc'],
    'fob': ['incoterms', 'free', 'board', 'vessel'],
    'cif': ['incoterms', 'cost', 'insurance', 'freight'],
    'ddp': ['incoterms', 'delivered', 'duty', 'paid'],
    'exw': ['incoterms', 'ex', 'works'],
    'fca': ['incoterms', 'free', 'carrier'],
    'dap': ['incoterms', 'delivered', 'place'],
    'fcl': ['container', 'full', 'load', '20ft', '40ft'],
    'lcl': ['container', 'less', 'load', 'cbm'],
    'fx': ['currency', 'exchange', 'rate', 'usd', 'pkr'],
    'law': ['legislation', 'regulation', 'act', 'rule', 'legal', 'compliance'],
    'laws': ['legislation', 'regulation', 'act', 'rule', 'legal', 'compliance'],
    'rule': ['regulation', 'legislation', 'law', 'policy', 'compliance'],
    'rules': ['regulation', 'legislation', 'law', 'policy', 'compliance'],
    'tax': ['duty', 'tariff', 'gst', 'sales', 'withholding', 'customs'],
    'taxes': ['duty', 'tariff', 'gst', 'sales', 'withholding', 'customs'],
    'doc': ['document', 'paperwork', 'checklist', 'certificate'],
    'docs': ['document', 'paperwork', 'checklist', 'certificate'],
    'broker': ['agent', 'commission', 'customs', 'brokerage', 'intermediary'],
    'agent': ['broker', 'commission', 'brokerage', 'intermediary'],
    'dispute': ['arbitration', 'claim', 'icc', 'breach', 'demurrage'],
    'sanction': ['sanctions', 'ofac', 'compliance', 'embargo', 'screening'],
    'pakistan': ['pk', 'weboc', 'psw', 'fbr', 'sbp', '1969'],
    'uae': ['dubai', 'gcc', 'emirates'],
    'usa': ['cbp', 'htsus', 'isf', 'ofac', '301'],
    'eu': ['ucc', 'eori', 'cbam', 'europe'],
    'overdue': ['unpaid', 'late', 'invoice', 'receivable'],
  };

  /// Indexes a user-supplied regulation, note, contract, or SOP at runtime.
  void addCustomDocument(RagDocument doc) {
    _customDocs.removeWhere((d) => d.id == doc.id);
    _customDocs.add(doc);
    _rebuildIndex();
  }

  bool removeCustomDocument(String id) {
    final before = _customDocs.length;
    _customDocs.removeWhere((d) => d.id == id);
    if (_customDocs.length != before) {
      _rebuildIndex();
      return true;
    }
    return false;
  }

  /// Replaces indexed live-workspace documents and rebuilds the search index.
  /// Kept pure Dart so standalone server builds never import `package:flutter`.
  void setWorkspaceDocuments(List<RagDocument> docs) {
    _workspaceDocs = List.unmodifiable(docs);
    _rebuildIndex();
  }

  /// Retrieves top [topK] most relevant chunks using Hybrid BM25 + Trigram score.
  List<RagMatch> retrieve(String query, {int topK = 4, double minScore = 0.35}) {
    final trimmed = query.trim();
    if (trimmed.isEmpty || _index.isEmpty) return const [];

    final queryTokens = _expandTokens(_tokenize(trimmed));
    final queryTrigrams = _trigramCounts(trimmed.toLowerCase());
    final rawLower = trimmed.toLowerCase();

    final matches = <RagMatch>[];
    for (final chunk in _index) {
      // 1. BM25 lexical score
      var bm25 = 0.0;
      for (final token in queryTokens) {
        final tf = chunk.termFreq[token];
        if (tf == null) continue;
        final df = _docFreq[token] ?? 1;
        final idf = log(((_index.length - df + 0.5) / (df + 0.5)) + 1.0);
        final denom = tf + _k1 * (1 - _b + _b * (chunk.tokenCount / _avgDocLen));
        bm25 += idf * ((tf * (_k1 + 1)) / denom);
      }

      // 2. Character trigram cosine similarity (typo/fuzzy tolerance)
      final trigram = _cosineSimilarity(queryTrigrams, chunk.trigrams);

      // 3. Title / exact-phrase / live-intent boost
      var boost = 0.0;
      if (chunk.titleLower.contains(rawLower) && rawLower.length >= 3) {
        boost += 1.6;
      } else {
        for (final t in queryTokens) {
          if (chunk.titleTokens.contains(t)) boost += 0.35;
        }
      }
      if (chunk.chunk.document.isLiveWorkspace &&
          (rawLower.contains('my ') ||
              rawLower.contains('overdue') ||
              rawLower.contains('active shipment') ||
              rawLower.contains('my workspace'))) {
        boost += 1.2;
      }

      final combined = bm25 + (trigram * 2.4) + boost;
      if (combined >= minScore) {
        matches.add(RagMatch(
          chunk: chunk.chunk,
          score: combined,
          bm25Score: bm25,
          trigramScore: trigram,
        ));
      }
    }

    matches.sort((a, b) => b.score.compareTo(a.score));
    return matches.take(topK).toList(growable: false);
  }

  /// Generates a fast, grounded, cited RAG response for [query].
  RagResponse answer(String query, {int topK = 4}) {
    final startUs = DateTime.now().microsecondsSinceEpoch;
    final trimmed = query.trim();

    if (trimmed.isEmpty) {
      return const RagResponse(
        query: '',
        answer:
            'Ask me anything about TradeLink, your live deals & invoices, Incoterms, trade laws, customs, HS codes, documents, LCs, brokerage, or freight.',
        matches: [],
        confidence: RagConfidence.none,
        mode: 'on-device-rag',
        suggestions: _defaultSuggestions,
      );
    }

    final lower = trimmed.toLowerCase();
    // Friendly greeting handling without wasting retrieval
    if (_isGreeting(lower)) {
      final elapsedMs = (DateTime.now().microsecondsSinceEpoch - startUs) / 1000.0;
      return RagResponse(
        query: trimmed,
        answer:
            'Hi! I\'m **TradeLink AI**, your lightweight RAG assistant. '
            'I can answer questions about **your live TradeLink workspace**, '
            '**import/export operations & brokerage**, **Incoterms 2020**, '
            '**letters of credit (UCP 600)**, **shipping documents**, '
            '**trade legislation & customs rules** (Pakistan/WeBOC, UAE, US CBP, EU UCC, WTO, CISG, OFAC sanctions), '
            '**HS codes & products**, and **freight/disputes**.\n\n'
            'You can also tap **+ Doc** in the top bar to add your own PDF text, regulations, or notes so I cite them too!',
        matches: const [],
        confidence: RagConfidence.high,
        mode: 'on-device-rag',
        suggestions: _defaultSuggestions,
        latencyMs: elapsedMs,
      );
    }

    final matches = retrieve(trimmed, topK: topK);
    final elapsedMs = (DateTime.now().microsecondsSinceEpoch - startUs) / 1000.0;

    if (matches.isEmpty) {
      return RagResponse(
        query: trimmed,
        answer:
            'I didn\'t find a strong match for **"$trimmed"** in my offline knowledge base yet.\n\n'
            'Here are two ways to get an answer right away:\n'
            '• Try rephrasing with trade keywords (e.g., *Incoterms*, *HS code*, *LC UCP 600*, *customs law*, *Bill of Lading*, *my invoices*).\n'
            '• Tap **+ Doc** to paste any law, policy, SOP, or product spec into my RAG index so I can search and cite it offline.\n'
            '• Connect the optional backend `/v1/ai/ask` endpoint (with your server-side LLM key) for open-domain questions.',
        matches: const [],
        confidence: RagConfidence.none,
        mode: 'on-device-rag',
        suggestions: _defaultSuggestions,
        latencyMs: elapsedMs,
      );
    }

    final topScore = matches.first.score;
    final confidence = topScore >= 3.2
        ? RagConfidence.high
        : topScore >= 1.5
            ? RagConfidence.medium
            : RagConfidence.low;

    final synthesized = _synthesize(matches, trimmed);
    final followUps = _suggestFollowUps(matches);

    return RagResponse(
      query: trimmed,
      answer: synthesized,
      matches: matches,
      confidence: confidence,
      mode: 'on-device-rag',
      suggestions: followUps,
      latencyMs: elapsedMs,
    );
  }

  /// Builds a clean, grounded answer payload to optionally enrich via the
  /// backend `/v1/ai/ask` endpoint (where any LLM API key stays strictly server-side).
  Map<String, Object?> buildServerRagPayload(String query, {int topK = 4}) {
    final matches = retrieve(query, topK: topK);
    return {
      'query': query,
      'contexts': [
        for (final m in matches)
          {
            'title': m.chunk.document.title,
            'category': m.chunk.document.category,
            'score': double.parse(m.score.toStringAsFixed(3)),
            'text': m.chunk.text,
          },
      ],
    };
  }

  /// Serializes custom user documents to JSON so callers can persist them locally.
  String exportCustomDocsJson() => jsonEncode([
        for (final d in _customDocs)
          {
            'id': d.id,
            'title': d.title,
            'category': d.category,
            'content': d.content,
            'tags': d.tags,
          },
      ]);

  void importCustomDocsJson(String raw) {
    final list = jsonDecode(raw) as List;
    _customDocs.clear();
    for (final item in list) {
      if (item is Map<String, dynamic>) {
        _customDocs.add(RagDocument(
          id: '${item['id']}',
          title: '${item['title']}',
          category: '${item['category'] ?? 'Custom'}',
          content: '${item['content']}',
          tags: [for (final t in (item['tags'] as List? ?? const [])) '$t'],
        ));
      }
    }
    _rebuildIndex();
  }

  String _synthesize(List<RagMatch> matches, String query) {
    final queryTokens = _expandTokens(_tokenize(query));
    final buf = StringBuffer();
    final primary = matches.first.chunk.document;

    buf.writeln('**${primary.title}** *(${primary.category})*');
    buf.writeln();
    buf.writeln(matches.first.chunk.text.trim());

    // Pull up to 2 concise supporting snippets from other distinct documents.
    final seenDocs = <String>{primary.id};
    final extras = <RagMatch>[];
    for (final m in matches.skip(1)) {
      if (m.score >= matches.first.score * 0.48 &&
          seenDocs.add(m.chunk.document.id)) {
        extras.add(m);
        if (extras.length == 2) break;
      }
    }

    if (extras.isNotEmpty) {
      buf.writeln();
      buf.writeln('**Related context:**');
      for (final ex in extras) {
        final bestSentence = _bestSentence(ex.chunk.text, queryTokens);
        buf.writeln('• **${ex.chunk.document.title}:** $bestSentence');
      }
    }

    return buf.toString().trim();
  }

  String _bestSentence(String text, Set<String> queryTokens) {
    final sentences = text
        .split(RegExp(r'(?<=[.!?])\s+'))
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
    if (sentences.length <= 1) return text.trim();

    String best = sentences.first;
    var bestHits = -1;
    for (final s in sentences) {
      final tokens = _tokenize(s).toSet();
      final hits = tokens.intersection(queryTokens).length;
      if (hits > bestHits) {
        bestHits = hits;
        best = s;
      }
    }
    return best;
  }

  List<String> _suggestFollowUps(List<RagMatch> matches) {
    final cat = matches.first.chunk.document.category;
    return switch (cat) {
      'Incoterms 2020' => const ['Compare FOB vs CIF', 'What documents do I need?', 'Marine insurance ICC A/B/C'],
      'Trade Finance' => const ['UCP 600 discrepancy rules', 'TT vs LC payment safety', 'My Letters of Credit'],
      'Legislation & Law' => const ['Pakistan customs & WeBOC', 'OFAC sanctions screening', 'CISG contract law'],
      'Documents' => const ['Bill of Lading explained', 'Certificate of Origin rules', 'HS code duty lookup'],
      'Live Workspace' => const ['My overdue invoices', 'My active shipment status', 'Live FX exchange rates'],
      'Products & HS Codes' => const ['Customs duty formula', 'Inspection AQL standards', 'Export documents checklist'],
      _ => _defaultSuggestions,
    };
  }

  static const List<String> _defaultSuggestions = [
    'Explain FOB vs CIF',
    'Required export documents',
    'My overdue invoices',
    'Pakistan customs & WeBOC',
    'What is LC UCP 600?',
  ];

  bool _isGreeting(String lower) {
    final clean = lower.replaceAll(RegExp(r'[^a-z\s]'), '').trim();
    const greetings = {
      'hi', 'hello', 'hey', 'salam', 'assalam o alaikum', 'good morning',
      'good afternoon', 'good evening', 'help', 'who are you',
    };
    return greetings.contains(clean);
  }

  void _rebuildIndex() {
    _index.clear();
    _docFreq.clear();
    var totalTokens = 0;

    final allDocs = [..._baseDocs, ..._customDocs, ..._workspaceDocs];
    for (final doc in allDocs) {
      final chunks = _chunkDocument(doc);
      final titleTokens = _tokenize(doc.title).toSet();
      for (final chunk in chunks) {
        final searchable =
            '${doc.title} ${doc.category} ${doc.tags.join(' ')} ${chunk.text}';
        final tokens = _tokenize(searchable);
        final tf = <String, int>{};
        for (final t in tokens) {
          tf[t] = (tf[t] ?? 0) + 1;
        }
        for (final uniqueTerm in tf.keys) {
          _docFreq[uniqueTerm] = (_docFreq[uniqueTerm] ?? 0) + 1;
        }
        totalTokens += tokens.length;
        _index.add(_IndexedChunk(
          chunk: chunk,
          titleLower: doc.title.toLowerCase(),
          titleTokens: titleTokens,
          termFreq: tf,
          tokenCount: max(1, tokens.length),
          trigrams: _trigramCounts(searchable.toLowerCase()),
        ));
      }
    }

    _avgDocLen = _index.isEmpty ? 1.0 : totalTokens / _index.length;
  }

  List<RagChunk> _chunkDocument(RagDocument doc) {
    final text = doc.content.trim();
    if (text.length <= chunkSizeChars) {
      return [RagChunk(id: '${doc.id}#0', document: doc, text: text)];
    }
    final chunks = <RagChunk>[];
    var start = 0;
    var idx = 0;
    while (start < text.length) {
      var end = min(start + chunkSizeChars, text.length);
      if (end < text.length) {
        final sentenceBreak = text.lastIndexOf('. ', end);
        if (sentenceBreak > start + (chunkSizeChars ~/ 2)) {
          end = sentenceBreak + 1;
        } else {
          final spaceBreak = text.lastIndexOf(' ', end);
          if (spaceBreak > start + (chunkSizeChars ~/ 2)) {
            end = spaceBreak;
          }
        }
      }
      chunks.add(RagChunk(
        id: '${doc.id}#${idx++}',
        document: doc,
        text: text.substring(start, end).trim(),
      ));
      if (end >= text.length) break;
      var nextStart = max(start + 1, end - chunkOverlapChars);
      // Never start a chunk mid-word.
      if (nextStart > 0 && nextStart < text.length && text[nextStart - 1] != ' ') {
        final nextSpace = text.indexOf(' ', nextStart);
        if (nextSpace != -1 && nextSpace < end) {
          nextStart = nextSpace + 1;
        }
      }
      start = nextStart;
    }
    return chunks;
  }

  List<String> _tokenize(String input) {
    final raw = input
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9.\s]'), ' ')
        .split(RegExp(r'\s+'));
    final out = <String>[];
    for (final w in raw) {
      if (w.isEmpty || _stopwords.contains(w)) continue;
      out.add(_stem(w));
      if (w != _stem(w)) out.add(w);
    }
    return out;
  }

  Set<String> _expandTokens(List<String> tokens) {
    final expanded = <String>{...tokens};
    for (final t in tokens) {
      final syns = _synonyms[t];
      if (syns != null) {
        expanded.addAll(syns);
      }
    }
    return expanded;
  }

  String _stem(String w) {
    if (w.length <= 4) return w;
    if (w.endsWith('ies')) return '${w.substring(0, w.length - 3)}y';
    if (w.endsWith('ing') && w.length > 5) return w.substring(0, w.length - 3);
    if (w.endsWith('tion') && w.length > 6) return w.substring(0, w.length - 3);
    if (w.endsWith('es') && w.length > 5) return w.substring(0, w.length - 2);
    if (w.endsWith('ed') && w.length > 5) return w.substring(0, w.length - 2);
    if (w.endsWith('s') && !w.endsWith('ss')) return w.substring(0, w.length - 1);
    return w;
  }

  Map<String, int> _trigramCounts(String s) {
    final clean = s.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (clean.length < 3) return clean.isEmpty ? const {} : {clean: 1};
    final out = <String, int>{};
    for (var i = 0; i <= clean.length - 3; i++) {
      final g = clean.substring(i, i + 3);
      out[g] = (out[g] ?? 0) + 1;
    }
    return out;
  }

  double _cosineSimilarity(Map<String, int> a, Map<String, int> b) {
    if (a.isEmpty || b.isEmpty) return 0.0;
    var dot = 0.0;
    var normA = 0.0;
    var normB = 0.0;
    for (final e in a.entries) {
      normA += e.value * e.value;
      final bv = b[e.key];
      if (bv != null) dot += e.value * bv;
    }
    for (final v in b.values) {
      normB += v * v;
    }
    if (normA == 0 || normB == 0) return 0.0;
    return dot / (sqrt(normA) * sqrt(normB));
  }
}

class _IndexedChunk {
  const _IndexedChunk({
    required this.chunk,
    required this.titleLower,
    required this.titleTokens,
    required this.termFreq,
    required this.tokenCount,
    required this.trigrams,
  });

  final RagChunk chunk;
  final String titleLower;
  final Set<String> titleTokens;
  final Map<String, int> termFreq;
  final int tokenCount;
  final Map<String, int> trigrams;
}
