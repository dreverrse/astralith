import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Zero-dependency Hybrid CDN disk + memory cache for Astralith real card skins
/// and merchant brand logos.
///
/// Resolution order:
/// 1. In-memory resolved [File] map (0 ms)
/// 2. Persistent local disk cache under app support directory (offline-ready)
/// 3. Primary jsDelivr CDN (`cdn.jsdelivr.net/gh/dreverrse/astralith@main/cdn/...`)
/// 4. Fallback GitHub Raw CDN (`raw.githubusercontent.com/dreverrse/astralith/main/cdn/...`)
class HybridCdnCache {
  HybridCdnCache._();

  static const String primaryBaseUrl = String.fromEnvironment(
    'ASTRALITH_CDN_URL',
    defaultValue:
        'https://cdn.jsdelivr.net/gh/dreverrse/astralith@main/cdn',
  );

  static const String fallbackBaseUrl =
      'https://raw.githubusercontent.com/dreverrse/astralith/main/cdn';

  static const Duration _requestTimeout = Duration(seconds: 8);

  static final Map<String, File> _memoryFiles = <String, File>{};
  static final Map<String, Future<File?>> _inFlight = <String, Future<File?>>{};
  static final Set<String> _failedKeys = <String>{};
  static Directory? _cacheRoot;
  static bool _cacheRootUnavailable = false;

  /// Builds primary & fallback HTTPS URLs for a relative path inside `/cdn`.
  static List<String> buildCdnUrls(String relativePath) {
    final normalized = relativePath.replaceFirst(RegExp(r'^/+'), '');
    return <String>[
      '$primaryBaseUrl/$normalized',
      '$fallbackBaseUrl/$normalized',
    ];
  }

  /// Synchronous memory hit if this relative path was already resolved.
  static File? peekFile(String cacheKey) => _memoryFiles[cacheKey];

  /// Resolves an asset from the Astralith Hybrid CDN and caches it to disk.
  static Future<File?> resolveCdnAsset(String relativePath) {
    final key = relativePath.replaceFirst(RegExp(r'^/+'), '');
    return resolveFromUrls(
      cacheKey: key,
      urls: buildCdnUrls(key),
    );
  }

  /// Resolves an arbitrary external logo URL (e.g. Layer-2 live domain icon)
  /// into a persistent local cache file.
  static Future<File?> resolveFromUrls({
    required String cacheKey,
    required List<String> urls,
    int minBytes = 120,
  }) {
    final mem = _memoryFiles[cacheKey];
    if (mem != null && mem.existsSync()) {
      return Future<File?>.value(mem);
    }
    if (_failedKeys.contains(cacheKey)) {
      return Future<File?>.value(null);
    }
    final active = _inFlight[cacheKey];
    if (active != null) return active;

    final future = _fetchAndCache(
      cacheKey: cacheKey,
      urls: urls,
      minBytes: minBytes,
    );
    _inFlight[cacheKey] = future;
    future.whenComplete(() => _inFlight.remove(cacheKey));
    return future;
  }

  /// Fetches a JSON manifest from the Hybrid CDN with offline disk fallback.
  static Future<Map<String, dynamic>?> fetchJsonManifest(
    String relativePath,
  ) async {
    final key = relativePath.replaceFirst(RegExp(r'^/+'), '');
    final file = await _localFileFor(key);

    // Fetch manifest from GitHub Raw first (0-second freshness) then jsDelivr mirror.
    final manifestUrls = <String>[
      '$fallbackBaseUrl/$key?t=${DateTime.now().millisecondsSinceEpoch}',
      '$primaryBaseUrl/$key',
    ];
    for (final url in manifestUrls) {
      final bytes = await _downloadBytes(url);
      if (bytes != null && bytes.isNotEmpty) {
        try {
          final decoded = jsonDecode(utf8.decode(bytes));
          if (decoded is Map<String, dynamic>) {
            if (file != null) {
              await _writeAtomic(file, bytes);
            }
            return decoded;
          }
        } catch (_) {
          // Try next mirror
        }
      }
    }

    // Fallback to previously cached manifest when offline.
    if (file != null && await file.exists()) {
      try {
        final raw = await file.readAsString();
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) {
          return decoded;
        }
      } catch (_) {}
    }
    return null;
  }

  /// Clears negative-cache failures (e.g. when network reconnects).
  static void clearFailureMemory() {
    _failedKeys.clear();
  }

  /// Visible for tests only.
  @visibleForTesting
  static void resetMemoryForTest() {
    _memoryFiles.clear();
    _inFlight.clear();
    _failedKeys.clear();
    _cacheRoot = null;
    _cacheRootUnavailable = false;
  }

  static Future<File?> _fetchAndCache({
    required String cacheKey,
    required List<String> urls,
    required int minBytes,
  }) async {
    final file = await _localFileFor(cacheKey);
    if (file != null && await file.exists()) {
      try {
        if (await file.length() >= minBytes) {
          _memoryFiles[cacheKey] = file;
          return file;
        }
      } catch (_) {}
    }

    for (final url in urls) {
      final bytes = await _downloadBytes(url);
      if (bytes != null && bytes.length >= minBytes) {
        if (file != null) {
          final ok = await _writeAtomic(file, bytes);
          if (ok) {
            _memoryFiles[cacheKey] = file;
            return file;
          }
        }
      }
    }

    _failedKeys.add(cacheKey);
    return null;
  }

  static Future<Directory?> _getCacheRoot() async {
    if (_cacheRoot != null) return _cacheRoot;
    if (_cacheRootUnavailable) return null;
    try {
      final base = await getApplicationSupportDirectory();
      final dir = Directory(p.join(base.path, 'astralith_cdn_v3'));
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }
      _cacheRoot = dir;
      return dir;
    } catch (_) {
      // Safe fallback in headless unit/widget tests where path_provider isn't bound
      _cacheRootUnavailable = true;
      return null;
    }
  }

  static Future<File?> _localFileFor(String cacheKey) async {
    final root = await _getCacheRoot();
    if (root == null) return null;
    final sanitized = cacheKey
        .replaceAll('..', '')
        .replaceAll(RegExp(r'[^a-zA-Z0-9._/\-]'), '_');
    return File(p.join(root.path, sanitized));
  }

  static Future<bool> _writeAtomic(File target, List<int> bytes) async {
    try {
      if (!await target.parent.exists()) {
        await target.parent.create(recursive: true);
      }
      final tmp = File('${target.path}.tmp');
      await tmp.writeAsBytes(bytes, flush: true);
      await tmp.rename(target.path);
      return true;
    } catch (_) {
      return false;
    }
  }

  static Future<List<int>?> _downloadBytes(String url) async {
    HttpClient? client;
    try {
      final uri = Uri.parse(url);
      client = HttpClient()..connectionTimeout = _requestTimeout;
      final req = await client.getUrl(uri).timeout(_requestTimeout);
      req.headers.set(HttpHeaders.userAgentHeader, 'Astralith-App/2.35');
      final resp = await req.close().timeout(_requestTimeout);
      if (resp.statusCode != HttpStatus.ok) {
        await resp.drain<void>();
        return null;
      }
      final builder = BytesBuilder(copy: false);
      await for (final chunk in resp.timeout(_requestTimeout)) {
        builder.add(chunk);
        // Safety cap: 4 MB max per single CDN image/manifest
        if (builder.length > 4 * 1024 * 1024) {
          return null;
        }
      }
      return builder.takeBytes();
    } catch (_) {
      return null;
    } finally {
      client?.close(force: true);
    }
  }
}
