import '../data/models/transaction_record.dart';
import '../data/models/wallet_card.dart';

class ParsedQuickLog {
  const ParsedQuickLog({
    required this.amount,
    required this.type,
    required this.merchantName,
    required this.category,
    required this.matchedCard,
    required this.rawText,
  });

  final double amount; // In active displayCurrency
  final TransactionType type;
  final String merchantName;
  final String category;
  final WalletCard? matchedCard;
  final String rawText;

  bool get isValid => amount > 0 && merchantName.trim().isNotEmpty;
}

/// Offline Indonesian + English natural-language parser for Smart Quick-Log:
/// Examples:
///   "Kopi kenangan 28rb pakai GoPay" -> Expense, 28000, "Kopi Kenangan", "Food & Dining", GoPay
///   "Gaji masuk 6,5jt ke BCA"        -> Income, 6500000, "Gaji Masuk", "Income", BCA
///   "Bensin pertamax 50k dana"       -> Expense, 50000, "Bensin Pertamax", "Transport", DANA
abstract final class SmartQuickLogParser {
  static final _amountRegex = RegExp(
    r'(?:rp\.?\s*|\$\s*)?(\d+(?:[.,]\d+)*)\s*(rb|ribu|k|jt|juta|m|miliar|b)?\b',
    caseSensitive: false,
  );

  static const _incomeKeywords = <String>[
    'gaji',
    'salary',
    'masuk',
    'terima',
    'dapat',
    'bonus',
    'thr',
    'freelance',
    'komisi',
    'dividen',
    'refund',
    'cashback',
    'dibayar',
    'income',
    'paid',
    'profit',
    'cuan',
    'jualan',
    'omzet',
  ];

  static const _categoryRules = <String, List<String>>{
    'Food & Dining': [
      'kopi',
      'coffee',
      'makan',
      'nasi',
      'ayam',
      'bakso',
      'mie',
      'soto',
      'sate',
      'warteg',
      'cafe',
      'kafe',
      'resto',
      'starbucks',
      'kenangan',
      'fore',
      'chatime',
      'boba',
      'sarapan',
      'lunch',
      'dinner',
      'snack',
      'jajan',
      'minum',
      'gofood',
      'grabfood',
      'shopeefood',
      'kfc',
      'mcd',
      'pizza',
      'burger',
      'roti',
      'sushi',
    ],
    'Transport': [
      'bensin',
      'pertamax',
      'pertalite',
      'shell',
      'spbu',
      'parkir',
      'tol',
      'grab',
      'gojek',
      'goride',
      'gocar',
      'maxim',
      'indrive',
      'ojol',
      'kereta',
      'krl',
      'mrt',
      'lrt',
      'transjakarta',
      'bus',
      'tiket',
      'pesawat',
      'taxi',
      'uber',
      'servis',
      'bengkel',
    ],
    'Shopping': [
      'belanja',
      'indomaret',
      'alfamart',
      'supermarket',
      'tokopedia',
      'shopee',
      'lazada',
      'blibli',
      'baju',
      'sepatu',
      'kaos',
      'celana',
      'tas',
      'skincare',
      'sabun',
      'mart',
      'shop',
      'beli',
      'ikea',
      'uniqlo',
    ],
    'Bills & Utilities': [
      'listrik',
      'pln',
      'token',
      'air',
      'pdam',
      'wifi',
      'internet',
      'indihome',
      'biznet',
      'pulsa',
      'kuota',
      'paket data',
      'telkomsel',
      'xl',
      'indosat',
      'kos',
      'kontrakan',
      'sewa',
      'cicilan',
      'pajak',
      'bpjs',
      'tagihan',
      'bill',
      'rent',
    ],
    'Entertainment': [
      'netflix',
      'spotify',
      'youtube',
      'disney',
      'bioskop',
      'xxi',
      'cgv',
      'nonton',
      'film',
      'game',
      'steam',
      'valorant',
      'mlbb',
      'topup game',
      'konser',
      'karaoke',
      'billiard',
      'liburan',
      'hotel',
    ],
    'Health': [
      'obat',
      'apotek',
      'dokter',
      'klinik',
      'rs',
      'rumah sakit',
      'vitamin',
      'gym',
      'fitness',
      'halodoc',
      'medical',
      'dental',
      'gigi',
    ],
    'Education': [
      'buku',
      'kursus',
      'les',
      'kuliah',
      'spp',
      'udemy',
      'course',
      'seminar',
      'alat tulis',
    ],
  };

