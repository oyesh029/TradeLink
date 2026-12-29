import 'dart:convert';

import 'package:tradelink/core/security/security_service.dart';

/// Authoritative server-side security primitives (pure Dart, zero npm/Node deps).
class ServerSecurity {
  ServerSecurity._();

  static const Map<String, Set<String>> rolePermissions = {
    'agent': {
      'clients:read', 'clients:write', 'clients:delete',
      'orders:create', 'orders:approve',
      'invoices:read', 'invoices:write', 'invoices:approve',
      'documents:upload', 'documents:delete',
      'exports:run', 'audit:read',
    },
    'importer': {
      'clients:read', 'orders:create', 'invoices:read',
      'documents:upload', 'exports:run',
    },
    'exporter': {
      'clients:read', 'orders:create', 'invoices:read',
      'invoices:write', 'documents:upload', 'exports:run',
    },
    'admin': {
      'clients:read', 'clients:write', 'clients:delete',
      'orders:create', 'orders:approve',
      'invoices:read', 'invoices:write', 'invoices:approve',
      'documents:upload', 'documents:delete',
      'exports:run', 'audit:read',
      'fx_rates:write', 'hs_codes:write', 'admin:manage_users',
    },
  };

  static bool hasPermission(String role, String permission) =>
      rolePermissions[role]?.contains(permission) ?? false;

  /// Argon2id password hashing (reuses TradeLink's pure-Dart RFC 9106 engine).
  static String hashPassword(String plain) => SecurityService.hashPassword(plain);

  static bool verifyPassword(String plain, String stored) =>
      SecurityService.verifyPassword(plain, stored);

  /// Signs a cookie payload with HMAC-SHA256 using constant-time verification.
  static String signValue(String value, String secret) {
    final mac = SecurityService.hmacSha256(utf8.encode(secret), utf8.encode(value));
    final sig = base64Url.encode(mac).replaceAll('=', '');
    return '$value.$sig';
  }

  static String? verifySignedValue(String signed, String secret) {
    final idx = signed.lastIndexOf('.');
    if (idx <= 0) return null;
    final value = signed.substring(0, idx);
    final provided = signed.substring(idx + 1);
    final expectedMac = SecurityService.hmacSha256(utf8.encode(secret), utf8.encode(value));
    final expected = base64Url.encode(expectedMac).replaceAll('=', '');
    return SecurityService.constantTimeEquals(provided, expected) ? value : null;
  }

  /// Builds a hardened `__Host-` session cookie header (`HttpOnly; Secure; SameSite=Strict`).
  static String buildSecureCookie(
    String name,
    String value, {
    int maxAgeSeconds = 900,
    bool secure = true,
  }) {
    final parts = [
      '$name=$value',
      'Path=/',
      'Max-Age=$maxAgeSeconds',
      'HttpOnly',
      'SameSite=Strict',
      if (secure) 'Secure',
    ];
    return parts.join('; ');
  }

  static Map<String, String> parseCookies(String? header) {
    final out = <String, String>{};
    if (header == null || header.isEmpty) return out;
    for (final pair in header.split(';')) {
      final eq = pair.indexOf('=');
      if (eq <= 0) continue;
      final k = pair.substring(0, eq).trim();
      final v = pair.substring(eq + 1).trim();
      if (k.isNotEmpty) out[k] = v;
    }
    return out;
  }

  /// Validates that a SQL statement uses positional placeholders matching [params].
  static void assertParameterizedSql(String sql, List<Object?> params) {
    final matches = RegExp(r'\$\d+|\?').allMatches(sql).length;
    if (matches != params.length) {
      throw ArgumentError(
        'SQL parameter mismatch: expected $matches placeholders, got ${params.length}.',
      );
    }
  }

  static String sanitizeSearchTerm(String raw) {
    final cleaned = raw.trim().replaceAll(RegExp(r'[^A-Za-z0-9.\s-]'), '');
    return cleaned.length > 64 ? cleaned.substring(0, 64) : cleaned;
  }
}
