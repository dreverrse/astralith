import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/astralith_colors.dart';
import '../../core/theme/astralith_theme.dart';
import '../../core/utils/currency_formatter.dart';
import '../../core/utils/haptics.dart';
import '../../core/utils/thousands_input_formatter.dart';
import '../../core/widgets/ambient_aurora_backdrop.dart';
import '../../core/widgets/astralith_icon.dart';
import '../../core/widgets/astralith_money_text.dart';
import '../../core/widgets/smooth_segmented_control.dart';
import '../../data/models/recurring_bill.dart';
import '../../data/models/wallet_card.dart';
import '../../state/astralith_providers.dart';

/// Recurring Transactions / Tagihan Berulang Management Screen (v2.1.4)
class RecurringBillsScreen extends ConsumerStatefulWidget {
  const RecurringBillsScreen({super.key});

  @override
  ConsumerState<RecurringBillsScreen> createState() =>
      _RecurringBillsScreenState();
}

class _RecurringBillsScreenState extends ConsumerState<RecurringBillsScreen> {
  int _filterIndex = 0; // 0 = All, 1 = Upcoming/Unpaid, 2 = Paid This Month

  static AwesomeIcon _iconForCategory(String category) => switch (category) {
        'Subscriptions' => AwesomeIcon.devices,
        'Utilities' => AwesomeIcon.home,
        'Tech & Gear' => AwesomeIcon.wifi,
        'Food & Dining' => AwesomeIcon.coffee,
        'Transport' => AwesomeIcon.car,
        _ => AwesomeIcon.repeat,
      };

  static Color _accentForCategory(String category, WalletCard? card) {
    if (card != null) return card.colorTheme.primary;
    return switch (category) {
      'Subscriptions' => AstralithColors.astralViolet,
      'Utilities' => AstralithColors.solarYellow,
      'Tech & Gear' => AstralithColors.skyCyan,
      'Food & Dining' => AstralithColors.novaCoral,
      'Transport' => AstralithColors.mintEmerald,
      _ => AstralithColors.solarYellow,
    };
  }

  static String _localizedCategory(String category, bool isId) {
    if (!isId) return category;
    return switch (category) {
      'Subscriptions' => 'Langganan',
      'Utilities' => 'Listrik & Air',
      'Tech & Gear' => 'Internet & Cloud',
      'Food & Dining' => 'Konsumsi',
      'Transport' => 'Transportasi',
      _ => 'Umum',
    };
  }

