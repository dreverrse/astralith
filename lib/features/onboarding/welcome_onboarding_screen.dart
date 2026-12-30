import 'dart:math' as math;
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../../core/theme/astralith_theme.dart';
import '../../core/utils/haptics.dart';
import '../../core/widgets/astralith_icon.dart';
import '../../core/widgets/icongraphik_asset.dart';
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

  @override
  void initState() {
    super.initState();
    _floatCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3400),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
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

                  // 3-Slide Interactive Carousel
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
                        return Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 26),
                          child: Column(
                            children: [
                              const Spacer(flex: 2),
                              // Floating Frosted-Glass Vector Illustration
                              SizedBox(
                                height: 268,
                                child: AnimatedBuilder(
                                  animation: _floatCtrl,
                                  builder: (_, __) {
                                    final dy = math.sin(
                                          _floatCtrl.value * math.pi,
                                        ) *
                                        8.0;
                                    return switch (idx) {
                                      0 => _Slide1CardsGlassArt(floatOffset: dy),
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
                              const Spacer(flex: 2),

                              // Category Eyebrow Pill
                              Container(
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
                                  style: TextStyle(
                                    color: const Color(0xFFAEC2FF),
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 1.0,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 14),

                              // Editorial Title
                              Text(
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
                              const SizedBox(height: 12),

                              // Concise Subtitle
                              Text(
                                sl.subtitle,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: Colors.white.withOpacity(0.68),
                                  fontSize: 13.8,
                                  height: 1.48,
                                  fontWeight: FontWeight.w400,
                                ),
                              ),
                              const Spacer(flex: 1),
                            ],
                          ),
                        );
                      },
                    ),
                  ),

                  // Bottom Indicators + Primary CTA
                  Padding(
                    padding: const EdgeInsets.fromLTRB(26, 8, 26, 22),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: List.generate(3, (i) {
                            final active = _page == i;
                            return AnimatedContainer(
                              duration: const Duration(milliseconds: 240),
                              curve: Curves.easeOutCubic,
                              margin: const EdgeInsets.symmetric(horizontal: 4),
                              width: active ? 26 : 7,
                              height: 7,
                              decoration: BoxDecoration(
                                color: active
                                    ? Colors.white
                                    : Colors.white.withOpacity(0.28),
                                borderRadius: BorderRadius.circular(4),
                              ),
                            );
                          }),
                        ),
                        const SizedBox(height: 22),
                        ElevatedButton(
                          onPressed: _handleNext,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.white,
                            foregroundColor: Colors.black,
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(20),
                            ),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                _page == 2
                                    ? (isId
                                        ? 'Mulai Sekarang'
                                        : 'Get Started')
                                    : (isId ? 'Lanjut' : 'Continue'),
                                style: const TextStyle(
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

/// Slide 1 Illustration: Authentic IconGraphik First Card + Floating Pocket Bank Card & QRIS.
class _Slide1CardsGlassArt extends StatelessWidget {
  const _Slide1CardsGlassArt({required this.floatOffset});

  final double floatOffset;

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.center,
      clipBehavior: Clip.none,
      children: [
        Container(
          width: 220,
          height: 220,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(
              colors: [
                const Color(0xFF3E63DD).withOpacity(0.42),
                const Color(0xFFEC4899).withOpacity(0.14),
                Colors.transparent,
              ],
            ),
          ),
        ),
        Transform.translate(
          offset: Offset(0, floatOffset * 0.55),
          child: const IconGraphikImage(
            IconGraphikArt.illusFirstCard,
            size: 196,
            forceDark: true,
          ),
        ),
        Positioned(
          left: 8,
          top: 22,
          child: Transform.translate(
            offset: Offset(0, -floatOffset * 0.7),
            child: const _FrostedGlassPlate(
              borderRadius: 18,
              tint: Color(0xFF5C7CFA),
              padding: EdgeInsets.all(10),
              child: IconGraphikImage(
                IconGraphikArt.bankCard,
                size: 36,
                forceDark: true,
              ),
            ),
          ),
        ),
        Positioned(
          right: 10,
          bottom: 22,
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

/// Slide 2 Illustration: Authentic IconGraphik Smart Notifications + Astra AI & Receipt Badges.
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
        Container(
          width: 220,
          height: 220,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(
              colors: [
                const Color(0xFF7B4AE2).withOpacity(0.42),
                const Color(0xFFF59E0B).withOpacity(0.16),
                Colors.transparent,
              ],
            ),
          ),
        ),
        Transform.translate(
          offset: Offset(0, floatOffset * 0.5),
          child: const IconGraphikImage(
            IconGraphikArt.illusNotifications,
            size: 188,
            forceDark: true,
          ),
        ),
        Positioned(
          top: 16,
          right: 12,
          child: Transform.translate(
            offset: Offset(0, -floatOffset * 0.75),
            child: const _FrostedGlassPlate(
              borderRadius: 18,
              tint: Color(0xFF8B5CF6),
              padding: EdgeInsets.all(10),
              child: IconGraphikImage(
                IconGraphikArt.aiAgent,
                size: 36,
                forceDark: true,
              ),
            ),
          ),
        ),
        Positioned(
          bottom: 20,
          left: 10,
          child: Transform.translate(
            offset: Offset(0, floatOffset * 0.8),
            child: _FrostedGlassPlate(
              borderRadius: 18,
              tint: const Color(0xFF22D97F),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const IconGraphikImage(
                    IconGraphikArt.snapReceipt,
                    size: 26,
                    forceDark: true,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    isId ? 'Auto-Catat + AI' : 'Auto-Track + AI',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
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

/// Slide 3 Illustration: Authentic IconGraphik Savings Pot + Live Shares + Living Duolingo Flame.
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
        Container(
          width: 220,
          height: 220,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(
              colors: [
                const Color(0xFF10B981).withOpacity(0.36),
                const Color(0xFFFF7A00).withOpacity(0.20),
                Colors.transparent,
              ],
            ),
          ),
        ),
        Transform.translate(
          offset: Offset(0, floatOffset * 0.5),
          child: const IconGraphikImage(
            IconGraphikArt.illusSavingsPot,
            size: 186,
            forceDark: true,
          ),
        ),
        Positioned(
          left: 10,
          bottom: 22,
          child: Transform.translate(
            offset: Offset(0, floatOffset * 0.75),
            child: _FrostedGlassPlate(
              borderRadius: 18,
              tint: const Color(0xFF38BDF8),
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconGraphikImage(
                    IconGraphikArt.shares,
                    size: 28,
                    forceDark: true,
                  ),
                  SizedBox(width: 7),
                  Text(
                    '+18.4%',
                    style: TextStyle(
                      color: Color(0xFF4ADE80),
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        Positioned(
          top: 18,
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
