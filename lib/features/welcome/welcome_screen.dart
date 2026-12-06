import 'dart:math';
import 'package:flutter/material.dart';
import '../../core/l10n/app_strings.dart';
import '../../core/theme/astralith_colors.dart';
import '../../core/utils/haptics.dart';
import '../../core/widgets/astralith_icon.dart';

/// Monochrome Celestial Starlight Welcome Page matching the Astralith orbital icon (v2.0.0).
class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({
    super.key,
    required this.isBooting,
    this.languageCode = 'en',
    this.onGetStarted,
    this.onToggleLanguage,
  });

  final bool isBooting;
  final String languageCode;
  final VoidCallback? onGetStarted;
  final VoidCallback? onToggleLanguage;

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen>
    with TickerProviderStateMixin {
  late final AnimationController _entryController;
  late final AnimationController _orbitController;
  late final Animation<double> _fadeAnim;
  late final Animation<Offset> _slideAnim;

  @override
  void initState() {
    super.initState();
    _entryController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 620),
    )..forward();

    _orbitController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 12),
    )..repeat();

    _fadeAnim = CurvedAnimation(
      parent: _entryController,
      curve: Curves.easeOutCubic,
    );
    _slideAnim = Tween<Offset>(
      begin: const Offset(0, 0.05),
      end: Offset.zero,
    ).animate(_fadeAnim);
  }

  @override
  void dispose() {
    _entryController.dispose();
    _orbitController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(widget.languageCode);
    final isId = widget.languageCode == 'id';

    return Scaffold(
      backgroundColor: const Color(0xFF000000),
      body: Stack(
        children: [
          // Celestial Monochrome Orbital Backdrop echoing the Astralith icon
          Positioned.fill(
            child: AnimatedBuilder(
              animation: _orbitController,
              builder: (_, __) => CustomPaint(
                painter: _CelestialOrbitBackdropPainter(
                  phase: _orbitController.value * 2 * pi,
                ),
              ),
            ),
          ),

          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) => SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 14, 24, 28),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: (constraints.maxHeight - 42)
                        .clamp(0.0, double.infinity),
                  ),
                  child: IntrinsicHeight(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Top Bar: Minimal monochrome wordmark + Language switcher
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 34,
                                  height: 34,
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(10),
                                    color: Colors.black,
                                    border: Border.all(
                                      color: Colors.white.withOpacity(0.22),
                                    ),
                                  ),
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(9),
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
                                    fontSize: 14,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 3.2,
                                  ),
                                ),
                              ],
                            ),
                            if (!widget.isBooting &&
                                widget.onToggleLanguage != null)
                              Material(
                                color: const Color(0xFF101014),
                                borderRadius: BorderRadius.circular(18),
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(18),
                                  onTap: () {
                                    AstralithHaptics.light();
                                    widget.onToggleLanguage!();
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 7,
                                    ),
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(18),
                                      border: Border.all(
                                        color: Colors.white.withOpacity(0.18),
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const AstralithIcon(
                                          AwesomeIcon.translate,
                                          size: 14,
                                          color: AstralithColors.pureWhite,
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          isId ? 'ID' : 'EN',
                                          style: const TextStyle(
                                            color: AstralithColors.pureWhite,
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),

                        const Spacer(),

                        // Center Celestial Emblem matching the Astralith Icon
                        FadeTransition(
                          opacity: _fadeAnim,
                          child: SlideTransition(
                            position: _slideAnim,
                            child: Center(
                              child: SizedBox(
                                width: 256,
                                height: 256,
                                child: AnimatedBuilder(
                                  animation: _orbitController,
                                  builder: (_, child) => CustomPaint(
                                    painter: _EmblemOrbitRingPainter(
                                      phase: _orbitController.value * 2 * pi,
                                    ),
                                    child: Center(child: child),
                                  ),
                                  child: Container(
                                    width: 176,
                                    height: 176,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: Colors.black,
                                      border: Border.all(
                                        color: Colors.white.withOpacity(0.14),
                                        width: 1.2,
                                      ),
                                      boxShadow: [
                                        BoxShadow(
                                          color: Colors.white.withOpacity(0.08),
                                          blurRadius: 42,
                                          spreadRadius: 4,
                                        ),
                                      ],
                                    ),
                                    padding: const EdgeInsets.all(14),
                                    child: ClipOval(
                                      child: Image.asset(
                                        'assets/images/astralith_logo.jpg',
                                        fit: BoxFit.cover,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),

                        const SizedBox(height: 22),

                        // Monochrome Luxury Headline & Subtitle
                        FadeTransition(
                          opacity: _fadeAnim,
                          child: Column(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white.withOpacity(0.06),
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: Colors.white.withOpacity(0.14),
                                  ),
                                ),
                                child: Text(
                                  isId
                                      ? 'MANAJEMEN KEUANGAN PRIBADI'
                                      : 'PERSONAL MONEY ORBIT',
                                  style: TextStyle(
                                    color: Colors.white.withOpacity(0.78),
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 1.8,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 14),
                              Text(
                                s.welcomeHeroTitle,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: AstralithColors.pureWhite,
                                  fontSize: 30,
                                  height: 1.15,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.7,
                                ),
                              ),
                              const SizedBox(height: 10),
                              Text(
                                s.welcomeHeroSubtitle,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: Color(0xFF98989F),
                                  fontSize: 14,
                                  height: 1.48,
                                ),
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 24),

                        // 3 Monochrome Starlight Feature Chips
                        if (!widget.isBooting)
                          FadeTransition(
                            opacity: _fadeAnim,
                            child: Row(
                              children: [
                                Expanded(
                                  child: _MonochromeChip(
                                    icon: AwesomeIcon.receipt,
                                    label: s.scanReceiptShort,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: _MonochromeChip(
                                    icon: AwesomeIcon.sparkle,
                                    label: s.savingsGoalsShort,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: _MonochromeChip(
                                    icon: AwesomeIcon.shieldTick,
                                    label: s.welcomeFeatVault,
                                  ),
                                ),
                              ],
                            ),
                          ),

                        const Spacer(),

                        // Bottom Pure White High-Contrast CTA (or silver boot line)
                        AnimatedSwitcher(
                          duration: const Duration(milliseconds: 260),
                          child: widget.isBooting
                              ? Padding(
                                  key: const ValueKey('boot_bar'),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 64,
                                    vertical: 18,
                                  ),
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(4),
                                    child: LinearProgressIndicator(
                                      minHeight: 3,
                                      backgroundColor:
                                          Colors.white.withOpacity(0.12),
                                      valueColor:
                                          const AlwaysStoppedAnimation<Color>(
                                        AstralithColors.pureWhite,
                                      ),
                                    ),
                                  ),
                                )
                              : SizedBox(
                                  key: const ValueKey('get_started_btn'),
                                  height: 56,
                                  child: ElevatedButton(
                                    onPressed: () {
                                      AstralithHaptics.medium();
                                      widget.onGetStarted?.call();
                                    },
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor:
                                          AstralithColors.pureWhite,
                                      foregroundColor: const Color(0xFF000000),
                                      elevation: 0,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(28),
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Text(
                                          s.getStarted,
                                          style: const TextStyle(
                                            fontSize: 16,
                                            fontWeight: FontWeight.w800,
                                            letterSpacing: -0.1,
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        const AstralithIcon(
                                          AwesomeIcon.arrowRight,
                                          size: 20,
                                          color: Color(0xFF000000),
                                        ),
                                      ],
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
        ],
      ),
    );
  }
}

/// Paints sweeping tilted white hairline orbits & twinkling 4-point stars
/// matching the exact monochrome celestial motif of the Astralith icon.
class _CelestialOrbitBackdropPainter extends CustomPainter {
  const _CelestialOrbitBackdropPainter({required this.phase});

  final double phase;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width * 0.5, size.height * 0.34);

    // Subtle monochrome starlight glow behind center emblem
    final glowPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          Colors.white.withOpacity(0.085),
          Colors.white.withOpacity(0.02),
          Colors.transparent,
        ],
        stops: const [0.0, 0.45, 1.0],
      ).createShader(
        Rect.fromCircle(center: center, radius: size.width * 0.65),
      );
    canvas.drawCircle(center, size.width * 0.65, glowPaint);

    // Tilted sweeping outer orbits echoing the Astralith planetary ring
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(-0.42);
    final ring1 = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0
      ..color = Colors.white.withOpacity(0.07);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset.zero,
        width: size.width * 1.15,
        height: size.width * 0.48,
      ),
      ring1,
    );
    final ring2 = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8
      ..color = Colors.white.withOpacity(0.045);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset.zero,
        width: size.width * 1.48,
        height: size.width * 0.72,
      ),
      ring2,
    );
    canvas.restore();

    // Cluster of sharp 4-point celestial sparkles mirroring the icon's 3-star motif
    final stars = <(double x, double y, double r, double offset)>[
      (0.79, 0.20, 7.0, 0.0),
      (0.86, 0.16, 4.2, 1.3),
      (0.84, 0.25, 3.6, 2.4),
      (0.16, 0.23, 4.5, 0.8),
      (0.22, 0.44, 3.2, 3.1),
      (0.78, 0.46, 3.8, 4.2),
      (0.13, 0.64, 2.8, 1.9),
      (0.88, 0.60, 3.0, 5.0),
    ];

    for (final (nx, ny, radius, off) in stars) {
      final twinkle = 0.35 + 0.65 * (0.5 + 0.5 * sin(phase * 2 + off));
      _drawFourPointStar(
        canvas,
        Offset(size.width * nx, size.height * ny),
        radius,
        Colors.white.withOpacity(twinkle * 0.85),
      );
    }
  }

  static void _drawFourPointStar(
    Canvas canvas,
    Offset c,
    double r,
    Color color,
  ) {
    final inner = r * 0.26;
    final path = Path()
      ..moveTo(c.dx, c.dy - r)
      ..quadraticBezierTo(c.dx + inner, c.dy - inner, c.dx + r, c.dy)
      ..quadraticBezierTo(c.dx + inner, c.dy + inner, c.dx, c.dy + r)
      ..quadraticBezierTo(c.dx - inner, c.dy + inner, c.dx - r, c.dy)
      ..quadraticBezierTo(c.dx - inner, c.dy - inner, c.dx, c.dy - r)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _CelestialOrbitBackdropPainter oldDelegate) =>
      oldDelegate.phase != phase;
}

