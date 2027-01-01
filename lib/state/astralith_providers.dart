import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart' show ThemeMode;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';
import '../core/l10n/app_strings.dart';
import '../core/theme/astralith_colors.dart';
import '../core/utils/currency_formatter.dart';
import '../data/models/debt_record.dart';
import '../data/models/investment_holding.dart';
import '../data/models/manual_asset.dart';
import '../data/models/recipient.dart';
import '../data/models/recurring_bill.dart';
import '../data/models/savings_goal.dart';
import '../data/models/transaction_record.dart';
import '../data/models/user_profile.dart';
import '../data/models/wallet_card.dart';
import '../data/repositories/astralith_repository.dart';
import '../services/app_update_service.dart';
import '../services/auth_service.dart';
import '../services/auto_track_notification_service.dart';
import '../services/card_design_service.dart';
import '../services/category_budget_service.dart';
import '../services/cloud_sync_service.dart';
import '../services/daily_limit_service.dart';
import '../services/emergency_fund_service.dart';
import '../services/market_ticker_service.dart';
import '../services/nfc_wallet_service.dart';
import '../services/notification_transaction_parser.dart';
import '../services/portfolio_service.dart';
import '../services/privacy_mode_service.dart';
import '../services/qr_vault_service.dart';
import '../services/reminder_service.dart';
import '../services/security_service.dart';
import '../services/telemetry_service.dart';
import '../services/theme_mode_service.dart';

class BudgetAlert {
  const BudgetAlert({
    required this.card,
    required this.spentInCardCurrency,
    required this.limitInCardCurrency,
    required this.ratio,
  });

  final WalletCard card;
  final double spentInCardCurrency;
  final double limitInCardCurrency;
  final double ratio;

  bool get isExceeded => ratio >= 1.0;
  bool get isWarning => ratio >= 0.8 && ratio < 1.0;
}

class AstralithState {
  const AstralithState({
    required this.user,
    required this.cards,
    required this.recipients,
    required this.transactions,
    required this.recurringBills,
    this.savingsGoals = const [],
    this.debtRecords = const [],
    required this.isLocked,
    this.activeTabIndex = 1, // 0 = Insights, 1 = Home (default), 2 = Cards
    this.readNotificationIds = const {},
    this.dismissedNotificationIds = const {},
  });

  final UserProfile user;
  final List<WalletCard> cards;
  final List<Recipient> recipients;
  final List<TransactionRecord> transactions;
  final List<RecurringBill> recurringBills;
  final List<SavingsGoal> savingsGoals;
  final List<DebtRecord> debtRecords;
  final bool isLocked;
  final int activeTabIndex;
  final Set<String> readNotificationIds;
  final Set<String> dismissedNotificationIds;

  double get totalSavingsSavedDisplay {
    double sum = 0;
    for (final g in savingsGoals) {
      sum += CurrencyFormatter.convert(
        amount: g.savedAmount,
        fromCurrency: g.currency,
        toCurrency: displayCurrency,
      );
    }
    return sum;
  }

  double get totalPayableRemainingDisplay {
    double sum = 0;
    for (final d in debtRecords) {
      if (d.isSettled || d.type != DebtType.payable) continue;
      sum += CurrencyFormatter.convert(
        amount: d.remainingAmount,
        fromCurrency: d.currency,
        toCurrency: displayCurrency,
      );
    }
    return sum;
  }

  double get totalReceivableRemainingDisplay {
    double sum = 0;
    for (final d in debtRecords) {
      if (d.isSettled || d.type != DebtType.receivable) continue;
      sum += CurrencyFormatter.convert(
        amount: d.remainingAmount,
        fromCurrency: d.currency,
        toCurrency: displayCurrency,
      );
    }
    return sum;
  }

  String get displayCurrency => user.primaryCurrency;
  AppStrings get strings => AppStrings.of(user.languageCode);

  Map<String, WalletCard> get cardsById => {for (final c in cards) c.id: c};

  /// Aggregate balance across all ACTIVE cards converted to displayCurrency.
  double get totalActiveBalance {
    double sum = 0;
    for (final c in cards) {
      if (!c.isActive) continue;
      sum += CurrencyFormatter.convert(
        amount: c.balance,
        fromCurrency: c.currency,
        toCurrency: displayCurrency,
      );
    }
    return sum;
  }

  /// Current calendar day consumption spending converted to displayCurrency.
  double get todaySpending {
    final now = DateTime.now();
    double sum = 0;
    for (final tx in transactions) {
      if (!tx.isConsumptionExpense) continue;
      if (tx.createdAt.year == now.year &&
          tx.createdAt.month == now.month &&
          tx.createdAt.day == now.day) {
        sum += CurrencyFormatter.convert(
          amount: tx.amount,
          fromCurrency: tx.currency,
          toCurrency: displayCurrency,
        );
      }
    }
    return sum;
  }

  /// Current calendar month consumption spending converted to displayCurrency.
  double get currentMonthSpending {
    final now = DateTime.now();
    double sum = 0;
    for (final tx in transactions) {
      if (!tx.isConsumptionExpense) continue;
      if (tx.createdAt.year == now.year && tx.createdAt.month == now.month) {
        sum += CurrencyFormatter.convert(
          amount: tx.amount,
          fromCurrency: tx.currency,
          toCurrency: displayCurrency,
        );
      }
    }
    return sum;
  }

  /// Current calendar month recurring living expenses (excludes one-off Emergency payouts)
  /// used as the auto baseline for Emergency Fund 3x/6x/12x runway targets.
  double get currentMonthLivingSpending {
    final now = DateTime.now();
    double sum = 0;
    for (final tx in transactions) {
      if (!tx.isRecurringLivingExpense) continue;
      if (tx.createdAt.year == now.year && tx.createdAt.month == now.month) {
        sum += CurrencyFormatter.convert(
          amount: tx.amount,
          fromCurrency: tx.currency,
          toCurrency: displayCurrency,
        );
      }
    }
    return sum;
  }

  /// Monthly recurring bill commitment in displayCurrency (active bills only).
  double get monthlyRecurringCommitment {
    double sum = 0;
    for (final bill in recurringBills) {
      if (!bill.isActive) continue;
      final base = CurrencyFormatter.convert(
        amount: bill.amount,
        fromCurrency: bill.currency,
        toCurrency: displayCurrency,
      );
      switch (bill.frequency) {
        case RecurringFrequency.weekly:
          sum += base * 4;
          break;
        case RecurringFrequency.monthly:
          sum += base;
          break;
        case RecurringFrequency.yearly:
          sum += base / 12;
          break;
      }
    }
    return sum;
  }

  /// Monthly consumption spending per card in card's own currency.
  double monthlySpendingForCard(WalletCard card) {
    final now = DateTime.now();
    double sum = 0;
    for (final tx in transactions) {
      if (tx.cardId != card.id || !tx.isConsumptionExpense) continue;
      if (tx.createdAt.year == now.year && tx.createdAt.month == now.month) {
        sum += CurrencyFormatter.convert(
          amount: tx.amount,
          fromCurrency: tx.currency,
          toCurrency: card.currency,
        );
      }
    }
    return sum;
  }

  /// Budget alerts for cards hitting >= 80% or >= 100% monthly limit (PRD 5.6.2).
  List<BudgetAlert> get budgetAlerts {
    final alerts = <BudgetAlert>[];
    for (final card in cards) {
      final limit = card.monthlyLimit;
      if (limit == null || limit <= 0) continue;
      final spent = monthlySpendingForCard(card);
      final ratio = spent / limit;
      if (ratio >= 0.8) {
        alerts.add(
          BudgetAlert(
            card: card,
            spentInCardCurrency: spent,
            limitInCardCurrency: limit,
            ratio: ratio,
          ),
        );
      }
    }
    return alerts;
  }

  /// Unique top merchants from current-month expenses for the Spending cluster.
  List<TransactionRecord> get topSpendingItems {
    final now = DateTime.now();
    final seen = <String>{};
    final result = <TransactionRecord>[];
    double toDisp(TransactionRecord tx) => CurrencyFormatter.convert(
          amount: tx.amount,
          fromCurrency: tx.currency,
          toCurrency: displayCurrency,
        );
    final expenses = transactions
        .where(
          (tx) =>
              tx.isConsumptionExpense &&
              tx.createdAt.year == now.year &&
              tx.createdAt.month == now.month,
        )
        .toList()
      ..sort((a, b) => toDisp(b).compareTo(toDisp(a)));

    for (final tx in expenses) {
      if (seen.add(tx.merchantName)) {
        result.add(tx);
      }
    }
    return result;
  }

  /// Active notification IDs (budget alerts + unpaid bills + latest 3 transactions).
  List<String> get activeNotificationIds {
    final now = DateTime.now();
    final ids = <String>[
      for (final a in budgetAlerts) 'budget_${a.card.id}',
      for (final b in recurringBills)
        if (b.isActive && !b.isPaidForDate(now)) 'bill_${b.id}',
      for (final tx in transactions.take(3)) 'tx_${tx.id}',
    ];
    return ids.where((id) => !dismissedNotificationIds.contains(id)).toList();
  }

  int get unreadNotificationCount => activeNotificationIds
      .where((id) => !readNotificationIds.contains(id))
      .length;

  AstralithState copyWith({
    UserProfile? user,
    List<WalletCard>? cards,
    List<Recipient>? recipients,
    List<TransactionRecord>? transactions,
    List<RecurringBill>? recurringBills,
    List<SavingsGoal>? savingsGoals,
    List<DebtRecord>? debtRecords,
    bool? isLocked,
    int? activeTabIndex,
    Set<String>? readNotificationIds,
    Set<String>? dismissedNotificationIds,
  }) {
    return AstralithState(
      user: user ?? this.user,
      cards: cards ?? this.cards,
      recipients: recipients ?? this.recipients,
      transactions: transactions ?? this.transactions,
      recurringBills: recurringBills ?? this.recurringBills,
      savingsGoals: savingsGoals ?? this.savingsGoals,
      debtRecords: debtRecords ?? this.debtRecords,
      isLocked: isLocked ?? this.isLocked,
      activeTabIndex: activeTabIndex ?? this.activeTabIndex,
      readNotificationIds: readNotificationIds ?? this.readNotificationIds,
      dismissedNotificationIds:
          dismissedNotificationIds ?? this.dismissedNotificationIds,
    );
  }
}

final repositoryProvider = Provider<AstralithRepository>((ref) {
  return AstralithRepository();
});

final securityServiceProvider = Provider<SecurityService>((ref) {
  return SecurityService();
});

final authServiceProvider = Provider<AuthService>((ref) {
  return AuthService();
});

final appUpdateServiceProvider = Provider<AppUpdateService>((ref) {
  return AppUpdateService();
});

final reminderServiceProvider = Provider<ReminderService>((ref) {
  return ReminderService();
});

final reminderProvider =
    NotifierProvider<ReminderNotifier, ReminderConfig>(
  ReminderNotifier.new,
);

class ReminderNotifier extends Notifier<ReminderConfig> {
  ReminderService get _service => ref.read(reminderServiceProvider);
  bool _syncedStartup = false;

  @override
  ReminderConfig build() {
    Future<void>.microtask(_load);
    return const ReminderConfig();
  }

  Future<void> _load() async {
    state = await _service.loadConfig();
  }

  Future<void> ensureInitialized({required String languageCode}) async {
    if (_syncedStartup) return;
    _syncedStartup = true;
    state = await _service.syncStartupSchedule(languageCode: languageCode);
  }

  Future<void> toggle(bool enabled, {required String languageCode}) async {
    if (enabled) {
      state = await _service.enableDailyReminder(
        hour: state.hour,
        minute: state.minute,
        languageCode: languageCode,
      );
    } else {
      state = await _service.disableDailyReminder();
    }
  }

  Future<void> setTime({
    required int hour,
    required int minute,
    required String languageCode,
  }) async {
    state = await _service.enableDailyReminder(
      hour: hour,
      minute: minute,
      languageCode: languageCode,
    );
  }

  Future<void> sendTest({required String languageCode}) async {
    await _service.sendTestNotification(languageCode: languageCode);
  }
}

class AppUpdateState {
  const AppUpdateState({
    this.installedVersion = AppUpdateService.fallbackAppVersion,
    this.installedBuild = AppUpdateService.fallbackBuildNumber,
    this.isChecking = false,
    this.lastResult,
    this.dismissedVersion,
  });

  final String installedVersion;
  final int installedBuild;
  final bool isChecking;
  final UpdateCheckResult? lastResult;
  final String? dismissedVersion;

  bool get hasUpdate => lastResult?.hasUpdate ?? false;

  AppUpdateState copyWith({
    String? installedVersion,
    int? installedBuild,
    bool? isChecking,
    UpdateCheckResult? lastResult,
    String? dismissedVersion,
  }) {
    return AppUpdateState(
      installedVersion: installedVersion ?? this.installedVersion,
      installedBuild: installedBuild ?? this.installedBuild,
      isChecking: isChecking ?? this.isChecking,
      lastResult: lastResult ?? this.lastResult,
      dismissedVersion: dismissedVersion ?? this.dismissedVersion,
    );
  }
}

final appUpdateProvider =
    NotifierProvider<AppUpdateNotifier, AppUpdateState>(
  AppUpdateNotifier.new,
);

class AppUpdateNotifier extends Notifier<AppUpdateState> {
  AppUpdateService get _service => ref.read(appUpdateServiceProvider);

  @override
  AppUpdateState build() {
    Future<void>.microtask(_loadInstalledVersion);
    return const AppUpdateState();
  }

  Future<void> _loadInstalledVersion() async {
    final info = await _service.getInstalledVersion();
    state = state.copyWith(
      installedVersion: info.version,
      installedBuild: info.buildNumber,
    );
  }

  Future<UpdateCheckResult> checkForUpdates({
    required String languageCode,
  }) async {
    state = state.copyWith(isChecking: true);
    final res = await _service.checkForUpdate(languageCode: languageCode);
    state = state.copyWith(
      installedVersion: res.installedVersion,
      installedBuild: res.installedBuild,
      isChecking: false,
      lastResult: res,
    );
    return res;
  }

  void dismissVersion(String version) {
    state = state.copyWith(dismissedVersion: version);
  }
}

