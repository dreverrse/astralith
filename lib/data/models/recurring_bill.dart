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

  /// ISO week key ('YYYY-Www') anchored to Monday so weekly bills reset cleanly every week.
  static String weekKey(DateTime dt) {
    final day = DateTime(dt.year, dt.month, dt.day);
    final thursday = day.add(Duration(days: 4 - day.weekday));
    final firstJan = DateTime(thursday.year, 1, 1);
    final weekNo = ((thursday.difference(firstJan).inDays) ~/ 7) + 1;
    return '${thursday.year.toString().padLeft(4, '0')}-W${weekNo.toString().padLeft(2, '0')}';
  }

  /// Canonical cycle key saved into [lastPostedMonth] according to [frequency].
  String periodKey(DateTime dt) => switch (frequency) {
        RecurringFrequency.weekly => weekKey(dt),
        RecurringFrequency.monthly => monthKey(dt),
        // Preserve YYYY-MM so yearly bills know their anchor month while matching on year.
        RecurringFrequency.yearly => monthKey(dt),
      };

  /// Target weekday (1=Mon..7=Sun) for weekly bills derived deterministically from [dueDayOfMonth].
  int get dueWeekday => ((dueDayOfMonth - 1) % 7) + 1;

  /// Anchor month (1..12) for yearly bills when displaying on calendar or forecasting.
  int yearlyAnchorMonth(DateTime referenceNow) {
    if (lastPostedMonth != null && lastPostedMonth!.contains('-')) {
      final parts = lastPostedMonth!.split('-');
      if (parts.length == 2 && !parts[1].startsWith('W')) {
        final parsed = int.tryParse(parts[1]);
        if (parsed != null && parsed >= 1 && parsed <= 12) return parsed;
      }
    }
    return referenceNow.month;
  }

  bool isPaidForDate(DateTime now) {
    final last = lastPostedMonth;
    if (last == null || last.isEmpty) return false;
    return switch (frequency) {
      RecurringFrequency.weekly => last == weekKey(now),
      RecurringFrequency.monthly => last == monthKey(now),
      RecurringFrequency.yearly =>
        last == '${now.year}' || last.startsWith('${now.year}-'),
    };
  }

  /// True if the bill is active, auto-post enabled, due on or before today,
  /// and hasn't already been posted in the current billing cycle (week / month / year).
  bool isDueForAutoPost(DateTime now) {
    if (!isActive || !autoPost) return false;
    if (isPaidForDate(now)) return false;
    return switch (frequency) {
      RecurringFrequency.weekly => now.weekday >= dueWeekday,
      RecurringFrequency.monthly => now.day >= dueDayOfMonth,
      RecurringFrequency.yearly =>
        now.month == yearlyAnchorMonth(now) && now.day >= dueDayOfMonth,
    };
  }

  /// True if this bill falls on [date] in a calendar view.
  bool occursOnCalendarDate(DateTime date, DateTime referenceNow) {
    if (!isActive) return false;
    return switch (frequency) {
      RecurringFrequency.weekly => date.weekday == dueWeekday,
      RecurringFrequency.monthly => date.day == dueDayOfMonth.clamp(1, 28),
      RecurringFrequency.yearly =>
        date.month == yearlyAnchorMonth(referenceNow) &&
            date.day == dueDayOfMonth.clamp(1, 28),
    };
  }

  /// Days remaining until the next due date from [now].
  int daysUntilDue(DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    switch (frequency) {
      case RecurringFrequency.weekly:
        final rawDiff = (dueWeekday - today.weekday) % 7;
        if (isPaidForDate(now)) {
          return rawDiff == 0 ? 7 : rawDiff + 7;
        }
        return rawDiff;
      case RecurringFrequency.monthly:
        var target = DateTime(now.year, now.month, dueDayOfMonth.clamp(1, 28));
        if (isPaidForDate(now) || target.isBefore(today)) {
          final nextMonth = now.month == 12 ? 1 : now.month + 1;
          final nextYear = now.month == 12 ? now.year + 1 : now.year;
          target = DateTime(nextYear, nextMonth, dueDayOfMonth.clamp(1, 28));
        }
        return target.difference(today).inDays;
      case RecurringFrequency.yearly:
        final anchorMonth = yearlyAnchorMonth(now);
        var target = DateTime(now.year, anchorMonth, dueDayOfMonth.clamp(1, 28));
        if (isPaidForDate(now) || target.isBefore(today)) {
          target = DateTime(now.year + 1, anchorMonth, dueDayOfMonth.clamp(1, 28));
        }
        return target.difference(today).inDays;
    }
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
