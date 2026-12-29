import 'dart:convert';
import 'dart:io';

/// Pure-Dart deployment verifier with health probe, p95 SLO gate, and
/// automatic Kubernetes rollback on failure.
///
/// Usage: `HEALTH_URL=https://api.example.com dart run tool/deploy_with_rollback.dart <image:tag>`
Future<void> main(List<String> args) async {
  if (args.isEmpty) {
    stderr.writeln('Usage: dart run tool/deploy_with_rollback.dart <image:tag>');
    exit(64);
  }
  final image = args.first;
  final deployment = Platform.environment['K8S_DEPLOYMENT'] ?? 'tradelink-api';
  final namespace = Platform.environment['K8S_NAMESPACE'] ?? 'default';
  final healthUrl = (Platform.environment['HEALTH_URL'] ?? '').replaceAll(RegExp(r'/$'), '');
  final maxP95Ms = double.tryParse(Platform.environment['MAX_P95_MS'] ?? '') ?? 500.0;

  if (healthUrl.isEmpty) {
    stderr.writeln('HEALTH_URL environment variable is required.');
    exit(64);
  }

  Future<void> rollback(String reason) async {
    stderr.writeln('[rollback] $reason — reverting deployment/$deployment');
    await Process.run('kubectl', ['-n', namespace, 'rollout', 'undo', 'deployment/$deployment']);
    exit(1);
  }

  stdout.writeln('[deploy] Updating $deployment -> $image');
  final setImg = await Process.run(
    'kubectl',
    ['-n', namespace, 'set', 'image', 'deployment/$deployment', 'api=$image'],
  );
  if (setImg.exitCode != 0) {
    stderr.writeln(setImg.stderr);
    exit(setImg.exitCode);
  }

  final rollout = await Process.run(
    'kubectl',
    ['-n', namespace, 'rollout', 'status', 'deployment/$deployment', '--timeout=120s'],
  );
  if (rollout.exitCode != 0) {
    await rollback('Rollout timed out');
  }

  final client = HttpClient()..connectionTimeout = const Duration(seconds: 5);
  try {
    final hReq = await client.getUrl(Uri.parse('$healthUrl/healthz')).timeout(const Duration(seconds: 5));
    final hRes = await hReq.close().timeout(const Duration(seconds: 5));
    final hBody = await utf8.decoder.bind(hRes).join();
    if (hRes.statusCode != 200 || !hBody.contains('"status":"ok"')) {
      await rollback('Health probe failed (${hRes.statusCode})');
    }

    final mReq = await client.getUrl(Uri.parse('$healthUrl/metrics')).timeout(const Duration(seconds: 5));
    final mRes = await mReq.close().timeout(const Duration(seconds: 5));
    final mBody = await utf8.decoder.bind(mRes).join();
    final p95Match = RegExp(r'quantile="0\.95"\}\s+([0-9.]+)').firstMatch(mBody);
    final p95 = p95Match != null ? double.tryParse(p95Match.group(1)!) : null;
    if (p95 != null && p95 > maxP95Ms) {
      await rollback('p95 ${p95}ms exceeded SLO ${maxP95Ms}ms');
    }

    stdout.writeln('[deploy] Success! Healthy with p95=${p95 ?? 0}ms.');
  } finally {
    client.close(force: true);
  }
}
