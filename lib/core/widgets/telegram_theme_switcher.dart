import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import '../theme/astralith_colors.dart';
import '../utils/haptics.dart';
import 'spring_pressable.dart';

/// Root wrapper providing Telegram's iconic 60/120 FPS circular wave theme transition:
/// - Light -> Dark: new Dark theme expands outward as a circle from the tap origin.
/// - Dark -> Light: old Dark theme contracts inward back into the tap origin,
///   revealing the Light theme smoothly from the edges inward.
///
/// Performance architecture:
/// - Paired with `MaterialApp(themeAnimationDuration: Duration.zero)` so the new theme
///   commits in 1 frame with zero 200ms background AnimatedTheme rebuild storm.
/// - Captures a lightweight GPU snapshot (`pixelRatio <= 1.25`) so capture finishes in <8ms.
/// - Uses hardware-accelerated `ClipPath` over a cached `RawImage` texture.
/// - Honors [MediaQuery.disableAnimationsOf] and immediately disposes GPU textures.
class TelegramThemeSwitcherScope extends StatefulWidget {
  const TelegramThemeSwitcherScope({
    super.key,
    required this.child,
  });

  final Widget child;

  static TelegramThemeSwitcherScopeState? maybeOf(BuildContext context) {
    return context.findAncestorStateOfType<TelegramThemeSwitcherScopeState>();
  }

  @override
  State<TelegramThemeSwitcherScope> createState() =>
      TelegramThemeSwitcherScopeState();
}

