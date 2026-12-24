import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Optional service fee / tip mode for Dynamic QRIS (EMVCo Tag 55/56/57).
enum QrisFeeType { none, fixed, percentage }

/// Structured EMVCo / Bank Indonesia QRIS inspection metadata
/// (aligned with verssache/qris-dinamis TLV parser & validator).
class QrisParsedInfo {
  const QrisParsedInfo({
    required this.merchantName,
    required this.city,
    required this.postalCode,
    required this.nmid,
    required this.providerDomain,
    required this.providerLabel,
    required this.brandKeyword,
    required this.isDynamic,
    required this.originalAmount,
    required this.feeType,
    required this.feeValue,
    required this.mcc,
    required this.crcDeclared,
    required this.crcExpected,
    required this.isCrcValid,
  });

  final String merchantName;
  final String city;
  final String postalCode;
  final String nmid;
  final String providerDomain;
  final String providerLabel;

  /// Normalized keyword usable with WalletBrandRegistry.match(...) to resolve official SVG logo.
  final String brandKeyword;
  final bool isDynamic;
  final int? originalAmount;
  final QrisFeeType feeType;
  final double feeValue;
  final String mcc;
  final String crcDeclared;
  final String crcExpected;
  final bool isCrcValid;
}

class QrisValidationResult {
  const QrisValidationResult({
    required this.valid,
    required this.errors,
    required this.isCrcValid,
  });

  final bool valid;
  final List<String> errors;
  final bool isCrcValid;
}

/// Standard Indonesian EMVCo QRIS Parser, Validator & 2-Way Converter (Bank Indonesia / ASPI spec):
/// - Full EMVCo TLV & nested merchant tag parser (tags 26-51, 62)
/// - CRC-16/CCITT-FALSE verification & recalculation (polynomial 0x1021, initial 0xFFFF)
/// - Static -> Dynamic converter (Tag 01: 11 -> 12, Tag 54 Amount, Tag 55/56/57 Service Fee)
/// - Dynamic -> Static converter (Tag 01: 12 -> 11, strips Tag 54/55/56/57, recalculates CRC16)
abstract final class QrisDynamicConverter {
  /// Computes standard EMVCo CRC-16/CCITT-FALSE checksum (4 uppercase hex chars).
  static String crc16Ccitt(String input) {
    int crc = 0xFFFF;
    final bytes = utf8.encode(input);
    for (final b in bytes) {
      crc ^= (b & 0xFF) << 8;
      for (int i = 0; i < 8; i++) {
        if ((crc & 0x8000) != 0) {
          crc = ((crc << 1) ^ 0x1021) & 0xFFFF;
        } else {
          crc = (crc << 1) & 0xFFFF;
        }
      }
    }
    return crc.toRadixString(16).toUpperCase().padLeft(4, '0');
  }

  /// Parses top-level EMVCo TLV tags in original order.
  static List<({String tag, String value})> parseTlv(String raw) {
    final s = raw.trim();
    final out = <({String tag, String value})>[];
    int i = 0;
    while (i + 4 <= s.length) {
      final tag = s.substring(i, i + 2);
      final len = int.tryParse(s.substring(i + 2, i + 4));
      if (len == null || len < 0 || i + 4 + len > s.length) break;
      final value = s.substring(i + 4, i + 4 + len);
      out.add((tag: tag, value: value));
      i += 4 + len;
    }
    return out;
  }

