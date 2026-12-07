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

/// Native Android Smart Notifications Service:
/// - Varied rotating daily reminders (survives reboot via BOOT_COMPLETED)
/// - Real-time Budget Alert pushes (80% warning & 100% exceeded)
/// - Recurring Bill due-soon pushes (deduplicated per day)
/// - Cosmic Rank-Up celebration pushes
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
  static const _kLastBillNotifDay = 'astralith_last_bill_notif_day';
  static const _kLastDebtNotifDay = 'astralith_last_debt_notif_day';
  static const _kLastRankNotified = 'astralith_last_rank_notified';
  static int _testPreviewCursor = 0;

  /// Ensures daily smart reminders are armed on startup:
  /// - First launch (never configured): auto-enables at 20:00 & requests notification permission.
  /// - Previously enabled: re-arms Android AlarmManager so it survives updates & force-stops.
  /// - Explicitly disabled ('0'): respects user choice.
  Future<ReminderConfig> syncStartupSchedule({
    required String languageCode,
  }) async {
    try {
      final rawEnabled = await _storage.read(key: _kEnabled);
      if (rawEnabled == null) {
        return await enableDailyReminder(
          hour: 20,
          minute: 0,
          languageCode: languageCode,
        );
      }
      final cfg = await loadConfig();
      if (cfg.enabled && Platform.isAndroid) {
        final isId = languageCode.toLowerCase() == 'id';
        await _channel.invokeMethod<bool>('scheduleDailyReminder', {
          'hour': cfg.hour,
          'minute': cfg.minute,
          'title': isId
              ? 'Jaga Streak Kosmikmu! 🔥'
              : 'Keep Your Cosmic Streak Alive! 🔥',
          'body': isId
              ? 'Luangkan 10 detik untuk catat transaksi hari ini.'
              : 'Take 10 seconds to log today\'s spending.',
          'lang': languageCode,
        });
      }
      return cfg;
    } catch (_) {
      return await loadConfig();
    }
  }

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
    final title = isId ? 'Jaga Streak Kosmikmu! 🔥' : 'Keep Your Cosmic Streak Alive! 🔥';
    final body = isId
        ? 'Luangkan 10 detik untuk catat transaksi hari ini supaya dompet & rank tetap rapi.'
        : 'Take 10 seconds to log today\'s spending and keep your wallets & rank sharp.';

    await requestPermission();
    if (Platform.isAndroid) {
      await _channel.invokeMethod<bool>('scheduleDailyReminder', {
        'hour': hour,
        'minute': minute,
        'title': title,
        'body': body,
        'lang': languageCode,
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
    final samples = isId
        ? const [
            (
              'Jaga Streak Kosmikmu! 🔥',
              'Luangkan 10 detik untuk catat transaksi hari ini supaya streak & rank Astralith terus naik.',
            ),
            (
              'Cek Batas Aman Harian 💡',
              'Pengingat anggaran, tagihan jatuh tempo & insight Astra AI siap menjaga ritme pengeluaranmu.',
            ),
            (
              'Ada Struk Belanja Hari Ini? 🧾',
              'Scan struk langsung di dalam Astra AI — nominal & nama toko otomatis tercatat dalam detik!',
            ),
            (
              'Pantau Emas, Kripto & Net Worth 📈',
              'Notifikasi cerdas Astralith aktif dengan pesan variatif & siap jalan meski aplikasi ditutup.',
            ),
          ]
        : const [
            (
              'Keep Your Cosmic Streak Alive! 🔥',
              'Take 10 seconds to log today\'s spending and keep climbing your Astralith rank.',
            ),
            (
              'Smart Budget & Bill Alerts Active 💡',
              'Heads-up warnings for budgets, bills due soon, and Cosmic Rank upgrades are armed.',
            ),
            (
              'Got a Receipt Today? 🧾',
              'Scan receipts inside Astra AI — merchant and total auto-fill in seconds!',
            ),
            (
              'Track Gold, Crypto & Net Worth 📈',
              'Varied smart alerts are active and survive device restarts.',
            ),
          ];
    final picked = samples[_testPreviewCursor % samples.length];
    _testPreviewCursor++;
    await _channel.invokeMethod<bool>('showTestNotification', {
      'title': picked.$1,
      'body': picked.$2,
    });
  }

  /// Pushes an immediate heads-up notification when a wallet hits >=80% or >=100% monthly budget.
  Future<void> notifyBudgetAlert({
    required String cardLabel,
    required int percentUsed,
    required bool isExceeded,
    required String languageCode,
  }) async {
    if (!Platform.isAndroid) return;
    final isId = languageCode.toLowerCase() == 'id';
    final title = isExceeded
        ? (isId
            ? 'Anggaran $cardLabel Terlampaui! ⚠️'
            : '$cardLabel Budget Exceeded! ⚠️')
        : (isId
            ? 'Anggaran $cardLabel Sudah $percentUsed% 💡'
            : '$cardLabel Budget at $percentUsed% 💡');
    final body = isExceeded
        ? (isId
            ? 'Pengeluaran di $cardLabel sudah mencapai $percentUsed% dari limit bulanan. Coba cek Astra AI untuk saran hemat.'
            : 'Spending on $cardLabel reached $percentUsed% of your monthly limit. Ask Astra AI for pacing tips.')
        : (isId
            ? 'Mendekati batas bulanan $cardLabel ($percentUsed%). Jaga ritme jajanmu biar aman sampai akhir bulan!'
            : 'Nearing your monthly $cardLabel limit ($percentUsed%). Keep an eye on daily spending.');
    try {
      await _channel.invokeMethod<bool>('showSmartNotification', {
        'title': title,
        'body': body,
        'notificationId': 9504,
      });
    } catch (_) {}
  }

  /// Pushes a once-per-day heads-up reminder when an unpaid recurring bill is due today or tomorrow.
  Future<void> notifyBillDueSoonOncePerDay({
    required String billTitle,
    required int daysUntilDue,
    required String formattedAmount,
    required String languageCode,
  }) async {
    if (!Platform.isAndroid) return;
    final now = DateTime.now();
    final todayKey = '${now.year}-${now.month}-${now.day}_$billTitle';
    try {
      final last = await _storage.read(key: _kLastBillNotifDay);
      if (last == todayKey) return;
      final isId = languageCode.toLowerCase() == 'id';
      final whenText = daysUntilDue <= 0
          ? (isId ? 'hari ini' : 'today')
          : (isId ? 'besok' : 'tomorrow');
      await _channel.invokeMethod<bool>('showSmartNotification', {
        'title': isId
            ? 'Tagihan $billTitle Jatuh Tempo $whenText 📋'
            : '$billTitle Bill Due $whenText 📋',
        'body': isId
            ? 'Nominal $formattedAmount. Pastikan saldo dompetmu cukup agar pembayaran lancar.'
            : 'Amount $formattedAmount. Make sure your wallet balance is ready.',
        'notificationId': 9505,
      });
      await _storage.write(key: _kLastBillNotifDay, value: todayKey);
    } catch (_) {}
  }

  /// Pushes a once-per-day heads-up reminder when an unpaid Debt / Receivable is due today or overdue.
  Future<void> notifyDebtDueSoonOncePerDay({
    required String personName,
    required bool isReceivable,
    required bool isOverdue,
    required String formattedRemaining,
    required String languageCode,
  }) async {
    if (!Platform.isAndroid) return;
    final now = DateTime.now();
    final todayKey = '${now.year}-${now.month}-${now.day}_$personName';
    try {
      final last = await _storage.read(key: _kLastDebtNotifDay);
      if (last == todayKey) return;
      final isId = languageCode.toLowerCase() == 'id';
      final title = isReceivable
          ? (isId
              ? 'Piutang $personName ${isOverdue ? 'Lewat Tempo' : 'Jatuh Tempo'} 🤝'
              : 'Receivable from $personName ${isOverdue ? 'Overdue' : 'Due Today'} 🤝')
          : (isId
              ? 'Utang ke $personName ${isOverdue ? 'Lewat Tempo' : 'Jatuh Tempo'} ⏰'
              : 'Debt to $personName ${isOverdue ? 'Overdue' : 'Due Today'} ⏰');
      final body = isId
          ? 'Sisa $formattedRemaining. Buka menu Utang & Piutang di Astralith untuk mencatat pelunasan.'
          : 'Remaining $formattedRemaining. Open Debts & Receivables in Astralith to settle.';
      await _channel.invokeMethod<bool>('showSmartNotification', {
        'title': title,
        'body': body,
        'notificationId': 9508,
      });
      await _storage.write(key: _kLastDebtNotifDay, value: todayKey);
    } catch (_) {}
  }

  /// Pushes a celebratory heads-up notification whenever the user unlocks a higher Cosmic Rank!
  Future<void> notifyCosmicRankUpIfNew({
    required String rankTitle,
    required int rankIndex,
    required int streakDays,
    required String languageCode,
  }) async {
    if (!Platform.isAndroid || rankIndex <= 0) return;
    try {
      final prevRaw = await _storage.read(key: _kLastRankNotified);
      final prevIdx = int.tryParse(prevRaw ?? '') ?? 0;
      if (rankIndex <= prevIdx) {
        if (prevRaw == null) {
          await _storage.write(key: _kLastRankNotified, value: '$rankIndex');
        }
        return;
      }
      final isId = languageCode.toLowerCase() == 'id';
      await _channel.invokeMethod<bool>('showSmartNotification', {
        'title': isId
            ? 'Naik Rank: $rankTitle! 🚀'
            : 'Rank Up: $rankTitle! 🚀',
        'body': isId
            ? 'Selamat! Kamu baru saja mencapai tier $rankTitle dengan streak $streakDays hari. Terus pertahankan!'
            : 'Congrats! You just unlocked $rankTitle tier with a $streakDays-day streak. Keep going!',
        'notificationId': 9506,
      });
      await _storage.write(key: _kLastRankNotified, value: '$rankIndex');
    } catch (_) {}
  }
}
