import 'dart:math' as math;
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
import '../../core/widgets/open_ui_motion.dart';
import '../../data/models/savings_goal.dart';
import '../../state/astralith_providers.dart';
import 'widgets/emergency_fund_card.dart';

/// Savings Goals ("Target Tabungan / Kantong Impian", v2.1.2)
class SavingsGoalsScreen extends ConsumerStatefulWidget {
  const SavingsGoalsScreen({super.key});

  @override
  ConsumerState<SavingsGoalsScreen> createState() => _SavingsGoalsScreenState();
}

class _SavingsGoalsScreenState extends ConsumerState<SavingsGoalsScreen> {
  int _filterIndex = 0; // 0 = All, 1 = Active, 2 = Completed
  int _celebrateTrigger = 0;

  static const List<({String id, AwesomeIcon icon, String labelId, String labelEn})>
      _goalIcons = [
    (id: 'sparkle', icon: AwesomeIcon.piggyBank, labelId: 'Impian', labelEn: 'Dream'),
    (id: 'shield', icon: AwesomeIcon.shieldTick, labelId: 'Darurat', labelEn: 'Safety'),
    (id: 'devices', icon: AwesomeIcon.devices, labelId: 'Gadget', labelEn: 'Tech'),
    (id: 'airplane', icon: AwesomeIcon.airplane, labelId: 'Liburan', labelEn: 'Travel'),
    (id: 'car', icon: AwesomeIcon.car, labelId: 'Kendaraan', labelEn: 'Vehicle'),
    (id: 'home', icon: AwesomeIcon.home, labelId: 'Hunian', labelEn: 'Home'),
    (id: 'bag', icon: AwesomeIcon.bag, labelId: 'Belanja', labelEn: 'Shopping'),
    (id: 'wallet', icon: AwesomeIcon.chartTrend, labelId: 'Investasi', labelEn: 'Reserve'),
  ];