  /// Structural & CRC16 validator matching EMVCo / verssache/qris-dinamis rules.
  static QrisValidationResult validateQris(String raw) {
    final clean = raw.trim();
    final errors = <String>[];
    if (clean.isEmpty) {
      return const QrisValidationResult(
        valid: false,
        errors: ['QRIS string is empty'],
        isCrcValid: false,
      );
    }
    if (!clean.startsWith('000201')) {
      errors.add('QRIS must start with Payload Format Indicator 000201');
    }
    if (clean.length < 30) {
      errors.add('QRIS string is too short');
      return QrisValidationResult(
        valid: false,
        errors: errors,
        isCrcValid: false,
      );
    }

    final bodyWithoutCrc = clean.substring(0, clean.length - 4);
    final declaredCrc = clean.substring(clean.length - 4).toUpperCase();
    final expectedCrc = crc16Ccitt(bodyWithoutCrc);
    final isCrcValid = declaredCrc == expectedCrc;
    if (!isCrcValid) {
      errors.add('CRC mismatch: expected $expectedCrc, got $declaredCrc');
    }

    final tags = parseTlv(clean);
    if (tags.isEmpty) {
      errors.add('Failed to parse EMVCo TLV structure');
      return QrisValidationResult(
        valid: false,
        errors: errors,
        isCrcValid: isCrcValid,
      );
    }

    final tagSet = tags.map((t) => t.tag).toSet();
    for (final req in const ['00', '01', '52', '53', '58', '59', '60', '63']) {
      if (!tagSet.contains(req)) {
        errors.add('Missing required tag $req');
      }
    }

    String? method;
    for (final t in tags) {
      if (t.tag == '01') {
        method = t.value;
        break;
      }
    }
    if (method != null && method != '11' && method != '12') {
      errors.add('Invalid Point of Initiation Method: $method');
    }

    final hasMerchantAccount = tags.any((t) {
      final n = int.tryParse(t.tag);
      return n != null && n >= 26 && n <= 51;
    });
    if (!hasMerchantAccount) {
      errors.add('Missing Merchant Account Information (tags 26-51)');
    }

    return QrisValidationResult(
      valid: errors.isEmpty,
      errors: errors,
      isCrcValid: isCrcValid,
    );
  }

  /// Fast structural validity check used during live input & import.
  static bool isValidQrisPayload(String raw) {
    final clean = raw.trim();
    if (clean.length < 30 || !clean.startsWith('000201')) return false;
    final tags = parseTlv(clean);
    return tags.any((t) => t.tag == '58') || tags.any((t) => t.tag == '59');
  }

  static ({String merchantName, String city}) extractMerchantInfo(String raw) {
    final parsed = parseQrisInfo(raw);
    return (merchantName: parsed.merchantName, city: parsed.city);
  }

  /// Extracts full structured EMVCo QRIS details including issuer/provider logo keyword & NMID.
  static QrisParsedInfo parseQrisInfo(String raw) {
    final clean = raw.trim();
    final tags = parseTlv(clean);

    String find(String tag) {
      for (final t in tags) {
        if (t.tag == tag) return t.value.trim();
      }
      return '';
    }

    final merchantName =
        find('59').isNotEmpty ? find('59') : 'QRIS Merchant';
    final city = find('60').isNotEmpty ? find('60') : 'Indonesia';
    final postalCode = find('61');
    final mcc = find('52');
    final isDynamic = find('01') == '12';

    final amountStr = find('54');
    final parsedAmount = amountStr.isNotEmpty
        ? (double.tryParse(amountStr)?.round())
        : null;

    final tipCode = find('55');
    QrisFeeType feeType = QrisFeeType.none;
    double feeValue = 0;
    if (tipCode == '02') {
      feeType = QrisFeeType.fixed;
      feeValue = double.tryParse(find('56')) ?? 0;
    } else if (tipCode == '03') {
      feeType = QrisFeeType.percentage;
      feeValue = double.tryParse(find('57')) ?? 0;
    }

    // Parse Merchant Account Information (Tags 26..51) for Provider & NMID
    String providerDomain = '';
    String nmid = '';
    for (final t in tags) {
      final tagNum = int.tryParse(t.tag);
      if (tagNum == null || tagNum < 26 || tagNum > 51) continue;
      final children = parseTlv(t.value);
      String domain = '';
      String merchantId = '';
      for (final c in children) {
        if (c.tag == '00' && c.value.trim().isNotEmpty) {
          domain = c.value.trim().toUpperCase();
        } else if (c.tag == '02' && c.value.trim().isNotEmpty) {
          merchantId = c.value.trim();
        }
      }
      if (tagNum == 51 && merchantId.isNotEmpty) {
        nmid = merchantId;
      } else {
        if (providerDomain.isEmpty &&
            domain.isNotEmpty &&
            !domain.contains('ID.CO.QRIS')) {
          providerDomain = domain;
        }
        if (nmid.isEmpty && merchantId.startsWith('ID')) {
          nmid = merchantId;
        }
      }
    }

    final resolved = _resolveProvider(providerDomain);

    String crcDeclared = '';
    String crcExpected = '';
    bool isCrcValid = false;
    if (clean.length >= 20) {
      crcDeclared = clean.substring(clean.length - 4).toUpperCase();
      crcExpected = crc16Ccitt(clean.substring(0, clean.length - 4));
      isCrcValid = crcDeclared == crcExpected;
    }

    return QrisParsedInfo(
      merchantName: merchantName,
      city: city,
      postalCode: postalCode,
      nmid: nmid,
      providerDomain: providerDomain,
      providerLabel: resolved.label,
      brandKeyword: resolved.brandKeyword,
      isDynamic: isDynamic,
      originalAmount: parsedAmount,
      feeType: feeType,
      feeValue: feeValue,
      mcc: mcc,
      crcDeclared: crcDeclared,
      crcExpected: crcExpected,
      isCrcValid: isCrcValid,
    );
  }

