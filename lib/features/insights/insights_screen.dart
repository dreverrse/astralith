import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/astralith_colors.dart';
import '../../core/theme/astralith_theme.dart';
import '../../core/utils/currency_formatter.dart';
import '../../core/utils/haptics.dart';
import '../../core/widgets/ambient_aurora_backdrop.dart';
import '../../core/widgets/astralith_page_route.dart';
import '../../core/widgets/spring_pressable.dart';
import '../../data/models/transaction_record.dart';
import '../../services/export_service.dart';
import '../../state/astralith_providers.dart';
import '../recurring/recurring_bills_screen.dart';
import '../transfer/send_request_sheet.dart';
import 'widgets/spending_donut_chart.dart';

enum InsightsPeriod { weekly, monthly, yearly }

/// Glassmorphic & Gradient Insights & Money Management Screen (PRD 5.6, v1.4.0)
class InsightsScreen extends ConsumerStatefulWidget {
  const InsightsScreen({super.key});

  @override
  ConsumerState<InsightsScreen> createState() => _InsightsScreenState();
}

class _InsightsScreenState extends ConsumerState<InsightsScreen> {
  InsightsPeriod _period = InsightsPeriod.monthly;
  int? _selectedCategoryIndex;
  bool _isExporting = false;

  static const List<(Color, Color)> _gradientPalette = [
    (AstralithColors.solarYellow, Color(0xFFFF9F1C)),
    (AstralithColors.mintEmerald, Color(0xFF00B4D8)),
    (AstralithColors.skyCyan, Color(0xFF5E60CE)),
    (AstralithColors.astralViolet, Color(0xFFE040FB)),
    (AstralithColors.novaCoral, Color(0xFFFF9E80)),
    (AstralithColors.warningAmber, Color(0xFFFF5252)),
  ];

  bool _matchesPeriod(DateTime dt) {
    final now = DateTime.now();
    return switch (_period) {
      InsightsPeriod.weekly => now.difference(dt).inDays <= 7,
      InsightsPeriod.monthly => dt.year == now.year && dt.month == now.month,
      InsightsPeriod.yearly => dt.year == now.year,
    };
  }

