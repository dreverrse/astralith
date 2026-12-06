import 'dart:math' as math;
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

class ParsedReceipt {
  const ParsedReceipt({
    required this.merchantName,
    required this.totalAmount,
    required this.category,
    required this.rawText,
    this.candidateTotals = const [],
    this.detectedItemCount = 0,
  });

  final String merchantName;
  final double? totalAmount;
  final String category;
  final String rawText;
  final List<double> candidateTotals;
  final int detectedItemCount;
}

class _PositionedLine {
  const _PositionedLine({
    required this.text,
    required this.left,
    required this.top,
    required this.bottom,
  });

  final String text;
  final double left;
  final double top;
  final double bottom;

  double get centerY => (top + bottom) / 2.0;
  double get height => math.max(8.0, bottom - top);
}

/// 100% On-Device Offline OCR Receipt Scanner + Spatial 2D Row Reconstructor
/// & Multi-Item Indonesian/International Parser (v2.1.6)
class ReceiptScannerService {
  Future<ParsedReceipt> scanImageFile(String imagePath) async {
    final inputImage = InputImage.fromFilePath(imagePath);
    final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
    try {
      final recognized = await recognizer.processImage(inputImage);
      final reconstructed = reconstructVisualRows(recognized);
      final textToParse =
          reconstructed.trim().isNotEmpty ? reconstructed : recognized.text;
      return parseReceiptText(textToParse);
    } finally {
      await recognizer.close();
    }
  }

  /// Reconstructs visual horizontal rows from ML Kit blocks/lines using bounding boxes.
  /// Crucial for multi-item 2-column thermal receipts where ML Kit separates
  /// left-column item/TOTAL labels from right-column prices into separate blocks.
  static String reconstructVisualRows(RecognizedText recognized) {
    final items = <_PositionedLine>[];
    for (final block in recognized.blocks) {
      for (final line in block.lines) {
        final txt = line.text.trim();
        if (txt.isEmpty) continue;
        final box = line.boundingBox;
        items.add(
          _PositionedLine(
            text: txt,
            left: box.left.toDouble(),
            top: box.top.toDouble(),
            bottom: box.bottom.toDouble(),
          ),
        );
      }
    }
    if (items.isEmpty) return recognized.text;

    // Sort top-to-bottom, then left-to-right
    items.sort((a, b) {
      final dy = a.centerY.compareTo(b.centerY);
      if (dy != 0) return dy;
      return a.left.compareTo(b.left);
    });

    final rows = <List<_PositionedLine>>[];
    for (final item in items) {
      if (rows.isEmpty) {
        rows.add([item]);
        continue;
      }
      final currentRow = rows.last;
      final avgY =
          currentRow.map((e) => e.centerY).reduce((a, b) => a + b) /
              currentRow.length;
      final avgH =
          currentRow.map((e) => e.height).reduce((a, b) => a + b) /
              currentRow.length;
      final tolerance = math.max(10.0, avgH * 0.58);

      if ((item.centerY - avgY).abs() <= tolerance) {
        currentRow.add(item);
      } else {
        rows.add([item]);
      }
    }

    final buffer = StringBuffer();
    for (final row in rows) {
      row.sort((a, b) => a.left.compareTo(b.left));
      buffer.writeln(row.map((e) => e.text).join('  '));
    }
    return buffer.toString().trim();
  }

  /// Pure deterministic receipt text parser (unit-tested for multi-item ID & EN receipts).
  static ParsedReceipt parseReceiptText(String rawText) {
    final lines = rawText
        .split(RegExp(r'\r?\n'))
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();

    final merchant = _extractMerchant(lines);
    final totalResult = _extractTotalAndCandidates(lines);
    final itemCount = _estimateItemCount(lines);
    final category = _inferCategory('$merchant\n$rawText');

    return ParsedReceipt(
      merchantName: merchant,
      totalAmount: totalResult.bestTotal,
      category: category,
      rawText: rawText.trim(),
      candidateTotals: totalResult.candidates,
      detectedItemCount: itemCount,
    );
  }

