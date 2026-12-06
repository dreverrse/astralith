import 'package:flutter/material.dart';
import '../theme/astralith_colors.dart';
import '../theme/astralith_theme.dart';
import '../utils/currency_formatter.dart';

/// Displays tabular money typography with smooth animated rolling numbers
/// and optional bilingual compact suffixes for values >= 10^9 (ID: M/T, EN: B/T).
class AstralithMoneyText extends StatelessWidget {
  const AstralithMoneyText({
    super.key,
    required this.amount,
    required this.currency,
    this.languageCode = 'en',
    this.compact = false,
    this.fontSize = 42,
    this.decimalScale = 0.62,
    this.color = AstralithColors.pureWhite,
    this.decimalColor = AstralithColors.secondaryGray,
    this.fontWeight = FontWeight.w700,
    this.showSign = false,
    this.showDecimals = true,
    this.animate = true,
    this.duration = const Duration(milliseconds: 420),
  });

  final double amount;
  final String currency;
  final String languageCode;
  final bool compact;
  final double fontSize;
  final double decimalScale;
  final Color color;
  final Color decimalColor;
  final FontWeight fontWeight;
  final bool showSign;
  final bool showDecimals;
  final bool animate;
  final Duration duration;

  Widget _buildFormatted(double value) {
    final parts = CurrencyFormatter.splitParts(
      value,
      currency: currency,
      languageCode: languageCode,
      compact: compact,
      showSign: showSign,
      showDecimals: showDecimals,
    );

    return Text.rich(
      TextSpan(
        children: [
          if (parts.sign.isNotEmpty)
            TextSpan(
              text: parts.sign,
              style: AstralithTheme.numericStyle(
                fontSize: fontSize,
                fontWeight: fontWeight,
                color: color,
              ),
            ),
          if (parts.prefixSymbol.isNotEmpty)
            TextSpan(
              text: parts.prefixSymbol,
              style: AstralithTheme.numericStyle(
                fontSize: fontSize * 0.74,
                fontWeight: FontWeight.w600,
                color: color.withOpacity(0.85),
              ),
            ),
          TextSpan(
            text: parts.integerPart,
            style: AstralithTheme.numericStyle(
              fontSize: fontSize,
              fontWeight: fontWeight,
              color: color,
            ),
          ),
          if (parts.decimalPart.isNotEmpty)
            TextSpan(
              text: parts.decimalPart,
              style: AstralithTheme.numericStyle(
                fontSize: fontSize * decimalScale,
                fontWeight: FontWeight.w600,
                color: decimalColor,
              ),
            ),
          if (parts.suffixUnit.isNotEmpty)
            TextSpan(
              text: parts.suffixUnit,
              style: AstralithTheme.numericStyle(
                fontSize: fontSize * 0.72,
                fontWeight: FontWeight.w700,
                color: color.withOpacity(0.92),
              ),
            ),
        ],
      ),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!animate) return _buildFormatted(amount);

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(end: amount),
      duration: duration,
      curve: Curves.easeOutCubic,
      builder: (_, animatedValue, __) => _buildFormatted(animatedValue),
    );
  }
}
