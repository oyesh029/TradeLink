import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tradelink/screens/logistics/visual_showcase_studio_screen.dart';
import 'package:tradelink/widgets/visual_fx/cinematic_fx.dart';

void main() {
  test('ColorGradeSpec generates a valid 20-element 4x5 matrix', () {
    for (final preset in ColorGradePreset.values) {
      final matrix = ColorGradeSpec.of(preset).toMatrix();
      expect(matrix.length, 20);
      expect(matrix.every((v) => v.isFinite), isTrue);
    }
  });

  test('HdriLightingConfig exposes valid normalized configurations', () {
    for (final preset in HdriPreset.values) {
      final cfg = HdriLightingConfig.of(preset);
      expect(cfg.ambientIntensity, inInclusiveRange(0.0, 1.0));
      expect(cfg.specularIntensity, greaterThan(0.0));
    }
  });

  testWidgets('VisualShowcaseStudioScreen renders all 7 FX and handles presets cleanly', (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const MaterialApp(home: VisualShowcaseStudioScreen()));
    await tester.pumpAndSettle();

    expect(find.text('Render Studio'), findsOneWidget);
    expect(find.byType(ColorGradingOverlay), findsOneWidget);
    expect(find.byType(VolumetricFogLayer), findsOneWidget);
    expect(find.byType(ParticleSystemLayer), findsOneWidget);
    expect(find.byType(PlanarReflection), findsOneWidget);
    // Each hero object appears twice because PlanarReflection renders a mirror copy.
    expect(find.byType(SoftShadowBox), findsNWidgets(4));
    expect(find.byType(PbrSurface), findsNWidgets(4));

    // Switch Color Grade, HDRI, PBR material, and toggle Planar Reflection
    await tester.tap(find.text('Noir Harbor'));
    await tester.tap(find.text('Studio Cyan'));
    await tester.tap(find.text('Anodized Gold'));
    await tester.pumpAndSettle();

    expect(find.text('Studio Cyan · Noir Harbor'), findsOneWidget);
    expect(find.text('Anodized Gold'), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}
