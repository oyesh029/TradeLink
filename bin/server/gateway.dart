import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:tradelink/core/ai/rag_engine.dart';
import 'package:tradelink/core/api/circuit_breaker.dart';
import 'package:tradelink/core/api/idempotency.dart';
import 'package:tradelink/core/observability/telemetry.dart';
import 'package:tradelink/core/reliability/sync_job_queue.dart';
import 'package:tradelink/core/security/security_service.dart';

import 'cache.dart';
import 'config.dart';
import 'reliability.dart';
import 'security.dart';
import 'store.dart';

/// Stateless-compatible **pure-Dart** HTTP API gateway reusing TradeLink's own Dart core:
/// * Argon2id registration/login (`/v1/auth/register`, `/v1/auth/login`, `/v1/auth/me`, `/v1/auth/logout`)
/// * Both `__Host-` `HttpOnly; Secure; SameSite=Strict` cookies AND native Android `Authorization: Bearer` tokens
/// * Tenant-isolated CRUD (`/v1/clients`, `/v1/orders`, `/v1/invoices`, `/v1/documents`, `/v1/tasks`)
/// * Computed live dashboard (`/v1/dashboard` — strictly zero for fresh accounts)
/// * Redis-compatible caching (FX rates, HS codes, RAG AI responses)
/// * Gzip compression (`Vary: Accept-Encoding` so Nginx/Firebase serves Brotli)
/// * Rate limiting, idempotency keys, circuit breakers, API timeouts (`504`)
/// * Background job queue (exponential backoff + DLQ)
/// * Structured JSON logs, W3C `traceparent`, Prometheus `/metrics` (`p50`/`p95`/`p99`)
/// * Automated snapshots (`/v1/admin/backup`, `/v1/admin/backups`) & `/v1/audit-logs`
/// * Hybrid RAG AI endpoint `POST /v1/ai/ask` (optional server-side `GEMINI_API_KEY`)
class TradeLinkGateway {
  TradeLinkGateway({
    ServerConfig? config,
    CacheStore? cache,
    ServerObservability? metrics,
    ServerStore? store,
    this.fxFetcher,
    this.quietLogs = false,
  })  : config = config ?? ServerConfig.fromEnvironment(),
        cache = cache ?? createCacheStore(config ?? ServerConfig.fromEnvironment()),
        metrics = metrics ?? ServerObservability(p95SloMs: (config ?? ServerConfig.fromEnvironment()).p95SloMs),
        store = store ??
            ServerStore(
              filePath: (config ?? ServerConfig.fromEnvironment()).dataFilePath.isNotEmpty
                  ? (config ?? ServerConfig.fromEnvironment()).dataFilePath
                  : null,
            ) {
    rateLimiter = DistributedRateLimiter(
      this.cache,
      window: this.config.rateLimitWindow,
      maxRequests: this.config.rateLimitMax,
    );
    idempotency = DistributedIdempotencyStore(this.cache);
    jobQueue.registerHandler('order.notify', (_) async {});
  }

  final ServerConfig config;
  final CacheStore cache;
  final ServerObservability metrics;
  final ServerStore store;
  final bool quietLogs;
  final Future<Map<String, dynamic>> Function(String apiKey)? fxFetcher;

  late final DistributedRateLimiter rateLimiter;
  late final DistributedIdempotencyStore idempotency;
  final CircuitBreaker fxBreaker = CircuitBreaker(name: 'fx_upstream', failureThreshold: 3);
  final SyncJobQueue jobQueue = SyncJobQueue(baseBackoff: const Duration(milliseconds: 50));
  final HybridRagEngine ragEngine = HybridRagEngine();

  HttpServer? _server;

  static const List<Map<String, dynamic>> _seedFxRates = [
    {'code': 'PKR', 'name': 'Pakistani Rupee', 'rateToUsd': 278.45},
    {'code': 'AED', 'name': 'UAE Dirham', 'rateToUsd': 3.673},
    {'code': 'EUR', 'name': 'Euro', 'rateToUsd': 0.921},
    {'code': 'GBP', 'name': 'British Pound', 'rateToUsd': 0.788},
    {'code': 'CNY', 'name': 'Chinese Yuan', 'rateToUsd': 7.241},
    {'code': 'SAR', 'name': 'Saudi Riyal', 'rateToUsd': 3.75},
  ];

  int get port => _server?.port ?? config.port;

  Future<void> start({String host = '0.0.0.0'}) async {
    _server = await HttpServer.bind(host, config.port);
    if (!quietLogs) {
      metrics.log('INFO', 'server.started', fields: {
        'host': host,
        'port': port,
        'instance': config.instanceId,
        'stateless': config.enforceStateless,
      });
    }
    _server!.listen((req) => unawaited(_handle(req)));
  }

