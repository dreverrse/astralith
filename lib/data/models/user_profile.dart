class UserProfile {
  const UserProfile({
    required this.id,
    required this.name,
    required this.handle,
    this.email,
    this.avatarUrl,
    this.authProvider = 'guest', // 'google' | 'email' | 'guest'
    this.isAuthenticated = false,
    required this.primaryCurrency,
    required this.languageCode,
    this.pinHash,
    required this.biometricEnabled,
    required this.createdAt,
  });

  final String id;
  final String name;
  final String handle;
  final String? email;
  final String? avatarUrl;
  final String authProvider;
  final bool isAuthenticated;
  final String primaryCurrency; // 'USD' | 'IDR'
  final String languageCode; // 'en' | 'id'
  final String? pinHash;
  final bool biometricEnabled;
  final DateTime createdAt;

  bool get hasPin => pinHash != null && pinHash!.isNotEmpty;
  bool get isGoogleUser => authProvider == 'google';
  bool get isDemoMode => authProvider == 'demo';

  UserProfile copyWith({
    String? name,
    String? handle,
    String? email,
    bool clearEmail = false,
    String? avatarUrl,
    bool clearAvatarUrl = false,
    String? authProvider,
    bool? isAuthenticated,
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
      email: clearEmail ? null : (email ?? this.email),
      avatarUrl: clearAvatarUrl ? null : (avatarUrl ?? this.avatarUrl),
      authProvider: authProvider ?? this.authProvider,
      isAuthenticated: isAuthenticated ?? this.isAuthenticated,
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
        'email': email,
        'avatar_url': avatarUrl,
        'auth_provider': authProvider,
        'is_authenticated': isAuthenticated ? 1 : 0,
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
        email: map['email'] as String?,
        avatarUrl: map['avatar_url'] as String?,
        authProvider: (map['auth_provider'] as String?) ?? 'guest',
        isAuthenticated: ((map['is_authenticated'] as int?) ?? 0) == 1,
        primaryCurrency: (map['primary_currency'] as String?) ?? 'USD',
        languageCode: (map['language_code'] as String?) ?? 'en',
        pinHash: map['pin_hash'] as String?,
        biometricEnabled: ((map['biometric_enabled'] as int?) ?? 0) == 1,
        createdAt: DateTime.fromMillisecondsSinceEpoch(
          (map['created_at'] as int?) ?? DateTime.now().millisecondsSinceEpoch,
        ),
      );
}
