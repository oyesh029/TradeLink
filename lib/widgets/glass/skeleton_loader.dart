import 'package:flutter/material.dart';

import 'glass.dart';

/// Fixed-dimension shimmer block used in skeleton loaders so loading states
/// match final rendered geometry and prevent Cumulative Layout Shift (CLS).
class SkeletonBox extends StatefulWidget {
  const SkeletonBox({
    super.key,
    this.width,
    required this.height,
    this.radius = 10,
  });

  final double? width;
  final double height;
  final double radius;

  @override
  State<SkeletonBox> createState() => _SkeletonBoxState();
}

class _SkeletonBoxState extends State<SkeletonBox>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    if (disableAnimations) {
      _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Glass.dark(context);
    final base = isDark ? const Color(0xFF1E2B45) : const Color(0xFFDCE4EE);
    final highlight = isDark ? const Color(0xFF2B3D5E) : const Color(0xFFEEF3F8);

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final color = Color.lerp(base, highlight, _controller.value) ?? base;
        return Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(widget.radius),
          ),
        );
      },
    );
  }
}

/// Skeleton row matching the exact height and padding of `_ClientRow` /
/// [GlassTile] to eliminate layout shift when data arrives.
class SkeletonListTile extends StatelessWidget {
  const SkeletonListTile({super.key, this.height = 68});

  final double height;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: SizedBox(
        height: height,
        child: GlassCard(
          blur: false,
          radius: 18,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: const Row(
            children: [
              SkeletonBox(width: 42, height: 42, radius: 14),
              SizedBox(width: 14),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SkeletonBox(width: 160, height: 14, radius: 6),
                    SizedBox(height: 8),
                    SkeletonBox(width: 110, height: 11, radius: 6),
                  ],
                ),
              ),
              SizedBox(width: 12),
              SkeletonBox(width: 44, height: 22, radius: 12),
            ],
          ),
        ),
      ),
    );
  }
}

/// Full list skeleton placeholder for clients, suppliers, orders, and searches.
class SkeletonList extends StatelessWidget {
  const SkeletonList({
    super.key,
    this.itemCount = 6,
    this.padding = const EdgeInsets.fromLTRB(20, 4, 20, 100),
    this.tileHeight = 68,
  });

  final int itemCount;
  final EdgeInsetsGeometry padding;
  final double tileHeight;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Loading items',
      child: ListView.builder(
        padding: padding,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: itemCount,
        itemBuilder: (context, index) => SkeletonListTile(height: tileHeight),
      ),
    );
  }
}

/// Fixed-aspect skeleton card grid matching dashboard KPI cards.
class SkeletonCardGrid extends StatelessWidget {
  const SkeletonCardGrid({super.key, this.count = 4, this.height = 112});

  final int count;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: [
        for (var i = 0; i < count; i++)
          SizedBox(
            width: 160,
            height: height,
            child: const GlassCard(
              blur: false,
              padding: EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SkeletonBox(width: 24, height: 24, radius: 8),
                  Spacer(),
                  SkeletonBox(width: 84, height: 20, radius: 6),
                  SizedBox(height: 6),
                  SkeletonBox(width: 64, height: 11, radius: 6),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