class TelegramThemeSwitcherScopeState extends State<TelegramThemeSwitcherScope>
    with SingleTickerProviderStateMixin {
  final GlobalKey _boundaryKey = GlobalKey();
  late final AnimationController _ctrl;

  ui.Image? _snapshot;
  Offset _origin = Offset.zero;
  bool _toDark = true;
  bool _animating = false;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 450),
    )..addStatusListener((status) {
        if (status == AnimationStatus.completed ||
            status == AnimationStatus.dismissed) {
          _clearSnapshot();
        }
      });
  }

  void _clearSnapshot() {
    final old = _snapshot;
    if (mounted) {
      setState(() {
        _snapshot = null;
        _animating = false;
      });
    } else {
      _snapshot = null;
      _animating = false;
    }
    old?.dispose();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    _snapshot?.dispose();
    _snapshot = null;
    super.dispose();
  }

  /// Captures the current screen frame, switches theme immediately underneath,
  /// and sweeps the circular reveal from/into [originGlobal].
  Future<void> toggleTheme({
    required Offset originGlobal,
    required bool toDark,
    required Future<void> Function() applyTheme,
  }) async {
    if (_animating) return;

    if (MediaQuery.disableAnimationsOf(context)) {
      await applyTheme();
      return;
    }

    _animating = true;
    ui.Image? captured;
    Offset localOrigin = originGlobal;
    try {
      final renderObj = _boundaryKey.currentContext?.findRenderObject();
      if (renderObj is RenderRepaintBoundary) {
        // Low-latency capture (~1.25x) avoids GPU stall while staying razor-sharp in motion
        final dpr = View.of(context).devicePixelRatio.clamp(1.0, 1.25);
        captured = await renderObj.toImage(pixelRatio: dpr);
        localOrigin = renderObj.globalToLocal(originGlobal);
      }
    } catch (_) {
      captured = null;
    }

    if (captured == null || !mounted) {
      captured?.dispose();
      _animating = false;
      await applyTheme();
      return;
    }

    _snapshot?.dispose();
    setState(() {
      _snapshot = captured;
      _origin = localOrigin;
      _toDark = toDark;
    });

    // Apply theme immediately (state flips synchronously, persistence runs in background)
    await applyTheme();
    if (!mounted) {
      _clearSnapshot();
      return;
    }

    // Start the hardware ClipPath sweep on the exact next rendered frame
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _snapshot == null) return;
      _ctrl.forward(from: 0.0);
    });
  }

  @override
  Widget build(BuildContext context) {
    final img = _snapshot;
    return Stack(
      fit: StackFit.expand,
      children: [
        RepaintBoundary(
          key: _boundaryKey,
          child: widget.child,
        ),
        if (img != null)
          Positioned.fill(
            child: IgnorePointer(
              child: RepaintBoundary(
                child: AnimatedBuilder(
                  animation: _ctrl,
                  builder: (_, child) {
                    final t = Curves.easeInOutCubic.transform(_ctrl.value);
                    return ClipPath(
                      clipBehavior: Clip.antiAlias,
                      clipper: _TelegramCircleClipper(
                        origin: _origin,
                        progress: t,
                        toDark: _toDark,
                      ),
                      child: child,
                    );
                  },
                  child: RawImage(
                    image: img,
                    fit: BoxFit.fill,
                    filterQuality: FilterQuality.low,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _TelegramCircleClipper extends CustomClipper<Path> {
  const _TelegramCircleClipper({
    required this.origin,
    required this.progress,
    required this.toDark,
  });

  final Offset origin;
  final double progress;
  final bool toDark;

  @override
  Path getClip(Size size) {
    final dx = math.max(origin.dx, size.width - origin.dx);
    final dy = math.max(origin.dy, size.height - origin.dy);
    final maxR = math.sqrt(dx * dx + dy * dy) + 16.0;

    if (toDark) {
      // Light -> Dark: expanding circular hole through old Light snapshot
      // so the new Dark screen blooms outward from the Moon button.
      final holeRadius = (progress * maxR).clamp(0.0, maxR);
      return Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(Offset.zero & size)
        ..addOval(Rect.fromCircle(center: origin, radius: holeRadius));
    }

    // Dark -> Light (exact Telegram reverse): shrink old Dark snapshot
    // back into a contracting circle centered on the Sun button.
    final keepRadius = ((1.0 - progress) * maxR).clamp(0.0, maxR);
    return Path()
      ..addOval(Rect.fromCircle(center: origin, radius: keepRadius));
  }

  @override
  bool shouldReclip(covariant _TelegramCircleClipper oldClipper) =>
      oldClipper.progress != progress ||
      oldClipper.origin != origin ||
      oldClipper.toDark != toDark;
}

/// Tactile circular Sun <-> Moon morphing button (Telegram & Blinkit 1121011513 style).
/// Computes its exact global center on tap and triggers [TelegramThemeSwitcherScope].
class TelegramThemeToggleButton extends StatefulWidget {
  const TelegramThemeToggleButton({
    super.key,
    required this.isDark,
    required this.onToggleTheme,
    this.tooltip,
    this.size = 40.0,
  });

  final bool isDark;
  final Future<void> Function(ThemeMode nextMode) onToggleTheme;
  final String? tooltip;
  final double size;

  @override
  State<TelegramThemeToggleButton> createState() =>
      _TelegramThemeToggleButtonState();
}

class _TelegramThemeToggleButtonState extends State<TelegramThemeToggleButton>
    with SingleTickerProviderStateMixin {
  final GlobalKey _btnKey = GlobalKey();
  late final AnimationController _morphCtrl;

  @override
  void initState() {
    super.initState();
    _morphCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
      value: widget.isDark ? 1.0 : 0.0,
    );
  }

  @override
  void didUpdateWidget(covariant TelegramThemeToggleButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isDark != widget.isDark) {
      if (MediaQuery.disableAnimationsOf(context)) {
        _morphCtrl.value = widget.isDark ? 1.0 : 0.0;
      } else if (widget.isDark) {
        _morphCtrl.animateTo(1.0, curve: Curves.easeInOutCubic);
      } else {
        _morphCtrl.animateTo(0.0, curve: Curves.easeInOutCubic);
      }
    }
  }

  @override
  void dispose() {
    _morphCtrl.dispose();
    super.dispose();
  }

  Future<void> _handleTap() async {
    AstralithHaptics.light();
    final nextMode = widget.isDark ? ThemeMode.light : ThemeMode.dark;
    final toDark = nextMode == ThemeMode.dark;

    Offset origin = Offset.zero;
    final box = _btnKey.currentContext?.findRenderObject() as RenderBox?;
    if (box != null && box.hasSize) {
      origin = box.localToGlobal(box.size.center(Offset.zero));
    }

    final scope = TelegramThemeSwitcherScope.maybeOf(context);
    if (scope != null && box != null) {
      await scope.toggleTheme(
        originGlobal: origin,
        toDark: toDark,
        applyTheme: () => widget.onToggleTheme(nextMode),
      );
    } else {
      await widget.onToggleTheme(nextMode);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = AstralithPalette.of(context);
    return Tooltip(
      message: widget.tooltip ??
          (widget.isDark ? 'Switch to Light Mode' : 'Switch to Dark Mode'),
      child: SpringPressable(
        pressedScale: 0.88,
        onTap: _handleTap,
        child: Container(
          key: _btnKey,
          width: widget.size,
          height: widget.size,
          decoration: BoxDecoration(
            color: p.surface,
            shape: BoxShape.circle,
            border: Border.all(color: p.border),
            boxShadow: p.cardShadow,
          ),
          alignment: Alignment.center,
          child: AnimatedBuilder(
            animation: _morphCtrl,
            builder: (_, __) => CustomPaint(
              size: const Size.square(21),
              painter: _SunMoonMorphPainter(
                t: _morphCtrl.value.clamp(0.0, 1.0),
                sunColor: const Color(0xFFF59E0B),
                moonColor: AstralithColors.solarYellow,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Custom-painted Sun <-> Crescent Moon morph with rotating rays & twinkling stars.
class _SunMoonMorphPainter extends CustomPainter {
  const _SunMoonMorphPainter({
    required this.t,
    required this.sunColor,
    required this.moonColor,
  });

  /// 0.0 = Sun (Light), 1.0 = Crescent Moon + Stars (Dark)
  final double t;
  final Color sunColor;
  final Color moonColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final color = Color.lerp(sunColor, moonColor, t)!;
    final fillPaint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    // 1. Sun Rays (retract and fade out as t -> 0.55)
    final rayProgress = (1.0 - (t * 1.85)).clamp(0.0, 1.0);
    if (rayProgress > 0.01) {
      final rayPaint = Paint()
        ..color = color.withOpacity(rayProgress)
        ..strokeWidth = 1.75
        ..strokeCap = StrokeCap.round;
      final baseAngle = t * math.pi * 0.45;
      const rayCount = 8;
      final innerR = size.width * (0.31 + (1 - rayProgress) * 0.04);
      final outerR = innerR + size.width * 0.14 * rayProgress;
      for (int i = 0; i < rayCount; i++) {
        final a = baseAngle + (i * math.pi * 2 / rayCount);
        canvas.drawLine(
          Offset(
            center.dx + math.cos(a) * innerR,
            center.dy + math.sin(a) * innerR,
          ),
          Offset(
            center.dx + math.cos(a) * outerR,
            center.dy + math.sin(a) * outerR,
          ),
          rayPaint,
        );
      }
    }

    // 2. Central Disc -> Crescent Moon via saveLayer + BlendMode.clear
    final discRadius = size.width * ui.lerpDouble(0.22, 0.34, t)!;
    canvas.saveLayer(Offset.zero & size, Paint());
    canvas.translate(center.dx, center.dy);
    canvas.rotate(t * -0.55);
    canvas.drawCircle(Offset.zero, discRadius, fillPaint);

    if (t > 0.05) {
      final cutProgress = Curves.easeOutCubic.transform(t);
      final cutOffset = Offset(
        ui.lerpDouble(discRadius * 2.1, discRadius * 0.62, cutProgress)!,
        ui.lerpDouble(-discRadius * 1.6, -discRadius * 0.48, cutProgress)!,
      );
      final cutRadius = discRadius * ui.lerpDouble(0.45, 0.86, cutProgress)!;
      canvas.drawCircle(
        cutOffset,
        cutRadius,
        Paint()..blendMode = BlendMode.clear,
      );
    }
    canvas.restore();

    // 3. Delicate twinkling stars popping in for Dark Mode (t > 0.55)
    final starProgress = ((t - 0.52) / 0.48).clamp(0.0, 1.0);
    if (starProgress > 0.01) {
      final starPaint = Paint()
        ..color = moonColor.withOpacity(0.92 * starProgress)
        ..style = PaintingStyle.fill;
      _drawStar(
        canvas,
        Offset(size.width * 0.78, size.height * 0.24),
        2.1 * starProgress,
        starPaint,
      );
      _drawStar(
        canvas,
        Offset(size.width * 0.84, size.height * 0.46),
        1.25 * starProgress,
        starPaint,
      );
    }
  }

  void _drawStar(Canvas canvas, Offset c, double r, Paint paint) {
    final path = Path()
      ..moveTo(c.dx, c.dy - r)
      ..quadraticBezierTo(c.dx, c.dy, c.dx + r, c.dy)
      ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy + r)
      ..quadraticBezierTo(c.dx, c.dy, c.dx - r, c.dy)
      ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy - r)
      ..close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _SunMoonMorphPainter old) =>
      old.t != t || old.sunColor != sunColor || old.moonColor != moonColor;
}