  static final List<(RegExp, String)> _knownBrands = [
    (RegExp(r'\bindomaret\b|indomarco\s+prismatama', caseSensitive: false), 'Indomaret'),
    (RegExp(r'\balfamart\b|sumber\s+alfaria\s+trijaya', caseSensitive: false), 'Alfamart'),
    (RegExp(r'\balfamidi\b|midi\s+utama', caseSensitive: false), 'Alfamidi'),
    (RegExp(r'\bsuper\s*indo\b|lion\s+super\s+indo', caseSensitive: false), 'Superindo'),
    (RegExp(r'\bhypermart\b|matahari\s+putra\s+prima', caseSensitive: false), 'Hypermart'),
    (RegExp(r'\btransmart\b|carrefour', caseSensitive: false), 'Transmart'),
    (RegExp(r'\blawson\b', caseSensitive: false), 'Lawson'),
    (RegExp(r'\bfamily\s*mart\b', caseSensitive: false), 'FamilyMart'),
    (RegExp(r'\bcircle\s*k\b', caseSensitive: false), 'Circle K'),
    (RegExp(r'\bstarbucks\b|sari\s+coffee\s+indonesia', caseSensitive: false), 'Starbucks'),
    (RegExp(r'kopi\s+kenangan|bumi\s+berkah\s+boga', caseSensitive: false), 'Kopi Kenangan'),
    (RegExp(r'\bfore\s+coffee\b', caseSensitive: false), 'Fore Coffee'),
    (RegExp(r'janji\s+jiwa', caseSensitive: false), 'Janji Jiwa'),
    (RegExp(r'\btuku\b|toko\s+kopi\s+tuku', caseSensitive: false), 'Kopi Tuku'),
    (RegExp(r'\bmcdonald|\bmcd\b|rekso\s+nasional\s+food', caseSensitive: false), "McDonald's"),
    (RegExp(r'\bkfc\b|fast\s+food\s+indonesia', caseSensitive: false), 'KFC'),
    (RegExp(r'\bhokben\b|hoka\s+hoka\s+bento', caseSensitive: false), 'HokBen'),
    (RegExp(r'\bsolaria\b', caseSensitive: false), 'Solaria'),
    (RegExp(r'\bmixue\b', caseSensitive: false), 'Mixue'),
    (RegExp(r'\bchatime\b', caseSensitive: false), 'Chatime'),
    (RegExp(r'burger\s+king', caseSensitive: false), 'Burger King'),
    (RegExp(r'pizza\s+hut', caseSensitive: false), 'Pizza Hut'),
    (RegExp(r'bakmi\s+gm', caseSensitive: false), 'Bakmi GM'),
    (RegExp(r'marugame', caseSensitive: false), 'Marugame Udon'),
    (RegExp(r'richeese', caseSensitive: false), 'Richeese Factory'),
    (RegExp(r'holland\s+bakery', caseSensitive: false), 'Holland Bakery'),
    (RegExp(r'\bmako\b|breadtalk', caseSensitive: false), 'MAKO Bakery'),
    (RegExp(r'\bpertamina\b|\bspbu\b', caseSensitive: false), 'Pertamina SPBU'),
    (RegExp(r'\bshell\b', caseSensitive: false), 'Shell'),
    (RegExp(r'kimia\s+farma', caseSensitive: false), 'Kimia Farma'),
    (RegExp(r'\bguardian\b', caseSensitive: false), 'Guardian'),
    (RegExp(r'\bwatsons\b', caseSensitive: false), 'Watsons'),
    (RegExp(r'\buniqlo\b', caseSensitive: false), 'Uniqlo'),
    (RegExp(r'\bminiso\b', caseSensitive: false), 'Miniso'),
    (RegExp(r'mr\.?\s*diy', caseSensitive: false), 'MR.DIY'),
    (RegExp(r'\bikea\b', caseSensitive: false), 'IKEA'),
    (RegExp(r'ace\s+hardware|azko', caseSensitive: false), 'AZKO / ACE'),
    (RegExp(r'\bgramedia\b', caseSensitive: false), 'Gramedia'),
    (RegExp(r'\bshopee\b', caseSensitive: false), 'Shopee'),
    (RegExp(r'\btokopedia\b', caseSensitive: false), 'Tokopedia'),
    (RegExp(r'\bgojek\b|gofood', caseSensitive: false), 'Gojek'),
    (RegExp(r'\bgrab\b|grabfood', caseSensitive: false), 'Grab'),
  ];

