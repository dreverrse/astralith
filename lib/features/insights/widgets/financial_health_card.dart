import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../../core/theme/astralith_colors.dart';
import '../../../core/theme/astralith_theme.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/utils/haptics.dart';
import '../../../core/widgets/astralith_icon.dart';
import '../financial_health_calculator.dart';

/// Luxury Smoked-Glass Financial Health Score & Safe-to-Spend Daily Advisor Card (v2.4.0)
class FinancialHealthCard extends StatelessWidget {
  const FinancialHealthCard({
    super.key,
    required this.metrics,
    required this.displayCurrency,
    required this.languageCode,
  });

  final FinancialHealthMetrics metrics;
  final String displayCurrency;
  final String languageCode;

  bool get _isId => languageCode == 'id';

  (Color primary, Color secondary) _accentPair(FinancialHealthGrade grade) =>
      switch (grade) {
        FinancialHealthGrade.excellent => (
            AstralithColors.mintEmerald,
            AstralithColors.vibrantGreen,
          ),
        FinancialHealthGrade.healthy => (
            AstralithColors.skyCyan,
            AstralithColors.mintEmerald,
          ),
        FinancialHealthGrade.caution => (
            AstralithColors.solarYellow,
            AstralithColors.warningAmber,
          ),
        FinancialHealthGrade.critical => (
            AstralithColors.novaCoral,
            AstralithColors.errorRed,
          ),
      };

