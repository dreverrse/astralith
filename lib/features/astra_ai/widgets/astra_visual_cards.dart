import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../../core/theme/astralith_colors.dart';
import '../../../core/theme/astralith_theme.dart';
import '../../../services/astra_ai_engine.dart';

/// Renders structured rich visual cards (KPI metric columns, animated bar charts,
/// mini donut charts, and clean multi-column data tables) directly inside Astra AI replies.
class AstraVisualCardList extends StatelessWidget {
  const AstraVisualCardList({
    super.key,
    required this.visuals,
  });

  final List<AstraVisualCard> visuals;

  @override
  Widget build(BuildContext context) {
    if (visuals.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (int i = 0; i < visuals.length; i++) ...[
          if (i > 0) const SizedBox(height: 10),
          _AstraVisualCardShell(card: visuals[i]),
        ],
      ],
    );
  }
}

Color _resolveAccentColor(String? token, AstralithPalette p) {
  return switch ((token ?? '').toLowerCase()) {
    'green' => p.positiveGreen,
    'red' || 'coral' => AstralithColors.novaCoral,
    'blue' || 'cyan' => AstralithColors.skyCyan,
    'amber' || 'yellow' => AstralithColors.warningAmber,
    'purple' || 'violet' => const Color(0xFFA78BFA),
    _ => p.ink,
  };
}

class _AstraVisualCardShell extends StatelessWidget {
  const _AstraVisualCardShell({required this.card});

  final AstraVisualCard card;

  @override
  Widget build(BuildContext context) {
    final p = AstralithPalette.of(context);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: p.isDark ? const Color(0xFF111217) : p.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: p.isDark
              ? Colors.white.withOpacity(0.10)
              : Colors.black.withOpacity(0.08),
        ),
        boxShadow: p.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      card.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AstralithTheme.displayStyle(
                        color: p.ink,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.2,
                      ),
                    ),
                    if (card.subtitle != null && card.subtitle!.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        card.subtitle!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: p.inkTertiary,
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (card.badge != null && card.badge!.isNotEmpty)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
                  decoration: BoxDecoration(
                    color: p.isDark
                        ? Colors.white.withOpacity(0.07)
                        : Colors.black.withOpacity(0.05),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    card.badge!,
                    style: AstralithTheme.numericStyle(
                      color: p.inkSecondary,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          switch (card.type) {
            AstraVisualType.metricGrid => _MetricGridBody(metrics: card.metrics),
            AstraVisualType.barChart => _BarChartBody(bars: card.bars),
            AstraVisualType.donutChart => _DonutChartBody(
                bars: card.bars,
                centerLabel: card.centerLabel ?? '',
                centerValue: card.centerValue ?? '',
              ),
            AstraVisualType.table => _DataTableBody(
                headers: card.headers,
                rows: card.rows,
              ),
          },
        ],
      ),
    );
  }
}

/// 2-column sleek KPI stat tiles
class _MetricGridBody extends StatelessWidget {
  const _MetricGridBody({required this.metrics});

  final List<AstraVisualMetric> metrics;

  @override
  Widget build(BuildContext context) {
    final p = AstralithPalette.of(context);
    final rows = <Widget>[];
    for (int i = 0; i < metrics.length; i += 2) {
      final left = metrics[i];
      final right = i + 1 < metrics.length ? metrics[i + 1] : null;
      rows.add(
        Row(
          children: [
            Expanded(child: _MetricTile(metric: left, palette: p)),
            if (right != null) ...[
              const SizedBox(width: 8),
              Expanded(child: _MetricTile(metric: right, palette: p)),
            ],
          ],
        ),
      );
      if (i + 2 < metrics.length) {
        rows.add(const SizedBox(height: 8));
      }
    }
    return Column(children: rows);
  }
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({required this.metric, required this.palette});

  final AstraVisualMetric metric;
  final AstralithPalette palette;