  static bool _looksLikeItemLine(String line) {
    final trimmed = line.trim();
    if (trimmed.isEmpty) return false;
    // Starts with quantity like "2x ", "1 x ", "3 PCS", "2 " followed by product
    if (RegExp(r'^\d{1,3}\s*[xX×@]\s*\S').hasMatch(trimmed)) return true;
    // Contains "@ 5.000" or "2 x 12.000" unit pricing
    if (RegExp(r'\d+\s*[xX×@]\s*(?:Rp\.?\s*)?\d{1,3}(?:[.,]\d{3})+')
        .hasMatch(trimmed)) {
      return true;
    }
    // Ends with a price (e.g. "AIR MINERAL 600ML   4.500" or "Latte $5.75")
    if (RegExp(
      r'(?:\s{2,}|\s+(?:Rp\.?\s*|\$\s*))(\d{1,3}(?:[.,]\d{3})+(?:[.,]\d{1,2})?|\d+\.\d{2})\s*(?:,-)?$',
      caseSensitive: false,
    ).hasMatch(trimmed)) {
      return true;
    }
    // Contains typical grocery/menu packaging sizes + any digits
    if (RegExp(
      r'\b\d+\s*(ml|gr|gram|kg|ltr|liter|pcs|btl|pack|sachet|bks|bungkus|box|cup|kaleng|can)\b',
      caseSensitive: false,
    ).hasMatch(trimmed)) {
      return true;
    }
    return false;
  }

  static bool _isHeaderBoundary(String line) {
    final trimmed = line.trim();
    // Divider line like "----------" or "=========="
    if (RegExp(r'^[-=*_.]{5,}$').hasMatch(trimmed)) return true;
    // Table column header
    if (RegExp(
      r'\b(qty|item|nama\s+barang|deskripsi|description|harga|price|jml)\b.*\b(harga|price|total|subtotal|qty|jml)\b',
      caseSensitive: false,
    ).hasMatch(trimmed)) {
      return true;
    }
    return false;
  }