class MarketTickerState {
  const MarketTickerState({
    this.snapshot,
    this.isLoading = false,
  });

  final MarketSnapshot? snapshot;
  final bool isLoading;

  MarketTickerState copyWith({
    MarketSnapshot? snapshot,
    bool? isLoading,
  }) {
    return MarketTickerState(
      snapshot: snapshot ?? this.snapshot,
      isLoading: isLoading ?? this.isLoading,
    );
  }
}

final marketTickerProvider =
    NotifierProvider<MarketTickerNotifier, MarketTickerState>(
  MarketTickerNotifier.new,
);

class MarketTickerNotifier extends Notifier<MarketTickerState> {
  final _service = MarketTickerService();
  Timer? _autoTimer;
  bool _inFlight = false;

  @override
  MarketTickerState build() {
    ref.onDispose(() => _autoTimer?.cancel());
    Future<void>.microtask(_bootstrap);
    _autoTimer = Timer.periodic(
      const Duration(seconds: 60),
      (_) => refresh(silent: true),
    );
    return const MarketTickerState(isLoading: true);
  }

  Future<void> _bootstrap() async {
    final cached = await _service.loadCached();
    if (cached != null) {
      state = state.copyWith(snapshot: cached, isLoading: false);
    }
    await refresh(silent: cached != null);
  }

  Future<void> refresh({bool silent = false}) async {
    if (_inFlight) return;
    _inFlight = true;
    if (!silent) {
      state = state.copyWith(isLoading: true);
    }
    try {
      final holdings = ref.read(portfolioProvider);
      final extra = holdings
          .map(
            (h) => (
              symbol: h.symbol,
              category: h.category,
              name: h.name,
            ),
          )
          .toList();
      final live = await _service.fetchLive(extraAssets: extra);
      if (live != null) {
        state = MarketTickerState(snapshot: live, isLoading: false);
      } else {
        state = state.copyWith(isLoading: false);
      }
    } catch (_) {
      state = state.copyWith(isLoading: false);
    } finally {
      _inFlight = false;
    }
  }

  /// Immediately caches a newly searched asset's live quote into the active snapshot.
  void upsertQuote(MarketQuote quote) {
    final cur = state.snapshot;
    if (cur == null) return;
    state = state.copyWith(snapshot: cur.withUpsertedQuote(quote));
  }
}

final privacyModeProvider = NotifierProvider<PrivacyModeNotifier, bool>(
  PrivacyModeNotifier.new,
);

final themeModeProvider = NotifierProvider<ThemeModeNotifier, ThemeMode>(
  ThemeModeNotifier.new,
);

final dailyLimitProvider =
    NotifierProvider<DailyLimitNotifier, DailyLimitConfig>(
  DailyLimitNotifier.new,
);

class DailyLimitNotifier extends Notifier<DailyLimitConfig> {
  final _service = DailyLimitService();

  @override
  DailyLimitConfig build() {
    Future<void>.microtask(_load);
    return const DailyLimitConfig();
  }

  Future<void> _load() async {
    state = await _service.load();
  }

  Future<void> reloadFromDisk() => _load();

  void _syncCloud() {
    if (ref.read(astralithProvider).valueOrNull?.user.isDemoMode == true) return;
    ref.read(cloudSyncProvider.notifier).schedulePushSync();
  }

  Future<void> setLimit({
    required double amount,
    required String currency,
    bool enabled = true,
  }) async {
    final next = DailyLimitConfig(
      enabled: enabled && amount > 0,
      amount: amount.clamp(0.0, 1e12),
      currency: currency,
    );
    state = next;
    await _service.save(next);
    _syncCloud();
  }

  Future<void> toggle(bool enabled) async {
    final next = state.copyWith(enabled: enabled && state.amount > 0);
    state = next;
    await _service.save(next);
    _syncCloud();
  }

  Future<void> clear() async {
    const next = DailyLimitConfig();
    state = next;
    await _service.clear();
  }
}

final emergencyFundProvider =
    NotifierProvider<EmergencyFundNotifier, EmergencyFundConfig>(
  EmergencyFundNotifier.new,
);

class EmergencyFundNotifier extends Notifier<EmergencyFundConfig> {
  final _service = EmergencyFundService();
  final _uuid = const Uuid();

  @override
  EmergencyFundConfig build() {
    Future<void>.microtask(_load);
    return const EmergencyFundConfig();
  }

  Future<void> _load() async {
    state = await _service.load();
  }

  Future<void> reloadFromDisk() => _load();

  void _syncCloud() {
    if (ref.read(astralithProvider).valueOrNull?.user.isDemoMode == true) return;
    ref.read(cloudSyncProvider.notifier).schedulePushSync();
  }

  Future<void> updateSettings({
    int? targetMonths,
    double? monthlyExpenseOverride,
    String? monthlyExpenseOverrideCurrency,
    String? linkedCardId,
    bool clearLinkedCard = false,
  }) async {
    final next = state.copyWith(
      targetMonths: targetMonths?.clamp(1, 24),
      monthlyExpenseOverride: monthlyExpenseOverride?.clamp(0.0, 1e12),
      monthlyExpenseOverrideCurrency: monthlyExpenseOverrideCurrency,
      linkedCardId: linkedCardId,
      clearLinkedCard: clearLinkedCard,
    );
    state = next;
    await _service.save(next);
    _syncCloud();
  }

  /// Deposits into the Emergency Fund. Returns null on success, or localized error text.
  Future<String?> deposit({
    required double amountDisplayCurrency,
    String? sourceCardId,
    String reason = '',
  }) async {
    final appState = ref.read(astralithProvider).valueOrNull;
    if (appState == null) return 'State unavailable';
    final isId = appState.user.languageCode == 'id';
    if (amountDisplayCurrency <= 0) {
      return isId ? 'Nominal harus lebih dari 0.' : 'Amount must be greater than 0.';
    }

    final linkedCard = state.isLinkedToWallet
        ? appState.cardsById[state.linkedCardId!]
        : null;
    final cleanReason = reason.trim();

    if (linkedCard != null) {
      if (linkedCard.isFrozen) {
        return isId
            ? 'Dompet dana darurat sedang dibekukan.'
            : 'Linked emergency wallet is frozen.';
      }
      if (sourceCardId != null && sourceCardId != linkedCard.id) {
        final src = appState.cardsById[sourceCardId];
        if (src == null || src.isFrozen) {
          return isId
              ? 'Dompet sumber tidak tersedia atau dibekukan.'
              : 'Source wallet is unavailable or frozen.';
        }
        final srcBalDisp = CurrencyFormatter.convert(
          amount: src.balance,
          fromCurrency: src.currency,
          toCurrency: appState.displayCurrency,
        );
        if (srcBalDisp + 0.01 < amountDisplayCurrency) {
          return isId
              ? 'Saldo ${src.label} tidak mencukupi.'
              : 'Insufficient balance in ${src.label}.';
        }
        await ref.read(astralithProvider.notifier).commitTransaction(
              sourceCardId: src.id,
              destinationCardId: linkedCard.id,
              amountInDisplayCurrency: amountDisplayCurrency,
              type: TransactionType.transfer,
              merchantName: isId ? 'Setor Dana Darurat' : 'Emergency Fund Top-Up',
              category: 'Savings',
              note: cleanReason.isNotEmpty
                  ? cleanReason
                  : (isId ? 'Transfer ke Dana Darurat' : 'Transfer to Emergency Fund'),
            );
      } else {
        await ref.read(astralithProvider.notifier).commitTransaction(
              sourceCardId: linkedCard.id,
              amountInDisplayCurrency: amountDisplayCurrency,
              type: TransactionType.income,
              merchantName: isId ? 'Setor Dana Darurat' : 'Emergency Fund Top-Up',
              category: 'Savings',
              note: cleanReason.isNotEmpty
                  ? cleanReason
                  : (isId ? 'Top-up Dana Darurat' : 'Emergency Fund deposit'),
            );
      }

      final entry = EmergencyFundEntry(
        id: _uuid.v4(),
        amount: amountDisplayCurrency,
        currency: appState.displayCurrency,
        isDeposit: true,
        mode: EmergencyFundActionMode.linkedWalletDeposit,
        createdAt: DateTime.now(),
        walletLabel: sourceCardId != null
            ? appState.cardsById[sourceCardId]?.label
            : linkedCard.label,
        reason: cleanReason,
      );
      final next = state.copyWith(
        history: [entry, ...state.history].take(50).toList(),
      );
      state = next;
      await _service.save(next);
      return null;
    }

    // Standalone Emergency Vault mode
    String? sourceLabel;
    if (sourceCardId != null) {
      final src = appState.cardsById[sourceCardId];
      if (src == null || src.isFrozen) {
        return isId
            ? 'Dompet sumber tidak tersedia atau dibekukan.'
            : 'Source wallet is unavailable or frozen.';
      }
      final srcBalDisp = CurrencyFormatter.convert(
        amount: src.balance,
        fromCurrency: src.currency,
        toCurrency: appState.displayCurrency,
      );
      if (srcBalDisp + 0.01 < amountDisplayCurrency) {
        return isId
            ? 'Saldo ${src.label} tidak mencukupi.'
            : 'Insufficient balance in ${src.label}.';
      }
      sourceLabel = src.label;
      await ref.read(astralithProvider.notifier).commitTransaction(
            sourceCardId: src.id,
            amountInDisplayCurrency: amountDisplayCurrency,
            type: TransactionType.transfer,
            merchantName: isId ? 'Setor Dana Darurat' : 'Emergency Fund Deposit',
            category: 'Savings',
            note: cleanReason.isNotEmpty
                ? cleanReason
                : (isId ? 'Sisihkan ke Brankas Dana Darurat' : 'Allocated to Emergency Vault'),
          );
    }

    final currentInDisp = CurrencyFormatter.convert(
      amount: state.balance,
      fromCurrency: state.currency,
      toCurrency: appState.displayCurrency,
    );
    final entry = EmergencyFundEntry(
      id: _uuid.v4(),
      amount: amountDisplayCurrency,
      currency: appState.displayCurrency,
      isDeposit: true,
      mode: EmergencyFundActionMode.vaultDeposit,
      createdAt: DateTime.now(),
      walletLabel: sourceLabel,
      reason: cleanReason,
    );
    final next = state.copyWith(
      balance: currentInDisp + amountDisplayCurrency,
      currency: appState.displayCurrency,
      history: [entry, ...state.history].take(50).toList(),
    );
    state = next;
    await _service.save(next);
    _syncCloud();
    return null;
  }

  /// Withdraws or spends from the Emergency Fund cleanly in 2 modes:
  /// - [EmergencyFundActionMode.withdrawToWallet]: moves funds into a chosen wallet
  /// - [EmergencyFundActionMode.directEmergencyExpense]: logs direct urgent usage
  Future<String?> withdraw({
    required double amountDisplayCurrency,
    required EmergencyFundActionMode mode,
    String? destinationCardId,
    String reason = '',
  }) async {
    final appState = ref.read(astralithProvider).valueOrNull;
    if (appState == null) return 'State unavailable';
    final isId = appState.user.languageCode == 'id';
    if (amountDisplayCurrency <= 0) {
      return isId ? 'Nominal harus lebih dari 0.' : 'Amount must be greater than 0.';
    }

    final linkedCard = state.isLinkedToWallet
        ? appState.cardsById[state.linkedCardId!]
        : null;
    final availableDisp = linkedCard != null
        ? CurrencyFormatter.convert(
            amount: linkedCard.balance,
            fromCurrency: linkedCard.currency,
            toCurrency: appState.displayCurrency,
          )
        : CurrencyFormatter.convert(
            amount: state.balance,
            fromCurrency: state.currency,
            toCurrency: appState.displayCurrency,
          );

    if (amountDisplayCurrency > availableDisp + 0.01) {
      return isId
          ? 'Saldo Dana Darurat tidak mencukupi.'
          : 'Insufficient Emergency Fund balance.';
    }

    final cleanReason = reason.trim();

    if (mode == EmergencyFundActionMode.withdrawToWallet) {
      final dest = destinationCardId != null
          ? appState.cardsById[destinationCardId]
          : null;
      if (dest == null || dest.isFrozen) {
        return isId
            ? 'Pilih dompet tujuan yang aktif.'
            : 'Choose an active destination wallet.';
      }
      if (linkedCard != null) {
        if (linkedCard.id == dest.id) {
          return isId
              ? 'Pilih dompet tujuan yang berbeda dari dompet darurat.'
              : 'Pick a different destination wallet than the linked emergency wallet.';
        }
        if (linkedCard.isFrozen) {
          return isId
              ? 'Dompet dana darurat sedang dibekukan.'
              : 'Linked emergency wallet is frozen.';
        }
        await ref.read(astralithProvider.notifier).commitTransaction(
              sourceCardId: linkedCard.id,
              destinationCardId: dest.id,
              amountInDisplayCurrency: amountDisplayCurrency,
              type: TransactionType.transfer,
              merchantName: isId
                  ? 'Cairkan Dana Darurat'
                  : 'Emergency Fund Withdrawal',
              category: 'Transfer',
              note: cleanReason.isNotEmpty
                  ? cleanReason
                  : (isId ? 'Pencairan Dana Darurat' : 'Emergency Fund withdrawal'),
            );
      } else {
        await ref.read(astralithProvider.notifier).commitTransaction(
              sourceCardId: dest.id,
              amountInDisplayCurrency: amountDisplayCurrency,
              type: TransactionType.income,
              merchantName: isId
                  ? 'Cairkan Dana Darurat'
                  : 'Emergency Fund Withdrawal',
              category: 'Transfer',
              note: cleanReason.isNotEmpty
                  ? cleanReason
                  : (isId ? 'Cairkan dari Brankas Darurat' : 'Withdrawn from Emergency Vault'),
            );
      }

      final entry = EmergencyFundEntry(
        id: _uuid.v4(),
        amount: amountDisplayCurrency,
        currency: appState.displayCurrency,
        isDeposit: false,
        mode: EmergencyFundActionMode.withdrawToWallet,
        createdAt: DateTime.now(),
        walletLabel: dest.label,
        reason: cleanReason,
      );
      final remBal = (availableDisp - amountDisplayCurrency) < 0.01
          ? 0.0
          : (availableDisp - amountDisplayCurrency);
      final next = linkedCard != null
          ? state.copyWith(history: [entry, ...state.history].take(50).toList())
          : state.copyWith(
              balance: remBal,
              currency: appState.displayCurrency,
              history: [entry, ...state.history].take(50).toList(),
            );
      state = next;
      await _service.save(next);
      _syncCloud();
      return null;
    }

    // Mode 2: Direct Emergency Expense
    if (linkedCard != null) {
      if (linkedCard.isFrozen) {
        return isId
            ? 'Dompet dana darurat sedang dibekukan.'
            : 'Linked emergency wallet is frozen.';
      }
      await ref.read(astralithProvider.notifier).commitTransaction(
            sourceCardId: linkedCard.id,
            amountInDisplayCurrency: amountDisplayCurrency,
            type: TransactionType.expense,
            merchantName: cleanReason.isNotEmpty
                ? '${isId ? 'Darurat' : 'Emergency'}: $cleanReason'
                : (isId ? 'Pengeluaran Darurat' : 'Emergency Expense'),
            category: 'Emergency',
            note: isId ? 'Pemakaian Dana Darurat' : 'Emergency Fund usage',
          );
    }

    final entry = EmergencyFundEntry(
      id: _uuid.v4(),
      amount: amountDisplayCurrency,
      currency: appState.displayCurrency,
      isDeposit: false,
      mode: EmergencyFundActionMode.directEmergencyExpense,
      createdAt: DateTime.now(),
      walletLabel: linkedCard?.label,
      reason: cleanReason,
    );
    final remBal = (availableDisp - amountDisplayCurrency) < 0.01
        ? 0.0
        : (availableDisp - amountDisplayCurrency);
    final next = linkedCard != null
        ? state.copyWith(history: [entry, ...state.history].take(50).toList())
        : state.copyWith(
            balance: remBal,
            currency: appState.displayCurrency,
            history: [entry, ...state.history].take(50).toList(),
          );
    state = next;
    await _service.save(next);
    _syncCloud();
    return null;
  }

