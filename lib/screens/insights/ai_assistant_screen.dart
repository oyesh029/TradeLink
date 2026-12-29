import 'package:flutter/material.dart';

import '../../core/ai/rag_engine.dart';
import '../../core/ai/rag_models.dart';
import '../../core/ai/rag_workspace_sync.dart';
import '../../services/api/tradelink_api_client.dart';
import '../../state/trade_state.dart';
import '../../theme/app_colors.dart';
import '../../viewmodels/ai_assistant_view_model.dart';
import '../../widgets/glass/glass.dart';
import '../../widgets/layout/responsive_layout.dart';
import '../shell/modules_directory_sheet.dart';

/// Lightweight on-device **Hybrid RAG AI Assistant** ("TradeLink AI").
///
/// Retrieves answers from:
/// * The built-in import/export knowledge base (Incoterms 2020, UCP 600,
///   brokerage, shipping documents, global & regional laws/customs/sanctions,
///   HS codes, containers, inspections & arbitration)
/// * The user's **live TradeLink workspace** (clients, orders, invoices, FX, shipments)
/// * Any **custom documents/laws/notes** added by the user via `+ Doc`
class AiAssistantScreen extends StatefulWidget {
  const AiAssistantScreen({super.key, this.engineOverride});

  final HybridRagEngine? engineOverride;

  @override
  State<AiAssistantScreen> createState() => _AiAssistantScreenState();
}

class _AiAssistantScreenState extends State<AiAssistantScreen> {
  static const _customDocsPrefKey = 'ai_rag_custom_docs_v1';

  late final HybridRagEngine _engine = widget.engineOverride ?? HybridRagEngine();
  final _inputController = TextEditingController();
  final _scrollController = ScrollController();
  final List<RagChatMessage> _messages = [];
  bool _syncedWorkspace = false;
  bool _sending = false;
  int _msgSeq = 0;

  static const List<String> _starterPrompts = [
    'Explain FOB vs CIF',
    'Required export documents',
    'Pakistan customs & WeBOC rules',
    'My overdue invoices',
    'What is LC UCP 600?',
    'Broker commission role',
  ];

