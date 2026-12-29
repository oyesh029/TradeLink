import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../../widgets/animations/logistics_story_experience.dart';
import '../../widgets/glass/glass.dart';
import '../../widgets/visual_fx/cinematic_fx.dart';

/// Full-screen, scroll-driven (and auto-playable) 4-act cinematic trade journey:
///   01 Yard & Reach-Stacker Crane -> 02 Truck & Services -> 03 Highway -> 04 Ocean Ship
class LogisticsStoryScreen extends StatefulWidget {
  const LogisticsStoryScreen({super.key, this.initialProgress = 0.0});

  final double initialProgress;

  @override
  State<LogisticsStoryScreen> createState() => _LogisticsStoryScreenState();
}

class _LogisticsStoryScreenState extends State<LogisticsStoryScreen>
    with SingleTickerProviderStateMixin {
  static const double _scrollExtent = 3200;

  late final ScrollController _scrollController = ScrollController();
  late final AnimationController _autoPlay = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 14),
    value: widget.initialProgress,
  )..addListener(_onAutoTick);

  late double _progress = widget.initialProgress.clamp(0.0, 1.0);
  bool _playing = false;
  ColorGradePreset? _gradeOverride;

  static const _chapters = [
    ('01 Yard', 0.08),
    ('02 Freight', 0.42),
    ('03 Highway', 0.66),
    ('04 Ocean', 0.90),
  ];

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  void _onScroll() {
    if (_playing || !_scrollController.hasClients) return;
    final max = _scrollController.position.maxScrollExtent;
    if (max <= 0) return;
    setState(() {
      _progress = (_scrollController.offset / max).clamp(0.0, 1.0);
    });
  }

  void _onAutoTick() {
    if (!_playing) return;
    setState(() => _progress = _autoPlay.value);
    if (_scrollController.hasClients) {
      final target = _scrollController.position.maxScrollExtent * _autoPlay.value;
      _scrollController.jumpTo(target);
    }
    if (_autoPlay.value >= 1.0) {
      setState(() => _playing = false);
    }
  }

  void _togglePlay() {
    setState(() {
      _playing = !_playing;
      if (_playing) {
        if (_progress >= 0.99) _progress = 0.0;
        _autoPlay.value = _progress;
        _autoPlay.forward();
      } else {
        _autoPlay.stop();
      }
    });
  }

  void _jumpTo(double value) {
    _autoPlay.stop();
    setState(() {
      _playing = false;
      _progress = value.clamp(0.0, 1.0);
    });
    if (_scrollController.hasClients) {
      final target = _scrollController.position.maxScrollExtent * _progress;
      _scrollController.animateTo(
        target,
        duration: const Duration(milliseconds: 520),
        curve: Curves.easeOutCubic,
      );
    }
  }

  String _chapterTitle() {
    if (_progress < 0.28) return 'ACT 01 · CONTAINER YARD';
    if (_progress < 0.56) return 'ACT 02 · FREIGHT SERVICES';
    if (_progress < 0.78) return 'ACT 03 · HIGHWAY CORRIDOR';
    return 'ACT 04 · OCEAN VESSEL';
  }

  @override
  void dispose() {
    _autoPlay.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _cycleGrade() {
    setState(() {
      if (_gradeOverride == null) {
        _gradeOverride = ColorGradePreset.tealAndGold;
      } else {
        final values = ColorGradePreset.values;
        final next = (values.indexOf(_gradeOverride!) + 1) % values.length;
        _gradeOverride = values[next];
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final isLightAct = _progress < 0.28 || (_progress >= 0.56 && _progress < 0.78);
    final fg = isLightAct ? const Color(0xFF0B2545) : Colors.white;
    final activeGrade = _gradeOverride ??
        (isLightAct ? ColorGradePreset.arcticMaritime : ColorGradePreset.tealAndGold);

    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          // 1. Sticky full-viewport animated canvas with Color Grading, Volumetric Fog & Particles
          RepaintBoundary(
            child: ColorGradingOverlay(
              preset: activeGrade,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  CustomPaint(
                    painter: LogisticsStoryPainter(progress: _progress),
                    size: Size.infinite,
                  ),
                  VolumetricFogLayer(
                    phase: _progress,
                    density: isLightAct ? 0.38 : 0.52,
                    fogColor: isLightAct ? const Color(0xFFE0F2FE) : const Color(0xFF0D9488),
                    rayColor: isLightAct ? const Color(0xFFFFF7ED) : const Color(0xFF99F6E4),
                  ),
                  ParticleSystemLayer(
                    phase: _progress,
                    count: 36,
                    preset: _progress >= 0.72 ? ParticlePreset.seaSpray : ParticlePreset.luminousMotes,
                    color: isLightAct ? Colors.white : const Color(0xFF5EEAD4),
                    secondaryColor: const Color(0xFFFBBF24),
                  ),
                ],
              ),
            ),
          ),

          // 2. Invisible scroll driver (wheel, trackpad, or touch scroll!)
          SingleChildScrollView(
            controller: _scrollController,
            physics: const BouncingScrollPhysics(),
            child: SizedBox(height: MediaQuery.sizeOf(context).height + _scrollExtent),
          ),

          // 3. Minimal floating HUD top bar
          SafeArea(
            child: Align(
              alignment: Alignment.topCenter,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: Row(
                  children: [
                    GlassIconButton(
                      icon: Icons.arrow_back_ios_new_rounded,
                      tooltip: 'Back',
                      onPressed: () => Navigator.maybePop(context),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        _chapterTitle(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.6,
                          color: fg,
                        ),
                      ),
                    ),
                    GlassIconButton(
                      icon: Icons.palette_outlined,
                      tooltip: 'Color grade: ${activeGrade.label}',
                      color: fg,
                      size: 38,
                      onPressed: _cycleGrade,
                    ),
                    const SizedBox(width: 8),
                    FilledButton.icon(
                      onPressed: _togglePlay,
                      icon: Icon(
                        _playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                        size: 18,
                      ),
                      label: Text(_playing ? 'Pause' : 'Play'),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.tradeTeal,
                        foregroundColor: Colors.white,
                        visualDensity: VisualDensity.compact,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(24),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // 4. Floating bottom chapter pills & scrubber
          SafeArea(
            child: Align(
              alignment: Alignment.bottomCenter,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
                child: Container(
                  padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0A0F1A).withValues(alpha: 0.78),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.14),
                    ),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            for (final (label, target) in _chapters)
                              Padding(
                                padding: const EdgeInsets.only(right: 6),
                                child: ChoiceChip(
                                  label: Text(label, style: const TextStyle(fontSize: 11.5)),
                                  selected: (_progress - target).abs() < 0.15,
                                  onSelected: (_) => _jumpTo(target),
                                  visualDensity: VisualDensity.compact,
                                ),
                              ),
                          ],
                        ),
                      ),
                      SliderTheme(
                        data: SliderTheme.of(context).copyWith(
                          trackHeight: 3,
                          thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
                          activeTrackColor: AppColors.tradeTeal,
                          inactiveTrackColor: Colors.white24,
                          thumbColor: Colors.white,
                        ),
                        child: Slider(
                          value: _progress,
                          onChanged: (v) {
                            _autoPlay.stop();
                            setState(() {
                              _playing = false;
                              _progress = v;
                            });
                            if (_scrollController.hasClients) {
                              _scrollController.jumpTo(
                                _scrollController.position.maxScrollExtent * v,
                              );
                            }
                          },
                        ),
                      ),
                      Text(
                        'Scroll down, scrub, or tap Play to animate the full trade journey',
                        style: TextStyle(
                          fontSize: 10.5,
                          color: Colors.white.withValues(alpha: 0.65),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
