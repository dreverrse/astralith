import 'package:astralith/data/models/transaction_record.dart';
import 'package:astralith/features/insights/widgets/monthly_trend_card.dart';
import 'package:astralith/services/category_budget_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('CategoryBudgetItem', () {
    test('round-trips JSON and converts currency cleanly', () {
      const item = CategoryBudgetItem(
        category: 'Food & Dining',
        monthlyLimit: 1500000,
        currency: 'IDR',
      );
      final restored = CategoryBudgetItem.fromJson(item.toJson());
      expect(restored.category, 'Food & Dining');
      expect(restored.monthlyLimit, 1500000);
      expect(restored.currency, 'IDR');
      expect(restored.isActive, isTrue);
      expect(restored.limitInCurrency('IDR'), 1500000);
      expect(restored.limitInCurrency('USD'), greaterThan(0));
    });
  });

  group('MonthlyTrendCalculator', () {
    test('aggregates 6 months income & expense and computes MoM delta', () {
      final now = DateTime(2026, 12, 15);
      final txs = [
        // Previous month (Nov 2026): 1,000,000 expense, 3,000,000 income
        TransactionRecord(
          id: 't1',
          userId: 'u1',
          cardId: 'c1',
          type: TransactionType.expense,
          amount: 1000000,
          currency: 'IDR',
          merchantName: 'Supermarket',
          category: 'Food & Dining',
          note: '',
          status: TransactionStatus.completed,
          createdAt: DateTime(2026, 11, 10),
        ),
        TransactionRecord(
          id: 't2',
          userId: 'u1',
          cardId: 'c1',
          type: TransactionType.income,
          amount: 3000000,
          currency: 'IDR',
          merchantName: 'Salary',
          category: 'Income',
          note: '',
          status: TransactionStatus.completed,
          createdAt: DateTime(2026, 11, 1),
        ),
        // Current month (Dec 2026): 800,000 expense (-20% vs Nov!)
        TransactionRecord(
          id: 't3',
          userId: 'u1',
          cardId: 'c1',
          type: TransactionType.expense,
          amount: 800000,
          currency: 'IDR',
          merchantName: 'Cafe',
          category: 'Food & Dining',
          note: '',
          status: TransactionStatus.completed,
          createdAt: DateTime(2026, 12, 5),
        ),
      ];

      final summary = MonthlyTrendCalculator.compute(
        transactions: txs,
        displayCurrency: 'IDR',
        now: now,
        months: 6,
      );

      expect(summary.points.length, 6);
      expect(summary.points.last.month, 12);
      expect(summary.points[4].month, 11);
      expect(summary.previousMonthExpense, 1000000);
      expect(summary.currentMonthExpense, 800000);
      expect(summary.expenseDeltaPercent, closeTo(-20.0, 0.01));
      expect(summary.points[4].income, 3000000);
    });
  });
}
