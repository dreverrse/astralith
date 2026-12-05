import 'dart:math';
import 'package:flutter/material.dart';
import '../../../core/theme/astralith_colors.dart';
import '../../../core/theme/astralith_theme.dart';
import '../../../core/utils/currency_formatter.dart';

class DonutSegment {
  const DonutSegment({
    required this.label,
    required this.value,
    required this.color,
    required this.secondaryColor,
  });

  final String label;
  final double value;
  final Color color;
  final Color secondaryColor;
}

/// Glassmorphic Gradient Donut Chart with luminous glow halo, sweep animation,
/// interactive selected slice expansion, and frosted glass center lens (v1.4.0).
class SpendingDonutChart extends StatelessWidget {
  const SpendingDonutChart({
    super.key,
    required this.segments,
    required this.totalAmount,
    required this.currency,
    required this.centerSubtitle,
    this.selectedIndex,
    this.onTapCenter,
  });

  final List<DonutSegment> segments;
  final double totalAmount;
  final String currency;
  final String centerSubtitle;
  final int? selectedIndex;
  final VoidCallback? onTapCenter;

  @override
  Widget build(BuildContext context) {
    final activeSeg = (selectedIndex != null &&
            selectedIndex! >= 0 &&
            selectedIndex! < segments.length)
        ? segments[selectedIndex!]
        : null;

    final displayLabel = activeSeg?.label ?? centerSubtitle;
    final displayValue = activeSeg?.value ?? totalAmount;
    final activePct = (activeSeg != null && totalAmount > 0)
        ? '${((activeSeg.value / totalAmount) * 100).round()}%'
        : null;

    return RepaintBoundary(
      child: SizedBox(
        width: 194,
        height: 194,
        child: TweenAnimationBuilder<double>(
          key: ValueKey('${segments.length}_${totalAmount.round()}'),
          tween: Tween<double>(begin: 0.0, end: 1.0),
          duration: const Duration(milliseconds: 620),
          curve: Curves.easeOutQuart,
          builder: (context, sweepProgress, _) {
            return Stack(
              alignment: Alignment.center,
              children: [
                CustomPaint(
                  size: const Size(194, 194),
                  painter: _GlassGradientDonutPainter(
                    segments: segments,
                    sweepProgress: sweepProgress,
                    selectedIndex: selectedIndex,
                  ),
                ),
                // Inner Frosted Glassmorphic Center Lens
                GestureDetector(
                  onTap: onTapCenter,
                  child: Container(
                    width: 122,
                    height: 122,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          Colors.white.withOpacity(0.11),
                          Colors.white.withOpacity(0.03),
                        ],
                      ),
                      border: Border.all(
                        color: (activeSeg?.color ?? Colors.white)
                            .withOpacity(activeSeg != null ? 0.55 : 0.16),
                        width: 1.2,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: (activeSeg?.color ?? Colors.black)
                              .withOpacity(activeSeg != null ? 0.22 : 0.35),
                          blurRadius: 18,
                          spreadRadius: -2,
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (activePct != null) ...[
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: activeSeg!.color.withOpacity(0.20),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              activePct,
                              style: AstralithTheme.numericStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                                color: activeSeg.color,
                              ),
                            ),
                          ),
                          const SizedBox(height: 4),
                        ],
                        Text(
                          displayLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: AstralithColors.mutedDarkText,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 2),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            CurrencyFormatter.formatInline(
                              displayValue,
                              currency: currency,
                            ),
                            style: AstralithTheme.numericStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: AstralithColors.pureWhite,
                            ),
                          ),
                        ),
                      ],
                    ),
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

class _GlassGradientDonutPainter extends CustomPainter {
  const _GlassGradientDonutPainter({
    required this.segments,
    required this.sweepProgress,
    required this.selectedIndex,
  });

  final List<DonutSegment> segments;
  final double sweepProgress;
  final int? selectedIndex;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    const baseStroke = 20.0;
    final radius = (min(size.width, size.height) - baseStroke - 14) / 2;

