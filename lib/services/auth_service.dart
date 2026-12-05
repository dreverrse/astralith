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

  /// Persists synced profile metadata per Google account so re-login restores
  /// display name and custom/Google profile photo immediately.
  Future<void> saveSyncedProfileSnapshot({
    required String email,
    required String name,
    String? avatarUrl,
  }) async {
    try {
      final payload = jsonEncode({
        'name': name,
        'avatarUrl': avatarUrl,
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

  Future<GoogleAuthResult> signInWithGoogle({
    bool linkSupabase = false,
  }) async {
    // 1. Try native Google Play Services GoogleSignIn (returns real photoUrl + idToken)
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
        // Proceed with Google profile identity even if serverClientId wasn't set
      }

      if (linkSupabase && idToken != null && idToken.isNotEmpty) {
        try {
          await Supabase.instance.client.auth.signInWithIdToken(
            provider: OAuthProvider.google,
            idToken: idToken,
            accessToken: accessToken,
          );
        } catch (_) {
          // Keep offline-first login smooth even if cloud auth fails
        }
      }

      final cached = await loadSyncedProfileSnapshot(account.email);
      final resolvedName = (cached?['name'] as String?)?.trim().isNotEmpty == true
          ? cached!['name'] as String
          : (account.displayName ?? nameFromEmail(account.email));
      final resolvedAvatar = (cached?['avatarUrl'] as String?)?.isNotEmpty == true
          ? cached!['avatarUrl'] as String
          : account.photoUrl;

      return GoogleAuthResult(
        status: GoogleAuthStatus.success,
        displayName: resolvedName,
        email: account.email,
        photoUrl: resolvedAvatar,
        idToken: idToken,
        accessToken: accessToken,
      );
    } catch (e) {
      // 2. If Supabase is configured, launch REAL Supabase Google OAuth via browser
      // + Android deep link callback (com.astralith.app://login-callback) — works on
      // EVERY sideloaded APK with zero Google Play Services SHA-1 setup required!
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
        } catch (_) {
          // Fall through to Android native account picker if OAuth fails
        }
      }

      // 3. On sideloaded APKs where Play Services throws ApiException: 10 (SHA-1 not registered),
      // invoke Android's native system Google Account Picker so user signs in with 1 tap!
      if (Platform.isAndroid) {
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
