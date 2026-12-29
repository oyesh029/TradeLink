import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';

// =============================================================================
// 1. COLOR GRADING (ACES-inspired 4x5 matrix + split-toning + vignette)
// =============================================================================

enum ColorGradePreset {
  natural('Natural'),
  tealAndGold('Teal & Gold'),
  arcticMaritime('Arctic'),
  noirHarbor('Noir Harbor');

  const ColorGradePreset(this.label);
  final String label;
}

class ColorGradeSpec {
  const ColorGradeSpec({
    this.exposure = 1.0,
    this.contrast = 1.0,
    this.saturation = 1.0,
    this.shadowTint = Colors.transparent,
    this.highlightTint = Colors.transparent,
    this.vignetteStrength = 0.0,
  });

  final double exposure;
  final double contrast;
  final double saturation;
  final Color shadowTint;
  final Color highlightTint;
  final double vignetteStrength;

  static ColorGradeSpec of(ColorGradePreset preset) => switch (preset) {
        ColorGradePreset.natural => const ColorGradeSpec(),
        ColorGradePreset.tealAndGold => const ColorGradeSpec(
            exposure: 1.03,
            contrast: 1.08,
            saturation: 1.14,
            shadowTint: Color(0xFF0B3B46),
            highlightTint: Color(0xFFF6C16C),
            vignetteStrength: 0.30,
          ),
        ColorGradePreset.arcticMaritime => const ColorGradeSpec(
            exposure: 1.05,
            contrast: 1.06,
            saturation: 0.92,
            shadowTint: Color(0xFF0C2D57),
            highlightTint: Color(0xFF9BE7FF),
            vignetteStrength: 0.24,
          ),
        ColorGradePreset.noirHarbor => const ColorGradeSpec(
            exposure: 0.94,
            contrast: 1.24,
            saturation: 0.38,
            shadowTint: Color(0xFF0B1220),
            highlightTint: Color(0xFFCBD5E1),
            vignetteStrength: 0.44,
          ),
      };

  /// Builds a 4x5 RGBA color matrix combining exposure, contrast, and saturation.
  List<double> toMatrix() {
    final c = contrast * exposure;
    final t = (1.0 - contrast) * 128.0;
    final s = saturation;
    const rLum = 0.2126;
    const gLum = 0.7152;
    const bLum = 0.0722;
    final sr = (1.0 - s) * rLum;
    final sg = (1.0 - s) * gLum;
    final sb = (1.0 - s) * bLum;

    return <double>[
      (sr + s) * c, sg * c, sb * c, 0, t,
      sr * c, (sg + s) * c, sb * c, 0, t,
      sr * c, sg * c, (sb + s) * c, 0, t,
      0, 0, 0, 1, 0,
    ];
  }
}

/// Applies ACES-inspired color grading, subtle split-toning, and optional
/// lens vignette over [child].
class ColorGradingOverlay extends StatelessWidget {
  const ColorGradingOverlay({
    super.key,
    required this.child,
    this.preset = ColorGradePreset.tealAndGold,
    this.spec,
    this.enabled = true,
  });

  final Widget child;
  final ColorGradePreset preset;
  final ColorGradeSpec? spec;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    if (!enabled) return child;
    final grade = spec ?? ColorGradeSpec.of(preset);

    return Stack(
      fit: StackFit.passthrough,
      children: [
        ColorFiltered(
          colorFilter: ColorFilter.matrix(grade.toMatrix()),
          child: child,
        ),
        if (grade.shadowTint != Colors.transparent ||
            grade.highlightTint != Colors.transparent)
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topRight,
                    end: Alignment.bottomLeft,
                    colors: [
                      grade.highlightTint.withValues(alpha: 0.09),
                      Colors.transparent,
                      grade.shadowTint.withValues(alpha: 0.14),
                    ],
                  ),
                ),
              ),
            ),
          ),
        if (grade.vignetteStrength > 0)
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    radius: 0.92,
                    colors: [
                      Colors.transparent,
                      Colors.black.withValues(alpha: grade.vignetteStrength),
                    ],
                    stops: const [0.55, 1.0],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