  Future<void> clearLinkedCardIfMatches(String cardId) async {
    if (state.linkedCardId != cardId) return;
    final next = state.copyWith(clearLinkedCard: true);
    state = next;
    await _service.save(next);
    _syncCloud();
  }

  Future<void> clearHistory() async {
    final next = state.copyWith(history: const []);
    state = next;
    await _service.save(next);
    _syncCloud();
  }

  Future<void> reset() async {
    state = const EmergencyFundConfig();
    await _service.clear();
  }
}

final cardDesignProvider =
    NotifierProvider<CardDesignNotifier, Map<String, CardVisualStyle>>(
  CardDesignNotifier.new,
);

class CardDesignNotifier extends Notifier<Map<String, CardVisualStyle>> {
  final _service = CardDesignService();

  @override
  Map<String, CardVisualStyle> build() {
    Future<void>.microtask(_load);
    return const {};
  }

  Future<void> _load() async {
    state = await _service.loadAll();
  }

  Future<void> reloadFromDisk() => _load();

  void _syncCloud() {
    if (ref.read(astralithProvider).valueOrNull?.user.isDemoMode == true) return;
    ref.read(cloudSyncProvider.notifier).schedulePushSync();
  }

  CardVisualStyle styleFor(String cardId) {
    return state[cardId] ?? const CardVisualStyle();
  }

  Future<void> setStyle(String cardId, CardVisualStyle style) async {
    final next = {...state, cardId: style};
    state = next;
    await _service.saveAll(next);
    _syncCloud();
  }

  Future<void> removeStyle(String cardId) async {
    if (!state.containsKey(cardId)) return;
    final next = {...state}..remove(cardId);
    state = next;
    await _service.saveAll(next);
    _syncCloud();
  }

  Future<void> clearAll() async {
    state = const {};
    await _service.clearAll();
  }
}

class AutoTrackState {
  const AutoTrackState({
    this.settings = const AutoTrackSettings(),
    this.permissionGranted = false,
    this.pendingInbox = const [],
    this.autoSavedCount = 0,
    this.lastAutoSavedTitle,
  });

  final AutoTrackSettings settings;
  final bool permissionGranted;
  final List<DetectedNotificationTx> pendingInbox;
  final int autoSavedCount;
  final String? lastAutoSavedTitle;

  bool get isFullyActive => settings.enabled && permissionGranted;

  AutoTrackState copyWith({
    AutoTrackSettings? settings,
    bool? permissionGranted,
    List<DetectedNotificationTx>? pendingInbox,
    int? autoSavedCount,
    String? lastAutoSavedTitle,
    bool clearLastAutoSaved = false,
  }) {
    return AutoTrackState(
      settings: settings ?? this.settings,
      permissionGranted: permissionGranted ?? this.permissionGranted,
      pendingInbox: pendingInbox ?? this.pendingInbox,
      autoSavedCount: autoSavedCount ?? this.autoSavedCount,
      lastAutoSavedTitle: clearLastAutoSaved
          ? null
          : (lastAutoSavedTitle ?? this.lastAutoSavedTitle),
    );
  }
}

final autoTrackProvider = NotifierProvider<AutoTrackNotifier, AutoTrackState>(
  AutoTrackNotifier.new,
);

class AutoTrackNotifier extends Notifier<AutoTrackState> {
  final _service = AutoTrackNotificationService.instance;
  StreamSubscription<RawNotificationEvent>? _sub;
  final List<RawNotificationEvent> _deferredEvents = <RawNotificationEvent>[];
  bool _initialized = false;

  @override
  AutoTrackState build() {
    ref.onDispose(() => _sub?.cancel());
    // Wait until SQLCipher cards finish loading before draining queued notifications,
    // preventing startup race conditions that previously dropped background alerts!
    ref.listen<AsyncValue<AstralithState>>(astralithProvider, (prev, next) {
      final loaded = next.valueOrNull;
      if (loaded != null && loaded.cards.isNotEmpty && _initialized) {
        Future<void>.microtask(_flushDeferredAndDrain);
      }
    });
    Future<void>.microtask(bootstrap);
    return const AutoTrackState();
  }

  Future<void> _flushDeferredAndDrain() async {
    if (!state.settings.enabled) return;
    final appState = ref.read(astralithProvider).valueOrNull;
    if (appState == null || appState.cards.isEmpty) return;

    if (_deferredEvents.isNotEmpty) {
      final copy = List<RawNotificationEvent>.from(_deferredEvents);
      _deferredEvents.clear();
      for (final raw in copy) {
        await _handleRawEvent(raw);
      }
    }
    await drainNativeQueue();
  }

  Future<void> bootstrap() async {
    if (_initialized) return;
    _initialized = true;
    final settings = await _service.loadSettings();
    final granted = await _service.isPermissionGranted();
    final pending = await _service.loadPendingInbox();
    state = state.copyWith(
      settings: settings,
      permissionGranted: granted,
      pendingInbox: pending,
    );
    await _service.syncNativeConfig(settings);

    _sub = _service.eventStream.listen(
      (raw) => _handleRawEvent(raw),
      onError: (_) {},
    );
    await _flushDeferredAndDrain();
  }

  Future<void> refreshPermissionAndDrain() async {
    final granted = await _service.isPermissionGranted();
    state = state.copyWith(permissionGranted: granted);
    if (granted && state.settings.enabled) {
      await _service.syncNativeConfig(state.settings);
      await _flushDeferredAndDrain();
    }
  }

  Future<void> openPermissionSettings() async {
    await _service.openPermissionSettings();
  }

  Future<void> updateSettings(AutoTrackSettings next) async {
    state = state.copyWith(settings: next);
    await _service.saveSettings(next);
    if (next.enabled) {
      await refreshPermissionAndDrain();
    }
  }

  Future<void> drainNativeQueue() async {
    if (!state.settings.enabled) return;
    // Never drain Android SharedPreferences until cards are loaded into memory!
    final appState = ref.read(astralithProvider).valueOrNull;
    if (appState == null || appState.cards.isEmpty) return;

    final items = await _service.drainNativePendingQueue();
    for (final raw in items) {
      await _handleRawEvent(raw);
    }
  }

  Future<DetectedNotificationTx?> _handleRawEvent(
    RawNotificationEvent raw, {
    bool forceProcess = false,
  }) async {
    if (!forceProcess && !state.settings.enabled) return null;

    final appState = ref.read(astralithProvider).valueOrNull;
    if (appState == null || appState.cards.isEmpty) {
      // Hold live events briefly until SQLCipher finishes loading
      if (!forceProcess && !_deferredEvents.any((e) => e.id == raw.id)) {
        _deferredEvents.add(raw);
      }
      return null;
    }

    final parsed = NotificationTransactionParser.parse(
      raw,
      cards: appState.cards,
    );
    if (parsed == null) return null;

    // Deduplicate against existing pending inbox
    if (state.pendingInbox.any((e) => e.id == parsed.id)) return null;

    if (state.settings.autoCommit) {
      final ok = await _commitDetected(parsed, appState);
      if (ok) {
        state = state.copyWith(
          autoSavedCount: state.autoSavedCount + 1,
          lastAutoSavedTitle:
              '${parsed.merchantName} (${parsed.sourceAppName})',
        );
        return parsed;
      }
    }

    final nextInbox = [parsed, ...state.pendingInbox].take(40).toList();
    state = state.copyWith(pendingInbox: nextInbox);
    await _service.savePendingInbox(nextInbox);
    return parsed;
  }

  Future<bool> _commitDetected(
    DetectedNotificationTx item,
    AstralithState appState,
  ) async {
    // Strictly commit ONLY to the exact matched wallet card owned by the user.
    // Never fall back to an unrelated wallet card if the user doesn't own it.
    final targetCard = item.matchedCardId != null
        ? appState.cardsById[item.matchedCardId!]
        : null;
    if (targetCard == null) return false;

    final amtDisplay = CurrencyFormatter.convert(
      amount: item.amount,
      fromCurrency: item.currency,
      toCurrency: appState.displayCurrency,
    );
    if (amtDisplay <= 0) return false;

    await ref.read(astralithProvider.notifier).commitTransaction(
          sourceCardId: targetCard.id,
          amountInDisplayCurrency: amtDisplay,
          type: item.type,
          merchantName: item.merchantName,
          category: item.category,
          note: 'Auto-Catat (${item.sourceAppName})',
        );
    return true;
  }

  Future<bool> confirmPendingItem(
    DetectedNotificationTx item, {
    String? overrideCardId,
  }) async {
    final appState = ref.read(astralithProvider).valueOrNull;
    if (appState == null || appState.cards.isEmpty) return false;

    final effective = overrideCardId != null
        ? item.copyWith(matchedCardId: overrideCardId)
        : item;
    final ok = await _commitDetected(effective, appState);
    if (ok) {
      final next = state.pendingInbox.where((e) => e.id != item.id).toList();
      state = state.copyWith(
        pendingInbox: next,
        autoSavedCount: state.autoSavedCount + 1,
        lastAutoSavedTitle:
            '${effective.merchantName} (${effective.sourceAppName})',
      );
      await _service.savePendingInbox(next);
    }
    return ok;
  }

  Future<void> dismissPendingItem(String id) async {
    final next = state.pendingInbox.where((e) => e.id != id).toList();
    state = state.copyWith(pendingInbox: next);
    await _service.savePendingInbox(next);
  }

  Future<void> clearAllPending() async {
    state = state.copyWith(pendingInbox: const []);
    await _service.savePendingInbox(const []);
  }

  /// Simulates an incoming financial notification so users can preview Auto-Track instantly.
  Future<DetectedNotificationTx?> simulateNotification({
    required String packageName,
    required String sourceCategory,
    required String title,
    required String text,
  }) async {
    final raw = RawNotificationEvent(
      id: 'sim_${DateTime.now().microsecondsSinceEpoch}',
      packageName: packageName,
      sourceCategory: sourceCategory,
      title: title,
      text: text,
      timestamp: DateTime.now(),
    );
    return _handleRawEvent(raw, forceProcess: true);
  }

  Future<void> resetAll() async {
    state = AutoTrackState(permissionGranted: state.permissionGranted);
    await _service.clearAll();
  }
}

class ThemeModeNotifier extends Notifier<ThemeMode> {
  final _service = ThemeModeService();

  @override
  ThemeMode build() {
    Future<void>.microtask(_load);
    return ThemeMode.dark;
  }

  Future<void> _load() async {
    state = await _service.load();
  }

  Future<void> setMode(ThemeMode mode) async {
    state = mode;
    await _service.save(mode);
  }
}

class PrivacyModeNotifier extends Notifier<bool> {
  final _service = PrivacyModeService();

  @override
  bool build() {
    Future<void>.microtask(_load);
    return false;
  }

  Future<void> _load() async {
    state = await _service.load();
    unawaited(ref.read(securityServiceProvider).setScreenSecure(state));
  }

  Future<void> toggle() async {
    await setEnabled(!state);
  }

  Future<void> setEnabled(bool enabled) async {
    state = enabled;
    await _service.save(enabled);
    unawaited(ref.read(securityServiceProvider).setScreenSecure(enabled));
  }
}

final portfolioProvider =
    NotifierProvider<PortfolioNotifier, List<InvestmentHolding>>(
  PortfolioNotifier.new,
);

class PortfolioNotifier extends Notifier<List<InvestmentHolding>> {
  final _service = PortfolioService();
  final _uuid = const Uuid();

  @override
  List<InvestmentHolding> build() {
    Future<void>.microtask(_load);
    return const [];
  }

  Future<void> _load() async {
    state = await _service.loadHoldings();
  }

  Future<void> reloadFromDisk() => _load();

  void _syncCloud() {
    if (ref.read(astralithProvider).valueOrNull?.user.isDemoMode == true) return;
    ref.read(cloudSyncProvider.notifier).schedulePushSync();
  }

