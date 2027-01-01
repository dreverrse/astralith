import 'dart:math';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_sqlcipher/sqflite.dart';
import '../../core/theme/astralith_colors.dart';
import '../models/recipient.dart';
import '../models/user_profile.dart';
import '../models/wallet_card.dart';

/// Offline-first SQLCipher encrypted local database (PRD Sections 7 & 8.2)
class AstralithDatabase {
  AstralithDatabase._();
  static final AstralithDatabase instance = AstralithDatabase._();

  static const _dbFileName = 'astralith_secure_v1.db';
  static const _dbKeyStorageKey = 'astralith_sqlcipher_key_v1';
  static const _dbVersion = 7;

  static const String defaultUserId = 'user-primary-001';
  static const String starterCardId = 'card-main-wallet';
  static const String starterOwnRecipientId = 'own-main-wallet';

  static const List<String> legacyDemoRecipientIds = [
    'rec-pavlo',
    'rec-elena',
    'rec-marcus',
    'rec-nadia',
    'rec-liam',
    'rec-sara',
    'own-ext-chase',
  ];

  static const List<String> legacySeededTxIds = [
    'tx-001',
    'tx-002',
    'tx-003',
    'tx-004',
    'tx-005',
    'tx-006',
    'tx-007',
  ];

  static const List<String> legacySeededBillIds = [
    'bill-001',
    'bill-002',
    'bill-003',
  ];

  static const List<String> legacySeededCardIds = [
    'card-yellow-7642',
    'card-green-4819',
    'card-blue-9031',
  ];

  static const _secureStorage = FlutterSecureStorage(
    aOptions: AndroidOptions(
      encryptedSharedPreferences: true,
      resetOnError: true,
    ),
  );

  Database? _database;