  @override
  Widget build(BuildContext context) {
    final accent = _resolveAccentColor(metric.accent, palette);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 10),
      decoration: BoxDecoration(
        color: palette.isDark
            ? Colors.white.withOpacity(0.04)
            : Colors.black.withOpacity(0.03),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: palette.isDark
              ? Colors.white.withOpacity(0.06)
              : Colors.black.withOpacity(0.05),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  color: accent,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  metric.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: palette.inkSecondary,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              metric.value,
              maxLines: 1,
              style: AstralithTheme.numericStyle(
                color: accent,
                fontSize: 15,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          if (metric.subtitle != null && metric.subtitle!.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              metric.subtitle!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: palette.inkTertiary,
                fontSize: 10,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Animated proportional horizontal bar chart
class _BarChartBody extends StatelessWidget {
  const _BarChartBody({required this.bars});

  final List<AstraVisualBar> bars;

  @override
  Widget build(BuildContext context) {
    final p = AstralithPalette.of(context);
    final maxVal = bars.fold<double>(
      0.0001,
      (m, b) => b.value > m ? b.value : m,
    );

    return Column(
      children: [
        for (int i = 0; i < bars.length; i++) ...[
          if (i > 0) const SizedBox(height: 10),
          _AnimatedBarRow(
            bar: bars[i],
            ratio: (bars[i].value / maxVal).clamp(0.04, 1.0),
            color: _resolveAccentColor(bars[i].accent, p),
            palette: p,
          ),
        ],
      ],
    );
  }
}

class _AnimatedBarRow extends StatelessWidget {
  const _AnimatedBarRow({
    required this.bar,
    required this.ratio,
    required this.color,
    required this.palette,
  });

  final AstraVisualBar bar;
  final double ratio;
  final Color color;
  final AstralithPalette palette;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                bar.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: palette.ink,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              bar.valueText,
              style: AstralithTheme.numericStyle(
                color: palette.ink,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
            if (bar.percentText != null && bar.percentText!.isNotEmpty) ...[
              const SizedBox(width: 6),
              Text(
                bar.percentText!,
                style: AstralithTheme.numericStyle(
                  color: color,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 5),
        ClipRRect(
          borderRadius: BorderRadius.circular(5),
          child: SizedBox(
            height: 7,
            child: Stack(
              children: [
                Positioned.fill(
                  child: ColoredBox(
                    color: palette.isDark
                        ? Colors.white.withOpacity(0.07)
                        : Colors.black.withOpacity(0.06),
                  ),
                ),
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: ratio),
                  duration: const Duration(milliseconds: 520),
                  curve: Curves.easeOutCubic,
                  builder: (_, val, __) => FractionallySizedBox(
                    widthFactor: val,
                    heightFactor: 1,
                    alignment: Alignment.centerLeft,
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(5),
                        color: color,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Animated Mini Donut Chart + Compact Side Legend
class _DonutChartBody extends StatelessWidget {
  const _DonutChartBody({
    required this.bars,
    required this.centerLabel,
    required this.centerValue,
  });

  final List<AstraVisualBar> bars;
  final String centerLabel;
  final String centerValue;

  @override
  Widget build(BuildContext context) {
    final p = AstralithPalette.of(context);
    final colors = [
      for (final b in bars) _resolveAccentColor(b.accent, p),
    ];
    final values = [for (final b in bars) b.value];

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        SizedBox(
          width: 108,
          height: 108,
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: const Duration(milliseconds: 620),
            curve: Curves.easeOutCubic,
            builder: (_, progress, __) => Stack(
              alignment: Alignment.center,
              children: [
                CustomPaint(
                  size: const Size(108, 108),
                  painter: _MiniDonutPainter(
                    values: values,
                    colors: colors,
                    progress: progress,
                    trackColor: p.isDark
                        ? Colors.white.withOpacity(0.07)
                        : Colors.black.withOpacity(0.06),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (centerLabel.isNotEmpty)
                        Text(
                          centerLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: p.inkTertiary,
                            fontSize: 9.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          centerValue,
                          maxLines: 1,
                          style: AstralithTheme.numericStyle(
                            color: p.ink,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (int i = 0; i < bars.length; i++) ...[
                if (i > 0) const SizedBox(height: 7),
                Row(
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: colors[i],
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        bars[i].label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: p.ink,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      bars[i].percentText ?? bars[i].valueText,
                      style: AstralithTheme.numericStyle(
                        color: p.inkSecondary,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _MiniDonutPainter extends CustomPainter {
  const _MiniDonutPainter({
    required this.values,
    required this.colors,
    required this.progress,
    required this.trackColor,
  });

  final List<double> values;
  final List<Color> colors;
  final double progress;
  final Color trackColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    const stroke = 11.5;
    final radius = (math.min(size.width, size.height) - stroke) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);

    final bgPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;
    canvas.drawCircle(center, radius, bgPaint);

    final total = values.fold<double>(0, (a, b) => a + (b > 0 ? b : 0));
    if (total <= 0) return;

    double startAngle = -math.pi / 2;
    const gap = 0.06;
    for (int i = 0; i < values.length; i++) {
      final v = values[i];
      if (v <= 0) continue;
      final fullSweep = (v / total) * (math.pi * 2) * progress;
      final sweep = math.max(0.02, fullSweep - (values.length > 1 ? gap : 0));
      final paint = Paint()
        ..color = colors[i % colors.length]
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round;
      canvas.drawArc(rect, startAngle, sweep, false, paint);
      startAngle += fullSweep;
    }
  }

  @override
  bool shouldRepaint(covariant _MiniDonutPainter old) =>
      old.progress != progress || old.values != values;
}

/// Clean 3-column structured data table
class _DataTableBody extends StatelessWidget {
  const _DataTableBody({
    required this.headers,
    required this.rows,
  });

  final List<String> headers;
  final List<AstraVisualRow> rows;

  @override
  Widget build(BuildContext context) {
    final p = AstralithPalette.of(context);
    return Column(
      children: [
        if (headers.length >= 3)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            decoration: BoxDecoration(
              color: p.isDark
                  ? Colors.white.withOpacity(0.05)
                  : Colors.black.withOpacity(0.04),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                Expanded(
                  flex: 4,
                  child: Text(
                    headers[0],
                    style: TextStyle(
                      color: p.inkTertiary,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Expanded(
                  flex: 4,
                  child: Text(
                    headers[1],
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      color: p.inkTertiary,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Expanded(
                  flex: 3,
                  child: Text(
                    headers[2],
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      color: p.inkTertiary,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        for (int i = 0; i < rows.length; i++) ...[
          if (i > 0)
            Divider(
              height: 1,
              color: p.isDark
                  ? Colors.white.withOpacity(0.06)
                  : Colors.black.withOpacity(0.06),
            ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
            child: Row(
              children: [
                Expanded(
                  flex: 4,
                  child: Text(
                    rows[i].col1,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: p.ink,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Expanded(
                  flex: 4,
                  child: Text(
                    rows[i].col2,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.right,
                    style: AstralithTheme.numericStyle(
                      color: p.inkSecondary,
                      fontSize: 11.8,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Expanded(
                  flex: 3,
                  child: Text(
                    rows[i].col3,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.right,
                    style: AstralithTheme.numericStyle(
                      color: _resolveAccentColor(rows[i].accent, p),
                      fontSize: 11.8,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
