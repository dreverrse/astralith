import 'dart:math' as math;
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../../core/theme/astralith_theme.dart';
import '../../core/utils/haptics.dart';
import '../../core/widgets/astralith_icon.dart';
import '../../core/widgets/spring_pressable.dart';
import '../home/widgets/duolingo_streak_card.dart';

/// Persists whether the 3-slide Welcome Onboarding has been completed.
abstract final class WelcomeOnboardingStorage {
  static const _key = 'astralith_welcome_seen_v1';
  static const _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(
      encryptedSharedPreferences: true,
      resetOnError: true,
    ),
  );

  static Future<bool> hasSeen() async {
    try {
      return (await _storage.read(key: _key)) == '1';
    } catch (_) {
      return false;
    }
  }

  static Future<void> markSeen() async {
    try {
      await _storage.write(key: _key, value: '1');
    } catch (_) {}
  }
}

/// Cinematic 3-Slide Cosmic Glass Welcome Onboarding displayed before LoginScreen.
/// Matches LoginScreen's OLED Cosmic Indigo-Horizon aesthetic with floating frosted-glass
/// vector illustrations, smooth parallax page indicators, and 1-tap Skip / Continue.
class WelcomeOnboardingScreen extends StatefulWidget {
  const WelcomeOnboardingScreen({
    super.key,
    required this.isId,
    required this.onFinish,
  });

  final bool isId;
  final VoidCallback onFinish;

  @override
  State<WelcomeOnboardingScreen> createState() =>
      _WelcomeOnboardingScreenState();
}

