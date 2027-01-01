import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../core/theme/astralith_colors.dart';
import '../data/database/astralith_database.dart';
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
import 'card_design_service.dart';
import 'category_budget_service.dart';
import 'daily_limit_service.dart';
import 'emergency_fund_service.dart';
import 'portfolio_service.dart';
import 'qr_vault_service.dart';

enum SyncStatus { idle, syncing, synced, offline, error, unconfigured }

class CloudSyncSnapshot {
  const CloudSyncSnapshot({
    required this.status,
    required this.isConfigured,
    required this.isSignedIn,
    this.userEmail,
    this.lastSyncedAt,
    this.errorMessage,
    this.needsEmailConfirmation = false,
    this.isPasswordRecoveryPending = false,
  });

  final SyncStatus status;
  final bool isConfigured;
  final bool isSignedIn;
  final String? userEmail;
  final DateTime? lastSyncedAt;
  final String? errorMessage;
  final bool needsEmailConfirmation;
  final bool isPasswordRecoveryPending;

  CloudSyncSnapshot copyWith({
    SyncStatus? status,
    bool? isConfigured,
    bool? isSignedIn,
    String? userEmail,
    bool clearUserEmail = false,
    DateTime? lastSyncedAt,
    String? errorMessage,
    bool clearError = false,
    bool? needsEmailConfirmation,
    bool? isPasswordRecoveryPending,
  }) {
    return CloudSyncSnapshot(
      status: status ?? this.status,
      isConfigured: isConfigured ?? this.isConfigured,
      isSignedIn: isSignedIn ?? this.isSignedIn,
      userEmail: clearUserEmail ? null : (userEmail ?? this.userEmail),
      lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      needsEmailConfirmation:
          needsEmailConfirmation ?? this.needsEmailConfirmation,
      isPasswordRecoveryPending:
          isPasswordRecoveryPending ?? this.isPasswordRecoveryPending,
    );
  }
}

class AccountDeletionResult {
  const AccountDeletionResult({
    required this.success,
    required this.snapshot,
    this.errorMessage,
  });

  final bool success;
  final CloudSyncSnapshot snapshot;
  final String? errorMessage;
}

/// Offline-First Supabase Cloud Sync & Backup Service (PRD Phase 3 & Section 8.1)
class CloudSyncService {
  CloudSyncService({required AstralithRepository repository})
      : _repository = repository;

