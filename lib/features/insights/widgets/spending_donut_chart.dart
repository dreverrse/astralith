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

/// Clean, crisp Gradient Donut Chart with frosted-glass center lens (ZERO neon glow).
class SpendingDonutChart extends StatelessWidget {
  const SpendingDonutChart({
    super.key,
    required this.segments,
    required this.totalAmount,
    required this.currency,
    this.languageCode = 'en',
    required this.centerSubtitle,
    this.selectedIndex,
    this.onTapCenter,
  });

  final List<DonutSegment> segments;
  final double totalAmount;
  final String currency;
  final String languageCode;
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
        width: 184,
        height: 184,
        child: TweenAnimationBuilder<double>(
          key: ValueKey('${segments.length}_${totalAmount.round()}'),
          tween: Tween<double>(begin: 0.0, end: 1.0),
          duration: const Duration(milliseconds: 480),
          curve: Curves.easeOutCubic,
          builder: (context, sweepProgress, _) {
            return Stack(
              alignment: Alignment.center,
              children: [
                CustomPaint(
                  size: const Size(184, 184),
                  painter: _CleanGradientDonutPainter(
                    segments: segments,
                    sweepProgress: sweepProgress,
                    selectedIndex: selectedIndex,
                  ),
                ),
                // Clean Frosted Glass Center Disk (no neon shadow)
                GestureDetector(
                  onTap: onTapCenter,
                  behavior: HitTestBehavior.opaque,
                  child: Container(
                    width: 118,
                    height: 118,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          Colors.white.withOpacity(0.09),
                          Colors.white.withOpacity(0.03),
                        ],
                      ),
                      border: Border.all(
                        color: Colors.white.withOpacity(0.14),
                        width: 1,
                      ),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (activePct != null) ...[
                          Text(
                            activePct,
                            style: AstralithTheme.numericStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              color: activeSeg!.color,
                            ),
                          ),
                          const SizedBox(height: 2),
                        ],
                        Text(
                          displayLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: AstralithColors.mutedDarkText,
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 3),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            CurrencyFormatter.formatInline(
                              displayValue,
                              currency: currency,
                              languageCode: languageCode,
                              compact: true,
                            ),
                            style: AstralithTheme.numericStyle(
                              fontSize: 17,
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

class _CleanGradientDonutPainter extends CustomPainter {
  const _CleanGradientDonutPainter({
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
    const baseStroke = 18.0;
    final radius = (min(size.width, size.height) - baseStroke - 10) / 2;

    // Subtle track ring
    final trackPaint = Paint()
      ..color = Colors.white.withOpacity(0.07)
      ..style = PaintingStyle.stroke
      ..strokeWidth = baseStroke;
    canvas.drawCircle(center, radius, trackPaint);

    final total = segments.fold<double>(0, (acc, s) => acc + s.value);
    if (total <= 0) return;

    double startAngle = -pi / 2;
    const gap = 0.055;

    for (int i = 0; i < segments.length; i++) {
      final seg = segments[i];
      final isSelected = selectedIndex == i;
      final isDimmed = selectedIndex != null && !isSelected;

      final fullSweep = (seg.value / total) * (2 * pi);
      final animatedSweep = fullSweep * sweepProgress;
      final effectiveGap = segments.length > 1 ? gap : 0.0;
      final arcSweep = max(0.015, animatedSweep - effectiveGap);
      final arcStart = startAngle + (effectiveGap / 2);

      final segRadius = isSelected ? radius + 2.5 : radius;
      final segRect = Rect.fromCircle(center: center, radius: segRadius);
      final strokeW = isSelected ? baseStroke + 3.0 : baseStroke;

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
            seg.color.withOpacity(isDimmed ? 0.28 : 1.0),
            seg.secondaryColor.withOpacity(isDimmed ? 0.22 : 1.0),
          ],
        ).createShader(segRect)
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeW
        ..strokeCap = StrokeCap.round;

      canvas.drawArc(segRect, arcStart, arcSweep, false, slicePaint);
      startAngle += fullSweep;
    }
  }

  @override
  bool shouldRepaint(covariant _CleanGradientDonutPainter oldDelegate) {
    return oldDelegate.segments != segments ||
        oldDelegate.sweepProgress != sweepProgress ||
        oldDelegate.selectedIndex != selectedIndex;
  }
}
