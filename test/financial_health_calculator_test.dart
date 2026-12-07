import 'package:astralith/features/insights/financial_health_calculator.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('FinancialHealthCalculator', () {
    test('returns starter healthy state when account is brand new', () {
      final m = FinancialHealthCalculator.compute(
        monthlyIncome: 0,
        monthlySpending: 0,
        totalActiveBalance: 0,
        totalMonthlyBudget: 0,
        totalPayableRemaining: 0,
        totalSavingsSaved: 0,
        unpaidBillsThisMonth: 0,
        now: DateTime(2026, 12, 10),
      );
      expect(m.isStarterState, isTrue);
      expect(m.score, 75);
      expect(m.safeToSpendPerDay, 0);
      expect(m.daysInMonth, 31);
      expect(m.daysRemaining, 22);
    });

    test('gives excellent score and accurate daily safe-to-spend for strong saver', () {
      final m = FinancialHealthCalculator.compute(
        monthlyIncome: 10000000,
        monthlySpending: 2500000,
        totalActiveBalance: 15000000,
        totalMonthlyBudget: 6000000,
        totalPayableRemaining: 0,
        totalSavingsSaved: 10000000,
        unpaidBillsThisMonth: 500000,
        now: DateTime(2026, 12, 16), // 16 days remaining in Dec (16..31)
      );
      expect(m.isStarterState, isFalse);
      expect(m.grade, FinancialHealthGrade.excellent);
      expect(m.score, greaterThanOrEqualTo(85));
      expect(m.savingsRatePercent, closeTo(75.0, 0.1));
      // Budget remaining = 3.5M, liquid after bills = 14.5M -> pool = 3.5M / 16 days
      expect(m.remainingSafePool, closeTo(3500000, 1));
      expect(m.safeToSpendPerDay, closeTo(3500000 / 16, 1));
    });

    test('flags critical grade when overspending with heavy debt', () {
      final m = FinancialHealthCalculator.compute(
        monthlyIncome: 4000000,
        monthlySpending: 5200000,
        totalActiveBalance: 500000,
        totalMonthlyBudget: 3500000,
        totalPayableRemaining: 6000000,
        totalSavingsSaved: 0,
        unpaidBillsThisMonth: 400000,
        now: DateTime(2026, 12, 20),
      );
      expect(m.grade, FinancialHealthGrade.critical);
      expect(m.score, lessThan(45));
      expect(m.safeToSpendPerDay, 0);
    });
  });
}
