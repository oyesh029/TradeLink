import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tradelink/core/ai/rag_engine.dart';
import 'package:tradelink/core/ai/rag_models.dart';
import 'package:tradelink/core/ai/rag_workspace_sync.dart';
import 'package:tradelink/screens/insights/ai_assistant_screen.dart';
import 'package:tradelink/state/trade_state.dart';
import 'package:tradelink/theme/app_theme.dart';

void main() {
  group('HybridRagEngine retrieval & synthesis', () {
    test('answers questions across Incoterms, LC, laws, documents, products, and brokerage', () {
      final engine = HybridRagEngine();

      final incoterms = engine.answer('Compare FOB vs CIF risk transfer');
      expect(incoterms.confidence, RagConfidence.high);
      expect(incoterms.answer, contains('Free On Board'));
      expect(incoterms.sources, isNotEmpty);

      final lc = engine.answer('what is lc ucp 600');
      expect(lc.answer, contains('UCP 600'));
      expect(lc.suggestedModule, 'Letters of Credit');

      final law = engine.answer('Pakistan customs act weboc psw rules');
      expect(law.answer, contains('1969'));
      expect(law.answer, contains('WeBOC'));

      final docs = engine.answer('required export shipping docs checklist');
      expect(docs.answer, contains('Commercial Invoice'));
      expect(docs.answer, contains('Packing List'));

      final hs = engine.answer('hs code for basmati rice');
      expect(hs.answer, contains('1006.30'));

      final broker = engine.answer('how does a commission broker agent work');
      expect(broker.answer, contains('commission'));
    });

    test('handles typos via character trigram similarity', () {
      final engine = HybridRagEngine();
      final res = engine.answer('phytosanitary certficate basmti');
      expect(res.matches, isNotEmpty);
      expect(res.answer.toLowerCase(), contains('rice'));
    });

    test('indexes live TradeState workspace records dynamically', () {
      final engine = HybridRagEngine();
      final state = TradeState();
      engine.syncWorkspace(state);

      final fx = engine.answer('live FX exchange rates USD PKR');
      expect(fx.usedLiveWorkspace, isTrue);
      expect(fx.answer, contains('PKR'));

      final shipment = engine.answer('my active shipment vessel status');
      expect(shipment.usedLiveWorkspace, isTrue);

      state.dispose();
    });

    test('supports custom user documents & JSON export/import persistence', () {
      final engine = HybridRagEngine();
      engine.addCustomDocument(const RagDocument(
        id: 'custom-sro-999',
        title: 'SRO 999 Solar Panel Exemption',
        category: 'Legislation & Law',
        content: 'Solar PV panels under HS 8541.43 are exempt from customs duty until 2028.',
        tags: ['solar', 'sro', 'exemption'],
      ));

      final hit = engine.answer('SRO 999 solar exemption');
      expect(hit.answer, contains('8541.43'));
      expect(hit.sources, contains('SRO 999 Solar Panel Exemption'));

      final json = engine.exportCustomDocsJson();
      final reloaded = HybridRagEngine()..importCustomDocsJson(json);
      expect(reloaded.answer('SRO 999 solar').answer, contains('2028'));
      expect(reloaded.removeCustomDocument('custom-sro-999'), isTrue);
    });

    test('never hallucinates on unrelated out-of-domain prompts', () {
      final engine = HybridRagEngine();
      final res = engine.answer('xqzv99 blorfle quantum');
      expect(res.confidence, RagConfidence.none);
      expect(res.matches, isEmpty);
      expect(res.answer, contains('didn\'t find a strong match'));
    });
  });

  group('AiAssistantScreen widget integration', () {
    testWidgets('shows starter chips, answers a query, cites sources, and handles custom docs',
        (tester) async {
      final state = TradeState();
      await tester.pumpWidget(
        TradeStateInherited(
          notifier: state,
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: const AiAssistantScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('TradeLink AI'), findsWidgets);
      expect(find.text('Explain FOB vs CIF'), findsOneWidget);

      await tester.tap(find.text('Explain FOB vs CIF'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Source:'), findsWidgets);
      expect(find.textContaining('Free On Board'), findsOneWidget);
      expect(tester.takeException(), isNull);

      state.dispose();
    });
  });
}
