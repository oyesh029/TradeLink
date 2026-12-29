import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../../core/api/circuit_breaker.dart';
import '../../core/api/idempotency.dart';
import '../../core/observability/telemetry.dart';
import '../../models/trade_models.dart';
import 'api_transport_stub.dart' if (dart.library.io) 'api_transport_io.dart';

/// Health snapshot returned by the pure-Dart TradeLink backend (`GET /healthz`).
class BackendHealth {
  const BackendHealth({
    required this.online,
    required this.latencyMs,
    this.instanceId = '',
    this.runtime = '',
    this.version = '',
    this.circuitState = 'unknown',
    this.queuePending = 0,
    this.error,
  });

  final bool online;
  final int latencyMs;
  final String instanceId;
  final String runtime;
  final String version;
  final String circuitState;
  final int queuePending;
  final String? error;
}

/// Typed exception for TradeLink backend HTTP errors.
class TradeLinkApiException implements Exception {
  const TradeLinkApiException(this.statusCode, this.message);

  final int statusCode;
  final String message;

  @override
  String toString() => 'TradeLinkApiException($statusCode): $message';
}

/// Response returned by `POST /v1/ai/ask`.
class BackendAiReply {
  const BackendAiReply({
    required this.answer,
    required this.mode,
    required this.sources,
    required this.cacheStatus,
  });

  final String answer;
  final String mode;
  final List<String> sources;
  final String cacheStatus;
}

/// Typed client connecting the TradeLink Android app to the pure-Dart API
/// gateway (`bin/tradelink_server.dart`).
///
/// Reuses TradeLink's own `CircuitBreaker`, `IdempotencyKeyStore`, and W3C
/// `traceparent` headers. Zero external packages required.
class TradeLinkApiClient extends ChangeNotifier {
  TradeLinkApiClient({
    String? baseUrl,
    this.timeout = const Duration(seconds: 6),
  }) : _baseUrl = _normalizeBaseUrl(baseUrl ?? _compileTimeUrl);

  static const String _compileTimeUrl = String.fromEnvironment(
    'TRADELINK_API_URL',
    defaultValue: 'http://10.0.2.2:8080',
  );

  static final TradeLinkApiClient instance = TradeLinkApiClient();

  String _baseUrl;
  final Duration timeout;
  final CircuitBreaker breaker = CircuitBreaker(name: 'tradelink_backend', failureThreshold: 3);

  String? _authToken;
  Map<String, dynamic>? _currentBackendUser;
  BackendHealth? _lastHealth;

  String get baseUrl => _baseUrl;
  bool get isAuthenticated => _authToken != null && _authToken!.isNotEmpty;
  String? get authToken => _authToken;
  Map<String, dynamic>? get currentBackendUser => _currentBackendUser;
  BackendHealth? get lastHealth => _lastHealth;

  static String _normalizeBaseUrl(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return '';
    return trimmed.endsWith('/') ? trimmed.substring(0, trimmed.length - 1) : trimmed;
  }

  void setBaseUrl(String rawUrl) {
    _baseUrl = _normalizeBaseUrl(rawUrl);
    breaker.reset();
    notifyListeners();
  }

  void setAuthToken(String? token, {Map<String, dynamic>? user}) {
    _authToken = token;
    _currentBackendUser = user;
    notifyListeners();
  }

  void clearSession() {
    _authToken = null;
    _currentBackendUser = null;
    notifyListeners();
  }

  Uri _uri(String path, [Map<String, String>? query]) {
    final parsed = Uri.parse('$_baseUrl$path');
    return query == null || query.isEmpty ? parsed : parsed.replace(queryParameters: query);
  }

  Map<String, String> _headers({String? idempotencyKey, Map<String, String>? extra}) => {
        'traceparent': TraceContext.root().toTraceParent(),
        if (_authToken != null && _authToken!.isNotEmpty) 'Authorization': 'Bearer $_authToken',
        if (idempotencyKey != null && idempotencyKey.isNotEmpty) 'Idempotency-Key': idempotencyKey,
        ...?extra,
      };