  static ({String label, String brandKeyword}) _resolveProvider(String domain) {
    final d = domain.toUpperCase();
    if (d.contains('GOPAY') || d.contains('GOJEK') || d.contains('MIDTRANS')) {
      return (label: 'GoPay', brandKeyword: 'gopay');
    }
    if (d.contains('DANA')) {
      return (label: 'DANA', brandKeyword: 'dana');
    }
    if (d.contains('SHOPEE') || d.contains('AIRPAY')) {
      return (label: 'ShopeePay', brandKeyword: 'shopeepay');
    }
    if (d.contains('OVO') || d.contains('VISIONET')) {
      return (label: 'OVO', brandKeyword: 'ovo');
    }
    if (d.contains('LINKAJA') || d.contains('FINTECHKARYA')) {
      return (label: 'LinkAja', brandKeyword: 'linkaja');
    }
    if (d.contains('BCA')) {
      return (label: 'BCA', brandKeyword: 'bca');
    }
    if (d.contains('BRI') && !d.contains('BRIS')) {
      return (label: 'BRI', brandKeyword: 'bri');
    }
    if (d.contains('MANDIRI') || d.contains('LIVIN')) {
      return (label: 'Mandiri', brandKeyword: 'mandiri');
    }
    if (d.contains('BNI')) {
      return (label: 'BNI', brandKeyword: 'bni');
    }
    if (d.contains('BSI') || d.contains('SYARIAH')) {
      return (label: 'BSI', brandKeyword: 'bsi');
    }
    if (d.contains('CIMB') || d.contains('NIAGA')) {
      return (label: 'CIMB Niaga', brandKeyword: 'cimb');
    }
    if (d.contains('PERMATA')) {
      return (label: 'Permata', brandKeyword: 'permata');
    }
    if (d.contains('DANAMON')) {
      return (label: 'Danamon', brandKeyword: 'danamon');
    }
    if (d.contains('SEABANK')) {
      return (label: 'SeaBank', brandKeyword: 'seabank');
    }
    if (d.contains('JAGO')) {
      return (label: 'Bank Jago', brandKeyword: 'jago');
    }
    if (d.contains('BTPN') || d.contains('JENIUS')) {
      return (label: 'Jenius', brandKeyword: 'jenius');
    }
    if (d.contains('NOBU')) {
      return (label: 'Nobu / QRIS', brandKeyword: 'qris');
    }
    if (d.contains('DOKU')) {
      return (label: 'DOKU', brandKeyword: 'doku');
    }
    if (d.contains('BTN')) {
      return (label: 'BTN', brandKeyword: 'btn');
    }
    if (d.contains('OCBC')) {
      return (label: 'OCBC', brandKeyword: 'ocbc');
    }
    if (d.contains('MAYBANK')) {
      return (label: 'Maybank', brandKeyword: 'maybank');
    }
    if (d.contains('MEGA')) {
      return (label: 'Bank Mega', brandKeyword: 'mega');
    }
    if (d.contains('ALLO')) {
      return (label: 'Allo Bank', brandKeyword: 'allo');
    }
    if (d.contains('BLU')) {
      return (label: 'blu BCA', brandKeyword: 'blu');
    }
    if (d.contains('NEO') || d.contains('BNC')) {
      return (label: 'Neobank', brandKeyword: 'neobank');
    }
    if (d.contains('ISAKU')) {
      return (label: 'i.saku', brandKeyword: 'isaku');
    }
    if (d.contains('SAKUKU')) {
      return (label: 'Sakuku', brandKeyword: 'bca');
    }
    if (d.isEmpty) {
      return (label: 'QRIS Nasional', brandKeyword: 'qris');
    }
    // Extract readable fallback from domain like COM.TELKOM.WWW -> TELKOM
    final parts = d
        .split('.')
        .where((p) => p.isNotEmpty && p != 'ID' && p != 'CO' && p != 'COM' && p != 'WWW')
        .toList();
    final nice = parts.isNotEmpty ? parts.first : 'QRIS';
    return (label: nice, brandKeyword: 'qris');
  }

