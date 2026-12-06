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

/// Debt & Receivable Tracker ("Catat Utang & Piutang", v2.1.2)
class DebtsScreen extends ConsumerStatefulWidget {
  const DebtsScreen({super.key});

  @override
  ConsumerState<DebtsScreen> createState() => _DebtsScreenState();
}

class _DebtsScreenState extends ConsumerState<DebtsScreen> {
  int _tabIndex = 0; // 0 = Utang Saya (Payable), 1 = Piutang (Receivable)
  int _statusFilter = 0; // 0 = All, 1 = Unpaid, 2 = Settled

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(astralithProvider).valueOrNull;
    if (state == null) return const SizedBox.shrink();

    final s = state.strings;
    final isId = state.user.languageCode == 'id';
    final activeType = _tabIndex == 0 ? DebtType.payable : DebtType.receivable;

    final allOfType =
        state.debtRecords.where((d) => d.type == activeType).toList();
    final unpaidOfType = allOfType.where((d) => !d.isSettled).length;
    final settledOfType = allOfType.length - unpaidOfType;

    final payableActiveCount = state.debtRecords
        .where((d) => d.type == DebtType.payable && !d.isSettled)
        .length;
    final receivableActiveCount = state.debtRecords
        .where((d) => d.type == DebtType.receivable && !d.isSettled)
        .length;
    final overdueCount = state.debtRecords.where((d) => d.isOverdue).length;

    final filtered = switch (_statusFilter) {
      1 => allOfType.where((d) => !d.isSettled).toList(),
      2 => allOfType.where((d) => d.isSettled).toList(),
      _ => allOfType,
    };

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
                    // 1. Clean Responsive Top Bar with integrated + Catat button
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
                                s.debtsAndLoans,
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
                                _showAddDebtSheet(context, state, activeType);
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
                                      isId ? 'Catat' : 'Add',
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