  Future<void> stop() async {
    await _server?.close(force: false);
    _server = null;
  }

  ({String uid, String role})? _resolvePrincipal(HttpRequest req) {
    // 1. Native Android / API clients: Authorization: Bearer <signed-token>
    final authHeader = req.headers.value(HttpHeaders.authorizationHeader) ?? '';
    if (authHeader.toLowerCase().startsWith('bearer ')) {
      final token = authHeader.substring(7).trim();
      final verified = ServerSecurity.verifySignedValue(token, config.cookieSecret);
      if (verified != null) {
        final parts = verified.split(':');
        if (parts.length == 2 && parts[0].isNotEmpty && parts[1].isNotEmpty) {
          return (uid: parts[0], role: parts[1]);
        }
      }
    }
    // 2. Web clients: HttpOnly Secure SameSite=Strict cookie
    final cookies = ServerSecurity.parseCookies(req.headers.value(HttpHeaders.cookieHeader));
    final signed = cookies['__Host-tl_session'] ?? cookies['tl_session'];
    if (signed != null) {
      final verified = ServerSecurity.verifySignedValue(signed, config.cookieSecret);
      if (verified != null) {
        final parts = verified.split(':');
        if (parts.length == 2 && parts[0].isNotEmpty && parts[1].isNotEmpty) {
          return (uid: parts[0], role: parts[1]);
        }
      }
    }
    // 3. Local dev/test bypass only outside production
    if (config.environment != 'production') {
      final devRole = req.headers.value('x-dev-role');
      if (devRole != null && devRole.isNotEmpty) {
        return (
          uid: req.headers.value('x-dev-uid') ?? 'dev-user',
          role: devRole,
        );
      }
    }
    return null;
  }

  Future<void> _send(
    HttpRequest req,
    int status,
    String contentType,
    String body, {
    Map<String, String> headers = const {},
  }) async {
    final res = req.response;
    res.statusCode = status;
    res.headers.set(HttpHeaders.contentTypeHeader, contentType);
    res.headers.set('X-Content-Type-Options', 'nosniff');
    res.headers.set('X-Frame-Options', 'DENY');
    res.headers.set('Referrer-Policy', 'strict-origin-when-cross-origin');
    res.headers.set('Vary', 'Accept-Encoding');
    // Safe CORS headers for local Flutter Web / Android emulator tooling
    res.headers.set('Access-Control-Allow-Origin', req.headers.value('origin') ?? '*');
    res.headers.set('Access-Control-Allow-Methods', 'GET, POST, PUT, PATCH, DELETE, OPTIONS');
    res.headers.set(
      'Access-Control-Allow-Headers',
      'Content-Type, Authorization, Idempotency-Key, traceparent, X-Dev-Role, X-Dev-Uid',
    );
    res.headers.set('Access-Control-Allow-Credentials', 'true');
    headers.forEach((k, v) => res.headers.set(k, v));

    List<int> bytes = utf8.encode(body);
    final acceptEnc = req.headers.value(HttpHeaders.acceptEncodingHeader) ?? '';
    if (bytes.length >= 128 && acceptEnc.contains('gzip')) {
      bytes = gzip.encode(bytes);
      res.headers.set(HttpHeaders.contentEncodingHeader, 'gzip');
    }
    res.headers.contentLength = bytes.length;
    res.add(bytes);
    await res.close();
  }

  Future<void> _sendJson(
    HttpRequest req,
    int status,
    Object payload, {
    Map<String, String> headers = const {},
  }) =>
      _send(req, status, 'application/json', jsonEncode(payload), headers: headers);

  Future<Map<String, dynamic>> _readJson(HttpRequest req) async {
    final raw = await utf8.decoder.bind(req).join();
    if (raw.trim().isEmpty) return {};
    final decoded = jsonDecode(raw);
    return decoded is Map<String, dynamic> ? decoded : {};
  }

