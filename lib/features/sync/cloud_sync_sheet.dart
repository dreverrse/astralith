import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../core/theme/astralith_colors.dart';
import '../../core/theme/astralith_theme.dart';
import '../../core/utils/haptics.dart';
import '../../core/widgets/astralith_icon.dart';
import '../../services/auth_service.dart';
import '../../services/cloud_sync_service.dart';
import '../../state/astralith_providers.dart';

/// Supabase Cloud Sync & Backup Bottom Sheet (PRD Phase 3)
class CloudSyncSheet extends ConsumerStatefulWidget {
  const CloudSyncSheet({super.key});

  @override
  ConsumerState<CloudSyncSheet> createState() => _CloudSyncSheetState();
}

class _CloudSyncSheetState extends ConsumerState<CloudSyncSheet> {
  final _urlCtrl = TextEditingController();
  final _keyCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  bool _isSignUpMode = false;
  bool _showSupabaseForm = false;
  bool _isBackingUp = false;

  Future<void> _handleExportBackup(BuildContext context) async {
    if (_isBackingUp) return;
    setState(() => _isBackingUp = true);
    try {
      AstralithHaptics.medium();
      await ref.read(cloudSyncProvider.notifier).exportLocalBackup();
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('$e'),
            backgroundColor: AstralithColors.errorRed,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isBackingUp = false);
    }
  }

  Future<void> _showRestoreDialog(BuildContext context, dynamic s) async {
    final ctrl = TextEditingController();
    bool pickingFile = false;
    await showDialog<void>(
      context: context,
      builder: (dlgCtx) => StatefulBuilder(
        builder: (dlgCtx, setDlgState) {
          final p = AstralithPalette.of(dlgCtx);
          return AlertDialog(
            backgroundColor: p.surface,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
            title: Text(
              s.restoreBackup,
              style: TextStyle(
                color: p.ink,
                fontSize: 17,
                fontWeight: FontWeight.w700,
              ),
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ElevatedButton.icon(
                    onPressed: pickingFile
                        ? null
                        : () async {
                            setDlgState(() => pickingFile = true);
                            try {
                              AstralithHaptics.medium();
                              final picked = await ref
                                  .read(cloudSyncProvider.notifier)
                                  .pickBackupJsonFile();
                              if (picked == null) {
                                if (dlgCtx.mounted) {
                                  setDlgState(() => pickingFile = false);
                                }
                                return;
                              }
                              await ref
                                  .read(cloudSyncProvider.notifier)
                                  .importLocalBackupJson(picked.content);
                              AstralithHaptics.success();
                              if (dlgCtx.mounted) Navigator.of(dlgCtx).pop();
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      '${s.backupRestored} (${picked.fileName})',
                                    ),
                                    backgroundColor:
                                        AstralithColors.vibrantGreen,
                                  ),
                                );
                              }
                            } catch (_) {
                              AstralithHaptics.error();
                              if (dlgCtx.mounted) {
                                setDlgState(() => pickingFile = false);
                              }
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(s.invalidBackup),
                                    backgroundColor: AstralithColors.errorRed,
                                  ),
                                );
                              }
                            }
                          },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AstralithColors.solarYellow,
                      foregroundColor: AstralithColors.obsidianBg,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 14,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    icon: pickingFile
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AstralithColors.obsidianBg,
                            ),
                          )
                        : const AstralithIcon(
                            AwesomeIcon.exportDoc,
                            size: 18,
                            color: AstralithColors.obsidianBg,
                          ),
                    label: Text(
                      s.pickJsonFromPhone,
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    s.orPasteJson,
                    style: TextStyle(
                      color: p.inkSecondary,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: ctrl,
                    maxLines: 4,
                    style: TextStyle(
                      color: p.ink,
                      fontSize: 12.5,
                    ),
                    decoration: InputDecoration(
                      hintText: s.pasteBackupHint,
                      hintStyle: TextStyle(color: p.inkTertiary),
                      filled: true,
                      fillColor: p.surfaceElevated,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(color: p.border),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(color: p.border),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dlgCtx).pop(),
                child: Text(
                  s.cancel,
                  style: TextStyle(color: p.inkSecondary),
                ),
              ),
              ElevatedButton(
                onPressed: () async {
                  try {
                    await ref
                        .read(cloudSyncProvider.notifier)
                        .importLocalBackupJson(ctrl.text);
                    AstralithHaptics.success();
                    if (dlgCtx.mounted) Navigator.of(dlgCtx).pop();
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(s.backupRestored),
                          backgroundColor: AstralithColors.vibrantGreen,
                        ),
                      );
                    }
                  } catch (_) {
                    AstralithHaptics.error();
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(s.invalidBackup),
                          backgroundColor: AstralithColors.errorRed,
                        ),
                      );
                    }
                  }
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AstralithColors.vibrantGreen,
                  foregroundColor: AstralithColors.obsidianBg,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: Text(
                  s.restoreBackup,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          );
        },
      ),
    );
    ctrl.dispose();
  }

  Future<void> _confirmWipeData(BuildContext context, dynamic s) async {
    final p = AstralithPalette.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dlgCtx) => AlertDialog(
        backgroundColor: p.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: Text(
          s.wipeAllDataTitle,
          style: TextStyle(
            color: p.ink,
            fontSize: 17,
            fontWeight: FontWeight.w700,
          ),
        ),
        content: Text(
          s.wipeAllDataConfirm,
          style: TextStyle(
            color: p.inkSecondary,
            fontSize: 13.5,
            height: 1.4,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dlgCtx).pop(false),
            child: Text(
              s.cancel,
              style: TextStyle(color: p.inkSecondary),
            ),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(dlgCtx).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AstralithColors.errorRed,
              foregroundColor: AstralithColors.pureWhite,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: Text(
              s.resetNow,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      AstralithHaptics.medium();
      await ref.read(cloudSyncProvider.notifier).wipeCloudAndLocalData();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(s.dataClearedSuccess),
            backgroundColor: AstralithColors.vibrantGreen,
          ),
        );
      }
    }
  }

  @override
  void dispose() {
    _urlCtrl.dispose();
    _keyCtrl.dispose();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = AstralithPalette.of(context);
    final appState = ref.watch(astralithProvider).valueOrNull;
    final syncState = ref.watch(cloudSyncProvider);
    if (appState == null) return const SizedBox.shrink();

    final s = appState.strings;
    final isBusy = syncState.status == SyncStatus.syncing;

    return Container(
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(AstralithTheme.sheetRadius),
        ),
      ),
      padding: EdgeInsets.fromLTRB(
        22,
        14,
        22,
        MediaQuery.of(context).viewInsets.bottom + 28,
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
            const SizedBox(height: 16),
            Row(
              children: [
                const AstralithIcon(
                  AwesomeIcon.cloudSync,
                  color: AstralithColors.skyCyan,
                  size: 26,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    s.cloudSync,
                    style: TextStyle(
                      color: p.ink,
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                _StatusBadge(status: syncState.status),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              s.cloudSyncSubtitle,
              style: TextStyle(
                color: p.inkSecondary,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 18),

            if (syncState.needsEmailConfirmation) ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AstralithColors.vibrantGreen.withOpacity(0.14),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: AstralithColors.vibrantGreen.withOpacity(0.45),
                  ),
                ),
                child: Text(
                  s.emailConfirmRequired,
                  style: TextStyle(
                    color: p.positiveGreen,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(height: 14),
            ],

            if (syncState.errorMessage != null) ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AstralithColors.errorRed.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: AstralithColors.errorRed.withOpacity(0.4),
                  ),
                ),
                child: Text(
                  syncState.errorMessage!,
                  style: const TextStyle(
                    color: AstralithColors.errorRed,
                    fontSize: 12.5,
                  ),
                ),
              ),
              const SizedBox(height: 14),
            ],

            if (syncState.isSignedIn && !syncState.isConfigured) ...[
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AstralithColors.vibrantGreen.withOpacity(0.10),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: AstralithColors.vibrantGreen.withOpacity(0.35),
                  ),
                ),
                child: Row(
                  children: [
                    AstralithIcon(
                      AwesomeIcon.verify,
                      size: 22,
                      color: p.positiveGreen,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            syncState.userEmail ?? s.syncedWithGoogle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: p.ink,
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            syncState.lastSyncedAt != null
                                ? '${s.syncedWithGoogle} · ${DateFormat('dd MMM, HH:mm').format(syncState.lastSyncedAt!)}'
                                : s.googleSyncReady,
                            style: TextStyle(
                              color: p.inkSecondary,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              ElevatedButton.icon(
                onPressed: isBusy
                    ? null
                    : () async {
                        AstralithHaptics.medium();
                        await ref.read(cloudSyncProvider.notifier).syncNow();
                      },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AstralithColors.vibrantGreen,
                  foregroundColor: AstralithColors.obsidianBg,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                  ),
                ),
                icon: const AstralithIcon(
                  AwesomeIcon.repeat,
                  size: 19,
                  color: AstralithColors.obsidianBg,
                ),
                label: Text(
                  s.syncNow,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
              const SizedBox(height: 18),
            ],

            // Local Backup & Restore (Works 100% WITHOUT Supabase!)
            Container(
              padding: const EdgeInsets.all(15),
              decoration: BoxDecoration(
                color: p.surfaceElevated,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: p.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const AstralithIcon(
                        AwesomeIcon.shieldTick,
                        size: 19,
                        color: AstralithColors.solarYellowDeep,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          s.localBackupTitle,
                          style: TextStyle(
                            color: p.ink,
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    s.localBackupDesc,
                    style: TextStyle(
                      color: p.inkSecondary,
                      fontSize: 12,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton(
                          onPressed: _isBackingUp
                              ? null
                              : () => _handleExportBackup(context),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: p.pillActiveBg,
                            foregroundColor: p.pillActiveInk,
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 12,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                AstralithIcon(
                                  AwesomeIcon.exportDoc,
                                  size: 16,
                                  color: p.pillActiveInk,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  s.exportBackup,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => _showRestoreDialog(context, s),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: p.ink,
                            side: BorderSide(
                              color: p.borderStrong,
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 12,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                AstralithIcon(
                                  AwesomeIcon.repeat,
                                  size: 16,
                                  color: p.ink,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  s.restoreBackup,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            if (!syncState.isConfigured) ...[
              GestureDetector(
                onTap: () {
                  AstralithHaptics.light();
                  setState(() => _showSupabaseForm = !_showSupabaseForm);
                },
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(
                    color: p.surfaceElevated,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: p.border),
                  ),
                  child: Row(
                    children: [
                      const AstralithIcon(
                        AwesomeIcon.cloudSync,
                        size: 18,
                        color: AstralithColors.skyCyan,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          s.optionalSupabase,
                          style: TextStyle(
                            color: p.ink,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      AstralithIcon(
                        _showSupabaseForm
                            ? AwesomeIcon.arrowUp
                            : AwesomeIcon.arrowDown,
                        size: 16,
                        color: p.inkSecondary,
                      ),
                    ],
                  ),
                ),
              ),
              if (_showSupabaseForm) ...[
                const SizedBox(height: 12),
                _darkInput(
                  context,
                  _urlCtrl,
                  s.supabaseUrlLabel,
                  hint: 'https://xxxx.supabase.co',
                ),
                const SizedBox(height: 10),
                _darkInput(
                  context,
                  _keyCtrl,
                  s.supabaseKeyLabel,
                  hint: 'eyJhbGci...',
                ),
                const SizedBox(height: 14),
                ElevatedButton(
                  onPressed: isBusy
                      ? null
                      : () async {
                          AstralithHaptics.medium();
                          await ref.read(cloudSyncProvider.notifier).configure(
                                url: _urlCtrl.text,
                                anonKey: _keyCtrl.text,
                              );
                        },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: p.pillActiveBg,
                    foregroundColor: p.pillActiveInk,
                    padding: const EdgeInsets.symmetric(vertical: 15),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                    ),
                  ),
                  child: Text(
                    s.connectCloud,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ] else if (!syncState.isSignedIn) ...[
              ElevatedButton.icon(
                onPressed: isBusy
                    ? null
                    : () async {
                        AstralithHaptics.medium();
                        await ref
                            .read(authServiceProvider)
                            .signInWithGoogle(linkSupabase: true);
                      },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AstralithColors.solarYellow,
                  foregroundColor: AstralithColors.obsidianBg,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                  ),
                ),
                icon: const AstralithIcon(
                  AwesomeIcon.global,
                  size: 18,
                  color: AstralithColors.obsidianBg,
                ),
                label: Text(
                  s.continueWithGoogle,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
              const SizedBox(height: 12),
              _darkInput(
                context,
                _emailCtrl,
                'Email',
                keyboardType: TextInputType.emailAddress,
              ),
              const SizedBox(height: 10),
              _darkInput(context, _passwordCtrl, 'Password', obscure: true),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: isBusy
                    ? null
                    : () async {
                        AstralithHaptics.medium();
                        final notifier = ref.read(cloudSyncProvider.notifier);
                        final email = _emailCtrl.text.trim();
                        final pass = _passwordCtrl.text;
                        final res = _isSignUpMode
                            ? await notifier.signUp(
                                email: email,
                                password: pass,
                              )
                            : await notifier.signIn(
                                email: email,
                                password: pass,
                              );
                        if (res.needsEmailConfirmation && mounted) {
                          setState(() => _isSignUpMode = false);
                          return;
                        }
                        if (res.isSignedIn) {
                          await ref
                              .read(astralithProvider.notifier)
                              .completeAuthSession(
                                name: AuthService.nameFromEmail(email),
                                email: email,
                                provider: 'email',
                                isNewAccount: _isSignUpMode,
                                triggerSync: true,
                              );
                        }
                      },
                style: ElevatedButton.styleFrom(
                  backgroundColor: p.pillActiveBg,
                  foregroundColor: p.pillActiveInk,
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                  ),
                ),
                child: Text(
                  _isSignUpMode ? s.signUp : s.signIn,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: () =>
                    setState(() => _isSignUpMode = !_isSignUpMode),
                child: Text(
                  _isSignUpMode ? s.signIn : s.signUp,
                  style: const TextStyle(color: AstralithColors.skyCyan),
                ),
              ),
            ] else ...[
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: p.surfaceElevated,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: p.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      syncState.userEmail ?? 'Connected Account',
                      style: TextStyle(
                        color: p.ink,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      syncState.lastSyncedAt != null
                          ? 'Last sync: ${DateFormat('dd MMM yyyy, HH:mm').format(syncState.lastSyncedAt!)}'
                          : s.offlineMode,
                      style: TextStyle(
                        color: p.inkSecondary,
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: isBusy
                    ? null
                    : () async {
                        AstralithHaptics.medium();
                        await ref.read(cloudSyncProvider.notifier).syncNow(
                              pushLocalAsSourceOfTruth: true,
                              pullRemote: false,
                            );
                      },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AstralithColors.vibrantGreen,
                  foregroundColor: AstralithColors.obsidianBg,
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                  ),
                ),
                icon: isBusy
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AstralithColors.obsidianBg,
                        ),
                      )
                    : const AstralithIcon(
                        AwesomeIcon.repeat,
                        size: 20,
                        color: AstralithColors.obsidianBg,
                      ),
                label: Text(
                  isBusy ? s.syncing : s.pushToCloud,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: isBusy
                    ? null
                    : () async {
                        AstralithHaptics.medium();
                        await ref
                            .read(cloudSyncProvider.notifier)
                            .restoreFromCloud();
                      },
                style: OutlinedButton.styleFrom(
                  foregroundColor: p.ink,
                  side: BorderSide(color: p.borderStrong),
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                  ),
                ),
                icon: const AstralithIcon(
                  AwesomeIcon.cloudSync,
                  size: 18,
                  color: AstralithColors.skyCyan,
                ),
                label: Text(
                  s.restoreFromCloud,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              const SizedBox(height: 6),
              TextButton(
                onPressed: () async {
                  AstralithHaptics.light();
                  await ref
                      .read(cloudSyncProvider.notifier)
                      .disconnectSupabase();
                },
                child: Text(
                  s.disconnectSupabase,
                  style: TextStyle(
                    color: p.inkSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: isBusy ? null : () => _confirmWipeData(context, s),
              style: OutlinedButton.styleFrom(
                foregroundColor: AstralithColors.errorRed,
                side: BorderSide(
                  color: AstralithColors.errorRed.withOpacity(0.45),
                ),
                padding: const EdgeInsets.symmetric(vertical: 13),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
              ),
              icon: const AstralithIcon(
                AwesomeIcon.trash,
                size: 18,
                color: AstralithColors.errorRed,
              ),
              label: Text(
                s.wipeAllDataTitle,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _darkInput(
    BuildContext context,
    TextEditingController ctrl,
    String label, {
    String? hint,
    bool obscure = false,
    TextInputType? keyboardType,
  }) {
    final p = AstralithPalette.of(context);
    return TextField(
      controller: ctrl,
      obscureText: obscure,
      keyboardType: keyboardType,
      style: TextStyle(color: p.ink, fontSize: 14.5),
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        labelStyle: TextStyle(color: p.inkSecondary),
        hintStyle: TextStyle(color: p.inkTertiary),
        filled: true,
        fillColor: p.surfaceElevated,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: p.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: p.border),
        ),
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.status});

  final SyncStatus status;

  @override
  Widget build(BuildContext context) {
    final (Color color, String text) = switch (status) {
      SyncStatus.synced => (AstralithColors.vibrantGreen, 'SYNCED'),
      SyncStatus.syncing => (AstralithColors.solarYellow, 'SYNCING'),
      SyncStatus.offline => (AstralithColors.warningAmber, 'OFFLINE'),
      SyncStatus.error => (AstralithColors.errorRed, 'ERROR'),
      SyncStatus.idle => (AstralithColors.skyCyan, 'READY'),
      SyncStatus.unconfigured => (AstralithColors.mutedDarkText, 'LOCAL'),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.16),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: color,
          fontSize: 10.5,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.6,
        ),
      ),
    );
  }
}
