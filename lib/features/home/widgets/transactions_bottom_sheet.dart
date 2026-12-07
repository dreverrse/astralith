import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/theme/astralith_colors.dart';
import '../../../core/theme/astralith_theme.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/utils/haptics.dart';
import '../../../core/widgets/astralith_icon.dart';
import '../../../core/widgets/merchant_avatar.dart';
import '../../../data/models/transaction_record.dart';
import '../../../data/models/wallet_card.dart';

/// Pure-white draggable Transactions Bottom Sheet (PRD Sections 3.1, 4.2 & 5.1.4)
class TransactionsBottomSheet extends StatefulWidget {
  const TransactionsBottomSheet({
    super.key,
    required this.transactions,
    required this.cardsById,
    required this.displayCurrency,
    this.languageCode = 'en',
    required this.strings,
    required this.onTapTransaction,
    this.headerKey,
    this.onPullDownRefresh,
    this.hideAmounts = false,
  });

  final List<TransactionRecord> transactions;
  final Map<String, WalletCard> cardsById;
  final String displayCurrency;
  final String languageCode;
  final AppStrings strings;
  final ValueChanged<TransactionRecord> onTapTransaction;
  final Key? headerKey;
  final Future<void> Function()? onPullDownRefresh;
  final bool hideAmounts;

  @override
  State<TransactionsBottomSheet> createState() =>
      _TransactionsBottomSheetState();
}

class _TransactionsBottomSheetState extends State<TransactionsBottomSheet> {
  static const double _minSize = 0.39;
  static const double _midSize = 0.43;
  static const double _maxSize = 0.92;

  final _sheetController = DraggableScrollableController();
  bool _showSearch = false;
  bool _showFilters = false;
  String _searchQuery = '';
  TransactionType? _typeFilter;
  bool _sortByHighest = false;
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _sheetController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _handleHeaderVerticalDrag(DragUpdateDetails details) {
    if (!_sheetController.isAttached) return;
    final screenH = MediaQuery.of(context).size.height;
    if (screenH <= 0) return;
    final next = (_sheetController.size - (details.delta.dy / screenH))
        .clamp(_minSize, _maxSize);
    _sheetController.jumpTo(next);
  }

  bool _isRefreshing = false;

  void _handleHeaderDragEnd(DragEndDetails details) {
    if (!_sheetController.isAttached) return;
    final velocity = details.primaryVelocity ?? 0;
    final atRest = _sheetController.size <= _midSize + 0.03;

    // Pulling down while the sheet is already resting triggers Home refresh!
    if (atRest &&
        (velocity > 260 || _sheetController.size <= _minSize + 0.015) &&
        widget.onPullDownRefresh != null &&
        !_isRefreshing) {
      _isRefreshing = true;
      widget.onPullDownRefresh!().whenComplete(() {
        if (mounted) _isRefreshing = false;
      });
    }

    final target = velocity > 280
        ? _midSize
        : velocity < -280
            ? _maxSize
            : (_sheetController.size > ((_midSize + _maxSize) / 2)
                ? _maxSize
                : _midSize);
    _sheetController.animateTo(
      target,
      duration: const Duration(milliseconds: 240),
      curve: Curves.easeOutCubic,
    );
  }

  void _toggleSheetSnap() {
    if (!_sheetController.isAttached) return;
    AstralithHaptics.light();
    final target = _sheetController.size > 0.70 ? _midSize : _maxSize;
    _sheetController.animateTo(
      target,
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
    );
  }

  List<TransactionRecord> get _filtered {
    final q = _searchQuery.trim().toLowerCase();
    final list = widget.transactions.where((tx) {
      if (_typeFilter != null && tx.type != _typeFilter) return false;
      if (q.isNotEmpty) {
        final matchName = tx.merchantName.toLowerCase().contains(q);
        final matchCat = tx.category.toLowerCase().contains(q) ||
            widget.strings.categoryLabel(tx.category).toLowerCase().contains(q);
        final matchNote = (tx.note ?? '').toLowerCase().contains(q);
        if (!matchName && !matchCat && !matchNote) return false;
      }
      return true;
    }).toList();

    if (_sortByHighest) {
      list.sort((a, b) => b.amount.compareTo(a.amount));
    } else {
      list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    }
    return list;
  }