// =============================================================================
// 2. HDRI ENVIRONMENT LIGHTING
// =============================================================================

enum HdriPreset {
  goldenHour('Golden Hour'),
  midnightOcean('Midnight Ocean'),
  overcastPort('Overcast Port'),
  studioCyan('Studio Cyan');

  const HdriPreset(this.label);
  final String label;
}

class HdriLightingConfig {
  const HdriLightingConfig({
    required this.preset,
    required this.zenithColor,
    required this.horizonColor,
    required this.groundColor,
    required this.sunColor,
    required this.lightDirection,
    required this.ambientIntensity,
    required this.specularIntensity,
    required this.shadowTint,
  });

  final HdriPreset preset;
  final Color zenithColor;
  final Color horizonColor;
  final Color groundColor;
  final Color sunColor;

  /// Normalized screen-space direction toward key light (-1..1, -1..1).
  final Offset lightDirection;
  final double ambientIntensity;
  final double specularIntensity;
  final Color shadowTint;

  static HdriLightingConfig of(HdriPreset preset) => switch (preset) {
        HdriPreset.goldenHour => const HdriLightingConfig(
            preset: HdriPreset.goldenHour,
            zenithColor: Color(0xFF102A54),
            horizonColor: Color(0xFFF5A956),
            groundColor: Color(0xFF1B1926),
            sunColor: Color(0xFFFFE4A8),
            lightDirection: Offset(-0.55, -0.45),
            ambientIntensity: 0.45,
            specularIntensity: 1.0,
            shadowTint: Color(0xFF0A162B),
          ),
        HdriPreset.midnightOcean => const HdriLightingConfig(
            preset: HdriPreset.midnightOcean,
            zenithColor: Color(0xFF020714),
            horizonColor: Color(0xFF0D4C66),
            groundColor: Color(0xFF030B17),
            sunColor: Color(0xFF5EEAD4),
            lightDirection: Offset(0.45, -0.58),
            ambientIntensity: 0.34,
            specularIntensity: 0.92,
            shadowTint: Color(0xFF01040B),
          ),
        HdriPreset.overcastPort => const HdriLightingConfig(
            preset: HdriPreset.overcastPort,
            zenithColor: Color(0xFF4C6279),
            horizonColor: Color(0xFFCBD5E1),
            groundColor: Color(0xFF334155),
            sunColor: Color(0xFFF1F5F9),
            lightDirection: Offset(0.10, -0.78),
            ambientIntensity: 0.72,
            specularIntensity: 0.48,
            shadowTint: Color(0xFF1E293B),
          ),
        HdriPreset.studioCyan => const HdriLightingConfig(
            preset: HdriPreset.studioCyan,
            zenithColor: Color(0xFF0C1A3A),
            horizonColor: Color(0xFF22D3EE),
            groundColor: Color(0xFF0A0F24),
            sunColor: Color(0xFFE0F2FE),
            lightDirection: Offset(-0.35, -0.62),
            ambientIntensity: 0.50,
            specularIntensity: 1.10,
            shadowTint: Color(0xFF091430),
          ),
      };
}

/// Paints an equirectangular HDRI sky/horizon/ground dome with directional sun glow.
class HdriEnvironmentPainter extends CustomPainter {
  const HdriEnvironmentPainter({required this.hdri});

  final HdriLightingConfig hdri;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final skyPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        stops: const [0.0, 0.54, 0.66, 1.0],
        colors: [
          hdri.zenithColor,
          hdri.horizonColor,
          Color.lerp(hdri.horizonColor, hdri.groundColor, 0.62)!,
          hdri.groundColor,
        ],
      ).createShader(rect);
    canvas.drawRect(rect, skyPaint);

    // Directional HDR key sun lobe
    final sunPos = Offset(
      size.width * (0.5 + hdri.lightDirection.dx * 0.45),
      size.height * (0.5 + hdri.lightDirection.dy * 0.45),
    );
    final sunRadius = math.max(size.width, size.height) * 0.52;
    canvas.drawCircle(
      sunPos,
      sunRadius,
      Paint()
        ..shader = RadialGradient(
          colors: [
            hdri.sunColor.withValues(alpha: 0.62 * hdri.specularIntensity),
            hdri.sunColor.withValues(alpha: 0.16 * hdri.specularIntensity),
            Colors.transparent,
          ],
          stops: const [0.0, 0.30, 1.0],
        ).createShader(Rect.fromCircle(center: sunPos, radius: sunRadius)),
    );
  }

  @override
  bool shouldRepaint(covariant HdriEnvironmentPainter oldDelegate) =>
      oldDelegate.hdri.preset != hdri.preset;
}

