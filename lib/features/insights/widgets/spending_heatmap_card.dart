import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../../core/theme/astralith_colors.dart';
import '../../../core/theme/astralith_theme.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/utils/haptics.dart';
import '../../../data/models/transaction_record.dart';
import '../../../services/privacy_mode_service.dart';

/// GitHub-style 13-Week Daily Spending Heatmap Card (Reference Image 1 right)
/// Adapts seamlessly to True OLED Dark and crisp Light Mode.
class SpendingHeatmapCard extends StatefulWidget {
  const SpendingHeatmapCard({
    super.key,
    required this.transactions,
    required this.displayCurrency,
    required this.languageCode,
    this.hideAmounts = false,
  });

  final List<TransactionRecord> transactions;
  final String displayCurrency;
  final String languageCode;
  final bool hideAmounts;

  @override
  State<SpendingHeatmapCard> createState() => _SpendingHeatmapCardState();
}

class _SpendingHeatmapCardState extends State<SpendingHeatmapCard> {
  DateTime? _selectedDay;

  static const _enMonths = [
    'JAN',
    'FEB',
    'MAR',
    'APR',
    'MAY',
    'JUN',
    'JUL',
    'AUG',
    'SEP',
    'OCT',
    'NOV',
    'DEC',
  ];
  static const _idMonths = [
    'JAN',
    'FEB',
    'MAR',
    'APR',
    'MEI',
    'JUN',
    'JUL',
    'AGU',
    'SEP',
    'OKT',
    'NOV',
    'DES',
  ];
  static const _enDays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  static const _idDays = ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'];

  DateTime _dayKey(DateTime dt) => DateTime(dt.year, dt.month, dt.day);

  @override
  Widget build(BuildContext context) {
    final p = AstralithPalette.of(context);
    final isId = widget.languageCode == 'id';
    final now = DateTime.now();
    final today = _dayKey(now);

    // Build 13 full weeks ending on the Sunday of the current week
    final endOfThisWeek = today.add(Duration(days: 7 - today.weekday));
    const totalWeeks = 13;
    final startMonday =
        endOfThisWeek.subtract(const Duration(days: (totalWeeks * 7) - 1));

    // Aggregate daily expenses in displayCurrency
    final dailyTotals = <DateTime, double>{};
    double periodTotal = 0;
    double maxDaySpend = 0;

    for (final tx in widget.transactions) {
      if (tx.type != TransactionType.expense) continue;
      final d = _dayKey(tx.createdAt);
      if (d.isBefore(startMonday) || d.isAfter(today)) continue;
      final amt = CurrencyFormatter.convert(
        amount: tx.amount,
        fromCurrency: tx.currency,
        toCurrency: widget.displayCurrency,
      );
      final next = (dailyTotals[d] ?? 0) + amt;
      dailyTotals[d] = next;
      periodTotal += amt;
      if (next > maxDaySpend) maxDaySpend = next;
    }

    int noSpendDays = 0;
    for (DateTime d = startMonday;
        !d.isAfter(today);
        d = d.add(const Duration(days: 1))) {
      if ((dailyTotals[d] ?? 0) <= 0) noSpendDays++;
    }

    Color cellColor(DateTime day) {
      if (day.isAfter(today)) {
        return Colors.transparent;
      }
      final val = dailyTotals[day] ?? 0;
      if (val <= 0 || maxDaySpend <= 0) {
        return p.isDark
            ? const Color(0xFF1E2028)
            : const Color(0xFFE7E9F0);
      }
      final ratio = (val / maxDaySpend).clamp(0.0, 1.0);
      if (ratio < 0.25) return const Color(0xFF1E3A8A);
      if (ratio < 0.50) return const Color(0xFF2563EB);
      if (ratio < 0.78) return const Color(0xFF3B82F6);
      return const Color(0xFF60A5FA);
    }

    // Collect distinct month labels positioned across the 13 week columns
    final monthHeaders = <int, String>{};
    int lastMonth = -1;
    for (int w = 0; w < totalWeeks; w++) {
      final colDate = startMonday.add(Duration(days: w * 7));
      if (colDate.month != lastMonth) {
        lastMonth = colDate.month;
        monthHeaders[w] =
            isId ? _idMonths[colDate.month - 1] : _enMonths[colDate.month - 1];
      }
    }

    String fmt(double v) => widget.hideAmounts
        ? PrivacyModeService.maskedAmount(widget.displayCurrency)
        : CurrencyFormatter.formatInline(
            v,
            currency: widget.displayCurrency,
            languageCode: widget.languageCode,
            compact: true,
          );

    final selectedAmount =
        _selectedDay != null ? (dailyTotals[_selectedDay!] ?? 0) : null;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: p.border),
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
                      isId ? 'Peta Pengeluaran' : 'Spending Heatmap',
                      style: TextStyle(
                        color: p.ink,
                        fontSize: 15.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.2,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      isId
                          ? '$noSpendDays hari hemat dalam 90 hari terakhir'
                          : '$noSpendDays no-spend days in the last 90 days',
                      style: TextStyle(
                        color: p.inkSecondary,
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ),
              ),
              if (_selectedDay != null) ...[
                const SizedBox(width: 8),
                Flexible(
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: const Color(0xFF3B82F6).withOpacity(0.16),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        '${_selectedDay!.day} ${(isId ? _idMonths : _enMonths)[_selectedDay!.month - 1]} · ${fmt(selectedAmount ?? 0)}',
                        maxLines: 1,
                        style: AstralithTheme.numericStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF3B82F6),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 14),

