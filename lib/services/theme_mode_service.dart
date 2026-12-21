import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Persists global Appearance ThemeMode (Dark OLED / Light / System)
/// offline in encrypted storage without touching SQLCipher or Supabase schemas.
class ThemeModeService {
  static const _key = 'astralith_theme_mode_v1';
  static const _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(
      encryptedSharedPreferences: true,
      resetOnError: true,
    ),
  );

  Future<ThemeMode> load() async {
    try {
      final raw = await _storage.read(key: _key);
      return switch (raw) {
        'light' => ThemeMode.light,
        'system' => ThemeMode.system,
        _ => ThemeMode.dark,
      };
    } catch (_) {
      return ThemeMode.dark;
    }
  }

  Future<void> save(ThemeMode mode) async {
    final encoded = switch (mode) {
      ThemeMode.light => 'light',
      ThemeMode.system => 'system',
      ThemeMode.dark => 'dark',
    };
    try {
      await _storage.write(key: _key, value: encoded);
    } catch (_) {
      // Ignore storage failure on restricted environments
    }
  }
}