  Future<void> _handleExport(bool isPdf, AstralithState state) async {
    if (_isExporting) return;
    AstralithHaptics.medium();
    setState(() => _isExporting = true);
    try {
      final filtered = state.transactions
          .where((tx) => _matchesPeriod(tx.createdAt))
          .toList();
      if (isPdf) {
        await ExportService.exportPdf(
          transactions: filtered,
          cardsById: state.cardsById,
          displayCurrency: state.displayCurrency,
          totalBalance: state.totalActiveBalance,
        );
      } else {
        await ExportService.exportCsv(
          transactions: filtered,
          cardsById: state.cardsById,
          displayCurrency: state.displayCurrency,
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Export error: $e'),
            backgroundColor: AstralithColors.errorRed,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  void _openQuickCashLog(TransferMode mode) {
    AstralithHaptics.light();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withOpacity(0.55),
      builder: (_) => SendRequestSheet(initialMode: mode),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(astralithProvider).valueOrNull;
    if (state == null) {
      return const Center(
        child: CircularProgressIndicator(color: AstralithColors.solarYellow),
      );
    }

    final s = state.strings;
    final periodTxs = state.transactions
        .where((tx) => _matchesPeriod(tx.createdAt))
        .toList();

    double totalPeriodSpend = 0;
    double totalPeriodIncome = 0;
    final categoryTotals = <String, double>{};
    final cardTotals = <String, double>{};

    for (final tx in periodTxs) {
      final amt = CurrencyFormatter.convert(
        amount: tx.amount,
        fromCurrency: tx.currency,
        toCurrency: state.displayCurrency,
      );
      if (tx.type == TransactionType.expense) {
        totalPeriodSpend += amt;
        categoryTotals.update(tx.category, (v) => v + amt, ifAbsent: () => amt);
        cardTotals.update(tx.cardId, (v) => v + amt, ifAbsent: () => amt);
      } else if (tx.type == TransactionType.income) {
        totalPeriodIncome += amt;
      }
    }

    final sortedCategories = categoryTotals.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    final donutSegments = <DonutSegment>[];
    for (int i = 0; i < sortedCategories.length; i++) {
      final pair = _gradientPalette[i % _gradientPalette.length];
      donutSegments.add(
        DonutSegment(
          label: sortedCategories[i].key,
          value: sortedCategories[i].value,
          color: pair.$1,
          secondaryColor: pair.$2,
        ),
      );
    }

    if (_selectedCategoryIndex != null &&
        _selectedCategoryIndex! >= donutSegments.length) {
      _selectedCategoryIndex = null;
    }

    return Stack(
      children: [
        const Positioned.fill(
          child: AmbientAuroraBackdrop(
            primaryGlow: AstralithColors.mintEmerald,
            secondaryGlow: AstralithColors.astralViolet,
            intensity: 0.14,
          ),
        ),
        SafeArea(
          bottom: false,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 120),
            children: [
              // Title
              Text(
                s.insightsTitle,
                style: const TextStyle(
                  color: AstralithColors.pureWhite,
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 14),

              // Glassmorphic Period Filter Pills (Weekly / Monthly / Yearly)
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Colors.white.withOpacity(0.10),
                      Colors.white.withOpacity(0.04),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: Colors.white.withOpacity(0.14)),
                ),
                child: Row(
                  children: [
                    _PeriodPill(
                      label: s.periodWeekly,
                      selected: _period == InsightsPeriod.weekly,
                      onTap: () => setState(() {
                        _period = InsightsPeriod.weekly;
                        _selectedCategoryIndex = null;
                      }),
                    ),
                    _PeriodPill(
                      label: s.periodMonthly,
                      selected: _period == InsightsPeriod.monthly,
                      onTap: () => setState(() {
                        _period = InsightsPeriod.monthly;
                        _selectedCategoryIndex = null;
                      }),
                    ),
                    _PeriodPill(
                      label: s.periodYearly,
                      selected: _period == InsightsPeriod.yearly,
                      onTap: () => setState(() {
                        _period = InsightsPeriod.yearly;
                        _selectedCategoryIndex = null;
                      }),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 16),

              // Income vs Spending Glassmorphic Summary Row
              Row(
                children: [
                  Expanded(
                    child: _CashflowGlassPill(
                      label: s.totalIncome,
                      amount: totalPeriodIncome,
                      currency: state.displayCurrency,
                      accentStart: AstralithColors.vibrantGreen,
                      accentEnd: AstralithColors.mintEmerald,
                      icon: Icons.south_west_rounded,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _CashflowGlassPill(
                      label: s.spending,
                      amount: totalPeriodSpend,
                      currency: state.displayCurrency,
                      accentStart: AstralithColors.solarYellow,
                      accentEnd: AstralithColors.novaCoral,
                      icon: Icons.north_east_rounded,
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 16),

              // 1. Glassmorphic Gradient Donut Chart Card
              _GlassSectionCard(
                title: s.spendingBreakdown,
                subtitle: donutSegments.isNotEmpty ? s.tapCategoryHint : null,
                accentTint: AstralithColors.mintEmerald,
                child: Column(
                  children: [
                    Center(
                      child: SpendingDonutChart(
                        segments: donutSegments,
                        totalAmount: totalPeriodSpend,
                        currency: state.displayCurrency,
                        centerSubtitle: s.spending,
                        selectedIndex: _selectedCategoryIndex,
                        onTapCenter: () {
                          if (_selectedCategoryIndex != null) {
                            AstralithHaptics.light();
                            setState(() => _selectedCategoryIndex = null);
                          }
                        },
                      ),
                    ),
                    const SizedBox(height: 18),
                    if (donutSegments.isEmpty)
                      Text(
                        s.noTransactions,
                        style: const TextStyle(
                          color: AstralithColors.mutedDarkText,
                        ),
                      )
                    else
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: List.generate(
                          donutSegments.length.clamp(0, 6),
                          (i) {
                            final seg = donutSegments[i];
                            final pct = totalPeriodSpend > 0
                                ? ((seg.value / totalPeriodSpend) * 100).round()
                                : 0;
                            final selected = _selectedCategoryIndex == i;

                            return SpringPressable(
                              pressedScale: 0.94,
                              onTap: () {
                                AstralithHaptics.light();
                                setState(() {
                                  _selectedCategoryIndex = selected ? null : i;
                                });
                              },
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 200),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  gradient: selected
                                      ? LinearGradient(
                                          colors: [
                                            seg.color.withOpacity(0.28),
                                            seg.secondaryColor.withOpacity(0.18),
                                          ],
                                        )
                                      : LinearGradient(
                                          colors: [
                                            Colors.white.withOpacity(0.08),
                                            Colors.white.withOpacity(0.03),
                                          ],
                                        ),
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                    color: selected
                                        ? seg.color.withOpacity(0.85)
                                        : Colors.white.withOpacity(0.10),
                                    width: 1,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      width: 10,
                                      height: 10,
                                      decoration: BoxDecoration(
                                        gradient: LinearGradient(
                                          colors: [
                                            seg.color,
                                            seg.secondaryColor,
                                          ],
                                        ),
                                        shape: BoxShape.circle,
                                        boxShadow: [
                                          BoxShadow(
                                            color: seg.color.withOpacity(0.55),
                                            blurRadius: 6,
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 7),
                                    Text(
                                      seg.label,
                                      style: const TextStyle(
                                        color: AstralithColors.pureWhite,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      '$pct%',
                                      style: AstralithTheme.numericStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w800,
                                        color: seg.color,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                  ],
                ),
              ),

              const SizedBox(height: 16),

              // 2. Quick Cash Logging (PRD 5.6.3)
              _GlassSectionCard(
                title: s.quickCashLogging,
                accentTint: AstralithColors.solarYellow,
                child: Row(
                  children: [
                    Expanded(
                      child: SpringPressable(
                        onTap: () =>
                            _openQuickCashLog(TransferMode.cashExpense),
                        child: Container(
                          height: 48,
                          decoration: BoxDecoration(
                            color: AstralithColors.pureWhite,
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(
                                Icons.remove_circle_outline_rounded,
                                size: 18,
                                color: AstralithColors.obsidianBg,
                              ),
                              const SizedBox(width: 7),
                              Text(
                                s.logCashExpense,
                                style: const TextStyle(
                                  color: AstralithColors.obsidianBg,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: SpringPressable(
                        onTap: () => _openQuickCashLog(TransferMode.cashIncome),
                        child: Container(
                          height: 48,
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                AstralithColors.vibrantGreen.withOpacity(0.26),
                                AstralithColors.mintEmerald.withOpacity(0.16),
                              ],
                            ),
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(
                              color:
                                  AstralithColors.vibrantGreen.withOpacity(0.55),
                            ),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(
                                Icons.add_circle_outline_rounded,
                                size: 18,
                                color: AstralithColors.vibrantGreen,
                              ),
                              const SizedBox(width: 7),
                              Text(
                                s.logCashIncome,
                                style: const TextStyle(
                                  color: AstralithColors.vibrantGreen,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 16),

              // 3. Budget Limits per Card with Luminous Gradient Bars (PRD 5.6.2)
              _GlassSectionCard(
                title: s.budgetLimits,
                accentTint: AstralithColors.skyCyan,
                child: Column(
                  children: state.cards.map((card) {
                    final spentDisplay = CurrencyFormatter.convert(
                      amount: state.monthlySpendingForCard(card),
                      fromCurrency: card.currency,
                      toCurrency: state.displayCurrency,
                    );
                    final limitDisplay = card.monthlyLimit != null
                        ? CurrencyFormatter.convert(
                            amount: card.monthlyLimit!,
                            fromCurrency: card.currency,
                            toCurrency: state.displayCurrency,
                          )
                        : null;
                    final ratio = (limitDisplay != null && limitDisplay > 0)
                        ? (spentDisplay / limitDisplay)
                        : 0.0;
                    final isExceeded = ratio >= 1.0;
                    final isWarning = ratio >= 0.8 && !isExceeded;

                    final barColors = isExceeded
                        ? const [AstralithColors.errorRed, Color(0xFFFF7A59)]
                        : isWarning
                            ? const [
                                AstralithColors.warningAmber,
                                AstralithColors.solarYellow,
                              ]
                            : [card.colorTheme.primary, card.colorTheme.secondary];

                    return Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    width: 10,
                                    height: 10,
                                    decoration: BoxDecoration(
                                      color: card.colorTheme.primary,
                                      shape: BoxShape.circle,
                                      boxShadow: [
                                        BoxShadow(
                                          color: card.colorTheme.primary
                                              .withOpacity(0.5),
                                          blurRadius: 6,
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    card.label,
                                    style: const TextStyle(
                                      color: AstralithColors.pureWhite,
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  if (isExceeded || isWarning) ...[
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 7,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: (isExceeded
                                                ? AstralithColors.errorRed
                                                : AstralithColors.warningAmber)
                                            .withOpacity(0.2),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        '${(ratio * 100).round()}%',
                                        style: TextStyle(
                                          color: isExceeded
                                              ? AstralithColors.errorRed
                                              : AstralithColors.warningAmber,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              Text(
                                limitDisplay != null
                                    ? '${CurrencyFormatter.formatInline(spentDisplay, currency: state.displayCurrency)} / ${CurrencyFormatter.formatInline(limitDisplay, currency: state.displayCurrency)}'
                                    : CurrencyFormatter.formatInline(
                                        spentDisplay,
                                        currency: state.displayCurrency,
                                      ),
                                style: AstralithTheme.numericStyle(
                                  fontSize: 12,
                                  color: AstralithColors.mutedDarkText,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          _GradientGlowBar(
                            fraction: ratio.clamp(0.0, 1.0),
                            colors: barColors,
                            height: 8,
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ),
              ),

              const SizedBox(height: 16),

              // 4. Spending by Card Luminous Gradient Bars
              _GlassSectionCard(
                title: s.spendingByCard,
                accentTint: AstralithColors.astralViolet,
                child: Column(
                  children: state.cards.map((card) {
                    final amt = cardTotals[card.id] ?? 0;
                    final share =
                        totalPeriodSpend > 0 ? (amt / totalPeriodSpend) : 0.0;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 96,
                            child: Text(
                              card.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: AstralithColors.pureWhite,
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          Expanded(
                            child: _GradientGlowBar(
                              fraction: share.clamp(0.0, 1.0),
                              colors: [
                                card.colorTheme.primary,
                                card.colorTheme.secondary,
                              ],
                              height: 9,
                            ),
                          ),
                          const SizedBox(width: 10),
                          SizedBox(
                            width: 72,
                            child: Text(
                              CurrencyFormatter.formatInline(
                                amt,
                                currency: state.displayCurrency,
                              ),
                              textAlign: TextAlign.right,
                              style: AstralithTheme.numericStyle(
                                fontSize: 12.5,
                                color: AstralithColors.pureWhite,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ),
              ),

              const SizedBox(height: 16),

              // 5. Phase 3: Recurring Bills Quick Entry Card
              SpringPressable(
                pressedScale: 0.97,
                enableHaptic: true,
                onTap: () {
                  Navigator.of(context).push(
                    AstralithPageRoute(
                      builder: (_) => const RecurringBillsScreen(),
                    ),
                  );
                },
                child: _GlassSectionCard(
                  title: s.recurringBills,
                  accentTint: AstralithColors.solarYellow,
                  child: Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              AstralithColors.solarYellow.withOpacity(0.28),
                              AstralithColors.warningAmber.withOpacity(0.14),
                            ],
                          ),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.autorenew_rounded,
                          color: AstralithColors.solarYellow,
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              CurrencyFormatter.formatInline(
                                state.monthlyRecurringCommitment,
                                currency: state.displayCurrency,
                              ),
                              style: AstralithTheme.numericStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${state.recurringBills.where((b) => b.isActive).length} · ${s.recurringSubtitle}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: AstralithColors.mutedDarkText,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Icon(
                        Icons.chevron_right_rounded,
                        color: AstralithColors.mutedDarkText,
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 16),

              // 6. Export Data (CSV & PDF - PRD 5.6.4)
              _GlassSectionCard(
                title: s.exportData,
                child: Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _isExporting
                            ? null
                            : () => _handleExport(false, state),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AstralithColors.pureWhite,
                          side: BorderSide(
                            color: Colors.white.withOpacity(0.16),
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        icon: const Icon(Icons.table_chart_rounded, size: 18),
                        label: Text(
                          s.exportCsv,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _isExporting
                            ? null
                            : () => _handleExport(true, state),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AstralithColors.pureWhite,
                          side: BorderSide(
                            color: Colors.white.withOpacity(0.16),
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        icon:
                            const Icon(Icons.picture_as_pdf_rounded, size: 18),
                        label: Text(
                          s.exportPdf,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _CashflowGlassPill extends StatelessWidget {
  const _CashflowGlassPill({
    required this.label,
    required this.amount,
    required this.currency,
    required this.accentStart,
    required this.accentEnd,
    required this.icon,
  });

  final String label;
  final double amount;
  final String currency;
  final Color accentStart;
  final Color accentEnd;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            accentStart.withOpacity(0.16),
            Colors.white.withOpacity(0.04),
          ],
        ),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: accentStart.withOpacity(0.28),
          width: 1,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              gradient: LinearGradient(colors: [accentStart, accentEnd]),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 17, color: AstralithColors.obsidianBg),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    color: AstralithColors.mutedDarkText,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    CurrencyFormatter.formatInline(amount, currency: currency),
                    style: AstralithTheme.numericStyle(
                      fontSize: 16,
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

class _GradientGlowBar extends StatelessWidget {
  const _GradientGlowBar({
    required this.fraction,
    required this.colors,
    this.height = 8,
  });

  final double fraction;
  final List<Color> colors;
  final double height;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final fillWidth =
            (constraints.maxWidth * fraction).clamp(fraction > 0 ? 10.0 : 0.0, constraints.maxWidth);
        return Container(
          height: height,
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.08),
            borderRadius: BorderRadius.circular(height),
          ),
          alignment: Alignment.centerLeft,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 420),
            curve: Curves.easeOutQuart,
            width: fillWidth,
            height: height,
            decoration: BoxDecoration(
              gradient: LinearGradient(colors: colors),
              borderRadius: BorderRadius.circular(height),
              boxShadow: [
                BoxShadow(
                  color: colors.first.withOpacity(0.45),
                  blurRadius: 8,
                  offset: const Offset(0, 1),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _PeriodPill extends StatelessWidget {
  const _PeriodPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: () {
          AstralithHaptics.light();
          onTap();
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 9),
          decoration: BoxDecoration(
            color: selected ? AstralithColors.pureWhite : Colors.transparent,
            borderRadius: BorderRadius.circular(20),
            boxShadow: selected
                ? [
                    BoxShadow(
                      color: Colors.white.withOpacity(0.22),
                      blurRadius: 10,
                    ),
                  ]
                : null,
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              color: selected
                  ? AstralithColors.obsidianBg
                  : AstralithColors.mutedDarkText,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}

/// Frosted Dark Glassmorphic Section Container with subtle corner tint & specular rim border
class _GlassSectionCard extends StatelessWidget {
  const _GlassSectionCard({
    required this.title,
    required this.child,
    this.subtitle,
    this.accentTint,
  });

  final String title;
  final String? subtitle;
  final Color? accentTint;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              (accentTint ?? Colors.white).withOpacity(
                accentTint != null ? 0.10 : 0.08,
              ),
              Colors.white.withOpacity(0.04),
              Colors.black.withOpacity(0.14),
            ],
            stops: const [0.0, 0.45, 1.0],
          ),
          borderRadius: BorderRadius.circular(26),
          border: Border.all(
            color: Colors.white.withOpacity(0.15),
            width: 1,
          ),
          boxShadow: const [
            BoxShadow(
              color: Color(0x38000000),
              blurRadius: 20,
              offset: Offset(0, 8),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: AstralithColors.pureWhite,
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (subtitle != null)
                  Text(
                    subtitle!,
                    style: const TextStyle(
                      color: AstralithColors.mutedDarkText,
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            child,
          ],
        ),
      ),
    );
  }
}