  Future<({Map<String, dynamic> json, Map<String, String> headers, int statusCode})> _request(
    String method,
    String path, {
    Map<String, String>? query,
    Map<String, dynamic>? body,
    String? idempotencyKey,
    bool useBreaker = true,
  }) async {
    if (_baseUrl.isEmpty) {
      throw const TradeLinkApiException(0, 'Backend server URL is not configured.');
    }

    Future<({Map<String, dynamic> json, Map<String, String> headers, int statusCode})> exec() async {
      final res = await sendRawHttp(
        method: method,
        uri: _uri(path, query),
        headers: _headers(idempotencyKey: idempotencyKey),
        body: body == null ? null : jsonEncode(body),
        timeout: timeout,
      );
      Map<String, dynamic> parsed = {};
      if (res.body.trim().isNotEmpty) {
        final decoded = jsonDecode(res.body);
        if (decoded is Map<String, dynamic>) parsed = decoded;
      }
      if (res.statusCode >= 400) {
        final msg = '${parsed['error'] ?? 'Request failed (${res.statusCode})'}';
        throw TradeLinkApiException(res.statusCode, msg);
      }
      return (json: parsed, headers: res.headers, statusCode: res.statusCode);
    }

    return useBreaker ? breaker.execute(exec) : exec();
  }

  // ─── Health & Probes ───────────────────────────────────────────────────────

  Future<BackendHealth> checkHealth() async {
    final sw = Stopwatch()..start();
    try {
      final res = await _request('GET', '/healthz', useBreaker: false);
      sw.stop();
      final health = BackendHealth(
        online: res.json['status'] == 'ok',
        latencyMs: sw.elapsedMilliseconds,
        instanceId: '${res.json['instanceId'] ?? ''}',
        runtime: '${res.json['runtime'] ?? ''}',
        version: '${res.json['version'] ?? ''}',
        circuitState: '${res.json['circuit'] ?? 'closed'}',
        queuePending: (res.json['queuePending'] as num?)?.toInt() ?? 0,
      );
      _lastHealth = health;
      notifyListeners();
      return health;
    } catch (e) {
      sw.stop();
      final health = BackendHealth(
        online: false,
        latencyMs: sw.elapsedMilliseconds,
        error: e.toString(),
      );
      _lastHealth = health;
      notifyListeners();
      return health;
    }
  }

  // ─── Auth (Argon2id + Bearer token) ────────────────────────────────────────

  Future<Map<String, dynamic>> register({
    required String fullName,
    required String email,
    required String password,
    required String companyName,
    String role = 'agent',
  }) async {
    final res = await _request('POST', '/v1/auth/register', body: {
      'fullName': fullName,
      'email': email,
      'password': password,
      'companyName': companyName,
      'role': role,
    });
    final user = (res.json['user'] as Map<String, dynamic>?) ?? {};
    setAuthToken(res.json['token'] as String?, user: user);
    return user;
  }

  Future<Map<String, dynamic>> login({
    required String email,
    required String password,
  }) async {
    final res = await _request('POST', '/v1/auth/login', body: {
      'email': email,
      'password': password,
    });
    final user = (res.json['user'] as Map<String, dynamic>?) ?? {};
    setAuthToken(res.json['token'] as String?, user: user);
    return user;
  }

  Future<void> logout() async {
    try {
      await _request('POST', '/v1/auth/logout', useBreaker: false);
    } catch (_) {
      // Clear local session regardless of network state.
    } finally {
      clearSession();
    }
  }

  // ─── Reference Data (FX + HS Codes) ────────────────────────────────────────

  Future<List<CurrencyRateModel>> fetchFxRates() async {
    final res = await _request('GET', '/v1/fx-rates');
    final raw = (res.json['rates'] as List?) ?? const [];
    return [
      for (final item in raw)
        if (item is Map)
          CurrencyRateModel(
            code: '${item['code'] ?? ''}',
            name: '${item['name'] ?? ''}',
            rateToUsd: (item['rateToUsd'] as num?)?.toDouble() ?? 1.0,
            dailyChangePct: (item['dailyChangePct'] as num?)?.toDouble() ?? 0.0,
            sparkline: const [1.0, 1.0],
          ),
    ];
  }

