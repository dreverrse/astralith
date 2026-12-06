import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../core/theme/astralith_colors.dart';
import '../../core/theme/astralith_theme.dart';
import '../../core/utils/currency_formatter.dart';
import '../../core/utils/haptics.dart';
import '../../core/utils/thousands_input_formatter.dart';
import '../../core/widgets/ambient_aurora_backdrop.dart';
import '../../core/widgets/astralith_icon.dart';
import '../../core/widgets/merchant_avatar.dart';
import '../../core/widgets/smooth_segmented_control.dart';
import '../../data/models/debt_record.dart';
import '../../state/astralith_providers.dart';

/// Debt & Receivable Tracker ("Catat Utang & Piutang", v2.0.0)
class DebtsScreen extends ConsumerStatefulWidget {
  const DebtsScreen({super.key});

  @override
  ConsumerState<DebtsScreen> createState() => _DebtsScreenState();
}

class _DebtsScreenState extends ConsumerState<DebtsScreen> {
  int _tabIndex = 0; // 0 = Utang Saya (Payable), 1 = Piutang (Receivable)

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(astralithProvider).valueOrNull;
    if (state == null) return const SizedBox.shrink();

    final s = state.strings;
    final isId = state.user.languageCode == 'id';
    final activeType = _tabIndex == 0 ? DebtType.payable : DebtType.receivable;
    final filtered =
        state.debtRecords.where((d) => d.type == activeType).toList();

