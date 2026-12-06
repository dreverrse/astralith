import 'dart:io';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';
import 'app_update_service.dart';

class AppAnnouncement {
  const AppAnnouncement({
    required this.id,
    required this.titleId,
    required this.titleEn,
    required this.bodyId,
    required this.bodyEn,
    required this.severity,
    this.actionUrl,
    required this.createdAt,
  });

  final String id;
  final String titleId;
  final String titleEn;
  final String bodyId;
  final String bodyEn;
  final String severity; // 'info' | 'update' | 'warning'
  final String? actionUrl;
  final DateTime createdAt;

  String titleFor(String lang) =>
      lang == 'id' ? (titleId.isNotEmpty ? titleId : titleEn) : (titleEn.isNotEmpty ? titleEn : titleId);

  String bodyFor(String lang) =>
      lang == 'id' ? (bodyId.isNotEmpty ? bodyId : bodyEn) : (bodyEn.isNotEmpty ? bodyEn : bodyId);

  factory AppAnnouncement.fromMap(Map<String, dynamic> map) {
    return AppAnnouncement(
      id: (map['id'] ?? '').toString(),
      titleId: (map['title_id'] as String?) ?? '',
      titleEn: (map['title_en'] as String?) ?? '',
      bodyId: (map['body_id'] as String?) ?? '',
      bodyEn: (map['body_en'] as String?) ?? '',
      severity: (map['severity'] as String?) ?? 'info',
      actionUrl: map['action_url'] as String?,
      createdAt: DateTime.tryParse((map['created_at'] ?? '').toString()) ??
          DateTime.now(),
    );
  }
}

/// Privacy-First Lightweight Telemetry, Error Reporting & Developer Announcements (v2.3.0)
/// - Uses a random anonymous install UUID (never sends balances, transactions, or personal data).
/// - Fails silently when offline or when Supabase is not configured.
class TelemetryService {
  TelemetryService._();
  static final TelemetryService instance = TelemetryService._();

  static const _kInstallId = 'astralith_anon_install_id';
  static const _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(
      encryptedSharedPreferences: true,
      resetOnError: true,
    ),
  );
  static const _uuid = Uuid();

  String? _cachedInstallId;
  DateTime? _lastHeartbeatAt;
  int _errorsReportedThisSession = 0;
  final Set<String> _reportedFingerprints = {};

  SupabaseClient? _tryClient() {
    try {
      return Supabase.instance.client;
    } catch (_) {
      return null;
    }
  }

  Future<String> getInstallId() async {
    if (_cachedInstallId != null && _cachedInstallId!.isNotEmpty) {
      return _cachedInstallId!;
    }
    try {
      final stored = await _storage.read(key: _kInstallId);
      if (stored != null && stored.length >= 8) {
        _cachedInstallId = stored;
        return stored;
      }
      final fresh = _uuid.v4();
      await _storage.write(key: _kInstallId, value: fresh);
      _cachedInstallId = fresh;
      return fresh;
    } catch (_) {
      _cachedInstallId ??= _uuid.v4();
      return _cachedInstallId!;
    }
  }

  String get _platformName {
    if (Platform.isAndroid) return 'android';
    if (Platform.isIOS) return 'ios';
    if (Platform.isLinux) return 'linux';
    if (Platform.isMacOS) return 'macos';
    if (Platform.isWindows) return 'windows';
    return 'other';
  }

  String get _osVersion {
    try {
      final raw = Platform.operatingSystemVersion;
      return raw.length > 60 ? raw.substring(0, 60) : raw;
    } catch (_) {
      return '';
    }
  }

  /// Sends a lightweight anonymous heartbeat (app version, build, language, currency).
  /// Throttled to once every 20 minutes unless [force] is true.
  Future<void> sendHeartbeat({
    required String languageCode,
    required String primaryCurrency,
    required bool isAuthenticated,
    required bool isDemoMode,
    bool force = false,
  }) async {
    final now = DateTime.now();
    if (!force &&
        _lastHeartbeatAt != null &&
        now.difference(_lastHeartbeatAt!) < const Duration(minutes: 20)) {
      return;
    }

    final client = _tryClient();
    if (client == null) return;

    try {
      final installId = await getInstallId();
      final ver = await AppUpdateService().getInstalledVersion();
      await client.rpc<void>(
        'report_app_heartbeat',
        params: {
          'p_install_id': installId,
          'p_app_version': ver.version,
          'p_build_number': ver.buildNumber,
          'p_platform': _platformName,
          'p_os_version': _osVersion,
          'p_language_code': languageCode,
          'p_primary_currency': primaryCurrency,
          'p_is_authenticated': isAuthenticated,
          'p_is_demo_mode': isDemoMode,
        },
      );
      _lastHeartbeatAt = now;
    } catch (_) {
      // Non-fatal: offline or migration not applied yet
    }
  }

  /// Reports an unhandled Flutter/platform error anonymously (throttled & deduplicated).
  Future<void> reportError(
    Object error,
    StackTrace? stack, {
    String context = 'uncaught',
  }) async {
    if (_errorsReportedThisSession >= 6) return;
    final errorType = error.runtimeType.toString();
    final msg = error.toString().trim();
    if (msg.isEmpty) return;

    // Skip harmless transient network/socket errors from flooding the dashboard
    final lowerMsg = msg.toLowerCase();
    if (lowerMsg.contains('socketexception') ||
        lowerMsg.contains('failed host lookup') ||
        lowerMsg.contains('connection closed')) {
      return;
    }

    final fingerprint =
        '$errorType:${msg.length > 80 ? msg.substring(0, 80) : msg}';
    if (_reportedFingerprints.contains(fingerprint)) return;

    final client = _tryClient();
    if (client == null) return;

    _reportedFingerprints.add(fingerprint);
    _errorsReportedThisSession++;

    try {
      final installId = await getInstallId();
      final ver = await AppUpdateService().getInstalledVersion();
      final stackStr = (stack?.toString() ?? '').trim();
      await client.rpc<void>(
        'report_app_error',
        params: {
          'p_install_id': installId,
          'p_app_version': ver.version,
          'p_build_number': ver.buildNumber,
          'p_platform': _platformName,
          'p_error_type': errorType,
          'p_error_message': msg.length > 580 ? msg.substring(0, 580) : msg,
          'p_stack_trace':
              stackStr.length > 2200 ? stackStr.substring(0, 2200) : stackStr,
          'p_context': context,
        },
      );
    } catch (_) {
      // Never throw inside an error reporter
    }
  }

  /// Fetches active broadcast announcements published from the Developer Console.
  Future<List<AppAnnouncement>> fetchActiveAnnouncements() async {
    final client = _tryClient();
    if (client == null) return const [];
    try {
      final rows = await client
          .from('app_announcements')
          .select('id,title_id,title_en,body_id,body_en,severity,action_url,created_at')
          .eq('is_active', true)
          .order('created_at', ascending: false)
          .limit(5);
      return (rows as List)
          .whereType<Map<String, dynamic>>()
          .map(AppAnnouncement.fromMap)
          .toList();
    } catch (_) {
      return const [];
    }
  }
}
