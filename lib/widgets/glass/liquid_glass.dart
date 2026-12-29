import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Paints a refractive Liquid Glass meniscus rim with subtle chromatic edge
/// dispersion (bright specular top-left, cool cyan refraction, and soft warm
/// bottom-right caustic bounce) plus an upper inner gloss highlight.
class LiquidGlassRimPainter extends CustomPainter {
  const LiquidGlassRimPainter({
    required this.radius,
    required this.isDark,
    this.strokeWidth = 1.25,
    this.accent,
  });

  final double radius;
  final bool isDark;
  final double strokeWidth;
  final Color? accent;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(
      rect.deflate(strokeWidth / 2),
      Radius.circular(radius.clamp(0.0, size.shortestSide / 2)),
    );

    final primary = accent ?? (isDark ? const Color(0xFF5EEAD4) : const Color(0xFF0EA5E9));
    final secondary = isDark ? const Color(0xFF818CF8) : const Color(0xFFFDE68A);

    // 1. Chromatic refractive outer meniscus border
    canvas.drawRRect(
      rrect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          stops: const [0.0, 0.28, 0.55, 0.82, 1.0],
          colors: [
            Colors.white.withValues(alpha: isDark ? 0.56 : 0.96),
            primary.withValues(alpha: isDark ? 0.34 : 0.30),
            Colors.white.withValues(alpha: isDark ? 0.08 : 0.28),
            secondary.withValues(alpha: isDark ? 0.24 : 0.22),
            Colors.white.withValues(alpha: isDark ? 0.32 : 0.72),
          ],
        ).createShader(rect),
    );

    // 2. Curved inner top specular liquid meniscus highlight
    final glossRect = Rect.fromLTWH(
      rrect.left + 8,
      rrect.top + 1.5,
      (rrect.width - 16).clamp(0.0, double.infinity),
      (rrect.height * 0.38).clamp(0.0, 26.0),
    );
    if (glossRect.width > 12 && glossRect.height > 4) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(glossRect, Radius.circular(radius)),
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Colors.white.withValues(alpha: isDark ? 0.16 : 0.42),
              Colors.white.withValues(alpha: 0.0),
            ],
          ).createShader(glossRect),
      );
    }
  }

  @override
  bool shouldRepaint(covariant LiquidGlassRimPainter oldDelegate) =>
      oldDelegate.radius != radius ||
      oldDelegate.isDark != isDark ||
      oldDelegate.strokeWidth != strokeWidth ||
      oldDelegate.accent != accent;
}

/// Optical Liquid Glass container with deep blur, multi-stop liquid tint,
/// chromatic meniscus rim highlight, and elevated floating shadows.
class LiquidGlassSurface extends StatelessWidget {
  const LiquidGlassSurface({
    super.key,
    required this.child,
    this.radius = 24.0,
    this.padding,
    this.blurSigma = 24.0,
    this.enableBlur = true,
    this.tint,
    this.strokeWidth = 1.25,
  });

  final Widget child;
  final double radius;
  final EdgeInsetsGeometry? padding;
  final double blurSigma;
  final bool enableBlur;
  final Color? tint;
  final double strokeWidth;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final br = BorderRadius.circular(radius);
    final baseTint = tint;

    final body = CustomPaint(
      foregroundPainter: LiquidGlassRimPainter(
        radius: radius,
        isDark: isDark,
        strokeWidth: strokeWidth,
        accent: baseTint,
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: br,
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            stops: const [0.0, 0.48, 1.0],
            colors: baseTint != null
                ? [
                    Color.alphaBlend(
                      baseTint.withValues(alpha: isDark ? 0.24 : 0.16),
                      (isDark ? Colors.white : Colors.white).withValues(alpha: isDark ? 0.10 : 0.72),
                    ),
                    Color.alphaBlend(
                      baseTint.withValues(alpha: isDark ? 0.12 : 0.08),
                      Colors.white.withValues(alpha: isDark ? 0.045 : 0.48),
                    ),
                    Color.alphaBlend(
                      baseTint.withValues(alpha: isDark ? 0.18 : 0.12),
                      Colors.white.withValues(alpha: isDark ? 0.075 : 0.62),
                    ),
                  ]
                : (isDark
                    ? [
                        Colors.white.withValues(alpha: 0.145),
                        Colors.white.withValues(alpha: 0.055),
                        Colors.white.withValues(alpha: 0.095),
                      ]
                    : [
                        Colors.white.withValues(alpha: 0.88),
                        Colors.white.withValues(alpha: 0.56),
                        Colors.white.withValues(alpha: 0.76),
                      ]),
          ),
        ),
        child: padding == null ? child : Padding(padding: padding!, child: child),
      ),
    );

    final clipped = enableBlur
        ? ClipRRect(
            borderRadius: br,
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
              child: body,
            ),
          )
        : ClipRRect(borderRadius: br, child: body);

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: br,
        boxShadow: [
          BoxShadow(
            color: (isDark ? Colors.black : const Color(0xFF0B2545))
                .withValues(alpha: isDark ? 0.36 : 0.10),
            blurRadius: isDark ? 28 : 24,
            offset: const Offset(0, 12),
            spreadRadius: -4,
          ),
          BoxShadow(
            color: (baseTint ?? (isDark ? const Color(0xFF00D4C4) : const Color(0xFF38BDF8)))
                .withValues(alpha: isDark ? 0.12 : 0.08),
            blurRadius: 18,
            offset: const Offset(0, 4),
            spreadRadius: -6,
          ),
        ],
      ),
      child: clipped,
    );
  }
}

/// Springy tactile press wrapper that compresses slightly like liquid glass
/// under a finger tap and triggers a subtle Android haptic tick.
class LiquidPressScale extends StatefulWidget {
  const LiquidPressScale({
    super.key,
    required this.child,
    this.onTap,
    this.haptic = true,
    this.pressedScale = 0.965,
  });

  final Widget child;
  final VoidCallback? onTap;
  final bool haptic;
  final double pressedScale;

  @override
  State<LiquidPressScale> createState() => _LiquidPressScaleState();
}

class _LiquidPressScaleState extends State<LiquidPressScale> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    if (widget.onTap == null) return widget.child;
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTapDown: (_) {
        if (widget.haptic) HapticFeedback.selectionClick();
        setState(() => _pressed = true);
      },
      onTapUp: (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      child: AnimatedScale(
        scale: _pressed ? widget.pressedScale : 1.0,
        duration: Duration(milliseconds: _pressed ? 90 : 180),
        curve: _pressed ? Curves.easeOut : Curves.easeOutBack,
        child: widget.child,
      ),
    );
  }
}
