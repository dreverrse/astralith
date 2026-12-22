import 'package:flutter_test/flutter_test.dart';
import 'package:astralith/core/theme/astralith_colors.dart';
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

    test('uses linked wallet balance and excludes standalone double-counting', () {
      final card = WalletCard(
        id: 'card_seabank',
        userId: 'u1',
        label: 'SeaBank Darurat',
        lastFour: '9912',
        colorTheme: CardColorTheme.blue,
        balance: 9000000,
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

      expect(snap.balanceDisplay, closeTo(9000000, 1));
      expect(snap.monthsCovered, closeTo(3.0, 0.01));
      expect(snap.tier, EmergencyFundTier.almostSafe);
      expect(cfg.standaloneBalanceInCurrency('IDR'), 0.0);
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
}