class _WelcomeOnboardingScreenState extends State<WelcomeOnboardingScreen>
    with SingleTickerProviderStateMixin {
  final PageController _pageCtrl = PageController();
  late final AnimationController _floatCtrl;
  int _page = 0;
  double _pageOffset = 0.0;

  @override
  void initState() {
    super.initState();
    _floatCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3400),
    )..repeat(reverse: true);
    _pageCtrl.addListener(_onPageScroll);
  }

  void _onPageScroll() {
    if (!mounted || !_pageCtrl.hasClients) return;
    final p = _pageCtrl.page ?? _page.toDouble();
    if ((p - _pageOffset).abs() > 0.002) {
      setState(() => _pageOffset = p.clamp(0.0, 2.0));
    }
  }

  @override
  void dispose() {
    _pageCtrl.removeListener(_onPageScroll);
    _pageCtrl.dispose();
    _floatCtrl.dispose();
    super.dispose();
  }

  void _handleNext() {
    AstralithHaptics.light();
    if (_page < 2) {
      _pageCtrl.animateToPage(
        _page + 1,
        duration: const Duration(milliseconds: 340),
        curve: Curves.easeOutCubic,
      );
    } else {
      AstralithHaptics.medium();
      widget.onFinish();
    }
  }

  void _handleSkip() {
    AstralithHaptics.light();
    widget.onFinish();
  }

  @override
  Widget build(BuildContext context) {
    final isId = widget.isId;
    final slides = [
      (
        badge: isId ? 'MULTI-DOMPET & QRIS' : 'MULTI-WALLET & QRIS',
        title: isId
            ? 'Semua dompet & kartu 3D\ndalam satu genggaman'
            : 'All your 3D cards & wallets\nin one sleek vault',
        subtitle: isId
            ? 'Pantau bank, e-wallet, kripto, kartu member, hingga QRIS dinamis dalam tampilan modern.'
            : 'Track banks, e-wallets, crypto, member passes, and dynamic QRIS in one seamless experience.',
      ),
      (
        badge: isId ? 'AUTO-CATAT & ASTRA AI' : 'AUTO-TRACK & ASTRA AI',
        title: isId
            ? 'Transaksi tercatat otomatis\n& dibantu Astra AI'
            : 'Effortless auto-tracking\npowered by Astra AI',
        subtitle: isId
            ? 'Notifikasi bank & e-wallet masuk langsung ke dompet yang sesuai, plus analisis keuangan instan.'
            : 'Notifications log directly to your owned wallets, backed by instant AI financial insights.',
      ),
      (
        badge: isId ? 'INVESTASI, BUDGET & STREAK' : 'INVESTING, BUDGET & STREAK',
        title: isId
            ? 'Tumbuhkan kekayaan\ndengan kebiasaan konsisten'
            : 'Grow your net worth\nwith daily momentum',
        subtitle: isId
            ? 'Pantau saham & kripto live, atur budget per kategori, dan jaga api streak keuanganmu menyala.'
            : 'Follow live stocks & crypto, control category budgets, and keep your financial streak burning.',
      ),
    ];

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          children: [
            // Cosmic Indigo-Horizon Backdrop (matches LoginScreen DNA seamlessly)
            Positioned.fill(
              child: AnimatedBuilder(
                animation: _floatCtrl,
                builder: (_, __) => CustomPaint(
                  painter: _WelcomeCosmicBackdropPainter(
                    phase: _floatCtrl.value,
                    pageIndex: _page,
                  ),
                ),
              ),
            ),

            SafeArea(
              child: Column(
                children: [
                  // Top Bar: Brand Mark + Skip Pill
                  Padding(
                    padding: const EdgeInsets.fromLTRB(22, 12, 20, 4),
                    child: Row(
                      children: [
                        Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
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
                        const SizedBox(width: 9),
                        Text(
                          'Astralith',
                          style: AstralithTheme.displayStyle(
                            color: Colors.white,
                            fontSize: 16.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.3,
                          ),
                        ),
                        const Spacer(),
                        if (_page < 2)
                          Material(
                            color: Colors.white.withOpacity(0.10),
                            borderRadius: BorderRadius.circular(18),
                            clipBehavior: Clip.antiAlias,
                            child: InkWell(
                              borderRadius: BorderRadius.circular(18),
                              onTap: _handleSkip,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 7,
                                ),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(18),
                                  border: Border.all(
                                    color: Colors.white.withOpacity(0.16),
                                  ),
                                ),
                                child: Text(
                                  isId ? 'Lewati' : 'Skip',
                                  style: TextStyle(
                                    color: Colors.white.withOpacity(0.86),
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),

                  // 3-Slide Interactive Carousel with Apple Invites (1587811275) gesture parallax
                  // & Revolut (1638923659) 3D perspective tilt
                  Expanded(
                    child: PageView.builder(
                      controller: _pageCtrl,
                      physics: const BouncingScrollPhysics(),
                      itemCount: slides.length,
                      onPageChanged: (idx) {
                        AstralithHaptics.light();
                        setState(() => _page = idx);
                      },
                      itemBuilder: (_, idx) {
                        final sl = slides[idx];
                        final delta = (idx - _pageOffset).clamp(-1.0, 1.0);
                        final absDelta = delta.abs();
                        final artScale = (1.0 - absDelta * 0.14).clamp(0.84, 1.0);
                        final artOpacity = (1.0 - absDelta * 0.55).clamp(0.35, 1.0);
                        final reduced = MediaQuery.disableAnimationsOf(context);
                        final perspective = Matrix4.identity()
                          ..setEntry(3, 2, 0.0012)
                          ..rotateY(reduced ? 0.0 : delta * 0.22);

                        return Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 26),
                          child: Column(
                            children: [
                              const Spacer(flex: 2),
                              // Floating Frosted-Glass Vector Illustration with 3D gesture parallax
                              Opacity(
                                opacity: artOpacity,
                                child: Transform(
                                  alignment: Alignment.center,
                                  transform: perspective,
                                  child: Transform.translate(
                                    offset: Offset(reduced ? 0 : delta * 34, 0),
                                    child: Transform.scale(
                                      scale: reduced ? 1.0 : artScale,
                                      child: SizedBox(
                                        height: 268,
                                        child: AnimatedBuilder(
                                          animation: _floatCtrl,
                                          builder: (_, __) {
                                            final dy = reduced
                                                ? 0.0
                                                : math.sin(
                                                      _floatCtrl.value * math.pi,
                                                    ) *
                                                    8.0;
                                            return switch (idx) {
                                              0 => _Slide1CardsGlassArt(
                                                  floatOffset: dy,
                                                ),
                                              1 => _Slide2AiGlassArt(
                                                  floatOffset: dy,
                                                  isId: isId,
                                                ),
                                              _ => _Slide3WealthStreakGlassArt(
                                                  floatOffset: dy,
                                                  isId: isId,
                                                ),
                                            };
                                          },
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const Spacer(flex: 2),

                              // Category Eyebrow Pill (staggered parallax)
                              Transform.translate(
                                offset: Offset(reduced ? 0 : delta * 18, 0),
                                child: Opacity(
                                  opacity: (1.0 - absDelta * 0.7).clamp(0.2, 1.0),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.white.withOpacity(0.09),
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(
                                        color: Colors.white.withOpacity(0.14),
                                      ),
                                    ),
                                    child: Text(
                                      sl.badge,
                                      style: const TextStyle(
                                        color: Color(0xFFAEC2FF),
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: 1.0,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 14),

                              // Editorial Title (staggered parallax)
                              Transform.translate(
                                offset: Offset(reduced ? 0 : delta * 26, 0),
                                child: Opacity(
                                  opacity: (1.0 - absDelta * 0.65).clamp(0.25, 1.0),
                                  child: Text(
                                    sl.title,
                                    textAlign: TextAlign.center,
                                    style: AstralithTheme.displayStyle(
                                      color: Colors.white,
                                      fontSize: 25,
                                      fontWeight: FontWeight.w700,
                                      height: 1.22,
                                      letterSpacing: -0.6,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 12),

                              // Concise Subtitle (trailing parallax)
                              Transform.translate(
                                offset: Offset(reduced ? 0 : delta * 36, 0),
                                child: Opacity(
                                  opacity: (1.0 - absDelta * 0.75).clamp(0.15, 1.0),
                                  child: Text(
                                    sl.subtitle,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: Colors.white.withOpacity(0.68),
                                      fontSize: 13.8,
                                      height: 1.48,
                                      fontWeight: FontWeight.w400,
                                    ),
                                  ),
                                ),
                              ),
                              const Spacer(flex: 1),
                            ],
                          ),
                        );
                      },
                    ),
                  ),

                  // Bottom Live-Morphing Dots (Particle News 1427013010) + Morphing CTA (Apple Wallet 1251567362)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(26, 8, 26, 22),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: List.generate(3, (i) {
                            final closeness =
                                (1.0 - (_pageOffset - i).abs()).clamp(0.0, 1.0);
                            final dotWidth = 7.0 + (21.0 * closeness);
                            return GestureDetector(
                              onTap: () {
                                AstralithHaptics.light();
                                _pageCtrl.animateToPage(
                                  i,
                                  duration: const Duration(milliseconds: 340),
                                  curve: Curves.easeOutCubic,
                                );
                              },
                              child: Container(
                                margin: const EdgeInsets.symmetric(horizontal: 4),
                                width: dotWidth,
                                height: 7,
                                decoration: BoxDecoration(
                                  color: Colors.white.withOpacity(
                                    0.26 + 0.74 * closeness,
                                  ),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                              ),
                            );
                          }),
                        ),
                        const SizedBox(height: 22),
                        SpringPressable(
                          pressedScale: 0.96,
                          onTap: _handleNext,
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 280),
                            curve: Curves.easeOutCubic,
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(20),
                              boxShadow: [
                                BoxShadow(
                                  color: (_page == 2
                                          ? const Color(0xFF7B9CFF)
                                          : Colors.white)
                                      .withOpacity(_page == 2 ? 0.34 : 0.14),
                                  blurRadius: _page == 2 ? 22 : 12,
                                  offset: const Offset(0, 6),
                                ),
                              ],
                            ),
                            child: AnimatedSwitcher(
                              duration: const Duration(milliseconds: 240),
                              switchInCurve: Curves.easeOutBack,
                              switchOutCurve: Curves.easeInCubic,
                              child: Row(
                                key: ValueKey(_page == 2),
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    _page == 2
                                        ? (isId
                                            ? 'Mulai Sekarang'
                                            : 'Get Started')
                                        : (isId ? 'Lanjut' : 'Continue'),
                                    style: const TextStyle(
                                      color: Colors.black,
                                      fontSize: 15.5,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: -0.2,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  const AstralithIcon(
                                    AwesomeIcon.arrowRight,
                                    size: 17,
                                    color: Colors.black,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Reusable frosted glass layer card for Welcome 3D-Minimalist illustrations.
class _FrostedGlassPlate extends StatelessWidget {
  const _FrostedGlassPlate({
    required this.child,
    this.width,
    this.height,
    this.borderRadius = 22,
    this.tint = Colors.white,
    this.padding = const EdgeInsets.all(14),
  });

  final Widget child;
  final double? width;
  final double? height;
  final double borderRadius;
  final Color tint;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: Container(
          width: width,
          height: height,
          padding: padding,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(borderRadius),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                tint.withOpacity(0.22),
                tint.withOpacity(0.07),
              ],
            ),
            border: Border.all(
              color: Colors.white.withOpacity(0.22),
              width: 1.0,
            ),
          ),
          child: child,
        ),
      ),
    );
  }
}

/// Slide 1 Illustration: Floating Layered 3D Glass Wallet Cards + Dynamic QRIS Badge.
class _Slide1CardsGlassArt extends StatelessWidget {
  const _Slide1CardsGlassArt({required this.floatOffset});

  final double floatOffset;

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.center,
      clipBehavior: Clip.none,
      children: [
        // Ambient indigo-emerald glow orb
        Container(
          width: 210,
          height: 210,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(
              colors: [
                const Color(0xFF3E63DD).withOpacity(0.42),
                const Color(0xFF10B981).withOpacity(0.12),
                Colors.transparent,
              ],
            ),
          ),
        ),
        // Back tilted emerald glass card
        Transform.translate(
          offset: Offset(-22, -26 - floatOffset * 0.5),
          child: Transform.rotate(
            angle: -0.14,
            child: _FrostedGlassPlate(
              width: 196,
              height: 118,
              tint: const Color(0xFF10B981),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const AstralithIcon(
                        AwesomeIcon.wallet,
                        size: 18,
                        color: Color(0xFF6EE7B7),
                      ),
                      const Spacer(),
                      AstralithIcon(
                        AwesomeIcon.wifi,
                        size: 15,
                        color: Colors.white.withOpacity(0.6),
                      ),
                    ],
                  ),
                  const Spacer(),
                  Container(
                    width: 68,
                    height: 7,
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.32),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        // Front hero royal-indigo glass 3D card
        Transform.translate(
          offset: Offset(10, 12 + floatOffset * 0.7),
          child: Transform.rotate(
            angle: 0.04,
            child: _FrostedGlassPlate(
              width: 220,
              height: 132,
              tint: const Color(0xFF5C7CFA),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 28,
                        height: 20,
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [Color(0xFFFDE68A), Color(0xFFD97706)],
                          ),
                          borderRadius: BorderRadius.circular(5),
                        ),
                      ),
                      const Spacer(),
                      const AstralithIcon(
                        AwesomeIcon.cards,
                        size: 19,
                        color: Colors.white,
                      ),
                    ],
                  ),
                  const Spacer(),
                  Text(
                    'Rp 24.850.000',
                    style: AstralithTheme.numericStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    'ASTRALITH VAULT',
                    style: TextStyle(
                      color: Colors.white.withOpacity(0.62),
                      fontSize: 9.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.2,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        // Floating QRIS glass pill badge
        Positioned(
          right: 14,
          bottom: 24,
          child: Transform.translate(
            offset: Offset(0, -floatOffset * 0.9),
            child: _FrostedGlassPlate(
              borderRadius: 16,
              tint: const Color(0xFFFFD166),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AstralithIcon(
                    AwesomeIcon.qrCode,
                    size: 18,
                    color: Color(0xFFFFE066),
                  ),
                  SizedBox(width: 7),
                  Text(
                    'QRIS',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.5,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Slide 2 Illustration: Floating Auto-Track Notification + Astra AI Glass Orb.
class _Slide2AiGlassArt extends StatelessWidget {
  const _Slide2AiGlassArt({
    required this.floatOffset,
    required this.isId,
  });

  final double floatOffset;
  final bool isId;

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.center,
      clipBehavior: Clip.none,
      children: [
        // Ambient cyan-violet halo
        Container(
          width: 215,
          height: 215,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(
              colors: [
                const Color(0xFF7B4AE2).withOpacity(0.42),
                const Color(0xFF2AA8FF).withOpacity(0.14),
                Colors.transparent,
              ],
            ),
          ),
        ),
        // Top floating Auto-Track notification pill
        Positioned(
          top: 20,
          left: 10,
          right: 26,
          child: Transform.translate(
            offset: Offset(0, -floatOffset * 0.65),
            child: _FrostedGlassPlate(
              borderRadius: 18,
              tint: const Color(0xFF22D97F),
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
              child: Row(
                children: [
                  const AstralithGlassIconBadge(
                    icon: AwesomeIcon.autoTrack,
                    accentColor: Color(0xFF22D97F),
                    size: 34,
                    borderRadius: 11,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isId ? 'Auto-Catat · BCA' : 'Auto-Track · BCA',
                          style: TextStyle(
                            color: Colors.white.withOpacity(0.75),
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const Text(
                          '+Rp 1.500.000',
                          style: TextStyle(
                            color: Color(0xFF4ADE80),
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        // Center Astra AI glowing emblem
        Transform.translate(
          offset: Offset(0, floatOffset * 0.45),
          child: Container(
            width: 74,
            height: 74,
            padding: const EdgeInsets.all(5),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const LinearGradient(
                colors: [Color(0xFF7B4AE2), Color(0xFF2AA8FF)],
              ),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF7B4AE2).withOpacity(0.55),
                  blurRadius: 28,
                ),
              ],
            ),
            child: ClipOval(
              child: Image.asset(
                'assets/images/astra_ai_icon.jpg',
                fit: BoxFit.cover,
              ),
            ),
          ),
        ),
        // Bottom floating AI Insight glass bubble
        Positioned(
          bottom: 22,
          left: 24,
          right: 10,
          child: Transform.translate(
            offset: Offset(0, floatOffset * 0.8),
            child: _FrostedGlassPlate(
              borderRadius: 18,
              tint: const Color(0xFF8B5CF6),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  const AstralithIcon(
                    AwesomeIcon.sparkle,
                    size: 18,
                    color: Color(0xFFFFE066),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      isId
                          ? 'Pengeluaranmu bulan ini 14% lebih hemat!'
                          : 'Your spending is 14% lower this month!',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Slide 3 Illustration: Live Growth Chart Card + Living Duolingo Flame Streak.
class _Slide3WealthStreakGlassArt extends StatelessWidget {
  const _Slide3WealthStreakGlassArt({
    required this.floatOffset,
    required this.isId,
  });

  final double floatOffset;
  final bool isId;

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.center,
      clipBehavior: Clip.none,
      children: [
        // Warm amber-indigo glow
        Container(
          width: 215,
          height: 215,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(
              colors: [
                const Color(0xFFFF7A00).withOpacity(0.32),
                const Color(0xFF2D6EC0).withOpacity(0.26),
                Colors.transparent,
              ],
            ),
          ),
        ),
        // Ascending portfolio glass chart card
        Transform.translate(
          offset: Offset(-12, 8 + floatOffset * 0.55),
          child: _FrostedGlassPlate(
            width: 224,
            height: 142,
            tint: const Color(0xFF38BDF8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const AstralithIcon(
                      AwesomeIcon.chartTrend,
                      size: 18,
                      color: Color(0xFF38BDF8),
                    ),
                    const SizedBox(width: 7),
                    Text(
                      isId ? 'Portofolio Live' : 'Live Portfolio',
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.82),
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2.5,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF22D97F).withOpacity(0.22),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Text(
                        '+18.4%',
                        style: TextStyle(
                          color: Color(0xFF4ADE80),
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
                const Spacer(),
                SizedBox(
                  height: 62,
                  width: double.infinity,
                  child: CustomPaint(
                    painter: _MiniAreaChartPainter(),
                  ),
                ),
              ],
            ),
          ),
        ),
        // Floating Living Duolingo Flame Streak pill
        Positioned(
          top: 22,
          right: 12,
          child: Transform.translate(
            offset: Offset(0, -floatOffset * 0.85),
            child: _FrostedGlassPlate(
              borderRadius: 20,
              tint: const Color(0xFFFF7A00),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const AnimatedDuolingoFlame(
                    size: 28,
                    isLit: true,
                    showGlow: false,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    isId ? '14 Hari' : '14 Days',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _MiniAreaChartPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final pts = [
      Offset(0, size.height * 0.85),
      Offset(size.width * 0.18, size.height * 0.72),
      Offset(size.width * 0.35, size.height * 0.78),
      Offset(size.width * 0.56, size.height * 0.45),
      Offset(size.width * 0.75, size.height * 0.50),
      Offset(size.width, size.height * 0.12),
    ];

    final linePath = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (int i = 1; i < pts.length; i++) {
      final prev = pts[i - 1];
      final cur = pts[i];
      final midX = (prev.dx + cur.dx) / 2;
      linePath.cubicTo(midX, prev.dy, midX, cur.dy, cur.dx, cur.dy);
    }

    final fillPath = Path.from(linePath)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();

    canvas.drawPath(
      fillPath,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            const Color(0xFF4ADE80).withOpacity(0.38),
            const Color(0xFF4ADE80).withOpacity(0.0),
          ],
        ).createShader(Offset.zero & size),
    );

    canvas.drawPath(
      linePath,
      Paint()
        ..color = const Color(0xFF4ADE80)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round,
    );

    canvas.drawCircle(
      pts.last,
      4.5,
      Paint()..color = const Color(0xFF4ADE80),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _WelcomeCosmicBackdropPainter extends CustomPainter {
  const _WelcomeCosmicBackdropPainter({
    required this.phase,
    required this.pageIndex,
  });

  final double phase;
  final int pageIndex;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = const Color(0xFF04050A),
    );

    final horizonAccent = switch (pageIndex) {
      0 => const Color(0xFF3B5BDB),
      1 => const Color(0xFF6D28D9),
      _ => const Color(0xFF1E40AF),
    };

    // Luminous cosmic horizon bloom
    final bloomCenter = Offset(
      size.width * (0.45 + 0.08 * pageIndex),
      size.height * (0.86 + 0.02 * math.sin(phase * math.pi)),
    );
    canvas.drawCircle(
      bloomCenter,
      size.width * 0.95,
      Paint()
        ..shader = RadialGradient(
          colors: [
            horizonAccent.withOpacity(0.42),
            horizonAccent.withOpacity(0.14),
            Colors.transparent,
          ],
        ).createShader(
          Rect.fromCircle(center: bloomCenter, radius: size.width * 0.95),
        ),
    );

    // Subtle upper starlight specks
    final starPaint = Paint();
    final rng = math.Random(42);
    for (int i = 0; i < 34; i++) {
      final sx = rng.nextDouble() * size.width;
      final sy = rng.nextDouble() * size.height * 0.62;
      final r = 0.7 + rng.nextDouble() * 1.1;
      final twinkle =
          0.18 + 0.35 * (0.5 + 0.5 * math.sin((phase * math.pi * 2) + i));
      starPaint.color = Colors.white.withOpacity(twinkle);
      canvas.drawCircle(Offset(sx, sy), r, starPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _WelcomeCosmicBackdropPainter oldDelegate) =>
      oldDelegate.phase != phase || oldDelegate.pageIndex != pageIndex;
}
