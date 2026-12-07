import 'package:astralith/core/theme/astralith_colors.dart';
import 'package:astralith/data/models/transaction_record.dart';
import 'package:astralith/data/models/user_profile.dart';
import 'package:astralith/data/models/wallet_card.dart';
import 'package:astralith/services/astra_ai_engine.dart';
import 'package:astralith/services/market_ticker_service.dart';
import 'package:astralith/state/astralith_providers.dart';
import 'package:flutter_test/flutter_test.dart';

AstralithState _mockState() {
  final now = DateTime(2026, 12, 7, 12, 0);
  return AstralithState(
    user: UserProfile(
      id: 'u1',
      name: 'Andre Kusuma',
      handle: '@andre',
      email: 'andre@example.com',
      primaryCurrency: 'IDR',
      languageCode: 'id',
      biometricEnabled: false,
      createdAt: DateTime(2026, 1, 1),
    ),
    cards: [
      WalletCard(
        id: 'c1',
        userId: 'u1',
        label: 'GoPay',
        lastFour: '',
        colorTheme: CardColorTheme.blue,
        balance: 100, // $100 -> Rp 1.62jt
        currency: 'USD',
        isFrozen: false,
        isActive: true,
        createdAt: DateTime(2026, 1, 1),
      ),
    ],
    recipients: const [],
    transactions: [
      TransactionRecord(
        id: 't1',
        userId: 'u1',
        cardId: 'c1',
        type: TransactionType.expense,
        amount: 2, // ~$2 -> ~Rp 32k
        currency: 'USD',
        merchantName: 'Kopi Kenangan',
        category: 'Food & Dining',
        status: TransactionStatus.completed,
        createdAt: now,
      ),
    ],
    recurringBills: const [],
    isLocked: false,
  );
}

void main() {
  group('AstraAiEngine', () {
    test('returns interactive pendingLog when user types natural expense', () {
      final reply = AstraAiEngine.respond(
        userMessage: 'Kopi 28rb pakai GoPay',
        state: _mockState(),
        holdings: const [],
        marketSnapshot: null,
        now: DateTime(2026, 12, 7, 12, 0),
      );
      expect(reply.pendingLog, isNotNull);
      expect(reply.pendingLog!.amount, 28000);
      expect(reply.pendingLog!.matchedCard?.label, 'GoPay');
    });

    test('answers monthly summary & affordability questions accurately', () {
      final summary = AstraAiEngine.respond(
        userMessage: 'Ringkasan bulan ini',
        state: _mockState(),
        holdings: const [],
        marketSnapshot: null,
        now: DateTime(2026, 12, 7, 12, 0),
      );
      expect(summary.text, contains('Ringkasan Keuangan Bulan Ini'));
      expect(summary.pendingLog, isNull);

      final afford = AstraAiEngine.respond(
        userMessage: 'Bisa beli barang 500rb gak?',
        state: _mockState(),
        holdings: const [],
        marketSnapshot: null,
        now: DateTime(2026, 12, 7, 12, 0),
      );
      expect(afford.text, contains('Harga rencana'));
      expect(afford.pendingLog, isNull);
    });

    test('reports live market prices when asked about gold and BTC', () {
      final snap = MarketSnapshot(
        quotes: const [
          MarketQuote(
            symbol: 'EMAS',
            nameId: 'Emas',
            nameEn: 'Gold',
            category: MarketAssetCategory.commodity,
            price: 2650,
            currency: 'USD',
            changePercent: 0.8,
          ),
          MarketQuote(
            symbol: 'BTC',
            nameId: 'Bitcoin',
            nameEn: 'Bitcoin',
            category: MarketAssetCategory.crypto,
            price: 98000,
            currency: 'USD',
            changePercent: 2.4,
          ),
        ],
        usdIdrRate: 16200,
        updatedAt: DateTime(2026, 12, 7, 12, 0),
        isLive: true,
      );
      final reply = AstraAiEngine.respond(
        userMessage: 'Harga emas & BTC sekarang',
        state: _mockState(),
        holdings: const [],
        marketSnapshot: snap,
        now: DateTime(2026, 12, 7, 12, 0),
      );
      expect(reply.text, contains('EMAS'));
      expect(reply.text, contains('BTC'));
    });

    test('derives contextual chat header titles from user prompts', () {
      expect(
        AstraAiEngine.deriveChatTitle('', isId: true),
        'Chat Baru',
      );
      expect(
        AstraAiEngine.deriveChatTitle('Ringkasan keuangan bulan ini', isId: true),
        'Analisis Keuangan Bulan Ini',
      );
      expect(
        AstraAiEngine.deriveChatTitle('Kopi kenangan 28rb pakai GoPay', isId: true),
        contains('Catat:'),
      );
    });
  });
}