  /// Converts ANY QRIS payload (dynamic or static) into a clean Static QRIS:
  /// - Sets Tag 01 to '11' (Static)
  /// - Strips Tag 54 (Amount), Tag 55/56/57 (Tip/Service Fee), Tag 63 (CRC)
  /// - Recalculates genuine CRC-16/CCITT-FALSE
  static String toStaticQris(String payload) {
    return toDynamicQris(
      staticPayload: payload,
      amountIdr: 0,
      feeType: QrisFeeType.none,
      feeValue: 0,
    );
  }

  /// Converts a static (or existing) QRIS string into an exact-amount Dynamic QRIS payload
  /// with optional fixed or percentage service fee (Tag 55/56/57), matching verssache/qris-dinamis.
  /// If [amountIdr] <= 0, converts cleanly to a valid Static QRIS (Tag 01 = '11', fresh CRC16).
  static String toDynamicQris({
    required String staticPayload,
    required int amountIdr,
    QrisFeeType feeType = QrisFeeType.none,
    double feeValue = 0,
  }) {
    final clean = staticPayload.trim();
    final parsed = parseTlv(clean);
    if (parsed.isEmpty) return clean;

    final isDynamic = amountIdr > 0;
    final rebuilt = <({String tag, String value})>[];
    bool has01 = false;
    bool insertedAmount = false;

    void appendAmountAndFee() {
      if (!isDynamic || insertedAmount) return;
      rebuilt.add((tag: '54', value: amountIdr.toString()));
      if (feeType == QrisFeeType.fixed && feeValue > 0) {
        rebuilt.add((tag: '55', value: '02'));
        rebuilt.add((tag: '56', value: feeValue.round().toString()));
      } else if (feeType == QrisFeeType.percentage && feeValue > 0) {
        final pctStr = feeValue == feeValue.roundToDouble()
            ? feeValue.round().toString()
            : feeValue
                .toStringAsFixed(2)
                .replaceAll(RegExp(r'0+$'), '')
                .replaceAll(RegExp(r'\.$'), '');
        rebuilt.add((tag: '55', value: '03'));
        rebuilt.add((tag: '57', value: pctStr));
      }
      insertedAmount = true;
    }

    for (final entry in parsed) {
      // Strip managed tags (re-injected cleanly in EMVCo order)
      if (entry.tag == '63' ||
          entry.tag == '54' ||
          entry.tag == '55' ||
          entry.tag == '56' ||
          entry.tag == '57') {
        continue;
      }

      if (entry.tag == '01') {
        has01 = true;
        rebuilt.add((tag: '01', value: isDynamic ? '12' : '11'));
        continue;
      }

      if (entry.tag == '58' && isDynamic && !insertedAmount) {
        appendAmountAndFee();
      }

      rebuilt.add(entry);
    }

    if (!has01 && rebuilt.isNotEmpty) {
      rebuilt.insert(1, (tag: '01', value: isDynamic ? '12' : '11'));
    }
    if (isDynamic && !insertedAmount) {
      appendAmountAndFee();
    }

    final buf = StringBuffer();
    for (final item in rebuilt) {
      final lenStr = item.value.length.toString().padLeft(2, '0');
      buf.write('${item.tag}$lenStr${item.value}');
    }
    buf.write('6304');
    final withoutCrc = buf.toString();
    final crc = crc16Ccitt(withoutCrc);
    return '$withoutCrc$crc';
  }
}

class SavedQrisProfile {
  const SavedQrisProfile({
    required this.id,
    required this.label,
    required this.merchantName,
    required this.city,
    required this.rawStaticPayload,
  });