  static AwesomeIcon _resolveGoalIcon(String name) {
    for (final item in _goalIcons) {
      if (item.id == name) return item.icon;
    }
    return AwesomeIcon.piggyBank;
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(astralithProvider).valueOrNull;
    if (state == null) return const SizedBox.shrink();

    final s = state.strings;
    final isId = state.user.languageCode == 'id';
    final goals = state.savingsGoals;
    final completedCount = goals.where((g) => g.isCompleted).length;
    final activeCount = goals.length - completedCount;

    double totalTargetDisplay = 0;
    for (final g in goals) {
      totalTargetDisplay += CurrencyFormatter.convert(
        amount: g.targetAmount,
        fromCurrency: g.currency,
        toCurrency: state.displayCurrency,
      );
    }
    final overallProgress = totalTargetDisplay <= 0
        ? 0.0
        : (state.totalSavingsSavedDisplay / totalTargetDisplay).clamp(0.0, 1.0);

    final filteredGoals = switch (_filterIndex) {
      1 => goals.where((g) => !g.isCompleted).toList(),
      2 => goals.where((g) => g.isCompleted).toList(),
      _ => goals,
    };

    final p = AstralithPalette.of(context);
    return Scaffold(
      backgroundColor: p.bg,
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
                    // 1. Clean Responsive Top Bar with integrated + Target CTA
                    Padding(
                      padding: EdgeInsets.fromLTRB(
                        hPad - 8,
                        8,
                        hPad,
                        10,
                      ),
                      child: Row(
                        children: [
                          IconButton(
                            onPressed: () {
                              AstralithHaptics.light();
                              Navigator.of(context).pop();
                            },
                            icon: AstralithIcon(
                              AwesomeIcon.arrowLeft,
                              color: p.ink,
                              size: 22,
                            ),
                          ),
                          const SizedBox(width: 2),
                          Expanded(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(
                                s.savingsGoals,
                                maxLines: 1,
                                style: AstralithTheme.displayStyle(
                                  color: p.ink,
                                  fontSize: 21,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: -0.4,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Material(
                            color: p.pillActiveBg,
                            borderRadius: BorderRadius.circular(22),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(22),
                              onTap: () {
                                AstralithHaptics.medium();
                                _showAddGoalSheet(context, state);
                              },
                              child: Padding(
                                padding: EdgeInsets.symmetric(
                                  horizontal: compact ? 12 : 14,
                                  vertical: 9,
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    AstralithIcon(
                                      AwesomeIcon.addCircle,
                                      size: 16,
                                      color: p.pillActiveInk,
                                    ),
                                    const SizedBox(width: 5),
                                    Text(
                                      isId ? 'Target' : 'New Goal',
                                      style: TextStyle(
                                        color: p.pillActiveInk,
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

                    // 2. Scrollable Body (Pinned Emergency Fund + Hero + Filters + Goal Cards)
                    Expanded(
                      child: ListView(
                        padding: EdgeInsets.fromLTRB(hPad, 4, hPad, 32),
                        children: [
                          // Pinned Special Card: Dana Darurat (Opsi A)
                          EmergencyFundPinnedCard(
                            appState: state,
                            compact: compact,
                          ),

                          const SizedBox(height: 16),

                          if (goals.isNotEmpty) ...[
                            // Regular Savings Goals Summary Dashboard with Waterllama (1554777421) burst
                            OpenUiCelebrationBurst(
                              trigger: _celebrateTrigger,
                              child: _SavingsHeroCard(
                                isId: isId,
                                compact: compact,
                                savedDisplay: state.totalSavingsSavedDisplay,
                                targetDisplay: totalTargetDisplay,
                                currency: state.displayCurrency,
                                languageCode: state.user.languageCode,
                                overallProgress: overallProgress,
                                activeCount: activeCount,
                                completedCount: completedCount,
                              ),
                            ),

                            const SizedBox(height: 14),

                            // Responsive Filter Pills
                            SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: Row(
                                children: [
                                  _FilterChipPill(
                                    label: isId
                                        ? 'Semua (${goals.length})'
                                        : 'All (${goals.length})',
                                    active: _filterIndex == 0,
                                    accent: AstralithColors.pureWhite,
                                    onTap: () {
                                      AstralithHaptics.light();
                                      setState(() => _filterIndex = 0);
                                    },
                                  ),
                                  const SizedBox(width: 8),
                                  _FilterChipPill(
                                    label: isId
                                        ? 'Berjalan ($activeCount)'
                                        : 'In Progress ($activeCount)',
                                    active: _filterIndex == 1,
                                    accent: AstralithColors.solarYellow,
                                    onTap: () {
                                      AstralithHaptics.light();
                                      setState(() => _filterIndex = 1);
                                    },
                                  ),
                                  const SizedBox(width: 8),
                                  _FilterChipPill(
                                    label: isId
                                        ? 'Tercapai ($completedCount)'
                                        : 'Completed ($completedCount)',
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

                          if (goals.isEmpty)
                            _EmptyGoalsStarter(
                              isId: isId,
                              compact: compact,
                              onPickTemplate: (title, iconId, theme) {
                                AstralithHaptics.light();
                                _showAddGoalSheet(
                                  context,
                                  state,
                                  presetTitle: title,
                                  presetIcon: iconId,
                                  presetTheme: theme,
                                );
                              },
                              onCreateCustom: () {
                                AstralithHaptics.medium();
                                _showAddGoalSheet(context, state);
                              },
                            )
                          else if (filteredGoals.isEmpty)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 42),
                              child: Column(
                                children: [
                                  Container(
                                    width: 52,
                                    height: 52,
                                    decoration: BoxDecoration(
                                      color: p.surfaceElevated,
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: p.border,
                                      ),
                                    ),
                                    alignment: Alignment.center,
                                    child: AstralithIcon(
                                      AwesomeIcon.tickCircle,
                                      size: 24,
                                      color: p.inkSecondary,
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  Text(
                                    isId
                                        ? 'Tidak ada target di kategori ini.'
                                        : 'No goals in this filter yet.',
                                    style: TextStyle(
                                      color: p.inkSecondary,
                                      fontSize: 13.5,
                                    ),
                                  ),
                                ],
                              ),
                            )
                          else
                            ...filteredGoals.map(
                              (goal) => Padding(
                                padding: const EdgeInsets.only(bottom: 14),
                                child: _GoalCard(
                                  goal: goal,
                                  icon: _resolveGoalIcon(goal.iconName),
                                  state: state,
                                  compact: compact,
                                  onTopUp: () =>
                                      _showContributeSheet(context, state, goal),
                                  onDelete: () =>
                                      _confirmDeleteGoal(context, state, goal),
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

  Future<void> _confirmDeleteGoal(
    BuildContext context,
    AstralithState state,
    SavingsGoal goal,
  ) async {
    final isId = state.user.languageCode == 'id';
    final p = AstralithPalette.of(context);
    final activeCards =
        state.cards.where((c) => !c.isFrozen).toList();
    bool refundToWallet = goal.savedAmount > 0 && activeCards.isNotEmpty;
    String? refundCardId =
        activeCards.isNotEmpty ? activeCards.first.id : null;
    final savedDisp = CurrencyFormatter.convert(
      amount: goal.savedAmount,
      fromCurrency: goal.currency,
      toCurrency: state.displayCurrency,
    );
    final formattedSaved = CurrencyFormatter.formatInline(
      savedDisp,
      currency: state.displayCurrency,
      languageCode: state.user.languageCode,
    );

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dlgCtx) => StatefulBuilder(
        builder: (dlgCtx, setDlgState) => AlertDialog(
          backgroundColor: p.surface,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
          title: Text(
            isId ? 'Hapus Target?' : 'Delete Goal?',
            style: TextStyle(
              color: p.ink,
              fontSize: 17,
              fontWeight: FontWeight.w800,
            ),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                isId
                    ? 'Target "${goal.title}" akan dihapus dari daftar tabunganmu.'
                    : 'Goal "${goal.title}" will be removed from your savings list.',
                style: TextStyle(
                  color: p.inkSecondary,
                  fontSize: 13.5,
                  height: 1.45,
                ),
              ),
              if (goal.savedAmount > 0 && activeCards.isNotEmpty) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  decoration: BoxDecoration(
                    color: p.surfaceElevated,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: p.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              isId
                                  ? 'Kembalikan $formattedSaved ke dompet'
                                  : 'Refund $formattedSaved to wallet',
                              style: TextStyle(
                                color: p.ink,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          Switch.adaptive(
                            value: refundToWallet,
                            activeColor: p.positiveGreen,
                            onChanged: (v) =>
                                setDlgState(() => refundToWallet = v),
                          ),
                        ],
                      ),
                      if (refundToWallet) ...[
                        const SizedBox(height: 6),
                        DropdownButtonFormField<String>(
                          value: refundCardId,
                          dropdownColor: p.surface,
                          isExpanded: true,
                          style: TextStyle(
                            color: p.ink,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                          decoration: InputDecoration(
                            isDense: true,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 8,
                            ),
                            filled: true,
                            fillColor: p.surface,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: BorderSide(color: p.border),
                            ),
                          ),
                          items: activeCards
                              .map(
                                (c) => DropdownMenuItem(
                                  value: c.id,
                                  child: Text(
                                    c.label,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              )
                              .toList(),
                          onChanged: (v) => setDlgState(() => refundCardId = v),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dlgCtx).pop(false),
              child: Text(
                state.strings.cancel,
                style: TextStyle(color: p.inkSecondary),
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
      ),
    );
    if (confirmed == true) {
      AstralithHaptics.medium();
      await ref.read(astralithProvider.notifier).deleteSavingsGoal(
            goal.id,
            refundCardId: refundToWallet ? refundCardId : null,
          );
    }
  }

  Future<void> _showAddGoalSheet(
    BuildContext context,
    AstralithState state, {
    String? presetTitle,
    String? presetIcon,
    CardColorTheme? presetTheme,
  }) async {
    final isId = state.user.languageCode == 'id';
    final sym = CurrencyFormatter.compactSymbolFor(state.displayCurrency);
    final titleCtrl = TextEditingController(text: presetTitle ?? '');
    final targetCtrl = TextEditingController();
    final initialCtrl = TextEditingController();
    CardColorTheme selectedTheme = presetTheme ?? CardColorTheme.green;
    String selectedIcon = presetIcon ?? 'sparkle';
    DateTime? deadline;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final p = AstralithPalette.of(ctx);
          return SafeArea(
            top: false,
            child: Container(
              decoration: BoxDecoration(
                color: p.surface,
                borderRadius: const BorderRadius.vertical(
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
                          color: p.borderStrong,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      state.strings.addSavingsGoal,
                      style: TextStyle(
                        color: p.ink,
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 14),
                    _darkField(
                      ctx,
                      titleCtrl,
                      isId
                          ? 'Nama Target (mis. Self-Reward, Laptop)'
                          : 'Goal Name (e.g. Self-Reward, Laptop)',
                    ),
                    const SizedBox(height: 10),
                    _darkField(
                      ctx,
                      targetCtrl,
                      '${isId ? 'Nominal Target' : 'Target Amount'} ($sym)',
                      isNumeric: true,
                    ),
                    const SizedBox(height: 10),
                    _darkField(
                      ctx,
                      initialCtrl,
                      '${isId ? 'Saldo Awal (opsional)' : 'Initial Saved (optional)'} ($sym)',
                      isNumeric: true,
                    ),
                    const SizedBox(height: 14),
                    Text(
                      isId ? 'Ikon Kantong' : 'Goal Icon',
                      style: TextStyle(
                        color: p.inkSecondary,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _goalIcons.map((item) {
                        final active = item.id == selectedIcon;
                        return GestureDetector(
                          onTap: () {
                            AstralithHaptics.light();
                            setModalState(() => selectedIcon = item.id);
                          },
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: active
                                  ? selectedTheme.primary.withOpacity(0.18)
                                  : p.surfaceElevated,
                              borderRadius: BorderRadius.circular(13),
                              border: Border.all(
                                color: active
                                    ? selectedTheme.primary
                                    : p.border,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                AstralithIcon(
                                  item.icon,
                                  size: 16,
                                  color: active
                                      ? selectedTheme.primary
                                      : p.ink,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  isId ? item.labelId : item.labelEn,
                                  style: TextStyle(
                                    color: active
                                        ? selectedTheme.primary
                                        : p.ink,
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
                    const SizedBox(height: 14),
                    Text(
                      isId ? 'Warna Aksen' : 'Accent Color',
                      style: TextStyle(
                        color: p.inkSecondary,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: CardColorTheme.values.take(6).map((theme) {
                        final active = theme == selectedTheme;
                        return GestureDetector(
                          onTap: () {
                            AstralithHaptics.light();
                            setModalState(() => selectedTheme = theme);
                          },
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [theme.primary, theme.secondary],
                              ),
                              shape: BoxShape.circle,
                              border: active
                                  ? Border.all(color: p.ink, width: 2.5)
                                  : null,
                            ),
                            alignment: Alignment.center,
                            child: active
                                ? const AstralithIcon(
                                    AwesomeIcon.tickCircle,
                                    size: 16,
                                    color: AstralithColors.obsidianBg,
                                  )
                                : null,
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 14),
                    OutlinedButton(
                      onPressed: () async {
                        final picked = await showDatePicker(
                          context: ctx,
                          initialDate:
                              DateTime.now().add(const Duration(days: 90)),
                          firstDate: DateTime.now(),
                          lastDate:
                              DateTime.now().add(const Duration(days: 3650)),
                        );
                        if (picked != null) {
                          setModalState(() => deadline = picked);
                        }
                      },
                      style: OutlinedButton.styleFrom(
                        foregroundColor: p.ink,
                        side: BorderSide(color: p.borderStrong),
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
                          deadline == null
                              ? (isId
                                  ? 'Pilih Tanggal Target (opsional)'
                                  : 'Pick Target Date (optional)')
                              : '${isId ? 'Target:' : 'Deadline:'} ${DateFormat('dd MMM yyyy').format(deadline!)}',
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton(
                      onPressed: () async {
                        final target = ThousandsSeparatorInputFormatter.parse(
                              targetCtrl.text,
                            ) ??
                            0;
                        final initial = ThousandsSeparatorInputFormatter.parse(
                              initialCtrl.text,
                            ) ??
                            0;
                        if (titleCtrl.text.trim().isEmpty || target <= 0) {
                          AstralithHaptics.error();
                          return;
                        }
                        await ref
                            .read(astralithProvider.notifier)
                            .addSavingsGoal(
                              title: titleCtrl.text.trim(),
                              targetAmountDisplayCurrency: target,
                              initialSavedDisplayCurrency: initial,
                              colorTheme: selectedTheme,
                              iconName: selectedIcon,
                              deadline: deadline,
                            );
                        AstralithHaptics.success();
                        if (amt + 0.001 >= remDisplay && remDisplay > 0 && mounted) {
                          setState(() => _celebrateTrigger++);
                        }
                        if (ctx.mounted) Navigator.of(ctx).pop();
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: selectedTheme.primary,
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
          );
        },
      ),
    );
    titleCtrl.dispose();
    targetCtrl.dispose();
    initialCtrl.dispose();
  }

  Future<void> _showContributeSheet(
    BuildContext context,
    AstralithState state,
    SavingsGoal goal,
  ) async {
    final isId = state.user.languageCode == 'id';
    final isIdr = state.displayCurrency == 'IDR';
    final sym = CurrencyFormatter.compactSymbolFor(state.displayCurrency);
    final remDisplay = CurrencyFormatter.convert(
      amount: goal.remainingAmount,
      fromCurrency: goal.currency,
      toCurrency: state.displayCurrency,
    );
    final amtCtrl = TextEditingController();
    String? sourceCardId =
        state.cards.isNotEmpty ? state.cards.first.id : null;
    bool deductFromWallet = true;

    final quickAmounts = isIdr
        ? <(String, double)>[
            ('+50rb', 50000),
            ('+100rb', 100000),
            ('+500rb', 500000),
            if (remDisplay > 0) (isId ? 'Lengkapi Sisa' : 'Fill Remaining', remDisplay),
          ]
        : <(String, double)>[
            ('+$sym 25', 25),
            ('+$sym 50', 50),
            ('+$sym 100', 100),
            if (remDisplay > 0) (isId ? 'Lengkapi Sisa' : 'Fill Remaining', remDisplay),
          ];

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final p = AstralithPalette.of(ctx);
          return SafeArea(
            top: false,
            child: Container(
              decoration: BoxDecoration(
                color: p.surface,
                borderRadius: const BorderRadius.vertical(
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
                          color: p.borderStrong,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      '${isId ? 'Tambah Tabungan' : 'Top Up Goal'}: ${goal.title}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: p.ink,
                        fontSize: 17.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 12),
                    _darkField(
                      ctx,
                      amtCtrl,
                      '${isId ? 'Nominal' : 'Amount'} ($sym)',
                      isNumeric: true,
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: quickAmounts.map((q) {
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
                              color: goal.colorTheme.primary.withOpacity(0.14),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color:
                                    goal.colorTheme.primary.withOpacity(0.32),
                              ),
                            ),
                            child: Text(
                              q.$1,
                              style: TextStyle(
                                color: goal.colorTheme.primary,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 10),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        isId
                            ? 'Potong dari saldo dompet'
                            : 'Deduct from wallet card',
                        style: TextStyle(
                          color: p.ink,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      value: deductFromWallet,
                      activeColor: AstralithColors.vibrantGreen,
                      onChanged: (v) =>
                          setModalState(() => deductFromWallet = v),
                    ),
                    if (deductFromWallet && state.cards.isNotEmpty) ...[
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        decoration: BoxDecoration(
                          color: p.surfaceElevated,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: p.border),
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<String>(
                            isExpanded: true,
                            value: sourceCardId,
                            dropdownColor: p.surface,
                            style: TextStyle(
                              color: p.ink,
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
                            onChanged: (v) =>
                                setModalState(() => sourceCardId = v),
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    ElevatedButton(
                      onPressed: () async {
                        final amt = ThousandsSeparatorInputFormatter.parse(
                              amtCtrl.text,
                            ) ??
                            0;
                        if (amt <= 0) {
                          AstralithHaptics.error();
                          return;
                        }
                        final ok = await ref
                            .read(astralithProvider.notifier)
                            .contributeToSavingsGoal(
                              goal: goal,
                              amountDisplayCurrency: amt,
                              sourceCardId:
                                  deductFromWallet ? sourceCardId : null,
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
                        if (amt + 0.001 >= remDisplay && remDisplay > 0 && mounted) {
                          setState(() => _celebrateTrigger++);
                        }
                        if (ctx.mounted) Navigator.of(ctx).pop();
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: goal.colorTheme.primary,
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
        },
      ),
    );
    amtCtrl.dispose();
  }

  Widget _darkField(
    BuildContext context,
    TextEditingController ctrl,
    String label, {
    bool isNumeric = false,
  }) {
    final p = AstralithPalette.of(context);
    return TextField(
      controller: ctrl,
      keyboardType: isNumeric
          ? const TextInputType.numberWithOptions(decimal: true)
          : TextInputType.text,
      inputFormatters:
          isNumeric ? const [ThousandsSeparatorInputFormatter()] : null,
      style: TextStyle(
        color: p.ink,
        fontSize: 14.5,
        fontWeight: FontWeight.w600,
      ),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: TextStyle(
          color: p.inkSecondary,
          fontSize: 13,
        ),
        filled: true,
        fillColor: p.surfaceElevated,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: p.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: p.border),
        ),
      ),
    );
  }
}

class _SavingsHeroCard extends StatelessWidget {
  const _SavingsHeroCard({
    required this.isId,
    required this.compact,
    required this.savedDisplay,
    required this.targetDisplay,
    required this.currency,
    required this.languageCode,
    required this.overallProgress,
    required this.activeCount,
    required this.completedCount,
  });

  final bool isId;
  final bool compact;
  final double savedDisplay;
  final double targetDisplay;
  final String currency;
  final String languageCode;
  final double overallProgress;
  final int activeCount;
  final int completedCount;

  @override
  Widget build(BuildContext context) {
    final p = AstralithPalette.of(context);
    final ringSize = compact ? 66.0 : 80.0;
    final pct = (overallProgress * 100).round();

    return Container(
      padding: EdgeInsets.all(compact ? 16 : 20),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: p.border),
        boxShadow: p.cardShadow,
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    AstralithIcon(
                      AwesomeIcon.piggyBank,
                      size: 14,
                      color: p.positiveGreen,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        isId
                            ? 'Total Tabungan Terkumpul'
                            : 'Total Saved Across Goals',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: p.inkSecondary,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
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
                    amount: savedDisplay,
                    currency: currency,
                    languageCode: languageCode,
                    compact: true,
                    fontSize: compact ? 25 : 29,
                    fontWeight: FontWeight.w800,
                    color: p.ink,
                    decimalColor: p.inkSecondary,
                  ),
                ),
                if (targetDisplay > 0) ...[
                  const SizedBox(height: 3),
                  Text(
                    '${isId ? 'dari total target' : 'of total target'} ${CurrencyFormatter.formatInline(targetDisplay, currency: currency, languageCode: languageCode, compact: true)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: p.inkSecondary,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    _MiniStatTag(
                      text: isId ? '$activeCount berjalan' : '$activeCount active',
                      color: AstralithColors.solarYellowDeep,
                    ),
                    _MiniStatTag(
                      text: isId
                          ? '$completedCount tercapai'
                          : '$completedCount done',
                      color: p.positiveGreen,
                    ),
                  ],
                ),
              ],
            ),
          ),
          SizedBox(width: compact ? 10 : 14),
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: overallProgress),
            duration: const Duration(milliseconds: 520),
            curve: Curves.easeOutCubic,
            builder: (context, val, _) {
              return SizedBox(
                width: ringSize,
                height: ringSize,
                child: CustomPaint(
                  painter: _RadialProgressPainter(
                    progress: val,
                    trackColor: p.surfaceElevated,
                    startColor: p.positiveGreen,
                    endColor: AstralithColors.mintEmerald,
                    strokeWidth: compact ? 6.5 : 7.5,
                  ),
                  child: Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Padding(
                        padding: const EdgeInsets.all(10),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              '$pct%',
                              style: AstralithTheme.numericStyle(
                                fontSize: compact ? 15 : 17,
                                fontWeight: FontWeight.w800,
                                color: p.ink,
                              ),
                            ),
                            Text(
                              isId ? 'terkumpul' : 'funded',
                              style: TextStyle(
                                color: p.inkSecondary,
                                fontSize: 9.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _RadialProgressPainter extends CustomPainter {
  const _RadialProgressPainter({
    required this.progress,
    required this.trackColor,
    required this.startColor,
    required this.endColor,
    required this.strokeWidth,
  });

  final double progress;
  final Color trackColor;
  final Color startColor;
  final Color endColor;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) - strokeWidth) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    canvas.drawCircle(center, radius, trackPaint);

    if (progress > 0.001) {
      final sweep = (progress.clamp(0.0, 1.0)) * math.pi * 2;
      final fgPaint = Paint()
        ..shader = SweepGradient(
          startAngle: -math.pi / 2,
          endAngle: -math.pi / 2 + math.pi * 2,
          colors: [startColor, endColor, startColor],
        ).createShader(rect)
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = strokeWidth;
      canvas.drawArc(rect, -math.pi / 2, sweep, false, fgPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _RadialProgressPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.strokeWidth != strokeWidth;
}

class _MiniStatTag extends StatelessWidget {
  const _MiniStatTag({required this.text, required this.color});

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

class _FilterChipPill extends StatelessWidget {
  const _FilterChipPill({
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
    final p = AstralithPalette.of(context);
    final isNeutral = accent == AstralithColors.pureWhite;
    final activeBg = isNeutral ? p.pillActiveBg : accent.withOpacity(0.18);
    final activeFg = isNeutral ? p.pillActiveInk : accent;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
        decoration: BoxDecoration(
          color: active ? activeBg : p.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: active
                ? (isNeutral ? Colors.transparent : accent.withOpacity(0.55))
                : p.border,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: active ? activeFg : p.inkSecondary,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class _EmptyGoalsStarter extends StatelessWidget {
  const _EmptyGoalsStarter({
    required this.isId,
    required this.compact,
    required this.onPickTemplate,
    required this.onCreateCustom,
  });

  final bool isId;
  final bool compact;
  final void Function(String title, String iconId, CardColorTheme theme)
      onPickTemplate;
  final VoidCallback onCreateCustom;

  @override
  Widget build(BuildContext context) {
    final p = AstralithPalette.of(context);
    final templates = [
      (
        title: 'Self-Reward',
        sub: isId
            ? 'Konser, hobi, atau wishlist'
            : 'Concerts, hobbies, wishlist',
        iconId: 'bag',
        icon: AwesomeIcon.bag,
        theme: CardColorTheme.green,
      ),
      (
        title: isId ? 'Gadget Baru' : 'New Gear',
        sub: isId ? 'Laptop atau smartphone' : 'Laptop or phone',
        iconId: 'devices',
        icon: AwesomeIcon.devices,
        theme: CardColorTheme.blue,
      ),
      (
        title: isId ? 'Liburan Impian' : 'Dream Trip',
        sub: isId ? 'Tiket & akomodasi' : 'Flights & stay',
        iconId: 'airplane',
        icon: AwesomeIcon.airplane,
        theme: CardColorTheme.yellow,
      ),
      (
        title: isId ? 'Kendaraan' : 'Vehicle',
        sub: isId ? 'DP motor atau mobil' : 'Down payment',
        iconId: 'car',
        icon: AwesomeIcon.car,
        theme: CardColorTheme.purple,
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Text(
            isId
                ? 'Mulai cepat dari inspirasi kantong'
                : 'Quick start from goal templates',
            style: TextStyle(
              color: p.ink,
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
                onTap: () => onPickTemplate(t.title, t.iconId, t.theme),
                child: Container(
                  padding: EdgeInsets.all(compact ? 12 : 14),
                  decoration: BoxDecoration(
                    color: p.surface,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(
                      color: p.isDark
                          ? t.theme.primary.withOpacity(0.28)
                          : p.border,
                    ),
                    boxShadow: p.cardShadow,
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
                              color: t.theme.primary.withOpacity(0.18),
                              borderRadius: BorderRadius.circular(11),
                            ),
                            alignment: Alignment.center,
                            child: AstralithIcon(
                              t.icon,
                              size: 18,
                              color: t.theme.primary,
                            ),
                          ),
                          const Spacer(),
                          AstralithIcon(
                            AwesomeIcon.addCircle,
                            size: 16,
                            color: t.theme.primary.withOpacity(0.85),
                          ),
                        ],
                      ),
                      const Spacer(),
                      Text(
                        t.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: p.ink,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        t.sub,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: p.inkSecondary,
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
            foregroundColor: p.ink,
            side: BorderSide(color: p.borderStrong),
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
            ),
          ),
          child: Text(
            isId ? '+ Buat Target Kustom Sendiri' : '+ Create Custom Goal',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
  }
}

class _GoalCard extends StatelessWidget {
  const _GoalCard({
    required this.goal,
    required this.icon,
    required this.state,
    required this.compact,
    required this.onTopUp,
    required this.onDelete,
  });

  final SavingsGoal goal;
  final AwesomeIcon icon;
  final AstralithState state;
  final bool compact;
  final VoidCallback onTopUp;
  final VoidCallback onDelete;

  String? _deadlineLabel(bool isId) {
    final d = goal.deadline;
    if (d == null) return null;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final target = DateTime(d.year, d.month, d.day);
    final diff = target.difference(today).inDays;
    final formatted = DateFormat('dd MMM yyyy').format(d);
    if (goal.isCompleted) return formatted;
    if (diff < 0) return isId ? 'Lewat · $formatted' : 'Past due · $formatted';
    if (diff == 0) return isId ? 'Hari ini' : 'Today';
    if (diff <= 30) {
      return isId ? '$diff hari lagi' : '$diff days left';
    }
    return formatted;
  }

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
    final remDisplay = CurrencyFormatter.convert(
      amount: goal.remainingAmount,
      fromCurrency: goal.currency,
      toCurrency: state.displayCurrency,
    );
    final pct = (goal.progress * 100).round();
    final accent = goal.isCompleted
        ? AstralithColors.vibrantGreen
        : goal.colorTheme.primary;
    final accentSecondary = goal.isCompleted
        ? AstralithColors.mintEmerald
        : goal.colorTheme.secondary;
    final deadlineText = _deadlineLabel(isId);

    final p = AstralithPalette.of(context);
    return Container(
      padding: EdgeInsets.all(compact ? 14 : 18),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: p.isDark
              ? accent.withOpacity(goal.isCompleted ? 0.42 : 0.28)
              : p.border,
        ),
        boxShadow: p.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: compact ? 38 : 42,
                height: compact ? 38 : 42,
                decoration: BoxDecoration(
                  color: accent.withOpacity(0.16),
                  borderRadius: BorderRadius.circular(14),
                ),
                alignment: Alignment.center,
                child: AstralithIcon(
                  goal.isCompleted ? AwesomeIcon.tickCircle : icon,
                  size: compact ? 19 : 21,
                  color: accent,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      goal.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: p.ink,
                        fontSize: compact ? 15 : 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if (deadlineText != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        deadlineText,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: p.inkSecondary,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: accent.withOpacity(0.16),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '$pct%',
                  style: AstralithTheme.numericStyle(
                    color: accent,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          // Animated Gradient Progress Bar
          LayoutBuilder(
            builder: (context, constraints) {
              final fillW =
                  (constraints.maxWidth * goal.progress.clamp(0.0, 1.0))
                      .clamp(0.0, constraints.maxWidth);
              return Container(
                height: 9,
                width: double.infinity,
                decoration: BoxDecoration(
                  color: p.surfaceElevated,
                  borderRadius: BorderRadius.circular(8),
                ),
                alignment: Alignment.centerLeft,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 360),
                  curve: Curves.easeOutCubic,
                  width: fillW,
                  height: 9,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [accent, accentSecondary],
                    ),
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 11),
          // Responsive Saved / Target Metric Row
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isId ? 'Terkumpul' : 'Saved',
                      style: TextStyle(
                        color: p.inkSecondary,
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
                          savedDisplay,
                          currency: state.displayCurrency,
                          languageCode: state.user.languageCode,
                          compact: true,
                        ),
                        maxLines: 1,
                        style: AstralithTheme.numericStyle(
                          color: p.ink,
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      goal.isCompleted
                          ? (isId ? 'Status' : 'Status')
                          : (isId ? 'Target' : 'Target'),
                      style: TextStyle(
                        color: p.inkSecondary,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: Text(
                        CurrencyFormatter.formatInline(
                          targetDisplay,
                          currency: state.displayCurrency,
                          languageCode: state.user.languageCode,
                          compact: true,
                        ),
                        maxLines: 1,
                        style: AstralithTheme.numericStyle(
                          color: p.inkSecondary,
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
          const SizedBox(height: 8),
          // Remaining / Completed Status Strip
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 10,
              vertical: 6,
            ),
            decoration: BoxDecoration(
              color: p.surfaceElevated,
              borderRadius: BorderRadius.circular(11),
            ),
            child: Row(
              children: [
                AstralithIcon(
                  goal.isCompleted
                      ? AwesomeIcon.tickCircle
                      : AwesomeIcon.walletAdd,
                  size: 14,
                  color: goal.isCompleted ? p.positiveGreen : p.inkSecondary,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    goal.isCompleted
                        ? (isId
                            ? 'Selamat! Target tabungan sudah tercapai.'
                            : 'Goal reached! Ready whenever you are.')
                        : '${isId ? 'Kurang' : 'Remaining'} ${CurrencyFormatter.formatInline(remDisplay, currency: state.displayCurrency, languageCode: state.user.languageCode, compact: true)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: goal.isCompleted ? p.positiveGreen : p.inkSecondary,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          // Action Row
          Row(
            children: [
              Expanded(
                child: ElevatedButton(
                  onPressed: onTopUp,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: p.pillActiveBg,
                    foregroundColor: p.pillActiveInk,
                    elevation: 0,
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
                        AstralithIcon(
                          AwesomeIcon.addCircle,
                          size: 16,
                          color: p.pillActiveInk,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          isId ? 'Tambah Tabungan' : 'Top Up Goal',
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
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
    );
  }
}
