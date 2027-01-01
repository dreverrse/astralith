enum TransactionType {
  expense,
  income,
  transfer;

  String get dbValue => name.toUpperCase();

  static TransactionType fromDb(String? value) {
    final normalized = (value ?? '').toLowerCase();
    return TransactionType.values.firstWhere(
      (e) => e.name == normalized,
      orElse: () => TransactionType.expense,
    );
  }
}

enum TransactionStatus {
  completed,
  pending,
  failed;

  String get dbValue => name.toUpperCase();

  static TransactionStatus fromDb(String? value) {
    final normalized = (value ?? '').toLowerCase();
    return TransactionStatus.values.firstWhere(
      (e) => e.name == normalized,
      orElse: () => TransactionStatus.completed,
    );
  }
}

class TransactionRecord {
  const TransactionRecord({
    required this.id,
    required this.userId,
    this.cardId,
    this.cardLabelSnapshot,
    this.recipientId,
    required this.type,
    required this.amount,
    this.appliedAmount,
    required this.currency,
    required this.merchantName,
    required this.category,
    this.note,
    required this.status,
    required this.createdAt,
  });

  final String id;
  final String userId;
  final String? cardId;
  final String? cardLabelSnapshot;
  final String? recipientId;
  final TransactionType type;
  final double amount;

  /// Actual effective delta applied to the source wallet card (in [currency]).
  /// Prevents phantom money on edit/delete if an expense was clamped at zero balance.
  final double? appliedAmount;
  final String currency;
  final String merchantName;
  final String category;
  final String? note;
  final TransactionStatus status;
  final DateTime createdAt;

  /// Effective delta to reverse when editing or deleting this transaction.
  double get effectiveAppliedAmount => appliedAmount ?? amount;

  /// Human-readable wallet label even after the original card has been deleted.
  String displayWalletLabel(String? activeCardLabel, {bool isId = true}) {
    if (activeCardLabel != null && activeCardLabel.trim().isNotEmpty) {
      return activeCardLabel;
    }
    if (cardLabelSnapshot != null && cardLabelSnapshot!.trim().isNotEmpty) {
      return isId
          ? '${cardLabelSnapshot!} (Dihapus)'
          : '${cardLabelSnapshot!} (Deleted)';
    }
    return isId ? 'Dompet Dihapus' : 'Deleted Wallet';
  }

  /// True for real spending (excludes internal savings/emergency allocations).
  bool get isConsumptionExpense =>
      type == TransactionType.expense && category.toLowerCase() != 'savings';

  /// True for recurring everyday spending (excludes one-off emergency crisis payouts
  /// so Emergency Fund's auto 3x/6x/12x target doesn't spike when the fund is used).
  bool get isRecurringLivingExpense =>
      isConsumptionExpense && category.toLowerCase() != 'emergency';

  /// True for real earned income (excludes internal vault-to-wallet returns).
  bool get isRealIncome =>
      type == TransactionType.income && category.toLowerCase() != 'transfer';

  TransactionRecord copyWith({
    String? cardId,
    bool clearCardId = false,
    String? cardLabelSnapshot,
    String? recipientId,
    TransactionType? type,
    double? amount,
    double? appliedAmount,
    bool clearAppliedAmount = false,
    String? currency,
    String? merchantName,
    String? category,
    String? note,
    bool clearNote = false,
    TransactionStatus? status,
    DateTime? createdAt,
  }) {
    return TransactionRecord(
      id: id,
      userId: userId,
      cardId: clearCardId ? null : (cardId ?? this.cardId),
      cardLabelSnapshot: cardLabelSnapshot ?? this.cardLabelSnapshot,
      recipientId: recipientId ?? this.recipientId,
      type: type ?? this.type,
      amount: amount ?? this.amount,
      appliedAmount:
          clearAppliedAmount ? null : (appliedAmount ?? this.appliedAmount),
      currency: currency ?? this.currency,
      merchantName: merchantName ?? this.merchantName,
      category: category ?? this.category,
      note: clearNote ? null : (note ?? this.note),
      status: status ?? this.status,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, Object?> toMap() => {
        'id': id,
        'user_id': userId,
        'card_id': cardId,
        'card_label_snapshot': cardLabelSnapshot,
        'recipient_id': recipientId,
        'type': type.dbValue,
        'amount': amount,
        'applied_amount': appliedAmount,
        'currency': currency,
        'merchant_name': merchantName,
        'category': category,
        'note': note,
        'status': status.dbValue,
        'created_at': createdAt.millisecondsSinceEpoch,
      };

  factory TransactionRecord.fromMap(Map<String, Object?> map) =>
      TransactionRecord(
        id: map['id']! as String,
        userId: map['user_id']! as String,
        cardId: map['card_id'] as String?,
        cardLabelSnapshot: map['card_label_snapshot'] as String?,
        recipientId: map['recipient_id'] as String?,
        type: TransactionType.fromDb(map['type'] as String?),
        amount: (map['amount']! as num).toDouble(),
        appliedAmount: (map['applied_amount'] as num?)?.toDouble(),
        currency: (map['currency'] as String?) ?? 'USD',
        merchantName: map['merchant_name']! as String,
        category: (map['category'] as String?) ?? 'General',
        note: map['note'] as String?,
        status: TransactionStatus.fromDb(map['status'] as String?),
        createdAt: DateTime.fromMillisecondsSinceEpoch(
          (map['created_at'] as int?) ?? DateTime.now().millisecondsSinceEpoch,
        ),
      );
}
