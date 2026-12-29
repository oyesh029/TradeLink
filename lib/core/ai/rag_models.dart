/// One source document indexed inside the lightweight RAG engine.
class RagDocument {
  const RagDocument({
    required this.id,
    required this.title,
    required this.category,
    required this.content,
    this.tags = const [],
    this.isLiveWorkspace = false,
    this.moduleRouteName,
  });

  final String id;
  final String title;
  final String category;
  final String content;
  final List<String> tags;
  final bool isLiveWorkspace;

  /// Optional label matching an entry in `kTradeModules` for one-tap jump.
  final String? moduleRouteName;
}

/// Chunked slice of a [RagDocument] stored inside the inverted index.
class RagChunk {
  const RagChunk({
    required this.id,
    required this.document,
    required this.text,
  });

  final String id;
  final RagDocument document;
  final String text;
}

/// Scored retrieval hit returned by the Hybrid RAG engine.
class RagMatch {
  const RagMatch({
    required this.chunk,
    required this.score,
    required this.bm25Score,
    required this.trigramScore,
  });

  final RagChunk chunk;
  final double score;
  final double bm25Score;
  final double trigramScore;
}

enum RagConfidence { high, medium, low, none }

/// Final grounded response produced by the RAG assistant.
class RagResponse {
  const RagResponse({
    required this.query,
    required this.answer,
    required this.matches,
    required this.confidence,
    required this.mode,
    this.suggestions = const [],
    this.latencyMs = 0,
  });

  final String query;
  final String answer;
  final List<RagMatch> matches;
  final RagConfidence confidence;

  /// `'on-device-rag'` or `'server-hybrid-rag'`.
  final String mode;
  final List<String> suggestions;
  final double latencyMs;

  /// Unique source titles cited in this answer.
  List<String> get sources {
    final seen = <String>{};
    return [
      for (final m in matches)
        if (seen.add(m.chunk.document.title)) m.chunk.document.title,
    ];
  }

  /// Optional TradeLink module name linked by the top matching chunk.
  String? get suggestedModule {
    for (final m in matches) {
      if (m.chunk.document.moduleRouteName != null) {
        return m.chunk.document.moduleRouteName;
      }
    }
    return null;
  }

  bool get usedLiveWorkspace =>
      matches.any((m) => m.chunk.document.isLiveWorkspace);
}

/// Chat turn rendered inside `AiAssistantScreen`.
class RagChatMessage {
  const RagChatMessage({
    required this.id,
    required this.isUser,
    required this.text,
    required this.timestamp,
    this.response,
  });

  final String id;
  final bool isUser;
  final String text;
  final DateTime timestamp;
  final RagResponse? response;
}
