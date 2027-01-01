import 'dart:math';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/astralith_colors.dart';
import '../../core/theme/astralith_theme.dart';
import '../../core/utils/haptics.dart';
import '../../core/widgets/astralith_icon.dart';
import '../../core/widgets/open_ui_motion.dart';
import '../../core/widgets/spring_pressable.dart';
import '../../services/auth_service.dart';
import '../../state/astralith_providers.dart';
import '../legal/privacy_policy_sheet.dart';

/// Ultra-Minimalist Cosmic Indigo-Horizon Login & Register Screen (v2.20.0).
/// Pure OLED black top fading into a luminous royal-indigo / periwinkle horizon
/// bloom with delicate starlight specks, frosted minimalist inputs, Google OAuth,
/// Email/Password Auth, and instant Demo Mode.
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({
    super.key,
    this.onReplayWelcome,
  });

  final VoidCallback? onReplayWelcome;

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen>
    with TickerProviderStateMixin {
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  bool _isSignUp = false;
  bool _obscurePassword = true;
  bool _isLoadingGoogle = false;
  bool _isLoadingEmail = false;
  bool _emailAuthSuccess = false;
  bool _isLoadingDemo = false;
  int _formShakeTrigger = 0;
  String? _errorText;
  String? _infoText;

  late final AnimationController _entryController;
  late final AnimationController _ambientController;
  late final Animation<double> _fadeAnim;
  late final Animation<Offset> _slideAnim;

  @override
  void initState() {
    super.initState();
    _entryController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 520),
    )..forward();

    _ambientController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 12),
    )..repeat();

    _fadeAnim = CurvedAnimation(
      parent: _entryController,
      curve: Curves.easeOutCubic,
    );
    _slideAnim = Tween<Offset>(
      begin: const Offset(0, 0.03),
      end: Offset.zero,
    ).animate(_fadeAnim);
  }

  @override
  void dispose() {
    _entryController.dispose();
    _ambientController.dispose();
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  Future<void> _handleGoogleSignIn() async {
    if (_isLoadingGoogle || _isLoadingEmail) return;
    AstralithHaptics.medium();
    setState(() {
      _isLoadingGoogle = true;
      _errorText = null;
      _infoText = null;
    });

    final authService = ref.read(authServiceProvider);
    await ref.read(cloudSyncProvider.notifier).ensureInitialized();
    final syncConfigured = ref.read(cloudSyncProvider).isConfigured;
    final result = await authService.signInWithGoogle(
      linkSupabase: syncConfigured,
    );

    if (!mounted) return;
    setState(() => _isLoadingGoogle = false);

    if (result.status == GoogleAuthStatus.oauthRedirected) {
      setState(() {
        _infoText = ref
                .read(astralithProvider)
                .valueOrNull
                ?.strings
                .googleOAuthRedirected ??
            'Complete Google sign-in in your browser to sync automatically.';
      });
      return;
    }

    if (result.status == GoogleAuthStatus.success && result.email != null) {
      AstralithHaptics.success();
      await ref.read(astralithProvider.notifier).completeAuthSession(
            name: result.displayName ?? 'Astralith User',
            email: result.email!,
            avatarUrl: result.photoUrl,
            provider: 'google',
          );
      return;
    }

    if (result.status == GoogleAuthStatus.needsFallbackPicker) {
      if (syncConfigured) {
        AstralithHaptics.error();
        setState(() {
          _errorText =
              result.message ?? 'Google OAuth failed. Check internet connection.';
        });
      } else {
        _showGoogleAccountSheet();
      }
    }
  }

  Future<void> _showGoogleAccountSheet() async {
    final state = ref.read(astralithProvider).valueOrNull;
    if (state == null) return;
    final s = state.strings;

    final gEmailCtrl = TextEditingController(
      text: state.user.email ?? '',
    );
    final gNameCtrl = TextEditingController(
      text: (state.user.name == 'Alex Morgan' ||
              state.user.name == 'Astralith User')
          ? ''
          : state.user.name,
    );

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => SafeArea(
        top: false,
        child: ClipRRect(
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(AstralithTheme.sheetRadius),
          ),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
            child: Container(
              decoration: BoxDecoration(
                color: const Color(0xD910121A),
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(AstralithTheme.sheetRadius),
                ),
                border: Border(
                  top: BorderSide(color: Colors.white.withOpacity(0.14)),
                ),
              ),
              padding: EdgeInsets.fromLTRB(
                22,
                14,
                22,
                MediaQuery.viewInsetsOf(ctx).bottom + 26,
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
                          color: Colors.white24,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.08),
                            shape: BoxShape.circle,
                          ),
                          padding: const EdgeInsets.all(8),
                          child: const CustomPaint(
                            painter: _GoogleLogoPainter(),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            s.googlePickerTitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AstralithTheme.displayStyle(
                              color: AstralithColors.pureWhite,
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      s.googlePickerSubtitle,
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.58),
                        fontSize: 13,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 16),
                    _MinimalGlassField(
                      controller: gEmailCtrl,
                      hint: 'Google Email (e.g. name@gmail.com)',
                      icon: AwesomeIcon.mail,
                      keyboardType: TextInputType.emailAddress,
                      autofocus: true,
                    ),
                    const SizedBox(height: 10),
                    _MinimalGlassField(
                      controller: gNameCtrl,
                      hint: s.fullName,
                      icon: AwesomeIcon.user,
                      textCapitalization: TextCapitalization.words,
                    ),
                    const SizedBox(height: 18),
                    SpringPressable(
                      enableHaptic: true,
                      onTap: () async {
                        final email = gEmailCtrl.text.trim();
                        if (!email.contains('@') || !email.contains('.')) {
                          AstralithHaptics.error();
                          return;
                        }
                        final derivedName = gNameCtrl.text.trim().isNotEmpty
                            ? gNameCtrl.text.trim()
                            : email
                                .split('@')
                                .first
                                .split(RegExp(r'[._-]+'))
                                .where((p) => p.isNotEmpty)
                                .map((p) => p[0].toUpperCase() + p.substring(1))
                                .join(' ');
                        AstralithHaptics.success();
                        Navigator.of(ctx).pop();
                        await ref
                            .read(astralithProvider.notifier)
                            .completeAuthSession(
                              name: derivedName.isEmpty
                                  ? 'Google User'
                                  : derivedName,
                              email: email,
                              provider: 'google',
                            );
                      },
                      child: Container(
                        height: 52,
                        decoration: BoxDecoration(
                          color: AstralithColors.pureWhite,
                          borderRadius: BorderRadius.circular(26),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          s.continueWithGoogle,
                          style: const TextStyle(
                            color: AstralithColors.obsidianBg,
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
      ),
    );

    gEmailCtrl.dispose();
    gNameCtrl.dispose();
  }

  Future<void> _handleEmailSubmit() async {
    final state = ref.read(astralithProvider).valueOrNull;
    if (state == null || _isLoadingEmail || _isLoadingGoogle) return;
    final s = state.strings;

    final email = _emailCtrl.text.trim();
    final pass = _passwordCtrl.text;
    if (!email.contains('@') || !email.contains('.') || pass.length < 6) {
      AstralithHaptics.error();
      setState(() {
        _formShakeTrigger++;
        _errorText = s.invalidEmailOrPass;
      });
      return;
    }

    AstralithHaptics.medium();
    setState(() {
      _isLoadingEmail = true;
      _errorText = null;
      _infoText = null;
    });

    await ref.read(cloudSyncProvider.notifier).ensureInitialized();
    final syncState = ref.read(cloudSyncProvider);
    if (syncState.isConfigured) {
      final result = _isSignUp
          ? await ref.read(cloudSyncProvider.notifier).signUp(
                email: email,
                password: pass,
                fullName: _nameCtrl.text.trim(),
              )
          : await ref
              .read(cloudSyncProvider.notifier)
              .signIn(email: email, password: pass);

      if (!mounted) return;

      if (result.needsEmailConfirmation) {
        AstralithHaptics.success();
        setState(() {
          _isLoadingEmail = false;
          _isSignUp = false;
          _infoText = s.emailConfirmRequired;
        });
        return;
      }

      if (!result.isSignedIn) {
        AstralithHaptics.error();
        setState(() {
          _isLoadingEmail = false;
          _formShakeTrigger++;
          _errorText = result.errorMessage ?? s.invalidEmailOrPass;
        });
        return;
      }
    }

    final cloudMetaName = (ref
                .read(cloudSyncServiceProvider)
                .currentAuthUser
                ?.userMetadata?['full_name'] as String?)
            ?.trim() ??
        '';
    final displayName = _nameCtrl.text.trim().isNotEmpty
        ? _nameCtrl.text.trim()
        : (cloudMetaName.isNotEmpty
            ? cloudMetaName
            : email
                .split('@')
                .first
                .split(RegExp(r'[._-]+'))
                .where((p) => p.isNotEmpty)
                .map((p) => p[0].toUpperCase() + p.substring(1))
                .join(' '));

    if (!mounted) return;

    AstralithHaptics.success();
    setState(() => _emailAuthSuccess = true);
    await Future<void>.delayed(const Duration(milliseconds: 340));
    if (!mounted) return;
    await ref.read(astralithProvider.notifier).completeAuthSession(
          name: displayName.isEmpty ? 'Astralith User' : displayName,
          email: email,
          provider: 'email',
          isNewAccount: _isSignUp,
          triggerSync: true,
        );
    if (mounted) {
      setState(() {
        _isLoadingEmail = false;
        _emailAuthSuccess = false;
      });
    }
  }

  Future<void> _showForgotPasswordSheet() async {
    final state = ref.read(astralithProvider).valueOrNull;
    if (state == null) return;
    final s = state.strings;
    final resetCtrl = TextEditingController(text: _emailCtrl.text.trim());
    bool sending = false;
    String? sheetError;

    final sent = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => SafeArea(
          top: false,
          child: ClipRRect(
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(AstralithTheme.sheetRadius),
            ),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
              child: Container(
                decoration: BoxDecoration(
                  color: const Color(0xE010121A),
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(AstralithTheme.sheetRadius),
                  ),
                  border: Border(
                    top: BorderSide(color: Colors.white.withOpacity(0.14)),
                  ),
                ),
                padding: EdgeInsets.fromLTRB(
                  22,
                  14,
                  22,
                  MediaQuery.viewInsetsOf(ctx).bottom + 26,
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
                            color: Colors.white24,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),
                      Text(
                        s.forgotPasswordTitle,
                        style: AstralithTheme.displayStyle(
                          color: AstralithColors.pureWhite,
                          fontSize: 19,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        s.forgotPasswordSubtitle,
                        style: TextStyle(
                          color: Colors.white.withOpacity(0.6),
                          fontSize: 13,
                          height: 1.45,
                        ),
                      ),
                      const SizedBox(height: 16),
                      _MinimalGlassField(
                        controller: resetCtrl,
                        hint: s.emailAddress,
                        icon: AwesomeIcon.mail,
                        keyboardType: TextInputType.emailAddress,
                        autofocus: true,
                      ),
                      if (sheetError != null) ...[
                        const SizedBox(height: 10),
                        _AuthNoticePill(
                          text: sheetError!,
                          color: AstralithColors.novaCoral,
                          icon: AwesomeIcon.warning,
                        ),
                      ],
                      const SizedBox(height: 18),
                      SpringPressable(
                        enableHaptic: true,
                        onTap: sending
                            ? null
                            : () async {
                                setSheetState(() {
                                  sending = true;
                                  sheetError = null;
                                });
                                await ref
                                    .read(cloudSyncProvider.notifier)
                                    .ensureInitialized();
                                final res = await ref
                                    .read(cloudSyncProvider.notifier)
                                    .resetPasswordForEmail(resetCtrl.text);
                                if (!ctx.mounted) return;
                                if (res.success) {
                                  AstralithHaptics.success();
                                  Navigator.of(ctx).pop(true);
                                } else {
                                  AstralithHaptics.error();
                                  setSheetState(() {
                                    sending = false;
                                    sheetError = res.errorMessage;
                                  });
                                }
                              },
                        child: Container(
                          height: 52,
                          decoration: BoxDecoration(
                            color: AstralithColors.pureWhite,
                            borderRadius: BorderRadius.circular(26),
                          ),
                          alignment: Alignment.center,
                          child: sending
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.2,
                                    color: AstralithColors.obsidianBg,
                                  ),
                                )
                              : Text(
                                  s.sendResetLink,
                                  style: AstralithTheme.displayStyle(
                                    color: AstralithColors.obsidianBg,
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
        ),
      ),
    );
    resetCtrl.dispose();

    if (sent == true && mounted) {
      setState(() {
        _errorText = null;
        _infoText = s.resetLinkSent;
      });
    }
  }

  Future<void> _handleEnterDemo() async {
    if (_isLoadingGoogle || _isLoadingEmail || _isLoadingDemo) return;
    AstralithHaptics.medium();
    setState(() {
      _isLoadingDemo = true;
      _errorText = null;
      _infoText = null;
    });
    try {
      await ref.read(astralithProvider.notifier).enterDemoMode();
    } finally {
      if (mounted) setState(() => _isLoadingDemo = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(astralithProvider).valueOrNull;
    if (state == null) {
      return const Scaffold(
        backgroundColor: Colors.black,
        body: Center(
          child: CircularProgressIndicator(
            strokeWidth: 2,
            color: AstralithColors.pureWhite,
          ),
        ),
      );
    }

    final s = state.strings;
    final isId = state.user.languageCode == 'id';

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: Colors.black,
        resizeToAvoidBottomInset: true,
        body: Stack(
          children: [
            // 1. Cosmic Indigo-Horizon Nebula Backdrop (Pure black top -> indigo/periwinkle bottom glow + subtle stars)
            Positioned.fill(
              child: RepaintBoundary(
                child: AnimatedBuilder(
                  animation: _ambientController,
                  builder: (_, __) => CustomPaint(
                    painter: _NebulaHorizonBackdropPainter(
                      phase: _ambientController.value * 2 * pi,
                    ),
                  ),
                ),
              ),
            ),

            // 2. Ultra-Minimalist Foreground
            SafeArea(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final compact = constraints.maxHeight < 690;
                  final hPad = constraints.maxWidth < 360 ? 22.0 : 28.0;

                  return SingleChildScrollView(
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    physics: const BouncingScrollPhysics(),
                    padding: EdgeInsets.fromLTRB(hPad, 12, hPad, 24),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: 400,
                          minHeight: (constraints.maxHeight - 36)
                              .clamp(0.0, double.infinity),
                        ),
                        child: FadeTransition(
                          opacity: _fadeAnim,
                          child: SlideTransition(
                            position: _slideAnim,
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                // Minimal Top Bar: subtle Intro replay pill on left + language pill on right
                                Row(
                                  children: [
                                    if (widget.onReplayWelcome != null)
                                      GestureDetector(
                                        onTap: () {
                                          AstralithHaptics.light();
                                          widget.onReplayWelcome!();
                                        },
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 11,
                                            vertical: 6,
                                          ),
                                          decoration: BoxDecoration(
                                            color:
                                                Colors.white.withOpacity(0.06),
                                            borderRadius:
                                                BorderRadius.circular(18),
                                            border: Border.all(
                                              color: Colors.white
                                                  .withOpacity(0.12),
                                            ),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              const AstralithIcon(
                                                AwesomeIcon.sparkle,
                                                size: 13,
                                                color:
                                                    AstralithColors.pureWhite,
                                              ),
                                              const SizedBox(width: 5),
                                              Text(
                                                isId ? 'Intro' : 'Intro',
                                                style: const TextStyle(
                                                  color:
                                                      AstralithColors.pureWhite,
                                                  fontSize: 11.5,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    const Spacer(),
                                    GestureDetector(
                                      onTap: () {
                                        AstralithHaptics.light();
                                        ref
                                            .read(astralithProvider.notifier)
                                            .setLanguage(isId ? 'en' : 'id');
                                      },
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 11,
                                          vertical: 6,
                                        ),
                                        decoration: BoxDecoration(
                                          color: Colors.white.withOpacity(0.06),
                                          borderRadius:
                                              BorderRadius.circular(18),
                                          border: Border.all(
                                            color:
                                                Colors.white.withOpacity(0.12),
                                          ),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            const AstralithIcon(
                                              AwesomeIcon.translate,
                                              size: 13,
                                              color: AstralithColors.pureWhite,
                                            ),
                                            const SizedBox(width: 5),
                                            Text(
                                              isId ? 'ID' : 'EN',
                                              style: const TextStyle(
                                                color:
                                                    AstralithColors.pureWhite,
                                                fontSize: 11.5,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                ),

                                // Clean Centered Logo + Minimal Headline with Slash (1275166736)
                                // keyboard-focus spring collapse & Superlist (1033728725) mode morph
                                Builder(
                                  builder: (ctx) {
                                    final kbOpen =
                                        MediaQuery.viewInsetsOf(ctx).bottom > 60;
                                    final logoSize =
                                        kbOpen ? 42.0 : (compact ? 54.0 : 62.0);
                                    return AnimatedPadding(
                                      duration:
                                          const Duration(milliseconds: 260),
                                      curve: Curves.easeOutCubic,
                                      padding: EdgeInsets.only(
                                        top: kbOpen
                                            ? 6
                                            : (compact ? 16 : 34),
                                        bottom: kbOpen
                                            ? 12
                                            : (compact ? 20 : 32),
                                      ),
                                      child: Column(
                                        children: [
                                          AnimatedContainer(
                                            duration: const Duration(
                                              milliseconds: 260,
                                            ),
                                            curve: Curves.easeOutCubic,
                                            width: logoSize,
                                            height: logoSize,
                                            decoration: BoxDecoration(
                                              shape: BoxShape.circle,
                                              color: Colors.black,
                                              border: Border.all(
                                                color: Colors.white
                                                    .withOpacity(0.18),
                                                width: 1.0,
                                              ),
                                            ),
                                            child: ClipOval(
                                              child: Image.asset(
                                                'assets/images/astralith_logo.jpg',
                                                fit: BoxFit.cover,
                                                filterQuality:
                                                    FilterQuality.high,
                                              ),
                                            ),
                                          ),
                                          AnimatedContainer(
                                            duration: const Duration(
                                              milliseconds: 240,
                                            ),
                                            height: kbOpen ? 10 : 18,
                                          ),
                                          AnimatedSwitcher(
                                            duration: const Duration(
                                              milliseconds: 260,
                                            ),
                                            switchInCurve: Curves.easeOutCubic,
                                            switchOutCurve: Curves.easeInCubic,
                                            transitionBuilder: (child, anim) =>
                                                FadeTransition(
                                              opacity: anim,
                                              child: SlideTransition(
                                                position: Tween<Offset>(
                                                  begin: const Offset(0, 0.14),
                                                  end: Offset.zero,
                                                ).animate(anim),
                                                child: child,
                                              ),
                                            ),
                                            child: Text(
                                              _isSignUp
                                                  ? (isId
                                                      ? 'Buat Akun'
                                                      : 'Create Account')
                                                  : 'Astralith',
                                              key: ValueKey(_isSignUp),
                                              textAlign: TextAlign.center,
                                              style:
                                                  AstralithTheme.displayStyle(
                                                color:
                                                    AstralithColors.pureWhite,
                                                fontSize: kbOpen
                                                    ? 24
                                                    : (compact ? 28 : 32),
                                                fontWeight: FontWeight.w700,
                                                letterSpacing: -0.9,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(height: 6),
                                          AnimatedSwitcher(
                                            duration: const Duration(
                                              milliseconds: 240,
                                            ),
                                            child: Text(
                                              _isSignUp
                                                  ? (isId
                                                      ? 'Mulai catat keuanganmu dengan tenang.'
                                                      : 'Start tracking your money effortlessly.')
                                                  : (isId
                                                      ? 'Masuk ke ruang keuangan pribadimu.'
                                                      : 'Sign in to your private money vault.'),
                                              key: ValueKey('sub_$_isSignUp'),
                                              textAlign: TextAlign.center,
                                              style: TextStyle(
                                                color: Colors.white
                                                    .withOpacity(0.55),
                                                fontSize: 13.5,
                                                fontWeight: FontWeight.w400,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    );
                                  },
                                ),

                                // Frameless Minimalist Auth Form with Family (1602154056) error shake
                                OpenUiShake(
                                  trigger: _formShakeTrigger,
                                  child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    // Name field (only in Sign Up mode, Superlist spring expand)
                                    AnimatedSize(
                                      duration:
                                          const Duration(milliseconds: 260),
                                      curve: Curves.easeOutBack,
                                      child: _isSignUp
                                          ? Padding(
                                              padding: const EdgeInsets.only(
                                                bottom: 10,
                                              ),
                                              child: _MinimalGlassField(
                                                controller: _nameCtrl,
                                                hint: s.fullName,
                                                icon: AwesomeIcon.user,
                                                textCapitalization:
                                                    TextCapitalization.words,
                                                textInputAction:
                                                    TextInputAction.next,
                                              ),
                                            )
                                          : const SizedBox.shrink(),
                                    ),

                                    _MinimalGlassField(
                                      controller: _emailCtrl,
                                      hint: s.emailAddress,
                                      icon: AwesomeIcon.mail,
                                      keyboardType: TextInputType.emailAddress,
                                      textInputAction: TextInputAction.next,
                                    ),
                                    const SizedBox(height: 10),
                                    _MinimalGlassField(
                                      controller: _passwordCtrl,
                                      hint: s.password,
                                      icon: AwesomeIcon.lock,
                                      obscureText: _obscurePassword,
                                      textInputAction: TextInputAction.done,
                                      onSubmitted: (_) => _handleEmailSubmit(),
                                      suffix: IconButton(
                                        onPressed: () => setState(
                                          () => _obscurePassword =
                                              !_obscurePassword,
                                        ),
                                        icon: AstralithIcon(
                                          _obscurePassword
                                              ? AwesomeIcon.eye
                                              : AwesomeIcon.eyeSlash,
                                          color: Colors.white.withOpacity(0.48),
                                          size: 18,
                                        ),
                                      ),
                                    ),

                                    if (!_isSignUp)
                                      Align(
                                        alignment: Alignment.centerRight,
                                        child: TextButton(
                                          onPressed: () {
                                            AstralithHaptics.light();
                                            _showForgotPasswordSheet();
                                          },
                                          style: TextButton.styleFrom(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 6,
                                              vertical: 4,
                                            ),
                                            minimumSize: Size.zero,
                                            tapTargetSize:
                                                MaterialTapTargetSize.shrinkWrap,
                                          ),
                                          child: Text(
                                            s.forgotPassword,
                                            style: TextStyle(
                                              color:
                                                  Colors.white.withOpacity(0.62),
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                      ),

                                    if (_errorText != null) ...[
                                      const SizedBox(height: 10),
                                      _AuthNoticePill(
                                        text: _errorText!,
                                        color: AstralithColors.novaCoral,
                                        icon: AwesomeIcon.warning,
                                      ),
                                    ],

                                    if (_infoText != null) ...[
                                      const SizedBox(height: 10),
                                      _AuthNoticePill(
                                        text: _infoText!,
                                        color: AstralithColors.vibrantGreen,
                                        icon: AwesomeIcon.tickCircle,
                                      ),
                                    ],

                                    const SizedBox(height: 16),

                                    // Crisp Pure-White Primary Pill Button with Circle (1681446578) morphing loading -> checkmark
                                    SpringPressable(
                                      onTap: _handleEmailSubmit,
                                      child: AnimatedContainer(
                                        duration:
                                            const Duration(milliseconds: 240),
                                        curve: Curves.easeOutCubic,
                                        height: 52,
                                        decoration: BoxDecoration(
                                          color: _emailAuthSuccess
                                              ? AstralithColors.vibrantGreen
                                              : AstralithColors.pureWhite,
                                          borderRadius:
                                              BorderRadius.circular(26),
                                          boxShadow: [
                                            BoxShadow(
                                              color: (_emailAuthSuccess
                                                      ? AstralithColors
                                                          .vibrantGreen
                                                      : Colors.white)
                                                  .withOpacity(0.22),
                                              blurRadius: 22,
                                              offset: const Offset(0, 6),
                                            ),
                                          ],
                                        ),
                                        alignment: Alignment.center,
                                        child: AnimatedSwitcher(
                                          duration:
                                              const Duration(milliseconds: 200),
                                          child: _emailAuthSuccess
                                              ? const OpenUiAnimatedCheckmark(
                                                  key: ValueKey('ok'),
                                                  size: 24,
                                                  color: Colors.white,
                                                )
                                              : _isLoadingEmail
                                                  ? const SizedBox(
                                                      key: ValueKey('load'),
                                                      width: 20,
                                                      height: 20,
                                                      child:
                                                          CircularProgressIndicator(
                                                        strokeWidth: 2.2,
                                                        color: AstralithColors
                                                            .obsidianBg,
                                                      ),
                                                    )
                                                  : Text(
                                                      _isSignUp
                                                          ? s.signUp
                                                          : s.signIn,
                                                      key: ValueKey(
                                                        'lbl_$_isSignUp',
                                                      ),
                                                      style: AstralithTheme
                                                          .displayStyle(
                                                        color: AstralithColors
                                                            .obsidianBg,
                                                        fontSize: 15.5,
                                                        fontWeight:
                                                            FontWeight.w700,
                                                        letterSpacing: -0.2,
                                                      ),
                                                    ),
                                        ),
                                      ),
                                    ),

                                    const SizedBox(height: 12),

                                    // Frosted Glass Google OAuth Pill Button
                                    SpringPressable(
                                      onTap: _handleGoogleSignIn,
                                      child: ClipRRect(
                                        borderRadius: BorderRadius.circular(26),
                                        child: BackdropFilter(
                                          filter: ImageFilter.blur(
                                            sigmaX: 18,
                                            sigmaY: 18,
                                          ),
                                          child: Container(
                                            height: 52,
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 16,
                                            ),
                                            decoration: BoxDecoration(
                                              color:
                                                  Colors.white.withOpacity(0.10),
                                              borderRadius:
                                                  BorderRadius.circular(26),
                                              border: Border.all(
                                                color: Colors.white
                                                    .withOpacity(0.18),
                                              ),
                                            ),
                                            child: Row(
                                              mainAxisAlignment:
                                                  MainAxisAlignment.center,
                                              children: [
                                                if (_isLoadingGoogle)
                                                  const SizedBox(
                                                    width: 19,
                                                    height: 19,
                                                    child:
                                                        CircularProgressIndicator(
                                                      strokeWidth: 2.2,
                                                      color: AstralithColors
                                                          .pureWhite,
                                                    ),
                                                  )
                                                else
                                                  const SizedBox(
                                                    width: 19,
                                                    height: 19,
                                                    child: CustomPaint(
                                                      painter:
                                                          _GoogleLogoPainter(),
                                                    ),
                                                  ),
                                                const SizedBox(width: 10),
                                                Flexible(
                                                  child: Text(
                                                    s.continueWithGoogle,
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: const TextStyle(
                                                      color: AstralithColors
                                                          .pureWhite,
                                                      fontSize: 14.5,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),

                                    const SizedBox(height: 16),

                                    // Subtle Sign In <-> Sign Up Toggle Link
                                    GestureDetector(
                                      behavior: HitTestBehavior.opaque,
                                      onTap: () {
                                        AstralithHaptics.light();
                                        setState(() {
                                          _isSignUp = !_isSignUp;
                                          _errorText = null;
                                          _infoText = null;
                                        });
                                      },
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 6,
                                        ),
                                        child: Text.rich(
                                          TextSpan(
                                            style: TextStyle(
                                              color: Colors.white
                                                  .withOpacity(0.58),
                                              fontSize: 13,
                                            ),
                                            children: [
                                              TextSpan(
                                                text: _isSignUp
                                                    ? (isId
                                                        ? 'Sudah punya akun? '
                                                        : 'Already have an account? ')
                                                    : (isId
                                                        ? 'Belum punya akun? '
                                                        : 'New to Astralith? '),
                                              ),
                                              TextSpan(
                                                text: _isSignUp
                                                    ? s.signIn
                                                    : s.signUp,
                                                style: const TextStyle(
                                                  color:
                                                      AstralithColors.pureWhite,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                            ],
                                          ),
                                          textAlign: TextAlign.center,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                ),

                                SizedBox(height: compact ? 18 : 28),

                                // Ultra-Minimal Footer: Demo Mode · Privacy
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    GestureDetector(
                                      onTap: _handleEnterDemo,
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 6,
                                        ),
                                        child: _isLoadingDemo
                                            ? const SizedBox(
                                                width: 14,
                                                height: 14,
                                                child:
                                                    CircularProgressIndicator(
                                                  strokeWidth: 2,
                                                  color:
                                                      AstralithColors.pureWhite,
                                                ),
                                              )
                                            : Text(
                                                s.tryDemoMode,
                                                style: TextStyle(
                                                  color: Colors.white
                                                      .withOpacity(0.78),
                                                  fontSize: 12.5,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                      ),
                                    ),
                                    Text(
                                      '·',
                                      style: TextStyle(
                                        color: Colors.white.withOpacity(0.35),
                                        fontSize: 14,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    GestureDetector(
                                      onTap: () {
                                        AstralithHaptics.light();
                                        showModalBottomSheet<void>(
                                          context: context,
                                          isScrollControlled: true,
                                          backgroundColor: Colors.transparent,
                                          builder: (_) => PrivacyPolicySheet(
                                            languageCode:
                                                state.user.languageCode,
                                          ),
                                        );
                                      },
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 6,
                                        ),
                                        child: Text(
                                          isId ? 'Privasi' : 'Privacy',
                                          style: TextStyle(
                                            color:
                                                Colors.white.withOpacity(0.55),
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AuthNoticePill extends StatelessWidget {
  const _AuthNoticePill({
    required this.text,
    required this.color,
    required this.icon,
  });

  final String text;
  final Color color;
  final AwesomeIcon icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: color.withOpacity(0.14),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withOpacity(0.38)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: AstralithIcon(icon, size: 14, color: color),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                color: color,
                fontSize: 12.2,
                fontWeight: FontWeight.w600,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MinimalGlassField extends StatelessWidget {
  const _MinimalGlassField({
    required this.controller,
    required this.hint,
    required this.icon,
    this.keyboardType,
    this.textCapitalization = TextCapitalization.none,
    this.textInputAction,
    this.obscureText = false,
    this.autofocus = false,
    this.onSubmitted,
    this.suffix,
  });

  final TextEditingController controller;
  final String hint;
  final AwesomeIcon icon;
  final TextInputType? keyboardType;
  final TextCapitalization textCapitalization;
  final TextInputAction? textInputAction;
  final bool obscureText;
  final bool autofocus;
  final ValueChanged<String>? onSubmitted;
  final Widget? suffix;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: TextField(
          controller: controller,
          keyboardType: keyboardType,
          textCapitalization: textCapitalization,
          textInputAction: textInputAction,
          obscureText: obscureText,
          autofocus: autofocus,
          onSubmitted: onSubmitted,
          cursorColor: AstralithColors.pureWhite,
          style: const TextStyle(
            color: AstralithColors.pureWhite,
            fontSize: 14.5,
            fontWeight: FontWeight.w500,
          ),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: TextStyle(
              color: Colors.white.withOpacity(0.42),
              fontSize: 14,
              fontWeight: FontWeight.w400,
            ),
            prefixIcon: Padding(
              padding: const EdgeInsets.all(13),
              child: AstralithIcon(
                icon,
                color: Colors.white.withOpacity(0.50),
                size: 17.5,
              ),
            ),
            suffixIcon: suffix,
            filled: true,
            fillColor: Colors.white.withOpacity(0.07),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 15,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(18),
              borderSide: BorderSide(color: Colors.white.withOpacity(0.11)),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(18),
              borderSide: BorderSide(color: Colors.white.withOpacity(0.11)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(18),
              borderSide: BorderSide(
                color: Colors.white.withOpacity(0.55),
                width: 1.2,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Cosmic Indigo-Horizon Nebula Backdrop matching the reference aesthetic:
/// Pure OLED black top fading into a rich royal-indigo & icy-white luminous glow
/// rising smoothly from the bottom horizon with delicate twinkling starlight specks.
class _NebulaHorizonBackdropPainter extends CustomPainter {
  const _NebulaHorizonBackdropPainter({required this.phase});

  final double phase;

  @override
  void paint(Canvas canvas, Size size) {
    final full = Offset.zero & size;
    // 1. Pure OLED black canvas base
    canvas.drawRect(full, Paint()..color = Colors.black);

    final driftX = sin(phase) * size.width * 0.03;
    final driftY = cos(phase) * size.height * 0.015;

    // 2. Wide deep royal-indigo atmospheric plume rising from bottom-center
    final indigoCenter = Offset(
      size.width * 0.50 + driftX,
      size.height * 0.90 + driftY,
    );
    final indigoRect = Rect.fromCircle(
      center: indigoCenter,
      radius: size.height * 0.62,
    );
    canvas.drawRect(
      full,
      Paint()
        ..shader = RadialGradient(
          center: Alignment(
            (indigoCenter.dx / size.width) * 2 - 1,
            (indigoCenter.dy / size.height) * 2 - 1,
          ),
          radius: 0.98,
          colors: const [
            Color(0xE85768E8),
            Color(0xBF3942B8),
            Color(0x781B1F68),
            Color(0x280A0C2A),
            Color(0x00000000),
          ],
          stops: const [0.0, 0.28, 0.54, 0.76, 1.0],
        ).createShader(indigoRect),
    );

    // 3. Soft periwinkle-lavender secondary halo (bottom-right balance)
    final rightGlow = Offset(
      size.width * 0.74 - driftX * 0.7,
      size.height * 0.95,
    );
    final rightRect = Rect.fromCircle(
      center: rightGlow,
      radius: size.width * 0.75,
    );
    canvas.drawRect(
      full,
      Paint()
        ..shader = RadialGradient(
          center: Alignment(
            (rightGlow.dx / size.width) * 2 - 1,
            (rightGlow.dy / size.height) * 2 - 1,
          ),
          radius: 0.72,
          colors: const [
            Color(0xA8697CF0),
            Color(0x523D48B5),
            Color(0x00000000),
          ],
          stops: const [0.0, 0.45, 1.0],
        ).createShader(rightRect),
    );

    // 4. Luminous icy-white / pale periwinkle core bloom at bottom-left-center (signature glow!)
    final coreCenter = Offset(
      size.width * 0.34 + driftX * 0.5,
      size.height * 0.96,
    );
    final coreRect = Rect.fromCircle(
      center: coreCenter,
      radius: size.width * 0.58,
    );
    canvas.drawRect(
      full,
      Paint()
        ..shader = RadialGradient(
          center: Alignment(
            (coreCenter.dx / size.width) * 2 - 1,
            (coreCenter.dy / size.height) * 2 - 1,
          ),
          radius: 0.56,
          colors: const [
            Color(0xF0EDF2FF),
            Color(0xB89EB2FF),
            Color(0x4D5B6EE8),
            Color(0x00000000),
          ],
          stops: const [0.0, 0.28, 0.60, 1.0],
        ).createShader(coreRect),
    );

    // 5. Delicate crisp starlight specks floating above the nebula horizon
    const stars = [
      (0.68, 0.24, 1.3),
      (0.24, 0.36, 1.0),
      (0.75, 0.47, 1.2),
      (0.32, 0.56, 1.3),
      (0.56, 0.53, 1.0),
      (0.62, 0.62, 1.2),
      (0.41, 0.66, 0.9),
      (0.18, 0.70, 1.1),
      (0.82, 0.68, 1.0),
    ];
    for (int i = 0; i < stars.length; i++) {
      final (nx, ny, r) = stars[i];
      final twinkle = 0.32 + 0.52 * (0.5 + 0.5 * sin(phase + i * 1.55));
      canvas.drawCircle(
        Offset(size.width * nx, size.height * ny),
        r,
        Paint()..color = Colors.white.withOpacity(twinkle),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _NebulaHorizonBackdropPainter oldDelegate) =>
      oldDelegate.phase != phase;
}

/// Crisp vector multi-color Google "G" emblem drawn natively via CustomPainter
class _GoogleLogoPainter extends CustomPainter {
  const _GoogleLogoPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final stroke = size.width * 0.19;
    final radius = (size.width - stroke) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);

    Paint arcPaint(Color color) => Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.butt;

    canvas.drawArc(rect, -2.45, 1.85, false, arcPaint(const Color(0xFFEA4335)));
    canvas.drawArc(rect, 2.35, 1.50, false, arcPaint(const Color(0xFFFBBC05)));
    canvas.drawArc(rect, 0.72, 1.65, false, arcPaint(const Color(0xFF34A853)));
    canvas.drawArc(rect, -0.08, 0.85, false, arcPaint(const Color(0xFF4285F4)));

    final barPaint = Paint()
      ..color = const Color(0xFF4285F4)
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.butt;
    canvas.drawLine(
      Offset(center.dx, center.dy),
      Offset(size.width - stroke * 0.15, center.dy),
      barPaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
