import '../../core/theme/astralith_colors.dart';

class WalletCard {
  const WalletCard({
    required this.id,
    required this.userId,
    required this.label,
    required this.lastFour,
    required this.colorTheme,
    required this.balance,
    required this.currency,
    this.monthlyLimit,
    required this.isFrozen,
    required this.isActive,
    required this.createdAt,
  });

  final String id;
  final String userId;
  final String label;
  final String lastFour;
  final CardColorTheme colorTheme;
  final double balance;
  final String currency;
  final double? monthlyLimit;
  final bool isFrozen;
  final bool isActive;
  final DateTime createdAt;

  WalletCard copyWith({
    String? label,
    String? lastFour,
    CardColorTheme? colorTheme,
    double? balance,
    String? currency,
    double? monthlyLimit,
    bool clearMonthlyLimit = false,
    bool? isFrozen,
    bool? isActive,
  }) {
    return WalletCard(
      id: id,
      userId: userId,
      label: label ?? this.label,
      lastFour: lastFour ?? this.lastFour,
      colorTheme: colorTheme ?? this.colorTheme,
      balance: balance ?? this.balance,
      currency: currency ?? this.currency,
      monthlyLimit: clearMonthlyLimit ? null : (monthlyLimit ?? this.monthlyLimit),
      isFrozen: isFrozen ?? this.isFrozen,
      isActive: isActive ?? this.isActive,
      createdAt: createdAt,
    );
  }

  Map<String, Object?> toMap() => {
        'id': id,
        'user_id': userId,
        'label': label,
        'last_four': lastFour,
        'color_theme': colorTheme.dbValue,
        'balance': balance,
        'currency': currency,
        'monthly_limit': monthlyLimit,
        'is_frozen': isFrozen ? 1 : 0,
        'is_active': isActive ? 1 : 0,
        'created_at': createdAt.millisecondsSinceEpoch,
      };

  factory WalletCard.fromMap(Map<String, Object?> map) => WalletCard(
        id: map['id']! as String,
        userId: map['user_id']! as String,
        label: map['label']! as String,
        lastFour: map['last_four']! as String,
        colorTheme: CardColorTheme.fromDb(map['color_theme'] as String?),
        balance: (map['balance']! as num).toDouble(),
        currency: (map['currency'] as String?) ?? 'USD',
        monthlyLimit: (map['monthly_limit'] as num?)?.toDouble(),
        isFrozen: ((map['is_frozen'] as int?) ?? 0) == 1,
        isActive: ((map['is_active'] as int?) ?? 1) == 1,
        createdAt: DateTime.fromMillisecondsSinceEpoch(
          (map['created_at'] as int?) ?? DateTime.now().millisecondsSinceEpoch,
        ),
      );
}
