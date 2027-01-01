import 'dart:math' as math;
import 'dart:ui';
import 'package:flutter/material.dart';
import '../utils/haptics.dart';

/// Reusable Open UI Motion Toolkit grounded in studied 21ar/open-ui patterns:
/// - [OpenUiShake]: damped horizontal wiggle (Family 1602154056, Wise 1806648599)
/// - [OpenUiRollingText]: per-character vertical rolling odometer (Plasma 1788546003, Circle 1681446578)
/// - [OpenUiAnimatedCheckmark]: path-drawn checkmark with spring settle (CRED 1955483596, 1004097393)
/// - [OpenUiCelebrationBurst]: lightweight radial spark/confetti burst (Waterllama 1554777421, Duolingo 1867704791)
/// - [OpenUiFlipCard3D]: gesture-tracked 3D card flip with specular sheen (Instagram 1155571812, Threads 1681754380)
/// - [OpenUiPrivacyBlur]: smooth blur-to-reveal transition for privacy mode
///
/// Every widget honors [MediaQuery.disableAnimationsOf] (prefers-reduced-motion).

/// Damped horizontal wiggle for validation errors, wrong PIN, or insufficient balance.
class OpenUiShake extends StatefulWidget {
  const OpenUiShake({
    super.key,
    required this.trigger,
    required this.child,
    this.amplitude = 9.0,
    this.duration = const Duration(milliseconds: 420),
  });

  /// Increment this integer to fire a crisp horizontal shake.
  final int trigger;
  final Widget child;
  final double amplitude;
  final Duration duration;

  @override
  State<OpenUiShake> createState() => _OpenUiShakeState();
}

class _OpenUiShakeState extends State<OpenUiShake>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: widget.duration);
  }

  @override
  void didUpdateWidget(covariant OpenUiShake oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.trigger != oldWidget.trigger && widget.trigger > 0) {
      if (!MediaQuery.disableAnimationsOf(context)) {
        _ctrl.forward(from: 0.0);
      }
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (_, child) {
        final t = _ctrl.value;
        final decay = 1.0 - t;
        final dx = math.sin(t * math.pi * 6.0) * widget.amplitude * decay;
        return Transform.translate(offset: Offset(dx, 0), child: child);
      },
      child: widget.child,
    );
  }
}

/// Per-character vertical rolling counter/odometer (Plasma 1788546003 & Wise 1806648599).
/// Digits slide vertically with spring settle while commas/dots shift smoothly in place.
class OpenUiRollingText extends StatelessWidget {
  const OpenUiRollingText({
    super.key,
    required this.text,
    required this.style,
    this.goingUp = true,
    this.duration = const Duration(milliseconds: 300),
  });

  final String text;
  final TextStyle style;
  final bool goingUp;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) {
      return Text(text, style: style, maxLines: 1, softWrap: false);
    }

    final chars = text.split('');
    final dir = goingUp ? 1.0 : -1.0;

    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        for (int i = 0; i < chars.length; i++)
          AnimatedSwitcher(
            duration: duration,
            switchInCurve: Curves.easeOutBack,
            switchOutCurve: Curves.easeInCubic,
            layoutBuilder: (currentChild, previousChildren) => Stack(
              alignment: Alignment.center,
              children: [
                ...previousChildren,
                if (currentChild != null) currentChild,
              ],
            ),
            transitionBuilder: (child, anim) {
              final isIncoming = child.key == ValueKey('${i}_${chars[i]}');
              final offset = Tween<Offset>(
                begin: Offset(0, isIncoming ? 0.45 * dir : -0.45 * dir),
                end: Offset.zero,
              ).animate(anim);
              return ClipRect(
                child: FadeTransition(
                  opacity: anim,
                  child: SlideTransition(position: offset, child: child),
                ),
              );
            },
            child: Text(
              chars[i],
              key: ValueKey('${i}_${chars[i]}'),
              style: style,
              maxLines: 1,
              softWrap: false,
            ),
          ),
      ],
    );
  }
}

/// Self-drawing animated vector checkmark (CRED 1955483596 & 1004097393).
class OpenUiAnimatedCheckmark extends StatefulWidget {
  const OpenUiAnimatedCheckmark({
    super.key,
    this.size = 24,
    this.color = Colors.white,
    this.strokeWidth = 2.6,
    this.duration = const Duration(milliseconds: 380),
  });

