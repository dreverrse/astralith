import '../data/models/transaction_record.dart';
import '../data/models/wallet_card.dart';

/// Raw financial notification event emitted by Android NotificationListenerService.
class RawNotificationEvent {
  const RawNotificationEvent({
    required this.id,
    required this.packageName,
    required this.sourceCategory,
    required this.title,
    required this.text,
    required this.timestamp,
  });

  final String id;
  final String packageName;
  final String sourceCategory; // 'bank' | 'ewallet' | 'investment' | 'other'
  final String title;
  final String text;
  final DateTime timestamp;

  factory RawNotificationEvent.fromMap(Map<dynamic, dynamic> map) {
    final ts = (map['timestampMs'] as num?)?.toInt() ??
        DateTime.now().millisecondsSinceEpoch;
    return RawNotificationEvent(
      id: (map['id'] as String?) ?? 'ntf_$ts',
      packageName: (map['packageName'] as String?) ?? '',
      sourceCategory: (map['sourceCategory'] as String?) ?? 'other',
      title: (map['title'] as String?) ?? '',
      text: (map['text'] as String?) ?? '',
      timestamp: DateTime.fromMillisecondsSinceEpoch(ts),
    );
  }
}

/// Structured transaction extracted from a bank, e-wallet, or investment notification.
class DetectedNotificationTx {
  const DetectedNotificationTx({
    required this.id,
    required this.packageName,
    required this.sourceAppName,
    required this.sourceCategory,
    required this.amount,
    required this.currency,
    required this.type,
    required this.merchantName,
    required this.category,
    required this.rawTitle,
    required this.rawText,
    required this.timestamp,
    this.matchedCardId,
  });

  final String id;
  final String packageName;
  final String sourceAppName;
  final String sourceCategory;
  final double amount;
  final String currency; // 'IDR' or 'USD'
  final TransactionType type;
  final String merchantName;
  final String category;
  final String rawTitle;
  final String rawText;
  final DateTime timestamp;
  final String? matchedCardId;

