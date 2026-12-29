import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../theme/app_colors.dart';
import 'glass.dart';

/// Compact drag handle icon that initiates instant mouse OR touch dragging
/// without conflicting with list scrolling or row taps.
class GlassDragHandle<T extends Object> extends StatelessWidget {
  const GlassDragHandle({
    super.key,
    required this.data,
    required this.feedbackTitle,
    this.feedbackIcon = Icons.drag_indicator_rounded,
    this.accent = AppColors.tradeTeal,
    this.onDragStarted,
    this.onDragEnd,
    this.tooltip = 'Drag to move',
  });

  final T data;
  final String feedbackTitle;
  final IconData feedbackIcon;
  final Color accent;
  final VoidCallback? onDragStarted;
  final DragEndCallback? onDragEnd;
  final String tooltip;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: MouseRegion(
        cursor: SystemMouseCursors.grab,
        child: Draggable<T>(
          data: data,
          onDragStarted: () {
            HapticFeedback.lightImpact();
            onDragStarted?.call();
          },
          onDragEnd: onDragEnd,
          feedback: Material(
            color: Colors.transparent,
            child: _DragFeedbackChip(
              title: feedbackTitle,
              icon: feedbackIcon,
              accent: accent,
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
            child: Icon(
              Icons.drag_indicator_rounded,
              size: 18,
              color: Glass.muted(context).withValues(alpha: 0.7),
            ),
          ),
        ),
      ),
    );
  }
}

class _DragFeedbackChip extends StatelessWidget {
  const _DragFeedbackChip({
    required this.title,
    required this.icon,
    required this.accent,
  });

  final String title;
  final IconData icon;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 240),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: AppColors.deepNavy.withValues(alpha: 0.94),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: accent, width: 1.4),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.3),
              blurRadius: 18,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 17, color: accent),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Interactive drop target pill used for filter/stage/category headers.
class DropTargetPill<T extends Object> extends StatelessWidget {
  const DropTargetPill({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    required this.onAccept,
    this.canAccept,
    this.accent = AppColors.tradeTeal,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final ValueChanged<T> onAccept;
  final bool Function(T? data)? canAccept;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return DragTarget<T>(
      onWillAcceptWithDetails: (details) =>
          canAccept == null ? true : canAccept!(details.data),
      onAcceptWithDetails: (details) {
        HapticFeedback.mediumImpact();
        onAccept(details.data);
      },
      builder: (context, candidates, _) {
        final hovering = candidates.isNotEmpty;
        return Padding(
          padding: const EdgeInsets.only(right: 8),
          child: GestureDetector(
            onTap: onTap,
            child: AnimatedScale(
              scale: hovering ? 1.07 : 1.0,
              duration: const Duration(milliseconds: 140),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 9),
                decoration: BoxDecoration(
                  color: hovering
                      ? accent.withValues(alpha: 0.25)
                      : (selected ? Glass.accent(context) : Glass.fill(context)),
                  borderRadius: BorderRadius.circular(30),
                  border: Border.all(
                    color: hovering
                        ? accent
                        : (selected ? Colors.transparent : Glass.stroke(context)),
                    width: hovering ? 1.8 : 1.0,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (hovering) ...[
                      Icon(Icons.move_to_inbox_rounded, size: 14, color: accent),
                      const SizedBox(width: 5),
                    ],
                    Text(
                      label,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: hovering
                            ? (Glass.dark(context) ? Colors.white : AppColors.deepNavy)
                            : (selected ? Colors.white : Glass.muted(context)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Highlighted dashed/bordered drop area for sections or quick actions.
class DropZoneBanner<T extends Object> extends StatelessWidget {
  const DropZoneBanner({
    super.key,
    required this.label,
    required this.icon,
    required this.onAccept,
    this.canAccept,
    this.accent = AppColors.tradeTeal,
  });

  final String label;
  final IconData icon;
  final ValueChanged<T> onAccept;
  final bool Function(T? data)? canAccept;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return DragTarget<T>(
      onWillAcceptWithDetails: (details) =>
          canAccept == null ? true : canAccept!(details.data),
      onAcceptWithDetails: (details) {
        HapticFeedback.mediumImpact();
        onAccept(details.data);
      },
      builder: (context, candidates, _) {
        final hovering = candidates.isNotEmpty;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: hovering
                ? accent.withValues(alpha: 0.22)
                : accent.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: hovering ? accent : accent.withValues(alpha: 0.4),
              width: hovering ? 1.8 : 1.0,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 17, color: accent),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: Glass.text(context),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
