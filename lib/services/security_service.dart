import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';

class DeviceIntegrityReport {
  const DeviceIntegrityReport({
    required this.isSecure,
    this.isRooted = false,
    this.isDebuggerAttached = false,
    this.isTestKeys = false,
  });

  final bool isSecure;
  final bool isRooted;
  final bool isDebuggerAttached;
  final bool isTestKeys;
}

/// Hardened Biometric, Stretched 6-Digit PIN, Brute-Force Lockout,
/// FLAG_SECURE Screen Protection & Device Integrity Service.
class SecurityService {
  SecurityService({LocalAuthentication? localAuth})
      : _localAuth = localAuth ?? LocalAuthentication();

  final LocalAuthentication _localAuth;
  static const _channel = MethodChannel('com.astralith/security');
  static const _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(
      encryptedSharedPreferences: true,
      resetOnError: true,
    ),
  );

  static const _legacyPinSalt = 'astralith::pin::v1::';
  static const _v2PinSalt = 'astralith::pin::v2::hmac-iterated::';
  static const _v2Rounds = 10000;
  static const _kFailedCount = 'astralith_pin_failed_cnt';
  static const _kLockUntilMs = 'astralith_pin_lock_until_ms';

  /// Stretches a 6-digit PIN with 10,000 rounds of iterated HMAC-SHA256.
  String hashPin(String pin) {
    final key = utf8.encode('$_v2PinSalt$pin');
    final hmac = Hmac(sha256, key);
    List<int> block = hmac.convert(utf8.encode('astralith:pin:block:0')).bytes;
    for (int i = 1; i < _v2Rounds; i++) {
      block = hmac.convert(block).bytes;
    }
    return 'v2:${base64Url.encode(block)}';
  }

  String _legacyHashPin(String pin) {
    final bytes = utf8.encode('$_legacyPinSalt$pin');
    return sha256.convert(bytes).toString();
  }

  /// Constant-time string comparison to prevent timing side-channel leaks.
  bool _constantTimeEquals(String a, String b) {
    final ba = utf8.encode(a);
    final bb = utf8.encode(b);
    if (ba.length != bb.length) return false;
    int diff = 0;
    for (int i = 0; i < ba.length; i++) {
      diff |= ba[i] ^ bb[i];
    }
    return diff == 0;
  }

  /// Verifies both hardened v2 stretched PIN hashes and legacy v1 hashes seamlessly.
  bool verifyPin(String pin, String storedHash) {
    if (storedHash.isEmpty) return false;
    if (storedHash.startsWith('v2:')) {
      return _constantTimeEquals(hashPin(pin), storedHash);
    }
    return _constantTimeEquals(_legacyHashPin(pin), storedHash);
  }

  /// Returns remaining brute-force lockout seconds (0 if unlocked).
  Future<int> getLockoutRemainingSeconds() async {
    try {
      final raw = await _storage.read(key: _kLockUntilMs);
      final untilMs = int.tryParse(raw ?? '') ?? 0;
      final nowMs = DateTime.now().millisecondsSinceEpoch;
      if (untilMs <= nowMs) return 0;
      return ((untilMs - nowMs) / 1000).ceil();
    } catch (_) {
      return 0;
    }
  }

  /// Records a failed PIN attempt and applies exponential lockout after 5 failures.
  Future<int> recordFailedPinAttempt() async {
    try {
      final rawCnt = await _storage.read(key: _kFailedCount);
      final nextCnt = (int.tryParse(rawCnt ?? '') ?? 0) + 1;
      await _storage.write(key: _kFailedCount, value: '$nextCnt');

      int lockSeconds = 0;
      if (nextCnt >= 10) {
        lockSeconds = 300;
      } else if (nextCnt >= 8) {
        lockSeconds = 120;
      } else if (nextCnt >= 5) {
        lockSeconds = 30;
      }
      if (lockSeconds > 0) {
        final until =
            DateTime.now().millisecondsSinceEpoch + (lockSeconds * 1000);
        await _storage.write(key: _kLockUntilMs, value: '$until');
      }
      return lockSeconds;
    } catch (_) {
      return 0;
    }
  }

  Future<void> clearFailedPinAttempts() async {
    try {
      await _storage.delete(key: _kFailedCount);
      await _storage.delete(key: _kLockUntilMs);
    } catch (_) {}
  }

  /// Enables or disables Android FLAG_SECURE (blocks screenshots & screen recording).
  Future<void> setScreenSecure(bool enabled) async {
    if (!Platform.isAndroid) return;
    try {
      await _channel.invokeMethod<bool>('setScreenSecure', {
        'enabled': enabled,
      });
    } catch (_) {}
  }

  /// Runs native Android root / debugger / test-keys integrity diagnostics.
  Future<DeviceIntegrityReport> checkDeviceIntegrity() async {
    if (!Platform.isAndroid) {
      return const DeviceIntegrityReport(isSecure: true);
    }
    try {
      final map = await _channel.invokeMapMethod<String, dynamic>(
        'checkDeviceIntegrity',
      );
      if (map == null) return const DeviceIntegrityReport(isSecure: true);
      return DeviceIntegrityReport(
        isSecure: (map['isSecure'] as bool?) ?? true,
        isRooted: (map['isRooted'] as bool?) ?? false,
        isDebuggerAttached: (map['isDebuggerAttached'] as bool?) ?? false,
        isTestKeys: (map['isTestKeys'] as bool?) ?? false,
      );
    } catch (_) {
      return const DeviceIntegrityReport(isSecure: true);
    }
  }

  Future<bool> isBiometricAvailable() async {
    try {
      final canCheck = await _localAuth.canCheckBiometrics;
      final isSupported = await _localAuth.isDeviceSupported();
      return canCheck || isSupported;
    } catch (_) {
      return false;
    }
  }

  Future<bool> authenticateWithBiometrics({required String reason}) async {
    try {
      return await _localAuth.authenticate(
        localizedReason: reason,
        options: const AuthenticationOptions(
          biometricOnly: true,
          stickyAuth: true,
        ),
      );
    } catch (_) {
      return false;
    }
  }
}