  DetectedNotificationTx copyWith({
    String? matchedCardId,
    TransactionType? type,
    String? merchantName,
    String? category,
  }) {
    return DetectedNotificationTx(
      id: id,
      packageName: packageName,
      sourceAppName: sourceAppName,
      sourceCategory: sourceCategory,
      amount: amount,
      currency: currency,
      type: type ?? this.type,
      merchantName: merchantName ?? this.merchantName,
      category: category ?? this.category,
      rawTitle: rawTitle,
      rawText: rawText,
      timestamp: timestamp,
      matchedCardId: matchedCardId ?? this.matchedCardId,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'packageName': packageName,
        'sourceAppName': sourceAppName,
        'sourceCategory': sourceCategory,
        'amount': amount,
        'currency': currency,
        'type': type.name,
        'merchantName': merchantName,
        'category': category,
        'rawTitle': rawTitle,
        'rawText': rawText,
        'timestampMs': timestamp.millisecondsSinceEpoch,
        'matchedCardId': matchedCardId,
      };

  factory DetectedNotificationTx.fromJson(Map<String, dynamic> map) {
    final typeName = (map['type'] as String?) ?? 'expense';
    final parsedType = TransactionType.values.firstWhere(
      (t) => t.name == typeName,
      orElse: () => TransactionType.expense,
    );
    return DetectedNotificationTx(
      id: (map['id'] as String?) ?? '',
      packageName: (map['packageName'] as String?) ?? '',
      sourceAppName: (map['sourceAppName'] as String?) ?? 'Financial App',
      sourceCategory: (map['sourceCategory'] as String?) ?? 'other',
      amount: (map['amount'] as num?)?.toDouble() ?? 0.0,
      currency: (map['currency'] as String?) ?? 'IDR',
      type: parsedType,
      merchantName: (map['merchantName'] as String?) ?? 'Transaksi',
      category: (map['category'] as String?) ?? 'General',
      rawTitle: (map['rawTitle'] as String?) ?? '',
      rawText: (map['rawText'] as String?) ?? '',
      timestamp: DateTime.fromMillisecondsSinceEpoch(
        (map['timestampMs'] as num?)?.toInt() ??
            DateTime.now().millisecondsSinceEpoch,
      ),
      matchedCardId: map['matchedCardId'] as String?,
    );
  }
}

/// Offline parser turning Indonesian & global Bank, E-Wallet, and Investment
/// notifications into clean, categorized Astralith transactions.
abstract final class NotificationTransactionParser {
  static const Map<String, ({String name, List<String> cardKeywords, String cat})>
      _knownApps = {
    // Banks
    'com.bca': (name: 'BCA Mobile', cardKeywords: ['bca', 'mybca'], cat: 'bank'),
    'com.bca.mybca.omni.android': (name: 'myBCA', cardKeywords: ['bca', 'mybca'], cat: 'bank'),
    'com.bca.mybca': (name: 'myBCA', cardKeywords: ['bca', 'mybca'], cat: 'bank'),
    'id.bmri.livin': (name: 'Livin\' Mandiri', cardKeywords: ['mandiri', 'livin'], cat: 'bank'),
    'com.bankmandiri.mandirionline': (name: 'Mandiri', cardKeywords: ['mandiri', 'livin'], cat: 'bank'),
    'id.co.bri.brimo': (name: 'BRImo', cardKeywords: ['bri', 'brimo'], cat: 'bank'),
    'src.com.bni': (name: 'BNI Mobile', cardKeywords: ['bni', 'wondr'], cat: 'bank'),
    'id.bni.wondr': (name: 'wondr BNI', cardKeywords: ['bni', 'wondr'], cat: 'bank'),
    'id.co.bankbkemobile.digitalbank': (name: 'SeaBank', cardKeywords: ['seabank', 'sea bank'], cat: 'bank'),
    'com.jago.digitalBanking': (name: 'Bank Jago', cardKeywords: ['jago'], cat: 'bank'),
    'com.bcadigital.blu': (name: 'blu by BCA', cardKeywords: ['blu', 'bca digital'], cat: 'bank'),
    'com.bsm.activity2': (name: 'BSI Mobile', cardKeywords: ['bsi', 'byond'], cat: 'bank'),
    'id.co.bsi.byond': (name: 'BYOND BSI', cardKeywords: ['bsi', 'byond'], cat: 'bank'),
    'net.myinfosys.PermataMobileX': (name: 'PermataME', cardKeywords: ['permata'], cat: 'bank'),
    'id.co.cimbniaga.mobile.android': (name: 'OCTO CIMB', cardKeywords: ['cimb', 'octo'], cat: 'bank'),
    'com.btpn.dc': (name: 'Jenius', cardKeywords: ['jenius', 'btpn', 'smbc'], cat: 'bank'),
    'com.allobank.app': (name: 'Allo Bank', cardKeywords: ['allo', 'allobank'], cat: 'bank'),
    'id.co.bankdigital.krom': (name: 'Krom Bank', cardKeywords: ['krom'], cat: 'bank'),
    'id.superbank.app': (name: 'Superbank', cardKeywords: ['superbank'], cat: 'bank'),
    'com.danamon.dbank': (name: 'Danamon', cardKeywords: ['danamon'], cat: 'bank'),
    'com.transferwise.android': (name: 'Wise', cardKeywords: ['wise'], cat: 'bank'),
    'com.paypal.android.p2pmobile': (name: 'PayPal', cardKeywords: ['paypal'], cat: 'ewallet'),

    // E-Wallets
    'com.gojek.app': (name: 'GoPay', cardKeywords: ['gopay', 'go-pay', 'go pay', 'gojek'], cat: 'ewallet'),
    'com.gojek.gopay': (name: 'GoPay', cardKeywords: ['gopay', 'go-pay', 'go pay', 'gojek'], cat: 'ewallet'),
    'id.dana': (name: 'DANA', cardKeywords: ['dana'], cat: 'ewallet'),
    'ovo.id': (name: 'OVO', cardKeywords: ['ovo'], cat: 'ewallet'),
    'com.shopee.id': (name: 'ShopeePay', cardKeywords: ['shopeepay', 'shopee pay', 'shopee', 'spay'], cat: 'ewallet'),
    'com.shopeepay.id': (name: 'ShopeePay', cardKeywords: ['shopeepay', 'shopee pay', 'shopee', 'spay'], cat: 'ewallet'),
    'com.telkom.mwallet': (name: 'LinkAja', cardKeywords: ['linkaja', 'link aja'], cat: 'ewallet'),
    'com.grabtaxi.passenger': (name: 'GrabPay', cardKeywords: ['grabpay', 'grab pay', 'grab'], cat: 'ewallet'),
    'id.flip': (name: 'Flip', cardKeywords: ['flip'], cat: 'ewallet'),
    'com.indomaret.isaku': (name: 'i.Saku', cardKeywords: ['isaku', 'i.saku', 'i saku'], cat: 'ewallet'),
    'id.astrapay.mobile': (name: 'AstraPay', cardKeywords: ['astrapay', 'astra pay'], cat: 'ewallet'),
    'com.doku.wallet': (name: 'DOKU', cardKeywords: ['doku'], cat: 'ewallet'),

    // Investments & Crypto
    'com.bibit.bibitid': (name: 'Bibit', cardKeywords: ['bibit'], cat: 'investment'),
    'com.stockbit.android': (name: 'Stockbit', cardKeywords: ['stockbit'], cat: 'investment'),
    'ajaib.co.id': (name: 'Ajaib', cardKeywords: ['ajaib'], cat: 'investment'),
    'com.ajaib.crypto': (name: 'Ajaib Kripto', cardKeywords: ['ajaib'], cat: 'investment'),
    'com.pluang.app': (name: 'Pluang', cardKeywords: ['pluang'], cat: 'investment'),
    'com.bareksa.app': (name: 'Bareksa', cardKeywords: ['bareksa'], cat: 'investment'),
    'com.pintu.pintu': (name: 'Pintu', cardKeywords: ['pintu', 'bitcoin', 'crypto'], cat: 'investment'),
    'id.co.bitcoin': (name: 'Indodax', cardKeywords: ['indodax', 'bitcoin', 'crypto'], cat: 'investment'),
    'com.tokocrypto.mobile': (name: 'Tokocrypto', cardKeywords: ['tokocrypto', 'crypto'], cat: 'investment'),
    'com.binance.dev': (name: 'Binance', cardKeywords: ['binance', 'crypto'], cat: 'investment'),
    'com.okinc.okex.gp': (name: 'OKX', cardKeywords: ['okx', 'crypto'], cat: 'investment'),
    'com.nanovest.app': (name: 'Nanovest', cardKeywords: ['nanovest'], cat: 'investment'),
    'com.indopremier.ipot': (name: 'IPOT', cardKeywords: ['ipot'], cat: 'investment'),
    'com.gotrade.android': (name: 'Gotrade', cardKeywords: ['gotrade'], cat: 'investment'),
  };

