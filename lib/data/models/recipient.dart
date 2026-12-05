import '../../core/theme/astralith_colors.dart';

class Recipient {
  const Recipient({
    required this.id,
    required this.userId,
    required this.name,
    this.handle,
    this.avatarUrl,
    required this.bankName,
    required this.accountLastFour,
    required this.colorTheme,
    required this.isOwnAccount,
    required this.isFrequent,
    this.linkedCardId,
  });

  final String id;
  final String userId;
  final String name;
  final String? handle;
  final String? avatarUrl;
  final String bankName;
  final String accountLastFour;
  final CardColorTheme colorTheme;
  final bool isOwnAccount;
  final bool isFrequent;
  final String? linkedCardId;

  String get firstName {
    final parts = name.trim().split(RegExp(r'\s+'));
    return parts.isNotEmpty ? parts.first : name;
  }

  String get initials {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return (parts.first.substring(0, 1) + parts.last.substring(0, 1)).toUpperCase();
  }

  String get accountSummary => '$bankName $accountLastFour';

  Map<String, Object?> toMap() => {
        'id': id,
        'user_id': userId,
        'name': name,
        'handle': handle,
        'avatar_url': avatarUrl,
        'bank_name': bankName,
        'account_last_four': accountLastFour,
        'color_theme': colorTheme.dbValue,
        'is_own_account': isOwnAccount ? 1 : 0,
        'is_frequent': isFrequent ? 1 : 0,
        'linked_card_id': linkedCardId,
      };

  factory Recipient.fromMap(Map<String, Object?> map) => Recipient(
        id: map['id']! as String,
        userId: map['user_id']! as String,
        name: map['name']! as String,
        handle: map['handle'] as String?,
        avatarUrl: map['avatar_url'] as String?,
        bankName: (map['bank_name'] as String?) ?? 'Astralith',
        accountLastFour: (map['account_last_four'] as String?) ?? '0000',
        colorTheme: CardColorTheme.fromDb(map['color_theme'] as String?),
        isOwnAccount: ((map['is_own_account'] as int?) ?? 0) == 1,
        isFrequent: ((map['is_frequent'] as int?) ?? 0) == 1,
        linkedCardId: map['linked_card_id'] as String?,
      );
}
