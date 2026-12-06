import 'dart:convert';
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

enum UpdateCheckStatus { available, upToDate, unavailable }

class AppReleaseInfo {
  const AppReleaseInfo({
    required this.version,
    required this.downloadUrl,
    this.buildNumber,
    this.releaseNotes = '',
    this.isMandatory = false,
    this.source = 'github',
    this.publishedAt,
  });

  final String version;
  final int? buildNumber;
  final String downloadUrl;
  final String releaseNotes;
  final bool isMandatory;
  final String source;
  final DateTime? publishedAt;

  bool get isDirectApk =>
      downloadUrl.toLowerCase().contains('.apk') ||
      downloadUrl.toLowerCase().contains('/releases/download/');
}

class UpdateCheckResult {
  const UpdateCheckResult({
    required this.status,
    required this.installedVersion,
    required this.installedBuild,
    this.release,
    this.errorMessage,
  });

  final UpdateCheckStatus status;
  final String installedVersion;
  final int installedBuild;
  final AppReleaseInfo? release;
  final String? errorMessage;

  bool get hasUpdate => status == UpdateCheckStatus.available && release != null;
}

class ApkInstallResult {
  const ApkInstallResult({required this.status, this.message});

  final String status; // 'launched' | 'permission_required' | 'browser_opened' | 'error'
  final String? message;
}

/// Multi-source In-App Self-Updater for Astralith:
/// 1. Checks official Vercel feed (`https://astralith-web-theta.vercel.app/version.json`) FIRST — auto-updated on every CI build.
/// 2. Falls back to Supabase `public.app_releases` table.
/// 3. Falls back to public GitHub Releases API (`dreverrse/astralith-web`).
/// 4. Sends a native Android status-bar notification once per new release & installs APK via FileProvider.
class AppUpdateService {
  static const String fallbackAppVersion = '2.1.2';
  static const int fallbackBuildNumber = 26;

  static const String _vercelFeedUrl = String.fromEnvironment(
    'UPDATE_FEED_URL',
    defaultValue: 'https://astralith-web-theta.vercel.app/version.json',
  );

  static const String _githubRepo = String.fromEnvironment(
    'UPDATE_REPO',
    defaultValue: 'dreverrse/astralith-web',
  );