// =============================================================================
// 3. VOLUMETRIC FOG & GOD-RAYS
// =============================================================================

class VolumetricFogPainter extends CustomPainter {
  const VolumetricFogPainter({
    required this.phase,
    required this.fogColor,
    required this.rayColor,
    this.density = 0.55,
    this.lightOrigin = const Offset(0.22, -0.08),
  });

  final double phase;
  final Color fogColor;
  final Color rayColor;
  final double density;
  final Offset lightOrigin;

  @override
  void paint(Canvas canvas, Size size) {
    final origin = Offset(size.width * lightOrigin.dx, size.height * lightOrigin.dy);

    // Volumetric Tyndall light shafts (god-rays)
    final rays = 5;
    for (var i = 0; i < rays; i++) {
      final spread = (i - (rays - 1) / 2) * 0.20 + math.sin(phase * math.pi * 2 + i) * 0.03;
      final baseX = size.width * (0.35 + spread);
      final halfW = size.width * (0.06 + (i % 2) * 0.03);
      final path = Path()
        ..moveTo(origin.dx, origin.dy)
        ..lineTo(baseX - halfW, size.height * 1.1)
        ..lineTo(baseX + halfW, size.height * 1.1)
        ..close();

      canvas.drawPath(
        path,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              rayColor.withValues(alpha: 0.16 * density),
              rayColor.withValues(alpha: 0.04 * density),
              Colors.transparent,
            ],
          ).createShader(Offset.zero & size),
      );
    }

    // Layered drifting volumetric fog banks
    for (var b = 0; b < 3; b++) {
      final drift = math.sin(phase * math.pi * 2 + b * 2.1) * size.width * 0.12;
      final center = Offset(
        size.width * (0.25 + b * 0.26) + drift,
        size.height * (0.62 + (b % 2) * 0.16),
      );
      final rx = size.width * (0.58 + b * 0.10);
      final ry = size.height * (0.24 + (b % 2) * 0.06);
      final oval = Rect.fromCenter(center: center, width: rx * 2, height: ry * 2);

      canvas.drawOval(
        oval,
        Paint()
          ..shader = RadialGradient(
            colors: [
              fogColor.withValues(alpha: (0.22 - b * 0.03) * density),
              fogColor.withValues(alpha: 0.05 * density),
              Colors.transparent,
            ],
            stops: const [0.0, 0.55, 1.0],
          ).createShader(oval),
      );
    }
  }

  @override
  bool shouldRepaint(covariant VolumetricFogPainter oldDelegate) =>
      oldDelegate.phase != phase ||
      oldDelegate.density != density ||
      oldDelegate.fogColor != fogColor ||
      oldDelegate.rayColor != rayColor;
}

class VolumetricFogLayer extends StatelessWidget {
  const VolumetricFogLayer({
    super.key,
    required this.phase,
    this.fogColor = const Color(0xFF99F6E4),
    this.rayColor = const Color(0xFFE0F2FE),
    this.density = 0.55,
    this.lightOrigin = const Offset(0.22, -0.08),
  });

  final double phase;
  final Color fogColor;
  final Color rayColor;
  final double density;
  final Offset lightOrigin;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: CustomPaint(
        painter: VolumetricFogPainter(
          phase: phase,
          fogColor: fogColor,
          rayColor: rayColor,
          density: density,
          lightOrigin: lightOrigin,
        ),
        size: Size.infinite,
      ),
    );
  }
}

