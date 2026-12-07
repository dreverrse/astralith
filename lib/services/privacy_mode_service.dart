import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Persists global Privacy Mode ("Sembunyikan Saldo") offline in secure storage.
class PrivacyModeService {
  static const _key = 'astralith_privacy_mode_v1';
  static const _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(
      encryptedSharedPreferences: true,
      resetOnError: true,
    ),
  );

  Future<bool> load() async {
    try {
      final raw = await _storage.read(key: _key);
      return raw == '1';
    } catch (_) {
      return false;
    }
  }

  Future<void> save(bool enabled) async {
    try {
      await _storage.write(key: _key, value: enabled ? '1' : '0');
    } catch (_) {
      // Ignore storage failure on restricted environments
    }
  }

  static String maskedAmount(String currency) =>
      currency.toUpperCase() == 'IDR' ? 'Rp ••••••' : '\$ ••••••';
}
