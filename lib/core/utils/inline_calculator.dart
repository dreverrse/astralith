/// Zero-crash Inline Arithmetic Calculator Engine (PRD Section 5.4 & Section 6)
/// Supports +, -, × (*), ÷ (/) with standard operator precedence.
/// Safely handles division-by-zero by returning null (no pill, no crash).
class InlineCalculator {
  static const Set<String> operators = {'+', '-', '×', '÷', '*', '/'};

  /// Returns true if the expression contains at least one binary operator.
  static bool hasOperator(String expression) {
    final clean = expression.replaceAll(' ', '');
    if (clean.isEmpty) return false;
    for (int i = 1; i < clean.length; i++) {
      if (operators.contains(clean[i])) return true;
    }
    return false;
  }

  /// Appends a digit, decimal dot, or operator while keeping input valid.
  static String appendInput(String current, String token) {
    if (token == 'BACKSPACE') {
      if (current.isEmpty) return '';
      return current.substring(0, current.length - 1);
    }

    if (operators.contains(token)) {
      if (current.isEmpty) return '';
      final last = current[current.length - 1];
      if (operators.contains(last)) {
        // Replace trailing operator instead of duplicating
        return current.substring(0, current.length - 1) + token;
      }
      if (last == '.') {
        return '${current}0$token';
      }
      return current + token;
    }

    if (token == '.') {
      final segment = _lastNumberSegment(current);
      if (segment.contains('.')) return current;
      if (segment.isEmpty) return '${current}0.';
      return '$current.';
    }

    // Digit 0-9
    final segment = _lastNumberSegment(current);
    // Cap decimal precision to 2 digits per operand
    if (segment.contains('.')) {
      final dec = segment.split('.').last;
      if (dec.length >= 2) return current;
    }
    if (segment == '0' && token == '0') return current;
    if (segment == '0' && token != '.') {
      return current.substring(0, current.length - 1) + token;
    }
    if (current.length >= 24) return current;
    return current + token;
  }

  static String _lastNumberSegment(String expr) {
    int lastOp = -1;
    for (int i = 0; i < expr.length; i++) {
      if (operators.contains(expr[i])) lastOp = i;
    }
    return expr.substring(lastOp + 1);
  }

  /// Evaluates expression to a non-negative double, or null if invalid or div-by-zero.
  static double? evaluate(String rawExpression) {
    final normalized = rawExpression
        .replaceAll(' ', '')
        .replaceAll('×', '*')
        .replaceAll('÷', '/')
        .replaceAll('−', '-');

    if (normalized.isEmpty) return 0.0;

    // Trim dangling trailing operator so live preview updates gracefully (e.g. "143*")
    String expr = normalized;
    while (expr.isNotEmpty && operators.contains(expr[expr.length - 1])) {
      expr = expr.substring(0, expr.length - 1);
    }
    if (expr.isEmpty) return 0.0;

    try {
      final tokens = _tokenize(expr);
      if (tokens.isEmpty) return null;

      // Pass 1: resolve * and /
      final reducedNums = <double>[];
      final reducedOps = <String>[];

      double currentNum = double.parse(tokens[0]);
      int i = 1;
      while (i < tokens.length) {
        final op = tokens[i];
        if (i + 1 >= tokens.length) break;
        final nextNum = double.parse(tokens[i + 1]);

        if (op == '*') {
          currentNum *= nextNum;
        } else if (op == '/') {
          // PRD Section 6: Division by zero must return null and never crash
          if (nextNum == 0) return null;
          currentNum /= nextNum;
        } else {
          reducedNums.add(currentNum);
          reducedOps.add(op);
          currentNum = nextNum;
        }
        i += 2;
      }
      reducedNums.add(currentNum);

      // Pass 2: resolve + and -
      double result = reducedNums[0];
      for (int j = 0; j < reducedOps.length; j++) {
        if (reducedOps[j] == '+') {
          result += reducedNums[j + 1];
        } else if (reducedOps[j] == '-') {
          result -= reducedNums[j + 1];
        }
      }

      if (result.isNaN || result.isInfinite) return null;
      return double.parse(result.toStringAsFixed(2));
    } catch (_) {
      return null;
    }
  }

