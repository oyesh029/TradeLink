import 'dart:convert';
import 'dart:io';

import 'config.dart';

/// Abstract Redis-compatible key-value cache backing rate limits, idempotency
/// keys, FX rates, and RAG AI response caching across stateless replicas.
abstract class CacheStore {
  Future<String?> get(String key);
  Future<bool> set(String key, String value, {Duration? ttl, bool nx = false});
  Future<bool> delete(String key);
  Future<int> incr(String key, {Duration ttl = const Duration(seconds: 60)});
}

/// In-memory cache adapter used for offline local runs and integration tests.
class InMemoryCacheStore implements CacheStore {
  final Map<String, _Entry> _store = {};

  _Entry? _read(String key) {
    final entry = _store[key];
    if (entry == null) return null;
    if (entry.expiresAt != null && DateTime.now().isAfter(entry.expiresAt!)) {
      _store.remove(key);
      return null;
    }
    return entry;
  }

  @override
  Future<String?> get(String key) async => _read(key)?.value;

  @override
  Future<bool> set(String key, String value, {Duration? ttl, bool nx = false}) async {
    if (nx && _read(key) != null) return false;
    final expiresAt = ttl == null ? null : DateTime.now().add(ttl);
    _store[key] = _Entry(value, expiresAt);
    return true;
  }

  @override
  Future<bool> delete(String key) async => _store.remove(key) != null;

  @override
  Future<int> incr(String key, {Duration ttl = const Duration(seconds: 60)}) async {
    final existing = _read(key);
    if (existing == null) {
      _store[key] = _Entry('1', DateTime.now().add(ttl));
      return 1;
    }
    final next = (int.tryParse(existing.value) ?? 0) + 1;
    existing.value = '$next';
    return next;
  }
}

/// Pure-Dart Upstash / Redis REST client (zero external packages).
class RedisRestCacheStore implements CacheStore {
  RedisRestCacheStore({required String baseUrl, required this.token})
      : baseUrl = baseUrl.replaceAll(RegExp(r'/$'), '');

  final String baseUrl;
  final String token;

  Future<Object?> _cmd(List<String> parts) async {
    final client = HttpClient()..connectionTimeout = const Duration(milliseconds: 1500);
    try {
      final path = parts.map(Uri.encodeComponent).join('/');
      final req = await client
          .postUrl(Uri.parse('$baseUrl/$path'))
          .timeout(const Duration(milliseconds: 1500));
      req.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
      final res = await req.close().timeout(const Duration(milliseconds: 1500));
      final body = await utf8.decoder.bind(res).join();
      if (res.statusCode < 200 || res.statusCode >= 300) {
        throw HttpException('Redis REST error: ${res.statusCode}');
      }
      final decoded = jsonDecode(body) as Map<String, dynamic>;
      return decoded['result'];
    } finally {
      client.close(force: true);
    }
  }

  @override
  Future<String?> get(String key) async {
    final res = await _cmd(['GET', key]);
    return res is String ? res : null;
  }

  @override
  Future<bool> set(String key, String value, {Duration? ttl, bool nx = false}) async {
    final args = <String>['SET', key, value];
    if (ttl != null) args.addAll(['EX', '${ttl.inSeconds}']);
    if (nx) args.add('NX');
    final res = await _cmd(args);
    return res == 'OK';
  }

  @override
  Future<bool> delete(String key) async {
    final res = await _cmd(['DEL', key]);
    return res is num && res > 0;
  }

  @override
  Future<int> incr(String key, {Duration ttl = const Duration(seconds: 60)}) async {
    final res = await _cmd(['INCR', key]);
    final count = res is num ? res.toInt() : 0;
    if (count == 1) {
      await _cmd(['EXPIRE', key, '${ttl.inSeconds}']);
    }
    return count;
  }
}

CacheStore createCacheStore(ServerConfig config) {
  if (config.redisRestUrl.isNotEmpty && config.redisRestToken.isNotEmpty) {
    return RedisRestCacheStore(
      baseUrl: config.redisRestUrl,
      token: config.redisRestToken,
    );
  }
  return InMemoryCacheStore();
}

class _Entry {
  String value;
  final DateTime? expiresAt;
  _Entry(this.value, this.expiresAt);
}