  static String _extractMerchant(List<String> lines) {
    if (lines.isEmpty) return 'Receipt Purchase';

    // Isolate header zone (top lines before items start, capped at 10 lines)
    final headerLines = <String>[];
    for (int i = 0; i < lines.length && i < 12; i++) {
      final line = lines[i];
      if (i >= 2 && _isHeaderBoundary(line)) break;
      if (i >= 1 && _looksLikeItemLine(line)) break;
      headerLines.add(line);
    }
    final searchZone =
        headerLines.isNotEmpty ? headerLines : lines.take(8).toList();

    final metadataPatterns = RegExp(
      r'^(jl\.?|jalan|komp\.?|komplek|ruko|gedung|mall\b|plaza\b|lt\.?|lantai|blok\b|kec\.?|kel\.?|kab\.?|kota\b|rt\s*\d|rw\s*\d|telp|tlp|phone|hp\b|wa\b|fax|npwp|struk|receipt|invoice|nota|bon\b|kasir|cashier|operator|tgl|tanggal|date|waktu|time|no\.?\s*(struk|nota|bon|trx|ref|order|inv)|ref\b|trx\b|pos\b|shift\b|meja|table|selamat\s+datang|welcome|terima\s+kasih|thank\s+you|www\.|http|@|ig\s*:|call\s+center|layanan|harga\s+sudah|\d{2}[/-]\d{2})',
      caseSensitive: false,
    );
    final legalEntityPrefix = RegExp(r'^(pt\.?|cv\.?|ud\.?|tbk\.?)\s+', caseSensitive: false);
    final totalWords = RegExp(
      r'\b(total|subtotal|tunai|cash|kembali|diskon|ppn|pajak|qris|debit|kredit)\b',
      caseSensitive: false,
    );

    // 1. Check for a specific brand branch line in header (e.g. "INDOMARET SUDIRMAN 42", "STARBUCKS RESERVE")
    String? mappedBrandFallback;
    for (final line in searchZone) {
      final cleaned = line.replaceAll(RegExp(r'[*=#_]{2,}'), '').trim();
      if (cleaned.length < 3 || _looksLikeItemLine(cleaned)) continue;
      for (final (pattern, brandName) in _knownBrands) {
        if (pattern.hasMatch(cleaned)) {
          // If it's a PT/CV corporate line (e.g. "PT INDOMARCO PRISMATAMA"), save brand fallback
          // and keep checking next line for actual branch name ("INDOMARET SUDIRMAN 42")!
          if (legalEntityPrefix.hasMatch(cleaned)) {
            mappedBrandFallback ??= brandName;
          } else {
            return cleaned.length > 36
                ? cleaned.substring(0, 36).trim()
                : cleaned;
          }
        }
      }
    }

    // 2. Check clean non-metadata, non-item header lines (prioritize lines without numbers/prices)
    String? legalFallback;
    for (final line in searchZone) {
      final cleaned = line.replaceAll(RegExp(r'[*=#_-]{2,}'), '').trim();
      if (cleaned.length < 3) continue;
      if (metadataPatterns.hasMatch(cleaned)) continue;
      if (totalWords.hasMatch(cleaned)) continue;
      if (_looksLikeItemLine(cleaned)) continue;

      final letterCount = RegExp(r'[A-Za-z]').allMatches(cleaned).length;
      final digitCount = RegExp(r'\d').allMatches(cleaned).length;
      if (letterCount < 3) continue;
      // Skip lines that are predominantly numeric (IDs, phone numbers, zip codes)
      if (digitCount > letterCount) continue;

      if (legalEntityPrefix.hasMatch(cleaned)) {
        legalFallback ??= cleaned;
        continue;
      }

      return cleaned.length > 36 ? cleaned.substring(0, 36).trim() : cleaned;
    }

    // 3. Use recognized brand name from PT/CV header (e.g. PT SUMBER ALFARIA TRIJAYA -> Alfamart)
    if (mappedBrandFallback != null) return mappedBrandFallback;

    // 4. Scan full receipt text for a known brand logo/footer mention (e.g. "Terima kasih belanja di Indomaret")
    final fullText = lines.join('\n');
    for (final (pattern, brandName) in _knownBrands) {
      if (pattern.hasMatch(fullText)) {
        return brandName;
      }
    }

    // 5. Fallback to cleaned PT/CV name if present
    if (legalFallback != null) {
      return legalFallback.length > 36
          ? legalFallback.substring(0, 36).trim()
          : legalFallback;
    }

    return 'Receipt Purchase';
  }

  static int _estimateItemCount(List<String> lines) {
    int count = 0;
    for (final line in lines) {
      if (_looksLikeItemLine(line)) count++;
    }
    return count;
  }

