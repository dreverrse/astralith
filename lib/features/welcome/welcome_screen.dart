import 'dart:math';
import 'package:flutter/material.dart';
import '../../core/l10n/app_strings.dart';
import '../../core/theme/astralith_colors.dart';
import '../../core/theme/astralith_theme.dart';
import '../../core/utils/haptics.dart';
import '../../core/widgets/ambient_aurora_backdrop.dart';
import '../../core/widgets/astralith_icon.dart';

/// Branded Astralith Welcome Page shown immediately on app launch (replaces cold spinner, v1.6.0).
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
    with SingleTickerProviderStateMixin {
  late final AnimationController _entryController;
  late final Animation<double> _fadeAnim;
  late final Animation<Offset> _slideAnim;

  @override
  void initState() {
    super.initState();
    _entryController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 520),
    )..forward();

    _fadeAnim = CurvedAnimation(
      parent: _entryController,
      curve: Curves.easeOutCubic,
    );
    _slideAnim = Tween<Offset>(
      begin: const Offset(0, 0.06),
      end: Offset.zero,
    ).animate(_fadeAnim);
  }

  @override
  void dispose() {
    _entryController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(widget.languageCode);
    final isId = widget.languageCode == 'id';

    return Scaffold(
      backgroundColor: AstralithColors.obsidianBg,
      body: Stack(
        children: [
          const Positioned.fill(child: AmbientAuroraBackdrop()),
          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) => SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 14, 24, 28),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: (constraints.maxHeight - 42).clamp(0.0, double.infinity),
                  ),
                  child: IntrinsicHeight(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Top Bar: Brand + Language switch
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
                      if (!widget.isBooting && widget.onToggleLanguage != null)
                        Material(
                          color: const Color(0xFF1F1F24),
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
                                  color: Colors.white.withOpacity(0.12),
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

                  // 3D Glassmorphic Layered Wallet Visual
                  FadeTransition(
                    opacity: _fadeAnim,
                    child: SlideTransition(
                      position: _slideAnim,
                      child: SizedBox(
                        height: 210,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            // Back Layer Card (Sky Cyan Glass)
                            Transform(
                              alignment: Alignment.center,
                              transform: Matrix4.identity()
                                ..setEntry(3, 2, 0.001)
                                ..translate(26.0, -26.0)
                                ..rotateZ(0.08),
                              child: _WelcomeGlassCard(
                                accent: AstralithColors.skyCyan,
                                label: 'Subscriptions',
                                digits: '9031',
                                amount: '\$ 2,250.00',
                                opacity: 0.72,
                              ),
                            ),
                            // Middle Layer Card (Mint Emerald Glass)
                            Transform(
                              alignment: Alignment.center,
                              transform: Matrix4.identity()
                                ..setEntry(3, 2, 0.001)
                                ..translate(-20.0, -8.0)
                                ..rotateZ(-0.06),
                              child: _WelcomeGlassCard(
                                accent: AstralithColors.mintEmerald,
                                label: 'Daily Needs',
                                digits: '4819',
                                amount: '\$ 2,184.00',
                                opacity: 0.88,
                              ),
                            ),
                            // Front Hero 3D Glass Card (Solar Yellow)
                            Transform(
                              alignment: Alignment.center,
                              transform: Matrix4.identity()
                                ..setEntry(3, 2, 0.001)
                                ..translate(0.0, 14.0)
                                ..rotateX(-0.04),
                              child: const _WelcomeGlassCard(
                                accent: AstralithColors.solarYellow,
                                label: 'Digital card',
                                digits: '7642',
                                amount: '\$ 7,854.43',
                                opacity: 1.0,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 32),

                  // Headline & Description
                  FadeTransition(
                    opacity: _fadeAnim,
                    child: Column(
                      children: [
                        Text(
                          s.welcomeHeroTitle,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: AstralithColors.pureWhite,
                            fontSize: 31,
                            height: 1.16,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.7,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          s.welcomeHeroSubtitle,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: AstralithColors.mutedDarkText,
                            fontSize: 14,
                            height: 1.45,
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 24),

                  // Feature Highlights (3 crisp icons)
                  if (!widget.isBooting)
                    FadeTransition(
                      opacity: _fadeAnim,
                      child: Row(
                        children: [
                          Expanded(
                            child: _FeatureChip(
                              icon: AwesomeIcon.wallet,
                              label: s.welcomeFeatWallets,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _FeatureChip(
                              icon: AwesomeIcon.calculator,
                              label: s.welcomeFeatCalc,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _FeatureChip(
                              icon: AwesomeIcon.shieldTick,
                              label: s.welcomeFeatVault,
                            ),
                          ),
                        ],
                      ),
                    ),

                  const Spacer(),

                  // Bottom CTA (or subtle animated bar while DB initializes)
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
                                minHeight: 3.5,
                                backgroundColor: Colors.white.withOpacity(0.10),
                                valueColor: const AlwaysStoppedAnimation<Color>(
                                  AstralithColors.solarYellow,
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
                                backgroundColor: AstralithColors.pureWhite,
                                foregroundColor: AstralithColors.obsidianBg,
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(28),
                                ),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    s.getStarted,
                                    style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  const AstralithIcon(
                                    AwesomeIcon.arrowRight,
                                    size: 20,
                                    color: AstralithColors.obsidianBg,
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

class _WelcomeGlassCard extends StatelessWidget {
  const _WelcomeGlassCard({
    required this.accent,
    required this.label,
    required this.digits,
    required this.amount,
    required this.opacity,
  });

  final Color accent;
  final String label;
  final String digits;
  final String amount;
  final double opacity;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: opacity,
      child: Container(
        width: 248,
        height: 144,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              accent.withOpacity(0.26),
              const Color(0xFF1F1F26),
              const Color(0xFF141418),
            ],
          ),
          border: Border.all(
            color: Colors.white.withOpacity(0.22),
            width: 1,
          ),
          boxShadow: const [
            BoxShadow(
              color: Color(0x55000000),
              blurRadius: 18,
              offset: Offset(0, 10),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: accent,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 7),
                    Text(
                      label,
                      style: const TextStyle(
                        color: AstralithColors.pureWhite,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                Transform.rotate(
                  angle: pi / 2,
                  child: const AstralithIcon(
                    AwesomeIcon.wifi,
                    size: 15,
                    color: Colors.white54,
                  ),
                ),
              ],
            ),
            Text(
              amount,
              style: AstralithTheme.numericStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '••••  ••••  $digits',
                  style: AstralithTheme.numericStyle(
                    fontSize: 11.5,
                    color: Colors.white70,
                  ),
                ),
                const Text(
                  'ASTRALITH',
                  style: TextStyle(
                    color: Colors.white54,
                    fontSize: 9.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.4,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _FeatureChip extends StatelessWidget {
  const _FeatureChip({
    required this.icon,
    required this.label,
  });

  final AwesomeIcon icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFF1B1B20),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withOpacity(0.08)),
      ),
      child: Column(
        children: [
          AstralithIcon(icon, size: 20, color: AstralithColors.solarYellow),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              maxLines: 1,
              softWrap: false,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AstralithColors.pureWhite,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
