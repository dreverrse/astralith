import 'package:flutter/material.dart';
import '../theme/astralith_colors.dart';

/// Circular merchant/recipient badge with optional wallet color-coded dot (PRD 1.3 & 5.1)
class MerchantAvatar extends StatelessWidget {
  const MerchantAvatar({
    super.key,
    required this.name,
    this.category,
    this.dotColor,
    this.size = 44,
    this.backgroundColor,
    this.foregroundColor,
    this.borderColor,
  });

  final String name;
  final String? category;
  final Color? dotColor;
  final double size;
  final Color? backgroundColor;
  final Color? foregroundColor;
  final Color? borderColor;

  static IconData? iconForCategoryOrMerchant(String name, String? category) {
    final lower = '${name.toLowerCase()} ${(category ?? '').toLowerCase()}';
    if (lower.contains('apple') || lower.contains('tech')) return Icons.devices_rounded;
    if (lower.contains('coffee') || lower.contains('starbucks')) return Icons.coffee_rounded;
    if (lower.contains('food') || lower.contains('grocer') || lower.contains('dining')) {
      return Icons.restaurant_rounded;
    }
    if (lower.contains('uber') || lower.contains('transport') || lower.contains('transit')) {
      return Icons.directions_car_rounded;
    }
    if (lower.contains('airbnb') || lower.contains('travel') || lower.contains('flight')) {
      return Icons.flight_takeoff_rounded;
    }
    if (lower.contains('cloud') || lower.contains('saas') || lower.contains('spotify') || lower.contains('sub')) {
      return Icons.subscriptions_rounded;
    }
    if (lower.contains('freelance') || lower.contains('studio') || lower.contains('salary') || lower.contains('income')) {
      return Icons.arrow_downward_rounded;
    }
    if (lower.contains('cash')) return Icons.payments_rounded;
    if (lower.contains('transfer') || lower.contains('vault') || lower.contains('pocket')) {
      return Icons.swap_horiz_rounded;
    }
    return null;
  }

  static Color tintForName(String name) {
    const palette = [
      Color(0xFF1C1C1E),
      Color(0xFF2C2C2E),
      Color(0xFF1D3557),
      Color(0xFF2A4D3E),
      Color(0xFF4A2C40),
      Color(0xFF3E3122),
    ];
    final hash = name.codeUnits.fold<int>(0, (acc, c) => acc + c);
    return palette[hash % palette.length];
  }

  String get _initials {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return 'A';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return (parts.first.substring(0, 1) + parts.last.substring(0, 1)).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final icon = iconForCategoryOrMerchant(name, category);
    final bg = backgroundColor ?? tintForName(name);
    final fg = foregroundColor ?? AstralithColors.pureWhite;

    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              color: bg,
              shape: BoxShape.circle,
              border: borderColor != null
                  ? Border.all(color: borderColor!, width: 1.5)
                  : null,
            ),
            alignment: Alignment.center,
            child: icon != null
                ? Icon(icon, color: fg, size: size * 0.46)
                : Text(
                    _initials,
                    style: TextStyle(
                      color: fg,
                      fontWeight: FontWeight.w700,
                      fontSize: size * 0.34,
                    ),
                  ),
          ),
          if (dotColor != null)
            Positioned(
              right: -1,
              bottom: -1,
              child: Container(
                width: size * 0.30,
                height: size * 0.30,
                decoration: BoxDecoration(
                  color: dotColor,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: AstralithColors.pureWhite,
                    width: 2,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
