import 'dart:async';

import '../observability/structured_logger.dart';
import '../observability/telemetry.dart';
import '../security/rate_limiter.dart';
import 'circuit_breaker.dart';
import 'idempotency.dart';

/// Raised when an API operation exceeds its configured timeout budget.
class ApiTimeoutException implements Exception {
  const ApiTimeoutException(this.operation, this.timeout);

  final String operation;
  final Duration timeout;

  @override
  String toString() =>
      'Operation "$operation" timed out after ${timeout.inMilliseconds}ms.';
}

/// Default headers sent to backend gateway endpoints (Brotli compression +
/// OpenTelemetry trace propagation + optional idempotency key).
Map<String, String> buildResilientHeaders({
  required TraceContext traceContext,
  String? idempotencyKey,
  Map<String, String> extra = const {},
}) =>
    {
      'Accept': 'application/json',
      'Accept-Encoding': 'br, gzip, deflate',
      'traceparent': traceContext.toTraceParent(),
      'Idempotency-Key': ?idempotencyKey,
      ...extra,
    };

/// Composes rate limiting, circuit breaking, API timeouts, idempotency keys,
/// structured logging, and OpenTelemetry / p95 latency monitoring around any
/// async backend or third-party call.
class ResilientApiClient {
  ResilientApiClient({
    required this.name,
    this.defaultTimeout = const Duration(seconds: 10),
    this.uploadTimeout = const Duration(seconds: 30),
    CircuitBreaker? breaker,
    TokenBucketRateLimiter? rateLimiter,
    Telemetry? telemetry,
    StructuredLogger? logger,
  })  : breaker = breaker ?? CircuitBreaker(name: name),
        rateLimiter = rateLimiter ?? TokenBucketRateLimiter(),
        _telemetry = telemetry ?? Telemetry.instance,
        _logger = logger ?? StructuredLogger.instance;

  final String name;
  final Duration defaultTimeout;
  final Duration uploadTimeout;
  final CircuitBreaker breaker;
  final TokenBucketRateLimiter rateLimiter;
  final Telemetry _telemetry;
  final StructuredLogger _logger;

  Future<T> execute<T>({
    required String operation,
    required Future<T> Function(Map<String, String> headers) call,
    Duration? timeout,
    bool mutating = false,
    String? idempotencyKey,
    Map<String, String> extraHeaders = const {},
  }) async {
    final limitKey = '$name:$operation';
    if (!rateLimiter.tryAcquire(limitKey)) {
      throw RateLimitExceededException(limitKey, rateLimiter.retryAfter(limitKey));
    }

    final effectiveTimeout = timeout ?? defaultTimeout;
    final key = mutating ? (idempotencyKey ?? IdempotencyKeyStore.generateUuidV4()) : null;

    return _telemetry.trace('$name.$operation', (ctx) async {
      final headers = buildResilientHeaders(
        traceContext: ctx,
        idempotencyKey: key,
        extra: extraHeaders,
      );

      try {
        final result = await breaker.execute(() async {
          try {
            return await call(headers).timeout(effectiveTimeout);
          } on TimeoutException {
            throw ApiTimeoutException(operation, effectiveTimeout);
          }
        });
        _logger.debug(
          'api.ok',
          fields: {'client': name, 'operation': operation, 'mutating': mutating},
          traceId: ctx.traceId,
          spanId: ctx.spanId,
        );
        return result;
      } catch (e) {
        _logger.warn(
          'api.error',
          fields: {
            'client': name,
            'operation': operation,
            'errorType': e.runtimeType.toString(),
            'breakerState': breaker.state.name,
          },
          traceId: ctx.traceId,
          spanId: ctx.spanId,
        );
        rethrow;
      }
    });
  }
}