    return Scaffold(
      backgroundColor: AstralithColors.obsidianBg,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          AstralithHaptics.medium();
          _showAddDebtSheet(context, state, activeType);
        },
        backgroundColor: AstralithColors.pureWhite,
        foregroundColor: AstralithColors.obsidianBg,
        icon: const AstralithIcon(
          AwesomeIcon.addCircle,
          size: 20,
          color: AstralithColors.obsidianBg,
        ),
        label: Text(
          s.addDebtRecord,
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: Stack(
        children: [
          const Positioned.fill(child: AmbientAuroraBackdrop()),
          SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 20, 12),
                  child: Row(
                    children: [
                      IconButton(
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const AstralithIcon(
                          AwesomeIcon.arrowLeft,
                          color: AstralithColors.pureWhite,
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          s.debtsAndLoans,
                          style: const TextStyle(
                            color: AstralithColors.pureWhite,
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // Dual Summary Row
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Row(
                    children: [
                      Expanded(
                        child: _SummaryPill(
                          label: s.myDebts,
                          amountText: CurrencyFormatter.formatInline(
                            state.totalPayableRemainingDisplay,
                            currency: state.displayCurrency,
                            languageCode: state.user.languageCode,
                            compact: true,
                          ),
                          accent: AstralithColors.errorRed,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _SummaryPill(
                          label: s.owedToMe,
                          amountText: CurrencyFormatter.formatInline(
                            state.totalReceivableRemainingDisplay,
                            currency: state.displayCurrency,
                            languageCode: state.user.languageCode,
                            compact: true,
                          ),
                          accent: AstralithColors.vibrantGreen,
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 14),

                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: SmoothSegmentedControl(
                    height: 44,
                    labels: [s.myDebts, s.owedToMe],
                    selectedIndex: _tabIndex,
                    onChanged: (i) => setState(() => _tabIndex = i),
                  ),
                ),

                const SizedBox(height: 14),

                Expanded(
                  child: filtered.isEmpty
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(32),
                            child: Text(
                              isId
                                  ? 'Belum ada catatan ${_tabIndex == 0 ? 'utang' : 'piutang'}.\nKetuk tombol + di bawah untuk mencatat.'
                                  : 'No ${_tabIndex == 0 ? 'debts' : 'receivables'} recorded yet.\nTap + below to add one.',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: AstralithColors.mutedDarkText,
                                fontSize: 13.5,
                                height: 1.5,
                              ),
                            ),
                          ),
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(20, 0, 20, 96),
                          itemCount: filtered.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 12),
                          itemBuilder: (_, i) {
                            final debt = filtered[i];
                            return _DebtCard(
                              debt: debt,
                              state: state,
                              onPay: () => _showPayDebtSheet(context, state, debt),
                              onSettle: () async {
                                AstralithHaptics.success();
                                await ref
                                    .read(astralithProvider.notifier)
                                    .markDebtSettled(debt);
                              },
                              onDelete: () async {
                                AstralithHaptics.medium();
                                await ref
                                    .read(astralithProvider.notifier)
                                    .deleteDebtRecord(debt.id);
                              },
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _showAddDebtSheet(
    BuildContext context,
    AstralithState state,
    DebtType initialType,
  ) async {
    final isId = state.user.languageCode == 'id';
    final sym = CurrencyFormatter.compactSymbolFor(state.displayCurrency);
    final nameCtrl = TextEditingController();
    final amtCtrl = TextEditingController();
    final noteCtrl = TextEditingController();
    DebtType type = initialType;
    DateTime? dueDate;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Container(
          decoration: const BoxDecoration(
            color: AstralithColors.charcoalBg,
            borderRadius: BorderRadius.vertical(
              top: Radius.circular(AstralithTheme.sheetRadius),
            ),
          ),
          padding: EdgeInsets.fromLTRB(
            22,
            14,
            22,
            MediaQuery.of(ctx).viewInsets.bottom + 24,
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
                  state.strings.addDebtRecord,
                  style: const TextStyle(
                    color: AstralithColors.pureWhite,
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 12),
                SmoothSegmentedControl(
                  height: 40,
                  labels: [state.strings.myDebts, state.strings.owedToMe],
                  selectedIndex: type == DebtType.payable ? 0 : 1,
                  onChanged: (i) => setModalState(
                    () => type = i == 0 ? DebtType.payable : DebtType.receivable,
                  ),
                ),
                const SizedBox(height: 12),
                _darkField(
                  nameCtrl,
                  isId ? 'Nama Orang / Pihak' : 'Person / Counterparty',
                ),
                const SizedBox(height: 10),
                _darkField(
                  amtCtrl,
                  '${isId ? 'Nominal' : 'Amount'} ($sym)',
                  isNumeric: true,
                ),
                const SizedBox(height: 10),
                _darkField(
                  noteCtrl,
                  isId ? 'Keterangan (mis. Patungan makan)' : 'Note (optional)',
                ),
                const SizedBox(height: 10),
                OutlinedButton(
                  onPressed: () async {
                    final picked = await showDatePicker(
                      context: ctx,
                      initialDate:
                          DateTime.now().add(const Duration(days: 14)),
                      firstDate: DateTime.now(),
                      lastDate: DateTime.now().add(const Duration(days: 3650)),
                    );
                    if (picked != null) setModalState(() => dueDate = picked);
                  },
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AstralithColors.pureWhite,
                    side: BorderSide(color: Colors.white.withOpacity(0.16)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: Text(
                    dueDate == null
                        ? (isId
                            ? 'Tanggal Jatuh Tempo (opsional)'
                            : 'Due Date (optional)')
                        : '${isId ? 'Jatuh Tempo:' : 'Due:'} ${DateFormat('dd MMM yyyy').format(dueDate!)}',
                  ),
                ),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: () async {
                    final amt =
                        ThousandsSeparatorInputFormatter.parse(amtCtrl.text) ??
                            0;
                    if (nameCtrl.text.trim().isEmpty || amt <= 0) {
                      AstralithHaptics.error();
                      return;
                    }
                    await ref.read(astralithProvider.notifier).addDebtRecord(
                          personName: nameCtrl.text.trim(),
                          type: type,
                          totalAmountDisplayCurrency: amt,
                          dueDate: dueDate,
                          note: noteCtrl.text.trim(),
                        );
                    AstralithHaptics.success();
                    if (ctx.mounted) Navigator.of(ctx).pop();
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AstralithColors.vibrantGreen,
                    foregroundColor: AstralithColors.obsidianBg,
                    padding: const EdgeInsets.symmetric(vertical: 15),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                    ),
                  ),
                  child: Text(
                    isId ? 'Simpan Catatan' : 'Save Record',
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    nameCtrl.dispose();
    amtCtrl.dispose();
    noteCtrl.dispose();
  }

  Future<void> _showPayDebtSheet(
    BuildContext context,
    AstralithState state,
    DebtRecord debt,
  ) async {
    final isId = state.user.languageCode == 'id';
    final sym = CurrencyFormatter.compactSymbolFor(state.displayCurrency);
    final remDisplay = CurrencyFormatter.convert(
      amount: debt.remainingAmount,
      fromCurrency: debt.currency,
      toCurrency: state.displayCurrency,
    );
    final amtCtrl = TextEditingController(
      text: ThousandsSeparatorInputFormatter.formatInitial(
        remDisplay,
        isIdr: state.displayCurrency == 'IDR',
      ),
    );
    String? cardId = state.cards.isNotEmpty ? state.cards.first.id : null;
    bool updateWallet = true;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Container(
          decoration: const BoxDecoration(
            color: AstralithColors.charcoalBg,
            borderRadius: BorderRadius.vertical(
              top: Radius.circular(AstralithTheme.sheetRadius),
            ),
          ),
          padding: EdgeInsets.fromLTRB(
            22,
            14,
            22,
            MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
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
                debt.type == DebtType.payable
                    ? '${isId ? 'Bayar Utang ke' : 'Pay Debt to'} ${debt.personName}'
                    : '${isId ? 'Terima Pembayaran dari' : 'Receive Payment from'} ${debt.personName}',
                style: const TextStyle(
                  color: AstralithColors.pureWhite,
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 12),
              _darkField(
                amtCtrl,
                '${isId ? 'Nominal Pembayaran' : 'Payment Amount'} ($sym)',
                isNumeric: true,
              ),
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  isId
                      ? 'Catat ke saldo dompet otomatis'
                      : 'Update wallet card balance automatically',
                  style: const TextStyle(
                    color: AstralithColors.pureWhite,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                value: updateWallet,
                activeColor: AstralithColors.vibrantGreen,
                onChanged: (v) => setModalState(() => updateWallet = v),
              ),
              if (updateWallet && state.cards.isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: AstralithColors.glassFill,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      isExpanded: true,
                      value: cardId,
                      dropdownColor: const Color(0xFF222228),
                      style: const TextStyle(
                        color: AstralithColors.pureWhite,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                      ),
                      items: state.cards
                          .map(
                            (c) => DropdownMenuItem(
                              value: c.id,
                              child: Text(c.label),
                            ),
                          )
                          .toList(),
                      onChanged: (v) => setModalState(() => cardId = v),
                    ),
                  ),
                ),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: () async {
                  final amt =
                      ThousandsSeparatorInputFormatter.parse(amtCtrl.text) ?? 0;
                  if (amt <= 0) {
                    AstralithHaptics.error();
                    return;
                  }
                  final ok = await ref
                      .read(astralithProvider.notifier)
                      .recordDebtPayment(
                        debt: debt,
                        amountDisplayCurrency: amt,
                        cardId: updateWallet ? cardId : null,
                      );
                  if (!ok) {
                    AstralithHaptics.error();
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(state.strings.insufficientBalance),
                          backgroundColor: AstralithColors.errorRed,
                        ),
                      );
                    }
                    return;
                  }
                  AstralithHaptics.success();
                  if (ctx.mounted) Navigator.of(ctx).pop();
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AstralithColors.vibrantGreen,
                  foregroundColor: AstralithColors.obsidianBg,
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                  ),
                ),
                child: Text(
                  isId ? 'Konfirmasi Pembayaran' : 'Confirm Payment',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    amtCtrl.dispose();
  }

  Widget _darkField(
    TextEditingController ctrl,
    String label, {
    bool isNumeric = false,
  }) {
    return TextField(
      controller: ctrl,
      keyboardType: isNumeric
          ? const TextInputType.numberWithOptions(decimal: true)
          : TextInputType.text,
      inputFormatters:
          isNumeric ? const [ThousandsSeparatorInputFormatter()] : null,
      style: const TextStyle(
        color: AstralithColors.pureWhite,
        fontSize: 14.5,
        fontWeight: FontWeight.w600,
      ),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(color: AstralithColors.mutedDarkText),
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

class _SummaryPill extends StatelessWidget {
  const _SummaryPill({
    required this.label,
    required this.amountText,
    required this.accent,
  });

  final String label;
  final String amountText;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF1A1A1D),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: accent.withOpacity(0.28)),
      ),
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
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              amountText,
              style: TextStyle(
                color: accent,
                fontSize: 16.5,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DebtCard extends StatelessWidget {
  const _DebtCard({
    required this.debt,
    required this.state,
    required this.onPay,
    required this.onSettle,
    required this.onDelete,
  });

  final DebtRecord debt;
  final AstralithState state;
  final VoidCallback onPay;
  final VoidCallback onSettle;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final isId = state.user.languageCode == 'id';
    final remaining = CurrencyFormatter.convert(
      amount: debt.remainingAmount,
      fromCurrency: debt.currency,
      toCurrency: state.displayCurrency,
    );
    final total = CurrencyFormatter.convert(
      amount: debt.totalAmount,
      fromCurrency: debt.currency,
      toCurrency: state.displayCurrency,
    );
    final accent = debt.isSettled
        ? AstralithColors.vibrantGreen
        : (debt.type == DebtType.payable
            ? AstralithColors.errorRed
            : AstralithColors.vibrantGreen);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF1A1A1D),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: Colors.white.withOpacity(0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              MerchantAvatar(
                name: debt.personName,
                size: 40,
                dotColor: accent,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      debt.personName,
                      style: const TextStyle(
                        color: AstralithColors.pureWhite,
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (debt.note != null && debt.note!.isNotEmpty)
                      Text(
                        debt.note!,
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
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    debt.isSettled
                        ? (isId ? 'LUNAS' : 'SETTLED')
                        : CurrencyFormatter.formatInline(
                            remaining,
                            currency: state.displayCurrency,
                            languageCode: state.user.languageCode,
                            compact: true,
                          ),
                    style: TextStyle(
                      color: accent,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  if (!debt.isSettled && debt.paidAmount > 0)
                    Text(
                      '/ ${CurrencyFormatter.formatInline(total, currency: state.displayCurrency, languageCode: state.user.languageCode, compact: true)}',
                      style: const TextStyle(
                        color: AstralithColors.mutedDarkText,
                        fontSize: 11,
                      ),
                    ),
                ],
              ),
            ],
          ),
          if (debt.dueDate != null && !debt.isSettled) ...[
            const SizedBox(height: 8),
            Text(
              '${debt.isOverdue ? (isId ? 'Terlambat · ' : 'Overdue · ') : ''}${isId ? 'Jatuh tempo' : 'Due'} ${DateFormat('dd MMM yyyy').format(debt.dueDate!)}',
              style: TextStyle(
                color: debt.isOverdue
                    ? AstralithColors.errorRed
                    : AstralithColors.mutedDarkText,
                fontSize: 11.5,
                fontWeight: debt.isOverdue ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ],
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(5),
            child: LinearProgressIndicator(
              value: debt.progress,
              minHeight: 6,
              backgroundColor: Colors.white.withOpacity(0.08),
              valueColor: AlwaysStoppedAnimation<Color>(accent),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              if (!debt.isSettled) ...[
                Expanded(
                  child: ElevatedButton(
                    onPressed: onPay,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AstralithColors.pureWhite,
                      foregroundColor: AstralithColors.obsidianBg,
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(13),
                      ),
                    ),
                    child: Text(
                      debt.type == DebtType.payable
                          ? (isId ? 'Cicil / Bayar' : 'Record Payment')
                          : (isId ? 'Catat Diterima' : 'Mark Received'),
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 12.5,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton(
                  onPressed: onSettle,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AstralithColors.vibrantGreen,
                    side: BorderSide(
                      color: AstralithColors.vibrantGreen.withOpacity(0.45),
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(13),
                    ),
                  ),
                  child: Text(
                    isId ? 'Lunas' : 'Settle',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 12.5,
                    ),
                  ),
                ),
              ],
              IconButton(
                onPressed: onDelete,
                icon: const AstralithIcon(
                  AwesomeIcon.trash,
                  size: 18,
                  color: AstralithColors.errorRed,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
