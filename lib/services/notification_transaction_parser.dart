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
    'com.bca': (name: 'BCA Mobile', cardKeywords: ['bca'], cat: 'bank'),
    'com.bca.mybca.omni.android': (name: 'myBCA', cardKeywords: ['bca'], cat: 'bank'),
    'com.bca.mybca': (name: 'myBCA', cardKeywords: ['bca'], cat: 'bank'),
    'id.bmri.livin': (name: 'Livin\' Mandiri', cardKeywords: ['mandiri'], cat: 'bank'),
    'com.bankmandiri.mandirionline': (name: 'Mandiri', cardKeywords: ['mandiri'], cat: 'bank'),
    'id.co.bri.brimo': (name: 'BRImo', cardKeywords: ['bri'], cat: 'bank'),
    'src.com.bni': (name: 'BNI Mobile', cardKeywords: ['bni'], cat: 'bank'),
    'id.bni.wondr': (name: 'wondr BNI', cardKeywords: ['bni'], cat: 'bank'),
    'id.co.bankbkemobile.digitalbank': (name: 'SeaBank', cardKeywords: ['seabank', 'sea bank'], cat: 'bank'),
    'com.jago.digitalBanking': (name: 'Bank Jago', cardKeywords: ['jago'], cat: 'bank'),
    'com.bcadigital.blu': (name: 'blu by BCA', cardKeywords: ['blu'], cat: 'bank'),
    'com.bsm.activity2': (name: 'BSI Mobile', cardKeywords: ['bsi'], cat: 'bank'),
    'id.co.bsi.byond': (name: 'BYOND BSI', cardKeywords: ['bsi'], cat: 'bank'),
    'net.myinfosys.PermataMobileX': (name: 'PermataME', cardKeywords: ['permata'], cat: 'bank'),
    'id.co.cimbniaga.mobile.android': (name: 'OCTO CIMB', cardKeywords: ['cimb', 'octo'], cat: 'bank'),
    'com.btpn.dc': (name: 'Jenius', cardKeywords: ['jenius'], cat: 'bank'),
    'com.allobank.app': (name: 'Allo Bank', cardKeywords: ['allo'], cat: 'bank'),
    'id.co.bankdigital.krom': (name: 'Krom Bank', cardKeywords: ['krom'], cat: 'bank'),
    'id.superbank.app': (name: 'Superbank', cardKeywords: ['superbank'], cat: 'bank'),
    'com.danamon.dbank': (name: 'Danamon', cardKeywords: ['danamon'], cat: 'bank'),
    'com.transferwise.android': (name: 'Wise', cardKeywords: ['wise'], cat: 'bank'),
    'com.paypal.android.p2pmobile': (name: 'PayPal', cardKeywords: ['paypal'], cat: 'ewallet'),

    // E-Wallets
    'com.gojek.app': (name: 'GoPay', cardKeywords: ['gopay', 'gojek'], cat: 'ewallet'),
    'com.gojek.gopay': (name: 'GoPay', cardKeywords: ['gopay'], cat: 'ewallet'),
    'id.dana': (name: 'DANA', cardKeywords: ['dana'], cat: 'ewallet'),
    'ovo.id': (name: 'OVO', cardKeywords: ['ovo'], cat: 'ewallet'),
    'com.shopee.id': (name: 'ShopeePay', cardKeywords: ['shopeepay', 'shopee'], cat: 'ewallet'),
    'com.shopeepay.id': (name: 'ShopeePay', cardKeywords: ['shopeepay', 'shopee'], cat: 'ewallet'),
    'com.telkom.mwallet': (name: 'LinkAja', cardKeywords: ['linkaja'], cat: 'ewallet'),
    'com.grabtaxi.passenger': (name: 'GrabPay', cardKeywords: ['grab'], cat: 'ewallet'),
    'id.flip': (name: 'Flip', cardKeywords: ['flip'], cat: 'ewallet'),
    'com.indomaret.isaku': (name: 'i.Saku', cardKeywords: ['isaku', 'i.saku'], cat: 'ewallet'),
    'id.astrapay.mobile': (name: 'AstraPay', cardKeywords: ['astrapay'], cat: 'ewallet'),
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

  static final RegExp _otpOrPromoRegex = RegExp(
    r'(\botp\b|kode\s+verifikasi|verification\s+code|kode\s+rahasia|jangan\s+berikan|promo\s+spesial|diskon\s+hingga|voucher\s+gratis|flash\s+sale|klaim\s+sekarang|cashback\s+s\.?d|hemat\s+hingga)',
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

  static final RegExp _incomeKeywords = RegExp(
    r'(uang\s+masuk|dana\s+masuk|saldo\s+masuk|berhasil\s+diterima|telah\s+diterima|kamu\s+menerima|anda\s+menerima|transfer\s+masuk|transfer\s+dari|kiriman\s+dari|cashback\s+masuk|cashback\s+diterima|dividen|kupon\s+cair|penjualan\s+berhasil|jual\s+berhasil|sell\s+order|received|credited|incoming\s+transfer|top\s*up\s+berhasil|isi\s+saldo\s+berhasil)',
    caseSensitive: false,
  );

  static final RegExp _expenseKeywords = RegExp(
    r'(pembayaran|bayar|dibayar|berhasil\s+bayar|transaksi\s+qris|qris|transfer\s+ke|kirim\s+ke|berhasil\s+transfer|berhasil\s+kirim|debit|pembelian|beli\s+|buy\s+order|order\s+beli|tarik\s+tunai|potongan|paid|payment|spent|purchase|sent\s+to|debited)',
    caseSensitive: false,
  );

  /// Parses a raw Android notification into a [DetectedNotificationTx],
  /// or returns null if it is not a genuine financial transaction.
  static DetectedNotificationTx? parse(
    RawNotificationEvent event, {
    required List<WalletCard> cards,
  }) {
    final combined = '${event.title} ${event.text}'.trim();
    if (combined.length < 8) return null;
    if (_otpOrPromoRegex.hasMatch(combined)) return null;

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

    // For unknown apps, require at least one transaction keyword
    if (known == null && !hasIncome && !hasExpense) {
      return null;
    }

    TransactionType txType = TransactionType.expense;
    if (hasIncome && !hasExpense) {
      txType = TransactionType.income;
    } else if (hasIncome && hasExpense) {
      // Special case: "Top up berhasil" / "Transfer masuk" -> income; "Transfer ke X berhasil" -> expense
      final low = combined.toLowerCase();
      if (low.contains('diterima') ||
          low.contains('masuk') ||
          low.contains('menerima') ||
          low.contains('received') ||
          low.contains('top up berhasil') ||
          low.contains('isi saldo berhasil') ||
          low.contains('dividen')) {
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

    // 6. Auto-match user's wallet card
    final matchedCard = _matchWalletCard(
      cards: cards,
      knownKeywords: known?.cardKeywords ?? const [],
      combinedLower: combined.toLowerCase(),
      sourceAppLower: sourceAppName.toLowerCase(),
    );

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

  static WalletCard? _matchWalletCard({
    required List<WalletCard> cards,
    required List<String> knownKeywords,
    required String combinedLower,
    required String sourceAppLower,
  }) {
    if (cards.isEmpty) return null;

    // 1. Direct keyword match against known app keywords
    for (final kw in knownKeywords) {
      for (final card in cards) {
        if (card.label.toLowerCase().contains(kw)) return card;
      }
    }

    // 2. Match card label inside notification text or app name
    for (final card in cards) {
      final lbl = card.label.trim().toLowerCase();
      if (lbl.length >= 3 &&
          (combinedLower.contains(lbl) || sourceAppLower.contains(lbl))) {
        return card;
      }
    }

    // 3. Fallback to first active non-frozen card
    for (final card in cards) {
      if (card.isActive && !card.isFrozen) return card;
    }
    return cards.first;
  }
}
