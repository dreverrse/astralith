import 'package:astralith/core/utils/currency_formatter.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('CurrencyFormatter (PRD Section 3.2 & Multi-currency)', () {
    test('splits USD integer and dimmed decimal parts accurately', () {
      final parts = CurrencyFormatter.splitParts(7854.43, currency: 'USD');
      expect(parts.prefixSymbol, '\$ ');
      expect(parts.integerPart, '7,854');
      expect(parts.decimalPart, '.43');
    });

    test('formats transaction row amounts matching PRD style', () {
      expect(
        CurrencyFormatter.formatTransactionRow(60, currency: 'USD', isIncome: false),
        '-60 \$',
      );
      expect(
        CurrencyFormatter.formatTransactionRow(2000, currency: 'USD', isIncome: true),
        '2 000 \$',
      );
    });

    test('converts between USD and IDR symmetrically', () {
      final idr = CurrencyFormatter.convert(
        amount: 10,
        fromCurrency: 'USD',
        toCurrency: 'IDR',
      );
      expect(idr, 160000.0);
      final backUsd = CurrencyFormatter.convert(
        amount: idr,
        fromCurrency: 'IDR',
        toCurrency: 'USD',
      );
      expect(backUsd, 10.0);
    });
  });
}