  final double size;
  final Color color;
  final double strokeWidth;
  final Duration duration;

  @override
  State<OpenUiAnimatedCheckmark> createState() =>
      _OpenUiAnimatedCheckmarkState();
}

class _OpenUiAnimatedCheckmarkState extends State<OpenUiAnimatedCheckmark>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: widget.duration)
      ..forward();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (_, __) {
        final t = reduced ? 1.0 : Curves.easeOutCubic.transform(_ctrl.value);
        final scale = reduced ? 1.0 : (0.82 + 0.18 * Curves.easeOutBack.transform(_ctrl.value));
        return Transform.scale(
          scale: scale,
          child: CustomPaint(
            size: Size.square(widget.size),
            painter: _CheckmarkPainter(
              progress: t,
              color: widget.color,
              strokeWidth: widget.strokeWidth,
            ),
          ),
        );
      },
    );
  }
}

class _CheckmarkPainter extends CustomPainter {
  const _CheckmarkPainter({
    required this.progress,
    required this.color,
    required this.strokeWidth,
  });

  final double progress;
  final Color color;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final p1 = Offset(size.width * 0.18, size.height * 0.52);
    final p2 = Offset(size.width * 0.42, size.height * 0.76);
    final p3 = Offset(size.width * 0.84, size.height * 0.28);

    final path = Path()..moveTo(p1.dx, p1.dy);
    if (progress <= 0.45) {
      final seg = (progress / 0.45).clamp(0.0, 1.0);
      path.lineTo(
        lerpDouble(p1.dx, p2.dx, seg)!,
        lerpDouble(p1.dy, p2.dy, seg)!,
      );
    } else {
      path.lineTo(p2.dx, p2.dy);
      final seg = ((progress - 0.45) / 0.55).clamp(0.0, 1.0);
      path.lineTo(
        lerpDouble(p2.dx, p3.dx, seg)!,
        lerpDouble(p2.dy, p3.dy, seg)!,
      );
    }
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _CheckmarkPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.color != color;
}

/// Lightweight radial celebration spark & confetti burst (Waterllama 1554777421 & Duolingo 1867704791).
/// Runs once when [trigger] increments and consumes zero frames at rest.
class OpenUiCelebrationBurst extends StatefulWidget {
  const OpenUiCelebrationBurst({
    super.key,
    required this.trigger,
    required this.child,
    this.colors = const [
      Color(0xFFFFD166),
      Color(0xFF2CD38E),
      Color(0xFF5CE1FF),
      Color(0xFFFF6B7A),
      Color(0xFFB96EFF),
    ],
  });

  final int trigger;
  final Widget child;
  final List<Color> colors;

  @override
  State<OpenUiCelebrationBurst> createState() => _OpenUiCelebrationBurstState();
}

