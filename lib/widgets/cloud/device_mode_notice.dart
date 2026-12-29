import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../glass/glass.dart';

/// Small, calm banner shown when a module has switched from the cloud to
/// this device. Hidden while the cloud works.
class DeviceModeNotice extends StatelessWidget {
  final ValueListenable<String?>? reason;
  final VoidCallback? onRetry;
  final EdgeInsetsGeometry margin;

  const DeviceModeNotice({
    super.key,
    required this.reason,
    this.onRetry,
    this.margin = const EdgeInsets.only(bottom: 12),
  });

  @override
  Widget build(BuildContext context) {
    final source = reason;
    if (source == null) return const SizedBox.shrink();
    return ValueListenableBuilder<String?>(
      valueListenable: source,
      builder: (context, why, _) {
        if (why == null) return const SizedBox.shrink();
        return Padding(
          padding: margin,
          child: GlassCard(
            blur: false,
            radius: 16,
            padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
            child: Row(
              children: [
                const Icon(Icons.phone_android_rounded, size: 18, color: AppColors.tradeTeal),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Saved on this device',
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Glass.text(context)),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        why,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 11.5, color: Glass.muted(context)),
                      ),
                    ],
                  ),
                ),
                if (onRetry != null) TextButton(onPressed: onRetry, child: const Text('Retry cloud')),
              ],
            ),
          ),
        );
      },
    );
  }
}
