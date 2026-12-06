import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class ReminderConfig {
  const ReminderConfig({
    this.enabled = false,
    this.hour = 20,
    this.minute = 0,
  });

  final bool enabled;
  final int hour;
  final int minute;

  String get formattedTime =>
      '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';
}

/// Native Android Smart Local Reminders Service (daily expense logging + test notification, v2.0.0)
class ReminderService {
  static const _channel = MethodChannel('com.astralith/reminders');
  static const _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(
      encryptedSharedPreferences: true,
      resetOnError: true,
    ),
  );

  static const _kEnabled = 'astralith_reminder_enabled';
  static const _kHour = 'astralith_reminder_hour';
  static const _kMinute = 'astralith_reminder_minute';

  Future<ReminderConfig> loadConfig() async {
    try {
      final enabled = (await _storage.read(key: _kEnabled)) == '1';
      final hour = int.tryParse((await _storage.read(key: _kHour)) ?? '') ?? 20;
      final minute =
          int.tryParse((await _storage.read(key: _kMinute)) ?? '') ?? 0;
      return ReminderConfig(
        enabled: enabled,
        hour: hour.clamp(0, 23),
        minute: minute.clamp(0, 59),
      );
    } catch (_) {
      return const ReminderConfig();
    }
  }

  Future<bool> requestPermission() async {
    if (!Platform.isAndroid) return true;
    try {
      final granted = await _channel.invokeMethod<bool>('requestPermission');
      return granted ?? true;
    } catch (_) {
      return true;
    }
  }

  Future<ReminderConfig> enableDailyReminder({
    required int hour,
    required int minute,
    required String languageCode,
  }) async {
    final isId = languageCode.toLowerCase() == 'id';
    final title = isId ? 'Pengingat Harian Astralith' : 'Astralith Daily Reminder';
    final body = isId
        ? 'Sudah catat pengeluaran hari ini? Ketuk untuk memperbarui dompetmu.'
        : 'Logged today\'s expenses yet? Tap to keep your wallets up to date.';

    await requestPermission();
    if (Platform.isAndroid) {
      await _channel.invokeMethod<bool>('scheduleDailyReminder', {
        'hour': hour,
        'minute': minute,
        'title': title,
        'body': body,
      });
    }

    try {
      await _storage.write(key: _kEnabled, value: '1');
      await _storage.write(key: _kHour, value: hour.toString());
      await _storage.write(key: _kMinute, value: minute.toString());
    } catch (_) {}

    return ReminderConfig(enabled: true, hour: hour, minute: minute);
  }

  Future<ReminderConfig> disableDailyReminder() async {
    if (Platform.isAndroid) {
      try {
        await _channel.invokeMethod<bool>('cancelDailyReminder');
      } catch (_) {}
    }
    final current = await loadConfig();
    try {
      await _storage.write(key: _kEnabled, value: '0');
    } catch (_) {}
    return ReminderConfig(
      enabled: false,
      hour: current.hour,
      minute: current.minute,
    );
  }

  Future<void> sendTestNotification({required String languageCode}) async {
    final isId = languageCode.toLowerCase() == 'id';
    await requestPermission();
    if (!Platform.isAndroid) return;
    await _channel.invokeMethod<bool>('showTestNotification', {
      'title': isId ? 'Notifikasi Astralith Aktif ✨' : 'Astralith Reminders Active ✨',
      'body': isId
          ? 'Pengingat harian & tagihan sudah siap menjaga catatan keuanganmu.'
          : 'Your daily expense & bill reminders are ready to keep your finances on track.',
    });
  }
}
