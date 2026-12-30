import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/astralith_colors.dart';
import '../../core/theme/astralith_theme.dart';
import '../../core/utils/haptics.dart';
import '../../core/widgets/astralith_icon.dart';
import '../../services/app_update_service.dart';
import '../../state/astralith_providers.dart';

/// Direct Bug Report Sheet ("Lapor Bug") routing straight to Developer's
/// WhatsApp (`089525618110`) and Email (`work.andrefirmansah@gmail.com`)
/// with pre-filled app version & Android OS diagnostics.
class ReportBugSheet extends ConsumerStatefulWidget {
  const ReportBugSheet({super.key});

  static const String supportEmail = 'work.andrefirmansah@gmail.com';
  static const String supportWaDisplay = '089525618110';
  static const String supportWaInternational = '6289525618110';

  @override
  ConsumerState<ReportBugSheet> createState() => _ReportBugSheetState();
}

class _ReportBugSheetState extends ConsumerState<ReportBugSheet> {
  final _descCtrl = TextEditingController();

  @override
  void dispose() {
    _descCtrl.dispose();
    super.dispose();
  }

  String _buildReportMessage({
    required String version,
    required bool isId,
  }) {
    final userText = _descCtrl.text.trim();
    final osInfo = Platform.isAndroid
        ? 'Android (${Platform.operatingSystemVersion})'
        : Platform.operatingSystem;
    if (isId) {
      return 'Halo, saya ingin melaporkan bug di Astralith.\n\n'
          'Deskripsi Bug:\n'
          '${userText.isEmpty ? '(tulis kendala yang dialami di sini)' : userText}\n\n'
          'Info Aplikasi:\n'
          '- Versi: v$version\n'
          '- Perangkat: $osInfo';
    }
    return 'Hi, I would like to report a bug in Astralith.\n\n'
        'Bug Description:\n'
        '${userText.isEmpty ? '(describe the issue here)' : userText}\n\n'
        'App Diagnostics:\n'
        '- Version: v$version\n'
        '- Device: $osInfo';
  }