  Future<void> addOrUpdateHolding({
    required String symbol,
    required String name,
    required MarketAssetCategory category,
    required double quantity,
    required double avgBuyPriceIdr,
  }) async {
    final idx = state.indexWhere((h) => h.symbol == symbol);
    final now = DateTime.now();
    final updated = [...state];
    if (idx >= 0) {
      final old = updated[idx];
      final totalQty = old.quantity + quantity;
      final weightedBuy = totalQty > 0
          ? ((old.quantity * old.avgBuyPriceIdr) + (quantity * avgBuyPriceIdr)) /
              totalQty
          : avgBuyPriceIdr;
      updated[idx] = old.copyWith(
        quantity: totalQty,
        avgBuyPriceIdr: weightedBuy,
        updatedAt: now,
      );
    } else {
      updated.add(
        InvestmentHolding(
          id: _uuid.v4(),
          symbol: symbol,
          name: name,
          category: category,
          quantity: quantity,
          avgBuyPriceIdr: avgBuyPriceIdr,
          updatedAt: now,
        ),
      );
    }
    state = updated;
    await _service.saveHoldings(updated);
    _syncCloud();
  }

  Future<void> sellHolding({
    required String id,
    required double sellQuantity,
  }) async {
    if (sellQuantity <= 0) return;
    final idx = state.indexWhere((h) => h.id == id);
    if (idx < 0) return;
    final old = state[idx];
    final remaining = old.quantity - sellQuantity;
    final updated = [...state];
    if (remaining <= 1e-8) {
      updated.removeAt(idx);
    } else {
      updated[idx] = old.copyWith(
        quantity: remaining,
        updatedAt: DateTime.now(),
      );
    }
    state = updated;
    await _service.saveHoldings(updated);
    _syncCloud();
  }

  Future<void> removeHolding(String id) async {
    final updated = state.where((h) => h.id != id).toList();
    state = updated;
    await _service.saveHoldings(updated);
    _syncCloud();
  }

  Future<void> clearAll() async {
    state = const [];
    await _service.clearHoldings();
  }
}

final manualAssetsProvider =
    NotifierProvider<ManualAssetsNotifier, List<ManualAsset>>(
  ManualAssetsNotifier.new,
);

class ManualAssetsNotifier extends Notifier<List<ManualAsset>> {
  final _service = ManualAssetService();
  final _uuid = const Uuid();

  @override
  List<ManualAsset> build() {
    Future<void>.microtask(_load);
    return const [];
  }

  Future<void> _load() async {
    state = await _service.loadAssets();
  }

  Future<void> reloadFromDisk() => _load();

  void _syncCloud() {
    if (ref.read(astralithProvider).valueOrNull?.user.isDemoMode == true) return;
    ref.read(cloudSyncProvider.notifier).schedulePushSync();
  }

  Future<void> addAsset({
    required String name,
    required ManualAssetCategory category,
    required double currentValueIdr,
    required double costBasisIdr,
    String note = '',
  }) async {
    final item = ManualAsset(
      id: _uuid.v4(),
      name: name.trim(),
      category: category,
      currentValueIdr: currentValueIdr,
      costBasisIdr: costBasisIdr > 0 ? costBasisIdr : currentValueIdr,
      updatedAt: DateTime.now(),
      note: note.trim(),
    );
    final updated = [item, ...state];
    state = updated;
    await _service.saveAssets(updated);
    _syncCloud();
  }

  Future<void> updateAsset(ManualAsset updatedItem) async {
    final updated = state
        .map((e) => e.id == updatedItem.id ? updatedItem : e)
        .toList();
    state = updated;
    await _service.saveAssets(updated);
    _syncCloud();
  }

  Future<void> removeAsset(String id) async {
    final updated = state.where((e) => e.id != id).toList();
    state = updated;
    await _service.saveAssets(updated);
    _syncCloud();
  }

  Future<void> clearAll() async {
    state = const [];
    await _service.clearAll();
  }
}

final categoryBudgetsProvider = NotifierProvider<CategoryBudgetsNotifier,
    Map<String, CategoryBudgetItem>>(
  CategoryBudgetsNotifier.new,
);

class CategoryBudgetsNotifier
    extends Notifier<Map<String, CategoryBudgetItem>> {
  final _service = CategoryBudgetService();

  @override
  Map<String, CategoryBudgetItem> build() {
    Future<void>.microtask(_load);
    return const {};
  }

  Future<void> _load() async {
    state = await _service.loadAll();
  }

  Future<void> reloadFromDisk() => _load();

  void _syncCloud() {
    if (ref.read(astralithProvider).valueOrNull?.user.isDemoMode == true) return;
    ref.read(cloudSyncProvider.notifier).schedulePushSync();
  }

  Future<void> setBudget({
    required String category,
    required double monthlyLimit,
    required String currency,
  }) async {
    final updated = Map<String, CategoryBudgetItem>.from(state);
    if (monthlyLimit <= 0) {
      updated.remove(category);
    } else {
      updated[category] = CategoryBudgetItem(
        category: category,
        monthlyLimit: monthlyLimit,
        currency: currency.toUpperCase(),
      );
    }
    state = updated;
    await _service.saveAll(updated);
    _syncCloud();
  }

  Future<void> removeBudget(String category) async {
    if (!state.containsKey(category)) return;
    final updated = Map<String, CategoryBudgetItem>.from(state)
      ..remove(category);
    state = updated;
    await _service.saveAll(updated);
    _syncCloud();
  }

  Future<void> clearAll() async {
    state = const {};
    await _service.clearAll();
  }
}

final announcementsProvider =
    NotifierProvider<AnnouncementsNotifier, List<AppAnnouncement>>(
  AnnouncementsNotifier.new,
);

class AnnouncementsNotifier extends Notifier<List<AppAnnouncement>> {
  @override
  List<AppAnnouncement> build() => const [];

  Future<void> refresh() async {
    final items = await TelemetryService.instance.fetchActiveAnnouncements();
    state = items;
  }
}

final cloudSyncServiceProvider = Provider<CloudSyncService>((ref) {
  final service = CloudSyncService(repository: ref.read(repositoryProvider));
  ref.onDispose(service.dispose);
  return service;
});

final cloudSyncProvider =
    NotifierProvider<CloudSyncNotifier, CloudSyncSnapshot>(
  CloudSyncNotifier.new,
);

class CloudSyncNotifier extends Notifier<CloudSyncSnapshot> {
  CloudSyncService get _service => ref.read(cloudSyncServiceProvider);
  Future<void>? _initFuture;
  bool _syncInFlight = false;
  bool _syncQueued = false;
  Timer? _debounceTimer;
  String? _lastAuthHandledUid;

  @override
  CloudSyncSnapshot build() {
    ref.onDispose(() {
      _debounceTimer?.cancel();
    });
    _initFuture = _bootstrap();
    return const CloudSyncSnapshot(
      status: SyncStatus.unconfigured,
      isConfigured: false,
      isSignedIn: false,
    );
  }

  Future<void> ensureInitialized() async {
    await (_initFuture ??= _bootstrap());
  }

  Future<void> _bootstrap() async {
    final snapshot = await _service.initialize();
    state = snapshot;
    _bindListeners();
  }

  void _bindListeners() {
    _service.startAutoSyncListener(() async {
      await syncNow(pushLocalAsSourceOfTruth: true, pullRemote: false);
    });
    _service.startAuthStateListener(
      (supaUser) async {
        // Do not hijack active password recovery screen with normal sign-in
        if (state.isPasswordRecoveryPending) return;
        final email = supaUser.email ?? '';
        if (email.isEmpty) return;

        // If the app is ALREADY authenticated as this exact email (e.g. cold start,
        // Android Gallery/Camera resume, or hourly Supabase token refresh), NEVER
        // re-run completeAuthSession — doing so would overwrite custom profile photo/name
        // with Google's remote metadata!
        final currentApp = ref.read(astralithProvider).valueOrNull;
        final alreadySignedInSameEmail =
            currentApp?.user.isAuthenticated == true &&
                currentApp?.user.email?.trim().toLowerCase() ==
                    email.trim().toLowerCase();
        if (alreadySignedInSameEmail) {
          _lastAuthHandledUid = supaUser.id;
          if (!state.isSignedIn || state.userEmail != email) {
            state = state.copyWith(
              isConfigured: true,
              isSignedIn: true,
              userEmail: email,
              status: state.status == SyncStatus.unconfigured
                  ? SyncStatus.idle
                  : state.status,
            );
          }
          return;
        }

        if (_lastAuthHandledUid == supaUser.id &&
            currentApp?.user.isAuthenticated == true) {
          return;
        }
        _lastAuthHandledUid = supaUser.id;

        final cached =
            await ref.read(authServiceProvider).loadSyncedProfileSnapshot(email);
        final meta = supaUser.userMetadata ?? const <String, dynamic>{};
        final cachedName = (cached?['name'] as String?)?.trim() ?? '';
        final metaName = cachedName.isNotEmpty
            ? cachedName
            : ((meta['full_name'] as String?) ??
                (meta['name'] as String?) ??
                AuthService.nameFromEmail(email));
        final providerAvatar =
            (meta['avatar_url'] as String?) ?? (meta['picture'] as String?);
        final resolvedAvatar = AuthService.resolvePreferredAvatar(
          currentLocalAvatar: currentApp?.user.avatarUrl,
          cachedAvatar: cached?['avatarUrl'] as String?,
          cachedCustomAvatar: (cached?['customAvatar'] as bool?) == true,
          providerPhotoUrl: providerAvatar,
          switchedAccount: true,
        );
        final appProvider =
            (supaUser.appMetadata['provider'] as String?) == 'google'
                ? 'google'
                : 'email';

        state = CloudSyncSnapshot(
          status: SyncStatus.syncing,
          isConfigured: true,
          isSignedIn: true,
          userEmail: email,
        );

        // Update local Astralith session & run smart sign-in sync (restore cloud if existing, else push clean)
        await ref.read(astralithProvider.notifier).completeAuthSession(
              name: metaName,
              email: email,
              avatarUrl: resolvedAvatar,
              provider: appProvider,
              triggerSync: true,
            );
      },
      onPasswordRecovery: (supaUser) async {
        state = state.copyWith(
          status: SyncStatus.idle,
          isConfigured: true,
          isSignedIn: true,
          userEmail: supaUser.email,
          isPasswordRecoveryPending: true,
          clearError: true,
        );
      },
    );
  }

  Future<void> configure({
    required String url,
    required String anonKey,
  }) async {
    state = state.copyWith(status: SyncStatus.syncing, clearError: true);
    state = await _service.configureAndInit(url: url, anonKey: anonKey);
    if (state.isConfigured) {
      _bindListeners();
    }
  }

  Future<CloudSyncSnapshot> signIn({
    required String email,
    required String password,
    bool autoSync = false,
  }) async {
    state = state.copyWith(
      status: SyncStatus.syncing,
      clearError: true,
      needsEmailConfirmation: false,
    );
    final result = await _service.signIn(email: email, password: password);
    state = result;
    if (result.isSignedIn && autoSync) {
      await syncAfterSignIn(isNewAccount: false, switchedAccount: true);
    }
    return result;
  }

  Future<CloudSyncSnapshot> signUp({
    required String email,
    required String password,
    String? fullName,
    bool autoSync = false,
  }) async {
    state = state.copyWith(
      status: SyncStatus.syncing,
      clearError: true,
      needsEmailConfirmation: false,
    );
    final result = await _service.signUp(
      email: email,
      password: password,
      fullName: fullName,
    );
    state = result;
    if (result.isSignedIn && autoSync) {
      await syncAfterSignIn(isNewAccount: true, switchedAccount: true);
    }
    return result;
  }

  Future<({bool success, String? errorMessage})> resetPasswordForEmail(
    String email,
  ) {
    return _service.resetPasswordForEmail(email);
  }

  Future<({bool success, String? errorMessage})> completePasswordRecovery(
    String newPassword,
  ) async {
    final res = await _service.updatePassword(newPassword: newPassword);
    if (!res.success) return res;

    final user = _service.currentAuthUser;
    state = state.copyWith(
      isPasswordRecoveryPending: false,
      isSignedIn: user != null,
      userEmail: user?.email,
      clearError: true,
    );

    if (user != null && (user.email ?? '').isNotEmpty) {
      final meta = user.userMetadata ?? const <String, dynamic>{};
      final metaName = (meta['full_name'] as String?) ??
          (meta['name'] as String?) ??
          AuthService.nameFromEmail(user.email!);
      _lastAuthHandledUid = user.id;
      await ref.read(astralithProvider.notifier).completeAuthSession(
            name: metaName,
            email: user.email!,
            provider: 'email',
            triggerSync: true,
          );
    }
    return res;
  }

  Future<void> cancelPasswordRecovery() async {
    state = state.copyWith(isPasswordRecoveryPending: false);
    final appState = ref.read(astralithProvider).valueOrNull;
    if (appState == null || !appState.user.isAuthenticated) {
      await signOut();
    }
  }

  Future<({bool success, String? errorMessage})> changePassword({
    required String currentPassword,
    required String newPassword,
  }) {
    return _service.updatePassword(
      newPassword: newPassword,
      currentPasswordForReauth: currentPassword,
    );
  }

  Future<void> signOut() async {
    _debounceTimer?.cancel();
    _syncQueued = false;
    _lastAuthHandledUid = null;
    state = await _service.clearGoogleSync();
  }

  Future<void> disconnectSupabase() async {
    _debounceTimer?.cancel();
    _syncQueued = false;
    _lastAuthHandledUid = null;
    state = await _service.disconnectSupabase();
  }

  Future<void> exportLocalBackup() async {
    await _service.exportLocalBackup();
  }

  Future<({String fileName, String content})?> pickBackupJsonFile() async {
    return _service.pickBackupJsonFile();
  }

  Future<int> importLocalBackupJson(String rawJson) async {
    final count = await _service.importLocalBackupJson(rawJson);
    await ref.read(astralithProvider.notifier).refreshFromLocalDb();
    if (state.isConfigured && state.isSignedIn) {
      await syncNow(pushLocalAsSourceOfTruth: true, pullRemote: false);
    }
    return count;
  }

  Future<void> syncAfterSignIn({
    required bool isNewAccount,
    required bool switchedAccount,
  }) async {
    if (!state.isConfigured || !_service.hasLiveSession) return;
    _syncInFlight = true;
    state = state.copyWith(status: SyncStatus.syncing, clearError: true);
    try {
      final res = await _service.syncAfterSignIn(
        isNewAccount: isNewAccount,
        switchedAccount: switchedAccount,
      );
      state = res.snapshot;
      if (res.restoredFromCloud || switchedAccount || isNewAccount) {
        await ref.read(astralithProvider.notifier).refreshFromLocalDb();
      }
    } finally {
      _syncInFlight = false;
      if (_syncQueued) {
        _syncQueued = false;
        await syncNow(pushLocalAsSourceOfTruth: true, pullRemote: false);
      }
    }
  }

