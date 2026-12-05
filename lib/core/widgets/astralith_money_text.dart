import 'package:flutter/material.dart';
import '../theme/astralith_colors.dart';
import '../theme/astralith_theme.dart';
import '../utils/currency_formatter.dart';

/// Displays tabular money typography where integer digits are bold and
/// decimal digits (.43) are smaller and dimmed (PRD Section 3.2).
class AstralithMoneyText extends StatelessWidget {
  const AstralithMoneyText({
    super.key,
    required this.amount,
    required this.currency,
    this.fontSize = 42,
    this.decimalScale = 0.62,
    this.color = AstralithColors.pureWhite,
    this.decimalColor = AstralithColors.secondaryGray,
    this.fontWeight = FontWeight.w700,
    this.showSign = false,
    this.showDecimals = true,
  });

  final double amount;
  final String currency;
  final double fontSize;
  final double decimalScale;
  final Color color;
  final Color decimalColor;
  final FontWeight fontWeight;
  final bool showSign;
  final bool showDecimals;

  @override
  Widget build(BuildContext context) {
    final parts = CurrencyFormatter.splitParts(
      amount,
      currency: currency,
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
                fontSize: fontSize * 0.78,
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
        ],
      ),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
  }
}
