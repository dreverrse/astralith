class UserProfile {
  const UserProfile({
    required this.id,
    required this.name,
    required this.handle,
    this.avatarUrl,
    required this.primaryCurrency,
    required this.languageCode,
    this.pinHash,
    required this.biometricEnabled,
    required this.createdAt,
  });

  final String id;
  final String name;
  final String handle;
  final String? avatarUrl;
  final String primaryCurrency; // 'USD' | 'IDR'
  final String languageCode; // 'en' | 'id'
  final String? pinHash;
  final bool biometricEnabled;
  final DateTime createdAt;

  bool get hasPin => pinHash != null && pinHash!.isNotEmpty;

  UserProfile copyWith({
    String? name,
    String? handle,
    String? avatarUrl,
    String? primaryCurrency,
    String? languageCode,
    String? pinHash,
    bool clearPinHash = false,
    bool? biometricEnabled,
  }) {
    return UserProfile(
      id: id,
      name: name ?? this.name,
      handle: handle ?? this.handle,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      primaryCurrency: primaryCurrency ?? this.primaryCurrency,
      languageCode: languageCode ?? this.languageCode,
      pinHash: clearPinHash ? null : (pinHash ?? this.pinHash),
      biometricEnabled: biometricEnabled ?? this.biometricEnabled,
      createdAt: createdAt,
    );
  }

  Map<String, Object?> toMap() => {
        'id': id,
        'name': name,
        'handle': handle,
        'avatar_url': avatarUrl,
        'primary_currency': primaryCurrency,
        'language_code': languageCode,
        'pin_hash': pinHash,
        'biometric_enabled': biometricEnabled ? 1 : 0,
        'created_at': createdAt.millisecondsSinceEpoch,
      };

  factory UserProfile.fromMap(Map<String, Object?> map) => UserProfile(
        id: map['id']! as String,
        name: map['name']! as String,
        handle: map['handle']! as String,
        avatarUrl: map['avatar_url'] as String?,
        primaryCurrency: (map['primary_currency'] as String?) ?? 'USD',
        languageCode: (map['language_code'] as String?) ?? 'en',
        pinHash: map['pin_hash'] as String?,
        biometricEnabled: ((map['biometric_enabled'] as int?) ?? 0) == 1,
        createdAt: DateTime.fromMillisecondsSinceEpoch(
          (map['created_at'] as int?) ?? DateTime.now().millisecondsSinceEpoch,
        ),
      );
}
