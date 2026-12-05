import 'package:flutter/material.dart';
import '../../core/theme/astralith_colors.dart';
import '../../core/theme/astralith_theme.dart';
import '../../core/utils/currency_formatter.dart';
import '../../core/utils/haptics.dart';

/// Full-screen Vibrant Green Transaction Success Screen (PRD Section 5.5)
class TransactionSuccessScreen extends StatefulWidget {
  const TransactionSuccessScreen({
    super.key,
    required this.amount,
    required this.currency,
    required this.statusLabel,
    required this.tapToCloseLabel,
    this.budgetWarningBanner,
  });

  final double amount;
  final String currency;
  final String statusLabel;
  final String tapToCloseLabel;
  final String? budgetWarningBanner;

  @override
  State<TransactionSuccessScreen> createState() =>
      _TransactionSuccessScreenState();
}

class _TransactionSuccessScreenState extends State<TransactionSuccessScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _scaleAnim;
  late final Animation<double> _fadeAnim;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 520),
    )..forward();

    _scaleAnim = Tween<double>(begin: 0.45, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.elasticOut),
    );
    _fadeAnim = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.25, 1.0, curve: Curves.easeOut),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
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
          // Pop all the way back to Home shell
          Navigator.of(context).popUntil((route) => route.isFirst);
        },
        child: SafeArea(
          child: SizedBox.expand(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  // Optional budget limit alert banner (80%/100%)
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
                          const Icon(
                            Icons.warning_amber_rounded,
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

                  // Center: White Checkmark + Final Nominal + Status
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ScaleTransition(
                        scale: _scaleAnim,
                        child: Container(
                          width: 92,
                          height: 92,
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.22),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: AstralithColors.pureWhite,
                              width: 3,
                            ),
                          ),
                          child: const Icon(
                            Icons.check_rounded,
                            color: AstralithColors.pureWhite,
                            size: 52,
                          ),
                        ),
                      ),
                      const SizedBox(height: 28),
                      FadeTransition(
                        opacity: _fadeAnim,
                        child: Text(
                          CurrencyFormatter.formatInline(
                            widget.amount,
                            currency: widget.currency,
                          ),
                          style: AstralithTheme.numericStyle(
                            fontSize: 48,
                            fontWeight: FontWeight.w800,
                            color: AstralithColors.pureWhite,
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
                            color: AstralithColors.pureWhite.withOpacity(0.92),
                            fontSize: 19,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),

                  // Bottom: Tap anywhere to close
                  FadeTransition(
                    opacity: _fadeAnim,
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Text(
                        widget.tapToCloseLabel,
                        style: TextStyle(
                          color: AstralithColors.pureWhite.withOpacity(0.78),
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
      ),
    );
  }
}
