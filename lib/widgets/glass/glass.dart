import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../theme/app_colors.dart';

/// TradeLink "glass" design kit.
///
/// One small set of building blocks used by every screen so the whole app
/// shares the same calm, minimal, frosted look:
///   * [GlassBackground]  – soft gradient canvas with blurred colour glows
///   * [GlassCard]        – translucent frosted surface
///   * [GlassScaffold]    – page with a quiet transparent header + `<` back
///   * [GlassTile]        – one-line list row
///   * [StatTile], [StatusPill], [PillTabs], [SectionHeader], [EmptyState]
///   * [GlassButton], [GlassIconButton], [showGlassSheet]
class Glass {
  Glass._();

  static bool dark(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark;

  static Color fill(BuildContext context) =>
      dark(context) ? const Color(0x17FFFFFF) : const Color(0xA6FFFFFF);

  static Color fillStrong(BuildContext context) =>
      dark(context) ? const Color(0x24FFFFFF) : const Color(0xD9FFFFFF);

  static Color stroke(BuildContext context) =>
      dark(context) ? const Color(0x24FFFFFF) : const Color(0xE6FFFFFF);

  static Color sheet(BuildContext context) =>
      dark(context) ? const Color(0xF20D1730) : const Color(0xF5F6F8FC);

  static Color text(BuildContext context) =>
      dark(context) ? AppColors.textPrimaryDark : AppColors.deepNavy;

  static Color muted(BuildContext context) =>
      dark(context) ? AppColors.textSecondaryDark : AppColors.textSecondaryLight;

  static Color accent(BuildContext context) =>
      dark(context) ? AppColors.tradeTeal : AppColors.deepNavy;

  static List<BoxShadow> shadow(BuildContext context) => dark(context)
      ? const []
      : [
          BoxShadow(
            color: const Color(0xFF0B2545).withValues(alpha: 0.06),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ];

  static const double radius = 22;
  static const double gap = 16;
  static const EdgeInsets pagePadding = EdgeInsets.fromLTRB(20, 8, 20, 32);
}

/// Soft gradient canvas with three diffused colour glows.
class GlassBackground extends StatelessWidget {
  final Widget child;

  const GlassBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final isDark = Glass.dark(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? const [Color(0xFF060B18), Color(0xFF0A1429), Color(0xFF0C1934)]
              : const [Color(0xFFF4F7FB), Color(0xFFEAF0F7), Color(0xFFE3EAF3)],
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          _Glow(
            top: -140,
            left: -100,
            size: 360,
            color: AppColors.tradeTeal.withValues(alpha: isDark ? 0.20 : 0.18),
          ),
          _Glow(
            top: 260,
            right: -160,
            size: 340,
            color: (isDark ? const Color(0xFF4F46E5) : AppColors.oceanBlue)
                .withValues(alpha: isDark ? 0.16 : 0.12),
          ),
          _Glow(
            bottom: -170,
            left: 40,
            size: 380,
            color: AppColors.gold.withValues(alpha: isDark ? 0.08 : 0.14),
          ),
          child,
        ],
      ),
    );
  }
}

class _Glow extends StatelessWidget {
  final double? top, left, right, bottom;
  final double size;
  final Color color;

  const _Glow({
    this.top,
    this.left,
    this.right,
    this.bottom,
    required this.size,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Positioned(
      top: top,
      left: left,
      right: right,
      bottom: bottom,
      child: IgnorePointer(
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(
              colors: [color, color.withValues(alpha: 0)],
            ),
          ),
        ),
      ),
    );
  }
}

/// Translucent frosted surface. Set [blur] to false for long lists where
/// many backdrop filters would be wasteful – it still looks like glass over
/// the soft background.
class GlassCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final double radius;
  final VoidCallback? onTap;
  final bool blur;
  final Color? tint;

  const GlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.margin,
    this.radius = Glass.radius,
    this.onTap,
    this.blur = true,
    this.tint,
  });

  @override
  Widget build(BuildContext context) {
    final borderRadius = BorderRadius.circular(radius);
    final base = Glass.fill(context);
    final color = tint == null
        ? base
        : Color.alphaBlend(tint!.withValues(alpha: Glass.dark(context) ? 0.14 : 0.10), base);

    Widget surface = DecoratedBox(
      decoration: BoxDecoration(
        color: color,
        borderRadius: borderRadius,
        border: Border.all(color: Glass.stroke(context), width: 1),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          borderRadius: borderRadius,
          child: Padding(padding: padding, child: child),
        ),
      ),
    );

    if (blur) {
      surface = ClipRRect(
        borderRadius: borderRadius,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
          child: surface,
        ),
      );
    }

    return Container(
      margin: margin,
      decoration: BoxDecoration(borderRadius: borderRadius, boxShadow: Glass.shadow(context)),
      child: surface,
    );
  }
}

