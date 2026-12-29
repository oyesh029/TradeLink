import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/intelligence/smart_insights.dart';
import 'glass.dart';

/// Silky-smooth staggered fade + micro-slide entrance that respects reduced
/// motion and completes rapidly so widget tests settle cleanly.
class SmoothReveal extends StatelessWidget {
  const SmoothReveal({
    super.key,
    required this.child,
    this.duration = const Duration(milliseconds: 340),
    this.offsetY = 14.0,
  });

  final Widget child;
  final Duration duration;
  final double offsetY;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0.0, end: 1.0),
      duration: duration,
      curve: Curves.easeOutCubic,
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(
          offset: Offset(0, (1.0 - t) * offsetY),
          child: child,
        ),
      ),
      child: child,
    );
  }
}

/// Smoothly rolls a USD currency value from 0 up to [value].
class AnimatedMoneyCounter extends StatelessWidget {
  const AnimatedMoneyCounter({
    super.key,
    required this.value,
    required this.style,
    this.duration = const Duration(milliseconds: 520),
  });

  final double value;
  final TextStyle style;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context) || value == 0) {
      return Text(money(value), style: style);
    }
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0.0, end: value),
      duration: duration,
      curve: Curves.easeOutCubic,
      builder: (context, animatedValue, _) => Text(
        money(animatedValue),
        style: style,
      ),
    );
  }
}

/// Interactive Liquid Glass proactive intelligence banner cycling live
/// [SmartInsight] recommendations with 1-tap navigation.
class SmartBriefBanner extends StatefulWidget {
  const SmartBriefBanner({
    super.key,
    required this.insights,
    required this.onAction,
  });

  final List<SmartInsight> insights;
  final ValueChanged<SmartInsight> onAction;

  @override
  State<SmartBriefBanner> createState() => _SmartBriefBannerState();
}

class _SmartBriefBannerState extends State<SmartBriefBanner> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    if (widget.insights.isEmpty) return const SizedBox.shrink();
    final safeIdx = _index % widget.insights.length;
    final insight = widget.insights[safeIdx];
    final hasNext = widget.insights.length > 1;

    return GlassCard(
      radius: 22,
      tint: insight.accent,
      padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
      onTap: () => widget.onAction(insight),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: insight.accent.withValues(alpha: Glass.dark(context) ? 0.24 : 0.14),
              borderRadius: BorderRadius.circular(13),
              border: Border.all(color: insight.accent.withValues(alpha: 0.38)),
            ),
            child: Icon(insight.icon, size: 20, color: insight.accent),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              child: Column(
                key: ValueKey('${insight.kind}-$safeIdx'),
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          insight.badge,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.1,
                            color: insight.accent,
                          ),
                        ),
                      ),
                      if (hasNext) ...[
                        const SizedBox(width: 6),
                        Text(
                          '${safeIdx + 1}/${widget.insights.length}',
                          style: TextStyle(fontSize: 9.5, color: Glass.muted(context)),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    insight.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: Glass.text(context),
                    ),
                  ),
                  Text(
                    insight.subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11.5, color: Glass.muted(context)),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
          if (hasNext)
            IconButton(
              icon: const Icon(Icons.chevron_right_rounded, size: 20),
              tooltip: 'Next insight',
              visualDensity: VisualDensity.compact,
              onPressed: () {
                HapticFeedback.selectionClick();
                setState(() => _index = (_index + 1) % widget.insights.length);
              },
            ),
          FilledButton(
            onPressed: () => widget.onAction(insight),
            style: FilledButton.styleFrom(
              backgroundColor: insight.accent,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
            child: Text(
              insight.actionLabel,
              style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}
