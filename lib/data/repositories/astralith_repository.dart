import 'package:sqflite_sqlcipher/sqflite.dart';
import '../../core/theme/astralith_colors.dart';
import '../../core/utils/currency_formatter.dart';
import '../database/astralith_database.dart';
import '../models/debt_record.dart';
import '../models/recipient.dart';
import '../models/recurring_bill.dart';
import '../models/savings_goal.dart';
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
      await txn.delete('transactions', where: 'card_id = ?', whereArgs: [cardId]);
      await txn.delete('recurring_bills', where: 'card_id = ?', whereArgs: [cardId]);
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

  /// Resolves the destination WalletCard ID for an internal transfer record.
  Future<String?> _resolveTransferDestinationCardId(
    Transaction txn,
    TransactionRecord record, {
    String? explicitDestinationCardId,
  }) async {
    if (explicitDestinationCardId != null &&
        explicitDestinationCardId.isNotEmpty) {
      return explicitDestinationCardId;
    }
    final recId = record.recipientId;
    if (recId == null || recId.isEmpty) return null;

    // 1. Standard path: recipient row with linked_card_id
    final recRows = await txn.query(
      'recipients',
      columns: ['linked_card_id'],
      where: 'id = ?',
      whereArgs: [recId],
      limit: 1,
    );
    if (recRows.isNotEmpty) {
      final linked = recRows.first['linked_card_id'] as String?;
      if (linked != null && linked.isNotEmpty) return linked;
    }

    // 2. Direct card ID fallback (e.g. own-wallet transfer stored cardId in recipientId)
    final directCardRows = await txn.query(
      'cards',
      columns: ['id'],
      where: 'id = ?',
      whereArgs: [recId],
      limit: 1,
    );
    if (directCardRows.isNotEmpty) {
      return directCardRows.first['id'] as String?;
    }
    return null;
  }

  /// Atomically records a transaction and adjusts wallet card balance(s)
  /// with proper currency conversion for both source and destination cards.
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
      final sourceDelta = CurrencyFormatter.convert(
        amount: record.amount,
        fromCurrency: record.currency,
        toCurrency: source.currency,
      );

      double updatedSourceBalance = source.balance;
      switch (record.type) {
        case TransactionType.expense:
          updatedSourceBalance =
              (source.balance - sourceDelta).clamp(0.0, double.infinity);
          break;
        case TransactionType.income:
          updatedSourceBalance = source.balance + sourceDelta;
          break;
        case TransactionType.transfer:
          updatedSourceBalance =
              (source.balance - sourceDelta).clamp(0.0, double.infinity);
          break;
      }

      await txn.update(
        'cards',
        {'balance': updatedSourceBalance},
        where: 'id = ?',
        whereArgs: [source.id],
      );

      // If internal transfer between user's own wallet cards, credit destination card
      if (record.type == TransactionType.transfer) {
        final resolvedDestId = await _resolveTransferDestinationCardId(
          txn,
          record,
          explicitDestinationCardId: destinationCardId,
        );
        if (resolvedDestId != null && resolvedDestId != source.id) {
          final destRows = await txn.query(
            'cards',
            where: 'id = ?',
            whereArgs: [resolvedDestId],
          );
          if (destRows.isNotEmpty) {
            final dest = WalletCard.fromMap(destRows.first);
            final destDelta = CurrencyFormatter.convert(
              amount: record.amount,
              fromCurrency: record.currency,
              toCurrency: dest.currency,
            );
            await txn.update(
              'cards',
              {'balance': dest.balance + destDelta},
              where: 'id = ?',
              whereArgs: [dest.id],
            );
          }
        }
      }
    });
  }

  /// Atomically updates an existing transaction and reconciles balance delta
  /// on BOTH source and (for transfers) destination wallet cards.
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

      // 1. Rollback previous source balance effect
      final prevCardRows = await txn.query(
        'cards',
        where: 'id = ?',
        whereArgs: [previous.cardId],
      );
      if (prevCardRows.isNotEmpty) {
        final prevCard = WalletCard.fromMap(prevCardRows.first);
        final prevDelta = CurrencyFormatter.convert(
          amount: previous.amount,
          fromCurrency: previous.currency,
          toCurrency: prevCard.currency,
        );
        final reverted = previous.type == TransactionType.income
            ? (prevCard.balance - prevDelta).clamp(0.0, double.infinity)
            : prevCard.balance + prevDelta;
        await txn.update(
          'cards',
          {'balance': reverted},
          where: 'id = ?',
          whereArgs: [prevCard.id],
        );
      }

      // 1b. Rollback previous destination balance effect if previous was an internal transfer
      if (previous.type == TransactionType.transfer) {
        final prevDestId = await _resolveTransferDestinationCardId(txn, previous);
        if (prevDestId != null && prevDestId != previous.cardId) {
          final prevDestRows = await txn.query(
            'cards',
            where: 'id = ?',
            whereArgs: [prevDestId],
          );
          if (prevDestRows.isNotEmpty) {
            final prevDest = WalletCard.fromMap(prevDestRows.first);
            final prevDestDelta = CurrencyFormatter.convert(
              amount: previous.amount,
              fromCurrency: previous.currency,
              toCurrency: prevDest.currency,
            );
            await txn.update(
              'cards',
              {
                'balance':
                    (prevDest.balance - prevDestDelta).clamp(0.0, double.infinity),
              },
              where: 'id = ?',
              whereArgs: [prevDest.id],
            );
          }
        }
      }

      // 2. Apply updated source balance effect
      final nextCardRows = await txn.query(
        'cards',
        where: 'id = ?',
        whereArgs: [updated.cardId],
      );
      if (nextCardRows.isNotEmpty) {
        final nextCard = WalletCard.fromMap(nextCardRows.first);
        final nextDelta = CurrencyFormatter.convert(
          amount: updated.amount,
          fromCurrency: updated.currency,
          toCurrency: nextCard.currency,
        );
        final applied = updated.type == TransactionType.income
            ? nextCard.balance + nextDelta
            : (nextCard.balance - nextDelta).clamp(0.0, double.infinity);
        await txn.update(
          'cards',
          {'balance': applied},
          where: 'id = ?',
          whereArgs: [nextCard.id],
        );
      }

      // 2b. Apply updated destination balance effect if updated is an internal transfer
      if (updated.type == TransactionType.transfer) {
        final nextDestId = await _resolveTransferDestinationCardId(txn, updated);
        if (nextDestId != null && nextDestId != updated.cardId) {
          final nextDestRows = await txn.query(
            'cards',
            where: 'id = ?',
            whereArgs: [nextDestId],
          );
          if (nextDestRows.isNotEmpty) {
            final nextDest = WalletCard.fromMap(nextDestRows.first);
            final nextDestDelta = CurrencyFormatter.convert(
              amount: updated.amount,
              fromCurrency: updated.currency,
              toCurrency: nextDest.currency,
            );
            await txn.update(
              'cards',
              {'balance': nextDest.balance + nextDestDelta},
              where: 'id = ?',
              whereArgs: [nextDest.id],
            );
          }
        }
      }
    });
  }

  /// Atomically deletes a transaction, restores BOTH source and (for transfers)
  /// destination wallet balances (zero phantom money!), and records sync tombstone.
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
        final delta = CurrencyFormatter.convert(
          amount: record.amount,
          fromCurrency: record.currency,
          toCurrency: card.currency,
        );
        final restored = record.type == TransactionType.income
            ? (card.balance - delta).clamp(0.0, double.infinity)
            : card.balance + delta;
        await txn.update(
          'cards',
          {'balance': restored},
          where: 'id = ?',
          whereArgs: [card.id],
        );
      }

      // Reverse destination credit when deleting an internal wallet-to-wallet transfer
      if (record.type == TransactionType.transfer) {
        final destId = await _resolveTransferDestinationCardId(txn, record);
        if (destId != null && destId != record.cardId) {
          final destRows = await txn.query(
            'cards',
            where: 'id = ?',
            whereArgs: [destId],
          );
          if (destRows.isNotEmpty) {
            final dest = WalletCard.fromMap(destRows.first);
            final destDelta = CurrencyFormatter.convert(
              amount: record.amount,
              fromCurrency: record.currency,
              toCurrency: dest.currency,
            );
            await txn.update(
              'cards',
              {
                'balance':
                    (dest.balance - destDelta).clamp(0.0, double.infinity),
              },
              where: 'id = ?',
              whereArgs: [dest.id],
            );
          }
        }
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

  // -------------------- SAVINGS GOALS (v2.0.0) --------------------
  Future<List<SavingsGoal>> getSavingsGoals() async {
    final db = await _db;
    final rows = await db.query('savings_goals', orderBy: 'created_at DESC');
    return rows.map(SavingsGoal.fromMap).toList();
  }

  Future<void> insertSavingsGoal(SavingsGoal goal) async {
    final db = await _db;
    await db.insert(
      'savings_goals',
      goal.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    await db.delete(
      'deleted_records',
      where: 'entity_type = ? AND entity_id = ?',
      whereArgs: ['savings_goals', goal.id],
    );
  }

  Future<void> updateSavingsGoal(SavingsGoal goal) async {
    final db = await _db;
    await db.update(
      'savings_goals',
      goal.toMap(),
      where: 'id = ?',
      whereArgs: [goal.id],
    );
  }

  Future<void> deleteSavingsGoal(String goalId) async {
    final db = await _db;
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    await db.transaction((txn) async {
      await txn.delete('savings_goals', where: 'id = ?', whereArgs: [goalId]);
      await txn.insert(
        'deleted_records',
        {
          'entity_type': 'savings_goals',
          'entity_id': goalId,
          'deleted_at': nowMs,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    });
  }

  // -------------------- DEBTS & RECEIVABLES (v2.0.0) --------------------
  Future<List<DebtRecord>> getDebtRecords() async {
    final db = await _db;
    final rows = await db.query(
      'debt_records',
      orderBy: 'is_settled ASC, created_at DESC',
    );
    return rows.map(DebtRecord.fromMap).toList();
  }

  Future<void> insertDebtRecord(DebtRecord debt) async {
    final db = await _db;
    await db.insert(
      'debt_records',
      debt.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    await db.delete(
      'deleted_records',
      where: 'entity_type = ? AND entity_id = ?',
      whereArgs: ['debt_records', debt.id],
    );
  }

  Future<void> updateDebtRecord(DebtRecord debt) async {
    final db = await _db;
    await db.update(
      'debt_records',
      debt.toMap(),
      where: 'id = ?',
      whereArgs: [debt.id],
    );
  }

  Future<void> deleteDebtRecord(String debtId) async {
    final db = await _db;
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    await db.transaction((txn) async {
      await txn.delete('debt_records', where: 'id = ?', whereArgs: [debtId]);
      await txn.insert(
        'deleted_records',
        {
          'entity_type': 'debt_records',
          'entity_id': debtId,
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

  Future<void> clearAllDeletedRecords() async {
    final db = await _db;
    await db.delete('deleted_records');
  }

  /// Atomically wipes all local financial records (transactions, bills, recipients, cards, tombstones)
  /// and creates 1 clean zero-balance starter wallet so accounts never bleed data into each other.
  Future<void> resetVaultToClean({bool includeStarterWallet = true}) async {
    final db = await _db;
    final user = await getUserProfile();
    await db.transaction((txn) async {
      await txn.delete('transactions');
      await txn.delete('recurring_bills');
      await txn.delete('savings_goals');
      await txn.delete('debt_records');
      await txn.delete('recipients');
      await txn.delete('cards');
      await txn.delete('deleted_records');

      if (includeStarterWallet) {
        final now = DateTime.now();
        final starterCard = WalletCard(
          id: AstralithDatabase.starterCardId,
          userId: user.id,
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
        await txn.insert('cards', starterCard.toMap());
        final starterRec = Recipient(
          id: AstralithDatabase.starterOwnRecipientId,
          userId: user.id,
          name: 'Main Wallet',
          handle: '@my-0001',
          bankName: 'Astralith',
          accountLastFour: '0001',
          colorTheme: CardColorTheme.yellow,
          isOwnAccount: true,
          isFrequent: false,
          linkedCardId: AstralithDatabase.starterCardId,
        );
        await txn.insert('recipients', starterRec.toMap());
      }
    });
  }

  /// Atomically replaces the entire local vault with imported/restored cloud or JSON data.
  /// Guarantees zero leftover demo rows or data from a previous account.
  Future<void> replaceVaultData({
    required List<WalletCard> cards,
    required List<Recipient> recipients,
    required List<TransactionRecord> transactions,
    required List<RecurringBill> bills,
    List<SavingsGoal> savingsGoals = const [],
    List<DebtRecord> debtRecords = const [],
    String? profileName,
    String? primaryCurrency,
    String? languageCode,
  }) async {
    final db = await _db;
    final user = await getUserProfile();

    await db.transaction((txn) async {
      await txn.delete('transactions');
      await txn.delete('recurring_bills');
      await txn.delete('savings_goals');
      await txn.delete('debt_records');
      await txn.delete('recipients');
      await txn.delete('cards');
      await txn.delete('deleted_records');

      final validRemoteName = profileName != null &&
          profileName.trim().isNotEmpty &&
          profileName.trim() != 'Astralith User';
      if (validRemoteName || primaryCurrency != null || languageCode != null) {
        final updatedUser = user.copyWith(
          name: validRemoteName ? profileName.trim() : user.name,
          primaryCurrency: primaryCurrency ?? user.primaryCurrency,
          languageCode: languageCode ?? user.languageCode,
        );
        await txn.update(
          'users',
          updatedUser.toMap(),
          where: 'id = ?',
          whereArgs: [user.id],
        );
      }

      final insertedCardIds = <String>{};
      if (cards.isEmpty) {
        final starterCard = WalletCard(
          id: AstralithDatabase.starterCardId,
          userId: user.id,
          label: 'Main Wallet',
          lastFour: '0001',
          colorTheme: CardColorTheme.yellow,
          balance: 0.0,
          currency: 'USD',
          monthlyLimit: null,
          isFrozen: false,
          isActive: true,
          createdAt: DateTime.now(),
        );
        await txn.insert('cards', starterCard.toMap());
        insertedCardIds.add(starterCard.id);
      } else {
        for (final c in cards) {
          final map = c.toMap();
          map['user_id'] = user.id;
          await txn.insert(
            'cards',
            map,
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
          insertedCardIds.add(c.id);
        }
      }

      final insertedRecIds = <String>{};
      for (final r in recipients) {
        final map = r.toMap();
        map['user_id'] = user.id;
        if (r.linkedCardId != null && !insertedCardIds.contains(r.linkedCardId)) {
          map['linked_card_id'] = null;
        }
        await txn.insert(
          'recipients',
          map,
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
        insertedRecIds.add(r.id);
      }

      // Ensure every restored card has an own-account entry for internal transfers
      final linkedCardIdsPresent = recipients
          .where((r) => r.isOwnAccount && r.linkedCardId != null)
          .map((r) => r.linkedCardId!)
          .toSet();
      final effectiveCards = cards.isEmpty
          ? [
              WalletCard(
                id: AstralithDatabase.starterCardId,
                userId: user.id,
                label: 'Main Wallet',
                lastFour: '0001',
                colorTheme: CardColorTheme.yellow,
                balance: 0.0,
                currency: 'USD',
                isFrozen: false,
                isActive: true,
                createdAt: DateTime.now(),
              ),
            ]
          : cards;
      for (final c in effectiveCards) {
        if (!linkedCardIdsPresent.contains(c.id)) {
          final ownRec = Recipient(
            id: 'own-${c.id}',
            userId: user.id,
            name: c.label,
            handle: '@my-${c.lastFour}',
            bankName: 'Astralith',
            accountLastFour: c.lastFour,
            colorTheme: c.colorTheme,
            isOwnAccount: true,
            isFrequent: false,
            linkedCardId: c.id,
          );
          await txn.insert(
            'recipients',
            ownRec.toMap(),
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
          insertedRecIds.add(ownRec.id);
        }
      }

      for (final t in transactions) {
        if (!insertedCardIds.contains(t.cardId)) continue;
        final map = t.toMap();
        map['user_id'] = user.id;
        if (t.recipientId != null && !insertedRecIds.contains(t.recipientId)) {
          map['recipient_id'] = null;
        }
        await txn.insert(
          'transactions',
          map,
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }

      for (final b in bills) {
        if (!insertedCardIds.contains(b.cardId)) continue;
        await txn.insert(
          'recurring_bills',
          b.toMap(),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }

      for (final g in savingsGoals) {
        final map = g.toMap();
        map['user_id'] = user.id;
        await txn.insert(
          'savings_goals',
          map,
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }

      for (final d in debtRecords) {
        final map = d.toMap();
        map['user_id'] = user.id;
        await txn.insert(
          'debt_records',
          map,
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
    });
  }
}
