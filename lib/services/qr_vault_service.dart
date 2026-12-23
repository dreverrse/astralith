import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Standard Indonesian EMVCo QRIS Static-to-Dynamic Converter (Bank Indonesia / ASPI spec).
/// - Parses TLV tags cleanly
/// - Switches Tag 01 (Point of Initiation Method) from 11 (Static) -> 12 (Dynamic)
/// - Injects Tag 54 (Transaction Amount) in IDR
/// - Recalculates genuine CRC-16/CCITT-FALSE (polynomial 0x1021, initial 0xFFFF)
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

  static bool isValidQrisPayload(String raw) {
    final clean = raw.trim();
    if (clean.length < 30 || !clean.startsWith('000201')) return false;
    final tags = parseTlv(clean);
    return tags.any((t) => t.tag == '58') || tags.any((t) => t.tag == '59');
  }

  static ({String merchantName, String city}) extractMerchantInfo(String raw) {
    final tags = parseTlv(raw);
    String name = 'QRIS Merchant';
    String city = 'Indonesia';
    for (final t in tags) {
      if (t.tag == '59' && t.value.trim().isNotEmpty) name = t.value.trim();
      if (t.tag == '60' && t.value.trim().isNotEmpty) city = t.value.trim();
    }
    return (merchantName: name, city: city);
  }

  /// Converts a static QRIS string into an exact-amount Dynamic QRIS payload.
  /// If [amountIdr] <= 0, returns the validated static payload with fresh CRC.
  static String toDynamicQris({
    required String staticPayload,
    required int amountIdr,
  }) {
    final clean = staticPayload.trim();
    final parsed = parseTlv(clean);
    if (parsed.isEmpty) return clean;

    final rebuilt = <({String tag, String value})>[];
    bool has01 = false;
    bool inserted54 = false;

    for (final entry in parsed) {
      if (entry.tag == '63') continue; // CRC recalculated at end
      if (entry.tag == '54') continue; // Existing amount replaced

      if (entry.tag == '01') {
        has01 = true;
        rebuilt.add((tag: '01', value: amountIdr > 0 ? '12' : '11'));
        continue;
      }

      if (entry.tag == '58' && amountIdr > 0 && !inserted54) {
        rebuilt.add((tag: '54', value: amountIdr.toString()));
        inserted54 = true;
      }

      rebuilt.add(entry);
    }

    if (!has01 && rebuilt.isNotEmpty) {
      rebuilt.insert(1, (tag: '01', value: amountIdr > 0 ? '12' : '11'));
    }
    if (amountIdr > 0 && !inserted54) {
      rebuilt.add((tag: '54', value: amountIdr.toString()));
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
            0xFFFFE033,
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
