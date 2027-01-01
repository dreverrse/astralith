import 'dart:ui';
import 'package:flutter/material.dart';
import '../../../core/theme/astralith_colors.dart';
import '../../../core/utils/haptics.dart';
import '../../../core/widgets/astralith_icon.dart';
import '../../../core/widgets/spring_pressable.dart';

/// Ultra-fast 120 FPS Adaptive Frosted Glass Bottom Dock:
/// - Dark Mode: True Dark Blur Glassmorphism (smoky frosted dark glass + specular hairline)
/// - Light Mode: Airy Light Frosted Glass (milky translucent blur + soft shadow)
/// - Left: Symmetric 3-tab frosted pill (Insights · Home · Wallet) with continuous sliding pill
/// - Right: Dedicated circular Astra AI button framed in a matching frosted glass ring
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

    final glassGradient = p.isDark
        ? const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xA61E1E24), Color(0xC20D0D11)],
          )
        : const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xCCFFFFFF), Color(0xB3EEF0F5)],
          );
    final glassBorder = p.isDark
        ? Colors.white.withOpacity(0.17)
        : Colors.black.withOpacity(0.08);
    final glassShadow = [
      BoxShadow(
        color: p.isDark
            ? const Color(0x88000000)
            : const Color(0x1E000000),
        blurRadius: 26,
        offset: const Offset(0, 10),
      ),
    ];

    return RepaintBoundary(
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.only(bottom: 14),
        child: Center(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              // 1. Symmetric 3-Tab Adaptive Frosted Blur Glass Pill
              DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(34),
                  boxShadow: glassShadow,
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(34),
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
                    child: Container(
                      height: 60,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        gradient: glassGradient,
                        borderRadius: BorderRadius.circular(34),
                        border: Border.all(
                          color: glassBorder,
                          width: 1.0,
                        ),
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
                                  tabIndex: 0,
                                  activeIcon: AwesomeIcon.insights,
                                  inactiveIcon: AwesomeIcon.insightsLinear,
                                  proximity: (1.0 - (pos - 0.0).abs())
                                      .clamp(0.0, 1.0),
                                  palette: p,
                                  onTap: () {
                                    AstralithHaptics.light();
                                    onSelect(0);
                                  },
                                ),
                                const SizedBox(width: _itemGap),
                                _DockIcon(
                                  tabIndex: 1,
                                  activeIcon: AwesomeIcon.home,
                                  inactiveIcon: AwesomeIcon.homeLinear,
                                  proximity: (1.0 - (pos - 1.0).abs())
                                      .clamp(0.0, 1.0),
                                  palette: p,
                                  onTap: () {
                                    AstralithHaptics.light();
                                    onSelect(1);
                                  },
                                ),
                                const SizedBox(width: _itemGap),
                                _DockIcon(
                                  key: cardsTabKey,
                                  tabIndex: 2,
                                  activeIcon: AwesomeIcon.cards,
                                  inactiveIcon: AwesomeIcon.cardsLinear,
                                  proximity: (1.0 - (pos - 2.0).abs())
                                      .clamp(0.0, 1.0),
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
                  ),
                ),
              ),

              // 2. Dedicated Split Astra AI Button in Matching Frosted Glass Ring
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
                      child: DecoratedBox(
                        key: quickActionKey,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          boxShadow: glassShadow,
                        ),
                        child: ClipOval(
                          child: BackdropFilter(
                            filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
                            child: Container(
                              width: 60,
                              height: 60,
                              padding: const EdgeInsets.all(4),
                              decoration: BoxDecoration(
                                gradient: glassGradient,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: glassBorder,
                                  width: 1.0,
                                ),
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

/// CRED-inspired (1262924467) tactile destination micro-interaction per dock tab.
class _DockIcon extends StatelessWidget {
  const _DockIcon({
    super.key,
    required this.tabIndex,
    required this.activeIcon,
    required this.inactiveIcon,
    required this.proximity,
    required this.palette,
    required this.onTap,
  });

  final int tabIndex;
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
    final reduced = MediaQuery.disableAnimationsOf(context);
    final isActive = proximity >= 0.55;

    // Distinct tactile signature per tab: Insights lifts, Home pops, Cards fans slightly
    final double scale = reduced ? 1.0 : (isActive ? 1.08 : 0.96);
    final double liftY = reduced
        ? 0.0
        : (tabIndex == 0 && isActive ? -1.5 : 0.0);
    final double tiltRad = reduced
        ? 0.0
        : (tabIndex == 2 && isActive ? -0.08 : 0.0);

    return SpringPressable(
      pressedScale: 0.88,
      onTap: onTap,
      child: SizedBox(
        width: FloatingPillDock._itemWidth,
        height: FloatingPillDock._itemHeight,
        child: Center(
          child: AnimatedScale(
            scale: scale,
            duration: const Duration(milliseconds: 240),
            curve: Curves.easeOutBack,
            child: TweenAnimationBuilder<double>(
              tween: Tween<double>(end: tiltRad),
              duration: const Duration(milliseconds: 260),
              curve: Curves.easeOutBack,
              builder: (_, angle, child) => Transform.translate(
                offset: Offset(0, liftY),
                child: Transform.rotate(angle: angle, child: child),
              ),
              child: AstralithIcon(
                proximity >= 0.5 ? activeIcon : inactiveIcon,
                size: 22.5,
                color: iconColor,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