  final String id;
  final String label;
  final String merchantName;
  final String city;
  final String rawStaticPayload;

  QrisParsedInfo get parsedInfo =>
      QrisDynamicConverter.parseQrisInfo(rawStaticPayload);

  Map<String, dynamic> toMap() => {
        'id': id,
        'label': label,
        'merchantName': merchantName,
        'city': city,
        'rawStaticPayload': rawStaticPayload,
      };

  factory SavedQrisProfile.fromMap(Map<String, dynamic> map) =>
      SavedQrisProfile(
        id: (map['id'] as String?) ?? '',
        label: (map['label'] as String?) ?? 'QRIS Saya',
        merchantName: (map['merchantName'] as String?) ?? 'QRIS Merchant',
        city: (map['city'] as String?) ?? 'Indonesia',
        rawStaticPayload: (map['rawStaticPayload'] as String?) ?? '',
      );
}

class VaultLoyaltyCard {
  const VaultLoyaltyCard({
    required this.id,
    required this.name,
    required this.memberCode,
    required this.format, // 'qr' | 'code128' | 'ean13'
    required this.accentColorValue,
    this.note = '',
  });

  final String id;
  final String name;
  final String memberCode;
  final String format;
  final int accentColorValue;
  final String note;

  VaultLoyaltyCard copyWith({
    String? id,
    String? name,
    String? memberCode,
    String? format,
    int? accentColorValue,
    String? note,
  }) {
    return VaultLoyaltyCard(
      id: id ?? this.id,
      name: name ?? this.name,
      memberCode: memberCode ?? this.memberCode,
      format: format ?? this.format,
      accentColorValue: accentColorValue ?? this.accentColorValue,
      note: note ?? this.note,
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'memberCode': memberCode,
        'format': format,
        'accentColorValue': accentColorValue,
        'note': note,
      };

  factory VaultLoyaltyCard.fromMap(Map<String, dynamic> map) =>
      VaultLoyaltyCard(
        id: (map['id'] as String?) ?? '',
        name: (map['name'] as String?) ?? 'Member Card',
        memberCode: (map['memberCode'] as String?) ?? '',
        format: (map['format'] as String?) ?? 'code128',
        accentColorValue: (map['accentColorValue'] as num?)?.toInt() ??
            0xFF00704A,
        note: (map['note'] as String?) ?? '',
      );
}

/// Encrypted local storage for Glass Wallet's QR/Barcode Vault & Static QRIS profiles.
class QrVaultService {
  QrVaultService._();
  static final QrVaultService instance = QrVaultService._();

  static const _kQrisKey = 'astralith_qr_vault_qris_v1';
  static const _kLoyaltyKey = 'astralith_qr_vault_loyalty_v1';
  static const _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(
      encryptedSharedPreferences: true,
      resetOnError: true,
    ),
  );

  Future<List<SavedQrisProfile>> loadQrisProfiles() async {
    try {
      final raw = await _storage.read(key: _kQrisKey);
      if (raw == null || raw.isEmpty) return const [];
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(SavedQrisProfile.fromMap)
          .where((e) => e.rawStaticPayload.isNotEmpty)
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> saveQrisProfiles(List<SavedQrisProfile> items) async {
    try {
      await _storage.write(
        key: _kQrisKey,
        value: jsonEncode(items.map((e) => e.toMap()).toList()),
      );
    } catch (_) {}
  }

  Future<List<VaultLoyaltyCard>> loadLoyaltyCards() async {
    try {
      final raw = await _storage.read(key: _kLoyaltyKey);
      if (raw == null || raw.isEmpty) return const [];
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(VaultLoyaltyCard.fromMap)
          .where((e) => e.memberCode.isNotEmpty)
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> saveLoyaltyCards(List<VaultLoyaltyCard> items) async {
    try {
      await _storage.write(
        key: _kLoyaltyKey,
        value: jsonEncode(items.map((e) => e.toMap()).toList()),
      );
    } catch (_) {}
  }

  Future<void> clearAll() async {
    try {
      await _storage.delete(key: _kQrisKey);
      await _storage.delete(key: _kLoyaltyKey);
    } catch (_) {}
  }
}
