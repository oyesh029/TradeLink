import 'dart:collection';

import '../security/security_service.dart';

/// W3C Trace Context (`traceparent`) generator & propagator compatible with
/// OpenTelemetry collectors and backend instrumentation.
class TraceContext {
  const TraceContext({
    required this.traceId,
    required this.spanId,
    this.sampled = true,
  });

  final String traceId; // 32 lowercase hex chars
  final String spanId; // 16 lowercase hex chars
  final bool sampled;

  factory TraceContext.root({bool sampled = true}) => TraceContext(
        traceId: _randomHex(16),
        spanId: _randomHex(8),
        sampled: sampled,
      );

  TraceContext child() => TraceContext(
        traceId: traceId,
        spanId: _randomHex(8),
        sampled: sampled,
      );

  /// Formats W3C header `00-<traceId>-<spanId>-<flags>`.
  String toTraceParent() => '00-$traceId-$spanId-${sampled ? '01' : '00'}';

  static String _randomHex(int byteCount) {
    final bytes = SecurityService.randomBytes(byteCount);
    final sb = StringBuffer();
    for (final b in bytes) {
      sb.write(b.toRadixString(16).padLeft(2, '0'));
    }
    return sb.toString();
  }
}

/// Completed OpenTelemetry-compatible span record.
class TelemetrySpan {
  TelemetrySpan({
    required this.name,
    required this.context,
    this.parentSpanId,
    required this.startTimeUnixNano,
    required this.endTimeUnixNano,
    required this.statusOk,
    this.attributes = const {},
  });

  final String name;
  final TraceContext context;
  final String? parentSpanId;
  final int startTimeUnixNano;
  final int endTimeUnixNano;
  final bool statusOk;
  final Map<String, Object?> attributes;

  double get durationMs => (endTimeUnixNano - startTimeUnixNano) / 1e6;

  /// Converts to OTLP/HTTP JSON span representation.
  Map<String, Object?> toOtlpJson() => {
        'traceId': context.traceId,
        'spanId': context.spanId,
        if (parentSpanId != null) 'parentSpanId': parentSpanId,
        'name': name,
        'kind': 3, // SPAN_KIND_CLIENT
        'startTimeUnixNano': '$startTimeUnixNano',
        'endTimeUnixNano': '$endTimeUnixNano',
        'status': {'code': statusOk ? 1 : 2},
        'attributes': [
          for (final e in attributes.entries)
            {
              'key': e.key,
              'value': {'stringValue': '${e.value}'},
            },
        ],
      };
}

/// Point-in-time snapshot of latency percentiles and error rate.
class LatencySnapshot {
  const LatencySnapshot({
    required this.count,
    required this.errorCount,
    required this.p50Ms,
    required this.p95Ms,
    required this.p99Ms,
    required this.maxMs,
    required this.avgMs,
  });

  final int count;
  final int errorCount;
  final double p50Ms;
  final double p95Ms;
  final double p99Ms;
  final double maxMs;
  final double avgMs;

  double get errorRate => count == 0 ? 0.0 : errorCount / count;
}

/// Sliding-window latency tracker monitoring `p50`, `p95`, and `p99` SLOs.
class LatencyTracker {
  LatencyTracker({
    this.windowSize = 200,
    this.p95SloMs = 500.0,
    this.onSloBreach,
  });

  final int windowSize;
  final double p95SloMs;
  final void Function(String operation, LatencySnapshot snapshot)? onSloBreach;

  final Map<String, Queue<double>> _samples = {};
  final Map<String, int> _errors = {};

  void record(String operation, double durationMs, {bool isError = false}) {
    final queue = _samples.putIfAbsent(operation, () => Queue<double>());
    queue.addLast(durationMs);
    while (queue.length > windowSize) {
      queue.removeFirst();
    }
    if (isError) {
      _errors[operation] = (_errors[operation] ?? 0) + 1;
    }
    if (onSloBreach != null && queue.length >= 20) {
      final snap = snapshot(operation);
      if (snap.p95Ms > p95SloMs) {
        onSloBreach!(operation, snap);
      }
    }
  }

  LatencySnapshot snapshot(String operation) {
    final queue = _samples[operation];
    if (queue == null || queue.isEmpty) {
      return const LatencySnapshot(
        count: 0,
        errorCount: 0,
        p50Ms: 0,
        p95Ms: 0,
        p99Ms: 0,
        maxMs: 0,
        avgMs: 0,
      );
    }
    final sorted = queue.toList()..sort();
    final sum = sorted.fold<double>(0, (a, b) => a + b);
    double percentile(double p) {
      final idx = ((sorted.length * p).ceil() - 1).clamp(0, sorted.length - 1);
      return sorted[idx];
    }

    return LatencySnapshot(
      count: sorted.length,
      errorCount: _errors[operation] ?? 0,
      p50Ms: percentile(0.50),
      p95Ms: percentile(0.95),
      p99Ms: percentile(0.99),
      maxMs: sorted.last,
      avgMs: sum / sorted.length,
    );
  }
}

/// Lightweight OpenTelemetry facade combining trace context, span export buffer,
/// and p95 latency tracking.
class Telemetry {
  Telemetry._();
  static final Telemetry instance = Telemetry._();

  final LatencyTracker latency = LatencyTracker();
  final List<TelemetrySpan> _recentSpans = [];
  static const int _maxSpans = 200;

  List<TelemetrySpan> get recentSpans => List.unmodifiable(_recentSpans);

  Future<T> trace<T>(
    String name,
    Future<T> Function(TraceContext ctx) fn, {
    TraceContext? parent,
    Map<String, Object?> attributes = const {},
  }) async {
    final ctx = parent?.child() ?? TraceContext.root();
    final startUs = DateTime.now().toUtc().microsecondsSinceEpoch;
    var ok = true;
    try {
      return await fn(ctx);
    } catch (_) {
      ok = false;
      rethrow;
    } finally {
      final endUs = DateTime.now().toUtc().microsecondsSinceEpoch;
      final durationMs = (endUs - startUs) / 1000.0;
      latency.record(name, durationMs, isError: !ok);
      _recentSpans.add(
        TelemetrySpan(
          name: name,
          context: ctx,
          parentSpanId: parent?.spanId,
          startTimeUnixNano: startUs * 1000,
          endTimeUnixNano: endUs * 1000,
          statusOk: ok,
          attributes: attributes,
        ),
      );
      if (_recentSpans.length > _maxSpans) {
        _recentSpans.removeAt(0);
      }
    }
  }

  /// Builds an OTLP/HTTP JSON export payload for an OpenTelemetry collector.
  Map<String, Object?> buildOtlpPayload({String serviceName = 'tradelink-app'}) => {
        'resourceSpans': [
          {
            'resource': {
              'attributes': [
                {
                  'key': 'service.name',
                  'value': {'stringValue': serviceName},
                },
              ],
            },
            'scopeSpans': [
              {
                'scope': {'name': 'tradelink.telemetry', 'version': '1.0.0'},
                'spans': [for (final s in _recentSpans) s.toOtlpJson()],
              },
            ],
          },
        ],
      };

  void clearSpans() => _recentSpans.clear();
}
