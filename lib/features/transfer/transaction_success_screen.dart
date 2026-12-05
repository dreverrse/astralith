import 'dart:math';
import 'package:flutter/material.dart';
import '../../core/theme/astralith_colors.dart';
import '../../core/theme/astralith_theme.dart';
import '../../core/utils/currency_formatter.dart';
import '../../core/utils/haptics.dart';
import '../../core/widgets/astralith_icon.dart';

/// Full-screen Vibrant Green Transaction Success Screen with celebratory particle burst (PRD 5.5)
class TransactionSuccessScreen extends StatefulWidget {
  const TransactionSuccessScreen({
    super.key,
    required this.amount,
    required this.currency,
    this.languageCode = 'en',
    required this.statusLabel,
    required this.tapToCloseLabel,
    this.budgetWarningBanner,
  });

  final double amount;
  final String currency;
  final String languageCode;
  final String statusLabel;
  final String tapToCloseLabel;
  final String? budgetWarningBanner;

  @override
  State<TransactionSuccessScreen> createState() =>
      _TransactionSuccessScreenState();
}

class _TransactionSuccessScreenState extends State<TransactionSuccessScreen>
    with TickerProviderStateMixin {
  late final AnimationController _controller;
  late final AnimationController _burstController;
  late final Animation<double> _scaleAnim;
  late final Animation<double> _fadeAnim;
  late final Animation<double> _ringAnim;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 620),
    )..forward();

    _burstController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..forward();

    _scaleAnim = Tween<double>(begin: 0.35, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.elasticOut),
    );
    _fadeAnim = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.22, 1.0, curve: Curves.easeOut),
    );
    _ringAnim = CurvedAnimation(
      parent: _burstController,
      curve: Curves.easeOutQuart,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    _burstController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AstralithColors.vibrantGreen,
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          AstralithHaptics.light();
          Navigator.of(context).popUntil((route) => route.isFirst);
        },
        child: Stack(
          children: [
            // Celebratory radial shockwave + sparkle burst particles
            Positioned.fill(
              child: RepaintBoundary(
                child: AnimatedBuilder(
                  animation: _ringAnim,
                  builder: (_, __) => CustomPaint(
                    painter: _SuccessSparklePainter(progress: _ringAnim.value),
                  ),
                ),
              ),
            ),
            SafeArea(
              child: SizedBox.expand(
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      if (widget.budgetWarningBanner != null)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withOpacity(0.2),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const AstralithIcon(
                                AwesomeIcon.warning,
                                color: AstralithColors.pureWhite,
                                size: 18,
                              ),
                              const SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  widget.budgetWarningBanner!,
                                  style: const TextStyle(
                                    color: AstralithColors.pureWhite,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        )
                      else
                        const SizedBox(height: 12),

                      // Center: Elastic Checkmark + Rolling Final Nominal + Status
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          ScaleTransition(
                            scale: _scaleAnim,
                            child: Container(
                              width: 96,
                              height: 96,
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.24),
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: AstralithColors.pureWhite,
                                  width: 3,
                                ),
                              ),
                              alignment: Alignment.center,
                              child: const AstralithIcon(
                                AwesomeIcon.tickCircle,
                                color: AstralithColors.pureWhite,
                                size: 52,
                              ),
                            ),
                          ),
                          const SizedBox(height: 28),
                          FadeTransition(
                            opacity: _fadeAnim,
                            child: TweenAnimationBuilder<double>(
                              tween: Tween<double>(begin: 0, end: widget.amount),
                              duration: const Duration(milliseconds: 560),
                              curve: Curves.easeOutExpo,
                              builder: (_, val, __) => Text(
                                CurrencyFormatter.formatInline(
                                  val,
                                  currency: widget.currency,
                                  languageCode: widget.languageCode,
                                  compact: true,
                                ),
                                style: AstralithTheme.numericStyle(
                                  fontSize: 48,
                                  fontWeight: FontWeight.w800,
                                  color: AstralithColors.pureWhite,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          FadeTransition(
                            opacity: _fadeAnim,
                            child: Text(
                              widget.statusLabel,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color:
                                    AstralithColors.pureWhite.withOpacity(0.94),
                                fontSize: 19,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),

                      FadeTransition(
                        opacity: _fadeAnim,
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Text(
                            widget.tapToCloseLabel,
                            style: TextStyle(
                              color:
                                  AstralithColors.pureWhite.withOpacity(0.80),
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SuccessSparklePainter extends CustomPainter {
  const _SuccessSparklePainter({required this.progress});

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height * 0.44);
    final fade = (1.0 - progress).clamp(0.0, 1.0);

    // Expanding subtle white ripple ring
    final ringPaint = Paint()
      ..color = Colors.white.withOpacity(fade * 0.35)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5;
    canvas.drawCircle(center, 48 + (progress * 170), ringPaint);

    // 14 radial sparkle particles
    const count = 14;
    for (int i = 0; i < count; i++) {
      final angle = (i / count) * 2 * pi + 0.2;
      final dist = 58 + (progress * (115 + (i % 3) * 32));
      final pos = Offset(
        center.dx + cos(angle) * dist,
        center.dy + sin(angle) * dist,
      );
      final radius = (i % 2 == 0 ? 4.5 : 3.0) * (1.0 - progress * 0.45);
      final p = Paint()
        ..color = (i % 3 == 0
                ? AstralithColors.solarYellow
                : AstralithColors.pureWhite)
            .withOpacity(fade * 0.9);
      canvas.drawCircle(pos, radius, p);
    }
  }

  @override
  bool shouldRepaint(covariant _SuccessSparklePainter oldDelegate) {
    return oldDelegate.progress != progress;
  }
}