  Future<void> _handle(HttpRequest req) async {
    final sw = Stopwatch()..start();
    final incomingTrace = req.headers.value('traceparent');
    final trace = (incomingTrace != null &&
            RegExp(r'^00-[0-9a-f]{32}-[0-9a-f]{16}-[0-9a-f]{2}$', caseSensitive: false)
                .hasMatch(incomingTrace))
        ? incomingTrace
        : TraceContext.root().toTraceParent();
    final baseHeaders = <String, String>{
      'traceparent': trace,
      'X-Instance-Id': config.instanceId,
    };

    try {
      if (req.method == 'OPTIONS') {
        await _send(req, 204, 'text/plain', '', headers: baseHeaders);
        return;
      }

      final path = req.uri.path;

      // Probes & Prometheus metrics bypass rate limiter
      if (path == '/healthz') {
        await _sendJson(
          req,
          200,
          {
            'status': 'ok',
            'runtime': 'dart',
            'stateless': config.enforceStateless,
            'instanceId': config.instanceId,
            'circuit': fxBreaker.state.name,
            'queuePending': jobQueue.pendingJobs.length,
            'version': '2.0.0',
          },
          headers: baseHeaders,
        );
        return;
      }
      if (path == '/readyz') {
        await _sendJson(
          req,
          200,
          {
            'ready': true,
            'circuit': fxBreaker.state.name,
            'queue': {
              'pending': jobQueue.pendingJobs.length,
              'completed': jobQueue.completedCount,
              'deadLetter': jobQueue.deadLetterJobs.length,
            },
          },
          headers: baseHeaders,
        );
        return;
      }
      if (path == '/metrics') {
        await _send(
          req,
          200,
          'text/plain; version=0.0.4',
          metrics.toPrometheusText(),
          headers: baseHeaders,
        );
        return;
      }
      if (path == '/v1/metrics/json') {
        await _sendJson(req, 200, metrics.toSummaryJson(), headers: baseHeaders);
        return;
      }

      // Distributed Redis rate limiting
      final clientIp = req.headers.value('x-forwarded-for')?.split(',').first.trim() ??
          req.connectionInfo?.remoteAddress.address ??
          'unknown';
      final rl = await rateLimiter.check(clientIp);
      final rlHeaders = <String, String>{
        ...baseHeaders,
        'X-RateLimit-Limit': '${rl.limit}',
        'X-RateLimit-Remaining': '${rl.remaining}',
        'X-RateLimit-Reset': '${rl.resetAtSec}',
      };
      if (!rl.allowed) {
        await _sendJson(
          req,
          429,
          {'error': 'Too many requests'},
          headers: {...rlHeaders, 'Retry-After': '${rl.retryAfterSec}'},
        );
        return;
      }

      await _dispatch(req, rlHeaders).timeout(config.routeTimeout);
    } on TimeoutException {
      await _sendJson(req, 504, {'error': 'Gateway timeout'}, headers: baseHeaders);
    } on CircuitBreakerOpenException catch (e) {
      await _sendJson(req, 503, {'error': '$e'}, headers: baseHeaders);
    } on FormatException {
      await _sendJson(req, 400, {'error': 'Malformed JSON body'}, headers: baseHeaders);
    } catch (e) {
      if (!quietLogs) {
        metrics.log('ERROR', 'http.error', fields: {
          'path': req.uri.path,
          'method': req.method,
          'errorType': e.runtimeType.toString(),
        });
      }
      await _sendJson(req, 500, {'error': 'Internal server error'}, headers: baseHeaders);
    } finally {
      sw.stop();
      metrics.recordRequest(sw.elapsedMicroseconds / 1000.0, req.response.statusCode);
      if (!quietLogs) {
        metrics.log('INFO', 'http.request', fields: {
          'method': req.method,
          'path': req.uri.path,
          'status': req.response.statusCode,
          'duration_ms': double.parse((sw.elapsedMicroseconds / 1000.0).toStringAsFixed(2)),
          'instance': config.instanceId,
        });
      }
    }
  }

  ({String uid, String role})? _requireAuthSync(HttpRequest req, Map<String, String> rlHeaders) =>
      _resolvePrincipal(req);

  Future<({String uid, String role})?> _requirePermission(
    HttpRequest req,
    Map<String, String> rlHeaders,
    String permission,
  ) async {
    final principal = _requireAuthSync(req, rlHeaders);
    if (principal == null) {
      await _sendJson(req, 401, {'error': 'Unauthorized'}, headers: rlHeaders);
      return null;
    }
    if (!ServerSecurity.hasPermission(principal.role, permission)) {
      await _sendJson(req, 403, {'error': 'Forbidden'}, headers: rlHeaders);
      return null;
    }
    return principal;
  }

