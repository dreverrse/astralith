import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/astralith_colors.dart';
import '../../core/theme/astralith_theme.dart';
import '../../core/utils/currency_formatter.dart';
import '../../core/utils/haptics.dart';
import '../../core/widgets/ambient_aurora_backdrop.dart';
import '../../core/widgets/astralith_icon.dart';
import '../../core/widgets/astralith_page_route.dart';
import '../../core/widgets/smooth_segmented_control.dart';
import '../../data/models/transaction_record.dart';
import '../../services/export_service.dart';
import '../../state/astralith_providers.dart';
import '../debts/debts_screen.dart';
import '../goals/savings_goals_screen.dart';
import '../recurring/recurring_bills_screen.dart';
import '../scanner/receipt_scanner_sheet.dart';
import '../transfer/send_request_sheet.dart';
import 'widgets/spending_donut_chart.dart';

enum InsightsPeriod { weekly, monthly, yearly }

/// Clean, Responsive Glassmorphic & Gradient Insights Screen (ZERO neon glow, v1.5.0)
class InsightsScreen extends ConsumerStatefulWidget {
  const InsightsScreen({
    super.key,
    this.toolsKey,
  });

  final Key? toolsKey;

  @override
  ConsumerState<InsightsScreen> createState() => _InsightsScreenState();
}

class _InsightsScreenState extends ConsumerState<InsightsScreen> {
  InsightsPeriod _period = InsightsPeriod.monthly;
  int? _selectedCategoryIndex;
  bool _isExporting = false;

