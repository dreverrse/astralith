import 'package:astralith/core/theme/astralith_colors.dart';
import 'package:astralith/data/models/debt_record.dart';
import 'package:astralith/data/models/savings_goal.dart';
import 'package:astralith/services/receipt_scanner_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ReceiptScannerService parser', () {
    test('parses Indonesian Indomaret receipt accurately', () {
      const sample = '''
PT INDOMARCO PRISMATAMA
INDOMARET SUDIRMAN 42
Jl. Jend. Sudirman No. 42
06/12/2026 14:22:10
AIR MINERAL 600ML     4.500
ROTI COKLAT          12.000
KOPI BOTOL            9.500
SUBTOTAL             26.000
TOTAL BAYAR      Rp  26.000
TUNAI                50.000
KEMBALI              24.000
''';
      final parsed = ReceiptScannerService.parseReceiptText(sample);
      expect(parsed.merchantName, 'INDOMARET SUDIRMAN 42');
      expect(parsed.totalAmount, 26000.0);
      expect(parsed.category, 'Food & Dining');
    });

    test('parses international USD receipt with decimal total', () {
      const sample = '''
STARBUCKS RESERVE
Date: 12/06/2026
Caramel Macchiato    5.75
Almond Croissant     4.50
Tax                  0.82
GRAND TOTAL         \$11.07
''';
      final parsed = ReceiptScannerService.parseReceiptText(sample);
      expect(parsed.merchantName, 'STARBUCKS RESERVE');
      expect(parsed.totalAmount, 11.07);
      expect(parsed.category, 'Food & Dining');
    });

    test('parses thermal receipt where total number is on the next line', () {
      const sample = '''
PERTAMINA SPBU 34.12901
Pertamax 10L
TOTAL TAGIHAN
Rp 135.000
''';
      final parsed = ReceiptScannerService.parseReceiptText(sample);
      expect(parsed.totalAmount, 135000.0);
      expect(parsed.category, 'Transport');
    });
  });

  group('SavingsGoal & DebtRecord models', () {
    test('computes savings goal progress and completion accurately', () {
      final goal = SavingsGoal(
        id: 'g-1',
        userId: 'u-1',
        title: 'Dana Darurat',
        targetAmount: 1000,
        savedAmount: 250,
        currency: 'USD',
        colorTheme: CardColorTheme.green,
        createdAt: DateTime(2026, 12, 1),
      );
      expect(goal.progress, closeTo(0.25, 0.001));
      expect(goal.remainingAmount, 750);
      expect(goal.isCompleted, isFalse);

      final mapRoundTrip = SavingsGoal.fromMap(goal.toMap());
      expect(mapRoundTrip.title, 'Dana Darurat');
      expect(mapRoundTrip.savedAmount, 250);
    });

    test('computes debt remaining, settlement, and map round-trip accurately', () {
      final debt = DebtRecord(
        id: 'd-1',
        userId: 'u-1',
        personName: 'Budi',
        type: DebtType.receivable,
        totalAmount: 500,
        paidAmount: 200,
        currency: 'USD',
        createdAt: DateTime(2026, 12, 1),
      );
      expect(debt.remainingAmount, 300);
      expect(debt.progress, closeTo(0.4, 0.001));
      expect(debt.isSettled, isFalse);

      final roundTrip = DebtRecord.fromMap(debt.toMap());
      expect(roundTrip.type, DebtType.receivable);
      expect(roundTrip.personName, 'Budi');
    });
  });
}
