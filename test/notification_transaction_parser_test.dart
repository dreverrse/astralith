import 'package:astralith/core/theme/astralith_colors.dart';
import 'package:astralith/data/models/transaction_record.dart';
import 'package:astralith/data/models/wallet_card.dart';
import 'package:astralith/services/notification_transaction_parser.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final sampleCards = [
    WalletCard(
      id: 'card_bca',
      userId: 'u1',
      label: 'BCA',
      lastFour: '4421',
      colorTheme: CardColorTheme.blue,
      balance: 1000,
      currency: 'USD',
      isFrozen: false,
      isActive: true,
      createdAt: DateTime(2026, 1, 1),
    ),
    WalletCard(
      id: 'card_gopay',
      userId: 'u1',
      label: 'GoPay',
      lastFour: '0000',
      colorTheme: CardColorTheme.green,
      balance: 200,
      currency: 'USD',
      isFrozen: false,
      isActive: true,
      createdAt: DateTime(2026, 1, 1),
    ),
  ];

  group('NotificationTransactionParser', () {
    test('parses GoPay QRIS expense & matches GoPay card', () {
      final ev = RawNotificationEvent(
        id: 'n1',
        packageName: 'com.gojek.gopay',
        sourceCategory: 'ewallet',
        title: 'GoPay',
        text: 'Pembayaran QRIS di Kopi Kenangan sebesar Rp 28.000 berhasil.',
        timestamp: DateTime(2026, 5, 1, 10, 0),
      );
      final res = NotificationTransactionParser.parse(ev, cards: sampleCards);
      expect(res, isNotNull);
      expect(res!.amount, 28000);
      expect(res.currency, 'IDR');
      expect(res.type, TransactionType.expense);
      expect(res.category, 'Food & Dining');
      expect(res.matchedCardId, 'card_gopay');
      expect(res.merchantName.toLowerCase(), contains('kopi kenangan'));
    });

    test('parses myBCA incoming transfer & matches BCA card', () {
      final ev = RawNotificationEvent(
        id: 'n2',
        packageName: 'com.bca.mybca.omni.android',
        sourceCategory: 'bank',
        title: 'myBCA',
        text: 'Transfer masuk Rp 1.500.000,00 diterima dari PT Astralith.',
        timestamp: DateTime(2026, 5, 1, 11, 0),
      );
      final res = NotificationTransactionParser.parse(ev, cards: sampleCards);
      expect(res, isNotNull);
      expect(res!.amount, 1500000);
      expect(res.type, TransactionType.income);
      expect(res.category, 'Income');
      expect(res.matchedCardId, 'card_bca');
    });

    test('parses Bibit investment buy notification', () {
      final ev = RawNotificationEvent(
        id: 'n3',
        packageName: 'com.bibit.bibitid',
        sourceCategory: 'investment',
        title: 'Bibit',
        text: 'Pembelian Reksadana Pasar Uang Rp 500.000 berhasil.',
        timestamp: DateTime(2026, 5, 1, 12, 0),
      );
      final res = NotificationTransactionParser.parse(ev, cards: sampleCards);
      expect(res, isNotNull);
      expect(res!.amount, 500000);
      expect(res.type, TransactionType.expense);
      expect(res.category, 'Investment');
      expect(res.sourceCategory, 'investment');
    });

    test('rejects OTP and promo spam notifications', () {
      final otp = RawNotificationEvent(
        id: 'n4',
        packageName: 'com.bca',
        sourceCategory: 'bank',
        title: 'BCA',
        text: 'Kode OTP Anda 482910 untuk transaksi Rp 500.000. Jangan berikan kode rahasia!',
        timestamp: DateTime(2026, 5, 1, 12, 5),
      );
      final promo = RawNotificationEvent(
        id: 'n5',
        packageName: 'id.dana',
        sourceCategory: 'ewallet',
        title: 'DANA Promo',
        text: 'Promo Spesial! Cashback s.d Rp 50.000 klaim sekarang!',
        timestamp: DateTime(2026, 5, 1, 12, 6),
      );
      expect(NotificationTransactionParser.parse(otp, cards: sampleCards), isNull);
      expect(NotificationTransactionParser.parse(promo, cards: sampleCards), isNull);
    });
  });
}
