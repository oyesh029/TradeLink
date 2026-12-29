import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tradelink/core/ai/rag_engine.dart';
import 'package:tradelink/core/ai/rag_models.dart';
import 'package:tradelink/core/api/circuit_breaker.dart';
import 'package:tradelink/core/api/pagination.dart';
import 'package:tradelink/core/intelligence/smart_insights.dart';
import 'package:tradelink/core/performance/debouncer.dart';
import 'package:tradelink/core/performance/response_cache.dart';
import 'package:tradelink/core/security/rate_limiter.dart';
import 'package:tradelink/core/security/security_service.dart';
import 'package:tradelink/database/local_database_service.dart';
import 'package:tradelink/models/trade_models.dart';
import 'package:tradelink/screens/insights/global_search_screen.dart';
import 'package:tradelink/screens/shell/modules_directory_sheet.dart';
import 'package:tradelink/state/trade_state.dart';
import 'package:tradelink/theme/app_theme.dart';
import 'package:tradelink/utils/client_validators.dart';
import 'package:tradelink/widgets/glass/glass.dart';

void main() {
  setUpAll(() async {
    await LocalDatabaseService.instance.initialize();
  });

  // ===========================================================================
  // 1. UNIT & WHITE-BOX TESTING (internal branches, invariants, state machine)
  // ===========================================================================
  group('White-box & Unit Testing', () {
    test('QuotationModel calculates subtotal, commission, and grandTotal across boundaries', () {
      final empty = QuotationModel(
        quotationId: 'q-empty',
        quotationNumber: 'Q-0',
        clientName: 'Test',
        rfqNumber: '-',
        incoterm: 'FOB',
        validityDays: 15,
        items: const [],
        freightInsurance: 0,
        commissionRatePct: 0,
        status: 'Draft',
      );
      expect(empty.subtotal, 0.0);
      expect(empty.commissionAmount, 0.0);
      expect(empty.grandTotal, 0.0);

      final multi = QuotationModel(
        quotationId: 'q-multi',
        quotationNumber: 'Q-1',
        clientName: 'Acme',
        rfqNumber: 'RFQ-1',
        incoterm: 'CIF',
        validityDays: 30,
        items: [
          QuotationItem(title: 'A', quantity: 100, unitPrice: 12.5),
          QuotationItem(title: 'B', quantity: 3, unitPrice: 333.33),
        ],
        freightInsurance: 250.0,
        commissionRatePct: 5.0,
        status: 'Sent',
      );
      expect(multi.subtotal, closeTo(2249.99, 0.01));
      expect(multi.commissionAmount, closeTo(112.50, 0.01));
      expect(multi.grandTotal, closeTo(2612.49, 0.01));
    });

    test('TradeState.markInvoicePaid is strictly idempotent (double pay books once)', () {
      final state = TradeState();
      final unpaid = state.invoices.firstWhere((i) => i.status == 'Unpaid');
      final ledgerBefore = state.ledgerEntries.length;
      final earningsBefore = state.totalMonthlyEarnings;

      state.markInvoicePaid(unpaid.invoiceId);
      final ledgerAfterFirst = state.ledgerEntries.length;
      final earningsAfterFirst = state.totalMonthlyEarnings;

      expect(unpaid.status, 'Paid');
      expect(ledgerAfterFirst, ledgerBefore + 1);
      expect(earningsAfterFirst, greaterThan(earningsBefore));

      // Second call must be a complete no-op
      state.markInvoicePaid(unpaid.invoiceId);
      expect(state.ledgerEntries.length, ledgerAfterFirst);
      expect(state.totalMonthlyEarnings, earningsAfterFirst);
    });

    test('TradeState.updateOrderStatus clamps progressPct and completes milestones on Delivered', () {
      final state = TradeState();
      final ord = state.orders.first;
      state.updateOrderStatus(ord.orderId, 'Shipped');
      expect(ord.status, 'Shipped');
      expect(ord.progressPct, inInclusiveRange(60, 85));

      state.updateOrderStatus(ord.orderId, 'Delivered');
      expect(ord.status, 'Delivered');
      expect(ord.progressPct, 100);
      expect(ord.milestones.every((m) => m.isCompleted), isTrue);

      // Out-of-bounds quotation removal is safe no-op
      final count = state.currentQuotation.items.length;
      state.removeQuotationItem(-1);
      state.removeQuotationItem(999);
      expect(state.currentQuotation.items.length, count);

      // Whitespace chat messages are ignored
      final msgCount = state.chatMessages.length;
      state.sendChatMessage('    \n\t  ');
      expect(state.chatMessages.length, msgCount);
    });

    test('CircuitBreaker transitions closed -> open -> halfOpen -> closed', () async {
      var now = DateTime.utc(2026, 1, 1);
      final transitions = <String>[];
      final cb = CircuitBreaker(
        name: 'qa-cb',
        failureThreshold: 2,
        successThreshold: 2,
        resetTimeout: const Duration(seconds: 10),
        clock: () => now,
        onStateChange: (from, to) => transitions.add('${from.name}->${to.name}'),
      );

      expect(cb.state, CircuitState.closed);
      cb.recordFailure();
      expect(cb.state, CircuitState.closed);
      cb.recordFailure();
      expect(cb.state, CircuitState.open);

      await expectLater(
        () => cb.execute(() async => 'blocked'),
        throwsA(isA<CircuitBreakerOpenException>()),
      );

      now = now.add(const Duration(seconds: 11));
      expect(cb.state, CircuitState.halfOpen);
      cb.recordSuccess();
      expect(cb.state, CircuitState.halfOpen);
      cb.recordSuccess();
      expect(cb.state, CircuitState.closed);
      expect(transitions, ['closed->open', 'open->halfOpen', 'halfOpen->closed']);
    });

    test('TtlCache enforces LRU eviction and TTL expiration', () {
      var now = DateTime.utc(2026, 1, 1);
      final cache = TtlCache<String, int>(
        maxEntries: 2,
        defaultTtl: const Duration(seconds: 30),
        clock: () => now,
      );
      cache.set('a', 1);
      cache.set('b', 2);
      expect(cache.get('a'), 1); // marks 'a' MRU
      cache.set('c', 3); // evicts 'b'
      expect(cache.get('b'), isNull);
      expect(cache.get('a'), 1);
      expect(cache.get('c'), 3);

      now = now.add(const Duration(seconds: 31));
      expect(cache.get('a'), isNull);
    });

    test('SecurityService Argon2id rejects wrong password and tampered hashes', () {
      final hash = SecurityService.hashPassword('Strong#Pass99!');
      expect(hash, startsWith(r'$argon2id$v=19$'));
      expect(SecurityService.verifyPassword('Strong#Pass99!', hash), isTrue);
      expect(SecurityService.verifyPassword('Wrong#Pass99!', hash), isFalse);
      expect(SecurityService.verifyPassword('', hash), isFalse);
      expect(SecurityService.verifyPassword('Strong#Pass99!', '${hash}x'), isFalse);
      expect(SecurityService.verifyPassword('Strong#Pass99!', 'corrupted'), isFalse);
    });

    test('compactMoney and money format boundary values cleanly', () {
      expect(money(0), '\$0');
      expect(money(12430), '\$12,430');
      expect(compactMoney(0), '\$0');
      expect(compactMoney(999), '\$999');
      expect(compactMoney(12430), '\$12.4K');
      expect(compactMoney(1250000), '\$1.25M');
      expect(compactMoney(-2500), '\$-2.5K');
    });
  });

  // ===========================================================================
  // 2. BLACK-BOX TESTING (user-facing edge cases, invalid/adversarial inputs)
  // ===========================================================================
  group('Black-box & Boundary Testing', () {
    test('ClientValidators rejects boundary/invalid/injection inputs and accepts valid ones', () {
      expect(ClientValidators.validateCompanyName(''), isNotNull);
      expect(ClientValidators.validateCompanyName('A'), isNotNull);
      expect(ClientValidators.validateCompanyName('A' * 51), isNotNull);
      expect(ClientValidators.validateCompanyName('Acme\u0000Corp'), isNotNull);
      expect(ClientValidators.validateCompanyName('Al Noor Traders'), isNull);

      expect(ClientValidators.validateEmail('not-an-email'), isNotNull);
      expect(ClientValidators.validateEmail('a@b'), isNotNull);
      expect(ClientValidators.validateEmail('buyer@tradelink.pk'), isNull);

      expect(ClientValidators.validatePhone('12345'), isNotNull);
      expect(ClientValidators.validatePhone('+92;DROP TABLE'), isNotNull);
      expect(ClientValidators.validatePhone('+92 300 1234567'), isNull);
    });

    test('searchTrade handles empty, multi-word, case-insensitive, gibberish, and SQLi payloads', () {
      final state = TradeState();
      expect(searchTrade(state, ''), isEmpty);
      expect(searchTrade(state, '    '), isEmpty);
      expect(searchTrade(state, 'noor 5531'), isNotEmpty);
      expect(searchTrade(state, 'NOOR 5531'), isNotEmpty);
      expect(searchTrade(state, 'zzzzzz-nonexistent-999'), isEmpty);
      expect(searchTrade(state, "' OR 1=1 --"), isEmpty);
      expect(searchTrade(state, '<script>alert(1)</script>'), isEmpty);
    });

    test('HybridRagEngine handles empty, typo, custom doc, and nonsense queries without crashing', () {
      final rag = HybridRagEngine();
      final emptyResp = rag.answer('   ');
      expect(emptyResp.answer, isNotEmpty);

      final sqliResp = rag.answer("' OR 1=1; DROP TABLE users;--");
      expect(sqliResp.answer, isNotEmpty);

      rag.addCustomDocument(const RagDocument(
        id: 'custom-qa-1',
        title: 'QA Customs Rule 2026',
        category: 'Customs',
        content: 'Special solar inverter rebate code SOL-2026 grants 5% duty relief on CIF invoices.',
      ));
      final customResp = rag.answer('SOL-2026 rebate duty relief');
      expect(customResp.answer, contains('5%'));
    });

    test('Fresh account never leaks demo insights or numbers in black-box flow', () {
      final state = TradeState();
      state.setCurrentUser(UserProfile(
        userId: 'usr-bb-fresh',
        fullName: 'New Trader',
        email: 'new@qa.pk',
        companyName: 'New QA',
        phone: '+923001112233',
        role: UserRole.importer,
        accountTier: 'Standard',
      ));
      expect(state.totalMonthlyEarnings, 0.0);
      expect(state.orders, isEmpty);
      expect(searchTrade(state, 'Al Noor'), isEmpty);
      expect(SmartInsightsEngine.analyze(state).first.kind, InsightKind.onboarding);
    });
  });

  // ===========================================================================
  // 3. STRESS, LOAD & CONCURRENCY TESTING
  // ===========================================================================
  group('Stress, Load & Isolation Testing', () {
    test('Stress: 2,000 clients & orders search and paginate accurately under 1000ms', () {
      final state = TradeState()..resetToEmptyWorkspace();
      for (var i = 0; i < 2000; i++) {
        state.clients.add(ClientModel(
          clientId: 'cli-s-$i',
          companyName: 'Stress Corp $i',
          country: i.isEven ? 'Dubai, UAE' : 'Hamburg, Germany',
          countryCode: i.isEven ? 'AE' : 'DE',
          role: 'Importer',
          status: 'Active',
          contactPerson: 'Contact $i',
          email: 'c$i@stress.test',
          phone: '+92300${i.toString().padLeft(7, '0')}',
          tradeLicense: 'LIC-$i',
          paymentTerms: 'Net 30',
          totalDeals: i % 10,
          tradeVolumeUsd: i * 100.0,
          rating: 4.5,
          notes: const [],
        ));
      }

      final sw = Stopwatch()..start();
      final hits = searchTrade(state, 'Stress Corp 1999');
      sw.stop();
      expect(hits.any((h) => h.title == 'Stress Corp 1999'), isTrue);
      expect(sw.elapsedMilliseconds, lessThan(1000));

      // Verify full pagination coverage across 2,000 items with zero loss/dupes
      final seen = <String>{};
      var offset = 0;
      while (true) {
        final page = PageResult.fromList(
          state.clients,
          PageRequest(pageSize: 50, offset: offset),
        );
        for (final c in page.items) {
          expect(seen.add(c.clientId), isTrue);
        }
        if (!page.hasMore) break;
        offset += page.items.length;
      }
      expect(seen.length, 2000);
    });

    test('Stress: 500 rapid Debouncer calls collapse into exactly 1 execution', () async {
      final debouncer = Debouncer(delay: const Duration(milliseconds: 30));
      var calls = 0;
      for (var i = 0; i < 500; i++) {
        debouncer.run(() => calls++);
      }
      await Future<void>.delayed(const Duration(milliseconds: 80));
      debouncer.dispose();
      expect(calls, 1);
    });

    test('Stress: 5,000 TtlCache writes/reads respect maxEntries cap cleanly', () {
      final cache = TtlCache<int, String>(maxEntries: 128);
      for (var i = 0; i < 5000; i++) {
        cache.set(i, 'val-$i');
        cache.get(i);
      }
      expect(cache.length, 128);
      expect(cache.hits, 5000);
    });

    test('Stress: 1,000 TokenBucketRateLimiter requests enforce exact per-key caps', () {
      final now = DateTime.utc(2026, 1, 1);
      final limiter = TokenBucketRateLimiter(
        capacity: 25,
        refillRatePerSecond: 1,
        clock: () => now,
      );
      var allowedA = 0;
      var allowedB = 0;
      for (var i = 0; i < 500; i++) {
        if (limiter.tryAcquire('user-a')) allowedA++;
        if (limiter.tryAcquire('user-b')) allowedB++;
      }
      expect(allowedA, 25);
      expect(allowedB, 25);
    });

    test('Stress: 100 rapid HybridRagEngine queries stay fast and deterministic', () {
      final rag = HybridRagEngine();
      final sw = Stopwatch()..start();
      for (var i = 0; i < 100; i++) {
        final r = rag.answer(i.isEven ? 'Incoterm CIF vs FOB' : 'UCP 600 letter of credit');
        expect(r.answer, isNotEmpty);
      }
      sw.stop();
      expect(sw.elapsedMilliseconds, lessThan(5000));
    });

    test('Stress: 50 rapid demo <-> fresh account switches leave zero leaked data', () {
      final state = TradeState();
      final demo = UserProfile(
        userId: 'usr-001',
        fullName: 'Awais Ahmad',
        email: 'awais@tradelink.pk',
        companyName: 'Noor Trader',
        phone: '03000000000',
        role: UserRole.agent,
        accountTier: 'Premium Agent',
      );
      final fresh = UserProfile(
        userId: 'usr-fresh-stress',
        fullName: 'Fresh User',
        email: 'fresh@stress.pk',
        companyName: 'Fresh Co',
        phone: '+923001112233',
        role: UserRole.agent,
        accountTier: 'Standard',
      );

      for (var i = 0; i < 25; i++) {
        state.setCurrentUser(fresh);
        expect(state.orders, isEmpty);
        expect(state.totalMonthlyEarnings, 0.0);
        state.setCurrentUser(demo);
        expect(state.orders, isNotEmpty);
        expect(state.totalMonthlyEarnings, greaterThan(0));
      }
    });
  });

  // ===========================================================================
  // 4. COLLECTIVE FULL-APP SMOKE MATRIX (ALL 27+ MODULES, LIGHT + DARK PHONES)
  // ===========================================================================
  group('Collective Full-App Module Matrix', () {
    const viewports = [
      (Size(1170, 2532), 3.0, false, 'Light 390x844'),
      (Size(1080, 2220), 3.0, true, 'Dark 360x740'),
    ];

    for (final (size, dpr, isDark, label) in viewports) {
      testWidgets('All kTradeModules render cleanly without exceptions ($label)', (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = dpr;
        addTearDown(tester.view.reset);

        final failures = <String>[];
        for (final module in kTradeModules) {
          await tester.pumpWidget(
            TradeStateInherited(
              key: UniqueKey(),
              notifier: TradeState(),
              child: MaterialApp(
                theme: isDark ? AppTheme.darkTheme : AppTheme.lightTheme,
                home: Builder(builder: module.builder),
              ),
            ),
          );
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 350));
          final err = tester.takeException();
          if (err != null) {
            failures.add('${module.title} ($label): $err');
          }
        }
        expect(failures, isEmpty, reason: failures.join('\n'));
      });
    }
  });
}
