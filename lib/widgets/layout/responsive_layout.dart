import 'package:flutter/material.dart';

/// Material 3 window size classes for responsive mobile, tablet, and desktop layouts.
enum WindowSizeClass { compact, medium, expanded }

class ResponsiveBreakpoints {
  ResponsiveBreakpoints._();

  static const double compactMax = 599;
  static const double mediumMax = 1023;
  static const double railThreshold = 840;

  static WindowSizeClass ofWidth(double width) {
    if (width <= compactMax) return WindowSizeClass.compact;
    if (width <= mediumMax) return WindowSizeClass.medium;
    return WindowSizeClass.expanded;
  }

  static WindowSizeClass of(BuildContext context) =>
      ofWidth(MediaQuery.sizeOf(context).width);

  static bool useNavigationRail(BuildContext context) =>
      MediaQuery.sizeOf(context).width >= railThreshold;

  static int gridColumnsForWidth(double width, {int maxColumns = 3}) {
    if (width >= 1100) return maxColumns;
    if (width >= 680) return maxColumns >= 2 ? 2 : 1;
    return 1;
  }
}

/// Renders distinct layouts for compact (phone), medium (tablet), and
/// expanded (desktop/web) widths using [LayoutBuilder].
class ResponsiveLayout extends StatelessWidget {
  const ResponsiveLayout({
    super.key,
    required this.compact,
    this.medium,
    this.expanded,
  });

  final WidgetBuilder compact;
  final WidgetBuilder? medium;
  final WidgetBuilder? expanded;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final sizeClass = ResponsiveBreakpoints.ofWidth(constraints.maxWidth);
        return switch (sizeClass) {
          WindowSizeClass.expanded => (expanded ?? medium ?? compact)(context),
          WindowSizeClass.medium => (medium ?? compact)(context),
          WindowSizeClass.compact => compact(context),
        };
      },
    );
  }
}

/// Centers content with a comfortable maximum reading width on large screens
/// while staying edge-to-edge on phones.
class AdaptiveContentFrame extends StatelessWidget {
  const AdaptiveContentFrame({
    super.key,
    required this.child,
    this.maxWidth = 960,
  });

  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: child,
      ),
    );
  }
}
