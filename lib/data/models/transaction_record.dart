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
    required this.cardId,
    this.recipientId,
    required this.type,
    required this.amount,
    required this.currency,
    required this.merchantName,
    required this.category,
    this.note,
    required this.status,
    required this.createdAt,
  });

  final String id;
  final String userId;
  final String cardId;
  final String? recipientId;
  final TransactionType type;
  final double amount;
  final String currency;
  final String merchantName;
  final String category;
  final String? note;
  final TransactionStatus status;
  final DateTime createdAt;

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
    String? recipientId,
    TransactionType? type,
    double? amount,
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
      cardId: cardId ?? this.cardId,
      recipientId: recipientId ?? this.recipientId,
      type: type ?? this.type,
      amount: amount ?? this.amount,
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
        'recipient_id': recipientId,
        'type': type.dbValue,
        'amount': amount,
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
        cardId: map['card_id']! as String,
        recipientId: map['recipient_id'] as String?,
        type: TransactionType.fromDb(map['type'] as String?),
        amount: (map['amount']! as num).toDouble(),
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
