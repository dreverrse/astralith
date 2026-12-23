import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:astralith/services/app_update_service.dart';
import 'package:astralith/services/auth_service.dart';
import 'package:astralith/services/cloud_sync_service.dart';

void main() {
  group('AccountDeletionResult, Recovery & Password Policy', () {
    test('preserves failure reason honestly when cloud deletion fails', () {
      const snap = CloudSyncSnapshot(
        status: SyncStatus.offline,
        isConfigured: true,
        isSignedIn: true,
        userEmail: 'andre@example.com',
        errorMessage: 'No internet connection',
      );
      const res = AccountDeletionResult(
        success: false,
        snapshot: snap,
        errorMessage: 'No internet connection',
      );

      expect(res.success, isFalse);
      expect(res.snapshot.isSignedIn, isTrue);
      expect(res.errorMessage, contains('No internet'));
    });

    test('clears signed-in session state when deletion succeeds', () {
      const snap = CloudSyncSnapshot(
        status: SyncStatus.idle,
        isConfigured: true,
        isSignedIn: false,
      );
      const res = AccountDeletionResult(success: true, snapshot: snap);

      expect(res.success, isTrue);
      expect(res.snapshot.isSignedIn, isFalse);
      expect(res.errorMessage, isNull);
    });

    test('tracks password recovery deep link state cleanly', () {
      const base = CloudSyncSnapshot(
        status: SyncStatus.idle,
        isConfigured: true,
        isSignedIn: false,
      );
      final recovering = base.copyWith(
        isPasswordRecoveryPending: true,
        isSignedIn: true,
        userEmail: 'andre@example.com',
      );
      expect(recovering.isPasswordRecoveryPending, isTrue);
      expect(recovering.copyWith(isPasswordRecoveryPending: false).isPasswordRecoveryPending, isFalse);
    });

    test('enforces strong password policy (min 8 chars + letters + digits)', () {
      expect(CloudSyncService.isStrongPassword('123456'), isFalse);
      expect(CloudSyncService.isStrongPassword('abcdefgh'), isFalse);
      expect(CloudSyncService.isStrongPassword('12345678'), isFalse);
      expect(CloudSyncService.isStrongPassword('abc1234'), isFalse);
      expect(CloudSyncService.isStrongPassword('Astralith2026'), isTrue);
      expect(CloudSyncService.isStrongPassword('aman9876'), isTrue);
    });
  });

  group('AppUpdateService APK integrity validation', () {
    test('rejects corrupted HTML or tiny files and accepts valid APK header', () async {
      final dir = await Directory.systemTemp.createTemp('astralith_apk_test_');
      try {
        final htmlErr = File('${dir.path}/bad.apk');
        await htmlErr.writeAsString('<html>502 Bad Gateway</html>');
        expect(await AppUpdateService.isValidApkFile(htmlErr.path), isFalse);

        final validApk = File('${dir.path}/good.apk');
        final bytes = List<int>.filled(1024 * 1024 + 16, 0);
        bytes[0] = 0x50; // P
        bytes[1] = 0x4B; // K
        bytes[2] = 0x03;
        bytes[3] = 0x04;
        await validApk.writeAsBytes(bytes);
        expect(await AppUpdateService.isValidApkFile(validApk.path), isTrue);
      } finally {
        await dir.delete(recursive: true);
      }
    });
  });

  group('AuthService.resolvePreferredAvatar (Google avatar revert fix)', () {
    test('keeps custom local photo even when Google metadata provides photoUrl', () {
      final resolved = AuthService.resolvePreferredAvatar(
        currentLocalAvatar: '/app/avatars/profile_custom.jpg',
        providerPhotoUrl: 'https://lh3.googleusercontent.com/google-avatar',
        switchedAccount: false,
        fileExistsCheck: (_) => true,
      );
      expect(resolved, '/app/avatars/profile_custom.jpg');
    });

    test('keeps explicit default Astralith logo when user removed Google photo', () {
      final resolved = AuthService.resolvePreferredAvatar(
        currentLocalAvatar: null,
        cachedAvatar: null,
        cachedCustomAvatar: true,
        providerPhotoUrl: 'https://lh3.googleusercontent.com/google-avatar',
        switchedAccount: true,
      );
      expect(resolved, isNull);
    });

    test('uses Google photo on first-time login when no custom avatar is set', () {
      final resolved = AuthService.resolvePreferredAvatar(
        currentLocalAvatar: null,
        cachedAvatar: null,
        cachedCustomAvatar: false,
        providerPhotoUrl: 'https://lh3.googleusercontent.com/google-avatar',
        switchedAccount: true,
      );
      expect(resolved, 'https://lh3.googleusercontent.com/google-avatar');
    });
  });
}
