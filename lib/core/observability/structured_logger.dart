import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../security/security_service.dart';

enum LogLevel { debug, info, warn, error }

/// Emits structured JSON log lines with correlation/trace IDs and automatic
/// redaction of PII and secrets (CWE-532).
class StructuredLogger {
  StructuredLogger({
    this.service = 'tradelink-app',
    this.minLevel = kReleaseMode ? LogLevel.info : LogLevel.debug,
    void Function(String line)? sink,
  }) : _sink = sink ?? debugPrint;

  static final StructuredLogger instance = StructuredLogger();

  final String service;
  final LogLevel minLevel;
  final void Function(String line) _sink;

  static const Set<String> _sensitiveKeys = {
    'password',
    'token',
    'authorization',
    'cookie',
    'apikey',
    'api_key',
    'secret',
    'idtoken',
    'refresh_token',
    'service_role_key',
  };

  static const Set<String> _piiKeys = {'email', 'phone', 'identifier'};

  void debug(String event, {Map<String, Object?> fields = const {}, String? traceId, String? spanId}) =>
      _log(LogLevel.debug, event, fields: fields, traceId: traceId, spanId: spanId);

  void info(String event, {Map<String, Object?> fields = const {}, String? traceId, String? spanId}) =>
      _log(LogLevel.info, event, fields: fields, traceId: traceId, spanId: spanId);

  void warn(String event, {Map<String, Object?> fields = const {}, String? traceId, String? spanId}) =>
      _log(LogLevel.warn, event, fields: fields, traceId: traceId, spanId: spanId);

  void error(
    String event, {
    Object? err,
    Map<String, Object?> fields = const {},
    String? traceId,
    String? spanId,
  }) =>
      _log(
        LogLevel.error,
        event,
        fields: {
          ...fields,
          if (err != null) 'errorType': err.runtimeType.toString(),
          if (err != null && !kReleaseMode) 'errorMessage': '$err',
        },
        traceId: traceId,
        spanId: spanId,
      );

  void _log(
    LogLevel level,
    String event, {
    required Map<String, Object?> fields,
    String? traceId,
    String? spanId,
  }) {
    if (level.index < minLevel.index) return;
    final sanitized = sanitizeFields(fields);
    final payload = <String, Object?>{
      'ts': DateTime.now().toUtc().toIso8601String(),
      'level': level.name.toUpperCase(),
      'service': service,
      'event': event,
      'trace_id': ?traceId,
      'span_id': ?spanId,
      if (sanitized.isNotEmpty) 'fields': sanitized,
    };
    _sink(jsonEncode(payload));
  }

  /// Redacts sensitive secrets and masks PII identifiers recursively.
  static Map<String, Object?> sanitizeFields(Map<String, Object?> input) {
    final out = <String, Object?>{};
    input.forEach((key, value) {
      final lower = key.toLowerCase();
      if (_sensitiveKeys.any(lower.contains)) {
        out[key] = '[REDACTED]';
      } else if (_piiKeys.any(lower.contains) && value is String) {
        out[key] = SecurityService.redactIdentifier(value);
      } else if (value is Map<String, Object?>) {
        out[key] = sanitizeFields(value);
      } else {
        out[key] = value;
      }
    });
    return out;
  }
}