    // Subtle glass outer track ring
    final trackPaint = Paint()
      ..color = Colors.white.withOpacity(0.07)
      ..style = PaintingStyle.stroke
      ..strokeWidth = baseStroke;
    canvas.drawCircle(center, radius, trackPaint);

    // Fine inner glass guide ring
    final guidePaint = Paint()
      ..color = Colors.white.withOpacity(0.08)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;
    canvas.drawCircle(center, radius + baseStroke * 0.56, guidePaint);

    final total = segments.fold<double>(0, (acc, s) => acc + s.value);
    if (total <= 0) return;

    double startAngle = -pi / 2;
    const gap = 0.065;

    for (int i = 0; i < segments.length; i++) {
      final seg = segments[i];
      final isSelected = selectedIndex == i;
      final isDimmed = selectedIndex != null && !isSelected;

      final fullSweep = (seg.value / total) * (2 * pi);
      final animatedSweep = fullSweep * sweepProgress;
      final effectiveGap = segments.length > 1 ? gap : 0.0;
      final arcSweep = max(0.015, animatedSweep - effectiveGap);
      final arcStart = startAngle + (effectiveGap / 2);

      final segRadius = isSelected ? radius + 3.5 : radius;
      final segRect = Rect.fromCircle(center: center, radius: segRadius);
      final strokeW = isSelected ? baseStroke + 4.0 : baseStroke;

      // 1. Soft neon ambient glow behind each gradient slice
      final glowPaint = Paint()
        ..color = seg.color.withOpacity(isDimmed ? 0.08 : (isSelected ? 0.48 : 0.28))
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeW + 6
        ..strokeCap = StrokeCap.round
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9);
      canvas.drawArc(segRect, arcStart, arcSweep, false, glowPaint);

      // 2. Luminous multi-stop gradient slice
      final gradStart = Offset(
        center.dx + cos(arcStart) * segRadius,
        center.dy + sin(arcStart) * segRadius,
      );
      final gradEnd = Offset(
        center.dx + cos(arcStart + arcSweep) * segRadius,
        center.dy + sin(arcStart + arcSweep) * segRadius,
      );

      final slicePaint = Paint()
        ..shader = LinearGradient(
          begin: Alignment(
            ((gradStart.dx / size.width) * 2 - 1).clamp(-1.0, 1.0),
            ((gradStart.dy / size.height) * 2 - 1).clamp(-1.0, 1.0),
          ),
          end: Alignment(
            ((gradEnd.dx / size.width) * 2 - 1).clamp(-1.0, 1.0),
            ((gradEnd.dy / size.height) * 2 - 1).clamp(-1.0, 1.0),
          ),
          colors: [
            seg.color.withOpacity(isDimmed ? 0.32 : 1.0),
            seg.secondaryColor.withOpacity(isDimmed ? 0.26 : 1.0),
          ],
        ).createShader(segRect)
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeW
        ..strokeCap = StrokeCap.round;

      canvas.drawArc(segRect, arcStart, arcSweep, false, slicePaint);

      // 3. Glossy specular rim highlight on top of slice
      if (!isDimmed) {
        final highlightPaint = Paint()
          ..color = Colors.white.withOpacity(isSelected ? 0.34 : 0.18)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0
          ..strokeCap = StrokeCap.round;
        canvas.drawArc(
          Rect.fromCircle(center: center, radius: segRadius + strokeW * 0.28),
          arcStart + 0.02,
          max(0.01, arcSweep - 0.04),
          false,
          highlightPaint,
        );
      }

      startAngle += fullSweep;
    }
  }

  @override
  bool shouldRepaint(covariant _GlassGradientDonutPainter oldDelegate) {
    return oldDelegate.segments != segments ||
        oldDelegate.sweepProgress != sweepProgress ||
        oldDelegate.selectedIndex != selectedIndex;
  }
}