  /// Strictly blocks OTPs, promos, market/gold/crypto price alerts, unpaid bill reminders,
  /// and failed/cancelled notifications so ONLY genuine completed send/receive transfers pass.
  static final RegExp _nonTransactionNoiseRegex = RegExp(
    r'(\botp\b|kode\s+verifikasi|verification\s+code|kode\s+rahasia|jangan\s+berikan|login\s+baru|perangkat\s+baru|'
    r'promo|diskon|voucher|flash\s+sale|klaim\s+sekarang|cashback\s+(?:s\.?d|hingga|sampai)|hemat\s+hingga|gratis\s+ongkir|ajak\s+teman|undang\s+teman|bonus\s+referral|penawaran\s+spesial|menangkan|undian|limit\s+pinjaman|pinjaman\s+hingga|ajukan\s+sekarang|bunga\s+mulai|(?:yuk|ayo)\s+(?:bayar|beli|top\s*up|transfer|investasi|nabung|transaksi)|mulai\s+(?:dari\s+)?(?:rp\.?|idr)|'
    r'harga\s+(?:emas|saham|btc|bitcoin|eth|crypto|kripto|perak|usd)|'
    r'(?:emas|saham|btc|bitcoin|eth|crypto|kripto|ihsg|perak|logam\s+mulia)\s+(?:naik|turun|menguat|melemah|melonjak|anjlok|tembus|melesat|koreksi|stabil|rekor)|'
    r'(?:naik|turun|melonjak|anjlok|tembus)\s+(?:ke|hingga|jadi|menjadi|di\s+level)|'
    r'price\s+alert|target\s+harga|market\s+update|berita\s+pasar|all[\s-]time\s+high|watchlist|potensi\s+cuan|saatnya\s+beli|waktunya\s+beli|rekomendasi\s+saham|pergerakan\s+harga|grafik\s+harga|update\s+harga|'
    r'[+-]\s*\d+(?:[.,]\d+)?\s*%|'
    r'jatuh\s+tempo|jangan\s+lupa\s+bayar|segera\s+bayar|menunggu\s+pembayaran|belum\s+dibayar|selesaikan\s+pembayaran|bayar\s+sebelum|tagihan\s+tersedia|tagihan\s+bulan\s+ini|'
    r'transaksi\s+gagal|pembayaran\s+gagal|transfer\s+gagal|gagal\s+diproses|dibatalkan|ditolak|kadaluarsa|\bexpired\b|\bfailed\b|\bdeclined\b|\bcancelled\b|\binsufficient\b)',
    caseSensitive: false,
  );

