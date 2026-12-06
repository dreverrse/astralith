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
import '../../core/widgets/astralith_money_text.dart';
import '../../data/models/savings_goal.dart';
import '../../state/astralith_providers.dart';

/// Savings Goals ("Target Tabungan / Kantong Impian", v2.0.0)
class SavingsGoalsScreen extends ConsumerWidget {
  const SavingsGoalsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(astralithProvider).valueOrNull;
    if (state == null) return const SizedBox.shrink();

    final s = state.strings;
    final isId = state.user.languageCode == 'id';
    final goals = state.savingsGoals;

    return Scaffold(
      backgroundColor: AstralithColors.obsidianBg,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          AstralithHaptics.medium();
          _showAddGoalSheet(context, ref, state);
        },
        backgroundColor: AstralithColors.pureWhite,
        foregroundColor: AstralithColors.obsidianBg,
        icon: const AstralithIcon(
          AwesomeIcon.addCircle,
          size: 20,
          color: AstralithColors.obsidianBg,
        ),
        label: Text(
          s.addSavingsGoal,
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
                          s.savingsGoals,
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

                // Summary Card
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1A1A1D),
                      borderRadius: BorderRadius.circular(26),
                      border: Border.all(
                        color: Colors.white.withOpacity(0.10),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isId ? 'Total Tabungan Terkumpul' : 'Total Saved Across Goals',
                          style: const TextStyle(
                            color: AstralithColors.mutedDarkText,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 6),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: AstralithMoneyText(
                            amount: state.totalSavingsSavedDisplay,
                            currency: state.displayCurrency,
                            languageCode: state.user.languageCode,
                            compact: true,
                            fontSize: 30,
                            fontWeight: FontWeight.w800,
                            color: AstralithColors.pureWhite,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          isId
                              ? '${goals.length} target aktif · ${goals.where((g) => g.isCompleted).length} tercapai'
                              : '${goals.length} active goals · ${goals.where((g) => g.isCompleted).length} completed',
                          style: const TextStyle(
                            color: AstralithColors.vibrantGreen,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 16),

                Expanded(
                  child: goals.isEmpty
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(32),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 64,
                                  height: 64,
                                  decoration: BoxDecoration(
                                    color: AstralithColors.glassFill,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: AstralithColors.glassBorder,
                                    ),
                                  ),
                                  alignment: Alignment.center,
                                  child: const AstralithIcon(
                                    AwesomeIcon.sparkle,
                                    size: 28,
                                    color: AstralithColors.solarYellow,
                                  ),
                                ),
                                const SizedBox(height: 14),
                                Text(
                                  s.noSavingsGoalsYet,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    color: AstralithColors.mutedDarkText,
                                    fontSize: 13.5,
                                    height: 1.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(20, 0, 20, 96),
                          itemCount: goals.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 12),
                          itemBuilder: (ctx, i) {
                            final goal = goals[i];
                            return _GoalCard(
                              goal: goal,
                              state: state,
                              onTopUp: () =>
                                  _showContributeSheet(context, ref, state, goal),
                              onDelete: () async {
                                AstralithHaptics.medium();
                                await ref
                                    .read(astralithProvider.notifier)
                                    .deleteSavingsGoal(goal.id);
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

  Future<void> _showAddGoalSheet(
    BuildContext context,
    WidgetRef ref,
    AstralithState state,
  ) async {
    final isId = state.user.languageCode == 'id';
    final sym = CurrencyFormatter.compactSymbolFor(state.displayCurrency);
    final titleCtrl = TextEditingController();
    final targetCtrl = TextEditingController();
    final initialCtrl = TextEditingController();
    CardColorTheme selectedTheme = CardColorTheme.green;
    DateTime? deadline;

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
                  state.strings.addSavingsGoal,
                  style: const TextStyle(
                    color: AstralithColors.pureWhite,
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 14),
                _darkField(
                  titleCtrl,
                  isId ? 'Nama Target (mis. Dana Darurat, Laptop)' : 'Goal Name (e.g. Emergency Fund)',
                ),
                const SizedBox(height: 10),
                _darkField(
                  targetCtrl,
                  '${isId ? 'Nominal Target' : 'Target Amount'} ($sym)',
                  isNumeric: true,
                ),
                const SizedBox(height: 10),
                _darkField(
                  initialCtrl,
                  '${isId ? 'Saldo Awal (opsional)' : 'Initial Saved (optional)'} ($sym)',
                  isNumeric: true,
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 10,
                  children: CardColorTheme.values.take(6).map((theme) {
                    final active = theme == selectedTheme;
                    return GestureDetector(
                      onTap: () => setModalState(() => selectedTheme = theme),
                      child: Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: theme.primary,
                          shape: BoxShape.circle,
                          border: active
                              ? Border.all(color: Colors.white, width: 2.5)
                              : null,
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 12),
                OutlinedButton(
                  onPressed: () async {
                    final picked = await showDatePicker(
                      context: ctx,
                      initialDate:
                          DateTime.now().add(const Duration(days: 90)),
                      firstDate: DateTime.now(),
                      lastDate: DateTime.now().add(const Duration(days: 3650)),
                    );
                    if (picked != null) {
                      setModalState(() => deadline = picked);
                    }
                  },
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AstralithColors.pureWhite,
                    side: BorderSide(color: Colors.white.withOpacity(0.16)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: Text(
                    deadline == null
                        ? (isId
                            ? 'Pilih Tanggal Target (opsional)'
                            : 'Pick Target Date (optional)')
                        : '${isId ? 'Target:' : 'Deadline:'} ${DateFormat('dd MMM yyyy').format(deadline!)}',
                  ),
                ),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: () async {
                    final target =
                        ThousandsSeparatorInputFormatter.parse(targetCtrl.text) ??
                            0;
                    final initial =
                        ThousandsSeparatorInputFormatter.parse(initialCtrl.text) ??
                            0;
                    if (titleCtrl.text.trim().isEmpty || target <= 0) {
                      AstralithHaptics.error();
                      return;
                    }
                    await ref.read(astralithProvider.notifier).addSavingsGoal(
                          title: titleCtrl.text.trim(),
                          targetAmountDisplayCurrency: target,
                          initialSavedDisplayCurrency: initial,
                          colorTheme: selectedTheme,
                          deadline: deadline,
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
                    isId ? 'Simpan Target' : 'Save Goal',
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    titleCtrl.dispose();
    targetCtrl.dispose();
    initialCtrl.dispose();
  }

  Future<void> _showContributeSheet(
    BuildContext context,
    WidgetRef ref,
    AstralithState state,
    SavingsGoal goal,
  ) async {
    final isId = state.user.languageCode == 'id';
    final sym = CurrencyFormatter.compactSymbolFor(state.displayCurrency);
    final amtCtrl = TextEditingController();
    String? sourceCardId =
        state.cards.isNotEmpty ? state.cards.first.id : null;
    bool deductFromWallet = true;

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
                '${isId ? 'Tambah Tabungan' : 'Top Up Goal'}: ${goal.title}',
                style: const TextStyle(
                  color: AstralithColors.pureWhite,
                  fontSize: 17.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 14),
              _darkField(
                amtCtrl,
                '${isId ? 'Nominal' : 'Amount'} ($sym)',
                isNumeric: true,
              ),
              const SizedBox(height: 10),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  isId ? 'Potong dari saldo dompet' : 'Deduct from wallet card',
                  style: const TextStyle(
                    color: AstralithColors.pureWhite,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                value: deductFromWallet,
                activeColor: AstralithColors.vibrantGreen,
                onChanged: (v) => setModalState(() => deductFromWallet = v),
              ),
              if (deductFromWallet && state.cards.isNotEmpty) ...[
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: AstralithColors.glassFill,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      isExpanded: true,
                      value: sourceCardId,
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
                      onChanged: (v) => setModalState(() => sourceCardId = v),
                    ),
                  ),
                ),
              ],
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
                      .contributeToSavingsGoal(
                        goal: goal,
                        amountDisplayCurrency: amt,
                        sourceCardId: deductFromWallet ? sourceCardId : null,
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
                  isId ? 'Simpan Tabungan' : 'Add to Goal',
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

class _GoalCard extends StatelessWidget {
  const _GoalCard({
    required this.goal,
    required this.state,
    required this.onTopUp,
    required this.onDelete,
  });

  final SavingsGoal goal;
  final AstralithState state;
  final VoidCallback onTopUp;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final isId = state.user.languageCode == 'id';
    final savedDisplay = CurrencyFormatter.convert(
      amount: goal.savedAmount,
      fromCurrency: goal.currency,
      toCurrency: state.displayCurrency,
    );
    final targetDisplay = CurrencyFormatter.convert(
      amount: goal.targetAmount,
      fromCurrency: goal.currency,
      toCurrency: state.displayCurrency,
    );
    final pct = (goal.progress * 100).round();

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFF1A1A1D),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: goal.colorTheme.primary.withOpacity(0.32),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: goal.colorTheme.primary.withOpacity(0.18),
                  borderRadius: BorderRadius.circular(13),
                ),
                alignment: Alignment.center,
                child: AstralithIcon(
                  goal.isCompleted
                      ? AwesomeIcon.tickCircle
                      : AwesomeIcon.sparkle,
                  size: 20,
                  color: goal.colorTheme.primary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      goal.title,
                      style: const TextStyle(
                        color: AstralithColors.pureWhite,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (goal.deadline != null)
                      Text(
                        '${isId ? 'Target' : 'Due'} ${DateFormat('dd MMM yyyy').format(goal.deadline!)}',
                        style: const TextStyle(
                          color: AstralithColors.mutedDarkText,
                          fontSize: 11.5,
                        ),
                      ),
                  ],
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: goal.colorTheme.primary.withOpacity(0.18),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '$pct%',
                  style: TextStyle(
                    color: goal.colorTheme.primary,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: goal.progress,
              minHeight: 8,
              backgroundColor: Colors.white.withOpacity(0.08),
              valueColor: AlwaysStoppedAnimation<Color>(
                goal.isCompleted
                    ? AstralithColors.vibrantGreen
                    : goal.colorTheme.primary,
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                CurrencyFormatter.formatInline(
                  savedDisplay,
                  currency: state.displayCurrency,
                  languageCode: state.user.languageCode,
                  compact: true,
                ),
                style: const TextStyle(
                  color: AstralithColors.pureWhite,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                '/ ${CurrencyFormatter.formatInline(targetDisplay, currency: state.displayCurrency, languageCode: state.user.languageCode, compact: true)}',
                style: const TextStyle(
                  color: AstralithColors.mutedDarkText,
                  fontSize: 12.5,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: ElevatedButton(
                  onPressed: onTopUp,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AstralithColors.pureWhite,
                    foregroundColor: AstralithColors.obsidianBg,
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: Text(
                    isId ? '+ Tambah Tabungan' : '+ Top Up',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                onPressed: onDelete,
                icon: const AstralithIcon(
                  AwesomeIcon.trash,
                  size: 19,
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
