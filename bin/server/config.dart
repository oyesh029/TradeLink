import 'dart:io';
import 'dart:math';

/// Server-only configuration loaded from process environment variables.
/// Sensitive keys live strictly on the server process — never in Flutter bundles.
class ServerConfig {
  const ServerConfig({
    required this.port,
    required this.instanceId,
    required this.environment,
    required this.routeTimeout,
    required this.rateLimitWindow,
    required this.rateLimitMax,
    required this.redisRestUrl,
    required this.redisRestToken,
    required this.supabaseUrl,
    required this.supabaseServiceRoleKey,
    required this.externalFxApiKey,
    required this.geminiApiKey,
    required this.geminiModel,
    required this.otelEndpoint,
    required this.cookieSecret,
    required this.p95SloMs,
    required this.enforceStateless,
    this.dataFilePath = '',
  });

  final int port;
  final String instanceId;
  final String environment;
  final Duration routeTimeout;
  final Duration rateLimitWindow;
  final int rateLimitMax;
  final String redisRestUrl;
  final String redisRestToken;
  final String supabaseUrl;
  final String supabaseServiceRoleKey;
  final String externalFxApiKey;
  final String geminiApiKey;
  final String geminiModel;
  final String otelEndpoint;
  final String cookieSecret;
  final double p95SloMs;
  final bool enforceStateless;
  final String dataFilePath;

  factory ServerConfig.fromEnvironment([Map<String, String>? envOverride]) {
    final env = envOverride ?? Platform.environment;
    final rng = Random.secure();
    String randomHex(int bytes) => List.generate(
          bytes,
          (_) => rng.nextInt(256).toRadixString(16).padLeft(2, '0'),
        ).join();

    return ServerConfig(
      port: int.tryParse(env['PORT'] ?? '') ?? 8080,
      instanceId: env['HOSTNAME'] ?? 'api-${randomHex(4)}',
      environment: env['NODE_ENV'] ?? env['APP_ENV'] ?? 'development',
      routeTimeout: Duration(
        milliseconds: int.tryParse(env['ROUTE_TIMEOUT_MS'] ?? '') ?? 8000,
      ),
      rateLimitWindow: Duration(
        milliseconds: int.tryParse(env['RATE_LIMIT_WINDOW_MS'] ?? '') ?? 60000,
      ),
      rateLimitMax: int.tryParse(env['RATE_LIMIT_MAX'] ?? '') ?? 120,
      redisRestUrl: env['UPSTASH_REDIS_REST_URL'] ?? env['REDIS_REST_URL'] ?? '',
      redisRestToken: env['UPSTASH_REDIS_REST_TOKEN'] ?? env['REDIS_REST_TOKEN'] ?? '',
      supabaseUrl: env['SUPABASE_URL'] ?? '',
      supabaseServiceRoleKey: env['SUPABASE_SERVICE_ROLE_KEY'] ?? '',
      externalFxApiKey: env['EXTERNAL_FX_API_KEY'] ?? '',
      geminiApiKey: env['GEMINI_API_KEY'] ?? '',
      geminiModel: env['GEMINI_MODEL'] ?? 'gemini-2.5-flash',
      otelEndpoint: env['OTEL_EXPORTER_OTLP_ENDPOINT'] ?? '',
      cookieSecret: env['COOKIE_SECRET'] ?? randomHex(32),
      p95SloMs: double.tryParse(env['P95_SLO_MS'] ?? '') ?? 500.0,
      enforceStateless: env['ENFORCE_STATELESS'] != 'false',
      dataFilePath: env['DATA_FILE'] ?? '',
    );
  }
}
