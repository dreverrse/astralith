import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../core/theme/astralith_colors.dart';
import '../../core/theme/astralith_theme.dart';
import '../../core/utils/currency_formatter.dart';
import '../../core/utils/haptics.dart';
import '../../core/utils/thousands_input_formatter.dart';
import '../../core/utils/wallet_brand_registry.dart';
import '../../core/widgets/ambient_aurora_backdrop.dart';
import '../../core/widgets/astralith_icon.dart';
import '../../core/widgets/astralith_money_text.dart';
import '../../core/widgets/astralith_page_route.dart';
import '../../core/widgets/merchant_avatar.dart';
import '../../core/widgets/smooth_segmented_control.dart';
import '../../core/widgets/wallet_brand_badge.dart';
import '../../data/models/transaction_record.dart';
import '../../data/models/wallet_card.dart';
import '../../services/nfc_wallet_service.dart';
import '../../services/privacy_mode_service.dart';
import '../../state/astralith_providers.dart';
import '../home/widgets/transactions_bottom_sheet.dart';
import 'qr_vault_screen.dart';
import 'widgets/astralith_glass_wallet.dart';
import 'widgets/nfc_auto_track_sheets.dart';

/// Cards / Wallets Screen featuring the interactive "Astralith Glass Wallet"
/// with seamless expand/collapse into the vertical Card Stack View (v1.11.0).
class CardsScreen extends ConsumerStatefulWidget {
  const CardsScreen({
    super.key,
    this.addCardKey,
    this.nfcVaultKey,
    this.glassWalletKey,
  });

  final Key? addCardKey;
  final Key? nfcVaultKey;
  final Key? glassWalletKey;

  @override
  ConsumerState<CardsScreen> createState() => _CardsScreenState();
}

class _CardsScreenState extends ConsumerState<CardsScreen> {
  // 0 = Apple Wallet Stacked Deck (default), 1 = Glass Pocket, 2 = Full 3D Cards List
  int _viewMode = 0;
  bool _showSummary = false;
  String? _focusedCardId;
  bool _nfcEnabled = false;
  bool _handlingNfc = false;
  StreamSubscription<NfcScannedCard>? _nfcSub;

  @override
  void initState() {
    super.initState();
    _initNfc();
  }

  Future<void> _initNfc() async {
    final enabled = await NfcWalletService.instance.isNfcEnabled();
    if (mounted) setState(() => _nfcEnabled = enabled);
    _nfcSub = NfcWalletService.instance.tagStream.listen(_onNfcScanned);
  }

  Future<void> _onNfcScanned(NfcScannedCard card) async {
    if (!mounted || _handlingNfc) return;
    _handlingNfc = true;
    try {
      await handleNfcCardTap(
        context: context,
        ref: ref,
        scanned: card,
        onCardFocused: () {
          if (mounted && _viewMode != 0) {
            setState(() => _viewMode = 0);
          }
        },
      );
    } finally {
      _handlingNfc = false;
    }
  }

