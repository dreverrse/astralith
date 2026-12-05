import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/astralith_colors.dart';
import '../../core/theme/astralith_theme.dart';
import '../../core/utils/currency_formatter.dart';
import '../../core/utils/haptics.dart';
import '../../core/utils/thousands_input_formatter.dart';
import '../../core/widgets/astralith_icon.dart';
import '../../core/widgets/astralith_money_text.dart';
import '../../data/models/recurring_bill.dart';
import '../../data/models/wallet_card.dart';
import '../../state/astralith_providers.dart';

/// Recurring Transactions / Tagihan Berulang Management Screen (PRD Phase 3)
class RecurringBillsScreen extends ConsumerWidget {
  const RecurringBillsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(astralithProvider).valueOrNull;
    if (state == null) {
      return const Scaffold(
        backgroundColor: AstralithColors.obsidianBg,
        body: Center(child: CircularProgressIndicator()),
      );
    }

    final s = state.strings;
    final now = DateTime.now();

    return Scaffold(
      backgroundColor: AstralithColors.obsidianBg,
      body: SafeArea(
        child: Column(
          children: [
            // Header
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 20, 14),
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
                        border: Border.all(color: AstralithColors.glassBorder),
                      ),
                      alignment: Alignment.center,
                      child: const AstralithIcon(
                        AwesomeIcon.arrowLeft,
                        color: AstralithColors.pureWhite,
                        size: 18,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      s.recurringBills,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AstralithColors.pureWhite,
                        fontSize: 21,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: () {
                      AstralithHaptics.light();
                      _showBillEditor(context, state.cards);
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 9,
                      ),
                      decoration: BoxDecoration(
                        color: AstralithColors.pureWhite,
                        borderRadius: BorderRadius.circular(22),
                      ),
                      child: Text(
                        s.addBill,
                        style: const TextStyle(
                          color: AstralithColors.obsidianBg,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Monthly Commitment Hero Card
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 20),
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: AstralithColors.glassFill,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: AstralithColors.glassBorder),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          s.monthlyCommitment,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AstralithColors.mutedDarkText,
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 6),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: AstralithMoneyText(
                            amount: state.monthlyRecurringCommitment,
                            currency: state.displayCurrency,
                            languageCode: state.user.languageCode,
                            compact: true,
                            fontSize: 30,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: AstralithColors.solarYellow.withOpacity(0.16),
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Text(
                      '${state.recurringBills.where((b) => b.isActive).length} ${s.activeLabel}',
                      style: const TextStyle(
                        color: AstralithColors.solarYellow,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // Bills List
            Expanded(
              child: ListView.separated(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
                itemCount: state.recurringBills.length,
                separatorBuilder: (_, __) => const SizedBox(height: 12),
                itemBuilder: (context, index) {
                  final bill = state.recurringBills[index];
                  final card = state.cardsById[bill.cardId];
                  final amountDisplay = CurrencyFormatter.convert(
                    amount: bill.amount,
                    fromCurrency: bill.currency,
                    toCurrency: state.displayCurrency,
                  );
                  final isPaid = bill.isPaidForDate(now);
                  final daysLeft = bill.daysUntilDue(now);

                  return Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AstralithColors.glassFill,
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: AstralithColors.glassBorder),
                    ),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 42,
                              height: 42,
                              decoration: BoxDecoration(
                                color: (card?.colorTheme.primary ??
                                        AstralithColors.skyCyan)
                                    .withOpacity(0.18),
                                shape: BoxShape.circle,
                              ),
                              alignment: Alignment.center,
                              child: AstralithIcon(
                                AwesomeIcon.repeat,
                                color: card?.colorTheme.primary ??
                                    AstralithColors.skyCyan,
                                size: 22,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    bill.title,
                                    style: const TextStyle(
                                      color: AstralithColors.pureWhite,
                                      fontSize: 15.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${card?.label ?? ''} · ${isPaid ? s.paidThisMonth : s.dueInDays(daysLeft)}',
                                    style: TextStyle(
                                      color: isPaid
                                          ? AstralithColors.vibrantGreen
                                          : AstralithColors.mutedDarkText,
                                      fontSize: 12.5,
                                      fontWeight: isPaid
                                          ? FontWeight.w600
                                          : FontWeight.w400,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Text(
                              CurrencyFormatter.formatInline(
                                amountDisplay,
                                currency: state.displayCurrency,
                                languageCode: state.user.languageCode,
                                compact: true,
                              ),
                              style: AstralithTheme.numericStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            // Auto-post toggle chip
                            Flexible(
                              child: GestureDetector(
                                onTap: () {
                                  AstralithHaptics.light();
                                  ref
                                      .read(astralithProvider.notifier)
                                      .updateRecurringBill(
                                        bill.copyWith(autoPost: !bill.autoPost),
                                      );
                                },
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: bill.autoPost
                                        ? AstralithColors.mintEmerald
                                            .withOpacity(0.16)
                                        : Colors.white.withOpacity(0.06),
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      AstralithIcon(
                                        AwesomeIcon.sparkle,
                                        size: 14,
                                        color: bill.autoPost
                                            ? AstralithColors.mintEmerald
                                            : AstralithColors.mutedDarkText,
                                      ),
                                      const SizedBox(width: 4),
                                      Flexible(
                                        child: Text(
                                          'Auto · ${bill.frequency.name}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: bill.autoPost
                                                ? AstralithColors.mintEmerald
                                                : AstralithColors.mutedDarkText,
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            if (!isPaid)
                              GestureDetector(
                                onTap: () async {
                                  AstralithHaptics.medium();
                                  final ok = await ref
                                      .read(astralithProvider.notifier)
                                      .payRecurringBillNow(bill);
                                  if (!ok && context.mounted) {
                                    AstralithHaptics.error();
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(s.insufficientBalance),
                                        backgroundColor:
                                            AstralithColors.errorRed,
                                      ),
                                    );
                                  }
                                },
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 11,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AstralithColors.pureWhite,
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: Text(
                                    s.payNow,
                                    style: const TextStyle(
                                      color: AstralithColors.obsidianBg,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),
                            const SizedBox(width: 4),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(
                                minWidth: 34,
                                minHeight: 34,
                              ),
                              onPressed: () {
                                AstralithHaptics.light();
                                _showBillEditor(
                                  context,
                                  state.cards,
                                  existing: bill,
                                );
                              },
                              icon: const AstralithIcon(
                                AwesomeIcon.edit,
                                color: AstralithColors.mutedDarkText,
                                size: 18,
                              ),
                            ),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(
                                minWidth: 34,
                                minHeight: 34,
                              ),
                              onPressed: () {
                                AstralithHaptics.medium();
                                ref
                                    .read(astralithProvider.notifier)
                                    .deleteRecurringBill(bill.id);
                              },
                              icon: const AstralithIcon(
                                AwesomeIcon.trash,
                                color: AstralithColors.errorRed,
                                size: 18,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showBillEditor(
    BuildContext context,
    List<WalletCard> cards, {
    RecurringBill? existing,
  }) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _RecurringBillFormSheet(
        cards: cards,
        existing: existing,
      ),
    );
  }
}

class _RecurringBillFormSheet extends ConsumerStatefulWidget {
  const _RecurringBillFormSheet({
    required this.cards,
    this.existing,
  });

  final List<WalletCard> cards;
  final RecurringBill? existing;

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
    'Subscriptions',
    'Utilities',
    'Tech & Gear',
    'Food & Dining',
    'Transport',
    'General',
  ];

  @override
  void initState() {
    super.initState();
    final state = ref.read(astralithProvider).valueOrNull;
    final displayCurrency = state?.displayCurrency ?? 'USD';
    final bill = widget.existing;
    _titleCtrl = TextEditingController(text: bill?.title ?? '');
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
    _selectedCardId = bill?.cardId ?? widget.cards.first.id;
    _dueDay = bill?.dueDayOfMonth ?? DateTime.now().day.clamp(1, 28);
    _category = (bill != null && _categories.contains(bill.category))
        ? bill.category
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

    return Container(
      decoration: const BoxDecoration(
        color: AstralithColors.pureWhite,
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AstralithTheme.sheetRadius),
        ),
      ),
      padding: EdgeInsets.fromLTRB(
        22,
        14,
        22,
        MediaQuery.of(context).viewInsets.bottom + 28,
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
                  color: const Color(0xFFDCDCE0),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              widget.existing == null ? s.addBill : s.recurringBills,
              style: const TextStyle(
                color: AstralithColors.expenseInk,
                fontSize: 20,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 16),
            _input(_titleCtrl, s.billTitle),
            const SizedBox(height: 10),
            _input(
              _amountCtrl,
              'Amount (${state.displayCurrency})',
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: const [
                ThousandsSeparatorInputFormatter(),
              ],
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              value: _selectedCardId,
              dropdownColor: AstralithColors.pureWhite,
              style: const TextStyle(
                color: AstralithColors.expenseInk,
                fontWeight: FontWeight.w600,
              ),
              decoration: _dropDeco(s.cards),
              items: widget.cards
                  .map(
                    (c) => DropdownMenuItem(
                      value: c.id,
                      child: Text('${c.label} · ${c.lastFour}'),
                    ),
                  )
                  .toList(),
              onChanged: (v) {
                if (v != null) setState(() => _selectedCardId = v);
              },
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<int>(
                    value: _dueDay,
                    dropdownColor: AstralithColors.pureWhite,
                    style: const TextStyle(
                      color: AstralithColors.expenseInk,
                      fontWeight: FontWeight.w600,
                    ),
                    decoration: _dropDeco(s.dueDayLabel),
                    items: List.generate(
                      28,
                      (i) => DropdownMenuItem(
                        value: i + 1,
                        child: Text('Day ${i + 1}'),
                      ),
                    ),
                    onChanged: (v) {
                      if (v != null) setState(() => _dueDay = v);
                    },
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: DropdownButtonFormField<RecurringFrequency>(
                    value: _frequency,
                    dropdownColor: AstralithColors.pureWhite,
                    style: const TextStyle(
                      color: AstralithColors.expenseInk,
                      fontWeight: FontWeight.w600,
                    ),
                    decoration: _dropDeco('Cycle'),
                    items: RecurringFrequency.values
                        .map(
                          (f) => DropdownMenuItem(
                            value: f,
                            child: Text(f.dbValue),
                          ),
                        )
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setState(() => _frequency = v);
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              value: _category,
              dropdownColor: AstralithColors.pureWhite,
              style: const TextStyle(
                color: AstralithColors.expenseInk,
                fontWeight: FontWeight.w600,
              ),
              decoration: _dropDeco(s.category),
              items: _categories
                  .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                  .toList(),
              onChanged: (v) {
                if (v != null) setState(() => _category = v);
              },
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(
                s.autoPostLabel,
                style: const TextStyle(
                  color: AstralithColors.expenseInk,
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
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
                if (context.mounted) Navigator.of(context).pop();
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AstralithColors.expenseInk,
                foregroundColor: AstralithColors.pureWhite,
                padding: const EdgeInsets.symmetric(vertical: 15),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
              ),
              child: Text(
                s.save,
                style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
    );
  }

  InputDecoration _dropDeco(String label) => InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(color: AstralithColors.secondaryGray),
        filled: true,
        fillColor: AstralithColors.softGrayPill,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
      );

  Widget _input(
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
        color: AstralithColors.expenseInk,
        fontWeight: FontWeight.w600,
      ),
      decoration: _dropDeco(label),
    );
  }
}
