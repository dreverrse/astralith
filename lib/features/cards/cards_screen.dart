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
import '../../data/models/transaction_record.dart';
import '../../data/models/wallet_card.dart';
import '../../state/astralith_providers.dart';

/// Cards / Wallets Screen with Luxury Holographic Metal Cards (PRD Section 5.2, v1.3.0)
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
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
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
                        Text(
                          '${state.cards.where((c) => c.isActive).length}/${state.cards.length} active · ${CurrencyFormatter.formatInline(state.totalActiveBalance, currency: state.displayCurrency)}',
                          style: const TextStyle(
                            color: AstralithColors.mutedDarkText,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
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
                              color: Colors.white.withOpacity(0.14),
                              blurRadius: 12,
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

              // Vertical Luxury Holographic Card Stack (RepaintBoundary cached for 120 FPS)
              Expanded(
                child: ListView.separated(
                  padding: const EdgeInsets.fromLTRB(20, 6, 20, 120),
                  itemCount: state.cards.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 22),
                  itemBuilder: (context, index) {
                    final card = state.cards[index];
                    final spentUsd = state.monthlySpendingForCard(card);
                    return RepaintBoundary(
                      child: _LuxuryWalletCardTile(
                        card: card,
                        holderName: state.user.name.toUpperCase(),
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
      builder: (_) =>
          _EditCardSheet(card: card, canDelete: state.cards.length > 1),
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

/// Luxury Holographic Metal Bank Card with EMV Chip, Contactless NFC, Masked PAN,
/// Budget Strip, and Integrated Action Dock (v1.3.0)
class _LuxuryWalletCardTile extends StatelessWidget {
  const _LuxuryWalletCardTile({
    required this.card,
    required this.holderName,
    required this.displayCurrency,
    required this.monthlySpentInCardCurrency,
    required this.frozenBadgeText,
    required this.onFreeze,
    required this.onDetails,
    required this.onSettings,
    required this.onToggleActive,
  });

  final WalletCard card;
  final String holderName;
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
    final budgetPct =
        (card.monthlyLimit != null && card.monthlyLimit! > 0)
            ? ((monthlySpentInCardCurrency / card.monthlyLimit!) * 100).round()
            : null;

    return AnimatedOpacity(
      duration: const Duration(milliseconds: 220),
      opacity: card.isActive ? 1.0 : 0.50,
      child: SpringPressable(
        pressedScale: 0.985,
        onTap: onDetails,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(28),
            boxShadow: [
              BoxShadow(
                color: card.isFrozen
                    ? const Color(0x458EC5E0)
                    : card.colorTheme.primary.withOpacity(0.32),
                blurRadius: 22,
                spreadRadius: -4,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(28),
            child: CustomPaint(
              painter: _LuxuryCardSurfacePainter(
                primary: card.colorTheme.primary,
                secondary: card.colorTheme.secondary,
                isFrozen: card.isFrozen,
              ),
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(28),
                  border: Border.all(
                    color: Colors.white.withOpacity(0.30),
                    width: 1.1,
                  ),
                ),
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Row 1: Astralith Emblem + Label + Chip/Contactless/Status
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 26,
                              height: 26,
                              decoration: BoxDecoration(
                                color: fg.withOpacity(0.14),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Icon(
                                Icons.auto_awesome_rounded,
                                size: 15,
                                color: fg,
                              ),
                            ),
                            const SizedBox(width: 9),
                            Text(
                              card.label,
                              style: TextStyle(
                                color: fg,
                                fontSize: 15.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.2,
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
                                  color: Colors.black.withOpacity(0.24),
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
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: 0.7,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ],
                        ),
                        // Metallic EMV Chip + Contactless NFC Icon
                        Row(
                          children: [
                            Transform.rotate(
                              angle: pi / 2,
                              child: Icon(
                                Icons.wifi_rounded,
                                size: 17,
                                color: fg.withOpacity(0.65),
                              ),
                            ),
                            const SizedBox(width: 8),
                            SizedBox(
                              width: 34,
                              height: 24,
                              child: CustomPaint(
                                painter: _EmvChipPainter(
                                  isDarkTint: fg == Colors.white,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),

                    const SizedBox(height: 16),

                    // Row 2: Hero Card Balance
                    AstralithMoneyText(
                      amount: displayBalance,
                      currency: displayCurrency,
                      fontSize: 31,
                      color: fg,
                      decimalColor: fg.withOpacity(0.58),
                    ),

                    const SizedBox(height: 12),

                    // Row 3: Real-card Masked Number + Cardholder & Valid Thru
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '••••   ••••   ••••   ${card.lastFour}',
                              style: AstralithTheme.numericStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: fg.withOpacity(0.86),
                                letterSpacing: 1.0,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              holderName,
                              style: TextStyle(
                                color: fg.withOpacity(0.62),
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 1.3,
                              ),
                            ),
                          ],
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              'VALID THRU',
                              style: TextStyle(
                                color: fg.withOpacity(0.48),
                                fontSize: 8.5,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.9,
                              ),
                            ),
                            Text(
                              '08/29',
                              style: AstralithTheme.numericStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: fg.withOpacity(0.82),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),

                    if (budgetRatio != null) ...[
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(4),
                              child: LinearProgressIndicator(
                                value: budgetRatio,
                                minHeight: 4.5,
                                backgroundColor: fg.withOpacity(0.16),
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  budgetRatio >= 1.0
                                      ? AstralithColors.errorRed
                                      : fg.withOpacity(0.82),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Text(
                            '$budgetPct% limit',
                            style: AstralithTheme.numericStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: budgetRatio >= 1.0
                                  ? AstralithColors.errorRed
                                  : fg.withOpacity(0.72),
                            ),
                          ),
                        ],
                      ),
                    ],

                    const SizedBox(height: 14),

                    // Row 4: Integrated Glass Action Bar (Freeze, Details, Settings + Active Switch)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withOpacity(0.14),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: Colors.white.withOpacity(0.14),
                          width: 0.8,
                        ),
                      ),
                      child: Row(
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
                              const SizedBox(width: 8),
                              _CardActionCircle(
                                icon: Icons.credit_card_rounded,
                                foreground: fg,
                                active: false,
                                onTap: onDetails,
                              ),
                              const SizedBox(width: 8),
                              _CardActionCircle(
                                icon: Icons.settings_rounded,
                                foreground: fg,
                                active: false,
                                onTap: onSettings,
                              ),
                            ],
                          ),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                card.isActive ? 'ON' : 'OFF',
                                style: TextStyle(
                                  color: fg.withOpacity(0.75),
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.8,
                                ),
                              ),
                              const SizedBox(width: 4),
                              Transform.scale(
                                scale: 0.84,
                                child: Switch(
                                  value: card.isActive,
                                  onChanged: onToggleActive,
                                  activeColor: AstralithColors.pureWhite,
                                  activeTrackColor:
                                      Colors.black.withOpacity(0.38),
                                  inactiveThumbColor: Colors.white70,
                                  inactiveTrackColor:
                                      Colors.black.withOpacity(0.18),
                                  trackOutlineColor: WidgetStateProperty.all(
                                    Colors.transparent,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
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
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOutCubic,
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: active ? foreground : foreground.withOpacity(0.14),
          shape: BoxShape.circle,
        ),
        child: Icon(
          icon,
          size: 18,
          color: active ? AstralithColors.pureWhite : foreground,
        ),
      ),
    );
  }
}

/// Luxury Holographic Metal Surface Painter with Diagonal Light Sheen & Guilloché Contour Arcs
class _LuxuryCardSurfacePainter extends CustomPainter {
  const _LuxuryCardSurfacePainter({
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

    // 1. Deep multi-stop metallic gradient
    final baseColors = isFrozen
        ? const [Color(0xFFB5DDF0), Color(0xFF8BB7CE), Color(0xFF6B97B0)]
        : [
            Color.lerp(primary, Colors.white, 0.14)!,
            primary,
            secondary,
          ];
    final basePaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        stops: const [0.0, 0.45, 1.0],
        colors: baseColors,
      ).createShader(rect);
    canvas.drawRect(rect, basePaint);

    // 2. Iridescent top-right specular halo
    final haloPaint = Paint()
      ..shader = RadialGradient(
        center: const Alignment(0.85, -0.80),
        radius: 0.95,
        colors: [
          Colors.white.withOpacity(0.42),
          Colors.white.withOpacity(0.0),
        ],
      ).createShader(rect);
    canvas.drawRect(rect, haloPaint);

    // 3. Diagonal brushed glass sheen band
    final sheenPath = Path()
      ..moveTo(size.width * 0.25, 0)
      ..lineTo(size.width * 0.56, 0)
      ..lineTo(size.width * 0.26, size.height)
      ..lineTo(-size.width * 0.05, size.height)
      ..close();
    final sheenPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Colors.white.withOpacity(0.18),
          Colors.white.withOpacity(0.02),
        ],
      ).createShader(rect);
    canvas.drawPath(sheenPath, sheenPaint);

    // 4. Precision concentric guilloché contour arcs
    final arcPaint = Paint()
      ..color = Colors.white.withOpacity(0.14)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1;
    final origin = Offset(size.width * 0.92, size.height * 0.18);
    canvas.drawCircle(origin, size.height * 0.40, arcPaint);
    canvas.drawCircle(origin, size.height * 0.58, arcPaint);
    canvas.drawCircle(origin, size.height * 0.76, arcPaint);

    // 5. Frost crystalline diagonal shimmer when frozen
    if (isFrozen) {
      final frostPaint = Paint()
        ..color = Colors.white.withOpacity(0.22)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2;
      for (double x = -40; x < size.width + 40; x += 28) {
        canvas.drawLine(
          Offset(x, 0),
          Offset(x + 48, size.height),
          frostPaint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _LuxuryCardSurfacePainter oldDelegate) {
    return oldDelegate.primary != primary ||
        oldDelegate.secondary != secondary ||
        oldDelegate.isFrozen != isFrozen;
  }
}

/// Precision metallic EMV chip vector painter
class _EmvChipPainter extends CustomPainter {
  const _EmvChipPainter({required this.isDarkTint});

  final bool isDarkTint;

  @override
  void paint(Canvas canvas, Size size) {
    final rrect = RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(6),
    );
    final fill = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: isDarkTint
            ? const [Color(0xFFE7E2D5), Color(0xFFC5BDA8)]
            : const [Color(0xFFF5E6B8), Color(0xFFD4B56A)],
      ).createShader(Offset.zero & size);
    canvas.drawRRect(rrect, fill);

    final line = Paint()
      ..color = Colors.black.withOpacity(0.32)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.9;
    canvas.drawRRect(rrect, line);
    // Horizontal circuit lines
    canvas.drawLine(
      Offset(0, size.height * 0.34),
      Offset(size.width, size.height * 0.34),
      line,
    );
    canvas.drawLine(
      Offset(0, size.height * 0.66),
      Offset(size.width, size.height * 0.66),
      line,
    );
    // Vertical circuit dividers
    canvas.drawLine(
      Offset(size.width * 0.33, 0),
      Offset(size.width * 0.33, size.height),
      line,
    );
    canvas.drawLine(
      Offset(size.width * 0.67, 0),
      Offset(size.width * 0.67, size.height),
      line,
    );
  }

  @override
  bool shouldRepaint(covariant _EmvChipPainter oldDelegate) =>
      oldDelegate.isDarkTint != isDarkTint;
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
            _SheetTextField(
              controller: _labelCtrl,
              label: s.cardLabel,
              hint: 'Travel Vault',
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _SheetTextField(
                    controller: _balanceCtrl,
                    label: '${s.initialBalance} (${state.displayCurrency})',
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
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
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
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
                        ? Icon(Icons.check_rounded,
                            color: theme.onCard, size: 22)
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
                final bal =
                    double.tryParse(_balanceCtrl.text.replaceAll(',', '')) ?? 0;
                final lim =
                    double.tryParse(_limitCtrl.text.replaceAll(',', ''));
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
                style:
                    const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700),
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
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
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
                        ? Icon(Icons.check_rounded,
                            color: theme.onCard, size: 22)
                        : null,
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 22),
            ElevatedButton(
              onPressed: () async {
                final limit =
                    double.tryParse(_limitCtrl.text.replaceAll(',', ''));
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
                style:
                    const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700),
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