/// Round frosted icon button (back, bell, add …).
class GlassIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onPressed;
  final String? tooltip;
  final double size;
  final Color? color;
  final Widget? badge;

  const GlassIconButton({
    super.key,
    required this.icon,
    this.onPressed,
    this.tooltip,
    this.size = 42,
    this.color,
    this.badge,
  });

  @override
  Widget build(BuildContext context) {
    final button = SizedBox(
      width: size,
      height: size,
      child: Material(
        color: Glass.fill(context),
        shape: CircleBorder(side: BorderSide(color: Glass.stroke(context))),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onPressed,
          child: Icon(icon, size: size * 0.45, color: color ?? Glass.text(context)),
        ),
      ),
    );
    final withBadge = badge == null
        ? button
        : Stack(clipBehavior: Clip.none, children: [
            button,
            Positioned(top: -2, right: -2, child: badge!),
          ]);
    return tooltip == null ? withBadge : Tooltip(message: tooltip!, child: withBadge);
  }
}

/// The explicit `<` back button used on every pushed screen.
class GlassBackButton extends StatelessWidget {
  final VoidCallback? onPressed;

  const GlassBackButton({super.key, this.onPressed});

  @override
  Widget build(BuildContext context) {
    return GlassIconButton(
      icon: Icons.arrow_back_ios_new_rounded,
      tooltip: 'Back',
      size: 40,
      onPressed: onPressed ?? () => Navigator.maybePop(context),
    );
  }
}

/// A minimal page: transparent header (back · title · actions) over the glass
/// background. Pushed screens get the `<` back button automatically.
class GlassScaffold extends StatelessWidget {
  final String title;
  final String? subtitle;
  final List<Widget> actions;
  final Widget body;
  final Widget? floatingActionButton;
  final Widget? bottomBar;
  final bool? showBack;

  const GlassScaffold({
    super.key,
    required this.title,
    required this.body,
    this.subtitle,
    this.actions = const [],
    this.floatingActionButton,
    this.bottomBar,
    this.showBack,
  });

  @override
  Widget build(BuildContext context) {
    final canPop = showBack ?? Navigator.of(context).canPop();
    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: floatingActionButton,
      bottomNavigationBar: bottomBar,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
              child: Row(
                children: [
                  if (canPop) ...[
                    const GlassBackButton(),
                    const SizedBox(width: 14),
                  ],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 21,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.4,
                            color: Glass.text(context),
                          ),
                        ),
                        if (subtitle != null) ...[
                          const SizedBox(height: 2),
                          Text(
                            subtitle!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 13, color: Glass.muted(context)),
                          ),
                        ],
                      ],
                    ),
                  ),
                  for (final action in actions) ...[
                    const SizedBox(width: 8),
                    action,
                  ],
                ],
              ),
            ),
            Expanded(child: body),
          ],
        ),
      ),
    );
  }
}

/// Small section title with an optional text action on the right.
class SectionHeader extends StatelessWidget {
  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;

  const SectionHeader(this.title, {super.key, this.actionLabel, this.onAction});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 10),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.2,
                color: Glass.text(context),
              ),
            ),
          ),
          if (actionLabel != null)
            GestureDetector(
              onTap: onAction,
              child: Text(
                actionLabel!,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: Glass.dark(context) ? AppColors.tradeTeal : AppColors.oceanBlue,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Compact figure card: label on top, big value below.
class StatTile extends StatelessWidget {
  final String label;
  final String value;
  final IconData? icon;
  final Color? color;
  final VoidCallback? onTap;

  const StatTile({
    super.key,
    required this.label,
    required this.value,
    this.icon,
    this.color,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final accent = color ?? AppColors.tradeTeal;
    return GlassCard(
      onTap: onTap,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 20, color: accent),
            const SizedBox(height: 12),
          ],
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.5,
              color: Glass.text(context),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 12.5, color: Glass.muted(context)),
          ),
        ],
      ),
    );
  }
}

/// Row of equal-width [StatTile]s.
class StatRow extends StatelessWidget {
  final List<StatTile> tiles;

  const StatRow(this.tiles, {super.key});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var i = 0; i < tiles.length; i++) ...[
          if (i > 0) const SizedBox(width: 12),
          Expanded(child: tiles[i]),
        ],
      ],
    );
  }
}

/// Tiny rounded status label.
class StatusPill extends StatelessWidget {
  final String text;
  final Color color;