  Future<void> wipeCloudAndLocalData() async {
    _debounceTimer?.cancel();
    _syncQueued = false;
    state = state.copyWith(status: SyncStatus.syncing, clearError: true);
    final result = await _service.wipeCloudAndLocalData();
    state = result;
    await ref.read(astralithProvider.notifier).refreshFromLocalDb();
  }

  Future<AccountDeletionResult> deleteAccountPermanently() async {
    _debounceTimer?.cancel();
    _syncQueued = false;
    state = state.copyWith(status: SyncStatus.syncing, clearError: true);
    final result = await _service.deleteAccountPermanently();
    state = result.snapshot;
    if (result.success) {
      _lastAuthHandledUid = null;
    }
    return result;
  }

  Future<void> syncGoogleAccount(String email) async {
    state = state.copyWith(status: SyncStatus.syncing, clearError: true);
    final result = await _service.syncGoogleAccount(email);
    state = result;
    if (result.status == SyncStatus.synced && result.isConfigured) {
      await ref.read(astralithProvider.notifier).refreshFromLocalDb();
    }
  }

  /// Debounced & queued auto-sync so rapid edits/deletes are NEVER dropped.
  void schedulePushSync() {
    if (!state.isConfigured || !_service.hasLiveSession) return;
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 450), () {
      if (_syncInFlight) {
        _syncQueued = true;
        return;
      }
      syncNow(pushLocalAsSourceOfTruth: true, pullRemote: false);
    });
  }

  Future<void> syncNow({
    bool pushLocalAsSourceOfTruth = true,
    bool pullRemote = false,
  }) async {
    if (!state.isSignedIn && !_service.hasLiveSession) return;
    if (!state.isConfigured) {
      if (state.userEmail != null && state.userEmail!.isNotEmpty) {
        await syncGoogleAccount(state.userEmail!);
      }
      return;
    }
    if (_syncInFlight) {
      _syncQueued = true;
      return;
    }
    _syncInFlight = true;
    state = state.copyWith(status: SyncStatus.syncing, clearError: true);
    try {
      final result = await _service.syncNow(
        pushLocalAsSourceOfTruth: pushLocalAsSourceOfTruth,
        pullRemote: pullRemote,
      );
      state = result;
      if (result.status == SyncStatus.synced && pullRemote) {
        await ref.read(astralithProvider.notifier).refreshFromLocalDb();
      }
    } finally {
      _syncInFlight = false;
      if (_syncQueued) {
        _syncQueued = false;
        await syncNow(pushLocalAsSourceOfTruth: true, pullRemote: false);
      }
    }
  }

  /// Pulls records saved in Supabase into this device (atomically replacing local data).
  Future<void> restoreFromCloud() async {
    await syncNow(pushLocalAsSourceOfTruth: false, pullRemote: true);
  }
}

final astralithProvider =
    AsyncNotifierProvider<AstralithNotifier, AstralithState>(
  AstralithNotifier.new,
);

class AstralithNotifier extends AsyncNotifier<AstralithState> {
  static const _uuid = Uuid();

  AstralithRepository get _repo => ref.read(repositoryProvider);
  SecurityService get _security => ref.read(securityServiceProvider);

  @override
  Future<AstralithState> build() async {
    await _processDueRecurringBills();

    final user = await _repo.getUserProfile();
    final cards = await _repo.getCards();
    final recipients = await _repo.getRecipients();
    final transactions = await _repo.getTransactions();
    final bills = await _repo.getRecurringBills();
    final goals = await _repo.getSavingsGoals();
    final debts = await _repo.getDebtRecords();

    final builtState = AstralithState(
      user: user,
      cards: cards,
      recipients: recipients,
      transactions: transactions,
      recurringBills: bills,
      savingsGoals: goals,
      debtRecords: debts,
      isLocked: user.hasPin,
      activeTabIndex: 1,
    );

    unawaited(_runStartupSmartNotifications(builtState));
    return builtState;
  }

  Future<void> _runStartupSmartNotifications(AstralithState st) async {
    try {
      await ref
          .read(reminderProvider.notifier)
          .ensureInitialized(languageCode: st.user.languageCode);

      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final reminderSvc = ref.read(reminderServiceProvider);

      // 1. Recurring bills due today or tomorrow
      for (final bill in st.recurringBills) {
        if (bill.isActive && !bill.isPaidForDate(now)) {
          final days = bill.daysUntilDue(now);
          if (days <= 1) {
            final amtDisp = CurrencyFormatter.convert(
              amount: bill.amount,
              fromCurrency: bill.currency,
              toCurrency: st.displayCurrency,
            );
            await reminderSvc.notifyBillDueSoonOncePerDay(
              billTitle: bill.title,
              daysUntilDue: days,
              formattedAmount: CurrencyFormatter.formatInline(
                amtDisp,
                currency: st.displayCurrency,
                languageCode: st.user.languageCode,
              ),
              languageCode: st.user.languageCode,
            );
            break;
          }
        }
      }

      // 2. Unpaid debts / receivables due today or overdue
      for (final debt in st.debtRecords) {
        if (!debt.isSettled && debt.dueDate != null) {
          final dueDay = DateTime(
            debt.dueDate!.year,
            debt.dueDate!.month,
            debt.dueDate!.day,
          );
          if (!dueDay.isAfter(today)) {
            final remDisp = CurrencyFormatter.convert(
              amount: debt.remainingAmount,
              fromCurrency: debt.currency,
              toCurrency: st.displayCurrency,
            );
            await reminderSvc.notifyDebtDueSoonOncePerDay(
              personName: debt.personName,
              isReceivable: debt.type == DebtType.receivable,
              isOverdue: debt.isOverdue,
              formattedRemaining: CurrencyFormatter.formatInline(
                remDisp,
                currency: st.displayCurrency,
                languageCode: st.user.languageCode,
              ),
              languageCode: st.user.languageCode,
            );
            break;
          }
        }
      }
    } catch (_) {
      // Never block app startup on notification checks
    }
  }

  /// Auto-posts any active recurring bills that are due this billing month.
  /// Respects frozen cards and insufficient balance safeguards.
  Future<int> _processDueRecurringBills() async {
    final now = DateTime.now();
    final user = await _repo.getUserProfile();
    final cards = await _repo.getCards();
    final cardsById = {for (final c in cards) c.id: c};
    final bills = await _repo.getRecurringBills();

    int postedCount = 0;
    for (final bill in bills) {
      if (!bill.isDueForAutoPost(now)) continue;
      final card = cardsById[bill.cardId];
      if (card == null || card.isFrozen) continue;

      final billAmountInCardCurrency = CurrencyFormatter.convert(
        amount: bill.amount,
        fromCurrency: bill.currency,
        toCurrency: card.currency,
      );
      if (card.balance < billAmountInCardCurrency) continue;

      final record = TransactionRecord(
        id: _uuid.v4(),
        userId: user.id,
        cardId: card.id,
        type: TransactionType.expense,
        amount: billAmountInCardCurrency,
        currency: card.currency,
        merchantName: bill.title,
        category: bill.category,
        note: 'Auto-posted recurring bill',
        status: TransactionStatus.completed,
        createdAt: now,
      );

      await _repo.recordTransaction(record: record);
      await _repo.updateRecurringBill(
        bill.copyWith(lastPostedMonth: bill.periodKey(now)),
      );
      cardsById[card.id] =
          card.copyWith(balance: card.balance - billAmountInCardCurrency);
      postedCount++;
    }
    return postedCount;
  }

  Future<void> refreshFromLocalDb() async {
    await _reload();
    await Future.wait([
      ref.read(portfolioProvider.notifier).reloadFromDisk(),
      ref.read(manualAssetsProvider.notifier).reloadFromDisk(),
      ref.read(emergencyFundProvider.notifier).reloadFromDisk(),
      ref.read(categoryBudgetsProvider.notifier).reloadFromDisk(),
      ref.read(dailyLimitProvider.notifier).reloadFromDisk(),
      ref.read(cardDesignProvider.notifier).reloadFromDisk(),
    ]);
  }

  Future<void> _reload({int? preserveTab, bool? preserveLocked}) async {
    final current = state.valueOrNull;
    final user = await _repo.getUserProfile();
    final cards = await _repo.getCards();
    final recipients = await _repo.getRecipients();
    final transactions = await _repo.getTransactions();
    final bills = await _repo.getRecurringBills();
    final goals = await _repo.getSavingsGoals();
    final debts = await _repo.getDebtRecords();

    final nextState = AstralithState(
      user: user,
      cards: cards,
      recipients: recipients,
      transactions: transactions,
      recurringBills: bills,
      savingsGoals: goals,
      debtRecords: debts,
      isLocked: preserveLocked ?? current?.isLocked ?? false,
      activeTabIndex: preserveTab ?? current?.activeTabIndex ?? 1,
      readNotificationIds: current?.readNotificationIds ?? const {},
      dismissedNotificationIds: current?.dismissedNotificationIds ?? const {},
    );

    state = AsyncData(nextState);
  }

  void markNotificationRead(String id) {
    final current = state.valueOrNull;
    if (current == null || current.readNotificationIds.contains(id)) return;
    state = AsyncData(
      current.copyWith(
        readNotificationIds: {...current.readNotificationIds, id},
      ),
    );
  }

  void markAllNotificationsRead() {
    final current = state.valueOrNull;
    if (current == null) return;
    state = AsyncData(
      current.copyWith(
        readNotificationIds: {
          ...current.readNotificationIds,
          ...current.activeNotificationIds,
        },
      ),
    );
  }

  void dismissNotification(String id) {
    final current = state.valueOrNull;
    if (current == null) return;
    state = AsyncData(
      current.copyWith(
        dismissedNotificationIds: {...current.dismissedNotificationIds, id},
        readNotificationIds: {...current.readNotificationIds, id},
      ),
    );
  }

  void setActiveTab(int index) {
    final current = state.valueOrNull;
    if (current == null || current.activeTabIndex == index) return;
    state = AsyncData(current.copyWith(activeTabIndex: index));
  }

  void unlockApp() {
    final current = state.valueOrNull;
    if (current == null) return;
    state = AsyncData(current.copyWith(isLocked: false));
  }

  void lockApp() {
    final current = state.valueOrNull;
    if (current == null || !current.user.hasPin) return;
    state = AsyncData(current.copyWith(isLocked: true));
  }

  // -------------------- AUTH SESSION (GOOGLE / EMAIL / GUEST) --------------------
  Future<void> completeAuthSession({
    required String name,
    required String email,
    String? avatarUrl,
    required String provider,
    bool triggerSync = true,
    bool isNewAccount = false,
  }) async {
    final current = state.valueOrNull;
    if (current == null) return;
    final cleanName = name.trim().isEmpty
        ? AuthService.nameFromEmail(email)
        : name.trim();
    final cleanEmail = email.trim();
    final prevEmail = (current.user.email ?? '').trim().toLowerCase();
    final wasDemo = current.user.isDemoMode;
    final switchedAccount =
        wasDemo || (prevEmail.isNotEmpty && prevEmail != cleanEmail.toLowerCase());

    if (wasDemo) {
      await _repo.resetVaultToClean(includeStarterWallet: true);
      await _wipeAllLocalAuxiliaryData();
    }

    final cachedSnapshot =
        await ref.read(authServiceProvider).loadSyncedProfileSnapshot(cleanEmail);
    final cachedCustomAvatar =
        (cachedSnapshot?['customAvatar'] as bool?) == true;
    final resolvedAvatar = AuthService.resolvePreferredAvatar(
      currentLocalAvatar: current.user.avatarUrl,
      cachedAvatar: cachedSnapshot?['avatarUrl'] as String?,
      cachedCustomAvatar: cachedCustomAvatar,
      providerPhotoUrl: avatarUrl,
      switchedAccount: switchedAccount,
    );

    final cachedName = (cachedSnapshot?['name'] as String?)?.trim() ?? '';
    final resolvedName = (!switchedAccount &&
            current.user.isAuthenticated &&
            current.user.name.trim().isNotEmpty &&
            current.user.name != 'Astralith User')
        ? current.user.name
        : (cachedName.isNotEmpty ? cachedName : cleanName);

    final updated = current.user.copyWith(
      name: resolvedName,
      handle: AuthService.handleFromEmail(cleanEmail),
      email: cleanEmail,
      avatarUrl: resolvedAvatar,
      clearAvatarUrl: resolvedAvatar == null,
      authProvider: provider,
      isAuthenticated: true,
    );
    await _repo.updateUserProfile(updated);
    state = AsyncData(current.copyWith(user: updated, activeTabIndex: 1));

    if (provider == 'google') {
      await ref.read(authServiceProvider).saveSyncedProfileSnapshot(
            email: cleanEmail,
            name: resolvedName,
            avatarUrl: resolvedAvatar,
            customAvatar: cachedCustomAvatar,
          );
    }

    if (triggerSync) {
      final syncState = ref.read(cloudSyncProvider);
      if (syncState.isConfigured &&
          ref.read(cloudSyncServiceProvider).hasLiveSession) {
        await ref.read(cloudSyncProvider.notifier).syncAfterSignIn(
              isNewAccount: isNewAccount,
              switchedAccount: switchedAccount,
            );
      } else if (provider == 'google' && !syncState.isConfigured) {
        await ref.read(cloudSyncProvider.notifier).syncGoogleAccount(cleanEmail);
      }
    }
  }

  Future<void> continueAsGuest() => enterDemoMode();