// =============================================================================
// 4. DETERMINISTIC PARTICLE SYSTEM
// =============================================================================

enum ParticlePreset {
  luminousMotes('Motes'),
  seaSpray('Sea Spray'),
  emberSparks('Embers');

  const ParticlePreset(this.label);
  final String label;
}

class _ParticleSeed {
  const _ParticleSeed(this.x, this.y, this.radius, this.speed, this.depth, this.phaseOffset);
  final double x;
  final double y;
  final double radius;
  final double speed;
  final double depth;
  final double phaseOffset;
}

class ParticleFieldPainter extends CustomPainter {
  ParticleFieldPainter({
    required this.phase,
    required this.count,
    required this.color,
    this.preset = ParticlePreset.luminousMotes,
    this.secondaryColor,
  }) : _seeds = _buildSeeds(count);

  final double phase;
  final int count;
  final Color color;
  final Color? secondaryColor;
  final ParticlePreset preset;
  final List<_ParticleSeed> _seeds;

  static final Map<int, List<_ParticleSeed>> _cache = {};

  static List<_ParticleSeed> _buildSeeds(int count) => _cache.putIfAbsent(count, () {
        final rng = math.Random(20261227);
        return List.generate(
          count,
          (_) => _ParticleSeed(
            rng.nextDouble(),
            rng.nextDouble(),
            1.1 + rng.nextDouble() * 3.0,
            0.35 + rng.nextDouble() * 0.9,
            0.3 + rng.nextDouble() * 0.7,
            rng.nextDouble() * math.pi * 2,
          ),
        );
      });

  @override
  void paint(Canvas canvas, Size size) {
    final alt = secondaryColor ?? color;
    for (var i = 0; i < _seeds.length; i++) {
      final p = _seeds[i];
      final drift = phase * p.speed;

      double px;
      double py;
      switch (preset) {
        case ParticlePreset.luminousMotes:
          px = (p.x + drift * 0.14 + math.sin(phase * math.pi * 2 + p.phaseOffset) * 0.03) % 1.0;
          py = (p.y - drift * 0.08 + 1.0) % 1.0;
        case ParticlePreset.seaSpray:
          px = (p.x + drift * 0.36) % 1.0;
          py = (p.y + math.sin(phase * math.pi * 4 + p.phaseOffset) * 0.04 + 1.0) % 1.0;
        case ParticlePreset.emberSparks:
          px = (p.x + math.sin(phase * math.pi * 3 + p.phaseOffset) * 0.045 + 1.0) % 1.0;
          py = (p.y - drift * 0.42 + 1.0) % 1.0;
      }

      final twinkle = 0.35 + 0.65 * (0.5 + 0.5 * math.sin(phase * math.pi * 4 + p.phaseOffset));
      final alpha = (p.depth * 0.68 * twinkle).clamp(0.0, 1.0);
      final tint = i.isEven ? color : alt;
      final center = Offset(px * size.width, py * size.height);
      final r = p.radius * (0.65 + p.depth * 0.6);

      // Soft outer bloom halo
      canvas.drawCircle(
        center,
        r * 2.4,
        Paint()..color = tint.withValues(alpha: alpha * 0.22),
      );
      // Crisp particle core
      canvas.drawCircle(
        center,
        r,
        Paint()..color = Color.lerp(tint, Colors.white, 0.45)!.withValues(alpha: alpha),
      );
    }
  }

  @override
  bool shouldRepaint(covariant ParticleFieldPainter oldDelegate) =>
      oldDelegate.phase != phase ||
      oldDelegate.count != count ||
      oldDelegate.preset != preset ||
      oldDelegate.color != color;
}

class ParticleSystemLayer extends StatelessWidget {
  const ParticleSystemLayer({
    super.key,
    required this.phase,
    this.count = 44,
    this.color = const Color(0xFF5EEAD4),
    this.secondaryColor = const Color(0xFFFBBF24),
    this.preset = ParticlePreset.luminousMotes,
  });