  const StatusPill(this.text, {super.key, this.color = AppColors.tradeTeal});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: Glass.dark(context) ? 0.18 : 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        text,
        style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: color),
      ),
    );
  }
}

/// One clean list row inside a glass card.
class GlassTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final Color? color;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  const GlassTile({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.trailing,
    this.color,
    this.onTap,
    this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final accent = color ?? Glass.accent(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: GestureDetector(
        onLongPress: onLongPress,
        child: GlassCard(
          blur: false,
          onTap: onTap,
          radius: 18,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: Glass.dark(context) ? 0.18 : 0.10),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(icon, size: 20, color: accent),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: Glass.text(context),
                      ),
                    ),
                    if (subtitle != null && subtitle!.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        subtitle!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12.5, color: Glass.muted(context)),
                      ),
                    ],
                  ],
                ),
              ),
              if (trailing != null) ...[const SizedBox(width: 10), trailing!],
            ],
          ),
        ),
      ),
    );
  }
}

/// Horizontal segmented filter.
class PillTabs extends StatelessWidget {
  final List<String> options;
  final String selected;
  final ValueChanged<String> onChanged;

  const PillTabs({
    super.key,
    required this.options,
    required this.selected,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final option in options)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: GestureDetector(
                onTap: () => onChanged(option),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
                  decoration: BoxDecoration(
                    color: option == selected ? Glass.accent(context) : Glass.fill(context),
                    borderRadius: BorderRadius.circular(30),
                    border: Border.all(
                      color: option == selected ? Colors.transparent : Glass.stroke(context),
                    ),
                  ),
                  child: Text(
                    option,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: option == selected ? Colors.white : Glass.muted(context),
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

/// Quiet placeholder for empty lists.
class EmptyState extends StatelessWidget {
  final IconData icon;
  final String message;

  const EmptyState({super.key, required this.icon, required this.message});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 48),
      child: Column(
        children: [
          Icon(icon, size: 40, color: Glass.muted(context).withValues(alpha: 0.6)),
          const SizedBox(height: 12),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 14, color: Glass.muted(context)),
          ),
        ],
      ),
    );
  }
}

/// Primary (filled) or secondary (glass) full-width button.
class GlassButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool secondary;
  final bool loading;

  const GlassButton({
    super.key,
    required this.label,
    this.onPressed,
    this.icon,
    this.secondary = false,
    this.loading = false,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Glass.dark(context);
    final fg = secondary ? Glass.text(context) : Colors.white;
    final radius = BorderRadius.circular(16);
    return SizedBox(
      height: 54,
      width: double.infinity,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: radius,
          color: secondary ? Glass.fill(context) : null,
          border: secondary ? Border.all(color: Glass.stroke(context)) : null,
          gradient: secondary
              ? null
              : LinearGradient(
                  colors: isDark
                      ? const [Color(0xFF13A89E), Color(0xFF0E8C84)]
                      : const [Color(0xFF0B2545), Color(0xFF16386A)],
                ),
          boxShadow: secondary
              ? null
              : [
                  BoxShadow(
                    color: (isDark ? AppColors.tradeTeal : AppColors.deepNavy)
                        .withValues(alpha: 0.25),
                    blurRadius: 18,
                    offset: const Offset(0, 8),
                  ),
                ],
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: radius,
            onTap: loading ? null : onPressed,
            child: Center(
              child: loading
                  ? SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(strokeWidth: 2.4, color: fg),
                    )
                  : Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (icon != null) ...[
                          Icon(icon, size: 20, color: fg),
                          const SizedBox(width: 10),
                        ],
                        Flexible(
                          child: Text(
                            label,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w600,
                              color: fg,
                              letterSpacing: 0.1,
                            ),
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Key/value line used inside detail sheets.
class InfoRow extends StatelessWidget {
  final String label;
  final String value;

  const InfoRow(this.label, this.value, {super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(label, style: TextStyle(fontSize: 13.5, color: Glass.muted(context))),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: Glass.text(context),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Frosted bottom sheet with a title. Returns whatever the sheet pops with.
Future<T?> showGlassSheet<T>(
  BuildContext context, {
  required String title,
  required WidgetBuilder builder,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.35),
    builder: (sheetContext) {
      return Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(sheetContext).viewInsets.bottom),
        child: ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
            child: Container(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(sheetContext).size.height * 0.86,
              ),
              decoration: BoxDecoration(
                color: Glass.sheet(sheetContext),
                border: Border(top: BorderSide(color: Glass.stroke(sheetContext))),
              ),
              child: SafeArea(
                top: false,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(22, 12, 22, 22),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                        child: Container(
                          width: 40,
                          height: 4,
                          decoration: BoxDecoration(
                            color: Glass.muted(sheetContext).withValues(alpha: 0.35),
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),
                      Text(
                        title,
                        style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.3,
                          color: Glass.text(sheetContext),
                        ),
                      ),
                      const SizedBox(height: 16),
                      builder(sheetContext),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}

/// Simple glass snackbar helper.
void showGlassToast(BuildContext context, String message, {bool error = false}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: error ? AppColors.alertRed : (Glass.dark(context) ? const Color(0xFF13A89E) : AppColors.deepNavy),
      ),
    );
}

/// Page transition that gives every pushed route its own glass canvas, so
/// transparent pages never show the page underneath while animating.
class GlassPageTransitionsBuilder extends PageTransitionsBuilder {
  const GlassPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final curved = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic);
    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: Tween<Offset>(begin: const Offset(0, 0.025), end: Offset.zero).animate(curved),
        child: GlassBackground(child: child),
      ),
    );
  }
}

/// Formats 12430 → "$12,430".
String money(num value, {String symbol = '\$', int decimals = 0}) =>
    NumberFormat.currency(symbol: symbol, decimalDigits: decimals).format(value);

/// Formats 12430 → "$12.4K", 1250000 → "$1.25M".
String compactMoney(num value, {String symbol = '\$'}) {
  final v = value.toDouble();
  if (v.abs() >= 1000000) return '$symbol${(v / 1000000).toStringAsFixed(2)}M';
  if (v.abs() >= 1000) return '$symbol${(v / 1000).toStringAsFixed(1)}K';
  return '$symbol${v.toStringAsFixed(0)}';
}

/// Minimal smooth line chart with a soft fill underneath.
class GlassSparkline extends StatelessWidget {
  final List<double> values;
  final Color? color;
  final double height;

  const GlassSparkline({super.key, required this.values, this.color, this.height = 56});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(
        painter: _SparklinePainter(values, color ?? AppColors.tradeTeal),
      ),
    );
  }
}

