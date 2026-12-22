import 'package:flutter_test/flutter_test.dart';
import 'package:astralith/core/theme/astralith_colors.dart';
import 'package:astralith/data/models/transaction_record.dart';
import 'package:astralith/data/models/wallet_card.dart';
import 'package:astralith/services/emergency_fund_service.dart';

void main() {
  group('EmergencyFundSnapshot & Config', () {
    test('computes runway months and safe tier for standalone IDR vault', () {
      const cfg = EmergencyFundConfig(
        balance: 18000000,
        currency: 'IDR',
        targetMonths: 6,
        monthlyExpenseOverride: 3000000,
        monthlyExpenseOverrideCurrency: 'IDR',
      );

      final snap = EmergencyFundSnapshot.compute(
        config: cfg,
        displayCurrency: 'IDR',
        observedMonthlyExpenseDisplay: 2500000,
      );

      expect(snap.balanceDisplay, closeTo(18000000, 1));
      expect(snap.targetAmountDisplay, closeTo(18000000, 1));
      expect(snap.monthsCovered, closeTo(6.0, 0.01));
      expect(snap.progress, closeTo(1.0, 0.001));
      expect(snap.tier, EmergencyFundTier.safe);
      expect(snap.usesAutoExpenseEstimate, isFalse);
      expect(snap.remainingToTarget, closeTo(0.0, 0.01));
    });

    test('uses observed monthly spending when override is 0', () {
      const cfg = EmergencyFundConfig(
        balance: 4000000,
        currency: 'IDR',
        targetMonths: 6,
      );

      final snap = EmergencyFundSnapshot.compute(
        config: cfg,
        displayCurrency: 'IDR',
        observedMonthlyExpenseDisplay: 2000000,
      );

      expect(snap.usesAutoExpenseEstimate, isTrue);
      expect(snap.monthlyExpenseDisplay, closeTo(2000000, 1));
      expect(snap.targetAmountDisplay, closeTo(12000000, 1));
      expect(snap.monthsCovered, closeTo(2.0, 0.01));
      expect(snap.tier, EmergencyFundTier.building);
    });

    test('scales tiers proportionally across 3x, 6x, and 12x targets', () {
      const cfg3x = EmergencyFundConfig(
        balance: 6000000, // 66.7% of 9M -> almostSafe
        currency: 'IDR',
        targetMonths: 3,
        monthlyExpenseOverride: 3000000,
        monthlyExpenseOverrideCurrency: 'IDR',
      );
      final snap3x = EmergencyFundSnapshot.compute(
        config: cfg3x,
        displayCurrency: 'IDR',
        observedMonthlyExpenseDisplay: 3000000,
      );
      expect(snap3x.tier, EmergencyFundTier.almostSafe);

      const cfg12xLow = EmergencyFundConfig(
        balance: 6000000, // 16.7% of 36M -> critical
        currency: 'IDR',
        targetMonths: 12,
        monthlyExpenseOverride: 3000000,
        monthlyExpenseOverrideCurrency: 'IDR',
      );
      final snap12xLow = EmergencyFundSnapshot.compute(
        config: cfg12xLow,
        displayCurrency: 'IDR',
        observedMonthlyExpenseDisplay: 3000000,
      );
      expect(snap12xLow.tier, EmergencyFundTier.critical);
    });

    test('uses linked wallet balance and avoids double-counting, with deleted-card fallback', () {
      final card = WalletCard(
        id: 'card_seabank',
        userId: 'u1',
        label: 'SeaBank Darurat',
        lastFour: '9912',
        colorTheme: CardColorTheme.blue,
        balance: 12000000,
        currency: 'IDR',
        isFrozen: false,
        isActive: true,
        createdAt: DateTime(2026, 1, 1),
      );
      const cfg = EmergencyFundConfig(
        balance: 5000000,
        currency: 'IDR',
        targetMonths: 6,
        monthlyExpenseOverride: 3000000,
        monthlyExpenseOverrideCurrency: 'IDR',
        linkedCardId: 'card_seabank',
      );

      final snap = EmergencyFundSnapshot.compute(
        config: cfg,
        displayCurrency: 'IDR',
        observedMonthlyExpenseDisplay: 1000000,
        linkedCard: card,
      );

      expect(snap.balanceDisplay, closeTo(12000000, 1));
      expect(snap.monthsCovered, closeTo(4.0, 0.01));
      expect(snap.tier, EmergencyFundTier.almostSafe);
      expect(
        cfg.standaloneBalanceInCurrency('IDR', hasActiveLinkedCard: true),
        0.0,
      );
      // If linked wallet was deleted, standalone balance must NOT silently vanish!
      expect(
        cfg.standaloneBalanceInCurrency('IDR', hasActiveLinkedCard: false),
        closeTo(5000000, 1),
      );
    });

    test('serializes and deserializes config and history entries cleanly', () {
      final entry = EmergencyFundEntry(
        id: 'ef_1',
        amount: 500000,
        currency: 'IDR',
        isDeposit: false,
        mode: EmergencyFundActionMode.directEmergencyExpense,
        createdAt: DateTime(2026, 12, 22, 13, 0),
        walletLabel: 'SeaBank',
        reason: 'Servis motor mendadak',
      );
      final cfg = EmergencyFundConfig(
        balance: 7500000,
        currency: 'IDR',
        targetMonths: 12,
        monthlyExpenseOverride: 2500000,
        monthlyExpenseOverrideCurrency: 'IDR',
        history: [entry],
      );

      final restored = EmergencyFundConfig.fromJson(cfg.toJson());
      expect(restored.balance, 7500000);
      expect(restored.targetMonths, 12);
      expect(restored.monthlyExpenseOverride, 2500000);
      expect(restored.history.length, 1);
      expect(restored.history.first.isDeposit, isFalse);
      expect(
        restored.history.first.mode,
        EmergencyFundActionMode.directEmergencyExpense,
      );
      expect(restored.history.first.reason, 'Servis motor mendadak');
    });
  });

  group('TransactionRecord accounting classification', () {
    TransactionRecord makeTx({
      required TransactionType type,
      required String category,
    }) =>
        TransactionRecord(
          id: 'tx_1',
          userId: 'u1',
          cardId: 'c1',
          type: type,
          amount: 100000,
          currency: 'IDR',
          merchantName: 'Test',
          category: category,
          status: TransactionStatus.completed,
          createdAt: DateTime(2026, 12, 22),
        );

    test('classifies everyday food spending as consumption and living expense', () {
      final tx = makeTx(type: TransactionType.expense, category: 'Food & Dining');
      expect(tx.isConsumptionExpense, isTrue);
      expect(tx.isRecurringLivingExpense, isTrue);
      expect(tx.isRealIncome, isFalse);
    });

    test('excludes legacy Savings expense and Savings transfer from consumption', () {
      final legacySave = makeTx(type: TransactionType.expense, category: 'Savings');
      final transferSave = makeTx(type: TransactionType.transfer, category: 'Savings');
      expect(legacySave.isConsumptionExpense, isFalse);
      expect(transferSave.isConsumptionExpense, isFalse);
    });

    test('counts Emergency payout as consumption but excludes from recurring living baseline', () {
      final emergency = makeTx(type: TransactionType.expense, category: 'Emergency');
      expect(emergency.isConsumptionExpense, isTrue);
      expect(emergency.isRecurringLivingExpense, isFalse);
    });

    test('excludes vault-to-wallet Transfer returns from real income', () {
      final vaultReturn = makeTx(type: TransactionType.income, category: 'Transfer');
      final salary = makeTx(type: TransactionType.income, category: 'Salary');
      expect(vaultReturn.isRealIncome, isFalse);
      expect(salary.isRealIncome, isTrue);
    });
  });
}
