import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../core/utils/currency_formatter.dart';
import '../data/models/wallet_card.dart';

/// Readiness tier for the user's Emergency Fund based on months of runway.
enum EmergencyFundTier {
  critical,   // < 1 month
  building,   // 1 .. < 3 months
  almostSafe, // 3 .. < targetMonths
  safe,       // >= targetMonths
}

/// Withdrawal/deposit mode recorded in Emergency Fund mutation history.
enum EmergencyFundActionMode {
  vaultDeposit,
  linkedWalletDeposit,
  withdrawToWallet,
  directEmergencyExpense;

  String get dbValue => name;

  static EmergencyFundActionMode fromDb(String? raw) {
    return EmergencyFundActionMode.values.firstWhere(
      (e) => e.name == raw,
      orElse: () => EmergencyFundActionMode.vaultDeposit,
    );
  }
}

/// Immutable ledger entry for every deposit or emergency withdrawal.
class EmergencyFundEntry {
  const EmergencyFundEntry({
    required this.id,
    required this.amount,
    required this.currency,
    required this.isDeposit,
    required this.mode,
    required this.createdAt,
    this.walletLabel,
    this.reason = '',
  });

  final String id;
  final double amount;
  final String currency;
  final bool isDeposit;
  final EmergencyFundActionMode mode;
  final DateTime createdAt;
  final String? walletLabel;
  final String reason;

  Map<String, dynamic> toJson() => {
        'id': id,
        'amount': amount,
        'currency': currency,
        'isDeposit': isDeposit,
        'mode': mode.dbValue,
        'createdAt': createdAt.toIso8601String(),
        'walletLabel': walletLabel,
        'reason': reason,
      };

  factory EmergencyFundEntry.fromJson(Map<String, dynamic> map) {
    return EmergencyFundEntry(
      id: (map['id'] as String?) ?? '',
      amount: (map['amount'] as num?)?.toDouble() ?? 0.0,
      currency: (map['currency'] as String?) ?? 'IDR',
      isDeposit: (map['isDeposit'] as bool?) ?? true,
      mode: EmergencyFundActionMode.fromDb(map['mode'] as String?),
      createdAt: DateTime.tryParse((map['createdAt'] as String?) ?? '') ??
          DateTime.now(),
      walletLabel: map['walletLabel'] as String?,
      reason: (map['reason'] as String?) ?? '',
    );
  }
}

/// Persisted user configuration and standalone balance for Emergency Fund (Dana Darurat).
class EmergencyFundConfig {
  const EmergencyFundConfig({
    this.balance = 0.0,
    this.currency = 'IDR',
    this.targetMonths = 6,
    this.monthlyExpenseOverride = 0.0,
    this.monthlyExpenseOverrideCurrency = 'IDR',
    this.linkedCardId,
    this.history = const [],
  });

  final double balance;
  final String currency;
  final int targetMonths;
  final double monthlyExpenseOverride;
  final String monthlyExpenseOverrideCurrency;
  final String? linkedCardId;
  final List<EmergencyFundEntry> history;

  bool get isLinkedToWallet =>
      linkedCardId != null && linkedCardId!.trim().isNotEmpty;

  double standaloneBalanceInCurrency(
    String targetCurrency, {
    bool? hasActiveLinkedCard,
  }) {
    final linked = hasActiveLinkedCard ?? isLinkedToWallet;
    if (linked || balance <= 0) return 0.0;
    return CurrencyFormatter.convert(
      amount: balance,
      fromCurrency: currency,
      toCurrency: targetCurrency,
    );
  }

  EmergencyFundConfig copyWith({
    double? balance,
    String? currency,
    int? targetMonths,
    double? monthlyExpenseOverride,
    String? monthlyExpenseOverrideCurrency,
    String? linkedCardId,
    bool clearLinkedCard = false,
    List<EmergencyFundEntry>? history,
  }) {
    return EmergencyFundConfig(
      balance: balance ?? this.balance,
      currency: currency ?? this.currency,
      targetMonths: targetMonths ?? this.targetMonths,
      monthlyExpenseOverride:
          monthlyExpenseOverride ?? this.monthlyExpenseOverride,
      monthlyExpenseOverrideCurrency:
          monthlyExpenseOverrideCurrency ?? this.monthlyExpenseOverrideCurrency,
      linkedCardId:
          clearLinkedCard ? null : (linkedCardId ?? this.linkedCardId),
      history: history ?? this.history,
    );
  }

  Map<String, dynamic> toJson() => {
        'balance': balance,
        'currency': currency,
        'targetMonths': targetMonths,
        'monthlyExpenseOverride': monthlyExpenseOverride,
        'monthlyExpenseOverrideCurrency': monthlyExpenseOverrideCurrency,
        'linkedCardId': linkedCardId,
        'history': history.take(50).map((e) => e.toJson()).toList(),
      };