class _SparklinePainter extends CustomPainter {
  final List<double> values;
  final Color color;

  _SparklinePainter(this.values, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    if (values.length < 2) return;
    final minV = values.reduce((a, b) => a < b ? a : b);
    final maxV = values.reduce((a, b) => a > b ? a : b);
    final span = (maxV - minV).abs() < 1e-9 ? 1.0 : maxV - minV;
    final points = [
      for (var i = 0; i < values.length; i++)
        Offset(
          size.width * i / (values.length - 1),
          size.height - 4 - (values[i] - minV) / span * (size.height - 8),
        ),
    ];

    final line = Path()..moveTo(points.first.dx, points.first.dy);
    for (var i = 1; i < points.length; i++) {
      final p0 = points[i - 1];
      final p1 = points[i];
      final mid = (p0.dx + p1.dx) / 2;
      line.cubicTo(mid, p0.dy, mid, p1.dy, p1.dx, p1.dy);
    }

    final fill = Path.from(line)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();

    canvas.drawPath(
      fill,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [color.withValues(alpha: 0.22), color.withValues(alpha: 0)],
        ).createShader(Offset.zero & size),
    );
    canvas.drawPath(
      line,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(points.last, 4, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _SparklinePainter old) =>
      old.values != values || old.color != color;
}

/// Thin rounded progress bar.
class GlassProgress extends StatelessWidget {
  final double value;
  final Color? color;

  const GlassProgress({super.key, required this.value, this.color});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: LinearProgressIndicator(
        value: value.clamp(0, 1).toDouble(),
        minHeight: 6,
        backgroundColor: Glass.dark(context) ? const Color(0x1AFFFFFF) : const Color(0x140B2545),
        valueColor: AlwaysStoppedAnimation(color ?? AppColors.tradeTeal),
      ),
    );
  }
}

/// Consistent colour for any status word used across modules.
Color statusColor(String status) {
  final s = status.toLowerCase();
  const good = ['active', 'paid', 'delivered', 'won', 'accepted', 'resolved', 'pass', 'passed', 'approved', 'verified', 'clear', 'cleared', 'completed', 'done', 'settled', 'received', 'released', 'low'];
  const bad = ['unpaid', 'overdue', 'rejected', 'cancelled', 'failed', 'fail', 'flagged', 'critical', 'urgent', 'high risk', 'blocked', 'discrepant', 'inactive', 'escalated', 'severe'];
  const info = ['in transit', 'at sea', 'shipped', 'quoted', 'issued', 'open', 'sent'];
  if (bad.any(s.contains)) return AppColors.alertRed;
  if (good.any(s.contains)) return AppColors.successGreen;
  if (info.any(s.contains)) return AppColors.oceanBlue;
  return AppColors.gold;
}