          // Month labels row + Grid with Mon..Sun labels on the right
          LayoutBuilder(
            builder: (context, constraints) {
              const dayLabelW = 30.0;
              const gap = 3.5;
              final availW = math.max(120.0, constraints.maxWidth - dayLabelW);
              final cellSize =
                  ((availW - (gap * (totalWeeks - 1))) / totalWeeks)
                      .clamp(10.0, 20.0);

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Month headers aligned with week columns
                  SizedBox(
                    height: 16,
                    child: Stack(
                      children: monthHeaders.entries.map((entry) {
                        final left = entry.key * (cellSize + gap);
                        final isCurrentMonth =
                            startMonday
                                    .add(Duration(days: entry.key * 7))
                                    .month ==
                                today.month;
                        return Positioned(
                          left: left,
                          top: 0,
                          child: Text(
                            entry.value,
                            style: TextStyle(
                              color: isCurrentMonth ? p.ink : p.inkTertiary,
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.4,
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // 13 columns x 7 rows
                      Column(
                        children: List.generate(7, (weekdayIdx) {
                          return Padding(
                            padding: EdgeInsets.only(
                              bottom: weekdayIdx < 6 ? gap : 0,
                            ),
                            child: Row(
                              children: List.generate(totalWeeks, (w) {
                                final day = startMonday.add(
                                  Duration(days: (w * 7) + weekdayIdx),
                                );
                                final isFuture = day.isAfter(today);
                                final isSelected = _selectedDay == day;
                                return Padding(
                                  padding: EdgeInsets.only(
                                    right: w < totalWeeks - 1 ? gap : 0,
                                  ),
                                  child: GestureDetector(
                                    onTap: isFuture
                                        ? null
                                        : () {
                                            AstralithHaptics.light();
                                            setState(() {
                                              _selectedDay =
                                                  isSelected ? null : day;
                                            });
                                          },
                                    child: Container(
                                      width: cellSize,
                                      height: cellSize,
                                      decoration: BoxDecoration(
                                        color: cellColor(day),
                                        borderRadius:
                                            BorderRadius.circular(4),
                                        border: isFuture
                                            ? Border.all(
                                                color: p.border,
                                                width: 0.8,
                                              )
                                            : isSelected
                                                ? Border.all(
                                                    color: p.ink,
                                                    width: 1.5,
                                                  )
                                                : null,
                                      ),
                                    ),
                                  ),
                                );
                              }),
                            ),
                          );
                        }),
                      ),
                      const SizedBox(width: 6),
                      // Mon..Sun axis labels
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: List.generate(7, (idx) {
                          return SizedBox(
                            height: cellSize + (idx < 6 ? gap : 0),
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: Text(
                                isId ? _idDays[idx] : _enDays[idx],
                                style: TextStyle(
                                  color: p.inkTertiary,
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          );
                        }),
                      ),
                    ],
                  ),
                ],
              );
            },
          ),

          const SizedBox(height: 14),
          Divider(height: 1, color: p.divider),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Σ  ${isId ? 'Total pengeluaran (13 minggu)' : 'Total expenses (13 weeks)'}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: p.inkSecondary,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 132),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Text(
                    fmt(periodTotal),
                    maxLines: 1,
                    style: AstralithTheme.numericStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: p.ink,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
