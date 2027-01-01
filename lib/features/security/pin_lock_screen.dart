import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/astralith_colors.dart';
import '../../core/theme/astralith_theme.dart';
import '../../core/utils/haptics.dart';
import '../../core/widgets/astralith_icon.dart';
import '../../core/widgets/open_ui_motion.dart';
import '../../state/astralith_providers.dart';

enum PinLockMode { unlock, setup }

/// 6-Digit PIN & Biometric Security Screen (PRD Section 8.2)
class PinLockScreen extends ConsumerStatefulWidget {
  const PinLockScreen({
    super.key,
    required this.mode,
  });

  final PinLockMode mode;

  @override
  ConsumerState<PinLockScreen> createState() => _PinLockScreenState();
}

class _PinLockScreenState extends ConsumerState<PinLockScreen> {
  String _pin = '';
  String? _firstSetupPin;
  String? _errorText;
  bool _biometricAvailable = false;
  int _lockoutSeconds = 0;
  int _shakeTrigger = 0;
  Timer? _lockoutTimer;

  @override
  void initState() {
    super.initState();
    ref.read(securityServiceProvider).setScreenSecure(true);
    _checkLockout();
    _initBiometrics();
  }

  @override
  void dispose() {
    _lockoutTimer?.cancel();
    final privacyOn = ref.read(privacyModeProvider);
    if (!privacyOn) {
      ref.read(securityServiceProvider).setScreenSecure(false);
    }
    super.dispose();
  }

  Future<void> _checkLockout() async {
    final rem =
        await ref.read(securityServiceProvider).getLockoutRemainingSeconds();
    if (!mounted || rem <= 0) return;
    _startLockoutCountdown(rem);
  }

