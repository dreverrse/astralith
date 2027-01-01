import 'package:astralith/core/theme/astralith_colors.dart';
import 'package:astralith/core/utils/currency_formatter.dart';
import 'package:astralith/data/models/recurring_bill.dart';
import 'package:astralith/data/models/transaction_record.dart';
import 'package:astralith/data/models/user_profile.dart';
import 'package:astralith/data/models/wallet_card.dart';
import 'package:astralith/services/category_budget_service.dart';
import 'package:astralith/services/smart_quick_log_parser.dart';
import 'package:astralith/state/astralith_providers.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Full-app logic audit fixes (v2.32.0)', () {
    test('TransactionRecord supports null cardId with preserved snapshot label', () {
      final tx = TransactionRecord(
        id: 'tx-deleted-card',
        userId: 'u1',
        cardId: null,
        cardLabelSnapshot: 'GoPay Lama',
        type: TransactionType.expense,
        amount: 25000,
        appliedAmount: 15000,
        currency: 'IDR',
        merchantName: 'Kopi Kenangan',
        category: 'Food & Dining',
        status: TransactionStatus.completed,
        createdAt: DateTime(2026, 12, 10),
      );

      expect(tx.effectiveAppliedAmount, 15000);
      expect(tx.displayWalletLabel(null, isId: true), 'GoPay Lama (Dihapus)');
      expect(tx.displayWalletLabel(null, isId: false), 'GoPay Lama (Deleted)');
      expect(tx.displayWalletLabel('GoPay Aktif', isId: true), 'GoPay Aktif');

      final roundTripped = TransactionRecord.fromMap(tx.toMap());
      expect(roundTripped.cardId, isNull);
      expect(roundTripped.cardLabelSnapshot, 'GoPay Lama');
      expect(roundTripped.appliedAmount, 15000);
    });

    test('RecurringBill respects weekly, monthly, and yearly frequencies', () {
      const weeklyBill = RecurringBill(
        id: 'b-weekly',
        title: 'Laundry Mingguan',
        amount: 5,
        currency: 'USD',
        cardId: 'c1',
        dueDayOfMonth: 3, // Wednesday
        category: 'Utilities',
        frequency: RecurringFrequency.weekly,
      );
      final wedWeek1 = DateTime(2026, 12, 2); // Wednesday
      final wedWeek2 = DateTime(2026, 12, 9); // Next Wednesday
      expect(weeklyBill.isDueForAutoPost(wedWeek1), isTrue);
      final paidWeek1 = weeklyBill.copyWith(
        lastPostedMonth: weeklyBill.periodKey(wedWeek1),
      );
      expect(paidWeek1.isPaidForDate(wedWeek1), isTrue);
      expect(paidWeek1.isDueForAutoPost(wedWeek1), isFalse);
      // Must be unpaid again the following week!
      expect(paidWeek1.isPaidForDate(wedWeek2), isFalse);
      expect(paidWeek1.isDueForAutoPost(wedWeek2), isTrue);

      const yearlyBill = RecurringBill(
        id: 'b-yearly',
        title: 'Domain Tahunan',
        amount: 15,
        currency: 'USD',
        cardId: 'c1',
        dueDayOfMonth: 10,
        category: 'Tech & Gear',
        frequency: RecurringFrequency.yearly,
      );
      final dec10 = DateTime(2026, 12, 10);
      final paidYear = yearlyBill.copyWith(
        lastPostedMonth: yearlyBill.periodKey(dec10),
      );
      // Still paid later in the same year, NOT auto-posted every month!
      expect(paidYear.isPaidForDate(DateTime(2026, 12, 25)), isTrue);
      // Unpaid in Jan next year, but NOT due until its anchor month (Dec)
      expect(paidYear.isPaidForDate(DateTime(2027, 1, 15)), isFalse);
      expect(paidYear.isDueForAutoPost(DateTime(2027, 1, 15)), isFalse);
      expect(paidYear.isDueForAutoPost(DateTime(2027, 12, 10)), isTrue);
      expect(paidYear.occursOnCalendarDate(DateTime(2027, 1, 10), dec10), isFalse);
      expect(paidYear.occursOnCalendarDate(DateTime(2027, 12, 10), dec10), isTrue);
    });

    test('SmartQuickLogParser uses canonical Utilities category matching CategoryBudgetService', () {
      final parsed = SmartQuickLogParser.parse(
        'Bayar listrik pln 250rb',
        cards: const [],
      );
      expect(parsed.category, 'Utilities');
      expect(CategoryBudgetService.defaultCategories, contains('Utilities'));
      expect(CategoryBudgetService.defaultCategories, contains('Education'));
    });

    test('topSpendingItems sorts mixed USD and IDR transactions by converted value', () {
      final now = DateTime.now();
      final state = AstralithState(
        user: UserProfile(
          id: 'u1',
          name: 'Test',
          handle: '@test',
          primaryCurrency: 'IDR',
          languageCode: 'id',
          createdAt: now,
        ),
        cards: const [],
        recipients: const [],
        transactions: [
          TransactionRecord(
            id: 'tx-idr-small',
            userId: 'u1',
            cardId: 'c1',
            type: TransactionType.expense,
            amount: 50000, // Rp 50,000
            currency: 'IDR',
            merchantName: 'Warung Kecil',
            category: 'Food & Dining',
            status: TransactionStatus.completed,
            createdAt: now,
          ),
          TransactionRecord(
            id: 'tx-usd-big',
            userId: 'u1',
            cardId: 'c1',
            type: TransactionType.expense,
            amount: 100, // $100 = Rp 1,600,000
            currency: 'USD',
            merchantName: 'Flight Ticket',
            category: 'Travel',
            status: TransactionStatus.completed,
            createdAt: now,
          ),
        ],
        recurringBills: const [],
      );

      final top = state.topSpendingItems;
      expect(top.first.merchantName, 'Flight Ticket');
      expect(top.last.merchantName, 'Warung Kecil');
    });

    test('CurrencyFormatter.convert honors customUsdToIdrRate cleanly', () {
      final idr = CurrencyFormatter.convert(
        amount: 10,
        fromCurrency: 'USD',
        toCurrency: 'IDR',
        customUsdToIdrRate: 16800,
      );
      expect(idr, 168000);
      final backUsd = CurrencyFormatter.convert(
        amount: idr,
        fromCurrency: 'IDR',
        toCurrency: 'USD',
        customUsdToIdrRate: 16800,
      );
      expect(backUsd, closeTo(10.0, 1e-9));
    });
  });
}