  Future<Database> get database async {
    if (_database != null && _database!.isOpen) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  Future<String> _getOrCreateEncryptionKey() async {
    try {
      final existing = await _secureStorage.read(key: _dbKeyStorageKey);
      if (existing != null && existing.length >= 32) return existing;

      final rng = Random.secure();
      final bytes = List<int>.generate(32, (_) => rng.nextInt(256));
      final hexKey =
          bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
      await _secureStorage.write(key: _dbKeyStorageKey, value: hexKey);
      return hexKey;
    } catch (_) {
      // Fallback for test environments without Keystore/Keychain
      return 'astralith_local_fallback_encryption_key_2026';
    }
  }

  Future<Database> _initDatabase() async {
    final dbPath = await getDatabasesPath();
    final fullPath = p.join(dbPath, _dbFileName);
    final encryptionKey = await _getOrCreateEncryptionKey();

    return openDatabase(
      fullPath,
      password: encryptionKey,
      version: _dbVersion,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: (db, version) async {
        await _createSchema(db);
        await _seedInitialData(db);
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await db.execute(
            "ALTER TABLE recurring_bills ADD COLUMN frequency TEXT NOT NULL DEFAULT 'MONTHLY'",
          );
          await db.execute(
            'ALTER TABLE recurring_bills ADD COLUMN is_active INTEGER NOT NULL DEFAULT 1',
          );
          await db.execute(
            'ALTER TABLE recurring_bills ADD COLUMN auto_post INTEGER NOT NULL DEFAULT 1',
          );
          await db.execute(
            'ALTER TABLE recurring_bills ADD COLUMN last_posted_month TEXT',
          );
        }
        if (oldVersion < 3) {
          await db.execute('ALTER TABLE users ADD COLUMN email TEXT');
          await db.execute(
            "ALTER TABLE users ADD COLUMN auth_provider TEXT NOT NULL DEFAULT 'guest'",
          );
          await db.execute(
            'ALTER TABLE users ADD COLUMN is_authenticated INTEGER NOT NULL DEFAULT 0',
          );
        }
        if (oldVersion < 4) {
          await _createDeletedRecordsTable(db);
    await _createGoalsAndDebtsTables(db);
          final nowMs = DateTime.now().millisecondsSinceEpoch;

          // 1. Remove fake demo contacts & tombstone them so cloud sync removes them too
          for (final demoId in legacyDemoRecipientIds) {
            await db.delete('recipients', where: 'id = ?', whereArgs: [demoId]);
            await db.insert(
              'deleted_records',
              {
                'entity_type': 'recipients',
                'entity_id': demoId,
                'deleted_at': nowMs,
              },
              conflictAlgorithm: ConflictAlgorithm.replace,
            );
          }

          // 2. Tombstone any previously deleted seeded txs/cards/bills so cloud sync
          // deletes them remotely instead of resurrecting old data
          final existingTxRows = await db.query('transactions', columns: ['id']);
          final existingTxIds =
              existingTxRows.map((r) => r['id'] as String).toSet();
          for (final txId in legacySeededTxIds) {
            if (!existingTxIds.contains(txId)) {
              await db.insert(
                'deleted_records',
                {
                  'entity_type': 'transactions',
                  'entity_id': txId,
                  'deleted_at': nowMs,
                },
                conflictAlgorithm: ConflictAlgorithm.replace,
              );
            }
          }

          final existingCardRows = await db.query('cards', columns: ['id']);
          final existingCardIds =
              existingCardRows.map((r) => r['id'] as String).toSet();
          for (final cardId in legacySeededCardIds) {
            if (!existingCardIds.contains(cardId)) {
              await db.insert(
                'deleted_records',
                {
                  'entity_type': 'cards',
                  'entity_id': cardId,
                  'deleted_at': nowMs,
                },
                conflictAlgorithm: ConflictAlgorithm.replace,
              );
            }
          }

          final existingBillRows =
              await db.query('recurring_bills', columns: ['id']);
          final existingBillIds =
              existingBillRows.map((r) => r['id'] as String).toSet();
          for (final billId in legacySeededBillIds) {
            if (!existingBillIds.contains(billId)) {
              await db.insert(
                'deleted_records',
                {
                  'entity_type': 'recurring_bills',
                  'entity_id': billId,
                  'deleted_at': nowMs,
                },
                conflictAlgorithm: ConflictAlgorithm.replace,
              );
            }
          }
        }
        if (oldVersion < 5) {
          // Cleanly purge all legacy demo seed rows so users never see data they didn't enter
          await _createDeletedRecordsTable(db);
    await _createGoalsAndDebtsTables(db);
          final nowMs = DateTime.now().millisecondsSinceEpoch;

          for (final txId in legacySeededTxIds) {
            await db.delete('transactions', where: 'id = ?', whereArgs: [txId]);
            await db.insert(
              'deleted_records',
              {'entity_type': 'transactions', 'entity_id': txId, 'deleted_at': nowMs},
              conflictAlgorithm: ConflictAlgorithm.replace,
            );
          }
          for (final billId in legacySeededBillIds) {
            await db.delete('recurring_bills', where: 'id = ?', whereArgs: [billId]);
            await db.insert(
              'deleted_records',
              {'entity_type': 'recurring_bills', 'entity_id': billId, 'deleted_at': nowMs},
              conflictAlgorithm: ConflictAlgorithm.replace,
            );
          }
          for (final demoId in [
            ...legacyDemoRecipientIds,
            'own-chase-2983',
            'own-daily-4819',
            'own-subs-9031',
          ]) {
            await db.delete('recipients', where: 'id = ?', whereArgs: [demoId]);
            await db.insert(
              'deleted_records',
              {'entity_type': 'recipients', 'entity_id': demoId, 'deleted_at': nowMs},
              conflictAlgorithm: ConflictAlgorithm.replace,
            );
          }
          for (final cardId in legacySeededCardIds) {
            await db.delete('cards', where: 'id = ?', whereArgs: [cardId]);
            await db.insert(
              'deleted_records',
              {'entity_type': 'cards', 'entity_id': cardId, 'deleted_at': nowMs},
              conflictAlgorithm: ConflictAlgorithm.replace,
            );
          }

          // Ensure user always has at least 1 clean wallet with 0 balance
          final remainingCards = await db.query('cards', limit: 1);
          if (remainingCards.isEmpty) {
            final users = await db.query('users', columns: ['id'], limit: 1);
            final uid = users.isNotEmpty
                ? (users.first['id'] as String)
                : defaultUserId;
            await _insertCleanStarterWallet(db, uid);
          }
        }
        if (oldVersion < 6) {
          await _createGoalsAndDebtsTables(db);
        }
        if (oldVersion < 7) {
          await _migrateTransactionsPreserveOnCardDelete(db);
        }
      },
    );
  }

