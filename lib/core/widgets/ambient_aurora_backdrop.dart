import 'package:flutter/material.dart';
import '../theme/astralith_colors.dart';

/// Zero-overhead static Obsidian Dark ambient glow backdrop wrapped in RepaintBoundary.
/// Eliminates continuous 60FPS full-screen gradient repaints for locked 60/120FPS navigation.
class AmbientAuroraBackdrop extends StatelessWidget {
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
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: const [
              AstralithColors.obsidianBg,
              AstralithColors.charcoalBg,
            ],
          ),
        ),
        child: CustomPaint(
          painter: _StaticAuroraPainter(
            primary: primaryGlow,
            secondary: secondaryGlow,
            intensity: intensity,
          ),
          size: Size.infinite,
        ),
      ),
    );
  }
}

class _StaticAuroraPainter extends CustomPainter {
  const _StaticAuroraPainter({
    required this.primary,
    required this.secondary,
    required this.intensity,
  });

  final Color primary;
  final Color secondary;
  final double intensity;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;

    final orb1Paint = Paint()
      ..shader = RadialGradient(
        center: const Alignment(0.78, -0.72),
        radius: 0.85,
        colors: [
          primary.withOpacity(intensity),
          primary.withOpacity(0.0),
        ],
      ).createShader(rect);
    canvas.drawRect(rect, orb1Paint);

    final orb2Paint = Paint()
      ..shader = RadialGradient(
        center: const Alignment(-0.82, -0.18),
        radius: 0.78,
        colors: [
          secondary.withOpacity(intensity * 0.72),
          secondary.withOpacity(0.0),
        ],
      ).createShader(rect);
    canvas.drawRect(rect, orb2Paint);
  }

  @override
  bool shouldRepaint(covariant _StaticAuroraPainter oldDelegate) {
    return oldDelegate.primary != primary ||
        oldDelegate.secondary != secondary ||
        oldDelegate.intensity != intensity;
  }
}