  static final RegExp _idrAmountRegex = RegExp(
    r'(?:rp\.?|idr)\s*([0-9]{1,3}(?:[.,][0-9]{3})*(?:[.,][0-9]{1,2})?|[0-9]+(?:[.,][0-9]{1,2})?)',
    caseSensitive: false,
  );

  static final RegExp _usdAmountRegex = RegExp(
    r'(?:\$|usd|usdt)\s*([0-9]{1,3}(?:,[0-9]{3})*(?:\.[0-9]{1,2})?|[0-9]+(?:\.[0-9]{1,2})?)',
    caseSensitive: false,
  );

  /// Genuine COMPLETED money-received / incoming transfer phrases
  /// (handles natural Indonesian & English word orders where Rp amount appears in the middle).
  static final RegExp _incomeKeywords = RegExp(
    r'(uang\s+masuk|dana\s+masuk|saldo\s+masuk|saldo\s+bertambah|pemasukan\b|'
    r'(?:berhasil|telah|sudah|baru\s+saja)\s+(?:diterima|menerima|terima)|'
    r'(?:kamu|anda)\s+(?:menerima|terima)|'
    r'(?:menerima|terima)\s+(?:transfer|dana|uang|pembayaran|kiriman|rp\.?|idr|\$)|'
    r'transfer\s+masuk|transfer\b.*\bdari\b|kiriman\b.*\bdari\b|dikirim\s+oleh|'
    r'(?:transaksi\s+|mutasi\s+)?kredit(?:\s+rekening|\s+sebesar|\s+rp\.?|\s+idr|\b)|'
    r'(?:top\s*up|isi\s+saldo)\b.*\b(?:berhasil|sukses|selesai|masuk)|(?:berhasil|sukses)\s+(?:top\s*up|isi\s+saldo)|'
    r'cashback\s+(?:masuk|diterima)|dividen\s+(?:masuk|diterima|cair)|kupon\s+cair|'
    r'(?:penjualan|jual|pencairan)\b.*\b(?:berhasil|sukses|selesai)|'
    r'\+\s*(?:rp\.?|idr|\$)\s*[0-9]|'
    r'received\s+(?:from|a\s+payment|money|transfer|rp\.?|idr|\$)|you\s+received|credited|incoming\s+transfer|deposit\s+(?:successful|completed|received))',
    caseSensitive: false,
  );

