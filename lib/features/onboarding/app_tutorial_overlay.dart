import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../../core/theme/astralith_colors.dart';
import '../../core/utils/haptics.dart';
import '../../core/widgets/astralith_icon.dart';

/// Holds GlobalKeys for live UI controls spotlighted by the interactive walkthrough.
class TutorialTargets {
  final GlobalKey homeQuickActionsKey = GlobalKey(debugLabel: 'tut_quick_act');
  final GlobalKey homeScanKey = GlobalKey(debugLabel: 'tut_scan');
  final GlobalKey homeTransactionsKey = GlobalKey(debugLabel: 'tut_tx_sheet');
  final GlobalKey dockCardsKey = GlobalKey(debugLabel: 'tut_dock_cards');
  final GlobalKey cardsAddKey = GlobalKey(debugLabel: 'tut_cards_add');
  final GlobalKey cardsDeckKey = GlobalKey(debugLabel: 'tut_cards_deck');
  final GlobalKey dockInsightsKey = GlobalKey(debugLabel: 'tut_dock_insights');
  final GlobalKey insightsToolsKey = GlobalKey(debugLabel: 'tut_insights_tools');
  final GlobalKey homeProfileKey = GlobalKey(debugLabel: 'tut_profile');
}

/// Persists whether the user has completed the interactive spotlight walkthrough.
class AppTutorialStorage {
  static const _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(
      encryptedSharedPreferences: true,
      resetOnError: true,
    ),
  );
  static const _key = 'astralith_onboarding_tour_seen_v3';

  static Future<bool> hasSeen() async {
    try {
      final val = await _storage.read(key: _key);
      return val == '1';
    } catch (_) {
      return false;
    }
  }

  static Future<void> markSeen() async {
    try {
      await _storage.write(key: _key, value: '1');
    } catch (_) {
      // Non-fatal
    }
  }
}

enum _SpotlightShape { roundedRect, circle }

class _CoachStep {
  const _CoachStep({
    required this.tabIndex,
    required this.targetKey,
    required this.icon,
    required this.accent,
    required this.areaId,
    required this.areaEn,
    required this.titleId,
    required this.titleEn,
    required this.descId,
    required this.descEn,
    required this.actionHintId,
    required this.actionHintEn,
    this.shape = _SpotlightShape.roundedRect,
    this.padding = const EdgeInsets.all(8),
    this.borderRadius = 20,
    this.maxCutoutHeight,
    this.ensureVerticalVisible = false,
  });

  final int tabIndex; // 0 = Insights, 1 = Home, 2 = Cards
  final GlobalKey targetKey;
  final AwesomeIcon icon;
  final Color accent;
  final String areaId;
  final String areaEn;
  final String titleId;
  final String titleEn;
  final String descId;
  final String descEn;
  final String actionHintId;
  final String actionHintEn;
  final _SpotlightShape shape;
  final EdgeInsets padding;
  final double borderRadius;
  final double? maxCutoutHeight;
  final bool ensureVerticalVisible;
}

/// True Interactive Spotlight Coach-Mark Walkthrough (v2.2.1)
/// Spotlights real live buttons on screen with a crisp cutout, pulsing halo,
/// bouncing pointer cue, and speech-bubble tooltip — users tap the highlighted
/// UI element itself to step through and learn Astralith hands-on.
class AppTutorialOverlay extends StatefulWidget {
  const AppTutorialOverlay({
    super.key,
    required this.languageCode,
    required this.targets,
    required this.onSwitchTab,
    required this.onFinish,
  });

  final String languageCode;
  final TutorialTargets targets;
  final Future<void> Function(int tabIndex) onSwitchTab;
  final VoidCallback onFinish;

  @override
  State<AppTutorialOverlay> createState() => _AppTutorialOverlayState();
}

