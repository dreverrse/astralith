import 'dart:ui';
import 'package:flutter/material.dart';
import '../../../core/theme/astralith_colors.dart';
import '../../../core/utils/haptics.dart';
import '../../../core/widgets/spring_pressable.dart';

/// Floating Bottom Pill Dock with continuous sliding glass pill indicator (v1.2.0)
/// Tracks live horizontal swipe progress [pagePosition] (0.0 -> 2.0) at 60/120 FPS.
class FloatingPillDock extends StatelessWidget {
  const FloatingPillDock({
    super.key,
    required this.activeIndex,
    required this.onSelect,
    this.pagePosition,
  });

  final int activeIndex;
  final ValueChanged<int> onSelect;
  final double? pagePosition;

  static const double _itemWidth = 58.0;
  static const double _itemGap = 8.0;
  static const double _itemHeight = 48.0;

  @override
  Widget build(BuildContext context) {
    final pos = (pagePosition ?? activeIndex.toDouble()).clamp(0.0, 2.0);
    final pillLeft = pos * (_itemWidth + _itemGap);

    return SafeArea(
      top: false,
      minimum: const EdgeInsets.only(bottom: 14),
      child: Center(
        child: ClipRRect(
          borderRadius: BorderRadius.circular(36),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
            child: Container(
              height: 62,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
              decoration: BoxDecoration(
                color: const Color(0xDE19191C),
                borderRadius: BorderRadius.circular(36),
                border: Border.all(
                  color: Colors.white.withOpacity(0.14),
                  width: 1,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.42),
                    blurRadius: 28,
                    offset: const Offset(0, 12),
                  ),
                ],
              ),
              child: SizedBox(
                width: (_itemWidth * 3) + (_itemGap * 2),
                height: _itemHeight,
                child: Stack(
                  children: [
                    // Continuous sliding white pill highlight
                    Positioned(
                      left: pillLeft,
                      top: 0,
                      bottom: 0,
                      width: _itemWidth,
                      child: Container(
                        decoration: BoxDecoration(
                          color: AstralithColors.pureWhite,
                          borderRadius: BorderRadius.circular(26),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.white.withOpacity(0.24),
                              blurRadius: 14,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _DockIcon(
                          icon: Icons.grid_view_rounded,
                          proximity: (1.0 - (pos - 0.0).abs()).clamp(0.0, 1.0),
                          onTap: () {
                            AstralithHaptics.light();
                            onSelect(0);
                          },
                        ),
                        const SizedBox(width: _itemGap),
                        _DockIcon(
                          icon: Icons.home_rounded,
                          proximity: (1.0 - (pos - 1.0).abs()).clamp(0.0, 1.0),
                          onTap: () {
                            AstralithHaptics.light();
                            onSelect(1);
                          },
                        ),
                        const SizedBox(width: _itemGap),
                        _DockIcon(
                          icon: Icons.credit_card_rounded,
                          proximity: (1.0 - (pos - 2.0).abs()).clamp(0.0, 1.0),
                          onTap: () {
                            AstralithHaptics.light();
                            onSelect(2);
                          },
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DockIcon extends StatelessWidget {
  const _DockIcon({
    required this.icon,
    required this.proximity,
    required this.onTap,
  });

  final IconData icon;
  final double proximity;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final iconColor = Color.lerp(
      Colors.white.withOpacity(0.62),
      AstralithColors.obsidianBg,
      proximity,
    )!;

    return SpringPressable(
      pressedScale: 0.88,
      onTap: onTap,
      child: SizedBox(
        width: FloatingPillDock._itemWidth,
        height: FloatingPillDock._itemHeight,
        child: Center(
          child: Transform.scale(
            scale: 1.0 + (proximity * 0.08),
            child: Icon(icon, size: 24, color: iconColor),
          ),
        ),
      ),
    );
  }
}