  /// Launches an isolated interactive Demo Showcase populated with realistic sample data.
  /// Demo data never syncs to Supabase and is wiped automatically when exiting or signing in.
  Future<void> enterDemoMode() async {
    final current = state.valueOrNull;
    if (current == null) return;
    final now = DateTime.now();
    final isId = current.user.languageCode == 'id';
    final demoCurrency = isId ? 'IDR' : current.user.primaryCurrency;

    double idrToUsd(double idr) => CurrencyFormatter.convert(
          amount: idr,
          fromCurrency: 'IDR',
          toCurrency: 'USD',
        );

    final uid = current.user.id;
    final bcaCard = WalletCard(
      id: 'demo-card-bca',
      userId: uid,
      label: 'BCA',
      lastFour: '4821',
      colorTheme: CardColorTheme.blue,
      balance: idrToUsd(12450000),
      currency: 'USD',
      monthlyLimit: idrToUsd(6000000),
      isFrozen: false,
      isActive: true,
      createdAt: now.subtract(const Duration(days: 60)),
    );
    final gopayCard = WalletCard(
      id: 'demo-card-gopay',
      userId: uid,
      label: 'GoPay',
      lastFour: '9034',
      colorTheme: CardColorTheme.green,
      balance: idrToUsd(1850000),
      currency: 'USD',
      monthlyLimit: idrToUsd(2500000),
      isFrozen: false,
      isActive: true,
      createdAt: now.subtract(const Duration(days: 45)),
    );
    final mandiriCard = WalletCard(
      id: 'demo-card-mandiri',
      userId: uid,
      label: 'Mandiri',
      lastFour: '7712',
      colorTheme: CardColorTheme.yellow,
      balance: idrToUsd(4200000),
      currency: 'USD',
      monthlyLimit: idrToUsd(3500000),
      isFrozen: false,
      isActive: true,
      createdAt: now.subtract(const Duration(days: 30)),
    );

    final demoTransactions = <TransactionRecord>[
      TransactionRecord(
        id: 'demo-tx-1',
        userId: uid,
        cardId: bcaCard.id,
        type: TransactionType.income,
        amount: idrToUsd(14500000),
        currency: 'USD',
        merchantName: isId ? 'Gaji Bulanan' : 'Monthly Salary',
        category: 'Income',
        note: isId ? 'Transfer payroll bulanan' : 'Monthly payroll',
        status: TransactionStatus.completed,
        createdAt: now.subtract(const Duration(days: 4, hours: 2)),
      ),
      TransactionRecord(
        id: 'demo-tx-2',
        userId: uid,
        cardId: gopayCard.id,
        type: TransactionType.expense,
        amount: idrToUsd(38000),
        currency: 'USD',
        merchantName: 'Kopi Kenangan',
        category: 'Food & Dining',
        note: isId ? 'Es kopi susu pagi' : 'Morning iced latte',
        status: TransactionStatus.completed,
        createdAt: now.subtract(const Duration(hours: 3)),
      ),
      TransactionRecord(
        id: 'demo-tx-3',
        userId: uid,
        cardId: gopayCard.id,
        type: TransactionType.expense,
        amount: idrToUsd(142500),
        currency: 'USD',
        merchantName: 'Indomaret Sudirman',
        category: 'Food & Dining',
        note: isId ? 'Scan struk (6 item)' : 'Scanned receipt (6 items)',
        status: TransactionStatus.completed,
        createdAt: now.subtract(const Duration(hours: 19)),
      ),
      TransactionRecord(
        id: 'demo-tx-4',
        userId: uid,
        cardId: gopayCard.id,
        type: TransactionType.expense,
        amount: idrToUsd(54000),
        currency: 'USD',
        merchantName: 'GrabRide',
        category: 'Transport',
        note: isId ? 'Perjalanan ke kantor' : 'Office commute',
        status: TransactionStatus.completed,
        createdAt: now.subtract(const Duration(days: 1, hours: 6)),
      ),
      TransactionRecord(
        id: 'demo-tx-5',
        userId: uid,
        cardId: bcaCard.id,
        type: TransactionType.expense,
        amount: idrToUsd(385000),
        currency: 'USD',
        merchantName: 'Wi-Fi IndiHome',
        category: 'Utilities',
        note: isId ? 'Tagihan internet bulanan' : 'Monthly fiber internet',
        status: TransactionStatus.completed,
        createdAt: now.subtract(const Duration(days: 2, hours: 4)),
      ),
      TransactionRecord(
        id: 'demo-tx-6',
        userId: uid,
        cardId: mandiriCard.id,
        type: TransactionType.expense,
        amount: idrToUsd(249000),
        currency: 'USD',
        merchantName: 'Uniqlo Grand Indonesia',
        category: 'Shopping',
        note: isId ? 'Kaos harian' : 'Everyday essentials',
        status: TransactionStatus.completed,
        createdAt: now.subtract(const Duration(days: 3, hours: 1)),
      ),
      TransactionRecord(
        id: 'demo-tx-7',
        userId: uid,
        cardId: gopayCard.id,
        type: TransactionType.expense,
        amount: idrToUsd(85000),
        currency: 'USD',
        merchantName: 'Solaria',
        category: 'Food & Dining',
        note: isId ? 'Makan siang' : 'Lunch',
        status: TransactionStatus.completed,
        createdAt: now.subtract(const Duration(days: 3, hours: 7)),
      ),
    ];

    final demoGoals = <SavingsGoal>[
      SavingsGoal(
        id: 'demo-goal-1',
        userId: uid,
        title: isId ? 'Dana Darurat' : 'Emergency Fund',
        targetAmount: idrToUsd(15000000),
        savedAmount: idrToUsd(10200000),
        currency: 'USD',
        colorTheme: CardColorTheme.green,
        iconName: 'shield',
        deadline: now.add(const Duration(days: 120)),
        createdAt: now.subtract(const Duration(days: 40)),
      ),
      SavingsGoal(
        id: 'demo-goal-2',
        userId: uid,
        title: isId ? 'Laptop Kerja Baru' : 'New Work Laptop',
        targetAmount: idrToUsd(18000000),
        savedAmount: idrToUsd(6500000),
        currency: 'USD',
        colorTheme: CardColorTheme.blue,
        iconName: 'devices',
        deadline: now.add(const Duration(days: 180)),
        createdAt: now.subtract(const Duration(days: 20)),
      ),
    ];

    final demoDebts = <DebtRecord>[
      DebtRecord(
        id: 'demo-debt-1',
        userId: uid,
        personName: 'Budi Santoso',
        type: DebtType.receivable,
        totalAmount: idrToUsd(185000),
        paidAmount: 0,
        currency: 'USD',
        dueDate: now.add(const Duration(days: 5)),
        note: isId ? 'Patungan makan malam' : 'Dinner bill split',
        isSettled: false,
        createdAt: now.subtract(const Duration(days: 2)),
      ),
      DebtRecord(
        id: 'demo-debt-2',
        userId: uid,
        personName: 'Raka Pratama',
        type: DebtType.payable,
        totalAmount: idrToUsd(450000),
        paidAmount: idrToUsd(150000),
        currency: 'USD',
        dueDate: now.add(const Duration(days: 9)),
        note: isId ? 'Tiket konser bulan ini' : 'Concert ticket split',
        isSettled: false,
        createdAt: now.subtract(const Duration(days: 6)),
      ),
    ];

    final demoBills = <RecurringBill>[
      RecurringBill(
        id: 'demo-bill-1',
        title: 'Wi-Fi IndiHome',
        amount: idrToUsd(385000),
        currency: 'USD',
        cardId: bcaCard.id,
        dueDayOfMonth: now.day.clamp(1, 28),
        category: 'Tech & Gear',
        frequency: RecurringFrequency.monthly,
        isActive: true,
        autoPost: true,
        lastPostedMonth: RecurringBill.monthKey(now),
      ),
      RecurringBill(
        id: 'demo-bill-2',
        title: 'Spotify Family',
        amount: idrToUsd(86900),
        currency: 'USD',
        cardId: gopayCard.id,
        dueDayOfMonth: ((now.day + 4) % 27) + 1,
        category: 'Subscriptions',
        frequency: RecurringFrequency.monthly,
        isActive: true,
        autoPost: true,
      ),
    ];

    await _repo.replaceVaultData(
      cards: [bcaCard, gopayCard, mandiriCard],
      recipients: const [],
      transactions: demoTransactions,
      bills: demoBills,
      savingsGoals: demoGoals,
      debtRecords: demoDebts,
      primaryCurrency: demoCurrency,
    );

    final updated = current.user.copyWith(
      name: isId ? 'Raka Pratama (Demo)' : 'Alex Demo',
      handle: '@demo',
      email: 'demo@astralith.app',
      clearAvatarUrl: true,
      authProvider: 'demo',
      isAuthenticated: true,
      primaryCurrency: demoCurrency,
    );
    await _repo.updateUserProfile(updated);
    await _reload(preserveTab: 1, preserveLocked: false);
  }

  /// Wipes ALL auxiliary encrypted local vaults (Emergency Fund, Portfolio, Daily Limit,
  /// Card Designs, Auto-Track Inbox, QRIS/Loyalty Vault, NFC Links, Astra AI history,
  /// PIN lockout counters, Privacy Mode).
  /// Local avatar files are ONLY deleted on permanent account deletion (`deleteAvatarFiles: true`)
  /// so regular Sign Out -> Re-Login seamlessly restores the user's per-email custom photo!
  Future<void> _wipeAllLocalAuxiliaryData({
    bool deleteAvatarFiles = false,
  }) async {
    await ref.read(emergencyFundProvider.notifier).reset();
    await ref.read(portfolioProvider.notifier).clearAll();
    await ref.read(manualAssetsProvider.notifier).clearAll();
    await ref.read(dailyLimitProvider.notifier).clear();
    await ref.read(categoryBudgetsProvider.notifier).clearAll();
    await ref.read(cardDesignProvider.notifier).clearAll();
    // On permanent account deletion, wipe Auto-Track completely.
    // On regular Sign-Out, only clear pending inbox items while preserving the
    // user's Auto-Track opt-in toggle so re-logging in doesn't silently disable it!
    if (deleteAvatarFiles) {
      await ref.read(autoTrackProvider.notifier).resetAll();
    } else {
      await ref.read(autoTrackProvider.notifier).clearAllPending();
    }
    await ref.read(privacyModeProvider.notifier).setEnabled(false);
    await QrVaultService.instance.clearAll();
    await NfcWalletService.instance.clearAll();
    await ref.read(securityServiceProvider).clearFailedPinAttempts();

    // Clear persisted Astra AI chat history directly from secure storage
    try {
      const astraStorage = FlutterSecureStorage(
        aOptions: AndroidOptions(
          encryptedSharedPreferences: true,
          resetOnError: true,
        ),
      );
      await astraStorage.delete(key: 'astralith_astra_ai_history_v1');
    } catch (_) {}

    if (deleteAvatarFiles) {
      try {
        final docsDir = await getApplicationDocumentsDirectory();
        final avatarDir = Directory(p.join(docsDir.path, 'avatars'));
        if (await avatarDir.exists()) {
          await avatarDir.delete(recursive: true);
        }
      } catch (_) {}
    }
  }

  Future<void> signOutAccount() async {
    final current = state.valueOrNull;
    if (current == null) return;

    // Best-effort flush of latest local + auxiliary vaults (Portfolio, Emergency Fund,
    // Budgets, Card Designs, QRIS Vault) to Supabase BEFORE wiping local data on sign-out.
    if (!current.user.isDemoMode) {
      try {
        await ref
            .read(cloudSyncProvider.notifier)
            .syncNow(pushLocalAsSourceOfTruth: true, pullRemote: false)
            .timeout(const Duration(seconds: 5));
      } catch (_) {
        // Proceed with sign-out gracefully if offline or slow network
      }
    }

    // Preserve this email's custom display name & avatar snapshot (scoped per-email!)
    // so signing back into the same account immediately restores their custom profile.
    if (!current.user.isDemoMode &&
        current.user.email != null &&
        current.user.email!.trim().isNotEmpty) {
      await ref.read(authServiceProvider).saveSyncedProfileSnapshot(
            email: current.user.email!,
            name: current.user.name,
            avatarUrl: current.user.avatarUrl,
          );
    }

    await ref.read(authServiceProvider).signOutGoogle();
    await ref.read(cloudSyncProvider.notifier).signOut();
    // Wipe local vault + auxiliary vaults cleanly on sign-out (keeping per-email avatar files intact!)
    await _repo.resetVaultToClean(includeStarterWallet: true);
    await _wipeAllLocalAuxiliaryData(deleteAvatarFiles: false);
    final updated = current.user.copyWith(
      name: 'Astralith User',
      handle: '@astralith',
      clearEmail: true,
      clearAvatarUrl: true,
      clearPinHash: true,
      biometricEnabled: false,
      isAuthenticated: false,
      authProvider: 'guest',
    );
    await _repo.updateUserProfile(updated);
    await _reload(preserveTab: 1);
    final reloaded = state.valueOrNull;
    if (reloaded != null) {
      state = AsyncData(
        reloaded.copyWith(
          user: updated,
          isLocked: false,
          activeTabIndex: 1,
        ),
      );
    }
  }

  // -------------------- USER SETTINGS --------------------
  Future<void> setLanguage(String languageCode) async {
    final current = state.valueOrNull;
    if (current == null) return;
    final updated = current.user.copyWith(languageCode: languageCode);
    await _repo.updateUserProfile(updated);
    state = AsyncData(current.copyWith(user: updated));
    _scheduleBackgroundCloudSync();
  }

  Future<void> setPrimaryCurrency(String currency) async {
    final current = state.valueOrNull;
    if (current == null) return;
    final updated = current.user.copyWith(primaryCurrency: currency);
    await _repo.updateUserProfile(updated);
    state = AsyncData(current.copyWith(user: updated));
    _scheduleBackgroundCloudSync();
  }