  @override
  Widget build(BuildContext context) {
    final (accent, secondary) = _accentPair(metrics.grade);
    final formattedSafe = CurrencyFormatter.formatInline(
      metrics.safeToSpendPerDay,
      currency: displayCurrency,
      languageCode: languageCode,
      compact: true,
    );
    final formattedProj = CurrencyFormatter.formatInline(
      metrics.projectedMonthEndSpend,
      currency: displayCurrency,
      languageCode: languageCode,
      compact: true,
    );

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: () {
          AstralithHaptics.light();
          _showBreakdownSheet(context, accent, secondary);
        },
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color.alphaBlend(
                  accent.withOpacity(0.11),
                  const Color(0xFF1E1E24),
                ),
                const Color(0xFF141419),
              ],
            ),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: accent.withOpacity(0.28),
              width: 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header Row
              Row(
                children: [
                  Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: accent.withOpacity(0.16),
                      borderRadius: BorderRadius.circular(9),
                    ),
                    alignment: Alignment.center,
                    child: AstralithIcon(
                      AwesomeIcon.shieldTick,
                      size: 15,
                      color: accent,
                    ),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      _isId
                          ? 'Skor Kesehatan & Batas Aman'
                          : 'Health Score & Safe-to-Spend',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AstralithColors.pureWhite,
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.2,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: accent.withOpacity(0.16),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: accent.withOpacity(0.32)),
                    ),
                    child: Text(
                      metrics.gradeLabel(isId: _isId),
                      style: TextStyle(
                        color: accent,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 14),

              // Main Row: Animated Score Ring + Actionable Smart Insight
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  TweenAnimationBuilder<double>(
                    tween: Tween<double>(begin: 0, end: metrics.score / 100.0),
                    duration: const Duration(milliseconds: 650),
                    curve: Curves.easeOutCubic,
                    builder: (_, val, __) => SizedBox(
                      width: 78,
                      height: 78,
                      child: CustomPaint(
                        painter: _HealthRingPainter(
                          progress: val,
                          primary: accent,
                          secondary: secondary,
                        ),
                        child: Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                '${(val * 100).round()}',
                                style: AstralithTheme.numericStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w800,
                                  color: AstralithColors.pureWhite,
                                ),
                              ),
                              Text(
                                '/100',
                                style: TextStyle(
                                  color: Colors.white.withOpacity(0.45),
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          metrics.smartTip(
                            isId: _isId,
                            formattedSafeDaily: formattedSafe,
                          ),
                          style: TextStyle(
                            color: Colors.white.withOpacity(0.84),
                            fontSize: 12.6,
                            height: 1.42,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            Text(
                              _isId
                                  ? 'Ketuk untuk rincian 4 pilar'
                                  : 'Tap for 4-pillar breakdown',
                              style: TextStyle(
                                color: accent,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(width: 4),
                            AstralithIcon(
                              AwesomeIcon.arrowRight,
                              size: 12,
                              color: accent,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 14),

              // 3 Responsive Compact Metric Pills: Safe/Day | Month-End Est. | Days Left / Savings Rate
              Row(
                children: [
                  Expanded(
                    child: _MetricChipTile(
                      label: _isId ? 'Aman / Hari' : 'Safe / Day',
                      value: formattedSafe,
                      accent: accent,
                      highlight: true,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _MetricChipTile(
                      label: _isId ? 'Prediksi Bulan' : 'Month Est.',
                      value: formattedProj,
                      accent: AstralithColors.pureWhite,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _MetricChipTile(
                      label: metrics.savingsRatePercent != null
                          ? (_isId ? 'Rasio Hemat' : 'Savings')
                          : (_isId ? 'Sisa Bulan' : 'Days Left'),
                      value: metrics.savingsRatePercent != null
                          ? '${metrics.savingsRatePercent! >= 0 ? '+' : ''}${metrics.savingsRatePercent!.round()}%'
                          : (_isId
                              ? '${metrics.daysRemaining} hr'
                              : '${metrics.daysRemaining} d'),
                      accent: metrics.savingsRatePercent != null &&
                              metrics.savingsRatePercent! < 0
                          ? AstralithColors.novaCoral
                          : AstralithColors.vibrantGreen,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showBreakdownSheet(
    BuildContext context,
    Color accent,
    Color secondary,
  ) {
    final screenH = MediaQuery.sizeOf(context).height;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) => Align(
        alignment: Alignment.bottomCenter,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: screenH * 0.86,
            maxWidth: 520,
          ),
          child: Container(
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFF191920), Color(0xFF101015)],
              ),
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(AstralithTheme.sheetRadius),
              ),
              border: Border(
                top: BorderSide(color: Colors.white.withOpacity(0.14)),
              ),
            ),
            child: SafeArea(
              top: false,
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 26),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: Colors.white24,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            _isId
                                ? 'Rincian Kesehatan Keuangan'
                                : 'Financial Health Breakdown',
                            style: const TextStyle(
                              color: AstralithColors.pureWhite,
                              fontSize: 18.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.3,
                            ),
                          ),
                        ),
                        IconButton(
                          onPressed: () => Navigator.of(sheetCtx).pop(),
                          icon: const AstralithIcon(
                            AwesomeIcon.closeCircle,
                            size: 20,
                            color: AstralithColors.mutedDarkText,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),

                    // Top Score Banner
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: accent.withOpacity(0.12),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: accent.withOpacity(0.32)),
                      ),
                      child: Row(
                        children: [
                          Text(
                            '${metrics.score}',
                            style: AstralithTheme.numericStyle(
                              fontSize: 34,
                              fontWeight: FontWeight.w800,
                              color: accent,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Padding(
                            padding: const EdgeInsets.only(top: 10),
                            child: Text(
                              '/100',
                              style: TextStyle(
                                color: Colors.white.withOpacity(0.55),
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  metrics.gradeLabel(isId: _isId),
                                  style: TextStyle(
                                    color: accent,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  _isId
                                      ? 'Hari ke-${metrics.daysElapsed} dari ${metrics.daysInMonth} (${metrics.daysRemaining} hari tersisa)'
                                      : 'Day ${metrics.daysElapsed} of ${metrics.daysInMonth} (${metrics.daysRemaining} days left)',
                                  style: const TextStyle(
                                    color: AstralithColors.mutedDarkText,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 16),

                    // 4 Pillars
                    _PillarBar(
                      title: _isId
                          ? 'Arus Kas & Rasio Tabungan'
                          : 'Cashflow & Savings Rate',
                      points: metrics.cashflowPoints,
                      maxPoints: 35,
                      color: AstralithColors.mintEmerald,
                    ),
                    _PillarBar(
                      title: _isId
                          ? 'Disiplin Anggaran & Ritme'
                          : 'Budget & Spending Pace',
                      points: metrics.budgetPoints,
                      maxPoints: 25,
                      color: AstralithColors.solarYellow,
                    ),
                    _PillarBar(
                      title: _isId ? 'Beban Utang' : 'Debt Load',
                      points: metrics.debtPoints,
                      maxPoints: 20,
                      color: AstralithColors.skyCyan,
                    ),
                    _PillarBar(
                      title: _isId
                          ? 'Dana Cadangan & Tabungan'
                          : 'Reserve & Savings Cushion',
                      points: metrics.reservePoints,
                      maxPoints: 20,
                      color: AstralithColors.astralViolet,
                    ),

                    const SizedBox(height: 12),

                    // Safe-to-Spend Summary Breakdown
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFF1B1B22),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: Colors.white.withOpacity(0.08),
                        ),
                      ),
                      child: Column(
                        children: [
                          _DetailRow(
                            label: _isId
                                ? 'Dana Aman Tersisa Bulan Ini'
                                : 'Remaining Safe Pool',
                            value: CurrencyFormatter.formatInline(
                              metrics.remainingSafePool,
                              currency: displayCurrency,
                              languageCode: languageCode,
                            ),
                            valueColor: accent,
                          ),
                          _DetailRow(
                            label: _isId
                                ? 'Tagihan Rutin Belum Dibayar'
                                : 'Unpaid Recurring Bills',
                            value: CurrencyFormatter.formatInline(
                              metrics.unpaidBillsThisMonth,
                              currency: displayCurrency,
                              languageCode: languageCode,
                            ),
                          ),
                          _DetailRow(
                            label: _isId
                                ? 'Rata-rata Belanja Harian'
                                : 'Daily Average Spending',
                            value: CurrencyFormatter.formatInline(
                              metrics.dailyAverageSpend,
                              currency: displayCurrency,
                              languageCode: languageCode,
                            ),
                          ),
                          _DetailRow(
                            label: _isId
                                ? 'Prediksi Total Akhir Bulan'
                                : 'Projected Month-End Spend',
                            value: CurrencyFormatter.formatInline(
                              metrics.projectedMonthEndSpend,
                              currency: displayCurrency,
                              languageCode: languageCode,
                            ),
                            isLast: true,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MetricChipTile extends StatelessWidget {
  const _MetricChipTile({
    required this.label,
    required this.value,
    required this.accent,
    this.highlight = false,
  });

  final String label;
  final String value;
  final Color accent;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
      decoration: BoxDecoration(
        color: highlight
            ? accent.withOpacity(0.11)
            : Colors.white.withOpacity(0.04),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: highlight
              ? accent.withOpacity(0.32)
              : Colors.white.withOpacity(0.07),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: AstralithColors.mutedDarkText,
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 3),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              maxLines: 1,
              style: AstralithTheme.numericStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w800,
                color: accent,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PillarBar extends StatelessWidget {
  const _PillarBar({
    required this.title,
    required this.points,
    required this.maxPoints,
    required this.color,
  });

  final String title;
  final int points;
  final int maxPoints;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final ratio = (points / maxPoints).clamp(0.0, 1.0);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    color: AstralithColors.pureWhite,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Text(
                '$points/$maxPoints',
                style: AstralithTheme.numericStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: color,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: Container(
              height: 7,
              color: Colors.white.withOpacity(0.08),
              child: FractionallySizedBox(
                alignment: Alignment.centerLeft,
                widthFactor: ratio,
                child: Container(
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(6),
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

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.label,
    required this.value,
    this.valueColor,
    this.isLast = false,
  });

  final String label;
  final String value;
  final Color? valueColor;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.only(bottom: isLast ? 0 : 10, top: 2),
      margin: EdgeInsets.only(bottom: isLast ? 0 : 10),
      decoration: isLast
          ? null
          : BoxDecoration(
              border: Border(
                bottom: BorderSide(color: Colors.white.withOpacity(0.07)),
              ),
            ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                color: AstralithColors.mutedDarkText,
                fontSize: 12.5,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            value,
            style: AstralithTheme.numericStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: valueColor ?? AstralithColors.pureWhite,
            ),
          ),
        ],
      ),
    );
  }
}

class _HealthRingPainter extends CustomPainter {
  _HealthRingPainter({
    required this.progress,
    required this.primary,
    required this.secondary,
  });

  final double progress;
  final Color primary;
  final Color secondary;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) / 2) - 5;
    const stroke = 7.5;

    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = Colors.white.withOpacity(0.09)
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke,
    );

    final sweep = (progress.clamp(0.0, 1.0)) * 2 * math.pi;
    if (sweep <= 0.01) return;

    final rect = Rect.fromCircle(center: center, radius: radius);
    final paint = Paint()
      ..shader = SweepGradient(
        startAngle: 0,
        endAngle: 2 * math.pi,
        colors: [primary, secondary, primary],
        transform: const GradientRotation(-math.pi / 2),
      ).createShader(rect)
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;

    canvas.drawArc(rect, -math.pi / 2, sweep, false, paint);
  }

  @override
  bool shouldRepaint(covariant _HealthRingPainter oldDelegate) {
    return oldDelegate.progress != progress || oldDelegate.primary != primary;
  }
}