class _AppTutorialOverlayState extends State<AppTutorialOverlay>
    with TickerProviderStateMixin {
  late final List<_CoachStep> _steps;
  int _stepIndex = 0;
  int _activeTab = 1;
  bool _isTransitioning = false;
  bool _tapFlash = false;

  Rect? _prevRect;
  Rect? _targetRect;

  late final AnimationController _fadeCtrl;
  late final AnimationController _pulseCtrl;
  late final AnimationController _glideCtrl;

  @override
  void initState() {
    super.initState();
    final t = widget.targets;
    _steps = [
      _CoachStep(
        tabIndex: 1,
        targetKey: t.homeQuickActionsKey,
        icon: AwesomeIcon.edit,
        accent: AstralithColors.solarYellow,
        areaId: 'Beranda',
        areaEn: 'Home',
        titleId: 'Catat & Transfer cepat di sini',
        titleEn: 'Record & transfer in seconds',
        descId:
            'Ketuk Catat untuk langsung mencatat pengeluaran atau pemasukan, atau Transfer untuk pindah saldo antar dompet & kontak. Ada kalkulator otomatisnya!',
        descEn:
            'Tap Record to log expenses or income directly, or Transfer to move money between wallets & contacts. Built-in calculator included!',
        actionHintId: 'Ketuk area ini untuk lanjut',
        actionHintEn: 'Tap here to continue',
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        borderRadius: 28,
      ),
      _CoachStep(
        tabIndex: 1,
        targetKey: t.homeScanKey,
        icon: AwesomeIcon.sparkle,
        accent: AstralithColors.solarYellow,
        areaId: 'Astra AI & Scan Struk',
        areaEn: 'Astra AI & Receipt Scan',
        titleId: 'Asisten AI & Scan Struk otomatis',
        titleEn: 'AI Assistant & Auto Receipt Scan',
        descId:
            'Ketuk ikon ini untuk membuka Astra AI: konsultasi keuangan, catat lewat chat, atau foto struk belanja otomatis.',
        descEn:
            'Tap this icon to open Astra AI: ask finance insights, log via chat, or scan shopping receipts in-app.',
        actionHintId: 'Ketuk ikon Astra AI ini',
        actionHintEn: 'Tap this Astra AI icon',
        shape: _SpotlightShape.circle,
        padding: const EdgeInsets.all(8),
        borderRadius: 32,
      ),
      _CoachStep(
        tabIndex: 1,
        targetKey: t.homeTransactionsKey,
        icon: AwesomeIcon.search,
        accent: AstralithColors.skyCyan,
        areaId: 'Riwayat Transaksi',
        areaEn: 'Transactions',
        titleId: 'Tarik & cari riwayat transaksi',
        titleEn: 'Pull up & search transactions',
        descId:
            'Ketuk atau tarik panel putih ini ke atas untuk melihat semua transaksi, memfilter jenisnya, atau mencari nama toko.',
        descEn:
            'Tap or drag this white sheet up to browse all transactions, filter by type, or search any merchant.',
        actionHintId: 'Ketuk panel ini',
        actionHintEn: 'Tap this bar',
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        borderRadius: 24,
      ),
      _CoachStep(
        tabIndex: 1,
        targetKey: t.dockCardsKey,
        icon: AwesomeIcon.cards,
        accent: AstralithColors.skyCyan,
        areaId: 'Navigasi · Kartu',
        areaEn: 'Dock · Cards',
        titleId: 'Coba buka tab Kartu sekarang!',
        titleEn: 'Tap to open Cards tab now!',
        descId:
            'Ketuk ikon Kartu di bawah ini (atau geser layar ke kiri) untuk mengelola semua rekening bank & e-wallet kamu.',
        descEn:
            'Tap this Cards icon below (or swipe left) to manage all your bank accounts and e-wallets.',
        actionHintId: 'Ketuk ikon Kartu!',
        actionHintEn: 'Tap Cards icon!',
        padding: const EdgeInsets.all(6),
        borderRadius: 26,
      ),
      _CoachStep(
        tabIndex: 2,
        targetKey: t.cardsAddKey,
        icon: AwesomeIcon.walletAdd,
        accent: AstralithColors.solarYellow,
        areaId: 'Tambah Dompet',
        areaEn: 'Add Wallet',
        titleId: 'Tambah bank atau e-wallet baru',
        titleEn: 'Add any bank or e-wallet',
        descId:
            'Ketuk + Kartu lalu ketik nama seperti GoPay, BCA, DANA, OVO, atau PayPal — logo & warna kartunya otomatis cocok!',
        descEn:
            'Tap + Add Card and type GoPay, BCA, DANA, or PayPal — official logos and card colors match automatically!',
        actionHintId: 'Ketuk + Kartu',
        actionHintEn: 'Tap + Add Card',
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        borderRadius: 26,
      ),
      _CoachStep(
        tabIndex: 2,
        targetKey: t.cardsDeckKey,
        icon: AwesomeIcon.wallet,
        accent: AstralithColors.skyCyan,
        areaId: 'Dompet Kaca',
        areaEn: 'Glass Wallet',
        titleId: 'Ketuk dompet untuk buka semua kartu',
        titleEn: 'Tap wallet to expand your cards',
        descId:
            'Di sini semua kartumu tersimpan rapi. Ketuk dompet kaca untuk melihat detail kartu, atur batas bulanan, atau bekukan kartu.',
        descEn:
            'All your cards live here. Tap the glass wallet to inspect cards, set monthly spending limits, or freeze a card.',
        actionHintId: 'Ketuk dompet kaca',
        actionHintEn: 'Tap glass wallet',
        padding: const EdgeInsets.all(6),
        borderRadius: 28,
        maxCutoutHeight: 270,
      ),
      _CoachStep(
        tabIndex: 2,
        targetKey: t.dockInsightsKey,
        icon: AwesomeIcon.insights,
        accent: AstralithColors.vibrantGreen,
        areaId: 'Navigasi · Analitik',
        areaEn: 'Dock · Insights',
        titleId: 'Sekarang buka tab Analitik!',
        titleEn: 'Now tap to open Insights!',
        descId:
            'Ketuk ikon Analitik di pojok kiri dock bawah ini untuk melihat grafik pengeluaran & alat keuangan lengkap.',
        descEn:
            'Tap this Insights icon on the left of the bottom dock for spending charts and financial tools.',
        actionHintId: 'Ketuk ikon Analitik!',
        actionHintEn: 'Tap Insights icon!',
        padding: const EdgeInsets.all(6),
        borderRadius: 26,
      ),
      _CoachStep(
        tabIndex: 0,
        targetKey: t.insightsToolsKey,
        icon: AwesomeIcon.sparkle,
        accent: AstralithColors.vibrantGreen,
        areaId: 'Alat Keuangan',
        areaEn: 'Financial Tools',
        titleId: 'Target tabungan, utang & laporan',
        titleEn: 'Goals, debts & financial reports',
        descId:
            'Kelola Target Tabungan dan Utang & Piutang di sini. Scroll ke bawah untuk Tagihan Berulang, grafik kategori, & ekspor CSV/PDF.',
        descEn:
            'Manage Savings Goals and Debts & Loans here. Scroll down for Recurring Bills, category charts, & CSV/PDF export.',
        actionHintId: 'Ketuk kartu alat',
        actionHintEn: 'Tap tools row',
        padding: const EdgeInsets.all(8),
        borderRadius: 22,
        ensureVerticalVisible: true,
      ),
      _CoachStep(
        tabIndex: 1,
        targetKey: t.homeProfileKey,
        icon: AwesomeIcon.shieldTick,
        accent: AstralithColors.mintEmerald,
        areaId: 'Profil & Keamanan',
        areaEn: 'Profile & Security',
        titleId: 'PIN, backup & putar ulang panduan',
        titleEn: 'PIN lock, backup & replay guide',
        descId:
            'Terakhir! Ketuk profil di sini kapan saja untuk aktifkan PIN / Sidik Jari, pengingat harian, Cloud Sync, atau ulangi panduan ini.',
        descEn:
            'Last tip! Tap your profile anytime to enable PIN / Biometrics, daily reminders, Cloud Sync, or replay this walkthrough.',
        actionHintId: 'Ketuk untuk selesai!',
        actionHintEn: 'Tap to finish!',
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        borderRadius: 24,
      ),
    ];

    _fadeCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 260),
    )..forward();

    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1350),
    )..repeat(reverse: true);

    _glideCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 360),
    );

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _activateStep(0, initial: true);
    });
  }

  @override
  void dispose() {
    _fadeCtrl.dispose();
    _pulseCtrl.dispose();
    _glideCtrl.dispose();
    super.dispose();
  }

  Future<void> _activateStep(int index, {bool initial = false}) async {
    if (!mounted || index < 0 || index >= _steps.length) return;
    _isTransitioning = true;
    final step = _steps[index];

    if (initial || step.tabIndex != _activeTab) {
      _activeTab = step.tabIndex;
      await widget.onSwitchTab(step.tabIndex);
      if (!mounted) return;
      // Let PageView settle cleanly before measuring
      await Future<void>.delayed(const Duration(milliseconds: 90));
    }

    if (!mounted) return;

    // Only auto-scroll VERTICAL scrollables (like Insights ListView).
    // NEVER call Scrollable.ensureVisible on horizontal PageView ancestors,
    // which would otherwise shift right-aligned icons (e.g. Scan Struk) off-position!
    if (step.ensureVerticalVisible) {
      final ctx = step.targetKey.currentContext;
      if (ctx != null) {
        final scrollable = Scrollable.maybeOf(ctx);
        final isVertical = scrollable != null &&
            (scrollable.axisDirection == AxisDirection.down ||
                scrollable.axisDirection == AxisDirection.up);
        if (isVertical) {
          try {
            await Scrollable.ensureVisible(
              ctx,
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              alignment: 0.25,
            );
          } catch (_) {
            // Safe fallback
          }
        }
      }
    }

    final measured = await _measureTargetRect(step);
    if (!mounted) return;

    setState(() {
      _prevRect = _targetRect ?? measured;
      _targetRect = measured;
      _stepIndex = index;
      _isTransitioning = false;
    });
    _glideCtrl.forward(from: 0.0);
  }

  Future<Rect> _measureTargetRect(_CoachStep step) async {
    final screen = MediaQuery.sizeOf(context);
    for (int attempt = 0; attempt < 8; attempt++) {
      if (!mounted) break;
      final ctx = step.targetKey.currentContext;
      final renderObj = ctx?.findRenderObject();
      final overlayObj = context.findRenderObject();
      final overlayBox = overlayObj is RenderBox ? overlayObj : null;
      if (renderObj is RenderBox && renderObj.attached && renderObj.hasSize) {
        final offset = renderObj.localToGlobal(
          Offset.zero,
          ancestor: overlayBox,
        );
        final size = renderObj.size;
        if (size.width > 4 && size.height > 4) {
          final clampedH = step.maxCutoutHeight != null
              ? math.min(size.height, step.maxCutoutHeight!)
              : size.height;
          final raw = Rect.fromLTWH(offset.dx, offset.dy, size.width, clampedH);
          // Wait until PageView finishes landing cleanly inside the viewport
          if (raw.left >= -6 && raw.right <= screen.width + 6) {
            return _inflateAndClamp(raw, step.padding, screen);
          }
        }
      }
      await Future<void>.delayed(const Duration(milliseconds: 65));
    }
    // Safe centered fallback
    return Rect.fromCenter(
      center: Offset(screen.width / 2, screen.height * 0.42),
      width: 180,
      height: 64,
    );
  }

  Rect _inflateAndClamp(Rect raw, EdgeInsets pad, Size screen) {
    final left = (raw.left - pad.left).clamp(6.0, screen.width - 24.0);
    final top = (raw.top - pad.top).clamp(6.0, screen.height - 24.0);
    final right = (raw.right + pad.right).clamp(left + 20.0, screen.width - 6.0);
    final bottom =
        (raw.bottom + pad.bottom).clamp(top + 20.0, screen.height - 6.0);
    return Rect.fromLTRB(left, top, right, bottom);
  }

  Future<void> _onSpotlightTapped() async {
    if (_isTransitioning) return;
    AstralithHaptics.medium();
    setState(() => _tapFlash = true);
    await Future<void>.delayed(const Duration(milliseconds: 140));
    if (!mounted) return;
    setState(() => _tapFlash = false);

    if (_stepIndex >= _steps.length - 1) {
      await _finish(returnHome: true);
    } else {
      await _activateStep(_stepIndex + 1);
    }
  }

  Future<void> _goBack() async {
    if (_isTransitioning || _stepIndex <= 0) return;
    AstralithHaptics.light();
    await _activateStep(_stepIndex - 1);
  }

  Future<void> _finish({bool returnHome = true}) async {
    if (_isTransitioning) return;
    _isTransitioning = true;
    AstralithHaptics.success();
    await AppTutorialStorage.markSeen();
    if (returnHome && _activeTab != 1) {
      await widget.onSwitchTab(1);
    }
    if (mounted) {
      await _fadeCtrl.reverse();
      widget.onFinish();
    }
  }

  @override
  Widget build(BuildContext context) {
    final isId = widget.languageCode == 'id';
    final step = _steps[_stepIndex];
    final isLast = _stepIndex == _steps.length - 1;
    final screen = MediaQuery.sizeOf(context);
    final safePad = MediaQuery.paddingOf(context);

    final fallbackRect = Rect.fromCenter(
      center: Offset(screen.width / 2, screen.height * 0.42),
      width: 160,
      height: 56,
    );

    return FadeTransition(
      opacity: CurvedAnimation(parent: _fadeCtrl, curve: Curves.easeOutCubic),
      child: Material(
        color: Colors.transparent,
        child: AnimatedBuilder(
          animation: Listenable.merge([_glideCtrl, _pulseCtrl]),
          builder: (context, _) {
            final t = Curves.easeOutCubic.transform(_glideCtrl.value);
            final activeRect = Rect.lerp(
                  _prevRect ?? _targetRect ?? fallbackRect,
                  _targetRect ?? fallbackRect,
                  t,
                ) ??
                fallbackRect;
            final pulse = Curves.easeInOutSine.transform(_pulseCtrl.value);

            final showTooltipBelow = activeRect.center.dy < screen.height * 0.46;
            final tooltipHorizontalPad = screen.width < 360 ? 14.0 : 18.0;
            final tooltipMaxWidth =
                math.min(410.0, screen.width - tooltipHorizontalPad * 2);
            final tooltipLeft = ((screen.width - tooltipMaxWidth) / 2).clamp(
              tooltipHorizontalPad,
              screen.width - tooltipMaxWidth - tooltipHorizontalPad,
            );
            final arrowX = (activeRect.center.dx - tooltipLeft)
                .clamp(28.0, tooltipMaxWidth - 28.0);

            // Place the bouncing "Ketuk di sini" badge on the roomy side of the cutout
            // so it NEVER collides with the status bar, bottom nav, or tooltip bubble.
            final bool showBadge = activeRect.height < screen.height * 0.55;
            final bool badgeInsideGap = showTooltipBelow
                ? (activeRect.top - safePad.top < 42)
                : ((screen.height - safePad.bottom) - activeRect.bottom < 42);
            final double gapOffset = (showBadge && badgeInsideGap) ? 44.0 : 18.0;

            final double minBubbleTop = safePad.top + 16;
            final double maxBubbleTop =
                math.max(minBubbleTop, screen.height - safePad.bottom - 240);
            final double? bubbleTop = showTooltipBelow
                ? (activeRect.bottom + gapOffset)
                    .clamp(minBubbleTop, maxBubbleTop)
                : null;
            final double minBubbleBottom = safePad.bottom + 16;
            final double maxBubbleBottom =
                math.max(minBubbleBottom, screen.height - safePad.top - 240);
            final double? bubbleBottom = !showTooltipBelow
                ? (screen.height - activeRect.top + gapOffset)
                    .clamp(minBubbleBottom, maxBubbleBottom)
                : null;

            final bool badgeAboveCutout = showTooltipBelow
                ? !badgeInsideGap
                : badgeInsideGap;
            final double minBadgeTop = safePad.top + 6;
            final double maxBadgeTop =
                math.max(minBadgeTop, screen.height - safePad.bottom - 34);
            final double badgeTop = badgeAboveCutout
                ? (activeRect.top - 34 - (pulse * 4))
                    .clamp(minBadgeTop, maxBadgeTop)
                : (activeRect.bottom + 8 + (pulse * 4))
                    .clamp(minBadgeTop, maxBadgeTop);

            return Stack(
              children: [
                // 1. Crisp Full-Screen Dark Scrim with Live Spotlight Cutout + Pulsing Ring
                Positioned.fill(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () {
                      // Subtle haptic nudge toward the illuminated control
                      AstralithHaptics.light();
                    },
                    child: CustomPaint(
                      painter: _SpotlightScrimPainter(
                        cutout: activeRect,
                        shape: step.shape,
                        borderRadius: step.borderRadius,
                        accent: _tapFlash
                            ? AstralithColors.vibrantGreen
                            : step.accent,
                        pulse: pulse,
                        flash: _tapFlash,
                      ),
                    ),
                  ),
                ),

                // 2. Interactive Tap Target directly over the Illuminated Control
                Positioned.fromRect(
                  rect: activeRect.inflate(6),
                  child: GestureDetector(
                    behavior: HitTestBehavior.translucent,
                    onTap: _onSpotlightTapped,
                    child: const SizedBox.expand(),
                  ),
                ),

                // 3. Animated Bouncing "Ketuk di sini" Micro-Badge tucked beside the cutout
                if (showBadge)
                  Positioned(
                    left: (activeRect.center.dx - 86)
                        .clamp(12.0, screen.width - 184.0),
                    top: badgeTop,
                    child: IgnorePointer(
                      child: Container(
                        constraints: const BoxConstraints(maxWidth: 172),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: step.accent,
                          borderRadius: BorderRadius.circular(14),
                          boxShadow: [
                            BoxShadow(
                              color: step.accent.withOpacity(0.45),
                              blurRadius: 14,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            AstralithIcon(
                              badgeAboveCutout
                                  ? AwesomeIcon.arrowDown
                                  : AwesomeIcon.arrowUp,
                              size: 12,
                              color: AstralithColors.obsidianBg,
                            ),
                            const SizedBox(width: 5),
                            Flexible(
                              child: Text(
                                isId ? step.actionHintId : step.actionHintEn,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: AstralithColors.obsidianBg,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                // 4. Floating Smoked-Glass Speech-Bubble Tooltip pointing straight at the spotlight
                Positioned(
                  left: tooltipLeft,
                  width: tooltipMaxWidth,
                  top: bubbleTop,
                  bottom: bubbleBottom,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (showTooltipBelow)
                        _SpeechPointer(
                          pointingUp: true,
                          offsetX: arrowX,
                          color: step.accent.withOpacity(0.65),
                          fillColor: const Color(0xFF191922),
                        ),
                      _TooltipBubbleCard(
                        step: step,
                        stepIndex: _stepIndex,
                        totalSteps: _steps.length,
                        isId: isId,
                        isLast: isLast,
                        compact: screen.width < 360,
                        onSkip: () => _finish(returnHome: true),
                        onBack: _stepIndex > 0 ? _goBack : null,
                        onNext: _onSpotlightTapped,
                      ),
                      if (!showTooltipBelow)
                        _SpeechPointer(
                          pointingUp: false,
                          offsetX: arrowX,
                          color: step.accent.withOpacity(0.65),
                          fillColor: const Color(0xFF121218),
                        ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _SpotlightScrimPainter extends CustomPainter {
  _SpotlightScrimPainter({
    required this.cutout,
    required this.shape,
    required this.borderRadius,
    required this.accent,
    required this.pulse,
    required this.flash,
  });

  final Rect cutout;
  final _SpotlightShape shape;
  final double borderRadius;
  final Color accent;
  final double pulse;
  final bool flash;

  Path _cutoutPath(Rect rect, double radius) {
    if (shape == _SpotlightShape.circle) {
      final diameter = math.max(rect.width, rect.height);
      final circleRect = Rect.fromCenter(
        center: rect.center,
        width: diameter,
        height: diameter,
      );
      return Path()..addOval(circleRect);
    }
    return Path()
      ..addRRect(
        RRect.fromRectAndRadius(rect, Radius.circular(radius)),
      );
  }

  @override
  void paint(Canvas canvas, Size size) {
    final fullScreen = Path()..addRect(Offset.zero & size);
    final hole = _cutoutPath(cutout, borderRadius);
    final scrimPath = Path.combine(PathOperation.difference, fullScreen, hole);

    // Dark luxury scrim keeping the spotlighted UI 100% crisp and bright
    canvas.drawPath(
      scrimPath,
      Paint()..color = const Color(0xC606060A),
    );

    // Outer breathing halo ring
    final haloInflate = 4.0 + (pulse * 9.0);
    final haloPath = _cutoutPath(
      cutout.inflate(haloInflate),
      borderRadius + haloInflate,
    );
    canvas.drawPath(
      haloPath,
      Paint()
        ..color = accent.withOpacity(flash ? 0.55 : (0.34 - pulse * 0.22))
        ..style = PaintingStyle.stroke
        ..strokeWidth = flash ? 4.0 : 2.5,
    );

    // Crisp inner spotlight border
    canvas.drawPath(
      hole,
      Paint()
        ..color = accent.withOpacity(flash ? 1.0 : 0.92)
        ..style = PaintingStyle.stroke
        ..strokeWidth = flash ? 3.2 : 2.1,
    );
  }

  @override
  bool shouldRepaint(covariant _SpotlightScrimPainter oldDelegate) {
    return oldDelegate.cutout != cutout ||
        oldDelegate.pulse != pulse ||
        oldDelegate.accent != accent ||
        oldDelegate.shape != shape ||
        oldDelegate.flash != flash;
  }
}

class _SpeechPointer extends StatelessWidget {
  const _SpeechPointer({
    required this.pointingUp,
    required this.offsetX,
    required this.color,
    required this.fillColor,
  });

  final bool pointingUp;
  final double offsetX;
  final Color color;
  final Color fillColor;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 11,
      child: CustomPaint(
        painter: _PointerTrianglePainter(
          pointingUp: pointingUp,
          offsetX: offsetX,
          strokeColor: color,
          fillColor: fillColor,
        ),
      ),
    );
  }
}

class _PointerTrianglePainter extends CustomPainter {
  _PointerTrianglePainter({
    required this.pointingUp,
    required this.offsetX,
    required this.strokeColor,
    required this.fillColor,
  });

  final bool pointingUp;
  final double offsetX;
  final Color strokeColor;
  final Color fillColor;

  @override
  void paint(Canvas canvas, Size size) {
    const halfW = 10.0;
    final path = Path();
    if (pointingUp) {
      path.moveTo(offsetX - halfW, size.height);
      path.lineTo(offsetX, 0);
      path.lineTo(offsetX + halfW, size.height);
    } else {
      path.moveTo(offsetX - halfW, 0);
      path.lineTo(offsetX, size.height);
      path.lineTo(offsetX + halfW, 0);
    }
    path.close();

    canvas.drawPath(path, Paint()..color = fillColor);

    final edgePath = Path();
    if (pointingUp) {
      edgePath.moveTo(offsetX - halfW, size.height);
      edgePath.lineTo(offsetX, 0);
      edgePath.lineTo(offsetX + halfW, size.height);
    } else {
      edgePath.moveTo(offsetX - halfW, 0);
      edgePath.lineTo(offsetX, size.height);
      edgePath.lineTo(offsetX + halfW, 0);
    }
    canvas.drawPath(
      edgePath,
      Paint()
        ..color = strokeColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );
  }

  @override
  bool shouldRepaint(covariant _PointerTrianglePainter oldDelegate) {
    return oldDelegate.offsetX != offsetX ||
        oldDelegate.pointingUp != pointingUp ||
        oldDelegate.strokeColor != strokeColor;
  }
}

class _TooltipBubbleCard extends StatelessWidget {
  const _TooltipBubbleCard({
    required this.step,
    required this.stepIndex,
    required this.totalSteps,
    required this.isId,
    required this.isLast,
    required this.compact,
    required this.onSkip,
    required this.onBack,
    required this.onNext,
  });

  final _CoachStep step;
  final int stepIndex;
  final int totalSteps;
  final bool isId;
  final bool isLast;
  final bool compact;
  final VoidCallback onSkip;
  final VoidCallback? onBack;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final progress = (stepIndex + 1) / totalSteps;

    return Container(
      padding: const EdgeInsets.all(1.1),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            step.accent.withOpacity(0.65),
            Colors.white.withOpacity(0.14),
            Colors.white.withOpacity(0.05),
          ],
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.75),
            blurRadius: 34,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      child: Container(
        padding: EdgeInsets.all(compact ? 14 : 16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(23),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color.alphaBlend(
                step.accent.withOpacity(0.10),
                const Color(0xFF191922),
              ),
              const Color(0xFF111117),
            ],
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Header Row: Step counter + area pill + Skip
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: step.accent.withOpacity(0.16),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: step.accent.withOpacity(0.32),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AstralithIcon(
                        step.icon,
                        size: 13,
                        color: step.accent,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        '${stepIndex + 1}/$totalSteps · ${isId ? step.areaId : step.areaEn}',
                        style: TextStyle(
                          color: step.accent,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
                const Spacer(),
                if (!isLast)
                  TextButton(
                    onPressed: onSkip,
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: Text(
                      isId ? 'Lewati' : 'Skip',
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.58),
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
              ],
            ),

            const SizedBox(height: 10),

            // Animated Step Title & Actionable Instruction
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              child: Column(
                key: ValueKey(stepIndex),
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isId ? step.titleId : step.titleEn,
                    style: TextStyle(
                      color: AstralithColors.pureWhite,
                      fontSize: compact ? 15.5 : 16.5,
                      fontWeight: FontWeight.w800,
                      height: 1.2,
                      letterSpacing: -0.3,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    isId ? step.descId : step.descEn,
                    style: TextStyle(
                      color: Colors.white.withOpacity(0.76),
                      fontSize: compact ? 12.4 : 13,
                      height: 1.45,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 12),

            // Thin Animated Progress Bar
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: Container(
                height: 3.5,
                color: Colors.white.withOpacity(0.10),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: AnimatedFractionallySizedBox(
                    duration: const Duration(milliseconds: 260),
                    curve: Curves.easeOutCubic,
                    widthFactor: progress,
                    child: Container(
                      decoration: BoxDecoration(
                        color: step.accent,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                ),
              ),
            ),

            const SizedBox(height: 12),

            // Compact Controls Row: Back + Next/Done
            Row(
              children: [
                if (onBack != null) ...[
                  OutlinedButton(
                    onPressed: onBack,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AstralithColors.pureWhite,
                      side: BorderSide(
                        color: Colors.white.withOpacity(0.16),
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 9,
                      ),
                      minimumSize: Size.zero,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(13),
                      ),
                    ),
                    child: const AstralithIcon(
                      AwesomeIcon.arrowLeft,
                      size: 16,
                      color: AstralithColors.pureWhite,
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                Expanded(
                  child: ElevatedButton(
                    onPressed: onNext,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AstralithColors.pureWhite,
                      foregroundColor: AstralithColors.obsidianBg,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      minimumSize: Size.zero,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(13),
                      ),
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            isLast
                                ? (isId ? 'Selesai & Mulai' : 'Done & Start')
                                : (isId ? 'Lanjut' : 'Next'),
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 13.2,
                            ),
                          ),
                          const SizedBox(width: 6),
                          AstralithIcon(
                            isLast
                                ? AwesomeIcon.tickCircle
                                : AwesomeIcon.arrowRight,
                            size: 15,
                            color: AstralithColors.obsidianBg,
                          ),
                        ],
                      ),
                    ),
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