  List<_TxListItem> _buildGroupedEntries(List<TransactionRecord> items) {
    final entries = <_TxListItem>[];
    if (_sortByHighest) {
      for (int i = 0; i < items.length; i++) {
        entries.add(
          _TxRowItem(
            tx: items[i],
            showDateInRow: true,
            showBottomDivider: i < items.length - 1,
          ),
        );
      }
      return entries;
    }

    int i = 0;
    while (i < items.length) {
      final d = items[i].createdAt;
      final dayKey = DateTime(d.year, d.month, d.day);
      int j = i;
      double netDisplay = 0;
      bool hasFlow = false;

      while (j < items.length) {
        final cur = items[j].createdAt;
        if (cur.year != dayKey.year ||
            cur.month != dayKey.month ||
            cur.day != dayKey.day) {
          break;
        }
        final tx = items[j];
        if (tx.type == TransactionType.income ||
            tx.type == TransactionType.expense) {
          final disp = CurrencyFormatter.convert(
            amount: tx.amount,
            fromCurrency: tx.currency,
            toCurrency: widget.displayCurrency,
          );
          netDisplay += tx.type == TransactionType.income ? disp : -disp;
          hasFlow = true;
        }
        j++;
      }

      entries.add(
        _DayHeaderItem(
          day: dayKey,
          netDisplay: netDisplay,
          hasFlow: hasFlow,
          count: j - i,
          isFirst: entries.isEmpty,
        ),
      );

      for (int k = i; k < j; k++) {
        entries.add(
          _TxRowItem(
            tx: items[k],
            showDateInRow: false,
            showBottomDivider: k < j - 1,
          ),
        );
      }
      i = j;
    }
    return entries;
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.strings;
    final items = _filtered;
    final entries = _buildGroupedEntries(items);
    final isId = widget.languageCode == 'id';

    return DraggableScrollableSheet(
      controller: _sheetController,
      initialChildSize: _midSize,
      minChildSize: _minSize,
      maxChildSize: _maxSize,
      snap: true,
      snapSizes: const [_midSize, _maxSize],
      builder: (context, scrollController) {
        return Container(
          decoration: const BoxDecoration(
            color: AstralithColors.pureWhite,
            borderRadius: BorderRadius.vertical(
              top: Radius.circular(AstralithTheme.sheetRadius),
            ),
            boxShadow: [
              BoxShadow(
                color: Color(0x33000000),
                blurRadius: 24,
                offset: Offset(0, -6),
              ),
            ],
          ),
          child: Column(
            children: [
              // Draggable & Tappable Top Handle + Header so sheet ALWAYS slides down even when empty
              GestureDetector(
                key: widget.headerKey,
                behavior: HitTestBehavior.opaque,
                onVerticalDragUpdate: _handleHeaderVerticalDrag,
                onVerticalDragEnd: _handleHeaderDragEnd,
                onTap: _toggleSheetSnap,
                child: Column(
                  children: [
                    const SizedBox(height: 10),
                    // Subtle grab pill handle
                    Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: const Color(0xFFDCDCE0),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    // Header: Filter/Sort (left), "Transactions" (center), Search (right)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                      child: Row(
                        children: [
                          _HeaderIconButton(
                            icon: AwesomeIcon.filter,
                            active: _showFilters ||
                                _typeFilter != null ||
                                _sortByHighest,
                            onTap: () {
                              AstralithHaptics.light();
                              setState(() => _showFilters = !_showFilters);
                            },
                          ),
                          Expanded(
                            child: Text(
                              s.transactions,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: AstralithColors.expenseInk,
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          _HeaderIconButton(
                            icon: _showSearch
                                ? AwesomeIcon.closeCircle
                                : AwesomeIcon.search,
                            active: _showSearch || _searchQuery.isNotEmpty,
                            onTap: () {
                              AstralithHaptics.light();
                              setState(() {
                                _showSearch = !_showSearch;
                                if (!_showSearch) {
                                  _searchQuery = '';
                                  _searchController.clear();
                                }
                              });
                            },
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              if (_showSearch)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 2, 20, 10),
                  child: TextField(
                    controller: _searchController,
                    autofocus: true,
                    style: const TextStyle(
                      color: AstralithColors.expenseInk,
                      fontSize: 14,
                    ),
                    onChanged: (v) => setState(() => _searchQuery = v),
                    decoration: InputDecoration(
                      hintText: s.searchTransactions,
                      hintStyle: const TextStyle(
                        color: AstralithColors.secondaryGray,
                        fontSize: 14,
                      ),
                      prefixIcon: const Padding(
                        padding: EdgeInsets.all(12),
                        child: AstralithIcon(
                          AwesomeIcon.search,
                          color: AstralithColors.secondaryGray,
                          size: 18,
                        ),
                      ),
                      filled: true,
                      fillColor: AstralithColors.softGrayPill,
                      contentPadding: const EdgeInsets.symmetric(vertical: 10),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ),
              if (_showFilters)
                SizedBox(
                  height: 40,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    children: [
                      _FilterChipPill(
                        label: s.filterAll,
                        selected: _typeFilter == null,
                        onTap: () => setState(() => _typeFilter = null),
                      ),
                      const SizedBox(width: 8),
                      _FilterChipPill(
                        label: s.filterExpense,
                        selected: _typeFilter == TransactionType.expense,
                        onTap: () =>
                            setState(() => _typeFilter = TransactionType.expense),
                      ),
                      const SizedBox(width: 8),
                      _FilterChipPill(
                        label: s.filterIncome,
                        selected: _typeFilter == TransactionType.income,
                        onTap: () =>
                            setState(() => _typeFilter = TransactionType.income),
                      ),
                      const SizedBox(width: 8),
                      _FilterChipPill(
                        label: s.filterTransfer,
                        selected: _typeFilter == TransactionType.transfer,
                        onTap: () => setState(
                          () => _typeFilter = TransactionType.transfer,
                        ),
                      ),
                      const SizedBox(width: 8),
                      _FilterChipPill(
                        label: _sortByHighest ? s.sortHighest : s.sortNewest,
                        selected: _sortByHighest,
                        icon: AwesomeIcon.swap,
                        onTap: () =>
                            setState(() => _sortByHighest = !_sortByHighest),
                      ),
                    ],
                  ),
                ),
              if (_showFilters) const SizedBox(height: 8),
              Expanded(
                child: items.isEmpty
                    // Keep scrollController ALWAYS attached so DraggableScrollableSheet
                    // can be dragged back down smoothly even when all transactions are deleted!
                    ? ListView(
                        controller: scrollController,
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(20, 48, 20, 120),
                        children: [
                          Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const AstralithIcon(
                                  AwesomeIcon.receipt,
                                  size: 36,
                                  color: AstralithColors.secondaryGray,
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  s.noTransactions,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    color: AstralithColors.secondaryGray,
                                    fontSize: 15,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      )
                    : ListView.builder(
                        controller: scrollController,
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(20, 4, 20, 110),
                        itemCount: entries.length,
                        itemBuilder: (context, index) {
                          final entry = entries[index];
                          if (entry is _DayHeaderItem) {
                            return Padding(
                              padding: EdgeInsets.only(
                                top: entry.isFirst ? 4 : 14,
                                bottom: 4,
                              ),
                              child: TransactionDaySectionBar(
                                day: entry.day,
                                isId: isId,
                                netDisplay: entry.netDisplay,
                                hasFlow: entry.hasFlow,
                                count: entry.count,
                                displayCurrency: widget.displayCurrency,
                                languageCode: widget.languageCode,
                                hideAmounts: widget.hideAmounts,
                              ),
                            );
                          }

                          final rowItem = entry as _TxRowItem;
                          final tx = rowItem.tx;
                          final card = widget.cardsById[tx.cardId];
                          final isIncome = tx.type == TransactionType.income;
                          final displayAmount = CurrencyFormatter.convert(
                            amount: tx.amount,
                            fromCurrency: tx.currency,
                            toCurrency: widget.displayCurrency,
                          );
                          final timeMeta = rowItem.showDateInRow
                              ? DateFormat('d MMM, HH:mm').format(tx.createdAt)
                              : DateFormat('HH:mm').format(tx.createdAt);

                          return Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              InkWell(
                                onTap: () {
                                  AstralithHaptics.light();
                                  widget.onTapTransaction(tx);
                                },
                                borderRadius: BorderRadius.circular(16),
                                child: Padding(
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 12),
                                  child: Row(
                                    children: [
                                      MerchantAvatar(
                                        name: tx.merchantName,
                                        category: tx.category,
                                        dotColor: card?.colorTheme.primary ??
                                            AstralithColors.solarYellow,
                                        size: 44,
                                      ),
                                      const SizedBox(width: 14),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              tx.merchantName,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                color:
                                                    AstralithColors.expenseInk,
                                                fontSize: 15.5,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              '${s.categoryLabel(tx.category)} · $timeMeta',
                                              style: const TextStyle(
                                                color: AstralithColors
                                                    .secondaryGray,
                                                fontSize: 12.5,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Text(
                                        widget.hideAmounts
                                            ? '••••••'
                                            : CurrencyFormatter
                                                .formatTransactionRow(
                                                displayAmount,
                                                currency:
                                                    widget.displayCurrency,
                                                isIncome: isIncome,
                                                languageCode:
                                                    widget.languageCode,
                                              ),
                                        style: AstralithTheme.numericStyle(
                                          fontSize: 15.5,
                                          fontWeight: FontWeight.w700,
                                          color: isIncome
                                              ? AstralithColors.vibrantGreen
                                              : AstralithColors.expenseInk,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              if (rowItem.showBottomDivider)
                                const Divider(
                                  height: 1,
                                  indent: 58,
                                  color: AstralithColors.sheetDivider,
                                ),
                            ],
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
}

class _HeaderIconButton extends StatelessWidget {
  const _HeaderIconButton({
    required this.icon,
    required this.active,
    required this.onTap,
  });

  final AwesomeIcon icon;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: active
              ? AstralithColors.expenseInk
              : AstralithColors.softGrayPill,
          shape: BoxShape.circle,
        ),
        alignment: Alignment.center,
        child: AstralithIcon(
          icon,
          size: 19,
          color: active ? AstralithColors.pureWhite : AstralithColors.expenseInk,
        ),
      ),
    );
  }
}

class _FilterChipPill extends StatelessWidget {
  const _FilterChipPill({
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final AwesomeIcon? icon;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        AstralithHaptics.light();
        onTap();
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: selected
              ? AstralithColors.expenseInk
              : AstralithColors.softGrayPill,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              AstralithIcon(
                icon!,
                size: 14,
                color: selected
                    ? AstralithColors.pureWhite
                    : AstralithColors.expenseInk,
              ),
              const SizedBox(width: 4),
            ],
            Text(
              label,
              style: TextStyle(
                color: selected
                    ? AstralithColors.pureWhite
                    : AstralithColors.expenseInk,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

sealed class _TxListItem {
  const _TxListItem();
}

final class _DayHeaderItem extends _TxListItem {
  const _DayHeaderItem({
    required this.day,
    required this.netDisplay,
    required this.hasFlow,
    required this.count,
    required this.isFirst,
  });

  final DateTime day;
  final double netDisplay;
  final bool hasFlow;
  final int count;
  final bool isFirst;
}

final class _TxRowItem extends _TxListItem {
  const _TxRowItem({
    required this.tx,
    required this.showDateInRow,
    required this.showBottomDivider,
  });

  final TransactionRecord tx;
  final bool showDateInRow;
  final bool showBottomDivider;
}

/// Offline-safe bilingual day & date label formatter (zero intl locale init needed).
/// Examples:
///   ID: "Hari Ini · Senin, 7 Des 2026" | "Kemarin · Minggu, 6 Des 2026" | "Sabtu, 5 Des 2026"
///   EN: "Today · Mon, 7 Dec 2026" | "Yesterday · Sun, 6 Dec 2026" | "Sat, 5 Dec 2026"
String formatTransactionDayLabel(
  DateTime day, {
  required bool isId,
  DateTime? now,
}) {
  const idDays = <String>[
    'Senin',
    'Selasa',
    'Rabu',
    'Kamis',
    'Jumat',
    'Sabtu',
    'Minggu',
  ];
  const enDays = <String>['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  const idMonths = <String>[
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'Mei',
    'Jun',
    'Jul',
    'Agu',
    'Sep',
    'Okt',
    'Nov',
    'Des',
  ];
  const enMonths = <String>[
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  final ref = now ?? DateTime.now();
  final today = DateTime(ref.year, ref.month, ref.day);
  final target = DateTime(day.year, day.month, day.day);
  final diffDays = today.difference(target).inDays;

  final dayName = isId ? idDays[day.weekday - 1] : enDays[day.weekday - 1];
  final monthName = isId ? idMonths[day.month - 1] : enMonths[day.month - 1];
  final datePart = '$dayName, ${day.day} $monthName ${day.year}';

  if (diffDays == 0) {
    return '${isId ? 'Hari Ini' : 'Today'} · $datePart';
  }
  if (diffDays == 1) {
    return '${isId ? 'Kemarin' : 'Yesterday'} · $datePart';
  }
  return datePart;
}

/// Crisp per-day & date section divider bar used in Transactions & Card History lists.
class TransactionDaySectionBar extends StatelessWidget {
  const TransactionDaySectionBar({
    super.key,
    required this.day,
    required this.isId,
    required this.netDisplay,
    required this.hasFlow,
    required this.count,
    required this.displayCurrency,
    required this.languageCode,
    this.hideAmounts = false,
  });

  final DateTime day;
  final bool isId;
  final double netDisplay;
  final bool hasFlow;
  final int count;
  final String displayCurrency;
  final String languageCode;
  final bool hideAmounts;

  @override
  Widget build(BuildContext context) {
    final label = formatTransactionDayLabel(day, isId: isId);
    final isPositive = netDisplay >= 0;
    final rightText = hideAmounts
        ? '••••••'
        : hasFlow
            ? CurrencyFormatter.formatTransactionRow(
                netDisplay.abs(),
                currency: displayCurrency,
                isIncome: isPositive,
                languageCode: languageCode,
                compact: true,
              )
            : (isId ? '$count transaksi' : '$count items');

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: const Color(0xFFF3F4F7),
        borderRadius: BorderRadius.circular(11),
        border: Border.all(
          color: const Color(0xFFE6E8EE),
          width: 0.9,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: hasFlow
                  ? (isPositive
                      ? AstralithColors.vibrantGreen
                      : AstralithColors.expenseInk.withOpacity(0.55))
                  : AstralithColors.secondaryGray,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AstralithColors.expenseInk,
                fontSize: 12,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.1,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            rightText,
            style: AstralithTheme.numericStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: hasFlow && isPositive
                  ? AstralithColors.vibrantGreen
                  : AstralithColors.secondaryGray,
            ),
          ),
        ],
      ),
    );
  }
}