  static String _localizedFrequency(RecurringFrequency f, bool isId) {
    if (!isId) {
      return switch (f) {
        RecurringFrequency.weekly => 'Weekly',
        RecurringFrequency.monthly => 'Monthly',
        RecurringFrequency.yearly => 'Yearly',
      };
    }
    return switch (f) {
      RecurringFrequency.weekly => 'Mingguan',
      RecurringFrequency.monthly => 'Bulanan',
      RecurringFrequency.yearly => 'Tahunan',
    };
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(astralithProvider).valueOrNull;
    if (state == null) {
      return const Scaffold(
        backgroundColor: AstralithColors.obsidianBg,
        body: Center(
          child: CircularProgressIndicator(color: AstralithColors.solarYellow),
        ),
      );
    }

    final s = state.strings;
    final isId = state.user.languageCode == 'id';
    final now = DateTime.now();
    final bills = state.recurringBills;

    final activeBills = bills.where((b) => b.isActive).toList();
    final paidBills = bills.where((b) => b.isPaidForDate(now)).toList();
    final unpaidBills = bills.where((b) => !b.isPaidForDate(now)).toList();
    final autoCount = activeBills.where((b) => b.autoPost).length;

    double paidThisMonthDisplay = 0;
    for (final b in paidBills) {
      if (!b.isActive) continue;
      final base = CurrencyFormatter.convert(
        amount: b.amount,
        fromCurrency: b.currency,
        toCurrency: state.displayCurrency,
      );
      paidThisMonthDisplay += switch (b.frequency) {
        RecurringFrequency.weekly => base * 4,
        RecurringFrequency.monthly => base,
        RecurringFrequency.yearly => base / 12,
      };
    }

    final monthlyTotal = state.monthlyRecurringCommitment;
    final paidRatio = monthlyTotal <= 0
        ? 0.0
        : (paidThisMonthDisplay / monthlyTotal).clamp(0.0, 1.0);

    final filteredBills = switch (_filterIndex) {
      1 => unpaidBills,
      2 => paidBills,
      _ => bills,
    };

    // Sort unpaid soonest first, paid at bottom
    final sortedBills = [...filteredBills]..sort((a, b) {
        final ap = a.isPaidForDate(now);
        final bp = b.isPaidForDate(now);
        if (ap != bp) return ap ? 1 : -1;
        return a.daysUntilDue(now).compareTo(b.daysUntilDue(now));
      });

    return Scaffold(
      backgroundColor: AstralithColors.obsidianBg,
      body: Stack(
        children: [
          const Positioned.fill(child: AmbientAuroraBackdrop()),
          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final compact = constraints.maxWidth < 360;
                final hPad = compact ? 14.0 : 20.0;

                return Column(
                  children: [
                    // 1. Clean Responsive Top Bar
                    Padding(
                      padding: EdgeInsets.fromLTRB(hPad - 8, 8, hPad, 10),
                      child: Row(
                        children: [
                          IconButton(
                            onPressed: () {
                              AstralithHaptics.light();
                              Navigator.of(context).pop();
                            },
                            icon: const AstralithIcon(
                              AwesomeIcon.arrowLeft,
                              color: AstralithColors.pureWhite,
                              size: 22,
                            ),
                          ),
                          const SizedBox(width: 2),
                          Expanded(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(
                                s.recurringBills,
                                maxLines: 1,
                                style: const TextStyle(
                                  color: AstralithColors.pureWhite,
                                  fontSize: 21,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.3,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Material(
                            color: AstralithColors.pureWhite,
                            borderRadius: BorderRadius.circular(22),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(22),
                              onTap: () {
                                AstralithHaptics.medium();
                                _showBillEditor(context, state.cards);
                              },
                              child: Padding(
                                padding: EdgeInsets.symmetric(
                                  horizontal: compact ? 12 : 14,
                                  vertical: 9,
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const AstralithIcon(
                                      AwesomeIcon.addCircle,
                                      size: 16,
                                      color: AstralithColors.obsidianBg,
                                    ),
                                    const SizedBox(width: 5),
                                    Text(
                                      isId ? 'Tagihan' : 'Add Bill',
                                      style: const TextStyle(
                                        color: AstralithColors.obsidianBg,
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w800,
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

                    // 2. Scrollable Body
                    Expanded(
                      child: ListView(
                        padding: EdgeInsets.fromLTRB(hPad, 4, hPad, 32),
                        children: [
                          // Hero Commitment & Monthly Payment Progress Dashboard
                          _RecurringHeroCard(
                            isId: isId,
                            compact: compact,
                            title: s.monthlyCommitment,
                            monthlyTotal: monthlyTotal,
                            paidThisMonth: paidThisMonthDisplay,
                            paidRatio: paidRatio,
                            activeCount: activeBills.length,
                            paidCount: paidBills.length,
                            unpaidCount: unpaidBills.length,
                            autoCount: autoCount,
                            currency: state.displayCurrency,
                            languageCode: state.user.languageCode,
                          ),

                          const SizedBox(height: 16),

                          if (bills.isNotEmpty) ...[
                            SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: Row(
                                children: [
                                  _BillFilterPill(
                                    label: isId
                                        ? 'Semua (${bills.length})'
                                        : 'All (${bills.length})',
                                    active: _filterIndex == 0,
                                    accent: AstralithColors.pureWhite,
                                    onTap: () {
                                      AstralithHaptics.light();
                                      setState(() => _filterIndex = 0);
                                    },
                                  ),
                                  const SizedBox(width: 8),
                                  _BillFilterPill(
                                    label: isId
                                        ? 'Belum Dibayar (${unpaidBills.length})'
                                        : 'Upcoming (${unpaidBills.length})',
                                    active: _filterIndex == 1,
                                    accent: AstralithColors.solarYellow,
                                    onTap: () {
                                      AstralithHaptics.light();
                                      setState(() => _filterIndex = 1);
                                    },
                                  ),
                                  const SizedBox(width: 8),
                                  _BillFilterPill(
                                    label: isId
                                        ? 'Lunas Bulan Ini (${paidBills.length})'
                                        : 'Paid (${paidBills.length})',
                                    active: _filterIndex == 2,
                                    accent: AstralithColors.vibrantGreen,
                                    onTap: () {
                                      AstralithHaptics.light();
                                      setState(() => _filterIndex = 2);
                                    },
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 14),
                          ],

                          if (bills.isEmpty)
                            _EmptyBillsStarter(
                              isId: isId,
                              compact: compact,
                              onPickTemplate: (title, category) {
                                AstralithHaptics.light();
                                _showBillEditor(
                                  context,
                                  state.cards,
                                  presetTitle: title,
                                  presetCategory: category,
                                );
                              },
                              onCreateCustom: () {
                                AstralithHaptics.medium();
                                _showBillEditor(context, state.cards);
                              },
                            )
                          else if (sortedBills.isEmpty)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 42),
                              child: Column(
                                children: [
                                  Container(
                                    width: 54,
                                    height: 54,
                                    decoration: BoxDecoration(
                                      color: AstralithColors.vibrantGreen
                                          .withOpacity(0.14),
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: AstralithColors.vibrantGreen
                                            .withOpacity(0.32),
                                      ),
                                    ),
                                    alignment: Alignment.center,
                                    child: const AstralithIcon(
                                      AwesomeIcon.tickCircle,
                                      size: 24,
                                      color: AstralithColors.vibrantGreen,
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  Text(
                                    _filterIndex == 1
                                        ? (isId
                                            ? 'Semua tagihan bulan ini sudah dibayar!'
                                            : 'All bills for this month are paid!')
                                        : (isId
                                            ? 'Belum ada tagihan di filter ini.'
                                            : 'No bills match this filter yet.'),
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      color: AstralithColors.mutedDarkText,
                                      fontSize: 13.5,
                                    ),
                                  ),
                                ],
                              ),
                            )
                          else
                            ...sortedBills.map((bill) {
                              final card = state.cardsById[bill.cardId];
                              final amountDisplay = CurrencyFormatter.convert(
                                amount: bill.amount,
                                fromCurrency: bill.currency,
                                toCurrency: state.displayCurrency,
                              );
                              final isPaid = bill.isPaidForDate(now);
                              final daysLeft = bill.daysUntilDue(now);
                              final accent =
                                  _accentForCategory(bill.category, card);

                              return Padding(
                                padding: const EdgeInsets.only(bottom: 12),
                                child: _RecurringBillCard(
                                  bill: bill,
                                  card: card,
                                  amountDisplay: amountDisplay,
                                  currency: state.displayCurrency,
                                  languageCode: state.user.languageCode,
                                  isId: isId,
                                  compact: compact,
                                  isPaid: isPaid,
                                  daysLeft: daysLeft,
                                  icon: _iconForCategory(bill.category),
                                  accent: accent,
                                  categoryLabel:
                                      _localizedCategory(bill.category, isId),
                                  frequencyLabel: _localizedFrequency(
                                    bill.frequency,
                                    isId,
                                  ),
                                  payNowLabel: s.payNow,
                                  paidThisMonthLabel: s.paidThisMonth,
                                  dueLabel: s.dueInDays(daysLeft),
                                  onToggleAutoPost: () {
                                    AstralithHaptics.light();
                                    ref
                                        .read(astralithProvider.notifier)
                                        .updateRecurringBill(
                                          bill.copyWith(
                                            autoPost: !bill.autoPost,
                                          ),
                                        );
                                  },
                                  onPayNow: () async {
                                    AstralithHaptics.medium();
                                    final ok = await ref
                                        .read(astralithProvider.notifier)
                                        .payRecurringBillNow(bill);
                                    if (!context.mounted) return;
                                    if (ok) {
                                      AstralithHaptics.success();
                                      ScaffoldMessenger.of(context)
                                        ..hideCurrentSnackBar()
                                        ..showSnackBar(
                                          SnackBar(
                                            content: Text(s.billPaidSuccess),
                                            backgroundColor:
                                                AstralithColors.vibrantGreen,
                                          ),
                                        );
                                    } else {
                                      AstralithHaptics.error();
                                      ScaffoldMessenger.of(context)
                                        ..hideCurrentSnackBar()
                                        ..showSnackBar(
                                          SnackBar(
                                            content:
                                                Text(s.insufficientBalance),
                                            backgroundColor:
                                                AstralithColors.errorRed,
                                          ),
                                        );
                                    }
                                  },
                                  onEdit: () {
                                    AstralithHaptics.light();
                                    _showBillEditor(
                                      context,
                                      state.cards,
                                      existing: bill,
                                    );
                                  },
                                  onDelete: () =>
                                      _confirmDeleteBill(context, state, bill),
                                ),
                              );
                            }),
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmDeleteBill(
    BuildContext context,
    AstralithState state,
    RecurringBill bill,
  ) async {
    final isId = state.user.languageCode == 'id';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dlgCtx) => AlertDialog(
        backgroundColor: const Color(0xFF1F1F25),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: Text(
          isId ? 'Hapus Tagihan?' : 'Delete Recurring Bill?',
          style: const TextStyle(
            color: AstralithColors.pureWhite,
            fontSize: 17,
            fontWeight: FontWeight.w800,
          ),
        ),
        content: Text(
          isId
              ? 'Tagihan "${bill.title}" akan dihapus dari jadwal rutinmu.'
              : '"${bill.title}" will be removed from your recurring schedule.',
          style: const TextStyle(
            color: AstralithColors.mutedDarkText,
            fontSize: 13.5,
            height: 1.45,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dlgCtx).pop(false),
            child: Text(
              state.strings.cancel,
              style: const TextStyle(color: AstralithColors.mutedDarkText),
            ),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(dlgCtx).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AstralithColors.errorRed,
              foregroundColor: AstralithColors.pureWhite,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: Text(
              state.strings.delete,
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      AstralithHaptics.medium();
      await ref.read(astralithProvider.notifier).deleteRecurringBill(bill.id);
    }
  }

  void _showBillEditor(
    BuildContext context,
    List<WalletCard> cards, {
    RecurringBill? existing,
    String? presetTitle,
    String? presetCategory,
  }) {
    if (cards.isEmpty) {
      AstralithHaptics.error();
      final isId =
          ref.read(astralithProvider).valueOrNull?.user.languageCode == 'id';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isId
                ? 'Tambahkan minimal 1 dompet terlebih dahulu.'
                : 'Add at least 1 wallet card first.',
          ),
          backgroundColor: AstralithColors.errorRed,
        ),
      );
      return;
    }
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _RecurringBillFormSheet(
        cards: cards,
        existing: existing,
        presetTitle: presetTitle,
        presetCategory: presetCategory,
      ),
    );
  }
}

class _RecurringHeroCard extends StatelessWidget {
  const _RecurringHeroCard({
    required this.isId,
    required this.compact,
    required this.title,
    required this.monthlyTotal,
    required this.paidThisMonth,
    required this.paidRatio,
    required this.activeCount,
    required this.paidCount,
    required this.unpaidCount,
    required this.autoCount,
    required this.currency,
    required this.languageCode,
  });

  final bool isId;
  final bool compact;
  final String title;
  final double monthlyTotal;
  final double paidThisMonth;
  final double paidRatio;
  final int activeCount;
  final int paidCount;
  final int unpaidCount;
  final int autoCount;
  final String currency;
  final String languageCode;

  @override
  Widget build(BuildContext context) {
    final remaining = (monthlyTotal - paidThisMonth).clamp(0.0, double.infinity);
    final pct = (paidRatio * 100).round();

    return ClipRRect(
      borderRadius: BorderRadius.circular(28),
      child: Container(
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF282317), Color(0xFF1A191E), Color(0xFF141418)],
          ),
          borderRadius: BorderRadius.circular(28),
          border: Border.all(
            color: AstralithColors.solarYellow.withOpacity(0.26),
          ),
        ),
        child: Stack(
          children: [
            Positioned(
              right: -28,
              top: -28,
              child: Container(
                width: 132,
                height: 132,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      AstralithColors.solarYellow.withOpacity(0.20),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.all(compact ? 16 : 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const AstralithIcon(
                        AwesomeIcon.repeat,
                        size: 14,
                        color: AstralithColors.solarYellow,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AstralithColors.mutedDarkText,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AstralithColors.solarYellow.withOpacity(0.16),
                          borderRadius: BorderRadius.circular(11),
                          border: Border.all(
                            color: AstralithColors.solarYellow.withOpacity(0.32),
                          ),
                        ),
                        child: Text(
                          isId
                              ? '$activeCount aktif'
                              : '$activeCount active',
                          style: const TextStyle(
                            color: AstralithColors.solarYellow,
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: AstralithMoneyText(
                      amount: monthlyTotal,
                      currency: currency,
                      languageCode: languageCode,
                      compact: true,
                      fontSize: compact ? 26 : 30,
                      fontWeight: FontWeight.w800,
                      color: AstralithColors.pureWhite,
                    ),
                  ),
                  if (monthlyTotal > 0) ...[
                    const SizedBox(height: 3),
                    Text(
                      '≈ ${CurrencyFormatter.formatInline(monthlyTotal * 12, currency: currency, languageCode: languageCode, compact: true)} / ${isId ? 'tahun' : 'year'}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AstralithColors.mutedDarkText,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  // Monthly Paid Progress Bar
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          isId
                              ? 'Terbayar bulan ini ($pct%)'
                              : 'Paid this month ($pct%)',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AstralithColors.mutedDarkText,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '${isId ? 'Sisa' : 'Left'} ${CurrencyFormatter.formatInline(remaining, currency: currency, languageCode: languageCode, compact: true)}',
                        style: AstralithTheme.numericStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: remaining == 0 && monthlyTotal > 0
                              ? AstralithColors.vibrantGreen
                              : AstralithColors.pureWhite,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 7),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final fillW = (constraints.maxWidth * paidRatio)
                          .clamp(0.0, constraints.maxWidth);
                      return Container(
                        height: 8,
                        width: double.infinity,
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.08),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        alignment: Alignment.centerLeft,
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 360),
                          curve: Curves.easeOutCubic,
                          width: fillW,
                          height: 8,
                          decoration: const BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                AstralithColors.solarYellow,
                                AstralithColors.vibrantGreen,
                              ],
                            ),
                            borderRadius: BorderRadius.all(Radius.circular(8)),
                          ),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      _HeroMetaChip(
                        text: isId
                            ? '$paidCount lunas'
                            : '$paidCount paid',
                        color: AstralithColors.vibrantGreen,
                      ),
                      _HeroMetaChip(
                        text: isId
                            ? '$unpaidCount menunggu'
                            : '$unpaidCount pending',
                        color: AstralithColors.solarYellow,
                      ),
                      _HeroMetaChip(
                        text: isId
                            ? '$autoCount auto-catat'
                            : '$autoCount auto-post',
                        color: AstralithColors.skyCyan,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HeroMetaChip extends StatelessWidget {
  const _HeroMetaChip({required this.text, required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.14),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withOpacity(0.28)),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _BillFilterPill extends StatelessWidget {
  const _BillFilterPill({
    required this.label,
    required this.active,
    required this.accent,
    required this.onTap,
  });

  final String label;
  final bool active;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
        decoration: BoxDecoration(
          color: active ? accent.withOpacity(0.18) : const Color(0xFF1A1A20),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: active
                ? accent.withOpacity(0.55)
                : Colors.white.withOpacity(0.08),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: active ? accent : AstralithColors.mutedDarkText,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class _EmptyBillsStarter extends StatelessWidget {
  const _EmptyBillsStarter({
    required this.isId,
    required this.compact,
    required this.onPickTemplate,
    required this.onCreateCustom,
  });

  final bool isId;
  final bool compact;
  final void Function(String title, String category) onPickTemplate;
  final VoidCallback onCreateCustom;

  @override
  Widget build(BuildContext context) {
    final templates = [
      (
        title: isId ? 'Wi-Fi / Internet' : 'Home Internet',
        sub: isId ? 'Tagihan bulanan rutin' : 'Monthly broadband',
        category: 'Tech & Gear',
        icon: AwesomeIcon.wifi,
        accent: AstralithColors.skyCyan,
      ),
      (
        title: isId ? 'Langganan Streaming' : 'Streaming Plan',
        sub: isId ? 'Musik, video, cloud' : 'Music, video, cloud',
        category: 'Subscriptions',
        icon: AwesomeIcon.devices,
        accent: AstralithColors.astralViolet,
      ),
      (
        title: isId ? 'Listrik & Air' : 'Electricity & Water',
        sub: isId ? 'PLN, PDAM, iuran' : 'Utilities & upkeep',
        category: 'Utilities',
        icon: AwesomeIcon.home,
        accent: AstralithColors.solarYellow,
      ),
      (
        title: isId ? 'Transport & Parkir' : 'Commute & Pass',
        sub: isId ? 'Langganan tol / parkir' : 'Transit & parking',
        category: 'Transport',
        icon: AwesomeIcon.car,
        accent: AstralithColors.mintEmerald,
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Text(
            isId
                ? 'Mulai cepat dari template tagihan'
                : 'Quick start from bill templates',
            style: const TextStyle(
              color: AstralithColors.pureWhite,
              fontSize: 14.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: templates.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
            childAspectRatio: compact ? 1.25 : 1.38,
          ),
          itemBuilder: (_, idx) {
            final t = templates[idx];
            return Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(22),
                onTap: () => onPickTemplate(t.title, t.category),
                child: Container(
                  padding: EdgeInsets.all(compact ? 12 : 14),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Color.alphaBlend(
                          t.accent.withOpacity(0.14),
                          const Color(0xFF1D1D23),
                        ),
                        const Color(0xFF151519),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: t.accent.withOpacity(0.28)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color: t.accent.withOpacity(0.18),
                              borderRadius: BorderRadius.circular(11),
                            ),
                            alignment: Alignment.center,
                            child: AstralithIcon(
                              t.icon,
                              size: 18,
                              color: t.accent,
                            ),
                          ),
                          const Spacer(),
                          AstralithIcon(
                            AwesomeIcon.addCircle,
                            size: 16,
                            color: t.accent.withOpacity(0.85),
                          ),
                        ],
                      ),
                      const Spacer(),
                      Text(
                        t.title,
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
                        t.sub,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AstralithColors.mutedDarkText,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 14),
        OutlinedButton(
          onPressed: onCreateCustom,
          style: OutlinedButton.styleFrom(
            foregroundColor: AstralithColors.pureWhite,
            side: BorderSide(color: Colors.white.withOpacity(0.18)),
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
            ),
          ),
          child: Text(
            isId ? '+ Tambah Tagihan Kustom' : '+ Add Custom Bill',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
  }
}

class _RecurringBillCard extends StatelessWidget {
  const _RecurringBillCard({
    required this.bill,
    required this.card,
    required this.amountDisplay,
    required this.currency,
    required this.languageCode,
    required this.isId,
    required this.compact,
    required this.isPaid,
    required this.daysLeft,
    required this.icon,
    required this.accent,
    required this.categoryLabel,
    required this.frequencyLabel,
    required this.payNowLabel,
    required this.paidThisMonthLabel,
    required this.dueLabel,
    required this.onToggleAutoPost,
    required this.onPayNow,
    required this.onEdit,
    required this.onDelete,
  });

  final RecurringBill bill;
  final WalletCard? card;
  final double amountDisplay;
  final String currency;
  final String languageCode;
  final bool isId;
  final bool compact;
  final bool isPaid;
  final int daysLeft;
  final AwesomeIcon icon;
  final Color accent;
  final String categoryLabel;
  final String frequencyLabel;
  final String payNowLabel;
  final String paidThisMonthLabel;
  final String dueLabel;
  final VoidCallback onToggleAutoPost;
  final VoidCallback onPayNow;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final isUrgent = !isPaid && daysLeft <= 3;
    final cardAccent = isPaid ? AstralithColors.vibrantGreen : accent;
    final statusColor = isPaid
        ? AstralithColors.vibrantGreen
        : (isUrgent
            ? AstralithColors.novaCoral
            : AstralithColors.solarYellow);

    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color.alphaBlend(
                cardAccent.withOpacity(isPaid ? 0.10 : 0.12),
                const Color(0xFF1D1D23),
              ),
              const Color(0xFF151519),
            ],
          ),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: isUrgent
                ? AstralithColors.novaCoral.withOpacity(0.45)
                : cardAccent.withOpacity(0.24),
          ),
        ),
        child: Padding(
          padding: EdgeInsets.all(compact ? 14 : 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header: Category Icon + Title/Wallet + Amount
              Row(
                children: [
                  Container(
                    width: compact ? 38 : 42,
                    height: compact ? 38 : 42,
                    decoration: BoxDecoration(
                      color: cardAccent.withOpacity(0.18),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: cardAccent.withOpacity(0.32)),
                    ),
                    alignment: Alignment.center,
                    child: AstralithIcon(
                      isPaid ? AwesomeIcon.tickCircle : icon,
                      color: cardAccent,
                      size: compact ? 19 : 21,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          bill.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: AstralithColors.pureWhite,
                            fontSize: compact ? 14.5 : 15.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${card?.label ?? (isId ? 'Dompet' : 'Wallet')} · $categoryLabel',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AstralithColors.mutedDarkText,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: compact ? 108 : 132),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerRight,
                          child: Text(
                            CurrencyFormatter.formatInline(
                              amountDisplay,
                              currency: currency,
                              languageCode: languageCode,
                              compact: true,
                            ),
                            maxLines: 1,
                            style: AstralithTheme.numericStyle(
                              fontSize: compact ? 14.5 : 15.5,
                              fontWeight: FontWeight.w800,
                              color: AstralithColors.pureWhite,
                            ),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          frequencyLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AstralithColors.mutedDarkText,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 11),

              // Meta Strip: Due Countdown Pill + Tgl + Auto-Post Toggle
              Wrap(
                spacing: 7,
                runSpacing: 7,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: statusColor.withOpacity(0.14),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: statusColor.withOpacity(0.32)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AstralithIcon(
                          isPaid
                              ? AwesomeIcon.tickCircle
                              : (isUrgent
                                  ? AwesomeIcon.warning
                                  : AwesomeIcon.notification),
                          size: 12.5,
                          color: statusColor,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          isPaid ? paidThisMonthLabel : dueLabel,
                          style: TextStyle(
                            color: statusColor,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.06),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      isId
                          ? 'Tgl ${bill.dueDayOfMonth}'
                          : 'Day ${bill.dueDayOfMonth}',
                      style: const TextStyle(
                        color: AstralithColors.mutedDarkText,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  GestureDetector(
                    onTap: onToggleAutoPost,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: bill.autoPost
                            ? AstralithColors.mintEmerald.withOpacity(0.14)
                            : Colors.white.withOpacity(0.05),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: bill.autoPost
                              ? AstralithColors.mintEmerald.withOpacity(0.34)
                              : Colors.white.withOpacity(0.08),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          AstralithIcon(
                            AwesomeIcon.sparkle,
                            size: 12,
                            color: bill.autoPost
                                ? AstralithColors.mintEmerald
                                : AstralithColors.mutedDarkText,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            bill.autoPost
                                ? (isId ? 'Auto ON' : 'Auto ON')
                                : (isId ? 'Manual' : 'Manual'),
                            style: TextStyle(
                              color: bill.autoPost
                                  ? AstralithColors.mintEmerald
                                  : AstralithColors.mutedDarkText,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 12),

              // Responsive Action Row
              Row(
                children: [
                  if (!isPaid)
                    Expanded(
                      child: ElevatedButton(
                        onPressed: onPayNow,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AstralithColors.pureWhite,
                          foregroundColor: AstralithColors.obsidianBg,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 11,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const AstralithIcon(
                                AwesomeIcon.cardSend,
                                size: 15,
                                color: AstralithColors.obsidianBg,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                payNowLabel,
                                maxLines: 1,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 12.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    )
                  else
                    Expanded(
                      child: Container(
                        height: 42,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        decoration: BoxDecoration(
                          color: AstralithColors.vibrantGreen.withOpacity(0.12),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color:
                                AstralithColors.vibrantGreen.withOpacity(0.28),
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const AstralithIcon(
                              AwesomeIcon.tickCircle,
                              size: 15,
                              color: AstralithColors.vibrantGreen,
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                paidThisMonthLabel,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: AstralithColors.vibrantGreen,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  const SizedBox(width: 8),
                  Material(
                    color: Colors.white.withOpacity(0.07),
                    borderRadius: BorderRadius.circular(14),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: onEdit,
                      child: Container(
                        width: 42,
                        height: 42,
                        alignment: Alignment.center,
                        child: const AstralithIcon(
                          AwesomeIcon.edit,
                          color: AstralithColors.pureWhite,
                          size: 17,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Material(
                    color: AstralithColors.errorRed.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(14),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: onDelete,
                      child: Container(
                        width: 42,
                        height: 42,
                        alignment: Alignment.center,
                        child: const AstralithIcon(
                          AwesomeIcon.trash,
                          color: AstralithColors.errorRed,
                          size: 17,
                        ),
                      ),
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
}

class _RecurringBillFormSheet extends ConsumerStatefulWidget {
  const _RecurringBillFormSheet({
    required this.cards,
    this.existing,
    this.presetTitle,
    this.presetCategory,
  });

  final List<WalletCard> cards;
  final RecurringBill? existing;
  final String? presetTitle;
  final String? presetCategory;

  @override
  ConsumerState<_RecurringBillFormSheet> createState() =>
      _RecurringBillFormSheetState();
}

class _RecurringBillFormSheetState
    extends ConsumerState<_RecurringBillFormSheet> {
  late final TextEditingController _titleCtrl;
  late final TextEditingController _amountCtrl;
  late String _selectedCardId;
  late int _dueDay;
  late String _category;
  late RecurringFrequency _frequency;
  late bool _autoPost;

  static const _categories = [
    (id: 'Subscriptions', icon: AwesomeIcon.devices),
    (id: 'Utilities', icon: AwesomeIcon.home),
    (id: 'Tech & Gear', icon: AwesomeIcon.wifi),
    (id: 'Food & Dining', icon: AwesomeIcon.coffee),
    (id: 'Transport', icon: AwesomeIcon.car),
    (id: 'General', icon: AwesomeIcon.repeat),
  ];

  @override
  void initState() {
    super.initState();
    final state = ref.read(astralithProvider).valueOrNull;
    final displayCurrency = state?.displayCurrency ?? 'USD';
    final bill = widget.existing;
    _titleCtrl = TextEditingController(
      text: bill?.title ?? widget.presetTitle ?? '',
    );
    if (bill != null) {
      final disp = CurrencyFormatter.convert(
        amount: bill.amount,
        fromCurrency: bill.currency,
        toCurrency: displayCurrency,
      );
      _amountCtrl = TextEditingController(
        text: ThousandsSeparatorInputFormatter.formatInitial(
          disp,
          isIdr: displayCurrency == 'IDR',
        ),
      );
    } else {
      _amountCtrl = TextEditingController();
    }
    final validCardIds = widget.cards.map((c) => c.id).toSet();
    _selectedCardId = (bill != null && validCardIds.contains(bill.cardId))
        ? bill.cardId
        : widget.cards.first.id;
    _dueDay = bill?.dueDayOfMonth ?? DateTime.now().day.clamp(1, 28);
    final catIds = _categories.map((c) => c.id).toSet();
    final preferredCat = bill?.category ?? widget.presetCategory;
    _category = (preferredCat != null && catIds.contains(preferredCat))
        ? preferredCat
        : 'Subscriptions';
    _frequency = bill?.frequency ?? RecurringFrequency.monthly;
    _autoPost = bill?.autoPost ?? true;
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _amountCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(astralithProvider).valueOrNull;
    if (state == null) return const SizedBox.shrink();
    final s = state.strings;
    final isId = state.user.languageCode == 'id';
    final sym = CurrencyFormatter.compactSymbolFor(state.displayCurrency);

    return SafeArea(
      top: false,
      child: Container(
        decoration: BoxDecoration(
          color: AstralithColors.charcoalBg,
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(AstralithTheme.sheetRadius),
          ),
          border: Border(
            top: BorderSide(color: Colors.white.withOpacity(0.12)),
          ),
        ),
        padding: EdgeInsets.fromLTRB(
          20,
          14,
          20,
          MediaQuery.viewInsetsOf(context).bottom + 24,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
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
              const SizedBox(height: 16),
              Text(
                widget.existing == null
                    ? s.addBill
                    : (isId ? 'Edit Tagihan' : 'Edit Recurring Bill'),
                style: const TextStyle(
                  color: AstralithColors.pureWhite,
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 14),
              _darkInput(_titleCtrl, s.billTitle),
              const SizedBox(height: 10),
              _darkInput(
                _amountCtrl,
                '${isId ? 'Nominal' : 'Amount'} ($sym)',
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: const [
                  ThousandsSeparatorInputFormatter(),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                isId ? 'Siklus Tagihan' : 'Billing Cycle',
                style: const TextStyle(
                  color: AstralithColors.mutedDarkText,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              SmoothSegmentedControl(
                height: 40,
                labels: [
                  _RecurringBillsScreenState._localizedFrequency(
                    RecurringFrequency.weekly,
                    isId,
                  ),
                  _RecurringBillsScreenState._localizedFrequency(
                    RecurringFrequency.monthly,
                    isId,
                  ),
                  _RecurringBillsScreenState._localizedFrequency(
                    RecurringFrequency.yearly,
                    isId,
                  ),
                ],
                selectedIndex: _frequency.index,
                onChanged: (idx) => setState(
                  () => _frequency = RecurringFrequency.values[idx],
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: DropdownButtonFormField<String>(
                      value: _selectedCardId,
                      isExpanded: true,
                      dropdownColor: const Color(0xFF222228),
                      style: const TextStyle(
                        color: AstralithColors.pureWhite,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                      ),
                      decoration: _darkDropDeco(
                        isId ? 'Dompet Sumber' : 'Source Wallet',
                      ),
                      items: widget.cards
                          .map(
                            (c) => DropdownMenuItem(
                              value: c.id,
                              child: Text(
                                c.label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setState(() => _selectedCardId = v);
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: DropdownButtonFormField<int>(
                      value: _dueDay,
                      isExpanded: true,
                      dropdownColor: const Color(0xFF222228),
                      style: const TextStyle(
                        color: AstralithColors.pureWhite,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                      ),
                      decoration: _darkDropDeco(
                        isId ? 'Tgl Jatuh Tempo' : 'Due Day',
                      ),
                      items: List.generate(
                        28,
                        (i) => DropdownMenuItem(
                          value: i + 1,
                          child: Text(
                            isId ? 'Tgl ${i + 1}' : 'Day ${i + 1}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                      onChanged: (v) {
                        if (v != null) setState(() => _dueDay = v);
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                s.category,
                style: const TextStyle(
                  color: AstralithColors.mutedDarkText,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _categories.map((cat) {
                  final active = cat.id == _category;
                  return GestureDetector(
                    onTap: () {
                      AstralithHaptics.light();
                      setState(() => _category = cat.id);
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: active
                            ? AstralithColors.solarYellow.withOpacity(0.18)
                            : AstralithColors.glassFill,
                        borderRadius: BorderRadius.circular(13),
                        border: Border.all(
                          color: active
                              ? AstralithColors.solarYellow
                              : Colors.white.withOpacity(0.08),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          AstralithIcon(
                            cat.icon,
                            size: 15,
                            color: active
                                ? AstralithColors.solarYellow
                                : AstralithColors.pureWhite,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            _RecurringBillsScreenState._localizedCategory(
                              cat.id,
                              isId,
                            ),
                            style: TextStyle(
                              color: active
                                  ? AstralithColors.solarYellow
                                  : AstralithColors.pureWhite,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 10),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  s.autoPostLabel,
                  style: const TextStyle(
                    color: AstralithColors.pureWhite,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                subtitle: Text(
                  isId
                      ? 'Catat transaksi otomatis saat tanggal jatuh tempo tiba'
                      : 'Automatically log expense when due date arrives',
                  style: const TextStyle(
                    color: AstralithColors.mutedDarkText,
                    fontSize: 11.5,
                  ),
                ),
                value: _autoPost,
                activeColor: AstralithColors.vibrantGreen,
                onChanged: (v) => setState(() => _autoPost = v),
              ),
              const SizedBox(height: 14),
              ElevatedButton(
                onPressed: () async {
                  final title = _titleCtrl.text.trim();
                  final amt = ThousandsSeparatorInputFormatter.parse(
                    _amountCtrl.text,
                  );
                  if (title.isEmpty || amt == null || amt <= 0) {
                    AstralithHaptics.error();
                    return;
                  }
                  AstralithHaptics.medium();
                  final notifier = ref.read(astralithProvider.notifier);
                  if (widget.existing == null) {
                    await notifier.addRecurringBill(
                      title: title,
                      amountInDisplayCurrency: amt,
                      cardId: _selectedCardId,
                      dueDayOfMonth: _dueDay,
                      category: _category,
                      frequency: _frequency,
                      autoPost: _autoPost,
                    );
                  } else {
                    final amtUsd = CurrencyFormatter.convert(
                      amount: amt,
                      fromCurrency: state.displayCurrency,
                      toCurrency: 'USD',
                    );
                    await notifier.updateRecurringBill(
                      widget.existing!.copyWith(
                        title: title,
                        amount: amtUsd,
                        currency: 'USD',
                        cardId: _selectedCardId,
                        dueDayOfMonth: _dueDay,
                        category: _category,
                        frequency: _frequency,
                        autoPost: _autoPost,
                      ),
                    );
                  }
                  AstralithHaptics.success();
                  if (context.mounted) Navigator.of(context).pop();
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AstralithColors.pureWhite,
                  foregroundColor: AstralithColors.obsidianBg,
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                  ),
                ),
                child: Text(
                  s.save,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  InputDecoration _darkDropDeco(String label) => InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(
          color: AstralithColors.mutedDarkText,
          fontSize: 12.5,
        ),
        filled: true,
        fillColor: AstralithColors.glassFill,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 13,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
      );

  Widget _darkInput(
    TextEditingController ctrl,
    String label, {
    TextInputType? keyboardType,
    List<TextInputFormatter>? inputFormatters,
  }) {
    return TextField(
      controller: ctrl,
      keyboardType: keyboardType,
      inputFormatters: inputFormatters,
      style: const TextStyle(
        color: AstralithColors.pureWhite,
        fontSize: 14.5,
        fontWeight: FontWeight.w600,
      ),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(
          color: AstralithColors.mutedDarkText,
          fontSize: 13,
        ),
        filled: true,
        fillColor: AstralithColors.glassFill,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }
}
