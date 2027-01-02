import 'dart:io';

import 'package:flutter/material.dart';

import '../../../services/card_skin_catalog_service.dart';
import '../../../services/hybrid_cdn_cache.dart';

/// Renders a real physical bank card artwork from [CardSkinEntry] using
/// Astralith's Hybrid CDN strategy:
/// - Bundled flagship skins render synchronously in 0 ms via `Image.asset`
/// - Non-bundled CDN skins load from jsDelivr/GitHub CDN and persist to disk cache
/// - Applies a subtle physical glossy sheen & bevel edge highlight so it feels
///   like a real laminated card.
class CardSkinBackdrop extends StatefulWidget {
  const CardSkinBackdrop({
    super.key,
    required this.skin,
    this.borderRadius = const BorderRadius.all(Radius.circular(20)),
    this.shimmerPhase = 0.25,
    this.tilt = Offset.zero,
    this.isFrozen = false,
    this.showSheen = true,
  });

  final CardSkinEntry skin;
  final BorderRadius borderRadius;
  final double shimmerPhase;
  final Offset tilt;
  final bool isFrozen;
  final bool showSheen;

  @override
  State<CardSkinBackdrop> createState() => _CardSkinBackdropState();
}

class _CardSkinBackdropState extends State<CardSkinBackdrop> {
  File? _cachedFile;
  String? _requestedPath;

  @override
  void initState() {
    super.initState();
    _resolveIfNeeded();
  }

  @override
  void didUpdateWidget(covariant CardSkinBackdrop oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.skin.id != widget.skin.id) {
      _cachedFile = null;
      _requestedPath = null;
      _resolveIfNeeded();
    }
  }

  void _resolveIfNeeded() {
    if (widget.skin.isBundled) return;
    final path = widget.skin.cdnPath;
    final hit = HybridCdnCache.peekFile(path);
    if (hit != null && hit.existsSync()) {
      _cachedFile = hit;
      return;
    }
    if (_requestedPath == path) return;
    _requestedPath = path;
    CardSkinCatalogService.resolveSkinFile(widget.skin).then((file) {
      if (!mounted || widget.skin.cdnPath != path) return;
      if (file != null) {
        setState(() => _cachedFile = file);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final fallback = widget.skin.fallbackColors;
    final bundled = widget.skin.bundledAsset;

    return ClipRRect(
      borderRadius: widget.borderRadius,
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Instant gradient base while CDN image caches
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: fallback,
              ),
            ),
          ),

          // Real official bank card artwork (1280x808 Retina HD 1.586:1 WebP)
          if (bundled != null)
            Image.asset(
              bundled,
              fit: BoxFit.cover,
              filterQuality: FilterQuality.high,
              isAntiAlias: true,
              gaplessPlayback: true,
              errorBuilder: (_, __, ___) => const SizedBox.shrink(),
            )
          else if (_cachedFile != null)
            Image.file(
              _cachedFile!,
              fit: BoxFit.cover,
              filterQuality: FilterQuality.high,
              isAntiAlias: true,
              gaplessPlayback: true,
              errorBuilder: (_, __, ___) => const SizedBox.shrink(),
            ),

          // Icy veil when card is frozen
          if (widget.isFrozen)
            DecoratedBox(
              decoration: BoxDecoration(
                color: const Color(0xFF5D92B6).withOpacity(0.45),
              ),
            ),

          // Subtle physical specular sheen + thin glass edge bevel
          if (widget.showSheen)
            IgnorePointer(
              child: CustomPaint(
                painter: _PhysicalSheenPainter(
                  shimmerPhase: widget.shimmerPhase,
                  tilt: widget.tilt,
                  isDarkSurface: widget.skin.isDarkSurface,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _PhysicalSheenPainter extends CustomPainter {
  const _PhysicalSheenPainter({
    required this.shimmerPhase,
    required this.tilt,
    required this.isDarkSurface,
  });

  final double shimmerPhase;
  final Offset tilt;
  final bool isDarkSurface;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;

    // 1. Subtle diagonal laminated gloss streak reacting to shimmer & 3D tilt
    final sweep = (shimmerPhase * 2.4 - 0.7) + tilt.dx * 0.25;
    final sheenPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment(sweep - 0.55, -1.0 + tilt.dy * 0.2),
        end: Alignment(sweep + 0.55, 1.0 + tilt.dy * 0.2),
        stops: const [0.0, 0.44, 0.50, 0.56, 1.0],
        colors: [
          Colors.transparent,
          Colors.white.withOpacity(0.0),
          Colors.white.withOpacity(isDarkSurface ? 0.14 : 0.22),
          Colors.white.withOpacity(0.0),
          Colors.transparent,
        ],
      ).createShader(rect);
    canvas.drawRect(rect, sheenPaint);

    // 2. Micro top-left bevel catchlight for physical card edge depth
    final edgePaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        stops: const [0.0, 0.28, 0.80, 1.0],
        colors: [
          Colors.white.withOpacity(isDarkSurface ? 0.16 : 0.24),
          Colors.transparent,
          Colors.transparent,
          Colors.black.withOpacity(0.18),
        ],
      ).createShader(rect);
    canvas.drawRect(rect, edgePaint);
  }

  @override
  bool shouldRepaint(covariant _PhysicalSheenPainter old) =>
      old.shimmerPhase != shimmerPhase ||
      old.tilt != tilt ||
      old.isDarkSurface != isDarkSurface;
}
