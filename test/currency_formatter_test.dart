import 'package:astralith/core/utils/currency_formatter.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('CurrencyFormatter (PRD Section 3.2 & Bilingual Compact Units)', () {
    test('splits USD integer and dimmed decimal parts accurately', () {
      final parts = CurrencyFormatter.splitParts(7854.43, currency: 'USD');
      expect(parts.prefixSymbol, '\$ ');
      expect(parts.integerPart, '7,854');
      expect(parts.decimalPart, '.43');
      expect(parts.suffixUnit, '');
    });

    test('displays millions in full and compacts Indonesian units >= 1B: M, T', () {
      expect(
        CurrencyFormatter.formatInline(
          125670880,
          currency: 'IDR',
          languageCode: 'id',
          compact: true,
        ),
        'Rp 125.670.880',
      );
      expect(
        CurrencyFormatter.formatInline(
          2500000000,
          currency: 'IDR',
          languageCode: 'id',
          compact: true,
        ),
        'Rp 2,5 M',
      );
      expect(
        CurrencyFormatter.formatInline(
          1200000000000,
          currency: 'IDR',
          languageCode: 'id',
          compact: true,
        ),
        'Rp 1,2 T',
      );
    });

    test('displays millions in full and compacts English units >= 1B: B, T', () {
      expect(
        CurrencyFormatter.formatInline(
          125670880,
          currency: 'IDR',
          languageCode: 'en',
          compact: true,
        ),
        'Rp 125.670.880',
      );
      expect(
        CurrencyFormatter.formatInline(
          2500000000,
          currency: 'USD',
          languageCode: 'en',
          compact: true,
        ),
        '\$ 2.5 B',
      );
      expect(
        CurrencyFormatter.formatInline(
          3000000000000,
          currency: 'USD',
          languageCode: 'en',
          compact: true,
        ),
        '\$ 3 T',
      );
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
      expect(
        CurrencyFormatter.formatTransactionRow(
          32000000,
          currency: 'IDR',
          isIncome: true,
          languageCode: 'id',
        ),
        '+Rp 32.000.000',
      );
      expect(
        CurrencyFormatter.formatTransactionRow(
          2500000000,
          currency: 'IDR',
          isIncome: true,
          languageCode: 'id',
        ),
        '+Rp 2,5 M',
      );
      expect(
        CurrencyFormatter.formatTransactionRow(
          2500000000,
          currency: 'IDR',
          isIncome: true,
          languageCode: 'en',
        ),
        '+Rp 2.5 B',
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
