enum RecurringFrequency {
  weekly,
  monthly,
  yearly;

  String get dbValue => name.toUpperCase();

  static RecurringFrequency fromDb(String? value) {
    final normalized = (value ?? '').toLowerCase();
    return RecurringFrequency.values.firstWhere(
      (e) => e.name == normalized,
      orElse: () => RecurringFrequency.monthly,
    );
  }
}

class RecurringBill {
  const RecurringBill({
    required this.id,
    required this.title,
    required this.amount,
    required this.currency,
    required this.cardId,
    required this.dueDayOfMonth,
    required this.category,
    this.frequency = RecurringFrequency.monthly,
    this.isActive = true,
    this.autoPost = true,
    this.lastPostedMonth,
  });

  final String id;
  final String title;
  final double amount;
  final String currency;
  final String cardId;
  final int dueDayOfMonth; // 1..28
  final String category;
  final RecurringFrequency frequency;
  final bool isActive;
  final bool autoPost;
  final String? lastPostedMonth; // Format 'YYYY-MM'

  static String monthKey(DateTime dt) =>
      '${dt.year.toString().padLeft(4, '0')}-${dt.month.toString().padLeft(2, '0')}';

  bool isPaidForDate(DateTime now) => lastPostedMonth == monthKey(now);

  /// True if the bill is active, auto-post enabled, due on or before today,
  /// and hasn't already been posted this billing cycle.
  bool isDueForAutoPost(DateTime now) {
    if (!isActive || !autoPost) return false;
    if (isPaidForDate(now)) return false;
    return now.day >= dueDayOfMonth;
  }

  /// Days remaining until the next due date from [now].
  int daysUntilDue(DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    var target = DateTime(now.year, now.month, dueDayOfMonth.clamp(1, 28));
    if (isPaidForDate(now) || target.isBefore(today)) {
      final nextMonth = now.month == 12 ? 1 : now.month + 1;
      final nextYear = now.month == 12 ? now.year + 1 : now.year;
      target = DateTime(nextYear, nextMonth, dueDayOfMonth.clamp(1, 28));
    }
    return target.difference(today).inDays;
  }

  RecurringBill copyWith({
    String? title,
    double? amount,
    String? currency,
    String? cardId,
    int? dueDayOfMonth,
    String? category,
    RecurringFrequency? frequency,
    bool? isActive,
    bool? autoPost,
    String? lastPostedMonth,
    bool clearLastPostedMonth = false,
  }) {
    return RecurringBill(
      id: id,
      title: title ?? this.title,
      amount: amount ?? this.amount,
      currency: currency ?? this.currency,
      cardId: cardId ?? this.cardId,
      dueDayOfMonth: dueDayOfMonth ?? this.dueDayOfMonth,
      category: category ?? this.category,
      frequency: frequency ?? this.frequency,
      isActive: isActive ?? this.isActive,
      autoPost: autoPost ?? this.autoPost,
      lastPostedMonth: clearLastPostedMonth
          ? null
          : (lastPostedMonth ?? this.lastPostedMonth),
    );
  }

  Map<String, Object?> toMap() => {
        'id': id,
        'title': title,
        'amount': amount,
        'currency': currency,
        'card_id': cardId,
        'due_day': dueDayOfMonth,
        'category': category,
        'frequency': frequency.dbValue,
        'is_active': isActive ? 1 : 0,
        'auto_post': autoPost ? 1 : 0,
        'last_posted_month': lastPostedMonth,
      };

  factory RecurringBill.fromMap(Map<String, Object?> map) => RecurringBill(
        id: map['id']! as String,
        title: map['title']! as String,
        amount: (map['amount']! as num).toDouble(),
        currency: (map['currency'] as String?) ?? 'USD',
        cardId: map['card_id']! as String,
        dueDayOfMonth: (map['due_day'] as int?) ?? 1,
        category: (map['category'] as String?) ?? 'Subscriptions',
        frequency: RecurringFrequency.fromDb(map['frequency'] as String?),
        isActive: ((map['is_active'] as int?) ?? 1) == 1,
        autoPost: ((map['auto_post'] as int?) ?? 1) == 1,
        lastPostedMonth: map['last_posted_month'] as String?,
      );
}
