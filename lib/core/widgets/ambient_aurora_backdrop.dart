import 'package:flutter/material.dart';
import '../theme/astralith_colors.dart';

/// Clean, minimalist OLED Dark / Soft Light canvas backdrop (zero neon glow, zero repaint cost).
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
    final p = AstralithPalette.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: p.bg,
      ),
    );
  }
}
