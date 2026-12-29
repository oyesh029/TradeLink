import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../../widgets/glass/glass.dart';
import '../../widgets/layout/responsive_layout.dart';
import '../../widgets/tradelink_brand_logo.dart';
import '../../widgets/visual_fx/cinematic_fx.dart';

/// Interactive real-time graphics & lighting sandbox demonstrating all 7
/// pure-Dart rendering effects:
///   1. Color Grading   2. Particle System   3. Volumetric Fog
///   4. Planar Reflection   5. HDRI Lighting   6. Soft Shadows   7. PBR Materials
class VisualShowcaseStudioScreen extends StatefulWidget {
  const VisualShowcaseStudioScreen({super.key});

  @override
  State<VisualShowcaseStudioScreen> createState() =>
      _VisualShowcaseStudioScreenState();
}

class _VisualShowcaseStudioScreenState extends State<VisualShowcaseStudioScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _phase = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 10),
  );

  bool _playing = false;
  bool _enableFog = true;
  bool _enableParticles = true;
  bool _enableReflection = true;
  bool _enableShadows = true;
  bool _enableGrading = true;

  ColorGradePreset _grade = ColorGradePreset.tealAndGold;
  HdriPreset _hdriPreset = HdriPreset.goldenHour;
  ParticlePreset _particlePreset = ParticlePreset.luminousMotes;
  PbrMaterialSpec _material = PbrMaterialSpec.maritimeTeal;

  double _metallic = PbrMaterialSpec.maritimeTeal.metallic;
  double _roughness = PbrMaterialSpec.maritimeTeal.roughness;
  double _clearcoat = PbrMaterialSpec.maritimeTeal.clearcoat;

  @override
  void dispose() {
    _phase.dispose();
    super.dispose();
  }

  void _togglePlay() {
    setState(() {
      _playing = !_playing;
      if (_playing) {
        _phase.repeat();
      } else {
        _phase.stop();
      }
    });
  }

  void _applyMaterialPreset(PbrMaterialSpec spec) {
    setState(() {
      _material = spec;
      _metallic = spec.metallic;
      _roughness = spec.roughness;
      _clearcoat = spec.clearcoat;
    });
  }

  @override
  Widget build(BuildContext context) {
    final hdri = HdriLightingConfig.of(_hdriPreset);
    final activeMaterial = PbrMaterialSpec(
      name: _material.name,
      baseColor: _material.baseColor,
      metallic: _metallic,
      roughness: _roughness,
      clearcoat: _clearcoat,
      brushedGrain: _material.brushedGrain,
    );
    final isWide = MediaQuery.sizeOf(context).width >= 920;

    final viewport = AnimatedBuilder(
      animation: _phase,
      builder: (context, _) {
        final t = _phase.value;
        return ColorGradingOverlay(
          enabled: _enableGrading,
          preset: _grade,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(28),
            child: SizedBox(
              height: isWide ? 470 : 340,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  // 5. HDRI Environment Dome
                  CustomPaint(painter: HdriEnvironmentPainter(hdri: hdri)),

                  // 3. Volumetric Fog & God-Rays
                  if (_enableFog)
                    VolumetricFogLayer(
                      phase: t,
                      fogColor: hdri.horizonColor,
                      rayColor: hdri.sunColor,
                      lightOrigin: Offset(
                        0.5 + hdri.lightDirection.dx * 0.45,
                        (0.2 + hdri.lightDirection.dy * 0.2).clamp(-0.1, 0.35),
                      ),
                    ),

                  // 2. Particle System
                  if (_enableParticles)
                    ParticleSystemLayer(
                      phase: t,
                      count: 48,
                      preset: _particlePreset,
                      color: hdri.sunColor,
                      secondaryColor: AppColors.tradeTeal,
                    ),

                  // Wet harbor horizon deck line
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    height: isWide ? 150 : 108,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            hdri.groundColor.withValues(alpha: 0.48),
                            hdri.groundColor.withValues(alpha: 0.88),
                          ],
                        ),
                        border: Border(
                          top: BorderSide(
                            color: hdri.horizonColor.withValues(alpha: 0.38),
                            width: 1.0,
                          ),
                        ),
                      ),
                    ),
                  ),

                  // 4. Planar Reflection + 6. Soft Shadows + 7. PBR Material Hero Objects
                  Center(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 16),
                      child: PlanarReflection(
                        enabled: _enableReflection,
                        opacity: 0.46,
                        blurSigma: 2.4,
                        reflectionHeightFactor: 0.50,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            // PBR Sphere specimen
                            SoftShadowBox(
                              enabled: _enableShadows,
                              hdri: hdri,
                              borderRadius: BorderRadius.circular(80),
                              elevation: 1.25,
                              child: PbrSurface(
                                material: activeMaterial,
                                hdri: hdri,
                                isSphere: true,
                                width: isWide ? 132 : 96,
                                height: isWide ? 132 : 96,
                              ),
                            ),
                            SizedBox(width: isWide ? 28 : 16),
                            // PBR Shipping Container / Emblem Monolith
                            SoftShadowBox(
                              enabled: _enableShadows,
                              hdri: hdri,
                              borderRadius: BorderRadius.circular(24),
                              elevation: 1.15,
                              child: PbrSurface(
                                material: activeMaterial,
                                hdri: hdri,
                                width: isWide ? 206 : 152,
                                height: isWide ? 128 : 96,
                                padding: const EdgeInsets.all(14),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    const Row(
                                      children: [
                                        TradeLinkLogo(size: 24),
                                        SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            'TLK-40HC',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w800,
                                              letterSpacing: 1.2,
                                              color: Colors.white,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    Text(
                                      activeMaterial.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w900,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                  // HUD Badge
                  Positioned(
                    top: 14,
                    left: 14,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.45),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
                      ),
                      child: Text(
                        '${_hdriPreset.label} · ${_grade.label}',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );

    final controls = GlassCard(
      radius: 26,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionLabel('Color Grading'),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final p in ColorGradePreset.values)
                ChoiceChip(
                  label: Text(p.label, style: const TextStyle(fontSize: 11.5)),
                  selected: _grade == p,
                  onSelected: (_) => setState(() => _grade = p),
                  visualDensity: VisualDensity.compact,
                ),
            ],
          ),
          const SizedBox(height: 14),
          _sectionLabel('HDRI Lighting'),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final h in HdriPreset.values)
                ChoiceChip(
                  label: Text(h.label, style: const TextStyle(fontSize: 11.5)),
                  selected: _hdriPreset == h,
                  onSelected: (_) => setState(() => _hdriPreset = h),
                  visualDensity: VisualDensity.compact,
                ),
            ],
          ),
          const SizedBox(height: 14),
          _sectionLabel('PBR Materials'),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final m in PbrMaterialSpec.presets)
                ChoiceChip(
                  label: Text(m.name, style: const TextStyle(fontSize: 11.5)),
                  selected: _material.name == m.name,
                  onSelected: (_) => _applyMaterialPreset(m),
                  visualDensity: VisualDensity.compact,
                ),
            ],
          ),
          const SizedBox(height: 10),
          _sliderRow('Metallic', _metallic, (v) => setState(() => _metallic = v)),
          _sliderRow('Roughness', _roughness, (v) => setState(() => _roughness = v), min: 0.05),
          _sliderRow('Clearcoat', _clearcoat, (v) => setState(() => _clearcoat = v)),
          const SizedBox(height: 10),
          _sectionLabel('Particle System'),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final pt in ParticlePreset.values)
                ChoiceChip(
                  label: Text(pt.label, style: const TextStyle(fontSize: 11.5)),
                  selected: _particlePreset == pt,
                  onSelected: (_) => setState(() => _particlePreset = pt),
                  visualDensity: VisualDensity.compact,
                ),
            ],
          ),
          const SizedBox(height: 14),
          _sectionLabel('Pipeline Layers'),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              FilterChip(
                label: const Text('Color Grading', style: TextStyle(fontSize: 11.5)),
                selected: _enableGrading,
                onSelected: (v) => setState(() => _enableGrading = v),
                visualDensity: VisualDensity.compact,
              ),
              FilterChip(
                label: const Text('Particles', style: TextStyle(fontSize: 11.5)),
                selected: _enableParticles,
                onSelected: (v) => setState(() => _enableParticles = v),
                visualDensity: VisualDensity.compact,
              ),
              FilterChip(
                label: const Text('Volumetric Fog', style: TextStyle(fontSize: 11.5)),
                selected: _enableFog,
                onSelected: (v) => setState(() => _enableFog = v),
                visualDensity: VisualDensity.compact,
              ),
              FilterChip(
                label: const Text('Planar Reflection', style: TextStyle(fontSize: 11.5)),
                selected: _enableReflection,
                onSelected: (v) => setState(() => _enableReflection = v),
                visualDensity: VisualDensity.compact,
              ),
              FilterChip(
                label: const Text('Soft Shadows', style: TextStyle(fontSize: 11.5)),
                selected: _enableShadows,
                onSelected: (v) => setState(() => _enableShadows = v),
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
        ],
      ),
    );

    return GlassScaffold(
      title: 'Render Studio',
      subtitle: 'PBR · HDRI · Volumetric Fog · Reflections',
      actions: [
        GlassIconButton(
          icon: _playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
          tooltip: _playing ? 'Pause simulation' : 'Animate particles & fog',
          color: AppColors.tradeTeal,
          onPressed: _togglePlay,
        ),
      ],
      body: AdaptiveContentFrame(
        maxWidth: 1180,
        child: ListView(
          padding: Glass.pagePadding,
          children: [
            if (isWide)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 12, child: viewport),
                  const SizedBox(width: 20),
                  Expanded(flex: 8, child: controls),
                ],
              )
            else ...[
              viewport,
              const SizedBox(height: 16),
              controls,
            ],
          ],
        ),
      ),
    );
  }

  Widget _sectionLabel(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(
          text.toUpperCase(),
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.2,
            color: Glass.accent(context),
          ),
        ),
      );

  Widget _sliderRow(
    String label,
    double value,
    ValueChanged<double> onChanged, {
    double min = 0.0,
  }) {
    return Row(
      children: [
        SizedBox(
          width: 78,
          child: Text(label, style: TextStyle(fontSize: 12, color: Glass.muted(context))),
        ),
        Expanded(
          child: Slider(
            value: value.clamp(min, 1.0),
            min: min,
            max: 1.0,
            activeColor: AppColors.tradeTeal,
            onChanged: onChanged,
          ),
        ),
        SizedBox(
          width: 34,
          child: Text(
            value.toStringAsFixed(2),
            textAlign: TextAlign.right,
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Glass.text(context)),
          ),
        ),
      ],
    );
  }
}
