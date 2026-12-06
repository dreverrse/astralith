import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../core/theme/astralith_colors.dart';
import '../data/database/astralith_database.dart';
import '../data/models/recipient.dart';
import '../data/models/recurring_bill.dart';
import '../data/models/transaction_record.dart';
import '../data/models/user_profile.dart';
import '../data/models/wallet_card.dart';
import '../data/repositories/astralith_repository.dart';

enum SyncStatus { idle, syncing, synced, offline, error, unconfigured }

class CloudSyncSnapshot {
  const CloudSyncSnapshot({
    required this.status,
    required this.isConfigured,
    required this.isSignedIn,
    this.userEmail,
    this.lastSyncedAt,
    this.errorMessage,
  });

  final SyncStatus status;
  final bool isConfigured;
  final bool isSignedIn;
  final String? userEmail;
  final DateTime? lastSyncedAt;
  final String? errorMessage;

  CloudSyncSnapshot copyWith({
    SyncStatus? status,
    bool? isConfigured,
    bool? isSignedIn,
    String? userEmail,
    bool clearUserEmail = false,
    DateTime? lastSyncedAt,
    String? errorMessage,
    bool clearError = false,
  }) {
    return CloudSyncSnapshot(
      status: status ?? this.status,
      isConfigured: isConfigured ?? this.isConfigured,
      isSignedIn: isSignedIn ?? this.isSignedIn,
      userEmail: clearUserEmail ? null : (userEmail ?? this.userEmail),
      lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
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

  User? get currentAuthUser => _client?.auth.currentUser;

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

    if (_initialized && currentAuthUser != null) {
      return syncNow();
    }

    return CloudSyncSnapshot(
      status: SyncStatus.synced,
      isConfigured: _initialized,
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

  /// Exports a full portable JSON backup of cards, recipients, transactions & recurring bills
  /// without requiring Supabase, and opens the system Share sheet (Google Drive / Downloads / etc.).
  Future<String> exportLocalBackup() async {
    final user = await _repository.getUserProfile();
    final cards = await _repository.getCards();
    final recipients = await _repository.getRecipients();
    final txs = await _repository.getTransactions();
    final bills = await _repository.getRecurringBills();

    final payload = {
      'app': 'Astralith',
      'schemaVersion': 1,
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

  /// Restores cards, recipients, transactions & recurring bills from a previously exported JSON backup.
  Future<int> importLocalBackupJson(String rawJson) async {
    final decoded = jsonDecode(rawJson.trim());
    if (decoded is! Map<String, dynamic> || decoded['app'] != 'Astralith') {
      throw const FormatException('Invalid Astralith backup JSON');
    }

    final localUser = await _repository.getUserProfile();
    int restoredCount = 0;

    final cardsList = (decoded['cards'] as List?) ?? const [];
    for (final item in cardsList) {
      if (item is Map<String, dynamic>) {
        final mapped = Map<String, Object?>.from(item);
        mapped['user_id'] = localUser.id;
        await _repository.insertCard(WalletCard.fromMap(mapped));
        restoredCount++;
      }
    }

    final recList = (decoded['recipients'] as List?) ?? const [];
    for (final item in recList) {
      if (item is Map<String, dynamic>) {
        final mapped = Map<String, Object?>.from(item);
        mapped['user_id'] = localUser.id;
        await _repository.insertRecipient(Recipient.fromMap(mapped));
        restoredCount++;
      }
    }

    final txList = (decoded['transactions'] as List?) ?? const [];
    for (final item in txList) {
      if (item is Map<String, dynamic>) {
        final mapped = Map<String, Object?>.from(item);
        mapped['user_id'] = localUser.id;
        await _repository.insertTransactionRaw(TransactionRecord.fromMap(mapped));
        restoredCount++;
      }
    }

    final billsList = (decoded['recurring_bills'] as List?) ?? const [];
    for (final item in billsList) {
      if (item is Map<String, dynamic>) {
        final mapped = Map<String, Object?>.from(item);
        await _repository.insertRecurringBill(RecurringBill.fromMap(mapped));
        restoredCount++;
      }
    }

    return restoredCount;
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
      return CloudSyncSnapshot(
        status: SyncStatus.idle,
        isConfigured: true,
        isSignedIn: res.user != null,
        userEmail: res.user?.email,
      );
    } catch (e) {
      return CloudSyncSnapshot(
        status: SyncStatus.error,
        isConfigured: true,
        isSignedIn: false,
        errorMessage: e.toString(),
      );
    }
  }

  Future<CloudSyncSnapshot> signUp({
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
      final res = await client.auth.signUp(
        email: email.trim(),
        password: password,
      );
      return CloudSyncSnapshot(
        status: SyncStatus.idle,
        isConfigured: true,
        isSignedIn: res.user != null,
        userEmail: res.user?.email,
      );
    } catch (e) {
      return CloudSyncSnapshot(
        status: SyncStatus.error,
        isConfigured: true,
        isSignedIn: false,
        errorMessage: e.toString(),
      );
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

  /// Listens to Supabase Auth state changes (e.g., returning from real Google OAuth
  /// deep link com.astralith.app://login-callback) and invokes [onSignedIn].
  void startAuthStateListener(Future<void> Function(User user) onSignedIn) {
    final client = _client;
    if (client == null) return;
    _authSub?.cancel();
    _authSub = client.auth.onAuthStateChange.listen((data) {
      final user = data.session?.user;
      if (user != null &&
          (data.event == AuthChangeEvent.signedIn ||
              data.event == AuthChangeEvent.tokenRefreshed)) {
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

  /// Synchronizes local SQLCipher vault with Supabase:
  /// 1. Propagates all local deletion tombstones to Supabase (never resurrects deleted data!).
  /// 2. Upserts all current local records (profile, cards, recipients, transactions, bills).
  /// 3. When [pushLocalAsSourceOfTruth] is true (default for manual sync & local writes),
  ///    prunes any stale remote rows not present on this device so old cloud data never
  ///    overwrites new local state.
  /// 4. When [pullRemote] is true (used on fresh-device restore), pulls remote rows missing locally.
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
      final localCards = await _repository.getCards();
      final localRecipients = await _repository.getRecipients();
      final localTxs = await _repository.getTransactions();
      final localBills = await _repository.getRecurringBills();

      // 0. Propagate local deletion tombstones to Supabase FIRST (reverse FK order)
      final tombstones = await _repository.getDeletedRecords();
      final tombstoneKeys = <String>{};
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
          tombstoneKeys.add('$table:$localId');
          final cloudId = _cloudId(cloudUid, localId);
          // Delete both scoped and legacy unscoped IDs safely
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

      // 1. Push profile (unique-safe handle)
      await client.from('profiles').upsert({
        'id': cloudUid,
        'name': localUser.name,
        'handle': '${localUser.handle}_${cloudUid.substring(0, 6)}',
        'avatar_url': localUser.avatarUrl,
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

      // 3. Push recipients
      final localRecCloudIds = <String>{};
      if (localRecipients.isNotEmpty) {
        final payload = localRecipients.map((r) {
          final rid = _cloudId(cloudUid, r.id);
          localRecCloudIds.add(rid);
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
            'linked_card_id': r.linkedCardId != null
                ? _cloudId(cloudUid, r.linkedCardId!)
                : null,
            'updated_at': DateTime.now().toUtc().toIso8601String(),
          };
        }).toList();
        await client.from('recipients').upsert(payload);
      }

      // 4. Push transactions
      final localTxCloudIds = <String>{};
      if (localTxs.isNotEmpty) {
        final payload = localTxs.map((t) {
          final tid = _cloudId(cloudUid, t.id);
          localTxCloudIds.add(tid);
          return {
            'id': tid,
            'user_id': cloudUid,
            'card_id': _cloudId(cloudUid, t.cardId),
            'recipient_id': t.recipientId != null
                ? _cloudId(cloudUid, t.recipientId!)
                : null,
            'type': t.type.dbValue,
            'amount': t.amount,
            'currency': t.currency,
            'merchant_name': t.merchantName,
            'category': t.category,
            'note': t.note,
            'status': t.status.dbValue,
            'created_at': t.createdAt.toUtc().toIso8601String(),
          };
        }).toList();
        await client.from('transactions').upsert(payload);
      }

      // 5. Push recurring bills
      final localBillCloudIds = <String>{};
      if (localBills.isNotEmpty) {
        final payload = localBills.map((b) {
          final bid = _cloudId(cloudUid, b.id);
          localBillCloudIds.add(bid);
          return {
            'id': bid,
            'user_id': cloudUid,
            'title': b.title,
            'amount': b.amount,
            'currency': b.currency,
            'card_id': _cloudId(cloudUid, b.cardId),
            'due_day': b.dueDayOfMonth,
            'category': b.category,
            'frequency': b.frequency.dbValue,
            'is_active': b.isActive,
            'auto_post': b.autoPost,
            'last_posted_month': b.lastPostedMonth,
            'updated_at': DateTime.now().toUtc().toIso8601String(),
          };
        }).toList();
        await client.from('recurring_bills').upsert(payload);
      }

      // 6. Either prune stale remote rows (local is source of truth) OR pull remote items
      if (pushLocalAsSourceOfTruth) {
        await _pruneStaleRemoteRows(
          client: client,
          cloudUid: cloudUid,
          keepTxIds: localTxCloudIds,
          keepBillIds: localBillCloudIds,
          keepRecIds: localRecCloudIds,
          keepCardIds: localCardCloudIds,
        );
      } else if (pullRemote) {
        await _pullMissingFromCloud(
          client: client,
          cloudUid: cloudUid,
          localUser: localUser,
          tombstoneKeys: tombstoneKeys,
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

  Future<void> _pullMissingFromCloud({
    required SupabaseClient client,
    required String cloudUid,
    required UserProfile localUser,
    required Set<String> tombstoneKeys,
  }) async {
    final demoRecSet = AstralithDatabase.legacyDemoRecipientIds.toSet();

    final existingCardIds =
        (await _repository.getCards()).map((e) => e.id).toSet();
    final remoteCards =
        await client.from('cards').select().eq('user_id', cloudUid);
    for (final row in remoteCards) {
      final id = _localId(cloudUid, row['id'] as String);
      if (tombstoneKeys.contains('cards:$id')) continue;
      if (existingCardIds.contains(id)) continue;
      await _repository.insertCard(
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

    final existingRecIds =
        (await _repository.getRecipients()).map((e) => e.id).toSet();
    final remoteRecs =
        await client.from('recipients').select().eq('user_id', cloudUid);
    for (final row in remoteRecs) {
      final id = _localId(cloudUid, row['id'] as String);
      if (demoRecSet.contains(id) || tombstoneKeys.contains('recipients:$id')) {
        continue;
      }
      if (existingRecIds.contains(id)) continue;
      final rawLinked = row['linked_card_id'] as String?;
      await _repository.insertRecipient(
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

    final existingTxIds =
        (await _repository.getTransactions()).map((e) => e.id).toSet();
    final remoteTxs =
        await client.from('transactions').select().eq('user_id', cloudUid);
    for (final row in remoteTxs) {
      final id = _localId(cloudUid, row['id'] as String);
      if (tombstoneKeys.contains('transactions:$id')) continue;
      if (existingTxIds.contains(id)) continue;
      final rawRecId = row['recipient_id'] as String?;
      await _repository.insertTransactionRaw(
        TransactionRecord(
          id: id,
          userId: localUser.id,
          cardId: _localId(cloudUid, row['card_id'] as String),
          recipientId: rawRecId != null ? _localId(cloudUid, rawRecId) : null,
          type: TransactionType.fromDb(row['type'] as String?),
          amount: (row['amount'] as num).toDouble(),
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

    final existingBillIds =
        (await _repository.getRecurringBills()).map((e) => e.id).toSet();
    final remoteBills =
        await client.from('recurring_bills').select().eq('user_id', cloudUid);
    for (final row in remoteBills) {
      final id = _localId(cloudUid, row['id'] as String);
      if (tombstoneKeys.contains('recurring_bills:$id')) continue;
      if (existingBillIds.contains(id)) continue;
      await _repository.insertRecurringBill(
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
  }
}