                    // 2. Scrollable Content
                    Expanded(
                      child: ListView(
                        padding: EdgeInsets.fromLTRB(hPad, 4, hPad, 32),
                        children: [
                          // Net-Position & Dual Balance Hero Dashboard
                          _DebtNetHeroCard(
                            isId: isId,
                            compact: compact,
                            payableTotal: state.totalPayableRemainingDisplay,
                            receivableTotal:
                                state.totalReceivableRemainingDisplay,
                            payableCount: payableActiveCount,
                            receivableCount: receivableActiveCount,
                            overdueCount: overdueCount,
                            currency: state.displayCurrency,
                            languageCode: state.user.languageCode,
                            selectedTab: _tabIndex,
                            myDebtsLabel: s.myDebts,
                            owedToMeLabel: s.owedToMe,
                            onSelectTab: (idx) {
                              AstralithHaptics.light();
                              setState(() => _tabIndex = idx);
                            },
                          ),

                          const SizedBox(height: 14),

                          // Segmented Switcher
                          SmoothSegmentedControl(
                            height: 44,
                            labels: [s.myDebts, s.owedToMe],
                            selectedIndex: _tabIndex,
                            onChanged: (i) => setState(() => _tabIndex = i),
                          ),

                          const SizedBox(height: 12),

                          // Status Filter Pills
                          if (allOfType.isNotEmpty) ...[
                            SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: Row(
                                children: [
                                  _StatusChip(
                                    label: isId
                                        ? 'Semua (${allOfType.length})'
                                        : 'All (${allOfType.length})',
                                    active: _statusFilter == 0,
                                    accent: AstralithColors.pureWhite,
                                    onTap: () {
                                      AstralithHaptics.light();
                                      setState(() => _statusFilter = 0);
                                    },
                                  ),
                                  const SizedBox(width: 8),
                                  _StatusChip(
                                    label: isId
                                        ? 'Belum Lunas ($unpaidOfType)'
                                        : 'Unpaid ($unpaidOfType)',
                                    active: _statusFilter == 1,
                                    accent: _tabIndex == 0
                                        ? AstralithColors.novaCoral
                                        : AstralithColors.skyCyan,
                                    onTap: () {
                                      AstralithHaptics.light();
                                      setState(() => _statusFilter = 1);
                                    },
                                  ),
                                  const SizedBox(width: 8),
                                  _StatusChip(
                                    label: isId
                                        ? 'Lunas ($settledOfType)'
                                        : 'Settled ($settledOfType)',
                                    active: _statusFilter == 2,
                                    accent: AstralithColors.vibrantGreen,
                                    onTap: () {
                                      AstralithHaptics.light();
                                      setState(() => _statusFilter = 2);
                                    },
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 14),
                          ],

                          if (filtered.isEmpty)
                            _EmptyDebtCard(
                              isId: isId,
                              isPayable: _tabIndex == 0,
                              isFilteredEmpty: allOfType.isNotEmpty,
                              onAdd: () {
                                AstralithHaptics.medium();
                                _showAddDebtSheet(context, state, activeType);
                              },
                            )
                          else
                            ...filtered.map(
                              (debt) => Padding(
                                padding: const EdgeInsets.only(bottom: 12),
                                child: _DebtCard(
                                  debt: debt,
                                  state: state,
                                  compact: compact,
                                  onPay: () =>
                                      _showPayDebtSheet(context, state, debt),
                                  onSettle: () async {
                                    AstralithHaptics.success();
                                    await ref
                                        .read(astralithProvider.notifier)
                                        .markDebtSettled(debt);
                                  },
                                  onDelete: () =>
                                      _confirmDeleteDebt(context, state, debt),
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
          ),
        ],
      ),
    );
  }

  Future<void> _confirmDeleteDebt(
    BuildContext context,
    AstralithState state,
    DebtRecord debt,
  ) async {
    final isId = state.user.languageCode == 'id';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dlgCtx) => AlertDialog(
        backgroundColor: const Color(0xFF1F1F25),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: Text(
          isId ? 'Hapus Catatan?' : 'Delete Record?',
          style: const TextStyle(
            color: AstralithColors.pureWhite,
            fontSize: 17,
            fontWeight: FontWeight.w800,
          ),
        ),
        content: Text(
          isId
              ? 'Catatan ${debt.type == DebtType.payable ? 'utang' : 'piutang'} dengan ${debt.personName} akan dihapus permanen.'
              : 'This ${debt.type == DebtType.payable ? 'debt' : 'receivable'} record with ${debt.personName} will be deleted.',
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
      await ref.read(astralithProvider.notifier).deleteDebtRecord(debt.id);
    }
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
        builder: (ctx, setModalState) => SafeArea(
          top: false,
          child: Container(
            decoration: const BoxDecoration(
              color: AstralithColors.charcoalBg,
              borderRadius: BorderRadius.vertical(
                top: Radius.circular(AstralithTheme.sheetRadius),
              ),
            ),
            padding: EdgeInsets.fromLTRB(
              20,
              14,
              20,
              MediaQuery.viewInsetsOf(ctx).bottom + 24,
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
                      () =>
                          type = i == 0 ? DebtType.payable : DebtType.receivable,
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
                  const SizedBox(height: 12),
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
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 13,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        dueDate == null
                            ? (isId
                                ? 'Tanggal Jatuh Tempo (opsional)'
                                : 'Due Date (optional)')
                            : '${isId ? 'Jatuh Tempo:' : 'Due:'} ${DateFormat('dd MMM yyyy').format(dueDate!)}',
                      ),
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
                      backgroundColor: type == DebtType.payable
                          ? AstralithColors.novaCoral
                          : AstralithColors.vibrantGreen,
                      foregroundColor: type == DebtType.payable
                          ? AstralithColors.pureWhite
                          : AstralithColors.obsidianBg,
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
    final isIdr = state.displayCurrency == 'IDR';
    final sym = CurrencyFormatter.compactSymbolFor(state.displayCurrency);
    final remDisplay = CurrencyFormatter.convert(
      amount: debt.remainingAmount,
      fromCurrency: debt.currency,
      toCurrency: state.displayCurrency,
    );
    final amtCtrl = TextEditingController(
      text: ThousandsSeparatorInputFormatter.formatInitial(
        remDisplay,
        isIdr: isIdr,
      ),
    );
    String? cardId = state.cards.isNotEmpty ? state.cards.first.id : null;
    bool updateWallet = true;
    final sheetAccent = debt.type == DebtType.payable
        ? AstralithColors.novaCoral
        : AstralithColors.vibrantGreen;

    final quickPercents = <(String, double)>[
      ('25%', remDisplay * 0.25),
      ('50%', remDisplay * 0.50),
      (isId ? '100% Lunas' : '100% Full', remDisplay),
    ];

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => SafeArea(
          top: false,
          child: Container(
            decoration: const BoxDecoration(
              color: AstralithColors.charcoalBg,
              borderRadius: BorderRadius.vertical(
                top: Radius.circular(AstralithTheme.sheetRadius),
              ),
            ),
            padding: EdgeInsets.fromLTRB(
              20,
              14,
              20,
              MediaQuery.viewInsetsOf(ctx).bottom + 24,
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
                    debt.type == DebtType.payable
                        ? '${isId ? 'Bayar Utang ke' : 'Pay Debt to'} ${debt.personName}'
                        : '${isId ? 'Terima Pembayaran dari' : 'Receive Payment from'} ${debt.personName}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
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
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: quickPercents.map((q) {
                      return GestureDetector(
                        onTap: () {
                          AstralithHaptics.light();
                          amtCtrl.text =
                              ThousandsSeparatorInputFormatter.formatInitial(
                            q.$2,
                            isIdr: isIdr,
                          );
                          setModalState(() {});
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 11,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            color: sheetAccent.withOpacity(0.14),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: sheetAccent.withOpacity(0.32),
                            ),
                          ),
                          child: Text(
                            q.$1,
                            style: TextStyle(
                              color: sheetAccent,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      );
                    }).toList(),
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
                                  child: Text(
                                    c.label,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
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
                          ThousandsSeparatorInputFormatter.parse(amtCtrl.text) ??
                              0;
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

class _DebtNetHeroCard extends StatelessWidget {
  const _DebtNetHeroCard({
    required this.isId,
    required this.compact,
    required this.payableTotal,
    required this.receivableTotal,
    required this.payableCount,
    required this.receivableCount,
    required this.overdueCount,
    required this.currency,
    required this.languageCode,
    required this.selectedTab,
    required this.myDebtsLabel,
    required this.owedToMeLabel,
    required this.onSelectTab,
  });

  final bool isId;
  final bool compact;
  final double payableTotal;
  final double receivableTotal;
  final int payableCount;
  final int receivableCount;
  final int overdueCount;
  final String currency;
  final String languageCode;
  final int selectedTab;
  final String myDebtsLabel;
  final String owedToMeLabel;
  final ValueChanged<int> onSelectTab;

  @override
  Widget build(BuildContext context) {
    final net = receivableTotal - payableTotal;
    final isPositive = net >= 0;
    final netAccent =
        isPositive ? AstralithColors.vibrantGreen : AstralithColors.novaCoral;
    final sum = payableTotal + receivableTotal;
    final payableShare = sum <= 0 ? 0.5 : (payableTotal / sum).clamp(0.08, 0.92);

    return ClipRRect(
      borderRadius: BorderRadius.circular(26),
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color.alphaBlend(
                netAccent.withOpacity(0.11),
                const Color(0xFF1E1E24),
              ),
              const Color(0xFF141418),
            ],
          ),
          borderRadius: BorderRadius.circular(26),
          border: Border.all(color: Colors.white.withOpacity(0.10)),
        ),
        child: Padding(
          padding: EdgeInsets.all(compact ? 14 : 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Top Eyebrow + Overdue / Status Pill
              Row(
                children: [
                  Expanded(
                    child: Text(
                      isId ? 'Posisi Bersih (Piutang − Utang)' : 'Net Balance',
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
                  if (overdueCount > 0)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AstralithColors.errorRed.withOpacity(0.18),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: AstralithColors.errorRed.withOpacity(0.45),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const AstralithIcon(
                            AwesomeIcon.warning,
                            size: 12,
                            color: AstralithColors.errorRed,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            isId
                                ? '$overdueCount terlambat'
                                : '$overdueCount overdue',
                            style: const TextStyle(
                              color: AstralithColors.errorRed,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: netAccent.withOpacity(0.14),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        net == 0
                            ? (isId ? 'Seimbang' : 'Balanced')
                            : (isPositive
                                ? (isId ? 'Surplus' : 'Net Positive')
                                : (isId ? 'Perlu Dilunasi' : 'Net Owed')),
                        style: TextStyle(
                          color: netAccent,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  '${net > 0 ? '+' : (net < 0 ? '-' : '')}${CurrencyFormatter.formatInline(net.abs(), currency: currency, languageCode: languageCode, compact: true)}',
                  style: AstralithTheme.numericStyle(
                    fontSize: compact ? 24 : 28,
                    fontWeight: FontWeight.w800,
                    color: AstralithColors.pureWhite,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              // Proportional Split Bar (Utang vs Piutang)
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: SizedBox(
                  height: 7,
                  child: sum <= 0
                      ? Container(color: Colors.white.withOpacity(0.08))
                      : Row(
                          children: [
                            Expanded(
                              flex: (payableShare * 100).round(),
                              child: Container(
                                decoration: const BoxDecoration(
                                  gradient: LinearGradient(
                                    colors: [
                                      AstralithColors.novaCoral,
                                      AstralithColors.errorRed,
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 3),
                            Expanded(
                              flex: ((1 - payableShare) * 100).round(),
                              child: Container(
                                decoration: const BoxDecoration(
                                  gradient: LinearGradient(
                                    colors: [
                                      AstralithColors.mintEmerald,
                                      AstralithColors.vibrantGreen,
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                ),
              ),
              const SizedBox(height: 14),
              // Interactive 2-Column Split Switcher Tiles
              Row(
                children: [
                  Expanded(
                    child: _InteractiveSplitTile(
                      label: myDebtsLabel,
                      amountText: CurrencyFormatter.formatInline(
                        payableTotal,
                        currency: currency,
                        languageCode: languageCode,
                        compact: true,
                      ),
                      countLabel: isId
                          ? '$payableCount aktif'
                          : '$payableCount active',
                      icon: AwesomeIcon.arrowUp,
                      accent: AstralithColors.novaCoral,
                      selected: selectedTab == 0,
                      compact: compact,
                      onTap: () => onSelectTab(0),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _InteractiveSplitTile(
                      label: owedToMeLabel,
                      amountText: CurrencyFormatter.formatInline(
                        receivableTotal,
                        currency: currency,
                        languageCode: languageCode,
                        compact: true,
                      ),
                      countLabel: isId
                          ? '$receivableCount aktif'
                          : '$receivableCount active',
                      icon: AwesomeIcon.arrowDown,
                      accent: AstralithColors.vibrantGreen,
                      selected: selectedTab == 1,
                      compact: compact,
                      onTap: () => onSelectTab(1),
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

class _InteractiveSplitTile extends StatelessWidget {
  const _InteractiveSplitTile({
    required this.label,
    required this.amountText,
    required this.countLabel,
    required this.icon,
    required this.accent,
    required this.selected,
    required this.compact,
    required this.onTap,
  });

  final String label;
  final String amountText;
  final String countLabel;
  final AwesomeIcon icon;
  final Color accent;
  final bool selected;
  final bool compact;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: EdgeInsets.all(compact ? 10 : 12),
        decoration: BoxDecoration(
          color: selected
              ? accent.withOpacity(0.14)
              : Colors.white.withOpacity(0.04),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: selected
                ? accent.withOpacity(0.55)
                : Colors.white.withOpacity(0.08),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    color: accent.withOpacity(0.18),
                    shape: BoxShape.circle,
                  ),
                  alignment: Alignment.center,
                  child: AstralithIcon(icon, size: 12, color: accent),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AstralithColors.pureWhite,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                amountText,
                maxLines: 1,
                style: AstralithTheme.numericStyle(
                  color: accent,
                  fontSize: compact ? 14 : 15.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              countLabel,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AstralithColors.mutedDarkText,
                fontSize: 10.5,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({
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

class _EmptyDebtCard extends StatelessWidget {
  const _EmptyDebtCard({
    required this.isId,
    required this.isPayable,
    required this.isFilteredEmpty,
    required this.onAdd,
  });

  final bool isId;
  final bool isPayable;
  final bool isFilteredEmpty;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final accent =
        isPayable ? AstralithColors.novaCoral : AstralithColors.vibrantGreen;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 30),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.alphaBlend(
              accent.withOpacity(0.08),
              const Color(0xFF1C1C22),
            ),
            const Color(0xFF151519),
          ],
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white.withOpacity(0.08)),
      ),
      child: Column(
        children: [
          Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              color: accent.withOpacity(0.14),
              shape: BoxShape.circle,
              border: Border.all(color: accent.withOpacity(0.32)),
            ),
            alignment: Alignment.center,
            child: AstralithIcon(
              isFilteredEmpty ? AwesomeIcon.tickCircle : AwesomeIcon.people,
              size: 26,
              color: accent,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            isFilteredEmpty
                ? (isId
                    ? 'Tidak ada catatan pada filter ini'
                    : 'No records match this filter')
                : (isPayable
                    ? (isId ? 'Belum ada catatan utang' : 'No debts recorded')
                    : (isId
                        ? 'Belum ada catatan piutang'
                        : 'No receivables recorded')),
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AstralithColors.pureWhite,
              fontSize: 15.5,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            isFilteredEmpty
                ? (isId
                    ? 'Coba pindah filter status di atas untuk melihat daftar lainnya.'
                    : 'Switch status filter above to see your other entries.')
                : (isPayable
                    ? (isId
                        ? 'Catat cicilan atau pinjaman supaya jatuh tempo dan pelunasan selalu terpantau.'
                        : 'Track what you owe so due dates and partial payments stay organized.')
                    : (isId
                        ? 'Catat patungan atau pinjaman teman agar tidak lupa saat penagihan.'
                        : 'Log shared bills or loans owed to you so nothing slips through.')),
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AstralithColors.mutedDarkText,
              fontSize: 12.5,
              height: 1.45,
            ),
          ),
          if (!isFilteredEmpty) ...[
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: onAdd,
              style: ElevatedButton.styleFrom(
                backgroundColor: AstralithColors.pureWhite,
                foregroundColor: AstralithColors.obsidianBg,
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 12,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              child: Text(
                isPayable
                    ? (isId ? '+ Catat Utang Baru' : '+ Record New Debt')
                    : (isId ? '+ Catat Piutang Baru' : '+ Record Receivable'),
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 13,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _DebtCard extends StatelessWidget {
  const _DebtCard({
    required this.debt,
    required this.state,
    required this.compact,
    required this.onPay,
    required this.onSettle,
    required this.onDelete,
  });

  final DebtRecord debt;
  final AstralithState state;
  final bool compact;
  final VoidCallback onPay;
  final VoidCallback onSettle;
  final VoidCallback onDelete;

  String? _dueBadgeText(bool isId) {
    final d = debt.dueDate;
    if (d == null || debt.isSettled) return null;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final due = DateTime(d.year, d.month, d.day);
    final diff = due.difference(today).inDays;
    final formatted = DateFormat('dd MMM yyyy').format(d);
    if (diff < 0) {
      return isId
          ? 'Terlambat ${-diff} hari · $formatted'
          : 'Overdue ${-diff}d · $formatted';
    }
    if (diff == 0) return isId ? 'Jatuh tempo hari ini' : 'Due today';
    if (diff <= 7) return isId ? 'Jatuh tempo $diff hari lagi' : 'Due in ${diff}d';
    return '${isId ? 'Jatuh tempo' : 'Due'} $formatted';
  }

  @override
  Widget build(BuildContext context) {
    final isId = state.user.languageCode == 'id';
    final remaining = CurrencyFormatter.convert(
      amount: debt.remainingAmount,
      fromCurrency: debt.currency,
      toCurrency: state.displayCurrency,
    );
    final paid = CurrencyFormatter.convert(
      amount: debt.paidAmount,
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
            ? AstralithColors.novaCoral
            : AstralithColors.vibrantGreen);
    final accentSecondary = debt.isSettled
        ? AstralithColors.mintEmerald
        : (debt.type == DebtType.payable
            ? AstralithColors.errorRed
            : AstralithColors.mintEmerald);
    final pct = (debt.progress * 100).round();
    final dueText = _dueBadgeText(isId);

    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color.alphaBlend(
                accent.withOpacity(debt.isSettled ? 0.09 : 0.12),
                const Color(0xFF1D1D23),
              ),
              const Color(0xFF151519),
            ],
          ),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: debt.isOverdue
                ? AstralithColors.errorRed.withOpacity(0.45)
                : accent.withOpacity(debt.isSettled ? 0.30 : 0.22),
          ),
        ),
        child: Padding(
          padding: EdgeInsets.all(compact ? 14 : 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header: Avatar + Person + Status Badge
              Row(
                children: [
                  MerchantAvatar(
                    name: debt.personName,
                    size: compact ? 38 : 42,
                    dotColor: accent,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          debt.personName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: AstralithColors.pureWhite,
                            fontSize: compact ? 14.5 : 15.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        if (debt.note != null && debt.note!.isNotEmpty) ...[
                          const SizedBox(height: 2),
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
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: accent.withOpacity(0.16),
                      borderRadius: BorderRadius.circular(11),
                      border: Border.all(color: accent.withOpacity(0.32)),
                    ),
                    child: Text(
                      debt.isSettled
                          ? (isId ? 'LUNAS' : 'SETTLED')
                          : '$pct%',
                      style: AstralithTheme.numericStyle(
                        color: accent,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),

              if (dueText != null) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: (debt.isOverdue
                            ? AstralithColors.errorRed
                            : AstralithColors.solarYellow)
                        .withOpacity(0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AstralithIcon(
                        debt.isOverdue
                            ? AwesomeIcon.warning
                            : AwesomeIcon.notification,
                        size: 13,
                        color: debt.isOverdue
                            ? AstralithColors.errorRed
                            : AstralithColors.solarYellow,
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          dueText,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: debt.isOverdue
                                ? AstralithColors.errorRed
                                : AstralithColors.solarYellow,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              const SizedBox(height: 12),

              // Responsive 2-column Paid / Remaining Breakdown
              Container(
                padding: EdgeInsets.symmetric(
                  horizontal: compact ? 10 : 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: Colors.black.withOpacity(0.22),
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            debt.isSettled
                                ? (isId ? 'Total Lunas' : 'Total Settled')
                                : (isId ? 'Sisa Tagihan' : 'Remaining'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: AstralithColors.mutedDarkText,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 2),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              CurrencyFormatter.formatInline(
                                debt.isSettled ? total : remaining,
                                currency: state.displayCurrency,
                                languageCode: state.user.languageCode,
                                compact: true,
                              ),
                              maxLines: 1,
                              style: AstralithTheme.numericStyle(
                                color: accent,
                                fontSize: 14.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      width: 1,
                      height: 28,
                      margin: const EdgeInsets.symmetric(horizontal: 10),
                      color: Colors.white.withOpacity(0.08),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            debt.isSettled
                                ? (isId ? 'Status' : 'Status')
                                : (isId ? 'Sudah Dibayar' : 'Paid So Far'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: AstralithColors.mutedDarkText,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 2),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerRight,
                            child: Text(
                              debt.isSettled
                                  ? (isId ? 'Selesai 100%' : '100% Done')
                                  : CurrencyFormatter.formatInline(
                                      paid,
                                      currency: state.displayCurrency,
                                      languageCode: state.user.languageCode,
                                      compact: true,
                                    ),
                              maxLines: 1,
                              style: AstralithTheme.numericStyle(
                                color: AstralithColors.pureWhite,
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 11),

              // Animated Gradient Progress Bar
              LayoutBuilder(
                builder: (context, constraints) {
                  final fillW =
                      (constraints.maxWidth * debt.progress.clamp(0.0, 1.0))
                          .clamp(0.0, constraints.maxWidth);
                  return Container(
                    height: 7,
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.08),
                      borderRadius: BorderRadius.circular(7),
                    ),
                    alignment: Alignment.centerLeft,
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 360),
                      curve: Curves.easeOutCubic,
                      width: fillW,
                      height: 7,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [accent, accentSecondary],
                        ),
                        borderRadius: BorderRadius.circular(7),
                      ),
                    ),
                  );
                },
              ),

              const SizedBox(height: 12),

              // Responsive Action Row
              Row(
                children: [
                  if (!debt.isSettled) ...[
                    Expanded(
                      flex: 3,
                      child: ElevatedButton(
                        onPressed: onPay,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AstralithColors.pureWhite,
                          foregroundColor: AstralithColors.obsidianBg,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 11,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            debt.type == DebtType.payable
                                ? (isId ? 'Cicil / Bayar' : 'Record Payment')
                                : (isId ? 'Catat Diterima' : 'Mark Received'),
                            maxLines: 1,
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 12.5,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 2,
                      child: OutlinedButton(
                        onPressed: onSettle,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AstralithColors.vibrantGreen,
                          side: BorderSide(
                            color:
                                AstralithColors.vibrantGreen.withOpacity(0.45),
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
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
                                AwesomeIcon.tickCircle,
                                size: 14,
                                color: AstralithColors.vibrantGreen,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                isId ? 'Lunas' : 'Settle',
                                maxLines: 1,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 12.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ] else ...[
                    Expanded(
                      child: Container(
                        height: 44,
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
                              size: 16,
                              color: AstralithColors.vibrantGreen,
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                isId
                                    ? 'Catatan sudah lunas'
                                    : 'Marked as settled',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: AstralithColors.vibrantGreen,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(width: 8),
                  Material(
                    color: AstralithColors.errorRed.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(14),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: onDelete,
                      child: Container(
                        width: 44,
                        height: 44,
                        alignment: Alignment.center,
                        child: const AstralithIcon(
                          AwesomeIcon.trash,
                          size: 18,
                          color: AstralithColors.errorRed,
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
