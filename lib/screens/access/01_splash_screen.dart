import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../../widgets/glass/glass.dart';
import '../../widgets/theme_toggle_button.dart';
import '../../widgets/tradelink_brand_logo.dart';
import '../../widgets/visual_fx/cinematic_fx.dart';
import '02_account_type_screen.dart';

/// Executive enterprise splash screen with animated maritime route meridians,
/// orbital emblem halo, staggered brand typography, and tapered boot progress.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  Timer? _navTimer;

  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  )..forward();

  late final Animation<double> _emblemFade = CurvedAnimation(
    parent: _controller,
    curve: const Interval(0.0, 0.45, curve: Curves.easeOut),
  );

  late final Animation<double> _emblemScale = CurvedAnimation(
    parent: _controller,
    curve: const Interval(0.0, 0.55, curve: Curves.easeOutBack),
  );

  late final Animation<double> _wordmarkFade = CurvedAnimation(
    parent: _controller,
    curve: const Interval(0.22, 0.65, curve: Curves.easeOutCubic),
  );

  late final Animation<double> _taglineFade = CurvedAnimation(
    parent: _controller,
    curve: const Interval(0.40, 0.80, curve: Curves.easeOutCubic),
  );

  late final Animation<double> _progress = CurvedAnimation(
    parent: _controller,
    curve: const Interval(0.08, 1.0, curve: Curves.easeInOutCubic),
  );

  @override
  void initState() {
    super.initState();
    _navTimer = Timer(const Duration(milliseconds: 1900), _openNextScreen);
  }

  void _openNextScreen() {
    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      PageRouteBuilder(
        pageBuilder: (_, _, _) => const AccountTypeScreen(),
        transitionsBuilder: (_, animation, _, child) => FadeTransition(
          opacity: CurvedAnimation(parent: animation, curve: Curves.easeOut),
          child: child,
        ),
        transitionDuration: const Duration(milliseconds: 420),
      ),
    );
  }

  @override
  void dispose() {
    _navTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  String _statusLabel(double value) {
    if (value < 0.38) return 'Initializing secure workspace…';
    if (value < 0.78) return 'Connecting trade modules…';
    return 'Ready';
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Glass.dark(context);
    final disableMotion = MediaQuery.disableAnimationsOf(context);
    const teal = AppColors.tradeTeal;
    final navy = isDark ? Colors.white : AppColors.deepNavy;
    final muted = Glass.muted(context);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // 1. Subtle architectural trade-network meridian backdrop
          AnimatedBuilder(
            animation: _controller,
            builder: (context, _) => CustomPaint(
              painter: _TradeGridBackdropPainter(
                isDark: isDark,
                progress: disableMotion ? 1.0 : _controller.value,
              ),
            ),
          ),

          // 2. Vivid centered radial aurora spotlight behind the emblem
          Center(
            child: IgnorePointer(
              child: Container(
                width: 460,
                height: 460,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      const Color(0xFF00E5D4).withValues(alpha: isDark ? 0.24 : 0.18),
                      (isDark ? const Color(0xFF4F46E5) : const Color(0xFF38BDF8))
                          .withValues(alpha: isDark ? 0.14 : 0.09),
                      Colors.transparent,
                    ],
                    stops: const [0.0, 0.42, 1.0],
                  ),
                ),
              ),
            ),
          ),

          // 3. Foreground content
          SafeArea(
            child: Column(
              children: [
                // Top utility bar
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 16, 0),
                  child: Row(
                    children: [
                      Container(
                        width: 7,
                        height: 7,
                        decoration: const BoxDecoration(
                          color: teal,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'GLOBAL TRADE OS',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.8,
                            color: muted.withValues(alpha: 0.85),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      const ThemeToggleButton(),
                    ],
                  ),
                ),

                // Center hero lockup
                Expanded(
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 28),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          // Emblem with sleek orbital halo ring
                          FadeTransition(
                            opacity: disableMotion
                                ? const AlwaysStoppedAnimation(1.0)
                                : _emblemFade,
                            child: ScaleTransition(
                              scale: disableMotion
                                  ? const AlwaysStoppedAnimation(1.0)
                                  : Tween<double>(begin: 0.86, end: 1.0)
                                      .animate(_emblemScale),
                              child: SizedBox(
                                width: 148,
                                height: 148,
                                child: Stack(
                                  alignment: Alignment.center,
                                  children: [
                                    // Precision orbital ring
                                    AnimatedBuilder(
                                      animation: _controller,
                                      builder: (context, _) => Transform.rotate(
                                        angle: disableMotion
                                            ? 0.0
                                            : _controller.value * math.pi * 0.45,
                                        child: CustomPaint(
                                          size: const Size(148, 148),
                                          painter: _OrbitalRingPainter(
                                            isDark: isDark,
                                          ),
                                        ),
                                      ),
                                    ),
                                    // Elevated PBR + Soft Shadow emblem core with glossy deck reflection
                                    Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        SoftShadowBox(
                                          hdri: HdriLightingConfig.of(
                                            isDark ? HdriPreset.studioCyan : HdriPreset.overcastPort,
                                          ),
                                          borderRadius: BorderRadius.circular(28),
                                          elevation: 1.0,
                                          child: PbrSurface(
                                            material: isDark
                                                ? PbrMaterialSpec.maritimeTeal
                                                : PbrMaterialSpec.brushedSteel,
                                            hdri: HdriLightingConfig.of(
                                              isDark ? HdriPreset.studioCyan : HdriPreset.overcastPort,
                                            ),
                                            borderRadius: 28,
                                            padding: const EdgeInsets.all(6),
                                            child: const TradeLinkLogo(size: 88),
                                          ),
                                        ),
                                        const SizedBox(height: 3),
                                        IgnorePointer(
                                          child: Container(
                                            width: 96,
                                            height: 18,
                                            decoration: BoxDecoration(
                                              borderRadius: BorderRadius.circular(14),
                                              gradient: LinearGradient(
                                                begin: Alignment.topCenter,
                                                end: Alignment.bottomCenter,
                                                colors: [
                                                  teal.withValues(alpha: isDark ? 0.34 : 0.22),
                                                  teal.withValues(alpha: 0.0),
                                                ],
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 26),

                          // Wordmark with crisp gradient accent
                          AnimatedBuilder(
                            animation: _wordmarkFade,
                            builder: (context, child) {
                              final t = disableMotion ? 1.0 : _wordmarkFade.value;
                              return Opacity(
                                opacity: t,
                                child: Transform.translate(
                                  offset: Offset(0, (1 - t) * 14),
                                  child: child,
                                ),
                              );
                            },
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.baseline,
                                textBaseline: TextBaseline.alphabetic,
                                children: [
                                  Text(
                                    'Trade',
                                    style: TextStyle(
                                      fontSize: 39,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: -1.3,
                                      color: navy,
                                    ),
                                  ),
                                  ShaderMask(
                                    shaderCallback: (bounds) => const LinearGradient(
                                      colors: [Color(0xFF13A89E), Color(0xFF0EA5E9)],
                                      begin: Alignment.topLeft,
                                      end: Alignment.bottomRight,
                                    ).createShader(bounds),
                                    child: const Text(
                                      'Link',
                                      style: TextStyle(
                                        fontSize: 39,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: -1.3,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),

                          // Tagline & subtle capability strip
                          AnimatedBuilder(
                            animation: _taglineFade,
                            builder: (context, child) {
                              final t = disableMotion ? 1.0 : _taglineFade.value;
                              return Opacity(
                                opacity: t,
                                child: Transform.translate(
                                  offset: Offset(0, (1 - t) * 10),
                                  child: child,
                                ),
                              );
                            },
                            child: Column(
                              children: [
                                Text(
                                  'Import Export Commission Agent Platform',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w500,
                                    letterSpacing: 0.15,
                                    color: muted,
                                  ),
                                ),
                                const SizedBox(height: 18),
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      _CapabilityTag('DEALS', muted),
                                      _DotDivider(muted),
                                      _CapabilityTag('LOGISTICS', muted),
                                      _DotDivider(muted),
                                      _CapabilityTag('COMPLIANCE', muted),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                // Bottom tapered loading bar + micro status + version footer
                Padding(
                  padding: const EdgeInsets.fromLTRB(32, 0, 32, 28),
                  child: AnimatedBuilder(
                    animation: _progress,
                    builder: (context, _) {
                      final p = disableMotion ? 1.0 : _progress.value;
                      return Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(
                            width: 196,
                            height: 3.5,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(4),
                                color: isDark
                                    ? Colors.white.withValues(alpha: 0.10)
                                    : AppColors.deepNavy.withValues(alpha: 0.10),
                              ),
                              child: Align(
                                alignment: Alignment.centerLeft,
                                child: FractionallySizedBox(
                                  widthFactor: p.clamp(0.03, 1.0),
                                  child: DecoratedBox(
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(4),
                                      gradient: const LinearGradient(
                                        colors: [
                                          Color(0xFF0E8C84),
                                          Color(0xFF13A89E),
                                          Color(0xFF38BDF8),
                                        ],
                                      ),
                                      boxShadow: [
                                        BoxShadow(
                                          color: teal.withValues(alpha: 0.45),
                                          blurRadius: 8,
                                        ),
                                      ],
                                    ),
                                    child: const SizedBox.expand(),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            _statusLabel(p),
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: muted.withValues(alpha: 0.85),
                            ),
                          ),
                          const SizedBox(height: 14),
                          Text(
                            'v1.0.0  ·  End-to-End Encrypted Workspace',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w500,
                              letterSpacing: 0.4,
                              color: muted.withValues(alpha: 0.55),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CapabilityTag extends StatelessWidget {
  const _CapabilityTag(this.label, this.color);

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Text(
      label,
      style: TextStyle(
        fontSize: 10.5,
        fontWeight: FontWeight.w700,
        letterSpacing: 1.5,
        color: color.withValues(alpha: 0.72),
      ),
    );
  }
}

class _DotDivider extends StatelessWidget {
  const _DotDivider(this.color);

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      child: Container(
        width: 3,
        height: 3,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: AppColors.tradeTeal.withValues(alpha: 0.7),
        ),
      ),
    );
  }
}

/// Precision dual-arc orbital ring surrounding the emblem.
class _OrbitalRingPainter extends CustomPainter {
  const _OrbitalRingPainter({required this.isDark});

  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final outerRadius = size.width / 2 - 2;
    final innerRadius = outerRadius - 8;

    // Hairline complete ring
    canvas.drawCircle(
      center,
      outerRadius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0
        ..color = (isDark ? Colors.white : AppColors.deepNavy)
            .withValues(alpha: isDark ? 0.10 : 0.08),
    );

    // Primary teal arc
    final rect = Rect.fromCircle(center: center, radius: outerRadius);
    canvas.drawArc(
      rect,
      -math.pi / 3,
      math.pi * 0.62,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0
        ..strokeCap = StrokeCap.round
        ..color = AppColors.tradeTeal.withValues(alpha: isDark ? 0.78 : 0.68),
    );

    // Secondary gold trade-accent arc opposite the teal arc
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: innerRadius),
      math.pi * 0.72,
      math.pi * 0.42,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..strokeCap = StrokeCap.round
        ..color = AppColors.gold.withValues(alpha: isDark ? 0.65 : 0.72),
    );

    // Small orbit node dot
    final nodeAngle = -math.pi / 3 + math.pi * 0.62;
    final nodePos = Offset(
      center.dx + outerRadius * math.cos(nodeAngle),
      center.dy + outerRadius * math.sin(nodeAngle),
    );
    canvas.drawCircle(
      nodePos,
      3.5,
      Paint()..color = AppColors.tradeTeal,
    );
  }

  @override
  bool shouldRepaint(covariant _OrbitalRingPainter oldDelegate) =>
      oldDelegate.isDark != isDark;
}

/// Subtle global meridian arcs & port-route nodes evoking international logistics.
class _TradeGridBackdropPainter extends CustomPainter {
  const _TradeGridBackdropPainter({
    required this.isDark,
    required this.progress,
  });

  final bool isDark;
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height * 0.46);
    final lineColor = (isDark ? Colors.white : AppColors.deepNavy)
        .withValues(alpha: isDark ? 0.045 : 0.04);

    final ringPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0
      ..color = lineColor;

    // Concentric subtle radar/globe circles
    final base = math.min(size.width, size.height);
    for (final factor in [0.34, 0.56, 0.80, 1.08]) {
      canvas.drawCircle(center, base * factor * 0.5, ringPaint);
    }

    // Sweeping shipping-lane Bezier arcs
    final routePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0
      ..color = AppColors.tradeTeal.withValues(alpha: isDark ? 0.14 : 0.10);

    final path1 = Path()
      ..moveTo(-size.width * 0.1, size.height * 0.30)
      ..quadraticBezierTo(
        size.width * 0.42,
        size.height * 0.12,
        size.width * 1.08,
        size.height * 0.38,
      );
    final path2 = Path()
      ..moveTo(-size.width * 0.08, size.height * 0.72)
      ..quadraticBezierTo(
        size.width * 0.58,
        size.height * 0.84,
        size.width * 1.08,
        size.height * 0.54,
      );

    canvas.drawPath(path1, routePaint);
    canvas.drawPath(path2, routePaint);

    // Subtle pulsing port dots along the frame
    final pulse = 0.45 + 0.55 * math.sin(progress * math.pi * 2);
    final dotPaint = Paint()
      ..color = AppColors.tradeTeal.withValues(alpha: (isDark ? 0.40 : 0.30) * pulse);
    for (final pt in [
      Offset(size.width * 0.18, size.height * 0.25),
      Offset(size.width * 0.84, size.height * 0.31),
      Offset(size.width * 0.24, size.height * 0.74),
      Offset(size.width * 0.78, size.height * 0.67),
    ]) {
      canvas.drawCircle(pt, 2.5, dotPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _TradeGridBackdropPainter oldDelegate) =>
      oldDelegate.isDark != isDark || oldDelegate.progress != progress;
}
