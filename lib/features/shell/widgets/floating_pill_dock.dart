import 'dart:ui';
import 'package:flutter/material.dart';
import '../../../core/theme/astralith_colors.dart';
import '../../../core/utils/haptics.dart';

/// Floating Bottom Pill Dock with 3 primary icons (PRD Section 4.1):
/// 0: Insights / Menu (4-dot grid), 1: Home / Dashboard, 2: Cards / Wallets
class FloatingPillDock extends StatelessWidget {
  const FloatingPillDock({
    super.key,
    required this.activeIndex,
    required this.onSelect,
  });

  final int activeIndex;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.only(bottom: 14),
      child: Center(
        child: ClipRRect(
          borderRadius: BorderRadius.circular(36),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
            child: Container(
              height: 62,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0xD91A1A1D),
                borderRadius: BorderRadius.circular(36),
                border: Border.all(
                  color: Colors.white.withOpacity(0.12),
                  width: 1,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.38),
                    blurRadius: 24,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _DockItem(
                    icon: Icons.grid_view_rounded,
                    isActive: activeIndex == 0,
                    onTap: () {
                      AstralithHaptics.light();
                      onSelect(0);
                    },
                  ),
                  const SizedBox(width: 8),
                  _DockItem(
                    icon: Icons.home_rounded,
                    isActive: activeIndex == 1,
                    onTap: () {
                      AstralithHaptics.light();
                      onSelect(1);
                    },
                  ),
                  const SizedBox(width: 8),
                  _DockItem(
                    icon: Icons.credit_card_rounded,
                    isActive: activeIndex == 2,
                    onTap: () {
                      AstralithHaptics.light();
                      onSelect(2);
                    },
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

class _DockItem extends StatelessWidget {
  const _DockItem({
    required this.icon,
    required this.isActive,
    required this.onTap,
  });

  final IconData icon;
  final bool isActive;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOutCubic,
        width: 56,
        height: 48,
        decoration: BoxDecoration(
          color: isActive ? AstralithColors.pureWhite : Colors.transparent,
          borderRadius: BorderRadius.circular(26),
        ),
        child: Icon(
          icon,
          size: 24,
          color: isActive
              ? AstralithColors.obsidianBg
              : Colors.white.withOpacity(0.62),
        ),
      ),
    );
  }
}
