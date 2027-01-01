import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../core/theme/astralith_colors.dart';
import '../../../core/theme/astralith_theme.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/utils/haptics.dart';
import '../../../core/utils/thousands_input_formatter.dart';
import '../../../core/widgets/astralith_icon.dart';
import '../../../core/widgets/merchant_avatar.dart';
import '../../../data/models/transaction_record.dart';
import '../../../state/astralith_providers.dart';

/// Transaction Detail, Edit & Delete Sheet (PRD Section 5.1.4 & Fase 2)
class TransactionDetailSheet extends ConsumerStatefulWidget {
  const TransactionDetailSheet({
    super.key,
    required this.transaction,
  });

  final TransactionRecord transaction;

  @override
  ConsumerState<TransactionDetailSheet> createState() =>
      _TransactionDetailSheetState();
}

class _TransactionDetailSheetState
    extends ConsumerState<TransactionDetailSheet> {
  bool _isEditing = false;
  late TextEditingController _merchantCtrl;
  late TextEditingController _amountCtrl;
  late TextEditingController _noteCtrl;
  late String _category;

  static const _categories = [
    'Food & Dining',
    'Transport',
    'Shopping',
    'Utilities',
    'Tech & Gear',
    'Subscriptions',
    'Health',
    'Entertainment',
    'Education',
    'Travel',
    'Transfer',
    'Freelance',
    'Income',
    'Savings',
    'Emergency',
    'Debt & Loan',
    'Cash',
    'General',
  ];

  @override
  void initState() {
    super.initState();
    final state = ref.read(astralithProvider).valueOrNull;
    final displayCurrency = state?.displayCurrency ?? 'USD';
    final displayAmt = CurrencyFormatter.convert(
      amount: widget.transaction.amount,
      fromCurrency: widget.transaction.currency,
      toCurrency: displayCurrency,
    );
    _merchantCtrl = TextEditingController(text: widget.transaction.merchantName);
    _amountCtrl = TextEditingController(
      text: ThousandsSeparatorInputFormatter.formatInitial(
        displayAmt,
        isIdr: displayCurrency == 'IDR',
      ),
    );
    _noteCtrl = TextEditingController(text: widget.transaction.note ?? '');
    _category = _categories.contains(widget.transaction.category)
        ? widget.transaction.category
        : 'General';
  }

  @override
  void dispose() {
    _merchantCtrl.dispose();
    _amountCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(astralithProvider).valueOrNull;
    if (state == null) return const SizedBox.shrink();

    final p = AstralithPalette.of(context);
    final s = state.strings;
    final tx = widget.transaction;
    final card = tx.cardId != null ? state.cardsById[tx.cardId!] : null;
    final isId = state.user.languageCode == 'id';
    final isIncome = tx.type == TransactionType.income;
    final isTransfer = tx.type == TransactionType.transfer;
    final displayAmount = CurrencyFormatter.convert(
      amount: tx.amount,
      fromCurrency: tx.currency,
      toCurrency: state.displayCurrency,
    );
    final formattedHeaderAmt = isTransfer
        ? '⇄ ${CurrencyFormatter.formatInline(displayAmount, currency: state.displayCurrency, languageCode: state.user.languageCode, compact: true)}'
        : CurrencyFormatter.formatTransactionRow(
            displayAmount,
            currency: state.displayCurrency,
            isIncome: isIncome,
            languageCode: state.user.languageCode,
          );

    return Container(
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(AstralithTheme.sheetRadius),
        ),
        border: Border(top: BorderSide(color: p.borderStrong)),
      ),
      padding: EdgeInsets.fromLTRB(
        24,
        14,
        24,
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
                  color: p.borderStrong,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                MerchantAvatar(
                  name: tx.merchantName,
                  category: tx.category,
                  dotColor: card?.colorTheme.primary,
                  size: 52,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _isEditing ? s.editTransaction : tx.merchantName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: p.ink,
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        DateFormat('dd MMM yyyy · HH:mm').format(tx.createdAt),
                        style: TextStyle(
                          color: p.inkSecondary,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 135),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerRight,
                    child: Text(
                      formattedHeaderAmt,
                      maxLines: 1,
                      style: AstralithTheme.numericStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: isTransfer
                            ? AstralithColors.skyCyan
                            : (isIncome ? p.positiveGreen : p.ink),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 22),
            if (!_isEditing) ...[
              _InfoRow(
                label: s.cards,
                value: tx.displayWalletLabel(card?.label, isId: isId),
                dotColor: card?.colorTheme.primary,
              ),
              _InfoRow(label: s.category, value: s.categoryLabel(tx.category)),
              _InfoRow(
                label: s.note,
                value: (tx.note != null && tx.note!.isNotEmpty) ? tx.note! : '—',
              ),
              const SizedBox(height: 22),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () {
                        AstralithHaptics.light();
                        setState(() => _isEditing = true);
                      },
                      style: OutlinedButton.styleFrom(
                        foregroundColor: p.ink,
                        side: BorderSide(color: p.borderStrong),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 14,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18),
                        ),
                      ),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            AstralithIcon(
                              AwesomeIcon.edit,
                              size: 17,
                              color: p.ink,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              s.editTransaction,
                              maxLines: 1,
                              softWrap: false,
                              style:
                                  const TextStyle(fontWeight: FontWeight.w600),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () async {
                        AstralithHaptics.medium();
                        await ref
                            .read(astralithProvider.notifier)
                            .deleteTransaction(tx);
                        if (context.mounted) Navigator.of(context).pop();
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor:
                            AstralithColors.errorRed.withOpacity(0.12),
                        foregroundColor: AstralithColors.errorRed,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 14,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18),
                        ),
                      ),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const AstralithIcon(
                              AwesomeIcon.trash,
                              size: 17,
                              color: AstralithColors.errorRed,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              s.delete,
                              maxLines: 1,
                              softWrap: false,
                              style:
                                  const TextStyle(fontWeight: FontWeight.w700),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ] else ...[
              _LightField(controller: _merchantCtrl, label: 'Merchant'),
              const SizedBox(height: 12),
              _LightField(
                controller: _amountCtrl,
                label: 'Amount (${state.displayCurrency})',
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: const [
                  ThousandsSeparatorInputFormatter(),
                ],
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: _category,
                dropdownColor: p.surface,
                style: TextStyle(
                  color: p.ink,
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                ),
                decoration: InputDecoration(
                  labelText: s.category,
                  labelStyle: TextStyle(color: p.inkSecondary),
                  filled: true,
                  fillColor: p.surfaceElevated,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide.none,
                  ),
                ),
                items: _categories
                    .map(
                      (c) => DropdownMenuItem(
                        value: c,
                        child: Text(s.categoryLabel(c)),
                      ),
                    )
                    .toList(),
                onChanged: (v) {
                  if (v != null) setState(() => _category = v);
                },
              ),
              const SizedBox(height: 12),
              _LightField(controller: _noteCtrl, label: s.note),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: TextButton(
                      onPressed: () => setState(() => _isEditing = false),
                      child: Text(
                        s.cancel,
                        style: TextStyle(color: p.inkSecondary),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: ElevatedButton(
                      onPressed: () async {
                        final parsed =
                            ThousandsSeparatorInputFormatter.parse(
                          _amountCtrl.text,
                        );
                        if (parsed == null || parsed <= 0) {
                          AstralithHaptics.error();
                          return;
                        }
                        AstralithHaptics.medium();
                        await ref.read(astralithProvider.notifier).updateTransaction(
                              previous: tx,
                              merchantName: _merchantCtrl.text.trim().isEmpty
                                  ? tx.merchantName
                                  : _merchantCtrl.text.trim(),
                              category: _category,
                              amountInDisplayCurrency: parsed,
                              note: _noteCtrl.text,
                            );
                        if (context.mounted) Navigator.of(context).pop();
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: p.pillActiveBg,
                        foregroundColor: p.pillActiveInk,
                        padding: const EdgeInsets.symmetric(vertical: 15),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18),
                        ),
                      ),
                      child: Text(
                        s.saveChanges,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.label,
    required this.value,
    this.dotColor,
  });

  final String label;
  final String value;
  final Color? dotColor;

  @override
  Widget build(BuildContext context) {
    final p = AstralithPalette.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: p.divider)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              color: p.inkSecondary,
              fontSize: 14,
            ),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (dotColor != null) ...[
                  Container(
                    width: 9,
                    height: 9,
                    decoration:
                        BoxDecoration(color: dotColor, shape: BoxShape.circle),
                  ),
                  const SizedBox(width: 7),
                ],
                Flexible(
                  child: Text(
                    value,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      color: p.ink,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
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

class _LightField extends StatelessWidget {
  const _LightField({
    required this.controller,
    required this.label,
    this.keyboardType,
    this.inputFormatters,
  });

  final TextEditingController controller;
  final String label;
  final TextInputType? keyboardType;
  final List<TextInputFormatter>? inputFormatters;

  @override
  Widget build(BuildContext context) {
    final p = AstralithPalette.of(context);
    return TextField(
      controller: controller,
      keyboardType: keyboardType,
      inputFormatters: inputFormatters,
      style: TextStyle(
        color: p.ink,
        fontSize: 15,
        fontWeight: FontWeight.w500,
      ),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: TextStyle(color: p.inkSecondary),
        filled: true,
        fillColor: p.surfaceElevated,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }
}