  /// Genuine COMPLETED money-sent / payment / debit phrases
  /// (handles natural Indonesian & English word orders including BCA/BRI/Mandiri "Debet").
  static final RegExp _expenseKeywords = RegExp(
    r'((?:berhasil|sukses|telah|sudah|baru\s+saja)\s+(?:transfer|kirim|bayar|membayar|dibayar|beli|membeli|tarik\s+tunai)|'
    r'(?:transfer|kirim(?:\s+uang|\s+dana)?)\b.*\b(?:ke|berhasil|sukses|selesai)\b|'
    r'(?:kamu|anda)\s+(?:mengirim|kirim|membayar|bayar|membeli)|'
    r'dikirim\s+ke|dibayar\s+ke|telah\s+dibayar|'
    r'(?:pembayaran|bayar)\b.*\b(?:berhasil|sukses|selesai|sebesar|di|ke|qris|pakai|menggunakan|via)\b|'
    r'(?:transaksi\s+)?qris\b.*\b(?:berhasil|sukses|selesai|di|sebesar|rp\.?|idr)|'
    r'(?:transaksi\s+|mutasi\s+)?(?:debet|debit)(?:\s+rekening|\s+sebesar|\s+rp\.?|\s+idr|\b)|'
    r'terdebet|terdebit|uang\s+keluar|dana\s+keluar|saldo\s+berkurang|potongan\s+saldo|pengeluaran\b|'
    r'(?:pembelian|order\s+beli|beli)\b.*\b(?:berhasil|sukses|selesai)|'
    r'tarik\s+tunai\b.*\b(?:berhasil|sukses|selesai)|'
    r'transaksi\s+(?:berhasil|sukses|selesai)|'
    r'-\s*(?:rp\.?|idr|\$)\s*[0-9]|'
    r'paid\s+(?:to|at|for|rp\.?|idr|\$)|you\s+paid|you\s+sent|payment\s+(?:successful|completed|of|to)|sent\s+(?:to|rp\.?|idr|\$)|debited|spent\s+(?:at|on)|purchase\s+(?:successful|completed|at))',
    caseSensitive: false,
  );

  /// Parses a raw Android notification into a [DetectedNotificationTx],
  /// or returns null if it is not a genuine completed receive/send transaction
  /// OR if [requireMatchedCard] is true and the user does not own a matching wallet card.
  static DetectedNotificationTx? parse(
    RawNotificationEvent event, {
    required List<WalletCard> cards,
    bool requireMatchedCard = true,
  }) {
    final combined = '${event.title} ${event.text}'.trim();
    if (combined.length < 8) return null;
    if (_nonTransactionNoiseRegex.hasMatch(combined)) return null;

    // 1. Extract amount & currency
    double? amount;
    String currency = 'IDR';

    final idrMatch = _idrAmountRegex.firstMatch(combined);
    if (idrMatch != null) {
      amount = _parseLocalizedNumber(idrMatch.group(1)!, isIdr: true);
      currency = 'IDR';
    } else {
      final usdMatch = _usdAmountRegex.firstMatch(combined);
      if (usdMatch != null) {
        amount = _parseLocalizedNumber(usdMatch.group(1)!, isIdr: false);
        currency = 'USD';
      }
    }

    if (amount == null || amount <= 0) return null;

    // 2. Resolve source app metadata
    final known = _knownApps[event.packageName];
    final sourceAppName = known?.name ?? _prettyAppName(event);
    final sourceCategory = known?.cat ?? event.sourceCategory;

    // 3. Determine direction (Income vs Expense)
    final hasIncome = _incomeKeywords.hasMatch(combined);
    final hasExpense = _expenseKeywords.hasMatch(combined);

    // STRICT: Require genuine receive or send/payment evidence for EVERY app (no bypass!)
    // Prevents gold/stock/crypto price alerts, news, & promos from ever being auto-logged.
    if (!hasIncome && !hasExpense) {
      return null;
    }

    TransactionType txType = TransactionType.expense;
    if (hasIncome && !hasExpense) {
      txType = TransactionType.income;
    } else if (hasIncome && hasExpense) {
      // Disambiguate phrases where both patterns overlap (e.g., "Transfer Rp50.000 dari Budi berhasil"
      // or "Top Up Rp100.000 dari BCA berhasil" vs "Transfer Rp50.000 ke Budi berhasil").
      final low = combined.toLowerCase();
      final explicitExpense = RegExp(
        r'(transfer\b.*\bke\b|kirim\b.*\bke\b|bayar|pembayaran|debet|debit|terdebet|terdebit|keluar|berkurang|potongan|paid\s+to|sent\s+to)',
        caseSensitive: false,
      ).hasMatch(low);
      final explicitIncome = RegExp(
        r'(diterima|menerima|\bterima\b|uang\s+masuk|dana\s+masuk|saldo\s+masuk|saldo\s+bertambah|transfer\s+masuk|transfer\b.*\bdari\b|kiriman\b.*\bdari\b|top\s*up|isi\s+saldo|kredit|dividen|received|credited)',
        caseSensitive: false,
      ).hasMatch(low);

      if (explicitIncome && !explicitExpense) {
        txType = TransactionType.income;
      } else if (explicitIncome &&
          (low.contains('top up') ||
              low.contains('topup') ||
              low.contains('isi saldo') ||
              low.contains('diterima') ||
              low.contains('menerima') ||
              low.contains('masuk') ||
              low.contains('bertambah'))) {
        txType = TransactionType.income;
      }
    }

    // 4. Extract clean merchant / counterparty label
    final merchantName = _extractMerchant(
      title: event.title,
      text: event.text,
      sourceAppName: sourceAppName,
      sourceCategory: sourceCategory,
      type: txType,
    );

    // 5. Infer category
    final category = _inferCategory(
      combined: combined,
      merchantName: merchantName,
      sourceCategory: sourceCategory,
      type: txType,
    );

    // 6. Auto-match user's owned wallet card (strict: NEVER fall back to an unrelated wallet!)
    final matchedCard = _matchWalletCard(
      cards: cards,
      packageName: event.packageName,
      knownKeywords: known?.cardKeywords,
      titleLower: event.title.toLowerCase(),
      sourceAppLower: sourceAppName.toLowerCase(),
    );

    if (requireMatchedCard && matchedCard == null) {
      return null;
    }

    return DetectedNotificationTx(
      id: event.id,
      packageName: event.packageName,
      sourceAppName: sourceAppName,
      sourceCategory: sourceCategory,
      amount: amount,
      currency: currency,
      type: txType,
      merchantName: merchantName,
      category: category,
      rawTitle: event.title,
      rawText: event.text,
      timestamp: event.timestamp,
      matchedCardId: matchedCard?.id,
    );
  }