  /// Copies picked image into permanent app documents storage & persists to SQLCipher.
  Future<void> updateProfilePhoto(String? sourceFilePath) async {
    final current = state.valueOrNull;
    if (current == null) return;

    final previousAvatar = current.user.avatarUrl;
    String? storedPath;

    if (sourceFilePath != null && sourceFilePath.trim().isNotEmpty) {
      final srcFile = File(sourceFilePath);
      if (await srcFile.exists()) {
        final docsDir = await getApplicationDocumentsDirectory();
        final avatarDir = Directory(p.join(docsDir.path, 'avatars'));
        if (!await avatarDir.exists()) {
          await avatarDir.create(recursive: true);
        }
        final ext = p.extension(sourceFilePath).isNotEmpty
            ? p.extension(sourceFilePath)
            : '.jpg';
        final targetPath = p.join(
          avatarDir.path,
          'profile_${DateTime.now().millisecondsSinceEpoch}$ext',
        );
        await srcFile.copy(targetPath);
        storedPath = targetPath;
      }
    }

    // Delete old local avatar file to avoid orphan files
    if (previousAvatar != null &&
        !previousAvatar.startsWith('http') &&
        previousAvatar != storedPath) {
      try {
        final oldFile = File(previousAvatar);
        if (await oldFile.exists()) {
          await oldFile.delete();
        }
      } catch (_) {
        // Non-fatal
      }
    }

    final updated = storedPath != null
        ? current.user.copyWith(avatarUrl: storedPath)
        : current.user.copyWith(clearAvatarUrl: true);
    await _repo.updateUserProfile(updated);
    state = AsyncData(current.copyWith(user: updated));

    if (updated.email != null && updated.email!.trim().isNotEmpty) {
      await ref.read(authServiceProvider).saveSyncedProfileSnapshot(
            email: updated.email!,
            name: updated.name,
            avatarUrl: updated.avatarUrl,
            customAvatar: true,
          );
    }
    _scheduleBackgroundCloudSync();
  }

  Future<void> updateProfileName(String name, String handle) async {
    final current = state.valueOrNull;
    if (current == null) return;
    final cleanName = name.trim();
    if (cleanName.isEmpty) return;
    final cleanHandle = handle.trim().isEmpty
        ? current.user.handle
        : (handle.trim().startsWith('@')
            ? handle.trim()
            : '@${handle.trim()}');
    final updated = current.user.copyWith(name: cleanName, handle: cleanHandle);
    await _repo.updateUserProfile(updated);
    state = AsyncData(current.copyWith(user: updated));

    if (updated.email != null && updated.email!.trim().isNotEmpty) {
      await ref.read(authServiceProvider).saveSyncedProfileSnapshot(
            email: updated.email!,
            name: updated.name,
            avatarUrl: updated.avatarUrl,
          );
    }
    _scheduleBackgroundCloudSync();
  }

  Future<void> setPin(String pin) async {
    final current = state.valueOrNull;
    if (current == null) return;
    final hash = _security.hashPin(pin);
    final updated = current.user.copyWith(pinHash: hash);
    await _repo.updateUserProfile(updated);
    state = AsyncData(current.copyWith(user: updated));
  }

  Future<void> disablePin() async {
    final current = state.valueOrNull;
    if (current == null) return;
    final updated = current.user.copyWith(
      clearPinHash: true,
      biometricEnabled: false,
    );
    await _repo.updateUserProfile(updated);
    state = AsyncData(current.copyWith(user: updated, isLocked: false));
  }

  Future<void> setBiometricEnabled(bool enabled) async {
    final current = state.valueOrNull;
    if (current == null) return;
    final updated = current.user.copyWith(biometricEnabled: enabled);
    await _repo.updateUserProfile(updated);
    state = AsyncData(current.copyWith(user: updated));
  }

  // -------------------- CARDS / WALLETS --------------------
  Future<void> toggleCardActive(String cardId) async {
    final current = state.valueOrNull;
    if (current == null) return;
    final card = current.cardsById[cardId];
    if (card == null) return;
    await _repo.updateCard(card.copyWith(isActive: !card.isActive));
    await _reload();
    _scheduleBackgroundCloudSync();
  }

  Future<void> toggleCardFreeze(String cardId) async {
    final current = state.valueOrNull;
    if (current == null) return;
    final card = current.cardsById[cardId];
    if (card == null) return;
    await _repo.updateCard(card.copyWith(isFrozen: !card.isFrozen));
    await _reload();
    _scheduleBackgroundCloudSync();
  }

  Future<String?> addCard({
    required String label,
    required String lastFour,
    required CardColorTheme colorTheme,
    required double initialBalanceDisplayCurrency,
    double? monthlyLimitDisplayCurrency,
  }) async {
    final current = state.valueOrNull;
    if (current == null) return null;

    final balanceUsd = CurrencyFormatter.convert(
      amount: initialBalanceDisplayCurrency,
      fromCurrency: current.displayCurrency,
      toCurrency: 'USD',
    );
    final limitUsd = monthlyLimitDisplayCurrency != null &&
            monthlyLimitDisplayCurrency > 0
        ? CurrencyFormatter.convert(
            amount: monthlyLimitDisplayCurrency,
            fromCurrency: current.displayCurrency,
            toCurrency: 'USD',
          )
        : null;

    final cardId = _uuid.v4();
    final newCard = WalletCard(
      id: cardId,
      userId: current.user.id,
      label: label.trim(),
      lastFour: lastFour.padLeft(4, '0').substring(0, 4),
      colorTheme: colorTheme,
      balance: balanceUsd,
      currency: 'USD',
      monthlyLimit: limitUsd,
      isFrozen: false,
      isActive: true,
      createdAt: DateTime.now(),
    );
    await _repo.insertCard(newCard);

    await _repo.insertRecipient(
      Recipient(
        id: _uuid.v4(),
        userId: current.user.id,
        name: newCard.label,
        handle: '@my-${newCard.lastFour}',
        bankName: 'Astralith',
        accountLastFour: newCard.lastFour,
        colorTheme: newCard.colorTheme,
        isOwnAccount: true,
        isFrequent: false,
        linkedCardId: cardId,
      ),
    );
    await _reload();
    _scheduleBackgroundCloudSync();
    return cardId;
  }

  Future<void> updateCardSettings({
    required String cardId,
    required String label,
    required CardColorTheme colorTheme,
    double? balanceDisplayCurrency,
    double? monthlyLimitDisplayCurrency,
  }) async {
    final current = state.valueOrNull;
    if (current == null) return;
    final card = current.cardsById[cardId];
    if (card == null) return;

    final targetCurrency = card.currency;

    final double updatedBalance;
    if (balanceDisplayCurrency != null && balanceDisplayCurrency >= 0) {
      updatedBalance = CurrencyFormatter.convert(
        amount: balanceDisplayCurrency,
        fromCurrency: current.displayCurrency,
        toCurrency: targetCurrency,
      );
    } else {
      updatedBalance = card.balance;
    }

    final limitInTarget = monthlyLimitDisplayCurrency != null &&
            monthlyLimitDisplayCurrency > 0
        ? CurrencyFormatter.convert(
            amount: monthlyLimitDisplayCurrency,
            fromCurrency: current.displayCurrency,
            toCurrency: targetCurrency,
          )
        : null;

    await _repo.updateCard(
      card.copyWith(
        label: label.trim(),
        colorTheme: colorTheme,
        balance: updatedBalance,
        monthlyLimit: limitInTarget,
        clearMonthlyLimit: limitInTarget == null,
      ),
    );
    await _reload();
    _scheduleBackgroundCloudSync();
  }

  Future<void> deleteCard(String cardId) async {
    final current = state.valueOrNull;
    if (current == null || current.cards.length <= 1) return;
    await _repo.deleteCard(cardId);
    await ref
        .read(emergencyFundProvider.notifier)
        .clearLinkedCardIfMatches(cardId);
    await _reload();
    _scheduleBackgroundCloudSync();
  }

  // -------------------- RECIPIENTS --------------------
  Future<void> addRecipient({
    required String name,
    String? handle,
    required String bankName,
    required String lastFour,
    required CardColorTheme colorTheme,
    bool isOwnAccount = false,
    bool isFrequent = true,
  }) async {
    final current = state.valueOrNull;
    if (current == null) return;
    final recipient = Recipient(
      id: _uuid.v4(),
      userId: current.user.id,
      name: name.trim(),
      handle: handle != null && handle.trim().isNotEmpty
          ? (handle.startsWith('@') ? handle.trim() : '@${handle.trim()}')
          : null,
      bankName: bankName.trim().isEmpty ? 'Astralith' : bankName.trim(),
      accountLastFour: lastFour.padLeft(4, '0').substring(0, 4),
      colorTheme: colorTheme,
      isOwnAccount: isOwnAccount,
      isFrequent: isFrequent,
    );
    await _repo.insertRecipient(recipient);
    await _reload();
    _scheduleBackgroundCloudSync();
  }

  Future<void> deleteRecipient(String recipientId) async {
    await _repo.deleteRecipient(recipientId);
    await _reload();
    _scheduleBackgroundCloudSync();
  }

  /// Automatically pushes local changes to Supabase in the background (debounced & queued).
  void _scheduleBackgroundCloudSync() {
    if (state.valueOrNull?.user.isDemoMode == true) return;
    ref.read(cloudSyncProvider.notifier).schedulePushSync();
  }
  Future<BudgetAlert?> commitTransaction({
    required String sourceCardId,
    required double amountInDisplayCurrency,
    required TransactionType type,
    required String merchantName,
    required String category,
    String? recipientId,
    String? destinationCardId,
    String? note,
  }) async {
    final current = state.valueOrNull;
    if (current == null || amountInDisplayCurrency <= 0) return null;

    final sourceCard = current.cardsById[sourceCardId];
    if (sourceCard == null) return null;
    if ((type == TransactionType.expense || type == TransactionType.transfer) &&
        sourceCard.isFrozen) {
      return null;
    }
    if (type == TransactionType.transfer && destinationCardId != null) {
      if (destinationCardId == sourceCardId) return null;
      final destCard = current.cardsById[destinationCardId];
      if (destCard != null && destCard.isFrozen) return null;
    }

    final amountUsd = CurrencyFormatter.convert(
      amount: amountInDisplayCurrency,
      fromCurrency: current.displayCurrency,
      toCurrency: 'USD',
    );

    // Guarantee internal wallet transfers always store a valid linked recipientId
    // so edit/delete can accurately reverse BOTH source & destination balances!
    String? effectiveRecipientId = recipientId;
    if (type == TransactionType.transfer && destinationCardId != null) {
      Recipient? linkedRec;
      for (final r in current.recipients) {
        if (r.linkedCardId == destinationCardId) {
          linkedRec = r;
          break;
        }
      }
      if (linkedRec != null) {
        effectiveRecipientId = linkedRec.id;
      } else {
        final destCard = current.cardsById[destinationCardId];
        if (destCard != null) {
          final createdRec = Recipient(
            id: 'own-${destCard.id}',
            userId: current.user.id,
            name: destCard.label,
            handle: '@my-${destCard.lastFour}',
            bankName: 'Astralith',
            accountLastFour: destCard.lastFour,
            colorTheme: destCard.colorTheme,
            isOwnAccount: true,
            isFrequent: false,
            linkedCardId: destCard.id,
          );
          await _repo.insertRecipient(createdRec);
          effectiveRecipientId = createdRec.id;
        }
      }
    }

    final record = TransactionRecord(
      id: _uuid.v4(),
      userId: current.user.id,
      cardId: sourceCardId,
      cardLabelSnapshot: sourceCard.label,
      recipientId: effectiveRecipientId,
      type: type,
      amount: amountUsd,
      currency: 'USD',
      merchantName: merchantName,
      category: category,
      note: note != null && note.trim().isNotEmpty ? note.trim() : null,
      status: TransactionStatus.completed,
      createdAt: DateTime.now(),
    );

    await _repo.recordTransaction(
      record: record,
      destinationCardId: destinationCardId,
    );
    await _reload();
    _scheduleBackgroundCloudSync();

    final updatedState = state.valueOrNull;
    if (updatedState == null) return null;

    // Smart native notification: push real heads-up Budget Alert (80% warning / 100% exceeded)
    for (final alert in updatedState.budgetAlerts) {
      if (alert.card.id == sourceCardId) {
        unawaited(
          ref.read(reminderServiceProvider).notifyBudgetAlert(
                cardLabel: alert.card.label,
                percentUsed: (alert.ratio * 100).round(),
                isExceeded: alert.isExceeded,
                languageCode: updatedState.user.languageCode,
              ),
        );
        return alert;
      }
    }

    // Smart native notification: remind once/day if an unpaid recurring bill is due today or tomorrow
    final now = DateTime.now();
    for (final bill in updatedState.recurringBills) {
      if (bill.isActive && !bill.isPaidForDate(now)) {
        final days = bill.daysUntilDue(now);
        if (days <= 1) {
          final amtDisp = CurrencyFormatter.convert(
            amount: bill.amount,
            fromCurrency: bill.currency,
            toCurrency: updatedState.displayCurrency,
          );
          unawaited(
            ref.read(reminderServiceProvider).notifyBillDueSoonOncePerDay(
                  billTitle: bill.title,
                  daysUntilDue: days,
                  formattedAmount: CurrencyFormatter.formatInline(
                    amtDisp,
                    currency: updatedState.displayCurrency,
                    languageCode: updatedState.user.languageCode,
                  ),
                  languageCode: updatedState.user.languageCode,
                ),
          );
          break;
        }
      }
    }
    return null;
  }

  Future<void> _reconcileLinkedGoalOrDebt({
    required AstralithState current,
    required TransactionRecord record,
    required double deltaInRecordCurrency,
  }) async {
    if (deltaInRecordCurrency.abs() < 1e-6) return;

    // 1. Reconcile linked Savings Goal ("Savings: <title>")
    if (record.category.toLowerCase() == 'savings' &&
        record.merchantName.startsWith('Savings: ')) {
      final goalTitle =
          record.merchantName.substring('Savings: '.length).trim();
      for (final g in current.savingsGoals) {
        if (g.title.trim().toLowerCase() == goalTitle.toLowerCase()) {
          final deltaGoalCur = CurrencyFormatter.convert(
            amount: deltaInRecordCurrency,
            fromCurrency: record.currency,
            toCurrency: g.currency,
          );
          final nextSaved =
              (g.savedAmount + deltaGoalCur).clamp(0.0, double.infinity);
          await _repo.updateSavingsGoal(g.copyWith(savedAmount: nextSaved));
          break;
        }
      }
    }

    // 2. Reconcile linked Debt / Receivable ("Bayar Utang: <name>" / "Terima Piutang: <name>")
    if (record.category.toLowerCase() == 'debt & loan') {
      DebtType? matchedType;
      String? personName;
      if (record.merchantName.startsWith('Bayar Utang: ')) {
        matchedType = DebtType.payable;
        personName =
            record.merchantName.substring('Bayar Utang: '.length).trim();
      } else if (record.merchantName.startsWith('Terima Piutang: ')) {
        matchedType = DebtType.receivable;
        personName =
            record.merchantName.substring('Terima Piutang: '.length).trim();
      }
      if (matchedType != null && personName != null && personName.isNotEmpty) {
        for (final d in current.debtRecords) {
          if (d.type == matchedType &&
              d.personName.trim().toLowerCase() == personName.toLowerCase()) {
            final deltaDebtCur = CurrencyFormatter.convert(
              amount: deltaInRecordCurrency,
              fromCurrency: record.currency,
              toCurrency: d.currency,
            );
            final nextPaid =
                (d.paidAmount + deltaDebtCur).clamp(0.0, d.totalAmount);
            final settled = nextPaid >= d.totalAmount - 0.001;
            await _repo.updateDebtRecord(
              d.copyWith(paidAmount: nextPaid, isSettled: settled),
            );
            break;
          }
        }
      }
    }
  }

