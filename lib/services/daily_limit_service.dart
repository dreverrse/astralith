import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../core/utils/currency_formatter.dart';

/// User-configured Daily Spending Limit (Batas Pengeluaran Harian).
class DailyLimitConfig {
  const DailyLimitConfig({
    this.enabled = false,
    this.amount = 0.0,
    this.currency = 'IDR',
  });

  final bool enabled;
  final double amount;
  final String currency;

  bool get isActive => enabled && amount > 0;

  double amountInCurrency(String targetCurrency) {
    if (!isActive) return 0.0;
    return CurrencyFormatter.convert(
      amount: amount,
      fromCurrency: currency,
      toCurrency: targetCurrency,
    );
  }

  DailyLimitConfig copyWith({
    bool? enabled,
    double? amount,
    String? currency,
  }) {
    return DailyLimitConfig(
      enabled: enabled ?? this.enabled,
      amount: amount ?? this.amount,
      currency: currency ?? this.currency,
    );
  }

  Map<String, dynamic> toJson() => {
        'enabled': enabled,
        'amount': amount,
        'currency': currency,
      };

  factory DailyLimitConfig.fromJson(Map<String, dynamic> map) {
    return DailyLimitConfig(
      enabled: (map['enabled'] as bool?) ?? false,
      amount: (map['amount'] as num?)?.toDouble() ?? 0.0,
      currency: (map['currency'] as String?) ?? 'IDR',
    );
  }
}

/// Live computed daily limit status against today's actual expenses.
class DailyLimitStatus {
  const DailyLimitStatus({
    required this.isActive,
    required this.limitDisplay,
    required this.spentToday,
  });

  final bool isActive;
  final double limitDisplay;
  final double spentToday;

  double get remaining =>
      isActive ? (limitDisplay - spentToday).clamp(0.0, double.infinity) : 0.0;

  double get overage =>
      isActive && spentToday > limitDisplay ? (spentToday - limitDisplay) : 0.0;

  double get ratio =>
      isActive && limitDisplay > 0 ? (spentToday / limitDisplay) : 0.0;

  bool get isWarning => isActive && ratio >= 0.80 && ratio < 1.0;

  bool get isExceeded => isActive && ratio >= 1.0;
}

/// Offline-first encrypted storage for the user's custom Daily Spending Limit.
class DailyLimitService {
  static const _key = 'astralith_daily_limit_v1';
  static const _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(
      encryptedSharedPreferences: true,
      resetOnError: true,
    ),
  );

  Future<DailyLimitConfig> load() async {
    try {
      final raw = await _storage.read(key: _key);
      if (raw == null || raw.isEmpty) return const DailyLimitConfig();
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return DailyLimitConfig.fromJson(decoded);
      }
    } catch (_) {}
    return const DailyLimitConfig();
  }

  Future<void> save(DailyLimitConfig config) async {
    try {
      await _storage.write(key: _key, value: jsonEncode(config.toJson()));
    } catch (_) {
      // Ignore storage failure on restricted environments
    }
  }

  Future<void> clear() async {
    try {
      await _storage.delete(key: _key);
    } catch (_) {}
  }
}
