import 'package:flutter/material.dart';
import '../../../core/theme/astralith_colors.dart';
import '../../../core/utils/haptics.dart';
import '../../../core/widgets/astralith_icon.dart';
import '../../../core/widgets/spring_pressable.dart';

/// Ultra-fast 120 FPS Floating Bottom Pill Dock without heavy BackdropFilter readback lag.
/// Uses frosted-obsidian layered gradient + continuous sliding pill indicator.
class FloatingPillDock extends StatelessWidget {
  const FloatingPillDock({
    super.key,
    required this.activeIndex,
    required this.onSelect,
    this.pagePosition,
    this.insightsTabKey,
    this.cardsTabKey,
  });

  final int activeIndex;
  final ValueChanged<int> onSelect;
  final double? pagePosition;
  final Key? insightsTabKey;
  final Key? cardsTabKey;

  static const double _itemWidth = 58.0;
  static const double _itemGap = 8.0;
  static const double _itemHeight = 48.0;

  @override
  Widget build(BuildContext context) {
    final pos = (pagePosition ?? activeIndex.toDouble()).clamp(0.0, 2.0);
    final pillLeft = pos * (_itemWidth + _itemGap);

    return RepaintBoundary(
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.only(bottom: 14),
        child: Center(
          child: Container(
            height: 62,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xF5242428), Color(0xF8151518)],
              ),
              borderRadius: BorderRadius.circular(36),
              border: Border.all(
                color: Colors.white.withOpacity(0.14),
                width: 1,
              ),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x70000000),
                  blurRadius: 20,
                  offset: Offset(0, 8),
                ),
              ],
            ),
            child: SizedBox(
              width: (_itemWidth * 3) + (_itemGap * 2),
              height: _itemHeight,
              child: Stack(
                children: [
                  Positioned(
                    left: pillLeft,
                    top: 0,
                    bottom: 0,
                    width: _itemWidth,
                    child: const DecoratedBox(
                      decoration: BoxDecoration(
                        color: AstralithColors.pureWhite,
                        borderRadius: BorderRadius.all(Radius.circular(26)),
                      ),
                    ),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _DockIcon(
                        key: insightsTabKey,
                        activeIcon: AwesomeIcon.insights,
                        inactiveIcon: AwesomeIcon.insightsLinear,
                        proximity: (1.0 - (pos - 0.0).abs()).clamp(0.0, 1.0),
                        onTap: () {
                          AstralithHaptics.light();
                          onSelect(0);
                        },
                      ),
                      const SizedBox(width: _itemGap),
                      _DockIcon(
                        activeIcon: AwesomeIcon.home,
                        inactiveIcon: AwesomeIcon.homeLinear,
                        proximity: (1.0 - (pos - 1.0).abs()).clamp(0.0, 1.0),
                        onTap: () {
                          AstralithHaptics.light();
                          onSelect(1);
                        },
                      ),
                      const SizedBox(width: _itemGap),
                      _DockIcon(
                        key: cardsTabKey,
                        activeIcon: AwesomeIcon.cards,
                        inactiveIcon: AwesomeIcon.cardsLinear,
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
    );
  }
}

class _DockIcon extends StatelessWidget {
  const _DockIcon({
    super.key,
    required this.activeIcon,
    required this.inactiveIcon,
    required this.proximity,
    required this.onTap,
  });

  final AwesomeIcon activeIcon;
  final AwesomeIcon inactiveIcon;
  final double proximity;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final iconColor = Color.lerp(
      Colors.white.withOpacity(0.68),
      AstralithColors.obsidianBg,
      proximity,
    )!;

    return SpringPressable(
      pressedScale: 0.90,
      onTap: onTap,
      child: SizedBox(
        width: FloatingPillDock._itemWidth,
        height: FloatingPillDock._itemHeight,
        child: Center(
          child: AstralithIcon(
            proximity >= 0.5 ? activeIcon : inactiveIcon,
            size: 23,
            color: iconColor,
          ),
        ),
      ),
    );
  }
}