  @override
  void dispose() {
    _nfcSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(astralithProvider).valueOrNull;
    if (state == null) {
      return const Center(
        child: CircularProgressIndicator(color: AstralithColors.solarYellow),
      );
    }

    final p = AstralithPalette.of(context);
    final s = state.strings;
    final isId = state.user.languageCode == 'id';
    final privacyMode = ref.watch(privacyModeProvider);

    // Aggregate monthly budget limit & spending across active cards for Summary Bar
    double totalMonthlyLimit = 0;
    double totalMonthlySpent = 0;
    for (final c in state.cards) {
      if (!c.isActive) continue;
      final spentCard = state.monthlySpendingForCard(c);
      totalMonthlySpent += CurrencyFormatter.convert(
        amount: spentCard,
        fromCurrency: c.currency,
        toCurrency: state.displayCurrency,
      );
      if (c.monthlyLimit != null && c.monthlyLimit! > 0) {
        totalMonthlyLimit += CurrencyFormatter.convert(
          amount: c.monthlyLimit!,
          fromCurrency: c.currency,
          toCurrency: state.displayCurrency,
        );
      }
    }
    final budgetRatio = totalMonthlyLimit > 0
        ? (totalMonthlySpent / totalMonthlyLimit).clamp(0.0, 1.0)
        : 0.0;

    WalletCard? focusedCard;
    if (_focusedCardId != null) {
      for (final c in state.cards) {
        if (c.id == _focusedCardId) {
          focusedCard = c;
          break;
        }
      }
    }

    String fmt(double v, {bool compact = true}) {
      if (privacyMode) {
        return PrivacyModeService.maskedAmount(state.displayCurrency);
      }
      return CurrencyFormatter.formatInline(
        v,
        currency: state.displayCurrency,
        languageCode: state.user.languageCode,
        compact: compact,
      );
    }

    return Stack(
      children: [
        const Positioned.fill(child: AmbientAuroraBackdrop()),
        SafeArea(
          bottom: false,
          child: Column(
            children: [
              // 1. Minimal Editorial Header ("Wallet" + circular NFC / QR / View / + buttons)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 10),
                child: Row(
                  children: [
                    Expanded(
                      child: GestureDetector(
                        onTap: () {
                          AstralithHaptics.light();
                          setState(() {
                            _focusedCardId = null;
                            _viewMode = (_viewMode + 1) % 3;
                          });
                        },
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Flexible(
                              child: Text(
                                s.cards,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: p.ink,
                                  fontSize: 28,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.7,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: p.surface,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: p.border),
                              ),
                              child: Text(
                                _viewMode == 0
                                    ? 'Stack'
                                    : _viewMode == 1
                                        ? 'Pocket'
                                        : 'List',
                                style: TextStyle(
                                  color: p.inkSecondary,
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    // Compact NFC & QR Vault icon pills (preserve nfcVaultKey for tutorial)
                    Row(
                      key: widget.nfcVaultKey,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _WalletHeaderCircleBtn(
                          icon: AwesomeIcon.wifi,
                          accent: _nfcEnabled
                              ? p.positiveGreen
                              : AstralithColors.skyCyan,
                          palette: p,
                          tooltip: isId ? 'NFC e-Money' : 'NFC Tap',
                          onTap: () {
                            AstralithHaptics.light();
                            showModalBottomSheet<void>(
                              context: context,
                              isScrollControlled: true,
                              backgroundColor: Colors.transparent,
                              builder: (_) => NfcScannerHubSheet(
                                onSimulatedTap: (card) => _onNfcScanned(card),
                              ),
                            );
                          },
                        ),
                        const SizedBox(width: 7),
                        _WalletHeaderCircleBtn(
                          icon: AwesomeIcon.receipt,
                          accent: AstralithColors.solarYellowDeep,
                          palette: p,
                          tooltip: isId ? 'QRIS & Vault' : 'QR & Vault',
                          onTap: () {
                            AstralithHaptics.light();
                            Navigator.of(context).push(
                              AstralithPageRoute(
                                builder: (_) => const QrVaultScreen(),
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                    const SizedBox(width: 7),
                    Material(
                      key: widget.addCardKey,
                      color: p.pillActiveBg,
                      borderRadius: BorderRadius.circular(22),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(22),
                        onTap: () {
                          AstralithHaptics.light();
                          _showAddCardSheet(context, ref);
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 13,
                            vertical: 9,
                          ),
                          child: Text(
                            s.addWallet,
                            style: TextStyle(
                              color: p.pillActiveInk,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // 2. Collapsible Summary Bar (Reference Image 4 "Show summary v")
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  decoration: BoxDecoration(
                    color: p.surface,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: p.border),
                    boxShadow: p.cardShadow,
                  ),
                  child: Column(
                    children: [
                      InkWell(
                        borderRadius: BorderRadius.circular(20),
                        onTap: () {
                          AstralithHaptics.light();
                          setState(() => _showSummary = !_showSummary);
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 11,
                          ),
                          child: Row(
                            children: [
                              AstralithIcon(
                                privacyMode
                                    ? AwesomeIcon.eyeSlash
                                    : AwesomeIcon.eye,
                                size: 15,
                                color: p.inkSecondary,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  _showSummary
                                      ? (isId
                                          ? 'Sembunyikan ringkasan'
                                          : 'Hide summary')
                                      : (isId
                                          ? 'Lihat ringkasan · ${fmt(state.totalActiveBalance)}'
                                          : 'Show summary · ${fmt(state.totalActiveBalance)}'),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: p.ink,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              Icon(
                                _showSummary
                                    ? Icons.keyboard_arrow_up_rounded
                                    : Icons.keyboard_arrow_down_rounded,
                                size: 20,
                                color: p.inkSecondary,
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (_showSummary) ...[
                        Divider(height: 1, color: p.divider),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      fmt(
                                        state.totalActiveBalance,
                                        compact: false,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AstralithTheme.numericStyle(
                                        fontSize: 22,
                                        fontWeight: FontWeight.w800,
                                        color: p.ink,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: p.positiveGreen.withOpacity(0.16),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Text(
                                      totalMonthlyLimit > 0
                                          ? '${(budgetRatio * 100).round()}% ${isId ? 'terpakai' : 'used'}'
                                          : '${state.cards.where((c) => c.isActive).length}/${state.cards.length} ${s.activeLabel}',
                                      style: TextStyle(
                                        color: p.positiveGreen,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              if (totalMonthlyLimit > 0) ...[
                                const SizedBox(height: 10),
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(6),
                                  child: LinearProgressIndicator(
                                    value: budgetRatio,
                                    minHeight: 6,
                                    backgroundColor: p.surfaceElevated,
                                    valueColor: AlwaysStoppedAnimation<Color>(
                                      budgetRatio >= 0.9
                                          ? AstralithColors.errorRed
                                          : p.positiveGreen,
                                    ),
                                  ),
                                ),
                              ],
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      isId
                                          ? 'Terpakai bulan ini'
                                          : 'Spent this month',
                                      style: TextStyle(
                                        color: p.inkSecondary,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ),
                                  Text(
                                    fmt(totalMonthlySpent),
                                    style: AstralithTheme.numericStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                      color: p.ink,
                                    ),
                                  ),
                                ],
                              ),
                              if (totalMonthlyLimit > 0) ...[
                                const SizedBox(height: 5),
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        isId
                                            ? 'Total limit bulanan'
                                            : 'Total monthly limit',
                                        style: TextStyle(
                                          color: p.inkSecondary,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      fmt(totalMonthlyLimit),
                                      style: AstralithTheme.numericStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700,
                                        color: p.ink,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),

              // 3. Smooth Switch between Apple Wallet Stacked Deck, Glass Pocket & Expanded 3D Cards
              Expanded(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 300),
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeInCubic,
                  child: _viewMode == 0
                      ? SingleChildScrollView(
                          key: const ValueKey('apple_wallet_stack_mode'),
                          physics: const BouncingScrollPhysics(),
                          padding: const EdgeInsets.fromLTRB(20, 4, 20, 124),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (focusedCard != null) ...[
                                // Focused Card Expanded View (Reference Image 4 right)
                                _FocusedWalletCardPanel(
                                  key: widget.glassWalletKey,
                                  card: focusedCard,
                                  holderName: state.user.name.toUpperCase(),
                                  displayCurrency: state.displayCurrency,
                                  languageCode: state.user.languageCode,
                                  monthlySpentInCardCurrency:
                                      state.monthlySpendingForCard(focusedCard),
                                  hideAmounts: privacyMode,
                                  isId: isId,
                                  freezeLabel: focusedCard.isFrozen
                                      ? s.unfreeze
                                      : s.freeze,
                                  detailsLabel: s.details,
                                  settingsLabel: s.settings,
                                  onBackToStack: () {
                                    AstralithHaptics.light();
                                    setState(() => _focusedCardId = null);
                                  },
                                  onFreeze: () {
                                    AstralithHaptics.medium();
                                    ref
                                        .read(astralithProvider.notifier)
                                        .toggleCardFreeze(focusedCard!.id);
                                  },
                                  onDetails: () {
                                    AstralithHaptics.light();
                                    _showCardDetailsSheet(
                                      context,
                                      state,
                                      focusedCard!,
                                    );
                                  },
                                  onSettings: () {
                                    AstralithHaptics.light();
                                    _showCardSettingsSheet(
                                      context,
                                      ref,
                                      focusedCard!,
                                      state,
                                    );
                                  },
                                  onToggleActive: () {
                                    AstralithHaptics.light();
                                    ref
                                        .read(astralithProvider.notifier)
                                        .toggleCardActive(focusedCard!.id);
                                  },
                                ),
                              ] else ...[
                                // Apple Wallet-style Vertical Overlapping Card Deck
                                _AppleWalletCardDeck(
                                  key: widget.glassWalletKey,
                                  cards: state.cards,
                                  displayCurrency: state.displayCurrency,
                                  languageCode: state.user.languageCode,
                                  hideAmounts: privacyMode,
                                  frozenLabel: s.frozenBadge,
                                  onTapCard: (card) {
                                    AstralithHaptics.light();
                                    setState(() => _focusedCardId = card.id);
                                  },
                                ),
                                const SizedBox(height: 14),
                                Center(
                                  child: Text(
                                    isId
                                        ? 'Ketuk kartu untuk melihat limit, transaksi & pengaturan'
                                        : 'Tap any card to inspect limits, history & settings',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: p.inkTertiary,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        )
                      : _viewMode == 1
                          ? SingleChildScrollView(
                              key: const ValueKey('glass_wallet_mode'),
                              padding:
                                  const EdgeInsets.fromLTRB(20, 6, 20, 124),
                              child: AstralithGlassWallet(
                                key: widget.glassWalletKey,
                                cards: state.cards,
                                totalActiveBalance: state.totalActiveBalance,
                                displayCurrency: state.displayCurrency,
                                languageCode: state.user.languageCode,
                                hideAmounts: privacyMode,
                                totalBalanceLabel: s.totalBalance,
                                freezeLabel: s.freeze,
                                unfreezeLabel: s.unfreeze,
                                detailsLabel: s.details,
                                limitLabel: s.limitAction,
                                pullHintLabel: s.pullToExpandCards,
                                tapCardHintLabel: s.tapCardToInspect,
                                onFreezeCard: (card) {
                                  AstralithHaptics.medium();
                                  ref
                                      .read(astralithProvider.notifier)
                                      .toggleCardFreeze(card.id);
                                },
                                onCardDetails: (card) {
                                  AstralithHaptics.light();
                                  _showCardDetailsSheet(context, state, card);
                                },
                                onCardLimit: (card) {
                                  AstralithHaptics.light();
                                  _showCardSettingsSheet(
                                    context,
                                    ref,
                                    card,
                                    state,
                                  );
                                },
                                onExpandToStack: () {
                                  setState(() => _viewMode = 2);
                                },
                              ),
                            )
                          : ListView.separated(
                              key: const ValueKey('expanded_card_stack_mode'),
                              padding:
                                  const EdgeInsets.fromLTRB(20, 6, 20, 124),
                              itemCount: state.cards.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(height: 22),
                              itemBuilder: (context, index) {
                                final card = state.cards[index];
                                final spentUsd =
                                    state.monthlySpendingForCard(card);
                                return RepaintBoundary(
                                  child: _Glass3DWalletCardTile(
                                    card: card,
                                    holderName: state.user.name.toUpperCase(),
                                    displayCurrency: state.displayCurrency,
                                    languageCode: state.user.languageCode,
                                    monthlySpentInCardCurrency: spentUsd,
                                    frozenBadgeText: s.frozenBadge,
                                    freezeLabel:
                                        card.isFrozen ? s.unfreeze : s.freeze,
                                    detailsLabel: s.details,
                                    settingsLabel: s.settings,
                                    limitWord: s.limitLabel,
                                    onFreeze: () {
                                      AstralithHaptics.medium();
                                      ref
                                          .read(astralithProvider.notifier)
                                          .toggleCardFreeze(card.id);
                                    },
                                    onDetails: () {
                                      AstralithHaptics.light();
                                      _showCardDetailsSheet(
                                        context,
                                        state,
                                        card,
                                      );
                                    },
                                    onSettings: () {
                                      AstralithHaptics.light();
                                      _showCardSettingsSheet(
                                        context,
                                        ref,
                                        card,
                                        state,
                                      );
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
                  Builder(
                    builder: (_) {
                      final brand = WalletBrandRegistry.match(card.label);
                      if (brand != null) {
                        return WalletBrandBadge(
                          brand: brand,
                          size: 26,
                          onColoredSurface: false,
                        );
                      }
                      return Text(
                        state.displayCurrency,
                        style: AstralithTheme.numericStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AstralithColors.secondaryGray,
                        ),
                      );
                    },
                  ),
                ],
              ),
              const SizedBox(height: 12),
              AstralithMoneyText(
                amount: displayBalance,
                currency: state.displayCurrency,
                languageCode: state.user.languageCode,
                compact: true,
                fontSize: 34,
                color: AstralithColors.expenseInk,
                decimalColor: AstralithColors.secondaryGray,
              ),
              const SizedBox(height: 8),
              Text(
                '${state.strings.spending}: ${CurrencyFormatter.formatInline(spentDisplay, currency: state.displayCurrency, languageCode: state.user.languageCode, compact: true)}',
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
                    : Builder(
                        builder: (context) {
                          final sortedTxs = [...cardTxs]..sort(
                              (a, b) => b.createdAt.compareTo(a.createdAt),
                            );
                          final isId = state.user.languageCode == 'id';
                          final rows = <Widget>[];
                          int i = 0;
                          while (i < sortedTxs.length) {
                            final d = sortedTxs[i].createdAt;
                            final dayKey = DateTime(d.year, d.month, d.day);
                            int j = i;
                            double netDisplay = 0;
                            bool hasFlow = false;
                            while (j < sortedTxs.length) {
                              final cur = sortedTxs[j].createdAt;
                              if (cur.year != dayKey.year ||
                                  cur.month != dayKey.month ||
                                  cur.day != dayKey.day) {
                                break;
                              }
                              final t = sortedTxs[j];
                              if (t.type == TransactionType.income ||
                                  t.type == TransactionType.expense) {
                                final disp = CurrencyFormatter.convert(
                                  amount: t.amount,
                                  fromCurrency: t.currency,
                                  toCurrency: state.displayCurrency,
                                );
                                netDisplay += t.type == TransactionType.income
                                    ? disp
                                    : -disp;
                                hasFlow = true;
                              }
                              j++;
                            }
                            rows.add(
                              Padding(
                                padding: EdgeInsets.only(
                                  top: rows.isEmpty ? 2 : 12,
                                  bottom: 4,
                                ),
                                child: TransactionDaySectionBar(
                                  day: dayKey,
                                  isId: isId,
                                  netDisplay: netDisplay,
                                  hasFlow: hasFlow,
                                  count: j - i,
                                  displayCurrency: state.displayCurrency,
                                  languageCode: state.user.languageCode,
                                ),
                              ),
                            );
                            for (int k = i; k < j; k++) {
                              final tx = sortedTxs[k];
                              final isIncome =
                                  tx.type == TransactionType.income;
                              final amt = CurrencyFormatter.convert(
                                amount: tx.amount,
                                fromCurrency: tx.currency,
                                toCurrency: state.displayCurrency,
                              );
                              rows.add(
                                ListTile(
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
                                    '${state.strings.categoryLabel(tx.category)} · ${DateFormat('HH:mm').format(tx.createdAt)}',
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
                                      languageCode: state.user.languageCode,
                                    ),
                                    style: AstralithTheme.numericStyle(
                                      fontSize: 15,
                                      color: isIncome
                                          ? AstralithColors.vibrantGreen
                                          : AstralithColors.expenseInk,
                                    ),
                                  ),
                                ),
                              );
                              if (k < j - 1) {
                                rows.add(
                                  const Divider(
                                    height: 1,
                                    indent: 56,
                                    color: AstralithColors.sheetDivider,
                                  ),
                                );
                              }
                            }
                            i = j;
                          }
                          return ListView(
                            controller: controller,
                            children: rows,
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

/// Modern 3D Frosted Glassmorphic Wallet Card with Category Icon, EMV Chip,
/// Contactless NFC, Network Circles, 3D Bevel Edge & Labeled Action Bar (ZERO neon glow, v1.6.0)
class _Glass3DWalletCardTile extends StatelessWidget {
  const _Glass3DWalletCardTile({
    required this.card,
    required this.holderName,
    required this.displayCurrency,
    this.languageCode = 'en',
    required this.monthlySpentInCardCurrency,
    required this.frozenBadgeText,
    required this.freezeLabel,
    required this.detailsLabel,
    required this.settingsLabel,
    this.limitWord = 'limit',
    required this.onFreeze,
    required this.onDetails,
    required this.onSettings,
    required this.onToggleActive,
  });

  final WalletCard card;
  final String holderName;
  final String displayCurrency;
  final String languageCode;
  final double monthlySpentInCardCurrency;
  final String frozenBadgeText;
  final String freezeLabel;
  final String detailsLabel;
  final String settingsLabel;
  final String limitWord;
  final VoidCallback onFreeze;
  final VoidCallback onDetails;
  final VoidCallback onSettings;
  final ValueChanged<bool> onToggleActive;

  AwesomeIcon _walletIconForLabel(String label) {
    final l = label.toLowerCase();
    if (l.contains('daily') || l.contains('shop') || l.contains('need')) {
      return AwesomeIcon.bag;
    }
    if (l.contains('sub') || l.contains('bill') || l.contains('stream')) {
      return AwesomeIcon.repeat;
    }
    if (l.contains('travel') || l.contains('trip') || l.contains('flight')) {
      return AwesomeIcon.airplane;
    }
    if (l.contains('save') || l.contains('vault') || l.contains('tabung')) {
      return AwesomeIcon.money;
    }
    return AwesomeIcon.wallet;
  }

  @override
  Widget build(BuildContext context) {
    final displayBalance = CurrencyFormatter.convert(
      amount: card.balance,
      fromCurrency: card.currency,
      toCurrency: displayCurrency,
    );
    final brand = WalletBrandRegistry.match(card.label);
    final accent = card.isFrozen
        ? const Color(0xFF9AC5DC)
        : (brand?.primary ?? card.colorTheme.primary);
    final secondaryAccent = card.isFrozen
        ? const Color(0xFF567D96)
        : (brand?.secondary ?? card.colorTheme.secondary);
    final budgetRatio =
        (card.monthlyLimit != null && card.monthlyLimit! > 0)
            ? (monthlySpentInCardCurrency / card.monthlyLimit!).clamp(0.0, 1.0)
            : null;
    final budgetPct =
        (card.monthlyLimit != null && card.monthlyLimit! > 0)
            ? ((monthlySpentInCardCurrency / card.monthlyLimit!) * 100).round()
            : null;

    return AnimatedOpacity(
      duration: const Duration(milliseconds: 200),
      opacity: card.isActive ? 1.0 : 0.48,
      child: Stack(
        children: [
          // 3D Bottom Thickness / Bevel Rim Layer (physical 3D card depth without neon)
          Positioned(
            left: 10,
            right: 10,
            top: 10,
            bottom: 0,
            child: Container(
              decoration: BoxDecoration(
                color: accent.withOpacity(0.28),
                borderRadius: BorderRadius.circular(26),
                border: Border.all(
                  color: Colors.white.withOpacity(0.10),
                  width: 0.8,
                ),
              ),
            ),
          ),

          // Main 3D Glassmorphic Card Body
          Container(
            margin: const EdgeInsets.only(bottom: 6),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(26),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x52000000),
                  blurRadius: 18,
                  offset: Offset(0, 10),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(26),
              child: CustomPaint(
                painter: _Glass3DCardSurfacePainter(
                  accent: accent,
                  secondary: secondaryAccent,
                  isFrozen: card.isFrozen,
                ),
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(26),
                    border: Border.all(
                      color: Colors.white.withOpacity(0.22),
                      width: 1.1,
                    ),
                  ),
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Row 1: Wallet Category Icon + Label + Frozen Badge + Contactless NFC + EMV Chip
                      Row(
                        children: [
                          Expanded(
                            child: Row(
                              children: [
                                if (brand != null)
                                  WalletBrandBadge(
                                    brand: brand,
                                    size: 34,
                                    onColoredSurface: true,
                                  )
                                else
                                  Container(
                                    width: 34,
                                    height: 34,
                                    decoration: BoxDecoration(
                                      color: accent.withOpacity(0.20),
                                      borderRadius: BorderRadius.circular(11),
                                      border: Border.all(
                                        color: accent.withOpacity(0.45),
                                        width: 0.9,
                                      ),
                                    ),
                                    alignment: Alignment.center,
                                    child: AstralithIcon(
                                      _walletIconForLabel(card.label),
                                      size: 18,
                                      color: accent,
                                    ),
                                  ),
                                const SizedBox(width: 10),
                                Flexible(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        card.label,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: AstralithColors.pureWhite,
                                          fontSize: 15,
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: -0.2,
                                        ),
                                      ),
                                      Text(
                                        card.isFrozen
                                            ? frozenBadgeText
                                            : (brand?.categoryLabel ??
                                                'ASTRALITH WALLET'),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: card.isFrozen
                                              ? const Color(0xFF9AC5DC)
                                              : Colors.white.withOpacity(0.50),
                                          fontSize: 9.5,
                                          fontWeight: FontWeight.w700,
                                          letterSpacing: 1.1,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Transform.rotate(
                                angle: pi / 2,
                                child: AstralithIcon(
                                  AwesomeIcon.wifi,
                                  size: 17,
                                  color: Colors.white.withOpacity(0.68),
                                ),
                              ),
                              const SizedBox(width: 8),
                              SizedBox(
                                width: 36,
                                height: 25,
                                child: CustomPaint(
                                  painter: _EmvChipPainter(
                                    isDarkTint: false,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),

                      const SizedBox(height: 18),

                      // Row 2: Hero Card Balance + Color Accent Dot
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          Expanded(
                            child: AstralithMoneyText(
                              amount: displayBalance,
                              currency: displayCurrency,
                              languageCode: languageCode,
                              compact: true,
                              fontSize: 30,
                              color: AstralithColors.pureWhite,
                              decimalColor: Colors.white.withOpacity(0.55),
                            ),
                          ),
                          // Dual overlapping glass network circles
                          SizedBox(
                            width: 34,
                            height: 22,
                            child: Stack(
                              children: [
                                Positioned(
                                  left: 0,
                                  child: Container(
                                    width: 20,
                                    height: 20,
                                    decoration: BoxDecoration(
                                      color: accent.withOpacity(0.85),
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                ),
                                Positioned(
                                  right: 0,
                                  child: Container(
                                    width: 20,
                                    height: 20,
                                    decoration: BoxDecoration(
                                      color: Colors.white.withOpacity(0.45),
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 12),

                      // Row 3: Masked PAN + Cardholder + Valid Thru
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerLeft,
                                  child: Text(
                                    brand?.categoryLabel ?? 'ASTRALITH WALLET',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      color: Colors.white.withOpacity(0.76),
                                      letterSpacing: 1.1,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  holderName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: Colors.white.withOpacity(0.52),
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 1.2,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                'VALID THRU',
                                style: TextStyle(
                                  color: Colors.white.withOpacity(0.42),
                                  fontSize: 8.5,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.8,
                                ),
                              ),
                              Text(
                                '08/29',
                                style: AstralithTheme.numericStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white.withOpacity(0.84),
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
                                  backgroundColor:
                                      Colors.white.withOpacity(0.12),
                                  valueColor: AlwaysStoppedAnimation<Color>(
                                    budgetRatio >= 1.0
                                        ? AstralithColors.errorRed
                                        : accent,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Text(
                              '$budgetPct% $limitWord',
                              style: AstralithTheme.numericStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: budgetRatio >= 1.0
                                    ? AstralithColors.errorRed
                                    : Colors.white.withOpacity(0.68),
                              ),
                            ),
                          ],
                        ),
                      ],

                      const SizedBox(height: 14),

                      // Row 4: Frosted Glass Action Dock with Icons + Active Toggle
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.07),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: Colors.white.withOpacity(0.10),
                            width: 0.8,
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                _CardActionCircle(
                                  icon: AwesomeIcon.snow,
                                  tooltip: freezeLabel,
                                  accent: accent,
                                  active: card.isFrozen,
                                  onTap: onFreeze,
                                ),
                                const SizedBox(width: 8),
                                _CardActionCircle(
                                  icon: AwesomeIcon.receipt,
                                  tooltip: detailsLabel,
                                  accent: accent,
                                  active: false,
                                  onTap: onDetails,
                                ),
                                const SizedBox(width: 8),
                                _CardActionCircle(
                                  icon: AwesomeIcon.settings,
                                  tooltip: settingsLabel,
                                  accent: accent,
                                  active: false,
                                  onTap: onSettings,
                                ),
                              ],
                            ),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                AstralithIcon(
                                  card.isActive
                                      ? AwesomeIcon.eye
                                      : AwesomeIcon.eyeSlash,
                                  size: 16,
                                  color: Colors.white.withOpacity(0.65),
                                ),
                                const SizedBox(width: 4),
                                Transform.scale(
                                  scale: 0.82,
                                  child: Switch(
                                    value: card.isActive,
                                    onChanged: onToggleActive,
                                    activeColor: AstralithColors.obsidianBg,
                                    activeTrackColor: accent,
                                    inactiveThumbColor: Colors.white70,
                                    inactiveTrackColor:
                                        Colors.white.withOpacity(0.16),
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
        ],
      ),
    );
  }
}

class _CardActionCircle extends StatelessWidget {
  const _CardActionCircle({
    required this.icon,
    required this.tooltip,
    required this.accent,
    required this.active,
    required this.onTap,
  });

  final AwesomeIcon icon;
  final String tooltip;
  final Color accent;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: active ? accent : Colors.white.withOpacity(0.10),
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: 36,
            height: 36,
            child: Center(
              child: AstralithIcon(
                icon,
                size: 18,
                color: active
                    ? AstralithColors.obsidianBg
                    : AstralithColors.pureWhite,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 3D Smoked-Glass Surface Painter with Color Accent Wave & Specular Ridge (NO neon glow)
class _Glass3DCardSurfacePainter extends CustomPainter {
  const _Glass3DCardSurfacePainter({
    required this.accent,
    required this.secondary,
    required this.isFrozen,
  });

  final Color accent;
  final Color secondary;
  final bool isFrozen;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;

    // 1. Deep smoked glass base
    final basePaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: isFrozen
            ? const [Color(0xFF283A47), Color(0xFF1A252E), Color(0xFF13191F)]
            : [
                Color.lerp(const Color(0xFF222229), accent, 0.22)!,
                const Color(0xFF1A1A20),
                const Color(0xFF121216),
              ],
      ).createShader(rect);
    canvas.drawRect(rect, basePaint);

    // 2. Sculpted diagonal color glass ribbon
    final ribbon = Path()
      ..moveTo(size.width * 0.42, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width, size.height * 0.58)
      ..quadraticBezierTo(
        size.width * 0.68,
        size.height * 0.48,
        size.width * 0.42,
        0,
      )
      ..close();
    final ribbonPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topRight,
        end: Alignment.bottomLeft,
        colors: [
          accent.withOpacity(isFrozen ? 0.25 : 0.36),
          secondary.withOpacity(0.06),
        ],
      ).createShader(rect);
    canvas.drawPath(ribbon, ribbonPaint);

    // 3. Subtle frosted glass diagonal reflection streak
    final glassStreak = Path()
      ..moveTo(size.width * 0.14, 0)
      ..lineTo(size.width * 0.34, 0)
      ..lineTo(size.width * 0.08, size.height)
      ..lineTo(-size.width * 0.12, size.height)
      ..close();
    final streakPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Colors.white.withOpacity(0.09),
          Colors.white.withOpacity(0.0),
        ],
      ).createShader(rect);
    canvas.drawPath(glassStreak, streakPaint);

    // 4. Precision fine geometric rings
    final ringPaint = Paint()
      ..color = Colors.white.withOpacity(0.06)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;
    final center = Offset(size.width * 0.90, size.height * 0.18);
    canvas.drawCircle(center, size.height * 0.36, ringPaint);
    canvas.drawCircle(center, size.height * 0.54, ringPaint);
  }

  @override
  bool shouldRepaint(covariant _Glass3DCardSurfacePainter oldDelegate) {
    return oldDelegate.accent != accent ||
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
  final _balanceCtrl = TextEditingController();
  final _limitCtrl = TextEditingController();
  CardColorTheme _theme = CardColorTheme.green;
  int _brandTabIndex = 0; // 0 = Cash, 1 = E-Wallet, 2 = Crypto, 3 = Bank
  WalletBrand? _matchedBrand;
  String? _validationError;

  @override
  void initState() {
    super.initState();
    _labelCtrl.addListener(_onLabelChanged);
  }

  void _onLabelChanged() {
    final next = WalletBrandRegistry.match(_labelCtrl.text);
    setState(() {
      _matchedBrand = next;
      if (_validationError != null && _labelCtrl.text.trim().isNotEmpty) {
        _validationError = null;
      }
    });
  }

  void _selectPresetBrand(WalletBrand b) {
    AstralithHaptics.light();
    _labelCtrl.text = b.displayName;
    _labelCtrl.selection = TextSelection.collapsed(
      offset: b.displayName.length,
    );
    setState(() {
      _matchedBrand = b;
      _validationError = null;
      if (b.category == WalletBrandCategory.cash) {
        _theme = CardColorTheme.green;
      }
    });
  }

  @override
  void dispose() {
    _labelCtrl.removeListener(_onLabelChanged);
    _labelCtrl.dispose();
    _balanceCtrl.dispose();
    _limitCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(astralithProvider).valueOrNull;
    if (state == null) return const SizedBox.shrink();
    final s = state.strings;
    final isId = state.user.languageCode == 'id';
    final media = MediaQuery.of(context);
    final isCompact = media.size.width < 365;

    final category = WalletBrandCategory.values[_brandTabIndex];
    final presets = WalletBrandRegistry.byCategory(category);
    final isCashMode = category == WalletBrandCategory.cash ||
        _matchedBrand?.category == WalletBrandCategory.cash;
    final previewGrad = _matchedBrand != null
        ? _matchedBrand!.gradient
        : [_theme.primary, _theme.secondary];
    final previewFg = _matchedBrand?.foreground ?? _theme.onCard;

    return Align(
      alignment: Alignment.bottomCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 520,
          maxHeight: media.size.height * 0.90,
        ),
        child: Container(
          decoration: const BoxDecoration(
            color: AstralithColors.pureWhite,
            borderRadius: BorderRadius.vertical(
              top: Radius.circular(AstralithTheme.sheetRadius),
            ),
          ),
          child: SafeArea(
            top: false,
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: EdgeInsets.fromLTRB(
                isCompact ? 16 : 22,
                12,
                isCompact ? 16 : 22,
                media.viewInsets.bottom + 24,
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
                        color: const Color(0xFFDCDCE0),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Header Row with Title & Close Button
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              s.addWallet,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: AstralithColors.expenseInk,
                                fontSize: 19.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.3,
                              ),
                            ),
                            Text(
                              isId
                                  ? 'Pilih Uang Tunai, E-Wallet, Bank, atau Crypto'
                                  : 'Choose Cash, E-Wallet, Bank, or Crypto',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: AstralithColors.secondaryGray,
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Material(
                        color: AstralithColors.softGrayPill,
                        shape: const CircleBorder(),
                        child: InkWell(
                          customBorder: const CircleBorder(),
                          onTap: () {
                            AstralithHaptics.light();
                            Navigator.of(context).pop();
                          },
                          child: const SizedBox(
                            width: 34,
                            height: 34,
                            child: Center(
                              child: AstralithIcon(
                                AwesomeIcon.closeCircle,
                                size: 18,
                                color: AstralithColors.secondaryGray,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  // Live Auto-Styled Brand Preview Card
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 240),
                    curve: Curves.easeOutCubic,
                    padding: EdgeInsets.symmetric(
                      horizontal: isCompact ? 13 : 16,
                      vertical: 13,
                    ),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: previewGrad,
                      ),
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x26000000),
                          blurRadius: 12,
                          offset: Offset(0, 5),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        if (_matchedBrand != null)
                          WalletBrandBadge(
                            brand: _matchedBrand!,
                            size: isCompact ? 34 : 38,
                            onColoredSurface: true,
                          )
                        else
                          Container(
                            width: isCompact ? 34 : 38,
                            height: isCompact ? 34 : 38,
                            decoration: BoxDecoration(
                              color: previewFg.withOpacity(0.18),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            alignment: Alignment.center,
                            child: AstralithIcon(
                              isCashMode
                                  ? AwesomeIcon.money
                                  : AwesomeIcon.wallet,
                              size: 19,
                              color: previewFg,
                            ),
                          ),
                        const SizedBox(width: 11),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _labelCtrl.text.trim().isEmpty
                                    ? (isCashMode
                                        ? (isId ? 'Uang Tunai' : 'Cash Wallet')
                                        : 'GoPay / BCA / DANA...')
                                    : _labelCtrl.text.trim(),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: previewFg,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                _matchedBrand?.categoryLabel ??
                                    (isCashMode
                                        ? (isId
                                            ? 'UANG TUNAI / CASH'
                                            : 'PHYSICAL CASH')
                                        : 'ASTRALITH WALLET'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: previewFg.withOpacity(0.78),
                                  fontSize: 9.8,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.9,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: previewFg.withOpacity(0.15),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            state.displayCurrency,
                            style: AstralithTheme.numericStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: previewFg,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // 4-Way Responsive Category Switcher: Tunai | E-Wallet | Crypto | Bank
                  SmoothSegmentedControl(
                    isLightSurface: true,
                    height: 38,
                    labels: [
                      isId ? 'Tunai' : 'Cash',
                      'E-Wallet',
                      'Crypto',
                      'Bank',
                    ],
                    selectedIndex: _brandTabIndex,
                    onChanged: (idx) {
                      AstralithHaptics.light();
                      setState(() {
                        _brandTabIndex = idx;
                        if (idx == 0 && _labelCtrl.text.trim().isEmpty) {
                          final cashBrand = WalletBrandRegistry.byCategory(
                            WalletBrandCategory.cash,
                          ).first;
                          _labelCtrl.text = isId ? 'Uang Tunai' : 'Cash';
                          _matchedBrand = cashBrand;
                          _theme = CardColorTheme.green;
                        }
                      });
                    },
                  ),
                  const SizedBox(height: 10),

                  // 1-Tap Horizontal Brand & Cash Presets
                  SizedBox(
                    height: 38,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      physics: const BouncingScrollPhysics(),
                      itemCount: presets.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 8),
                      itemBuilder: (_, idx) {
                        final b = presets[idx];
                        final selected = _matchedBrand?.id == b.id;
                        return GestureDetector(
                          onTap: () => _selectPresetBrand(b),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              gradient: selected
                                  ? LinearGradient(colors: b.gradient)
                                  : null,
                              color: selected
                                  ? null
                                  : AstralithColors.softGrayPill,
                              borderRadius: BorderRadius.circular(18),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                WalletBrandBadge(
                                  brand: b,
                                  size: 22,
                                  onColoredSurface: selected,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  b.displayName,
                                  style: TextStyle(
                                    color: selected
                                        ? b.foreground
                                        : AstralithColors.expenseInk,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Card / Cash Label Input
                  _SheetTextField(
                    controller: _labelCtrl,
                    label: isCashMode
                        ? (isId ? 'Nama Dompet Tunai' : 'Cash Wallet Name')
                        : s.cardLabel,
                    hint: isCashMode
                        ? (isId
                            ? 'Uang Tunai, Kas Harian, Dompet Saku...'
                            : 'Cash, Petty Cash, Pocket Money...')
                        : 'GoPay, BCA, DANA, Mandiri, Bitcoin...',
                  ),
                  if (_validationError != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      _validationError!,
                      style: const TextStyle(
                        color: AstralithColors.errorRed,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),

                  // Responsive Balance & Monthly Limit Inputs (2-col on normal/wide, stacked on compact)
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final balanceField = _SheetTextField(
                        controller: _balanceCtrl,
                        label: '${s.initialBalance} (${state.displayCurrency})',
                        hint: '0',
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        inputFormatters: const [
                          ThousandsSeparatorInputFormatter(),
                        ],
                      );
                      final limitField = _SheetTextField(
                        controller: _limitCtrl,
                        label: isId
                            ? 'Batas/Bln (opsional)'
                            : 'Monthly limit (opt.)',
                        hint: '0',
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        inputFormatters: const [
                          ThousandsSeparatorInputFormatter(),
                        ],
                      );
                      if (constraints.maxWidth >= 340) {
                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(child: balanceField),
                            const SizedBox(width: 10),
                            Expanded(child: limitField),
                          ],
                        );
                      }
                      return Column(
                        children: [
                          balanceField,
                          const SizedBox(height: 12),
                          limitField,
                        ],
                      );
                    },
                  ),

                  const SizedBox(height: 14),
                  Text(
                    s.selectColor,
                    style: const TextStyle(
                      color: AstralithColors.secondaryGray,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 9),
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    spacing: 12,
                    runSpacing: 10,
                    children: CardColorTheme.values.map((theme) {
                      final selected = _theme == theme;
                      final circleSize = isCompact ? 40.0 : 44.0;
                      return GestureDetector(
                        onTap: () {
                          AstralithHaptics.light();
                          setState(() => _theme = theme);
                        },
                        child: Container(
                          width: circleSize,
                          height: circleSize,
                          decoration: BoxDecoration(
                            color: theme.primary,
                            shape: BoxShape.circle,
                            border: selected
                                ? Border.all(
                                    color: AstralithColors.expenseInk,
                                    width: 2.8,
                                  )
                                : null,
                          ),
                          alignment: Alignment.center,
                          child: selected
                              ? AstralithIcon(
                                  AwesomeIcon.tickCircle,
                                  color: theme.onCard,
                                  size: 20,
                                )
                              : null,
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 20),

                  ElevatedButton(
                    onPressed: () async {
                      final rawLabel = _labelCtrl.text.trim();
                      final label = rawLabel.isEmpty && isCashMode
                          ? (isId ? 'Uang Tunai' : 'Cash')
                          : rawLabel;
                      if (label.isEmpty) {
                        AstralithHaptics.error();
                        setState(() {
                          _validationError = isId
                              ? 'Masukkan nama dompet atau pilih salah satu preset di atas.'
                              : 'Enter a wallet name or pick a preset above.';
                        });
                        return;
                      }
                      final bal = ThousandsSeparatorInputFormatter.parse(
                            _balanceCtrl.text,
                          ) ??
                          0;
                      final parsedLim = ThousandsSeparatorInputFormatter.parse(
                        _limitCtrl.text,
                      );
                      final lim = (parsedLim != null && parsedLim > 0)
                          ? parsedLim
                          : null;
                      AstralithHaptics.medium();
                      await ref.read(astralithProvider.notifier).addCard(
                            label: label,
                            lastFour: '',
                            colorTheme: _theme,
                            initialBalanceDisplayCurrency: bal,
                            monthlyLimitDisplayCurrency: lim,
                          );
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
                      isCashMode
                          ? (isId ? 'Simpan Dompet Tunai' : 'Save Cash Wallet')
                          : s.createWallet,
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
          ? ThousandsSeparatorInputFormatter.formatInitial(
              limitDisplay,
              isIdr: displayCurrency == 'IDR',
            )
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
              '${s.settings} · ${widget.card.label}',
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
              inputFormatters: const [
                ThousandsSeparatorInputFormatter(),
              ],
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
                    alignment: Alignment.center,
                    child: selected
                        ? AstralithIcon(
                            AwesomeIcon.tickCircle,
                            color: theme.onCard,
                            size: 22,
                          )
                        : null,
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 22),
            ElevatedButton(
              onPressed: () async {
                final limit =
                    ThousandsSeparatorInputFormatter.parse(_limitCtrl.text);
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
    this.inputFormatters,
  });

  final TextEditingController controller;
  final String label;
  final String? hint;
  final TextInputType? keyboardType;
  final List<TextInputFormatter>? inputFormatters;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      keyboardType: keyboardType,
      inputFormatters: inputFormatters,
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


class _WalletHeaderCircleBtn extends StatelessWidget {
  const _WalletHeaderCircleBtn({
    required this.icon,
    required this.accent,
    required this.palette,
    required this.tooltip,
    required this.onTap,
  });

  final AwesomeIcon icon;
  final Color accent;
  final AstralithPalette palette;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: palette.surface,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: palette.border),
            ),
            alignment: Alignment.center,
            child: AstralithIcon(icon, size: 17, color: accent),
          ),
        ),
      ),
    );
  }
}

/// Apple Wallet-style Vertical Overlapping Card Stack (Reference Image 4)
class _AppleWalletCardDeck extends StatelessWidget {
  const _AppleWalletCardDeck({
    super.key,
    required this.cards,
    required this.displayCurrency,
    required this.languageCode,
    required this.hideAmounts,
    required this.frozenLabel,
    required this.onTapCard,
  });

  final List<WalletCard> cards;
  final String displayCurrency;
  final String languageCode;
  final bool hideAmounts;
  final String frozenLabel;
  final ValueChanged<WalletCard> onTapCard;

  static List<Color> _gradientFor(WalletCard card, WalletBrand? brand) {
    if (card.isFrozen) {
      return const [Color(0xFF7FAEC8), Color(0xFF3E6A85)];
    }
    if (brand != null && brand.gradient.length >= 2) {
      return brand.gradient;
    }
    return [card.colorTheme.primary, card.colorTheme.secondary];
  }

  static Color _foregroundFor(WalletCard card, WalletBrand? brand) {
    if (card.isFrozen) return Colors.white;
    if (brand != null) return brand.foreground;
    return card.colorTheme.onCard;
  }

  @override
  Widget build(BuildContext context) {
    if (cards.isEmpty) return const SizedBox.shrink();
    const double cardHeight = 198.0;
    const double peekStep = 64.0;
    final double totalHeight = cardHeight + ((cards.length - 1) * peekStep);

    return SizedBox(
      height: totalHeight,
      child: Stack(
        clipBehavior: Clip.none,
        children: List.generate(cards.length, (i) {
          final card = cards[i];
          final brand = WalletBrandRegistry.match(card.label);
          final grad = _gradientFor(card, brand);
          final fg = _foregroundFor(card, brand);
          final dispBal = CurrencyFormatter.convert(
            amount: card.balance,
            fromCurrency: card.currency,
            toCurrency: displayCurrency,
          );
          final isLast = i == cards.length - 1;

          return Positioned(
            top: i * peekStep,
            left: 0,
            right: 0,
            height: cardHeight,
            child: GestureDetector(
              onTap: () => onTapCard(card),
              child: Opacity(
                opacity: card.isActive ? 1.0 : 0.62,
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: grad,
                    ),
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(
                      color: Colors.white.withOpacity(0.22),
                      width: 1.0,
                    ),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x40000000),
                        blurRadius: 16,
                        offset: Offset(0, -4),
                      ),
                    ],
                  ),
                  child: Stack(
                    children: [
                      // Subtle specular diagonal sheen
                      Positioned(
                        right: -36,
                        bottom: -36,
                        child: Container(
                          width: 150,
                          height: 150,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.white.withOpacity(0.08),
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(18, 15, 18, 16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Top Peek Strip (always visible even when stacked!)
                            Row(
                              children: [
                                if (brand != null)
                                  WalletBrandBadge(
                                    brand: brand,
                                    size: 30,
                                    onColoredSurface: true,
                                  )
                                else
                                  Container(
                                    width: 30,
                                    height: 30,
                                    decoration: BoxDecoration(
                                      color: fg.withOpacity(0.16),
                                      borderRadius: BorderRadius.circular(9),
                                    ),
                                    alignment: Alignment.center,
                                    child: AstralithIcon(
                                      AwesomeIcon.wallet,
                                      size: 16,
                                      color: fg,
                                    ),
                                  ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        card.label,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: fg,
                                          fontSize: 15.5,
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: -0.2,
                                        ),
                                      ),
                                      if (card.isFrozen)
                                        Text(
                                          frozenLabel,
                                          style: TextStyle(
                                            color: fg.withOpacity(0.85),
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  hideAmounts
                                      ? PrivacyModeService.maskedAmount(
                                          displayCurrency,
                                        )
                                      : CurrencyFormatter.formatInline(
                                          dispBal,
                                          currency: displayCurrency,
                                          languageCode: languageCode,
                                          compact: true,
                                        ),
                                  style: AstralithTheme.numericStyle(
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.w800,
                                    color: fg,
                                  ),
                                ),
                              ],
                            ),
                            const Spacer(),
                            if (isLast) ...[
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 9,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.black.withOpacity(0.18),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Text(
                                      brand?.categoryLabel ?? displayCurrency,
                                      style: TextStyle(
                                        color: fg.withOpacity(0.92),
                                        fontSize: 10,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: 0.4,
                                      ),
                                    ),
                                  ),
                                  const Spacer(),
                                  AstralithIcon(
                                    AwesomeIcon.wifi,
                                    size: 16,
                                    color: fg.withOpacity(0.75),
                                  ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        }),
      ),
    );
  }
}

/// Focused Card Panel when tapping a card from the Apple Wallet Deck (Reference Image 4 right)
class _FocusedWalletCardPanel extends StatelessWidget {
  const _FocusedWalletCardPanel({
    super.key,
    required this.card,
    required this.holderName,
    required this.displayCurrency,
    required this.languageCode,
    required this.monthlySpentInCardCurrency,
    required this.hideAmounts,
    required this.isId,
    required this.freezeLabel,
    required this.detailsLabel,
    required this.settingsLabel,
    required this.onBackToStack,
    required this.onFreeze,
    required this.onDetails,
    required this.onSettings,
    required this.onToggleActive,
  });

  final WalletCard card;
  final String holderName;
  final String displayCurrency;
  final String languageCode;
  final double monthlySpentInCardCurrency;
  final bool hideAmounts;
  final bool isId;
  final String freezeLabel;
  final String detailsLabel;
  final String settingsLabel;
  final VoidCallback onBackToStack;
  final VoidCallback onFreeze;
  final VoidCallback onDetails;
  final VoidCallback onSettings;
  final VoidCallback onToggleActive;

  @override
  Widget build(BuildContext context) {
    final p = AstralithPalette.of(context);
    final brand = WalletBrandRegistry.match(card.label);
    final grad = _AppleWalletCardDeck._gradientFor(card, brand);
    final fg = _AppleWalletCardDeck._foregroundFor(card, brand);

    final dispBal = CurrencyFormatter.convert(
      amount: card.balance,
      fromCurrency: card.currency,
      toCurrency: displayCurrency,
    );
    final dispSpent = CurrencyFormatter.convert(
      amount: monthlySpentInCardCurrency,
      fromCurrency: card.currency,
      toCurrency: displayCurrency,
    );
    final dispLimit = card.monthlyLimit != null
        ? CurrencyFormatter.convert(
            amount: card.monthlyLimit!,
            fromCurrency: card.currency,
            toCurrency: displayCurrency,
          )
        : null;
    final limitRatio = (dispLimit != null && dispLimit > 0)
        ? (dispSpent / dispLimit).clamp(0.0, 1.0)
        : 0.0;
    final remainingLimit = (dispLimit != null && dispLimit > 0)
        ? (dispLimit - dispSpent).clamp(0.0, double.infinity)
        : null;

    String fmt(double v) => hideAmounts
        ? PrivacyModeService.maskedAmount(displayCurrency)
        : CurrencyFormatter.formatInline(
            v,
            currency: displayCurrency,
            languageCode: languageCode,
            compact: true,
          );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Back to full stack pill
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: onBackToStack,
            icon: AstralithIcon(
              AwesomeIcon.arrowLeft,
              size: 16,
              color: p.ink,
            ),
            label: Text(
              isId ? 'Semua Kartu' : 'All Cards',
              style: TextStyle(
                color: p.ink,
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
              ),
            ),
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              backgroundColor: p.surface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
                side: BorderSide(color: p.border),
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),

        // Full Hero Card
        GestureDetector(
          onTap: onDetails,
          child: Container(
            height: 204,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: grad,
              ),
              borderRadius: BorderRadius.circular(26),
              border: Border.all(
                color: Colors.white.withOpacity(0.24),
                width: 1,
              ),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x36000000),
                  blurRadius: 22,
                  offset: Offset(0, 10),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    if (brand != null)
                      WalletBrandBadge(
                        brand: brand,
                        size: 34,
                        onColoredSurface: true,
                      )
                    else
                      AstralithIcon(AwesomeIcon.wallet, size: 22, color: fg),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        card.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: fg,
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    AstralithIcon(
                      AwesomeIcon.wifi,
                      size: 18,
                      color: fg.withOpacity(0.8),
                    ),
                  ],
                ),
                const Spacer(),
                Text(
                  isId ? 'Saldo Dompet' : 'Card Balance',
                  style: TextStyle(
                    color: fg.withOpacity(0.78),
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    hideAmounts
                        ? PrivacyModeService.maskedAmount(displayCurrency)
                        : CurrencyFormatter.formatInline(
                            dispBal,
                            currency: displayCurrency,
                            languageCode: languageCode,
                            compact: false,
                          ),
                    style: AstralithTheme.numericStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w900,
                      color: fg,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Text(
                      holderName,
                      style: TextStyle(
                        color: fg.withOpacity(0.82),
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.8,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      card.isFrozen
                          ? (isId ? 'DIBEKUKAN' : 'FROZEN')
                          : (card.isActive
                              ? (isId ? 'AKTIF' : 'ACTIVE')
                              : (isId ? 'NONAKTIF' : 'INACTIVE')),
                      style: TextStyle(
                        color: fg.withOpacity(0.9),
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.6,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 14),

        // Remaining Limit & Monthly Spend Summary Card (Reference Image 4 right)
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: p.border),
            boxShadow: p.cardShadow,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    remainingLimit != null
                        ? (isId ? 'Sisa Limit Bulan Ini' : 'Remaining Limit')
                        : (isId ? 'Pengeluaran Bulan Ini' : 'Spent This Month'),
                    style: TextStyle(
                      color: p.inkSecondary,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const Spacer(),
                  if (dispLimit != null && dispLimit > 0)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: (limitRatio >= 0.85
                                ? AstralithColors.errorRed
                                : p.positiveGreen)
                            .withOpacity(0.16),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        '${(limitRatio * 100).round()}% ${isId ? 'terpakai' : 'used'}',
                        style: TextStyle(
                          color: limitRatio >= 0.85
                              ? AstralithColors.errorRed
                              : p.positiveGreen,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                fmt(remainingLimit ?? dispSpent),
                style: AstralithTheme.numericStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  color: p.ink,
                ),
              ),
              if (dispLimit != null && dispLimit > 0) ...[
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: limitRatio,
                    minHeight: 6,
                    backgroundColor: p.surfaceElevated,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      limitRatio >= 0.9
                          ? AstralithColors.errorRed
                          : limitRatio >= 0.75
                              ? AstralithColors.warningAmber
                              : p.positiveGreen,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Text(
                      '${fmt(dispSpent)} ${isId ? 'terpakai' : 'used'}',
                      style: TextStyle(color: p.inkSecondary, fontSize: 11.5),
                    ),
                    const Spacer(),
                    Text(
                      '${isId ? 'dari' : 'of'} ${fmt(dispLimit)}',
                      style: TextStyle(color: p.inkSecondary, fontSize: 11.5),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 14),
              // Quick Action Row
              Row(
                children: [
                  Expanded(
                    child: _FocusedActionBtn(
                      icon: AwesomeIcon.snow,
                      label: freezeLabel,
                      palette: p,
                      accent: card.isFrozen
                          ? AstralithColors.skyCyan
                          : p.ink,
                      onTap: onFreeze,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _FocusedActionBtn(
                      icon: AwesomeIcon.receipt,
                      label: detailsLabel,
                      palette: p,
                      accent: p.ink,
                      onTap: onDetails,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _FocusedActionBtn(
                      icon: AwesomeIcon.settings,
                      label: settingsLabel,
                      palette: p,
                      accent: p.ink,
                      onTap: onSettings,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Divider(height: 1, color: p.divider),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      isId
                          ? 'Hitung di Total Saldo'
                          : 'Include in Total Balance',
                      style: TextStyle(
                        color: p.ink,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Switch.adaptive(
                    value: card.isActive,
                    activeColor: p.positiveGreen,
                    onChanged: (_) => onToggleActive(),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _FocusedActionBtn extends StatelessWidget {
  const _FocusedActionBtn({
    required this.icon,
    required this.label,
    required this.palette,
    required this.accent,
    required this.onTap,
  });

  final AwesomeIcon icon;
  final String label;
  final AstralithPalette palette;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: palette.surfaceElevated,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 11),
          child: Column(
            children: [
              AstralithIcon(icon, size: 17, color: accent),
              const SizedBox(height: 5),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: palette.ink,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
