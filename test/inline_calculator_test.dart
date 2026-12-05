import 'package:astralith/core/utils/inline_calculator.dart';
import 'package:astralith/core/utils/thousands_input_formatter.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('InlineCalculator (PRD Section 5.4 & 6)', () {
    test('evaluates multiplication example from PRD: 143 x 2 = 286', () {
      expect(InlineCalculator.hasOperator('143×2'), isTrue);
      expect(InlineCalculator.evaluate('143×2'), 286.0);
      expect(InlineCalculator.formatCompactResult(286.0), '286');
    });

    test('respects operator precedence', () {
      expect(InlineCalculator.evaluate('10+5×2'), 20.0);
      expect(InlineCalculator.evaluate('100-40÷2'), 80.0);
    });

    test('handles division by zero safely without crashing (PRD Section 6)', () {
      expect(InlineCalculator.isDivisionByZero('250÷0'), isTrue);
      expect(InlineCalculator.evaluate('250÷0'), isNull);
      expect(InlineCalculator.evaluate('10+5÷0'), isNull);
    });

    test('appends input cleanly without duplicate operators or decimals', () {
      var expr = '';
      expr = InlineCalculator.appendInput(expr, '1');
      expr = InlineCalculator.appendInput(expr, '4');
      expr = InlineCalculator.appendInput(expr, '3');
      expr = InlineCalculator.appendInput(expr, '×');
      expr = InlineCalculator.appendInput(expr, '+'); // replaces trailing operator
      expect(expr, '143+');
      expr = InlineCalculator.appendInput(expr, '2');
      expr = InlineCalculator.appendInput(expr, '.');
      expr = InlineCalculator.appendInput(expr, '.'); // ignored duplicate dot
      expr = InlineCalculator.appendInput(expr, '5');
      expect(expr, '143+2.5');
      expect(InlineCalculator.evaluate(expr), 145.5);
    });

    test('formats calculator display and results with thousand separator dots', () {
      expect(InlineCalculator.formatDisplay(''), '0');
      expect(InlineCalculator.formatDisplay('1500000'), '1.500.000');
      expect(InlineCalculator.formatDisplay('143000×2'), '143.000 × 2');
      expect(InlineCalculator.formatDisplay('12500.5+3500'), '12.500,5 + 3.500');
      expect(InlineCalculator.formatDisplayResult(286000.0), '286.000');
      expect(InlineCalculator.formatDisplayResult(1250.5), '1.250,50');
    });

    test('ThousandsSeparatorInputFormatter inserts dots and parses back accurately', () {
      const formatter = ThousandsSeparatorInputFormatter();
      final res1 = formatter.formatEditUpdate(
        const TextEditingValue(text: ''),
        const TextEditingValue(
          text: '1500000',
          selection: TextSelection.collapsed(offset: 7),
        ),
      );
      expect(res1.text, '1.500.000');
      expect(ThousandsSeparatorInputFormatter.parse(res1.text), 1500000.0);

      final res2 = formatter.formatEditUpdate(
        res1,
        const TextEditingValue(
          text: '1.500.000,75',
          selection: TextSelection.collapsed(offset: 12),
        ),
      );
      expect(res2.text, '1.500.000,75');
      expect(ThousandsSeparatorInputFormatter.parse(res2.text), 1500000.75);
      expect(
        ThousandsSeparatorInputFormatter.formatInitial(2500000, isIdr: true),
        '2.500.000',
      );
    });
  });
}
