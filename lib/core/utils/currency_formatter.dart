import 'package:intl/intl.dart';

class MoneyParts {
  const MoneyParts({
    required this.sign,
    required this.prefixSymbol,
    required this.integerPart,
    required this.decimalPart,
  });

  final String sign;
  final String prefixSymbol;
  final String integerPart;
  final String decimalPart;
}

/// Multi-currency formatter supporting USD & IDR (PRD Section 3.2 & Multi-currency)
abstract final class CurrencyFormatter {
  static const double usdToIdrRate = 16000.0;

  static String symbolFor(String currency) {
    return currency.toUpperCase() == 'IDR' ? 'Rp ' : '\$ ';
  }

  static String compactSymbolFor(String currency) {
    return currency.toUpperCase() == 'IDR' ? 'Rp' : '\$';
  }

  /// Converts stored USD base amount to display currency if needed.
  static double convert({
    required double amount,
    required String fromCurrency,
    required String toCurrency,
  }) {
    final from = fromCurrency.toUpperCase();
    final to = toCurrency.toUpperCase();
    if (from == to) return amount;
    if (from == 'USD' && to == 'IDR') return amount * usdToIdrRate;
    if (from == 'IDR' && to == 'USD') return amount / usdToIdrRate;
    return amount;
  }

  static MoneyParts splitParts(
    double amount, {
    required String currency,
    bool showSign = false,
    bool showDecimals = true,
  }) {
    final isIdr = currency.toUpperCase() == 'IDR';
    final isNeg = amount < 0;
    final absVal = amount.abs();
    final sign = isNeg ? '-' : (showSign && absVal > 0 ? '+' : '');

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

  /// Formats transaction row amount matching PRD Section 5.1 style:
  /// Expense: "-60 $" or "-Rp 960.000", Income: "2 000 $" or "+Rp 32.000.000"
  static String formatTransactionRow(
    double amount, {
    required String currency,
    required bool isIncome,
  }) {
    final isIdr = currency.toUpperCase() == 'IDR';
    final absVal = amount.abs();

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

  static String formatInline(double amount, {required String currency}) {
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
