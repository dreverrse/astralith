import 'dart:math';
import 'package:flutter/material.dart';
import '../../../core/theme/astralith_colors.dart';
import '../../../core/theme/astralith_theme.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/utils/haptics.dart';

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

/// Clean Gen-Z Donut Chart with separated rounded segments, adaptive Dark/Light center,
/// and floating soft-tinted category pill labels (Reference Image 3 left).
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
    this.onSelectSegment,
  });

  final List<DonutSegment> segments;
  final double totalAmount;
  final String currency;
  final String languageCode;
  final String centerSubtitle;
  final int? selectedIndex;
  final VoidCallback? onTapCenter;
  final ValueChanged<int>? onSelectSegment;

  @override
  Widget build(BuildContext context) {
    final p = AstralithPalette.of(context);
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

    // Precompute segment midpoint angles for floating pill labels (top 5 max)
    final pillAnchors = <({int index, double midAngle, DonutSegment seg})>[];
    if (totalAmount > 0 && segments.isNotEmpty) {
      double angle = -pi / 2;
      for (int i = 0; i < segments.length; i++) {
        final sweep = (segments[i].value / totalAmount) * (2 * pi);
        if (i < 5 && sweep >= 0.22) {
          pillAnchors.add((
            index: i,
            midAngle: angle + (sweep / 2),
            seg: segments[i],
          ));
        }
        angle += sweep;
      }
    }

    const double canvasSize = 248.0;
    const double ringSize = 180.0;

    return RepaintBoundary(
      child: SizedBox(
        width: canvasSize,
        height: canvasSize,
        child: TweenAnimationBuilder<double>(
          key: ValueKey('${segments.length}_${totalAmount.round()}'),
          tween: Tween<double>(begin: 0.0, end: 1.0),
          duration: const Duration(milliseconds: 480),
          curve: Curves.easeOutCubic,
          builder: (context, sweepProgress, _) {
            return Stack(
              alignment: Alignment.center,
              clipBehavior: Clip.none,
              children: [
                CustomPaint(
                  size: const Size(ringSize, ringSize),
                  painter: _CleanGradientDonutPainter(
                    segments: segments,
                    sweepProgress: sweepProgress,
                    selectedIndex: selectedIndex,
                    trackColor: p.isDark
                        ? Colors.white.withOpacity(0.07)
                        : Colors.black.withOpacity(0.06),
                  ),
                ),

                // Floating soft-tinted category pills around the ring
                for (final anchor in pillAnchors)
                  Positioned(
                    left: (canvasSize / 2) + cos(anchor.midAngle) * 96 - 44,
                    top: (canvasSize / 2) + sin(anchor.midAngle) * 96 - 13,
                    child: GestureDetector(
                      onTap: onSelectSegment != null
                          ? () {
                              AstralithHaptics.light();
                              onSelectSegment!(anchor.index);
                            }
                          : null,
                      child: AnimatedOpacity(
                        duration: const Duration(milliseconds: 220),
                        opacity: (selectedIndex == null ||
                                selectedIndex == anchor.index)
                            ? sweepProgress.clamp(0.0, 1.0)
                            : 0.35,
                        child: Container(
                          constraints: const BoxConstraints(maxWidth: 88),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Color.alphaBlend(
                              anchor.seg.color
                                  .withOpacity(p.isDark ? 0.24 : 0.16),
                              p.surface,
                            ),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: anchor.seg.color.withOpacity(
                                selectedIndex == anchor.index ? 0.85 : 0.35,
                              ),
                              width: selectedIndex == anchor.index ? 1.2 : 0.8,
                            ),
                          ),
                          child: Text(
                            anchor.seg.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: p.isDark
                                  ? Color.lerp(
                                      anchor.seg.color,
                                      Colors.white,
                                      0.35,
                                    )
                                  : Color.lerp(
                                      anchor.seg.secondaryColor,
                                      Colors.black,
                                      0.25,
                                    ),
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),

                // Clean Center Lens
                GestureDetector(
                  onTap: onTapCenter,
                  behavior: HitTestBehavior.opaque,
                  child: Container(
                    width: 112,
                    height: 112,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: p.surfaceElevated,
                      border: Border.all(
                        color: p.border,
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
                          const SizedBox(height: 1),
                        ],
                        Text(
                          displayLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: p.inkSecondary,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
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
                              fontSize: 16.5,
                              fontWeight: FontWeight.w800,
                              color: p.ink,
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
    required this.trackColor,
  });

  final List<DonutSegment> segments;
  final double sweepProgress;
  final int? selectedIndex;
  final Color trackColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    const baseStroke = 19.0;
    final radius = (min(size.width, size.height) - baseStroke - 8) / 2;

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = baseStroke;
    canvas.drawCircle(center, radius, trackPaint);

    final total = segments.fold<double>(0, (acc, s) => acc + s.value);
    if (total <= 0) return;

    double startAngle = -pi / 2;
    const gap = 0.075;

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
            seg.color.withOpacity(isDimmed ? 0.25 : 1.0),
            seg.secondaryColor.withOpacity(isDimmed ? 0.20 : 1.0),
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
        oldDelegate.selectedIndex != selectedIndex ||
        oldDelegate.trackColor != trackColor;
  }
}
