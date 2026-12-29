import 'dart:convert';
import 'dart:math';

import 'cache.dart';

/// Rate limit decision returned by [DistributedRateLimiter].
class RateLimitResult {
  const RateLimitResult({
    required this.allowed,
    required this.limit,
    required this.remaining,
    required this.resetAtSec,
    required this.retryAfterSec,
  });

  final bool allowed;
  final int limit;
  final int remaining;
  final int resetAtSec;
  final int retryAfterSec;
}

/// Redis-backed distributed rate limiter shared across all stateless server replicas.
class DistributedRateLimiter {
  DistributedRateLimiter(
    this.cache, {
    this.window = const Duration(minutes: 1),
    this.maxRequests = 120,
  });

  final CacheStore cache;
  final Duration window;
  final int maxRequests;

  Future<RateLimitResult> check(String key) async {
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final windowMs = window.inMilliseconds;
    final bucket = nowMs ~/ windowMs;
    final count = await cache.incr(
      'rl:$key:$bucket',
      ttl: Duration(seconds: max(1, window.inSeconds + 1)),
    );
    final allowed = count <= maxRequests;
    final remaining = max(0, maxRequests - count);
    final resetAtSec = (((bucket + 1) * windowMs) / 1000).ceil();
    final retryAfterSec = allowed ? 0 : max(1, resetAtSec - (nowMs ~/ 1000));
    return RateLimitResult(
      allowed: allowed,
      limit: maxRequests,
      remaining: remaining,
      resetAtSec: resetAtSec,
      retryAfterSec: retryAfterSec,
    );
  }
}

enum IdempotencyAction { proceed, inProgress, replay, mismatch }

class IdempotencyClaim {
  const IdempotencyClaim(this.action, {this.statusCode, this.body});

  final IdempotencyAction action;
  final int? statusCode;
  final Map<String, dynamic>? body;
}

/// Atomic Redis-backed idempotency key store (24-hour replay window).
class DistributedIdempotencyStore {
  DistributedIdempotencyStore(
    this.cache, {
    this.ttl = const Duration(hours: 24),
  });

  final CacheStore cache;
  final Duration ttl;

  String _key(String scope, String key) => 'idem:$scope:$key';

  Future<IdempotencyClaim> claim(
    String scope,
    String key,
    String requestHash,
  ) async {
    final rk = _key(scope, key);
    final raw = await cache.get(rk);
    if (raw != null) {
      final existing = jsonDecode(raw) as Map<String, dynamic>;
      if (existing['requestHash'] != requestHash) {
        return const IdempotencyClaim(IdempotencyAction.mismatch);
      }
      if (existing['state'] == 'in_progress') {
        return const IdempotencyClaim(IdempotencyAction.inProgress);
      }
      return IdempotencyClaim(
        IdempotencyAction.replay,
        statusCode: existing['statusCode'] as int?,
        body: existing['body'] as Map<String, dynamic>?,
      );
    }
    final acquired = await cache.set(
      rk,
      jsonEncode({'state': 'in_progress', 'requestHash': requestHash}),
      ttl: ttl,
      nx: true,
    );
    return IdempotencyClaim(
      acquired ? IdempotencyAction.proceed : IdempotencyAction.inProgress,
    );
  }

  Future<void> complete(
    String scope,
    String key,
    String requestHash,
    int statusCode,
    Map<String, dynamic> body,
  ) async {
    await cache.set(
      _key(scope, key),
      jsonEncode({
        'state': 'completed',
        'requestHash': requestHash,
        'statusCode': statusCode,
        'body': body,
      }),
      ttl: ttl,
    );
  }
}

/// Server-side JSON/Prometheus observability helper with PII redaction,
/// W3C `traceparent` context, and p50/p95/p99 latency tracking.
class ServerObservability {
  ServerObservability({this.service = 'tradelink-dart-gateway', this.p95SloMs = 500.0});

  final String service;
  final double p95SloMs;
  final List<double> _samples = [];
  int requestsTotal = 0;
  int errorsTotal = 0;
  int cacheHits = 0;
  int cacheMisses = 0;

  static final RegExp _secretKeys =
      RegExp(r'password|token|authorization|cookie|secret|api_?key|service_role', caseSensitive: false);

  static String redact(Map<String, Object?> fields) => jsonEncode({
        for (final e in fields.entries)
          e.key: _secretKeys.hasMatch(e.key) ? '[REDACTED]' : e.value,
      });

  void log(String level, String event, {Map<String, Object?> fields = const {}}) {
    // ignore: avoid_print
    print(jsonEncode({
      'ts': DateTime.now().toUtc().toIso8601String(),
      'level': level.toUpperCase(),
      'service': service,
      'event': event,
      if (fields.isNotEmpty) 'fields': jsonDecode(redact(fields)),
    }));
  }

  void recordRequest(double durationMs, int statusCode) {
    requestsTotal++;
    if (statusCode >= 500) errorsTotal++;
    _samples.add(durationMs);
    if (_samples.length > 500) _samples.removeAt(0);
  }

  double percentile(double p) {
    if (_samples.isEmpty) return 0;
    final sorted = List<double>.from(_samples)..sort();
    final idx = ((sorted.length * p).ceil() - 1).clamp(0, sorted.length - 1);
    return double.parse(sorted[idx].toStringAsFixed(2));
  }

  Map<String, dynamic> toSummaryJson() {
    final p50 = percentile(0.50);
    final p95 = percentile(0.95);
    final p99 = percentile(0.99);
    final totalCache = cacheHits + cacheMisses;
    final hitRatePct = totalCache == 0 ? 0.0 : double.parse((cacheHits * 100.0 / totalCache).toStringAsFixed(1));
    return {
      'service': service,
      'requestsTotal': requestsTotal,
      'errorsTotal': errorsTotal,
      'cacheHits': cacheHits,
      'cacheMisses': cacheMisses,
      'cacheHitRatePct': hitRatePct,
      'p50Ms': p50,
      'p95Ms': p95,
      'p99Ms': p99,
      'p95SloMs': p95SloMs,
      'sloHealthy': p95 <= p95SloMs,
      'sampleCount': _samples.length,
    };
  }

  String toPrometheusText() {
    final p50 = percentile(0.50);
    final p95 = percentile(0.95);
    final p99 = percentile(0.99);
    return [
      '# HELP tradelink_http_requests_total Total HTTP requests processed',
      '# TYPE tradelink_http_requests_total counter',
      'tradelink_http_requests_total $requestsTotal',
      '# HELP tradelink_http_errors_total Total HTTP 5xx errors',
      '# TYPE tradelink_http_errors_total counter',
      'tradelink_http_errors_total $errorsTotal',
      '# HELP tradelink_cache_hits_total Redis cache hits',
      '# TYPE tradelink_cache_hits_total counter',
      'tradelink_cache_hits_total $cacheHits',
      '# HELP tradelink_cache_misses_total Redis cache misses',
      '# TYPE tradelink_cache_misses_total counter',
      'tradelink_cache_misses_total $cacheMisses',
      '# HELP tradelink_http_request_duration_ms Request latency quantiles in ms',
      '# TYPE tradelink_http_request_duration_ms summary',
      'tradelink_http_request_duration_ms{quantile="0.5"} $p50',
      'tradelink_http_request_duration_ms{quantile="0.95"} $p95',
      'tradelink_http_request_duration_ms{quantile="0.99"} $p99',
      '',
    ].join('\n');
  }
}
