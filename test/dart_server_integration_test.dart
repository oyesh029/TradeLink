import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:tradelink/services/api/tradelink_api_client.dart';

import '../bin/server/cache.dart';
import '../bin/server/config.dart';
import '../bin/server/gateway.dart';
import '../bin/server/security.dart';
import '../bin/server/store.dart';

Future<({int status, String body, HttpHeaders headers})> _req(
  String method,
  String url, {
  Map<String, String> headers = const {},
  String? body,
}) async {
  final client = HttpClient();
  try {
    final req = await client.openUrl(method, Uri.parse(url));
    headers.forEach((k, v) => req.headers.set(k, v));
    if (body != null) req.write(body);
    final res = await req.close();
    final text = await utf8.decoder.bind(res).join();
    return (status: res.statusCode, body: text, headers: res.headers);
  } finally {
    client.close(force: true);
  }
}

void main() {
  late TradeLinkGateway gateway;
  late String baseUrl;

  setUpAll(() async {
    final cfg = ServerConfig.fromEnvironment({
      'PORT': '0',
      'APP_ENV': 'test',
      'RATE_LIMIT_MAX': '120',
      'RATE_LIMIT_WINDOW_MS': '60000',
      'ROUTE_TIMEOUT_MS': '2000',
      'COOKIE_SECRET': 'test-cookie-secret-32-bytes-minimum',
    });
    gateway = TradeLinkGateway(
      config: cfg,
      cache: InMemoryCacheStore(),
      quietLogs: true,
    );
    await gateway.start(host: '127.0.0.1');
    baseUrl = 'http://127.0.0.1:${gateway.port}';
  });

  tearDownAll(() async => gateway.stop());

  test('serves /healthz (Dart runtime) and /readyz', () async {
    final h = await _req('GET', '$baseUrl/healthz');
    expect(h.status, 200);
    final json = jsonDecode(h.body) as Map<String, dynamic>;
    expect(json['status'], 'ok');
    expect(json['runtime'], 'dart');
    expect(json['stateless'], isTrue);

    final r = await _req('GET', '$baseUrl/readyz');
    expect(r.status, 200);
    expect((jsonDecode(r.body) as Map)['ready'], isTrue);
  });

  test('caches FX rates in Redis (MISS then HIT) and paginates /v1/clients', () async {
    final r1 = await _req('GET', '$baseUrl/v1/fx-rates');
    expect(r1.status, 200);
    expect(r1.headers.value('x-cache'), 'MISS');
    expect(r1.headers.value('traceparent'), matches(RegExp(r'^00-[0-9a-f]{32}-[0-9a-f]{16}-01$')));

    final r2 = await _req('GET', '$baseUrl/v1/fx-rates');
    expect(r2.status, 200);
    expect(r2.headers.value('x-cache'), 'HIT');

    final pageRes = await _req(
      'GET',
      '$baseUrl/v1/clients?limit=2&offset=0',
      headers: {'x-dev-role': 'agent'},
    );
    expect(pageRes.status, 200);
    final page = jsonDecode(pageRes.body) as Map<String, dynamic>;
    expect((page['items'] as List).length, 2);
    expect(page['hasMore'], isTrue);
    expect(page['totalCount'], 5);
  });

  test('enforces RBAC on /v1/jobs', () async {
    expect((await _req('GET', '$baseUrl/v1/jobs')).status, 401);
    expect((await _req('GET', '$baseUrl/v1/jobs', headers: {'x-dev-role': 'importer'})).status, 403);
    expect((await _req('GET', '$baseUrl/v1/jobs', headers: {'x-dev-role': 'admin'})).status, 200);
  });

  test('issues HttpOnly Secure SameSite=Strict session cookie', () async {
    final res = await _req(
      'POST',
      '$baseUrl/v1/auth/session',
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'uid': 'usr-123', 'role': 'agent'}),
    );
    expect(res.status, 200);
    final cookie = res.headers.value(HttpHeaders.setCookieHeader) ?? '';
    expect(cookie, contains('__Host-tl_session='));
    expect(cookie, contains('HttpOnly'));
    expect(cookie, contains('Secure'));
    expect(cookie, contains('SameSite=Strict'));
  });

  test('enforces Idempotency-Key replay, 409 mismatch, and job enqueue', () async {
    final headers = {
      'Content-Type': 'application/json',
      'x-dev-role': 'agent',
      'x-dev-uid': 'u1',
      'Idempotency-Key': 'idem-dart-order-0001',
    };
    final r1 = await _req('POST', '$baseUrl/v1/orders', headers: headers, body: jsonEncode({'buyerName': 'Al Noor'}));
    expect(r1.status, 201);
    final o1 = jsonDecode(r1.body) as Map<String, dynamic>;

    final r2 = await _req('POST', '$baseUrl/v1/orders', headers: headers, body: jsonEncode({'buyerName': 'Al Noor'}));
    expect(r2.status, 201);
    expect(r2.headers.value('x-idempotent-replay'), 'true');
    expect((jsonDecode(r2.body) as Map)['id'], o1['id']);

    final conflict = await _req('POST', '$baseUrl/v1/orders', headers: headers, body: jsonEncode({'buyerName': 'Other'}));
    expect(conflict.status, 409);

    expect(await gateway.jobQueue.processDue(), 1);
  });

  test('serves Redis-cached /v1/ai/ask using pure-Dart HybridRagEngine', () async {
    final body = jsonEncode({'query': 'Explain FOB vs CIF'});
    final r1 = await _req('POST', '$baseUrl/v1/ai/ask', headers: {'Content-Type': 'application/json'}, body: body);
    expect(r1.status, 200);
    expect(r1.headers.value('x-cache'), 'MISS');
    final j1 = jsonDecode(r1.body) as Map<String, dynamic>;
    expect('${j1['answer']}', contains('Free On Board'));
    expect(j1['mode'], 'dart-server-rag');

    final r2 = await _req('POST', '$baseUrl/v1/ai/ask', headers: {'Content-Type': 'application/json'}, body: body);
    expect(r2.status, 200);
    expect(r2.headers.value('x-cache'), 'HIT');
  });

  test('exposes Prometheus /metrics with p50/p95/p99 and guards SQL/Argon2id', () async {
    final m = await _req('GET', '$baseUrl/metrics');
    expect(m.status, 200);
    expect(m.body, contains('tradelink_http_request_duration_ms{quantile="0.95"}'));

    final hash = ServerSecurity.hashPassword('Strong#2026!');
    expect(hash, startsWith(r'$argon2id$v=19$'));
    expect(ServerSecurity.verifyPassword('Strong#2026!', hash), isTrue);
    expect(
      () => ServerSecurity.assertParameterizedSql(r'SELECT * FROM clients WHERE id = $1', []),
      throwsArgumentError,
    );
  });

  test('enforces rate limiting (429 Too Many Requests)', () async {
    final limited = TradeLinkGateway(
      config: ServerConfig.fromEnvironment({
        'PORT': '0',
        'APP_ENV': 'test',
        'RATE_LIMIT_MAX': '2',
        'RATE_LIMIT_WINDOW_MS': '60000',
      }),
      cache: InMemoryCacheStore(),
      quietLogs: true,
    );
    await limited.start(host: '127.0.0.1');
    final url = 'http://127.0.0.1:${limited.port}/v1/fx-rates';
    try {
      expect((await _req('GET', url)).status, 200);
      expect((await _req('GET', url)).status, 200);
      final third = await _req('GET', url);
      expect(third.status, 429);
      expect(third.headers.value('retry-after'), isNotNull);
    } finally {
      await limited.stop();
    }
  });

  test('Argon2id auth, zero-state fresh account, full CRUD, and tenant isolation', () async {
    // 1. Register user A (starts strictly empty / zero state)
    final regA = await _req(
      'POST',
      '$baseUrl/v1/auth/register',
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'fullName': 'Zainab Ali',
        'email': 'zainab@trade.pk',
        'password': 'StrongPassword#2026',
        'companyName': 'Zainab Exports',
        'role': 'agent',
      }),
    );
    expect(regA.status, 201);
    final jA = jsonDecode(regA.body) as Map<String, dynamic>;
    final tokenA = jA['token'] as String;
    expect(jA['isFreshAccount'], isTrue);

    // Duplicate registration rejected
    final dup = await _req(
      'POST',
      '$baseUrl/v1/auth/register',
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'fullName': 'Dup',
        'email': 'zainab@trade.pk',
        'password': 'StrongPassword#2026',
      }),
    );
    expect(dup.status, 409);

    // Wrong password rejected; correct login succeeds
    final badLogin = await _req(
      'POST',
      '$baseUrl/v1/auth/login',
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'email': 'zainab@trade.pk', 'password': 'WrongPassword!'}),
    );
    expect(badLogin.status, 401);

    final okLogin = await _req(
      'POST',
      '$baseUrl/v1/auth/login',
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'email': 'zainab@trade.pk', 'password': 'StrongPassword#2026'}),
    );
    expect(okLogin.status, 200);

    final authA = {'Content-Type': 'application/json', 'Authorization': 'Bearer $tokenA'};

    // Fresh dashboard strictly at zero
    final dash0 = jsonDecode((await _req('GET', '$baseUrl/v1/dashboard', headers: authA)).body) as Map<String, dynamic>;
    expect(dash0['isFreshAccount'], isTrue);
    expect(dash0['clientsCount'], 0);
    expect(dash0['ordersCount'], 0);
    expect(dash0['totalMonthlyEarnings'], 0);

    // Client CRUD
    final cCreate = await _req('POST', '$baseUrl/v1/clients', headers: authA, body: jsonEncode({'companyName': 'Indus Cotton', 'country': 'Pakistan'}));
    expect(cCreate.status, 201);
    final clientId = (jsonDecode(cCreate.body) as Map)['id'] as String;

    // Order + milestone advance
    final oCreate = await _req(
      'POST',
      '$baseUrl/v1/orders',
      headers: {...authA, 'Idempotency-Key': 'ord-zainab-1001'},
      body: jsonEncode({'buyerName': 'Indus Cotton', 'orderValue': 50000, 'commissionPct': 4.0}),
    );
    expect(oCreate.status, 201);
    final orderId = (jsonDecode(oCreate.body) as Map)['id'] as String;
    final mPatch = await _req('PATCH', '$baseUrl/v1/orders/$orderId/milestone', headers: authA);
    expect(mPatch.status, 200);
    expect((jsonDecode(mPatch.body) as Map)['progressPct'], 40);

    // Invoice -> Pay auto-books ledger & updates dashboard
    final iCreate = await _req(
      'POST',
      '$baseUrl/v1/invoices',
      headers: authA,
      body: jsonEncode({'clientName': 'Indus Cotton', 'orderNumber': 'ORD-0001', 'amount': 2000}),
    );
    expect(iCreate.status, 201);
    final invoiceId = (jsonDecode(iCreate.body) as Map)['id'] as String;
    expect((await _req('PATCH', '$baseUrl/v1/invoices/$invoiceId/pay', headers: authA)).status, 200);

    final dash1 = jsonDecode((await _req('GET', '$baseUrl/v1/dashboard', headers: authA)).body) as Map<String, dynamic>;
    expect(dash1['isFreshAccount'], isFalse);
    expect(dash1['clientsCount'], 1);
    expect(dash1['ordersCount'], 1);
    expect(dash1['totalReceived'], 2000);

    // Task CRUD
    final tCreate = await _req('POST', '$baseUrl/v1/tasks', headers: authA, body: jsonEncode({'title': 'Send B/L copy'}));
    expect(tCreate.status, 201);
    final taskId = (jsonDecode(tCreate.body) as Map)['id'] as String;
    final tToggle = jsonDecode((await _req('PATCH', '$baseUrl/v1/tasks/$taskId/toggle', headers: authA)).body) as Map;
    expect(tToggle['isDone'], isTrue);
    expect((await _req('DELETE', '$baseUrl/v1/tasks/$taskId', headers: authA)).status, 200);

    // 2. Register user B -> MUST NOT see user A's client or delete it
    final regB = await _req(
      'POST',
      '$baseUrl/v1/auth/register',
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'fullName': 'Omar Khan',
        'email': 'omar@other.pk',
        'password': 'OtherPassword#2026',
        'companyName': 'Other Co',
        'role': 'agent',
      }),
    );
    final tokenB = (jsonDecode(regB.body) as Map)['token'] as String;
    final authB = {'Content-Type': 'application/json', 'Authorization': 'Bearer $tokenB'};

    final bClients = jsonDecode((await _req('GET', '$baseUrl/v1/clients', headers: authB)).body) as Map;
    expect(bClients['totalCount'], 0);
    expect((await _req('DELETE', '$baseUrl/v1/clients/$clientId', headers: authB)).status, 404);

    // Backup endpoint is admin-only
    expect((await _req('POST', '$baseUrl/v1/admin/backup', headers: authA)).status, 403);
    expect((await _req('POST', '$baseUrl/v1/admin/backup', headers: {'x-dev-role': 'admin'})).status, 201);
  });

  test('caches HS codes and connects end-to-end via Flutter TradeLinkApiClient', () async {
    final hs1 = await _req('GET', '$baseUrl/v1/hs-codes?q=rice');
    expect(hs1.status, 200);
    expect(hs1.headers.value('x-cache'), 'MISS');
    final hs2 = await _req('GET', '$baseUrl/v1/hs-codes?q=rice');
    expect(hs2.headers.value('x-cache'), 'HIT');

    final client = TradeLinkApiClient(baseUrl: baseUrl);
    final health = await client.checkHealth();
    expect(health.online, isTrue);
    expect(health.runtime, 'dart');

    final rates = await client.fetchFxRates();
    expect(rates, isNotEmpty);
    final hs = await client.searchHsCodes('cotton');
    expect(hs, isNotEmpty);

    final ai = await client.askAi('Explain FOB vs CIF');
    expect(ai.answer, contains('Free On Board'));

    await client.register(
      fullName: 'Flutter Client Test',
      email: 'flutter-client@tradelink.pk',
      password: 'ClientPassword#2026',
      companyName: 'Mobile Co',
    );
    expect(client.isAuthenticated, isTrue);
    final dash = await client.fetchDashboard();
    expect(dash['isFreshAccount'], isTrue);
    await client.createClient({'companyName': 'Karachi Logistics', 'country': 'Pakistan'});
    final clients = await client.fetchClients();
    expect(clients.length, 1);
    await client.logout();
    expect(client.isAuthenticated, isFalse);
  });

  test('persists store atomically to disk and creates real backup files', () async {
    final tmpDir = await Directory.systemTemp.createTemp('tradelink_store_test_');
    try {
      final dbPath = '${tmpDir.path}/db.json';
      final s1 = ServerStore(filePath: dbPath, seedDevClients: false);
      final user = s1.registerUser(
        fullName: 'Persist User',
        email: 'persist@tradelink.pk',
        password: 'PersistPassword#2026',
        companyName: 'Durable LLC',
        role: 'agent',
      )!;
      s1.createClient('${user['id']}', {'companyName': 'Saved Partner', 'country': 'UAE'});
      final backup = s1.createBackup();
      expect(File('${backup['path']}').existsSync(), isTrue);

      // Reload from disk in a brand-new ServerStore instance
      final s2 = ServerStore(filePath: dbPath, seedDevClients: false);
      expect(s2.authenticateUser('persist@tradelink.pk', 'PersistPassword#2026'), isNotNull);
      expect(s2.listClients('${user['id']}').length, 1);
      expect(s2.listBackups(), isNotEmpty);

      // Verify backup integrity & reject path traversal
      final validCheck = s2.verifyBackup('${backup['fileName']}');
      expect(validCheck['valid'], isTrue);
      expect(validCheck['usersCount'], 1);
      expect(s2.verifyBackup('../db.json')['valid'], isFalse);
    } finally {
      if (tmpDir.existsSync()) tmpDir.deleteSync(recursive: true);
    }
  });

  test('serves /v1/metrics/json and deduplicated /v1/sync/push', () async {
    final metricsRes = await _req('GET', '$baseUrl/v1/metrics/json');
    expect(metricsRes.status, 200);
    final mj = jsonDecode(metricsRes.body) as Map<String, dynamic>;
    expect(mj.containsKey('p95Ms'), isTrue);
    expect(mj.containsKey('cacheHitRatePct'), isTrue);
    expect(mj['sloHealthy'], isTrue);

    final client = TradeLinkApiClient(baseUrl: baseUrl);
    await client.register(
      fullName: 'Sync Tester',
      email: 'sync-test@tradelink.pk',
      password: 'SyncPassword#2026',
      companyName: 'Sync Co',
    );
    final firstPush = await client.pushWorkspaceSync(
      clients: [
        {'companyName': 'Delta Fabrics', 'country': 'Pakistan', 'role': 'exporter'},
      ],
      tasks: [
        {'title': 'Confirm LC terms', 'priority': 'High'},
      ],
    );
    expect(firstPush['createdClients'], 1);
    expect(firstPush['createdTasks'], 1);

    // Repeating same push is deduplicated
    final secondPush = await client.pushWorkspaceSync(
      clients: [
        {'companyName': 'Delta Fabrics', 'country': 'Pakistan', 'role': 'exporter'},
      ],
      tasks: [
        {'title': 'Confirm LC terms', 'priority': 'High'},
      ],
    );
    expect(secondPush['createdClients'], 0);
    expect(secondPush['createdTasks'], 0);
  });
}
