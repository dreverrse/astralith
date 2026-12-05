import 'package:flutter/material.dart';
import '../theme/astralith_colors.dart';

/// Clean, minimalist Obsidian Dark background (zero neon glow, zero repaint cost).
class AmbientAuroraBackdrop extends StatelessWidget {
  const AmbientAuroraBackdrop({
    super.key,
    this.primaryGlow = AstralithColors.obsidianBg,
    this.secondaryGlow = AstralithColors.charcoalBg,
    this.intensity = 0.0,
  });

  final Color primaryGlow;
  final Color secondaryGlow;
  final double intensity;

  @override
  Widget build(BuildContext context) {
    return const DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xFF101012),
            Color(0xFF161619),
          ],
        ),
      ),
    );
  }
}