  Future<void> _migrateTransactionsPreserveOnCardDelete(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS transactions_v7 (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL,
        card_id TEXT,
        card_label_snapshot TEXT,
        recipient_id TEXT,
        type TEXT NOT NULL,
        amount REAL NOT NULL,
        applied_amount REAL,
        currency TEXT NOT NULL DEFAULT 'USD',
        merchant_name TEXT NOT NULL,
        category TEXT NOT NULL,
        note TEXT,
        status TEXT NOT NULL DEFAULT 'COMPLETED',
        created_at INTEGER NOT NULL,
        FOREIGN KEY (user_id) REFERENCES users (id) ON DELETE CASCADE,
        FOREIGN KEY (card_id) REFERENCES cards (id) ON DELETE SET NULL,
        FOREIGN KEY (recipient_id) REFERENCES recipients (id) ON DELETE SET NULL
      )
    ''');
    await db.execute('''
      INSERT INTO transactions_v7 (
        id, user_id, card_id, card_label_snapshot, recipient_id, type, amount,
        applied_amount, currency, merchant_name, category, note, status, created_at
      )
      SELECT
        t.id, t.user_id, t.card_id, c.label, t.recipient_id, t.type, t.amount,
        NULL, t.currency, t.merchant_name, t.category, t.note, t.status, t.created_at
      FROM transactions t
      LEFT JOIN cards c ON c.id = t.card_id
    ''');
    await db.execute('DROP TABLE transactions');
    await db.execute('ALTER TABLE transactions_v7 RENAME TO transactions');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_transactions_created_at ON transactions (created_at DESC)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_transactions_card_id ON transactions (card_id)',
    );
  }

  Future<void> _createGoalsAndDebtsTables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS savings_goals (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL,
        title TEXT NOT NULL,
        target_amount REAL NOT NULL,
        saved_amount REAL NOT NULL DEFAULT 0,
        currency TEXT NOT NULL DEFAULT 'USD',
        color_theme TEXT NOT NULL,
        icon_name TEXT NOT NULL DEFAULT 'sparkle',
        deadline INTEGER,
        note TEXT,
        created_at INTEGER NOT NULL,
        FOREIGN KEY (user_id) REFERENCES users (id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS debt_records (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL,
        person_name TEXT NOT NULL,
        type TEXT NOT NULL,
        total_amount REAL NOT NULL,
        paid_amount REAL NOT NULL DEFAULT 0,
        currency TEXT NOT NULL DEFAULT 'USD',
        due_date INTEGER,
        note TEXT,
        is_settled INTEGER NOT NULL DEFAULT 0,
        created_at INTEGER NOT NULL,
        FOREIGN KEY (user_id) REFERENCES users (id) ON DELETE CASCADE
      )
    ''');
  }

  Future<void> _createDeletedRecordsTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS deleted_records (
        entity_type TEXT NOT NULL,
        entity_id TEXT NOT NULL,
        deleted_at INTEGER NOT NULL,
        PRIMARY KEY (entity_type, entity_id)
      )
    ''');
  }

  Future<void> _createSchema(Database db) async {
    await db.execute('''
      CREATE TABLE users (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        handle TEXT NOT NULL UNIQUE,
        email TEXT,
        avatar_url TEXT,
        auth_provider TEXT NOT NULL DEFAULT 'guest',
        is_authenticated INTEGER NOT NULL DEFAULT 0,
        primary_currency TEXT NOT NULL DEFAULT 'USD',
        language_code TEXT NOT NULL DEFAULT 'en',
        pin_hash TEXT,
        biometric_enabled INTEGER NOT NULL DEFAULT 0,
        created_at INTEGER NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE cards (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL,
        label TEXT NOT NULL,
        last_four TEXT NOT NULL,
        color_theme TEXT NOT NULL,
        balance REAL NOT NULL DEFAULT 0,
        currency TEXT NOT NULL DEFAULT 'USD',
        monthly_limit REAL,
        is_frozen INTEGER NOT NULL DEFAULT 0,
        is_active INTEGER NOT NULL DEFAULT 1,
        created_at INTEGER NOT NULL,
        FOREIGN KEY (user_id) REFERENCES users (id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE recipients (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL,
        name TEXT NOT NULL,
        handle TEXT,
        avatar_url TEXT,
        bank_name TEXT NOT NULL,
        account_last_four TEXT NOT NULL,
        color_theme TEXT NOT NULL,
        is_own_account INTEGER NOT NULL DEFAULT 0,
        is_frequent INTEGER NOT NULL DEFAULT 0,
        linked_card_id TEXT,
        FOREIGN KEY (user_id) REFERENCES users (id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE transactions (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL,
        card_id TEXT,
        card_label_snapshot TEXT,
        recipient_id TEXT,
        type TEXT NOT NULL,
        amount REAL NOT NULL,
        applied_amount REAL,
        currency TEXT NOT NULL DEFAULT 'USD',
        merchant_name TEXT NOT NULL,
        category TEXT NOT NULL,
        note TEXT,
        status TEXT NOT NULL DEFAULT 'COMPLETED',
        created_at INTEGER NOT NULL,
        FOREIGN KEY (user_id) REFERENCES users (id) ON DELETE CASCADE,
        FOREIGN KEY (card_id) REFERENCES cards (id) ON DELETE SET NULL,
        FOREIGN KEY (recipient_id) REFERENCES recipients (id) ON DELETE SET NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE recurring_bills (
        id TEXT PRIMARY KEY,
        title TEXT NOT NULL,
        amount REAL NOT NULL,
        currency TEXT NOT NULL DEFAULT 'USD',
        card_id TEXT NOT NULL,
        due_day INTEGER NOT NULL,
        category TEXT NOT NULL,
        frequency TEXT NOT NULL DEFAULT 'MONTHLY',
        is_active INTEGER NOT NULL DEFAULT 1,
        auto_post INTEGER NOT NULL DEFAULT 1,
        last_posted_month TEXT,
        FOREIGN KEY (card_id) REFERENCES cards (id) ON DELETE CASCADE
      )
    ''');

    await _createDeletedRecordsTable(db);
    await _createGoalsAndDebtsTables(db);

    await db.execute(
      'CREATE INDEX idx_transactions_created_at ON transactions (created_at DESC)',
    );
    await db.execute(
      'CREATE INDEX idx_transactions_card_id ON transactions (card_id)',
    );
  }

  Future<void> _insertCleanStarterWallet(DatabaseExecutor db, String userId) async {
    final now = DateTime.now();
    final starterCard = WalletCard(
      id: starterCardId,
      userId: userId,
      label: 'Main Wallet',
      lastFour: '0001',
      colorTheme: CardColorTheme.yellow,
      balance: 0.0,
      currency: 'USD',
      monthlyLimit: null,
      isFrozen: false,
      isActive: true,
      createdAt: now,
    );
    await db.insert(
      'cards',
      starterCard.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    final starterRec = Recipient(
      id: starterOwnRecipientId,
      userId: userId,
      name: 'Main Wallet',
      handle: '@my-0001',
      bankName: 'Astralith',
      accountLastFour: '0001',
      colorTheme: CardColorTheme.yellow,
      isOwnAccount: true,
      isFrequent: false,
      linkedCardId: starterCardId,
    );
    await db.insert(
      'recipients',
      starterRec.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> _seedInitialData(Database db) async {
    final now = DateTime.now();
    const userId = defaultUserId;

    final user = UserProfile(
      id: userId,
      name: 'Astralith User',
      handle: '@astralith',
      primaryCurrency: 'IDR',
      languageCode: 'id',
      biometricEnabled: false,
      createdAt: now,
    );
    await db.insert('users', user.toMap());

    // Start 100% clean: 1 starter wallet (0 balance), 0 fake transactions, 0 fake contacts, 0 fake bills.
    await _insertCleanStarterWallet(db, userId);
  }
}
