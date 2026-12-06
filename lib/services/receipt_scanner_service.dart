import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

class ParsedReceipt {
  const ParsedReceipt({
    required this.merchantName,
    required this.totalAmount,
    required this.category,
    required this.rawText,
  });

  final String merchantName;
  final double? totalAmount;
  final String category;
  final String rawText;
}

/// 100% On-Device Offline OCR Receipt Scanner + Indonesian/International Parser (v2.0.0)
class ReceiptScannerService {
  Future<ParsedReceipt> scanImageFile(String imagePath) async {
    final inputImage = InputImage.fromFilePath(imagePath);
    final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
    try {
      final recognized = await recognizer.processImage(inputImage);
      return parseReceiptText(recognized.text);
    } finally {
      await recognizer.close();
    }
  }

  /// Pure deterministic receipt text parser (unit-tested for Indonesian & English receipts).
  static ParsedReceipt parseReceiptText(String rawText) {
    final lines = rawText
        .split(RegExp(r'\r?\n'))
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();

    final merchant = _extractMerchant(lines);
    final total = _extractTotal(lines);
    final category = _inferCategory('$merchant\n$rawText');

    return ParsedReceipt(
      merchantName: merchant,
      totalAmount: total,
      category: category,
      rawText: rawText.trim(),
    );
  }

  static String _extractMerchant(List<String> lines) {
    final skipPatterns = RegExp(
      r'^(jl\.?|jalan|telp|phone|npwp|struk|receipt|invoice|nota|kasir|cashier|tgl|tanggal|date|waktu|time|no\.|ref|pos|pt\s|cv\s|\d{2}[/-]\d{2})',
      caseSensitive: false,
    );

    for (final line in lines.take(7)) {
      final cleaned = line.replaceAll(RegExp(r'[*=#_-]{2,}'), '').trim();
      if (cleaned.length < 3) continue;
      if (skipPatterns.hasMatch(cleaned)) continue;
      // Skip lines that are mostly digits/symbols
      final letterCount = RegExp(r'[A-Za-z]').allMatches(cleaned).length;
      if (letterCount < 3) continue;
      return cleaned.length > 36 ? cleaned.substring(0, 36).trim() : cleaned;
    }
    return 'Receipt Purchase';
  }

  static double? _extractTotal(List<String> lines) {
    final excludeLine = RegExp(
      r'\b(kembali|kembalian|change|diskon|discount|hemat|potongan|poin|point|pajak|ppn|tax|qty|item)\b',
      caseSensitive: false,
    );
    final highPriorityTotal = RegExp(
      r'\b(grand\s*total|total\s*bayar|total\s*belanja|total\s*tagihan|jumlah\s*bayar|amount\s*due|net\s*total|total)\b',
      caseSensitive: false,
    );
    final mediumPriorityTotal = RegExp(
      r'\b(subtotal|sub\s*total|tunai|cash|qris|debit|kredit|transfer|bayar|paid|payment)\b',
      caseSensitive: false,
    );

    double? bestHigh;
    double? bestMedium;
    double? largestValid;

    for (int i = 0; i < lines.length; i++) {
      final line = lines[i];
      if (excludeLine.hasMatch(line)) continue;

      final isHigh = highPriorityTotal.hasMatch(line);
      final isMed = !isHigh && mediumPriorityTotal.hasMatch(line);

      final numsOnLine = _extractNumbersFromLine(line);
      double? candidate = numsOnLine.isNotEmpty ? numsOnLine.last : null;

      // If total label has number on the very next line (common on thermal receipts)
      if ((isHigh || isMed) && candidate == null && i + 1 < lines.length) {
        final nextLine = lines[i + 1];
        if (!excludeLine.hasMatch(nextLine)) {
          final nextNums = _extractNumbersFromLine(nextLine);
          if (nextNums.isNotEmpty) candidate = nextNums.last;
        }
      }

      if (candidate != null && candidate > 0) {
        if (isHigh) {
          // Prefer the last / largest high-priority TOTAL line
          if (bestHigh == null || candidate >= bestHigh) {
            bestHigh = candidate;
          }
        } else if (isMed) {
          if (bestMedium == null || candidate >= bestMedium) {
            bestMedium = candidate;
          }
        }
        if (largestValid == null || candidate > largestValid) {
          largestValid = candidate;
        }
      }
    }

    return bestHigh ?? bestMedium ?? largestValid;
  }

