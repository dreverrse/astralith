import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/astralith_colors.dart';
import '../../core/theme/astralith_theme.dart';
import '../../core/utils/haptics.dart';
import '../../core/widgets/ambient_aurora_backdrop.dart';
import '../../core/widgets/astralith_icon.dart';
import '../../core/widgets/smooth_segmented_control.dart';
import '../../core/widgets/spring_pressable.dart';
import '../../core/widgets/staggered_slide_fade.dart';
import '../../services/auth_service.dart';
import '../../state/astralith_providers.dart';

/// Flagship Login Screen with Google Sign-In, Email/Password & Guest Mode (v1.2.0)
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen>
    with SingleTickerProviderStateMixin {
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  bool _isSignUp = false;
  bool _obscurePassword = true;
  bool _isLoadingGoogle = false;
  bool _isLoadingEmail = false;
  String? _errorText;
  String? _infoText;

  late final AnimationController _floatController;

  @override
  void initState() {
    super.initState();
    _floatController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _floatController.dispose();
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
        _infoText = ref.read(astralithProvider).valueOrNull?.strings.googleOAuthRedirected ??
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
          _errorText = result.message ?? 'Google OAuth failed. Check internet connection.';
        });
      } else {
        // Offline-only mode without Supabase -> local Google profile picker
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
      text: (state.user.name == 'Alex Morgan' || state.user.name == 'Astralith User')
          ? ''
          : state.user.name,
    );

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        decoration: const BoxDecoration(
          color: AstralithColors.pureWhite,
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(AstralithTheme.sheetRadius),
          ),
        ),
        padding: EdgeInsets.fromLTRB(
          24,
          14,
          24,
          MediaQuery.of(ctx).viewInsets.bottom + 28,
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
                    color: const Color(0xFFDCDCE0),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  const SizedBox(
                    width: 28,
                    height: 28,
                    child: CustomPaint(painter: _GoogleLogoPainter()),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      s.googlePickerTitle,
                      style: const TextStyle(
                        color: AstralithColors.expenseInk,
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                s.googlePickerSubtitle,
                style: const TextStyle(
                  color: AstralithColors.secondaryGray,
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: gEmailCtrl,
                keyboardType: TextInputType.emailAddress,
                autofocus: true,
                style: const TextStyle(
                  color: AstralithColors.expenseInk,
                  fontWeight: FontWeight.w600,
                ),
                decoration: InputDecoration(
                  labelText: 'Google Email (e.g. name@gmail.com)',
                  labelStyle:
                      const TextStyle(color: AstralithColors.secondaryGray),
                  prefixIcon: const Padding(
                    padding: EdgeInsets.all(13),
                    child: AstralithIcon(
                      AwesomeIcon.mail,
                      size: 19,
                      color: AstralithColors.secondaryGray,
                    ),
                  ),
                  filled: true,
                  fillColor: AstralithColors.softGrayPill,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: gNameCtrl,
                textCapitalization: TextCapitalization.words,
                style: const TextStyle(
                  color: AstralithColors.expenseInk,
                  fontWeight: FontWeight.w600,
                ),
                decoration: InputDecoration(
                  labelText: s.fullName,
                  labelStyle:
                      const TextStyle(color: AstralithColors.secondaryGray),
                  prefixIcon: const Padding(
                    padding: EdgeInsets.all(13),
                    child: AstralithIcon(
                      AwesomeIcon.user,
                      size: 19,
                      color: AstralithColors.secondaryGray,
                    ),
                  ),
                  filled: true,
                  fillColor: AstralithColors.softGrayPill,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide.none,
                  ),
                ),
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
                  height: 54,
                  decoration: BoxDecoration(
                    color: AstralithColors.expenseInk,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    s.continueWithGoogle,
                    style: const TextStyle(
                      color: AstralithColors.pureWhite,
                      fontSize: 15.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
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
      setState(() => _errorText = s.invalidEmailOrPass);
      return;
    }

    AstralithHaptics.medium();
    setState(() {
      _isLoadingEmail = true;
      _errorText = null;
      _infoText = null;
    });

    // Always ensure Supabase Cloud Sync has finished bootstrapping before auth
    await ref.read(cloudSyncProvider.notifier).ensureInitialized();
    final syncState = ref.read(cloudSyncProvider);
    if (syncState.isConfigured) {
      final result = _isSignUp
          ? await ref
              .read(cloudSyncProvider.notifier)
              .signUp(email: email, password: pass)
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
          _errorText = result.errorMessage ?? s.invalidEmailOrPass;
        });
        return;
      }
    }

    final displayName = _nameCtrl.text.trim().isNotEmpty
        ? _nameCtrl.text.trim()
        : email
            .split('@')
            .first
            .split(RegExp(r'[._-]+'))
            .where((p) => p.isNotEmpty)
            .map((p) => p[0].toUpperCase() + p.substring(1))
            .join(' ');

    if (!mounted) return;

    AstralithHaptics.success();
    await ref.read(astralithProvider.notifier).completeAuthSession(
          name: displayName.isEmpty ? 'Astralith User' : displayName,
          email: email,
          provider: 'email',
          isNewAccount: _isSignUp,
          triggerSync: true,
        );
    if (mounted) {
      setState(() => _isLoadingEmail = false);
    }
  }

  Future<void> _handleGuestLogin() async {
    AstralithHaptics.light();
    await ref.read(astralithProvider.notifier).continueAsGuest();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(astralithProvider).valueOrNull;
    if (state == null) {
      return const Scaffold(
        backgroundColor: AstralithColors.obsidianBg,
        body: Center(
          child: CircularProgressIndicator(color: AstralithColors.solarYellow),
        ),
      );
    }

    final s = state.strings;
    final isId = state.user.languageCode == 'id';

    return Scaffold(
      backgroundColor: AstralithColors.obsidianBg,
      body: Stack(
        children: [
          const Positioned.fill(
            child: AmbientAuroraBackdrop(
              primaryGlow: AstralithColors.solarYellow,
              secondaryGlow: AstralithColors.skyCyan,
              intensity: 0.16,
            ),
          ),
          SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Top Bar: Brand mark + quick EN/ID language toggle
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(11),
                              color: Colors.black,
                              border: Border.all(
                                color: Colors.white.withOpacity(0.18),
                                width: 1,
                              ),
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(10),
                              child: Image.asset(
                                'assets/images/astralith_logo.jpg',
                                fit: BoxFit.cover,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          const Text(
                            'ASTRALITH',
                            style: TextStyle(
                              color: AstralithColors.pureWhite,
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 2.0,
                            ),
                          ),
                        ],
                      ),
                      SpringPressable(
                        enableHaptic: true,
                        onTap: () {
                          ref
                              .read(astralithProvider.notifier)
                              .setLanguage(isId ? 'en' : 'id');
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            color: AstralithColors.glassFill,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(
                              color: AstralithColors.glassBorder,
                            ),
                          ),
                          child: Text(
                            isId ? 'ID ⇄ EN' : 'EN ⇄ ID',
                            style: const TextStyle(
                              color: AstralithColors.pureWhite,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 22),

                  // Animated Floating 3-Card Hero Fan
                  StaggeredSlideFade(
                    index: 0,
                    child: SizedBox(
                      height: 118,
                      child: AnimatedBuilder(
                        animation: _floatController,
                        builder: (_, __) {
                          final wave = sin(_floatController.value * pi) * 6.0;
                          return Stack(
                            alignment: Alignment.center,
                            children: [
                              Transform.translate(
                                offset: Offset(-46, 12 + wave * 0.6),
                                child: Transform.rotate(
                                  angle: -0.22,
                                  child: _MiniHeroCard(
                                    primary: AstralithColors.skyCyan,
                                    secondary: AstralithColors.skyCyanDeep,
                                    digits: '9031',
                                  ),
                                ),
                              ),
                              Transform.translate(
                                offset: Offset(46, 10 - wave * 0.6),
                                child: Transform.rotate(
                                  angle: 0.20,
                                  child: _MiniHeroCard(
                                    primary: AstralithColors.mintEmerald,
                                    secondary: AstralithColors.mintEmeraldDeep,
                                    digits: '4819',
                                  ),
                                ),
                              ),
                              Transform.translate(
                                offset: Offset(0, -wave),
                                child: _MiniHeroCard(
                                  primary: AstralithColors.solarYellow,
                                  secondary: AstralithColors.solarYellowDeep,
                                  digits: '7642',
                                  featured: true,
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                  ),

                  const SizedBox(height: 18),

                  // Headline & Subtitle
                  StaggeredSlideFade(
                    index: 1,
                    child: Text(
                      s.welcomeToAstralith,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: AstralithColors.pureWhite,
                        fontSize: 30,
                        height: 1.15,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.8,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  StaggeredSlideFade(
                    index: 2,
                    child: Text(
                      s.loginSubtitle,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: AstralithColors.mutedDarkText,
                        fontSize: 13.5,
                        height: 1.4,
                      ),
                    ),
                  ),

                  const SizedBox(height: 24),

                  // Primary CTA: Official-style Continue with Google Button
                  StaggeredSlideFade(
                    index: 3,
                    child: SpringPressable(
                      onTap: _handleGoogleSignIn,
                      child: Container(
                        height: 56,
                        decoration: BoxDecoration(
                          color: AstralithColors.pureWhite,
                          borderRadius: BorderRadius.circular(28),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            if (_isLoadingGoogle)
                              const SizedBox(
                                width: 22,
                                height: 22,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.5,
                                  color: AstralithColors.obsidianBg,
                                ),
                              )
                            else
                              const SizedBox(
                                width: 22,
                                height: 22,
                                child: CustomPaint(
                                  painter: _GoogleLogoPainter(),
                                ),
                              ),
                            const SizedBox(width: 12),
                            Text(
                              s.continueWithGoogle,
                              style: const TextStyle(
                                color: AstralithColors.obsidianBg,
                                fontSize: 15.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 20),

                  // Divider
                  StaggeredSlideFade(
                    index: 4,
                    child: Row(
                      children: [
                        Expanded(
                          child: Container(
                            height: 1,
                            color: Colors.white.withOpacity(0.10),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          child: Text(
                            s.orContinueWithEmail,
                            style: const TextStyle(
                              color: AstralithColors.mutedDarkText,
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                        Expanded(
                          child: Container(
                            height: 1,
                            color: Colors.white.withOpacity(0.10),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 18),

                  // Glassmorphic Email & Password Auth Card
                  StaggeredSlideFade(
                    index: 5,
                    child: Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: AstralithColors.glassFill,
                        borderRadius: BorderRadius.circular(26),
                        border: Border.all(
                          color: AstralithColors.glassBorder,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // Smooth Sliding Sign In / Create Account Switcher
                          SmoothSegmentedControl(
                            height: 42,
                            labels: [s.signIn, s.signUp],
                            selectedIndex: _isSignUp ? 1 : 0,
                            onChanged: (idx) => setState(() {
                              _isSignUp = idx == 1;
                              _errorText = null;
                            }),
                          ),
                          const SizedBox(height: 14),

                          // Smooth Animated Name Field when in Sign Up mode
                          AnimatedSize(
                            duration: const Duration(milliseconds: 240),
                            curve: Curves.easeOutCubic,
                            child: _isSignUp
                                ? Padding(
                                    padding: const EdgeInsets.only(bottom: 10),
                                    child: _GlassField(
                                      controller: _nameCtrl,
                                      label: s.fullName,
                                      icon: AwesomeIcon.user,
                                    ),
                                  )
                                : const SizedBox.shrink(),
                          ),

                          _GlassField(
                            controller: _emailCtrl,
                            label: s.emailAddress,
                            icon: AwesomeIcon.mail,
                            keyboardType: TextInputType.emailAddress,
                          ),
                          const SizedBox(height: 10),
                          _GlassField(
                            controller: _passwordCtrl,
                            label: s.password,
                            icon: AwesomeIcon.lock,
                            obscureText: _obscurePassword,
                            suffix: IconButton(
                              onPressed: () => setState(
                                () => _obscurePassword = !_obscurePassword,
                              ),
                              icon: AstralithIcon(
                                _obscurePassword
                                    ? AwesomeIcon.eye
                                    : AwesomeIcon.eyeSlash,
                                color: AstralithColors.mutedDarkText,
                                size: 20,
                              ),
                            ),
                          ),

                          if (_errorText != null) ...[
                            const SizedBox(height: 10),
                            Container(
                              padding: const EdgeInsets.all(11),
                              decoration: BoxDecoration(
                                color: AstralithColors.errorRed.withOpacity(0.14),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: AstralithColors.errorRed.withOpacity(0.4),
                                ),
                              ),
                              child: Text(
                                _errorText!,
                                style: const TextStyle(
                                  color: AstralithColors.errorRed,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],

                          if (_infoText != null) ...[
                            const SizedBox(height: 10),
                            Container(
                              padding: const EdgeInsets.all(11),
                              decoration: BoxDecoration(
                                color: AstralithColors.vibrantGreen.withOpacity(0.14),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: AstralithColors.vibrantGreen.withOpacity(0.45),
                                ),
                              ),
                              child: Text(
                                _infoText!,
                                style: const TextStyle(
                                  color: AstralithColors.vibrantGreen,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],

                          const SizedBox(height: 16),

                          SpringPressable(
                            onTap: _handleEmailSubmit,
                            child: Container(
                              height: 52,
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                  colors: [
                                    AstralithColors.solarYellow,
                                    Color(0xFFFFCF1A),
                                  ],
                                ),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              alignment: Alignment.center,
                              child: _isLoadingEmail
                                  ? const SizedBox(
                                      width: 22,
                                      height: 22,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2.5,
                                        color: AstralithColors.obsidianBg,
                                      ),
                                    )
                                  : Text(
                                      _isSignUp ? s.signUp : s.signIn,
                                      style: const TextStyle(
                                        color: AstralithColors.obsidianBg,
                                        fontSize: 15.5,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 14),

                  // Guest Offline Option
                  StaggeredSlideFade(
                    index: 6,
                    child: Center(
                      child: TextButton(
                        onPressed: _handleGuestLogin,
                        child: Text(
                          s.continueAsGuest,
                          style: const TextStyle(
                            color: AstralithColors.mutedDarkText,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniHeroCard extends StatelessWidget {
  const _MiniHeroCard({
    required this.primary,
    required this.secondary,
    required this.digits,
    this.featured = false,
  });

  final Color primary;
  final Color secondary;
  final String digits;
  final bool featured;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: featured ? 132 : 114,
      height: featured ? 84 : 74,
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [primary, secondary],
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x40000000),
            blurRadius: 14,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Container(
            width: 22,
            height: 15,
            decoration: BoxDecoration(
              color: Colors.black.withOpacity(0.18),
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          Text(
            '•••• $digits',
            style: AstralithTheme.numericStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: const Color(0xFF141414),
            ),
          ),
        ],
      ),
    );
  }
}

class _GlassField extends StatelessWidget {
  const _GlassField({
    required this.controller,
    required this.label,
    required this.icon,
    this.keyboardType,
    this.obscureText = false,
    this.suffix,
  });

  final TextEditingController controller;
  final String label;
  final AwesomeIcon icon;
  final TextInputType? keyboardType;
  final bool obscureText;
  final Widget? suffix;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      keyboardType: keyboardType,
      obscureText: obscureText,
      style: const TextStyle(
        color: AstralithColors.pureWhite,
        fontSize: 14.5,
        fontWeight: FontWeight.w500,
      ),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(
          color: AstralithColors.mutedDarkText,
          fontSize: 13.5,
        ),
        prefixIcon: Padding(
          padding: const EdgeInsets.all(13),
          child: AstralithIcon(
            icon,
            color: AstralithColors.mutedDarkText,
            size: 19,
          ),
        ),
        suffixIcon: suffix,
        filled: true,
        fillColor: Colors.black.withOpacity(0.26),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: Colors.white.withOpacity(0.08)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: Colors.white.withOpacity(0.08)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(
            color: AstralithColors.solarYellow,
            width: 1.4,
          ),
        ),
      ),
    );
  }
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

    // Red top-left arc
    canvas.drawArc(rect, -2.45, 1.85, false, arcPaint(const Color(0xFFEA4335)));
    // Yellow left arc
    canvas.drawArc(rect, 2.35, 1.50, false, arcPaint(const Color(0xFFFBBC05)));
    // Green bottom arc
    canvas.drawArc(rect, 0.72, 1.65, false, arcPaint(const Color(0xFF34A853)));
    // Blue right arc
    canvas.drawArc(rect, -0.08, 0.85, false, arcPaint(const Color(0xFF4285F4)));

    // Blue horizontal crossbar of the "G"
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