  final double phase;
  final int count;
  final Color color;
  final Color? secondaryColor;
  final ParticlePreset preset;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: CustomPaint(
        painter: ParticleFieldPainter(
          phase: phase,
          count: count,
          color: color,
          secondaryColor: secondaryColor,
          preset: preset,
        ),
        size: Size.infinite,
      ),
    );
  }
}

// =============================================================================
// 5. PLANAR REFLECTION (wet-deck / calm-water mirror plane)
// =============================================================================

/// Renders [child] above a vertically flipped, blur-softened, alpha-faded
/// planar reflection simulating a glossy harbor floor or calm ocean surface.
class PlanarReflection extends StatelessWidget {
  const PlanarReflection({
    super.key,
    required this.child,
    this.reflectionHeightFactor = 0.48,
    this.opacity = 0.42,
    this.blurSigma = 2.6,
    this.gap = 3.0,
    this.enabled = true,
  });

  final Widget child;
  final double reflectionHeightFactor;
  final double opacity;
  final double blurSigma;
  final double gap;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    if (!enabled) return child;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        child,
        SizedBox(height: gap),
        ExcludeSemantics(
          child: IgnorePointer(
            child: ClipRect(
              child: Align(
                alignment: Alignment.topCenter,
                heightFactor: reflectionHeightFactor,
                child: Opacity(
                  opacity: opacity,
                  child: ShaderMask(
                    blendMode: BlendMode.dstIn,
                    shaderCallback: (bounds) => const LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0xD9FFFFFF), Color(0x40FFFFFF), Color(0x00FFFFFF)],
                      stops: [0.0, 0.45, 1.0],
                    ).createShader(bounds),
                    child: ImageFiltered(
                      imageFilter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma * 1.4),
                      child: Transform(
                        alignment: Alignment.center,
                        transform: Matrix4.diagonal3Values(1.0, -1.0, 1.0),
                        child: child,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// =============================================================================
// 6. MULTI-PASS SOFT SHADOWS (Contact AO + Penumbra + Sky Bounce)
// =============================================================================

/// Physically-motivated 3-layer soft shadow reacting to [hdri.lightDirection].
class SoftShadowBox extends StatelessWidget {
  const SoftShadowBox({
    super.key,
    required this.child,
    required this.hdri,
    this.borderRadius = const BorderRadius.all(Radius.circular(24)),
    this.elevation = 1.0,
    this.enabled = true,
  });

  final Widget child;
  final HdriLightingConfig hdri;
  final BorderRadius borderRadius;
  final double elevation;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    if (!enabled) return child;
    // Shadow falls opposite to the light direction.
    final dx = -hdri.lightDirection.dx * 16.0 * elevation;
    final dy = (-hdri.lightDirection.dy * 18.0 + 6.0) * elevation;

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: borderRadius,
        boxShadow: [
          // Pass 1: tight contact ambient occlusion
          BoxShadow(
            color: hdri.shadowTint.withValues(alpha: 0.42),
            blurRadius: 8 * elevation,
            spreadRadius: -2,
            offset: Offset(dx * 0.2, dy * 0.35),
          ),
          // Pass 2: soft mid penumbra
          BoxShadow(
            color: hdri.shadowTint.withValues(alpha: 0.28),
            blurRadius: 28 * elevation,
            spreadRadius: -4,
            offset: Offset(dx * 0.75, dy * 0.9),
          ),
          // Pass 3: wide atmospheric bounce shadow tinted by horizon
          BoxShadow(
            color: Color.lerp(hdri.shadowTint, hdri.horizonColor, 0.28)!
                .withValues(alpha: 0.24),
            blurRadius: 52 * elevation,
            spreadRadius: -8,
            offset: Offset(dx * 1.15, dy * 1.25),
          ),
        ],
      ),
      child: child,
    );
  }
}

// =============================================================================
// 7. PBR MATERIALS (Albedo, Metallic, Roughness, Clearcoat, Fresnel Schlick)
// =============================================================================

class PbrMaterialSpec {
  const PbrMaterialSpec({
    required this.name,
    required this.baseColor,
    required this.metallic,
    required this.roughness,
    this.clearcoat = 0.0,
    this.brushedGrain = false,
  });

  final String name;
  final Color baseColor;

  /// 0.0 = dielectric (paint/plastic), 1.0 = bare metal.
  final double metallic;

  /// 0.05 = mirror smooth, 1.0 = matte chalk.
  final double roughness;

  /// 0.0..1.0 glossy clear lacquer layer.
  final double clearcoat;
  final bool brushedGrain;

  static const brushedSteel = PbrMaterialSpec(
    name: 'Brushed Steel',
    baseColor: Color(0xFFB8C4D4),
    metallic: 0.94,
    roughness: 0.28,
    clearcoat: 0.15,
    brushedGrain: true,
  );

  static const maritimeTeal = PbrMaterialSpec(
    name: 'Maritime Teal',
    baseColor: Color(0xFF0E9F9A),
    metallic: 0.35,
    roughness: 0.24,
    clearcoat: 0.85,
  );

  static const anodizedGold = PbrMaterialSpec(
    name: 'Anodized Gold',
    baseColor: Color(0xFFE5A93C),
    metallic: 0.92,
    roughness: 0.22,
    clearcoat: 0.35,
    brushedGrain: true,
  );

  static const matteCargo = PbrMaterialSpec(
    name: 'Matte Cargo',
    baseColor: Color(0xFF2B4C7E),
    metallic: 0.08,
    roughness: 0.82,
    clearcoat: 0.0,
  );

  static const presets = [
    brushedSteel,
    maritimeTeal,
    anodizedGold,
    matteCargo,
  ];
}

/// Paints a physically-based material surface driven by [material] and [hdri]:
/// Lambertian diffuse, HDRI horizon reflection band, GGX specular lobe,
/// Schlick Fresnel grazing rim, optional brushed grain, and clearcoat glint.
class PbrMaterialPainter extends CustomPainter {
  const PbrMaterialPainter({
    required this.material,
    required this.hdri,
    this.borderRadius = 24.0,
    this.isSphere = false,
  });

  final PbrMaterialSpec material;
  final HdriLightingConfig hdri;
  final double borderRadius;
  final bool isSphere;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rrect = isSphere
        ? RRect.fromRectAndRadius(rect, Radius.circular(math.min(size.width, size.height) / 2))
        : RRect.fromRectAndRadius(rect, Radius.circular(borderRadius));

    canvas.save();
    canvas.clipRRect(rrect);

    final m = material.metallic.clamp(0.0, 1.0);
    final r = material.roughness.clamp(0.05, 1.0);
    final albedo = material.baseColor;

    // 1. Base diffuse (dielectric receives Lambertian diffuse; metals darken base)
    final diffuseColor = Color.lerp(
      albedo,
      Color.lerp(albedo, hdri.groundColor, 0.45)!,
      m * 0.45,
    )!;
    final lightAlign = Alignment(hdri.lightDirection.dx, hdri.lightDirection.dy);
    final oppAlign = Alignment(-hdri.lightDirection.dx, -hdri.lightDirection.dy);

    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: lightAlign,
          end: oppAlign,
          colors: [
            Color.lerp(diffuseColor, hdri.sunColor, 0.25 * (1.0 - r * 0.5) * hdri.ambientIntensity + 0.08)!,
            diffuseColor,
            Color.lerp(diffuseColor, hdri.shadowTint, 0.52)!,
          ],
        ).createShader(rect),
    );