  factory EmergencyFundConfig.fromJson(Map<String, dynamic> map) {
    final rawHist = (map['history'] as List?) ?? const [];
    return EmergencyFundConfig(
      balance: (map['balance'] as num?)?.toDouble() ?? 0.0,
      currency: (map['currency'] as String?) ?? 'IDR',
      targetMonths: ((map['targetMonths'] as num?)?.toInt() ?? 6).clamp(1, 24),
      monthlyExpenseOverride:
          (map['monthlyExpenseOverride'] as num?)?.toDouble() ?? 0.0,
      monthlyExpenseOverrideCurrency:
          (map['monthlyExpenseOverrideCurrency'] as String?) ?? 'IDR',
      linkedCardId: map['linkedCardId'] as String?,
      history: rawHist
          .whereType<Map<String, dynamic>>()
          .map(EmergencyFundEntry.fromJson)
          .toList(),
    );
  }
}

/// Live computed Emergency Fund status, runway months, and ideal target.
class EmergencyFundSnapshot {
  const EmergencyFundSnapshot({
    required this.balanceDisplay,
    required this.monthlyExpenseDisplay,
    required this.targetAmountDisplay,
    required this.targetMonths,
    required this.monthsCovered,
    required this.progress,
    required this.tier,
    required this.usesAutoExpenseEstimate,
    this.linkedCard,
  });

  final double balanceDisplay;
  final double monthlyExpenseDisplay;
  final double targetAmountDisplay;
  final int targetMonths;
  final double monthsCovered;
  final double progress;
  final EmergencyFundTier tier;
  final bool usesAutoExpenseEstimate;
  final WalletCard? linkedCard;

  double get remainingToTarget =>
      (targetAmountDisplay - balanceDisplay).clamp(0.0, double.infinity);

  static EmergencyFundSnapshot compute({
    required EmergencyFundConfig config,
    required String displayCurrency,
    required double observedMonthlyExpenseDisplay,
    WalletCard? linkedCard,
  }) {
    final double balanceDisplay;
    if (linkedCard != null) {
      balanceDisplay = CurrencyFormatter.convert(
        amount: linkedCard.balance,
        fromCurrency: linkedCard.currency,
        toCurrency: displayCurrency,
      ).clamp(0.0, double.infinity);
    } else {
      balanceDisplay = CurrencyFormatter.convert(
        amount: config.balance,
        fromCurrency: config.currency,
        toCurrency: displayCurrency,
      ).clamp(0.0, double.infinity);
    }

    final bool usesAuto = config.monthlyExpenseOverride <= 0;
    final double fallbackMonthly = displayCurrency == 'IDR' ? 3000000.0 : 1000.0;
    final double monthlyExpenseDisplay;
    if (!usesAuto) {
      monthlyExpenseDisplay = CurrencyFormatter.convert(
        amount: config.monthlyExpenseOverride,
        fromCurrency: config.monthlyExpenseOverrideCurrency,
        toCurrency: displayCurrency,
      );
    } else if (observedMonthlyExpenseDisplay > 0) {
      monthlyExpenseDisplay = observedMonthlyExpenseDisplay;
    } else {
      monthlyExpenseDisplay = fallbackMonthly;
    }

    final safeMonths = config.targetMonths.clamp(1, 24);
    final targetAmountDisplay = monthlyExpenseDisplay * safeMonths;
    final monthsCovered = monthlyExpenseDisplay > 0
        ? (balanceDisplay / monthlyExpenseDisplay)
        : 0.0;
    final progress = targetAmountDisplay > 0
        ? (balanceDisplay / targetAmountDisplay).clamp(0.0, 1.0)
        : 0.0;

    final EmergencyFundTier tier;
    if (progress >= 1.0) {
      tier = EmergencyFundTier.safe;
    } else if (progress >= 0.55) {
      tier = EmergencyFundTier.almostSafe;
    } else if (progress >= 0.20) {
      tier = EmergencyFundTier.building;
    } else {
      tier = EmergencyFundTier.critical;
    }

    return EmergencyFundSnapshot(
      balanceDisplay: balanceDisplay,
      monthlyExpenseDisplay: monthlyExpenseDisplay,
      targetAmountDisplay: targetAmountDisplay,
      targetMonths: safeMonths,
      monthsCovered: monthsCovered,
      progress: progress,
      tier: tier,
      usesAutoExpenseEstimate: usesAuto,
      linkedCard: linkedCard,
    );
  }
}

/// Offline-first encrypted persistence for the user's Emergency Fund (Dana Darurat).
class EmergencyFundService {
  static const _key = 'astralith_emergency_fund_v1';
  static const _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(
      encryptedSharedPreferences: true,
      resetOnError: true,
    ),
  );

  Future<EmergencyFundConfig> load() async {
    try {
      final raw = await _storage.read(key: _key);
      if (raw == null || raw.isEmpty) return const EmergencyFundConfig();
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return EmergencyFundConfig.fromJson(decoded);
      }
    } catch (_) {}
    return const EmergencyFundConfig();
  }

  Future<void> save(EmergencyFundConfig config) async {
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