  static const _channel = MethodChannel('com.astralith/app_updater');
  static const _remindersChannel = MethodChannel('com.astralith/reminders');
  static const _kNotifiedVersion = 'astralith_notified_update_ver';
  static const _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(
      encryptedSharedPreferences: true,
      resetOnError: true,
    ),
  );

  /// Parses semantic versions like "v1.16.0", "1.16.0+22", "1.2.3-beta" into [major, minor, patch].
  static List<int> parseSemver(String raw) {
    final clean = raw
        .trim()
        .replaceFirst(RegExp(r'^[vV]'), '')
        .split('+')
        .first
        .split('-')
        .first;
    final parts = clean.split('.');
    return List<int>.generate(3, (i) {
      if (i >= parts.length) return 0;
      return int.tryParse(parts[i].replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
    });
  }

  /// Returns true when [remoteVersion] (or [remoteBuild] on equal semver) is strictly newer.
  static bool isNewerVersion({
    required String currentVersion,
    required String remoteVersion,
    int? currentBuild,
    int? remoteBuild,
  }) {
    final cur = parseSemver(currentVersion);
    final rem = parseSemver(remoteVersion);
    for (int i = 0; i < 3; i++) {
      if (rem[i] > cur[i]) return true;
      if (rem[i] < cur[i]) return false;
    }
    if (currentBuild != null && remoteBuild != null) {
      return remoteBuild > currentBuild;
    }
    return false;
  }

  Future<({String version, int buildNumber})> getInstalledVersion() async {
    if (Platform.isAndroid) {
      try {
        final res = await _channel.invokeMapMethod<String, dynamic>(
          'getAppVersion',
        );
        final ver = (res?['version'] as String?)?.trim();
        final build = (res?['buildNumber'] as num?)?.toInt();
        if (ver != null && ver.isNotEmpty) {
          return (
            version: ver,
            buildNumber: build ?? fallbackBuildNumber,
          );
        }
      } catch (_) {
        // Fallback below
      }
    }
    return (version: fallbackAppVersion, buildNumber: fallbackBuildNumber);
  }

  Future<UpdateCheckResult> checkForUpdate({
    required String languageCode,
  }) async {
    final installed = await getInstalledVersion();

    // 1. Primary: Official Vercel version.json (auto-published by CI on every release)
    final vercelRelease = await _fetchFromVercelJson(languageCode: languageCode);
    if (vercelRelease != null) {
      final newer = isNewerVersion(
        currentVersion: installed.version,
        remoteVersion: vercelRelease.version,
        currentBuild: installed.buildNumber,
        remoteBuild: vercelRelease.buildNumber,
      );
      if (newer) {
        await notifyUpdateAvailableOnce(
          release: vercelRelease,
          languageCode: languageCode,
        );
      }
      return UpdateCheckResult(
        status: newer ? UpdateCheckStatus.available : UpdateCheckStatus.upToDate,
        installedVersion: installed.version,
        installedBuild: installed.buildNumber,
        release: vercelRelease,
      );
    }

    // 2. Fallback: Supabase public.app_releases
    final supaRelease = await _fetchFromSupabase(languageCode: languageCode);
    if (supaRelease != null) {
      final newer = isNewerVersion(
        currentVersion: installed.version,
        remoteVersion: supaRelease.version,
        currentBuild: installed.buildNumber,
        remoteBuild: supaRelease.buildNumber,
      );
      if (newer) {
        await notifyUpdateAvailableOnce(
          release: supaRelease,
          languageCode: languageCode,
        );
      }
      return UpdateCheckResult(
        status: newer ? UpdateCheckStatus.available : UpdateCheckStatus.upToDate,
        installedVersion: installed.version,
        installedBuild: installed.buildNumber,
        release: supaRelease,
      );
    }

    // 3. Fallback: Public GitHub Releases API
    final ghRelease = await _fetchFromGitHub();
    if (ghRelease != null) {
      final newer = isNewerVersion(
        currentVersion: installed.version,
        remoteVersion: ghRelease.version,
        currentBuild: installed.buildNumber,
        remoteBuild: ghRelease.buildNumber,
      );
      if (newer) {
        await notifyUpdateAvailableOnce(
          release: ghRelease,
          languageCode: languageCode,
        );
      }
      return UpdateCheckResult(
        status: newer ? UpdateCheckStatus.available : UpdateCheckStatus.upToDate,
        installedVersion: installed.version,
        installedBuild: installed.buildNumber,
        release: ghRelease,
      );
    }

    return UpdateCheckResult(
      status: UpdateCheckStatus.unavailable,
      installedVersion: installed.version,
      installedBuild: installed.buildNumber,
    );
  }

  /// Sends a native Android status-bar notification ONCE per newly published version.
  Future<void> notifyUpdateAvailableOnce({
    required AppReleaseInfo release,
    required String languageCode,
  }) async {
    if (!Platform.isAndroid) return;
    final verKey = '${release.version}+${release.buildNumber ?? 0}';
    try {
      final already = await _storage.read(key: _kNotifiedVersion);
      if (already == verKey) return;
      final isId = languageCode.toLowerCase() == 'id';
      await _remindersChannel.invokeMethod<bool>('showUpdateNotification', {
        'title': isId
            ? 'Pembaruan Astralith v${release.version} Tersedia'
            : 'Astralith v${release.version} Update Available',
        'body': isId
            ? 'Versi terbaru sudah siap. Ketuk untuk membuka Astralith dan pasang langsung.'
            : 'A newer version is ready. Tap to open Astralith and install in one tap.',
      });
      await _storage.write(key: _kNotifiedVersion, value: verKey);
    } catch (_) {
      // Non-fatal
    }
  }

  Future<AppReleaseInfo?> _fetchFromVercelJson({
    required String languageCode,
  }) async {
    final httpClient = HttpClient()
      ..connectionTimeout = const Duration(seconds: 10);
    try {
      final base = Uri.parse(_vercelFeedUrl);
      final uri = base.replace(
        queryParameters: {
          ...base.queryParameters,
          't': DateTime.now().millisecondsSinceEpoch.toString(),
        },
      );
      final req = await httpClient.getUrl(uri);
      req.headers.set(HttpHeaders.cacheControlHeader, 'no-cache');
      req.headers.set(HttpHeaders.userAgentHeader, 'Astralith-App-Updater');
      final res = await req.close().timeout(const Duration(seconds: 12));
      if (res.statusCode != 200) return null;

      final body = await res.transform(utf8.decoder).join();
      final decoded = jsonDecode(body);
      if (decoded is! Map<String, dynamic>) return null;

      final version = ((decoded['version'] as String?) ?? '').trim();
      final downloadUrl =
          ((decoded['downloadUrl'] as String?) ?? '').replaceAll(RegExp(r'\s+'), '');
      if (version.isEmpty || downloadUrl.isEmpty) return null;

      final isId = languageCode.toLowerCase() == 'id';
      final notesId = (decoded['changelogId'] as String?)?.trim() ?? '';
      final notesEn = (decoded['changelogEn'] as String?)?.trim() ?? '';
      final notes = isId
          ? (notesId.isNotEmpty ? notesId : notesEn)
          : (notesEn.isNotEmpty ? notesEn : notesId);

      return AppReleaseInfo(
        version: version.replaceFirst(RegExp(r'^[vV]'), ''),
        buildNumber: (decoded['buildNumber'] as num?)?.toInt(),
        downloadUrl: downloadUrl,
        releaseNotes: notes,
        isMandatory: (decoded['isMandatory'] as bool?) ?? false,
        source: 'vercel',
        publishedAt:
            DateTime.tryParse((decoded['publishedAt'] as String?) ?? ''),
      );
    } catch (_) {
      return null;
    } finally {
      httpClient.close(force: true);
    }
  }

  Future<AppReleaseInfo?> _fetchFromSupabase({
    required String languageCode,
  }) async {
    try {
      final client = Supabase.instance.client;
      final rows = await client
          .from('app_releases')
          .select()
          .order('build_number', ascending: false)
          .limit(1);
      if (rows.isEmpty) return null;
      final row = rows.first;
      final version = ((row['version'] as String?) ?? '').trim();
      final downloadUrl =
          ((row['download_url'] as String?) ?? '').replaceAll(RegExp(r'\s+'), '');
      if (version.isEmpty || downloadUrl.isEmpty) return null;

      final isId = languageCode.toLowerCase() == 'id';
      final notesId = (row['changelog_id'] as String?)?.trim() ?? '';
      final notesEn = (row['changelog_en'] as String?)?.trim() ?? '';
      final notes = isId
          ? (notesId.isNotEmpty ? notesId : notesEn)
          : (notesEn.isNotEmpty ? notesEn : notesId);

      return AppReleaseInfo(
        version: version.replaceFirst(RegExp(r'^[vV]'), ''),
        buildNumber: (row['build_number'] as num?)?.toInt(),
        downloadUrl: downloadUrl,
        releaseNotes: notes,
        isMandatory: (row['is_mandatory'] as bool?) ?? false,
        source: 'supabase',
        publishedAt: DateTime.tryParse((row['published_at'] as String?) ?? ''),
      );
    } catch (_) {
      return null;
    }
  }

  Future<AppReleaseInfo?> _fetchFromGitHub() async {
    final httpClient = HttpClient()
      ..connectionTimeout = const Duration(seconds: 10);
    try {
      final uri = Uri.https(
        'api.github.com',
        '/repos/$_githubRepo/releases/latest',
      );
      final req = await httpClient.getUrl(uri);
      req.headers.set(HttpHeaders.acceptHeader, 'application/vnd.github+json');
      req.headers.set(HttpHeaders.userAgentHeader, 'Astralith-App-Updater');
      final res = await req.close().timeout(const Duration(seconds: 12));
      if (res.statusCode != 200) return null;

      final body = await res.transform(utf8.decoder).join();
      final decoded = jsonDecode(body);
      if (decoded is! Map<String, dynamic>) return null;

      final tagName = ((decoded['tag_name'] as String?) ?? '').trim();
      if (tagName.isEmpty) return null;

      String downloadUrl = ((decoded['html_url'] as String?) ?? '').trim();
      final assets = (decoded['assets'] as List?) ?? const [];
      for (final asset in assets) {
        if (asset is Map<String, dynamic>) {
          final name = ((asset['name'] as String?) ?? '').toLowerCase();
          final browserUrl =
              ((asset['browser_download_url'] as String?) ?? '').trim();
          if (name.endsWith('.apk') && browserUrl.isNotEmpty) {
            downloadUrl = browserUrl;
            break;
          }
        }
      }
      if (downloadUrl.isEmpty) return null;

      return AppReleaseInfo(
        version: tagName.replaceFirst(RegExp(r'^[vV]'), ''),
        downloadUrl: downloadUrl,
        releaseNotes: ((decoded['body'] as String?) ?? '').trim(),
        isMandatory: false,
        source: 'github',
        publishedAt: DateTime.tryParse((decoded['published_at'] as String?) ?? ''),
      );
    } catch (_) {
      return null;
    } finally {
      httpClient.close(force: true);
    }
  }

  /// Downloads the APK with live byte progress and triggers Android's native Package Installer.
  /// If the release URL is a Play Store / web link, opens it in the browser instead.
  Future<ApkInstallResult> downloadAndInstall({
    required AppReleaseInfo release,
    required void Function(int receivedBytes, int totalBytes) onProgress,
  }) async {
    if (!Platform.isAndroid || !release.isDirectApk) {
      final opened = await openReleaseUrl(release.downloadUrl);
      return ApkInstallResult(
        status: opened ? 'browser_opened' : 'error',
        message: opened ? null : 'Could not open download link.',
      );
    }

    final httpClient = HttpClient()
      ..connectionTimeout = const Duration(seconds: 15);
    IOSink? sink;
    try {
      final cacheDir = await getTemporaryDirectory();
      final updatesDir = Directory(p.join(cacheDir.path, 'updates'));
      if (!await updatesDir.exists()) {
        await updatesDir.create(recursive: true);
      }

      // Clean old cached APKs to save phone storage
      await for (final entity in updatesDir.list()) {
        if (entity is File && entity.path.endsWith('.apk')) {
          try {
            await entity.delete();
          } catch (_) {}
        }
      }

      final safeVersion =
          release.version.replaceAll(RegExp(r'[^0-9A-Za-z._-]'), '_');
      final targetFile = File(
        p.join(updatesDir.path, 'astralith-v$safeVersion.apk'),
      );

      final req = await httpClient.getUrl(Uri.parse(release.downloadUrl));
      req.headers.set(HttpHeaders.userAgentHeader, 'Astralith-App-Updater');
      final res = await req.close();
      if (res.statusCode < 200 || res.statusCode >= 300) {
        return ApkInstallResult(
          status: 'error',
          message: 'Download failed (HTTP ${res.statusCode}).',
        );
      }

      final totalBytes = res.contentLength;
      int receivedBytes = 0;
      sink = targetFile.openWrite();
      await for (final chunk in res) {
        sink.add(chunk);
        receivedBytes += chunk.length;
        onProgress(receivedBytes, totalBytes);
      }
      await sink.flush();
      await sink.close();
      sink = null;

      final size = await targetFile.length();
      if (size < 100 * 1024) {
        return const ApkInstallResult(
          status: 'error',
          message: 'Downloaded file is invalid or incomplete.',
        );
      }

      return await installLocalApk(targetFile.path);
    } catch (e) {
      return ApkInstallResult(status: 'error', message: e.toString());
    } finally {
      try {
        await sink?.close();
      } catch (_) {}
      httpClient.close(force: true);
    }
  }

  Future<ApkInstallResult> installLocalApk(String filePath) async {
    try {
      final res = await _channel.invokeMapMethod<String, dynamic>(
        'installApk',
        {'filePath': filePath},
      );
      return ApkInstallResult(
        status: (res?['status'] as String?) ?? 'error',
        message: res?['message'] as String?,
      );
    } catch (e) {
      return ApkInstallResult(status: 'error', message: e.toString());
    }
  }

  Future<bool> openReleaseUrl(String url) async {
    try {
      final res = await _channel.invokeMethod<bool>('openUrl', {'url': url});
      return res ?? false;
    } catch (_) {
      return false;
    }
  }
}
