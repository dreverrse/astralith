import 'package:astralith/core/theme/astralith_colors.dart';
import 'package:astralith/data/models/investment_holding.dart';
import 'package:astralith/data/models/transaction_record.dart';
import 'package:astralith/data/models/wallet_card.dart';
import 'package:astralith/services/cosmic_rank_service.dart';
import 'package:astralith/services/market_ticker_service.dart';
import 'package:astralith/services/smart_quick_log_parser.dart';
import 'package:flutter_test/flutter_test.dart';

WalletCard _card(String id, String label) => WalletCard(
      id: id,
      userId: 'u1',
      label: label,
      lastFour: '',
      balance: 100,
      currency: 'USD',
      colorTheme: CardColorTheme.yellow,
      isFrozen: false,
      isActive: true,
      createdAt: DateTime(2026, 1, 1),
    );

TransactionRecord _tx(DateTime dt, int i, {String cat = 'Food & Dining'}) =>
    TransactionRecord(
      id: 'tx_$i',
      userId: 'u1',
      cardId: 'c1',
      type: TransactionType.expense,
      amount: 10,
      currency: 'USD',
      merchantName: 'Item $i',
      category: cat,
      status: TransactionStatus.completed,
      createdAt: dt,
    );

void main() {
  group('SmartQuickLogParser', () {
    final cards = [_card('c1', 'GoPay'), _card('c2', 'BCA')];

    test('parses Indonesian expense with rb suffix and matched wallet', () {
      final parsed = SmartQuickLogParser.parse(
        'Kopi kenangan 28rb pakai GoPay',
        cards: cards,
      );
      expect(parsed.isValid, isTrue);
      expect(parsed.type, TransactionType.expense);
      expect(parsed.amount, 28000);
      expect(parsed.category, 'Food & Dining');
      expect(parsed.matchedCard?.id, 'c1');
      expect(parsed.merchantName.toLowerCase(), contains('kopi'));
    });

    test('parses Indonesian income with jt suffix and matched bank', () {
      final parsed = SmartQuickLogParser.parse(
        'Gaji masuk 6,5jt ke BCA',
        cards: cards,
      );
      expect(parsed.isValid, isTrue);
      expect(parsed.type, TransactionType.income);
      expect(parsed.amount, 6500000);
      expect(parsed.matchedCard?.id, 'c2');
    });
  });

  group('CosmicRankService Streak Shield & Weekly Missions', () {
    test('bridges 1 missed day in the same month using monthly Streak Shield', () {
      final now = DateTime(2026, 12, 7, 10, 0);
      // Logged Dec 7, skipped Dec 6 (shielded!), logged Dec 5 and Dec 4
      final txs = [
        _tx(DateTime(2026, 12, 7, 9), 1, cat: 'Food & Dining'),
        _tx(DateTime(2026, 12, 5, 9), 2, cat: 'Transport'),
        _tx(DateTime(2026, 12, 4, 9), 3, cat: 'Shopping'),
      ];
      final p = CosmicRankService.evaluate(txs, now: now);
      expect(p.currentStreakDays, 3);
      expect(p.shieldUsedThisMonth, isTrue);
      expect(p.shieldRemainingThisMonth, 0);
      expect(p.tier, CosmicRankTier.nebula);
      expect(p.weeklyMissions.length, 3);
    });
  });

  group('InvestmentHolding live valuation', () {
    test('computes live IDR value and P&L for IDX lots', () {
      final h = InvestmentHolding(
        id: 'h1',
        symbol: 'BBCA',
        name: 'Bank BCA',
        category: MarketAssetCategory.idStock,
        quantity: 10, // 10 lots = 1000 shares
        avgBuyPriceIdr: 900000, // Rp 900k/lot (Rp 9,000/share)
        updatedAt: DateTime(2026, 12, 7),
      );
      final snap = MarketSnapshot(
        quotes: const [
          MarketQuote(
            symbol: 'BBCA',
            nameId: 'Bank BCA',
            nameEn: 'Bank BCA',
            category: MarketAssetCategory.idStock,
            price: 10000, // Rp 10,000/share -> Rp 1,000,000/lot
            changePercent: 1.5,
            currency: 'IDR',
          ),
        ],
        usdIdrRate: 16200,
        updatedAt: DateTime(2026, 12, 7),
        isLive: true,
      );
      expect(h.currentValueIdr(snap), 10000000);
      expect(h.profitLossIdr(snap), 1000000);
    });
  });
}
