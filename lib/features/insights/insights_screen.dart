import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/astralith_colors.dart';
import '../../core/theme/astralith_theme.dart';
import '../../core/utils/currency_formatter.dart';
import '../../core/utils/haptics.dart';
import '../../core/widgets/ambient_aurora_backdrop.dart';
import '../../core/widgets/astralith_icon.dart';
import '../../core/widgets/astralith_page_route.dart';
import '../../core/widgets/merchant_avatar.dart';
import '../../core/widgets/smooth_segmented_control.dart';
import '../../services/daily_limit_service.dart';
import '../../services/export_service.dart';
import '../../services/privacy_mode_service.dart';
import '../../state/astralith_providers.dart';
import '../calendar/cashflow_calendar_screen.dart';
import '../debts/debts_screen.dart';
import '../goals/savings_goals_screen.dart';
import '../portfolio/portfolio_screen.dart';
import '../recurring/recurring_bills_screen.dart';
import '../split_bill/split_bill_screen.dart';
import 'financial_health_calculator.dart';
import 'widgets/daily_limit_sheet.dart';
import 'widgets/financial_health_card.dart';
import 'widgets/spending_donut_chart.dart';
import 'widgets/spending_heatmap_card.dart';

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
  int _viewMode = 0; // 0 = Spending, 1 = Budget, 2 = Heatmap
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
      if (tx.isConsumptionExpense) {
        totalPeriodSpend += amt;
        categoryTotals.update(tx.category, (v) => v + amt, ifAbsent: () => amt);
        cardTotals.update(tx.cardId, (v) => v + amt, ifAbsent: () => amt);
      } else if (tx.isRealIncome) {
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

    // Monthly Financial Health Score & Safe-to-Spend Metrics (always current month)
    final now = DateTime.now();
    double currentMonthIncome = 0;
    double currentMonthSpend = 0;
    for (final tx in state.transactions) {
      if (tx.createdAt.year == now.year && tx.createdAt.month == now.month) {
        final amt = CurrencyFormatter.convert(
          amount: tx.amount,
          fromCurrency: tx.currency,
          toCurrency: state.displayCurrency,
        );
        if (tx.isRealIncome) {
          currentMonthIncome += amt;
        } else if (tx.isConsumptionExpense) {
          currentMonthSpend += amt;
        }
      }
    }
    double totalMonthlyBudget = 0;
    for (final c in state.cards) {
      if (!c.isActive || c.monthlyLimit == null || c.monthlyLimit! <= 0) {
        continue;
      }
      totalMonthlyBudget += CurrencyFormatter.convert(
        amount: c.monthlyLimit!,
        fromCurrency: c.currency,
        toCurrency: state.displayCurrency,
      );
    }
    double unpaidBillsThisMonth = 0;
    for (final b in state.recurringBills) {
      if (!b.isActive || b.isPaidForDate(now)) continue;
      unpaidBillsThisMonth += CurrencyFormatter.convert(
        amount: b.amount,
        fromCurrency: b.currency,
        toCurrency: state.displayCurrency,
      );
    }
    final emergencyCfg = ref.watch(emergencyFundProvider);
    final hasActiveLinkedEmergencyCard = emergencyCfg.isLinkedToWallet &&
        state.cardsById.containsKey(emergencyCfg.linkedCardId);
    final standaloneEmergencyDisplay = emergencyCfg.standaloneBalanceInCurrency(
      state.displayCurrency,
      hasActiveLinkedCard: hasActiveLinkedEmergencyCard,
    );
    final totalSavingsWithEmergency =
        state.totalSavingsSavedDisplay + standaloneEmergencyDisplay;

    final healthMetrics = FinancialHealthCalculator.compute(
      monthlyIncome: currentMonthIncome,
      monthlySpending: currentMonthSpend,
      totalActiveBalance: state.totalActiveBalance,
      totalMonthlyBudget: totalMonthlyBudget,
      totalPayableRemaining: state.totalPayableRemainingDisplay,
      totalSavingsSaved: totalSavingsWithEmergency,
      unpaidBillsThisMonth: unpaidBillsThisMonth,
      now: now,
    );
    final privacyMode = ref.watch(privacyModeProvider);
    final holdings = ref.watch(portfolioProvider);
    final marketSnap = ref.watch(marketTickerProvider).snapshot;
    final isId = state.user.languageCode == 'id';
    final p = AstralithPalette.of(context);
    double portfolioIdr = 0;
    for (final h in holdings) {
      portfolioIdr += h.currentValueIdr(marketSnap);
    }
    final portfolioDisplay = CurrencyFormatter.convert(
      amount: portfolioIdr,
      fromCurrency: 'IDR',
      toCurrency: state.displayCurrency,
    );

    // Today's spending & period daily average for the 3-column compact metric card (Ref Image 3)
    double todaySpend = 0;
    int todayTxCount = 0;
    for (final tx in state.transactions) {
      if (!tx.isConsumptionExpense) continue;
      if (tx.createdAt.year == now.year &&
          tx.createdAt.month == now.month &&
          tx.createdAt.day == now.day) {
        todaySpend += CurrencyFormatter.convert(
          amount: tx.amount,
          fromCurrency: tx.currency,
          toCurrency: state.displayCurrency,
        );
        todayTxCount++;
      }
    }
    final periodDaysElapsed = switch (_period) {
      InsightsPeriod.weekly => 7,
      InsightsPeriod.monthly => healthMetrics.daysElapsed,
      InsightsPeriod.yearly =>
          now.difference(DateTime(now.year, 1, 1)).inDays + 1,
    };
    final periodDailyAvg =
        periodDaysElapsed > 0 ? totalPeriodSpend / periodDaysElapsed : 0.0;

    String fmtAmt(double v, {bool compact = true}) {
      if (privacyMode) {
        return PrivacyModeService.maskedAmount(state.displayCurrency);
      }
      return CurrencyFormatter.formatInline(
        v,
        currency: state.displayCurrency,
        languageCode: state.user.languageCode,
        compact: compact,
      );
    }

    return Stack(
      children: [
        const Positioned.fill(child: AmbientAuroraBackdrop()),
        SafeArea(
          bottom: false,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 124),
            children: [
              // 1. Clean Editorial Header + Quick Bills Shortcut Pill
              Row(
                children: [
                  Expanded(
                    child: Text(
                      _viewMode == 0
                          ? (isId ? 'Pengeluaran' : 'Spending')
                          : _viewMode == 1
                              ? (isId ? 'Budget' : 'Budget')
                              : (isId ? 'Peta Harian' : 'Heatmap'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AstralithTheme.displayStyle(
                        color: p.ink,
                        fontSize: 28,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.8,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Material(
                    color: p.surface,
                    borderRadius: BorderRadius.circular(20),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(20),
                      onTap: () {
                        AstralithHaptics.light();
                        Navigator.of(context).push(
                          AstralithPageRoute(
                            builder: (_) => const RecurringBillsScreen(),
                          ),
                        );
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: p.border),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const AstralithIcon(
                              AwesomeIcon.calendarBill,
                              size: 14,
                              color: AstralithColors.astralViolet,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              isId ? 'Tagihan' : 'Bills',
                              style: TextStyle(
                                color: p.ink,
                                fontSize: 12,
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

              const SizedBox(height: 12),

              // 2. Mode Switcher (Spending | Budget | Heatmap)
              SmoothSegmentedControl(
                height: 40,
                labels: isId
                    ? const ['Pengeluaran', 'Budget', 'Heatmap']
                    : const ['Spending', 'Budget', 'Heatmap'],
                selectedIndex: _viewMode,
                onChanged: (idx) => setState(() => _viewMode = idx),
              ),

              if (_viewMode == 0) ...[
                const SizedBox(height: 14),

                // Donut Chart with Period Toggle Pill right next to "Rincian Pengeluaran"
                _GlassSectionCard(
                  title: s.spendingBreakdown,
                  subtitle: donutSegments.isNotEmpty ? s.tapCategoryHint : null,
                  trailing: PopupMenuButton<InsightsPeriod>(
                    initialValue: _period,
                    tooltip: isId ? 'Pilih periode' : 'Select period',
                    color: p.surface,
                    elevation: 6,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                      side: BorderSide(color: p.borderStrong),
                    ),
                    onSelected: (next) {
                      AstralithHaptics.light();
                      setState(() {
                        _period = next;
                        _selectedCategoryIndex = null;
                      });
                    },
                    itemBuilder: (_) {
                      final opts = <(InsightsPeriod, String)>[
                        (InsightsPeriod.weekly, s.periodWeekly),
                        (InsightsPeriod.monthly, s.periodMonthly),
                        (InsightsPeriod.yearly, s.periodYearly),
                      ];
                      return opts.map((opt) {
                        final active = _period == opt.$1;
                        return PopupMenuItem<InsightsPeriod>(
                          value: opt.$1,
                          height: 40,
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  opt.$2,
                                  style: TextStyle(
                                    color: p.ink,
                                    fontSize: 13,
                                    fontWeight: active
                                        ? FontWeight.w800
                                        : FontWeight.w600,
                                  ),
                                ),
                              ),
                              if (active)
                                Icon(
                                  Icons.check_rounded,
                                  size: 16,
                                  color: p.positiveGreen,
                                ),
                            ],
                          ),
                        );
                      }).toList();
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: p.surfaceElevated,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: p.borderStrong),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            switch (_period) {
                              InsightsPeriod.weekly => s.periodWeekly,
                              InsightsPeriod.monthly => s.periodMonthly,
                              InsightsPeriod.yearly => s.periodYearly,
                            },
                            style: TextStyle(
                              color: p.ink,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(width: 3),
                          Icon(
                            Icons.keyboard_arrow_down_rounded,
                            size: 17,
                            color: p.inkSecondary,
                          ),
                        ],
                      ),
                    ),
                  ),
                  child: Column(
                    children: [
                      Center(
                        child: SpendingDonutChart(
                          segments: donutSegments,
                          totalAmount: totalPeriodSpend,
                          currency: state.displayCurrency,
                          languageCode: state.user.languageCode,
                          centerSubtitle: isId ? 'Total' : 'Total',
                          selectedIndex: _selectedCategoryIndex,
                          onSelectSegment: (idx) => setState(() {
                            _selectedCategoryIndex =
                                _selectedCategoryIndex == idx ? null : idx;
                          }),
                          onTapCenter: () {
                            if (_selectedCategoryIndex != null) {
                              AstralithHaptics.light();
                              setState(() => _selectedCategoryIndex = null);
                            }
                          },
                        ),
                      ),
                      const SizedBox(height: 12),
                      if (donutSegments.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Text(
                            s.noTransactions,
                            style: TextStyle(color: p.inkSecondary),
                          ),
                        )
                      else
                        Column(
                          children: List.generate(
                            donutSegments.length.clamp(0, 6),
                            (i) {
                              final seg = donutSegments[i];
                              final pct = totalPeriodSpend > 0
                                  ? ((seg.value / totalPeriodSpend) * 100)
                                      .round()
                                  : 0;
                              final selected = _selectedCategoryIndex == i;

                              return InkWell(
                                onTap: () {
                                  AstralithHaptics.light();
                                  setState(() {
                                    _selectedCategoryIndex =
                                        selected ? null : i;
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
                                        ? seg.color.withOpacity(
                                            p.isDark ? 0.16 : 0.12,
                                          )
                                        : p.surfaceElevated,
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: selected
                                          ? seg.color.withOpacity(0.65)
                                          : p.border,
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Builder(
                                        builder: (_) {
                                          final rawCat =
                                              sortedCategories[i].key;
                                          final visual =
                                              MerchantAvatar.visualFor(
                                            rawCat,
                                            rawCat,
                                          );
                                          return Container(
                                            width: 30,
                                            height: 30,
                                            decoration: BoxDecoration(
                                              color: seg.color.withOpacity(
                                                p.isDark ? 0.20 : 0.14,
                                              ),
                                              borderRadius:
                                                  BorderRadius.circular(10),
                                              border: Border.all(
                                                color: seg.color.withOpacity(
                                                  0.35,
                                                ),
                                              ),
                                            ),
                                            alignment: Alignment.center,
                                            child: Icon(
                                              visual?.icon ??
                                                  Icons.receipt_long_rounded,
                                              size: 16,
                                              color: seg.color,
                                            ),
                                          );
                                        },
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Text(
                                          seg.label,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: p.ink,
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      ConstrainedBox(
                                        constraints: const BoxConstraints(
                                          maxWidth: 116,
                                        ),
                                        child: FittedBox(
                                          fit: BoxFit.scaleDown,
                                          alignment: Alignment.centerRight,
                                          child: Text(
                                            fmtAmt(seg.value),
                                            maxLines: 1,
                                            style: AstralithTheme.numericStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w700,
                                              color: p.ink,
                                            ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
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

                const SizedBox(height: 12),

                // 3-Column Compact Metric Card (Today | Daily Average | Income — 100% overflow-safe)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 14,
                  ),
                  decoration: BoxDecoration(
                    color: p.surface,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: p.border),
                    boxShadow: p.cardShadow,
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: _CompactMetricCol(
                          label: isId ? 'Hari ini' : 'Today',
                          value: fmtAmt(todaySpend),
                          sub: isId
                              ? '$todayTxCount transaksi'
                              : '$todayTxCount items',
                          palette: p,
                        ),
                      ),
                      Container(
                        width: 1,
                        height: 44,
                        margin: const EdgeInsets.symmetric(horizontal: 8),
                        color: p.divider,
                      ),
                      Expanded(
                        child: _CompactMetricCol(
                          label: isId ? 'Rata-rata/hr' : 'Daily avg',
                          value: fmtAmt(periodDailyAvg),
                          sub: isId
                              ? '$periodDaysElapsed hari'
                              : '$periodDaysElapsed days',
                          palette: p,
                        ),
                      ),
                      Container(
                        width: 1,
                        height: 44,
                        margin: const EdgeInsets.symmetric(horizontal: 8),
                        color: p.divider,
                      ),
                      Expanded(
                        child: _CompactMetricCol(
                          label: isId ? 'Pemasukan' : 'Income',
                          value: fmtAmt(totalPeriodIncome),
                          valueColor: p.positiveGreen,
                          sub: isId ? 'Periode ini' : 'This period',
                          palette: p,
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 12),

                // Multi-color Wallet Proportion Bar (Ref Image 3 "By currency" / By wallet)
                if (totalPeriodSpend > 0) ...[
                  _GlassSectionCard(
                    title: s.spendingByCard,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: SizedBox(
                            height: 10,
                            child: Row(
                              children: state.cards.where((c) => (cardTotals[c.id] ?? 0) > 0).map((card) {
                                final amt = cardTotals[card.id] ?? 0;
                                final flex = ((amt / totalPeriodSpend) * 1000)
                                    .round()
                                    .clamp(1, 1000);
                                return Expanded(
                                  flex: flex,
                                  child: Container(
                                    margin: const EdgeInsets.only(right: 2),
                                    color: card.colorTheme.primary,
                                  ),
                                );
                              }).toList(),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 12,
                          runSpacing: 6,
                          children: state.cards
                              .where((c) => (cardTotals[c.id] ?? 0) > 0)
                              .map((card) {
                            final amt = cardTotals[card.id] ?? 0;
                            final pct =
                                ((amt / totalPeriodSpend) * 100).round();
                            return Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 8,
                                  height: 8,
                                  decoration: BoxDecoration(
                                    color: card.colorTheme.primary,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  '${card.label} $pct%',
                                  style: TextStyle(
                                    color: p.inkSecondary,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            );
                          }).toList(),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                ],

                // Financial Tools Shortcuts (preserve toolsKey for tutorial)
                Row(
                  key: widget.toolsKey,
                  children: [
                    Expanded(
                      child: _FinancialToolCard(
                        title: s.savingsGoals,
                        amountText: fmtAmt(totalSavingsWithEmergency),
                        subtitle: s.activeGoalsCount(state.savingsGoals.length),
                        icon: AwesomeIcon.piggyBank,
                        accentColor: p.positiveGreen,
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
                    const SizedBox(width: 10),
                    Expanded(
                      child: _FinancialToolCard(
                        title: s.debtsAndLoans,
                        amountText: fmtAmt(totalOpenDebtsAmount),
                        subtitle: s.activeDebtsCount(unpaidDebtsCount),
                        icon: AwesomeIcon.debtHandshake,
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

                Row(
                  children: [
                    Expanded(
                      child: _FinancialToolCard(
                        title: isId ? 'Portofolio' : 'Portfolio',
                        amountText: fmtAmt(portfolioDisplay),
                        subtitle: isId
                            ? '${holdings.length} aset live'
                            : '${holdings.length} live assets',
                        icon: AwesomeIcon.chartTrend,
                        accentColor: AstralithColors.solarYellowDeep,
                        onTap: () {
                          AstralithHaptics.light();
                          Navigator.of(context).push(
                            AstralithPageRoute(
                              builder: (_) => const PortfolioScreen(),
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _FinancialToolCard(
                        title: isId ? 'Patungan' : 'Split Bill',
                        amountText: isId ? 'Bagi Tagihan' : 'Split Fairly',
                        subtitle: isId
                            ? 'Pajak + Share WA'
                            : 'Tax + Share Chat',
                        icon: AwesomeIcon.splitBill,
                        accentColor: AstralithColors.astralViolet,
                        onTap: () {
                          AstralithHaptics.light();
                          Navigator.of(context).push(
                            AstralithPageRoute(
                              builder: (_) => const SplitBillScreen(),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 12),

                // Export Data (CSV & PDF)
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
                            foregroundColor: p.ink,
                            side: BorderSide(color: p.borderStrong),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 13,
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
                                AstralithIcon(
                                  AwesomeIcon.exportCsv,
                                  size: 16,
                                  color: p.ink,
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
                            foregroundColor: p.ink,
                            side: BorderSide(color: p.borderStrong),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 13,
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
                                AstralithIcon(
                                  AwesomeIcon.exportDoc,
                                  size: 16,
                                  color: p.ink,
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
              ] else if (_viewMode == 1) ...[
                const SizedBox(height: 14),

                // Daily Spending Limit Card (Editable in 1 tap, synced with Home & Notifications)
                Builder(
                  builder: (_) {
                    final dailyCfg = ref.watch(dailyLimitProvider);
                    final dailyStatus = DailyLimitStatus(
                      isActive: dailyCfg.isActive,
                      limitDisplay:
                          dailyCfg.amountInCurrency(state.displayCurrency),
                      spentToday: state.todaySpending,
                    );
                    return Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: p.surface,
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(color: p.border),
                        boxShadow: p.cardShadow,
                      ),
                      child: DailyLimitProgressStrip(
                        status: dailyStatus,
                        displayCurrency: state.displayCurrency,
                        languageCode: state.user.languageCode,
                        hideAmounts: privacyMode,
                        onTap: () {
                          AstralithHaptics.light();
                          showModalBottomSheet<void>(
                            context: context,
                            isScrollControlled: true,
                            backgroundColor: Colors.transparent,
                            builder: (_) => DailyLimitSheet(
                              suggestedDaily: healthMetrics.safeToSpendPerDay,
                            ),
                          );
                        },
                      ),
                    );
                  },
                ),

                const SizedBox(height: 14),

                // Budget Mode: Hero "Left to Spend" Pace Card (Reference Image 3 right)
                _BudgetPaceHeroCard(
                  metrics: healthMetrics,
                  totalBudget: totalMonthlyBudget > 0
                      ? totalMonthlyBudget
                      : (currentMonthSpend + healthMetrics.remainingSafePool),
                  monthlySpend: currentMonthSpend,
                  displayCurrency: state.displayCurrency,
                  languageCode: state.user.languageCode,
                  hideAmounts: privacyMode,
                ),

                const SizedBox(height: 14),

                // Financial Health Score 4-pillar card
                FinancialHealthCard(
                  metrics: healthMetrics,
                  displayCurrency: state.displayCurrency,
                  languageCode: state.user.languageCode,
                ),

                const SizedBox(height: 14),

                // Budget Limits per Card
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
                                    style: TextStyle(
                                      color: p.ink,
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
                                  child: Align(
                                    alignment: Alignment.centerRight,
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      alignment: Alignment.centerRight,
                                      child: Text(
                                        limitDisplay != null
                                            ? '${fmtAmt(spentDisplay)} / ${fmtAmt(limitDisplay)}'
                                            : fmtAmt(spentDisplay),
                                        maxLines: 1,
                                        softWrap: false,
                                        textAlign: TextAlign.right,
                                        style: AstralithTheme.numericStyle(
                                          fontSize: 11.5,
                                          color: p.inkSecondary,
                                        ),
                                      ),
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
              ] else ...[
                const SizedBox(height: 14),

                // Heatmap Mode: GitHub-Style 13-Week Spending Grid (Reference Image 1 right)
                SpendingHeatmapCard(
                  transactions: state.transactions,
                  displayCurrency: state.displayCurrency,
                  languageCode: state.user.languageCode,
                  hideAmounts: privacyMode,
                ),

                const SizedBox(height: 12),

                // Full Calendar Entry Card
                GestureDetector(
                  onTap: () {
                    AstralithHaptics.light();
                    Navigator.of(context).push(
                      AstralithPageRoute(
                        builder: (_) => const CashflowCalendarScreen(),
                      ),
                    );
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
                    ),
                    decoration: BoxDecoration(
                      color: p.surface,
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: p.border),
                      boxShadow: p.cardShadow,
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: AstralithColors.skyCyan.withOpacity(0.16),
                            borderRadius: BorderRadius.circular(13),
                          ),
                          alignment: Alignment.center,
                          child: const AstralithIcon(
                            AwesomeIcon.calendar,
                            size: 19,
                            color: AstralithColors.skyCyan,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                isId
                                    ? 'Kalender Arus Kas & Streak'
                                    : 'Cashflow & Streak Calendar',
                                style: TextStyle(
                                  color: p.ink,
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                isId
                                    ? 'Lihat rincian transaksi & tagihan per tanggal'
                                    : 'Inspect daily transactions & bills by calendar date',
                                style: TextStyle(
                                  color: p.inkSecondary,
                                  fontSize: 11.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const AstralithIcon(
                          AwesomeIcon.arrowRight,
                          size: 17,
                          color: AstralithColors.skyCyan,
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 12),

                // Income vs Spending Clean Cards
                Row(
                  children: [
                    Expanded(
                      child: _CashflowCard(
                        label: s.totalIncome,
                        amount: currentMonthIncome,
                        currency: state.displayCurrency,
                        languageCode: state.user.languageCode,
                        accentColor: p.positiveGreen,
                        icon: AwesomeIcon.receive,
                        hideAmount: privacyMode,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _CashflowCard(
                        label: s.spending,
                        amount: currentMonthSpend,
                        currency: state.displayCurrency,
                        languageCode: state.user.languageCode,
                        accentColor: AstralithColors.solarYellowDeep,
                        icon: AwesomeIcon.send,
                        hideAmount: privacyMode,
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

class _CompactMetricCol extends StatelessWidget {
  const _CompactMetricCol({
    required this.label,
    required this.value,
    required this.sub,
    required this.palette,
    this.valueColor,
  });

  final String label;
  final String value;
  final String sub;
  final AstralithPalette palette;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: palette.inkSecondary,
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 4),
        SizedBox(
          width: double.infinity,
          height: 22,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              maxLines: 1,
              softWrap: false,
              style: AstralithTheme.numericStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: valueColor ?? palette.ink,
              ),
            ),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          sub,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: palette.inkTertiary,
            fontSize: 10.5,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}

/// Hero "Left to Spend" Budget Pace Card with Today Marker (Reference Image 3 right)
class _BudgetPaceHeroCard extends StatelessWidget {
  const _BudgetPaceHeroCard({
    required this.metrics,
    required this.totalBudget,
    required this.monthlySpend,
    required this.displayCurrency,
    required this.languageCode,
    required this.hideAmounts,
  });

  final FinancialHealthMetrics metrics;
  final double totalBudget;
  final double monthlySpend;
  final String displayCurrency;
  final String languageCode;
  final bool hideAmounts;

  @override
  Widget build(BuildContext context) {
    final p = AstralithPalette.of(context);
    final isId = languageCode == 'id';
    final leftToSpend =
        (totalBudget - monthlySpend).clamp(0.0, double.infinity);
    final spentRatio =
        totalBudget > 0 ? (monthlySpend / totalBudget).clamp(0.0, 1.0) : 0.0;
    final dayProgress = metrics.daysInMonth > 0
        ? (metrics.daysElapsed / metrics.daysInMonth).clamp(0.05, 0.98)
        : 0.5;
    final isFast = spentRatio > dayProgress + 0.08;
    final statusColor = isFast ? AstralithColors.novaCoral : p.positiveGreen;
    final statusLabel = isFast
        ? (isId ? 'Agak ngebut' : 'Too fast')
        : (isId ? 'On pace' : 'On pace');

    String fmt(double v) => hideAmounts
        ? PrivacyModeService.maskedAmount(displayCurrency)
        : CurrencyFormatter.formatInline(
            v,
            currency: displayCurrency,
            languageCode: languageCode,
            compact: true,
          );

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: p.border),
        boxShadow: p.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            isId ? 'Sisa jajan bulan ini' : 'Left to spend',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: p.inkSecondary,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: SizedBox(
                  height: 36,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      fmt(leftToSpend),
                      maxLines: 1,
                      softWrap: false,
                      style: AstralithTheme.numericStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w800,
                        color: p.ink,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 112),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: statusColor.withOpacity(0.16),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      statusLabel,
                      maxLines: 1,
                      softWrap: false,
                      style: TextStyle(
                        color: statusColor,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          // Progress bar with vertical "today pace" tick marker
          LayoutBuilder(
            builder: (context, constraints) {
              final w = constraints.maxWidth;
              final fillW = (w * spentRatio).clamp(0.0, w);
              final markerX = (w * dayProgress).clamp(4.0, w - 4.0);
              return SizedBox(
                height: 16,
                child: Stack(
                  alignment: Alignment.centerLeft,
                  children: [
                    Container(
                      height: 6,
                      width: w,
                      decoration: BoxDecoration(
                        color: p.surfaceElevated,
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),
                    Container(
                      height: 6,
                      width: fillW,
                      decoration: BoxDecoration(
                        color: statusColor,
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),
                    Positioned(
                      left: markerX - 1.5,
                      child: Container(
                        width: 3,
                        height: 14,
                        decoration: BoxDecoration(
                          color: p.ink,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Flexible(
                child: Text(
                  '${(spentRatio * 100).round()}% ${isId ? 'terpakai' : 'spent'}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: p.inkSecondary,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Flexible(
                child: Align(
                  alignment: Alignment.centerRight,
                  child: Text(
                    isId
                        ? '${metrics.daysRemaining} hari lagi'
                        : '${metrics.daysRemaining} days left',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      color: p.inkSecondary,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Divider(height: 1, color: p.divider),
          const SizedBox(height: 10),
          _BudgetKeyRow(
            label: isId ? 'Budget' : 'Budget',
            value: fmt(totalBudget),
            palette: p,
          ),
          const SizedBox(height: 6),
          _BudgetKeyRow(
            label: isId ? 'Terpakai' : 'Spent',
            value: fmt(monthlySpend),
            palette: p,
          ),
          const SizedBox(height: 6),
          _BudgetKeyRow(
            label: isId ? 'Aman / hari' : 'Safe to spend',
            value: '${fmt(metrics.safeToSpendPerDay)} / ${isId ? 'hr' : 'day'}',
            valueColor: p.positiveGreen,
            palette: p,
          ),
        ],
      ),
    );
  }
}

class _BudgetKeyRow extends StatelessWidget {
  const _BudgetKeyRow({
    required this.label,
    required this.value,
    required this.palette,
    this.valueColor,
  });

  final String label;
  final String value;
  final AstralithPalette palette;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Text(
          label,
          maxLines: 1,
          softWrap: false,
          style: TextStyle(
            color: palette.inkSecondary,
            fontSize: 12.5,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Align(
            alignment: Alignment.centerRight,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: Text(
                value,
                maxLines: 1,
                softWrap: false,
                style: AstralithTheme.numericStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: valueColor ?? palette.ink,
                ),
              ),
            ),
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
    this.hideAmount = false,
  });

  final String label;
  final double amount;
  final String currency;
  final String languageCode;
  final Color accentColor;
  final AwesomeIcon icon;
  final bool hideAmount;

  @override
  Widget build(BuildContext context) {
    final p = AstralithPalette.of(context);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: p.border),
        boxShadow: p.cardShadow,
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
                  style: TextStyle(
                    color: p.inkSecondary,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 2),
                SizedBox(
                  width: double.infinity,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      hideAmount
                          ? PrivacyModeService.maskedAmount(currency)
                          : CurrencyFormatter.formatInline(
                              amount,
                              currency: currency,
                              languageCode: languageCode,
                              compact: true,
                            ),
                      maxLines: 1,
                      softWrap: false,
                      style: AstralithTheme.numericStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: p.ink,
                      ),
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
    final p = AstralithPalette.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final fillWidth = (constraints.maxWidth * fraction)
            .clamp(fraction > 0 ? 8.0 : 0.0, constraints.maxWidth);
        return Container(
          height: height,
          decoration: BoxDecoration(
            color: p.surfaceElevated,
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

/// Clean Matte Section Container (OLED Dark & Light Mode)
class _GlassSectionCard extends StatelessWidget {
  const _GlassSectionCard({
    required this.title,
    required this.child,
    this.subtitle,
    this.trailing,
  });

  final String title;
  final String? subtitle;
  final Widget? trailing;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final p = AstralithPalette.of(context);
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: p.border,
          width: 1,
        ),
        boxShadow: p.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: p.ink,
                        fontSize: 15.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.2,
                      ),
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        subtitle!,
                        style: TextStyle(
                          color: p.inkSecondary,
                          fontSize: 11.5,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (trailing != null) ...[
                const SizedBox(width: 10),
                trailing!,
              ],
            ],
          ),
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
    final p = AstralithPalette.of(context);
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
            child: Container(
              padding: EdgeInsets.all(pad),
              decoration: BoxDecoration(
                color: p.surface,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: p.border),
                boxShadow: p.cardShadow,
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
                          color: accentColor.withOpacity(0.16),
                          borderRadius: BorderRadius.circular(11),
                        ),
                        alignment: Alignment.center,
                        child: AstralithIcon(
                          icon,
                          size: iconSize,
                          color: accentColor,
                        ),
                      ),
                      const Spacer(),
                      AstralithIcon(
                        AwesomeIcon.arrowRight,
                        size: 13,
                        color: p.inkTertiary,
                      ),
                    ],
                  ),
                  SizedBox(height: compact ? 10 : 12),
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: p.ink,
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
                      color: p.inkSecondary,
                      fontSize: compact ? 10.5 : 11.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
