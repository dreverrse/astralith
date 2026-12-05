import 'dart:math';
import 'package:flutter/material.dart';
import '../theme/astralith_colors.dart';

/// Subtle breathing obsidian radial aura behind hero sections (Login, Home, Cards)
class AmbientAuroraBackdrop extends StatefulWidget {
  const AmbientAuroraBackdrop({
    super.key,
    this.primaryGlow = AstralithColors.solarYellow,
    this.secondaryGlow = AstralithColors.mintEmerald,
    this.intensity = 0.14,
  });

  final Color primaryGlow;
  final Color secondaryGlow;
  final double intensity;

  @override
  State<AmbientAuroraBackdrop> createState() => _AmbientAuroraBackdropState();
}

class _AmbientAuroraBackdropState extends State<AmbientAuroraBackdrop>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 9),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          return CustomPaint(
            painter: _AuroraPainter(
              progress: _controller.value,
              primary: widget.primaryGlow,
              secondary: widget.secondaryGlow,
              intensity: widget.intensity,
            ),
            size: Size.infinite,
          );
        },
      ),
    );
  }
}

class _AuroraPainter extends CustomPainter {
  const _AuroraPainter({
    required this.progress,
    required this.primary,
    required this.secondary,
    required this.intensity,
  });

  final double progress;
  final Color primary;
  final Color secondary;
  final double intensity;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;

    // Base Obsidian Dark vertical gradient
    final basePaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [AstralithColors.obsidianBg, AstralithColors.charcoalBg],
      ).createShader(rect);
    canvas.drawRect(rect, basePaint);

    final angle = progress * 2 * pi;
    final dx1 = cos(angle) * 0.16;
    final dy1 = sin(angle) * 0.08;

    // Orb 1 (top-right solar/card tint)
    final orb1Center = Alignment(0.75 + dx1, -0.68 + dy1);
    final orb1Paint = Paint()
      ..shader = RadialGradient(
        center: orb1Center,
        radius: 0.85,
        colors: [
          primary.withOpacity(intensity),
          primary.withOpacity(0.0),
        ],
      ).createShader(rect);
    canvas.drawRect(rect, orb1Paint);

    // Orb 2 (mid-left mint/cyan tint)
    final orb2Center = Alignment(-0.80 - dx1 * 0.8, -0.20 - dy1);
    final orb2Paint = Paint()
      ..shader = RadialGradient(
        center: orb2Center,
        radius: 0.78,
        colors: [
          secondary.withOpacity(intensity * 0.78),
          secondary.withOpacity(0.0),
        ],
      ).createShader(rect);
    canvas.drawRect(rect, orb2Paint);
  }

  @override
  bool shouldRepaint(covariant _AuroraPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.primary != primary ||
        oldDelegate.secondary != secondary ||
        oldDelegate.intensity != intensity;
  }
}
