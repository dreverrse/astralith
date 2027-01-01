import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../../core/theme/astralith_colors.dart';
import '../../../core/theme/astralith_theme.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/utils/haptics.dart';
import '../../../data/models/transaction_record.dart';
import '../../../services/privacy_mode_service.dart';

class MonthlyTrendPoint {
  const MonthlyTrendPoint({
    required this.year,
    required this.month,
    required this.income,
    required this.expense,
  });

  final int year;
  final int month;
  final double income;
  final double expense;

  double get net => income - expense;
}

class MonthlyTrendSummary {
  const MonthlyTrendSummary({
    required this.points,
    required this.currentMonthExpense,
    required this.previousMonthExpense,
    this.expenseDeltaPercent,
  });

  final List<MonthlyTrendPoint> points;
  final double currentMonthExpense;
  final double previousMonthExpense;
  final double? expenseDeltaPercent;
}

/// Pure calculator aggregating 6-month Income vs Expense trends & MoM delta.
abstract final class MonthlyTrendCalculator {
  static MonthlyTrendSummary compute({
    required List<TransactionRecord> transactions,
    required String displayCurrency,
    DateTime? now,
    int months = 6,
  }) {
    final ref = now ?? DateTime.now();
    final buckets = <({int year, int month})>[];
    for (int i = months - 1; i >= 0; i--) {
      final dt = DateTime(ref.year, ref.month - i, 1);
      buckets.add((year: dt.year, month: dt.month));
    }

    final incomeByKey = <String, double>{};
    final expenseByKey = <String, double>{};

    for (final tx in transactions) {
      final key = '${tx.createdAt.year}-${tx.createdAt.month}';
      final amt = CurrencyFormatter.convert(
        amount: tx.amount,
        fromCurrency: tx.currency,
        toCurrency: displayCurrency,
      );
      if (tx.isRealIncome) {
        incomeByKey.update(key, (v) => v + amt, ifAbsent: () => amt);
      } else if (tx.isConsumptionExpense) {
        expenseByKey.update(key, (v) => v + amt, ifAbsent: () => amt);
      }
    }

    final points = buckets.map((b) {
      final key = '${b.year}-${b.month}';
      return MonthlyTrendPoint(
        year: b.year,
        month: b.month,
        income: incomeByKey[key] ?? 0,
        expense: expenseByKey[key] ?? 0,
      );
    }).toList();

    final cur = points.isNotEmpty ? points.last.expense : 0.0;
    final prev = points.length >= 2 ? points[points.length - 2].expense : 0.0;
    final double? deltaPct =
        prev > 0 ? ((cur - prev) / prev) * 100.0 : null;

    return MonthlyTrendSummary(
      points: points,
      currentMonthExpense: cur,
      previousMonthExpense: prev,
      expenseDeltaPercent: deltaPct,
    );
  }
}

/// Interactive 6-Month Income vs Expense Trend Card with Month-over-Month Badge.
class MonthlyTrendCard extends StatefulWidget {
  const MonthlyTrendCard({
    super.key,
    required this.transactions,
    required this.displayCurrency,
    required this.languageCode,
    required this.hideAmounts,
  });

  final List<TransactionRecord> transactions;
  final String displayCurrency;
  final String languageCode;
  final bool hideAmounts;

  @override
  State<MonthlyTrendCard> createState() => _MonthlyTrendCardState();
}

class _MonthlyTrendCardState extends State<MonthlyTrendCard> {
  int _selectedIdx = 5;

