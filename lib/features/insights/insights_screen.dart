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

/// Insights & Money Management Screen (PRD Section 5.6)
/// 1. Spending Breakdown (Donut per category + Bar per card, Weekly/Monthly/Yearly)
/// 2. Budget Limits per card (80% warning & 100% exceeded indicators)
/// 3. Quick Cash Logging (reuses inline calculator + swipe-to-confirm sheet)
/// 4. Export Data (CSV & PDF)
class InsightsScreen extends ConsumerStatefulWidget {
  const InsightsScreen({super.key});

  @override
  ConsumerState<InsightsScreen> createState() => _InsightsScreenState();
}

class _InsightsScreenState extends ConsumerState<InsightsScreen> {
  InsightsPeriod _period = InsightsPeriod.monthly;
  bool _isExporting = false;

  static const _categoryPalette = [
    AstralithColors.solarYellow,
    AstralithColors.mintEmerald,
    AstralithColors.skyCyan,
    AstralithColors.astralViolet,
    AstralithColors.novaCoral,
    AstralithColors.warningAmber,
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
    final periodExpenses = state.transactions
        .where(
          (tx) =>
              tx.type == TransactionType.expense &&
              _matchesPeriod(tx.createdAt),
        )
        .toList();

    // Category breakdown
    final categoryTotals = <String, double>{};
    double totalPeriodSpend = 0;
    for (final tx in periodExpenses) {
      final amt = CurrencyFormatter.convert(
        amount: tx.amount,
        fromCurrency: tx.currency,
        toCurrency: state.displayCurrency,
      );
      totalPeriodSpend += amt;
      categoryTotals.update(tx.category, (v) => v + amt, ifAbsent: () => amt);
    }
    final sortedCategories = categoryTotals.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    final donutSegments = <DonutSegment>[];
    for (int i = 0; i < sortedCategories.length; i++) {
      donutSegments.add(
        DonutSegment(
          label: sortedCategories[i].key,
          value: sortedCategories[i].value,
          color: _categoryPalette[i % _categoryPalette.length],
        ),
      );
    }

    // Per-card breakdown for selected period
    final cardTotals = <String, double>{};
    for (final tx in periodExpenses) {
      final amt = CurrencyFormatter.convert(
        amount: tx.amount,
        fromCurrency: tx.currency,
        toCurrency: state.displayCurrency,
      );
      cardTotals.update(tx.cardId, (v) => v + amt, ifAbsent: () => amt);
    }

    return Stack(
      children: [
        const Positioned.fill(
          child: AmbientAuroraBackdrop(
            primaryGlow: AstralithColors.mintEmerald,
            secondaryGlow: AstralithColors.astralViolet,
            intensity: 0.12,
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

            // Period Filter Pills (Weekly / Monthly / Yearly)
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: AstralithColors.glassFill,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: AstralithColors.glassBorder),
              ),
              child: Row(
                children: [
                  _PeriodPill(
                    label: s.periodWeekly,
                    selected: _period == InsightsPeriod.weekly,
                    onTap: () => setState(() => _period = InsightsPeriod.weekly),
                  ),
                  _PeriodPill(
                    label: s.periodMonthly,
                    selected: _period == InsightsPeriod.monthly,
                    onTap: () => setState(() => _period = InsightsPeriod.monthly),
                  ),
                  _PeriodPill(
                    label: s.periodYearly,
                    selected: _period == InsightsPeriod.yearly,
                    onTap: () => setState(() => _period = InsightsPeriod.yearly),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 18),

            // 1. Spending Breakdown Donut Card
            _GlassSectionCard(
              title: s.spendingBreakdown,
              child: Row(
                children: [
                  SpendingDonutChart(
                    segments: donutSegments,
                    totalAmount: totalPeriodSpend,
                    currency: state.displayCurrency,
                    centerSubtitle: s.spending,
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: donutSegments.isEmpty
                        ? Text(
                            s.noTransactions,
                            style: const TextStyle(
                              color: AstralithColors.mutedDarkText,
                            ),
                          )
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: donutSegments.take(5).map((seg) {
                              final pct = totalPeriodSpend > 0
                                  ? ((seg.value / totalPeriodSpend) * 100).round()
                                  : 0;
                              return Padding(
                                padding: const EdgeInsets.symmetric(vertical: 5),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 10,
                                      height: 10,
                                      decoration: BoxDecoration(
                                        color: seg.color,
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        seg.label,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: AstralithColors.pureWhite,
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      '$pct%',
                                      style: AstralithTheme.numericStyle(
                                        fontSize: 12,
                                        color: AstralithColors.mutedDarkText,
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            }).toList(),
                          ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // 2. Quick Cash Logging (PRD 5.6.3)
            _GlassSectionCard(
              title: s.quickCashLogging,
              child: Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () => _openQuickCashLog(TransferMode.cashExpense),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AstralithColors.pureWhite,
                        foregroundColor: AstralithColors.obsidianBg,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18),
                        ),
                      ),
                      icon: const Icon(Icons.remove_circle_outline_rounded, size: 18),
                      label: Text(
                        s.logCashExpense,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () => _openQuickCashLog(TransferMode.cashIncome),
                      style: ElevatedButton.styleFrom(
                        backgroundColor:
                            AstralithColors.vibrantGreen.withOpacity(0.18),
                        foregroundColor: AstralithColors.vibrantGreen,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18),
                          side: BorderSide(
                            color: AstralithColors.vibrantGreen.withOpacity(0.5),
                          ),
                        ),
                      ),
                      icon: const Icon(Icons.add_circle_outline_rounded, size: 18),
                      label: Text(
                        s.logCashIncome,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // 3. Budget Limits per Card (80% & 100% Warnings - PRD 5.6.2)
            _GlassSectionCard(
              title: s.budgetLimits,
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
                                fontSize: 12.5,
                                color: AstralithColors.mutedDarkText,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: LinearProgressIndicator(
                            value: ratio.clamp(0.0, 1.0),
                            minHeight: 7,
                            backgroundColor: Colors.white.withOpacity(0.1),
                            valueColor: AlwaysStoppedAnimation<Color>(
                              isExceeded
                                  ? AstralithColors.errorRed
                                  : isWarning
                                      ? AstralithColors.warningAmber
                                      : card.colorTheme.primary,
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

            // 4. Spending by Card Bars
            _GlassSectionCard(
              title: s.spendingByCard,
              child: Column(
                children: state.cards.map((card) {
                  final amt = cardTotals[card.id] ?? 0;
                  final share =
                      totalPeriodSpend > 0 ? (amt / totalPeriodSpend) : 0.0;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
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
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: LinearProgressIndicator(
                              value: share.clamp(0.0, 1.0),
                              minHeight: 8,
                              backgroundColor: Colors.white.withOpacity(0.08),
                              valueColor: AlwaysStoppedAnimation<Color>(
                                card.colorTheme.primary,
                              ),
                            ),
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
                child: Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: AstralithColors.solarYellow.withOpacity(0.16),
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
                      onPressed:
                          _isExporting ? null : () => _handleExport(false, state),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AstralithColors.pureWhite,
                        side: const BorderSide(color: AstralithColors.glassBorder),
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
                      onPressed:
                          _isExporting ? null : () => _handleExport(true, state),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AstralithColors.pureWhite,
                        side: const BorderSide(color: AstralithColors.glassBorder),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      icon: const Icon(Icons.picture_as_pdf_rounded, size: 18),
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

class _GlassSectionCard extends StatelessWidget {
  const _GlassSectionCard({
    required this.title,
    required this.child,
  });

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AstralithColors.glassFill,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AstralithColors.glassBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              color: AstralithColors.pureWhite,
              fontSize: 15.5,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }
}
