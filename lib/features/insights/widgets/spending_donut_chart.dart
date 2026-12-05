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
  });

  final String label;
  final double value;
  final Color color;
}

/// CustomPainter Donut Chart for Spending Breakdown (PRD Section 5.6.1 & 8.3)
class SpendingDonutChart extends StatelessWidget {
  const SpendingDonutChart({
    super.key,
    required this.segments,
    required this.totalAmount,
    required this.currency,
    required this.centerSubtitle,
  });

  final List<DonutSegment> segments;
  final double totalAmount;
  final String currency;
  final String centerSubtitle;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 176,
      height: 176,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CustomPaint(
            size: const Size(176, 176),
            painter: _DonutPainter(segments: segments),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  centerSubtitle,
                  style: const TextStyle(
                    color: AstralithColors.mutedDarkText,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 3),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    CurrencyFormatter.formatInline(
                      totalAmount,
                      currency: currency,
                    ),
                    style: AstralithTheme.numericStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                      color: AstralithColors.pureWhite,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DonutPainter extends CustomPainter {
  const _DonutPainter({required this.segments});

  final List<DonutSegment> segments;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    const strokeWidth = 20.0;
    final radius = (min(size.width, size.height) - strokeWidth) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);

    final trackPaint = Paint()
      ..color = Colors.white.withOpacity(0.08)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    canvas.drawCircle(center, radius, trackPaint);

    final total = segments.fold<double>(0, (acc, s) => acc + s.value);
    if (total <= 0) return;

    double startAngle = -pi / 2;
    const gap = 0.05;

    for (final seg in segments) {
      final sweep = (seg.value / total) * (2 * pi);
      final paint = Paint()
        ..color = seg.color
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round;

      final adjustedSweep = max(0.02, sweep - (segments.length > 1 ? gap : 0));
      canvas.drawArc(
        rect,
        startAngle + (segments.length > 1 ? gap / 2 : 0),
        adjustedSweep,
        false,
        paint,
      );
      startAngle += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutPainter oldDelegate) {
    return oldDelegate.segments != segments;
  }
}
