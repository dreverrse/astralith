import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../core/theme/astralith_colors.dart';
import '../../core/theme/astralith_theme.dart';
import '../../core/utils/haptics.dart';
import '../../core/widgets/astralith_icon.dart';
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
    final appState = ref.watch(astralithProvider).valueOrNull;
    final syncState = ref.watch(cloudSyncProvider);
    if (appState == null) return const SizedBox.shrink();

    final s = appState.strings;
    final isBusy = syncState.status == SyncStatus.syncing;

    return Container(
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
                  color: Colors.white24,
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
                    style: const TextStyle(
                      color: AstralithColors.pureWhite,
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
              style: const TextStyle(
                color: AstralithColors.mutedDarkText,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 18),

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
                    const AstralithIcon(
                      AwesomeIcon.verify,
                      size: 22,
                      color: AstralithColors.vibrantGreen,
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
                            style: const TextStyle(
                              color: AstralithColors.pureWhite,
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            syncState.lastSyncedAt != null
                                ? '${s.syncedWithGoogle} · ${DateFormat('dd MMM, HH:mm').format(syncState.lastSyncedAt!)}'
                                : s.googleSyncReady,
                            style: const TextStyle(
                              color: AstralithColors.mutedDarkText,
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

            if (!syncState.isConfigured) ...[
              _darkInput(
                _urlCtrl,
                s.supabaseUrlLabel,
                hint: 'https://xxxx.supabase.co',
              ),
              const SizedBox(height: 10),
              _darkInput(_keyCtrl, s.supabaseKeyLabel, hint: 'eyJhbGci...'),
              const SizedBox(height: 16),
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
                  backgroundColor: AstralithColors.pureWhite,
                  foregroundColor: AstralithColors.obsidianBg,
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
            ] else if (!syncState.isSignedIn) ...[
              _darkInput(
                _emailCtrl,
                'Email',
                keyboardType: TextInputType.emailAddress,
              ),
              const SizedBox(height: 10),
              _darkInput(_passwordCtrl, 'Password', obscure: true),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: isBusy
                    ? null
                    : () async {
                        AstralithHaptics.medium();
                        final notifier = ref.read(cloudSyncProvider.notifier);
                        if (_isSignUpMode) {
                          await notifier.signUp(
                            email: _emailCtrl.text,
                            password: _passwordCtrl.text,
                          );
                        } else {
                          await notifier.signIn(
                            email: _emailCtrl.text,
                            password: _passwordCtrl.text,
                          );
                        }
                      },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AstralithColors.pureWhite,
                  foregroundColor: AstralithColors.obsidianBg,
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
                  color: AstralithColors.glassFill,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: AstralithColors.glassBorder),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      syncState.userEmail ?? 'Connected Account',
                      style: const TextStyle(
                        color: AstralithColors.pureWhite,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      syncState.lastSyncedAt != null
                          ? 'Last sync: ${DateFormat('dd MMM yyyy, HH:mm').format(syncState.lastSyncedAt!)}'
                          : s.offlineMode,
                      style: const TextStyle(
                        color: AstralithColors.mutedDarkText,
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
                        await ref.read(cloudSyncProvider.notifier).syncNow();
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
                  isBusy ? s.syncing : s.syncNow,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
              const SizedBox(height: 10),
              TextButton(
                onPressed: () async {
                  AstralithHaptics.light();
                  await ref.read(cloudSyncProvider.notifier).signOut();
                },
                child: Text(
                  s.signOut,
                  style: const TextStyle(
                    color: AstralithColors.errorRed,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _darkInput(
    TextEditingController ctrl,
    String label, {
    String? hint,
    bool obscure = false,
    TextInputType? keyboardType,
  }) {
    return TextField(
      controller: ctrl,
      obscureText: obscure,
      keyboardType: keyboardType,
      style: const TextStyle(color: AstralithColors.pureWhite, fontSize: 14.5),
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        labelStyle: const TextStyle(color: AstralithColors.mutedDarkText),
        hintStyle: TextStyle(color: Colors.white.withOpacity(0.25)),
        filled: true,
        fillColor: AstralithColors.glassFill,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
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
