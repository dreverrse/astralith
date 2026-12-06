import 'package:sqflite_sqlcipher/sqflite.dart';
import '../database/astralith_database.dart';
import '../models/recipient.dart';
import '../models/recurring_bill.dart';
import '../models/transaction_record.dart';
import '../models/user_profile.dart';
import '../models/wallet_card.dart';

class AstralithRepository {
  AstralithRepository({AstralithDatabase? db})
      : _dbProvider = db ?? AstralithDatabase.instance;

  final AstralithDatabase _dbProvider;

  Future<Database> get _db => _dbProvider.database;

  // -------------------- USER --------------------
  Future<UserProfile> getUserProfile() async {
    final db = await _db;
    final rows = await db.query('users', limit: 1);
    return UserProfile.fromMap(rows.first);
  }

  Future<void> updateUserProfile(UserProfile profile) async {
    final db = await _db;
    await db.update(
      'users',
      profile.toMap(),
      where: 'id = ?',
      whereArgs: [profile.id],
    );
  }

  // -------------------- CARDS --------------------
  Future<List<WalletCard>> getCards() async {
    final db = await _db;
    final rows = await db.query('cards', orderBy: 'created_at ASC');
    return rows.map(WalletCard.fromMap).toList();
  }

  Future<void> insertCard(WalletCard card) async {
    final db = await _db;
    await db.insert(
      'cards',
      card.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> updateCard(WalletCard card) async {
    final db = await _db;
    await db.transaction((txn) async {
      await txn.update(
        'cards',
        card.toMap(),
        where: 'id = ?',
        whereArgs: [card.id],
      );
      await txn.update(
        'recipients',
        {
          'name': card.label,
          'color_theme': card.colorTheme.dbValue,
        },
        where: 'linked_card_id = ?',
        whereArgs: [card.id],
      );
    });
  }

  Future<void> deleteCard(String cardId) async {
    final db = await _db;
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    await db.transaction((txn) async {
      final linkedRecs = await txn.query(
        'recipients',
        columns: ['id'],
        where: 'linked_card_id = ?',
        whereArgs: [cardId],
      );
      for (final row in linkedRecs) {
        final recId = row['id'] as String;
        await txn.insert(
          'deleted_records',
          {'entity_type': 'recipients', 'entity_id': recId, 'deleted_at': nowMs},
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      final linkedTxs = await txn.query(
        'transactions',
        columns: ['id'],
        where: 'card_id = ?',
        whereArgs: [cardId],
      );
      for (final row in linkedTxs) {
        final txId = row['id'] as String;
        await txn.insert(
          'deleted_records',
          {'entity_type': 'transactions', 'entity_id': txId, 'deleted_at': nowMs},
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      final linkedBills = await txn.query(
        'recurring_bills',
        columns: ['id'],
        where: 'card_id = ?',
        whereArgs: [cardId],
      );
      for (final row in linkedBills) {
        final billId = row['id'] as String;
        await txn.insert(
          'deleted_records',
          {'entity_type': 'recurring_bills', 'entity_id': billId, 'deleted_at': nowMs},
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      await txn.insert(
        'deleted_records',
        {'entity_type': 'cards', 'entity_id': cardId, 'deleted_at': nowMs},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      await txn.delete('recipients', where: 'linked_card_id = ?', whereArgs: [cardId]);
      await txn.delete('cards', where: 'id = ?', whereArgs: [cardId]);
    });
  }

  // -------------------- RECIPIENTS --------------------
  Future<List<Recipient>> getRecipients() async {
    final db = await _db;
    final rows = await db.query('recipients', orderBy: 'is_frequent DESC, name ASC');
    return rows.map(Recipient.fromMap).toList();
  }

  Future<void> insertRecipient(Recipient recipient) async {
    final db = await _db;
    await db.insert(
      'recipients',
      recipient.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    await db.delete(
      'deleted_records',
      where: 'entity_type = ? AND entity_id = ?',
      whereArgs: ['recipients', recipient.id],
    );
  }

  Future<void> deleteRecipient(String recipientId) async {
    final db = await _db;
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    await db.transaction((txn) async {
      await txn.delete('recipients', where: 'id = ?', whereArgs: [recipientId]);
      await txn.insert(
        'deleted_records',
        {
          'entity_type': 'recipients',
          'entity_id': recipientId,
          'deleted_at': nowMs,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    });
  }

  // -------------------- TRANSACTIONS --------------------
  Future<List<TransactionRecord>> getTransactions() async {
    final db = await _db;
    final rows = await db.query('transactions', orderBy: 'created_at DESC');
    return rows.map(TransactionRecord.fromMap).toList();
  }

  /// Atomically records a transaction and adjusts wallet card balance(s).
  Future<void> recordTransaction({
    required TransactionRecord record,
    String? destinationCardId,
  }) async {
    final db = await _db;
    await db.transaction((txn) async {
      await txn.insert('transactions', record.toMap());

      final sourceRows = await txn.query(
        'cards',
        where: 'id = ?',
        whereArgs: [record.cardId],
      );
      if (sourceRows.isEmpty) return;
      final source = WalletCard.fromMap(sourceRows.first);

      double updatedSourceBalance = source.balance;
      switch (record.type) {
        case TransactionType.expense:
          updatedSourceBalance = (source.balance - record.amount).clamp(0, double.infinity);
          break;
        case TransactionType.income:
          updatedSourceBalance = source.balance + record.amount;
          break;
        case TransactionType.transfer:
          updatedSourceBalance = (source.balance - record.amount).clamp(0, double.infinity);
          break;
      }

      await txn.update(
        'cards',
        {'balance': updatedSourceBalance},
        where: 'id = ?',
        whereArgs: [source.id],
      );

      // If internal transfer between user's own wallet cards, credit destination card
      if (record.type == TransactionType.transfer &&
          destinationCardId != null &&
          destinationCardId != source.id) {
        final destRows = await txn.query(
          'cards',
          where: 'id = ?',
          whereArgs: [destinationCardId],
        );
        if (destRows.isNotEmpty) {
          final dest = WalletCard.fromMap(destRows.first);
          await txn.update(
            'cards',
            {'balance': dest.balance + record.amount},
            where: 'id = ?',
            whereArgs: [dest.id],
          );
        }
      }
    });
  }

  /// Atomically updates an existing transaction and reconciles balance delta.
  Future<void> updateTransaction({
    required TransactionRecord previous,
    required TransactionRecord updated,
  }) async {
    final db = await _db;
    await db.transaction((txn) async {
      await txn.update(
        'transactions',
        updated.toMap(),
        where: 'id = ?',
        whereArgs: [updated.id],
      );

      // Rollback previous balance effect
      final prevCardRows = await txn.query(
        'cards',
        where: 'id = ?',
        whereArgs: [previous.cardId],
      );
      if (prevCardRows.isNotEmpty) {
        final prevCard = WalletCard.fromMap(prevCardRows.first);
        final reverted = previous.type == TransactionType.income
            ? (prevCard.balance - previous.amount).clamp(0, double.infinity)
            : prevCard.balance + previous.amount;
        await txn.update(
          'cards',
          {'balance': reverted},
          where: 'id = ?',
          whereArgs: [prevCard.id],
        );
      }

      // Apply updated balance effect
      final nextCardRows = await txn.query(
        'cards',
        where: 'id = ?',
        whereArgs: [updated.cardId],
      );
      if (nextCardRows.isNotEmpty) {
        final nextCard = WalletCard.fromMap(nextCardRows.first);
        final applied = updated.type == TransactionType.income
            ? nextCard.balance + updated.amount
            : (nextCard.balance - updated.amount).clamp(0, double.infinity);
        await txn.update(
          'cards',
          {'balance': applied},
          where: 'id = ?',
          whereArgs: [nextCard.id],
        );
      }
    });
  }

  /// Atomically deletes a transaction, restores card balance, and records sync tombstone.
  Future<void> deleteTransaction(TransactionRecord record) async {
    final db = await _db;
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    await db.transaction((txn) async {
      await txn.delete(
        'transactions',
        where: 'id = ?',
        whereArgs: [record.id],
      );
      await txn.insert(
        'deleted_records',
        {
          'entity_type': 'transactions',
          'entity_id': record.id,
          'deleted_at': nowMs,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );

      final cardRows = await txn.query(
        'cards',
        where: 'id = ?',
        whereArgs: [record.cardId],
      );
      if (cardRows.isNotEmpty) {
        final card = WalletCard.fromMap(cardRows.first);
        final restored = record.type == TransactionType.income
            ? (card.balance - record.amount).clamp(0, double.infinity)
            : card.balance + record.amount;
        await txn.update(
          'cards',
          {'balance': restored},
          where: 'id = ?',
          whereArgs: [card.id],
        );
      }
    });
  }

  /// Inserts a transaction directly without adjusting balances (used by cloud pull).
  Future<void> insertTransactionRaw(TransactionRecord record) async {
    final db = await _db;
    await db.insert(
      'transactions',
      record.toMap(),
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
  }

  // -------------------- RECURRING BILLS --------------------
  Future<List<RecurringBill>> getRecurringBills() async {
    final db = await _db;
    final rows = await db.query('recurring_bills', orderBy: 'due_day ASC');
    return rows.map(RecurringBill.fromMap).toList();
  }

  Future<void> insertRecurringBill(RecurringBill bill) async {
    final db = await _db;
    await db.insert(
      'recurring_bills',
      bill.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> updateRecurringBill(RecurringBill bill) async {
    final db = await _db;
    await db.update(
      'recurring_bills',
      bill.toMap(),
      where: 'id = ?',
      whereArgs: [bill.id],
    );
  }

  Future<void> deleteRecurringBill(String billId) async {
    final db = await _db;
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    await db.transaction((txn) async {
      await txn.delete('recurring_bills', where: 'id = ?', whereArgs: [billId]);
      await txn.insert(
        'deleted_records',
        {
          'entity_type': 'recurring_bills',
          'entity_id': billId,
          'deleted_at': nowMs,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    });
  }

  // -------------------- SYNC TOMBSTONES --------------------
  Future<List<Map<String, Object?>>> getDeletedRecords() async {
    final db = await _db;
    return db.query('deleted_records');
  }

  Future<void> clearDeletedRecord(String entityType, String entityId) async {
    final db = await _db;
    await db.delete(
      'deleted_records',
      where: 'entity_type = ? AND entity_id = ?',
      whereArgs: [entityType, entityId],
    );
  }
}