  static double? _parseLocalizedNumber(String raw, {required bool isIdr}) {
    var s = raw.trim();
    if (s.isEmpty) return null;

    if (isIdr) {
      // Indonesian formats: "25.000", "25.000,00", "25,000", "25,000.00", "150000"
      if (RegExp(r'^\d{1,3}(\.\d{3})+(,\d{1,2})?$').hasMatch(s)) {
        s = s.replaceAll('.', '').replaceAll(',', '.');
      } else if (RegExp(r'^\d{1,3}(,\d{3})+(\.\d{1,2})?$').hasMatch(s)) {
        s = s.replaceAll(',', '');
      } else if (s.contains(',') && !s.contains('.')) {
        final parts = s.split(',');
        if (parts.last.length == 3) {
          s = s.replaceAll(',', '');
        } else {
          s = s.replaceAll(',', '.');
        }
      } else if (s.contains('.') && !s.contains(',')) {
        final parts = s.split('.');
        if (parts.last.length == 3) {
          s = s.replaceAll('.', '');
        }
      }
    } else {
      s = s.replaceAll(',', '');
    }

    return double.tryParse(s);
  }

  static String _prettyAppName(RawNotificationEvent event) {
    if (event.title.isNotEmpty && event.title.length <= 24) {
      return event.title;
    }
    final parts = event.packageName.split('.');
    if (parts.isEmpty) return 'Auto-Track';
    final last = parts.last;
    if (last.isEmpty) return 'Auto-Track';
    return '${last[0].toUpperCase()}${last.substring(1)}';
  }