/// Paints an animated diagonal white hairline orbit + gliding 4-point star around the logo.
class _EmblemOrbitRingPainter extends CustomPainter {
  const _EmblemOrbitRingPainter({required this.phase});

  final double phase;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final rx = size.width * 0.48;
    final ry = size.height * 0.24;

    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(-0.46);

    final orbitPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.25
      ..color = Colors.white.withOpacity(0.24);
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: rx * 2, height: ry * 2),
      orbitPaint,
    );

    // Gliding starlight point along the tilted orbit
    final sx = rx * cos(phase);
    final sy = ry * sin(phase);
    _CelestialOrbitBackdropPainter._drawFourPointStar(
      canvas,
      Offset(sx, sy),
      6.5,
      Colors.white,
    );

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _EmblemOrbitRingPainter oldDelegate) =>
      oldDelegate.phase != phase;
}

class _MonochromeChip extends StatelessWidget {
  const _MonochromeChip({required this.icon, required this.label});

  final AwesomeIcon icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 11),
      decoration: BoxDecoration(
        color: const Color(0xFF0E0E12),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withOpacity(0.13)),
      ),
      child: Column(
        children: [
          AstralithIcon(
            icon,
            size: 18,
            color: AstralithColors.pureWhite,
          ),
          const SizedBox(height: 6),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: Colors.white.withOpacity(0.86),
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