  /// Returns true specifically when the expression contains an active `/ 0` error.
  static bool isDivisionByZero(String rawExpression) {
    final normalized = rawExpression
        .replaceAll(' ', '')
        .replaceAll('×', '*')
        .replaceAll('÷', '/');
    return RegExp(r'/0+(\.0*)?(?=$|[+\-*/])').hasMatch(normalized);
  }

  static List<String> _tokenize(String expr) {
    final tokens = <String>[];
    final buffer = StringBuffer();

    for (int i = 0; i < expr.length; i++) {
      final ch = expr[i];
      if ((ch == '+' || ch == '-' || ch == '*' || ch == '/') && i > 0) {
        if (buffer.isNotEmpty) {
          tokens.add(buffer.toString());
          buffer.clear();
        }
        tokens.add(ch);
      } else {
        buffer.write(ch);
      }
    }
    if (buffer.isNotEmpty) {
      tokens.add(buffer.toString());
    }
    return tokens;
  }

  /// Adds thousand separator dots to an integer digit string: "1500000" -> "1.500.000"
  static String _groupDigits(String digits, String thousandSep) {
    if (digits.length <= 3) return digits;
    final buf = StringBuffer();
    final rem = digits.length % 3;
    for (int i = 0; i < digits.length; i++) {
      if (i > 0 && (i - rem) % 3 == 0) {
        buf.write(thousandSep);
      }
      buf.write(digits[i]);
    }
    return buf.toString();
  }

  static String _formatOperand(
    String operand, {
    required String thousandSep,
    required String decimalSep,
  }) {
    if (operand.isEmpty) return '';
    final dotIdx = operand.indexOf('.');
    if (dotIdx == -1) {
      return _groupDigits(operand, thousandSep);
    }
    final intPart = operand.substring(0, dotIdx);
    final decPart = operand.substring(dotIdx + 1);
    return '${_groupDigits(intPart, thousandSep)}$decimalSep$decPart';
  }

  /// Formats expression nicely with thousand dots & spaces around operators:
  /// "1500000" -> "1.500.000", "143000×2" -> "143.000 × 2", "1250.5" -> "1.250,5"
  static String formatDisplay(
    String expression, {
    String thousandSep = '.',
    String decimalSep = ',',
  }) {
    if (expression.isEmpty) return '0';
    final buf = StringBuffer();
    final numBuf = StringBuffer();

    for (int i = 0; i < expression.length; i++) {
      final ch = expression[i];
      if (operators.contains(ch)) {
        if (numBuf.isNotEmpty) {
          buf.write(
            _formatOperand(
              numBuf.toString(),
              thousandSep: thousandSep,
              decimalSep: decimalSep,
            ),
          );
          numBuf.clear();
        }
        final opStr = switch (ch) {
          '+' => ' + ',
          '-' => ' − ',
          '×' || '*' => ' × ',
          '÷' || '/' => ' ÷ ',
          _ => ' $ch ',
        };
        buf.write(opStr);
      } else if (ch != ' ') {
        numBuf.write(ch);
      }
    }
    if (numBuf.isNotEmpty) {
      buf.write(
        _formatOperand(
          numBuf.toString(),
          thousandSep: thousandSep,
          decimalSep: decimalSep,
        ),
      );
    }
    return buf.toString();
  }

  /// Formats evaluated result concisely for internal expression replacement: 286.0 -> "286", 286.5 -> "286.50"
  static String formatCompactResult(double value) {
    if (value == value.roundToDouble()) {
      return value.toInt().toString();
    }
    return value.toStringAsFixed(2);
  }

  /// Formats evaluated result with thousand separator dots for display pills: 286000.0 -> "286.000"
  static String formatDisplayResult(
    double value, {
    String thousandSep = '.',
    String decimalSep = ',',
  }) {
    final compact = formatCompactResult(value);
    return _formatOperand(
      compact,
      thousandSep: thousandSep,
      decimalSep: decimalSep,
    );
  }
}
