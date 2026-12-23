import 'dart:convert';
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class GoogleAuthResult {
  const GoogleAuthResult({
    required this.status,
    this.displayName,
    this.email,
    this.photoUrl,
    this.idToken,
    this.accessToken,
    this.message,
  });

  final GoogleAuthStatus status;
  final String? displayName;
  final String? email;
  final String? photoUrl;
  final String? idToken;
  final String? accessToken;
  final String? message;
}

enum GoogleAuthStatus { success, oauthRedirected, cancelled, needsFallbackPicker }

/// Handles instant Native Google Sign-In + real Supabase Google OAuth Deep Link
/// + Android System Google Account Picker + encrypted local profile sync.
class AuthService {
  static const String _webClientId = String.fromEnvironment(
    'GOOGLE_WEB_CLIENT_ID',
  );
  static const String oauthRedirectUrl = 'com.astralith.app://login-callback';

  static const _accountChannel = MethodChannel('com.astralith/google_account');
  static const _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(
      encryptedSharedPreferences: true,
      resetOnError: true,
    ),
  );

  static String _profileCacheKey(String email) =>
      'astralith_google_profile_${email.trim().toLowerCase()}';

  GoogleSignIn _createClient() {
    return GoogleSignIn(
      scopes: const ['email', 'profile'],
      serverClientId: _webClientId.isNotEmpty ? _webClientId : null,
    );
  }

  /// Resolves which avatar should win between the user's custom local choice
  /// (saved snapshot / existing local file) and the OAuth provider's remote photoUrl.
  /// - Custom local file or explicit "use default logo" (`customAvatar == true`) ALWAYS wins!
  /// - Remote provider photo is only used when the user hasn't customized their avatar yet.
  static String? resolvePreferredAvatar({
    String? currentLocalAvatar,
    String? cachedAvatar,
    bool cachedCustomAvatar = false,
    String? providerPhotoUrl,
    bool switchedAccount = false,
    bool Function(String path)? fileExistsCheck,
  }) {
    final checkExists = fileExistsCheck ?? (p) => File(p).existsSync();

    bool isValidLocalFile(String? p) {
      if (p == null) return false;
      final t = p.trim();
      if (t.isEmpty || t.startsWith('http://') || t.startsWith('https://')) {
        return false;
      }
      return checkExists(t);
    }

    // 1. Same active session with an existing custom local photo -> NEVER overwrite!
    if (!switchedAccount && isValidLocalFile(currentLocalAvatar)) {
      return currentLocalAvatar!.trim();
    }

    // 2. Explicit custom avatar preference stored for this email -> ALWAYS respect it!
    if (cachedCustomAvatar) {
      if (cachedAvatar == null || cachedAvatar.trim().isEmpty) {
        return null; // User explicitly removed photo -> use default Astralith logo
      }
      final t = cachedAvatar.trim();
      if (t.startsWith('http://') || t.startsWith('https://') || checkExists(t)) {
        return t;
      }
    } else if (isValidLocalFile(cachedAvatar)) {
      return cachedAvatar!.trim();
    }

    // 3. Otherwise fall back to provider photo (first-time Google login) or current non-switched avatar
    if (providerPhotoUrl != null && providerPhotoUrl.trim().isNotEmpty) {
      return providerPhotoUrl.trim();
    }
    return switchedAccount ? null : currentLocalAvatar;
  }

  /// Persists synced profile metadata per account so re-login & token refreshes
  /// NEVER overwrite custom display name or custom/default profile photo.
  Future<void> saveSyncedProfileSnapshot({
    required String email,
    required String name,
    String? avatarUrl,
    bool customAvatar = false,
  }) async {
    try {
      final existing = await loadSyncedProfileSnapshot(email);
      final isCustom =
          customAvatar || (existing?['customAvatar'] as bool?) == true;
      final payload = jsonEncode({
        'name': name,
        'avatarUrl': avatarUrl,
        'customAvatar': isCustom,
        'syncedAt': DateTime.now().millisecondsSinceEpoch,
      });
      await _storage.write(key: _profileCacheKey(email), value: payload);
    } catch (_) {
      // Non-fatal
    }
  }

  Future<Map<String, dynamic>?> loadSyncedProfileSnapshot(String email) async {
    try {
      final raw = await _storage.read(key: _profileCacheKey(email));
      if (raw == null || raw.isEmpty) return null;
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) return decoded;
    } catch (_) {
      // Non-fatal
    }
    return null;
  }

  Future<void> clearAllCachedProfileSnapshots() async {
    try {
      final all = await _storage.readAll();
      for (final key in all.keys) {
        if (key.startsWith('astralith_google_profile_')) {
          await _storage.delete(key: key);
        }
      }
    } catch (_) {
      // Non-fatal
    }
  }

  Future<GoogleAuthResult> signInWithGoogle({
    bool linkSupabase = false,
  }) async {
    // 1. When Supabase Cloud is configured and GOOGLE_WEB_CLIENT_ID is not bundled,
    // launch REAL Supabase Google OAuth via browser + Android deep link callback
    // (com.astralith.app://login-callback) FIRST so we ALWAYS obtain a live Supabase JWT!
    if (linkSupabase && _webClientId.isEmpty) {
      try {
        final launched = await Supabase.instance.client.auth.signInWithOAuth(
          OAuthProvider.google,
          redirectTo: oauthRedirectUrl,
          authScreenLaunchMode: LaunchMode.externalApplication,
        );
        if (launched) {
          return const GoogleAuthResult(
            status: GoogleAuthStatus.oauthRedirected,
          );
        }
      } catch (e) {
        return GoogleAuthResult(
          status: GoogleAuthStatus.needsFallbackPicker,
          message: e.toString(),
        );
      }
    }

    // 2. Try native Google Play Services GoogleSignIn (returns real photoUrl + idToken when webClientId set)
    try {
      final client = _createClient();
      final account = await client.signIn();
      if (account == null) {
        return const GoogleAuthResult(status: GoogleAuthStatus.cancelled);
      }

      String? idToken;
      String? accessToken;
      try {
        final auth = await account.authentication;
        idToken = auth.idToken;
        accessToken = auth.accessToken;
      } catch (_) {
        // Proceed below
      }

      if (linkSupabase) {
        if (idToken != null && idToken.isNotEmpty) {
          await Supabase.instance.client.auth.signInWithIdToken(
            provider: OAuthProvider.google,
            idToken: idToken,
            accessToken: accessToken,
          );
        } else {
          // No ID token -> fall back to real Supabase OAuth browser flow so session is live
          final launched = await Supabase.instance.client.auth.signInWithOAuth(
            OAuthProvider.google,
            redirectTo: oauthRedirectUrl,
            authScreenLaunchMode: LaunchMode.externalApplication,
          );
          if (launched) {
            return const GoogleAuthResult(
              status: GoogleAuthStatus.oauthRedirected,
            );
          }
        }
      }

      final cached = await loadSyncedProfileSnapshot(account.email);
      final resolvedName = (cached?['name'] as String?)?.trim().isNotEmpty == true
          ? cached!['name'] as String
          : (account.displayName ?? nameFromEmail(account.email));
      final resolvedAvatar = resolvePreferredAvatar(
        cachedAvatar: cached?['avatarUrl'] as String?,
        cachedCustomAvatar: (cached?['customAvatar'] as bool?) == true,
        providerPhotoUrl: account.photoUrl,
        switchedAccount: true,
      );

      return GoogleAuthResult(
        status: GoogleAuthStatus.success,
        displayName: resolvedName,
        email: account.email,
        photoUrl: resolvedAvatar,
        idToken: idToken,
        accessToken: accessToken,
      );
    } catch (e) {
      if (linkSupabase) {
        try {
          final launched = await Supabase.instance.client.auth.signInWithOAuth(
            OAuthProvider.google,
            redirectTo: oauthRedirectUrl,
            authScreenLaunchMode: LaunchMode.externalApplication,
          );
          if (launched) {
            return const GoogleAuthResult(
              status: GoogleAuthStatus.oauthRedirected,
            );
          }
        } catch (oauthErr) {
          return GoogleAuthResult(
            status: GoogleAuthStatus.needsFallbackPicker,
            message: oauthErr.toString(),
          );
        }
      }

      // Offline-only mode fallback (when Supabase is NOT configured)
      if (!linkSupabase && Platform.isAndroid) {
        try {
          final res = await _accountChannel.invokeMapMethod<String, dynamic>(
            'pickGoogleAccount',
          );
          final status = res?['status'] as String?;
          if (status == 'ok') {
            final email = (res?['email'] as String?)?.trim() ?? '';
            if (email.isNotEmpty) {
              final cached = await loadSyncedProfileSnapshot(email);
              final resolvedName =
                  (cached?['name'] as String?)?.trim().isNotEmpty == true
                      ? cached!['name'] as String
                      : nameFromEmail(email);
              final resolvedAvatar = cached?['avatarUrl'] as String?;
              return GoogleAuthResult(
                status: GoogleAuthStatus.success,
                displayName: resolvedName,
                email: email,
                photoUrl: resolvedAvatar,
              );
            }
          } else if (status == 'cancelled') {
            return const GoogleAuthResult(status: GoogleAuthStatus.cancelled);
          }
        } catch (_) {
          // Fall through to fallback sheet
        }
      }

      return GoogleAuthResult(
        status: GoogleAuthStatus.needsFallbackPicker,
        message: e.toString(),
      );
    }
  }

  Future<void> signOutGoogle() async {
    try {
      await _createClient().signOut();
    } catch (_) {
      // Safe no-op
    }
  }

  static String nameFromEmail(String email) {
    final prefix = email.split('@').first;
    if (prefix.isEmpty) return 'Astralith User';
    return prefix
        .split(RegExp(r'[._-]+'))
        .where((s) => s.isNotEmpty)
        .map((s) => s[0].toUpperCase() + s.substring(1))
        .join(' ');
  }

  static String handleFromEmail(String email) {
    final clean = email
        .split('@')
        .first
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9_]'), '');
    return '@${clean.isEmpty ? 'astralith' : clean}';
  }
}
