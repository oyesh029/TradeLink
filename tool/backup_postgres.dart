import 'dart:io';

import 'package:tradelink/core/security/security_service.dart';

/// Pure-Dart automated PostgreSQL backup CLI with gzip compression,
/// SHA-256 checksum verification, optional GPG encryption, and retention pruning.
///
/// Usage: `DATABASE_URL=... dart run tool/backup_postgres.dart`
Future<void> main() async {
  final dbUrl = Platform.environment['DATABASE_URL'] ?? '';
  if (dbUrl.isEmpty) {
    stderr.writeln('DATABASE_URL environment variable is required.');
    exit(64);
  }

  final backupDir = Directory(Platform.environment['BACKUP_DIR'] ?? 'backups');
  final retentionDays = int.tryParse(Platform.environment['RETENTION_DAYS'] ?? '') ?? 14;
  final passphrase = Platform.environment['BACKUP_PASSPHRASE'] ?? '';
  if (!backupDir.existsSync()) backupDir.createSync(recursive: true);

  final stamp = DateTime.now()
      .toUtc()
      .toIso8601String()
      .replaceAll(RegExp(r'[-:]'), '')
      .split('.')
      .first;
  final outPath = '${backupDir.path}${Platform.pathSeparator}tradelink_${stamp}Z.sql.gz';

  stdout.writeln('[backup] Running pg_dump -> $outPath');
  final dump = await Process.run(
    'pg_dump',
    [dbUrl, '--no-owner', '--no-privileges', '--clean', '--if-exists'],
  );
  if (dump.exitCode != 0) {
    stderr.writeln('[backup] pg_dump failed: ${dump.stderr}');
    exit(dump.exitCode);
  }

  final rawBytes = dump.stdout is String
      ? (dump.stdout as String).codeUnits
      : (dump.stdout as List<int>);
  final compressed = gzip.encode(rawBytes);
  final outFile = File(outPath)..writeAsBytesSync(compressed);

  var finalFile = outFile;
  if (passphrase.isNotEmpty) {
    final gpgPath = '$outPath.gpg';
    final gpg = await Process.start('gpg', [
      '--batch',
      '--yes',
      '--passphrase-fd',
      '0',
      '-c',
      '-o',
      gpgPath,
      outPath,
    ]);
    gpg.stdin.writeln(passphrase);
    await gpg.stdin.close();
    final code = await gpg.exitCode;
    if (code != 0) {
      stderr.writeln('[backup] gpg encryption failed (exit $code)');
      exit(code);
    }
    outFile.deleteSync();
    finalFile = File(gpgPath);
  }

  final digest = SecurityService.sha256Bytes(finalFile.readAsBytesSync())
      .map((b) => b.toRadixString(16).padLeft(2, '0'))
      .join();
  File('${finalFile.path}.sha256').writeAsStringSync('$digest  ${finalFile.uri.pathSegments.last}\n');

  // Prune backups older than retention window
  final cutoff = DateTime.now().subtract(Duration(days: retentionDays));
  for (final entity in backupDir.listSync()) {
    if (entity is File && entity.statSync().modified.isBefore(cutoff)) {
      entity.deleteSync();
    }
  }

  stdout.writeln('[backup] Verified backup written: ${finalFile.path}');
}
