import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import '../../core/theme/astralith_colors.dart';
import '../../core/theme/astralith_theme.dart';
import '../../core/utils/currency_formatter.dart';
import '../../core/utils/haptics.dart';
import '../../core/widgets/ambient_aurora_backdrop.dart';
import '../../core/widgets/astralith_icon.dart';
import '../../core/widgets/astralith_money_text.dart';
import '../../core/widgets/astralith_page_route.dart';
import '../../core/widgets/merchant_avatar.dart';
import '../../core/widgets/smooth_segmented_control.dart';
import '../../core/widgets/user_avatar.dart';
import '../../data/models/debt_record.dart';
import '../../data/models/manual_asset.dart';
import '../../data/models/transaction_record.dart';
import '../../services/cloud_sync_service.dart';
import '../../services/daily_limit_service.dart';
import '../../services/privacy_mode_service.dart';
import '../../state/astralith_providers.dart';
import '../astra_ai/astra_ai_screen.dart';
import '../auth/reset_password_screen.dart';
import '../debts/debts_screen.dart';
import '../goals/savings_goals_screen.dart';
import '../insights/widgets/daily_limit_sheet.dart';
import '../legal/privacy_policy_sheet.dart';
import '../notifications/auto_track_sheet.dart';
import '../notifications/notifications_sheet.dart';
import '../portfolio/asset_detail_screen.dart';
import '../portfolio/portfolio_screen.dart';
import '../portfolio/widgets/wealth_accordion_cards.dart';
import '../recipients/recipients_screen.dart';
import '../recurring/recurring_bills_screen.dart';
import '../security/pin_lock_screen.dart';
import '../settings/report_bug_sheet.dart';
import '../sync/cloud_sync_sheet.dart';
import '../transfer/send_request_sheet.dart';
import '../update/app_update_sheet.dart';
import 'widgets/transaction_detail_sheet.dart';
import 'widgets/transactions_bottom_sheet.dart';