  Future<List<HsCodeModel>> searchHsCodes(String query) async {
    final res = await _request('GET', '/v1/hs-codes', query: {'q': query});
    final raw = (res.json['items'] as List?) ?? const [];
    return [
      for (final item in raw)
        if (item is Map)
          HsCodeModel(
            hsCode: '${item['hsCode'] ?? ''}',
            description: '${item['description'] ?? ''}',
            customsDutyPct: (item['customsDutyPct'] as num?)?.toDouble() ?? 0.0,
            salesTaxPct: (item['salesTaxPct'] as num?)?.toDouble() ?? 0.0,
            additionalDutyPct: (item['additionalDutyPct'] as num?)?.toDouble() ?? 0.0,
            withholdingTaxPct: (item['withholdingTaxPct'] as num?)?.toDouble() ?? 0.0,
          ),
    ];
  }

  // ─── Dashboard & Core CRUD ─────────────────────────────────────────────────

  Future<Map<String, dynamic>> fetchDashboard() async =>
      (await _request('GET', '/v1/dashboard')).json;

  Future<List<Map<String, dynamic>>> fetchClients({int limit = 25, int offset = 0, String query = ''}) async {
    final res = await _request('GET', '/v1/clients', query: {
      'limit': '$limit',
      'offset': '$offset',
      if (query.trim().isNotEmpty) 'q': query.trim(),
    });
    return [
      for (final item in (res.json['items'] as List?) ?? const [])
        if (item is Map) Map<String, dynamic>.from(item),
    ];
  }

  Future<Map<String, dynamic>> createClient(Map<String, dynamic> payload) async =>
      (await _request('POST', '/v1/clients', body: payload)).json;

  Future<Map<String, dynamic>> createOrder({
    required String buyerName,
    String productSummary = 'Trade consignment',
    double orderValue = 0,
    double commissionPct = 3.0,
    String? idempotencyKey,
  }) async =>
      (await _request(
        'POST',
        '/v1/orders',
        idempotencyKey: idempotencyKey ?? IdempotencyKeyStore.generateUuidV4(),
        body: {
          'buyerName': buyerName,
          'productSummary': productSummary,
          'orderValue': orderValue,
          'commissionPct': commissionPct,
        },
      ))
          .json;

  Future<List<Map<String, dynamic>>> fetchOrders() async {
    final res = await _request('GET', '/v1/orders');
    return [
      for (final item in (res.json['items'] as List?) ?? const [])
        if (item is Map) Map<String, dynamic>.from(item),
    ];
  }

  Future<Map<String, dynamic>> createTask(String title, {String priority = 'Normal'}) async =>
      (await _request('POST', '/v1/tasks', body: {'title': title, 'priority': priority})).json;

  Future<Map<String, dynamic>> triggerBackup() async =>
      (await _request('POST', '/v1/admin/backup')).json;

  Future<Map<String, dynamic>> fetchMetricsJson() async =>
      (await _request('GET', '/v1/metrics/json', useBreaker: false)).json;

  Future<List<String>> listBackups() async {
    final res = await _request('GET', '/v1/admin/backups');
    return [
      for (final item in (res.json['items'] as List?) ?? const []) '$item',
    ];
  }

  Future<Map<String, dynamic>> verifyBackup(String fileName) async =>
      (await _request('GET', '/v1/admin/backups/${Uri.encodeComponent(fileName)}/verify')).json;

  Future<List<Map<String, dynamic>>> fetchAuditLogs() async {
    final res = await _request('GET', '/v1/audit-logs');
    return [
      for (final item in (res.json['items'] as List?) ?? const [])
        if (item is Map) Map<String, dynamic>.from(item),
    ];
  }

  Future<Map<String, dynamic>> pushWorkspaceSync({
    required List<Map<String, dynamic>> clients,
    required List<Map<String, dynamic>> tasks,
  }) async =>
      (await _request('POST', '/v1/sync/push', body: {
        'clients': clients,
        'tasks': tasks,
      }))
          .json;

  // ─── Hybrid RAG AI Gateway ─────────────────────────────────────────────────

  Future<BackendAiReply> askAi(String query) async {
    final res = await _request('POST', '/v1/ai/ask', body: {'query': query});
    final sources = [
      for (final s in (res.json['sources'] as List?) ?? const []) '$s',
    ];
    return BackendAiReply(
      answer: '${res.json['answer'] ?? ''}',
      mode: '${res.json['mode'] ?? 'dart-server-rag'}',
      sources: sources,
      cacheStatus: res.headers['x-cache'] ?? 'MISS',
    );
  }
}
