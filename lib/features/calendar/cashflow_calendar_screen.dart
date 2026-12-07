import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../core/theme/astralith_colors.dart';
import '../../core/theme/astralith_theme.dart';
import '../../core/utils/currency_formatter.dart';
import '../../core/utils/haptics.dart';
import '../../core/widgets/ambient_aurora_backdrop.dart';
import '../../core/widgets/astralith_icon.dart';
import '../../core/widgets/merchant_avatar.dart';
import '../../data/models/recurring_bill.dart';
import '../../data/models/transaction_record.dart';
import '../../services/privacy_mode_service.dart';
import '../../state/astralith_providers.dart';
import '../home/widgets/transaction_detail_sheet.dart';
import '../home/widgets/transactions_bottom_sheet.dart';

/// Monthly Cashflow Heatmap & Cosmic Streak Calendar:
/// Shows daily income/expense activity, upcoming bills due, streak days,
/// and lets users tap any date to inspect all transactions on that day.
class CashflowCalendarScreen extends ConsumerStatefulWidget {
  const CashflowCalendarScreen({super.key});

  @override
  ConsumerState<CashflowCalendarScreen> createState() =>
      _CashflowCalendarScreenState();
}

class _CashflowCalendarScreenState
    extends ConsumerState<CashflowCalendarScreen> {
  late DateTime _focusedMonth;
  late DateTime _selectedDay;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _focusedMonth = DateTime(now.year, now.month, 1);
    _selectedDay = DateTime(now.year, now.month, now.day);
  }

  void _shiftMonth(int delta) {
    AstralithHaptics.light();
    setState(() {
      _focusedMonth = DateTime(_focusedMonth.year, _focusedMonth.month + delta, 1);
      final now = DateTime.now();
      if (_focusedMonth.year == now.year && _focusedMonth.month == now.month) {
        _selectedDay = DateTime(now.year, now.month, now.day);
      } else {
        _selectedDay = DateTime(_focusedMonth.year, _focusedMonth.month, 1);
      }
    });
  }

  static String _monthTitle(DateTime m, {required bool isId}) {
    const idMonths = [
      'Januari',
      'Februari',
      'Maret',
      'April',
      'Mei',
      'Juni',
      'Juli',
      'Agustus',
      'September',
      'Oktober',
      'November',
      'Desember',
    ];
    const enMonths = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ];
    return '${isId ? idMonths[m.month - 1] : enMonths[m.month - 1]} ${m.year}';
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(astralithProvider).valueOrNull;
    final privacy = ref.watch(privacyModeProvider);
    if (state == null) {
      return const Scaffold(
        backgroundColor: AstralithColors.obsidianBg,
        body: Center(
          child: CircularProgressIndicator(color: AstralithColors.solarYellow),
        ),
      );
    }

    final isId = state.user.languageCode == 'id';
    final displayCurrency = state.displayCurrency;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    // Index this month's transactions by day-of-month (1..31)
    final Map<int, List<TransactionRecord>> txsByDay = {};
    final Map<int, double> spendByDay = {};
    final Map<int, double> incomeByDay = {};
    double monthSpend = 0;
    double monthIncome = 0;
    double maxDaySpend = 1;

    for (final tx in state.transactions) {
      if (tx.createdAt.year == _focusedMonth.year &&
          tx.createdAt.month == _focusedMonth.month) {
        final d = tx.createdAt.day;
        txsByDay.putIfAbsent(d, () => []).add(tx);
        final amt = CurrencyFormatter.convert(
          amount: tx.amount,
          fromCurrency: tx.currency,
          toCurrency: displayCurrency,
        );
        if (tx.type == TransactionType.expense) {
          spendByDay[d] = (spendByDay[d] ?? 0) + amt;
          monthSpend += amt;
          if (spendByDay[d]! > maxDaySpend) maxDaySpend = spendByDay[d]!;
        } else if (tx.type == TransactionType.income) {
          incomeByDay[d] = (incomeByDay[d] ?? 0) + amt;
          monthIncome += amt;
        }
      }
    }

    // Index recurring bills due day (1..31)
    final Map<int, List<RecurringBill>> billsByDay = {};
    for (final b in state.recurringBills) {
      if (b.isActive) {
        billsByDay.putIfAbsent(b.dueDayOfMonth, () => []).add(b);
      }
    }

    final daysInMonth =
        DateTime(_focusedMonth.year, _focusedMonth.month + 1, 0).day;
    final firstWeekday = _focusedMonth.weekday; // 1=Mon .. 7=Sun
    final leadingBlanks = firstWeekday - 1;
    final totalCells = ((leadingBlanks + daysInMonth + 6) ~/ 7) * 7;

    final selectedDayTxs = [
      ...(txsByDay[_selectedDay.day] ?? const <TransactionRecord>[]),
    ]..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    final selectedDayBills =
        billsByDay[_selectedDay.day] ?? const <RecurringBill>[];
    final selectedNet =
        (incomeByDay[_selectedDay.day] ?? 0) - (spendByDay[_selectedDay.day] ?? 0);

    String fmt(double v) {
      if (privacy) return PrivacyModeService.maskedAmount(displayCurrency);
      return CurrencyFormatter.formatInline(
        v,
        currency: displayCurrency,
        languageCode: state.user.languageCode,
        compact: true,
      );
    }

    final weekdayLabels = isId
        ? const ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min']
        : const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

    return Scaffold(
      backgroundColor: AstralithColors.obsidianBg,
      body: Stack(
        children: [
          const Positioned.fill(child: AmbientAuroraBackdrop()),
          SafeArea(
            child: Column(
              children: [
                // Top Bar
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                  child: Row(
                    children: [
                      GestureDetector(
                        onTap: () {
                          AstralithHaptics.light();
                          Navigator.of(context).pop();
                        },
                        child: Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: AstralithColors.glassFill,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: AstralithColors.glassBorder,
                            ),
                          ),
                          alignment: Alignment.center,
                          child: const AstralithIcon(
                            AwesomeIcon.arrowLeft,
                            size: 19,
                            color: AstralithColors.pureWhite,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              isId ? 'Kalender Arus Kas' : 'Cashflow Calendar',
                              style: const TextStyle(
                                color: AstralithColors.pureWhite,
                                fontSize: 19,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              isId
                                  ? 'Peta pengeluaran, tagihan & hari aktif streak'
                                  : 'Daily cashflow heatmap, bills & streak tracker',
                              style: const TextStyle(
                                color: AstralithColors.mutedDarkText,
                                fontSize: 11.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 36),
                    children: [
                      // Month Switcher + Summary Strip
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: const Color(0xFF1A1A22),
                          borderRadius: BorderRadius.circular(22),
                          border: Border.all(
                            color: Colors.white.withOpacity(0.08),
                          ),
                        ),
                        child: Column(
                          children: [
                            Row(
                              children: [
                                GestureDetector(
                                  onTap: () => _shiftMonth(-1),
                                  child: Container(
                                    width: 34,
                                    height: 34,
                                    decoration: BoxDecoration(
                                      color: Colors.white.withOpacity(0.07),
                                      shape: BoxShape.circle,
                                    ),
                                    alignment: Alignment.center,
                                    child: const AstralithIcon(
                                      AwesomeIcon.arrowLeft,
                                      size: 16,
                                      color: AstralithColors.pureWhite,
                                    ),
                                  ),
                                ),
                                Expanded(
                                  child: Text(
                                    _monthTitle(_focusedMonth, isId: isId),
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      color: AstralithColors.pureWhite,
                                      fontSize: 16,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                                GestureDetector(
                                  onTap: () => _shiftMonth(1),
                                  child: Container(
                                    width: 34,
                                    height: 34,
                                    decoration: BoxDecoration(
                                      color: Colors.white.withOpacity(0.07),
                                      shape: BoxShape.circle,
                                    ),
                                    alignment: Alignment.center,
                                    child: const AstralithIcon(
                                      AwesomeIcon.arrowRight,
                                      size: 16,
                                      color: AstralithColors.pureWhite,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),

                            // 3-stat Month Strip
                            Row(
                              children: [
                                Expanded(
                                  child: _CalendarStat(
                                    label: isId ? 'Masuk' : 'Income',
                                    value: fmt(monthIncome),
                                    color: AstralithColors.vibrantGreen,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: _CalendarStat(
                                    label: isId ? 'Keluar' : 'Spent',
                                    value: fmt(monthSpend),
                                    color: AstralithColors.solarYellow,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: _CalendarStat(
                                    label: isId ? 'Hari Aktif' : 'Active Days',
                                    value: isId
                                        ? '${txsByDay.length} hr'
                                        : '${txsByDay.length} d',
                                    color: AstralithColors.skyCyan,
                                  ),
                                ),
                              ],
                            ),

                            const SizedBox(height: 14),

                            // Weekday Labels
                            Row(
                              children: weekdayLabels
                                  .map(
                                    (d) => Expanded(
                                      child: Text(
                                        d,
                                        textAlign: TextAlign.center,
                                        style: const TextStyle(
                                          color: AstralithColors.mutedDarkText,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  )
                                  .toList(),
                            ),
                            const SizedBox(height: 8),

                            // Calendar Grid
                            GridView.builder(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              gridDelegate:
                                  const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 7,
                                mainAxisSpacing: 6,
                                crossAxisSpacing: 6,
                                childAspectRatio: 0.92,
                              ),
                              itemCount: totalCells,
                              itemBuilder: (_, idx) {
                                final dayNum = idx - leadingBlanks + 1;
                                if (dayNum < 1 || dayNum > daysInMonth) {
                                  return const SizedBox.shrink();
                                }
                                final cellDate = DateTime(
                                  _focusedMonth.year,
                                  _focusedMonth.month,
                                  dayNum,
                                );
                                final isToday = cellDate == today;
                                final isSelected =
                                    cellDate.year == _selectedDay.year &&
                                        cellDate.month == _selectedDay.month &&
                                        cellDate.day == _selectedDay.day;

                                final daySpend = spendByDay[dayNum] ?? 0;
                                final dayInc = incomeByDay[dayNum] ?? 0;
                                final hasLog = txsByDay.containsKey(dayNum);
                                final hasBill = billsByDay.containsKey(dayNum);
                                final heat = daySpend > 0
                                    ? (daySpend / maxDaySpend).clamp(0.14, 0.45)
                                    : 0.0;

                                return GestureDetector(
                                  onTap: () {
                                    AstralithHaptics.light();
                                    setState(() => _selectedDay = cellDate);
                                  },
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 160),
                                    decoration: BoxDecoration(
                                      color: isSelected
                                          ? AstralithColors.solarYellow
                                          : heat > 0
                                              ? AstralithColors.novaCoral
                                                  .withOpacity(heat)
                                              : hasLog
                                                  ? AstralithColors.vibrantGreen
                                                      .withOpacity(0.14)
                                                  : Colors.white
                                                      .withOpacity(0.04),
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: isSelected
                                            ? AstralithColors.solarYellow
                                            : isToday
                                                ? AstralithColors.skyCyan
                                                : Colors.white
                                                    .withOpacity(0.06),
                                        width: isToday || isSelected ? 1.4 : 0.8,
                                      ),
                                    ),
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Padding(
                                        padding: const EdgeInsets.all(2),
                                        child: Column(
                                          mainAxisSize: MainAxisSize.min,
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          children: [
                                            Text(
                                              '$dayNum',
                                              style: TextStyle(
                                                color: isSelected
                                                    ? AstralithColors.obsidianBg
                                                    : AstralithColors.pureWhite,
                                                fontSize: 13,
                                                fontWeight:
                                                    isSelected || isToday
                                                        ? FontWeight.w900
                                                        : FontWeight.w600,
                                              ),
                                            ),
                                            const SizedBox(height: 3),
                                            Row(
                                              mainAxisSize: MainAxisSize.min,
                                              mainAxisAlignment:
                                                  MainAxisAlignment.center,
                                              children: [
                                                if (dayInc > 0)
                                                  Container(
                                                    width: 4.5,
                                                    height: 4.5,
                                                    margin: const EdgeInsets
                                                        .symmetric(
                                                      horizontal: 1,
                                                    ),
                                                    decoration: BoxDecoration(
                                                      color: isSelected
                                                          ? AstralithColors
                                                              .obsidianBg
                                                          : AstralithColors
                                                              .vibrantGreen,
                                                      shape: BoxShape.circle,
                                                    ),
                                                  ),
                                                if (daySpend > 0)
                                                  Container(
                                                    width: 4.5,
                                                    height: 4.5,
                                                    margin: const EdgeInsets
                                                        .symmetric(
                                                      horizontal: 1,
                                                    ),
                                                    decoration: BoxDecoration(
                                                      color: isSelected
                                                          ? AstralithColors
                                                              .obsidianBg
                                                          : AstralithColors
                                                              .solarYellow,
                                                      shape: BoxShape.circle,
                                                    ),
                                                  ),
                                                if (hasBill)
                                                  Container(
                                                    width: 4.5,
                                                    height: 4.5,
                                                    margin: const EdgeInsets
                                                        .symmetric(
                                                      horizontal: 1,
                                                    ),
                                                    decoration: BoxDecoration(
                                                      color: isSelected
                                                          ? AstralithColors
                                                              .obsidianBg
                                                          : AstralithColors
                                                              .skyCyan,
                                                      shape: BoxShape.circle,
                                                    ),
                                                  ),
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),

                            const SizedBox(height: 10),
                            // Compact Legend
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                _LegendDot(
                                  color: AstralithColors.vibrantGreen,
                                  label: isId ? 'Masuk' : 'Income',
                                ),
                                const SizedBox(width: 12),
                                _LegendDot(
                                  color: AstralithColors.solarYellow,
                                  label: isId ? 'Keluar' : 'Expense',
                                ),
                                const SizedBox(width: 12),
                                _LegendDot(
                                  color: AstralithColors.skyCyan,
                                  label: isId ? 'Tagihan' : 'Bill Due',
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 16),

                      // Selected Day Detail Card (White Sheet Aesthetic matching Transactions)
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: AstralithColors.pureWhite,
                          borderRadius: BorderRadius.circular(22),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            TransactionDaySectionBar(
                              day: _selectedDay,
                              isId: isId,
                              netDisplay: selectedNet,
                              hasFlow: (incomeByDay[_selectedDay.day] ?? 0) > 0 ||
                                  (spendByDay[_selectedDay.day] ?? 0) > 0,
                              count: selectedDayTxs.length,
                              displayCurrency: displayCurrency,
                              languageCode: state.user.languageCode,
                            ),
                            if (selectedDayBills.isNotEmpty) ...[
                              const SizedBox(height: 10),
                              ...selectedDayBills.map((b) {
                                final bAmt = CurrencyFormatter.convert(
                                  amount: b.amount,
                                  fromCurrency: b.currency,
                                  toCurrency: displayCurrency,
                                );
                                return Container(
                                  margin: const EdgeInsets.only(bottom: 6),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 11,
                                    vertical: 8,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AstralithColors.skyCyan
                                        .withOpacity(0.12),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Row(
                                    children: [
                                      const AstralithIcon(
                                        AwesomeIcon.repeat,
                                        size: 15,
                                        color: AstralithColors.skyCyanDeep,
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          '${isId ? 'Tagihan' : 'Bill'}: ${b.title}',
                                          style: const TextStyle(
                                            color: AstralithColors.expenseInk,
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                      Text(
                                        fmt(bAmt),
                                        style: AstralithTheme.numericStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w800,
                                          color: AstralithColors.expenseInk,
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              }),
                            ],
                            const SizedBox(height: 8),
                            if (selectedDayTxs.isEmpty)
                              Padding(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 18),
                                child: Text(
                                  isId
                                      ? 'Tidak ada transaksi di tanggal ini.'
                                      : 'No transactions recorded on this date.',
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    color: AstralithColors.secondaryGray,
                                    fontSize: 13,
                                  ),
                                ),
                              )
                            else
                              ...List.generate(selectedDayTxs.length, (i) {
                                final tx = selectedDayTxs[i];
                                final card = state.cardsById[tx.cardId];
                                final isIncome =
                                    tx.type == TransactionType.income;
                                final dispAmt = CurrencyFormatter.convert(
                                  amount: tx.amount,
                                  fromCurrency: tx.currency,
                                  toCurrency: displayCurrency,
                                );
                                return Column(
                                  children: [
                                    InkWell(
                                      onTap: () {
                                        AstralithHaptics.light();
                                        showModalBottomSheet<void>(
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
                                          vertical: 10,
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
                                                    style: const TextStyle(
                                                      color: AstralithColors
                                                          .expenseInk,
                                                      fontSize: 14.5,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                    ),
                                                  ),
                                                  Text(
                                                    '${state.strings.categoryLabel(tx.category)} · ${DateFormat('HH:mm').format(tx.createdAt)}',
                                                    style: const TextStyle(
                                                      color: AstralithColors
                                                          .secondaryGray,
                                                      fontSize: 12,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            ConstrainedBox(
                                              constraints: const BoxConstraints(
                                                maxWidth: 112,
                                              ),
                                              child: FittedBox(
                                                fit: BoxFit.scaleDown,
                                                alignment:
                                                    Alignment.centerRight,
                                                child: Text(
                                                  privacy
                                                      ? '••••••'
                                                      : CurrencyFormatter
                                                          .formatTransactionRow(
                                                          dispAmt,
                                                          currency:
                                                              displayCurrency,
                                                          isIncome: isIncome,
                                                          languageCode: state
                                                              .user.languageCode,
                                                        ),
                                                  style: AstralithTheme
                                                      .numericStyle(
                                                    fontSize: 14.5,
                                                    fontWeight: FontWeight.w700,
                                                    color: isIncome
                                                        ? AstralithColors
                                                            .vibrantGreen
                                                        : AstralithColors
                                                            .expenseInk,
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                    if (i < selectedDayTxs.length - 1)
                                      const Divider(
                                        height: 1,
                                        indent: 52,
                                        color: AstralithColors.sheetDivider,
                                      ),
                                  ],
                                );
                              }),
                          ],
                        ),
                      ),
                    ],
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

class _CalendarStat extends StatelessWidget {
  const _CalendarStat({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.05),
        borderRadius: BorderRadius.circular(13),
      ),
      child: Column(
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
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
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              maxLines: 1,
              style: const TextStyle(
                color: AstralithColors.mutedDarkText,
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: const TextStyle(
            color: AstralithColors.mutedDarkText,
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}
