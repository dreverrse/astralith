import 'package:flutter/material.dart';
import '../theme/astralith_colors.dart';
import '../theme/astralith_theme.dart';
import '../utils/currency_formatter.dart';
import 'open_ui_motion.dart';

/// Displays tabular money typography with Plasma (1788546003) & Circle (1681446578)
/// vertical rolling odometer digits, brief directional tint flash on balance changes,
/// and optional bilingual compact suffixes for values >= 10^9 (ID: M/T, EN: B/T).
class AstralithMoneyText extends StatefulWidget {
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
    this.duration = const Duration(milliseconds: 360),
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

  @override
  State<AstralithMoneyText> createState() => _AstralithMoneyTextState();
}

class _AstralithMoneyTextState extends State<AstralithMoneyText> {
  double _prevAmount = 0;
  bool _goingUp = true;

  @override
  void initState() {
    super.initState();
    _prevAmount = widget.amount;
  }

  @override
  void didUpdateWidget(covariant AstralithMoneyText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if ((widget.amount - oldWidget.amount).abs() > 1e-6) {
      _goingUp = widget.amount >= oldWidget.amount;
      _prevAmount = oldWidget.amount;
    }
  }

  @override
  Widget build(BuildContext context) {
    final parts = CurrencyFormatter.splitParts(
      widget.amount,
      currency: widget.currency,
      languageCode: widget.languageCode,
      compact: widget.compact,
      showSign: widget.showSign,
      showDecimals: widget.showDecimals,
    );

    final mainStyle = AstralithTheme.numericStyle(
      fontSize: widget.fontSize,
      fontWeight: widget.fontWeight,
      color: widget.color,
    );

    if (!widget.animate || MediaQuery.disableAnimationsOf(context)) {
      return Text.rich(
        TextSpan(
          children: [
            if (parts.sign.isNotEmpty) TextSpan(text: parts.sign, style: mainStyle),
            if (parts.prefixSymbol.isNotEmpty)
              TextSpan(
                text: parts.prefixSymbol,
                style: AstralithTheme.numericStyle(
                  fontSize: widget.fontSize * 0.74,
                  fontWeight: FontWeight.w600,
                  color: widget.color.withOpacity(0.85),
                ),
              ),
            TextSpan(text: parts.integerPart, style: mainStyle),
            if (parts.decimalPart.isNotEmpty)
              TextSpan(
                text: parts.decimalPart,
                style: AstralithTheme.numericStyle(
                  fontSize: widget.fontSize * widget.decimalScale,
                  fontWeight: FontWeight.w600,
                  color: widget.decimalColor,
                ),
              ),
            if (parts.suffixUnit.isNotEmpty)
              TextSpan(
                text: parts.suffixUnit,
                style: AstralithTheme.numericStyle(
                  fontSize: widget.fontSize * 0.72,
                  fontWeight: FontWeight.w700,
                  color: widget.color.withOpacity(0.92),
                ),
              ),
          ],
        ),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      );
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        if (parts.sign.isNotEmpty)
          Text(parts.sign, style: mainStyle, maxLines: 1, softWrap: false),
        if (parts.prefixSymbol.isNotEmpty)
          Text(
            parts.prefixSymbol,
            style: AstralithTheme.numericStyle(
              fontSize: widget.fontSize * 0.74,
              fontWeight: FontWeight.w600,
              color: widget.color.withOpacity(0.85),
            ),
            maxLines: 1,
            softWrap: false,
          ),
        OpenUiRollingText(
          text: parts.integerPart,
          style: mainStyle,
          goingUp: _goingUp || _prevAmount == widget.amount,
          duration: widget.duration,
        ),
        if (parts.decimalPart.isNotEmpty)
          OpenUiRollingText(
            text: parts.decimalPart,
            style: AstralithTheme.numericStyle(
              fontSize: widget.fontSize * widget.decimalScale,
              fontWeight: FontWeight.w600,
              color: widget.decimalColor,
            ),
            goingUp: _goingUp,
            duration: widget.duration,
          ),
        if (parts.suffixUnit.isNotEmpty)
          Text(
            parts.suffixUnit,
            style: AstralithTheme.numericStyle(
              fontSize: widget.fontSize * 0.72,
              fontWeight: FontWeight.w700,
              color: widget.color.withOpacity(0.92),
            ),
            maxLines: 1,
            softWrap: false,
          ),
      ],
    );
  }
}