  Future<void> _dispatch(HttpRequest req, Map<String, String> rlHeaders) async {
    final path = req.uri.path;
    final method = req.method;

    // ─── 1. Auth (Argon2id + Signed Cookie + Bearer Token) ──────────────────
    if (method == 'POST' && path == '/v1/auth/register') {
      final body = await _readJson(req);
      final fullName = '${body['fullName'] ?? ''}'.trim();
      final email = '${body['email'] ?? ''}'.trim();
      final password = '${body['password'] ?? ''}';
      final companyName = '${body['companyName'] ?? 'Independent Trader'}'.trim();
      final role = '${body['role'] ?? 'agent'}'.trim();
      if (fullName.length < 2 || !email.contains('@') || password.length < 8) {
        await _sendJson(req, 400, {'error': 'Valid fullName, email, and 8+ char password required'}, headers: rlHeaders);
        return;
      }
      if (!ServerSecurity.rolePermissions.containsKey(role)) {
        await _sendJson(req, 400, {'error': 'Invalid role'}, headers: rlHeaders);
        return;
      }
      final user = store.registerUser(
        fullName: fullName,
        email: email,
        password: password,
        companyName: companyName,
        role: role,
      );
      if (user == null) {
        await _sendJson(req, 409, {'error': 'Email already registered'}, headers: rlHeaders);
        return;
      }
      final signed = ServerSecurity.signValue('${user['id']}:$role', config.cookieSecret);
      final cookie = ServerSecurity.buildSecureCookie('__Host-tl_session', signed);
      await _sendJson(
        req,
        201,
        {'user': user, 'token': signed, 'isFreshAccount': true},
        headers: {...rlHeaders, HttpHeaders.setCookieHeader: cookie},
      );
      return;
    }

    if (method == 'POST' && path == '/v1/auth/login') {
      final body = await _readJson(req);
      final email = '${body['email'] ?? ''}'.trim();
      final password = '${body['password'] ?? ''}';
      final user = store.authenticateUser(email, password);
      if (user == null) {
        await _sendJson(req, 401, {'error': 'Invalid email or password'}, headers: rlHeaders);
        return;
      }
      final role = '${user['role']}';
      final signed = ServerSecurity.signValue('${user['id']}:$role', config.cookieSecret);
      final cookie = ServerSecurity.buildSecureCookie('__Host-tl_session', signed);
      await _sendJson(
        req,
        200,
        {'user': user, 'token': signed},
        headers: {...rlHeaders, HttpHeaders.setCookieHeader: cookie},
      );
      return;
    }

    if (method == 'POST' && path == '/v1/auth/logout') {
      final expired = ServerSecurity.buildSecureCookie('__Host-tl_session', '', maxAgeSeconds: 0);
      await _sendJson(
        req,
        200,
        {'ok': true},
        headers: {...rlHeaders, HttpHeaders.setCookieHeader: expired},
      );
      return;
    }

    if (method == 'GET' && path == '/v1/auth/me') {
      final principal = _resolvePrincipal(req);
      if (principal == null) {
        await _sendJson(req, 401, {'error': 'Unauthorized'}, headers: rlHeaders);
        return;
      }
      final user = store.findUserById(principal.uid);
      await _sendJson(
        req,
        200,
        user ?? {'id': principal.uid, 'role': principal.role},
        headers: rlHeaders,
      );
      return;
    }

    // Backwards-compatible session cookie issuance endpoint
    if (method == 'POST' && path == '/v1/auth/session') {
      final body = await _readJson(req);
      final uid = '${body['uid'] ?? ''}'.trim();
      final role = '${body['role'] ?? 'agent'}'.trim();
      if (uid.isEmpty || !ServerSecurity.rolePermissions.containsKey(role)) {
        await _sendJson(req, 400, {'error': 'Invalid session request'}, headers: rlHeaders);
        return;
      }
      final signed = ServerSecurity.signValue('$uid:$role', config.cookieSecret);
      final cookie = ServerSecurity.buildSecureCookie('__Host-tl_session', signed);
      await _sendJson(
        req,
        200,
        {'ok': true, 'role': role, 'token': signed, 'stateless': true},
        headers: {...rlHeaders, HttpHeaders.setCookieHeader: cookie},
      );
      return;
    }

    // ─── 2. Public Reference Data (Redis-cached) ────────────────────────────
    if (method == 'GET' && path == '/v1/fx-rates') {
      const cacheKey = 'tradelink:fx:usd';
      final cached = await cache.get(cacheKey);
      if (cached != null) {
        metrics.cacheHits++;
        await _send(req, 200, 'application/json', cached, headers: {...rlHeaders, 'X-Cache': 'HIT'});
        return;
      }
      metrics.cacheMisses++;
      final data = await fxBreaker.execute(() async {
        if (fxFetcher != null) return fxFetcher!(config.externalFxApiKey);
        return {
          'base': 'USD',
          'rates': _seedFxRates,
          'fetchedAt': DateTime.now().toUtc().toIso8601String(),
        };
      });
      final serialized = jsonEncode(data);
      await cache.set(cacheKey, serialized, ttl: const Duration(minutes: 5));
      await _send(req, 200, 'application/json', serialized, headers: {...rlHeaders, 'X-Cache': 'MISS'});
      return;
    }

    if (method == 'GET' && path == '/v1/hs-codes') {
      final q = ServerSecurity.sanitizeSearchTerm(req.uri.queryParameters['q'] ?? '');
      final cacheKey = 'tradelink:hs:${q.toLowerCase()}';
      final cached = await cache.get(cacheKey);
      if (cached != null) {
        metrics.cacheHits++;
        await _send(req, 200, 'application/json', cached, headers: {...rlHeaders, 'X-Cache': 'HIT'});
        return;
      }
      metrics.cacheMisses++;
      final items = store.searchHsCodes(q);
      final serialized = jsonEncode({'items': items, 'totalCount': items.length});
      await cache.set(cacheKey, serialized, ttl: const Duration(minutes: 10));
      await _send(req, 200, 'application/json', serialized, headers: {...rlHeaders, 'X-Cache': 'MISS'});
      return;
    }

    // ─── 3. Live Tenant Dashboard ───────────────────────────────────────────
    if (method == 'GET' && path == '/v1/dashboard') {
      final principal = _resolvePrincipal(req);
      if (principal == null) {
        await _sendJson(req, 401, {'error': 'Unauthorized'}, headers: rlHeaders);
        return;
      }
      await _sendJson(req, 200, store.dashboardFor(principal.uid), headers: rlHeaders);
      return;
    }

    // ─── 4. Clients CRUD (paginated, RBAC, SQL-guard, tenant-isolated) ───────
    if (path == '/v1/clients') {
      if (method == 'GET') {
        final principal = await _requirePermission(req, rlHeaders, 'clients:read');
        if (principal == null) return;
        final limit = (int.tryParse(req.uri.queryParameters['limit'] ?? '') ?? 25).clamp(1, 100);
        final offset = (int.tryParse(req.uri.queryParameters['offset'] ?? '') ?? 0).clamp(0, 100000);
        final search = ServerSecurity.sanitizeSearchTerm(req.uri.queryParameters['q'] ?? '');

        ServerSecurity.assertParameterizedSql(
          r"SELECT id, company_name, country, role FROM clients WHERE owner_uid = $1 AND ($2 = '' OR lower(company_name) LIKE $3) ORDER BY id LIMIT $4 OFFSET $5",
          [principal.uid, search, '%${search.toLowerCase()}%', limit, offset],
        );

        final filtered = store.listClients(principal.uid, search: search);
        final end = (offset + limit).clamp(0, filtered.length);
        final items = offset >= filtered.length ? const [] : filtered.sublist(offset, end);
        await _sendJson(
          req,
          200,
          {
            'items': items,
            'totalCount': filtered.length,
            'offset': offset,
            'pageSize': limit,
            'hasMore': end < filtered.length,
          },
          headers: rlHeaders,
        );
        return;
      }
      if (method == 'POST') {
        final principal = await _requirePermission(req, rlHeaders, 'clients:write');
        if (principal == null) return;
        final body = await _readJson(req);
        if ('${body['companyName'] ?? ''}'.trim().length < 2) {
          await _sendJson(req, 400, {'error': 'companyName is required'}, headers: rlHeaders);
          return;
        }
        final created = store.createClient(principal.uid, body);
        await _sendJson(req, 201, created, headers: rlHeaders);
        return;
      }
    }

    if (path.startsWith('/v1/clients/')) {
      final id = path.substring('/v1/clients/'.length).trim();
      if (method == 'PUT' || method == 'PATCH') {
        final principal = await _requirePermission(req, rlHeaders, 'clients:write');
        if (principal == null) return;
        final updated = store.updateClient(principal.uid, id, await _readJson(req));
        await _sendJson(req, updated == null ? 404 : 200, updated ?? {'error': 'Client not found'}, headers: rlHeaders);
        return;
      }
      if (method == 'DELETE') {
        final principal = await _requirePermission(req, rlHeaders, 'clients:delete');
        if (principal == null) return;
        final deleted = store.deleteClient(principal.uid, id);
        await _sendJson(req, deleted ? 200 : 404, deleted ? {'deleted': true, 'id': id} : {'error': 'Client not found'}, headers: rlHeaders);
        return;
      }
    }

    // ─── 5. Orders CRUD (idempotent POST + milestone advance) ───────────────
    if (path == '/v1/orders') {
      if (method == 'GET') {
        final principal = await _requirePermission(req, rlHeaders, 'clients:read');
        if (principal == null) return;
        final items = store.listOrders(principal.uid);
        await _sendJson(req, 200, {'items': items, 'totalCount': items.length}, headers: rlHeaders);
        return;
      }
      if (method == 'POST') {
        final principal = await _requirePermission(req, rlHeaders, 'orders:create');
        if (principal == null) return;
        final idemKey = (req.headers.value('idempotency-key') ?? '').trim();
        if (!IdempotencyKeyStore.isValidKey(idemKey)) {
          await _sendJson(req, 400, {'error': 'Valid Idempotency-Key header required'}, headers: rlHeaders);
          return;
        }
        final body = await _readJson(req);
        final reqHash = SecurityService.sha256Hex(jsonEncode(body));
        final claim = await idempotency.claim(principal.uid, idemKey, reqHash);
        switch (claim.action) {
          case IdempotencyAction.mismatch:
            await _sendJson(req, 409, {'error': 'Idempotency-Key reused with different payload'}, headers: rlHeaders);
            return;
          case IdempotencyAction.inProgress:
            await _sendJson(req, 409, {'error': 'Request already in progress'}, headers: rlHeaders);
            return;
          case IdempotencyAction.replay:
            await _sendJson(
              req,
              claim.statusCode ?? 200,
              claim.body ?? {},
              headers: {...rlHeaders, 'X-Idempotent-Replay': 'true'},
            );
            return;
          case IdempotencyAction.proceed:
            break;
        }

        final order = store.createOrder(principal.uid, body);
        final orderId = '${order['id']}';
        jobQueue.enqueue(SyncJob(
          id: 'job-$orderId',
          type: 'order.notify',
          payload: {'orderId': orderId, 'ownerUid': principal.uid},
          idempotencyKey: 'notify:$orderId',
        ));
        await idempotency.complete(principal.uid, idemKey, reqHash, 201, order);
        await _sendJson(req, 201, order, headers: rlHeaders);
        return;
      }
    }

    if (path.startsWith('/v1/orders/') && path.endsWith('/milestone') && method == 'PATCH') {
      final principal = await _requirePermission(req, rlHeaders, 'orders:approve');
      if (principal == null) return;
      final id = path.substring('/v1/orders/'.length, path.length - '/milestone'.length).trim();
      final updated = store.advanceOrderMilestone(principal.uid, id);
      await _sendJson(req, updated == null ? 404 : 200, updated ?? {'error': 'Order not found'}, headers: rlHeaders);
      return;
    }

    if (path.startsWith('/v1/orders/') && method == 'DELETE') {
      final principal = await _requirePermission(req, rlHeaders, 'orders:approve');
      if (principal == null) return;
      final id = path.substring('/v1/orders/'.length).trim();
      final deleted = store.deleteOrder(principal.uid, id);
      await _sendJson(req, deleted ? 200 : 404, deleted ? {'deleted': true, 'id': id} : {'error': 'Order not found'}, headers: rlHeaders);
      return;
    }

    // ─── 6. Invoices & Auto-Commission Ledger ───────────────────────────────
    if (path == '/v1/invoices') {
      if (method == 'GET') {
        final principal = await _requirePermission(req, rlHeaders, 'invoices:read');
        if (principal == null) return;
        final items = store.listInvoices(principal.uid);
        await _sendJson(req, 200, {'items': items, 'totalCount': items.length}, headers: rlHeaders);
        return;
      }
      if (method == 'POST') {
        final principal = await _requirePermission(req, rlHeaders, 'invoices:write');
        if (principal == null) return;
        final created = store.createInvoice(principal.uid, await _readJson(req));
        await _sendJson(req, 201, created, headers: rlHeaders);
        return;
      }
    }

    if (path.startsWith('/v1/invoices/') && path.endsWith('/pay') && method == 'PATCH') {
      final principal = await _requirePermission(req, rlHeaders, 'invoices:approve');
      if (principal == null) return;
      final id = path.substring('/v1/invoices/'.length, path.length - '/pay'.length).trim();
      final paid = store.markInvoicePaid(principal.uid, id);
      await _sendJson(req, paid == null ? 404 : 200, paid ?? {'error': 'Invoice not found'}, headers: rlHeaders);
      return;
    }

    // ─── 7. Documents Metadata ──────────────────────────────────────────────
    if (path == '/v1/documents') {
      if (method == 'GET') {
        final principal = _resolvePrincipal(req);
        if (principal == null) {
          await _sendJson(req, 401, {'error': 'Unauthorized'}, headers: rlHeaders);
          return;
        }
        final items = store.listDocuments(principal.uid);
        await _sendJson(req, 200, {'items': items, 'totalCount': items.length}, headers: rlHeaders);
        return;
      }
      if (method == 'POST') {
        final principal = await _requirePermission(req, rlHeaders, 'documents:upload');
        if (principal == null) return;
        final created = store.createDocument(principal.uid, await _readJson(req));
        await _sendJson(req, 201, created, headers: rlHeaders);
        return;
      }
    }

    // ─── 8. Tasks CRUD ──────────────────────────────────────────────────────
    if (path == '/v1/tasks') {
      final principal = _resolvePrincipal(req);
      if (principal == null) {
        await _sendJson(req, 401, {'error': 'Unauthorized'}, headers: rlHeaders);
        return;
      }
      if (method == 'GET') {
        final items = store.listTasks(principal.uid);
        await _sendJson(req, 200, {'items': items, 'totalCount': items.length}, headers: rlHeaders);
        return;
      }
      if (method == 'POST') {
        final body = await _readJson(req);
        if ('${body['title'] ?? ''}'.trim().isEmpty) {
          await _sendJson(req, 400, {'error': 'title is required'}, headers: rlHeaders);
          return;
        }
        final created = store.createTask(principal.uid, body);
        await _sendJson(req, 201, created, headers: rlHeaders);
        return;
      }
    }

    if (path.startsWith('/v1/tasks/')) {
      final principal = _resolvePrincipal(req);
      if (principal == null) {
        await _sendJson(req, 401, {'error': 'Unauthorized'}, headers: rlHeaders);
        return;
      }
      if (path.endsWith('/toggle') && method == 'PATCH') {
        final id = path.substring('/v1/tasks/'.length, path.length - '/toggle'.length).trim();
        final updated = store.toggleTask(principal.uid, id);
        await _sendJson(req, updated == null ? 404 : 200, updated ?? {'error': 'Task not found'}, headers: rlHeaders);
        return;
      }
      if (method == 'DELETE') {
        final id = path.substring('/v1/tasks/'.length).trim();
        final deleted = store.deleteTask(principal.uid, id);
        await _sendJson(req, deleted ? 200 : 404, deleted ? {'deleted': true, 'id': id} : {'error': 'Task not found'}, headers: rlHeaders);
        return;
      }
    }

    // ─── 9. Hybrid RAG AI Endpoint (Redis-cached) ───────────────────────────
    if (method == 'POST' && path == '/v1/ai/ask') {
      final body = await _readJson(req);
      final query = ServerSecurity.sanitizeSearchTerm('${body['query'] ?? ''}');
      if (query.isEmpty) {
        await _sendJson(req, 400, {'error': 'query is required'}, headers: rlHeaders);
        return;
      }
      final cacheKey = 'ai:rag:${SecurityService.sha256Hex(query.toLowerCase()).substring(0, 24)}';
      final cached = await cache.get(cacheKey);
      if (cached != null) {
        metrics.cacheHits++;
        await _send(req, 200, 'application/json', cached, headers: {...rlHeaders, 'X-Cache': 'HIT'});
        return;
      }
      metrics.cacheMisses++;

      final rag = ragEngine.answer(query);
      var answer = rag.answer;
      var mode = 'dart-server-rag';

      if (config.geminiApiKey.isNotEmpty) {
        final enriched = await _callGeminiServerSide(query, rag.answer);
        if (enriched != null) {
          answer = enriched;
          mode = 'dart-server-rag-gemini';
        }
      }

      final payload = jsonEncode({
        'query': query,
        'answer': answer,
        'mode': mode,
        'sources': rag.sources,
      });
      await cache.set(cacheKey, payload, ttl: const Duration(minutes: 10));
      await _send(req, 200, 'application/json', payload, headers: {...rlHeaders, 'X-Cache': 'MISS'});
      return;
    }

    // ─── 10. Audit Logs, Jobs & Automated Backups (RBAC) ────────────────────
    if (method == 'GET' && path == '/v1/audit-logs') {
      final principal = await _requirePermission(req, rlHeaders, 'audit:read');
      if (principal == null) return;
      final scopeUid = principal.role == 'admin' ? null : principal.uid;
      final items = store.listAuditLogs(scopeUid: scopeUid);
      await _sendJson(req, 200, {'items': items, 'totalCount': items.length}, headers: rlHeaders);
      return;
    }

    if (method == 'GET' && path == '/v1/jobs') {
      final principal = await _requirePermission(req, rlHeaders, 'admin:manage_users');
      if (principal == null) return;
      await _sendJson(
        req,
        200,
        {
          'pending': jobQueue.pendingJobs.length,
          'completed': jobQueue.completedCount,
          'deadLetter': jobQueue.deadLetterJobs.length,
        },
        headers: rlHeaders,
      );
      return;
    }

    if (method == 'POST' && path == '/v1/admin/backup') {
      final principal = await _requirePermission(req, rlHeaders, 'admin:manage_users');
      if (principal == null) return;
      final info = store.createBackup();
      store.recordAudit(uid: principal.uid, action: 'admin.backup', resource: 'backup', resourceId: '${info['fileName']}');
      await _sendJson(req, 201, info, headers: rlHeaders);
      return;
    }

    if (method == 'GET' && path == '/v1/admin/backups') {
      final principal = await _requirePermission(req, rlHeaders, 'admin:manage_users');
      if (principal == null) return;
      final list = store.listBackups();
      await _sendJson(req, 200, {'items': list, 'totalCount': list.length}, headers: rlHeaders);
      return;
    }

    if (method == 'GET' && path.startsWith('/v1/admin/backups/') && path.endsWith('/verify')) {
      final principal = await _requirePermission(req, rlHeaders, 'admin:manage_users');
      if (principal == null) return;
      final rawName = path.substring('/v1/admin/backups/'.length, path.length - '/verify'.length);
      final info = store.verifyBackup(Uri.decodeComponent(rawName));
      await _sendJson(req, info['valid'] == true ? 200 : 400, info, headers: rlHeaders);
      return;
    }

    if (method == 'POST' && path == '/v1/sync/push') {
      final principal = _resolvePrincipal(req);
      if (principal == null) {
        await _sendJson(req, 401, {'error': 'Unauthorized'}, headers: rlHeaders);
        return;
      }
      final body = await _readJson(req);
      final clients = (body['clients'] as List?) ?? const [];
      final tasks = (body['tasks'] as List?) ?? const [];
      var createdClients = 0;
      var createdTasks = 0;
      final existingClientNames = {
        for (final c in store.listClients(principal.uid)) '${c['companyName']}'.toLowerCase(),
      };
      for (final c in clients.take(50)) {
        if (c is Map && '${c['companyName'] ?? ''}'.trim().length >= 2) {
          final name = '${c['companyName']}'.trim();
          if (existingClientNames.add(name.toLowerCase())) {
            store.createClient(principal.uid, Map<String, dynamic>.from(c));
            createdClients++;
          }
        }
      }
      final existingTaskTitles = {
        for (final t in store.listTasks(principal.uid)) '${t['title']}'.toLowerCase(),
      };
      for (final t in tasks.take(50)) {
        if (t is Map && '${t['title'] ?? ''}'.trim().isNotEmpty) {
          final title = '${t['title']}'.trim();
          if (existingTaskTitles.add(title.toLowerCase())) {
            store.createTask(principal.uid, Map<String, dynamic>.from(t));
            createdTasks++;
          }
        }
      }
      store.recordAudit(
        uid: principal.uid,
        action: 'sync.push',
        resource: 'workspace',
        resourceId: principal.uid,
        detail: 'clients+$createdClients tasks+$createdTasks',
      );
      await _sendJson(
        req,
        200,
        {
          'ok': true,
          'createdClients': createdClients,
          'createdTasks': createdTasks,
          'dashboard': store.dashboardFor(principal.uid),
        },
        headers: rlHeaders,
      );
      return;
    }

    await _sendJson(req, 404, {'error': 'Not found'}, headers: rlHeaders);
  }

