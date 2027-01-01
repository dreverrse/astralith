import 'package:intl/intl.dart';

class MoneyParts {
  const MoneyParts({
    required this.sign,
    required this.prefixSymbol,
    required this.integerPart,
    required this.decimalPart,
    this.suffixUnit = '',
  });

  final String sign;
  final String prefixSymbol;
  final String integerPart;
  final String decimalPart;
  final String suffixUnit;
}

/// Multi-currency formatter supporting USD & IDR with bilingual compact units
/// ONLY for values above millions (>= 10^9):
/// - Indonesian ('id'): M (10^9), T (10^12) — jutaan tampil penuh tanpa singkatan 'jt'
/// - English ('en'): B (10^9), T (10^12) — millions display in full
abstract final class CurrencyFormatter {
  static const double usdToIdrRate = 16000.0;

  static const double _billion = 1e9;
  static const double _trillion = 1e12;

  static String symbolFor(String currency) {
    return currency.toUpperCase() == 'IDR' ? 'Rp ' : '\$ ';
  }

  static String compactSymbolFor(String currency) {
    return currency.toUpperCase() == 'IDR' ? 'Rp' : '\$';
  }

  /// Converts stored USD base amount to display currency if needed.
  /// Pass [customUsdToIdrRate] when aligning with a live market FX snapshot.
  static double convert({
    required double amount,
    required String fromCurrency,
    required String toCurrency,
    double? customUsdToIdrRate,
  }) {
    final from = fromCurrency.toUpperCase();
    final to = toCurrency.toUpperCase();
    if (from == to) return amount;
    final rate = (customUsdToIdrRate != null && customUsdToIdrRate > 0)
        ? customUsdToIdrRate
        : usdToIdrRate;
    if (from == 'USD' && to == 'IDR') return amount * rate;
    if (from == 'IDR' && to == 'USD') return amount / rate;
    return amount;
  }

  static ({double scaled, String unit})? _compactScale(
    double absVal, {
    required String languageCode,
  }) {
    final isId = languageCode.toLowerCase() == 'id';
    if (absVal >= _trillion) {
      return (scaled: absVal / _trillion, unit: ' T');
    }
    if (absVal >= _billion) {
      return (scaled: absVal / _billion, unit: isId ? ' M' : ' B');
    }
    return null;
  }

  static String _trimTrailingZeros(String twoDec) {
    if (twoDec == '00') return '';
    if (twoDec.endsWith('0')) return twoDec.substring(0, 1);
    return twoDec;
  }

  static MoneyParts splitParts(
    double amount, {
    required String currency,
    String languageCode = 'en',
    bool compact = false,
    bool showSign = false,
    bool showDecimals = true,
  }) {
    final isIdr = currency.toUpperCase() == 'IDR';
    final isIdLang = languageCode.toLowerCase() == 'id';
    final isNeg = amount < 0;
    final absVal = amount.abs();
    final sign = isNeg ? '-' : (showSign && absVal > 0 ? '+' : '');
    final prefix = isIdr ? 'Rp ' : '\$ ';

    if (compact) {
      final scaledInfo = _compactScale(absVal, languageCode: languageCode);
      if (scaledInfo != null) {
        final scaled = scaledInfo.scaled;
        final intPart = scaled.truncate();
        final frac = ((scaled - intPart) * 100).round();
        final adjustedInt = frac >= 100 ? intPart + 1 : intPart;
        final adjustedFrac = frac >= 100 ? 0 : frac;
        final trimmedDec =
            _trimTrailingZeros(adjustedFrac.toString().padLeft(2, '0'));
        final sep = isIdLang ? ',' : '.';

        return MoneyParts(
          sign: sign,
          prefixSymbol: prefix,
          integerPart: NumberFormat('#,##0', isIdLang ? 'id_ID' : 'en_US')
              .format(adjustedInt),
          decimalPart: trimmedDec.isEmpty ? '' : '$sep$trimmedDec',
          suffixUnit: scaledInfo.unit,
        );
      }
    }

    if (isIdr) {
      final formatter = NumberFormat('#,##0', 'id_ID');
      return MoneyParts(
        sign: sign,
        prefixSymbol: 'Rp ',
        integerPart: formatter.format(absVal.round()),
        decimalPart: '',
      );
    }

    final intPart = absVal.truncate();
    final formattedInt = NumberFormat('#,##0', 'en_US').format(intPart);
    if (!showDecimals) {
      return MoneyParts(
        sign: sign,
        prefixSymbol: '\$ ',
        integerPart: formattedInt,
        decimalPart: '',
      );
    }

    final cents = ((absVal - intPart) * 100).round().clamp(0, 99);
    final decimalStr = '.${cents.toString().padLeft(2, '0')}';

    return MoneyParts(
      sign: sign,
      prefixSymbol: '\$ ',
      integerPart: formattedInt,
      decimalPart: decimalStr,
    );
  }

  /// Formats transaction row amount (millions display in full; compacts values >= 1B into M/B/T).
  static String formatTransactionRow(
    double amount, {
    required String currency,
    required bool isIncome,
    String languageCode = 'en',
    bool compact = true,
  }) {
    final isIdr = currency.toUpperCase() == 'IDR';
    final absVal = amount.abs();

    if (compact && absVal >= _billion) {
      final parts = splitParts(
        absVal,
        currency: currency,
        languageCode: languageCode,
        compact: true,
      );
      final body =
          '${parts.prefixSymbol}${parts.integerPart}${parts.decimalPart}${parts.suffixUnit}';
      return isIncome ? '+$body' : '-$body';
    }

    if (isIdr) {
      final numStr = NumberFormat('#,##0', 'id_ID').format(absVal.round());
      return isIncome ? '+Rp $numStr' : '-Rp $numStr';
    }

    final hasCents = (absVal - absVal.truncateToDouble()).abs() > 0.005;
    final raw = hasCents
        ? NumberFormat('#,##0.00', 'en_US').format(absVal)
        : NumberFormat('#,##0', 'en_US').format(absVal.round());
    final spaced = raw.replaceAll(',', ' ');
    return isIncome ? '$spaced \$' : '-$spaced \$';
  }

  static String formatInline(
    double amount, {
    required String currency,
    String languageCode = 'en',
    bool compact = false,
  }) {
    if (compact && amount.abs() >= _billion) {
      final parts = splitParts(
        amount,
        currency: currency,
        languageCode: languageCode,
        compact: true,
      );
      return '${parts.sign}${parts.prefixSymbol}${parts.integerPart}${parts.decimalPart}${parts.suffixUnit}';
    }

    final isIdr = currency.toUpperCase() == 'IDR';
    if (isIdr) {
      return 'Rp ${NumberFormat('#,##0', 'id_ID').format(amount.round())}';
    }
    final hasCents = (amount.abs() - amount.abs().truncateToDouble()) > 0.005;
    final formatted = hasCents
        ? NumberFormat('#,##0.00', 'en_US').format(amount)
        : NumberFormat('#,##0', 'en_US').format(amount.round());
    return '\$ $formatted';
  }
}