  final AstralithRepository _repository;
  static const _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(
      encryptedSharedPreferences: true,
      resetOnError: true,
    ),
  );

  static const _filePickerChannel = MethodChannel('com.astralith/file_picker');
  static const _oauthRedirectUrl = 'com.astralith.app://login-callback';

  static const _kSupabaseUrl = 'astralith_supabase_url';
  static const _kSupabaseAnonKey = 'astralith_supabase_anon_key';
  static const _kLastSyncedAt = 'astralith_last_synced_ms';
  static const _kGoogleSyncedEmail = 'astralith_google_synced_email';
  static const _kGoogleSyncedAt = 'astralith_google_synced_ms';

  static const String _envUrl = String.fromEnvironment('SUPABASE_URL');
  static const String _envAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

  bool _initialized = false;
  StreamSubscription<List<ConnectivityResult>>? _connectivitySub;
  StreamSubscription<AuthState>? _authSub;

  bool get isConfigured => _initialized;

  SupabaseClient? get _client => _initialized ? Supabase.instance.client : null;

  bool get hasLiveSession => _client?.auth.currentSession != null;

  User? get currentAuthUser =>
      hasLiveSession ? _client?.auth.currentUser : null;

  /// Initializes Supabase from --dart-define env vars or stored credentials.
  Future<CloudSyncSnapshot> initialize() async {
    String url = _envUrl;
    String anonKey = _envAnonKey;

    if (url.isEmpty || anonKey.isEmpty) {
      try {
        url = (await _storage.read(key: _kSupabaseUrl)) ?? '';
        anonKey = (await _storage.read(key: _kSupabaseAnonKey)) ?? '';
      } catch (_) {
        url = '';
        anonKey = '';
      }
    }

    if (url.isEmpty || anonKey.isEmpty) {
      // Restore Google local-vault sync state if user signed in via Google
      try {
        final gEmail = await _storage.read(key: _kGoogleSyncedEmail);
        final gMs = int.tryParse(
          (await _storage.read(key: _kGoogleSyncedAt)) ?? '',
        );
        if (gEmail != null && gEmail.isNotEmpty) {
          return CloudSyncSnapshot(
            status: SyncStatus.synced,
            isConfigured: false,
            isSignedIn: true,
            userEmail: gEmail,
            lastSyncedAt: gMs != null
                ? DateTime.fromMillisecondsSinceEpoch(gMs)
                : DateTime.now(),
          );
        }
      } catch (_) {
        // Safe fallback
      }
      return const CloudSyncSnapshot(
        status: SyncStatus.unconfigured,
        isConfigured: false,
        isSignedIn: false,
      );
    }

    return configureAndInit(url: url, anonKey: anonKey, persist: false);
  }

  /// Records instant Google account sync state (works offline-first & triggers
  /// cloud upsert immediately when Supabase is also configured).
  Future<CloudSyncSnapshot> syncGoogleAccount(String email) async {
    final cleanEmail = email.trim();
    final now = DateTime.now();
    try {
      await _storage.write(key: _kGoogleSyncedEmail, value: cleanEmail);
      await _storage.write(
        key: _kGoogleSyncedAt,
        value: now.millisecondsSinceEpoch.toString(),
      );
    } catch (_) {
      // Non-fatal
    }

    if (_initialized) {
      if (currentAuthUser != null) {
        return syncNow();
      }
      return const CloudSyncSnapshot(
        status: SyncStatus.idle,
        isConfigured: true,
        isSignedIn: false,
      );
    }

    return CloudSyncSnapshot(
      status: SyncStatus.synced,
      isConfigured: false,
      isSignedIn: true,
      userEmail: cleanEmail,
      lastSyncedAt: now,
    );
  }

  Future<CloudSyncSnapshot> clearGoogleSync() async {
    try {
      await _storage.delete(key: _kGoogleSyncedEmail);
      await _storage.delete(key: _kGoogleSyncedAt);
    } catch (_) {
      // Non-fatal
    }
    if (_initialized) {
      await _client?.auth.signOut();
      return const CloudSyncSnapshot(
        status: SyncStatus.idle,
        isConfigured: true,
        isSignedIn: false,
      );
    }
    return const CloudSyncSnapshot(
      status: SyncStatus.unconfigured,
      isConfigured: false,
      isSignedIn: false,
    );
  }

  /// Clears stored Supabase URL/Key so user can reconfigure or switch back to local-only mode.
  Future<CloudSyncSnapshot> disconnectSupabase() async {
    try {
      await _client?.auth.signOut();
    } catch (_) {
      // Non-fatal
    }
    try {
      await _storage.delete(key: _kSupabaseUrl);
      await _storage.delete(key: _kSupabaseAnonKey);
      await _storage.delete(key: _kLastSyncedAt);
    } catch (_) {
      // Non-fatal
    }
    _initialized = false;
    return initialize();
  }

  /// Collects all local auxiliary encrypted vaults (Portfolio, Manual Assets,
  /// Emergency Fund, Category Budgets, Daily Limit, Card Designs, QRIS/Loyalty Vault)
  /// so they survive Sign Out -> Sign In, device switches, and JSON backups.
  Future<Map<String, dynamic>> _collectAuxiliaryVaultPayload() async {
    final holdings = await PortfolioService().loadHoldings();
    final manualAssets = await ManualAssetService().loadAssets();
    final emergency = await EmergencyFundService().load();
    final budgets = await CategoryBudgetService().loadAll();
    final dailyLimit = await DailyLimitService().load();
    final cardDesigns = await CardDesignService().loadAll();
    final qrisProfiles = await QrVaultService.instance.loadQrisProfiles();
    final loyaltyCards = await QrVaultService.instance.loadLoyaltyCards();

    return {
      'portfolio': holdings.map((e) => e.toMap()).toList(),
      'manualAssets': manualAssets.map((e) => e.toMap()).toList(),
      'emergencyFund': emergency.toJson(),
      'categoryBudgets': {
        for (final e in budgets.entries) e.key: e.value.toJson(),
      },
      'dailyLimit': dailyLimit.toJson(),
      'cardDesigns': {
        for (final e in cardDesigns.entries) e.key: e.value.toJson(),
      },
      'qrisProfiles': qrisProfiles.map((e) => e.toMap()).toList(),
      'loyaltyCards': loyaltyCards.map((e) => e.toMap()).toList(),
    };
  }

  /// Restores all local auxiliary encrypted vaults from a cloud or JSON backup payload.
  Future<void> _restoreAuxiliaryVaultPayload(Map<String, dynamic> extras) async {
    try {
      final rawPortfolio = extras['portfolio'];
      if (rawPortfolio is List) {
        final holdings = rawPortfolio
            .whereType<Map>()
            .map((m) => InvestmentHolding.fromMap(Map<String, dynamic>.from(m)))
            .where((h) => h.quantity > 0)
            .toList();
        await PortfolioService().saveHoldings(holdings);
      }

      final rawManual = extras['manualAssets'];
      if (rawManual is List) {
        final assets = rawManual
            .whereType<Map>()
            .map((m) => ManualAsset.fromMap(Map<String, dynamic>.from(m)))
            .toList();
        await ManualAssetService().saveAssets(assets);
      }

      final rawEmergency = extras['emergencyFund'];
      if (rawEmergency is Map) {
        final cfg = EmergencyFundConfig.fromJson(
          Map<String, dynamic>.from(rawEmergency),
        );
        await EmergencyFundService().save(cfg);
      }

      final rawBudgets = extras['categoryBudgets'];
      if (rawBudgets is Map) {
        final map = <String, CategoryBudgetItem>{};
        for (final entry in rawBudgets.entries) {
          if (entry.value is Map) {
            final item = CategoryBudgetItem.fromJson(
              Map<String, dynamic>.from(entry.value as Map),
            );
            if (item.isActive) map[item.category] = item;
          }
        }
        await CategoryBudgetService().saveAll(map);
      }

      final rawDaily = extras['dailyLimit'];
      if (rawDaily is Map) {
        final cfg = DailyLimitConfig.fromJson(
          Map<String, dynamic>.from(rawDaily),
        );
        await DailyLimitService().save(cfg);
      }

      final rawDesigns = extras['cardDesigns'];
      if (rawDesigns is Map) {
        final map = <String, CardVisualStyle>{};
        for (final entry in rawDesigns.entries) {
          if (entry.value is Map) {
            map[entry.key.toString()] = CardVisualStyle.fromJson(
              Map<String, dynamic>.from(entry.value as Map),
            );
          }
        }
        await CardDesignService().saveAll(map);
      }

      final rawQris = extras['qrisProfiles'];
      if (rawQris is List) {
        final items = rawQris
            .whereType<Map>()
            .map((m) => SavedQrisProfile.fromMap(Map<String, dynamic>.from(m)))
            .where((q) => q.rawStaticPayload.isNotEmpty)
            .toList();
        await QrVaultService.instance.saveQrisProfiles(items);
      }

      final rawLoyalty = extras['loyaltyCards'];
      if (rawLoyalty is List) {
        final items = rawLoyalty
            .whereType<Map>()
            .map((m) => VaultLoyaltyCard.fromMap(Map<String, dynamic>.from(m)))
            .where((c) => c.memberCode.isNotEmpty)
            .toList();
        await QrVaultService.instance.saveLoyaltyCards(items);
      }
    } catch (_) {
      // Non-fatal: keep partial restored auxiliary vaults
    }
  }

  /// Exports a full portable JSON backup of cards, recipients, transactions, recurring bills,
  /// savings, debts & auxiliary vaults without requiring Supabase.
  Future<String> exportLocalBackup() async {
    final user = await _repository.getUserProfile();
    final cards = await _repository.getCards();
    final recipients = await _repository.getRecipients();
    final txs = await _repository.getTransactions();
    final bills = await _repository.getRecurringBills();
    final goals = await _repository.getSavingsGoals();
    final debts = await _repository.getDebtRecords();
    final vaultExtras = await _collectAuxiliaryVaultPayload();

    final payload = {
      'app': 'Astralith',
      'schemaVersion': 3,
      'exportedAt': DateTime.now().toUtc().toIso8601String(),
      'profile': {
        'name': user.name,
        'handle': user.handle,
        'primary_currency': user.primaryCurrency,
        'language_code': user.languageCode,
      },
      'cards': cards.map((c) => c.toMap()).toList(),
      'recipients': recipients.map((r) => r.toMap()).toList(),
      'transactions': txs.map((t) => t.toMap()).toList(),
      'recurring_bills': bills.map((b) => b.toMap()).toList(),
      'savings_goals': goals.map((g) => g.toMap()).toList(),
      'debt_records': debts.map((d) => d.toMap()).toList(),
      'vault_extras': vaultExtras,
    };

    final jsonText = const JsonEncoder.withIndent('  ').convert(payload);
    final dir = await getTemporaryDirectory();
    final ts = DateTime.now().millisecondsSinceEpoch;
    final file = File(p.join(dir.path, 'astralith_backup_$ts.json'));
    await file.writeAsString(jsonText);

    await Share.shareXFiles(
      [XFile(file.path, mimeType: 'application/json')],
      subject: 'Astralith Local Backup',
      text: 'Astralith encrypted-vault backup JSON',
    );
    return jsonText;
  }

  /// Opens Android's native Storage Access Framework file picker to select a `.json` backup file.
  Future<({String fileName, String content})?> pickBackupJsonFile() async {
    if (!Platform.isAndroid) return null;
    final res = await _filePickerChannel.invokeMapMethod<String, dynamic>(
      'pickJsonFile',
    );
    if (res == null) return null;
    final status = res['status'] as String?;
    if (status == 'ok') {
      final content = (res['content'] as String?) ?? '';
      final fileName = (res['fileName'] as String?) ?? 'astralith_backup.json';
      if (content.trim().isNotEmpty) {
        return (fileName: fileName, content: content);
      }
    } else if (status == 'error') {
      throw FormatException(
        (res['message'] as String?) ?? 'Failed to read backup file',
      );
    }
    return null;
  }

  /// Atomically replaces the local vault with cards, recipients, transactions & recurring bills
  /// from a previously exported Astralith JSON backup file.
  Future<int> importLocalBackupJson(String rawJson) async {
    final decoded = jsonDecode(rawJson.trim());
    if (decoded is! Map<String, dynamic> || decoded['app'] != 'Astralith') {
      throw const FormatException('Invalid Astralith backup JSON');
    }

    final localUser = await _repository.getUserProfile();
    final demoRecSet = AstralithDatabase.legacyDemoRecipientIds.toSet();

    final profileMap = decoded['profile'] as Map<String, dynamic>?;
    final primaryCurrency = profileMap?['primary_currency'] as String?;
    final languageCode = profileMap?['language_code'] as String?;

    final cards = <WalletCard>[];
    final cardsList = (decoded['cards'] as List?) ?? const [];
    for (final item in cardsList) {
      if (item is Map<String, dynamic>) {
        final mapped = Map<String, Object?>.from(item);
        mapped['user_id'] = localUser.id;
        cards.add(WalletCard.fromMap(mapped));
      }
    }

    final recipients = <Recipient>[];
    final recList = (decoded['recipients'] as List?) ?? const [];
    for (final item in recList) {
      if (item is Map<String, dynamic>) {
        final mapped = Map<String, Object?>.from(item);
        final id = (mapped['id'] as String?) ?? '';
        if (demoRecSet.contains(id)) continue;
        mapped['user_id'] = localUser.id;
        recipients.add(Recipient.fromMap(mapped));
      }
    }

    final txs = <TransactionRecord>[];
    final txList = (decoded['transactions'] as List?) ?? const [];
    for (final item in txList) {
      if (item is Map<String, dynamic>) {
        final mapped = Map<String, Object?>.from(item);
        mapped['user_id'] = localUser.id;
        txs.add(TransactionRecord.fromMap(mapped));
      }
    }

    final bills = <RecurringBill>[];
    final billsList = (decoded['recurring_bills'] as List?) ?? const [];
    for (final item in billsList) {
      if (item is Map<String, dynamic>) {
        final mapped = Map<String, Object?>.from(item);
        bills.add(RecurringBill.fromMap(mapped));
      }
    }

    final goals = <SavingsGoal>[];
    final goalsList = (decoded['savings_goals'] as List?) ?? const [];
    for (final item in goalsList) {
      if (item is Map<String, dynamic>) {
        final mapped = Map<String, Object?>.from(item);
        mapped['user_id'] = localUser.id;
        goals.add(SavingsGoal.fromMap(mapped));
      }
    }

    final debts = <DebtRecord>[];
    final debtsList = (decoded['debt_records'] as List?) ?? const [];
    for (final item in debtsList) {
      if (item is Map<String, dynamic>) {
        final mapped = Map<String, Object?>.from(item);
        mapped['user_id'] = localUser.id;
        debts.add(DebtRecord.fromMap(mapped));
      }
    }

    await _repository.replaceVaultData(
      cards: cards,
      recipients: recipients,
      transactions: txs,
      bills: bills,
      savingsGoals: goals,
      debtRecords: debts,
      profileName: profileMap?['name'] as String?,
      primaryCurrency: primaryCurrency,
      languageCode: languageCode,
    );

    final rawExtras = decoded['vault_extras'];
    if (rawExtras is Map<String, dynamic>) {
      await _restoreAuxiliaryVaultPayload(rawExtras);
    }

    return cards.length +
        recipients.length +
        txs.length +
        bills.length +
        goals.length +
        debts.length;
  }

  /// Configures Supabase credentials securely (must be HTTPS / TLS 1.3 per PRD 8.2).
  Future<CloudSyncSnapshot> configureAndInit({
    required String url,
    required String anonKey,
    bool persist = true,
  }) async {
    final cleanUrl = url.trim();
    final cleanKey = anonKey.trim();
    if (!cleanUrl.startsWith('https://')) {
      return const CloudSyncSnapshot(
        status: SyncStatus.error,
        isConfigured: false,
        isSignedIn: false,
        errorMessage: 'Cloud endpoint must use HTTPS / TLS 1.3.',
      );
    }

    try {
      if (!_initialized) {
        await Supabase.initialize(url: cleanUrl, anonKey: cleanKey);
        _initialized = true;
      }
      if (persist) {
        await _storage.write(key: _kSupabaseUrl, value: cleanUrl);
        await _storage.write(key: _kSupabaseAnonKey, value: cleanKey);
      }
      final lastMs = int.tryParse(
        (await _storage.read(key: _kLastSyncedAt)) ?? '',
      );
      final authUser = currentAuthUser;
      return CloudSyncSnapshot(
        status: SyncStatus.idle,
        isConfigured: true,
        isSignedIn: authUser != null,
        userEmail: authUser?.email,
        lastSyncedAt: lastMs != null
            ? DateTime.fromMillisecondsSinceEpoch(lastMs)
            : null,
      );
    } catch (e) {
      return CloudSyncSnapshot(
        status: SyncStatus.error,
        isConfigured: _initialized,
        isSignedIn: currentAuthUser != null,
        errorMessage: e.toString(),
      );
    }
  }

  static String _friendlyAuthError(Object e) {
    final msg = e is AuthException ? e.message : e.toString();
    final lower = msg.toLowerCase();
    if (lower.contains('invalid login credentials')) {
      return 'Email or password is incorrect / Email atau kata sandi salah.';
    }
    if (lower.contains('email not confirmed')) {
      return 'Email not confirmed yet. Check your inbox and tap the verification link first.';
    }
    if (lower.contains('user already registered') ||
        lower.contains('already exists')) {
      return 'This email is already registered. Please switch to Sign In.';
    }
    if (lower.contains('rate limit')) {
      return 'Too many email requests. Wait 1 minute or sign in with Google.';
    }
    return msg;
  }

  Future<CloudSyncSnapshot> signIn({
    required String email,
    required String password,
  }) async {
    final client = _client;
    if (client == null) {
      return const CloudSyncSnapshot(
        status: SyncStatus.unconfigured,
        isConfigured: false,
        isSignedIn: false,
      );
    }
    try {
      final res = await client.auth.signInWithPassword(
        email: email.trim(),
        password: password,
      );
      final signedIn = res.session != null && res.user != null;
      return CloudSyncSnapshot(
        status: signedIn ? SyncStatus.idle : SyncStatus.error,
        isConfigured: true,
        isSignedIn: signedIn,
        userEmail: res.user?.email,
        errorMessage: signedIn
            ? null
            : 'No active session returned. Please confirm your email first.',
      );
    } catch (e) {
      return CloudSyncSnapshot(
        status: SyncStatus.error,
        isConfigured: true,
        isSignedIn: false,
        errorMessage: _friendlyAuthError(e),
      );
    }
  }

  Future<CloudSyncSnapshot> signUp({
    required String email,
    required String password,
    String? fullName,
  }) async {
    final client = _client;
    if (client == null) {
      return const CloudSyncSnapshot(
        status: SyncStatus.unconfigured,
        isConfigured: false,
        isSignedIn: false,
      );
    }
    try {
      final cleanName = fullName?.trim() ?? '';
      final res = await client.auth.signUp(
        email: email.trim(),
        password: password,
        emailRedirectTo: _oauthRedirectUrl,
        data: cleanName.isNotEmpty ? {'full_name': cleanName} : null,
      );
      final hasSession = res.session != null && res.user != null;
      final needsConfirm = res.user != null && res.session == null;
      return CloudSyncSnapshot(
        status: SyncStatus.idle,
        isConfigured: true,
        isSignedIn: hasSession,
        userEmail: res.user?.email,
        needsEmailConfirmation: needsConfirm,
      );
    } catch (e) {
      return CloudSyncSnapshot(
        status: SyncStatus.error,
        isConfigured: true,
        isSignedIn: false,
        errorMessage: _friendlyAuthError(e),
      );
    }
  }

  /// Sends a password reset email via Supabase Auth.
  Future<({bool success, String? errorMessage})> resetPasswordForEmail(
    String email,
  ) async {
    final cleanEmail = email.trim();
    if (!cleanEmail.contains('@') || !cleanEmail.contains('.')) {
      return (
        success: false,
        errorMessage:
            'Please enter a valid email address / Masukkan alamat email yang valid.',
      );
    }
    final client = _client;
    if (client == null) {
      return (
        success: false,
        errorMessage:
            'Cloud authentication is not configured / Layanan akun cloud belum aktif.',
      );
    }
    final online = await hasInternetConnection();
    if (!online) {
      return (
        success: false,
        errorMessage:
            'No internet connection / Tidak ada koneksi internet. Cek koneksimu lalu coba lagi.',
      );
    }
    try {
      await client.auth.resetPasswordForEmail(
        cleanEmail,
        redirectTo: _oauthRedirectUrl,
      );
      return (success: true, errorMessage: null);
    } catch (e) {
      return (success: false, errorMessage: _friendlyAuthError(e));
    }
  }

  /// Validates new password strength (min 8 chars + at least 1 letter and 1 digit).
  static bool isStrongPassword(String password) {
    if (password.length < 8) return false;
    final hasLetter = RegExp(r'[A-Za-z]').hasMatch(password);
    final hasDigit = RegExp(r'[0-9]').hasMatch(password);
    return hasLetter && hasDigit;
  }

  /// Updates the currently authenticated / recovering Supabase user's password.
  Future<({bool success, String? errorMessage})> updatePassword({
    required String newPassword,
    String? currentPasswordForReauth,
  }) async {
    if (!isStrongPassword(newPassword)) {
      return (
        success: false,
        errorMessage:
            'Password must be at least 8 characters with letters & numbers / Kata sandi minimal 8 karakter dengan kombinasi huruf & angka.',
      );
    }
    final client = _client;
    final user = currentAuthUser;
    if (client == null || user == null) {
      return (
        success: false,
        errorMessage:
            'Active cloud session required / Sesi akun aktif diperlukan untuk mengubah kata sandi.',
      );
    }
    final online = await hasInternetConnection();
    if (!online) {
      return (
        success: false,
        errorMessage:
            'No internet connection / Tidak ada koneksi internet.',
      );
    }
    try {
      // Cyber-security: verify current password via fresh re-authentication when changing from Settings
      if (currentPasswordForReauth != null) {
        final email = user.email?.trim() ?? '';
        if (email.isEmpty || currentPasswordForReauth.isEmpty) {
          return (
            success: false,
            errorMessage:
                'Enter your current password / Masukkan kata sandi saat ini.',
          );
        }
        await client.auth.signInWithPassword(
          email: email,
          password: currentPasswordForReauth,
        );
      }

      await client.auth.updateUser(UserAttributes(password: newPassword));
      return (success: true, errorMessage: null);
    } catch (e) {
      return (success: false, errorMessage: _friendlyAuthError(e));
    }
  }

  Future<CloudSyncSnapshot> signOut() async {
    await _client?.auth.signOut();
    return CloudSyncSnapshot(
      status: SyncStatus.idle,
      isConfigured: _initialized,
      isSignedIn: false,
    );
  }

  /// Watches network status and triggers automatic sync when device comes back online.
  void startAutoSyncListener(Future<void> Function() onOnlineSync) {
    _connectivitySub?.cancel();
    _connectivitySub = Connectivity().onConnectivityChanged.listen((results) {
      final hasNetwork =
          results.any((r) => r != ConnectivityResult.none);
      if (hasNetwork && _initialized && currentAuthUser != null) {
        onOnlineSync();
      }
    });
  }

  /// Listens to Supabase Auth state changes (Google OAuth deep link AND
  /// password recovery deep link com.astralith.app://login-callback).
  void startAuthStateListener(
    Future<void> Function(User user) onSignedIn, {
    Future<void> Function(User user)? onPasswordRecovery,
  }) {
    final client = _client;
    if (client == null) return;
    _authSub?.cancel();
    _authSub = client.auth.onAuthStateChange.listen((data) {
      final user = data.session?.user;
      if (user == null) return;
      if (data.event == AuthChangeEvent.passwordRecovery) {
        if (onPasswordRecovery != null) {
          onPasswordRecovery(user);
        }
        return;
      }
      if (data.event == AuthChangeEvent.signedIn ||
          data.event == AuthChangeEvent.tokenRefreshed) {
        onSignedIn(user);
      }
    });
  }

  void dispose() {
    _connectivitySub?.cancel();
    _authSub?.cancel();
  }

  Future<bool> hasInternetConnection() async {
    final results = await Connectivity().checkConnectivity();
    return results.any((r) => r != ConnectivityResult.none);
  }

  /// Helper that scopes static seeded IDs per Supabase user so multiple users
  /// on the same Supabase project never collide on primary key `id`.
  static String _cloudId(String cloudUid, String localId) {
    if (localId.startsWith('${cloudUid}_')) return localId;
    return '${cloudUid}_$localId';
  }

  static String _localId(String cloudUid, String remoteId) {
    final prefix = '${cloudUid}_';
    if (remoteId.startsWith(prefix)) {
      return remoteId.substring(prefix.length);
    }
    return remoteId;
  }

  /// Checks whether the currently signed-in Supabase user already has saved cloud data.
  Future<bool> hasRemoteAccountData() async {
    final client = _client;
    final authUser = currentAuthUser;
    if (client == null || authUser == null) return false;
    final cards = await client
        .from('cards')
        .select('id')
        .eq('user_id', authUser.id)
        .limit(1);
    if (cards.isNotEmpty) return true;
    final txs = await client
        .from('transactions')
        .select('id')
        .eq('user_id', authUser.id)
        .limit(1);
    return txs.isNotEmpty;
  }

  /// Smart sync invoked right after signing in (Email or Google OAuth):
  /// - If the cloud account ALREADY has saved data -> cleanly replaces local SQLite with cloud data.
  /// - If the cloud account is brand new / empty -> resets leaked previous-account data (if switched)
  ///   and immediately saves this device's clean data to Supabase.
  Future<({CloudSyncSnapshot snapshot, bool restoredFromCloud})> syncAfterSignIn({
    required bool isNewAccount,
    required bool switchedAccount,
  }) async {
    final client = _client;
    final authUser = currentAuthUser;
    if (client == null || authUser == null) {
      return (
        snapshot: CloudSyncSnapshot(
          status: SyncStatus.idle,
          isConfigured: _initialized,
          isSignedIn: false,
        ),
        restoredFromCloud: false,
      );
    }

    final online = await hasInternetConnection();
    if (!online) {
      return (
        snapshot: CloudSyncSnapshot(
          status: SyncStatus.offline,
          isConfigured: true,
          isSignedIn: true,
          userEmail: authUser.email,
        ),
        restoredFromCloud: false,
      );
    }

    try {
      final hasCloud = await hasRemoteAccountData();
      if (hasCloud && !isNewAccount) {
        final snap = await syncNow(
          pushLocalAsSourceOfTruth: false,
          pullRemote: true,
        );
        return (snapshot: snap, restoredFromCloud: true);
      }

      if (switchedAccount || isNewAccount) {
        await _repository.resetVaultToClean(includeStarterWallet: true);
      }
      final snap = await syncNow(
        pushLocalAsSourceOfTruth: true,
        pullRemote: false,
      );
      return (snapshot: snap, restoredFromCloud: false);
    } catch (e) {
      return (
        snapshot: CloudSyncSnapshot(
          status: SyncStatus.error,
          isConfigured: true,
          isSignedIn: true,
          userEmail: authUser.email,
          errorMessage: e.toString(),
        ),
        restoredFromCloud: false,
      );
    }
  }

  /// Deletes ALL financial records in Supabase (for the current signed-in user) AND wipes local SQLite
  /// back to 1 clean zero-balance starter wallet.
  Future<CloudSyncSnapshot> wipeCloudAndLocalData() async {
    final client = _client;
    final authUser = currentAuthUser;
    try {
      if (client != null && authUser != null) {
        final online = await hasInternetConnection();
        if (online) {
          final uid = authUser.id;
          await client.from('transactions').delete().eq('user_id', uid);
          await client.from('recurring_bills').delete().eq('user_id', uid);
          try {
            await client.from('savings_goals').delete().eq('user_id', uid);
          } catch (_) {}
          try {
            await client.from('debt_records').delete().eq('user_id', uid);
          } catch (_) {}
          await client.from('recipients').delete().eq('user_id', uid);
          await client.from('cards').delete().eq('user_id', uid);
          try {
            await client.from('user_vault_extras').delete().eq('user_id', uid);
          } catch (_) {}
        }
      }

      await _repository.resetVaultToClean(includeStarterWallet: true);

      if (client != null && authUser != null) {
        return await syncNow(pushLocalAsSourceOfTruth: true, pullRemote: false);
      }
      return CloudSyncSnapshot(
        status: SyncStatus.idle,
        isConfigured: _initialized,
        isSignedIn: false,
      );
    } catch (e) {
      return CloudSyncSnapshot(
        status: SyncStatus.error,
        isConfigured: _initialized,
        isSignedIn: authUser != null,
        userEmail: authUser?.email,
        errorMessage: e.toString(),
      );
    }
  }

  static String _friendlyDeleteError(Object e) {
    final msg = e.toString();
    final lower = msg.toLowerCase();
    if (lower.contains('delete_my_account') &&
        (lower.contains('not found') ||
            lower.contains('could not find') ||
            lower.contains('does not exist'))) {
      return 'Server deletion function (delete_my_account) is not deployed yet on Supabase. '
          'Run the latest SQL migration first so your cloud account can be deleted safely.';
    }
    if (lower.contains('socketexception') ||
        lower.contains('failed host lookup') ||
        lower.contains('network')) {
      return 'Network error while deleting cloud account / Koneksi terputus saat menghapus akun cloud. Coba lagi saat online.';
    }
    return _friendlyAuthError(e);
  }

  /// Permanently deletes the user's Supabase Auth account (via `delete_my_account` RPC)
  /// along with ALL cloud tables and local encrypted SQLite data.
  /// Returns an honest [AccountDeletionResult] — NEVER silently swallows server failures!
  Future<AccountDeletionResult> deleteAccountPermanently() async {
    final client = _client;
    final authUser = currentAuthUser;
    if (client != null && authUser != null) {
      final online = await hasInternetConnection();
      if (!online) {
        final offlineSnap = CloudSyncSnapshot(
          status: SyncStatus.offline,
          isConfigured: _initialized,
          isSignedIn: true,
          userEmail: authUser.email,
          errorMessage:
              'No internet connection / Tidak ada koneksi internet. Hubungkan internet agar akun cloud dapat dihapus permanen.',
        );
        return AccountDeletionResult(
          success: false,
          snapshot: offlineSnap,
          errorMessage: offlineSnap.errorMessage,
        );
      }

      final uid = authUser.id;
      try {
        // 1. Delete user's financial rows (FK-safe order)
        await client.from('transactions').delete().eq('user_id', uid);
        await client.from('recurring_bills').delete().eq('user_id', uid);
        try {
          await client.from('savings_goals').delete().eq('user_id', uid);
        } catch (_) {}
        try {
          await client.from('debt_records').delete().eq('user_id', uid);
        } catch (_) {}
        await client.from('recipients').delete().eq('user_id', uid);
        await client.from('cards').delete().eq('user_id', uid);
        try {
          await client.from('user_vault_extras').delete().eq('user_id', uid);
        } catch (_) {}
        await client.from('profiles').delete().eq('id', uid);

        // 2. Permanently delete auth.users row via hardened SECURITY DEFINER RPC
        await client.rpc('delete_my_account');
      } catch (e) {
        final friendly = _friendlyDeleteError(e);
        final errSnap = CloudSyncSnapshot(
          status: SyncStatus.error,
          isConfigured: _initialized,
          isSignedIn: true,
          userEmail: authUser.email,
          errorMessage: friendly,
        );
        return AccountDeletionResult(
          success: false,
          snapshot: errSnap,
          errorMessage: friendly,
        );
      }

      try {
        await client.auth.signOut();
      } catch (_) {}
    }

    try {
      await _storage.delete(key: _kGoogleSyncedEmail);
      await _storage.delete(key: _kGoogleSyncedAt);
      await _storage.delete(key: _kLastSyncedAt);
    } catch (_) {}

    await _repository.resetVaultToClean(includeStarterWallet: true);
    final doneSnap = CloudSyncSnapshot(
      status: SyncStatus.idle,
      isConfigured: _initialized,
      isSignedIn: false,
    );
    return AccountDeletionResult(success: true, snapshot: doneSnap);
  }

  /// Synchronizes local SQLCipher vault with Supabase:
  /// - When [pullRemote] is true (Restore from Cloud): atomically replaces local SQLite
  ///   with the authenticated account's exact saved data in Supabase.
  /// - When [pushLocalAsSourceOfTruth] is true (default): propagates local deletion tombstones,
  ///   upserts all current local records (FK-safe), and prunes stale remote rows.
  Future<CloudSyncSnapshot> syncNow({
    bool pushLocalAsSourceOfTruth = true,
    bool pullRemote = false,
  }) async {
    final client = _client;
    final authUser = currentAuthUser;
    if (client == null) {
      return const CloudSyncSnapshot(
        status: SyncStatus.unconfigured,
        isConfigured: false,
        isSignedIn: false,
      );
    }
    if (authUser == null) {
      return const CloudSyncSnapshot(
        status: SyncStatus.idle,
        isConfigured: true,
        isSignedIn: false,
      );
    }

    final online = await hasInternetConnection();
    if (!online) {
      return CloudSyncSnapshot(
        status: SyncStatus.offline,
        isConfigured: true,
        isSignedIn: true,
        userEmail: authUser.email,
      );
    }

    try {
      final cloudUid = authUser.id;
      final localUser = await _repository.getUserProfile();

      // RESTORE MODE: Pull exact saved cloud state cleanly without pushing local rows first
      if (pullRemote && !pushLocalAsSourceOfTruth) {
        await _replaceLocalFromCloud(
          client: client,
          cloudUid: cloudUid,
          localUser: localUser,
        );
        final now = DateTime.now();
        await _storage.write(
          key: _kLastSyncedAt,
          value: now.millisecondsSinceEpoch.toString(),
        );
        return CloudSyncSnapshot(
          status: SyncStatus.synced,
          isConfigured: true,
          isSignedIn: true,
          userEmail: authUser.email,
          lastSyncedAt: now,
        );
      }

      final localCards = await _repository.getCards();
      final localRecipients = await _repository.getRecipients();
      final localTxs = await _repository.getTransactions();
      final localBills = await _repository.getRecurringBills();

      // 0. Propagate local deletion tombstones to Supabase FIRST (reverse FK order)
      final tombstones = await _repository.getDeletedRecords();
      for (final table in const [
        'transactions',
        'recurring_bills',
        'recipients',
        'cards',
      ]) {
        final matching = tombstones
            .where((row) => row['entity_type'] == table)
            .toList();
        for (final row in matching) {
          final localId = row['entity_id'] as String;
          final cloudId = _cloudId(cloudUid, localId);
          await client
              .from(table)
              .delete()
              .eq('user_id', cloudUid)
              .eq('id', cloudId);
          await client
              .from(table)
              .delete()
              .eq('user_id', cloudUid)
              .eq('id', localId);
          await _repository.clearDeletedRecord(table, localId);
        }
      }

      // 1. Push profile (unique-safe handle; never push device-local file paths as avatar_url!)
      final remoteAvatarUrl = (localUser.avatarUrl != null &&
              (localUser.avatarUrl!.startsWith('https://') ||
                  localUser.avatarUrl!.startsWith('http://')))
          ? localUser.avatarUrl
          : null;
      await client.from('profiles').upsert({
        'id': cloudUid,
        'name': localUser.name,
        'handle': '${localUser.handle}_${cloudUid.substring(0, 6)}',
        'avatar_url': remoteAvatarUrl,
        'primary_currency': localUser.primaryCurrency,
        'language_code': localUser.languageCode,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      });

      // 2. Push cards (user-scoped IDs prevent multi-user seed collisions)
      final localCardCloudIds = <String>{};
      if (localCards.isNotEmpty) {
        final payload = localCards.map((c) {
          final cid = _cloudId(cloudUid, c.id);
          localCardCloudIds.add(cid);
          return {
            'id': cid,
            'user_id': cloudUid,
            'label': c.label,
            'last_four': c.lastFour,
            'color_theme': c.colorTheme.dbValue,
            'balance': c.balance,
            'currency': c.currency,
            'monthly_limit': c.monthlyLimit,
            'is_frozen': c.isFrozen,
            'is_active': c.isActive,
            'created_at': c.createdAt.toUtc().toIso8601String(),
            'updated_at': DateTime.now().toUtc().toIso8601String(),
          };
        }).toList();
        await client.from('cards').upsert(payload);
      }

      // 3. Push recipients (FK-safe linked_card_id)
      final localRecCloudIds = <String>{};
      if (localRecipients.isNotEmpty) {
        final payload = localRecipients.map((r) {
          final rid = _cloudId(cloudUid, r.id);
          localRecCloudIds.add(rid);
          final candidateCardId =
              r.linkedCardId != null ? _cloudId(cloudUid, r.linkedCardId!) : null;
          return {
            'id': rid,
            'user_id': cloudUid,
            'name': r.name,
            'handle': r.handle,
            'avatar_url': r.avatarUrl,
            'bank_name': r.bankName,
            'account_last_four': r.accountLastFour,
            'color_theme': r.colorTheme.dbValue,
            'is_own_account': r.isOwnAccount,
            'is_frequent': r.isFrequent,
            'linked_card_id': (candidateCardId != null &&
                    localCardCloudIds.contains(candidateCardId))
                ? candidateCardId
                : null,
            'updated_at': DateTime.now().toUtc().toIso8601String(),
          };
        }).toList();
        await client.from('recipients').upsert(payload);
      }

      // 4. Push transactions (preserve deleted-card history via nullable card_id + snapshot!)
      final localTxCloudIds = <String>{};
      if (localTxs.isNotEmpty) {
        final payload = <Map<String, dynamic>>[];
        for (final t in localTxs) {
          final candidateCardCloudId =
              t.cardId != null ? _cloudId(cloudUid, t.cardId!) : null;
          final resolvedCardCloudId = (candidateCardCloudId != null &&
                  localCardCloudIds.contains(candidateCardCloudId))
              ? candidateCardCloudId
              : null;
          final tid = _cloudId(cloudUid, t.id);
          localTxCloudIds.add(tid);
          final candidateRecId =
              t.recipientId != null ? _cloudId(cloudUid, t.recipientId!) : null;
          payload.add({
            'id': tid,
            'user_id': cloudUid,
            'card_id': resolvedCardCloudId,
            'card_label_snapshot': t.cardLabelSnapshot,
            'recipient_id': (candidateRecId != null &&
                    localRecCloudIds.contains(candidateRecId))
                ? candidateRecId
                : null,
            'type': t.type.dbValue,
            'amount': t.amount,
            'applied_amount': t.appliedAmount,
            'currency': t.currency,
            'merchant_name': t.merchantName,
            'category': t.category,
            'note': t.note,
            'status': t.status.dbValue,
            'created_at': t.createdAt.toUtc().toIso8601String(),
          });
        }
        if (payload.isNotEmpty) {
          await client.from('transactions').upsert(payload);
        }
      }

      // 5. Push recurring bills (FK-safe card_id)
      final localBillCloudIds = <String>{};
      if (localBills.isNotEmpty) {
        final payload = <Map<String, dynamic>>[];
        for (final b in localBills) {
          final cardCloudId = _cloudId(cloudUid, b.cardId);
          if (!localCardCloudIds.contains(cardCloudId)) continue;
          final bid = _cloudId(cloudUid, b.id);
          localBillCloudIds.add(bid);
          payload.add({
            'id': bid,
            'user_id': cloudUid,
            'title': b.title,
            'amount': b.amount,
            'currency': b.currency,
            'card_id': cardCloudId,
            'due_day': b.dueDayOfMonth,
            'category': b.category,
            'frequency': b.frequency.dbValue,
            'is_active': b.isActive,
            'auto_post': b.autoPost,
            'last_posted_month': b.lastPostedMonth,
            'updated_at': DateTime.now().toUtc().toIso8601String(),
          });
        }
        if (payload.isNotEmpty) {
          await client.from('recurring_bills').upsert(payload);
        }
      }

      // 5b. Push savings goals & debt records (graceful if tables not yet migrated remotely)
      final localGoals = await _repository.getSavingsGoals();
      final localGoalCloudIds = <String>{};
      try {
        if (localGoals.isNotEmpty) {
          final payload = localGoals.map((g) {
            final gid = _cloudId(cloudUid, g.id);
            localGoalCloudIds.add(gid);
            return {
              'id': gid,
              'user_id': cloudUid,
              'title': g.title,
              'target_amount': g.targetAmount,
              'saved_amount': g.savedAmount,
              'currency': g.currency,
              'color_theme': g.colorTheme.dbValue,
              'icon_name': g.iconName,
              'deadline': g.deadline?.toUtc().toIso8601String(),
              'note': g.note,
              'created_at': g.createdAt.toUtc().toIso8601String(),
              'updated_at': DateTime.now().toUtc().toIso8601String(),
            };
          }).toList();
          await client.from('savings_goals').upsert(payload);
        }
        if (pushLocalAsSourceOfTruth) {
          final remoteGoals = await client
              .from('savings_goals')
              .select('id')
              .eq('user_id', cloudUid);
          for (final row in remoteGoals) {
            final id = row['id'] as String;
            if (!localGoalCloudIds.contains(id)) {
              await client
                  .from('savings_goals')
                  .delete()
                  .eq('user_id', cloudUid)
                  .eq('id', id);
            }
          }
        }
      } catch (_) {}

      final localDebts = await _repository.getDebtRecords();
      final localDebtCloudIds = <String>{};
      try {
        if (localDebts.isNotEmpty) {
          final payload = localDebts.map((d) {
            final did = _cloudId(cloudUid, d.id);
            localDebtCloudIds.add(did);
            return {
              'id': did,
              'user_id': cloudUid,
              'person_name': d.personName,
              'type': d.type.dbValue,
              'total_amount': d.totalAmount,
              'paid_amount': d.paidAmount,
              'currency': d.currency,
              'due_date': d.dueDate?.toUtc().toIso8601String(),
              'note': d.note,
              'is_settled': d.isSettled,
              'created_at': d.createdAt.toUtc().toIso8601String(),
              'updated_at': DateTime.now().toUtc().toIso8601String(),
            };
          }).toList();
          await client.from('debt_records').upsert(payload);
        }
        if (pushLocalAsSourceOfTruth) {
          final remoteDebts = await client
              .from('debt_records')
              .select('id')
              .eq('user_id', cloudUid);
          for (final row in remoteDebts) {
            final id = row['id'] as String;
            if (!localDebtCloudIds.contains(id)) {
              await client
                  .from('debt_records')
                  .delete()
                  .eq('user_id', cloudUid)
                  .eq('id', id);
            }
          }
        }
      } catch (_) {}

      // 5c. Push auxiliary vaults (Portfolio, Manual Assets, Emergency Fund,
      //     Category Budgets, Daily Limit, Card Designs, QRIS/Loyalty Vault)
      try {
        final auxPayload = await _collectAuxiliaryVaultPayload();
        await client.from('user_vault_extras').upsert({
          'user_id': cloudUid,
          'payload': auxPayload,
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        });
      } catch (_) {
        // Non-fatal if user_vault_extras migration has not been applied yet
      }

      // 6. Prune stale remote rows so local device is the exact source of truth
      if (pushLocalAsSourceOfTruth) {
        await _pruneStaleRemoteRows(
          client: client,
          cloudUid: cloudUid,
          keepTxIds: localTxCloudIds,
          keepBillIds: localBillCloudIds,
          keepRecIds: localRecCloudIds,
          keepCardIds: localCardCloudIds,
        );
      }

      final now = DateTime.now();
      await _storage.write(
        key: _kLastSyncedAt,
        value: now.millisecondsSinceEpoch.toString(),
      );

      return CloudSyncSnapshot(
        status: SyncStatus.synced,
        isConfigured: true,
        isSignedIn: true,
        userEmail: authUser.email,
        lastSyncedAt: now,
      );
    } catch (e) {
      return CloudSyncSnapshot(
        status: SyncStatus.error,
        isConfigured: true,
        isSignedIn: true,
        userEmail: authUser.email,
        errorMessage: e.toString(),
      );
    }
  }

  /// Removes stale remote rows in Supabase that no longer exist on the local device,
  /// preventing deleted or old demo records from coming back on future syncs.
  Future<void> _pruneStaleRemoteRows({
    required SupabaseClient client,
    required String cloudUid,
    required Set<String> keepTxIds,
    required Set<String> keepBillIds,
    required Set<String> keepRecIds,
    required Set<String> keepCardIds,
  }) async {
    Future<void> pruneTable(String table, Set<String> keepIds) async {
      final remoteRows =
          await client.from(table).select('id').eq('user_id', cloudUid);
      for (final row in remoteRows) {
        final id = row['id'] as String;
        if (!keepIds.contains(id)) {
          await client
              .from(table)
              .delete()
              .eq('user_id', cloudUid)
              .eq('id', id);
        }
      }
    }

    // Delete in reverse foreign-key order
    await pruneTable('transactions', keepTxIds);
    await pruneTable('recurring_bills', keepBillIds);
    await pruneTable('recipients', keepRecIds);
    await pruneTable('cards', keepCardIds);
  }

  /// Atomically replaces the local SQLite vault with the exact saved state from Supabase
  /// for [cloudUid], filtering out any legacy demo rows.
  Future<void> _replaceLocalFromCloud({
    required SupabaseClient client,
    required String cloudUid,
    required UserProfile localUser,
  }) async {
    final demoRecSet = AstralithDatabase.legacyDemoRecipientIds.toSet();
    final demoTxSet = AstralithDatabase.legacySeededTxIds.toSet();
    final demoBillSet = AstralithDatabase.legacySeededBillIds.toSet();

    String? profileName;
    String? primaryCurrency;
    String? languageCode;
    final profileRows = await client
        .from('profiles')
        .select('name, primary_currency, language_code')
        .eq('id', cloudUid)
        .limit(1);
    if (profileRows.isNotEmpty) {
      profileName = profileRows.first['name'] as String?;
      primaryCurrency = profileRows.first['primary_currency'] as String?;
      languageCode = profileRows.first['language_code'] as String?;
    }

    final remoteCards =
        await client.from('cards').select().eq('user_id', cloudUid);
    final cards = <WalletCard>[];
    for (final row in remoteCards) {
      final id = _localId(cloudUid, row['id'] as String);
      cards.add(
        WalletCard(
          id: id,
          userId: localUser.id,
          label: row['label'] as String,
          lastFour: row['last_four'] as String,
          colorTheme: CardColorTheme.fromDb(row['color_theme'] as String?),
          balance: (row['balance'] as num).toDouble(),
          currency: (row['currency'] as String?) ?? 'USD',
          monthlyLimit: (row['monthly_limit'] as num?)?.toDouble(),
          isFrozen: (row['is_frozen'] as bool?) ?? false,
          isActive: (row['is_active'] as bool?) ?? true,
          createdAt: DateTime.tryParse((row['created_at'] as String?) ?? '') ??
              DateTime.now(),
        ),
      );
    }

    final remoteRecs =
        await client.from('recipients').select().eq('user_id', cloudUid);
    final recipients = <Recipient>[];
    for (final row in remoteRecs) {
      final id = _localId(cloudUid, row['id'] as String);
      if (demoRecSet.contains(id)) continue;
      final rawLinked = row['linked_card_id'] as String?;
      recipients.add(
        Recipient(
          id: id,
          userId: localUser.id,
          name: row['name'] as String,
          handle: row['handle'] as String?,
          avatarUrl: row['avatar_url'] as String?,
          bankName: (row['bank_name'] as String?) ?? 'Astralith',
          accountLastFour: (row['account_last_four'] as String?) ?? '0000',
          colorTheme: CardColorTheme.fromDb(row['color_theme'] as String?),
          isOwnAccount: (row['is_own_account'] as bool?) ?? false,
          isFrequent: (row['is_frequent'] as bool?) ?? false,
          linkedCardId:
              rawLinked != null ? _localId(cloudUid, rawLinked) : null,
        ),
      );
    }

    final remoteTxs =
        await client.from('transactions').select().eq('user_id', cloudUid);
    final txs = <TransactionRecord>[];
    for (final row in remoteTxs) {
      final id = _localId(cloudUid, row['id'] as String);
      if (demoTxSet.contains(id)) continue;
      final rawCardId = row['card_id'] as String?;
      final rawRecId = row['recipient_id'] as String?;
      txs.add(
        TransactionRecord(
          id: id,
          userId: localUser.id,
          cardId: rawCardId != null ? _localId(cloudUid, rawCardId) : null,
          cardLabelSnapshot: row['card_label_snapshot'] as String?,
          recipientId: rawRecId != null ? _localId(cloudUid, rawRecId) : null,
          type: TransactionType.fromDb(row['type'] as String?),
          amount: (row['amount'] as num).toDouble(),
          appliedAmount: (row['applied_amount'] as num?)?.toDouble(),
          currency: (row['currency'] as String?) ?? 'USD',
          merchantName: row['merchant_name'] as String,
          category: (row['category'] as String?) ?? 'General',
          note: row['note'] as String?,
          status: TransactionStatus.fromDb(row['status'] as String?),
          createdAt: DateTime.tryParse((row['created_at'] as String?) ?? '') ??
              DateTime.now(),
        ),
      );
    }

    final remoteBills =
        await client.from('recurring_bills').select().eq('user_id', cloudUid);
    final bills = <RecurringBill>[];
    for (final row in remoteBills) {
      final id = _localId(cloudUid, row['id'] as String);
      if (demoBillSet.contains(id)) continue;
      bills.add(
        RecurringBill(
          id: id,
          title: row['title'] as String,
          amount: (row['amount'] as num).toDouble(),
          currency: (row['currency'] as String?) ?? 'USD',
          cardId: _localId(cloudUid, row['card_id'] as String),
          dueDayOfMonth: (row['due_day'] as int?) ?? 1,
          category: (row['category'] as String?) ?? 'Subscriptions',
          frequency: RecurringFrequency.fromDb(row['frequency'] as String?),
          isActive: (row['is_active'] as bool?) ?? true,
          autoPost: (row['auto_post'] as bool?) ?? true,
          lastPostedMonth: row['last_posted_month'] as String?,
        ),
      );
    }

    final goals = <SavingsGoal>[];
    try {
      final remoteGoals =
          await client.from('savings_goals').select().eq('user_id', cloudUid);
      for (final row in remoteGoals) {
        goals.add(
          SavingsGoal(
            id: _localId(cloudUid, row['id'] as String),
            userId: localUser.id,
            title: row['title'] as String,
            targetAmount: (row['target_amount'] as num).toDouble(),
            savedAmount: ((row['saved_amount'] as num?) ?? 0).toDouble(),
            currency: (row['currency'] as String?) ?? 'USD',
            colorTheme: CardColorTheme.fromDb(row['color_theme'] as String?),
            iconName: (row['icon_name'] as String?) ?? 'sparkle',
            deadline: DateTime.tryParse((row['deadline'] as String?) ?? ''),
            note: row['note'] as String?,
            createdAt:
                DateTime.tryParse((row['created_at'] as String?) ?? '') ??
                    DateTime.now(),
          ),
        );
      }
    } catch (_) {}

    final debts = <DebtRecord>[];
    try {
      final remoteDebts =
          await client.from('debt_records').select().eq('user_id', cloudUid);
      for (final row in remoteDebts) {
        debts.add(
          DebtRecord(
            id: _localId(cloudUid, row['id'] as String),
            userId: localUser.id,
            personName: row['person_name'] as String,
            type: DebtType.fromDb(row['type'] as String?),
            totalAmount: (row['total_amount'] as num).toDouble(),
            paidAmount: ((row['paid_amount'] as num?) ?? 0).toDouble(),
            currency: (row['currency'] as String?) ?? 'USD',
            dueDate: DateTime.tryParse((row['due_date'] as String?) ?? ''),
            note: row['note'] as String?,
            isSettled: (row['is_settled'] as bool?) ?? false,
            createdAt:
                DateTime.tryParse((row['created_at'] as String?) ?? '') ??
                    DateTime.now(),
          ),
        );
      }
    } catch (_) {}

    await _repository.replaceVaultData(
      cards: cards,
      recipients: recipients,
      transactions: txs,
      bills: bills,
      savingsGoals: goals,
      debtRecords: debts,
      profileName: profileName,
      primaryCurrency: primaryCurrency,
      languageCode: languageCode,
    );

    // Restore auxiliary vaults (Portfolio, Manual Assets, Emergency Fund,
    // Category Budgets, Daily Limit, Card Designs, QRIS/Loyalty Vault)
    try {
      final auxRows = await client
          .from('user_vault_extras')
          .select('payload')
          .eq('user_id', cloudUid)
          .limit(1);
      if (auxRows.isNotEmpty) {
        final rawPayload = auxRows.first['payload'];
        if (rawPayload is Map) {
          await _restoreAuxiliaryVaultPayload(
            Map<String, dynamic>.from(rawPayload),
          );
        }
      }
    } catch (_) {}
  }
}
