import 'package:flutter/services.dart';

/// Live currency/price TextInputFormatter that inserts thousand separator dots (`.`)
/// while typing (e.g. `1500000` -> `1.500.000`, `1250,5` -> `1.250,5`).
class ThousandsSeparatorInputFormatter extends TextInputFormatter {
  const ThousandsSeparatorInputFormatter({
    this.thousandSep = '.',
    this.decimalSep = ',',
    this.allowDecimal = true,
  });

  final String thousandSep;
  final String decimalSep;
  final bool allowDecimal;

  /// Adds thousand separator dots to an integer digit string: "1500000" -> "1.500.000"
  static String addDotsToInteger(String digits, {String sep = '.'}) {
    if (digits.length <= 3) return digits;
    final buf = StringBuffer();
    final rem = digits.length % 3;
    for (int i = 0; i < digits.length; i++) {
      if (i > 0 && (i - rem) % 3 == 0) {
        buf.write(sep);
      }
      buf.write(digits[i]);
    }
    return buf.toString();
  }

  /// Formats a numeric value for initial display inside a TextField.
  static String formatInitial(
    double value, {
    bool isIdr = false,
    String thousandSep = '.',
    String decimalSep = ',',
  }) {
    if (isIdr || value == value.roundToDouble()) {
      return addDotsToInteger(value.round().abs().toString(), sep: thousandSep);
    }
    final fixed = value.abs().toStringAsFixed(2);
    final parts = fixed.split('.');
    final intFormatted = addDotsToInteger(parts[0], sep: thousandSep);
    return '$intFormatted$decimalSep${parts[1]}';
  }

  /// Parses a dot-grouped currency string back into a double:
  /// "1.500.000" -> 1500000.0, "1.250,50" -> 1250.5, "500.000" -> 500000.0
  static double? parse(String raw) {
    final trimmed = raw.trim().replaceAll(' ', '');
    if (trimmed.isEmpty) return null;
    // Remove thousand separator dots, then normalize comma decimal to dot
    final normalized = trimmed.replaceAll('.', '').replaceAll(',', '.');
    return double.tryParse(normalized);
  }

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final raw = newValue.text;
    if (raw.isEmpty) {
      return const TextEditingValue(
        text: '',
        selection: TextSelection.collapsed(offset: 0),
      );
    }

    // Count meaningful characters (digits & first decimalSep) before cursor
    final selEnd = newValue.selection.end.clamp(0, raw.length);
    int meaningfulBeforeCursor = 0;
    bool seenDecBeforeCursor = false;
    for (int i = 0; i < selEnd; i++) {
      final ch = raw[i];
      if (ch.codeUnitAt(0) >= 48 && ch.codeUnitAt(0) <= 57) {
        meaningfulBeforeCursor++;
      } else if (allowDecimal && ch == decimalSep && !seenDecBeforeCursor) {
        seenDecBeforeCursor = true;
        meaningfulBeforeCursor++;
      }
    }

    // Extract clean integer & optional decimal parts
    final intBuf = StringBuffer();
    final decBuf = StringBuffer();
    bool hasDecimal = false;
    for (int i = 0; i < raw.length; i++) {
      final ch = raw[i];
      if (ch.codeUnitAt(0) >= 48 && ch.codeUnitAt(0) <= 57) {
        if (!hasDecimal) {
          if (intBuf.length < 15) intBuf.write(ch);
        } else {
          if (decBuf.length < 2) decBuf.write(ch);
        }
      } else if (allowDecimal && ch == decimalSep && !hasDecimal) {
        hasDecimal = true;
      }
    }

    var intStr = intBuf.toString();
    // Strip redundant leading zeros (keep single '0' if decimal or alone)
    if (intStr.length > 1) {
      intStr = intStr.replaceFirst(RegExp(r'^0+'), '');
      if (intStr.isEmpty) intStr = '0';
    } else if (intStr.isEmpty && hasDecimal) {
      intStr = '0';
    }

    final formattedInt = addDotsToInteger(intStr, sep: thousandSep);
    final formatted =
        hasDecimal ? '$formattedInt$decimalSep${decBuf.toString()}' : formattedInt;

    // Map meaningful char count back to cursor offset in formatted string
    int newOffset = formatted.length;
    if (meaningfulBeforeCursor <= 0) {
      newOffset = 0;
    } else {
      int counted = 0;
      for (int i = 0; i < formatted.length; i++) {
        final ch = formatted[i];
        if ((ch.codeUnitAt(0) >= 48 && ch.codeUnitAt(0) <= 57) ||
            ch == decimalSep) {
          counted++;
          if (counted >= meaningfulBeforeCursor) {
            newOffset = i + 1;
            break;
          }
        }
      }
    }

    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(
        offset: newOffset.clamp(0, formatted.length),
      ),
    );
  }
}