  Future<void> _sendViaWhatsApp(String version, bool isId) async {
    AstralithHaptics.medium();
    final msg = _buildReportMessage(version: version, isId: isId);
    final url =
        'https://wa.me/${ReportBugSheet.supportWaInternational}?text=${Uri.encodeComponent(msg)}';
    final ok = await ref.read(appUpdateServiceProvider).openReleaseUrl(url);
    if (!mounted) return;
    if (!ok) {
      await Clipboard.setData(
        const ClipboardData(text: ReportBugSheet.supportWaDisplay),
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          content: Text(
            isId
                ? 'WhatsApp tidak terbuka. Nomor ${ReportBugSheet.supportWaDisplay} disalin.'
                : 'Could not open WhatsApp. Number copied.',
          ),
        ),
      );
    }
  }

  Future<void> _sendViaEmail(String version, bool isId) async {
    AstralithHaptics.medium();
    final subject = '[Astralith Bug Report v$version]';
    final body = _buildReportMessage(version: version, isId: isId);
    final mailto =
        'mailto:${ReportBugSheet.supportEmail}?subject=${Uri.encodeComponent(subject)}&body=${Uri.encodeComponent(body)}';
    final ok = await ref.read(appUpdateServiceProvider).openReleaseUrl(mailto);
    if (!mounted) return;
    if (!ok) {
      await Clipboard.setData(
        const ClipboardData(text: ReportBugSheet.supportEmail),
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          content: Text(
            isId
                ? 'Aplikasi email tidak ditemukan. Alamat ${ReportBugSheet.supportEmail} disalin.'
                : 'No email app found. Address copied.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = AstralithPalette.of(context);
    final appState = ref.watch(astralithProvider).valueOrNull;
    final updateState = ref.watch(appUpdateProvider);
    final isId = appState?.user.languageCode == 'id';
    final version = updateState.installedVersion.isNotEmpty
        ? updateState.installedVersion
        : AppUpdateService.fallbackAppVersion;

    return Container(
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(AstralithTheme.sheetRadius),
        ),
        border: Border(top: BorderSide(color: p.borderStrong)),
      ),
      padding: EdgeInsets.fromLTRB(
        20,
        12,
        20,
        MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: SafeArea(
        top: false,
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
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: AstralithColors.novaCoral.withOpacity(0.14),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    alignment: Alignment.center,
                    child: const Icon(
                      Icons.bug_report_rounded,
                      size: 22,
                      color: AstralithColors.novaCoral,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isId ? 'Lapor Bug' : 'Report Bug',
                          style: AstralithTheme.displayStyle(
                            color: p.ink,
                            fontSize: 19,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          isId
                              ? 'Laporkan bug langsung via WhatsApp atau Email'
                              : 'Send a bug report directly via WhatsApp or Email',
                          style: TextStyle(
                            color: p.inkSecondary,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Material(
                    color: p.surfaceElevated,
                    shape: const CircleBorder(),
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: () => Navigator.of(context).pop(),
                      child: SizedBox(
                        width: 34,
                        height: 34,
                        child: Center(
                          child: AstralithIcon(
                            AwesomeIcon.closeCircle,
                            size: 18,
                            color: p.inkSecondary,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 16),

              // Optional quick bug description pre-filled into WA / Email
              TextField(
                controller: _descCtrl,
                maxLines: 3,
                minLines: 2,
                style: TextStyle(color: p.ink, fontSize: 13.5),
                decoration: InputDecoration(
                  hintText: isId
                      ? 'Ceritakan bug yang dialami (opsional — otomatis ikut terkirim)...'
                      : 'Describe the bug (optional — auto-attached to message)...',
                  hintStyle: TextStyle(color: p.inkTertiary, fontSize: 12.5),
                  filled: true,
                  fillColor: p.surfaceElevated,
                  contentPadding: const EdgeInsets.all(14),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide(color: p.border),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide(color: p.border),
                  ),
                ),
              ),

              const SizedBox(height: 14),

              // 1. Direct WhatsApp Button
              ElevatedButton.icon(
                onPressed: () => _sendViaWhatsApp(version, isId),
                icon: const Icon(
                  Icons.chat_rounded,
                  size: 19,
                  color: Colors.white,
                ),
                label: Text(
                  'WhatsApp · ${ReportBugSheet.supportWaDisplay}',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF25D366),
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
              ),

              const SizedBox(height: 10),

              // 2. Direct Email Button
              ElevatedButton.icon(
                onPressed: () => _sendViaEmail(version, isId),
                icon: AstralithIcon(
                  AwesomeIcon.mail,
                  size: 18,
                  color: p.pillActiveInk,
                ),
                label: const FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    'Email · ${ReportBugSheet.supportEmail}',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: p.pillActiveBg,
                  foregroundColor: p.pillActiveInk,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(
                    vertical: 14,
                    horizontal: 14,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
              ),

              const SizedBox(height: 12),

              // Quick Copy Fallbacks
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Clipboard.setData(
                          const ClipboardData(
                            text: ReportBugSheet.supportWaDisplay,
                          ),
                        );
                        AstralithHaptics.light();
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            behavior: SnackBarBehavior.floating,
                            duration: const Duration(seconds: 2),
                            content: Text(
                              isId ? 'Nomor WA disalin' : 'WhatsApp copied',
                            ),
                          ),
                        );
                      },
                      icon: AstralithIcon(
                        AwesomeIcon.copyText,
                        size: 14,
                        color: p.inkSecondary,
                      ),
                      label: Text(
                        isId ? 'Salin WA' : 'Copy WA',
                        style: TextStyle(
                          color: p.inkSecondary,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(color: p.border),
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Clipboard.setData(
                          const ClipboardData(
                            text: ReportBugSheet.supportEmail,
                          ),
                        );
                        AstralithHaptics.light();
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            behavior: SnackBarBehavior.floating,
                            duration: const Duration(seconds: 2),
                            content: Text(
                              isId ? 'Email disalin' : 'Email copied',
                            ),
                          ),
                        );
                      },
                      icon: AstralithIcon(
                        AwesomeIcon.copyText,
                        size: 14,
                        color: p.inkSecondary,
                      ),
                      label: Text(
                        isId ? 'Salin Email' : 'Copy Email',
                        style: TextStyle(
                          color: p.inkSecondary,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(color: p.border),
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'Astralith v$version · ${isId ? 'Data saldo & transaksi tidak ikut dikirim' : 'Balances & transactions are never shared'}',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: p.inkTertiary,
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
