import 'package:flutter_test/flutter_test.dart';
import 'package:astralith/core/theme/astralith_colors.dart';
import 'package:astralith/data/models/transaction_record.dart';
import 'package:astralith/data/models/wallet_card.dart';
import 'package:astralith/services/astra_ai_engine.dart';
import 'package:astralith/services/notification_transaction_parser.dart';

void main() {
  final sampleCards = [
    WalletCard(
      id: 'card_bca',
      userId: 'u1',
      label: 'BCA',
      lastFour: '4821',
      colorTheme: CardColorTheme.blue,
      balance: 1000000,
      currency: 'IDR',
      isFrozen: false,
      isActive: true,
      createdAt: DateTime(2026, 1, 1),
    ),
    WalletCard(
      id: 'card_gopay',
      userId: 'u1',
      label: 'GoPay',
      lastFour: '9034',
      colorTheme: CardColorTheme.green,
      balance: 500000,
      currency: 'IDR',
      isFrozen: false,
      isActive: true,
      createdAt: DateTime(2026, 1, 1),
    ),
  ];

  RawNotificationEvent makeEvent({
    required String pkg,
    required String title,
    required String text,
  }) =>
      RawNotificationEvent(
        id: 'evt_1',
        packageName: pkg,
        sourceCategory: 'bank',
        title: title,
        text: text,
        timestamp: DateTime(2026, 12, 23, 10, 0),
      );

  group('NotificationTransactionParser strict send/receive filter', () {
    test('ignores gold price alerts, crypto moves, promos, reminders & failures', () {
      final noisyEvents = [
        makeEvent(
          pkg: 'com.pluang.app',
          title: 'Harga Emas Naik!',
          text: 'Harga emas hari ini naik ke Rp 2.150.000/gr (+1.8%)',
        ),
        makeEvent(
          pkg: 'com.pintu.pintu',
          title: 'Price Alert BTC',
          text: 'Bitcoin tembus \$98,500 (+4.2%) hari ini',
        ),
        makeEvent(
          pkg: 'com.gojek.gopay',
          title: 'Promo QRIS Spesial',
          text: 'Bayar pakai QRIS cashback s.d. Rp 50.000 untuk transaksi hari ini!',
        ),
        makeEvent(
          pkg: 'com.bca',
          title: 'Pengingat Tagihan',
          text: 'Tagihan listrik kamu Rp 350.000 jatuh tempo besok, segera bayar.',
        ),
        makeEvent(
          pkg: 'id.dana',
          title: 'Pembayaran Gagal',
          text: 'Transaksi gagal sebesar Rp 120.000 karena saldo tidak cukup.',
        ),
        makeEvent(
          pkg: 'com.bareksa.app',
          title: 'Saatnya Investasi',
          text: 'Ayo beli emas mulai Rp 10.000 sekarang juga!',
        ),
        makeEvent(
          pkg: 'com.gojek.gopay',
          title: 'Bayar Praktis',
          text: 'Yuk bayar tagihan listrik Rp 200.000 pakai GoPay sekarang!',
        ),
      ];

      for (final ev in noisyEvents) {
        final parsed = NotificationTransactionParser.parse(ev, cards: sampleCards);
        expect(parsed, isNull, reason: 'Should ignore: ${ev.title} - ${ev.text}');
      }
    });

    test('parses real-world Indonesian bank & e-wallet notifications (DANA, GoPay, BCA, BRI, Mandiri)', () {
      final cases = <(RawNotificationEvent, TransactionType, double)>[
        (
          makeEvent(
            pkg: 'id.dana',
            title: 'Transaksi Berhasil!',
            text: 'Kamu baru saja bayar Rp25.000 ke Indomaret',
          ),
          TransactionType.expense,
          25000,
        ),
        (
          makeEvent(
            pkg: 'id.dana',
            title: 'Kirim Uang',
            text: 'Kirim Uang Rp50.000 ke Budi berhasil',
          ),
          TransactionType.expense,
          50000,
        ),
        (
          makeEvent(
            pkg: 'id.dana',
            title: 'Top Up DANA',
            text: 'Top Up Rp100.000 dari BCA berhasil',
          ),
          TransactionType.income,
          100000,
        ),
        (
          makeEvent(
            pkg: 'id.dana',
            title: 'Uang Diterima',
            text: 'Kamu terima Rp75.000 dari Andi',
          ),
          TransactionType.income,
          75000,
        ),
        (
          makeEvent(
            pkg: 'com.bca',
            title: 'BCA Mobile',
            text: 'Transaksi Debet Rp 150.000,00 di Alfamart',
          ),
          TransactionType.expense,
          150000,
        ),
        (
          makeEvent(
            pkg: 'com.bca',
            title: 'BCA Mobile',
            text: 'Transaksi Kredit Rp 500.000,00 dari PT MAJU',
          ),
          TransactionType.income,
          500000,
        ),
        (
          makeEvent(
            pkg: 'id.co.bri.brimo',
            title: 'BRImo',
            text: 'Transfer Rp 200.000 dari BUDI SANTOSO berhasil',
          ),
          TransactionType.income,
          200000,
        ),
        (
          makeEvent(
            pkg: 'id.bmri.livin',
            title: 'Livin Mandiri',
            text: 'Transfer Rp 120.000 ke Raka berhasil',
          ),
          TransactionType.expense,
          120000,
        ),
        (
          makeEvent(
            pkg: 'com.gojek.gopay',
            title: 'GoPay',
            text: 'Transaksi QRIS Rp 22.000 di Kopi Kenangan berhasil',
          ),
          TransactionType.expense,
          22000,
        ),
        (
          makeEvent(
            pkg: 'id.co.bankbkemobile.digitalbank',
            title: 'SeaBank',
            text: 'Mutasi Rekening: +Rp 1.500.000',
          ),
          TransactionType.income,
          1500000,
        ),
        (
          makeEvent(
            pkg: 'id.co.bankbkemobile.digitalbank',
            title: 'SeaBank',
            text: 'Mutasi Rekening: -Rp 85.000',
          ),
          TransactionType.expense,
          85000,
        ),
      ];

      final ownedBankAndEwalletCards = [
        ...sampleCards,
        WalletCard(
          id: 'card_dana',
          userId: 'u1',
          label: 'DANA',
          lastFour: '1111',
          colorTheme: CardColorTheme.blue,
          balance: 200000,
          currency: 'IDR',
          isFrozen: false,
          isActive: true,
          createdAt: DateTime(2026, 1, 1),
        ),
        WalletCard(
          id: 'card_bri',
          userId: 'u1',
          label: 'BRI',
          lastFour: '2222',
          colorTheme: CardColorTheme.blue,
          balance: 500000,
          currency: 'IDR',
          isFrozen: false,
          isActive: true,
          createdAt: DateTime(2026, 1, 1),
        ),
        WalletCard(
          id: 'card_mandiri',
          userId: 'u1',
          label: 'Mandiri',
          lastFour: '3333',
          colorTheme: CardColorTheme.yellow,
          balance: 500000,
          currency: 'IDR',
          isFrozen: false,
          isActive: true,
          createdAt: DateTime(2026, 1, 1),
        ),
        WalletCard(
          id: 'card_seabank',
          userId: 'u1',
          label: 'SeaBank',
          lastFour: '4444',
          colorTheme: CardColorTheme.coral,
          balance: 500000,
          currency: 'IDR',
          isFrozen: false,
          isActive: true,
          createdAt: DateTime(2026, 1, 1),
        ),
      ];

      for (final (ev, expectedType, expectedAmount) in cases) {
        final parsed = NotificationTransactionParser.parse(
          ev,
          cards: ownedBankAndEwalletCards,
        );
        expect(parsed, isNotNull, reason: 'Failed to parse: ${ev.title} - ${ev.text}');
        expect(parsed!.type, expectedType, reason: 'Wrong type for: ${ev.text}');
        expect(parsed.amount, expectedAmount, reason: 'Wrong amount for: ${ev.text}');
      }
    });

    test('accurately parses genuine incoming & outgoing transfers', () {
      final incoming = NotificationTransactionParser.parse(
        makeEvent(
          pkg: 'com.bca',
          title: 'Transfer Masuk',
          text: 'Dana masuk sebesar Rp 500.000 dari Budi Santoso',
        ),
        cards: sampleCards,
      );
      expect(incoming, isNotNull);
      expect(incoming!.type, TransactionType.income);
      expect(incoming.amount, 500000);
      expect(incoming.matchedCardId, 'card_bca');

      final outgoingQris = NotificationTransactionParser.parse(
        makeEvent(
          pkg: 'com.gojek.gopay',
          title: 'Pembayaran Berhasil',
          text: 'Berhasil bayar QRIS Rp 35.000 di Kopi Kenangan',
        ),
        cards: sampleCards,
      );
      expect(outgoingQris, isNotNull);
      expect(outgoingQris!.type, TransactionType.expense);
      expect(outgoingQris.amount, 35000);
      expect(outgoingQris.matchedCardId, 'card_gopay');

      final outgoingTransfer = NotificationTransactionParser.parse(
        makeEvent(
          pkg: 'com.bca.mybca',
          title: 'Transfer Berhasil',
          text: 'Berhasil transfer Rp 250.000 ke Raka Pratama',
        ),
        cards: sampleCards,
      );
      expect(outgoingTransfer, isNotNull);
      expect(outgoingTransfer!.type, TransactionType.expense);
      expect(outgoingTransfer.amount, 250000);
    });
  });

  group('AstraVisualCard serialization', () {
    test('round-trips metricGrid, donutChart, and table cleanly', () {
      const card = AstraVisualCard(
        type: AstraVisualType.donutChart,
        title: 'Pengeluaran per Kategori',
        badge: '2 kategori',
        centerLabel: 'Total',
        centerValue: 'Rp 500rb',
        bars: [
          AstraVisualBar(
            label: 'Makanan',
            valueText: 'Rp 300rb',
            value: 300000,
            percentText: '60%',
            accent: 'green',
          ),
          AstraVisualBar(
            label: 'Transport',
            valueText: 'Rp 200rb',
            value: 200000,
            percentText: '40%',
            accent: 'blue',
          ),
        ],
      );
      final restored = AstraVisualCard.fromMap(card.toMap());
      expect(restored.type, AstraVisualType.donutChart);
      expect(restored.title, 'Pengeluaran per Kategori');
      expect(restored.centerValue, 'Rp 500rb');
      expect(restored.bars.length, 2);
      expect(restored.bars.first.percentText, '60%');
    });
  });
}
