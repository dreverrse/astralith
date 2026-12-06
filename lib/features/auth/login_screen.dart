import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/astralith_colors.dart';
import '../../core/theme/astralith_theme.dart';
import '../../core/utils/haptics.dart';
import '../../core/widgets/astralith_icon.dart';
import '../../core/widgets/smooth_segmented_control.dart';
import '../../core/widgets/spring_pressable.dart';
import '../../services/auth_service.dart';
import '../../state/astralith_providers.dart';
import '../legal/privacy_policy_sheet.dart';

/// Luxury Celestial Monochrome Login & Register Screen (v2.1.3)
/// Direct entry screen (replaces standalone Welcome Page) with Google OAuth,
/// Email/Password Auth, Offline Guest Mode, and responsive titanium glass UI.
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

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
  bool _isLoadingDemo = false;
  String? _errorText;
  String? _infoText;

  late final AnimationController _entryController;
  late final AnimationController _orbitController;
  late final Animation<double> _fadeAnim;
  late final Animation<Offset> _slideAnim;

  @override
  void initState() {
    super.initState();
    _entryController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 560),
    )..forward();

    _orbitController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 14),
    )..repeat();

    _fadeAnim = CurvedAnimation(
      parent: _entryController,
      curve: Curves.easeOutCubic,
    );
    _slideAnim = Tween<Offset>(
      begin: const Offset(0, 0.04),
      end: Offset.zero,
    ).animate(_fadeAnim);
  }

  @override
  void dispose() {
    _entryController.dispose();
    _orbitController.dispose();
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
        child: Container(
          decoration: BoxDecoration(
            color: const Color(0xFF141418),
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
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.08),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      padding: const EdgeInsets.all(8),
                      child: const CustomPaint(painter: _GoogleLogoPainter()),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        s.googlePickerTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AstralithColors.pureWhite,
                          fontSize: 18,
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
                    color: AstralithColors.mutedDarkText,
                    fontSize: 13,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 16),
                _TitaniumAuthField(
                  controller: gEmailCtrl,
                  label: 'Google Email (e.g. name@gmail.com)',
                  icon: AwesomeIcon.mail,
                  keyboardType: TextInputType.emailAddress,
                  autofocus: true,
                ),
                const SizedBox(height: 10),
                _TitaniumAuthField(
                  controller: gNameCtrl,
                  label: s.fullName,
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
                    height: 54,
                    decoration: BoxDecoration(
                      color: AstralithColors.pureWhite,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      s.continueWithGoogle,
                      style: const TextStyle(
                        color: AstralithColors.obsidianBg,
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ],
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
      setState(() => _errorText = s.invalidEmailOrPass);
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
        backgroundColor: Color(0xFF050507),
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

    return Scaffold(
      backgroundColor: const Color(0xFF050507),
      body: Stack(
        children: [
          // Celestial Monochrome Orbital Backdrop matching Astralith icon
          Positioned.fill(
            child: AnimatedBuilder(
              animation: _orbitController,
              builder: (_, __) => CustomPaint(
                painter: _CelestialAuthBackdropPainter(
                  phase: _orbitController.value * 2 * pi,
                ),
              ),
            ),
          ),

          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final compactWidth = constraints.maxWidth < 360;
                final compactHeight = constraints.maxHeight < 710;
                final hPad = compactWidth ? 18.0 : 24.0;
                final crestOuter = compactHeight ? 84.0 : 98.0;
                final crestInner = compactHeight ? 62.0 : 72.0;

                return SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(
                    hPad,
                    12,
                    hPad,
                    24,
                  ),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: 440,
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
                              // 1. Minimal Monochrome Top Bar
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Container(
                                        width: 7,
                                        height: 7,
                                        decoration: BoxDecoration(
                                          color: AstralithColors.pureWhite,
                                          shape: BoxShape.circle,
                                          boxShadow: [
                                            BoxShadow(
                                              color: Colors.white
                                                  .withOpacity(0.55),
                                              blurRadius: 8,
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 9),
                                      const Text(
                                        'ASTRALITH',
                                        style: TextStyle(
                                          color: AstralithColors.pureWhite,
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: 3.4,
                                        ),
                                      ),
                                    ],
                                  ),
                                  Material(
                                    color: Colors.white.withOpacity(0.06),
                                    borderRadius: BorderRadius.circular(18),
                                    child: InkWell(
                                      borderRadius: BorderRadius.circular(18),
                                      onTap: () {
                                        AstralithHaptics.light();
                                        ref
                                            .read(astralithProvider.notifier)
                                            .setLanguage(isId ? 'en' : 'id');
                                      },
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 11,
                                          vertical: 6.5,
                                        ),
                                        decoration: BoxDecoration(
                                          borderRadius:
                                              BorderRadius.circular(18),
                                          border: Border.all(
                                            color:
                                                Colors.white.withOpacity(0.14),
                                          ),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            const AstralithIcon(
                                              AwesomeIcon.translate,
                                              size: 13.5,
                                              color: AstralithColors.pureWhite,
                                            ),
                                            const SizedBox(width: 6),
                                            Text(
                                              isId ? 'ID' : 'EN',
                                              style: const TextStyle(
                                                color:
                                                    AstralithColors.pureWhite,
                                                fontSize: 11.5,
                                                fontWeight: FontWeight.w700,
                                                letterSpacing: 0.5,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),

                              SizedBox(height: compactHeight ? 14 : 22),

                              // 2. Signature Celestial Orbital Crest + Editorial Headline
                              Column(
                                children: [
                                  SizedBox(
                                    width: crestOuter,
                                    height: crestOuter,
                                    child: AnimatedBuilder(
                                      animation: _orbitController,
                                      builder: (_, child) => CustomPaint(
                                        painter: _CrestOrbitPainter(
                                          phase:
                                              _orbitController.value * 2 * pi,
                                        ),
                                        child: Center(child: child),
                                      ),
                                      child: Container(
                                        width: crestInner,
                                        height: crestInner,
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: Colors.black,
                                          border: Border.all(
                                            color:
                                                Colors.white.withOpacity(0.22),
                                            width: 1.2,
                                          ),
                                          boxShadow: [
                                            BoxShadow(
                                              color: Colors.white
                                                  .withOpacity(0.12),
                                              blurRadius: 28,
                                              spreadRadius: 2,
                                            ),
                                          ],
                                        ),
                                        padding: const EdgeInsets.all(5),
                                        child: ClipOval(
                                          child: Image.asset(
                                            'assets/images/astralith_logo.jpg',
                                            fit: BoxFit.cover,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  SizedBox(height: compactHeight ? 12 : 16),
                                  AnimatedSwitcher(
                                    duration: const Duration(milliseconds: 220),
                                    child: FittedBox(
                                      key: ValueKey(_isSignUp),
                                      fit: BoxFit.scaleDown,
                                      child: Text(
                                        _isSignUp
                                            ? (isId
                                                ? 'Buat Akun Astralith'
                                                : 'Create Your Account')
                                            : (isId
                                                ? 'Masuk ke Astralith'
                                                : 'Sign In to Astralith'),
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          color: AstralithColors.pureWhite,
                                          fontSize: compactWidth ? 25 : 28,
                                          height: 1.12,
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: -0.7,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 7),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                    ),
                                    child: Text(
                                      isId
                                          ? 'Kelola dompet, target tabungan, dan catatan keuangan dalam satu ruang terenkripsi.'
                                          : 'Manage wallets, savings goals, and daily cashflow inside one encrypted vault.',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        color: Colors.white.withOpacity(0.58),
                                        fontSize: compactWidth ? 12.5 : 13.5,
                                        height: 1.45,
                                        fontWeight: FontWeight.w400,
                                      ),
                                    ),
                                  ),
                                ],
                              ),

                              SizedBox(height: compactHeight ? 18 : 24),

                              // 3. Smoked-Glass Titanium Auth Vault Card
                              Container(
                                padding: const EdgeInsets.all(1.1),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(28),
                                  gradient: LinearGradient(
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                    colors: [
                                      Colors.white.withOpacity(0.22),
                                      Colors.white.withOpacity(0.06),
                                      Colors.white.withOpacity(0.03),
                                    ],
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withOpacity(0.65),
                                      blurRadius: 36,
                                      offset: const Offset(0, 18),
                                    ),
                                  ],
                                ),
                                child: Container(
                                  padding: EdgeInsets.all(
                                    compactWidth ? 16 : 20,
                                  ),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(27),
                                    gradient: const LinearGradient(
                                      begin: Alignment.topCenter,
                                      end: Alignment.bottomCenter,
                                      colors: [
                                        Color(0xFF141418),
                                        Color(0xFF0C0C10),
                                      ],
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      // Sign In / Register Switcher
                                      SmoothSegmentedControl(
                                        height: 44,
                                        labels: [s.signIn, s.signUp],
                                        selectedIndex: _isSignUp ? 1 : 0,
                                        onChanged: (idx) => setState(() {
                                          _isSignUp = idx == 1;
                                          _errorText = null;
                                          _infoText = null;
                                        }),
                                      ),
                                      const SizedBox(height: 16),

                                      // Name Field (Register mode)
                                      AnimatedSize(
                                        duration:
                                            const Duration(milliseconds: 240),
                                        curve: Curves.easeOutCubic,
                                        child: _isSignUp
                                            ? Padding(
                                                padding: const EdgeInsets.only(
                                                  bottom: 11,
                                                ),
                                                child: _TitaniumAuthField(
                                                  controller: _nameCtrl,
                                                  label: s.fullName,
                                                  icon: AwesomeIcon.user,
                                                  textCapitalization:
                                                      TextCapitalization.words,
                                                  textInputAction:
                                                      TextInputAction.next,
                                                ),
                                              )
                                            : const SizedBox.shrink(),
                                      ),

                                      _TitaniumAuthField(
                                        controller: _emailCtrl,
                                        label: s.emailAddress,
                                        icon: AwesomeIcon.mail,
                                        keyboardType:
                                            TextInputType.emailAddress,
                                        textInputAction: TextInputAction.next,
                                      ),
                                      const SizedBox(height: 11),
                                      _TitaniumAuthField(
                                        controller: _passwordCtrl,
                                        label: s.password,
                                        icon: AwesomeIcon.lock,
                                        obscureText: _obscurePassword,
                                        textInputAction: TextInputAction.done,
                                        onSubmitted: (_) =>
                                            _handleEmailSubmit(),
                                        suffix: IconButton(
                                          onPressed: () => setState(
                                            () => _obscurePassword =
                                                !_obscurePassword,
                                          ),
                                          icon: AstralithIcon(
                                            _obscurePassword
                                                ? AwesomeIcon.eye
                                                : AwesomeIcon.eyeSlash,
                                            color:
                                                AstralithColors.mutedDarkText,
                                            size: 19,
                                          ),
                                        ),
                                      ),

                                      if (_errorText != null) ...[
                                        const SizedBox(height: 12),
                                        Container(
                                          padding: const EdgeInsets.all(12),
                                          decoration: BoxDecoration(
                                            color: AstralithColors.errorRed
                                                .withOpacity(0.12),
                                            borderRadius:
                                                BorderRadius.circular(14),
                                            border: Border.all(
                                              color: AstralithColors.errorRed
                                                  .withOpacity(0.38),
                                            ),
                                          ),
                                          child: Row(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              const Padding(
                                                padding:
                                                    EdgeInsets.only(top: 1),
                                                child: AstralithIcon(
                                                  AwesomeIcon.warning,
                                                  size: 15,
                                                  color:
                                                      AstralithColors.errorRed,
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                              Expanded(
                                                child: Text(
                                                  _errorText!,
                                                  style: const TextStyle(
                                                    color: AstralithColors
                                                        .errorRed,
                                                    fontSize: 12.5,
                                                    fontWeight: FontWeight.w600,
                                                    height: 1.35,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],

                                      if (_infoText != null) ...[
                                        const SizedBox(height: 12),
                                        Container(
                                          padding: const EdgeInsets.all(12),
                                          decoration: BoxDecoration(
                                            color: AstralithColors.vibrantGreen
                                                .withOpacity(0.12),
                                            borderRadius:
                                                BorderRadius.circular(14),
                                            border: Border.all(
                                              color: AstralithColors
                                                  .vibrantGreen
                                                  .withOpacity(0.42),
                                            ),
                                          ),
                                          child: Row(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              const Padding(
                                                padding:
                                                    EdgeInsets.only(top: 1),
                                                child: AstralithIcon(
                                                  AwesomeIcon.tickCircle,
                                                  size: 15,
                                                  color: AstralithColors
                                                      .vibrantGreen,
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                              Expanded(
                                                child: Text(
                                                  _infoText!,
                                                  style: const TextStyle(
                                                    color: AstralithColors
                                                        .vibrantGreen,
                                                    fontSize: 12.5,
                                                    fontWeight: FontWeight.w600,
                                                    height: 1.35,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],

                                      const SizedBox(height: 16),

                                      // Pure White Flagship Submit CTA
                                      SpringPressable(
                                        onTap: _handleEmailSubmit,
                                        child: Container(
                                          height: 54,
                                          decoration: BoxDecoration(
                                            color: AstralithColors.pureWhite,
                                            borderRadius:
                                                BorderRadius.circular(18),
                                            boxShadow: [
                                              BoxShadow(
                                                color: Colors.white
                                                    .withOpacity(0.14),
                                                blurRadius: 20,
                                                offset: const Offset(0, 6),
                                              ),
                                            ],
                                          ),
                                          alignment: Alignment.center,
                                          child: _isLoadingEmail
                                              ? const SizedBox(
                                                  width: 22,
                                                  height: 22,
                                                  child:
                                                      CircularProgressIndicator(
                                                    strokeWidth: 2.4,
                                                    color: AstralithColors
                                                        .obsidianBg,
                                                  ),
                                                )
                                              : FittedBox(
                                                  fit: BoxFit.scaleDown,
                                                  child: Row(
                                                    mainAxisSize:
                                                        MainAxisSize.min,
                                                    children: [
                                                      Text(
                                                        _isSignUp
                                                            ? s.signUp
                                                            : s.signIn,
                                                        style: const TextStyle(
                                                          color: AstralithColors
                                                              .obsidianBg,
                                                          fontSize: 15.5,
                                                          fontWeight:
                                                              FontWeight.w800,
                                                          letterSpacing: -0.2,
                                                        ),
                                                      ),
                                                      const SizedBox(width: 8),
                                                      const AstralithIcon(
                                                        AwesomeIcon.arrowRight,
                                                        size: 16,
                                                        color: AstralithColors
                                                            .obsidianBg,
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                        ),
                                      ),

                                      const SizedBox(height: 16),

                                      // Hairline Fading Divider
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Container(
                                              height: 1,
                                              decoration: BoxDecoration(
                                                gradient: LinearGradient(
                                                  colors: [
                                                    Colors.transparent,
                                                    Colors.white
                                                        .withOpacity(0.14),
                                                  ],
                                                ),
                                              ),
                                            ),
                                          ),
                                          Padding(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 12,
                                            ),
                                            child: Text(
                                              isId ? 'atau' : 'or',
                                              style: TextStyle(
                                                color: Colors.white
                                                    .withOpacity(0.45),
                                                fontSize: 12,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ),
                                          Expanded(
                                            child: Container(
                                              height: 1,
                                              decoration: BoxDecoration(
                                                gradient: LinearGradient(
                                                  colors: [
                                                    Colors.white
                                                        .withOpacity(0.14),
                                                    Colors.transparent,
                                                  ],
                                                ),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),

                                      const SizedBox(height: 16),

                                      // Brushed Titanium Google OAuth Button
                                      SpringPressable(
                                        onTap: _handleGoogleSignIn,
                                        child: Container(
                                          height: 52,
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 16,
                                          ),
                                          decoration: BoxDecoration(
                                            color:
                                                Colors.white.withOpacity(0.06),
                                            borderRadius:
                                                BorderRadius.circular(18),
                                            border: Border.all(
                                              color: Colors.white
                                                  .withOpacity(0.16),
                                            ),
                                          ),
                                          child: Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            children: [
                                              if (_isLoadingGoogle)
                                                const SizedBox(
                                                  width: 20,
                                                  height: 20,
                                                  child:
                                                      CircularProgressIndicator(
                                                    strokeWidth: 2.2,
                                                    color: AstralithColors
                                                        .pureWhite,
                                                  ),
                                                )
                                              else
                                                const SizedBox(
                                                  width: 20,
                                                  height: 20,
                                                  child: CustomPaint(
                                                    painter:
                                                        _GoogleLogoPainter(),
                                                  ),
                                                ),
                                              const SizedBox(width: 11),
                                              Flexible(
                                                child: FittedBox(
                                                  fit: BoxFit.scaleDown,
                                                  child: Text(
                                                    s.continueWithGoogle,
                                                    maxLines: 1,
                                                    style: const TextStyle(
                                                      color: AstralithColors
                                                          .pureWhite,
                                                      fontSize: 14.5,
                                                      fontWeight:
                                                          FontWeight.w700,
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
                                ),
                              ),

                              SizedBox(height: compactHeight ? 14 : 20),

                              // 4. Footer: Interactive Demo Mode + Privacy Policy
                              Column(
                                children: [
                                  Material(
                                    color: Colors.white.withOpacity(0.05),
                                    borderRadius: BorderRadius.circular(18),
                                    child: InkWell(
                                      borderRadius: BorderRadius.circular(18),
                                      onTap: _handleEnterDemo,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 16,
                                          vertical: 10,
                                        ),
                                        decoration: BoxDecoration(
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
                                            if (_isLoadingDemo)
                                              const SizedBox(
                                                width: 14,
                                                height: 14,
                                                child:
                                                    CircularProgressIndicator(
                                                  strokeWidth: 2,
                                                  color:
                                                      AstralithColors.pureWhite,
                                                ),
                                              )
                                            else
                                              const AstralithIcon(
                                                AwesomeIcon.sparkle,
                                                size: 15,
                                                color:
                                                    AstralithColors.solarYellow,
                                              ),
                                            const SizedBox(width: 8),
                                            Flexible(
                                              child: Text(
                                                s.tryDemoMode,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  color: Colors.white
                                                      .withOpacity(0.88),
                                                  fontSize: 13,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  GestureDetector(
                                    onTap: () {
                                      AstralithHaptics.light();
                                      showModalBottomSheet<void>(
                                        context: context,
                                        isScrollControlled: true,
                                        backgroundColor: Colors.transparent,
                                        builder: (_) => PrivacyPolicySheet(
                                          languageCode: state.user.languageCode,
                                        ),
                                      );
                                    },
                                    child: Text(
                                      isId
                                          ? 'SQLCipher Terenkripsi · Kebijakan Privasi'
                                          : 'SQLCipher Encrypted · Privacy Policy',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        color: Colors.white.withOpacity(0.38),
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w500,
                                        decoration: TextDecoration.underline,
                                        decorationColor:
                                            Colors.white.withOpacity(0.22),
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
    );
  }
}

class _TitaniumAuthField extends StatelessWidget {
  const _TitaniumAuthField({
    required this.controller,
    required this.label,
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
  final String label;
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
    return TextField(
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
        fontWeight: FontWeight.w600,
      ),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: TextStyle(
          color: Colors.white.withOpacity(0.48),
          fontSize: 13.5,
          fontWeight: FontWeight.w500,
        ),
        floatingLabelStyle: TextStyle(
          color: Colors.white.withOpacity(0.85),
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
        ),
        prefixIcon: Padding(
          padding: const EdgeInsets.all(13),
          child: AstralithIcon(
            icon,
            color: Colors.white.withOpacity(0.55),
            size: 18,
          ),
        ),
        suffixIcon: suffix,
        filled: true,
        fillColor: const Color(0xFF08080B),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 15,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: Colors.white.withOpacity(0.09)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: Colors.white.withOpacity(0.09)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(
            color: Colors.white.withOpacity(0.62),
            width: 1.3,
          ),
        ),
      ),
    );
  }
}

/// Architectural Monochrome Celestial Starlight backdrop echoing Astralith logo
class _CelestialAuthBackdropPainter extends CustomPainter {
  const _CelestialAuthBackdropPainter({required this.phase});

  final double phase;

  @override
  void paint(Canvas canvas, Size size) {
    final topCenter = Offset(size.width * 0.5, size.height * 0.16);

    // Subtle zenith silver-white glow behind the orbital crest
    final glowRect = Rect.fromCircle(
      center: topCenter,
      radius: size.width * 0.72,
    );
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(0, -0.68),
          radius: 0.95,
          colors: [
            Colors.white.withOpacity(0.085),
            Colors.white.withOpacity(0.02),
            Colors.transparent,
          ],
          stops: const [0.0, 0.45, 1.0],
        ).createShader(glowRect),
    );

    // Hairline architectural orbital rings
    final ringPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8
      ..color = Colors.white.withOpacity(0.045);

    canvas.drawCircle(topCenter, size.width * 0.34, ringPaint);
    canvas.drawCircle(topCenter, size.width * 0.58, ringPaint);
    canvas.drawCircle(topCenter, size.width * 0.86, ringPaint);

    // Subtle drifting monochrome starlight specks
    const stars = [
      (0.14, 0.12, 1.3),
      (0.84, 0.15, 1.5),
      (0.22, 0.28, 1.0),
      (0.78, 0.31, 1.2),
      (0.10, 0.56, 1.1),
      (0.90, 0.50, 1.3),
      (0.18, 0.82, 1.0),
      (0.86, 0.86, 1.2),
    ];
    for (int i = 0; i < stars.length; i++) {
      final (nx, ny, r) = stars[i];
      final twinkle = 0.22 + 0.30 * (0.5 + 0.5 * sin(phase + i * 1.4));
      canvas.drawCircle(
        Offset(size.width * nx, size.height * ny),
        r,
        Paint()..color = Colors.white.withOpacity(twinkle),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _CelestialAuthBackdropPainter oldDelegate) =>
      oldDelegate.phase != phase;
}

/// Hairline luminous orbital ring around the Astralith circular crest
class _CrestOrbitPainter extends CustomPainter {
  const _CrestOrbitPainter({required this.phase});

  final double phase;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (min(size.width, size.height) / 2) - 2;
    final rect = Rect.fromCircle(center: center, radius: radius);

    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0
        ..color = Colors.white.withOpacity(0.12),
    );

    canvas.drawArc(
      rect,
      phase,
      pi * 0.55,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round
        ..shader = SweepGradient(
          startAngle: 0,
          endAngle: pi * 0.55,
          colors: [
            Colors.transparent,
            Colors.white.withOpacity(0.85),
          ],
          transform: GradientRotation(phase),
        ).createShader(rect),
    );

    final dotAngle = phase + pi * 0.55;
    final dotPos = Offset(
      center.dx + cos(dotAngle) * radius,
      center.dy + sin(dotAngle) * radius,
    );
    canvas.drawCircle(
      dotPos,
      2.3,
      Paint()..color = Colors.white.withOpacity(0.95),
    );
  }

  @override
  bool shouldRepaint(covariant _CrestOrbitPainter oldDelegate) =>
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