  static ({double? bestTotal, List<double> candidates})
      _extractTotalAndCandidates(List<String> lines) {
    // Only exclude lines that are CLEARLY non-total payment/change/discount lines.
    // IMPORTANT: Do NOT exclude "item" or "qty" or "ppn" globally because Indonesian
    // multi-item receipts frequently print "TOTAL 18 ITEM  185.000" or "TOTAL (INC. PPN) 185.000"!
    final hardExcludeLine = RegExp(
      r'\b(kembali|kembalian|change|diskon|discount|hemat|potongan|voucher|poin|point|saldo|balance|kembalinya|uang\s+kembali)\b',
      caseSensitive: false,
    );
    final taxOnlyLine = RegExp(
      r'^\s*(ppn|pajak|tax|pb1|service|biaya\s+layanan|admin|ongkir|delivery)\b',
      caseSensitive: false,
    );

    final tier1Total = RegExp(
      r'\b(grand\s*total|total\s*bayar|total\s*belanja|total\s*tagihan|total\s*pembayaran|total\s*transaksi|total\s*harga|total\s*akhir|harga\s*jual|jumlah\s*bayar|amount\s*due|net\s*total|netto|total\s*net)\b',
      caseSensitive: false,
    );
    final tier2Total = RegExp(
      r'\b(total|jumlah|tagihan)\b',
      caseSensitive: false,
    );
    final tier3Payment = RegExp(
      r'\b(subtotal|sub\s*total|qris|debit|kredit|credit|gopay|ovo|dana|shopeepay|transfer|bca|mandiri|bri|bni|tunai|cash|bayar|paid|payment)\b',
      caseSensitive: false,
    );

    double? bestTier1;
    double? bestTier2;
    double? bestTier3;
    final allCandidates = <double>{};

    // Scan from top to bottom; later TOTAL lines (bottom of receipt) take priority over earlier ones
    for (int i = 0; i < lines.length; i++) {
      final line = lines[i];
      if (hardExcludeLine.hasMatch(line)) continue;
      if (taxOnlyLine.hasMatch(line)) continue;

      final isT1 = tier1Total.hasMatch(line);
      final isT2 = !isT1 &&
          tier2Total.hasMatch(line) &&
          !RegExp(r'\bsub\s*total\b', caseSensitive: false).hasMatch(line);
      final isT3 = !isT1 && !isT2 && tier3Payment.hasMatch(line);

      final numsOnLine = _extractPriceNumbersFromLine(
        line,
        stripItemCount: isT1 || isT2,
      );
      double? candidate = numsOnLine.isNotEmpty ? numsOnLine.last : null;

      // Multi-line thermal receipt lookahead (up to 2 lines below a bare TOTAL label)
      if ((isT1 || isT2 || isT3) && candidate == null) {
        for (int look = 1; look <= 2 && i + look < lines.length; look++) {
          final nextLine = lines[i + look];
          if (hardExcludeLine.hasMatch(nextLine) ||
              taxOnlyLine.hasMatch(nextLine)) {
            break;
          }
          // Skip a pure count line like "12 ITEM" or "QTY 15" and keep looking 1 more line
          if (RegExp(r'^\s*\(?\d{1,3}\s*(item|items|qty|pcs)\)?\s*$',
                  caseSensitive: false)
              .hasMatch(nextLine)) {
            continue;
          }
          final nextNums = _extractPriceNumbersFromLine(
            nextLine,
            stripItemCount: true,
          );
          if (nextNums.isNotEmpty) {
            candidate = nextNums.last;
            break;
          }
        }
      }

      if (candidate != null && candidate > 0) {
        if (isT1) {
          bestTier1 = candidate;
          allCandidates.add(candidate);
        } else if (isT2) {
          bestTier2 = candidate;
          allCandidates.add(candidate);
        } else if (isT3) {
          bestTier3 ??= candidate;
          allCandidates.add(candidate);
        }
      }
    }

    // Fallback: if no TOTAL keyword matched (e.g. cropped bottom or faded label),
    // compute sum of detected item line prices AND inspect largest valid price in bottom half.
    double? sumOfItems;
    double? largestBottomPrice;
    final bottomStart = (lines.length * 0.45).floor();
    double itemRunningSum = 0;
    int pricedItems = 0;

    for (int i = 0; i < lines.length; i++) {
      final line = lines[i];
      if (hardExcludeLine.hasMatch(line)) continue;
      final nums = _extractPriceNumbersFromLine(line, stripItemCount: true);
      if (nums.isEmpty) continue;
      final p = nums.last;
      if (i >= bottomStart) {
        if (largestBottomPrice == null || p > largestBottomPrice) {
          largestBottomPrice = p;
        }
        allCandidates.add(p);
      }
      if (_looksLikeItemLine(line)) {
        itemRunningSum += p;
        pricedItems++;
      }
    }
    if (pricedItems >= 2 && itemRunningSum > 0) {
      sumOfItems = itemRunningSum;
      allCandidates.add(sumOfItems);
    }

    final best =
        bestTier1 ?? bestTier2 ?? bestTier3 ?? largestBottomPrice ?? sumOfItems;

    final sortedCandidates = allCandidates.toList()
      ..sort((a, b) => b.compareTo(a));
    if (best != null) {
      sortedCandidates.remove(best);
      sortedCandidates.insert(0, best);
    }

    return (
      bestTotal: best,
      candidates: sortedCandidates.take(4).toList(),
    );
  }