  static List<double> _extractNumbersFromLine(String line) {
    // Strip dates (dd/mm/yyyy, yyyy-mm-dd) & times (HH:mm:ss) first
    final sanitized = line
        .replaceAll(RegExp(r'\b\d{1,4}[/-]\d{1,2}[/-]\d{2,4}\b'), ' ')
        .replaceAll(RegExp(r'\b\d{1,2}:\d{2}(:\d{2})?\b'), ' ')
        .replaceAll(RegExp(r'\b0\d{8,14}\b'), ' '); // phone numbers

    final matches = RegExp(
      r'(?:Rp\.?\s*|\$\s*)?(\d{1,3}(?:[.,]\d{3})+(?:[.,]\d{1,2})?|\d+(?:[.,]\d{1,2})?)',
      caseSensitive: false,
    ).allMatches(sanitized);

    final values = <double>[];
    for (final m in matches) {
      final raw = m.group(1);
      if (raw == null) continue;
      final parsed = _parseLocalizedAmount(raw);
      // Ignore tiny counts (1, 2) or huge invoice IDs (> 10 billion)
      if (parsed != null && parsed >= 1 && parsed < 1e10) {
        values.add(parsed);
      }
    }
    return values;
  }

  static double? _parseLocalizedAmount(String raw) {
    final s = raw.trim();
    if (s.isEmpty) return null;

    // Pattern 1: Indonesian dot-thousands with optional comma decimal: 1.250.000 or 45.500 or 45.500,00
    if (RegExp(r'^\d{1,3}(\.\d{3})+(,\d{1,2})?$').hasMatch(s)) {
      final normalized = s.replaceAll('.', '').replaceAll(',', '.');
      return double.tryParse(normalized);
    }

    // Pattern 2: English comma-thousands with optional dot decimal: 1,250.50 or 45,500
    if (RegExp(r'^\d{1,3}(,\d{3})+(\.\d{1,2})?$').hasMatch(s)) {
      final normalized = s.replaceAll(',', '');
      return double.tryParse(normalized);
    }

    // Pattern 3: Single decimal comma (e.g. 45,50)
    if (RegExp(r'^\d+,\d{1,2}$').hasMatch(s)) {
      return double.tryParse(s.replaceAll(',', '.'));
    }

    // Pattern 4: Plain integer or dot decimal (e.g. 12.50 or 45500)
    return double.tryParse(s);
  }

  static String _inferCategory(String text) {
    final lower = text.toLowerCase();
    if (RegExp(
      r'kopi|coffee|starbucks|kenangan|janji jiwa|fore|kfc|mcd|burger|pizza|resto|warung|cafe|bakery|bread|roti|ramen|sushi|mie|nasi|hokben|solaria|mixue|chatime|indomaret|alfamart|alfamidi|superindo|hypermart|grocer|mart|food',
    ).hasMatch(lower)) {
      return 'Food & Dining';
    }
    if (RegExp(
      r'grab|gojek|uber|taxi|bluebird|pertamina|shell|bensin|spbu|parkir|parking|tol|kai|kereta|tiket|flight|garuda|lion air|transjakarta|mrt',
    ).hasMatch(lower)) {
      return 'Transport';
    }
    if (RegExp(
      r'pln|listrik|pdam|telkom|indihome|biznet|xl|telkomsel|indosat|pulsa|paket data|internet|token',
    ).hasMatch(lower)) {
      return 'Utilities';
    }
    if (RegExp(
      r'apple|ibox|erafone|samsung|xiaomi|computer|laptop|elektronik|gadget|tokopedia|shopee|blibli|lazada',
    ).hasMatch(lower)) {
      return 'Tech & Gear';
    }
    if (RegExp(
      r'apotek|kimia farma|guardian|watsons|klinik|rumah sakit|hospital|dokter|pharmacy|obat',
    ).hasMatch(lower)) {
      return 'Health';
    }
    if (RegExp(
      r'uniqlo|zara|h&m|mall|fashion|sepatu|baju|miniso|mr\.?\s*diy|ikea|ace hardware',
    ).hasMatch(lower)) {
      return 'Shopping';
    }
    return 'General';
  }
}
