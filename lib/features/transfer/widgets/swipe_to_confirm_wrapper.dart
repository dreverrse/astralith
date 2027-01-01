import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import '../../../core/theme/astralith_colors.dart';
import '../../../core/utils/haptics.dart';
import '../../../core/widgets/astralith_icon.dart';
import '../../../core/widgets/open_ui_motion.dart';

/// Physics-based Swipe-Right-to-Confirm wrapper for the white calculator sheet (PRD 5.4.6 & 6).
/// - Tracks horizontal drag rightward when enabled.
/// - Crossing 60% threshold turns nominal green and triggers radial confirmation callback.
/// - Releasing below 60% executes a SpringSimulation bounce-back to 0.
class SwipeToConfirmSheet extends StatefulWidget {
  const SwipeToConfirmSheet({
    super.key,
    required this.enabled,
    required this.onProgressChanged,
    required this.onConfirmed,
    required this.child,
  });

  final bool enabled;
  final ValueChanged<double> onProgressChanged;
  final VoidCallback onConfirmed;
  final Widget child;

  @override
  State<SwipeToConfirmSheet> createState() => _SwipeToConfirmSheetState();
}

class _SwipeToConfirmSheetState extends State<SwipeToConfirmSheet>
    with SingleTickerProviderStateMixin {
  late final AnimationController _springController;
  double _dragOffset = 0.0;
  bool _crossedThreshold = false;
  bool _confirmed = false;

  static const double _confirmThreshold = 0.60;

  @override
  void initState() {
    super.initState();
    _springController = AnimationController.unbounded(vsync: this)
      ..addListener(() {
        setState(() {
          _dragOffset = _springController.value;
        });
        final width = context.size?.width ?? 360;
        widget.onProgressChanged((_dragOffset / (width * 0.55)).clamp(0.0, 1.0));
      });
  }

  @override
  void dispose() {
    _springController.dispose();
    super.dispose();
  }

  void _springBack() {
    const spring = SpringDescription(mass: 1.0, stiffness: 320.0, damping: 24.0);
    final simulation = SpringSimulation(spring, _dragOffset, 0.0, 0.0);
    _springController.animateWith(simulation);
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final maxDrag = screenWidth * 0.55;
    final progress = (_dragOffset / maxDrag).clamp(0.0, 1.0);

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onHorizontalDragStart: (_) {
        if (!widget.enabled || _confirmed) return;
        _springController.stop();
      },
      onHorizontalDragUpdate: (details) {
        if (!widget.enabled || _confirmed) return;
        final next = (_dragOffset + details.delta.dx).clamp(0.0, maxDrag * 1.15);
        final nextProgress = (next / maxDrag).clamp(0.0, 1.0);

        if (nextProgress >= _confirmThreshold && !_crossedThreshold) {
          _crossedThreshold = true;
          AstralithHaptics.medium();
        } else if (nextProgress < _confirmThreshold && _crossedThreshold) {
          _crossedThreshold = false;
        }

        setState(() => _dragOffset = next);
        widget.onProgressChanged(nextProgress);
      },
      onHorizontalDragEnd: (_) {
        if (!widget.enabled || _confirmed) return;
        final currentProgress = (_dragOffset / maxDrag).clamp(0.0, 1.0);
        if (currentProgress >= _confirmThreshold) {
          _confirmed = true;
          AstralithHaptics.success();
          widget.onConfirmed();
        } else {
          _crossedThreshold = false;
          _springBack();
        }
      },
      onHorizontalDragCancel: () {
        if (!_confirmed) {
          _crossedThreshold = false;
          _springBack();
        }
      },
      child: Stack(
        children: [
          // Luminous CRED-inspired (1955483596) green backdrop revealed as user drags right
          Positioned.fill(
            child: IgnorePointer(
              child: AnimatedOpacity(
                duration: const Duration(milliseconds: 120),
                opacity: progress > 0.02 ? min(1.0, progress * 1.35) : 0.0,
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.centerLeft,
                      end: Alignment.centerRight,
                      colors: [
                        AstralithColors.vibrantGreen,
                        progress >= _confirmThreshold
                            ? const Color(0xFF14C97A)
                            : AstralithColors.vibrantGreen.withOpacity(0.82),
                      ],
                    ),
                    borderRadius:
                        const BorderRadius.vertical(top: Radius.circular(30)),
                  ),
                  alignment: Alignment.centerLeft,
                  padding: const EdgeInsets.only(left: 28),
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 200),
                    child: progress >= _confirmThreshold
                        ? Container(
                            key: const ValueKey('swipe_ok'),
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.22),
                              shape: BoxShape.circle,
                            ),
                            alignment: Alignment.center,
                            child: const OpenUiAnimatedCheckmark(
                              size: 26,
                              color: AstralithColors.pureWhite,
                              strokeWidth: 3.0,
                            ),
                          )
                        : const AstralithIcon(
                            AwesomeIcon.arrowRight,
                            key: ValueKey('swipe_arrow'),
                            color: AstralithColors.pureWhite,
                            size: 36,
                          ),
                  ),
                ),
              ),
            ),
          ),

          // Sliding White Calculator Sheet
          Transform.translate(
            offset: Offset(_dragOffset, 0),
            child: widget.child,
          ),
        ],
      ),
    );
  }
}

/// Radial Circular Expansion PageRoute into Transaction Success Screen (PRD 5.4.6)
class RadialRevealPageRoute<T> extends PageRouteBuilder<T> {
  RadialRevealPageRoute({
    required WidgetBuilder builder,
    this.centerAlignment = Alignment.center,
  }) : super(
          transitionDuration: const Duration(milliseconds: 520),
          reverseTransitionDuration: const Duration(milliseconds: 280),
          pageBuilder: (context, animation, secondaryAnimation) =>
              builder(context),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            final curved = CurvedAnimation(
              parent: animation,
              curve: Curves.easeOutExpo,
            );
            return AnimatedBuilder(
              animation: curved,
              builder: (context, _) {
                return ClipPath(
                  clipper: _RadialRevealClipper(
                    fraction: curved.value,
                    alignment: centerAlignment,
                  ),
                  child: child,
                );
              },
            );
          },
        );

  final Alignment centerAlignment;
}

class _RadialRevealClipper extends CustomClipper<Path> {
  const _RadialRevealClipper({
    required this.fraction,
    required this.alignment,
  });

  final double fraction;
  final Alignment alignment;

  @override
  Path getClip(Size size) {
    final center = alignment.alongSize(size);
    final maxRadius = sqrt(size.width * size.width + size.height * size.height);
    final radius = maxRadius * fraction;
    return Path()..addOval(Rect.fromCircle(center: center, radius: radius));
  }

  @override
  bool shouldReclip(covariant _RadialRevealClipper oldClipper) {
    return oldClipper.fraction != fraction;
  }
}
