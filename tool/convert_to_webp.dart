import 'dart:io';

/// Pure-Dart CLI utility to convert PNG/JPEG assets to WebP using `cwebp`
/// and report byte savings.
///
/// Usage: `dart run tool/convert_to_webp.dart assets/images --quality 82`
Future<void> main(List<String> args) async {
  if (args.isEmpty) {
    stderr.writeln('Usage: dart run tool/convert_to_webp.dart <directory> [--quality 82]');
    exit(64);
  }
  final target = Directory(args.first);
  if (!target.existsSync()) {
    stderr.writeln('Directory not found: ${target.path}');
    exit(66);
  }
  var quality = 82;
  final qIdx = args.indexOf('--quality');
  if (qIdx != -1 && qIdx + 1 < args.length) {
    quality = int.tryParse(args[qIdx + 1]) ?? 82;
  }

  var converted = 0;
  var savedBytes = 0;

  await for (final entity in target.list(recursive: true)) {
    if (entity is! File) continue;
    final lower = entity.path.toLowerCase();
    if (!lower.endsWith('.png') && !lower.endsWith('.jpg') && !lower.endsWith('.jpeg')) {
      continue;
    }
    final dot = entity.path.lastIndexOf('.');
    final outPath = '${entity.path.substring(0, dot)}.webp';
    final res = await Process.run('cwebp', ['-q', '$quality', entity.path, '-o', outPath]);
    if (res.exitCode != 0) {
      stderr.writeln('Failed converting ${entity.path}: ${res.stderr}');
      continue;
    }
    final delta = entity.lengthSync() - File(outPath).lengthSync();
    if (delta > 0) savedBytes += delta;
    converted++;
    stdout.writeln('${entity.path} -> $outPath (${delta >= 0 ? "-" : "+"}${delta.abs()} bytes)');
  }

  stdout.writeln(
    'Done. Converted $converted image(s), saved ${(savedBytes / 1024).toStringAsFixed(1)} KiB.',
  );
}
