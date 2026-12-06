import 'package:astralith/services/app_update_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AppUpdateService semver comparison', () {
    test('detects newer major, minor, and patch versions', () {
      expect(
        AppUpdateService.isNewerVersion(
          currentVersion: '1.16.0',
          remoteVersion: '1.16.1',
        ),
        isTrue,
      );
      expect(
        AppUpdateService.isNewerVersion(
          currentVersion: '1.9.9',
          remoteVersion: 'v1.16.0',
        ),
        isTrue,
      );
      expect(
        AppUpdateService.isNewerVersion(
          currentVersion: '1.16.0',
          remoteVersion: '2.0.0',
        ),
        isTrue,
      );
    });

    test('returns false for equal or older versions', () {
      expect(
        AppUpdateService.isNewerVersion(
          currentVersion: '1.16.0',
          remoteVersion: '1.16.0',
        ),
        isFalse,
      );
      expect(
        AppUpdateService.isNewerVersion(
          currentVersion: '1.16.0',
          remoteVersion: 'v1.15.9',
        ),
        isFalse,
      );
    });

    test('uses buildNumber tie-breaker on identical semver', () {
      expect(
        AppUpdateService.isNewerVersion(
          currentVersion: '1.16.0',
          remoteVersion: '1.16.0',
          currentBuild: 22,
          remoteBuild: 23,
        ),
        isTrue,
      );
      expect(
        AppUpdateService.isNewerVersion(
          currentVersion: '1.16.0',
          remoteVersion: '1.16.0',
          currentBuild: 22,
          remoteBuild: 22,
        ),
        isFalse,
      );
    });

    test('identifies direct APK vs browser release URLs', () {
      const apkRelease = AppReleaseInfo(
        version: '1.17.0',
        downloadUrl: 'https://example.com/astralith-v1.17.0.apk',
      );
      const storeRelease = AppReleaseInfo(
        version: '1.17.0',
        downloadUrl: 'https://play.google.com/store/apps/details?id=com.astralith.astralith',
      );
      expect(apkRelease.isDirectApk, isTrue);
      expect(storeRelease.isDirectApk, isFalse);
    });
  });
}
