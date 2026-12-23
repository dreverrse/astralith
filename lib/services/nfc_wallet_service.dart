import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../core/theme/astralith_colors.dart';

/// Represents a physical contactless e-Money / NFC card scanned via Android ISO-DEP.
class NfcScannedCard {
  const NfcScannedCard({
    required this.uid,
    required this.brand,
    required this.brandKey,
    required this.cardNumber,
    required this.balanceIdr,
    required this.balanceReadable,
  });

  final String uid;
  final String brand;
  final String brandKey; // emoney | flazz | brizzi | tapcash | nfc
  final String cardNumber;
  final int balanceIdr;
  final bool balanceReadable;

  String get lastFourDigits {
    final digits = cardNumber.replaceAll(RegExp(r'[^0-9A-Fa-f]'), '');
    if (digits.length >= 4) return digits.substring(digits.length - 4);
    return digits.padLeft(4, '0');
  }

  factory NfcScannedCard.fromMap(Map<dynamic, dynamic> map) {
    return NfcScannedCard(
      uid: (map['uid'] as String?) ?? '',
      brand: (map['brand'] as String?) ?? 'Kartu NFC',
      brandKey: (map['brandKey'] as String?) ?? 'nfc',
      cardNumber: (map['cardNumber'] as String?) ?? '',
      balanceIdr: (map['balanceIdr'] as num?)?.toInt() ?? -1,
      balanceReadable: (map['balanceReadable'] as bool?) ?? false,
    );
  }
}

/// Encrypted local link between a physical NFC card UID and an Astralith Glass Wallet card.
class NfcCardLink {
  const NfcCardLink({
    required this.uid,
    required this.walletCardId,
    required this.brand,
    required this.brandKey,
    required this.cardNumber,
    required this.lastBalanceIdr,
    required this.updatedAt,
  });

  final String uid;
  final String walletCardId;
  final String brand;
  final String brandKey;
  final String cardNumber;
  final int lastBalanceIdr;
  final DateTime updatedAt;

  NfcCardLink copyWith({
    int? lastBalanceIdr,
    DateTime? updatedAt,
  }) {
    return NfcCardLink(
      uid: uid,
      walletCardId: walletCardId,
      brand: brand,
      brandKey: brandKey,
      cardNumber: cardNumber,
      lastBalanceIdr: lastBalanceIdr ?? this.lastBalanceIdr,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toMap() => {
        'uid': uid,
        'walletCardId': walletCardId,
        'brand': brand,
        'brandKey': brandKey,
        'cardNumber': cardNumber,
        'lastBalanceIdr': lastBalanceIdr,
        'updatedAt': updatedAt.toIso8601String(),
      };

  factory NfcCardLink.fromMap(Map<String, dynamic> map) => NfcCardLink(
        uid: (map['uid'] as String?) ?? '',
        walletCardId: (map['walletCardId'] as String?) ?? '',
        brand: (map['brand'] as String?) ?? 'Kartu NFC',
        brandKey: (map['brandKey'] as String?) ?? 'nfc',
        cardNumber: (map['cardNumber'] as String?) ?? '',
        lastBalanceIdr: (map['lastBalanceIdr'] as num?)?.toInt() ?? 0,
        updatedAt: DateTime.tryParse((map['updatedAt'] as String?) ?? '') ??
            DateTime.now(),
      );
}

/// Glass Wallet NFC Auto-Tracking Bridge (Android Kotlin ISO-DEP + Encrypted Card Links).
class NfcWalletService {
  NfcWalletService._();
  static final NfcWalletService instance = NfcWalletService._();

  static const _methodChannel = MethodChannel('com.astralith/nfc');
  static const _eventChannel = EventChannel('com.astralith/nfc_events');
  static const _storageKey = 'astralith_nfc_card_links_v1';
  static const _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(
      encryptedSharedPreferences: true,
      resetOnError: true,
    ),
  );

  Stream<NfcScannedCard>? _cachedStream;

  Stream<NfcScannedCard> get tagStream {
    if (!Platform.isAndroid) return const Stream.empty();
    _cachedStream ??= _eventChannel
        .receiveBroadcastStream()
        .where((event) => event is Map)
        .map((event) => NfcScannedCard.fromMap(event as Map<dynamic, dynamic>))
        .asBroadcastStream();
    return _cachedStream!;
  }

  Future<bool> isNfcAvailable() async {
    if (!Platform.isAndroid) return false;
    try {
      return (await _methodChannel.invokeMethod<bool>('isNfcAvailable')) ??
          false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> isNfcEnabled() async {
    if (!Platform.isAndroid) return false;
    try {
      return (await _methodChannel.invokeMethod<bool>('isNfcEnabled')) ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> openNfcSettings() async {
    if (!Platform.isAndroid) return;
    try {
      await _methodChannel.invokeMethod<bool>('openNfcSettings');
    } catch (_) {}
  }

  Future<List<NfcCardLink>> loadLinks() async {
    try {
      final raw = await _storage.read(key: _storageKey);
      if (raw == null || raw.isEmpty) return const [];
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(NfcCardLink.fromMap)
          .where((l) => l.uid.isNotEmpty && l.walletCardId.isNotEmpty)
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> saveLink(NfcCardLink link) async {
    final current = await loadLinks();
    final updated = [
      link,
      ...current.where((e) => e.uid != link.uid),
    ];
    try {
      await _storage.write(
        key: _storageKey,
        value: jsonEncode(updated.map((e) => e.toMap()).toList()),
      );
    } catch (_) {}
  }

  Future<void> unlinkByUid(String uid) async {
    final current = await loadLinks();
    final updated = current.where((e) => e.uid != uid).toList();
    try {
      await _storage.write(
        key: _storageKey,
        value: jsonEncode(updated.map((e) => e.toMap()).toList()),
      );
    } catch (_) {}
  }

  Future<void> clearAll() async {
    try {
      await _storage.delete(key: _storageKey);
    } catch (_) {}
  }

  Future<NfcCardLink?> findByUid(String uid) async {
    final all = await loadLinks();
    for (final item in all) {
      if (item.uid.toUpperCase() == uid.toUpperCase()) return item;
    }
    return null;
  }

  static CardColorTheme themeForBrand(String brandKey) {
    return switch (brandKey) {
      'emoney' => CardColorTheme.yellow,
      'flazz' => CardColorTheme.blue,
      'brizzi' => CardColorTheme.coral,
      'tapcash' => CardColorTheme.green,
      _ => CardColorTheme.purple,
    };
  }
}
