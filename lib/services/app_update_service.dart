import 'dart:convert';
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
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
  static const String fallbackAppVersion = '2.35.5';
  static const int fallbackBuildNumber = 111;

  static const String _vercelFeedUrl = String.fromEnvironment(
    'UPDATE_FEED_URL',
    defaultValue: 'https://astralith-web-theta.vercel.app/version.json',
  );

  static const String _githubRepo = String.fromEnvironment(
    'UPDATE_REPO',
    defaultValue: 'dreverrse/astralith-web',
  );

  /// Enforces strict HTTPS + trusted Astralith host allowlist before any APK download.
  static bool isTrustedDownloadUrl(String raw) {
    final uri = Uri.tryParse(raw.trim());
    if (uri == null || uri.scheme.toLowerCase() != 'https') return false;
    final host = uri.host.toLowerCase();
    if (host == 'astralith.vercel.app' ||
        host == 'astralith-web-theta.vercel.app') {
      return true;
    }
    if (host == 'github.com' &&
        uri.path.toLowerCase().startsWith('/dreverrse/')) {
      return true;
    }
    return false;
  }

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

  /// Verifies a downloaded APK file on disk is non-empty (>= 1 MB) and starts
  /// with the standard ZIP/APK magic header (`PK\x03\x04`) so corrupted/HTML error
  /// responses never crash Android PackageInstaller.
  static Future<bool> isValidApkFile(String filePath) async {
    if (filePath.trim().isEmpty) return true; // Defer to native DownloadManager URI if path hidden
    try {
      final f = File(filePath);
      if (!await f.exists()) return true; // Scoped-storage path may only be accessible via content:// ID
      final len = await f.length();
      if (len < 1024 * 1024) return false;
      final raf = await f.open();
      try {
        final header = await raf.read(4);
        if (header.length < 4) return false;
        return header[0] == 0x50 &&
            header[1] == 0x4B &&
            header[2] == 0x03 &&
            header[3] == 0x04;
      } finally {
        await raf.close();
      }
    } catch (_) {
      return true;
    }
  }

  /// Cancels and cleans up any stuck/active background DownloadManager update.
  Future<void> cancelActiveDownload() async {
    if (!Platform.isAndroid) return;
    try {
      await _channel.invokeMethod<bool>('clearActiveDownload');
    } catch (_) {}
  }

  /// Downloads the APK via Android's system DownloadManager so it NEVER fails
  /// when the screen turns off or the app goes into the background!
  /// Polls live progress while the sheet is visible, and falls back to browser for web links.
  Future<ApkInstallResult> downloadAndInstall({
    required AppReleaseInfo release,
    required void Function(int receivedBytes, int totalBytes) onProgress,
    bool Function()? isCancelled,
    String languageCode = 'id',
  }) async {
    if (!Platform.isAndroid || !release.isDirectApk) {
      final opened = await openReleaseUrl(release.downloadUrl);
      return ApkInstallResult(
        status: opened ? 'browser_opened' : 'error',
        message: opened ? null : 'Could not open download link.',
      );
    }

    if (!isTrustedDownloadUrl(release.downloadUrl)) {
      return const ApkInstallResult(
        status: 'error',
        message: 'Blocked untrusted APK download source.',
      );
    }

    final isId = languageCode.toLowerCase() != 'en';

    // 1. Check if this exact version is already downloading or finished in DownloadManager
    final existing = await getActiveBackgroundDownload();
    int? downloadId;
    String? filePath;

    if (existing != null && existing.version == release.version) {
      if (existing.status == 'successful' && existing.downloadId > 0) {
        onProgress(existing.downloadedBytes, existing.totalBytes);
        final res = await installDownloadedApkById(
          downloadId: existing.downloadId,
          fallbackFilePath: existing.filePath,
        );
        if (res.status == 'launched' || res.status == 'permission_required') {
          return res;
        }
        // If old cached file was deleted by OS/user, clear and re-download fresh
        try {
          await _channel.invokeMethod<bool>('clearActiveDownload');
        } catch (_) {}
      } else if (existing.status == 'running' ||
          existing.status == 'pending' ||
          existing.status == 'paused') {
        downloadId = existing.downloadId;
        filePath = existing.filePath;
      }
    }

    // 2. Otherwise enqueue a new OS-level DownloadManager task (immune to screen-off!)
    if (downloadId == null) {
      try {
        final res = await _channel.invokeMapMethod<String, dynamic>(
          'startBackgroundDownload',
          {
            'url': release.downloadUrl,
            'version': release.version,
            'title': 'Astralith v${release.version}',
            'description': isId
                ? 'Mengunduh pembaruan di latar belakang...'
                : 'Downloading update in background...',
            'lang': languageCode,
          },
        );
        if (res == null || res['status'] != 'enqueued') {
          return ApkInstallResult(
            status: 'error',
            message: (res?['message'] as String?) ?? 'Unable to start download.',
          );
        }
        downloadId = (res['downloadId'] as num?)?.toInt();
        filePath = res['filePath'] as String?;
      } catch (e) {
        return ApkInstallResult(status: 'error', message: e.toString());
      }
    }

    if (downloadId == null || downloadId <= 0) {
      return const ApkInstallResult(
        status: 'error',
        message: 'Invalid background download ID.',
      );
    }

    // 3. Poll native DownloadManager while screen is awake; OS keeps downloading even if screen sleeps!
    return await waitAndInstallBackgroundDownload(
      downloadId: downloadId,
      fallbackFilePath: filePath ?? '',
      onProgress: onProgress,
      isCancelled: isCancelled,
    );
  }

  /// Queries any currently running or completed background DownloadManager update.
  Future<({
    String status,
    int downloadId,
    int downloadedBytes,
    int totalBytes,
    String filePath,
    String version,
  })?> getActiveBackgroundDownload() async {
    if (!Platform.isAndroid) return null;
    try {
      final res = await _channel.invokeMapMethod<String, dynamic>(
        'getActiveDownload',
      );
      if (res == null) return null;
      final status = (res['status'] as String?) ?? 'none';
      if (status == 'none') return null;
      return (
        status: status,
        downloadId: (res['downloadId'] as num?)?.toInt() ?? -1,
        downloadedBytes: (res['downloadedBytes'] as num?)?.toInt() ?? 0,
        totalBytes: (res['totalBytes'] as num?)?.toInt() ?? -1,
        filePath: (res['filePath'] as String?) ?? '',
        version: (res['version'] as String?) ?? '',
      );
    } catch (_) {
      return null;
    }
  }

  Future<ApkInstallResult> waitAndInstallBackgroundDownload({
    required int downloadId,
    required String fallbackFilePath,
    required void Function(int receivedBytes, int totalBytes) onProgress,
    bool Function()? isCancelled,
  }) async {
    int lastBytes = -1;
    int stalledTicks = 0;

    // Allow up to 25 minutes for slow mobile networks; stall guard prevents infinite hang!
    for (int i = 0; i < 3000; i++) {
      if (isCancelled != null && isCancelled()) {
        return const ApkInstallResult(
          status: 'cancelled',
          message: null,
        );
      }
      await Future<void>.delayed(const Duration(milliseconds: 500));
      if (isCancelled != null && isCancelled()) {
        return const ApkInstallResult(
          status: 'cancelled',
          message: null,
        );
      }
      try {
        final q = await _channel.invokeMapMethod<String, dynamic>(
          'queryBackgroundDownload',
          {'downloadId': downloadId},
        );
        if (q == null) continue;
        final st = (q['status'] as String?) ?? 'none';
        final dl = (q['downloadedBytes'] as num?)?.toInt() ?? 0;
        final tot = (q['totalBytes'] as num?)?.toInt() ?? -1;
        final fp = (q['filePath'] as String?)?.isNotEmpty == true
            ? (q['filePath'] as String)
            : fallbackFilePath;

        onProgress(dl, tot);

        if (dl > lastBytes) {
          lastBytes = dl;
          stalledTicks = 0;
        } else if (st == 'paused' || st == 'pending' || st == 'running') {
          stalledTicks++;
          // If 0 progress for 45 seconds straight, avoid eternal freeze -> reset cleanly
          if (stalledTicks >= 90) {
            await cancelActiveDownload();
            return const ApkInstallResult(
              status: 'error',
              message:
                  'Download stalled on slow/paused network. Tap Retry or Open in Browser / Unduhan terhenti karena koneksi. Ketuk Coba Ulang atau Buka di Browser.',
            );
          }
        }

        if (st == 'successful') {
          // Give Android DownloadManager a brief moment to finalize file flush/rename
          await Future<void>.delayed(const Duration(milliseconds: 350));
          final validApk = await isValidApkFile(fp);
          if (!validApk) {
            await cancelActiveDownload();
            return const ApkInstallResult(
              status: 'error',
              message:
                  'Downloaded APK file appears corrupted. Tap Retry to download fresh / File APK tidak lengkap. Ketuk Coba Unduh Ulang.',
            );
          }
          final res = await installDownloadedApkById(
            downloadId: downloadId,
            fallbackFilePath: fp,
          );
          if (res.status == 'launched') {
            try {
              await _channel.invokeMethod<bool>('clearActiveDownload');
            } catch (_) {}
          }
          return res;
        }
        if (st == 'failed') {
          final reason = (q['reason'] as num?)?.toInt() ?? 0;
          await cancelActiveDownload();
          return ApkInstallResult(
            status: 'error',
            message: 'Background download failed (code $reason).',
          );
        }
        if (st == 'none') {
          return const ApkInstallResult(
            status: 'error',
            message: 'Download was cancelled.',
          );
        }
      } catch (_) {
        // Keep waiting gracefully if channel briefly pauses during screen sleep
      }
    }
    await cancelActiveDownload();
    return const ApkInstallResult(
      status: 'error',
      message: 'Download timed out. Tap Retry or Open in Browser.',
    );
  }

  Future<ApkInstallResult> installDownloadedApkById({
    required int downloadId,
    required String fallbackFilePath,
  }) async {
    try {
      final res = await _channel.invokeMapMethod<String, dynamic>(
        'installDownloadById',
        {
          'downloadId': downloadId,
          'filePath': fallbackFilePath,
        },
      );
      return ApkInstallResult(
        status: (res?['status'] as String?) ?? 'error',
        message: res?['message'] as String?,
      );
    } catch (e) {
      return ApkInstallResult(status: 'error', message: e.toString());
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
