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

class _AppUpdateSheetState extends ConsumerState<AppUpdateSheet> {
  bool _isDownloading = false;
  int _receivedBytes = 0;
  int _totalBytes = -1;
  String? _statusMessage;
  bool _isError = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _attachActiveDownload());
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
        _receivedBytes = active.downloadedBytes;
        _totalBytes = active.totalBytes;
      });
      final res = await service.waitAndInstallBackgroundDownload(
        downloadId: active.downloadId,
        fallbackFilePath: active.filePath,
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
        _statusMessage = s.installerLaunched;
        AstralithHaptics.success();
      } else if (result.status == 'permission_required') {
        _isError = false;
        _statusMessage = s.installPermissionNeeded;
      } else if (result.status == 'browser_opened') {
        _isError = false;
        _statusMessage = null;
      } else {
        _isError = true;
        _statusMessage = result.message ?? 'Update failed.';
        AstralithHaptics.error();
      }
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

    return PopScope(
      canPop: !isMandatory,
      child: Container(
        decoration: const BoxDecoration(
          color: AstralithColors.charcoalBg,
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(AstralithTheme.sheetRadius),
          ),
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
                    color: Colors.white24,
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
                              ? AstralithColors.vibrantGreen
                              : AstralithColors.skyCyan)
                          .withOpacity(0.16),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    alignment: Alignment.center,
                    child: AstralithIcon(
                      hasUpdate ? AwesomeIcon.sparkle : AwesomeIcon.tickCircle,
                      size: 22,
                      color: hasUpdate
                          ? AstralithColors.vibrantGreen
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
                          style: const TextStyle(
                            color: AstralithColors.pureWhite,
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
                                ? AstralithColors.vibrantGreen
                                : AstralithColors.mutedDarkText,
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
                      color: AstralithColors.solarYellow,
                    ),
                  ),
                ),
              ] else if (hasUpdate && release != null) ...[
                if (release.releaseNotes.isNotEmpty) ...[
                  Text(
                    s.whatsNew,
                    style: const TextStyle(
                      color: AstralithColors.mutedDarkText,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AstralithColors.glassFill,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AstralithColors.glassBorder),
                    ),
                    child: Text(
                      release.releaseNotes,
                      style: const TextStyle(
                        color: AstralithColors.pureWhite,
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
                      backgroundColor: Colors.white.withOpacity(0.10),
                      valueColor: const AlwaysStoppedAnimation<Color>(
                        AstralithColors.vibrantGreen,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _totalBytes > 0
                        ? '${s.downloadingUpdate} ${_formatMb(_receivedBytes)} / ${_formatMb(_totalBytes)} (${(progress! * 100).round()}%)'
                        : '${s.downloadingUpdate} ${_formatMb(_receivedBytes)}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: AstralithColors.mutedDarkText,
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
                      color: AstralithColors.vibrantGreen.withOpacity(0.85),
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
                              : AstralithColors.vibrantGreen)
                          .withOpacity(0.14),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: (_isError
                                ? AstralithColors.errorRed
                                : AstralithColors.vibrantGreen)
                            .withOpacity(0.4),
                      ),
                    ),
                    child: Text(
                      _statusMessage!,
                      style: TextStyle(
                        color: _isError
                            ? AstralithColors.errorRed
                            : AstralithColors.vibrantGreen,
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
                    backgroundColor: AstralithColors.vibrantGreen,
                    foregroundColor: AstralithColors.obsidianBg,
                    padding: const EdgeInsets.symmetric(vertical: 15),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                    ),
                  ),
                  icon: const AstralithIcon(
                    AwesomeIcon.receive,
                    size: 19,
                    color: AstralithColors.obsidianBg,
                  ),
                  label: Text(
                    _isDownloading ? s.downloadingUpdate : s.downloadAndInstall,
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
                const SizedBox(height: 10),
                OutlinedButton(
                  onPressed: _isDownloading
                      ? null
                      : () {
                          AstralithHaptics.light();
                          ref
                              .read(appUpdateServiceProvider)
                              .openReleaseUrl(release.downloadUrl);
                        },
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AstralithColors.pureWhite,
                    side: BorderSide(color: Colors.white.withOpacity(0.16)),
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
                      style: const TextStyle(
                        color: AstralithColors.mutedDarkText,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ] else ...[
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AstralithColors.glassFill,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AstralithColors.glassBorder),
                  ),
                  child: Text(
                    result?.status == UpdateCheckStatus.unavailable
                        ? s.updateUnavailableDesc
                        : s.upToDateDesc,
                    style: const TextStyle(
                      color: AstralithColors.mutedDarkText,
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
                    backgroundColor: AstralithColors.pureWhite,
                    foregroundColor: AstralithColors.obsidianBg,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                    ),
                  ),
                  icon: const AstralithIcon(
                    AwesomeIcon.repeat,
                    size: 18,
                    color: AstralithColors.obsidianBg,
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