  static String _extractMerchant({
    required String title,
    required String text,
    required String sourceAppName,
    required String sourceCategory,
    required TransactionType type,
  }) {
    final full = text.isNotEmpty ? text : title;

    // Look for "di <Merchant>", "ke <Person>", "dari <Sender>", "at <Merchant>", "to <Person>"
    final patterns = [
      RegExp(
        r'(?:qris\s+ke|qris\s+di|pembayaran\s+di|bayar\s+di|transaksi\s+di|belanja\s+di|paid\s+at|purchase\s+at)\s+([A-Za-z0-9&.\-\s]{2,34})',
        caseSensitive: false,
      ),
      RegExp(
        r'(?:transfer\s+ke|kirim\s+ke|sent\s+to|ke\s+rekening)\s+([A-Za-z0-9&.\-\s]{2,34})',
        caseSensitive: false,
      ),
      RegExp(
        r'(?:transfer\s+dari|diterima\s+dari|kiriman\s+dari|received\s+from|from)\s+([A-Za-z0-9&.\-\s]{2,34})',
        caseSensitive: false,
      ),
      RegExp(
        r'(?:beli|jual|investasi|buy|sell)\s+([A-Za-z0-9&.\-\s]{2,30})',
        caseSensitive: false,
      ),
      RegExp(
        r'\b(?:di|at)\s+([A-Z][A-Za-z0-9&.\-\s]{2,30})',
      ),
    ];

    for (final p in patterns) {
      final m = p.firstMatch(full);
      if (m != null) {
        var candidate = (m.group(1) ?? '').trim();
        // Cut off trailing noise words
        candidate = candidate.split(
          RegExp(
            r'\s+(?:sebesar|senilai|berhasil|sukses|pada|tanggal|rp\.?|idr|dengan|via|menggunakan|sejumlah|\.|,|\n)',
            caseSensitive: false,
          ),
        ).first.trim();
        if (candidate.length >= 2) {
          return _cleanMerchantTitle(candidate);
        }
      }
    }

    // Investment fallback
    if (sourceCategory == 'investment') {
      return type == TransactionType.income
          ? 'Hasil Investasi · $sourceAppName'
          : 'Investasi · $sourceAppName';
    }

    // Fallback to clean title or source app
    if (title.isNotEmpty &&
        title.length <= 28 &&
        !title.toLowerCase().contains('notifikasi')) {
      return '$title ($sourceAppName)';
    }
    return type == TransactionType.income
        ? 'Dana Masuk · $sourceAppName'
        : 'Transaksi · $sourceAppName';
  }

  static String _cleanMerchantTitle(String raw) {
    final cleaned = raw.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (cleaned.length <= 30) return cleaned;
    return cleaned.substring(0, 30).trim();
  }

  static String _inferCategory({
    required String combined,
    required String merchantName,
    required String sourceCategory,
    required TransactionType type,
  }) {
    if (type == TransactionType.income) return 'Income';
    if (sourceCategory == 'investment') return 'Investment';

    final l = '${combined.toLowerCase()} ${merchantName.toLowerCase()}';
    if (RegExp(r'(kopi|coffee|starbucks|fore|kenangan|janji|resto|makan|warung|gofood|grabfood|shopeefood|mcd|kfc|bakso|mie|cafe|bakery|pizza|sushi|chatime|mixue)').hasMatch(l)) {
      return 'Food & Dining';
    }
    if (RegExp(r'(goride|gocar|grabcar|grabbike|bluebird|maxim|tol|parkir|pertamina|shell|spbu|bensin|kai|kereta|mrt|lrt|transjakarta|tiket|traveloka|garuda)').hasMatch(l)) {
      return 'Transport';
    }
    if (RegExp(r'(indomaret|alfamart|alfamidi|superindo|hypermart|tokopedia|shopee|lazada|blibli|uniqlo|zara|mall|mart|store)').hasMatch(l)) {
      return 'Shopping';
    }
    if (RegExp(r'(pln|listrik|pdam|telkom|indihome|biznet|pulsa|paket\s+data|telkomsel|xl|indosat|axis|by\.u|bpjs)').hasMatch(l)) {
      return 'Utilities';
    }
    if (RegExp(r'(netflix|spotify|youtube|apple|icloud|google\s+one|chatgpt|canva|vidio|disney)').hasMatch(l)) {
      return 'Subscriptions';
    }
    if (RegExp(r'(apotek|kimia\s+farma|halodoc|rumah\s+sakit|klinik|dokter|farmasi|guardian|watsons)').hasMatch(l)) {
      return 'Health';
    }
    if (RegExp(r'(saham|reksa|reksadana|bibit|stockbit|ajaib|pluang|bareksa|pintu|indodax|bitcoin|btc|eth|crypto|kripto|emas|gold)').hasMatch(l)) {
      return 'Investment';
    }
    if (RegExp(r'(transfer|kirim|bi-fast|bifast|va\s|virtual\s+account)').hasMatch(l)) {
      return 'Transfer';
    }
    return 'General';
  }