/// Clean Gen-Z OLED Dark & Light Mode Overview Home Screen (v3.0)
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({
    super.key,
    required this.onNavigateToCards,
    required this.onNavigateToInsights,
    this.onReplayTutorial,
    this.profileKey,
    this.scanKey,
    this.quickActionsKey,
    this.transactionsHeaderKey,
  });

  final VoidCallback onNavigateToCards;
  final VoidCallback onNavigateToInsights;
  final VoidCallback? onReplayTutorial;
  final Key? profileKey;
  final Key? scanKey;
  final Key? quickActionsKey;
  final Key? transactionsHeaderKey;

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  int _overviewFilter = 0; // 0 = All, 1 = Assets, 2 = Bills & Debts
  String? _expandedWealthId = 'investments';
  bool _showShareBadge = false;
  late DateTime _selectedMonth;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _selectedMonth = DateTime(now.year, now.month);
  }

  String _timeOfDayGreeting(DateTime now, bool isId) {
    final h = now.hour;
    if (h >= 4 && h < 11) {
      return isId ? 'Selamat pagi,' : 'Good morning,';
    }
    if (h >= 11 && h < 15) {
      return isId ? 'Selamat siang,' : 'Good afternoon,';
    }
    if (h >= 15 && h < 18) {
      return isId ? 'Selamat sore,' : 'Good evening,';
    }
    return isId ? 'Selamat malam,' : 'Good night,';
  }

  void _showMonthPickerSheet(
    BuildContext context,
    AstralithState state,
    bool isId,
    bool privacyMode,
  ) {
    final now = DateTime.now();
    final monthSet = <String, DateTime>{};
    for (int i = 0; i < 12; i++) {
      final dt = DateTime(now.year, now.month - i, 1);
      monthSet['${dt.year}_${dt.month}'] = dt;
    }
    for (final tx in state.transactions) {
      final dt = DateTime(tx.createdAt.year, tx.createdAt.month, 1);
      monthSet['${dt.year}_${dt.month}'] = dt;
    }
    final months = monthSet.values.toList()..sort((a, b) => b.compareTo(a));

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheetCtx) {
        final sp = AstralithPalette.of(sheetCtx);
        return Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(sheetCtx).size.height * 0.68,
          ),
          decoration: BoxDecoration(
            color: sp.surface,
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(AstralithTheme.sheetRadius),
            ),
            border: Border(top: BorderSide(color: sp.borderStrong)),
          ),
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: sp.borderStrong,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      isId ? 'Pilih Bulan' : 'Select Month',
                      style: TextStyle(
                        color: sp.ink,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.3,
                      ),
                    ),
                  ),
                  if (_selectedMonth.year != now.year ||
                      _selectedMonth.month != now.month)
                    TextButton(
                      onPressed: () {
                        AstralithHaptics.light();
                        setState(() {
                          _selectedMonth = DateTime(now.year, now.month);
                        });
                        Navigator.of(sheetCtx).pop();
                      },
                      child: Text(
                        isId ? 'Bulan Ini' : 'This Month',
                        style: const TextStyle(
                          color: AstralithColors.skyCyan,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: months.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 6),
                  itemBuilder: (_, idx) {
                    final m = months[idx];
                    final isSelected = m.year == _selectedMonth.year &&
                        m.month == _selectedMonth.month;
                    final isNowMonth =
                        m.year == now.year && m.month == now.month;
                    double spent = 0;
                    int txCount = 0;
                    for (final tx in state.transactions) {
                      if (tx.createdAt.year == m.year &&
                          tx.createdAt.month == m.month) {
                        txCount++;
                        if (tx.isConsumptionExpense) {
                          spent += CurrencyFormatter.convert(
                            amount: tx.amount,
                            fromCurrency: tx.currency,
                            toCurrency: state.displayCurrency,
                          );
                        }
                      }
                    }
                    final spentText = privacyMode
                        ? PrivacyModeService.maskedAmount(state.displayCurrency)
                        : CurrencyFormatter.formatInline(
                            spent,
                            currency: state.displayCurrency,
                            languageCode: state.user.languageCode,
                            compact: true,
                          );

                    return Material(
                      color: isSelected
                          ? sp.pillActiveBg.withOpacity(sp.isDark ? 0.18 : 0.10)
                          : sp.surfaceElevated,
                      borderRadius: BorderRadius.circular(16),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: () {
                          AstralithHaptics.light();
                          setState(() => _selectedMonth = m);
                          Navigator.of(sheetCtx).pop();
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: isSelected
                                  ? sp.ink.withOpacity(0.35)
                                  : Colors.transparent,
                            ),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Text(
                                          DateFormat('MMMM yyyy').format(m),
                                          style: TextStyle(
                                            color: sp.ink,
                                            fontSize: 14,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        if (isNowMonth) ...[
                                          const SizedBox(width: 6),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 6,
                                              vertical: 2,
                                            ),
                                            decoration: BoxDecoration(
                                              color: sp.positiveGreen
                                                  .withOpacity(0.16),
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                            ),
                                            child: Text(
                                              isId ? 'Sekarang' : 'Current',
                                              style: TextStyle(
                                                color: sp.positiveGreen,
                                                fontSize: 10,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      isId
                                          ? '$txCount transaksi'
                                          : '$txCount transactions',
                                      style: TextStyle(
                                        color: sp.inkSecondary,
                                        fontSize: 11.5,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Text(
                                spent > 0 ? '-$spentText' : spentText,
                                style: AstralithTheme.numericStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                  color: spent > 0
                                      ? AstralithColors.novaCoral
                                      : sp.inkSecondary,
                                ),
                              ),
                              if (isSelected) ...[
                                const SizedBox(width: 8),
                                Icon(
                                  Icons.check_circle_rounded,
                                  size: 18,
                                  color: sp.positiveGreen,
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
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

    final p = AstralithPalette.of(context);
    final s = state.strings;
    final isId = state.user.languageCode == 'id';
    final privacyMode = ref.watch(privacyModeProvider);
    final dailyLimitCfg = ref.watch(dailyLimitProvider);
    final dailyLimitStatus = DailyLimitStatus(
      isActive: dailyLimitCfg.isActive,
      limitDisplay: dailyLimitCfg.amountInCurrency(state.displayCurrency),
      spentToday: state.todaySpending,
    );
    final holdings = ref.watch(portfolioProvider);
    final manualAssets = ref.watch(manualAssetsProvider);
    final marketSnap = ref.watch(marketTickerProvider).snapshot;
    final hasAppUpdate = ref.watch(appUpdateProvider).hasUpdate;
    final unreadAnnouncements = ref
        .watch(announcementsProvider)
        .where(
          (a) =>
              !state.dismissedNotificationIds.contains('ann_${a.id}') &&
              !state.readNotificationIds.contains('ann_${a.id}'),
        )
        .length;
    final dailyAlertCount =
        (dailyLimitStatus.isWarning || dailyLimitStatus.isExceeded) ? 1 : 0;
    final autoTrackPendingCount =
        ref.watch(autoTrackProvider).pendingInbox.length;
    final unreadCount = state.unreadNotificationCount +
        (hasAppUpdate ? 1 : 0) +
        unreadAnnouncements +
        dailyAlertCount +
        autoTrackPendingCount;

    // Live Investment Portfolio & Physical Assets in displayCurrency
    double portfolioIdr = 0;
    double portfolioCostIdr = 0;
    for (final h in holdings) {
      portfolioIdr += h.currentValueIdr(marketSnap);
      portfolioCostIdr += h.costBasisIdr();
    }
    final portfolioPnlPct = portfolioCostIdr > 0
        ? ((portfolioIdr - portfolioCostIdr) / portfolioCostIdr) * 100.0
        : 0.0;
    final portfolioDisplay = CurrencyFormatter.convert(
      amount: portfolioIdr,
      fromCurrency: 'IDR',
      toCurrency: state.displayCurrency,
    );

    double manualAssetsIdr = 0;
    for (final a in manualAssets) {
      manualAssetsIdr += a.currentValueIdr;
    }
    final manualAssetsDisplay = CurrencyFormatter.convert(
      amount: manualAssetsIdr,
      fromCurrency: 'IDR',
      toCurrency: state.displayCurrency,
    );

    final emergencyCfg = ref.watch(emergencyFundProvider);
    final hasActiveLinkedEmergencyCard = emergencyCfg.isLinkedToWallet &&
        state.cardsById.containsKey(emergencyCfg.linkedCardId);
    final standaloneEmergencyDisplay = emergencyCfg.standaloneBalanceInCurrency(
      state.displayCurrency,
      hasActiveLinkedCard: hasActiveLinkedEmergencyCard,
    );
    final totalSavingsWithEmergency =
        state.totalSavingsSavedDisplay + standaloneEmergencyDisplay;

    final netWorth = state.totalActiveBalance +
        totalSavingsWithEmergency +
        portfolioDisplay +
        manualAssetsDisplay -
        state.totalPayableRemainingDisplay;

    final now = DateTime.now();
    final unpaidBillsCount = state.recurringBills
        .where((b) => b.isActive && !b.isPaidForDate(now))
        .length;
    final activeCards = state.cards.where((c) => c.isActive).toList();
    final activeCardsCount = activeCards.length;

    String fmt(double value, {bool compact = true}) {
      if (privacyMode) {
        return PrivacyModeService.maskedAmount(state.displayCurrency);
      }
      return CurrencyFormatter.formatInline(
        value,
        currency: state.displayCurrency,
        languageCode: state.user.languageCode,
        compact: compact,
      );
    }

    final totalGrossAssets = state.totalActiveBalance +
        totalSavingsWithEmergency +
        portfolioDisplay +
        manualAssetsDisplay +
        state.totalReceivableRemainingDisplay;
    double shareOf(double val) =>
        totalGrossAssets > 0 ? (val / totalGrossAssets) * 100.0 : 0.0;

    // 1. Positive Wealth Accordion Stack (Kas & Bank, Investasi, Tabungan, Properti/Aset Fisik)
    final assetWealthGroups = <WealthCategoryGroup>[];

    // Manual physical asset categories (Properti, Kendaraan, Gadget, Perhiasan, Aset lain)
    for (final cat in ManualAssetCategory.values) {
      final catAssets = manualAssets.where((a) => a.category == cat).toList()
        ..sort((a, b) => b.currentValueIdr.compareTo(a.currentValueIdr));
      if (catAssets.isEmpty) continue;
      double sumIdr = 0;
      double costIdr = 0;
      for (final a in catAssets) {
        sumIdr += a.currentValueIdr;
        costIdr += a.costBasisIdr;
      }
      final sumDisp = CurrencyFormatter.convert(
        amount: sumIdr,
        fromCurrency: 'IDR',
        toCurrency: state.displayCurrency,
      );
      final chgPct =
          costIdr > 0 ? ((sumIdr - costIdr) / costIdr) * 100.0 : 0.0;
      assetWealthGroups.add(
        WealthCategoryGroup(
          id: 'manual_${cat.name}',
          title: cat.label(isId),
          subtitle: isId
              ? 'Non-likuid · ${catAssets.length}'
              : 'Illiquid · ${catAssets.length}',
          totalDisplay: sumDisp,
          gradient: cat.cardGradient,
          icon: cat.iconData,
          sharePercent: shareOf(sumDisp),
          changePercent: chgPct,
          onAddTap: () {
            showModalBottomSheet<void>(
              context: context,
              isScrollControlled: true,
              useSafeArea: true,
              backgroundColor: Colors.transparent,
              builder: (_) => AddManualAssetSheet(
                displayCurrency: state.displayCurrency,
                isId: isId,
                initialCategory: cat,
              ),
            );
          },
          items: catAssets.map((a) {
            final v = CurrencyFormatter.convert(
              amount: a.currentValueIdr,
              fromCurrency: 'IDR',
              toCurrency: state.displayCurrency,
            );
            return WealthLineItem(
              id: a.id,
              title: a.name,
              subtitle: a.note.isNotEmpty
                  ? a.note
                  : '${a.profitLossPercent >= 0 ? '+' : ''}${a.profitLossPercent.toStringAsFixed(1)}%',
              valueDisplay: v,
              onDelete: () =>
                  ref.read(manualAssetsProvider.notifier).removeAsset(a.id),
            );
          }).toList(),
        ),
      );
    }

    // Kas & Bank (Active Cards)
    final sortedCards = [...activeCards]..sort((a, b) {
        final va = CurrencyFormatter.convert(
          amount: a.balance,
          fromCurrency: a.currency,
          toCurrency: state.displayCurrency,
        );
        final vb = CurrencyFormatter.convert(
          amount: b.balance,
          fromCurrency: b.currency,
          toCurrency: state.displayCurrency,
        );
        return vb.compareTo(va);
      });
    assetWealthGroups.add(
      WealthCategoryGroup(
        id: 'cash_bank',
        title: isId ? 'Kas & bank' : 'Cash & bank',
        subtitle: isId
            ? 'Likuid · $activeCardsCount'
            : 'Liquid · $activeCardsCount',
        totalDisplay: state.totalActiveBalance,
        gradient: const [Color(0xFF178B56), Color(0xFF0E683F)],
        icon: Icons.account_balance_outlined,
        sharePercent: shareOf(state.totalActiveBalance),
        emptyCtaLabel: isId ? 'Buka Kartu' : 'Open Cards',
        onViewAllOverride: () => widget.onNavigateToCards(),
        items: sortedCards.map((c) {
          final v = CurrencyFormatter.convert(
            amount: c.balance,
            fromCurrency: c.currency,
            toCurrency: state.displayCurrency,
          );
          return WealthLineItem(
            id: c.id,
            title: c.label,
            subtitle: c.currency,
            valueDisplay: v,
            onTap: () => widget.onNavigateToCards(),
          );
        }).toList(),
      ),
    );

    // Investasi (Live Stocks, Crypto & Gold — tapping any item opens AssetDetailScreen!)
    final sortedHoldings = [...holdings]..sort(
        (a, b) =>
            b.currentValueIdr(marketSnap).compareTo(a.currentValueIdr(marketSnap)),
      );
    assetWealthGroups.add(
      WealthCategoryGroup(
        id: 'investments',
        title: isId ? 'Investasi' : 'Investments',
        subtitle: isId
            ? 'Likuid · ${sortedHoldings.length}'
            : 'Liquid · ${sortedHoldings.length}',
        totalDisplay: portfolioDisplay,
        gradient: const [Color(0xFF2D6EC0), Color(0xFF1B4D8E)],
        icon: Icons.trending_up_rounded,
        sharePercent: shareOf(portfolioDisplay),
        changePercent: sortedHoldings.isEmpty ? null : portfolioPnlPct,
        emptyCtaLabel: isId ? '+ Tambah investasi' : '+ Add investment',
        onViewAllOverride: () {
          Navigator.of(context).push(
            AstralithPageRoute(builder: (_) => const PortfolioScreen()),
          );
        },
        onAddTap: () {
          showModalBottomSheet<void>(
            context: context,
            isScrollControlled: true,
            useSafeArea: true,
            backgroundColor: Colors.transparent,
            builder: (_) => AddHoldingSheet(
              displayCurrency: state.displayCurrency,
              languageCode: state.user.languageCode,
            ),
          );
        },
        items: sortedHoldings.map((h) {
          final valDisp = CurrencyFormatter.convert(
            amount: h.currentValueIdr(marketSnap),
            fromCurrency: 'IDR',
            toCurrency: state.displayCurrency,
          );
          final pnlPct = h.profitLossPercent(marketSnap);
          return WealthLineItem(
            id: h.id,
            title: h.name,
            subtitle:
                '${h.symbol} · ${pnlPct >= 0 ? '+' : ''}${pnlPct.toStringAsFixed(1)}%',
            valueDisplay: valDisp,
            onTap: () {
              Navigator.of(context).push(
                AstralithPageRoute(
                  builder: (_) => AssetDetailScreen(holdingId: h.id),
                ),
              );
            },
            onDelete: () =>
                ref.read(portfolioProvider.notifier).removeHolding(h.id),
          );
        }).toList(),
      ),
    );

    // Tabungan & Dana Darurat
    final savingsLineItems = <WealthLineItem>[];
    if (standaloneEmergencyDisplay > 0) {
      savingsLineItems.add(
        WealthLineItem(
          id: 'emergency_fund',
          title: isId ? 'Dana Darurat' : 'Emergency Fund',
          subtitle: isId ? 'Dana khusus' : 'Dedicated vault',
          valueDisplay: standaloneEmergencyDisplay,
          onTap: () {
            Navigator.of(context).push(
              AstralithPageRoute(builder: (_) => const SavingsGoalsScreen()),
            );
          },
        ),
      );
    }
    for (final g in state.savingsGoals) {
      final v = CurrencyFormatter.convert(
        amount: g.savedAmount,
        fromCurrency: g.currency,
        toCurrency: state.displayCurrency,
      );
      savingsLineItems.add(
        WealthLineItem(
          id: g.id,
          title: g.title,
          subtitle: '${(g.progress * 100).round()}%',
          valueDisplay: v,
          onTap: () {
            Navigator.of(context).push(
              AstralithPageRoute(builder: (_) => const SavingsGoalsScreen()),
            );
          },
        ),
      );
    }
    savingsLineItems.sort((a, b) => b.valueDisplay.compareTo(a.valueDisplay));
    assetWealthGroups.add(
      WealthCategoryGroup(
        id: 'savings',
        title: isId ? 'Tabungan' : 'Savings',
        subtitle: isId
            ? 'Likuid · ${savingsLineItems.length}'
            : 'Liquid · ${savingsLineItems.length}',
        totalDisplay: totalSavingsWithEmergency,
        gradient: const [Color(0xFF6B59A7), Color(0xFF4E3D85)],
        icon: Icons.savings_outlined,
        sharePercent: shareOf(totalSavingsWithEmergency),
        emptyCtaLabel: isId ? 'Buka Tabungan' : 'Open Savings',
        onViewAllOverride: () {
          Navigator.of(context).push(
            AstralithPageRoute(builder: (_) => const SavingsGoalsScreen()),
          );
        },
        items: savingsLineItems,
      ),
    );

    assetWealthGroups.sort((a, b) => b.totalDisplay.compareTo(a.totalDisplay));

    // 2. Bottom Stack: Tagihan Berulang, Piutang & Liabilitas/Utang
    final billAndDebtGroups = <WealthCategoryGroup>[];

    final activeBills = state.recurringBills.where((b) => b.isActive).toList();
    billAndDebtGroups.add(
      WealthCategoryGroup(
        id: 'recurring_bills',
        title: s.recurringBills,
        subtitle: unpaidBillsCount > 0
            ? (isId
                ? '$unpaidBillsCount belum dibayar'
                : '$unpaidBillsCount due')
            : (isId ? 'Semua lunas' : 'All settled'),
        totalDisplay: state.monthlyRecurringCommitment,
        gradient: const [Color(0xFF7248CE), Color(0xFF522FA4)],
        icon: Icons.event_repeat_rounded,
        isLiability: true,
        emptyCtaLabel: isId ? 'Kelola Tagihan' : 'Manage Bills',
        onViewAllOverride: () {
          Navigator.of(context).push(
            AstralithPageRoute(builder: (_) => const RecurringBillsScreen()),
          );
        },
        items: activeBills.map((b) {
          final v = CurrencyFormatter.convert(
            amount: b.amount,
            fromCurrency: b.currency,
            toCurrency: state.displayCurrency,
          );
          return WealthLineItem(
            id: b.id,
            title: b.title,
            subtitle: isId
                ? 'Tgl ${b.dueDayOfMonth}'
                : 'Day ${b.dueDayOfMonth}',
            valueDisplay: v,
            onTap: () {
              Navigator.of(context).push(
                AstralithPageRoute(
                  builder: (_) => const RecurringBillsScreen(),
                ),
              );
            },
          );
        }).toList(),
      ),
    );

    final unpaidReceivables = state.debtRecords
        .where((d) => !d.isSettled && d.type == DebtType.receivable)
        .toList();
    if (unpaidReceivables.isNotEmpty) {
      billAndDebtGroups.add(
        WealthCategoryGroup(
          id: 'receivables',
          title: isId ? 'Piutang' : 'Receivables',
          subtitle: isId
              ? 'Non-likuid · ${unpaidReceivables.length}'
              : 'Illiquid · ${unpaidReceivables.length}',
          totalDisplay: state.totalReceivableRemainingDisplay,
          gradient: const [Color(0xFFBC5A24), Color(0xFF8F4016)],
          icon: Icons.people_outline_rounded,
          sharePercent: shareOf(state.totalReceivableRemainingDisplay),
          onViewAllOverride: () {
            Navigator.of(context).push(
              AstralithPageRoute(builder: (_) => const DebtsScreen()),
            );
          },
          items: unpaidReceivables.map((d) {
            final v = CurrencyFormatter.convert(
              amount: d.remainingAmount,
              fromCurrency: d.currency,
              toCurrency: state.displayCurrency,
            );
            return WealthLineItem(
              id: d.id,
              title: d.personName,
              subtitle: d.note,
              valueDisplay: v,
              onTap: () {
                Navigator.of(context).push(
                  AstralithPageRoute(builder: (_) => const DebtsScreen()),
                );
              },
            );
          }).toList(),
        ),
      );
    }

    final unpaidPayables = state.debtRecords
        .where((d) => !d.isSettled && d.type == DebtType.payable)
        .toList();
    billAndDebtGroups.add(
      WealthCategoryGroup(
        id: 'liabilities',
        title: isId ? 'Liabilitas & Utang' : 'Liabilities & Debt',
        subtitle: '${unpaidPayables.length} item',
        totalDisplay: state.totalPayableRemainingDisplay,
        gradient: const [Color(0xFFB5565B), Color(0xFF8D3C42)],
        icon: Icons.account_balance_wallet_outlined,
        isLiability: true,
        emptyCtaLabel: isId ? 'Buka Buku Utang' : 'Open Debt Book',
        onViewAllOverride: () {
          Navigator.of(context).push(
            AstralithPageRoute(builder: (_) => const DebtsScreen()),
          );
        },
        items: unpaidPayables.map((d) {
          final v = CurrencyFormatter.convert(
            amount: d.remainingAmount,
            fromCurrency: d.currency,
            toCurrency: state.displayCurrency,
          );
          return WealthLineItem(
            id: d.id,
            title: d.personName,
            subtitle: d.note,
            valueDisplay: v,
            onTap: () {
              Navigator.of(context).push(
                AstralithPageRoute(builder: (_) => const DebtsScreen()),
              );
            },
          );
        }).toList(),
      ),
    );

    final totalDeckCount = assetWealthGroups.length + billAndDebtGroups.length;

    final isCurrentMonth =
        _selectedMonth.year == now.year && _selectedMonth.month == now.month;
    final selectedMonthTxs = state.transactions
        .where(
          (tx) =>
              tx.createdAt.year == _selectedMonth.year &&
              tx.createdAt.month == _selectedMonth.month,
        )
        .toList();
    double selectedMonthSpending = 0;
    for (final tx in selectedMonthTxs) {
      if (tx.isConsumptionExpense) {
        selectedMonthSpending += CurrencyFormatter.convert(
          amount: tx.amount,
          fromCurrency: tx.currency,
          toCurrency: state.displayCurrency,
        );
      }
    }
    final recentTxs = selectedMonthTxs.take(5).toList();

    return Stack(
      children: [
        const Positioned.fill(child: AmbientAuroraBackdrop()),
        Positioned.fill(
          child: SafeArea(
            left: false,
            right: false,
            bottom: false,
            child: RefreshIndicator(
              color: AstralithColors.solarYellow,
              backgroundColor: p.surface,
              displacement: 32,
              edgeOffset: 4,
              onRefresh: () => _handlePullToRefresh(context, ref, state),
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(
                  parent: BouncingScrollPhysics(),
                ),
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 124),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // 1. Minimal Top Bar: Profile + Time-of-Day Greeting (left) | Astra AI + Notifications (right)
                    Row(
                      children: [
                        Expanded(
                          child: GestureDetector(
                            key: widget.profileKey,
                            behavior: HitTestBehavior.opaque,
                            onTap: () {
                              AstralithHaptics.light();
                              _showProfileSettingsSheet(context, ref);
                            },
                            child: Row(
                              children: [
                                UserAvatar(
                                  name: state.user.name,
                                  avatarUrl: state.user.avatarUrl,
                                  size: 40,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        _timeOfDayGreeting(now, isId),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: p.inkSecondary,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      const SizedBox(height: 1),
                                      Row(
                                        children: [
                                          Flexible(
                                            child: Text(
                                              state.user.name,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: AstralithTheme.displayStyle(
                                                color: p.ink,
                                                fontSize: 16,
                                                fontWeight: FontWeight.w700,
                                                letterSpacing: -0.3,
                                              ),
                                            ),
                                          ),
                                          if (state.user.isGoogleUser) ...[
                                            const SizedBox(width: 4),
                                            const AstralithIcon(
                                              AwesomeIcon.verify,
                                              color: AstralithColors.skyCyan,
                                              size: 14,
                                            ),
                                          ],
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        // Notification Bell
                        GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () {
                            AstralithHaptics.light();
                            _showNotificationsSheet(context);
                          },
                          child: Stack(
                            clipBehavior: Clip.none,
                            children: [
                              Container(
                                width: 40,
                                height: 40,
                                decoration: BoxDecoration(
                                  color: p.surface,
                                  shape: BoxShape.circle,
                                  border: Border.all(color: p.border),
                                ),
                                alignment: Alignment.center,
                                child: AstralithIcon(
                                  unreadCount > 0
                                      ? AwesomeIcon.notificationBing
                                      : AwesomeIcon.notification,
                                  color: p.ink,
                                  size: 19.5,
                                ),
                              ),
                              if (unreadCount > 0)
                                Positioned(
                                  right: -2,
                                  top: -2,
                                  child: Container(
                                    constraints: const BoxConstraints(
                                      minWidth: 18,
                                      minHeight: 18,
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: (state.budgetAlerts
                                                  .any((a) => a.isExceeded) ||
                                              dailyLimitStatus.isExceeded)
                                          ? AstralithColors.errorRed
                                          : AstralithColors.solarYellow,
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(
                                        color: p.bg,
                                        width: 1.5,
                                      ),
                                    ),
                                    alignment: Alignment.center,
                                    child: Text(
                                      unreadCount > 9 ? '9+' : '$unreadCount',
                                      style: TextStyle(
                                        color: (state.budgetAlerts
                                                    .any((a) => a.isExceeded) ||
                                                dailyLimitStatus.isExceeded)
                                            ? AstralithColors.pureWhite
                                            : AstralithColors.obsidianBg,
                                        fontSize: 10,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 12),

                    // Demo Mode Compact Banner (1-tap exit to Login/Register)
                    if (state.user.isDemoMode)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: AstralithColors.solarYellow.withOpacity(0.14),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color:
                                  AstralithColors.solarYellow.withOpacity(0.35),
                            ),
                          ),
                          child: Row(
                            children: [
                              const AstralithIcon(
                                AwesomeIcon.sparkle,
                                size: 14,
                                color: AstralithColors.solarYellowDeep,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  s.demoModeActive,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: p.isDark
                                        ? AstralithColors.solarYellow
                                        : const Color(0xFF8C6600),
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              GestureDetector(
                                onTap: () async {
                                  AstralithHaptics.medium();
                                  await ref
                                      .read(astraAiChatProvider.notifier)
                                      .resetAll();
                                  await ref
                                      .read(astralithProvider.notifier)
                                      .signOutAccount();
                                },
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: p.pillActiveBg,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Text(
                                    s.exitDemoAndSignIn,
                                    style: TextStyle(
                                      color: p.pillActiveInk,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                    // 2. Editorial Header Row ("Overview" + in-place Month Filter Picker)
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            isId ? 'Ringkasan' : 'Overview',
                            style: AstralithTheme.displayStyle(
                              color: p.ink,
                              fontSize: 28,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.8,
                            ),
                          ),
                        ),
                        GestureDetector(
                          onTap: () {
                            AstralithHaptics.light();
                            _showMonthPickerSheet(
                              context,
                              state,
                              isId,
                              privacyMode,
                            );
                          },
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: isCurrentMonth
                                  ? p.surface
                                  : p.pillActiveBg.withOpacity(
                                      p.isDark ? 0.16 : 0.10,
                                    ),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: isCurrentMonth
                                    ? p.border
                                    : p.ink.withOpacity(0.35),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  DateFormat('MMM yyyy').format(_selectedMonth),
                                  style: TextStyle(
                                    color: p.ink,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(width: 3),
                                Icon(
                                  Icons.keyboard_arrow_down_rounded,
                                  size: 16,
                                  color: p.inkSecondary,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 12),

                    // 3. Hero Net Worth & Balance Summary Card (Reference Image 1 Style)
                    Container(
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
                          Row(
                            children: [
                              Text(
                                isId ? 'Total Kekayaan' : 'Net Worth',
                                style: TextStyle(
                                  color: p.inkSecondary,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: AstralithColors.skyCyan
                                      .withOpacity(p.isDark ? 0.16 : 0.12),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  isId
                                      ? '$activeCardsCount dompet aktif'
                                      : '$activeCardsCount active wallets',
                                  style: const TextStyle(
                                    color: AstralithColors.skyCyan,
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              const Spacer(),
                              GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: () {
                                  AstralithHaptics.light();
                                  ref
                                      .read(privacyModeProvider.notifier)
                                      .toggle();
                                },
                                child: Container(
                                  width: 32,
                                  height: 32,
                                  decoration: BoxDecoration(
                                    color: p.surfaceElevated,
                                    shape: BoxShape.circle,
                                  ),
                                  alignment: Alignment.center,
                                  child: AstralithIcon(
                                    privacyMode
                                        ? AwesomeIcon.eyeSlash
                                        : AwesomeIcon.eye,
                                    size: 16,
                                    color: privacyMode
                                        ? AstralithColors.solarYellowDeep
                                        : p.inkSecondary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          GestureDetector(
                            onTap: () {
                              if (privacyMode) {
                                AstralithHaptics.light();
                                ref.read(privacyModeProvider.notifier).toggle();
                                return;
                              }
                              if (netWorth.abs() >= 1e6) {
                                AstralithHaptics.light();
                                ScaffoldMessenger.of(context)
                                  ..hideCurrentSnackBar()
                                  ..showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        '${isId ? 'Total Kekayaan' : 'Net Worth'}: ${CurrencyFormatter.formatInline(netWorth, currency: state.displayCurrency)}',
                                        textAlign: TextAlign.center,
                                        style: AstralithTheme.numericStyle(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      duration: const Duration(seconds: 2),
                                      behavior: SnackBarBehavior.floating,
                                      backgroundColor: const Color(0xEE232327),
                                      margin: const EdgeInsets.fromLTRB(
                                        36,
                                        0,
                                        36,
                                        92,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(22),
                                      ),
                                    ),
                                  );
                              }
                            },
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: privacyMode
                                  ? Text(
                                      PrivacyModeService.maskedAmount(
                                        state.displayCurrency,
                                      ),
                                      style: AstralithTheme.numericStyle(
                                        fontSize: 32,
                                        fontWeight: FontWeight.w800,
                                        color: p.ink,
                                      ),
                                    )
                                  : AstralithMoneyText(
                                      amount: netWorth,
                                      currency: state.displayCurrency,
                                      languageCode: state.user.languageCode,
                                      compact: true,
                                      fontSize: 34,
                                      fontWeight: FontWeight.w800,
                                      color: p.ink,
                                      decimalColor: p.inkSecondary,
                                    ),
                            ),
                          ),
                          const SizedBox(height: 14),
                          Divider(height: 1, color: p.divider),
                          const SizedBox(height: 12),
                          // Clean 4-row Breakdown (Ref Image 1)
                          _HeroSummaryLine(
                            label: isId ? 'Dompet & Cash' : 'Liquid Wallets',
                            value: fmt(state.totalActiveBalance),
                            palette: p,
                          ),
                          const SizedBox(height: 7),
                          _HeroSummaryLine(
                            label: isId ? 'Investasi' : 'Investments',
                            value: fmt(portfolioDisplay),
                            palette: p,
                          ),
                          const SizedBox(height: 7),
                          _HeroSummaryLine(
                            label: isCurrentMonth
                                ? (isId
                                    ? 'Pengeluaran Bulan Ini'
                                    : 'Spent This Month')
                                : (isId
                                    ? 'Pengeluaran ${DateFormat('MMM yyyy').format(_selectedMonth)}'
                                    : 'Spent ${DateFormat('MMM yyyy').format(_selectedMonth)}'),
                            value: fmt(selectedMonthSpending),
                            valueColor: selectedMonthSpending > 0
                                ? AstralithColors.novaCoral
                                : p.ink,
                            palette: p,
                          ),
                          if (state.totalPayableRemainingDisplay > 0) ...[
                            const SizedBox(height: 7),
                            _HeroSummaryLine(
                              label: isId ? 'Hutang Aktif' : 'Liabilities',
                              value: '-${fmt(state.totalPayableRemainingDisplay)}',
                              valueColor: AstralithColors.novaCoral,
                              palette: p,
                            ),
                          ],
                          const SizedBox(height: 14),
                          // Live Daily Spending Limit Progress Bar (tap to configure)
                          DailyLimitProgressStrip(
                            status: dailyLimitStatus,
                            displayCurrency: state.displayCurrency,
                            languageCode: state.user.languageCode,
                            hideAmounts: privacyMode,
                            onTap: () {
                              AstralithHaptics.light();
                              showModalBottomSheet<void>(
                                context: context,
                                isScrollControlled: true,
                                backgroundColor: Colors.transparent,
                                builder: (_) => const DailyLimitSheet(),
                              );
                            },
                          ),
                          const SizedBox(height: 14),
                          // 3-Pill Quick Action Bar (Keluar · Masuk · Pindah)
                          Row(
                            key: widget.quickActionsKey,
                            children: [
                              Expanded(
                                child: _QuickActionPill(
                                  label: isId ? 'Keluar' : 'Expense',
                                  icon: AwesomeIcon.minusCircle,
                                  isPrimary: true,
                                  solidBgColor: AstralithColors.novaCoralDeep,
                                  solidFgColor: Colors.white,
                                  onTap: () {
                                    AstralithHaptics.light();
                                    if (state.cards.isEmpty) {
                                      widget.onNavigateToCards();
                                      return;
                                    }
                                    showModalBottomSheet(
                                      context: context,
                                      isScrollControlled: true,
                                      useSafeArea: true,
                                      backgroundColor: Colors.transparent,
                                      barrierColor:
                                          Colors.black.withOpacity(0.55),
                                      builder: (_) => const SendRequestSheet(
                                        initialMode: TransferMode.cashExpense,
                                      ),
                                    );
                                  },
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: _QuickActionPill(
                                  label: isId ? 'Masuk' : 'Income',
                                  icon: AwesomeIcon.addCircle,
                                  isPrimary: false,
                                  accentColor: p.positiveGreen,
                                  onTap: () {
                                    AstralithHaptics.light();
                                    if (state.cards.isEmpty) {
                                      widget.onNavigateToCards();
                                      return;
                                    }
                                    showModalBottomSheet(
                                      context: context,
                                      isScrollControlled: true,
                                      useSafeArea: true,
                                      backgroundColor: Colors.transparent,
                                      barrierColor:
                                          Colors.black.withOpacity(0.55),
                                      builder: (_) => const SendRequestSheet(
                                        initialMode: TransferMode.cashIncome,
                                      ),
                                    );
                                  },
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: _QuickActionPill(
                                  label: isId ? 'Pindah' : 'Transfer',
                                  icon: AwesomeIcon.swap,
                                  isPrimary: false,
                                  onTap: () {
                                    AstralithHaptics.light();
                                    Navigator.of(context).push(
                                      AstralithPageRoute(
                                        builder: (_) => const RecipientsScreen(
                                          initialMode: TransferMode.send,
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 16),

                    // 4. Filter Pills (All · Assets · Bills & Debts) + Badge Toggle (% Share vs ↑/↓)
                    Row(
                      children: [
                        Expanded(
                          child: SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: [
                                _OverviewFilterChip(
                                  label: isId
                                      ? 'Semua · $totalDeckCount'
                                      : 'All · $totalDeckCount',
                                  active: _overviewFilter == 0,
                                  palette: p,
                                  onTap: () =>
                                      setState(() => _overviewFilter = 0),
                                ),
                                const SizedBox(width: 8),
                                _OverviewFilterChip(
                                  label: isId
                                      ? 'Aset · ${assetWealthGroups.length}'
                                      : 'Assets · ${assetWealthGroups.length}',
                                  active: _overviewFilter == 1,
                                  palette: p,
                                  onTap: () =>
                                      setState(() => _overviewFilter = 1),
                                ),
                                const SizedBox(width: 8),
                                _OverviewFilterChip(
                                  label: isId
                                      ? 'Tagihan & Utang · ${billAndDebtGroups.length}'
                                      : 'Bills & Debt · ${billAndDebtGroups.length}',
                                  active: _overviewFilter == 2,
                                  palette: p,
                                  onTap: () =>
                                      setState(() => _overviewFilter = 2),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Tooltip(
                          message: _showShareBadge
                              ? (isId
                                  ? 'Tampilkan % Perubahan'
                                  : 'Show % Change')
                              : (isId
                                  ? 'Tampilkan % Porsi'
                                  : 'Show % Share'),
                          child: Material(
                            color: p.surface,
                            shape: const CircleBorder(),
                            child: InkWell(
                              customBorder: const CircleBorder(),
                              onTap: () {
                                AstralithHaptics.light();
                                setState(
                                  () => _showShareBadge = !_showShareBadge,
                                );
                              },
                              child: Container(
                                width: 34,
                                height: 34,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(color: p.border),
                                ),
                                alignment: Alignment.center,
                                child: Icon(
                                  Icons.filter_list_rounded,
                                  size: 16,
                                  color: p.ink,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 12),

                    // 5. Apple Wallet-style Stacked Accordion Wealth Deck (Kas & Bank, Investasi, Tabungan, Aset Fisik)
                    if (_overviewFilter == 0 || _overviewFilter == 1) ...[
                      WealthCardStack(
                        groups: assetWealthGroups,
                        expandedGroupId: assetWealthGroups
                                .any((g) => g.id == _expandedWealthId)
                            ? _expandedWealthId
                            : null,
                        showShareBadge: _showShareBadge,
                        isId: isId,
                        formatAmount: fmt,
                        onToggleExpand: (id) {
                          setState(() {
                            _expandedWealthId =
                                _expandedWealthId == id ? null : id;
                          });
                        },
                        onViewAllItems: (group) {
                          showModalBottomSheet<void>(
                            context: context,
                            isScrollControlled: true,
                            backgroundColor: Colors.transparent,
                            builder: (_) => WealthCategoryDetailSheet(
                              group: group,
                              isId: isId,
                              formatAmount: fmt,
                            ),
                          );
                        },
                      ),
                    ],

                    if (_overviewFilter == 0) const SizedBox(height: 12),

                    // 5b. Bottom Stacked Deck: Tagihan Berulang, Piutang & Liabilitas/Utang
                    if (_overviewFilter == 0 || _overviewFilter == 2) ...[
                      WealthCardStack(
                        groups: billAndDebtGroups,
                        expandedGroupId: billAndDebtGroups
                                .any((g) => g.id == _expandedWealthId)
                            ? _expandedWealthId
                            : null,
                        showShareBadge: _showShareBadge,
                        isId: isId,
                        formatAmount: fmt,
                        onToggleExpand: (id) {
                          setState(() {
                            _expandedWealthId =
                                _expandedWealthId == id ? null : id;
                          });
                        },
                        onViewAllItems: (group) {
                          showModalBottomSheet<void>(
                            context: context,
                            isScrollControlled: true,
                            backgroundColor: Colors.transparent,
                            builder: (_) => WealthCategoryDetailSheet(
                              group: group,
                              isId: isId,
                              formatAmount: fmt,
                            ),
                          );
                        },
                      ),
                    ],

                    const SizedBox(height: 18),

                    // 6. Clean Recent Transactions Card (Tapping header opens full searchable sheet)
                    Container(
                      decoration: BoxDecoration(
                        color: p.surface,
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(color: p.border),
                        boxShadow: p.cardShadow,
                      ),
                      child: Column(
                        children: [
                          InkWell(
                            key: widget.transactionsHeaderKey,
                            borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(24),
                            ),
                            onTap: () {
                              AstralithHaptics.light();
                              _openAllTransactionsModal(
                                context,
                                state,
                                privacyMode,
                              );
                            },
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(16, 15, 14, 12),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      isCurrentMonth
                                          ? s.transactions
                                          : '${s.transactions} · ${DateFormat('MMM yyyy').format(_selectedMonth)}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: p.ink,
                                        fontSize: 15.5,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: -0.2,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    isId ? 'Lihat semua' : 'See all',
                                    style: TextStyle(
                                      color: p.inkSecondary,
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  AstralithIcon(
                                    AwesomeIcon.arrowRight,
                                    size: 14,
                                    color: p.inkSecondary,
                                  ),
                                ],
                              ),
                            ),
                          ),
                          Divider(height: 1, color: p.divider),
                          if (recentTxs.isEmpty)
                            Padding(
                              padding: const EdgeInsets.fromLTRB(16, 22, 16, 22),
                              child: Column(
                                children: [
                                  AstralithIcon(
                                    AwesomeIcon.receipt,
                                    size: 28,
                                    color: p.inkTertiary,
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    s.noTransactions,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: p.inkSecondary,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            )
                          else
                            Column(
                              children: List.generate(recentTxs.length, (i) {
                                final tx = recentTxs[i];
                                final card = state.cardsById[tx.cardId];
                                final isIncome =
                                    tx.type == TransactionType.income;
                                final isTransfer =
                                    tx.type == TransactionType.transfer;
                                final dispAmount = CurrencyFormatter.convert(
                                  amount: tx.amount,
                                  fromCurrency: tx.currency,
                                  toCurrency: state.displayCurrency,
                                );
                                final timeStr = DateFormat('d MMM · HH:mm')
                                    .format(tx.createdAt);

                                return Column(
                                  children: [
                                    InkWell(
                                      borderRadius: BorderRadius.vertical(
                                        bottom: i == recentTxs.length - 1
                                            ? const Radius.circular(24)
                                            : Radius.zero,
                                      ),
                                      onTap: () {
                                        AstralithHaptics.light();
                                        showModalBottomSheet(
                                          context: context,
                                          isScrollControlled: true,
                                          backgroundColor: Colors.transparent,
                                          builder: (_) =>
                                              TransactionDetailSheet(
                                            transaction: tx,
                                          ),
                                        );
                                      },
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 16,
                                          vertical: 12,
                                        ),
                                        child: Row(
                                          children: [
                                            MerchantAvatar(
                                              name: tx.merchantName,
                                              category: tx.category,
                                              dotColor:
                                                  card?.colorTheme.primary ??
                                                      AstralithColors
                                                          .solarYellow,
                                              size: 40,
                                            ),
                                            const SizedBox(width: 12),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    tx.merchantName,
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: TextStyle(
                                                      color: p.ink,
                                                      fontSize: 14.5,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                    ),
                                                  ),
                                                  const SizedBox(height: 2),
                                                  Text(
                                                    '${s.categoryLabel(tx.category)} · $timeStr',
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: TextStyle(
                                                      color: p.inkSecondary,
                                                      fontSize: 11.5,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            ConstrainedBox(
                                              constraints: const BoxConstraints(
                                                maxWidth: 132,
                                              ),
                                              child: FittedBox(
                                                fit: BoxFit.scaleDown,
                                                alignment:
                                                    Alignment.centerRight,
                                                child: Text(
                                                  privacyMode
                                                      ? '••••••'
                                                      : isTransfer
                                                          ? '⇄ ${CurrencyFormatter.formatInline(dispAmount, currency: state.displayCurrency, languageCode: state.user.languageCode, compact: true)}'
                                                          : CurrencyFormatter
                                                              .formatTransactionRow(
                                                              dispAmount,
                                                              currency: state
                                                                  .displayCurrency,
                                                              isIncome:
                                                                  isIncome,
                                                              languageCode:
                                                                  state.user
                                                                      .languageCode,
                                                            ),
                                                  maxLines: 1,
                                                  style: AstralithTheme
                                                      .numericStyle(
                                                    fontSize: 14.5,
                                                    fontWeight: FontWeight.w700,
                                                    color: isTransfer
                                                        ? AstralithColors
                                                            .skyCyan
                                                        : (isIncome
                                                            ? p.positiveGreen
                                                            : p.ink),
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                    if (i < recentTxs.length - 1)
                                      Divider(
                                        height: 1,
                                        indent: 68,
                                        color: p.divider,
                                      ),
                                  ],
                                );
                              }),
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
      ],
    );
  }

  void _openAllTransactionsModal(
    BuildContext context,
    AstralithState state,
    bool privacyMode,
  ) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => TransactionsBottomSheet(
        transactions: state.transactions,
        cardsById: state.cardsById,
        displayCurrency: state.displayCurrency,
        languageCode: state.user.languageCode,
        strings: state.strings,
        hideAmounts: privacyMode,
        onPullDownRefresh: () => _handlePullToRefresh(context, ref, state),
        onTapTransaction: (tx) {
          showModalBottomSheet(
            context: context,
            isScrollControlled: true,
            backgroundColor: Colors.transparent,
            builder: (_) => TransactionDetailSheet(transaction: tx),
          );
        },
      ),
    );
  }

  Future<void> _handlePullToRefresh(
    BuildContext context,
    WidgetRef ref,
    AstralithState state,
  ) async {
    AstralithHaptics.light();
    final started = DateTime.now();
    final syncSnapshot = ref.read(cloudSyncProvider);
    bool syncedCloud = false;

    if (!state.user.isDemoMode &&
        syncSnapshot.isConfigured &&
        syncSnapshot.isSignedIn) {
      try {
        await ref.read(cloudSyncProvider.notifier).syncNow(
              pushLocalAsSourceOfTruth: true,
              pullRemote: false,
            );
        syncedCloud = ref.read(cloudSyncProvider).status == SyncStatus.synced;
      } catch (_) {
        // Keep local refresh resilient when offline
      }
    }

    await ref.read(astralithProvider.notifier).refreshFromLocalDb();
    ref
        .read(appUpdateProvider.notifier)
        .checkForUpdates(languageCode: state.user.languageCode);
    ref.read(announcementsProvider.notifier).refresh();
    ref.read(marketTickerProvider.notifier).refresh();

    final elapsed = DateTime.now().difference(started).inMilliseconds;
    if (elapsed < 420) {
      await Future<void>.delayed(Duration(milliseconds: 420 - elapsed));
    }

    AstralithHaptics.success();
    if (!context.mounted) return;
    final s = state.strings;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              const AstralithIcon(
                AwesomeIcon.tickCircle,
                size: 16,
                color: AstralithColors.vibrantGreen,
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  syncedCloud ? s.homeSyncedRefresh : s.homeRefreshed,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AstralithColors.pureWhite,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
              ),
            ],
          ),
          duration: const Duration(milliseconds: 1600),
          behavior: SnackBarBehavior.floating,
          backgroundColor: const Color(0xEE1F1F25),
          margin: const EdgeInsets.fromLTRB(56, 0, 56, 94),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
            side: BorderSide(color: Colors.white.withOpacity(0.14)),
          ),
        ),
      );
  }

  void _showNotificationsSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => NotificationsSheet(
        onOpenInsights: widget.onNavigateToInsights,
      ),
    );
  }

  void _showProfileSettingsSheet(BuildContext context, WidgetRef ref) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const _ProfileSettingsSheet(),
    );
  }
}

class _HeroSummaryLine extends StatelessWidget {
  const _HeroSummaryLine({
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
      children: [
        Expanded(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: palette.inkSecondary,
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Flexible(
          child: Align(
            alignment: Alignment.centerRight,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: Text(
                value,
                maxLines: 1,
                style: AstralithTheme.numericStyle(
                  fontSize: 13.5,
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

class _OverviewFilterChip extends StatelessWidget {
  const _OverviewFilterChip({
    required this.label,
    required this.active,
    required this.palette,
    required this.onTap,
  });

  final String label;
  final bool active;
  final AstralithPalette palette;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        AstralithHaptics.light();
        onTap();
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: active ? palette.pillActiveBg : palette.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: active ? Colors.transparent : palette.border,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: active ? palette.pillActiveInk : palette.inkSecondary,
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class _QuickActionPill extends StatelessWidget {
  const _QuickActionPill({
    required this.label,
    required this.icon,
    required this.isPrimary,
    required this.onTap,
    this.accentColor,
    this.solidBgColor,
    this.solidFgColor,
  });

  final String label;
  final AwesomeIcon icon;
  final bool isPrimary;
  final VoidCallback onTap;
  final Color? accentColor;
  final Color? solidBgColor;
  final Color? solidFgColor;

  @override
  Widget build(BuildContext context) {
    final p = AstralithPalette.of(context);
    final hasSolid = solidBgColor != null;
    final bgColor = hasSolid
        ? solidBgColor!
        : (isPrimary
            ? p.pillActiveBg
            : (accentColor != null
                ? accentColor!.withOpacity(p.isDark ? 0.16 : 0.12)
                : p.surfaceElevated));
    final fgColor = hasSolid
        ? (solidFgColor ?? Colors.white)
        : (isPrimary ? p.pillActiveInk : (accentColor ?? p.ink));
    final borderColor = (hasSolid || isPrimary)
        ? null
        : (accentColor != null ? accentColor!.withOpacity(0.32) : p.border);
    return Material(
      color: bgColor,
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            border: borderColor != null
                ? Border.all(color: borderColor, width: 1)
                : null,
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                AstralithIcon(
                  icon,
                  size: 15,
                  color: fgColor,
                ),
                const SizedBox(width: 5),
                Text(
                  label,
                  maxLines: 1,
                  style: TextStyle(
                    color: fgColor,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ProfileSettingsSheet extends ConsumerWidget {
  const _ProfileSettingsSheet();

  Future<void> _pickProfilePhoto(
    BuildContext context,
    WidgetRef ref,
    ImageSource source,
    String updatedMsg,
  ) async {
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(
        source: source,
        maxWidth: 512,
        maxHeight: 512,
        imageQuality: 85,
      );
      if (picked == null) return;
      await ref
          .read(astralithProvider.notifier)
          .updateProfilePhoto(picked.path);
      AstralithHaptics.success();
      if (context.mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(updatedMsg),
              backgroundColor: AstralithColors.vibrantGreen,
              duration: const Duration(seconds: 2),
            ),
          );
      }
    } catch (_) {
      AstralithHaptics.error();
    }
  }

  void _showPhotoPickerOptions(
    BuildContext context,
    WidgetRef ref,
    AstralithState state,
  ) {
    final s = state.strings;
    final hasPhoto =
        state.user.avatarUrl != null && state.user.avatarUrl!.isNotEmpty;

    final p = AstralithPalette.of(context);
    showModalBottomSheet(
      context: context,
      backgroundColor: p.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (sheetCtx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: p.borderStrong,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                s.changePhoto,
                style: TextStyle(
                  color: p.ink,
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 12),
              ListTile(
                leading: const AstralithIcon(
                  AwesomeIcon.gallery,
                  size: 21,
                  color: AstralithColors.solarYellowDeep,
                ),
                title: Text(
                  s.chooseFromGallery,
                  style: TextStyle(
                    color: p.ink,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                onTap: () {
                  Navigator.of(sheetCtx).pop();
                  _pickProfilePhoto(
                    context,
                    ref,
                    ImageSource.gallery,
                    s.photoUpdated,
                  );
                },
              ),
              ListTile(
                leading: const AstralithIcon(
                  AwesomeIcon.camera,
                  size: 21,
                  color: AstralithColors.skyCyan,
                ),
                title: Text(
                  s.takePhoto,
                  style: TextStyle(
                    color: p.ink,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                onTap: () {
                  Navigator.of(sheetCtx).pop();
                  _pickProfilePhoto(
                    context,
                    ref,
                    ImageSource.camera,
                    s.photoUpdated,
                  );
                },
              ),
              if (hasPhoto)
                ListTile(
                  leading: const AstralithIcon(
                    AwesomeIcon.trash,
                    size: 21,
                    color: AstralithColors.errorRed,
                  ),
                  title: Text(
                    s.removePhoto,
                    style: const TextStyle(
                      color: AstralithColors.errorRed,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  onTap: () async {
                    Navigator.of(sheetCtx).pop();
                    AstralithHaptics.light();
                    await ref
                        .read(astralithProvider.notifier)
                        .updateProfilePhoto(null);
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showEditNameDialog(
    BuildContext context,
    WidgetRef ref,
    AstralithState state,
  ) async {
    final p = AstralithPalette.of(context);
    final s = state.strings;
    final ctrl = TextEditingController(text: state.user.name);
    await showDialog<void>(
      context: context,
      builder: (dlgCtx) => AlertDialog(
        backgroundColor: p.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: Text(
          s.editProfile,
          style: TextStyle(
            color: p.ink,
            fontSize: 17,
            fontWeight: FontWeight.w700,
          ),
        ),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          style: TextStyle(
            color: p.ink,
            fontWeight: FontWeight.w600,
          ),
          decoration: InputDecoration(
            labelText: s.fullName,
            labelStyle: TextStyle(color: p.inkSecondary),
            filled: true,
            fillColor: p.surfaceElevated,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide.none,
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dlgCtx).pop(),
            child: Text(
              s.cancel,
              style: TextStyle(color: p.inkSecondary),
            ),
          ),
          ElevatedButton(
            onPressed: () async {
              final next = ctrl.text.trim();
              if (next.isEmpty) return;
              AstralithHaptics.medium();
              Navigator.of(dlgCtx).pop();
              await ref
                  .read(astralithProvider.notifier)
                  .updateProfileName(next, state.user.handle);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: p.pillActiveBg,
              foregroundColor: p.pillActiveInk,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: Text(
              s.save,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
    ctrl.dispose();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(astralithProvider).valueOrNull;
    final syncState = ref.watch(cloudSyncProvider);
    final dailyLimitCfg = ref.watch(dailyLimitProvider);
    if (state == null) return const SizedBox.shrink();
    final p = AstralithPalette.of(context);
    final s = state.strings;
    final isId = state.user.languageCode == 'id';
    final notifier = ref.read(astralithProvider.notifier);
    final screenHeight = MediaQuery.sizeOf(context).height;

    return Align(
      alignment: Alignment.bottomCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: screenHeight * 0.90,
          maxWidth: 520,
        ),
        child: Container(
          decoration: BoxDecoration(
            color: p.bg,
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(AstralithTheme.sheetRadius),
            ),
            border: Border(
              top: BorderSide(color: p.borderStrong),
            ),
          ),
          child: SafeArea(
            top: false,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final compact = constraints.maxWidth < 360;
                final hPad = compact ? 16.0 : 20.0;

                return Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Pinned Drag Handle + Header Row
                    Padding(
                      padding: EdgeInsets.fromLTRB(hPad, 12, hPad - 4, 10),
                      child: Column(
                        children: [
                          Container(
                            width: 40,
                            height: 4,
                            decoration: BoxDecoration(
                              color: p.borderStrong,
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                          const SizedBox(height: 14),
                          Row(
                            children: [
                              Expanded(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerLeft,
                                  child: Text(
                                    s.profileSettings,
                                    maxLines: 1,
                                    style: TextStyle(
                                      color: p.ink,
                                      fontSize: compact ? 18.5 : 20,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: -0.3,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Material(
                                color: p.surfaceElevated,
                                shape: const CircleBorder(),
                                child: InkWell(
                                  customBorder: const CircleBorder(),
                                  onTap: () {
                                    AstralithHaptics.light();
                                    Navigator.of(context).pop();
                                  },
                                  child: SizedBox(
                                    width: 36,
                                    height: 36,
                                    child: Center(
                                      child: AstralithIcon(
                                        AwesomeIcon.closeCircle,
                                        size: 19,
                                        color: p.inkSecondary,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),

                    Divider(
                      height: 1,
                      color: p.divider,
                    ),

                    // Smooth Scrollable Settings Body
                    Flexible(
                      child: SingleChildScrollView(
                        physics: const BouncingScrollPhysics(),
                        padding: EdgeInsets.fromLTRB(hPad, 14, hPad, 24),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // 1. Interactive Profile Card
                            Container(
                              padding: EdgeInsets.all(compact ? 12 : 14),
                              decoration: BoxDecoration(
                                color: p.surface,
                                borderRadius: BorderRadius.circular(22),
                                border: Border.all(color: p.border),
                                boxShadow: p.cardShadow,
                              ),
                              child: Row(
                                children: [
                                  GestureDetector(
                                    onTap: () {
                                      AstralithHaptics.light();
                                      _showPhotoPickerOptions(
                                        context,
                                        ref,
                                        state,
                                      );
                                    },
                                    child: UserAvatar(
                                      name: state.user.name,
                                      avatarUrl: state.user.avatarUrl,
                                      size: compact ? 52 : 58,
                                      showEditBadge: true,
                                    ),
                                  ),
                                  SizedBox(width: compact ? 11 : 14),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Flexible(
                                              child: Text(
                                                state.user.name,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  color: p.ink,
                                                  fontSize: compact ? 15 : 16,
                                                  fontWeight: FontWeight.w800,
                                                ),
                                              ),
                                            ),
                                            if (state.user.isGoogleUser) ...[
                                              const SizedBox(width: 5),
                                              const AstralithIcon(
                                                AwesomeIcon.verify,
                                                size: 15,
                                                color: AstralithColors.skyCyan,
                                              ),
                                            ],
                                          ],
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          state.user.email ?? state.user.handle,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: p.inkSecondary,
                                            fontSize: 12,
                                          ),
                                        ),
                                        const SizedBox(height: 6),
                                        GestureDetector(
                                          onTap: () {
                                            AstralithHaptics.light();
                                            _showPhotoPickerOptions(
                                              context,
                                              ref,
                                              state,
                                            );
                                          },
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 9,
                                              vertical: 4,
                                            ),
                                            decoration: BoxDecoration(
                                              color: AstralithColors
                                                  .solarYellowDeep
                                                  .withOpacity(0.14),
                                              borderRadius:
                                                  BorderRadius.circular(10),
                                            ),
                                            child: Text(
                                              s.changePhoto,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                color: p.isDark
                                                    ? AstralithColors
                                                        .solarYellow
                                                    : const Color(0xFF9A7200),
                                                fontSize: 11.5,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Material(
                                    color: p.surfaceElevated,
                                    borderRadius: BorderRadius.circular(13),
                                    child: InkWell(
                                      borderRadius: BorderRadius.circular(13),
                                      onTap: () {
                                        AstralithHaptics.light();
                                        _showEditNameDialog(
                                          context,
                                          ref,
                                          state,
                                        );
                                      },
                                      child: SizedBox(
                                        width: 40,
                                        height: 40,
                                        child: Center(
                                          child: AstralithIcon(
                                            AwesomeIcon.edit,
                                            size: 18,
                                            color: p.ink,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),

                            const SizedBox(height: 18),

                            // 2. Preferences Group (Language, Appearance & Currency)
                            _SettingsSectionLabel(
                              text: isId ? 'Preferensi' : 'Preferences',
                            ),
                            const SizedBox(height: 8),
                            Container(
                              padding: EdgeInsets.all(compact ? 12 : 14),
                              decoration: BoxDecoration(
                                color: p.surface,
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(color: p.border),
                                boxShadow: p.cardShadow,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    s.language,
                                    style: TextStyle(
                                      color: p.inkSecondary,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  SmoothSegmentedControl(
                                    height: 42,
                                    labels: const ['English', 'Indonesia'],
                                    leadingBuilder: (i, selected, _) =>
                                        _FlagIconBadge(
                                      assetPath: i == 0
                                          ? 'assets/awesome_icons/flag_uk.svg'
                                          : 'assets/awesome_icons/flag_id.svg',
                                    ),
                                    selectedIndex:
                                        state.user.languageCode == 'id' ? 1 : 0,
                                    onChanged: (i) => notifier
                                        .setLanguage(i == 1 ? 'id' : 'en'),
                                  ),
                                  const SizedBox(height: 14),
                                  Text(
                                    isId ? 'Tema Tampilan' : 'Appearance',
                                    style: TextStyle(
                                      color: p.inkSecondary,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Builder(
                                    builder: (_) {
                                      final curTheme =
                                          ref.watch(themeModeProvider);
                                      final themeIdx = switch (curTheme) {
                                        ThemeMode.dark => 0,
                                        ThemeMode.light => 1,
                                        ThemeMode.system => 2,
                                      };
                                      return SmoothSegmentedControl(
                                        height: 42,
                                        labels: isId
                                            ? const [
                                                'Mode Gelap',
                                                'Mode Terang',
                                                'Auto',
                                              ]
                                            : const [
                                                'Dark Mode',
                                                'Light Mode',
                                                'Auto',
                                              ],
                                        awesomeIcons: const [
                                          AwesomeIcon.moon,
                                          AwesomeIcon.sun,
                                          AwesomeIcon.themeAuto,
                                        ],
                                        selectedIndex: themeIdx,
                                        onChanged: (idx) {
                                          final next = switch (idx) {
                                            1 => ThemeMode.light,
                                            2 => ThemeMode.system,
                                            _ => ThemeMode.dark,
                                          };
                                          ref
                                              .read(themeModeProvider.notifier)
                                              .setMode(next);
                                        },
                                      );
                                    },
                                  ),
                                  const SizedBox(height: 14),
                                  Text(
                                    s.currency,
                                    style: TextStyle(
                                      color: p.inkSecondary,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  SmoothSegmentedControl(
                                    height: 42,
                                    labels: const ['USD', 'IDR'],
                                    leadingBuilder: (i, _, fgColor) =>
                                        _CurrencySymbolBadge(
                                      symbol: i == 0 ? '\$' : 'Rp',
                                      color: fgColor,
                                    ),
                                    selectedIndex:
                                        state.user.primaryCurrency == 'IDR'
                                            ? 1
                                            : 0,
                                    onChanged: (i) =>
                                        notifier.setPrimaryCurrency(
                                      i == 1 ? 'IDR' : 'USD',
                                    ),
                                  ),
                                ],
                              ),
                            ),

                            const SizedBox(height: 18),

                            // 3. Security & Reminders Group (includes Daily Limit)
                            _SettingsSectionLabel(
                              text: isId
                                  ? 'Keamanan, Batas & Pengingat'
                                  : 'Security, Limits & Reminders',
                            ),
                            const SizedBox(height: 8),
                            Container(
                              decoration: BoxDecoration(
                                color: p.surface,
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(color: p.border),
                                boxShadow: p.cardShadow,
                              ),
                              child: Column(
                                children: [
                                  _SettingsActionRow(
                                    icon: AwesomeIcon.dailyLimit,
                                    iconColor: AstralithColors.solarYellowDeep,
                                    title: isId
                                        ? 'Batas Pengeluaran Harian'
                                        : 'Daily Spending Limit',
                                    subtitle: dailyLimitCfg.isActive
                                        ? CurrencyFormatter.formatInline(
                                            dailyLimitCfg.amountInCurrency(
                                              state.displayCurrency,
                                            ),
                                            currency: state.displayCurrency,
                                            languageCode:
                                                state.user.languageCode,
                                          )
                                        : (isId ? 'Belum diatur' : 'Not set'),
                                    subtitleColor: dailyLimitCfg.isActive
                                        ? p.positiveGreen
                                        : null,
                                    compact: compact,
                                    onTap: () {
                                      AstralithHaptics.light();
                                      showModalBottomSheet<void>(
                                        context: context,
                                        isScrollControlled: true,
                                        backgroundColor: Colors.transparent,
                                        builder: (_) => const DailyLimitSheet(),
                                      );
                                    },
                                  ),
                                  Divider(
                                    height: 1,
                                    indent: 58,
                                    color: p.divider,
                                  ),
                                  Builder(
                                    builder: (_) {
                                      final autoState =
                                          ref.watch(autoTrackProvider);
                                      return _SettingsActionRow(
                                        icon: AwesomeIcon.autoTrack,
                                        iconColor: autoState.isFullyActive
                                            ? p.positiveGreen
                                            : AstralithColors.skyCyan,
                                        title: isId
                                            ? 'Auto-Catat Notifikasi'
                                            : 'Auto-Track Notifications',
                                        subtitle: autoState.isFullyActive
                                            ? (isId
                                                ? 'Aktif · Bank, E-Wallet, Investasi'
                                                : 'Active · Bank, E-Wallet, Invest')
                                            : (isId
                                                ? 'Deteksi transaksi otomatis'
                                                : 'Auto-detect transactions'),
                                        subtitleColor: autoState.isFullyActive
                                            ? p.positiveGreen
                                            : null,
                                        compact: compact,
                                        onTap: () {
                                          AstralithHaptics.light();
                                          showModalBottomSheet<void>(
                                            context: context,
                                            isScrollControlled: true,
                                            useSafeArea: true,
                                            backgroundColor: Colors.transparent,
                                            builder: (_) =>
                                                const AutoTrackSheet(),
                                          );
                                        },
                                      );
                                    },
                                  ),
                                  Divider(
                                    height: 1,
                                    indent: 58,
                                    color: p.divider,
                                  ),
                                  _SettingsSwitchRow(
                                    icon: AwesomeIcon.lock,
                                    iconColor: p.positiveGreen,
                                    title: s.pinLock,
                                    value: state.user.hasPin,
                                    compact: compact,
                                    onChanged: (enabled) async {
                                      AstralithHaptics.light();
                                      if (enabled) {
                                        final rootNav = Navigator.of(context);
                                        rootNav.pop();
                                        await rootNav.push(
                                          MaterialPageRoute(
                                            builder: (_) => const PinLockScreen(
                                              mode: PinLockMode.setup,
                                            ),
                                          ),
                                        );
                                      } else {
                                        await notifier.disablePin();
                                      }
                                    },
                                  ),
                                  if (state.user.hasPin) ...[
                                    Divider(
                                      height: 1,
                                      indent: 58,
                                      color: p.divider,
                                    ),
                                    _SettingsSwitchRow(
                                      icon: AwesomeIcon.fingerprint,
                                      iconColor: AstralithColors.skyCyan,
                                      title: s.biometricLock,
                                      value: state.user.biometricEnabled,
                                      compact: compact,
                                      onChanged: (enabled) async {
                                        AstralithHaptics.light();
                                        await notifier
                                            .setBiometricEnabled(enabled);
                                      },
                                    ),
                                  ],
                                  Divider(
                                    height: 1,
                                    indent: 58,
                                    color: p.divider,
                                  ),
                                  Builder(
                                    builder: (_) {
                                      final reminder =
                                          ref.watch(reminderProvider);
                                      return Column(
                                        children: [
                                          _SettingsSwitchRow(
                                            icon: AwesomeIcon.notificationBing,
                                            iconColor:
                                                AstralithColors.solarYellowDeep,
                                            title: s.smartReminders,
                                            subtitle: reminder.enabled
                                                ? '${s.reminderTime}: ${reminder.formattedTime}'
                                                : s.smartRemindersDesc,
                                            value: reminder.enabled,
                                            compact: compact,
                                            onChanged: (enabled) async {
                                              AstralithHaptics.light();
                                              await ref
                                                  .read(
                                                    reminderProvider.notifier,
                                                  )
                                                  .toggle(
                                                    enabled,
                                                    languageCode:
                                                        state.user.languageCode,
                                                  );
                                            },
                                          ),
                                          if (reminder.enabled)
                                            Padding(
                                              padding: EdgeInsets.fromLTRB(
                                                compact ? 12 : 14,
                                                0,
                                                compact ? 12 : 14,
                                                12,
                                              ),
                                              child: Row(
                                                children: [
                                                  Expanded(
                                                    flex: 3,
                                                    child: OutlinedButton(
                                                      onPressed: () async {
                                                        final picked =
                                                            await showTimePicker(
                                                          context: context,
                                                          initialTime:
                                                              TimeOfDay(
                                                            hour: reminder.hour,
                                                            minute:
                                                                reminder.minute,
                                                          ),
                                                        );
                                                        if (picked != null) {
                                                          await ref
                                                              .read(
                                                                reminderProvider
                                                                    .notifier,
                                                              )
                                                              .setTime(
                                                                hour:
                                                                    picked.hour,
                                                                minute: picked
                                                                    .minute,
                                                                languageCode: state
                                                                    .user
                                                                    .languageCode,
                                                              );
                                                        }
                                                      },
                                                      style: OutlinedButton
                                                          .styleFrom(
                                                        foregroundColor: p.ink,
                                                        side: BorderSide(
                                                          color: p.borderStrong,
                                                        ),
                                                        padding:
                                                            const EdgeInsets
                                                                .symmetric(
                                                          horizontal: 10,
                                                          vertical: 10,
                                                        ),
                                                        shape:
                                                            RoundedRectangleBorder(
                                                          borderRadius:
                                                              BorderRadius
                                                                  .circular(12),
                                                        ),
                                                      ),
                                                      child: FittedBox(
                                                        fit: BoxFit.scaleDown,
                                                        child: Text(
                                                          '${s.reminderTime} (${reminder.formattedTime})',
                                                          maxLines: 1,
                                                          style:
                                                              const TextStyle(
                                                            fontSize: 12,
                                                            fontWeight:
                                                                FontWeight.w700,
                                                          ),
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                  const SizedBox(width: 8),
                                                  Expanded(
                                                    flex: 2,
                                                    child: OutlinedButton(
                                                      onPressed: () async {
                                                        AstralithHaptics
                                                            .light();
                                                        await ref
                                                            .read(
                                                              reminderProvider
                                                                  .notifier,
                                                            )
                                                            .sendTest(
                                                              languageCode: state
                                                                  .user
                                                                  .languageCode,
                                                            );
                                                      },
                                                      style: OutlinedButton
                                                          .styleFrom(
                                                        foregroundColor:
                                                            p.positiveGreen,
                                                        side: BorderSide(
                                                          color: p.positiveGreen
                                                              .withOpacity(
                                                            0.45,
                                                          ),
                                                        ),
                                                        padding:
                                                            const EdgeInsets
                                                                .symmetric(
                                                          horizontal: 10,
                                                          vertical: 10,
                                                        ),
                                                        shape:
                                                            RoundedRectangleBorder(
                                                          borderRadius:
                                                              BorderRadius
                                                                  .circular(12),
                                                        ),
                                                      ),
                                                      child: FittedBox(
                                                        fit: BoxFit.scaleDown,
                                                        child: Text(
                                                          s.testNotification,
                                                          maxLines: 1,
                                                          style:
                                                              const TextStyle(
                                                            fontSize: 12,
                                                            fontWeight:
                                                                FontWeight.w700,
                                                          ),
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                        ],
                                      );
                                    },
                                  ),
                                ],
                              ),
                            ),

                            const SizedBox(height: 18),

                            // 4. Data & App Group
                            _SettingsSectionLabel(
                              text: isId ? 'Data & Aplikasi' : 'Data & App',
                            ),
                            const SizedBox(height: 8),
                            Container(
                              decoration: BoxDecoration(
                                color: p.surface,
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(color: p.border),
                                boxShadow: p.cardShadow,
                              ),
                              child: Column(
                                children: [
                                  if (!state.user.isDemoMode) ...[
                                    _SettingsActionRow(
                                      icon: AwesomeIcon.cloudSync,
                                      iconColor: AstralithColors.skyCyan,
                                      title: s.cloudSync,
                                      subtitle: syncState.isSignedIn
                                          ? '${s.synced} · ${syncState.userEmail ?? state.user.email ?? ''}'
                                          : (syncState.status ==
                                                  SyncStatus.unconfigured
                                              ? s.notConfigured
                                              : s.offlineMode),
                                      subtitleColor: syncState.isSignedIn
                                          ? p.positiveGreen
                                          : null,
                                      compact: compact,
                                      onTap: () {
                                        AstralithHaptics.light();
                                        final rootNav = Navigator.of(context);
                                        rootNav.pop();
                                        showModalBottomSheet(
                                          context: rootNav.context,
                                          isScrollControlled: true,
                                          backgroundColor: Colors.transparent,
                                          builder: (_) =>
                                              const CloudSyncSheet(),
                                        );
                                      },
                                    ),
                                    Divider(
                                      height: 1,
                                      indent: 58,
                                      color: p.divider,
                                    ),
                                  ],
                                  Builder(
                                    builder: (_) {
                                      final updateState =
                                          ref.watch(appUpdateProvider);
                                      final hasUpdate = updateState.hasUpdate;
                                      final latestVer = updateState
                                          .lastResult?.release?.version;
                                      return _SettingsActionRow(
                                        icon: AwesomeIcon.appUpdate,
                                        iconColor: hasUpdate
                                            ? p.positiveGreen
                                            : AstralithColors.solarYellowDeep,
                                        title: s.appUpdates,
                                        subtitle: hasUpdate && latestVer != null
                                            ? '${s.updateAvailable} · v$latestVer'
                                            : 'v${updateState.installedVersion} · ${s.checkForUpdates}',
                                        subtitleColor: hasUpdate
                                            ? p.positiveGreen
                                            : null,
                                        compact: compact,
                                        trailing: hasUpdate
                                            ? Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 8,
                                                  vertical: 3,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: p.positiveGreen
                                                      .withOpacity(0.18),
                                                  borderRadius:
                                                      BorderRadius.circular(10),
                                                ),
                                                child: Text(
                                                  'NEW',
                                                  style: TextStyle(
                                                    color: p.positiveGreen,
                                                    fontSize: 10,
                                                    fontWeight: FontWeight.w800,
                                                  ),
                                                ),
                                              )
                                            : null,
                                        onTap: () {
                                          AstralithHaptics.light();
                                          final rootNav = Navigator.of(context);
                                          rootNav.pop();
                                          ref
                                              .read(appUpdateProvider.notifier)
                                              .checkForUpdates(
                                                languageCode:
                                                    state.user.languageCode,
                                              );
                                          showModalBottomSheet(
                                            context: rootNav.context,
                                            isScrollControlled: true,
                                            backgroundColor: Colors.transparent,
                                            builder: (_) =>
                                                const AppUpdateSheet(),
                                          );
                                        },
                                      );
                                    },
                                  ),
                                  Divider(
                                    height: 1,
                                    indent: 58,
                                    color: p.divider,
                                  ),
                                  _SettingsActionRow(
                                    icon: AwesomeIcon.warning,
                                    iconColor: AstralithColors.novaCoral,
                                    title: isId ? 'Lapor Bug' : 'Report Bug',
                                    compact: compact,
                                    onTap: () {
                                      AstralithHaptics.light();
                                      final rootNav = Navigator.of(context);
                                      rootNav.pop();
                                      showModalBottomSheet(
                                        context: rootNav.context,
                                        isScrollControlled: true,
                                        backgroundColor: Colors.transparent,
                                        builder: (_) => const ReportBugSheet(),
                                      );
                                    },
                                  ),
                                  Divider(
                                    height: 1,
                                    indent: 58,
                                    color: p.divider,
                                  ),
                                  _SettingsActionRow(
                                    icon: AwesomeIcon.shieldTick,
                                    iconColor: p.inkSecondary,
                                    title: s.privacyPolicy,
                                    compact: compact,
                                    onTap: () {
                                      AstralithHaptics.light();
                                      final rootNav = Navigator.of(context);
                                      rootNav.pop();
                                      showModalBottomSheet(
                                        context: rootNav.context,
                                        isScrollControlled: true,
                                        backgroundColor: Colors.transparent,
                                        builder: (_) => PrivacyPolicySheet(
                                          languageCode: state.user.languageCode,
                                        ),
                                      );
                                    },
                                  ),
                                ],
                              ),
                            ),

                            const SizedBox(height: 18),

                            // 5. Account Actions Group
                            _SettingsSectionLabel(
                              text: isId ? 'Akun' : 'Account',
                            ),
                            const SizedBox(height: 8),
                            Container(
                              decoration: BoxDecoration(
                                color: p.surface,
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: AstralithColors.errorRed
                                      .withOpacity(0.22),
                                ),
                                boxShadow: p.cardShadow,
                              ),
                              child: Column(
                                children: [
                                  if (!state.user.isDemoMode &&
                                      !state.user.isGoogleUser &&
                                      (state.user.email ?? '').isNotEmpty) ...[
                                    _SettingsActionRow(
                                      icon: AwesomeIcon.lock,
                                      iconColor: AstralithColors.skyCyan,
                                      title: s.changePassword,
                                      compact: compact,
                                      onTap: () async {
                                        AstralithHaptics.light();
                                        final messenger =
                                            ScaffoldMessenger.of(context);
                                        final changed =
                                            await showModalBottomSheet<bool>(
                                          context: context,
                                          isScrollControlled: true,
                                          backgroundColor: Colors.transparent,
                                          builder: (_) =>
                                              const ChangePasswordSheet(),
                                        );
                                        if (changed == true) {
                                          messenger.showSnackBar(
                                            SnackBar(
                                              content: Text(
                                                s.passwordUpdatedSuccess,
                                              ),
                                              behavior:
                                                  SnackBarBehavior.floating,
                                            ),
                                          );
                                        }
                                      },
                                    ),
                                    Divider(
                                      height: 1,
                                      indent: 58,
                                      color: p.divider,
                                    ),
                                  ],
                                  _SettingsActionRow(
                                    icon: AwesomeIcon.logout,
                                    iconColor: state.user.isDemoMode
                                        ? AstralithColors.solarYellowDeep
                                        : AstralithColors.novaCoral,
                                    title: state.user.isDemoMode
                                        ? s.exitDemoMode
                                        : s.signOutAccount,
                                    titleColor: state.user.isDemoMode
                                        ? (p.isDark
                                            ? AstralithColors.solarYellow
                                            : const Color(0xFF9A7200))
                                        : AstralithColors.novaCoral,
                                    subtitle: state.user.isDemoMode
                                        ? s.demoModeActive
                                        : (state.user.isGoogleUser
                                            ? '${s.connectedViaGoogle} · ${state.user.email ?? ''}'
                                            : null),
                                    compact: compact,
                                    onTap: () async {
                                      AstralithHaptics.medium();
                                      Navigator.of(context).pop();
                                      await ref
                                          .read(astraAiChatProvider.notifier)
                                          .resetAll();
                                      await notifier.signOutAccount();
                                    },
                                  ),
                                  if (!state.user.isDemoMode) ...[
                                    Divider(
                                      height: 1,
                                      indent: 58,
                                      color: p.divider,
                                    ),
                                    _SettingsActionRow(
                                      icon: AwesomeIcon.trash,
                                      iconColor: AstralithColors.errorRed,
                                      title: s.deleteAccountPermanently,
                                      titleColor: AstralithColors.errorRed,
                                      compact: compact,
                                      onTap: () {
                                        AstralithHaptics.medium();
                                        _confirmDeleteAccountPermanently(
                                          context,
                                          ref,
                                          state,
                                        );
                                      },
                                    ),
                                  ],
                                ],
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
        ),
      ),
    );
  }

  Future<void> _confirmDeleteAccountPermanently(
    BuildContext context,
    WidgetRef ref,
    AstralithState state,
  ) async {
    final p = AstralithPalette.of(context);
    final s = state.strings;
    final ctrl = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dlgCtx) => StatefulBuilder(
        builder: (dlgCtx, setDlgState) {
          final matches =
              ctrl.text.trim().toUpperCase() == s.deleteConfirmKeyword;
          return AlertDialog(
            backgroundColor: p.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(22),
            ),
            title: Text(
              s.deleteAccountPermanently,
              style: const TextStyle(
                color: AstralithColors.errorRed,
                fontSize: 17,
                fontWeight: FontWeight.w800,
              ),
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    s.deleteAccountWarning,
                    style: TextStyle(
                      color: p.inkSecondary,
                      fontSize: 13,
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: ctrl,
                    onChanged: (_) => setDlgState(() {}),
                    style: TextStyle(
                      color: p.ink,
                      fontWeight: FontWeight.w700,
                    ),
                    decoration: InputDecoration(
                      hintText: s.deleteConfirmKeyword,
                      hintStyle: TextStyle(color: p.inkTertiary),
                      filled: true,
                      fillColor: p.surfaceElevated,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dlgCtx).pop(false),
                child: Text(
                  s.cancel,
                  style: TextStyle(color: p.inkSecondary),
                ),
              ),
              ElevatedButton(
                onPressed: matches ? () => Navigator.of(dlgCtx).pop(true) : null,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AstralithColors.errorRed,
                  foregroundColor: AstralithColors.pureWhite,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: Text(
                  s.delete,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ],
          );
        },
      ),
    );
    ctrl.dispose();

    if (confirmed == true) {
      AstralithHaptics.medium();
      if (!context.mounted) return;
      final rootNav = Navigator.of(context, rootNavigator: true);
      final messenger = ScaffoldMessenger.of(context);

      // Show non-dismissible progress dialog while verifying cloud & local deletion
      showDialog<void>(
        context: context,
        barrierDismissible: false,
        useRootNavigator: true,
        builder: (_) => PopScope(
          canPop: false,
          child: AlertDialog(
            backgroundColor: p.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(22),
            ),
            content: Row(
              children: [
                const SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.4,
                    color: AstralithColors.errorRed,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    s.deletingAccountProgress,
                    style: TextStyle(
                      color: p.ink,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );

      final result = await ref
          .read(astralithProvider.notifier)
          .deleteAccountPermanently();
      if (result.success) {
        await ref.read(astraAiChatProvider.notifier).resetAll();
      }

      if (rootNav.canPop()) {
        rootNav.pop();
      }
      if (!context.mounted) return;

      if (!result.success) {
        AstralithHaptics.error();
        await showDialog<void>(
          context: context,
          builder: (errCtx) => AlertDialog(
            backgroundColor: p.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(22),
            ),
            title: Text(
              s.deleteAccountFailedTitle,
              style: const TextStyle(
                color: AstralithColors.errorRed,
                fontSize: 16.5,
                fontWeight: FontWeight.w800,
              ),
            ),
            content: Text(
              result.errorMessage ?? 'Unable to delete account.',
              style: TextStyle(
                color: p.inkSecondary,
                fontSize: 13,
                height: 1.45,
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(errCtx).pop(),
                child: Text(
                  s.close,
                  style: TextStyle(
                    color: p.ink,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        );
        return;
      }

      AstralithHaptics.success();
      if (Navigator.of(context).canPop()) {
        Navigator.of(context).pop();
      }
      messenger.showSnackBar(
        SnackBar(
          content: Text(s.accountDeletedSuccess),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }
}

class _FlagIconBadge extends StatelessWidget {
  const _FlagIconBadge({required this.assetPath});

  final String assetPath;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 20,
      height: 15,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(3.5),
        border: Border.all(
          color: Colors.black.withOpacity(0.18),
          width: 0.6,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.12),
            blurRadius: 2,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: SvgPicture.asset(
        assetPath,
        width: 20,
        height: 15,
        fit: BoxFit.cover,
      ),
    );
  }
}

class _CurrencySymbolBadge extends StatelessWidget {
  const _CurrencySymbolBadge({
    required this.symbol,
    required this.color,
  });

  final String symbol;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 21,
      height: 21,
      decoration: BoxDecoration(
        color: color.withOpacity(0.13),
        shape: BoxShape.circle,
        border: Border.all(
          color: color.withOpacity(0.28),
          width: 0.9,
        ),
      ),
      alignment: Alignment.center,
      child: Text(
        symbol,
        maxLines: 1,
        softWrap: false,
        style: AstralithTheme.numericStyle(
          fontSize: symbol.length > 1 ? 9.5 : 12,
          fontWeight: FontWeight.w800,
          color: color,
          letterSpacing: -0.3,
        ),
      ),
    );
  }
}

class _SettingsSectionLabel extends StatelessWidget {
  const _SettingsSectionLabel({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final p = AstralithPalette.of(context);
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Text(
        text.toUpperCase(),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: p.inkTertiary,
          fontSize: 11,
          fontWeight: FontWeight.w700,
          letterSpacing: 1.1,
        ),
      ),
    );
  }
}

class _SettingsActionRow extends StatelessWidget {
  const _SettingsActionRow({
    required this.icon,
    required this.iconColor,
    required this.title,
    this.subtitle,
    this.titleColor,
    this.subtitleColor,
    this.trailing,
    required this.compact,
    required this.onTap,
  });

  final AwesomeIcon icon;
  final Color iconColor;
  final String title;
  final String? subtitle;
  final Color? titleColor;
  final Color? subtitleColor;
  final Widget? trailing;
  final bool compact;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = AstralithPalette.of(context);
    final badgeSize = compact ? 34.0 : 36.0;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 12 : 14,
            vertical: compact ? 11 : 13,
          ),
          child: Row(
            children: [
              Container(
                width: badgeSize,
                height: badgeSize,
                decoration: BoxDecoration(
                  color: iconColor.withOpacity(0.14),
                  borderRadius: BorderRadius.circular(11),
                ),
                alignment: Alignment.center,
                child: AstralithIcon(
                  icon,
                  size: compact ? 17 : 18,
                  color: iconColor,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: titleColor ?? p.ink,
                        fontSize: compact ? 13.5 : 14.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        subtitle!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: subtitleColor ?? p.inkSecondary,
                          fontSize: 11.5,
                          fontWeight: subtitleColor != null
                              ? FontWeight.w600
                              : FontWeight.w400,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              trailing ??
                  AstralithIcon(
                    AwesomeIcon.arrowRight,
                    size: 16,
                    color: p.inkTertiary,
                  ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SettingsSwitchRow extends StatelessWidget {
  const _SettingsSwitchRow({
    required this.icon,
    required this.iconColor,
    required this.title,
    this.subtitle,
    required this.value,
    required this.compact,
    required this.onChanged,
  });

  final AwesomeIcon icon;
  final Color iconColor;
  final String title;
  final String? subtitle;
  final bool value;
  final bool compact;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final p = AstralithPalette.of(context);
    final badgeSize = compact ? 34.0 : 36.0;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => onChanged(!value),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 12 : 14,
            vertical: compact ? 8 : 10,
          ),
          child: Row(
            children: [
              Container(
                width: badgeSize,
                height: badgeSize,
                decoration: BoxDecoration(
                  color: iconColor.withOpacity(0.14),
                  borderRadius: BorderRadius.circular(11),
                ),
                alignment: Alignment.center,
                child: AstralithIcon(
                  icon,
                  size: compact ? 17 : 18,
                  color: iconColor,
                ),
              ),
              const SizedBox(width: 12),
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
                        fontSize: compact ? 13.5 : 14.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        subtitle!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: p.inkSecondary,
                          fontSize: 11.5,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Switch.adaptive(
                value: value,
                activeColor: p.positiveGreen,
                onChanged: onChanged,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
