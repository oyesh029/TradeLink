import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';

/// Pure-Dart, 60fps, 4-act scroll-driven cinematic logistics animation featuring:
///   * Sharp high-contrast edges on trucks, containers, reach-stacker trolley & airplanes
///   * Multi-pane glossy tinted windows on trucks, reach-stacker cabs, ship bridge & airplanes
///   * PBR-inspired metallic gradients, Fresnel rim highlights & soft multi-pass shadows
///   * Planar wet-apron & ocean specular reflections beneath vehicles & vessels
///   * Buttery smooth crossfade transitions across all 4 acts
///
///   Act 1 (`0.00–0.28`): Yard, reach-stacker trolley & overhead cargo airplane
///   Act 2 (`0.28–0.56`): Semi-truck with planar reflection, airplane & `SERVICES` reveal
///   Act 3 (`0.56–0.78`): Top-down highway curve with tangent-aligned truck & cargo jet
///   Act 4 (`0.78–1.00`): Deep ocean container vessel with bridge windows & callouts
class LogisticsStoryPainter extends CustomPainter {
  const LogisticsStoryPainter({required this.progress});

  /// Normalized timeline progress in `[0.0, 1.0]`.
  final double progress;

  double _seg(double start, double end) =>
      ((progress - start) / (end - start)).clamp(0.0, 1.0);

  double _ease(double t) => Curves.easeInOutCubic.transform(t.clamp(0.0, 1.0));

  double _smoothstep(double edge0, double edge1, double x) {
    final t = ((x - edge0) / (edge1 - edge0)).clamp(0.0, 1.0);
    return t * t * (3.0 - 2.0 * t);
  }

  void _paintWithOpacity(Canvas canvas, Size size, double opacity, VoidCallback draw) {
    if (opacity <= 0.005) return;
    if (opacity >= 0.995) {
      draw();
      return;
    }
    canvas.saveLayer(
      Offset.zero & size,
      Paint()..color = Colors.white.withValues(alpha: opacity.clamp(0.0, 1.0)),
    );
    draw();
    canvas.restore();
  }

  @override
  void paint(Canvas canvas, Size size) {
    // Smooth overlapping crossfade zones between acts so scrubbing & Play glide cleanly.
    const fade = 0.055;
    final a1 = 1.0 - _smoothstep(0.28 - fade, 0.28 + fade, progress);
    final a2 = _smoothstep(0.28 - fade, 0.28 + fade, progress) *
        (1.0 - _smoothstep(0.56 - fade, 0.56 + fade, progress));
    final a3 = _smoothstep(0.56 - fade, 0.56 + fade, progress) *
        (1.0 - _smoothstep(0.78 - fade, 0.78 + fade, progress));
    final a4 = _smoothstep(0.78 - fade, 0.78 + fade, progress);

    _paintWithOpacity(canvas, size, a1, () => _paintYardAndCrane(canvas, size, _seg(0.0, 0.30)));
    _paintWithOpacity(canvas, size, a2, () => _paintTruckAndServices(canvas, size, _seg(0.24, 0.58)));
    _paintWithOpacity(canvas, size, a3, () => _paintTopDownHighway(canvas, size, _seg(0.52, 0.80)));
    _paintWithOpacity(canvas, size, a4, () => _paintOceanShip(canvas, size, _seg(0.74, 1.0)));
  }

  // ===========================================================================
  // ACT 1: Container Yard, Sharp Reach-Stacker Trolley & Cargo Airplane
  // ===========================================================================
  void _paintYardAndCrane(Canvas canvas, Size size, double t) {
    final groundY = size.height * 0.76;

    // HDRI dawn sky gradient
    canvas.drawRect(
      Rect.fromLTRB(0, 0, size.width, groundY),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: [0.0, 0.55, 1.0],
          colors: [Color(0xFFDBEAFE), Color(0xFFECF3F8), Color(0xFFFEF3C7)],
        ).createShader(Rect.fromLTRB(0, 0, size.width, groundY)),
    );

