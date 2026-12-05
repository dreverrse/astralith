import 'package:flutter/material.dart';
import '../../../core/theme/astralith_colors.dart';
import '../../../core/theme/astralith_theme.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/widgets/merchant_avatar.dart';
import '../../../core/widgets/spring_pressable.dart';
import '../../../data/models/transaction_record.dart';

/// Dark glassmorphic Spending Summary Widget with merchant icon cluster + "+N" badge (PRD 5.1.3)
class SpendingSummaryWidget extends StatelessWidget {
  const SpendingSummaryWidget({
    super.key,
    required this.label,
    required this.monthlySpending,
    required this.currency,
    required this.topMerchants,
    required this.onTap,
  });

  final String label;
  final double monthlySpending;
  final String currency;
  final List<TransactionRecord> topMerchants;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final displayIcons = topMerchants.take(3).toList();
    final extraCount = (topMerchants.length - displayIcons.length).clamp(0, 99);

    return SpringPressable(
      pressedScale: 0.97,
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 20),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        decoration: BoxDecoration(
          color: AstralithColors.glassFill,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: AstralithColors.glassBorder, width: 1),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: const TextStyle(
                      color: AstralithColors.mutedDarkText,
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 4),
                  TweenAnimationBuilder<double>(
                    tween: Tween<double>(end: monthlySpending),
                    duration: const Duration(milliseconds: 480),
                    curve: Curves.easeOutExpo,
                    builder: (_, animatedVal, __) => Text(
                      CurrencyFormatter.formatInline(
                        animatedVal,
                        currency: currency,
                      ),
                      style: AstralithTheme.numericStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        color: AstralithColors.pureWhite,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            // Merchant icon cluster + "+N" badge
            SizedBox(
              height: 36,
              width: (displayIcons.length * 24.0) + (extraCount > 0 ? 36 : 16),
              child: Stack(
                alignment: Alignment.centerRight,
                children: [
                  for (int i = 0; i < displayIcons.length; i++)
                    Positioned(
                      right: (extraCount > 0 ? 28.0 : 0.0) +
                          ((displayIcons.length - 1 - i) * 22.0),
                      child: MerchantAvatar(
                        name: displayIcons[i].merchantName,
                        category: displayIcons[i].category,
                        size: 34,
                        borderColor: AstralithColors.charcoalBg,
                      ),
                    ),
                  if (extraCount > 0)
                    Positioned(
                      right: 0,
                      child: Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: AstralithColors.darkSurfaceElevated,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: AstralithColors.charcoalBg,
                            width: 1.5,
                          ),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          '+$extraCount',
                          style: const TextStyle(
                            color: AstralithColors.pureWhite,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            Icon(
              Icons.chevron_right_rounded,
              color: Colors.white.withOpacity(0.45),
              size: 20,
            ),
          ],
        ),
      ),
    );
  }
}