  @override
  void initState() {
    super.initState();
    _loadSavedCustomDocs();
    final welcome = _engine.answer('hi');
    _messages.add(RagChatMessage(
      id: 'm-${++_msgSeq}',
      isUser: false,
      text: welcome.answer,
      timestamp: DateTime.now(),
      response: welcome,
    ));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_syncedWorkspace) {
      _syncedWorkspace = true;
      _engine.syncWorkspace(TradeStateInherited.of(context));
    }
  }

  final _vm = AiAssistantViewModel();

  @override
  void dispose() {
    _vm.dispose();
    _inputController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _loadSavedCustomDocs() async {
    final raw = await _vm.loadCustomDocs(_customDocsPrefKey);
    if (raw != null && raw.isNotEmpty && mounted) {
      setState(() => _engine.importCustomDocsJson(raw));
    }
  }

  Future<void> _persistCustomDocs() async {
    await _vm.saveCustomDocs(
      _customDocsPrefKey,
      _engine.exportCustomDocsJson(),
    );
  }

  Future<void> _ask(String rawQuery) async {
    final query = rawQuery.trim();
    if (query.isEmpty || _sending) return;

    // Always re-index latest workspace snapshot so live figures stay fresh.
    _engine.syncWorkspace(TradeStateInherited.of(context));

    setState(() {
      _sending = true;
      _inputController.clear();
      _messages.add(RagChatMessage(
        id: 'm-${++_msgSeq}',
        isUser: true,
        text: query,
        timestamp: DateTime.now(),
      ));
    });

    RagResponse reply = _engine.answer(query);
    // When the pure-Dart backend gateway is verified online, enrich non-live
    // general queries through Redis-cached POST /v1/ai/ask (optional server LLM).
    final api = TradeLinkApiClient.instance;
    if (!reply.usedLiveWorkspace && api.lastHealth?.online == true) {
      try {
        final sw = Stopwatch()..start();
        final serverReply = await api.askAi(query);
        sw.stop();
        if (serverReply.answer.trim().isNotEmpty) {
          reply = RagResponse(
            query: query,
            answer: serverReply.answer,
            matches: reply.matches,
            confidence: reply.confidence,
            mode: serverReply.mode,
            suggestions: reply.suggestions,
            latencyMs: sw.elapsedMicroseconds / 1000.0,
          );
        }
      } catch (_) {
        // Seamless offline fallback to on-device HybridRagEngine result.
      }
    }

    if (!mounted) return;
    setState(() {
      _messages.add(RagChatMessage(
        id: 'm-${++_msgSeq}',
        isUser: false,
        text: reply.answer,
        timestamp: DateTime.now(),
        response: reply,
      ));
      _sending = false;
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 240),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _openAddDocSheet() {
    final titleCtrl = TextEditingController();
    final categoryCtrl = TextEditingController(text: 'Custom Law / Note');
    final bodyCtrl = TextEditingController();

    showGlassSheet<void>(
      context,
      title: 'Add to RAG Knowledge Base',
      builder: (sheetCtx) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Paste any regulation, customs SRO, tariff rule, contract clause, or product note. TradeLink AI indexes it immediately on-device.',
            style: TextStyle(fontSize: 13, color: Glass.muted(sheetCtx)),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: titleCtrl,
            decoration: const InputDecoration(
              labelText: 'Document Title',
              hintText: 'e.g. SRO 577 Import Duty Rule',
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: categoryCtrl,
            decoration: const InputDecoration(
              labelText: 'Category',
              hintText: 'e.g. Legislation & Law',
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: bodyCtrl,
            maxLines: 5,
            decoration: const InputDecoration(
              labelText: 'Content',
              hintText: 'Paste key rules, articles, numbers, or instructions…',
              alignLabelWithHint: true,
            ),
          ),
          const SizedBox(height: 16),
          GlassButton(
            label: 'Index Document',
            icon: Icons.library_add_check_rounded,
            onPressed: () async {
              final title = titleCtrl.text.trim();
              final body = bodyCtrl.text.trim();
              if (title.isEmpty || body.isEmpty) {
                showGlassToast(sheetCtx, 'Title and content are required.', error: true);
                return;
              }
              final doc = RagDocument(
                id: 'custom-${DateTime.now().millisecondsSinceEpoch}',
                title: title,
                category: categoryCtrl.text.trim().isEmpty
                    ? 'Custom'
                    : categoryCtrl.text.trim(),
                content: body,
                tags: const ['custom', 'note', 'rule'],
              );
              setState(() => _engine.addCustomDocument(doc));
              await _persistCustomDocs();
              if (sheetCtx.mounted) Navigator.pop(sheetCtx);
              if (mounted) {
                showGlassToast(context, 'Indexed "$title" (${_engine.chunkCount} chunks ready)');
              }
            },
          ),
        ],
      ),
    );
  }

  void _openModule(String moduleName) {
    final target = kTradeModules.where((m) => m.title == moduleName).firstOrNull;
    if (target != null) {
      target.open(context);
    } else if (moduleName == 'All modules') {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const ModulesDirectoryScreen()),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return GlassScaffold(
      title: 'TradeLink AI',
      subtitle: '${_engine.documentCount} docs · ${_engine.chunkCount} RAG chunks · offline-ready',
      actions: [
        GlassIconButton(
          icon: Icons.note_add_outlined,
          tooltip: 'Add document to knowledge base',
          onPressed: _openAddDocSheet,
        ),
      ],
      body: AdaptiveContentFrame(
        maxWidth: 880,
        child: Column(
          children: [
            Expanded(
              child: ListView.builder(
                controller: _scrollController,
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                itemCount: _messages.length + (_messages.length <= 1 ? 1 : 0),
                itemBuilder: (context, index) {
                  if (_messages.length <= 1 && index == 1) {
                    return _StarterChips(
                      prompts: _starterPrompts,
                      onSelect: _ask,
                    );
                  }
                  final msg = _messages[index];
                  return _MessageBubble(
                    message: msg,
                    onFollowUp: _ask,
                    onOpenModule: _openModule,
                  );
                },
              ),
            ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 14),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _inputController,
                        textInputAction: TextInputAction.send,
                        minLines: 1,
                        maxLines: 3,
                        onSubmitted: _ask,
                        decoration: const InputDecoration(
                          hintText: 'Ask about trade laws, HS codes, docs, LCs, deals…',
                          prefixIcon: Icon(Icons.auto_awesome_rounded, size: 19),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      height: 52,
                      width: 52,
                      child: FilledButton(
                        onPressed: _sending ? null : () => _ask(_inputController.text),
                        style: FilledButton.styleFrom(
                          padding: EdgeInsets.zero,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        child: const Icon(Icons.send_rounded, size: 20),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StarterChips extends StatelessWidget {
  const _StarterChips({required this.prompts, required this.onSelect});

  final List<String> prompts;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final p in prompts)
            ActionChip(
              avatar: const Icon(Icons.bolt_rounded, size: 15, color: AppColors.tradeTeal),
              label: Text(p, style: const TextStyle(fontSize: 12.5)),
              onPressed: () => onSelect(p),
            ),
        ],
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({
    required this.message,
    required this.onFollowUp,
    required this.onOpenModule,
  });

  final RagChatMessage message;
  final ValueChanged<String> onFollowUp;
  final ValueChanged<String> onOpenModule;

  @override
  Widget build(BuildContext context) {
    final isDark = Glass.dark(context);
    if (message.isUser) {
      return Align(
        alignment: Alignment.centerRight,
        child: Container(
          constraints: const BoxConstraints(maxWidth: 520),
          margin: const EdgeInsets.only(top: 10, left: 48),
          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 11),
          decoration: BoxDecoration(
            color: isDark ? AppColors.tradeTeal : AppColors.deepNavy,
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(18),
              topRight: Radius.circular(18),
              bottomLeft: Radius.circular(18),
              bottomRight: Radius.circular(6),
            ),
          ),
          child: Text(
            message.text,
            style: const TextStyle(color: Colors.white, fontSize: 14, height: 1.4),
          ),
        ),
      );
    }

    final response = message.response;
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 640),
        margin: const EdgeInsets.only(top: 10, right: 24),
        child: GlassCard(
          blur: false,
          radius: 18,
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.auto_awesome_rounded, size: 15, color: AppColors.tradeTeal),
                  const SizedBox(width: 6),
                  Text(
                    'TradeLink AI',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: Glass.text(context),
                    ),
                  ),
                  const Spacer(),
                  if (response != null && response.mode.startsWith('dart-server-rag')) ...[
                    const StatusPill('Server RAG', color: AppColors.successGreen),
                    const SizedBox(width: 6),
                  ],
                  if (response != null && response.usedLiveWorkspace) ...[
                    const StatusPill('Live Data', color: AppColors.oceanBlue),
                    const SizedBox(width: 6),
                  ],
                  if (response != null && response.latencyMs > 0)
                    Text(
                      '${response.latencyMs.toStringAsFixed(1)} ms',
                      style: TextStyle(fontSize: 10.5, color: Glass.muted(context)),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              _FormattedText(text: message.text),
              if (response != null && response.sources.isNotEmpty) ...[
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final s in response.sources)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: AppColors.tradeTeal.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          'Source: $s',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: AppColors.tradeTeal,
                          ),
                        ),
                      ),
                  ],
                ),
              ],
              if (response != null && response.suggestedModule != null) ...[
                const SizedBox(height: 10),
                TextButton.icon(
                  onPressed: () => onOpenModule(response.suggestedModule!),
                  icon: const Icon(Icons.open_in_new_rounded, size: 15),
                  label: Text('Open ${response.suggestedModule}'),
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  ),
                ),
              ],
              if (response != null && response.suggestions.isNotEmpty && response.sources.isNotEmpty) ...[
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final q in response.suggestions.take(3))
                      ActionChip(
                        label: Text(q, style: const TextStyle(fontSize: 11.5)),
                        visualDensity: VisualDensity.compact,
                        onPressed: () => onFollowUp(q),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Lightweight inline formatter supporting **bold**, *italic*, and `code`.
class _FormattedText extends StatelessWidget {
  const _FormattedText({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final baseStyle = TextStyle(
      fontSize: 13.8,
      height: 1.48,
      color: Glass.text(context),
    );
    final spans = <InlineSpan>[];
    final pattern = RegExp(r'(\*\*[^*]+\*\*|`[^`]+`|\*[^*]+\*)');
    var lastEnd = 0;

    for (final match in pattern.allMatches(text)) {
      if (match.start > lastEnd) {
        spans.add(TextSpan(text: text.substring(lastEnd, match.start)));
      }
      final token = match.group(0)!;
      if (token.startsWith('**')) {
        spans.add(TextSpan(
          text: token.substring(2, token.length - 2),
          style: const TextStyle(fontWeight: FontWeight.w700),
        ));
      } else if (token.startsWith('`')) {
        spans.add(TextSpan(
          text: token.substring(1, token.length - 1),
          style: TextStyle(
            fontFamily: 'monospace',
            fontSize: 12.5,
            backgroundColor: AppColors.tradeTeal.withValues(alpha: 0.12),
          ),
        ));
      } else {
        spans.add(TextSpan(
          text: token.substring(1, token.length - 1),
          style: const TextStyle(fontStyle: FontStyle.italic),
        ));
      }
      lastEnd = match.end;
    }

    if (lastEnd < text.length) {
      spans.add(TextSpan(text: text.substring(lastEnd)));
    }
    return Text.rich(TextSpan(style: baseStyle, children: spans));
  }
}
