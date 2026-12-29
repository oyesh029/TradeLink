import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:tradelink/core/api/circuit_breaker.dart';
import 'package:tradelink/core/api/idempotency.dart';
import 'package:tradelink/core/api/pagination.dart';
import 'package:tradelink/core/api/resilient_api_client.dart';
import 'package:tradelink/core/mvvm/optimistic_mutation.dart';
import 'package:tradelink/core/observability/structured_logger.dart';
import 'package:tradelink/core/observability/telemetry.dart';
import 'package:tradelink/core/performance/debouncer.dart';
import 'package:tradelink/core/performance/response_cache.dart';
import 'package:tradelink/core/reliability/sync_job_queue.dart';
import 'package:tradelink/core/security/argon2id.dart';
import 'package:tradelink/core/security/rate_limiter.dart';
import 'package:tradelink/core/security/rbac.dart';
import 'package:tradelink/core/security/security_service.dart';
import 'package:tradelink/database/local_database_service.dart';
import 'package:tradelink/models/trade_models.dart';
import 'package:tradelink/services/supabase/supabase_backend.dart';
import 'package:tradelink/widgets/media/optimized_image.dart';

void main() {
  group('Argon2id password hashing', () {
    test('generates valid PHC string, verifies match & rejects mismatch', () {
      final salt = Uint8List.fromList(List.generate(16, (i) => i + 1));
      final hash = Argon2id.hash(
        'TradeLink#2026!',
        salt: salt,
        memoryKiB: 512,
        iterations: 2,
        parallelism: 1,
      );
      expect(hash, startsWith(r'$argon2id$v=19$m=512,t=2,p=1$'));
      expect(Argon2id.isArgon2idHash(hash), isTrue);
      expect(Argon2id.verify('TradeLink#2026!', hash), isTrue);
      expect(Argon2id.verify('WrongPassword!', hash), isFalse);
    });

    test('SecurityService emits Argon2id and still verifies legacy PBKDF2', () {
      final argon = SecurityService.hashPassword('Pass#1234!', memoryKiB: 256);
      expect(Argon2id.isArgon2idHash(argon), isTrue);
      expect(SecurityService.isHashedPassword(argon), isTrue);
      expect(SecurityService.verifyPassword('Pass#1234!', argon), isTrue);

      final legacy = SecurityService.hashPassword(
        'Pass#1234!',
        useArgon2id: false,
        iterations: 1000,
      );
      expect(legacy, startsWith(r'pbkdf2$'));
      expect(SecurityService.verifyPassword('Pass#1234!', legacy), isTrue);
    });
  });

  group('Performance: Cache, Debouncer, Pagination, WebP', () {
    test('TtlCache caches hits, expires entries, and evicts LRU', () {
      var now = DateTime.utc(2026, 1, 1);
      final cache = TtlCache<String, int>(
        maxEntries: 2,
        defaultTtl: const Duration(seconds: 10),
        clock: () => now,
      );

      cache.set('a', 1);
      cache.set('b', 2);
      expect(cache.get('a'), 1); // marks 'a' MRU
      cache.set('c', 3); // evicts 'b'
      expect(cache.get('b'), isNull);
      expect(cache.get('a'), 1);

      now = now.add(const Duration(seconds: 11));
      expect(cache.get('a'), isNull);
      expect(cache.hits, greaterThan(0));
    });

    test('Debouncer fires only the latest callback after delay', () async {
      final debouncer = Debouncer(delay: const Duration(milliseconds: 40));
      var calls = 0;
      String? last;
      for (final term in ['a', 'al', 'al n', 'al noor']) {
        debouncer.run(() {
          calls++;
          last = term;
        });
      }
      await Future<void>.delayed(const Duration(milliseconds: 90));
      expect(calls, 1);
      expect(last, 'al noor');
      debouncer.dispose();
    });

    test('PageResult slices lists and LocalDatabaseService paginates & batches', () async {
      final page = PageResult.fromList([1, 2, 3, 4, 5], const PageRequest(pageSize: 2, offset: 2));
      expect(page.items, [3, 4]);
      expect(page.hasMore, isTrue);
      expect(page.totalCount, 5);

      await LocalDatabaseService.instance.initialize();
      final clientPage = await LocalDatabaseService.instance.getClientsPage(
        const PageRequest(pageSize: 2, offset: 0),
      );
      expect(clientPage.items.length, lessThanOrEqualTo(2));

      final batch = await LocalDatabaseService.instance.getClientsByIds(
        clientPage.items.map((c) => c.clientId),
      );
      expect(batch.length, clientPage.items.length);
    });

    test('WebP magic bytes and URL transformation work correctly', () {
      final webpHeader = Uint8List.fromList([
        0x52, 0x49, 0x46, 0x46, // RIFF
        0x24, 0x00, 0x00, 0x00,
        0x57, 0x45, 0x42, 0x50, // WEBP
      ]);
      expect(SecurityService.matchesFileMagicBytes('webp', webpHeader), isTrue);
      expect(SupabaseBackend.allowedDocumentExtensions.contains('webp'), isTrue);
      expect(SupabaseBackend.contentTypeFor('photo.webp'), 'image/webp');

      final transformed = buildWebPImageUrl(
        'https://proj.supabase.co/storage/v1/object/public/photos/sample.png',
        width: 400,
      );
      expect(transformed, contains('/render/image/public/'));
      expect(transformed, contains('format=webp'));
      expect(transformed, contains('width=400'));
    });
  });

  group('Security: RBAC, SQL sanitization, rate limiter, no client secrets', () {
    test('RbacPolicy allows authorized actions and throws for forbidden roles', () {
      expect(RbacPolicy.can(UserRole.admin, Permission.fxRatesWrite), isTrue);
      expect(RbacPolicy.can(UserRole.importer, Permission.clientsDelete), isFalse);
      expect(
        () => RbacPolicy.require(UserRole.importer, Permission.adminManageUsers),
        throwsA(isA<ForbiddenException>()),
      );
    });

    test('sanitizeSearchQuery strips PostgREST/SQL metacharacters', () {
      final q = SupabaseBackend.sanitizeSearchQuery('8517%,OR(1=1);--"\'\\');
      expect(q.contains(','), isFalse);
      expect(q.contains(';'), isFalse);
      expect(q.contains("'"), isFalse);
      expect(q.contains('"'), isFalse);
      expect(q.contains('('), isFalse);
    });

    test('TokenBucketRateLimiter enforces burst capacity and refills over time', () {
      var now = DateTime.utc(2026, 1, 1);
      final limiter = TokenBucketRateLimiter(
        capacity: 2,
        refillRatePerSecond: 1,
        clock: () => now,
      );
      expect(limiter.tryAcquire('fx'), isTrue);
      expect(limiter.tryAcquire('fx'), isTrue);
      expect(limiter.tryAcquire('fx'), isFalse);
      now = now.add(const Duration(seconds: 1));
      expect(limiter.tryAcquire('fx'), isTrue);
    });

    test('no server-only secrets exist inside lib/', () {
      final forbidden = [
        'SUPABASE_SERVICE_ROLE_KEY',
        'UPSTASH_REDIS_REST_TOKEN',
        'EXTERNAL_FX_API_KEY',
        'GEMINI_API_KEY',
        'COOKIE_SECRET',
        'BACKUP_PASSPHRASE',
      ];
      final libDir = Directory('lib');
      for (final entity in libDir.listSync(recursive: true)) {
        if (entity is File && entity.path.endsWith('.dart')) {
          final text = entity.readAsStringSync();
          for (final secret in forbidden) {
            expect(
              text.contains(secret),
              isFalse,
              reason: 'Found server-only secret name "$secret" in ${entity.path}',
            );
          }
        }
      }
    });

    test('no raw SQL string interpolation in lib/database/', () {
      final dbFile = File('lib/database/local_database_service.dart').readAsStringSync();
      expect(
        RegExp(r'rawQuery\([^)]*\$').hasMatch(dbFile),
        isFalse,
        reason: 'rawQuery must never interpolate variables directly',
      );
    });
  });

  group('Reliability: CircuitBreaker, Idempotency, Timeouts, Queue, Optimistic UI', () {
    test('CircuitBreaker opens on failures and recovers via halfOpen', () async {
      var now = DateTime.utc(2026, 1, 1);
      final breaker = CircuitBreaker(
        name: 'test',
        failureThreshold: 2,
        successThreshold: 1,
        resetTimeout: const Duration(seconds: 10),
        clock: () => now,
      );

      for (var i = 0; i < 2; i++) {
        await expectLater(
          breaker.execute(() async => throw StateError('boom')),
          throwsStateError,
        );
      }
      expect(breaker.state, CircuitState.open);
      await expectLater(
        breaker.execute(() async => 'ok'),
        throwsA(isA<CircuitBreakerOpenException>()),
      );

      now = now.add(const Duration(seconds: 11));
      expect(breaker.state, CircuitState.halfOpen);
      expect(await breaker.execute(() async => 'recovered'), 'recovered');
      expect(breaker.state, CircuitState.closed);
    });

    test('ResilientApiClient sends Brotli, traceparent, Idempotency-Key and enforces timeout', () async {
      final client = ResilientApiClient(
        name: 'gateway',
        defaultTimeout: const Duration(milliseconds: 60),
      );
      Map<String, String>? capturedHeaders;
      await client.execute<String>(
        operation: 'createOrder',
        mutating: true,
        call: (headers) async {
          capturedHeaders = headers;
          return 'ok';
        },
      );
      expect(capturedHeaders?['Accept-Encoding'], contains('br'));
      expect(capturedHeaders?['traceparent'], matches(RegExp(r'^00-[0-9a-f]{32}-[0-9a-f]{16}-01$')));
      expect(IdempotencyKeyStore.isValidKey(capturedHeaders?['Idempotency-Key'] ?? ''), isTrue);

      await expectLater(
        client.execute<void>(
          operation: 'slowOp',
          call: (_) => Future<void>.delayed(const Duration(milliseconds: 200)),
        ),
        throwsA(isA<ApiTimeoutException>()),
      );
    });

    test('IdempotencyKeyStore produces deterministic payload hash keys', () {
      final k1 = IdempotencyKeyStore.forPayload(
        scope: 'order',
        payload: {'b': 2, 'a': 1},
      );
      final k2 = IdempotencyKeyStore.forPayload(
        scope: 'order',
        payload: {'a': 1, 'b': 2},
      );
      expect(k1, k2);
      expect(IdempotencyKeyStore.isValidKey(k1), isTrue);
    });

    test('SyncJobQueue retries with backoff, deduplicates, and moves to DLQ', () async {
      var now = DateTime.utc(2026, 1, 1);
      final queue = SyncJobQueue(
        baseBackoff: const Duration(seconds: 1),
        clock: () => now,
      );
      queue.registerHandler('fail', (_) async => throw StateError('offline'));

      final job = SyncJob(
        id: 'j1',
        type: 'fail',
        payload: const {},
        idempotencyKey: 'idem-job-1',
        maxAttempts: 2,
        nextRunAt: now,
      );
      expect(queue.enqueue(job), isTrue);
      expect(queue.enqueue(job), isFalse, reason: 'Duplicate idempotency key must be ignored');

      await queue.processDue();
      expect(queue.pendingJobs.length, 1);
      now = now.add(const Duration(seconds: 2));
      await queue.processDue();
      expect(queue.deadLetterJobs.length, 1);
      expect(queue.retryDeadLetter('j1'), isTrue);
      expect(queue.pendingJobs.length, 1);
    });

    test('runOptimisticMutation rolls back local state when remote fails', () async {
      final items = ['A', 'B'];
      final res = await runOptimisticMutation<void>(
        applyLocal: () => items.remove('A'),
        remoteCall: () async => throw StateError('network down'),
        rollbackLocal: () => items.insert(0, 'A'),
      );
      expect(res.succeeded, isFalse);
      expect(res.rolledBack, isTrue);
      expect(items, ['A', 'B']);
    });
  });

  group('Observability: Structured Logs, OpenTelemetry, p95 SLO', () {
    test('StructuredLogger emits valid JSON and redacts PII & secrets', () {
      final lines = <String>[];
      final logger = StructuredLogger(
        service: 'test-svc',
        minLevel: LogLevel.debug,
        sink: lines.add,
      );
      logger.info(
        'user.login',
        traceId: 'abcd',
        fields: {
          'email': 'awais@tradelink.pk',
          'apiKey': 'super-secret-value',
          'ok': true,
        },
      );
      expect(lines.length, 1);
      final decoded = jsonDecode(lines.first) as Map<String, dynamic>;
      expect(decoded['event'], 'user.login');
      expect(decoded['trace_id'], 'abcd');
      final fields = decoded['fields'] as Map<String, dynamic>;
      expect(fields['apiKey'], '[REDACTED]');
      expect(fields['email'], isNot('awais@tradelink.pk'));
    });

    test('LatencyTracker calculates p50/p95/p99 and triggers SLO breach callback', () {
      var breached = false;
      final tracker = LatencyTracker(
        windowSize: 100,
        p95SloMs: 500,
        onSloBreach: (_, __) => breached = true,
      );
      for (var i = 1; i <= 18; i++) {
        tracker.record('api.fx', 100);
      }
      tracker.record('api.fx', 900);
      tracker.record('api.fx', 900);
      final snap = tracker.snapshot('api.fx');
      expect(snap.p50Ms, 100);
      expect(snap.p95Ms, 900);
      expect(breached, isTrue);
    });

    test('Telemetry exports OTLP-compatible resourceSpans JSON', () async {
      Telemetry.instance.clearSpans();
      await Telemetry.instance.trace('test.op', (_) async => 42);
      final payload = Telemetry.instance.buildOtlpPayload();
      expect(payload['resourceSpans'], isA<List>());
      final spans =
          (((payload['resourceSpans'] as List).first as Map)['scopeSpans'] as List)
              .first['spans'] as List;
      expect(spans.length, 1);
      expect((spans.first as Map)['name'], 'test.op');
    });
  });
}
