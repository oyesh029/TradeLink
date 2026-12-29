import 'dart:convert';

import '../security/security_service.dart';

/// Generates and caches client-side `Idempotency-Key` values so retried
/// mutating requests (orders, payments, invoices, uploads) execute at most once.
class IdempotencyKeyStore {
  IdempotencyKeyStore._();

  static final RegExp _safeKeyPattern = RegExp(r'^[A-Za-z0-9:_-]{8,128}$');

  /// Generates a CSPRNG RFC 4122 version-4 UUID string.
  static String generateUuidV4() {
    final bytes = SecurityService.randomBytes(16);
    bytes[6] = (bytes[6] & 0x0F) | 0x40; // version 4
    bytes[8] = (bytes[8] & 0x3F) | 0x80; // variant 10
    String hex(int b) => b.toRadixString(16).padLeft(2, '0');
    final b = bytes.map(hex).toList();
    return '${b.sublist(0, 4).join()}-'
        '${b.sublist(4, 6).join()}-'
        '${b.sublist(6, 8).join()}-'
        '${b.sublist(8, 10).join()}-'
        '${b.sublist(10, 16).join()}';
  }

  /// Derives a deterministic key for a logical mutation intent + payload hash.
  static String forPayload({
    required String scope,
    required Map<String, dynamic> payload,
  }) {
    final canonical = jsonEncode(_sortKeys(payload));
    final digest = SecurityService.sha256Hex('$scope|$canonical').substring(0, 32);
    return 'tl_${scope.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_')}_$digest';
  }

  static bool isValidKey(String key) => _safeKeyPattern.hasMatch(key);

  static dynamic _sortKeys(dynamic value) {
    if (value is Map) {
      final keys = value.keys.map((k) => '$k').toList()..sort();
      return {for (final k in keys) k: _sortKeys(value[k])};
    }
    if (value is List) {
      return value.map(_sortKeys).toList();
    }
    return value;
  }
}