  Future<void> updateTransaction({
    required TransactionRecord previous,
    required String merchantName,
    required String category,
    required double amountInDisplayCurrency,
    String? note,
  }) async {
    final current = state.valueOrNull;
    if (current == null) return;
    final amountInTxCurrency = CurrencyFormatter.convert(
      amount: amountInDisplayCurrency,
      fromCurrency: current.displayCurrency,
      toCurrency: previous.currency,
    );

    final updated = previous.copyWith(
      merchantName: merchantName.trim(),
      category: category,
      amount: amountInTxCurrency,
      note: note != null && note.trim().isNotEmpty ? note.trim() : null,
      clearNote: note == null || note.trim().isEmpty,
    );
    await _repo.updateTransaction(previous: previous, updated: updated);
    await _reconcileLinkedGoalOrDebt(
      current: current,
      record: previous,
      deltaInRecordCurrency: amountInTxCurrency - previous.effectiveAppliedAmount,
    );
    await _reload();
    _scheduleBackgroundCloudSync();
  }

  Future<void> deleteTransaction(TransactionRecord record) async {
    final current = state.valueOrNull;
    await _repo.deleteTransaction(record);
    if (current != null) {
      await _reconcileLinkedGoalOrDebt(
        current: current,
        record: record,
        deltaInRecordCurrency: -record.effectiveAppliedAmount,
      );
    }
    await _reload();
    _scheduleBackgroundCloudSync();
  }

  // -------------------- RECURRING BILLS (PHASE 3) --------------------
  Future<void> addRecurringBill({
    required String title,
    required double amountInDisplayCurrency,
    required String cardId,
    required int dueDayOfMonth,
    required String category,
    required RecurringFrequency frequency,
    required bool autoPost,
  }) async {
    final current = state.valueOrNull;
    if (current == null) return;

    final amountUsd = CurrencyFormatter.convert(
      amount: amountInDisplayCurrency,
      fromCurrency: current.displayCurrency,
      toCurrency: 'USD',
    );

    final bill = RecurringBill(
      id: _uuid.v4(),
      title: title.trim(),
      amount: amountUsd,
      currency: 'USD',
      cardId: cardId,
      dueDayOfMonth: dueDayOfMonth.clamp(1, 28),
      category: category,
      frequency: frequency,
      isActive: true,
      autoPost: autoPost,
    );
    await _repo.insertRecurringBill(bill);
    await _reload();
    _scheduleBackgroundCloudSync();
  }

  Future<void> updateRecurringBill(RecurringBill updated) async {
    await _repo.updateRecurringBill(updated);
    await _reload();
    _scheduleBackgroundCloudSync();
  }

  Future<void> deleteRecurringBill(String billId) async {
    await _repo.deleteRecurringBill(billId);
    await _reload();
    _scheduleBackgroundCloudSync();
  }

  /// Manually pays & logs a recurring bill right now, marking current month paid.
  /// Returns false if the linked card is frozen or lacks sufficient funds.
  Future<bool> payRecurringBillNow(RecurringBill bill) async {
    final current = state.valueOrNull;
    if (current == null) return false;
    final card = current.cardsById[bill.cardId];
    if (card == null || card.isFrozen) return false;

    final amountCardCurrency = CurrencyFormatter.convert(
      amount: bill.amount,
      fromCurrency: bill.currency,
      toCurrency: card.currency,
    );
    if (card.balance < amountCardCurrency) return false;

    final now = DateTime.now();
    final record = TransactionRecord(
      id: _uuid.v4(),
      userId: current.user.id,
      cardId: card.id,
      type: TransactionType.expense,
      amount: amountCardCurrency,
      currency: card.currency,
      merchantName: bill.title,
      category: bill.category,
      note: 'Recurring bill payment',
      status: TransactionStatus.completed,
      createdAt: now,
    );

    await _repo.recordTransaction(record: record);
    await _repo.updateRecurringBill(
      bill.copyWith(lastPostedMonth: bill.periodKey(now)),
    );
    await _reload();
    _scheduleBackgroundCloudSync();
    return true;
  }

  // -------------------- PERMANENT ACCOUNT DELETION (v2.22.0) --------------------
  Future<AccountDeletionResult> deleteAccountPermanently() async {
    final current = state.valueOrNull;
    if (current == null) {
      return const AccountDeletionResult(
        success: false,
        snapshot: CloudSyncSnapshot(
          status: SyncStatus.error,
          isConfigured: false,
          isSignedIn: false,
          errorMessage: 'App state unavailable.',
        ),
        errorMessage: 'App state unavailable.',
      );
    }

    // 1. Delete cloud account & records FIRST while session is still active!
    // If offline or server RPC fails, abort honestly without faking logout or wiping local data.
    final cloudResult =
        await ref.read(cloudSyncProvider.notifier).deleteAccountPermanently();
    if (!cloudResult.success) {
      return cloudResult;
    }

    // 2. Cloud deletion verified -> now sign out Google & wipe ALL local vaults + avatar files cleanly
    await ref.read(authServiceProvider).signOutGoogle();
    await ref.read(authServiceProvider).clearAllCachedProfileSnapshots();
    await _wipeAllLocalAuxiliaryData(deleteAvatarFiles: true);

    final updated = current.user.copyWith(
      name: 'Astralith User',
      handle: '@astralith',
      clearEmail: true,
      clearAvatarUrl: true,
      clearPinHash: true,
      biometricEnabled: false,
      isAuthenticated: false,
      authProvider: 'guest',
    );
    await _repo.updateUserProfile(updated);
    await _reload(preserveTab: 1, preserveLocked: false);
    return cloudResult;
  }

  // -------------------- SAVINGS GOALS (v2.0.0) --------------------
  Future<void> addSavingsGoal({
    required String title,
    required double targetAmountDisplayCurrency,
    double initialSavedDisplayCurrency = 0,
    required CardColorTheme colorTheme,
    String iconName = 'sparkle',
    DateTime? deadline,
    String? note,
  }) async {
    final current = state.valueOrNull;
    if (current == null) return;

    final targetUsd = CurrencyFormatter.convert(
      amount: targetAmountDisplayCurrency,
      fromCurrency: current.displayCurrency,
      toCurrency: 'USD',
    );
    final savedUsd = CurrencyFormatter.convert(
      amount: initialSavedDisplayCurrency,
      fromCurrency: current.displayCurrency,
      toCurrency: 'USD',
    );

    final goal = SavingsGoal(
      id: _uuid.v4(),
      userId: current.user.id,
      title: title.trim(),
      targetAmount: targetUsd,
      savedAmount: savedUsd,
      currency: 'USD',
      colorTheme: colorTheme,
      iconName: iconName,
      deadline: deadline,
      note: note != null && note.trim().isNotEmpty ? note.trim() : null,
      createdAt: DateTime.now(),
    );
    await _repo.insertSavingsGoal(goal);
    await _reload();
    _scheduleBackgroundCloudSync();
  }

  /// Moves funds from a wallet card into a savings goal and logs an expense/savings transaction.
  Future<bool> contributeToSavingsGoal({
    required SavingsGoal goal,
    required double amountDisplayCurrency,
    String? sourceCardId,
  }) async {
    final current = state.valueOrNull;
    if (current == null || amountDisplayCurrency <= 0) return false;

    final amountGoalCurrency = CurrencyFormatter.convert(
      amount: amountDisplayCurrency,
      fromCurrency: current.displayCurrency,
      toCurrency: goal.currency,
    );

    if (sourceCardId != null) {
      final card = current.cardsById[sourceCardId];
      if (card == null || card.isFrozen) return false;
      final cardAmt = CurrencyFormatter.convert(
        amount: amountDisplayCurrency,
        fromCurrency: current.displayCurrency,
        toCurrency: card.currency,
      );
      if (card.balance + 0.001 < cardAmt) return false;

      final record = TransactionRecord(
        id: _uuid.v4(),
        userId: current.user.id,
        cardId: card.id,
        cardLabelSnapshot: card.label,
        type: TransactionType.transfer,
        amount: cardAmt,
        currency: card.currency,
        merchantName: 'Savings: ${goal.title}',
        category: 'Savings',
        note: 'Top-up savings goal',
        status: TransactionStatus.completed,
        createdAt: DateTime.now(),
      );
      await _repo.recordTransaction(record: record);
    }

    await _repo.updateSavingsGoal(
      goal.copyWith(savedAmount: goal.savedAmount + amountGoalCurrency),
    );
    await _reload();
    _scheduleBackgroundCloudSync();
    return true;
  }

  Future<void> deleteSavingsGoal(
    String goalId, {
    String? refundCardId,
  }) async {
    final current = state.valueOrNull;
    if (current != null && refundCardId != null) {
      SavingsGoal? goal;
      for (final g in current.savingsGoals) {
        if (g.id == goalId) {
          goal = g;
          break;
        }
      }
      final targetCard = current.cardsById[refundCardId];
      if (goal != null &&
          goal.savedAmount > 0 &&
          targetCard != null &&
          !targetCard.isFrozen) {
        final refundCardAmt = CurrencyFormatter.convert(
          amount: goal.savedAmount,
          fromCurrency: goal.currency,
          toCurrency: targetCard.currency,
        );
        final record = TransactionRecord(
          id: _uuid.v4(),
          userId: current.user.id,
          cardId: targetCard.id,
          cardLabelSnapshot: targetCard.label,
          type: TransactionType.income,
          amount: refundCardAmt,
          currency: targetCard.currency,
          merchantName: 'Cairkan Tabungan: ${goal.title}',
          category: 'Transfer',
          note: 'Refund from deleted savings goal',
          status: TransactionStatus.completed,
          createdAt: DateTime.now(),
        );
        await _repo.recordTransaction(record: record);
      }
    }
    await _repo.deleteSavingsGoal(goalId);
    await _reload();
    _scheduleBackgroundCloudSync();
  }

  // -------------------- DEBTS & RECEIVABLES (v2.0.0) --------------------
  Future<void> addDebtRecord({
    required String personName,
    required DebtType type,
    required double totalAmountDisplayCurrency,
    DateTime? dueDate,
    String? note,
  }) async {
    final current = state.valueOrNull;
    if (current == null) return;

    final totalUsd = CurrencyFormatter.convert(
      amount: totalAmountDisplayCurrency,
      fromCurrency: current.displayCurrency,
      toCurrency: 'USD',
    );

    final debt = DebtRecord(
      id: _uuid.v4(),
      userId: current.user.id,
      personName: personName.trim(),
      type: type,
      totalAmount: totalUsd,
      paidAmount: 0,
      currency: 'USD',
      dueDate: dueDate,
      note: note != null && note.trim().isNotEmpty ? note.trim() : null,
      isSettled: false,
      createdAt: DateTime.now(),
    );
    await _repo.insertDebtRecord(debt);
    await _reload();
    _scheduleBackgroundCloudSync();
  }

  /// Records a partial or full payment against a debt/receivable, optionally updating a wallet card.
  Future<bool> recordDebtPayment({
    required DebtRecord debt,
    required double amountDisplayCurrency,
    String? cardId,
  }) async {
    final current = state.valueOrNull;
    if (current == null || amountDisplayCurrency <= 0) return false;

    final amountDebtCurrency = CurrencyFormatter.convert(
      amount: amountDisplayCurrency,
      fromCurrency: current.displayCurrency,
      toCurrency: debt.currency,
    );

    if (cardId != null) {
      final card = current.cardsById[cardId];
      if (card == null) return false;
      final isOutgoing = debt.type == DebtType.payable;
      if (isOutgoing && card.isFrozen) return false;

      final cardAmt = CurrencyFormatter.convert(
        amount: amountDisplayCurrency,
        fromCurrency: current.displayCurrency,
        toCurrency: card.currency,
      );
      if (isOutgoing && card.balance + 0.001 < cardAmt) return false;

      final record = TransactionRecord(
        id: _uuid.v4(),
        userId: current.user.id,
        cardId: card.id,
        cardLabelSnapshot: card.label,
        type: isOutgoing ? TransactionType.expense : TransactionType.income,
        amount: cardAmt,
        currency: card.currency,
        merchantName: isOutgoing
            ? 'Bayar Utang: ${debt.personName}'
            : 'Terima Piutang: ${debt.personName}',
        category: 'Debt & Loan',
        note: debt.note,
        status: TransactionStatus.completed,
        createdAt: DateTime.now(),
      );
      await _repo.recordTransaction(record: record);
    }

    final nextPaid =
        (debt.paidAmount + amountDebtCurrency).clamp(0.0, debt.totalAmount);
    final settled = nextPaid >= debt.totalAmount - 0.001;
    await _repo.updateDebtRecord(
      debt.copyWith(paidAmount: nextPaid, isSettled: settled),
    );
    await _reload();
    _scheduleBackgroundCloudSync();
    return true;
  }

  Future<void> markDebtSettled(DebtRecord debt) async {
    await _repo.updateDebtRecord(
      debt.copyWith(paidAmount: debt.totalAmount, isSettled: true),
    );
    await _reload();
    _scheduleBackgroundCloudSync();
  }

  Future<void> deleteDebtRecord(String debtId) async {
    await _repo.deleteDebtRecord(debtId);
    await _reload();
    _scheduleBackgroundCloudSync();
  }
}