  static ParsedQuickLog parse(
    String input, {
    required List<WalletCard> cards,
  }) {
    final trimmed = input.trim();
    if (trimmed.isEmpty) {
      return ParsedQuickLog(
        amount: 0,
        type: TransactionType.expense,
        merchantName: '',
        category: 'General',
        matchedCard: cards.isNotEmpty ? cards.first : null,
        rawText: input,
      );
    }

    final lower = trimmed.toLowerCase();

    // 1. Parse numeric amount (pick the strongest/largest valid financial token)
    double bestAmount = 0;
    RegExpMatch? bestMatch;
    for (final m in _amountRegex.allMatches(trimmed)) {
      final parsed = _parseAmountToken(m.group(1)!, m.group(2));
      if (parsed > bestAmount) {
        bestAmount = parsed;
        bestMatch = m;
      }
    }

    // 2. Detect Income vs Expense
    final isIncome = _incomeKeywords.any(
      (kw) => RegExp(r'\b' + RegExp.escape(kw) + r'\b').hasMatch(lower),
    );
    final txType =
        isIncome ? TransactionType.income : TransactionType.expense;

    // 3. Match Wallet/Card from user's cards list
    WalletCard? matchedCard;
    String? matchedCardToken;
    for (final c in cards) {
      final labelLower = c.label.toLowerCase().trim();
      if (labelLower.isEmpty) continue;
      if (lower.contains(labelLower)) {
        matchedCard = c;
        matchedCardToken = labelLower;
        break;
      }
      // Match individual significant words of card label (e.g. "BCA" in "BCA Debit", "GoPay" in "GoPay Utama")
      final words = labelLower
          .split(RegExp(r'\s+'))
          .where((w) => w.length >= 3 && w != 'card' && w != 'kartu' && w != 'bank');
      for (final w in words) {
        if (RegExp(r'\b' + RegExp.escape(w) + r'\b').hasMatch(lower)) {
          matchedCard = c;
          matchedCardToken = w;
          break;
        }
      }
      if (matchedCard != null) break;
    }
    matchedCard ??= cards.where((c) => c.isActive && !c.isFrozen).firstOrNull ??
        (cards.isNotEmpty ? cards.first : null);

    // 4. Detect Category
    String category = isIncome ? 'Income' : 'General';
    if (!isIncome) {
      for (final entry in _categoryRules.entries) {
        if (entry.value.any((kw) => lower.contains(kw))) {
          category = entry.key;
          break;
        }
      }
    }

    // 5. Build clean Merchant / Title
    String cleaned = trimmed;
    if (bestMatch != null) {
      cleaned = cleaned.replaceRange(bestMatch.start, bestMatch.end, ' ');
    }
    if (matchedCardToken != null) {
      cleaned = cleaned.replaceAll(
        RegExp(r'\b' + RegExp.escape(matchedCardToken) + r'\b',
            caseSensitive: false),
        ' ',
      );
    }
    // Strip connector words left dangling
    cleaned = cleaned
        .replaceAll(
          RegExp(
            r'\b(pakai|pake|via|lewat|dengan|ke|dari|di|using|with|from|to|rp)\b',
            caseSensitive: false,
          ),
          ' ',
        )
        .replaceAll(RegExp(r'[\s,\-]+'), ' ')
        .trim();

    if (cleaned.isEmpty) {
      cleaned = isIncome ? 'Pemasukan' : 'Pengeluaran';
    } else {
      cleaned = cleaned
          .split(' ')
          .where((w) => w.isNotEmpty)
          .map((w) => w[0].toUpperCase() + w.substring(1))
          .join(' ');
    }

    return ParsedQuickLog(
      amount: bestAmount,
      type: txType,
      merchantName: cleaned,
      category: category,
      matchedCard: matchedCard,
      rawText: input,
    );
  }

  static double _parseAmountToken(String numPart, String? suffix) {
    final suf = (suffix ?? '').toLowerCase();
    double multiplier = 1;
    if (suf == 'rb' || suf == 'ribu' || suf == 'k') {
      multiplier = 1000;
    } else if (suf == 'jt' || suf == 'juta' || suf == 'm') {
      multiplier = 1000000;
    } else if (suf == 'miliar' || suf == 'b') {
      multiplier = 1000000000;
    }

    String normalized = numPart;
    if (multiplier > 1) {
      // "1,5jt" or "2.5rb" -> decimal comma/dot
      normalized = normalized.replaceAll(',', '.');
    } else {
      // Handle Indonesian thousands separators like "25.000" or "1.500.000"
      if (RegExp(r'^\d{1,3}(\.\d{3})+$').hasMatch(normalized)) {
        normalized = normalized.replaceAll('.', '');
      } else if (RegExp(r'^\d{1,3}(,\d{3})+$').hasMatch(normalized)) {
        normalized = normalized.replaceAll(',', '');
      } else {
        normalized = normalized.replaceAll(',', '.');
      }
    }

    final base = double.tryParse(normalized) ?? 0;
    return base * multiplier;
  }
}