    // 2. HDRI environment reflection band (stronger for metallic / smooth surfaces)
    final reflStrength = (0.14 + m * 0.68) * (1.0 - r * 0.65);
    canvas.drawRect(
      rect,
      Paint()
        ..blendMode = BlendMode.screen
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: const [0.0, 0.44, 0.52, 1.0],
          colors: [
            hdri.zenithColor.withValues(alpha: reflStrength * 0.4),
            hdri.horizonColor.withValues(alpha: reflStrength * 0.78),
            hdri.groundColor.withValues(alpha: reflStrength * 0.15),
            hdri.horizonColor.withValues(alpha: reflStrength * 0.25),
          ],
        ).createShader(rect),
    );

    // 3. Brushed anisotropic metal grain
    if (material.brushedGrain) {
      final grainPaint = Paint()
        ..strokeWidth = 0.8
        ..color = Colors.white.withValues(alpha: 0.055 * m);
      for (double y = 0; y < size.height; y += 3.5) {
        canvas.drawLine(Offset(0, y), Offset(size.width, y), grainPaint);
      }
    }

    // 4. GGX-inspired specular highlight lobe
    final specCenter = Offset(
      size.width * (0.5 + hdri.lightDirection.dx * 0.36),
      size.height * (0.5 + hdri.lightDirection.dy * 0.36),
    );
    final lobeRadius = math.max(size.width, size.height) * (0.18 + r * 0.58);
    final f0Color = Color.lerp(Colors.white, albedo, m)!;
    final specAlpha = ((1.0 - r * 0.78) * (0.35 + m * 0.52) * hdri.specularIntensity).clamp(0.0, 0.92);

    canvas.drawCircle(
      specCenter,
      lobeRadius,
      Paint()
        ..blendMode = BlendMode.screen
        ..shader = RadialGradient(
          colors: [
            f0Color.withValues(alpha: specAlpha),
            f0Color.withValues(alpha: specAlpha * 0.28),
            Colors.transparent,
          ],
          stops: const [0.0, 0.35, 1.0],
        ).createShader(Rect.fromCircle(center: specCenter, radius: lobeRadius)),
    );

    // 5. Clearcoat sharp secondary glint
    if (material.clearcoat > 0.02) {
      final ccRadius = math.max(size.width, size.height) * 0.26;
      canvas.drawCircle(
        specCenter,
        ccRadius,
        Paint()
          ..blendMode = BlendMode.screen
          ..shader = RadialGradient(
            colors: [
              Colors.white.withValues(alpha: 0.52 * material.clearcoat * hdri.specularIntensity),
              Colors.transparent,
            ],
          ).createShader(Rect.fromCircle(center: specCenter, radius: ccRadius)),
      );
    }

    // 6. Schlick Fresnel grazing-angle rim stroke
    final fresnelAlpha = (0.28 + (1.0 - r) * 0.44) * (0.5 + m * 0.5);
    canvas.drawRRect(
      rrect.deflate(0.8),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = isSphere ? 2.2 : 1.5
        ..shader = LinearGradient(
          begin: lightAlign,
          end: oppAlign,
          colors: [
            Color.lerp(hdri.sunColor, Colors.white, 0.5)!.withValues(alpha: fresnelAlpha),
            Colors.transparent,
            hdri.horizonColor.withValues(alpha: fresnelAlpha * 0.55),
          ],
        ).createShader(rect),
    );

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant PbrMaterialPainter oldDelegate) =>
      oldDelegate.material.baseColor != material.baseColor ||
      oldDelegate.material.metallic != material.metallic ||
      oldDelegate.material.roughness != material.roughness ||
      oldDelegate.material.clearcoat != material.clearcoat ||
      oldDelegate.material.brushedGrain != material.brushedGrain ||
      oldDelegate.hdri.preset != hdri.preset ||
      oldDelegate.isSphere != isSphere;
}

class PbrSurface extends StatelessWidget {
  const PbrSurface({
    super.key,
    required this.material,
    required this.hdri,
    this.child,
    this.borderRadius = 24.0,
    this.isSphere = false,
    this.width,
    this.height,
    this.padding,
  });

  final PbrMaterialSpec material;
  final HdriLightingConfig hdri;
  final Widget? child;
  final double borderRadius;
  final bool isSphere;
  final double? width;
  final double? height;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      height: height,
      child: CustomPaint(
        painter: PbrMaterialPainter(
          material: material,
          hdri: hdri,
          borderRadius: borderRadius,
          isSphere: isSphere,
        ),
        child: child == null
            ? null
            : Padding(padding: padding ?? EdgeInsets.zero, child: child),
      ),
    );
  }
}
