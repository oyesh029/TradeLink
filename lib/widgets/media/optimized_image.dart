import 'package:flutter/material.dart';

import '../glass/skeleton_loader.dart';

/// Transforms an image URL to prefer **WebP** delivery and bounded resize
/// dimensions when served by a supporting CDN (e.g. Supabase Storage image
/// transforms, Cloudinary, Imgix, or our backend proxy).
String buildWebPImageUrl(
  String rawUrl, {
  int? width,
  int quality = 80,
}) {
  final uri = Uri.tryParse(rawUrl.trim());
  if (uri == null || !uri.hasScheme || uri.host.isEmpty) return rawUrl;
  final path = uri.path.toLowerCase();
  // Already WebP or vector SVG.
  if (path.endsWith('.webp') || path.endsWith('.svg')) return rawUrl;

  final isSupabaseRender = path.contains('/storage/v1/object/public/');
  if (isSupabaseRender) {
    final transformedPath = uri.path.replaceFirst(
      '/storage/v1/object/public/',
      '/storage/v1/render/image/public/',
    );
    return uri
        .replace(
          path: transformedPath,
          queryParameters: {
            ...uri.queryParameters,
            'format': 'webp',
            'quality': '$quality',
            if (width != null) 'width': '$width',
          },
        )
        .toString();
  }

  // Append standard format negotiation query for backend/CDN proxy URLs.
  return uri
      .replace(
        queryParameters: {
          ...uri.queryParameters,
          if (!uri.queryParameters.containsKey('format')) 'format': 'webp',
          if (width != null && !uri.queryParameters.containsKey('w')) 'w': '$width',
        },
      )
      .toString();
}

/// Lazy-loaded, WebP-preferring image widget with:
/// * Reserved [aspectRatio] / explicit dimensions (**zero layout shifts**)
/// * Memory-bounded decoding (`cacheWidth` / `cacheHeight`)
/// * Animated shimmer [SkeletonBox] placeholder while loading
/// * Smooth fade-in once decoded
/// * Graceful error fallback icon
class OptimizedImage extends StatelessWidget {
  const OptimizedImage({
    super.key,
    required this.url,
    this.width,
    this.height,
    this.aspectRatio = 16 / 9,
    this.borderRadius = 14,
    this.fit = BoxFit.cover,
    this.preferWebP = true,
    this.cacheWidth,
    this.semanticLabel,
    this.fallbackIcon = Icons.image_outlined,
  });

  final String url;
  final double? width;
  final double? height;
  final double aspectRatio;
  final double borderRadius;
  final BoxFit fit;
  final bool preferWebP;
  final int? cacheWidth;
  final String? semanticLabel;
  final IconData fallbackIcon;

  @override
  Widget build(BuildContext context) {
    final resolvedUrl = preferWebP
        ? buildWebPImageUrl(url, width: cacheWidth ?? width?.round())
        : url;

    Widget content = Image.network(
      resolvedUrl,
      fit: fit,
      semanticLabel: semanticLabel,
      cacheWidth: cacheWidth ?? (width != null ? (width! * 2).round() : 800),
      filterQuality: FilterQuality.medium,
      frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
        if (wasSynchronouslyLoaded) return child;
        return Stack(
          fit: StackFit.expand,
          children: [
            if (frame == null)
              const SkeletonBox(height: double.infinity, radius: 0),
            AnimatedOpacity(
              opacity: frame == null ? 0 : 1,
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOut,
              child: child,
            ),
          ],
        );
      },
      errorBuilder: (context, error, stackTrace) => DecoratedBox(
        decoration: BoxDecoration(
          color: Theme.of(context).brightness == Brightness.dark
              ? const Color(0xFF1A2640)
              : const Color(0xFFE6ECF4),
        ),
        child: Center(
          child: Icon(
            fallbackIcon,
            size: 28,
            color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.45),
          ),
        ),
      ),
    );

    content = ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: content,
    );

    if (width != null && height != null) {
      return SizedBox(width: width, height: height, child: content);
    }
    return SizedBox(
      width: width,
      child: AspectRatio(aspectRatio: aspectRatio, child: content),
    );
  }
}
