import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../core/theme/astralith_colors.dart';
import '../../core/theme/astralith_theme.dart';
import '../../core/utils/currency_formatter.dart';
import '../../core/utils/haptics.dart';
import '../../core/widgets/ambient_aurora_backdrop.dart';
import '../../core/widgets/astralith_money_text.dart';
import '../../core/widgets/merchant_avatar.dart';
import '../../core/widgets/spring_pressable.dart';
import '../../core/widgets/staggered_slide_fade.dart';
import '../../data/models/transaction_record.dart';
import '../../data/models/wallet_card.dart';
import '../../state/astralith_providers.dart';

/// Cards / Wallets Screen with Ambient Glow Vertical Stack (PRD Section 5.2)
class CardsScreen extends ConsumerWidget {
  const CardsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(astralithProvider).valueOrNull;
    if (state == null) {
      return const Center(
        child: CircularProgressIndicator(color: AstralithColors.solarYellow),
      );
    }

    final s = state.strings;

    return Stack(
      children: [
        const Positioned.fill(
          child: AmbientAuroraBackdrop(
            primaryGlow: AstralithColors.skyCyan,
            secondaryGlow: AstralithColors.solarYellow,
            intensity: 0.12,
          ),
        ),
        SafeArea(
          bottom: false,
          child: Column(
            children: [
              // Header: "Cards" (left) + white pill "Order a card" / "+ Add Wallet" (right)
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 12, 20, 14),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      s.cards,
                      style: const TextStyle(
                        color: AstralithColors.pureWhite,
                        fontSize: 30,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.6,
                      ),
                    ),
                    SpringPressable(
                      enableHaptic: true,
                      onTap: () => _showAddCardSheet(context, ref),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: AstralithColors.pureWhite,
                          borderRadius: BorderRadius.circular(24),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.white.withOpacity(0.16),
                              blurRadius: 14,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Text(
                          s.addWallet,
                          style: const TextStyle(
                            color: AstralithColors.obsidianBg,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // Vertical Glowing Card Stack
              Expanded(
                child: ListView.separated(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 120),
                  itemCount: state.cards.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 22),
                  itemBuilder: (context, index) {
                    final card = state.cards[index];
                    final spentUsd = state.monthlySpendingForCard(card);
                    return StaggeredSlideFade(
                      index: index,
                      child: _GlowingWalletCardTile(
                        card: card,
                        displayCurrency: state.displayCurrency,
                        monthlySpentInCardCurrency: spentUsd,
                        frozenBadgeText: s.frozenBadge,
                        onFreeze: () {
                          AstralithHaptics.medium();
                          ref
                              .read(astralithProvider.notifier)
                              .toggleCardFreeze(card.id);
                        },
                        onDetails: () {
                          AstralithHaptics.light();
                          _showCardDetailsSheet(context, state, card);
                        },
                        onSettings: () {
                          AstralithHaptics.light();
                          _showCardSettingsSheet(context, ref, card, state);
                        },
                        onToggleActive: (_) {
                          AstralithHaptics.light();
                          ref
                              .read(astralithProvider.notifier)
                              .toggleCardActive(card.id);
                        },
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  void _showAddCardSheet(BuildContext context, WidgetRef ref) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const _AddCardSheet(),
    );
  }

  void _showCardSettingsSheet(
    BuildContext context,
    WidgetRef ref,
    WalletCard card,
    AstralithState state,
  ) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _EditCardSheet(card: card, canDelete: state.cards.length > 1),
    );
  }

  void _showCardDetailsSheet(
    BuildContext context,
    AstralithState state,
    WalletCard card,
  ) {
    final cardTxs =
        state.transactions.where((t) => t.cardId == card.id).toList();
    final displayBalance = CurrencyFormatter.convert(
      amount: card.balance,
      fromCurrency: card.currency,
      toCurrency: state.displayCurrency,
    );
    final spentDisplay = CurrencyFormatter.convert(
      amount: state.monthlySpendingForCard(card),
      fromCurrency: card.currency,
      toCurrency: state.displayCurrency,
    );

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AstralithColors.pureWhite,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AstralithTheme.sheetRadius),
        ),
      ),
      builder: (_) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.62,
        maxChildSize: 0.9,
        minChildSize: 0.45,
        builder: (_, controller) => Padding(
          padding: const EdgeInsets.fromLTRB(22, 14, 22, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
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
              const SizedBox(height: 18),
              Row(
                children: [
                  Container(
                    width: 14,
                    height: 14,
                    decoration: BoxDecoration(
                      color: card.colorTheme.primary,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      card.label,
                      style: const TextStyle(
                        color: AstralithColors.expenseInk,
                        fontSize: 21,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  Text(
                    '•••• ${card.lastFour}',
                    style: AstralithTheme.numericStyle(
                      fontSize: 14,
                      color: AstralithColors.secondaryGray,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              AstralithMoneyText(
                amount: displayBalance,
                currency: state.displayCurrency,
                fontSize: 34,
                color: AstralithColors.expenseInk,
                decimalColor: AstralithColors.secondaryGray,
              ),
              const SizedBox(height: 8),
              Text(
                '${state.strings.spending}: ${CurrencyFormatter.formatInline(spentDisplay, currency: state.displayCurrency)}',
                style: const TextStyle(
                  color: AstralithColors.secondaryGray,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 18),
              const Divider(color: AstralithColors.sheetDivider),
              const SizedBox(height: 8),
              Expanded(
                child: cardTxs.isEmpty
                    ? Center(
                        child: Text(
                          state.strings.noTransactions,
                          style: const TextStyle(
                            color: AstralithColors.secondaryGray,
                          ),
                        ),
                      )
                    : ListView.separated(
                        controller: controller,
                        itemCount: cardTxs.length,
                        separatorBuilder: (_, __) => const Divider(
                          height: 1,
                          indent: 56,
                          color: AstralithColors.sheetDivider,
                        ),
                        itemBuilder: (_, idx) {
                          final tx = cardTxs[idx];
                          final isIncome = tx.type == TransactionType.income;
                          final amt = CurrencyFormatter.convert(
                            amount: tx.amount,
                            fromCurrency: tx.currency,
                            toCurrency: state.displayCurrency,
                          );
                          return ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: MerchantAvatar(
                              name: tx.merchantName,
                              category: tx.category,
                              dotColor: card.colorTheme.primary,
                              size: 42,
                            ),
                            title: Text(
                              tx.merchantName,
                              style: const TextStyle(
                                color: AstralithColors.expenseInk,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            subtitle: Text(
                              DateFormat('dd MMM, HH:mm').format(tx.createdAt),
                              style: const TextStyle(
                                color: AstralithColors.secondaryGray,
                                fontSize: 12,
                              ),
                            ),
                            trailing: Text(
                              CurrencyFormatter.formatTransactionRow(
                                amt,
                                currency: state.displayCurrency,
                                isIncome: isIncome,
                              ),
                              style: AstralithTheme.numericStyle(
                                fontSize: 15,
                                color: isIncome
                                    ? AstralithColors.vibrantGreen
                                    : AstralithColors.expenseInk,
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GlowingWalletCardTile extends StatelessWidget {
  const _GlowingWalletCardTile({
    required this.card,
    required this.displayCurrency,
    required this.monthlySpentInCardCurrency,
    required this.frozenBadgeText,
    required this.onFreeze,
    required this.onDetails,
    required this.onSettings,
    required this.onToggleActive,
  });

  final WalletCard card;
  final String displayCurrency;
  final double monthlySpentInCardCurrency;
  final String frozenBadgeText;
  final VoidCallback onFreeze;
  final VoidCallback onDetails;
  final VoidCallback onSettings;
  final ValueChanged<bool> onToggleActive;

  @override
  Widget build(BuildContext context) {
    final displayBalance = CurrencyFormatter.convert(
      amount: card.balance,
      fromCurrency: card.currency,
      toCurrency: displayCurrency,
    );
    final fg = card.colorTheme.onCard;
    final budgetRatio =
        (card.monthlyLimit != null && card.monthlyLimit! > 0)
            ? (monthlySpentInCardCurrency / card.monthlyLimit!).clamp(0.0, 1.0)
            : null;

    return AnimatedOpacity(
      duration: const Duration(milliseconds: 240),
      opacity: card.isActive ? 1.0 : 0.52,
      child: Container(
        height: 204,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(28),
          boxShadow: [
            BoxShadow(
              color: card.isFrozen
                  ? AstralithColors.frozenOverlay.withOpacity(0.35)
                  : card.colorTheme.glow,
              blurRadius: 34,
              spreadRadius: -4,
              offset: const Offset(0, 12),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(28),
          child: CustomPaint(
            painter: _CardAmbientGlowPainter(
              primary: card.colorTheme.primary,
              secondary: card.colorTheme.secondary,
              isFrozen: card.isFrozen,
            ),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Top row: Card Label + Last Four
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Text(
                            card.label,
                            style: TextStyle(
                              color: fg,
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          if (card.isFrozen) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.black.withOpacity(0.22),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.ac_unit_rounded,
                                    size: 11,
                                    color: fg,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    frozenBadgeText,
                                    style: TextStyle(
                                      color: fg,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 0.6,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                      Text(
                        '•••• ${card.lastFour}',
                        style: AstralithTheme.numericStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: fg.withOpacity(0.8),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 14),

                  // Balance inside Card
                  AstralithMoneyText(
                    amount: displayBalance,
                    currency: displayCurrency,
                    fontSize: 30,
                    color: fg,
                    decimalColor: fg.withOpacity(0.6),
                  ),

                  if (budgetRatio != null) ...[
                    const SizedBox(height: 10),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: budgetRatio,
                        minHeight: 4,
                        backgroundColor: fg.withOpacity(0.16),
                        valueColor: AlwaysStoppedAnimation<Color>(
                          budgetRatio >= 1.0
                              ? AstralithColors.errorRed
                              : fg.withOpacity(0.75),
                        ),
                      ),
                    ),
                  ],

                  const Spacer(),

                  // Bottom Row: 3 circular quick actions (Freeze, Details, Settings) + Toggle Switch
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          _CardActionCircle(
                            icon: Icons.ac_unit_rounded,
                            foreground: fg,
                            active: card.isFrozen,
                            onTap: onFreeze,
                          ),
                          const SizedBox(width: 10),
                          _CardActionCircle(
                            icon: Icons.credit_card_rounded,
                            foreground: fg,
                            active: false,
                            onTap: onDetails,
                          ),
                          const SizedBox(width: 10),
                          _CardActionCircle(
                            icon: Icons.settings_rounded,
                            foreground: fg,
                            active: false,
                            onTap: onSettings,
                          ),
                        ],
                      ),
                      Transform.scale(
                        scale: 0.9,
                        child: Switch(
                          value: card.isActive,
                          onChanged: onToggleActive,
                          activeColor: AstralithColors.pureWhite,
                          activeTrackColor: Colors.black.withOpacity(0.35),
                          inactiveThumbColor: Colors.white70,
                          inactiveTrackColor: Colors.black.withOpacity(0.18),
                          trackOutlineColor:
                              WidgetStateProperty.all(Colors.transparent),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CardActionCircle extends StatelessWidget {
  const _CardActionCircle({
    required this.icon,
    required this.foreground,
    required this.active,
    required this.onTap,
  });

  final IconData icon;
  final Color foreground;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SpringPressable(
      pressedScale: 0.88,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: active ? foreground : foreground.withOpacity(0.14),
          shape: BoxShape.circle,
        ),
        child: Icon(
          icon,
          size: 19,
          color: active ? AstralithColors.pureWhite : foreground,
        ),
      ),
    );
  }
}

/// CustomPainter for glossy specular highlights and ambient glow (PRD 5.2 & 8.3)
class _CardAmbientGlowPainter extends CustomPainter {
  const _CardAmbientGlowPainter({
    required this.primary,
    required this.secondary,
    required this.isFrozen,
  });

  final Color primary;
  final Color secondary;
  final bool isFrozen;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final basePaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: isFrozen
            ? [const Color(0xFFA8D5EA), const Color(0xFF7FAAC2)]
            : [primary, secondary],
      ).createShader(rect);
    canvas.drawRect(rect, basePaint);

    // Soft top-right radial sheen
    final glowPaint = Paint()
      ..shader = RadialGradient(
        center: const Alignment(0.75, -0.75),
        radius: 0.95,
        colors: [
          Colors.white.withOpacity(0.36),
          Colors.white.withOpacity(0.0),
        ],
      ).createShader(rect);
    canvas.drawRect(rect, glowPaint);

    // Subtle geometric arc
    final arcPaint = Paint()
      ..color = Colors.white.withOpacity(0.12)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    canvas.drawCircle(
      Offset(size.width * 0.88, size.height * 0.2),
      size.height * 0.58,
      arcPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _CardAmbientGlowPainter oldDelegate) {
    return oldDelegate.primary != primary ||
        oldDelegate.secondary != secondary ||
        oldDelegate.isFrozen != isFrozen;
  }
}

class _AddCardSheet extends ConsumerStatefulWidget {
  const _AddCardSheet();

  @override
  ConsumerState<_AddCardSheet> createState() => _AddCardSheetState();
}

class _AddCardSheetState extends ConsumerState<_AddCardSheet> {
  final _labelCtrl = TextEditingController();
  final _balanceCtrl = TextEditingController(text: '500');
  final _limitCtrl = TextEditingController(text: '400');
  late final TextEditingController _lastFourCtrl;
  CardColorTheme _theme = CardColorTheme.purple;

  @override
  void initState() {
    super.initState();
    final rng = Random();
    _lastFourCtrl = TextEditingController(
      text: (1000 + rng.nextInt(8999)).toString(),
    );
  }

  @override
  void dispose() {
    _labelCtrl.dispose();
    _balanceCtrl.dispose();
    _limitCtrl.dispose();
    _lastFourCtrl.dispose();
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
              s.addWallet,
              style: const TextStyle(
                color: AstralithColors.expenseInk,
                fontSize: 20,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 16),
            _SheetTextField(controller: _labelCtrl, label: s.cardLabel, hint: 'Travel Vault'),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _SheetTextField(
                    controller: _balanceCtrl,
                    label: '${s.initialBalance} (${state.displayCurrency})',
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _SheetTextField(
                    controller: _lastFourCtrl,
                    label: s.lastFourDigits,
                    keyboardType: TextInputType.number,
                    maxLength: 4,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _SheetTextField(
              controller: _limitCtrl,
              label: '${s.monthlyBudget} (${state.displayCurrency})',
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
            ),
            const SizedBox(height: 16),
            Text(
              s.selectColor,
              style: const TextStyle(
                color: AstralithColors.secondaryGray,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: CardColorTheme.values.map((theme) {
                final selected = _theme == theme;
                return GestureDetector(
                  onTap: () {
                    AstralithHaptics.light();
                    setState(() => _theme = theme);
                  },
                  child: Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      color: theme.primary,
                      shape: BoxShape.circle,
                      border: selected
                          ? Border.all(
                              color: AstralithColors.expenseInk,
                              width: 3,
                            )
                          : null,
                    ),
                    child: selected
                        ? Icon(Icons.check_rounded, color: theme.onCard, size: 22)
                        : null,
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 22),
            ElevatedButton(
              onPressed: () async {
                final label = _labelCtrl.text.trim();
                if (label.isEmpty) {
                  AstralithHaptics.error();
                  return;
                }
                final bal = double.tryParse(_balanceCtrl.text.replaceAll(',', '')) ?? 0;
                final lim = double.tryParse(_limitCtrl.text.replaceAll(',', ''));
                AstralithHaptics.medium();
                await ref.read(astralithProvider.notifier).addCard(
                      label: label,
                      lastFour: _lastFourCtrl.text.trim().isEmpty
                          ? '1234'
                          : _lastFourCtrl.text.trim(),
                      colorTheme: _theme,
                      initialBalanceDisplayCurrency: bal,
                      monthlyLimitDisplayCurrency: lim,
                    );
                if (context.mounted) Navigator.of(context).pop();
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AstralithColors.expenseInk,
                foregroundColor: AstralithColors.pureWhite,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
              ),
              child: Text(
                s.createWallet,
                style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EditCardSheet extends ConsumerStatefulWidget {
  const _EditCardSheet({
    required this.card,
    required this.canDelete,
  });

  final WalletCard card;
  final bool canDelete;

  @override
  ConsumerState<_EditCardSheet> createState() => _EditCardSheetState();
}

class _EditCardSheetState extends ConsumerState<_EditCardSheet> {
  late TextEditingController _labelCtrl;
  late TextEditingController _limitCtrl;
  late CardColorTheme _theme;

  @override
  void initState() {
    super.initState();
    final state = ref.read(astralithProvider).valueOrNull;
    final displayCurrency = state?.displayCurrency ?? 'USD';
    _labelCtrl = TextEditingController(text: widget.card.label);
    final limitDisplay = widget.card.monthlyLimit != null
        ? CurrencyFormatter.convert(
            amount: widget.card.monthlyLimit!,
            fromCurrency: widget.card.currency,
            toCurrency: displayCurrency,
          )
        : null;
    _limitCtrl = TextEditingController(
      text: limitDisplay != null
          ? (displayCurrency == 'IDR'
              ? limitDisplay.round().toString()
              : limitDisplay.toStringAsFixed(0))
          : '',
    );
    _theme = widget.card.colorTheme;
  }

  @override
  void dispose() {
    _labelCtrl.dispose();
    _limitCtrl.dispose();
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
              '${s.settings} · •••• ${widget.card.lastFour}',
              style: const TextStyle(
                color: AstralithColors.expenseInk,
                fontSize: 19,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 16),
            _SheetTextField(controller: _labelCtrl, label: s.cardLabel),
            const SizedBox(height: 12),
            _SheetTextField(
              controller: _limitCtrl,
              label: '${s.monthlyBudget} (${state.displayCurrency})',
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
            ),
            const SizedBox(height: 16),
            Text(
              s.selectColor,
              style: const TextStyle(
                color: AstralithColors.secondaryGray,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: CardColorTheme.values.map((theme) {
                final selected = _theme == theme;
                return GestureDetector(
                  onTap: () {
                    AstralithHaptics.light();
                    setState(() => _theme = theme);
                  },
                  child: Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      color: theme.primary,
                      shape: BoxShape.circle,
                      border: selected
                          ? Border.all(
                              color: AstralithColors.expenseInk,
                              width: 3,
                            )
                          : null,
                    ),
                    child: selected
                        ? Icon(Icons.check_rounded, color: theme.onCard, size: 22)
                        : null,
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 22),
            ElevatedButton(
              onPressed: () async {
                final limit = double.tryParse(_limitCtrl.text.replaceAll(',', ''));
                AstralithHaptics.medium();
                await ref.read(astralithProvider.notifier).updateCardSettings(
                      cardId: widget.card.id,
                      label: _labelCtrl.text.trim().isEmpty
                          ? widget.card.label
                          : _labelCtrl.text.trim(),
                      colorTheme: _theme,
                      monthlyLimitDisplayCurrency: limit,
                    );
                if (context.mounted) Navigator.of(context).pop();
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AstralithColors.expenseInk,
                foregroundColor: AstralithColors.pureWhite,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
              ),
              child: Text(
                s.saveChanges,
                style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700),
              ),
            ),
            if (widget.canDelete) ...[
              const SizedBox(height: 10),
              TextButton(
                onPressed: () async {
                  AstralithHaptics.medium();
                  await ref
                      .read(astralithProvider.notifier)
                      .deleteCard(widget.card.id);
                  if (context.mounted) Navigator.of(context).pop();
                },
                child: Text(
                  s.deleteCard,
                  style: const TextStyle(
                    color: AstralithColors.errorRed,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _SheetTextField extends StatelessWidget {
  const _SheetTextField({
    required this.controller,
    required this.label,
    this.hint,
    this.keyboardType,
    this.maxLength,
  });

  final TextEditingController controller;
  final String label;
  final String? hint;
  final TextInputType? keyboardType;
  final int? maxLength;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      keyboardType: keyboardType,
      maxLength: maxLength,
      style: const TextStyle(
        color: AstralithColors.expenseInk,
        fontSize: 15,
        fontWeight: FontWeight.w600,
      ),
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        counterText: '',
        labelStyle: const TextStyle(color: AstralithColors.secondaryGray),
        filled: true,
        fillColor: AstralithColors.softGrayPill,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }
}
