import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/astralith_colors.dart';
import '../../core/theme/astralith_theme.dart';
import '../../core/utils/haptics.dart';
import '../../core/widgets/astralith_icon.dart';
import '../../services/app_update_service.dart';
import '../../state/astralith_providers.dart';

/// Interactive In-App Update Modal Sheet with live APK download progress & native Android installer.
class AppUpdateSheet extends ConsumerStatefulWidget {
  const AppUpdateSheet({super.key});

  @override
  ConsumerState<AppUpdateSheet> createState() => _AppUpdateSheetState();
}

class _AppUpdateSheetState extends ConsumerState<AppUpdateSheet>
    with WidgetsBindingObserver {
  bool _isDownloading = false;
  bool _cancelled = false;
  bool _awaitingInstallPermission = false;
  int _receivedBytes = 0;
  int _totalBytes = -1;
  String? _statusMessage;
  bool _isError = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _attachActiveDownload());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Auto-resume install cleanly after user enables "Install unknown apps" in Android Settings
    if (state == AppLifecycleState.resumed &&
        _awaitingInstallPermission &&
        !_isDownloading) {
      _awaitingInstallPermission = false;
      final release = ref.read(appUpdateProvider).lastResult?.release;
      final s = ref.read(astralithProvider).valueOrNull?.strings;
      if (release != null && s != null) {
        _startDownload(release, s);
      }
    }
  }

  Future<void> _attachActiveDownload() async {
    final service = ref.read(appUpdateServiceProvider);
    final active = await service.getActiveBackgroundDownload();
    if (!mounted || active == null) return;
    final release = ref.read(appUpdateProvider).lastResult?.release;
    if (release != null &&
        active.version.isNotEmpty &&
        active.version != release.version) {
      return;
    }

    if (active.status == 'running' ||
        active.status == 'pending' ||
        active.status == 'paused') {
      setState(() {
        _isDownloading = true;
        _cancelled = false;
        _receivedBytes = active.downloadedBytes;
        _totalBytes = active.totalBytes;
      });
      final res = await service.waitAndInstallBackgroundDownload(
        downloadId: active.downloadId,
        fallbackFilePath: active.filePath,
        isCancelled: () => _cancelled || !mounted,
        onProgress: (received, total) {
          if (!mounted) return;
          setState(() {
            _receivedBytes = received;
            _totalBytes = total;
          });
        },
      );
      if (!mounted) return;
      final s = ref.read(astralithProvider).valueOrNull?.strings;
      if (s != null) _applyInstallResult(res, s);
    }
  }

  void _applyInstallResult(ApkInstallResult result, dynamic s) {
    setState(() {
      _isDownloading = false;
      if (result.status == 'launched') {
        _isError = false;
        _awaitingInstallPermission = false;
        _statusMessage = s.installerLaunched;
        AstralithHaptics.success();
      } else if (result.status == 'permission_required') {
        _isError = false;
        _awaitingInstallPermission = true;
        _statusMessage = s.installPermissionNeeded;
      } else if (result.status == 'browser_opened' ||
          result.status == 'cancelled') {
        _isError = false;
        _statusMessage = null;
      } else {
        _isError = true;
        _statusMessage = result.message ?? 'Update failed.';
        AstralithHaptics.error();
      }
    });
  }

  Future<void> _cancelDownload() async {
    AstralithHaptics.light();
    _cancelled = true;
    await ref.read(appUpdateServiceProvider).cancelActiveDownload();
    if (!mounted) return;
    setState(() {
      _isDownloading = false;
      _receivedBytes = 0;
      _totalBytes = -1;
      _statusMessage = null;
      _isError = false;
    });
  }

  String _formatMb(int bytes) {
    final mb = bytes / (1024 * 1024);
    return '${mb.toStringAsFixed(1)} MB';
  }

  Future<void> _startDownload(AppReleaseInfo release, dynamic s) async {
    if (_isDownloading) return;
    AstralithHaptics.medium();
    setState(() {
      _isDownloading = true;
      _cancelled = false;
      _receivedBytes = 0;
      _totalBytes = -1;
      _statusMessage = null;
      _isError = false;
    });

    final lang =
        ref.read(astralithProvider).valueOrNull?.user.languageCode ?? 'id';
    final result = await ref.read(appUpdateServiceProvider).downloadAndInstall(
          release: release,
          languageCode: lang,
          isCancelled: () => _cancelled || !mounted,
          onProgress: (received, total) {
            if (!mounted) return;
            setState(() {
              _receivedBytes = received;
              _totalBytes = total;
            });
          },
        );

    if (!mounted) return;
    _applyInstallResult(result, s);
  }

  @override
  Widget build(BuildContext context) {
    final appState = ref.watch(astralithProvider).valueOrNull;
    final updateState = ref.watch(appUpdateProvider);
    if (appState == null) return const SizedBox.shrink();

    final s = appState.strings;
    final result = updateState.lastResult;
    final release = result?.release;
    final hasUpdate = result?.hasUpdate ?? false;
    final isMandatory = release?.isMandatory ?? false;

    final progress = (_totalBytes > 0)
        ? (_receivedBytes / _totalBytes).clamp(0.0, 1.0)
        : null;

    final p = AstralithPalette.of(context);
    return PopScope(
      canPop: !isMandatory,
      child: Container(
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(AstralithTheme.sheetRadius),
          ),
          border: Border(top: BorderSide(color: p.borderStrong)),
        ),
        padding: EdgeInsets.fromLTRB(
          22,
          14,
          22,
          MediaQuery.of(context).padding.bottom + 24,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: p.borderStrong,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: (hasUpdate
                              ? p.positiveGreen
                              : AstralithColors.skyCyan)
                          .withOpacity(0.16),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    alignment: Alignment.center,
                    child: AstralithIcon(
                      hasUpdate ? AwesomeIcon.sparkle : AwesomeIcon.tickCircle,
                      size: 22,
                      color: hasUpdate
                          ? p.positiveGreen
                          : AstralithColors.skyCyan,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          updateState.isChecking
                              ? s.checkingUpdates
                              : (hasUpdate
                                  ? s.updateAvailable
                                  : s.upToDateTitle),
                          style: TextStyle(
                            color: p.ink,
                            fontSize: 18.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          hasUpdate && release != null
                              ? 'v${updateState.installedVersion} → v${release.version}'
                              : 'Astralith v${updateState.installedVersion}',
                          style: TextStyle(
                            color: hasUpdate
                                ? p.positiveGreen
                                : p.inkSecondary,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              if (updateState.isChecking) ...[
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 20),
                  child: Center(
                    child: CircularProgressIndicator(
                      color: AstralithColors.solarYellowDeep,
                    ),
                  ),
                ),
              ] else if (hasUpdate && release != null) ...[
                if (release.releaseNotes.isNotEmpty) ...[
                  Text(
                    s.whatsNew,
                    style: TextStyle(
                      color: p.inkSecondary,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: p.surfaceElevated,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: p.border),
                    ),
                    child: Text(
                      release.releaseNotes,
                      style: TextStyle(
                        color: p.ink,
                        fontSize: 13,
                        height: 1.45,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                ],

                if (_isDownloading) ...[
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                      value: progress,
                      minHeight: 8,
                      backgroundColor: p.surfaceElevated,
                      valueColor: AlwaysStoppedAnimation<Color>(
                        p.positiveGreen,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _totalBytes > 0
                        ? '${s.downloadingUpdate} ${_formatMb(_receivedBytes)} / ${_formatMb(_totalBytes)} (${(progress! * 100).round()}%)'
                        : '${s.downloadingUpdate} ${_formatMb(_receivedBytes)}',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: p.inkSecondary,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    appState.user.languageCode == 'id'
                        ? 'Aman jika layar mati — unduhan tetap berjalan di latar belakang'
                        : 'Safe to lock screen — download continues in background',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: p.positiveGreen,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 14),
                ],

                if (_statusMessage != null) ...[
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: (_isError
                              ? AstralithColors.errorRed
                              : p.positiveGreen)
                          .withOpacity(0.14),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: (_isError
                                ? AstralithColors.errorRed
                                : p.positiveGreen)
                            .withOpacity(0.4),
                      ),
                    ),
                    child: Text(
                      _statusMessage!,
                      style: TextStyle(
                        color: _isError
                            ? AstralithColors.errorRed
                            : p.positiveGreen,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                ],

                ElevatedButton.icon(
                  onPressed: _isDownloading
                      ? null
                      : () => _startDownload(release, s),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: p.positiveGreen,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 15),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                    ),
                  ),
                  icon: const AstralithIcon(
                    AwesomeIcon.receive,
                    size: 19,
                    color: Colors.white,
                  ),
                  label: Text(
                    _isDownloading
                        ? s.downloadingUpdate
                        : (_isError ? s.retryDownload : s.downloadAndInstall),
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
                if (_isDownloading) ...[
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: _cancelDownload,
                    child: Text(
                      s.cancelDownload,
                      style: const TextStyle(
                        color: AstralithColors.novaCoral,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                OutlinedButton(
                  onPressed: () {
                    AstralithHaptics.light();
                    ref
                        .read(appUpdateServiceProvider)
                        .openReleaseUrl(release.downloadUrl);
                  },
                  style: OutlinedButton.styleFrom(
                    foregroundColor: p.ink,
                    side: BorderSide(color: p.borderStrong),
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                    ),
                  ),
                  child: Text(
                    s.openInBrowser,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                if (!isMandatory) ...[
                  const SizedBox(height: 6),
                  TextButton(
                    onPressed: _isDownloading
                        ? null
                        : () {
                            ref
                                .read(appUpdateProvider.notifier)
                                .dismissVersion(release.version);
                            Navigator.of(context).pop();
                          },
                    child: Text(
                      s.later,
                      style: TextStyle(
                        color: p.inkSecondary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ] else ...[
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: p.surfaceElevated,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: p.border),
                  ),
                  child: Text(
                    result?.status == UpdateCheckStatus.unavailable
                        ? s.updateUnavailableDesc
                        : s.upToDateDesc,
                    style: TextStyle(
                      color: p.inkSecondary,
                      fontSize: 13,
                      height: 1.45,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: () {
                    AstralithHaptics.light();
                    ref
                        .read(appUpdateProvider.notifier)
                        .checkForUpdates(languageCode: appState.user.languageCode);
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: p.pillActiveBg,
                    foregroundColor: p.pillActiveInk,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                    ),
                  ),
                  icon: AstralithIcon(
                    AwesomeIcon.repeat,
                    size: 18,
                    color: p.pillActiveInk,
                  ),
                  label: Text(
                    s.checkForUpdates,
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