  static const _idMonths = [
    'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
    'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
  ];
  static const _enMonths = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];

  String _monthShort(int m, bool isId) =>
      (isId ? _idMonths : _enMonths)[(m - 1).clamp(0, 11)];

  String _fmt(double v) {
    if (widget.hideAmounts) {
      return PrivacyModeService.maskedAmount(widget.displayCurrency);
    }
    return CurrencyFormatter.formatInline(
      v,
      currency: widget.displayCurrency,
      languageCode: widget.languageCode,
      compact: true,
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = AstralithPalette.of(context);
    final isId = widget.languageCode == 'id';
    final summary = MonthlyTrendCalculator.compute(
      transactions: widget.transactions,
      displayCurrency: widget.displayCurrency,
      months: 6,
    );
    final pts = summary.points;
    if (pts.isEmpty) return const SizedBox.shrink();
    final activeIdx = _selectedIdx.clamp(0, pts.length - 1);
    final active = pts[activeIdx];

    double maxVal = 0;
    for (final pt in pts) {
      maxVal = math.max(maxVal, math.max(pt.income, pt.expense));
    }
    if (maxVal <= 0) maxVal = 1;

    final delta = summary.expenseDeltaPercent;
    final expenseColor =
        p.isDark ? AstralithColors.novaCoral : AstralithColors.novaCoralDeep;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: p.border),
        boxShadow: p.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header + MoM comparison badge
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isId ? 'Tren 6 Bulan' : '6-Month Trend',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: p.ink,
                        fontSize: 15.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.2,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      delta == null
                          ? (isId
                              ? 'Pemasukan vs Pengeluaran bulanan'
                              : 'Monthly income vs spending')
                          : delta <= 0
                              ? (isId
                                  ? 'Lebih hemat ${delta.abs().round()}% dari bulan lalu'
                                  : '${delta.abs().round()}% lower than last month')
                              : (isId
                                  ? 'Naik +${delta.round()}% dari bulan lalu'
                                  : '+${delta.round()}% higher than last month'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: delta == null
                            ? p.inkSecondary
                            : (delta <= 0 ? p.positiveGreen : expenseColor),
                        fontSize: 11.5,
                        fontWeight:
                            delta == null ? FontWeight.w500 : FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              if (delta != null) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: (delta <= 0 ? p.positiveGreen : expenseColor)
                        .withOpacity(p.isDark ? 0.16 : 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '${delta <= 0 ? '↓' : '↑'} ${delta.abs().round()}%',
                    style: AstralithTheme.numericStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: delta <= 0 ? p.positiveGreen : expenseColor,
                    ),
                  ),
                ),
              ],
            ],
          ),

          const SizedBox(height: 12),

          // Interactive Selected Month Summary Strip
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: p.surfaceElevated,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: p.border),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: p.surface,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: p.border),
                  ),
                  child: Text(
                    '${_monthShort(active.month, isId)} ${active.year % 100}',
                    style: TextStyle(
                      color: p.ink,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _MiniTrendStat(
                    label: isId ? 'Masuk' : 'In',
                    value: _fmt(active.income),
                    color: p.positiveGreen,
                    palette: p,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _MiniTrendStat(
                    label: isId ? 'Keluar' : 'Out',
                    value: _fmt(active.expense),
                    color: expenseColor,
                    palette: p,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 14),

          // 6-Month Dual Bar Chart with horizontal finger-scrubbing (The Outsiders 1039069603)
          SizedBox(
            height: 124,
            child: LayoutBuilder(
              builder: (_, constraints) {
                final totalW = constraints.maxWidth;
                void scrubAt(double dx) {
                  if (totalW <= 0 || pts.isEmpty) return;
                  final idx = ((dx / totalW) * pts.length)
                      .floor()
                      .clamp(0, pts.length - 1);
                  if (idx != _selectedIdx) {
                    AstralithHaptics.light();
                    setState(() => _selectedIdx = idx);
                  }
                }

                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onHorizontalDragUpdate: (d) => scrubAt(d.localPosition.dx),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: List.generate(pts.length, (i) {
                      final pt = pts[i];
                      final selected = i == activeIdx;
                      final incH = pt.income > 0
                          ? ((pt.income / maxVal) * 86).clamp(6.0, 86.0)
                          : 4.0;
                      final expH = pt.expense > 0
                          ? ((pt.expense / maxVal) * 86).clamp(6.0, 86.0)
                          : 4.0;

                      return Expanded(
                        child: Material(
                          color: selected
                              ? p.surfaceElevated
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(14),
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(14),
                            onTap: () {
                              AstralithHaptics.light();
                              setState(() => _selectedIdx = i);
                            },
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                                vertical: 6,
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  Expanded(
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.end,
                                      children: [
                                        AnimatedContainer(
                                          duration: const Duration(
                                            milliseconds: 280,
                                          ),
                                          curve: Curves.easeOutBack,
                                          width: selected ? 10 : 9,
                                          height: incH,
                                          decoration: BoxDecoration(
                                            color: pt.income > 0
                                                ? p.positiveGreen.withOpacity(
                                                    selected ? 1.0 : 0.52,
                                                  )
                                                : p.border,
                                            borderRadius:
                                                BorderRadius.circular(5),
                                          ),
                                        ),
                                        const SizedBox(width: 4),
                                        AnimatedContainer(
                                          duration: const Duration(
                                            milliseconds: 280,
                                          ),
                                          curve: Curves.easeOutBack,
                                          width: selected ? 10 : 9,
                                          height: expH,
                                          decoration: BoxDecoration(
                                            color: pt.expense > 0
                                                ? expenseColor.withOpacity(
                                                    selected ? 1.0 : 0.52,
                                                  )
                                                : p.border,
                                            borderRadius:
                                                BorderRadius.circular(5),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    _monthShort(pt.month, isId),
                                    maxLines: 1,
                                    style: TextStyle(
                                      color: selected ? p.ink : p.inkTertiary,
                                      fontSize: 11,
                                      fontWeight: selected
                                          ? FontWeight.w800
                                          : FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    }),
                  ),
                );
              },
            ),
          ),

          const SizedBox(height: 8),

          // Legend
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _LegendDot(
                color: p.positiveGreen,
                label: isId ? 'Pemasukan' : 'Income',
                palette: p,
              ),
              const SizedBox(width: 16),
              _LegendDot(
                color: expenseColor,
                label: isId ? 'Pengeluaran' : 'Expense',
                palette: p,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MiniTrendStat extends StatelessWidget {
  const _MiniTrendStat({
    required this.label,
    required this.value,
    required this.color,
    required this.palette,
  });

  final String label;
  final String value;
  final Color color;
  final AstralithPalette palette;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            color: palette.inkSecondary,
            fontSize: 10.5,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 1),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            value,
            maxLines: 1,
            style: AstralithTheme.numericStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ),
      ],
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({
    required this.color,
    required this.label,
    required this.palette,
  });

  final Color color;
  final String label;
  final AstralithPalette palette;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: TextStyle(
            color: palette.inkSecondary,
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}
