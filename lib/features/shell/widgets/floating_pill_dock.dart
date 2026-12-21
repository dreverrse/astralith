import 'package:flutter/material.dart';
import '../../../core/theme/astralith_colors.dart';
import '../../../core/utils/haptics.dart';
import '../../../core/widgets/astralith_icon.dart';
import '../../../core/widgets/spring_pressable.dart';

/// Ultra-fast 120 FPS Split Glass Bottom Dock (Opsi A):
/// - Left: Symmetric 3-tab frosted pill (Insights · Home · Wallet) with continuous sliding pill
/// - Right: Dedicated circular Astra AI logo button in thumb reach (tap = Astra AI, long-press = Quick Hub)
/// Adapts seamlessly to True OLED Dark & crisp Light Mode.
class FloatingPillDock extends StatelessWidget {
  const FloatingPillDock({
    super.key,
    required this.activeIndex,
    required this.onSelect,
    this.pagePosition,
    this.insightsTabKey,
    this.cardsTabKey,
    this.quickActionKey,
    this.onQuickAction,
    this.onQuickActionLongPress,
  });

  final int activeIndex;
  final ValueChanged<int> onSelect;
  final double? pagePosition;
  final Key? insightsTabKey;
  final Key? cardsTabKey;
  final Key? quickActionKey;
  final VoidCallback? onQuickAction;
  final VoidCallback? onQuickActionLongPress;

  static const double _itemWidth = 56.0;
  static const double _itemGap = 6.0;
  static const double _itemHeight = 46.0;

  @override
  Widget build(BuildContext context) {
    final p = AstralithPalette.of(context);
    final pos = (pagePosition ?? activeIndex.toDouble()).clamp(0.0, 2.0);
    final pillLeft = pos * (_itemWidth + _itemGap);

    return RepaintBoundary(
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.only(bottom: 14),
        child: Center(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              // 1. Symmetric 3-Tab Frosted Pill
              Container(
                height: 60,
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 7),
                decoration: BoxDecoration(
                  color: p.dockBg,
                  borderRadius: BorderRadius.circular(34),
                  border: Border.all(
                    color: p.dockBorder,
                    width: 1,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: p.isDark
                          ? const Color(0x88000000)
                          : const Color(0x1C000000),
                      blurRadius: 24,
                      offset: const Offset(0, 8),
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
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: p.pillActiveBg,
                            borderRadius: const BorderRadius.all(
                              Radius.circular(24),
                            ),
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
                            palette: p,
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
                            palette: p,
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
                            palette: p,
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

              // 2. Dedicated Split Astra AI Logo Button (tap = Astra AI, long-press = Quick Actions)
              if (onQuickAction != null) ...[
                const SizedBox(width: 12),
                Tooltip(
                  message: 'Astra AI',
                  child: GestureDetector(
                    onLongPress: onQuickActionLongPress != null
                        ? () {
                            AstralithHaptics.medium();
                            onQuickActionLongPress!();
                          }
                        : null,
                    child: SpringPressable(
                      pressedScale: 0.90,
                      onTap: () {
                        AstralithHaptics.light();
                        onQuickAction!();
                      },
                      child: Container(
                        key: quickActionKey,
                        width: 60,
                        height: 60,
                        decoration: BoxDecoration(
                          color: Colors.black,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: p.isDark
                                ? Colors.white.withOpacity(0.24)
                                : Colors.black.withOpacity(0.16),
                            width: 1.2,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: p.isDark
                                  ? const Color(0x99000000)
                                  : const Color(0x28000000),
                              blurRadius: 20,
                              offset: const Offset(0, 8),
                            ),
                          ],
                        ),
                        child: ClipOval(
                          child: Image.asset(
                            'assets/images/astra_ai_icon.jpg',
                            fit: BoxFit.cover,
                            filterQuality: FilterQuality.high,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ],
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
    required this.palette,
    required this.onTap,
  });

  final AwesomeIcon activeIcon;
  final AwesomeIcon inactiveIcon;
  final double proximity;
  final AstralithPalette palette;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final inactiveColor = palette.isDark
        ? Colors.white.withOpacity(0.62)
        : palette.inkSecondary;
    final iconColor = Color.lerp(
      inactiveColor,
      palette.pillActiveInk,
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
            size: 22.5,
            color: iconColor,
          ),
        ),
      ),
    );
  }
}