  void _startLockoutCountdown(int seconds) {
    _lockoutTimer?.cancel();
    setState(() => _lockoutSeconds = seconds);
    _lockoutTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (_lockoutSeconds <= 1) {
        t.cancel();
        setState(() {
          _lockoutSeconds = 0;
          _errorText = null;
        });
      } else {
        setState(() => _lockoutSeconds--);
      }
    });
  }

  Future<void> _initBiometrics() async {
    final security = ref.read(securityServiceProvider);
    final available = await security.isBiometricAvailable();
    if (!mounted) return;
    setState(() => _biometricAvailable = available);

    final state = ref.read(astralithProvider).valueOrNull;
    if (widget.mode == PinLockMode.unlock &&
        available &&
        (state?.user.biometricEnabled ?? false)) {
      _tryBiometricUnlock();
    }
  }

  Future<void> _tryBiometricUnlock() async {
    final security = ref.read(securityServiceProvider);
    final ok = await security.authenticateWithBiometrics(
      reason: 'Unlock Astralith with biometrics',
    );
    if (ok && mounted) {
      AstralithHaptics.success();
      ref.read(astralithProvider.notifier).unlockApp();
    }
  }

  Future<void> _onDigit(String digit) async {
    if (_pin.length >= 6 || _lockoutSeconds > 0) return;
    AstralithHaptics.light();
    setState(() {
      _errorText = null;
      _pin += digit;
    });

    if (_pin.length == 6) {
      await Future<void>.delayed(const Duration(milliseconds: 120));
      if (!mounted) return;
      await _handleSixDigits(_pin);
    }
  }

  void _onBackspace() {
    if (_pin.isEmpty) return;
    AstralithHaptics.light();
    setState(() => _pin = _pin.substring(0, _pin.length - 1));
  }

  Future<void> _handleSixDigits(String entered) async {
    final state = ref.read(astralithProvider).valueOrNull;
    if (state == null) return;
    final s = state.strings;

    if (widget.mode == PinLockMode.unlock) {
      final security = ref.read(securityServiceProvider);
      final stored = state.user.pinHash ?? '';
      if (security.verifyPin(entered, stored)) {
        await security.clearFailedPinAttempts();
        // Auto-upgrade legacy v1 PIN hash to hardened v2 10,000-round HMAC
        if (!stored.startsWith('v2:')) {
          unawaited(ref.read(astralithProvider.notifier).setPin(entered));
        }
        AstralithHaptics.success();
        ref.read(astralithProvider.notifier).unlockApp();
      } else {
        AstralithHaptics.error();
        final lockSecs = await security.recordFailedPinAttempt();
        if (!mounted) return;
        final isId = state.user.languageCode == 'id';
        if (lockSecs > 0) {
          _startLockoutCountdown(lockSecs);
        }
        setState(() {
          _pin = '';
          _shakeTrigger++;
          _errorText = lockSecs > 0
              ? (isId
                  ? 'Terlalu banyak percobaan. Tunggu ${lockSecs}d.'
                  : 'Too many attempts. Wait ${lockSecs}s.')
              : s.wrongPin;
        });
      }
      return;
    }

    // Setup mode (enter -> confirm)
    if (_firstSetupPin == null) {
      AstralithHaptics.medium();
      setState(() {
        _firstSetupPin = entered;
        _pin = '';
      });
    } else if (_firstSetupPin == entered) {
      AstralithHaptics.success();
      await ref.read(astralithProvider.notifier).setPin(entered);
      if (mounted) Navigator.of(context).pop();
    } else {
      AstralithHaptics.error();
      setState(() {
        _firstSetupPin = null;
        _pin = '';
        _shakeTrigger++;
        _errorText = s.wrongPin;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(astralithProvider).valueOrNull;
    final s = state?.strings;

    final title = widget.mode == PinLockMode.unlock
        ? (s?.enterPin ?? 'Enter 6-Digit PIN')
        : (_firstSetupPin == null
            ? (s?.createPin ?? 'Create 6-Digit PIN')
            : (s?.confirmPin ?? 'Confirm 6-Digit PIN'));

    return Scaffold(
      backgroundColor: AstralithColors.obsidianBg,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 20),
          child: Column(
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: widget.mode == PinLockMode.setup
                    ? IconButton(
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const AstralithIcon(
                          AwesomeIcon.closeCircle,
                          size: 22,
                          color: AstralithColors.pureWhite,
                        ),
                      )
                    : const SizedBox(height: 44),
              ),
              const Spacer(),
              Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: const LinearGradient(
                    colors: [
                      AstralithColors.solarYellow,
                      AstralithColors.mintEmerald,
                    ],
                  ),
                ),
                alignment: Alignment.center,
                child: const AstralithIcon(
                  AwesomeIcon.lock,
                  color: AstralithColors.obsidianBg,
                  size: 28,
                ),
              ),
              const SizedBox(height: 22),
              Text(
                title,
                style: const TextStyle(
                  color: AstralithColors.pureWhite,
                  fontSize: 21,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 22),

              // 6 PIN Dots with Family (1602154056) error shake + spring-pop per digit
              OpenUiShake(
                trigger: _shakeTrigger,
                amplitude: 10.0,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(6, (index) {
                    final filled = index < _pin.length;
                    return AnimatedScale(
                      scale: filled ? 1.18 : 1.0,
                      duration: const Duration(milliseconds: 190),
                      curve: Curves.easeOutBack,
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 160),
                        margin: const EdgeInsets.symmetric(horizontal: 8),
                        width: 14,
                        height: 14,
                        decoration: BoxDecoration(
                          color: _errorText != null && _pin.isEmpty
                              ? AstralithColors.errorRed.withOpacity(0.85)
                              : (filled
                                  ? AstralithColors.solarYellow
                                  : Colors.white.withOpacity(0.16)),
                          shape: BoxShape.circle,
                          boxShadow: filled
                              ? [
                                  BoxShadow(
                                    color: AstralithColors.solarYellow
                                        .withOpacity(0.42),
                                    blurRadius: 8,
                                  ),
                                ]
                              : null,
                        ),
                      ),
                    );
                  }),
                ),
              ),
              const SizedBox(height: 14),
              SizedBox(
                height: 22,
                child: (_lockoutSeconds > 0 || _errorText != null)
                    ? Text(
                        _lockoutSeconds > 0
                            ? ((state?.user.languageCode == 'id')
                                ? 'Terkunci sementara · tunggu ${_lockoutSeconds}d'
                                : 'Locked temporarily · wait ${_lockoutSeconds}s')
                            : _errorText!,
                        style: const TextStyle(
                          color: AstralithColors.errorRed,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      )
                    : null,
              ),
              const Spacer(),

              // PIN Numpad
              _pinRow(['1', '2', '3']),
              const SizedBox(height: 12),
              _pinRow(['4', '5', '6']),
              const SizedBox(height: 12),
              _pinRow(['7', '8', '9']),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: (widget.mode == PinLockMode.unlock &&
                            _biometricAvailable &&
                            (state?.user.biometricEnabled ?? false))
                        ? _PinKeyButton(
                            onTap: _tryBiometricUnlock,
                            child: const AstralithIcon(
                              AwesomeIcon.fingerprint,
                              color: AstralithColors.solarYellow,
                              size: 28,
                            ),
                          )
                        : const SizedBox.shrink(),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _PinKeyButton(
                      onTap: () => _onDigit('0'),
                      child: Text(
                        '0',
                        style: AstralithTheme.numericStyle(fontSize: 24),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _PinKeyButton(
                      onTap: _onBackspace,
                      child: const AstralithIcon(
                        AwesomeIcon.backspace,
                        color: AstralithColors.pureWhite,
                        size: 22,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
            ],
          ),
        ),
      ),
    );
  }

  Widget _pinRow(List<String> digits) {
    return Row(
      children: [
        for (int i = 0; i < digits.length; i++) ...[
          if (i > 0) const SizedBox(width: 12),
          Expanded(
            child: _PinKeyButton(
              onTap: () => _onDigit(digits[i]),
              child: Text(
                digits[i],
                style: AstralithTheme.numericStyle(fontSize: 24),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _PinKeyButton extends StatelessWidget {
  const _PinKeyButton({
    required this.onTap,
    required this.child,
  });

  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AstralithColors.glassFill,
      borderRadius: BorderRadius.circular(24),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(24),
        child: SizedBox(
          height: 58,
          child: Center(child: child),
        ),
      ),
    );
  }
}
