import 'package:flutter/material.dart';

/// Adds subtle desktop/web hover lift and cursor affordance with zero layout shift.
class HoverLift extends StatefulWidget {
  const HoverLift({
    super.key,
    required this.child,
    this.lift = -3.0,
    this.scale = 1.01,
    this.enabled = true,
  });

  final Widget child;
  final double lift;
  final double scale;
  final bool enabled;

  @override
  State<HoverLift> createState() => _HoverLiftState();
}

class _HoverLiftState extends State<HoverLift> {
  bool _hovering = false;

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) return widget.child;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovering = true),
      onExit: (_) => setState(() => _hovering = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
        transform: Matrix4.identity()
          ..translateByDouble(0.0, _hovering ? widget.lift : 0.0, 0.0, 1.0)
          ..scaleByDouble(_hovering ? widget.scale : 1.0, _hovering ? widget.scale : 1.0, 1.0, 1.0),
        transformAlignment: Alignment.center,
        child: widget.child,
      ),
    );
  }
}
