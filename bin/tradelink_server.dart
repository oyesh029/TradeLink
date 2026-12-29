import 'dart:async';
import 'dart:io';

import 'server/config.dart';
import 'server/gateway.dart';
import 'server/store.dart';

/// Stateless pure-Dart API gateway entrypoint with atomic durable store.
/// Run locally: `dart run bin/tradelink_server.dart`
/// Compile native binary: `dart compile exe bin/tradelink_server.dart -o server`
Future<void> main() async {
  final cfg = ServerConfig.fromEnvironment();
  final dataFile = cfg.dataFilePath.isNotEmpty ? cfg.dataFilePath : 'data/tradelink_server_db.json';
  final gateway = TradeLinkGateway(
    config: cfg,
    store: ServerStore(filePath: dataFile),
  );
  await gateway.start();

  Future<void> shutdown(ProcessSignal signal) async {
    gateway.metrics.log('INFO', 'server.shutdown', fields: {'signal': '$signal'});
    await gateway.stop();
    exit(0);
  }

  ProcessSignal.sigint.watch().listen((s) => unawaited(shutdown(s)));
  if (!Platform.isWindows) {
    ProcessSignal.sigterm.watch().listen((s) => unawaited(shutdown(s)));
  }
}