  static bool _containsWord(String haystack, String needle) {
    final cleanNeedle = needle.trim().toLowerCase();
    if (cleanNeedle.isEmpty) return false;
    final re = RegExp(
      '(^|[^a-z0-9])${RegExp.escape(cleanNeedle)}([^a-z0-9]|\$)',
    );
    return re.hasMatch(haystack);
  }

  static bool _cardMatchesKeyword(
    String cardLabelLower,
    String keyword, {
    required String packageName,
  }) {
    final kw = keyword.trim().toLowerCase();
    if (kw.isEmpty) return false;

    // Prevent regular BCA notifications from matching a "blu by BCA" wallet
    // (blu notifications use package com.bcadigital.blu with keyword 'blu').
    if (kw == 'bca' &&
        packageName != 'com.bcadigital.blu' &&
        (_containsWord(cardLabelLower, 'blu') ||
            cardLabelLower.contains('bca digital'))) {
      return false;
    }

    // Prevent DANA e-wallet notifications from matching generic savings wallets
    // like "Dana Darurat", "Dana Pensiun", "Dana Pendidikan", or "Dana Cadangan".
    if (kw == 'dana' &&
        RegExp(r'\b(darurat|pensiun|pendidikan|nikah|cadangan|liburan|darur)\b')
            .hasMatch(cardLabelLower)) {
      return false;
    }

    if (_containsWord(cardLabelLower, kw)) return true;

    // For longer multi-word/hyphenated brands (e.g. "go-pay" vs "gopay", "shopee pay" vs "shopeepay"),
    // also match after stripping spaces/punctuation.
    final compactKw = kw.replaceAll(RegExp(r'[^a-z0-9]'), '');
    if (compactKw.length >= 4) {
      final compactLabel = cardLabelLower.replaceAll(RegExp(r'[^a-z0-9]'), '');
      if (compactLabel.contains(compactKw)) return true;
    }
    return false;
  }

  /// Strictly matches a notification ONLY to a wallet card the user actually owns.
  /// Returns null if the user does not have a matching wallet (e.g., ShopeePay
  /// notification arrives when user has no ShopeePay/SPay card) — NEVER falls back
  /// to an unrelated bank/e-wallet card.
  static WalletCard? _matchWalletCard({
    required List<WalletCard> cards,
    required String packageName,
    required List<String>? knownKeywords,
    required String titleLower,
    required String sourceAppLower,
  }) {
    if (cards.isEmpty) return null;

    // Prefer active non-frozen cards when multiple cards match the same brand
    final orderedCards = <WalletCard>[
      ...cards.where((c) => c.isActive && !c.isFrozen),
      ...cards.where((c) => !(c.isActive && !c.isFrozen)),
    ];

    // 1. Known financial app: ONLY match cards belonging to this exact app/brand.
    //    Never scan notification body for other bank names (e.g. "Top Up ShopeePay
    //    dari BCA" from ShopeePay must NEVER credit BCA if user has no ShopeePay card).
    if (knownKeywords != null && knownKeywords.isNotEmpty) {
      for (final card in orderedCards) {
        final lbl = card.label.trim().toLowerCase();
        for (final kw in knownKeywords) {
          if (_cardMatchesKeyword(lbl, kw, packageName: packageName)) {
            return card;
          }
        }
      }
      return null;
    }

    // 2. Unlisted/generic financial app: only match if the user's card label
    //    explicitly matches the source app name or notification title.
    for (final card in orderedCards) {
      final lbl = card.label.trim().toLowerCase();
      if (lbl.length < 3) continue;
      if (_containsWord(sourceAppLower, lbl) || _containsWord(titleLower, lbl)) {
        return card;
      }
    }

    return null;
  }
}
