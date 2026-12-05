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

enum GoogleAuthStatus { success, cancelled, needsFallbackPicker }

/// Handles Native Google Sign-In + optional Supabase OAuth token exchange.
/// Gracefully signals [GoogleAuthStatus.needsFallbackPicker] if SHA-1 / OAuth
/// client is not yet registered on a sideloaded APK.
class AuthService {
  static const String _webClientId = String.fromEnvironment(
    'GOOGLE_WEB_CLIENT_ID',
  );

  GoogleSignIn _createClient() {
    return GoogleSignIn(
      scopes: const ['email', 'profile'],
      serverClientId: _webClientId.isNotEmpty ? _webClientId : null,
    );
  }

  Future<GoogleAuthResult> signInWithGoogle({
    bool linkSupabase = false,
  }) async {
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

      return GoogleAuthResult(
        status: GoogleAuthStatus.success,
        displayName: account.displayName ?? _nameFromEmail(account.email),
        email: account.email,
        photoUrl: account.photoUrl,
        idToken: idToken,
        accessToken: accessToken,
      );
    } catch (e) {
      // On sideloaded APKs without Google Cloud SHA-1 / Web Client ID registered,
      // Play Services throws PlatformException(sign_in_failed, ApiException: 10).
      // Signal UI to present the smooth interactive Google Account Sheet instead of failing.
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

  static String _nameFromEmail(String email) {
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
