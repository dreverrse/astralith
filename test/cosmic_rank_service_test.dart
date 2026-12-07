import 'package:astralith/data/models/transaction_record.dart';
import 'package:astralith/services/cosmic_rank_service.dart';
import 'package:flutter_test/flutter_test.dart';

TransactionRecord _tx(DateTime dt, int i) => TransactionRecord(
      id: 'tx_$i',
      userId: 'user_1',
      cardId: 'card_1',
      type: TransactionType.expense,
      amount: 10000,
      currency: 'IDR',
      merchantName: 'Test $i',
      category: 'Food & Dining',
      status: TransactionStatus.completed,
      createdAt: dt,
    );

void main() {
  group('CosmicRankService', () {
    test('starts at STARDUST with 0 transactions', () {
      final p = CosmicRankService.evaluate(const [], now: DateTime(2026, 12, 7));
      expect(p.tier, CosmicRankTier.stardust);
      expect(p.nextTier, CosmicRankTier.nebula);
      expect(p.currentStreakDays, 0);
    });

    test('reaches CELESTIA on a 7-day consecutive logging streak', () {
      final now = DateTime(2026, 12, 7, 10, 0);
      final txs = List.generate(
        7,
        (i) => _tx(now.subtract(Duration(days: i)), i),
      );
      final p = CosmicRankService.evaluate(txs, now: now);
      expect(p.currentStreakDays, 7);
      expect(p.tier, CosmicRankTier.celestia);
      expect(p.nextTier, CosmicRankTier.nova);
      expect(p.loggedToday, isTrue);
    });

    test('reaches SINGULARITY at 100-day streak with null nextTier', () {
      final now = DateTime(2026, 12, 7, 10, 0);
      final txs = List.generate(
        100,
        (i) => _tx(now.subtract(Duration(days: i)), i),
      );
      final p = CosmicRankService.evaluate(txs, now: now);
      expect(p.tier, CosmicRankTier.singularity);
      expect(p.isMaxRank, isTrue);
      expect(p.progressToNext, 1.0);
    });

    test('every CosmicRankTier maps to its dedicated rank emblem asset', () {
      for (final tier in CosmicRankTier.values) {
        expect(tier.iconAsset, 'assets/rank_icons/${tier.name}.png');
      }
    });
  });
}