class _OpenUiCelebrationBurstState extends State<OpenUiCelebrationBurst>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 950),
    );
  }

  @override
  void didUpdateWidget(covariant OpenUiCelebrationBurst oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.trigger != oldWidget.trigger && widget.trigger > 0) {
      if (!MediaQuery.disableAnimationsOf(context)) {
        _ctrl.forward(from: 0.0);
      }
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        widget.child,
        Positioned.fill(
          child: IgnorePointer(
            child: AnimatedBuilder(
              animation: _ctrl,
              builder: (_, __) {
                if (!_ctrl.isAnimating && _ctrl.value == 0.0) {
                  return const SizedBox.shrink();
                }
                return CustomPaint(
                  painter: _CelebrationBurstPainter(
                    progress: _ctrl.value,
                    colors: widget.colors,
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}

class _CelebrationBurstPainter extends CustomPainter {
  const _CelebrationBurstPainter({
    required this.progress,
    required this.colors,
  });

  final double progress;
  final List<Color> colors;

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0.0 || progress >= 1.0) return;
    final center = Offset(size.width * 0.5, size.height * 0.42);
    final maxR = math.min(size.width, size.height) * 0.62;
    final ease = Curves.easeOutCubic.transform(progress);
    final opacity = (1.0 - Curves.easeInCubic.transform(progress)).clamp(0.0, 1.0);

    const particleCount = 18;
    for (int i = 0; i < particleCount; i++) {
      final angle = (i / particleCount) * math.pi * 2 + (i.isEven ? 0.14 : -0.09);
      final speed = 0.65 + (i % 4) * 0.14;
      final dist = maxR * ease * speed;
      final gravity = 28.0 * progress * progress;
      final pos = Offset(
        center.dx + math.cos(angle) * dist,
        center.dy + math.sin(angle) * dist + gravity,
      );
      final paint = Paint()
        ..color = colors[i % colors.length].withOpacity(opacity);

      canvas.save();
      canvas.translate(pos.dx, pos.dy);
      canvas.rotate(angle + progress * 3.8);
      if (i % 3 == 0) {
        canvas.drawCircle(Offset.zero, 3.2 * (1 - progress * 0.35), paint);
      } else {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(-4.0, -2.0, 8.0, 4.0),
            const Radius.circular(1.5),
          ),
          paint,
        );
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _CelebrationBurstPainter oldDelegate) =>
      oldDelegate.progress != progress;
}

/// Interactive 3D Flip Card with horizontal drag & tap flip (Instagram 1155571812 & Threads 1681754380).
class OpenUiFlipCard3D extends StatefulWidget {
  const OpenUiFlipCard3D({
    super.key,
    required this.front,
    required this.back,
    this.duration = const Duration(milliseconds: 520),
  });

  final Widget front;
  final Widget back;
  final Duration duration;

  @override
  State<OpenUiFlipCard3D> createState() => _OpenUiFlipCard3DState();
}

class _OpenUiFlipCard3DState extends State<OpenUiFlipCard3D>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  bool _isBack = false;
  double _dragDeltaRad = 0.0;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: widget.duration);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _toggleFlip() {
    AstralithHaptics.light();
    _isBack = !_isBack;
    if (_isBack) {
      _ctrl.animateTo(1.0, curve: Curves.easeOutBack);
    } else {
      _ctrl.animateTo(0.0, curve: Curves.easeOutBack);
    }
  }

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    return GestureDetector(
      onTap: _toggleFlip,
      onHorizontalDragUpdate: reduced
          ? null
          : (details) {
              setState(() {
                _dragDeltaRad =
                    (_dragDeltaRad + details.delta.dx * 0.012).clamp(-math.pi, math.pi);
              });
            },
      onHorizontalDragEnd: reduced
          ? null
          : (details) {
              final vel = details.primaryVelocity ?? 0;
              final shouldToggle = _dragDeltaRad.abs() > 0.55 || vel.abs() > 420;
              setState(() => _dragDeltaRad = 0.0);
              if (shouldToggle) {
                _toggleFlip();
              }
            },
      onHorizontalDragCancel: () {
        if (_dragDeltaRad != 0.0) {
          setState(() => _dragDeltaRad = 0.0);
        }
      },
      child: AnimatedBuilder(
        animation: _ctrl,
        builder: (_, __) {
          final baseAngle = _ctrl.value * math.pi;
          final angle = (baseAngle + _dragDeltaRad).clamp(0.0, math.pi);
          final showBack = angle > math.pi / 2;

          if (reduced) {
            return _isBack ? widget.back : widget.front;
          }

          final matrix = Matrix4.identity()
            ..setEntry(3, 2, 0.0014)
            ..rotateY(angle);

          return Transform(
            alignment: Alignment.center,
            transform: matrix,
            child: showBack
                ? Transform(
                    alignment: Alignment.center,
                    transform: Matrix4.identity()..rotateY(math.pi),
                    child: widget.back,
                  )
                : widget.front,
          );
        },
      ),
    );
  }
}

/// Smooth blur-to-reveal privacy wrapper (Plasma 1788546003 & Circle 1681446578).
class OpenUiPrivacyBlur extends StatelessWidget {
  const OpenUiPrivacyBlur({
    super.key,
    required this.blurred,
    required this.child,
    this.sigma = 6.5,
  });

  final bool blurred;
  final Widget child;
  final double sigma;

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(end: blurred ? sigma : 0.0),
      duration: reduced ? Duration.zero : const Duration(milliseconds: 240),
      curve: Curves.easeOutCubic,
      builder: (_, val, c) {
        if (val < 0.15) return c!;
        return ImageFiltered(
          imageFilter: ImageFilter.blur(sigmaX: val, sigmaY: val),
          child: c,
        );
      },
      child: child,
    );
  }
}
