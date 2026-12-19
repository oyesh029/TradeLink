// Regenerates the Android launcher icons and the Play Store icon from the
// in-app TradeLink emblem. Run:  flutter test tool/generate_app_icons_test.dart
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tradelink/widgets/tradelink_brand_logo.dart';

const _navy = Color(0xFF0B2545);

Future<void> _loadFont() async {
  final flutterRoot = File(Platform.resolvedExecutable).parent.parent.parent.parent.parent.parent.path;
  final candidates = [
    '$flutterRoot/bin/cache/artifacts/material_fonts/roboto-black.ttf',
    '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts/roboto-black.ttf',
  ];
  for (final path in candidates) {
    final f = File(path);
    if (f.existsSync()) {
      final loader = FontLoader('sans-serif')..addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
      await loader.load();
      return;
    }
  }
  throw StateError('Roboto font not found');
}

Future<void> _render(WidgetTester tester, Widget child, int px, String path) async {
  final key = GlobalKey();
  await tester.pumpWidget(
    Directionality(
      textDirection: TextDirection.ltr,
      child: Center(
        child: RepaintBoundary(
          key: key,
          child: SizedBox(width: px.toDouble(), height: px.toDouble(), child: child),
        ),
      ),
    ),
  );
  await tester.runAsync(() async {
    final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 1);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    File(path)
      ..createSync(recursive: true)
      ..writeAsBytesSync(bytes!.buffer.asUint8List());
  });
}

void main() {
  testWidgets('generate launcher icons', (tester) async {
    tester.view.physicalSize = const Size(1200, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(_loadFont);

    const res = 'android/app/src/main/res';
    const legacy = {'mdpi': 48, 'hdpi': 72, 'xhdpi': 96, 'xxhdpi': 144, 'xxxhdpi': 192};
    for (final e in legacy.entries) {
      await _render(tester, TradeLinkLogo(size: e.value.toDouble()), e.value, '$res/mipmap-${e.key}/ic_launcher.png');
    }

    // Adaptive icon foreground: 108dp canvas, emblem inside the 66dp safe zone.
    const adaptive = {'mdpi': 108, 'hdpi': 162, 'xhdpi': 216, 'xxhdpi': 324, 'xxxhdpi': 432};
    for (final e in adaptive.entries) {
      final emblem = e.value * 0.6;
      await _render(
        tester,
        Center(child: TradeLinkLogo(size: emblem)),
        e.value,
        '$res/drawable-${e.key}/ic_launcher_foreground.png',
      );
    }

    // Google Play listing icon (512 x 512, full bleed).
    await _render(
      tester,
      const ColoredBox(color: _navy, child: Center(child: TradeLinkLogo(size: 430))),
      512,
      'store/play_store_icon_512.png',
    );
  });
}
