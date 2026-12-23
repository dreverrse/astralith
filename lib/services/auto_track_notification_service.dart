import 'dart:async';
import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'notification_transaction_parser.dart';

/// User consent & filter preferences for Notification Auto-Track.
class AutoTrackSettings {
  const AutoTrackSettings({
    this.enabled = false,
    this.autoCommit = false,
    this.trackBanks = true,
    this.trackEWallets = true,
    this.trackInvestments = true,
    this.trackAllApps = true,
  });

  final bool enabled;

  /// When true, detected transactions are immediately saved into Astralith.
  /// When false, they enter the Pending Inbox for 1-tap user confirmation.
  final bool autoCommit;
  final bool trackBanks;
  final bool trackEWallets;
  final bool trackInvestments;
  final bool trackAllApps;

  AutoTrackSettings copyWith({
    bool? enabled,
    bool? autoCommit,
    bool? trackBanks,
    bool? trackEWallets,
    bool? trackInvestments,
    bool? trackAllApps,
  }) {
    return AutoTrackSettings(
      enabled: enabled ?? this.enabled,
      autoCommit: autoCommit ?? this.autoCommit,
      trackBanks: trackBanks ?? this.trackBanks,
      trackEWallets: trackEWallets ?? this.trackEWallets,
      trackInvestments: trackInvestments ?? this.trackInvestments,
      trackAllApps: trackAllApps ?? this.trackAllApps,
    );
  }

  Map<String, dynamic> toJson() => {
        'enabled': enabled,
        'autoCommit': autoCommit,
        'trackBanks': trackBanks,
        'trackEWallets': trackEWallets,
        'trackInvestments': trackInvestments,
        'trackAllApps': trackAllApps,
      };

  factory AutoTrackSettings.fromJson(Map<String, dynamic> map) {
    return AutoTrackSettings(
      enabled: (map['enabled'] as bool?) ?? false,
      autoCommit: (map['autoCommit'] as bool?) ?? false,
      trackBanks: (map['trackBanks'] as bool?) ?? true,
      trackEWallets: (map['trackEWallets'] as bool?) ?? true,
      trackInvestments: (map['trackInvestments'] as bool?) ?? true,
      trackAllApps: (map['trackAllApps'] as bool?) ?? true,
    );
  }
}

/// Bridge to Android's NotificationListenerService + local persistence for pending review queue.
class AutoTrackNotificationService {
  AutoTrackNotificationService._();
  static final AutoTrackNotificationService instance =
      AutoTrackNotificationService._();

  static const _methodChannel = MethodChannel('com.astralith/auto_track');
  static const _eventChannel = EventChannel('com.astralith/auto_track_events');

  static const _settingsKey = 'astralith_auto_track_settings_v1';
  static const _pendingKey = 'astralith_auto_track_pending_v1';
  static const _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(
      encryptedSharedPreferences: true,
      resetOnError: true,
    ),
  );

  Stream<RawNotificationEvent>? _liveStream;

  /// Live stream of financial notification events while Astralith is open.
  Stream<RawNotificationEvent> get eventStream {
    _liveStream ??= _eventChannel.receiveBroadcastStream().map((event) {
      if (event is Map) {
        return RawNotificationEvent.fromMap(event);
      }
      return RawNotificationEvent(
        id: 'ntf_${DateTime.now().millisecondsSinceEpoch}',
        packageName: '',
        sourceCategory: 'other',
        title: '',
        text: '',
        timestamp: DateTime.now(),
      );
    }).where((e) => e.title.isNotEmpty || e.text.isNotEmpty);
    return _liveStream!;
  }

  Future<bool> isPermissionGranted() async {
    try {
      final res =
          await _methodChannel.invokeMethod<bool>('isPermissionGranted');
      return res ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> openPermissionSettings() async {
    try {
      final res =
          await _methodChannel.invokeMethod<bool>('openPermissionSettings');
      return res ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> syncNativeConfig(AutoTrackSettings settings) async {
    try {
      await _methodChannel.invokeMethod<bool>('setConfig', {
        'enabled': settings.enabled,
        'trackBanks': settings.trackBanks,
        'trackEWallets': settings.trackEWallets,
        'trackInvestments': settings.trackInvestments,
        'trackAllApps': settings.trackAllApps,
      });
    } catch (_) {
      // Non-Android / test environment
    }
  }

  Future<List<RawNotificationEvent>> drainNativePendingQueue() async {
    try {
      final rawList =
          await _methodChannel.invokeMethod<List<dynamic>>('getPendingQueue');
      if (rawList == null) return const [];
      return rawList
          .whereType<Map<dynamic, dynamic>>()
          .map(RawNotificationEvent.fromMap)
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<AutoTrackSettings> loadSettings() async {
    try {
      final raw = await _storage.read(key: _settingsKey);
      if (raw == null || raw.isEmpty) return const AutoTrackSettings();
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return AutoTrackSettings.fromJson(decoded);
      }
    } catch (_) {}
    return const AutoTrackSettings();
  }

  Future<void> saveSettings(AutoTrackSettings settings) async {
    try {
      await _storage.write(
        key: _settingsKey,
        value: jsonEncode(settings.toJson()),
      );
    } catch (_) {}
    await syncNativeConfig(settings);
  }

  Future<List<DetectedNotificationTx>> loadPendingInbox() async {
    try {
      final raw = await _storage.read(key: _pendingKey);
      if (raw == null || raw.isEmpty) return const [];
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        return decoded
            .whereType<Map<String, dynamic>>()
            .map(DetectedNotificationTx.fromJson)
            .toList();
      }
    } catch (_) {}
    return const [];
  }

  Future<void> savePendingInbox(List<DetectedNotificationTx> items) async {
    try {
      final trimmed = items.take(40).map((e) => e.toJson()).toList();
      await _storage.write(key: _pendingKey, value: jsonEncode(trimmed));
    } catch (_) {}
  }

  Future<void> clearAll() async {
    try {
      await _storage.delete(key: _settingsKey);
      await _storage.delete(key: _pendingKey);
    } catch (_) {}
    await syncNativeConfig(const AutoTrackSettings());
  }
}
