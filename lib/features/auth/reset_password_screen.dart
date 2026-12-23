import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/astralith_colors.dart';
import '../../core/theme/astralith_theme.dart';
import '../../core/utils/haptics.dart';
import '../../core/widgets/astralith_icon.dart';
import '../../core/widgets/spring_pressable.dart';
import '../../services/cloud_sync_service.dart';
import '../../state/astralith_providers.dart';

/// Full-screen minimalist "Create New Password" screen automatically presented
/// when the user opens a Supabase Password Recovery deep link (`com.astralith.app://login-callback`).
class ResetPasswordScreen extends ConsumerStatefulWidget {
  const ResetPasswordScreen({super.key});

  @override
  ConsumerState<ResetPasswordScreen> createState() =>
      _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends ConsumerState<ResetPasswordScreen> {
  final _passCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();
  bool _obscurePass = true;
  bool _obscureConfirm = true;
  bool _isSaving = false;
  String? _errorText;

  @override
  void dispose() {
    _passCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_isSaving) return;
    final state = ref.read(astralithProvider).valueOrNull;
    if (state == null) return;
    final s = state.strings;
    final pass = _passCtrl.text;
    final confirm = _confirmCtrl.text;

    if (!CloudSyncService.isStrongPassword(pass)) {
      AstralithHaptics.error();
      setState(() => _errorText = s.passwordWeakRule);
      return;
    }
    if (pass != confirm) {
      AstralithHaptics.error();
      setState(() => _errorText = s.passwordMismatch);
      return;
    }

    AstralithHaptics.medium();
    setState(() {
      _isSaving = true;
      _errorText = null;
    });

    final res = await ref
        .read(cloudSyncProvider.notifier)
        .completePasswordRecovery(pass);
    if (!mounted) return;

    if (!res.success) {
      AstralithHaptics.error();
      setState(() {
        _isSaving = false;
        _errorText = res.errorMessage ?? s.passwordWeakRule;
      });
      return;
    }

    AstralithHaptics.success();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(s.passwordUpdatedSuccess),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(astralithProvider).valueOrNull;
    final syncSnap = ref.watch(cloudSyncProvider);
    if (state == null) return const SizedBox.shrink();
    final s = state.strings;

    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 400),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 60,
                      height: 60,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.black,
                        border: Border.all(
                          color: Colors.white.withOpacity(0.18),
                        ),
                      ),
                      child: ClipOval(
                        child: Image.asset(
                          'assets/images/astralith_logo.jpg',
                          fit: BoxFit.cover,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    s.createNewPasswordTitle,
                    textAlign: TextAlign.center,
                    style: AstralithTheme.displayStyle(
                      color: AstralithColors.pureWhite,
                      fontSize: 26,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.6,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    syncSnap.userEmail != null && syncSnap.userEmail!.isNotEmpty
                        ? '${syncSnap.userEmail}\n${s.createNewPasswordSubtitle}'
                        : s.createNewPasswordSubtitle,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white.withOpacity(0.6),
                      fontSize: 13.2,
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 24),
                  _PasswordField(
                    controller: _passCtrl,
                    hint: s.newPassword,
                    obscure: _obscurePass,
                    onToggleObscure: () =>
                        setState(() => _obscurePass = !_obscurePass),
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: 8),
                  _PasswordStrengthBar(
                    password: _passCtrl.text,
                    isId: state.user.languageCode == 'id',
                  ),
                  const SizedBox(height: 12),
                  _PasswordField(
                    controller: _confirmCtrl,
                    hint: s.confirmNewPassword,
                    obscure: _obscureConfirm,
                    onToggleObscure: () =>
                        setState(() => _obscureConfirm = !_obscureConfirm),
                    onSubmitted: (_) => _submit(),
                  ),
                  if (_errorText != null) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: AstralithColors.novaCoral.withOpacity(0.14),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: AstralithColors.novaCoral.withOpacity(0.35),
                        ),
                      ),
                      child: Text(
                        _errorText!,
                        style: const TextStyle(
                          color: AstralithColors.novaCoral,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 20),
                  SpringPressable(
                    enableHaptic: true,
                    onTap: _isSaving ? null : _submit,
                    child: Container(
                      height: 52,
                      decoration: BoxDecoration(
                        color: AstralithColors.pureWhite,
                        borderRadius: BorderRadius.circular(26),
                      ),
                      alignment: Alignment.center,
                      child: _isSaving
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.2,
                                color: AstralithColors.obsidianBg,
                              ),
                            )
                          : Text(
                              s.saveNewPassword,
                              style: AstralithTheme.displayStyle(
                                color: AstralithColors.obsidianBg,
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextButton(
                    onPressed: _isSaving
                        ? null
                        : () async {
                            AstralithHaptics.light();
                            await ref
                                .read(cloudSyncProvider.notifier)
                                .cancelPasswordRecovery();
                          },
                    child: Text(
                      s.cancel,
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.6),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Profile Settings sheet for logged-in Email users to securely change their password
/// (verifies current password via fresh Supabase re-authentication before updating).
class ChangePasswordSheet extends ConsumerStatefulWidget {
  const ChangePasswordSheet({super.key});

  @override
  ConsumerState<ChangePasswordSheet> createState() =>
      _ChangePasswordSheetState();
}

class _ChangePasswordSheetState extends ConsumerState<ChangePasswordSheet> {
  final _currentCtrl = TextEditingController();
  final _newCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();
  bool _obscureCurrent = true;
  bool _obscureNew = true;
  bool _obscureConfirm = true;
  bool _isSaving = false;
  String? _errorText;

  @override
  void dispose() {
    _currentCtrl.dispose();
    _newCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_isSaving) return;
    final state = ref.read(astralithProvider).valueOrNull;
    if (state == null) return;
    final s = state.strings;

    final cur = _currentCtrl.text;
    final next = _newCtrl.text;
    final confirm = _confirmCtrl.text;

    if (cur.isEmpty) {
      AstralithHaptics.error();
      setState(() => _errorText = s.currentPassword);
      return;
    }
    if (!CloudSyncService.isStrongPassword(next)) {
      AstralithHaptics.error();
      setState(() => _errorText = s.passwordWeakRule);
      return;
    }
    if (next != confirm) {
      AstralithHaptics.error();
      setState(() => _errorText = s.passwordMismatch);
      return;
    }

    AstralithHaptics.medium();
    setState(() {
      _isSaving = true;
      _errorText = null;
    });

    final res = await ref.read(cloudSyncProvider.notifier).changePassword(
          currentPassword: cur,
          newPassword: next,
        );
    if (!mounted) return;

    if (!res.success) {
      AstralithHaptics.error();
      setState(() {
        _isSaving = false;
        _errorText = res.errorMessage ?? s.passwordWeakRule;
      });
      return;
    }

    AstralithHaptics.success();
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(astralithProvider).valueOrNull;
    if (state == null) return const SizedBox.shrink();
    final s = state.strings;
    final p = AstralithPalette.of(context);

    return SafeArea(
      top: false,
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(AstralithTheme.sheetRadius),
        ),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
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
              MediaQuery.viewInsetsOf(context).bottom + 24,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 38,
                      height: 4,
                      decoration: BoxDecoration(
                        color: p.borderStrong,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    s.changePassword,
                    style: AstralithTheme.displayStyle(
                      color: p.ink,
                      fontSize: 19,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    s.createNewPasswordSubtitle,
                    style: TextStyle(
                      color: p.inkSecondary,
                      fontSize: 12.8,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 16),
                  _PasswordField(
                    controller: _currentCtrl,
                    hint: s.currentPassword,
                    obscure: _obscureCurrent,
                    palette: p,
                    onToggleObscure: () =>
                        setState(() => _obscureCurrent = !_obscureCurrent),
                  ),
                  const SizedBox(height: 10),
                  _PasswordField(
                    controller: _newCtrl,
                    hint: s.newPassword,
                    obscure: _obscureNew,
                    palette: p,
                    onToggleObscure: () =>
                        setState(() => _obscureNew = !_obscureNew),
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: 8),
                  _PasswordStrengthBar(
                    password: _newCtrl.text,
                    isId: state.user.languageCode == 'id',
                  ),
                  const SizedBox(height: 10),
                  _PasswordField(
                    controller: _confirmCtrl,
                    hint: s.confirmNewPassword,
                    obscure: _obscureConfirm,
                    palette: p,
                    onToggleObscure: () =>
                        setState(() => _obscureConfirm = !_obscureConfirm),
                    onSubmitted: (_) => _submit(),
                  ),
                  if (_errorText != null) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: AstralithColors.novaCoral.withOpacity(0.14),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: AstralithColors.novaCoral.withOpacity(0.35),
                        ),
                      ),
                      child: Text(
                        _errorText!,
                        style: const TextStyle(
                          color: AstralithColors.novaCoral,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 18),
                  SpringPressable(
                    enableHaptic: true,
                    onTap: _isSaving ? null : _submit,
                    child: Container(
                      height: 52,
                      decoration: BoxDecoration(
                        color: p.pillActiveBg,
                        borderRadius: BorderRadius.circular(26),
                      ),
                      alignment: Alignment.center,
                      child: _isSaving
                          ? SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.2,
                                color: p.pillActiveInk,
                              ),
                            )
                          : Text(
                              s.saveNewPassword,
                              style: AstralithTheme.displayStyle(
                                color: p.pillActiveInk,
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PasswordField extends StatelessWidget {
  const _PasswordField({
    required this.controller,
    required this.hint,
    required this.obscure,
    required this.onToggleObscure,
    this.palette,
    this.onChanged,
    this.onSubmitted,
  });

  final TextEditingController controller;
  final String hint;
  final bool obscure;
  final VoidCallback onToggleObscure;
  final AstralithPalette? palette;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;

  @override
  Widget build(BuildContext context) {
    final bg = palette != null
        ? palette!.surfaceElevated
        : Colors.white.withOpacity(0.08);
    final border = palette != null
        ? palette!.border
        : Colors.white.withOpacity(0.14);
    final ink = palette != null ? palette!.ink : AstralithColors.pureWhite;
    final muted =
        palette != null ? palette!.inkTertiary : Colors.white.withOpacity(0.45);

    return Container(
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: border),
      ),
      child: TextField(
        controller: controller,
        obscureText: obscure,
        onChanged: onChanged,
        onSubmitted: onSubmitted,
        style: TextStyle(color: ink, fontSize: 14.5, fontWeight: FontWeight.w500),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: TextStyle(color: muted, fontSize: 14),
          prefixIcon: Padding(
            padding: const EdgeInsets.only(left: 14, right: 10),
            child: AstralithIcon(AwesomeIcon.lock, color: muted, size: 18),
          ),
          prefixIconConstraints:
              const BoxConstraints(minWidth: 42, minHeight: 20),
          suffixIcon: IconButton(
            onPressed: onToggleObscure,
            icon: AstralithIcon(
              obscure ? AwesomeIcon.eye : AwesomeIcon.eyeSlash,
              color: muted,
              size: 18,
            ),
          ),
          border: InputBorder.none,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
        ),
      ),
    );
  }
}

class _PasswordStrengthBar extends StatelessWidget {
  const _PasswordStrengthBar({
    required this.password,
    required this.isId,
  });

  final String password;
  final bool isId;

  @override
  Widget build(BuildContext context) {
    if (password.isEmpty) return const SizedBox.shrink();
    int score = 0;
    if (password.length >= 8) score++;
    if (RegExp(r'[A-Za-z]').hasMatch(password)) score++;
    if (RegExp(r'[0-9]').hasMatch(password)) score++;
    if (password.length >= 12 ||
        RegExp(r'[^A-Za-z0-9]').hasMatch(password)) {
      score++;
    }

    final (label, color) = switch (score) {
      <= 1 => (isId ? 'Lemah' : 'Weak', AstralithColors.novaCoral),
      2 => (isId ? 'Cukup' : 'Fair', AstralithColors.warningAmber),
      3 => (isId ? 'Kuat' : 'Strong', AstralithColors.skyCyan),
      _ => (isId ? 'Sangat Kuat' : 'Very Strong', AstralithColors.vibrantGreen),
    };

    return Row(
      children: [
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: score / 4,
              minHeight: 4,
              backgroundColor: Colors.white.withOpacity(0.12),
              valueColor: AlwaysStoppedAnimation<Color>(color),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Text(
          label,
          style: TextStyle(
            color: color,
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}