  static List<double> _extractPriceNumbersFromLine(
    String line, {
    bool stripItemCount = false,
  }) {
    var sanitized = line
        // Strip dates (dd/mm/yyyy, dd-mm-yy, yyyy-mm-dd)
        .replaceAll(RegExp(r'\b\d{1,4}[/-]\d{1,2}[/-]\d{2,4}\b'), ' ')
        // Strip times (HH:mm:ss or HH:mm)
        .replaceAll(RegExp(r'\b\d{1,2}:\d{2}(:\d{2})?\b'), ' ')
        // Strip phone numbers & barcodes (8+ consecutive digits with no separator)
        .replaceAll(RegExp(r'\b\d{8,20}\b'), ' ')
        // Strip trailing Indonesian ",-" currency suffix (e.g. "125.000,-")
        .replaceAll(',-', ' ')
        // Strip percentages like "11%" or "10%"
        .replaceAll(RegExp(r'\b\d{1,3}(?:[.,]\d+)?%'), ' ');

    if (stripItemCount) {
      // Strip item/qty counts like "12 ITEM", "ITEM 12", "(15 PCS)", "QTY: 8"
      sanitized = sanitized
          .replaceAll(
            RegExp(r'\(?\b\d{1,3}\s*(item|items|pcs|qty|brg|barang|produk)\b\)?',
                caseSensitive: false),
            ' ',
          )
          .replaceAll(
            RegExp(r'\b(item|items|qty|jml\s*item)\s*[:=]?\s*\d{1,3}\b',
                caseSensitive: false),
            ' ',
          );
    }

    // Also normalize OCR space inside grouped IDR thousands right after Rp (e.g. "Rp 125 000" -> "Rp 125.000")
    sanitized = sanitized.replaceAllMapped(
      RegExp(r'(Rp\.?\s*)(\d{1,3})\s+(\d{3})(?!\d)', caseSensitive: false),
      (m) => '${m.group(1)}${m.group(2)}.${m.group(3)}',
    );

    final matches = RegExp(
      r'(?:Rp\.?\s*|IDR\s*|\$\s*)?(\d{1,3}(?:[.,]\d{3})+(?:[.,]\d{1,2})?|\d+(?:[.,]\d{1,2})?)',
      caseSensitive: false,
    ).allMatches(sanitized);

    final values = <double>[];
    for (final m in matches) {
      final fullMatch = m.group(0) ?? '';
      final raw = m.group(1);
      if (raw == null) continue;
      final parsed = _parseLocalizedAmount(raw);
      if (parsed == null) continue;
      final hasCurrencyPrefix =
          RegExp(r'(Rp|IDR|\$)', caseSensitive: false).hasMatch(fullMatch);
      final hasDecimal = (raw.contains('.') && raw.split('.').last.length <= 2) ||
          (raw.contains(',') && raw.split(',').last.length <= 2);
      if (stripItemCount && !hasCurrencyPrefix && !hasDecimal && parsed < 50) {
        continue;
      }
      if (parsed >= 1 && parsed < 1e9) {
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
      r'kopi|coffee|starbucks|kenangan|janji jiwa|fore|tuku|kfc|mcd|burger|pizza|resto|warung|cafe|bakery|bread|roti|ramen|sushi|mie|nasi|hokben|solaria|mixue|chatime|indomaret|alfamart|alfamidi|superindo|hypermart|transmart|lawson|familymart|grocer|mart|food|bakmi|marugame|richeese',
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
      r'uniqlo|zara|h&m|mall|fashion|sepatu|baju|miniso|mr\.?\s*diy|ikea|ace hardware|azko|gramedia',
    ).hasMatch(lower)) {
      return 'Shopping';
    }
    return 'General';
  }
}
