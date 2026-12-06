import '../../core/theme/astralith_colors.dart';

/// Personal Savings Goal ("Target Tabungan / Kantong Impian", v2.0.0)
class SavingsGoal {
  const SavingsGoal({
    required this.id,
    required this.userId,
    required this.title,
    required this.targetAmount,
    required this.savedAmount,
    required this.currency,
    required this.colorTheme,
    this.iconName = 'sparkle',
    this.deadline,
    this.note,
    required this.createdAt,
  });

  final String id;
  final String userId;
  final String title;
  final double targetAmount; // stored in USD base (consistent with cards/txs)
  final double savedAmount; // stored in USD base
  final String currency; // 'USD'
  final CardColorTheme colorTheme;
  final String iconName;
  final DateTime? deadline;
  final String? note;
  final DateTime createdAt;

  double get progress =>
      targetAmount <= 0 ? 0.0 : (savedAmount / targetAmount).clamp(0.0, 1.0);

  double get remainingAmount =>
      (targetAmount - savedAmount).clamp(0.0, double.infinity);

  bool get isCompleted => targetAmount > 0 && savedAmount >= targetAmount - 0.001;

  SavingsGoal copyWith({
    String? title,
    double? targetAmount,
    double? savedAmount,
    String? currency,
    CardColorTheme? colorTheme,
    String? iconName,
    DateTime? deadline,
    bool clearDeadline = false,
    String? note,
    bool clearNote = false,
  }) {
    return SavingsGoal(
      id: id,
      userId: userId,
      title: title ?? this.title,
      targetAmount: targetAmount ?? this.targetAmount,
      savedAmount: savedAmount ?? this.savedAmount,
      currency: currency ?? this.currency,
      colorTheme: colorTheme ?? this.colorTheme,
      iconName: iconName ?? this.iconName,
      deadline: clearDeadline ? null : (deadline ?? this.deadline),
      note: clearNote ? null : (note ?? this.note),
      createdAt: createdAt,
    );
  }

  Map<String, Object?> toMap() => {
        'id': id,
        'user_id': userId,
        'title': title,
        'target_amount': targetAmount,
        'saved_amount': savedAmount,
        'currency': currency,
        'color_theme': colorTheme.dbValue,
        'icon_name': iconName,
        'deadline': deadline?.millisecondsSinceEpoch,
        'note': note,
        'created_at': createdAt.millisecondsSinceEpoch,
      };

  factory SavingsGoal.fromMap(Map<String, Object?> map) => SavingsGoal(
        id: map['id']! as String,
        userId: map['user_id']! as String,
        title: map['title']! as String,
        targetAmount: (map['target_amount']! as num).toDouble(),
        savedAmount: ((map['saved_amount'] as num?) ?? 0).toDouble(),
        currency: (map['currency'] as String?) ?? 'USD',
        colorTheme: CardColorTheme.fromDb(map['color_theme'] as String?),
        iconName: (map['icon_name'] as String?) ?? 'sparkle',
        deadline: map['deadline'] != null
            ? DateTime.fromMillisecondsSinceEpoch(map['deadline']! as int)
            : null,
        note: map['note'] as String?,
        createdAt: DateTime.fromMillisecondsSinceEpoch(
          (map['created_at'] as int?) ?? DateTime.now().millisecondsSinceEpoch,
        ),
      );
}