    // Subtle HDRI sun bloom top-left
    final sunPos = Offset(size.width * 0.18, size.height * 0.18);
    canvas.drawCircle(
      sunPos,
      size.width * 0.28,
      Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xFFFFFFFF).withValues(alpha: 0.78),
            const Color(0xFFFDE68A).withValues(alpha: 0.26),
            Colors.transparent,
          ],
        ).createShader(Rect.fromCircle(center: sunPos, radius: size.width * 0.28)),
    );

    // Volumetric diagonal god-rays fanning across the port sky
    for (var i = 0; i < 4; i++) {
      final spread = 0.08 + i * 0.14 + math.sin(t * math.pi * 2 + i) * 0.015;
      final ray = Path()
        ..moveTo(sunPos.dx, sunPos.dy)
        ..lineTo(size.width * (spread + 0.04), groundY)
        ..lineTo(size.width * (spread + 0.18), groundY)
        ..close();
      canvas.drawPath(
        ray,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              const Color(0xFFFEF9C3).withValues(alpha: 0.10 - i * 0.016),
              Colors.transparent,
            ],
          ).createShader(Rect.fromLTRB(sunPos.dx, sunPos.dy, size.width, groundY)),
      );
    }

    // Crisp anamorphic horizontal lens-flare streak through sun core
    canvas.drawRect(
      Rect.fromCenter(center: sunPos, width: size.width * 0.62, height: 2.2),
      Paint()
        ..shader = LinearGradient(
          colors: [
            Colors.transparent,
            const Color(0xFFBAE6FD).withValues(alpha: 0.42),
            Colors.white.withValues(alpha: 0.70),
            const Color(0xFFFDE68A).withValues(alpha: 0.36),
            Colors.transparent,
          ],
        ).createShader(Rect.fromCenter(center: sunPos, width: size.width * 0.62, height: 2.2)),
    );

    // Subtle background watermark
    _drawWatermark(canvas, size, 'PORT YARD', size.height * 0.30, 0.055);

    // Drifting sunlit clouds & distant port gantry silhouettes for atmospheric depth
    _drawDriftingClouds(canvas, size, groundY * 0.56, t);
    _drawDistantGantries(canvas, size, groundY);

    // Glossy dark wet-tarmac apron
    canvas.drawRect(
      Rect.fromLTRB(0, groundY, size.width, size.height),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF0F172A), Color(0xFF070C18), Color(0xFF03060E)],
        ).createShader(Rect.fromLTRB(0, groundY, size.width, size.height)),
    );
    // Razor-sharp wet horizon edge highlight
    canvas.drawLine(
      Offset(0, groundY),
      Offset(size.width, groundY),
      Paint()
        ..color = const Color(0xFF93C5FD).withValues(alpha: 0.45)
        ..strokeWidth = 1.5,
    );

    // Overhead Cargo Freighter Airplane gliding left-to-right with windows & sharp edges
    final planeScale = (size.width / 820).clamp(0.55, 1.15);
    final planeX = size.width * (-0.12 + 1.18 * _ease(t));
    final planeY = size.height * (0.19 - 0.05 * math.sin(t * math.pi));
    _drawSideAirplane(canvas, Offset(planeX, planeY), planeScale * 0.92, t);

    final scale = (size.width / 820).clamp(0.55, 1.25);
    final cw = 96.0 * scale;
    final ch = 82.0 * scale;
    final stackX = size.width * 0.62;

    // Soft contact shadows under stacked containers
    _drawSoftShadow(canvas, Offset(stackX + cw * 0.5, groundY + 3), cw * 1.15, 11 * scale);
    _drawSoftShadow(canvas, Offset(stackX + cw * 1.5 + 6 * scale, groundY + 3), cw * 1.15, 11 * scale);

    // Planar wet-deck reflections of stationary containers
    _drawContainerReflection(canvas, Rect.fromLTWH(stackX, groundY, cw, ch * 0.55), const Color(0xFF1A3A68));
    _drawContainerReflection(
      canvas,
      Rect.fromLTWH(stackX + cw + 6 * scale, groundY, cw, ch * 0.55),
      const Color(0xFFE03E3E),
    );

    // Stationary bottom containers (navy + crimson) with crisp borders & PBR sheen
    _drawFrontContainer(
      canvas,
      Rect.fromLTWH(stackX, groundY - ch, cw, ch),
      const Color(0xFF0B2545),
      const Color(0xFF38BDF8),
    );
    _drawFrontContainer(
      canvas,
      Rect.fromLTWH(stackX + cw + 6 * scale, groundY - ch, cw, ch),
      const Color(0xFFB91C1C),
      const Color(0xFFFCA5A5),
    );

    // Animated lifted white container
    final lift = _ease(_seg(0.05, 0.25));
    final carryLeft = _ease(_seg(0.18, 0.30));
    final liftedCenter = Offset(
      stackX + cw / 2 - carryLeft * size.width * 0.22,
      (groundY - ch - ch / 2) - lift * size.height * 0.23,
    );
    final whiteRect = Rect.fromCenter(
      center: liftedCenter,
      width: cw * (1 + carryLeft * 0.68),
      height: ch * (1 - carryLeft * 0.10),
    );

    // Reach-stacker trolley on the left
    final craneX = size.width * 0.30 - carryLeft * size.width * 0.06;
    final boomTip = Offset(whiteRect.center.dx, whiteRect.top - 10 * scale);
    final boomPivot = Offset(craneX - 28 * scale, groundY - 46 * scale);

    // Soft ground shadow under reach-stacker trolley
    _drawSoftShadow(canvas, Offset(craneX + 4 * scale, groundY + 3), 182 * scale, 13 * scale);

    // Wet tarmac planar reflection of reach-stacker chassis
    _drawRectReflection(
      canvas,
      Rect.fromLTWH(craneX - 66 * scale, groundY + 2, 138 * scale, 34 * scale),
      const Color(0xFF0284C7),
    );

    // Chrome hydraulic piston with sharp edge
    final pistonBase = Offset(craneX + 18 * scale, groundY - 34 * scale);
    final pistonTop = Offset(
      boomPivot.dx + (boomTip.dx - boomPivot.dx) * 0.42,
      boomPivot.dy + (boomTip.dy - boomPivot.dy) * 0.42,
    );
    canvas.drawLine(
      pistonBase,
      pistonTop,
      Paint()
        ..color = const Color(0xFF0F172A)
        ..strokeWidth = 9 * scale
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawLine(
      pistonBase,
      pistonTop,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFFCBD5E1), Color(0xFFFFFFFF), Color(0xFF64748B)],
        ).createShader(Rect.fromPoints(pistonBase, pistonTop))
        ..strokeWidth = 5.5 * scale
        ..strokeCap = StrokeCap.round,
    );

    // Telescoping boom with razor-sharp edge highlight
    canvas.drawLine(
      boomPivot,
      boomTip,
      Paint()
        ..color = const Color(0xFF020617)
        ..strokeWidth = 17 * scale
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawLine(
      boomPivot,
      boomTip,
      Paint()
        ..color = const Color(0xFF1E293B)
        ..strokeWidth = 12.5 * scale
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawLine(
      boomPivot + Offset(0, -3 * scale),
      boomTip + Offset(0, -3 * scale),
      Paint()
        ..color = const Color(0xFF94A3B8).withValues(alpha: 0.72)
        ..strokeWidth = 2.0 * scale,
    );

    // Yellow-black hazard spreader bar with crisp border & twist locks
    final spreaderRect = Rect.fromCenter(
      center: Offset(whiteRect.center.dx, whiteRect.top - 6 * scale),
      width: whiteRect.width * 0.94,
      height: 11 * scale,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(spreaderRect, Radius.circular(2.5 * scale)),
      Paint()..color = const Color(0xFFF59E0B),
    );
    final stripePaint = Paint()
      ..color = const Color(0xFF0F172A)
      ..strokeWidth = 4 * scale;
    for (var sx = spreaderRect.left + 8 * scale; sx < spreaderRect.right; sx += 15 * scale) {
      canvas.drawLine(
        Offset(sx, spreaderRect.top + 1),
        Offset(sx - 5 * scale, spreaderRect.bottom - 1),
        stripePaint,
      );
    }
    canvas.drawRRect(
      RRect.fromRectAndRadius(spreaderRect, Radius.circular(2.5 * scale)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8 * scale
        ..color = const Color(0xFF020617),
    );

    // Blue PBR reach-stacker trolley body with razor-sharp dark outline & specular rim
    final bodyPath = Path()
      ..moveTo(craneX - 74 * scale, groundY - 22 * scale)
      ..lineTo(craneX - 74 * scale, groundY - 64 * scale)
      ..lineTo(craneX - 18 * scale, groundY - 64 * scale)
      ..lineTo(craneX + 46 * scale, groundY - 41 * scale)
      ..lineTo(craneX + 78 * scale, groundY - 35 * scale)
      ..lineTo(craneX + 78 * scale, groundY - 18 * scale)
      ..lineTo(craneX - 66 * scale, groundY - 18 * scale)
      ..close();
    canvas.drawPath(
      bodyPath,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: const [Color(0xFF38BDF8), Color(0xFF0284C7), Color(0xFF075985)],
        ).createShader(Rect.fromLTWH(craneX - 74 * scale, groundY - 66 * scale, 152 * scale, 48 * scale)),
    );
    canvas.drawPath(
      bodyPath,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0 * scale
        ..strokeJoin = StrokeJoin.round
        ..color = const Color(0xFF020617),
    );
    // Crisp specular edge highlight along upper hood
    canvas.drawLine(
      Offset(craneX - 72 * scale, groundY - 62 * scale),
      Offset(craneX - 18 * scale, groundY - 62 * scale),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.72)
        ..strokeWidth = 1.6 * scale,
    );

    // Trolley operator cab with multi-pane glossy windows & amber strobe beacon
    final cab = Rect.fromLTWH(craneX - 10 * scale, groundY - 82 * scale, 38 * scale, 38 * scale);
    canvas.drawRRect(
      RRect.fromRectAndRadius(cab, Radius.circular(5 * scale)),
      Paint()..color = const Color(0xFF0F172A),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(cab, Radius.circular(5 * scale)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8 * scale
        ..color = const Color(0xFF38BDF8).withValues(alpha: 0.65),
    );
    // Amber warning strobe on cab roof
    canvas.drawCircle(
      Offset(cab.center.dx, cab.top - 3 * scale),
      3.5 * scale,
      Paint()..color = const Color(0xFFFBBF24),
    );
    // Front & side cab windows with crisp diagonal sky reflection
    _drawGlossyWindow(
      canvas,
      Rect.fromLTWH(cab.left + 4 * scale, cab.top + 5 * scale, 14 * scale, 22 * scale),
      scale,
    );
    _drawGlossyWindow(
      canvas,
      Rect.fromLTWH(cab.left + 21 * scale, cab.top + 5 * scale, 13 * scale, 22 * scale),
      scale,
    );

    // Heavy-duty trolley wheels with rotating spokes
    final wheelRot = carryLeft * math.pi * -2.2;
    _drawWheel(canvas, Offset(craneX - 44 * scale, groundY - 19 * scale), 20 * scale, angle: wheelRot);
    _drawWheel(canvas, Offset(craneX + 48 * scale, groundY - 23 * scale), 24 * scale, angle: wheelRot);

    // Soft cast shadow beneath lifted white container
    _drawSoftShadow(
      canvas,
      Offset(whiteRect.center.dx, groundY + 4),
      whiteRect.width * (0.95 - lift * 0.25),
      9 * scale,
    );

    // Draw the lifted corrugated white container with razor-sharp edges
    _drawSideContainer(canvas, whiteRect, const Color(0xFFF8FAFC), const Color(0xFF94A3B8));
  }

  // ===========================================================================
  // ACT 2: Split-Horizon Semi-Truck (Windows + Planar Reflection) & Airplane
  // ===========================================================================
  void _paintTruckAndServices(Canvas canvas, Size size, double t) {
    final horizonY = size.height * 0.56;

    // HDRI crisp coastal sky
    canvas.drawRect(
      Rect.fromLTRB(0, 0, size.width, horizonY),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFE0F2FE), Color(0xFFF3F2EC), Color(0xFFFEF3C7)],
        ).createShader(Rect.fromLTRB(0, 0, size.width, horizonY)),
    );

    // Obsidian wet-asphalt services floor
    canvas.drawRect(
      Rect.fromLTRB(0, horizonY, size.width, size.height),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF0A1220), Color(0xFF050811), Color(0xFF020409)],
        ).createShader(Rect.fromLTRB(0, horizonY, size.width, size.height)),
    );
    canvas.drawLine(
      Offset(0, horizonY),
      Offset(size.width, horizonY),
      Paint()
        ..color = const Color(0xFF5EEAD4).withValues(alpha: 0.45)
        ..strokeWidth = 1.6,
    );

    // Giant watermark "SERVICES"
    _drawWatermark(canvas, size, 'SERVICES', horizonY * 0.48, 0.045 + 0.065 * _ease(t));

    // Drifting coastal clouds behind the cargo airplane
    _drawDriftingClouds(canvas, size, horizonY * 0.48, t + 0.35);

    // Cargo Airplane streaking smoothly overhead in Act 2
    final planeScale = (size.width / 820).clamp(0.50, 1.05);
    _drawSideAirplane(
      canvas,
      Offset(size.width * (0.10 + 0.85 * _ease(t)), horizonY * 0.24),
      planeScale * 0.82,
      t,
    );

    // Truck glides smoothly across the horizon
    final scale = (size.width / 820).clamp(0.50, 1.15);
    final truckWidth = 344.0 * scale;
    final driveX = _ease(t) * (size.width * 0.40) + size.width * 0.08;
    final truckLeft = driveX
        .clamp(12.0, math.max(12.0, size.width - truckWidth - 12))
        .toDouble();
    final truckBottom = horizonY;

    // 1. Planar wet-asphalt reflection beneath the entire semi-truck!
    canvas.save();
    canvas.translate(0, truckBottom * 2 + 2);
    canvas.scale(1.0, -0.46);
    canvas.saveLayer(
      Rect.fromLTWH(truckLeft - 10, truckBottom - 105 * scale, truckWidth + 30, 110 * scale),
      Paint()..color = Colors.white.withValues(alpha: 0.22),
    );
    _drawSemiTruckGeometry(canvas, truckLeft, truckBottom, scale, t, isReflection: true);
    canvas.restore();
    canvas.restore();

    // Fade mask overlay over reflection so it melts cleanly into the dark tarmac
    canvas.drawRect(
      Rect.fromLTWH(truckLeft - 16, truckBottom + 1, truckWidth + 44, 52 * scale),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.transparent,
            const Color(0xFF050811).withValues(alpha: 0.92),
          ],
        ).createShader(Rect.fromLTWH(truckLeft - 16, truckBottom + 1, truckWidth + 44, 52 * scale)),
    );

    // 2. Multi-pass soft shadow along asphalt line
    _drawSoftShadow(canvas, Offset(truckLeft + truckWidth * 0.50, truckBottom + 2), truckWidth * 0.98, 12 * scale);

    // 3. Draw razor-sharp semi-truck with tinted windshield + side cab window!
    _drawSemiTruckGeometry(canvas, truckLeft, truckBottom, scale, t, isReflection: false);

    // Service blocks below horizon
    final cardsT = _ease(((t - 0.12) / 0.68).clamp(0.0, 1.0));
    if (cardsT > 0) {
      final services = [
        ('AIR FREIGHT', 'Express global air cargo', const Color(0xFF38BDF8)),
        ('OCEAN FREIGHT', 'FCL, LCL & breakbulk', AppColors.tradeTeal),
        ('CUSTOMS', 'HS coding & clearance', AppColors.gold),
      ];
      final colW = (size.width - 64) / 3;
      for (var i = 0; i < services.length; i++) {
        final itemT = ((cardsT - i * 0.12) / 0.72).clamp(0.0, 1.0);
        if (itemT <= 0) continue;
        final x = 24 + i * (colW + 8);
        final y = horizonY + 38 + (1 - itemT) * 24;
        _drawServiceBlock(
          canvas,
          Rect.fromLTWH(x, y, colW, math.min(130, size.height - horizonY - 56)),
          services[i].$1,
          services[i].$2,
          services[i].$3,
          itemT,
        );
      }
    }
  }

  void _drawSemiTruckGeometry(
    Canvas canvas,
    double truckLeft,
    double truckBottom,
    double scale,
    double t, {
    required bool isReflection,
  }) {
    final trailerW = 248.0 * scale;
    final trailerH = 74.0 * scale;
    final trailerRect = Rect.fromLTWH(
      truckLeft,
      truckBottom - trailerH - 22 * scale,
      trailerW,
      trailerH,
    );
    _drawSideContainer(canvas, trailerRect, const Color(0xFFF8FAFC), const Color(0xFF94A3B8));

    // TradeLink accent stripe along trailer flank
    canvas.drawRect(
      Rect.fromLTWH(trailerRect.left + 2, trailerRect.bottom - 14 * scale, trailerRect.width - 4, 5 * scale),
      Paint()..color = AppColors.tradeTeal,
    );
    // Crisp red tail marker light
    canvas.drawRect(
      Rect.fromLTWH(trailerRect.left - 1, trailerRect.bottom - 10 * scale, 4 * scale, 7 * scale),
      Paint()..color = const Color(0xFFEF4444),
    );

    // Trailer chassis rail & underrun bar
    final chassisRect = Rect.fromLTWH(truckLeft + 4 * scale, truckBottom - 22 * scale, trailerW + 28 * scale, 9 * scale);
    canvas.drawRect(chassisRect, Paint()..color = const Color(0xFF1E293B));
    canvas.drawRect(
      chassisRect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2 * scale
        ..color = const Color(0xFF020617),
    );

    // Sleek PBR metallic tractor cab
    final cabLeft = truckLeft + trailerW + 10 * scale;
    final cabPath = Path()
      ..moveTo(cabLeft, truckBottom - 16 * scale)
      ..lineTo(cabLeft, truckBottom - 82 * scale)
      ..lineTo(cabLeft + 52 * scale, truckBottom - 82 * scale)
      ..lineTo(cabLeft + 70 * scale, truckBottom - 46 * scale)
      ..lineTo(cabLeft + 78 * scale, truckBottom - 41 * scale)
      ..lineTo(cabLeft + 78 * scale, truckBottom - 16 * scale)
      ..close();
    canvas.drawPath(
      cabPath,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF334155), Color(0xFF0F172A), Color(0xFF020617)],
        ).createShader(Rect.fromLTWH(cabLeft, truckBottom - 82 * scale, 78 * scale, 66 * scale)),
    );
    // Razor-sharp cab edge outline + roof highlight rim
    canvas.drawPath(
      cabPath,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0 * scale
        ..strokeJoin = StrokeJoin.round
        ..color = const Color(0xFF020617),
    );
    canvas.drawLine(
      Offset(cabLeft + 2 * scale, truckBottom - 80 * scale),
      Offset(cabLeft + 51 * scale, truckBottom - 80 * scale),
      Paint()
        ..color = const Color(0xFF93C5FD).withValues(alpha: 0.72)
        ..strokeWidth = 1.5 * scale,
    );

    // Side door cab window (glossy tinted glass)
    _drawGlossyWindow(
      canvas,
      Rect.fromLTWH(cabLeft + 10 * scale, truckBottom - 73 * scale, 18 * scale, 23 * scale),
      scale,
    );
    // Angled panoramic front windshield (glossy tinted glass + reflection streak)
    final windshield = Path()
      ..moveTo(cabLeft + 32 * scale, truckBottom - 73 * scale)
      ..lineTo(cabLeft + 51 * scale, truckBottom - 73 * scale)
      ..lineTo(cabLeft + 64 * scale, truckBottom - 50 * scale)
      ..lineTo(cabLeft + 32 * scale, truckBottom - 50 * scale)
      ..close();
    canvas.drawPath(
      windshield,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFBAE6FD), Color(0xFF0284C7), Color(0xFF0C4A6E)],
        ).createShader(Rect.fromLTWH(cabLeft + 32 * scale, truckBottom - 73 * scale, 32 * scale, 23 * scale)),
    );
    canvas.drawPath(
      windshield,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5 * scale
        ..color = const Color(0xFF020617),
    );
    // Diagonal window glare line
    canvas.drawLine(
      Offset(cabLeft + 38 * scale, truckBottom - 71 * scale),
      Offset(cabLeft + 48 * scale, truckBottom - 52 * scale),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.65)
        ..strokeWidth = 2.0 * scale,
    );

    // Side wing mirror & door handle seam
    canvas.drawRect(
      Rect.fromLTWH(cabLeft + 56 * scale, truckBottom - 62 * scale, 4 * scale, 12 * scale),
      Paint()..color = const Color(0xFF94A3B8),
    );
    // Chrome front bumper & grille slats
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(cabLeft + 71 * scale, truckBottom - 36 * scale, 7 * scale, 16 * scale),
        Radius.circular(1.5 * scale),
      ),
      Paint()..color = const Color(0xFFCBD5E1),
    );

    // Headlight + volumetric beam cone
    final hl = Offset(cabLeft + 76 * scale, truckBottom - 25 * scale);
    if (!isReflection) {
      final beam = Path()
        ..moveTo(hl.dx, hl.dy - 3 * scale)
        ..lineTo(hl.dx + 100 * scale, hl.dy - 24 * scale)
        ..lineTo(hl.dx + 100 * scale, hl.dy + 16 * scale)
        ..lineTo(hl.dx, hl.dy + 3 * scale)
        ..close();
      canvas.drawPath(
        beam,
        Paint()
          ..shader = LinearGradient(
            colors: [
              const Color(0xFFFEF08A).withValues(alpha: 0.34),
              Colors.transparent,
            ],
          ).createShader(Rect.fromLTWH(hl.dx, hl.dy - 24 * scale, 100 * scale, 40 * scale)),
      );
    }
    canvas.drawCircle(hl, 4 * scale, Paint()..color = const Color(0xFFFEF08A));

    // Rotating spoked wheels
    final rot = t * math.pi * 7;
    for (final wx in [
      truckLeft + 26 * scale,
      truckLeft + 54 * scale,
      truckLeft + 82 * scale,
      cabLeft + 14 * scale,
      cabLeft + 58 * scale,
    ]) {
      _drawWheel(canvas, Offset(wx, truckBottom - 13 * scale), 13 * scale, angle: rot);
    }
  }

  // ===========================================================================
  // ACT 3: Top-Down Highway Curve (Sharp Truck + Overhead Cargo Jet)
  // ===========================================================================
  void _paintTopDownHighway(Canvas canvas, Size size, double t) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFECEBE3), Color(0xFFF3F2EC), Color(0xFFE5E7EB)],
        ).createShader(Offset.zero & size),
    );

    final roadW = math.min(126.0, size.width * 0.25);
    final roadPath = Path()
      ..moveTo(-40, size.height * 0.28)
      ..cubicTo(
        size.width * 0.36,
        size.height * 0.24,
        size.width * 0.44,
        size.height * 0.62,
        size.width * 0.50,
        size.height + 40,
      );
    final branchPath = Path()
      ..moveTo(size.width * 0.40, size.height * 0.46)
      ..lineTo(size.width + 40, size.height * 0.46);

    // Crisp outer shoulder lines
    final shoulderPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = roadW + 8
      ..strokeCap = StrokeCap.butt
      ..color = const Color(0xFF94A3B8);
    canvas.drawPath(roadPath, shoulderPaint);
    canvas.drawPath(branchPath, shoulderPaint);

    final roadPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = roadW
      ..strokeCap = StrokeCap.butt
      ..color = const Color(0xFF0A0F1A);
    canvas.drawPath(roadPath, roadPaint);
    canvas.drawPath(branchPath, roadPaint);

    // Dashed subtle lane line with smooth forward motion
    final dashPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..color = const Color(0xFFFDE68A).withValues(alpha: 0.52);
    final dashOffset = (t * 56) % 28;
    for (final metric in roadPath.computeMetrics()) {
      for (var d = dashOffset; d < metric.length; d += 28) {
        canvas.drawPath(metric.extractPath(d, math.min(d + 14, metric.length)), dashPaint);
      }
    }

    _drawWatermark(canvas, size, 'CORRIDOR', size.height * 0.14, 0.06);

    // Top-down semi-truck aligned smoothly along curve tangent
    final metrics = roadPath.computeMetrics().toList();
    if (metrics.isNotEmpty) {
      final m = metrics.first;
      final dist = m.length * (0.12 + 0.78 * _ease(t));
      final tangent = m.getTangentForOffset(dist);
      if (tangent != null) {
        canvas.save();
        canvas.translate(tangent.position.dx, tangent.position.dy);
        canvas.rotate(math.atan2(tangent.vector.dy, tangent.vector.dx));

        // Soft cast shadow offset slightly right/down
        canvas.drawRRect(
          RRect.fromRectAndRadius(const Rect.fromLTWH(-62, -11, 134, 34), const Radius.circular(6)),
          Paint()
            ..color = Colors.black.withValues(alpha: 0.42)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
        );
        // White PBR corrugated trailer roof with sharp outline
        const roof = Rect.fromLTWH(-64, -15, 98, 30);
        canvas.drawRRect(
          RRect.fromRectAndRadius(roof, const Radius.circular(3)),
          Paint()
            ..shader = const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFFFFFFFF), Color(0xFFE2E8F0), Color(0xFFCBD5E1)],
            ).createShader(roof),
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(roof, const Radius.circular(3)),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.0
            ..color = const Color(0xFF020617),
        );
        final ribPaint = Paint()
          ..color = const Color(0xFF94A3B8)
          ..strokeWidth = 1.6;
        for (var rx = -54.0; rx < 30; rx += 9) {
          canvas.drawLine(Offset(rx, -14), Offset(rx, 14), ribPaint);
        }
        // Dark metallic tractor cab with razor-sharp edge
        const cabRect = Rect.fromLTWH(38, -13, 27, 26);
        canvas.drawRRect(
          RRect.fromRectAndRadius(cabRect, const Radius.circular(4)),
          Paint()..color = const Color(0xFF1E293B),
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(cabRect, const Radius.circular(4)),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.8
            ..color = const Color(0xFF93C5FD).withValues(alpha: 0.65),
        );
        // Glossy top-down panoramic windshield window
        final ws = const Rect.fromLTWH(52, -10, 7, 20);
        canvas.drawRect(
          ws,
          Paint()
            ..shader = const LinearGradient(
              colors: [Color(0xFFBAE6FD), Color(0xFF0284C7)],
            ).createShader(ws),
        );
        canvas.drawRect(
          ws,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.0
            ..color = const Color(0xFF020617),
        );
        // Headlights
        canvas.drawCircle(const Offset(65, -8), 2.5, Paint()..color = const Color(0xFFFEF08A));
        canvas.drawCircle(const Offset(65, 8), 2.5, Paint()..color = const Color(0xFFFEF08A));
        canvas.restore();
      }
    }

    // Overhead Top-Down Cargo Airplane sweeping diagonally across corridor
    final jetPos = Offset(
      size.width * (0.18 + 0.72 * _ease(t)),
      size.height * (0.72 - 0.56 * _ease(t)),
    );
    _drawTopDownAirplane(canvas, jetPos, -0.68, (size.width / 820).clamp(0.65, 1.15));
  }

  // ===========================================================================
  // ACT 4: Deep Ocean Aerial Colorful Container Ship + Specular Reflections
  // ===========================================================================
  void _paintOceanShip(Canvas canvas, Size size, double t) {
    // Deep cobalt-to-teal HDRI ocean gradient
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF05388C), Color(0xFF021A4C), Color(0xFF010B22)],
        ).createShader(Offset.zero & size),
    );

    // Shimmering specular sky reflection patches across the ocean
    for (var r = 0; r < 14; r++) {
      final y = (r * size.height / 11 + t * 88) % (size.height + 40) - 20;
      final wave = Path()
        ..moveTo(0, y)
        ..quadraticBezierTo(size.width * 0.25, y - 10, size.width * 0.5, y)
        ..quadraticBezierTo(size.width * 0.75, y + 10, size.width, y);
      canvas.drawPath(
        wave,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = r.isEven ? 2.0 : 1.2
          ..color = (r.isEven ? const Color(0xFF7DD3FC) : const Color(0xFF5EEAD4))
              .withValues(alpha: r.isEven ? 0.20 : 0.12),
      );
    }

    final zoomOut = _ease(t);
    final shipScale = 1.28 - zoomOut * 0.54;
    final bobY = math.sin(t * math.pi * 4) * 3.5;
    final roll = math.sin(t * math.pi * 2) * 0.014;
    final center = Offset(size.width / 2, size.height * (0.50 + zoomOut * 0.03) + bobY);

    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(roll);
    canvas.scale(shipScale);

    // Foamy V-shaped wake
    final wakePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 15
      ..color = const Color(0xFFBAE6FD).withValues(alpha: 0.24)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9);
    canvas.drawLine(const Offset(-52, 165), const Offset(-140, 360), wakePaint);
    canvas.drawLine(const Offset(52, 165), const Offset(140, 360), wakePaint);

    // Soft submerged shadow beneath vessel hull
    final hull = Path()
      ..moveTo(0, -198)
      ..quadraticBezierTo(62, -150, 62, -80)
      ..lineTo(62, 175)
      ..quadraticBezierTo(62, 198, 40, 198)
      ..lineTo(-40, 198)
      ..quadraticBezierTo(-62, 198, -62, 175)
      ..lineTo(-62, -80)
      ..quadraticBezierTo(-62, -150, 0, -198)
      ..close();
    canvas.save();
    canvas.translate(8, 12);
    canvas.drawPath(
      hull,
      Paint()
        ..color = Colors.black.withValues(alpha: 0.45)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12),
    );
    canvas.restore();

    // Tight bow foam shimmer
    // Pulsing maritime port (red) & starboard (emerald) navigation beacon halos
    final pulse = 0.65 + 0.35 * math.sin(t * math.pi * 6);
    canvas.drawCircle(
      const Offset(-58, 12),
      18,
      Paint()
        ..color = const Color(0xFFEF4444).withValues(alpha: 0.28 * pulse)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
    );
    canvas.drawCircle(
      const Offset(58, 12),
      18,
      Paint()
        ..color = const Color(0xFF10B981).withValues(alpha: 0.28 * pulse)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
    );
    // Subtle maritime radar scan ring radiating ahead of the vessel
    final radarR = 90 + (t * 170) % 170;
    canvas.drawCircle(
      const Offset(0, -110),
      radarR,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = const Color(0xFF5EEAD4).withValues(alpha: (1.0 - (radarR - 90) / 170) * 0.24),
    );
    final foamPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5
      ..color = Colors.white.withValues(alpha: 0.62);
    canvas.drawLine(const Offset(-62, -110), const Offset(-66, 165), foamPaint);
    canvas.drawLine(const Offset(62, -110), const Offset(66, 165), foamPaint);

    // Hull with razor-sharp specular edge
    canvas.drawPath(hull, Paint()..color = const Color(0xFF0F172A));
    canvas.drawPath(
      hull,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.8
        ..color = const Color(0xFF7DD3FC).withValues(alpha: 0.72),
    );

    // Sharp-edged colorful PBR stacked containers
    const palette = [
      Color(0xFFEF4444),
      Color(0xFF2563EB),
      Color(0xFFF8FAFC),
      Color(0xFF0EA5E9),
      Color(0xFFEC4899),
      Color(0xFF22C55E),
      Color(0xFFF59E0B),
    ];
    const cols = 5;
    const cellW = 19.5;
    const cellH = 54.0;
    const startX = -((cols * cellW + (cols - 1) * 2) / 2);

    for (var bay = 0; bay < 5; bay++) {
      final bayY = -126.0 + bay * (cellH + 8);
      for (var c = 0; c < cols; c++) {
        final colColor = palette[(bay * 3 + c * 2) % palette.length];
        final r = Rect.fromLTWH(startX + c * (cellW + 2), bayY, cellW, cellH);
        canvas.drawRRect(
          RRect.fromRectAndRadius(r, const Radius.circular(2)),
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color.lerp(colColor, Colors.white, 0.20)!,
                colColor,
                Color.lerp(colColor, Colors.black, 0.24)!,
              ],
            ).createShader(r),
        );
        // Razor-sharp container outline
        canvas.drawRRect(
          RRect.fromRectAndRadius(r, const Radius.circular(2)),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.0
            ..color = const Color(0xFF020617).withValues(alpha: 0.75),
        );
        canvas.drawLine(
          Offset(r.left + 2, r.top + 8),
          Offset(r.right - 2, r.top + 8),
          Paint()..color = Colors.black.withValues(alpha: 0.22),
        );
        canvas.drawLine(
          Offset(r.left + 2, r.bottom - 8),
          Offset(r.right - 2, r.bottom - 8),
          Paint()..color = Colors.black.withValues(alpha: 0.22),
        );
      }
    }

    // Multi-tier white navigation bridge with panoramic tinted bridge windows!
    const bridgeRect = Rect.fromLTWH(-46, 158, 92, 26);
    canvas.drawRRect(
      RRect.fromRectAndRadius(bridgeRect, const Radius.circular(4)),
      Paint()..color = const Color(0xFFF8FAFC),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(bridgeRect, const Radius.circular(4)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..color = const Color(0xFF020617),
    );
    // Bridge window strip
    for (var wx = -38.0; wx <= 30.0; wx += 11.0) {
      canvas.drawRect(
        Rect.fromLTWH(wx, 161, 8, 5),
        Paint()..color = const Color(0xFF0C4A6E),
      );
    }
    canvas.restore();

    final calloutT = _ease(((t - 0.30) / 0.58).clamp(0.0, 1.0));
    if (calloutT > 0) {
      _drawOceanCallout(
        canvas,
        Offset(size.width * 0.22, size.height * 0.28),
        'COMPLIANCE YOU CAN TRUST',
        'OFAC, HS codes & customs-verified deals',
        calloutT,
      );
      _drawOceanCallout(
        canvas,
        Offset(size.width * 0.78, size.height * 0.30),
        'COMPETITIVE PRICING',
        'Transparent FX, freight & commission math',
        calloutT,
      );
      _drawOceanCallout(
        canvas,
        Offset(size.width * 0.50, size.height * 0.78),
        'FAST ISSUE RESOLUTION',
        'Disputes, inspections & AI RAG copilot',
        calloutT,
      );
    }
  }

  // ===========================================================================
  // Atmospheric Depth Helpers (Drifting Clouds & Distant Gantries)
  // ===========================================================================
  void _drawDriftingClouds(Canvas canvas, Size size, double maxY, double t) {
    final cloudPaint = Paint()..color = Colors.white.withValues(alpha: 0.58);
    for (var i = 0; i < 4; i++) {
      final cx = ((i * 0.30 + t * (0.08 + i * 0.02)) % 1.25 - 0.12) * size.width;
      final cy = maxY * (0.28 + (i % 3) * 0.24);
      final w = 52.0 + (i % 2) * 28.0;
      canvas.drawOval(Rect.fromCenter(center: Offset(cx, cy), width: w, height: 18), cloudPaint);
      canvas.drawOval(Rect.fromCenter(center: Offset(cx - w * 0.24, cy + 4), width: w * 0.58, height: 14), cloudPaint);
      canvas.drawOval(Rect.fromCenter(center: Offset(cx + w * 0.26, cy + 4), width: w * 0.54, height: 13), cloudPaint);
    }
  }

  void _drawDistantGantries(Canvas canvas, Size size, double groundY) {
    final legPaint = Paint()
      ..color = const Color(0xFF0B2545).withValues(alpha: 0.09)
      ..strokeWidth = 3.0;
    final cablePaint = Paint()
      ..color = const Color(0xFF0B2545).withValues(alpha: 0.09)
      ..strokeWidth = 1.5;
    for (final fx in [0.10, 0.21, 0.84, 0.93]) {
      final x = size.width * fx;
      final h = 76.0 + (fx > 0.5 ? 18.0 : 0.0);
      canvas.drawLine(Offset(x - 10, groundY), Offset(x - 4, groundY - h), legPaint);
      canvas.drawLine(Offset(x + 10, groundY), Offset(x + 4, groundY - h), legPaint);
      canvas.drawLine(Offset(x - 28, groundY - h + 14), Offset(x + 36, groundY - h + 10), legPaint);
      canvas.drawLine(Offset(x - 4, groundY - h), Offset(x + 34, groundY - h + 10), cablePaint);
    }
  }

  // ===========================================================================
  // Drawing Helpers (Airplanes, Windows, PBR Containers, Soft Shadows, Mirrors)
  // ===========================================================================

  /// Side-profile metallic cargo airplane with sharp edges, cockpit windows,
  /// passenger/freighter porthole row, swept wings, engine & contrail.
  void _drawSideAirplane(Canvas canvas, Offset center, double scale, double t) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.scale(scale);

    // Subtle feathered contrail fading left
    canvas.drawLine(
      const Offset(-190, 2),
      const Offset(-58, 2),
      Paint()
        ..strokeWidth = 4.5
        ..strokeCap = StrokeCap.round
        ..shader = LinearGradient(
          colors: [Colors.transparent, Colors.white.withValues(alpha: 0.55)],
        ).createShader(const Rect.fromLTRB(-190, -2, -58, 6)),
    );

    // Tail vertical stabilizer
    final tail = Path()
      ..moveTo(-54, -4)
      ..lineTo(-74, -32)
      ..lineTo(-56, -32)
      ..lineTo(-34, -4)
      ..close();
    canvas.drawPath(tail, Paint()..color = const Color(0xFF0E7C7B));
    canvas.drawPath(
      tail,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..strokeJoin = StrokeJoin.round
        ..color = const Color(0xFF020617),
    );

    // Main PBR metallic fuselage with sharp dark border
    final fuselage = Path()
      ..moveTo(-62, 6)
      ..lineTo(-62, -6)
      ..lineTo(42, -10)
      ..quadraticBezierTo(78, -6, 82, 4)
      ..quadraticBezierTo(76, 12, 46, 12)
      ..lineTo(-52, 11)
      ..close();
    canvas.drawPath(
      fuselage,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFFFFFFF), Color(0xFFE2E8F0), Color(0xFF94A3B8)],
        ).createShader(const Rect.fromLTWH(-64, -12, 148, 26)),
    );
    canvas.drawPath(
      fuselage,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0
        ..strokeJoin = StrokeJoin.round
        ..color = const Color(0xFF020617),
    );

    // Airline cheatline stripe
    canvas.drawLine(
      const Offset(-56, 3),
      const Offset(64, 3),
      Paint()
        ..color = AppColors.tradeTeal
        ..strokeWidth = 2.2,
    );

    // Glossy multi-pane cockpit windshield windows
    final cockpit = Path()
      ..moveTo(52, -7)
      ..lineTo(66, -5)
      ..lineTo(71, 0)
      ..lineTo(52, 0)
      ..close();
    canvas.drawPath(
      cockpit,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFFBAE6FD), Color(0xFF0C4A6E)],
        ).createShader(const Rect.fromLTWH(52, -8, 20, 9)),
    );
    canvas.drawPath(
      cockpit,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = const Color(0xFF020617),
    );
    canvas.drawLine(const Offset(61, -6), const Offset(62, 0), Paint()..color = const Color(0xFF020617));

    // Row of crisp cabin/freighter porthole windows with sky glint
    for (var wx = -36.0; wx <= 38.0; wx += 9.0) {
      final win = RRect.fromRectAndRadius(
        Rect.fromLTWH(wx, -4.5, 5.2, 4.8),
        const Radius.circular(1.4),
      );
      canvas.drawRRect(win, Paint()..color = const Color(0xFF0C4A6E));
      canvas.drawRRect(
        win,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.8
          ..color = const Color(0xFFBAE6FD).withValues(alpha: 0.7),
      );
    }

    // Swept metallic wing + under-wing turbofan engine
    final wing = Path()
      ..moveTo(10, 6)
      ..lineTo(-18, 20)
      ..lineTo(-30, 19)
      ..lineTo(-6, 6)
      ..close();
    canvas.drawPath(wing, Paint()..color = const Color(0xFFCBD5E1));
    canvas.drawPath(
      wing,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..strokeJoin = StrokeJoin.round
        ..color = const Color(0xFF020617),
    );

    const engine = Rect.fromLTWH(-4, 11, 18, 7.5);
    canvas.drawRRect(
      RRect.fromRectAndRadius(engine, const Radius.circular(3.5)),
      Paint()..color = const Color(0xFF334155),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(engine, const Radius.circular(3.5)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.3
        ..color = const Color(0xFF020617),
    );

    // Wingtip green strobe light
    canvas.drawCircle(const Offset(-28, 19), 2.2, Paint()..color = const Color(0xFF4ADE80));
    canvas.restore();
  }

  void _drawTopDownAirplane(Canvas canvas, Offset center, double angle, double scale) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(angle);
    canvas.scale(scale);

    // Offset soft ground shadow
    canvas.save();
    canvas.translate(22, 34);
    canvas.scale(0.86);
    _traceTopDownPlane(canvas, Paint()..color = Colors.black.withValues(alpha: 0.16)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8), null);
    canvas.restore();

    _traceTopDownPlane(
      canvas,
      Paint()..color = const Color(0xFFF8FAFC),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0
        ..strokeJoin = StrokeJoin.round
        ..color = const Color(0xFF020617),
    );

    // Crisp tinted cockpit windshield panes
    canvas.drawRRect(
      RRect.fromRectAndRadius(const Rect.fromLTWH(28, -5.5, 6.5, 11), const Radius.circular(2)),
      Paint()..color = const Color(0xFF0C4A6E),
    );
    // Wingtip navigation beacons
    canvas.drawCircle(const Offset(-14, -46), 2.4, Paint()..color = const Color(0xFFEF4444));
    canvas.drawCircle(const Offset(-14, 46), 2.4, Paint()..color = const Color(0xFF22C55E));
    canvas.restore();
  }

  void _traceTopDownPlane(Canvas canvas, Paint fill, Paint? stroke) {
    final plane = Path()
      ..moveTo(42, 0)
      ..quadraticBezierTo(30, -7, 10, -7)
      ..lineTo(-14, -48)
      ..lineTo(-24, -46)
      ..lineTo(-12, -7)
      ..lineTo(-34, -6)
      ..lineTo(-44, -20)
      ..lineTo(-50, -18)
      ..lineTo(-42, 0)
      ..lineTo(-50, 18)
      ..lineTo(-44, 20)
      ..lineTo(-34, 6)
      ..lineTo(-12, 7)
      ..lineTo(-24, 46)
      ..lineTo(-14, 48)
      ..lineTo(10, 7)
      ..quadraticBezierTo(30, 7, 42, 0)
      ..close();
    canvas.drawPath(plane, fill);
    if (stroke != null) canvas.drawPath(plane, stroke);
  }

  void _drawGlossyWindow(Canvas canvas, Rect rect, double scale) {
    final rr = RRect.fromRectAndRadius(rect, Radius.circular(2.5 * scale));
    canvas.drawRRect(
      rr,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFE0F2FE), Color(0xFF0284C7), Color(0xFF0C4A6E)],
        ).createShader(rect),
    );
    canvas.drawLine(
      Offset(rect.left + 2 * scale, rect.bottom - 3 * scale),
      Offset(rect.right - 3 * scale, rect.top + 3 * scale),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.65)
        ..strokeWidth = 1.6 * scale,
    );
    canvas.drawRRect(
      rr,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4 * scale
        ..color = const Color(0xFF020617),
    );
  }

  void _drawSoftShadow(Canvas canvas, Offset center, double width, double height) {
    canvas.drawOval(
      Rect.fromCenter(center: center, width: width, height: height),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.42)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9),
    );
  }

  void _drawContainerReflection(Canvas canvas, Rect rect, Color tint) {
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [tint.withValues(alpha: 0.28), Colors.transparent],
        ).createShader(rect),
    );
  }

  void _drawRectReflection(Canvas canvas, Rect rect, Color tint) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(6)),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [tint.withValues(alpha: 0.24), Colors.transparent],
        ).createShader(rect),
    );
  }

  void _drawFrontContainer(Canvas canvas, Rect rect, Color base, Color highlight) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(3)),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color.lerp(base, Colors.white, 0.14)!, base, Color.lerp(base, Colors.black, 0.30)!],
        ).createShader(rect),
    );
    final rib = Paint()
      ..color = highlight.withValues(alpha: 0.48)
      ..strokeWidth = 2;
    for (var x = rect.left + 8; x < rect.right - 6; x += 8) {
      canvas.drawLine(Offset(x, rect.top + 6), Offset(x, rect.bottom - 6), rib);
    }
    canvas.drawLine(
      Offset(rect.center.dx, rect.top + 4),
      Offset(rect.center.dx, rect.bottom - 4),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.55)
        ..strokeWidth = 2,
    );
    // Razor-sharp outer edge stroke & top specular rim
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(3)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0
        ..color = const Color(0xFF020617),
    );
    canvas.drawLine(
      Offset(rect.left + 3, rect.top + 1.5),
      Offset(rect.right - 3, rect.top + 1.5),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.42)
        ..strokeWidth = 1.4,
    );
  }

  void _drawSideContainer(Canvas canvas, Rect rect, Color base, Color ribColor) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(3)),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color.lerp(base, Colors.white, 0.25)!, base, Color.lerp(base, const Color(0xFF94A3B8), 0.25)!],
        ).createShader(rect),
    );
    final rib = Paint()
      ..color = ribColor.withValues(alpha: 0.72)
      ..strokeWidth = 1.6;
    for (var x = rect.left + 8; x < rect.right - 6; x += 9) {
      canvas.drawLine(Offset(x, rect.top + 5), Offset(x, rect.bottom - 5), rib);
    }
    // Razor-sharp high-contrast container edge outline
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(3)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0
        ..color = const Color(0xFF0F172A),
    );
  }

  void _drawWheel(Canvas canvas, Offset center, double radius, {double angle = 0}) {
    canvas.drawCircle(center, radius, Paint()..color = const Color(0xFF0F172A));
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..color = const Color(0xFF020617),
    );
    canvas.drawCircle(center, radius * 0.50, Paint()..color = const Color(0xFFCBD5E1));
    canvas.drawCircle(
      center,
      radius * 0.50,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = const Color(0xFF334155),
    );
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(angle);
    final spoke = Paint()
      ..color = const Color(0xFF0F172A)
      ..strokeWidth = 2.0;
    canvas.drawLine(Offset(-radius * 0.42, 0), Offset(radius * 0.42, 0), spoke);
    canvas.drawLine(Offset(0, -radius * 0.42), Offset(0, radius * 0.42), spoke);
    canvas.restore();
  }

  void _drawWatermark(Canvas canvas, Size size, String text, double y, double opacity) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontSize: (size.width * 0.16).clamp(48.0, 148.0),
          fontWeight: FontWeight.w900,
          letterSpacing: 4,
          color: const Color(0xFF0B2545).withValues(alpha: opacity),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset((size.width - tp.width) / 2, y - tp.height / 2));
  }

  void _drawServiceBlock(
    Canvas canvas,
    Rect rect,
    String title,
    String subtitle,
    Color accent,
    double opacity,
  ) {
    canvas.saveLayer(
      rect.inflate(4),
      Paint()..color = Colors.white.withValues(alpha: opacity),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(14)),
      Paint()..color = Colors.white.withValues(alpha: 0.07),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(14)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = accent.withValues(alpha: 0.58),
    );
    canvas.drawCircle(Offset(rect.left + 18, rect.top + 20), 6, Paint()..color = accent);

    final titleTp = TextPainter(
      text: TextSpan(
        text: title,
        style: const TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.8,
          color: Colors.white,
        ),
      ),
      maxLines: 1,
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: rect.width - 24);
    titleTp.paint(canvas, Offset(rect.left + 14, rect.top + 38));

    final subTp = TextPainter(
      text: TextSpan(
        text: subtitle,
        style: TextStyle(
          fontSize: 10.5,
          color: Colors.white.withValues(alpha: 0.72),
        ),
      ),
      maxLines: 2,
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: rect.width - 24);
    subTp.paint(canvas, Offset(rect.left + 14, rect.top + 58));
    canvas.restore();
  }

  void _drawOceanCallout(
    Canvas canvas,
    Offset center,
    String title,
    String subtitle,
    double opacity,
  ) {
    final titleTp = TextPainter(
      text: TextSpan(
        text: title,
        style: TextStyle(
          fontSize: 13.5,
          fontWeight: FontWeight.w900,
          letterSpacing: 0.6,
          color: Colors.white.withValues(alpha: opacity),
          shadows: const [Shadow(color: Colors.black54, blurRadius: 8)],
        ),
      ),
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: 210);

    final subTp = TextPainter(
      text: TextSpan(
        text: subtitle,
        style: TextStyle(
          fontSize: 11,
          color: const Color(0xFFBAE6FD).withValues(alpha: opacity * 0.9),
          shadows: const [Shadow(color: Colors.black54, blurRadius: 6)],
        ),
      ),
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: 210);

    titleTp.paint(canvas, Offset(center.dx - titleTp.width / 2, center.dy - titleTp.height));
    subTp.paint(canvas, Offset(center.dx - subTp.width / 2, center.dy + 4));
  }

  @override
  bool shouldRepaint(covariant LogisticsStoryPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