  static const List<(Color, Color)> _gradientPalette = [
    (AstralithColors.solarYellow, Color(0xFFE5A910)),
    (AstralithColors.mintEmerald, Color(0xFF14B88A)),
    (AstralithColors.skyCyan, Color(0xFF2B7CE9)),
    (AstralithColors.astralViolet, Color(0xFF7B4AE2)),
    (AstralithColors.novaCoral, Color(0xFFE05263)),
    (AstralithColors.warningAmber, Color(0xFFE07A2F)),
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
          languageCode: state.user.languageCode,
        );
      } else {
        await ExportService.exportCsv(
          transactions: filtered,
          cardsById: state.cardsById,
          displayCurrency: state.displayCurrency,
          languageCode: state.user.languageCode,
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
    final periodTxs =
        state.transactions.where((tx) => _matchesPeriod(tx.createdAt)).toList();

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
          label: s.categoryLabel(sortedCategories[i].key),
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

    final unpaidDebtsCount =
        state.debtRecords.where((d) => !d.isSettled).length;
    final totalOpenDebtsAmount =
        state.totalPayableRemainingDisplay + state.totalReceivableRemainingDisplay;

    return Stack(
      children: [
        const Positioned.fill(child: AmbientAuroraBackdrop()),
        SafeArea(
          bottom: false,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 120),
            children: [
              // Title (clean, single editorial header without duplicate action pills)
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  s.insightsTitle,
                  maxLines: 1,
                  style: const TextStyle(
                    color: AstralithColors.pureWhite,
                    fontSize: 28,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // Smooth Sliding Period Selector (Weekly / Monthly / Yearly)
              SmoothSegmentedControl(
                labels: [s.periodWeekly, s.periodMonthly, s.periodYearly],
                selectedIndex: _period.index,
                onChanged: (idx) => setState(() {
                  _period = InsightsPeriod.values[idx];
                  _selectedCategoryIndex = null;
                }),
              ),

              const SizedBox(height: 14),

              // Income vs Spending Clean Summary Cards
              Row(
                children: [
                  Expanded(
                    child: _CashflowCard(
                      label: s.totalIncome,
                      amount: totalPeriodIncome,
                      currency: state.displayCurrency,
                      languageCode: state.user.languageCode,
                      accentColor: AstralithColors.vibrantGreen,
                      icon: AwesomeIcon.receive,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _CashflowCard(
                      label: s.spending,
                      amount: totalPeriodSpend,
                      currency: state.displayCurrency,
                      languageCode: state.user.languageCode,
                      accentColor: AstralithColors.solarYellow,
                      icon: AwesomeIcon.send,
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 14),

              // Financial Tools: Savings Goals, Debts & Receivables, Offline OCR Receipt Scanner
              Row(
                key: widget.toolsKey,
                children: [
                  Expanded(
                    child: _FinancialToolCard(
                      title: s.savingsGoals,
                      amountText: CurrencyFormatter.formatInline(
                        state.totalSavingsSavedDisplay,
                        currency: state.displayCurrency,
                        languageCode: state.user.languageCode,
                        compact: true,
                      ),
                      subtitle: s.activeGoalsCount(state.savingsGoals.length),
                      icon: AwesomeIcon.sparkle,
                      accentColor: AstralithColors.vibrantGreen,
                      onTap: () {
                        AstralithHaptics.light();
                        Navigator.of(context).push(
                          AstralithPageRoute(
                            builder: (_) => const SavingsGoalsScreen(),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _FinancialToolCard(
                      title: s.debtsAndLoans,
                      amountText: CurrencyFormatter.formatInline(
                        totalOpenDebtsAmount,
                        currency: state.displayCurrency,
                        languageCode: state.user.languageCode,
                        compact: true,
                      ),
                      subtitle: s.activeDebtsCount(unpaidDebtsCount),
                      icon: AwesomeIcon.people,
                      accentColor: AstralithColors.skyCyan,
                      onTap: () {
                        AstralithHaptics.light();
                        Navigator.of(context).push(
                          AstralithPageRoute(
                            builder: (_) => const DebtsScreen(),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 10),

              // 1-Tap Offline OCR Receipt Scanner Bar
              Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: BorderRadius.circular(22),
                  onTap: () {
                    AstralithHaptics.light();
                    showModalBottomSheet(
                      context: context,
                      isScrollControlled: true,
                      backgroundColor: Colors.transparent,
                      builder: (_) => const ReceiptScannerSheet(),
                    );
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 15,
                      vertical: 13,
                    ),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          Color.alphaBlend(
                            AstralithColors.solarYellow.withOpacity(0.11),
                            const Color(0xFF1F1F25),
                          ),
                          const Color(0xFF16161A),
                        ],
                      ),
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(
                        color: AstralithColors.solarYellow.withOpacity(0.26),
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: AstralithColors.solarYellow.withOpacity(0.16),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color:
                                  AstralithColors.solarYellow.withOpacity(0.28),
                            ),
                          ),
                          alignment: Alignment.center,
                          child: const AstralithIcon(
                            AwesomeIcon.receipt,
                            size: 19,
                            color: AstralithColors.solarYellow,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                s.scanReceipt,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: AstralithColors.pureWhite,
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                s.scanReceiptSubtitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: AstralithColors.mutedDarkText,
                                  fontSize: 11.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          width: 26,
                          height: 26,
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.06),
                            shape: BoxShape.circle,
                          ),
                          alignment: Alignment.center,
                          child: const AstralithIcon(
                            AwesomeIcon.arrowRight,
                            size: 14,
                            color: AstralithColors.mutedDarkText,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 14),

              // 1. Clean Gradient Donut Chart + Properly Aligned Category Breakdown Table
              _GlassSectionCard(
                title: s.spendingBreakdown,
                subtitle: donutSegments.isNotEmpty ? s.tapCategoryHint : null,
                child: Column(
                  children: [
                    Center(
                      child: SpendingDonutChart(
                        segments: donutSegments,
                        totalAmount: totalPeriodSpend,
                        currency: state.displayCurrency,
                        languageCode: state.user.languageCode,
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
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Text(
                          s.noTransactions,
                          style: const TextStyle(
                            color: AstralithColors.mutedDarkText,
                          ),
                        ),
                      )
                    else
                      Column(
                        children: List.generate(
                          donutSegments.length.clamp(0, 6),
                          (i) {
                            final seg = donutSegments[i];
                            final pct = totalPeriodSpend > 0
                                ? ((seg.value / totalPeriodSpend) * 100).round()
                                : 0;
                            final selected = _selectedCategoryIndex == i;

                            return InkWell(
                              onTap: () {
                                AstralithHaptics.light();
                                setState(() {
                                  _selectedCategoryIndex = selected ? null : i;
                                });
                              },
                              borderRadius: BorderRadius.circular(14),
                              child: Container(
                                margin: const EdgeInsets.only(bottom: 6),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: selected
                                      ? Colors.white.withOpacity(0.10)
                                      : Colors.white.withOpacity(0.03),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: selected
                                        ? seg.color.withOpacity(0.65)
                                        : Colors.white.withOpacity(0.06),
                                  ),
                                ),
                                child: Row(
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
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        seg.label,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: AstralithColors.pureWhite,
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      CurrencyFormatter.formatInline(
                                        seg.value,
                                        currency: state.displayCurrency,
                                        languageCode: state.user.languageCode,
                                        compact: true,
                                      ),
                                      style: AstralithTheme.numericStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                        color: AstralithColors.pureWhite,
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    SizedBox(
                                      width: 36,
                                      child: Text(
                                        '$pct%',
                                        textAlign: TextAlign.right,
                                        style: AstralithTheme.numericStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w700,
                                          color: seg.color,
                                        ),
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

              const SizedBox(height: 14),

              // 2. Quick Cash Logging
              _GlassSectionCard(
                title: s.quickCashLogging,
                child: Row(
                  children: [
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () =>
                            _openQuickCashLog(TransferMode.cashExpense),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AstralithColors.pureWhite,
                          foregroundColor: AstralithColors.obsidianBg,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 14,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const AstralithIcon(
                                AwesomeIcon.minusCircle,
                                size: 17,
                                color: AstralithColors.obsidianBg,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                s.logCashExpense,
                                maxLines: 1,
                                softWrap: false,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () =>
                            _openQuickCashLog(TransferMode.cashIncome),
                        style: ElevatedButton.styleFrom(
                          backgroundColor:
                              AstralithColors.vibrantGreen.withOpacity(0.16),
                          foregroundColor: AstralithColors.vibrantGreen,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 14,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                            side: BorderSide(
                              color: AstralithColors.vibrantGreen
                                  .withOpacity(0.45),
                            ),
                          ),
                        ),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const AstralithIcon(
                                AwesomeIcon.addCircle,
                                size: 17,
                                color: AstralithColors.vibrantGreen,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                s.logCashIncome,
                                maxLines: 1,
                                softWrap: false,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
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

              const SizedBox(height: 14),

              // 3. Budget Limits per Card (Clean Responsive Layout + Gradient Bar, NO Neon)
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

                    final barColors = isExceeded
                        ? const [AstralithColors.errorRed, Color(0xFFE05263)]
                        : isWarning
                            ? const [
                                AstralithColors.warningAmber,
                                AstralithColors.solarYellow,
                              ]
                            : [
                                card.colorTheme.primary,
                                card.colorTheme.secondary,
                              ];

                    return Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 9,
                                height: 9,
                                decoration: BoxDecoration(
                                  color: card.colorTheme.primary,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  card.label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: AstralithColors.pureWhite,
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              if (isExceeded || isWarning) ...[
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: (isExceeded
                                            ? AstralithColors.errorRed
                                            : AstralithColors.warningAmber)
                                        .withOpacity(0.18),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    '${(ratio * 100).round()}%',
                                    style: TextStyle(
                                      color: isExceeded
                                          ? AstralithColors.errorRed
                                          : AstralithColors.warningAmber,
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ],
                              const SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  limitDisplay != null
                                      ? '${CurrencyFormatter.formatInline(spentDisplay, currency: state.displayCurrency, languageCode: state.user.languageCode, compact: true)} / ${CurrencyFormatter.formatInline(limitDisplay, currency: state.displayCurrency, languageCode: state.user.languageCode, compact: true)}'
                                      : CurrencyFormatter.formatInline(
                                          spentDisplay,
                                          currency: state.displayCurrency,
                                          languageCode: state.user.languageCode,
                                          compact: true,
                                        ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  textAlign: TextAlign.right,
                                  style: AstralithTheme.numericStyle(
                                    fontSize: 11.5,
                                    color: AstralithColors.mutedDarkText,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          _CleanGradientBar(
                            fraction: ratio.clamp(0.0, 1.0),
                            colors: barColors,
                            height: 7,
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ),
              ),

              const SizedBox(height: 14),

              // 4. Spending by Card (Clean Responsive Alignment)
              _GlassSectionCard(
                title: s.spendingByCard,
                child: Column(
                  children: state.cards.map((card) {
                    final amt = cardTotals[card.id] ?? 0;
                    final share =
                        totalPeriodSpend > 0 ? (amt / totalPeriodSpend) : 0.0;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Column(
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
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
                              const SizedBox(width: 10),
                              Text(
                                CurrencyFormatter.formatInline(
                                  amt,
                                  currency: state.displayCurrency,
                                  languageCode: state.user.languageCode,
                                  compact: true,
                                ),
                                style: AstralithTheme.numericStyle(
                                  fontSize: 12.5,
                                  color: AstralithColors.pureWhite,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          _CleanGradientBar(
                            fraction: share.clamp(0.0, 1.0),
                            colors: [
                              card.colorTheme.primary,
                              card.colorTheme.secondary,
                            ],
                            height: 7,
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ),
              ),

              const SizedBox(height: 14),

              // 5. Recurring Bills Entry Card (Cohesive Gradient Glass + Responsive Layout)
              Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: BorderRadius.circular(24),
                  onTap: () {
                    AstralithHaptics.light();
                    Navigator.of(context).push(
                      AstralithPageRoute(
                        builder: (_) => const RecurringBillsScreen(),
                      ),
                    );
                  },
                  child: Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          Color.alphaBlend(
                            AstralithColors.solarYellow.withOpacity(0.11),
                            const Color(0xFF1F1F25),
                          ),
                          const Color(0xFF16161A),
                        ],
                      ),
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(
                        color: AstralithColors.solarYellow.withOpacity(0.24),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                s.recurringBills,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: AstralithColors.pureWhite,
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: AstralithColors.solarYellow
                                    .withOpacity(0.15),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                '${state.recurringBills.where((b) => b.isActive).length} ${s.activeLabel}',
                                style: const TextStyle(
                                  color: AstralithColors.solarYellow,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Container(
                              width: 42,
                              height: 42,
                              decoration: BoxDecoration(
                                color: AstralithColors.solarYellow
                                    .withOpacity(0.16),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: AstralithColors.solarYellow
                                      .withOpacity(0.28),
                                ),
                              ),
                              alignment: Alignment.center,
                              child: const AstralithIcon(
                                AwesomeIcon.repeat,
                                color: AstralithColors.solarYellow,
                                size: 20,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  FittedBox(
                                    fit: BoxFit.scaleDown,
                                    alignment: Alignment.centerLeft,
                                    child: Text(
                                      CurrencyFormatter.formatInline(
                                        state.monthlyRecurringCommitment,
                                        currency: state.displayCurrency,
                                        languageCode: state.user.languageCode,
                                        compact: true,
                                      ),
                                      maxLines: 1,
                                      style: AstralithTheme.numericStyle(
                                        fontSize: 17,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    s.recurringSubtitle,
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
                            const SizedBox(width: 8),
                            Container(
                              width: 28,
                              height: 28,
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.06),
                                shape: BoxShape.circle,
                              ),
                              alignment: Alignment.center,
                              child: const AstralithIcon(
                                AwesomeIcon.arrowRight,
                                size: 15,
                                color: AstralithColors.mutedDarkText,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 14),

              // 6. Export Data (CSV & PDF)
              _GlassSectionCard(
                title: s.exportData,
                child: Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _isExporting
                            ? null
                            : () => _handleExport(false, state),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AstralithColors.pureWhite,
                          side: BorderSide(
                            color: Colors.white.withOpacity(0.14),
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 14,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const AstralithIcon(
                                AwesomeIcon.exportCsv,
                                size: 17,
                                color: AstralithColors.pureWhite,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                s.exportCsv,
                                maxLines: 1,
                                softWrap: false,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _isExporting
                            ? null
                            : () => _handleExport(true, state),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AstralithColors.pureWhite,
                          side: BorderSide(
                            color: Colors.white.withOpacity(0.14),
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 14,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const AstralithIcon(
                                AwesomeIcon.exportDoc,
                                size: 17,
                                color: AstralithColors.pureWhite,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                s.exportPdf,
                                maxLines: 1,
                                softWrap: false,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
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
            ],
          ),
        ),
      ],
    );
  }
}

class _CashflowCard extends StatelessWidget {
  const _CashflowCard({
    required this.label,
    required this.amount,
    required this.currency,
    this.languageCode = 'en',
    required this.accentColor,
    required this.icon,
  });

  final String label;
  final double amount;
  final String currency;
  final String languageCode;
  final Color accentColor;
  final AwesomeIcon icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF202025), Color(0xFF17171B)],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withOpacity(0.10)),
      ),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: accentColor.withOpacity(0.16),
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: AstralithIcon(icon, size: 17, color: accentColor),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AstralithColors.mutedDarkText,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 2),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    CurrencyFormatter.formatInline(
                      amount,
                      currency: currency,
                      languageCode: languageCode,
                      compact: true,
                    ),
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

/// Crisp gradient progress bar (zero neon shadow)
class _CleanGradientBar extends StatelessWidget {
  const _CleanGradientBar({
    required this.fraction,
    required this.colors,
    this.height = 7,
  });

  final double fraction;
  final List<Color> colors;
  final double height;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final fillWidth = (constraints.maxWidth * fraction)
            .clamp(fraction > 0 ? 8.0 : 0.0, constraints.maxWidth);
        return Container(
          height: height,
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.08),
            borderRadius: BorderRadius.circular(height),
          ),
          alignment: Alignment.centerLeft,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 320),
            curve: Curves.easeOutCubic,
            width: fillWidth,
            height: height,
            decoration: BoxDecoration(
              gradient: LinearGradient(colors: colors),
              borderRadius: BorderRadius.circular(height),
            ),
          ),
        );
      },
    );
  }
}

/// Clean Matte Glassmorphic Section Container (zero neon glow, responsive header)
class _GlassSectionCard extends StatelessWidget {
  const _GlassSectionCard({
    required this.title,
    required this.child,
    this.subtitle,
  });

  final String title;
  final String? subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF202025), Color(0xFF18181C)],
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: Colors.white.withOpacity(0.10),
          width: 1,
        ),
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
          if (subtitle != null) ...[
            const SizedBox(height: 2),
            Text(
              subtitle!,
              style: const TextStyle(
                color: AstralithColors.mutedDarkText,
                fontSize: 11.5,
              ),
            ),
          ],
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }
}

class _FinancialToolCard extends StatelessWidget {
  const _FinancialToolCard({
    required this.title,
    required this.amountText,
    required this.subtitle,
    required this.icon,
    required this.accentColor,
    required this.onTap,
  });

  final String title;
  final String amountText;
  final String subtitle;
  final AwesomeIcon icon;
  final Color accentColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 155;
        final pad = compact ? 12.0 : 15.0;
        final badgeSize = compact ? 32.0 : 36.0;
        final iconSize = compact ? 16.0 : 18.0;

        return Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(22),
            onTap: onTap,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(22),
              child: Container(
                padding: EdgeInsets.all(pad),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Color.alphaBlend(
                        accentColor.withOpacity(0.11),
                        const Color(0xFF1F1F25),
                      ),
                      const Color(0xFF16161A),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(
                    color: accentColor.withOpacity(0.24),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: badgeSize,
                          height: badgeSize,
                          decoration: BoxDecoration(
                            color: accentColor.withOpacity(0.18),
                            borderRadius: BorderRadius.circular(11),
                            border: Border.all(
                              color: accentColor.withOpacity(0.26),
                            ),
                          ),
                          alignment: Alignment.center,
                          child: AstralithIcon(
                            icon,
                            size: iconSize,
                            color: accentColor,
                          ),
                        ),
                        const Spacer(),
                        Container(
                          width: 24,
                          height: 24,
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.06),
                            shape: BoxShape.circle,
                          ),
                          alignment: Alignment.center,
                          child: const AstralithIcon(
                            AwesomeIcon.arrowRight,
                            size: 13,
                            color: AstralithColors.mutedDarkText,
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: compact ? 10 : 12),
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: AstralithColors.pureWhite,
                        fontSize: compact ? 12.5 : 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        amountText,
                        maxLines: 1,
                        style: AstralithTheme.numericStyle(
                          fontSize: compact ? 14.5 : 16,
                          fontWeight: FontWeight.w800,
                          color: accentColor,
                        ),
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: AstralithColors.mutedDarkText,
                        fontSize: compact ? 10.5 : 11.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