  Future<String?> _callGeminiServerSide(String query, String ragContext) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 5);
    try {
      final url = Uri.parse(
        'https://generativelanguage.googleapis.com/v1beta/models/${Uri.encodeComponent(config.geminiModel)}:generateContent',
      );
      final req = await client.postUrl(url).timeout(const Duration(seconds: 6));
      req.headers.set(HttpHeaders.contentTypeHeader, 'application/json');
      req.headers.set('x-goog-api-key', config.geminiApiKey);
      req.write(jsonEncode({
        'contents': [
          {
            'parts': [
              {
                'text': 'You are TradeLink AI, expert in import/export, brokerage, Incoterms 2020, UCP 600, customs laws, HS codes, and shipping documents.\n'
                    'Grounded context:\n$ragContext\n\nQuestion: $query',
              },
            ],
          },
        ],
      }));
      final res = await req.close().timeout(const Duration(seconds: 6));
      if (res.statusCode != 200) return null;
      final body = await utf8.decoder.bind(res).join();
      final decoded = jsonDecode(body) as Map<String, dynamic>;
      final candidates = decoded['candidates'] as List?;
      final first = candidates?.isNotEmpty == true ? candidates!.first as Map<String, dynamic> : null;
      final parts = (first?['content'] as Map<String, dynamic>?)?['parts'] as List?;
      return parts?.isNotEmpty == true ? (parts!.first as Map<String, dynamic>)['text'] as String? : null;
    } catch (_) {
      return null;
    } finally {
      client.close(force: true);
    }
  }
}
