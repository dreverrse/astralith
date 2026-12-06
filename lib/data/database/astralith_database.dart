import 'dart:math';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_sqlcipher/sqflite.dart';
import '../../core/theme/astralith_colors.dart';
import '../models/recipient.dart';
import '../models/recurring_bill.dart';
import '../models/transaction_record.dart';
import '../models/user_profile.dart';
import '../models/wallet_card.dart';

/// Offline-first SQLCipher encrypted local database (PRD Sections 7 & 8.2)
class AstralithDatabase {
  AstralithDatabase._();
  static final AstralithDatabase instance = AstralithDatabase._();

  static const _dbFileName = 'astralith_secure_v1.db';
  static const _dbKeyStorageKey = 'astralith_sqlcipher_key_v1';
  static const _dbVersion = 4;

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
      },
    );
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
        card_id TEXT NOT NULL,
        recipient_id TEXT,
        type TEXT NOT NULL,
        amount REAL NOT NULL,
        currency TEXT NOT NULL DEFAULT 'USD',
        merchant_name TEXT NOT NULL,
        category TEXT NOT NULL,
        note TEXT,
        status TEXT NOT NULL DEFAULT 'COMPLETED',
        created_at INTEGER NOT NULL,
        FOREIGN KEY (user_id) REFERENCES users (id) ON DELETE CASCADE,
        FOREIGN KEY (card_id) REFERENCES cards (id) ON DELETE CASCADE,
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

    await db.execute(
      'CREATE INDEX idx_transactions_created_at ON transactions (created_at DESC)',
    );
    await db.execute(
      'CREATE INDEX idx_transactions_card_id ON transactions (card_id)',
    );
  }

  Future<void> _seedInitialData(Database db) async {
    final now = DateTime.now();
    const userId = 'user-primary-001';

    final user = UserProfile(
      id: userId,
      name: 'Alex Morgan',
      handle: '@alexmorgan',
      primaryCurrency: 'USD',
      languageCode: 'en',
      biometricEnabled: false,
      createdAt: now.subtract(const Duration(days: 90)),
    );
    await db.insert('users', user.toMap());

    // 3 Signature Cards totaling exactly $7,854.43 (PRD Section 5.1)
    final cards = [
      WalletCard(
        id: 'card-yellow-7642',
        userId: userId,
        label: 'Digital card',
        lastFour: '7642',
        colorTheme: CardColorTheme.yellow,
        balance: 3420.43,
        currency: 'USD',
        monthlyLimit: 1000.00,
        isFrozen: false,
        isActive: true,
        createdAt: now.subtract(const Duration(days: 80)),
      ),
      WalletCard(
        id: 'card-green-4819',
        userId: userId,
        label: 'Daily Needs',
        lastFour: '4819',
        colorTheme: CardColorTheme.green,
        balance: 2184.00,
        currency: 'USD',
        monthlyLimit: 600.00,
        isFrozen: false,
        isActive: true,
        createdAt: now.subtract(const Duration(days: 60)),
      ),
      WalletCard(
        id: 'card-blue-9031',
        userId: userId,
        label: 'Subscriptions',
        lastFour: '9031',
        colorTheme: CardColorTheme.blue,
        balance: 2250.00,
        currency: 'USD',
        monthlyLimit: 350.00,
        isFrozen: false,
        isActive: true,
        createdAt: now.subtract(const Duration(days: 40)),
      ),
    ];

    for (final c in cards) {
      await db.insert('cards', c.toMap());
    }

    // Own Accounts only (linked to user's actual wallet cards for internal transfers;
    // zero fake demo contacts so user adds only real recipients/merchants).
    final recipients = [
      const Recipient(
        id: 'own-chase-2983',
        userId: userId,
        name: 'Digital card',
        handle: '@my-7642',
        bankName: 'Astralith',
        accountLastFour: '7642',
        colorTheme: CardColorTheme.yellow,
        isOwnAccount: true,
        isFrequent: false,
        linkedCardId: 'card-yellow-7642',
      ),
      const Recipient(
        id: 'own-daily-4819',
        userId: userId,
        name: 'Daily Needs',
        handle: '@my-4819',
        bankName: 'Astralith',
        accountLastFour: '4819',
        colorTheme: CardColorTheme.green,
        isOwnAccount: true,
        isFrequent: false,
        linkedCardId: 'card-green-4819',
      ),
      const Recipient(
        id: 'own-subs-9031',
        userId: userId,
        name: 'Subscriptions',
        handle: '@my-9031',
        bankName: 'Astralith',
        accountLastFour: '9031',
        colorTheme: CardColorTheme.blue,
        isOwnAccount: true,
        isFrequent: false,
        linkedCardId: 'card-blue-9031',
      ),
    ];

    for (final r in recipients) {
      await db.insert('recipients', r.toMap());
    }

    // Current-month expenses sum to exactly $1,385 (PRD Section 5.1 Spending Widget)
    // Plus income "$2,000" matching PRD example
    final txs = [
      TransactionRecord(
        id: 'tx-001',
        userId: userId,
        cardId: 'card-yellow-7642',
        type: TransactionType.expense,
        amount: 60.00,
        currency: 'USD',
        merchantName: 'Apple Store',
        category: 'Tech & Gear',
        note: 'USB-C braided cable & adapter',
        status: TransactionStatus.completed,
        createdAt: now.subtract(const Duration(hours: 2)),
      ),
      TransactionRecord(
        id: 'tx-002',
        userId: userId,
        cardId: 'card-green-4819',
        type: TransactionType.income,
        amount: 2000.00,
        currency: 'USD',
        merchantName: 'Studio Design Retainer',
        category: 'Freelance',
        note: 'Monthly UI/UX sprint payout',
        status: TransactionStatus.completed,
        createdAt: now.subtract(const Duration(hours: 7)),
      ),
      TransactionRecord(
        id: 'tx-003',
        userId: userId,
        cardId: 'card-yellow-7642',
        type: TransactionType.expense,
        amount: 420.00,
        currency: 'USD',
        merchantName: 'Airbnb Stay',
        category: 'Travel',
        note: 'Weekend coworking retreat',
        status: TransactionStatus.completed,
        createdAt: now.subtract(const Duration(days: 1, hours: 4)),
      ),
      TransactionRecord(
        id: 'tx-004',
        userId: userId,
        cardId: 'card-green-4819',
        type: TransactionType.expense,
        amount: 185.00,
        currency: 'USD',
        merchantName: 'Whole Foods Market',
        category: 'Food & Dining',
        note: 'Weekly groceries',
        status: TransactionStatus.completed,
        createdAt: now.subtract(const Duration(days: 2)),
      ),
      TransactionRecord(
        id: 'tx-005',
        userId: userId,
        cardId: 'card-blue-9031',
        type: TransactionType.expense,
        amount: 295.00,
        currency: 'USD',
        merchantName: 'Cloud & SaaS Bundle',
        category: 'Subscriptions',
        note: 'Figma, Linear, Vercel Pro, Spotify',
        status: TransactionStatus.completed,
        createdAt: now.subtract(const Duration(days: 3)),
      ),
      TransactionRecord(
        id: 'tx-006',
        userId: userId,
        cardId: 'card-green-4819',
        type: TransactionType.expense,
        amount: 95.00,
        currency: 'USD',
        merchantName: 'Blue Bottle Coffee',
        category: 'Food & Dining',
        note: 'Team coffee & beans',
        status: TransactionStatus.completed,
        createdAt: now.subtract(const Duration(days: 4)),
      ),
      TransactionRecord(
        id: 'tx-007',
        userId: userId,
        cardId: 'card-yellow-7642',
        type: TransactionType.expense,
        amount: 330.00,
        currency: 'USD',
        merchantName: 'Uber & Transit',
        category: 'Transport',
        note: 'Airport rides & metro pass',
        status: TransactionStatus.completed,
        createdAt: now.subtract(const Duration(days: 5)),
      ),
    ];

    for (final t in txs) {
      await db.insert('transactions', t.toMap());
    }

    final bills = [
      const RecurringBill(
        id: 'bill-001',
        title: 'Spotify Duo',
        amount: 14.99,
        currency: 'USD',
        cardId: 'card-blue-9031',
        dueDayOfMonth: 12,
        category: 'Subscriptions',
      ),
      const RecurringBill(
        id: 'bill-002',
        title: 'iCloud+ 2TB',
        amount: 9.99,
        currency: 'USD',
        cardId: 'card-blue-9031',
        dueDayOfMonth: 18,
        category: 'Subscriptions',
      ),
      const RecurringBill(
        id: 'bill-003',
        title: 'Fiber Internet',
        amount: 45.00,
        currency: 'USD',
        cardId: 'card-green-4819',
        dueDayOfMonth: 25,
        category: 'Utilities',
      ),
    ];

    for (final b in bills) {
      await db.insert('recurring_bills', b.toMap());
    }
  }
}
