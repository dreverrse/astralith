enum DebtType {
  payable('PAYABLE'), // Utang Saya (I owe someone)
  receivable('RECEIVABLE'); // Piutang (Someone owes me)

  const DebtType(this.dbValue);
  final String dbValue;

  static DebtType fromDb(String? value) =>
      value == 'RECEIVABLE' ? DebtType.receivable : DebtType.payable;
}

/// Debt & Receivable Tracker ("Utang & Piutang", v2.0.0)
class DebtRecord {
  const DebtRecord({
    required this.id,
    required this.userId,
    required this.personName,
    required this.type,
    required this.totalAmount,
    required this.paidAmount,
    required this.currency,
    this.dueDate,
    this.note,
    this.isSettled = false,
    required this.createdAt,
  });

  final String id;
  final String userId;
  final String personName;
  final DebtType type;
  final double totalAmount; // stored in USD base
  final double paidAmount; // stored in USD base
  final String currency; // 'USD'
  final DateTime? dueDate;
  final String? note;
  final bool isSettled;
  final DateTime createdAt;

  double get remainingAmount =>
      isSettled ? 0.0 : (totalAmount - paidAmount).clamp(0.0, double.infinity);

  double get progress => totalAmount <= 0
      ? (isSettled ? 1.0 : 0.0)
      : (isSettled ? 1.0 : (paidAmount / totalAmount).clamp(0.0, 1.0));

  bool get isOverdue {
    if (isSettled || dueDate == null) return false;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final due = DateTime(dueDate!.year, dueDate!.month, dueDate!.day);
    return due.isBefore(today);
  }

  DebtRecord copyWith({
    String? personName,
    DebtType? type,
    double? totalAmount,
    double? paidAmount,
    String? currency,
    DateTime? dueDate,
    bool clearDueDate = false,
    String? note,
    bool clearNote = false,
    bool? isSettled,
  }) {
    return DebtRecord(
      id: id,
      userId: userId,
      personName: personName ?? this.personName,
      type: type ?? this.type,
      totalAmount: totalAmount ?? this.totalAmount,
      paidAmount: paidAmount ?? this.paidAmount,
      currency: currency ?? this.currency,
      dueDate: clearDueDate ? null : (dueDate ?? this.dueDate),
      note: clearNote ? null : (note ?? this.note),
      isSettled: isSettled ?? this.isSettled,
      createdAt: createdAt,
    );
  }

  Map<String, Object?> toMap() => {
        'id': id,
        'user_id': userId,
        'person_name': personName,
        'type': type.dbValue,
        'total_amount': totalAmount,
        'paid_amount': paidAmount,
        'currency': currency,
        'due_date': dueDate?.millisecondsSinceEpoch,
        'note': note,
        'is_settled': isSettled ? 1 : 0,
        'created_at': createdAt.millisecondsSinceEpoch,
      };

  factory DebtRecord.fromMap(Map<String, Object?> map) => DebtRecord(
        id: map['id']! as String,
        userId: map['user_id']! as String,
        personName: map['person_name']! as String,
        type: DebtType.fromDb(map['type'] as String?),
        totalAmount: (map['total_amount']! as num).toDouble(),
        paidAmount: ((map['paid_amount'] as num?) ?? 0).toDouble(),
        currency: (map['currency'] as String?) ?? 'USD',
        dueDate: map['due_date'] != null
            ? DateTime.fromMillisecondsSinceEpoch(map['due_date']! as int)
            : null,
        note: map['note'] as String?,
        isSettled: ((map['is_settled'] as int?) ?? 0) == 1,
        createdAt: DateTime.fromMillisecondsSinceEpoch(
          (map['created_at'] as int?) ?? DateTime.now().millisecondsSinceEpoch,
        ),
      );
}
