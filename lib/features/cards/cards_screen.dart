import 'dart:async';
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
import '../../services/card_design_service.dart';
import '../../services/nfc_wallet_service.dart';
import '../../services/privacy_mode_service.dart';
import '../../state/astralith_providers.dart';
import '../home/widgets/transactions_bottom_sheet.dart';
import '../notifications/auto_track_sheet.dart';
import 'qr_vault_screen.dart';
import 'widgets/astralith_glass_wallet.dart';
import 'widgets/nfc_auto_track_sheets.dart';
import 'widgets/physical_wallet_card.dart';

/// Cards / Wallets Screen — Stack & Pocket Modes ONLY with hyper-realistic
/// customizable physical cards, bare brand logos, metallic EMV chips,
/// interactive 3D animations, NFC tap, QR Vault, and Auto-Track Notifications.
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
  // 0 = Physical Card Stack (default), 1 = Glass Pocket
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

  void _toggleViewMode() {
    AstralithHaptics.light();
    setState(() {
      _focusedCardId = null;
      _viewMode = _viewMode == 0 ? 1 : 0;
    });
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
    final cardStyles = ref.watch(cardDesignProvider);
    final autoTrack = ref.watch(autoTrackProvider);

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
              // 1. Clean Editorial Header: Spacious Title (NEVER truncated) + Icon-only Controls
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 18, 10),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        s.cards,
                        maxLines: 1,
                        overflow: TextOverflow.visible,
                        softWrap: false,
                        style: AstralithTheme.displayStyle(
                          color: p.ink,
                          fontSize: 28,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.8,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    // 1) Icon-only animated Stack <-> Pocket mode toggle
                    _AnimatedViewModeIconButton(
                      isPocketMode: _viewMode == 1,
                      palette: p,
                      tooltip: _viewMode == 0
                          ? (isId ? 'Ubah ke Pocket' : 'Switch to Pocket')
                          : (isId ? 'Ubah ke Stack' : 'Switch to Stack'),
                      onTap: _toggleViewMode,
                    ),
                    const SizedBox(width: 8),
                    // 2) Unified Tools Menu (Auto-Catat, NFC, QR Vault) — keeps header minimal!
                    _CardToolsMenuButton(
                      key: widget.nfcVaultKey,
                      isAutoTrackActive: autoTrack.isFullyActive,
                      pendingCount: autoTrack.pendingInbox.length,
                      palette: p,
                      tooltip: isId ? 'Fitur Kartu' : 'Card Tools',
                      onTap: () {
                        AstralithHaptics.light();
                        _showCardToolsMenuSheet(
                          context: context,
                          isId: isId,
                          autoTrackActive: autoTrack.isFullyActive,
                          pendingCount: autoTrack.pendingInbox.length,
                        );
                      },
                    ),
                    const SizedBox(width: 8),
                    // 3) Sleek circular Add Card button
                    Tooltip(
                      message: s.addWallet,
                      child: Material(
                        key: widget.addCardKey,
                        color: p.pillActiveBg,
                        shape: const CircleBorder(),
                        child: InkWell(
                          customBorder: const CircleBorder(),
                          onTap: () {
                            AstralithHaptics.light();
                            _showAddCardSheet(context, ref);
                          },
                          child: SizedBox(
                            width: 38,
                            height: 38,
                            child: Center(
                              child: Icon(
                                Icons.add_rounded,
                                size: 22,
                                color: p.pillActiveInk,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // 2. Collapsible Summary Bar with smooth expand animation
              // Hidden when focusing a single card so the pinned 3D card has full room.
              if (!(_viewMode == 0 && focusedCard != null))
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
                  child: AnimatedContainer(
                  duration: const Duration(milliseconds: 240),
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
                                          ? 'Ringkasan · ${fmt(state.totalActiveBalance)}'
                                          : 'Summary · ${fmt(state.totalActiveBalance)}'),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: p.ink,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              AnimatedRotation(
                                turns: _showSummary ? 0.5 : 0.0,
                                duration: const Duration(milliseconds: 220),
                                child: Icon(
                                  Icons.keyboard_arrow_down_rounded,
                                  size: 20,
                                  color: p.inkSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      AnimatedCrossFade(
                        duration: const Duration(milliseconds: 240),
                        sizeCurve: Curves.easeOutCubic,
                        crossFadeState: _showSummary
                            ? CrossFadeState.showSecond
                            : CrossFadeState.showFirst,
                        firstChild: const SizedBox.shrink(),
                        secondChild: Column(
                          children: [
                            Divider(height: 1, color: p.divider),
                            Padding(
                              padding:
                                  const EdgeInsets.fromLTRB(14, 12, 14, 14),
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
                                          color:
                                              p.positiveGreen.withOpacity(0.16),
                                          borderRadius:
                                              BorderRadius.circular(10),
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
                                        valueColor:
                                            AlwaysStoppedAnimation<Color>(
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
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // 3. Smooth Animated Switch between Physical Card Stack (0) & Glass Pocket (1)
              Expanded(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 360),
                  switchInCurve: Curves.easeOutBack,
                  switchOutCurve: Curves.easeInCubic,
                  transitionBuilder: (child, anim) {
                    return FadeTransition(
                      opacity: CurvedAnimation(
                        parent: anim,
                        curve: Curves.easeOut,
                      ),
                      child: ScaleTransition(
                        scale: Tween<double>(begin: 0.94, end: 1.0).animate(anim),
                        child: child,
                      ),
                    );
                  },
                  child: _viewMode == 0
                      ? (focusedCard != null
                          ? _FocusedWalletCardPanel(
                              key: ValueKey('focused_${focusedCard.id}'),
                              card: focusedCard,
                              style: cardStyles[focusedCard.id] ??
                                  const CardVisualStyle(),
                              holderName: state.user.name.toUpperCase(),
                              displayCurrency: state.displayCurrency,
                              languageCode: state.user.languageCode,
                              monthlySpentInCardCurrency:
                                  state.monthlySpendingForCard(focusedCard),
                              hideAmounts: privacyMode,
                              isId: isId,
                              canDelete: state.cards.length > 1,
                              freezeLabel:
                                  focusedCard.isFrozen ? s.unfreeze : s.freeze,
                              detailsLabel: s.details,
                              settingsLabel: isId ? 'Desain' : 'Design',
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
                              onDeleted: () {
                                if (mounted) {
                                  setState(() => _focusedCardId = null);
                                }
                              },
                            )
                          : SingleChildScrollView(
                              key: const ValueKey('physical_stack_mode'),
                              physics: const BouncingScrollPhysics(),
                              padding:
                                  const EdgeInsets.fromLTRB(20, 4, 20, 124),
                              child: Column(
                                key: const ValueKey('deck_column'),
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  _AppleWalletCardDeck(
                                    key: widget.glassWalletKey,
                                    cards: state.cards,
                                    cardStyles: cardStyles,
                                    holderName: state.user.name.toUpperCase(),
                                    displayCurrency: state.displayCurrency,
                                    languageCode: state.user.languageCode,
                                    hideAmounts: privacyMode,
                                    onTapCard: (card) {
                                      AstralithHaptics.light();
                                      setState(() => _focusedCardId = card.id);
                                    },
                                  ),
                                  const SizedBox(height: 16),
                                  Center(
                                    child: Text(
                                      isId
                                          ? 'Ketuk kartu untuk melihat detail 3D, desain & riwayat'
                                          : 'Tap any card for 3D view, custom design & history',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        color: p.inkTertiary,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ))
                      : SingleChildScrollView(
                          key: const ValueKey('glass_pocket_mode'),
                          physics: const BouncingScrollPhysics(),
                          padding: const EdgeInsets.fromLTRB(20, 6, 20, 124),
                          child: AstralithGlassWallet(
                            key: widget.glassWalletKey,
                            cards: state.cards,
                            cardStyles: cardStyles,
                            totalActiveBalance: state.totalActiveBalance,
                            displayCurrency: state.displayCurrency,
                            languageCode: state.user.languageCode,
                            hideAmounts: privacyMode,
                            totalBalanceLabel: s.totalBalance,
                            freezeLabel: s.freeze,
                            unfreezeLabel: s.unfreeze,
                            detailsLabel: s.details,
                            limitLabel: isId ? 'Desain' : 'Design',
                            pullHintLabel: isId
                                ? 'Geser atau ketuk untuk buka Stack'
                                : 'Pull or tap to open Stack',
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
                              setState(() {
                                _focusedCardId = null;
                                _viewMode = 0;
                              });
                            },
                          ),
                        ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  void _showCardToolsMenuSheet({
    required BuildContext context,
    required bool isId,
    required bool autoTrackActive,
    required int pendingCount,
  }) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      useSafeArea: true,
      builder: (sheetCtx) {
        final sp = AstralithPalette.of(sheetCtx);
        return Container(
          decoration: BoxDecoration(
            color: sp.surface,
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(AstralithTheme.sheetRadius),
            ),
            border: Border(top: BorderSide(color: sp.borderStrong)),
          ),
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 26),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: sp.borderStrong,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                isId ? 'Fitur Kartu' : 'Card Tools',
                style: TextStyle(
                  color: sp.ink,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.3,
                ),
              ),
              const SizedBox(height: 12),
              _CardToolTile(
                icon: AwesomeIcon.autoTrack,
                accent: autoTrackActive
                    ? sp.positiveGreen
                    : AstralithColors.astralViolet,
                title: isId
                    ? 'Auto-Catat Notifikasi'
                    : 'Auto-Track Notifications',
                subtitle: autoTrackActive
                    ? (pendingCount > 0
                        ? (isId
                            ? 'Aktif · $pendingCount transaksi menunggu'
                            : 'Active · $pendingCount pending')
                        : (isId
                            ? 'Aktif · Bank, E-Wallet & Investasi'
                            : 'Active · Bank, E-Wallet & Invest'))
                    : (isId
                        ? 'Catat otomatis transaksi dari notifikasi'
                        : 'Auto-log transactions from notifications'),
                badgeText: pendingCount > 0
                    ? '$pendingCount'
                    : (autoTrackActive ? (isId ? 'AKTIF' : 'ON') : null),
                badgeColor: pendingCount > 0
                    ? AstralithColors.novaCoral
                    : sp.positiveGreen,
                palette: sp,
                onTap: () {
                  Navigator.of(sheetCtx).pop();
                  showModalBottomSheet<void>(
                    context: context,
                    isScrollControlled: true,
                    useSafeArea: true,
                    backgroundColor: Colors.transparent,
                    builder: (_) => const AutoTrackSheet(),
                  );
                },
              ),
              const SizedBox(height: 8),
              _CardToolTile(
                icon: AwesomeIcon.nfcWave,
                accent:
                    _nfcEnabled ? sp.positiveGreen : AstralithColors.skyCyan,
                title: isId ? 'NFC e-Money Tap' : 'NFC Tap Scanner',
                subtitle: _nfcEnabled
                    ? (isId
                        ? 'NFC siap · Tempel kartu e-Money/Flazz'
                        : 'NFC ready · Tap contactless card')
                    : (isId
                        ? 'Baca & kelola kartu e-Money via NFC'
                        : 'Scan & manage contactless cards'),
                palette: sp,
                onTap: () {
                  Navigator.of(sheetCtx).pop();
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
              const SizedBox(height: 8),
              _CardToolTile(
                icon: AwesomeIcon.qrCode,
                accent: AstralithColors.solarYellowDeep,
                title: isId ? 'QRIS & Vault' : 'QRIS & Code Vault',
                subtitle: isId
                    ? 'Simpan QRIS, rekening & kode pembayaran'
                    : 'Store QRIS & quick payment codes',
                palette: sp,
                onTap: () {
                  Navigator.of(sheetCtx).pop();
                  Navigator.of(context).push(
                    AstralithPageRoute(
                      builder: (_) => const QrVaultScreen(),
                    ),
                  );
                },
              ),
            ],
          ),
        );
      },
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
      builder: (_) => _CardDesignSheet(card: card),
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

    final p = AstralithPalette.of(context);
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: p.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AstralithTheme.sheetRadius),
        ),
      ),
      builder: (sheetCtx) {
        final sp = AstralithPalette.of(sheetCtx);
        return DraggableScrollableSheet(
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
                      color: sp.borderStrong,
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
                        style: TextStyle(
                          color: sp.ink,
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
                            size: 24,
                            bareOnCard: true,
                            tintColor: sp.ink,
                            surfaceColor: sp.surface,
                          );
                        }
                        return Text(
                          state.displayCurrency,
                          style: AstralithTheme.numericStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: sp.inkSecondary,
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
                  color: sp.ink,
                  decimalColor: sp.inkSecondary,
                ),
                const SizedBox(height: 8),
                Text(
                  '${state.strings.spending}: ${CurrencyFormatter.formatInline(spentDisplay, currency: state.displayCurrency, languageCode: state.user.languageCode, compact: true)}',
                  style: TextStyle(
                    color: sp.inkSecondary,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 18),
                Divider(color: sp.divider),
                const SizedBox(height: 8),
                Expanded(
                  child: cardTxs.isEmpty
                      ? Center(
                          child: Text(
                            state.strings.noTransactions,
                            style: TextStyle(color: sp.inkSecondary),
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
                                      style: TextStyle(
                                        color: sp.ink,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    subtitle: Text(
                                      '${state.strings.categoryLabel(tx.category)} · ${DateFormat('HH:mm').format(tx.createdAt)}',
                                      style: TextStyle(
                                        color: sp.inkSecondary,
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
                                            ? sp.positiveGreen
                                            : sp.ink,
                                      ),
                                    ),
                                  ),
                                );
                                if (k < j - 1) {
                                  rows.add(
                                    Divider(
                                      height: 1,
                                      indent: 56,
                                      color: sp.divider,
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
        );
      },
    );
  }
}

/// Icon-only animated switcher between Stack (overlapping layers) & Pocket (wallet).
class _AnimatedViewModeIconButton extends StatelessWidget {
  const _AnimatedViewModeIconButton({
    required this.isPocketMode,
    required this.palette,
    required this.tooltip,
    required this.onTap,
  });

  final bool isPocketMode;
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
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 280),
              switchInCurve: Curves.easeOutBack,
              switchOutCurve: Curves.easeIn,
              transitionBuilder: (child, anim) => RotationTransition(
                turns: Tween<double>(begin: 0.85, end: 1.0).animate(anim),
                child: ScaleTransition(scale: anim, child: child),
              ),
              child: Icon(
                isPocketMode
                    ? Icons.layers_rounded
                    : Icons.account_balance_wallet_rounded,
                key: ValueKey(isPocketMode ? 'icon_stack' : 'icon_pocket'),
                size: 18,
                color: palette.ink,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CardToolsMenuButton extends StatelessWidget {
  const _CardToolsMenuButton({
    super.key,
    required this.isAutoTrackActive,
    required this.pendingCount,
    required this.palette,
    required this.tooltip,
    required this.onTap,
  });

  final bool isAutoTrackActive;
  final int pendingCount;
  final AstralithPalette palette;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Material(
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
                  border: Border.all(
                    color: isAutoTrackActive
                        ? palette.positiveGreen.withOpacity(0.55)
                        : palette.border,
                  ),
                ),
                alignment: Alignment.center,
                child: Icon(
                  Icons.more_horiz_rounded,
                  size: 20,
                  color: palette.ink,
                ),
              ),
            ),
          ),
          if (pendingCount > 0)
            Positioned(
              right: -2,
              top: -2,
              child: Container(
                constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
                padding: const EdgeInsets.symmetric(horizontal: 4),
                decoration: BoxDecoration(
                  color: AstralithColors.novaCoral,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: palette.bg, width: 1.4),
                ),
                alignment: Alignment.center,
                child: Text(
                  pendingCount > 9 ? '9+' : '$pendingCount',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 9.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            )
          else if (isAutoTrackActive)
            Positioned(
              right: 2,
              top: 2,
              child: Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: palette.positiveGreen,
                  shape: BoxShape.circle,
                  border: Border.all(color: palette.bg, width: 1.2),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _CardToolTile extends StatelessWidget {
  const _CardToolTile({
    required this.icon,
    required this.accent,
    required this.title,
    required this.subtitle,
    required this.palette,
    required this.onTap,
    this.badgeText,
    this.badgeColor,
  });

  final AwesomeIcon icon;
  final Color accent;
  final String title;
  final String subtitle;
  final AstralithPalette palette;
  final VoidCallback onTap;
  final String? badgeText;
  final Color? badgeColor;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: palette.surfaceElevated,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: accent.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(13),
                ),
                alignment: Alignment.center,
                child: AstralithIcon(icon, size: 19, color: accent),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        color: palette.ink,
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: palette.inkSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              if (badgeText != null) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: (badgeColor ?? accent).withOpacity(0.18),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    badgeText!,
                    style: TextStyle(
                      color: badgeColor ?? accent,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ] else ...[
                const SizedBox(width: 6),
                AstralithIcon(
                  AwesomeIcon.arrowRight,
                  size: 14,
                  color: palette.inkTertiary,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Animated Apple Wallet-style Vertical Overlapping Physical Card Stack Deck.
class _AppleWalletCardDeck extends StatelessWidget {
  const _AppleWalletCardDeck({
    super.key,
    required this.cards,
    required this.cardStyles,
    required this.holderName,
    required this.displayCurrency,
    required this.languageCode,
    required this.hideAmounts,
    required this.onTapCard,
  });

  final List<WalletCard> cards;
  final Map<String, CardVisualStyle> cardStyles;
  final String holderName;
  final String displayCurrency;
  final String languageCode;
  final bool hideAmounts;
  final ValueChanged<WalletCard> onTapCard;

  @override
  Widget build(BuildContext context) {
    if (cards.isEmpty) return const SizedBox.shrink();
    const double cardHeight = 206.0;
    const double peekStep = 68.0;
    final double totalHeight = cardHeight + ((cards.length - 1) * peekStep);

    return SizedBox(
      height: totalHeight,
      child: Stack(
        clipBehavior: Clip.none,
        children: List.generate(cards.length, (i) {
          final card = cards[i];
          final isFront = i == cards.length - 1;
          final style = cardStyles[card.id] ?? const CardVisualStyle();

          return Positioned(
            top: i * peekStep,
            left: 0,
            right: 0,
            height: cardHeight,
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0.0, end: 1.0),
              duration: Duration(milliseconds: 340 + (i * 70).clamp(0, 420)),
              curve: Curves.easeOutCubic,
              builder: (_, v, child) {
                return Opacity(
                  opacity: v.clamp(0.0, 1.0),
                  child: Transform.translate(
                    offset: Offset(0, (1 - v) * 26),
                    child: Transform.scale(
                      scale: 0.96 + (v * 0.04),
                      child: child,
                    ),
                  ),
                );
              },
              child: PhysicalWalletCard(
                card: card,
                style: style,
                holderName: holderName,
                displayCurrency: displayCurrency,
                languageCode: languageCode,
                hideAmounts: hideAmounts,
                height: cardHeight,
                isStackedPeek: !isFront,
                enable3DTilt: isFront,
                enableShimmer: isFront,
                onTap: () => onTapCard(card),
              ),
            ),
          );
        }),
      ),
    );
  }
}

/// Focused Card Panel when tapping a card from the Physical Stack Deck:
/// 1. Live 3D Physical Card Preview
/// 2. Remaining Limit + 3 Primary Actions (Bekukan · Desain · Detail) + Active toggle
/// 3. Inline Card Settings (Ubah Nama, Saldo Kartu, Mata Uang, Batas Bulanan + Simpan)
/// 4. Bottom Destructive Delete Card button with confirmation AlertDialog.
class _FocusedWalletCardPanel extends ConsumerStatefulWidget {
  const _FocusedWalletCardPanel({
    super.key,
    required this.card,
    required this.style,
    required this.holderName,
    required this.displayCurrency,
    required this.languageCode,
    required this.monthlySpentInCardCurrency,
    required this.hideAmounts,
    required this.isId,
    required this.canDelete,
    required this.freezeLabel,
    required this.detailsLabel,
    required this.settingsLabel,
    required this.onBackToStack,
    required this.onFreeze,
    required this.onDetails,
    required this.onSettings,
    required this.onToggleActive,
    required this.onDeleted,
  });

  final WalletCard card;
  final CardVisualStyle style;
  final String holderName;
  final String displayCurrency;
  final String languageCode;
  final double monthlySpentInCardCurrency;
  final bool hideAmounts;
  final bool isId;
  final bool canDelete;
  final String freezeLabel;
  final String detailsLabel;
  final String settingsLabel;
  final VoidCallback onBackToStack;
  final VoidCallback onFreeze;
  final VoidCallback onDetails;
  final VoidCallback onSettings;
  final VoidCallback onToggleActive;
  final VoidCallback onDeleted;

  @override
  ConsumerState<_FocusedWalletCardPanel> createState() =>
      _FocusedWalletCardPanelState();
}

class _FocusedWalletCardPanelState
    extends ConsumerState<_FocusedWalletCardPanel>
    with WidgetsBindingObserver {
  late TextEditingController _nameCtrl;
  late TextEditingController _balanceCtrl;
  late TextEditingController _limitCtrl;
  late String _selectedCurrency;
  bool _saving = false;
  bool _showSpendingDropdown = false;
  bool _showSettingsDropdown = false;
  bool _keyboardOpen = false;

  void _onPreviewFieldChanged() {
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _nameCtrl = TextEditingController();
    _balanceCtrl = TextEditingController();
    _limitCtrl = TextEditingController();
    _syncControllersFromCard(widget.card);
    _nameCtrl.addListener(_onPreviewFieldChanged);
    _balanceCtrl.addListener(_onPreviewFieldChanged);
  }

  @override
  void didChangeMetrics() {
    if (!mounted) return;
    final view = View.maybeOf(context);
    if (view == null) return;
    final kbHeight = view.viewInsets.bottom / view.devicePixelRatio;
    final open = kbHeight > 80;
    if (open != _keyboardOpen) {
      setState(() => _keyboardOpen = open);
    }
  }

  @override
  void didUpdateWidget(covariant _FocusedWalletCardPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.card.id != widget.card.id ||
        oldWidget.card.balance != widget.card.balance ||
        oldWidget.card.monthlyLimit != widget.card.monthlyLimit ||
        oldWidget.card.currency != widget.card.currency ||
        oldWidget.card.label != widget.card.label ||
        oldWidget.displayCurrency != widget.displayCurrency) {
      _syncControllersFromCard(widget.card);
    }
  }

  void _syncControllersFromCard(WalletCard card) {
    _selectedCurrency = card.currency.toUpperCase();
    _nameCtrl.text = card.label;
    final balDisplay = CurrencyFormatter.convert(
      amount: card.balance,
      fromCurrency: card.currency,
      toCurrency: widget.displayCurrency,
    );
    _balanceCtrl.text = ThousandsSeparatorInputFormatter.formatInitial(
      balDisplay,
      isIdr: widget.displayCurrency == 'IDR',
    );
    if (card.monthlyLimit != null && card.monthlyLimit! > 0) {
      final limDisplay = CurrencyFormatter.convert(
        amount: card.monthlyLimit!,
        fromCurrency: card.currency,
        toCurrency: widget.displayCurrency,
      );
      _limitCtrl.text = ThousandsSeparatorInputFormatter.formatInitial(
        limDisplay,
        isIdr: widget.displayCurrency == 'IDR',
      );
    } else {
      _limitCtrl.text = '';
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _nameCtrl.removeListener(_onPreviewFieldChanged);
    _balanceCtrl.removeListener(_onPreviewFieldChanged);
    _nameCtrl.dispose();
    _balanceCtrl.dispose();
    _limitCtrl.dispose();
    super.dispose();
  }

  Future<void> _saveInlineSettings() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final newName = _nameCtrl.text.trim().isEmpty
          ? widget.card.label
          : _nameCtrl.text.trim();
      final newBalance = ThousandsSeparatorInputFormatter.parse(
        _balanceCtrl.text,
      );
      final newLimit = ThousandsSeparatorInputFormatter.parse(
        _limitCtrl.text,
      );
      await ref.read(astralithProvider.notifier).updateCardSettings(
            cardId: widget.card.id,
            label: newName,
            colorTheme: widget.card.colorTheme,
            currency: _selectedCurrency,
            balanceDisplayCurrency: newBalance,
            monthlyLimitDisplayCurrency: newLimit,
          );
      AstralithHaptics.success();
      if (!mounted) return;
      FocusScope.of(context).unfocus();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 2),
          content: Text(
            widget.isId
                ? 'Pengaturan kartu berhasil disimpan'
                : 'Card settings saved',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _confirmDeleteCard(AstralithPalette p) async {
    AstralithHaptics.medium();
    if (!widget.canDelete) {
      await showDialog<void>(
        context: context,
        builder: (dialogCtx) => AlertDialog(
          backgroundColor: p.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
            side: BorderSide(color: p.borderStrong),
          ),
          title: Text(
            widget.isId ? 'Tidak Bisa Menghapus' : 'Cannot Delete Card',
            style: TextStyle(color: p.ink, fontWeight: FontWeight.w800),
          ),
          content: Text(
            widget.isId
                ? 'Kamu harus memiliki minimal 1 kartu aktif di Astralith.'
                : 'You must keep at least 1 active card in Astralith.',
            style: TextStyle(color: p.inkSecondary, fontSize: 13.5),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogCtx).pop(),
              child: Text(
                widget.isId ? 'Mengerti' : 'Got it',
                style: TextStyle(
                  color: p.ink,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      );
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: p.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: p.borderStrong),
        ),
        title: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: AstralithColors.errorRed.withOpacity(0.14),
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: const AstralithIcon(
                AwesomeIcon.trash,
                size: 16,
                color: AstralithColors.errorRed,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                widget.isId ? 'Hapus Kartu?' : 'Delete Card?',
                style: TextStyle(
                  color: p.ink,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
        content: Text(
          widget.isId
              ? 'Yakin ingin menghapus kartu "${widget.card.label}"? Kartu akan dihapus permanen dari daftar dompet, sementara riwayat transaksimu tetap tersimpan.'
              : 'Delete "${widget.card.label}" permanently from your wallets? Your transaction history will remain intact.',
          style: TextStyle(
            color: p.inkSecondary,
            fontSize: 13.5,
            height: 1.45,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(false),
            child: Text(
              widget.isId ? 'Batal' : 'Cancel',
              style: TextStyle(
                color: p.inkSecondary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(dialogCtx).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AstralithColors.errorRed,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: Text(
              widget.isId ? 'Hapus Kartu' : 'Delete Card',
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    AstralithHaptics.success();
    await ref.read(astralithProvider.notifier).deleteCard(widget.card.id);
    await ref.read(cardDesignProvider.notifier).removeStyle(widget.card.id);
    widget.onDeleted();
  }

  @override
  Widget build(BuildContext context) {
    final p = AstralithPalette.of(context);
    final view = View.maybeOf(context);
    final keyboardOpen = _keyboardOpen ||
        (view != null &&
            (view.viewInsets.bottom / view.devicePixelRatio) > 80);

    final dispSpent = CurrencyFormatter.convert(
      amount: widget.monthlySpentInCardCurrency,
      fromCurrency: widget.card.currency,
      toCurrency: widget.displayCurrency,
    );
    final dispLimit = widget.card.monthlyLimit != null
        ? CurrencyFormatter.convert(
            amount: widget.card.monthlyLimit!,
            fromCurrency: widget.card.currency,
            toCurrency: widget.displayCurrency,
          )
        : null;
    final limitRatio = (dispLimit != null && dispLimit > 0)
        ? (dispSpent / dispLimit).clamp(0.0, 1.0)
        : 0.0;
    final remainingLimit = (dispLimit != null && dispLimit > 0)
        ? (dispLimit - dispSpent).clamp(0.0, double.infinity)
        : null;

    String fmt(double v) => widget.hideAmounts
        ? PrivacyModeService.maskedAmount(widget.displayCurrency)
        : CurrencyFormatter.formatInline(
            v,
            currency: widget.displayCurrency,
            languageCode: widget.languageCode,
            compact: true,
          );

    // Live 3D card preview synced with inline name/balance/currency edits
    final typedName = _nameCtrl.text.trim();
    final parsedBalDisplay =
        ThousandsSeparatorInputFormatter.parse(_balanceCtrl.text);
    final previewBalInCardCurrency = parsedBalDisplay != null
        ? CurrencyFormatter.convert(
            amount: parsedBalDisplay,
            fromCurrency: widget.displayCurrency,
            toCurrency: _selectedCurrency,
          )
        : widget.card.balance;
    final previewCard = widget.card.copyWith(
      label: typedName.isEmpty ? widget.card.label : typedName,
      balance: previewBalInCardCurrency,
      currency: _selectedCurrency,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // PINNED TOP: Back pill + Interactive 3D Physical Hero Card
        // Stays visible at all times while expanding Spending or Card Settings!
        Padding(
          padding: EdgeInsets.fromLTRB(20, 2, 20, keyboardOpen ? 6 : 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!keyboardOpen) ...[
                Row(
                  children: [
                    TextButton.icon(
                      onPressed: widget.onBackToStack,
                      icon: AstralithIcon(
                        AwesomeIcon.arrowLeft,
                        size: 15,
                        color: p.ink,
                      ),
                      label: Text(
                        widget.isId ? 'Semua Kartu' : 'All Cards',
                        style: TextStyle(
                          color: p.ink,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        backgroundColor: p.surface,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18),
                          side: BorderSide(color: p.border),
                        ),
                      ),
                    ),
                    const Spacer(),
                    if (widget.card.isFrozen)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: AstralithColors.skyCyan.withOpacity(0.16),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const AstralithIcon(
                              AwesomeIcon.snow,
                              size: 12,
                              color: AstralithColors.skyCyan,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              widget.isId ? 'Dibekukan' : 'Frozen',
                              style: const TextStyle(
                                color: AstralithColors.skyCyan,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
              ],
              PhysicalWalletCard(
                card: previewCard,
                style: widget.style,
                holderName: widget.holderName,
                displayCurrency: widget.displayCurrency,
                languageCode: widget.languageCode,
                hideAmounts: widget.hideAmounts,
                height: keyboardOpen ? 152 : 196,
                enable3DTilt: true,
                enableShimmer: true,
                onTap: widget.onDetails,
              ),
            ],
          ),
        ),

        Divider(height: 1, color: p.divider),

        // SCROLLABLE CONTROLS BELOW THE PINNED 3D CARD
        Expanded(
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: EdgeInsets.fromLTRB(20, 12, 20, keyboardOpen ? 48 : 156),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Primary Quick Actions: Bekukan · Desain · Detail
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: p.surface,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: p.border),
                    boxShadow: p.cardShadow,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: _FocusedActionBtn(
                          icon: AwesomeIcon.snow,
                          label: widget.freezeLabel,
                          palette: p,
                          accent: widget.card.isFrozen
                              ? AstralithColors.skyCyan
                              : p.ink,
                          onTap: widget.onFreeze,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _FocusedActionBtn(
                          icon: AwesomeIcon.palette,
                          label: widget.settingsLabel,
                          palette: p,
                          accent: AstralithColors.solarYellowDeep,
                          onTap: widget.onSettings,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _FocusedActionBtn(
                          icon: AwesomeIcon.receipt,
                          label: widget.detailsLabel,
                          palette: p,
                          accent: p.ink,
                          onTap: widget.onDetails,
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 12),

                // DROPDOWN 1: Pengeluaran / Sisa Limit Bulan Ini
                Container(
                  decoration: BoxDecoration(
                    color: p.surface,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(
                      color:
                          _showSpendingDropdown ? p.borderStrong : p.border,
                    ),
                    boxShadow: p.cardShadow,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      InkWell(
                        borderRadius: BorderRadius.circular(22),
                        onTap: () {
                          AstralithHaptics.light();
                          setState(
                            () => _showSpendingDropdown =
                                !_showSpendingDropdown,
                          );
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 14,
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Flexible(
                                          child: Text(
                                            remainingLimit != null
                                                ? (widget.isId
                                                    ? 'Sisa Limit Bulan Ini'
                                                    : 'Remaining Limit')
                                                : (widget.isId
                                                    ? 'Pengeluaran Bulan Ini'
                                                    : 'Spent This Month'),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              color: p.ink,
                                              fontSize: 14,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                        if (dispLimit != null &&
                                            dispLimit > 0) ...[
                                          const SizedBox(width: 7),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 7,
                                              vertical: 2,
                                            ),
                                            decoration: BoxDecoration(
                                              color: (limitRatio >= 0.85
                                                      ? AstralithColors.errorRed
                                                      : p.positiveGreen)
                                                  .withOpacity(0.16),
                                              borderRadius:
                                                  BorderRadius.circular(9),
                                            ),
                                            child: Text(
                                              '${(limitRatio * 100).round()}%',
                                              style: TextStyle(
                                                color: limitRatio >= 0.85
                                                    ? AstralithColors.errorRed
                                                    : p.positiveGreen,
                                                fontSize: 10.5,
                                                fontWeight: FontWeight.w800,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      fmt(remainingLimit ?? dispSpent),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AstralithTheme.numericStyle(
                                        fontSize: 14.5,
                                        fontWeight: FontWeight.w800,
                                        color: p.inkSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              AnimatedRotation(
                                turns: _showSpendingDropdown ? 0.5 : 0.0,
                                duration: const Duration(milliseconds: 220),
                                child: Icon(
                                  Icons.keyboard_arrow_down_rounded,
                                  size: 22,
                                  color: p.inkSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      AnimatedCrossFade(
                        duration: const Duration(milliseconds: 240),
                        sizeCurve: Curves.easeOutCubic,
                        crossFadeState: _showSpendingDropdown
                            ? CrossFadeState.showSecond
                            : CrossFadeState.showFirst,
                        firstChild: const SizedBox.shrink(),
                        secondChild: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Divider(height: 1, color: p.divider),
                            Padding(
                              padding:
                                  const EdgeInsets.fromLTRB(16, 12, 16, 14),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    fmt(remainingLimit ?? dispSpent),
                                    style: AstralithTheme.numericStyle(
                                      fontSize: 23,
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
                                        valueColor:
                                            AlwaysStoppedAnimation<Color>(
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
                                          '${fmt(dispSpent)} ${widget.isId ? 'terpakai' : 'used'}',
                                          style: TextStyle(
                                            color: p.inkSecondary,
                                            fontSize: 11.5,
                                          ),
                                        ),
                                        const Spacer(),
                                        Text(
                                          '${widget.isId ? 'dari' : 'of'} ${fmt(dispLimit)}',
                                          style: TextStyle(
                                            color: p.inkSecondary,
                                            fontSize: 11.5,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ] else ...[
                                    const SizedBox(height: 4),
                                    Text(
                                      widget.isId
                                          ? 'Belum ada batas bulanan — atur di Pengaturan Kartu.'
                                          : 'No monthly limit set — configure in Card Settings.',
                                      style: TextStyle(
                                        color: p.inkTertiary,
                                        fontSize: 11.5,
                                      ),
                                    ),
                                  ],
                                  const SizedBox(height: 12),
                                  Divider(height: 1, color: p.divider),
                                  const SizedBox(height: 6),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          widget.isId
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
                                        value: widget.card.isActive,
                                        activeColor: p.positiveGreen,
                                        onChanged: (_) =>
                                            widget.onToggleActive(),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 12),

                // DROPDOWN 2: Pengaturan Kartu (Nama, Saldo, Mata Uang, Batas Bulanan)
                Container(
                  decoration: BoxDecoration(
                    color: p.surface,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(
                      color:
                          _showSettingsDropdown ? p.borderStrong : p.border,
                    ),
                    boxShadow: p.cardShadow,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      InkWell(
                        borderRadius: BorderRadius.circular(22),
                        onTap: () {
                          AstralithHaptics.light();
                          setState(
                            () => _showSettingsDropdown =
                                !_showSettingsDropdown,
                          );
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 14,
                          ),
                          child: Row(
                            children: [
                              AstralithIcon(
                                AwesomeIcon.settings,
                                size: 17,
                                color: p.inkSecondary,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      widget.isId
                                          ? 'Pengaturan Kartu'
                                          : 'Card Settings',
                                      style: AstralithTheme.displayStyle(
                                        color: p.ink,
                                        fontSize: 14.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const SizedBox(height: 1),
                                    Text(
                                      widget.isId
                                          ? 'Nama, saldo, $_selectedCurrency & batas bulanan'
                                          : 'Name, balance, $_selectedCurrency & monthly limit',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: p.inkSecondary,
                                        fontSize: 11.5,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              AnimatedRotation(
                                turns: _showSettingsDropdown ? 0.5 : 0.0,
                                duration: const Duration(milliseconds: 220),
                                child: Icon(
                                  Icons.keyboard_arrow_down_rounded,
                                  size: 22,
                                  color: p.inkSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      AnimatedCrossFade(
                        duration: const Duration(milliseconds: 240),
                        sizeCurve: Curves.easeOutCubic,
                        crossFadeState: _showSettingsDropdown
                            ? CrossFadeState.showSecond
                            : CrossFadeState.showFirst,
                        firstChild: const SizedBox.shrink(),
                        secondChild: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Divider(height: 1, color: p.divider),
                            Padding(
                              padding:
                                  const EdgeInsets.fromLTRB(16, 14, 16, 16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  // 1. Ubah Nama Kartu
                                  _SheetTextField(
                                    controller: _nameCtrl,
                                    label: widget.isId
                                        ? 'Ubah Nama Kartu'
                                        : 'Card Name',
                                    hint: 'BCA, Mandiri, GoPay, DANA...',
                                    textInputAction: TextInputAction.next,
                                  ),
                                  const SizedBox(height: 10),

                                  // 2. Saldo Kartu
                                  _SheetTextField(
                                    controller: _balanceCtrl,
                                    label:
                                        '${widget.isId ? 'Saldo Kartu' : 'Card Balance'} (${widget.displayCurrency})',
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                      decimal: true,
                                    ),
                                    textInputAction: TextInputAction.next,
                                    inputFormatters: const [
                                      ThousandsSeparatorInputFormatter(),
                                    ],
                                  ),
                                  Padding(
                                    padding:
                                        const EdgeInsets.fromLTRB(4, 5, 4, 12),
                                    child: Text(
                                      widget.isId
                                          ? 'Penyesuaian saldo langsung — tidak memengaruhi statistik pengeluaran/pemasukan bulan ini.'
                                          : 'Direct balance adjustment — does not affect monthly spending or income stats.',
                                      style: TextStyle(
                                        color: p.inkTertiary,
                                        fontSize: 11,
                                        height: 1.35,
                                      ),
                                    ),
                                  ),

                                  // 3. Nilai Mata Uang
                                  Text(
                                    widget.isId
                                        ? 'Nilai Mata Uang Kartu'
                                        : 'Card Currency',
                                    style: TextStyle(
                                      color: p.inkSecondary,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 7),
                                  Row(
                                    children: [
                                      for (final cur in const [
                                        ('IDR', 'IDR · Rupiah (Rp)'),
                                        ('USD', 'USD · Dollar (\$)'),
                                      ])
                                        Expanded(
                                          child: Padding(
                                            padding: EdgeInsets.only(
                                              right: cur.$1 == 'IDR' ? 4 : 0,
                                              left: cur.$1 == 'USD' ? 4 : 0,
                                            ),
                                            child: GestureDetector(
                                              onTap: () {
                                                AstralithHaptics.light();
                                                setState(
                                                  () => _selectedCurrency =
                                                      cur.$1,
                                                );
                                              },
                                              child: AnimatedContainer(
                                                duration: const Duration(
                                                  milliseconds: 180,
                                                ),
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 10,
                                                  vertical: 11,
                                                ),
                                                decoration: BoxDecoration(
                                                  color:
                                                      _selectedCurrency ==
                                                              cur.$1
                                                          ? p.pillActiveBg
                                                          : p.surfaceElevated,
                                                  borderRadius:
                                                      BorderRadius.circular(14),
                                                  border: Border.all(
                                                    color:
                                                        _selectedCurrency ==
                                                                cur.$1
                                                            ? Colors.transparent
                                                            : p.border,
                                                  ),
                                                ),
                                                alignment: Alignment.center,
                                                child: Text(
                                                  cur.$2,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                    color:
                                                        _selectedCurrency ==
                                                                cur.$1
                                                            ? p.pillActiveInk
                                                            : p.ink,
                                                    fontSize: 12,
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: 12),

                                  // 4. Batas Bulanan
                                  _SheetTextField(
                                    controller: _limitCtrl,
                                    label:
                                        '${widget.isId ? 'Batas Bulanan' : 'Monthly Limit'} (${widget.displayCurrency})',
                                    hint: widget.isId
                                        ? 'Kosongkan jika tanpa batas'
                                        : 'Optional',
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                      decimal: true,
                                    ),
                                    textInputAction: TextInputAction.done,
                                    inputFormatters: const [
                                      ThousandsSeparatorInputFormatter(),
                                    ],
                                  ),
                                  const SizedBox(height: 14),

                                  ElevatedButton(
                                    onPressed:
                                        _saving ? null : _saveInlineSettings,
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: p.pillActiveBg,
                                      foregroundColor: p.pillActiveInk,
                                      elevation: 0,
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 14,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(16),
                                      ),
                                    ),
                                    child: Text(
                                      _saving
                                          ? (widget.isId
                                              ? 'Menyimpan...'
                                              : 'Saving...')
                                          : (widget.isId
                                              ? 'Simpan Perubahan'
                                              : 'Save Changes'),
                                      style: const TextStyle(
                                        fontSize: 14.5,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 12),

                // Bottom Destructive Delete Card Button with Confirmation Alert
                Material(
                  color: AstralithColors.errorRed
                      .withOpacity(p.isDark ? 0.12 : 0.08),
                  borderRadius: BorderRadius.circular(20),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(20),
                    onTap: () => _confirmDeleteCard(p),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        vertical: 14,
                        horizontal: 16,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: AstralithColors.errorRed.withOpacity(0.35),
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const AstralithIcon(
                            AwesomeIcon.trash,
                            size: 17,
                            color: AstralithColors.errorRed,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            widget.isId ? 'Hapus Kartu' : 'Delete Card',
                            style: const TextStyle(
                              color: AstralithColors.errorRed,
                              fontSize: 14.5,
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

/// Simple, Fast & Cool Add Card Sheet with Live Interactive 3D Physical Card Preview
/// and 1-Tap Custom Physical Design Studio (Finish, Palette, EMV Chip, Network).
class _AddCardSheet extends ConsumerStatefulWidget {
  const _AddCardSheet();

  @override
  ConsumerState<_AddCardSheet> createState() => _AddCardSheetState();
}

class _AddCardSheetState extends ConsumerState<_AddCardSheet> {
  final _labelCtrl = TextEditingController();
  final _balanceCtrl = TextEditingController();
  final _limitCtrl = TextEditingController();
  final _lastFourCtrl = TextEditingController();

  CardColorTheme _theme = CardColorTheme.blue;
  CardVisualStyle _style = const CardVisualStyle();
  int _brandTabIndex = 3; // Default to Bank (most iconic physical cards), easy 1-tap to E-Wallet/Tunai/Crypto
  WalletBrand? _matchedBrand;
  bool _showMoreOptions = false;
  bool _showDesignStudio = false;
  String? _validationError;

  @override
  void initState() {
    super.initState();
    _labelCtrl.addListener(_onInputChanged);
    _balanceCtrl.addListener(_onInputChanged);
    _lastFourCtrl.addListener(_onInputChanged);
  }

  void _onInputChanged() {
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
        _style = _style.copyWith(
          paletteId: CardPalettePreset.autoId,
          chipStyle: CardChipStyle.none,
        );
      } else {
        _style = _style.copyWith(
          paletteId: CardPalettePreset.autoId,
          chipStyle: _style.chipStyle == CardChipStyle.none
              ? CardChipStyle.gold
              : _style.chipStyle,
        );
      }
    });
  }

  @override
  void dispose() {
    _labelCtrl.removeListener(_onInputChanged);
    _balanceCtrl.removeListener(_onInputChanged);
    _lastFourCtrl.removeListener(_onInputChanged);
    _labelCtrl.dispose();
    _balanceCtrl.dispose();
    _limitCtrl.dispose();
    _lastFourCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = AstralithPalette.of(context);
    final state = ref.watch(astralithProvider).valueOrNull;
    if (state == null) return const SizedBox.shrink();

    final s = state.strings;
    final isId = state.user.languageCode == 'id';
    final media = MediaQuery.of(context);
    final isCompact = media.size.width < 365;
    final keyboardOpen = media.viewInsets.bottom > 0;

    final category = WalletBrandCategory.values[_brandTabIndex];
    final presets = WalletBrandRegistry.byCategory(category);
    final isCashMode = category == WalletBrandCategory.cash ||
        _matchedBrand?.category == WalletBrandCategory.cash;

    final parsedBal =
        ThousandsSeparatorInputFormatter.parse(_balanceCtrl.text) ?? 0.0;
    final previewCard = WalletCard(
      id: 'preview_${_labelCtrl.text}',
      userId: state.user.id,
      label: _labelCtrl.text.trim().isEmpty
          ? (isCashMode
              ? (isId ? 'Uang Tunai' : 'Cash Wallet')
              : 'BCA / GoPay / DANA')
          : _labelCtrl.text.trim(),
      lastFour: _lastFourCtrl.text.trim(),
      colorTheme: _theme,
      balance: parsedBal,
      currency: state.displayCurrency,
      isFrozen: false,
      isActive: true,
      createdAt: DateTime.now(),
    );

    return Align(
      alignment: Alignment.bottomCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 520,
          maxHeight: media.size.height * 0.92,
        ),
        child: Container(
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(AstralithTheme.sheetRadius),
            ),
            border: Border(top: BorderSide(color: p.borderStrong)),
          ),
          child: SafeArea(
            top: false,
            child: SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              physics: const BouncingScrollPhysics(),
              padding: EdgeInsets.fromLTRB(
                isCompact ? 16 : 20,
                12,
                isCompact ? 16 : 20,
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
                        color: p.borderStrong,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Minimal Header
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          isId ? 'Tambah Kartu Baru' : s.addWallet,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: p.ink,
                            fontSize: 19,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.3,
                          ),
                        ),
                      ),
                      Material(
                        color: p.surfaceElevated,
                        shape: const CircleBorder(),
                        child: InkWell(
                          customBorder: const CircleBorder(),
                          onTap: () {
                            AstralithHaptics.light();
                            Navigator.of(context).pop();
                          },
                          child: SizedBox(
                            width: 34,
                            height: 34,
                            child: Center(
                              child: AstralithIcon(
                                AwesomeIcon.closeCircle,
                                size: 18,
                                color: p.inkSecondary,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  // LIVE 3D PHYSICAL CARD PREVIEW — auto-compacts when keyboard opens
                  // so card name & balance inputs are ALWAYS immediately visible above keyboard!
                  AnimatedCrossFade(
                    duration: const Duration(milliseconds: 220),
                    sizeCurve: Curves.easeOutCubic,
                    crossFadeState: keyboardOpen
                        ? CrossFadeState.showSecond
                        : CrossFadeState.showFirst,
                    firstChild: Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: PhysicalWalletCard(
                        card: previewCard,
                        style: _style,
                        holderName: state.user.name.toUpperCase(),
                        displayCurrency: state.displayCurrency,
                        languageCode: state.user.languageCode,
                        height: 196,
                        enable3DTilt: true,
                        enableShimmer: true,
                      ),
                    ),
                    secondChild: Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _CompactCardPreviewBar(
                        label: previewCard.label,
                        balanceText: CurrencyFormatter.formatInline(
                          parsedBal,
                          currency: state.displayCurrency,
                          languageCode: state.user.languageCode,
                        ),
                        brand: _matchedBrand,
                        fallbackColor: _theme.primary,
                        palette: p,
                      ),
                    ),
                  ),

                  // 1-Tap Category Pills: Bank | E-Wallet | Tunai | Crypto
                  SmoothSegmentedControl(
                    isLightSurface: !p.isDark,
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
                          _selectPresetBrand(cashBrand);
                        }
                      });
                    },
                  ),
                  const SizedBox(height: 10),

                  // Horizontal 1-Tap Brand Presets (clean chips!)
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
                              horizontal: 11,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              gradient: selected
                                  ? LinearGradient(colors: b.gradient)
                                  : null,
                              color: selected ? null : p.surfaceElevated,
                              borderRadius: BorderRadius.circular(18),
                              border: selected
                                  ? null
                                  : Border.all(color: p.border),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                WalletBrandBadge(
                                  brand: b,
                                  size: 16,
                                  bareOnCard: true,
                                  tintColor: selected ? b.foreground : p.ink,
                                  surfaceColor: selected
                                      ? b.primary
                                      : p.surfaceElevated,
                                ),
                                if (b.svgAsset == null ||
                                    WalletBrandBadge.isIconOnlySvg(b.id)) ...[
                                  const SizedBox(width: 6),
                                  Text(
                                    b.displayName,
                                    style: TextStyle(
                                      color: selected ? b.foreground : p.ink,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Simple Essential Inputs: Card Name + Initial Balance
                  _SheetTextField(
                    controller: _labelCtrl,
                    label: isCashMode
                        ? (isId ? 'Nama Dompet Tunai' : 'Cash Wallet Name')
                        : (isId ? 'Nama Kartu / Bank' : s.cardLabel),
                    hint: 'BCA, Mandiri, GoPay, DANA, Jago...',
                    textInputAction: TextInputAction.next,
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
                  const SizedBox(height: 10),

                  _SheetTextField(
                    controller: _balanceCtrl,
                    label: '${s.initialBalance} (${state.displayCurrency})',
                    hint: '0',
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    textInputAction: TextInputAction.done,
                    inputFormatters: const [ThousandsSeparatorInputFormatter()],
                  ),

                  const SizedBox(height: 12),

                  // Collapsible Custom Design Studio Toggle + Optional Limit Toggle
                  Row(
                    children: [
                      Expanded(
                        child: _ToggleSectionPill(
                          icon: AwesomeIcon.palette,
                          label: isId ? 'Kustom Desain' : 'Custom Design',
                          expanded: _showDesignStudio,
                          palette: p,
                          onTap: () {
                            AstralithHaptics.light();
                            setState(
                              () => _showDesignStudio = !_showDesignStudio,
                            );
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _ToggleSectionPill(
                          icon: AwesomeIcon.settings,
                          label: isId ? 'Limit & 4 Digit' : 'Limit & Digits',
                          expanded: _showMoreOptions,
                          palette: p,
                          onTap: () {
                            AstralithHaptics.light();
                            setState(
                              () => _showMoreOptions = !_showMoreOptions,
                            );
                          },
                        ),
                      ),
                    ],
                  ),

                  AnimatedCrossFade(
                    duration: const Duration(milliseconds: 240),
                    sizeCurve: Curves.easeOutCubic,
                    crossFadeState: _showDesignStudio
                        ? CrossFadeState.showSecond
                        : CrossFadeState.showFirst,
                    firstChild: const SizedBox.shrink(),
                    secondChild: Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: _CardDesignCustomizerPanel(
                        style: _style,
                        isId: isId,
                        palette: p,
                        onChanged: (next) => setState(() => _style = next),
                      ),
                    ),
                  ),

                  AnimatedCrossFade(
                    duration: const Duration(milliseconds: 240),
                    sizeCurve: Curves.easeOutCubic,
                    crossFadeState: _showMoreOptions
                        ? CrossFadeState.showSecond
                        : CrossFadeState.showFirst,
                    firstChild: const SizedBox.shrink(),
                    secondChild: Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Row(
                        children: [
                          Expanded(
                            flex: 3,
                            child: _SheetTextField(
                              controller: _limitCtrl,
                              label: isId
                                  ? 'Limit Bulanan (opsional)'
                                  : 'Monthly Limit',
                              hint: '0',
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                decimal: true,
                              ),
                              inputFormatters: const [
                                ThousandsSeparatorInputFormatter(),
                              ],
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            flex: 2,
                            child: _SheetTextField(
                              controller: _lastFourCtrl,
                              label: isId ? '4 Digit Akhir' : 'Last 4',
                              hint: '4821',
                              keyboardType: TextInputType.number,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                                LengthLimitingTextInputFormatter(4),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 18),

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
                              ? 'Masukkan nama kartu atau pilih preset di atas.'
                              : 'Enter a card name or pick a preset above.';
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
                      AstralithHaptics.success();
                      final createdId =
                          await ref.read(astralithProvider.notifier).addCard(
                                label: label,
                                lastFour: _lastFourCtrl.text.trim(),
                                colorTheme: _theme,
                                initialBalanceDisplayCurrency: bal,
                                monthlyLimitDisplayCurrency: lim,
                              );
                      if (createdId != null) {
                        await ref
                            .read(cardDesignProvider.notifier)
                            .setStyle(createdId, _style);
                      }
                      if (context.mounted) Navigator.of(context).pop();
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: p.pillActiveBg,
                      foregroundColor: p.pillActiveInk,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 15),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                      ),
                    ),
                    child: Text(
                      isCashMode
                          ? (isId ? 'Simpan Dompet Tunai' : 'Save Cash Wallet')
                          : (isId ? 'Tambahkan Kartu' : s.createWallet),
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

/// Dedicated Card Design Studio Sheet (100% focused on visual appearance:
/// Color Palette, Texture/Material Finish, EMV Chip Style & Authentic Card Network Logo).
class _CardDesignSheet extends ConsumerStatefulWidget {
  const _CardDesignSheet({required this.card});

  final WalletCard card;

  @override
  ConsumerState<_CardDesignSheet> createState() => _CardDesignSheetState();
}

class _CardDesignSheetState extends ConsumerState<_CardDesignSheet> {
  late CardVisualStyle _style;

  @override
  void initState() {
    super.initState();
    _style = ref.read(cardDesignProvider)[widget.card.id] ??
        const CardVisualStyle();
  }

  @override
  Widget build(BuildContext context) {
    final p = AstralithPalette.of(context);
    final state = ref.watch(astralithProvider).valueOrNull;
    if (state == null) return const SizedBox.shrink();
    final isId = state.user.languageCode == 'id';
    final media = MediaQuery.of(context);

    return Align(
      alignment: Alignment.bottomCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 520,
          maxHeight: media.size.height * 0.92,
        ),
        child: Container(
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(AstralithTheme.sheetRadius),
            ),
            border: Border(top: BorderSide(color: p.borderStrong)),
          ),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // PINNED TOP: Grab Handle + Header + Live 3D Physical Card Preview
                // Never scrolls away while picking color, texture, chip, or Visa/MC logo!
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 14),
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
                      const SizedBox(height: 12),

                      // Header: Desain Kartu + Reset + Close
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  isId ? 'Desain Kartu' : 'Card Design Studio',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AstralithTheme.displayStyle(
                                    color: p.ink,
                                    fontSize: 19,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  widget.card.label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: p.inkSecondary,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Material(
                            color: p.surfaceElevated,
                            borderRadius: BorderRadius.circular(14),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(14),
                              onTap: () {
                                AstralithHaptics.light();
                                setState(
                                  () => _style = const CardVisualStyle(),
                                );
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 11,
                                  vertical: 7,
                                ),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(color: p.border),
                                ),
                                child: Text(
                                  'Reset',
                                  style: TextStyle(
                                    color: p.inkSecondary,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Material(
                            color: p.surfaceElevated,
                            shape: const CircleBorder(),
                            child: InkWell(
                              customBorder: const CircleBorder(),
                              onTap: () {
                                AstralithHaptics.light();
                                Navigator.of(context).pop();
                              },
                              child: SizedBox(
                                width: 34,
                                height: 34,
                                child: Center(
                                  child: AstralithIcon(
                                    AwesomeIcon.closeCircle,
                                    size: 18,
                                    color: p.inkSecondary,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),

                      // Pinned Live 3D Physical Card Preview
                      PhysicalWalletCard(
                        card: widget.card,
                        style: _style,
                        holderName: state.user.name.toUpperCase(),
                        displayCurrency: state.displayCurrency,
                        languageCode: state.user.languageCode,
                        height: 192,
                        enable3DTilt: true,
                        enableShimmer: true,
                      ),
                    ],
                  ),
                ),

                Divider(height: 1, color: p.divider),

                // SCROLLABLE MIDDLE: Collapsible Dropdown Customizer Controls
                Flexible(
                  child: SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
                    child: _CardDesignCustomizerPanel(
                      style: _style,
                      isId: isId,
                      palette: p,
                      onChanged: (next) => setState(() => _style = next),
                    ),
                  ),
                ),

                // PINNED BOTTOM: Save Design CTA
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 18),
                  child: ElevatedButton(
                    onPressed: () async {
                      AstralithHaptics.success();
                      await ref
                          .read(cardDesignProvider.notifier)
                          .setStyle(widget.card.id, _style);
                      if (context.mounted) Navigator.of(context).pop();
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: p.pillActiveBg,
                      foregroundColor: p.pillActiveInk,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 15),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                      ),
                    ),
                    child: Text(
                      isId ? 'Simpan Desain' : 'Save Design',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ToggleSectionPill extends StatelessWidget {
  const _ToggleSectionPill({
    required this.icon,
    required this.label,
    required this.expanded,
    required this.palette,
    required this.onTap,
  });

  final AwesomeIcon icon;
  final String label;
  final bool expanded;
  final AstralithPalette palette;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: expanded ? palette.pillActiveBg : palette.surfaceElevated,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: expanded ? Colors.transparent : palette.border,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AstralithIcon(
                icon,
                size: 14,
                color: expanded ? palette.pillActiveInk : palette.ink,
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: expanded ? palette.pillActiveInk : palette.ink,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Upgraded Physical Card Customizer Studio with collapsible dropdown
/// accordion sections so the live 3D card stays clearly visible at all times.
class _CardDesignCustomizerPanel extends StatefulWidget {
  const _CardDesignCustomizerPanel({
    required this.style,
    required this.isId,
    required this.palette,
    required this.onChanged,
  });

  final CardVisualStyle style;
  final bool isId;
  final AstralithPalette palette;
  final ValueChanged<CardVisualStyle> onChanged;

  static IconData _iconForFinish(CardFinish f) => switch (f) {
        CardFinish.brand => Icons.auto_awesome_rounded,
        CardFinish.abstractWaves => Icons.waves_rounded,
        CardFinish.topographic => Icons.terrain_rounded,
        CardFinish.auroraMesh => Icons.blur_on_rounded,
        CardFinish.matte => Icons.texture_rounded,
        CardFinish.brushedMetal => Icons.gradient_rounded,
        CardFinish.frostedGlass => Icons.lens_blur_rounded,
        CardFinish.carbon => Icons.grid_4x4_rounded,
        CardFinish.holographic => Icons.flare_rounded,
      };

  @override
  State<_CardDesignCustomizerPanel> createState() =>
      _CardDesignCustomizerPanelState();
}

class _CardDesignCustomizerPanelState
    extends State<_CardDesignCustomizerPanel> {
  int? _openSection = 0; // Default to Color dropdown open; tap to switch/close

  void _toggleSection(int index) {
    AstralithHaptics.light();
    setState(() {
      _openSection = _openSection == index ? null : index;
    });
  }

  CardPalettePreset get _activePreset {
    for (final preset in CardPalettePreset.presets) {
      if (preset.id == widget.style.paletteId) return preset;
    }
    return CardPalettePreset.presets.first;
  }

  @override
  Widget build(BuildContext context) {
    final style = widget.style;
    final isId = widget.isId;
    final palette = widget.palette;
    final activePreset = _activePreset;
    final isAutoColor = activePreset.id == CardPalettePreset.autoId;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 1. Dropdown: Warna Kartu
        _DesignDropdownSection(
          title: isId ? 'Warna Kartu' : 'Card Color',
          expanded: _openSection == 0,
          palette: palette,
          onTap: () => _toggleSection(0),
          trailingPreview: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 16,
                height: 16,
                decoration: BoxDecoration(
                  gradient: isAutoColor
                      ? null
                      : LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: activePreset.gradient,
                        ),
                  color: isAutoColor ? palette.surface : null,
                  shape: BoxShape.circle,
                  border: Border.all(color: palette.borderStrong),
                ),
                alignment: Alignment.center,
                child: isAutoColor
                    ? Icon(
                        Icons.auto_fix_high_rounded,
                        size: 10,
                        color: palette.ink,
                      )
                    : null,
              ),
              const SizedBox(width: 6),
              Text(
                activePreset.label(isId),
                style: TextStyle(
                  color: palette.inkSecondary,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          child: SizedBox(
            height: 62,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              itemCount: CardPalettePreset.presets.length,
              separatorBuilder: (_, __) => const SizedBox(width: 10),
              itemBuilder: (_, idx) {
                final preset = CardPalettePreset.presets[idx];
                final active = style.paletteId == preset.id;
                final isAuto = preset.id == CardPalettePreset.autoId;
                return GestureDetector(
                  onTap: () {
                    AstralithHaptics.light();
                    widget.onChanged(style.copyWith(paletteId: preset.id));
                  },
                  child: SizedBox(
                    width: 48,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            gradient: isAuto
                                ? null
                                : LinearGradient(
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                    colors: preset.gradient,
                                  ),
                            color: isAuto
                                ? (active
                                    ? palette.pillActiveBg
                                    : palette.surface)
                                : null,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color:
                                  active ? palette.ink : palette.borderStrong,
                              width: active ? 2.4 : 1.0,
                            ),
                            boxShadow: active
                                ? [
                                    BoxShadow(
                                      color: (isAuto
                                              ? palette.ink
                                              : preset.gradient.first)
                                          .withOpacity(0.28),
                                      blurRadius: 8,
                                      offset: const Offset(0, 3),
                                    ),
                                  ]
                                : null,
                          ),
                          alignment: Alignment.center,
                          child: isAuto
                              ? Icon(
                                  Icons.auto_fix_high_rounded,
                                  size: 17,
                                  color: active
                                      ? palette.pillActiveInk
                                      : palette.ink,
                                )
                              : active
                                  ? Icon(
                                      Icons.check_rounded,
                                      size: 18,
                                      color: preset.foreground,
                                    )
                                  : null,
                        ),
                        const SizedBox(height: 5),
                        Text(
                          preset.label(isId),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: active ? palette.ink : palette.inkSecondary,
                            fontSize: 10.5,
                            fontWeight:
                                active ? FontWeight.w800 : FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),

        const SizedBox(height: 9),

        // 2. Dropdown: Tekstur & Material
        _DesignDropdownSection(
          title: isId ? 'Tekstur & Material' : 'Material Finish',
          expanded: _openSection == 1,
          palette: palette,
          onTap: () => _toggleSection(1),
          trailingPreview: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                _CardDesignCustomizerPanel._iconForFinish(style.finish),
                size: 14,
                color: palette.inkSecondary,
              ),
              const SizedBox(width: 5),
              Text(
                style.finish.label(isId),
                style: TextStyle(
                  color: palette.inkSecondary,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          child: GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: CardFinish.values.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              childAspectRatio: 2.55,
            ),
            itemBuilder: (_, idx) {
              final f = CardFinish.values[idx];
              final active = style.finish == f;
              return GestureDetector(
                onTap: () {
                  AstralithHaptics.light();
                  widget.onChanged(style.copyWith(finish: f));
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 170),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  decoration: BoxDecoration(
                    color: active ? palette.pillActiveBg : palette.surface,
                    borderRadius: BorderRadius.circular(13),
                    border: Border.all(
                      color: active ? Colors.transparent : palette.border,
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        _CardDesignCustomizerPanel._iconForFinish(f),
                        size: 14,
                        color: active
                            ? palette.pillActiveInk
                            : palette.inkSecondary,
                      ),
                      const SizedBox(width: 5),
                      Flexible(
                        child: Text(
                          f.label(isId),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color:
                                active ? palette.pillActiveInk : palette.ink,
                            fontSize: 11.2,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),

        const SizedBox(height: 9),

        // 3. Dropdown: Chip Kartu
        _DesignDropdownSection(
          title: isId ? 'Chip Kartu' : 'EMV Chip',
          expanded: _openSection == 2,
          palette: palette,
          onTap: () => _toggleSection(2),
          trailingPreview: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (style.chipStyle != CardChipStyle.none) ...[
                PhysicalEmvChip(
                  chipStyle: style.chipStyle,
                  width: 18,
                  height: 13,
                ),
                const SizedBox(width: 6),
              ],
              Text(
                style.chipStyle == CardChipStyle.none
                    ? (isId ? 'Tanpa' : 'None')
                    : style.chipStyle.label(isId),
                style: TextStyle(
                  color: palette.inkSecondary,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          child: Row(
            children: [
              for (int i = 0; i < CardChipStyle.values.length; i++) ...[
                if (i > 0) const SizedBox(width: 8),
                Expanded(
                  child: Builder(
                    builder: (_) {
                      final c = CardChipStyle.values[i];
                      final active = style.chipStyle == c;
                      return GestureDetector(
                        onTap: () {
                          AstralithHaptics.light();
                          widget.onChanged(style.copyWith(chipStyle: c));
                        },
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 170),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 9,
                          ),
                          decoration: BoxDecoration(
                            color: active
                                ? palette.pillActiveBg
                                : palette.surface,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: active
                                  ? Colors.transparent
                                  : palette.border,
                            ),
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              SizedBox(
                                height: 18,
                                child: Center(
                                  child: c == CardChipStyle.none
                                      ? Icon(
                                          Icons.block_rounded,
                                          size: 16,
                                          color: active
                                              ? palette.pillActiveInk
                                              : palette.inkSecondary,
                                        )
                                      : PhysicalEmvChip(
                                          chipStyle: c,
                                          width: 24,
                                          height: 17,
                                        ),
                                ),
                              ),
                              const SizedBox(height: 5),
                              Text(
                                c == CardChipStyle.none
                                    ? (isId ? 'Tanpa' : 'None')
                                    : c.label(isId),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: active
                                      ? palette.pillActiveInk
                                      : palette.ink,
                                  fontSize: 10.8,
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
              ],
            ],
          ),
        ),

        const SizedBox(height: 9),

        // 4. Dropdown: Jaringan Kartu (Authentic VISA SVG, Mastercard, GPN, Debit)
        _DesignDropdownSection(
          title: isId ? 'Jaringan Kartu' : 'Card Network',
          expanded: _openSection == 3,
          palette: palette,
          onTap: () => _toggleSection(3),
          trailingPreview: switch (style.networkBadge) {
            CardNetworkBadge.visa => CardNetworkMark(
                badge: CardNetworkBadge.visa,
                foreground:
                    palette.isDark ? Colors.white : const Color(0xFF1434CB),
                scale: 0.65,
              ),
            CardNetworkBadge.mastercard => CardNetworkMark(
                badge: CardNetworkBadge.mastercard,
                foreground: palette.inkSecondary,
                scale: 0.62,
              ),
            _ => Text(
                style.networkBadge.label(isId),
                style: TextStyle(
                  color: palette.inkSecondary,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
          },
          child: GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: CardNetworkBadge.values.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              childAspectRatio: 2.15,
            ),
            itemBuilder: (_, idx) {
              final n = CardNetworkBadge.values[idx];
              final active = style.networkBadge == n;
              final fg = active ? palette.pillActiveInk : palette.ink;
              return GestureDetector(
                onTap: () {
                  AstralithHaptics.light();
                  widget.onChanged(style.copyWith(networkBadge: n));
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 170),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: active ? palette.pillActiveBg : palette.surface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: active ? Colors.transparent : palette.border,
                    ),
                  ),
                  alignment: Alignment.center,
                  child: switch (n) {
                    CardNetworkBadge.visa => CardNetworkMark(
                        badge: CardNetworkBadge.visa,
                        foreground: active
                            ? palette.pillActiveInk
                            : (palette.isDark
                                ? Colors.white
                                : const Color(0xFF1434CB)),
                        scale: 0.92,
                      ),
                    CardNetworkBadge.mastercard => CardNetworkMark(
                        badge: CardNetworkBadge.mastercard,
                        foreground: fg,
                        scale: 0.85,
                      ),
                    CardNetworkBadge.gpn => CardNetworkMark(
                        badge: CardNetworkBadge.gpn,
                        foreground: fg,
                        scale: 1.0,
                      ),
                    CardNetworkBadge.debit => CardNetworkMark(
                        badge: CardNetworkBadge.debit,
                        foreground: fg,
                        scale: 1.0,
                      ),
                    CardNetworkBadge.auto => Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.auto_awesome_rounded,
                            size: 13,
                            color: fg,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            n.label(isId),
                            style: TextStyle(
                              color: fg,
                              fontSize: 11.2,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    CardNetworkBadge.none => Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.block_rounded,
                            size: 13,
                            color: active
                                ? palette.pillActiveInk
                                : palette.inkSecondary,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            n.label(isId),
                            style: TextStyle(
                              color: fg,
                              fontSize: 11.2,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                  },
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _DesignDropdownSection extends StatelessWidget {
  const _DesignDropdownSection({
    required this.title,
    required this.expanded,
    required this.palette,
    required this.onTap,
    required this.trailingPreview,
    required this.child,
  });

  final String title;
  final bool expanded;
  final AstralithPalette palette;
  final VoidCallback onTap;
  final Widget trailingPreview;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      decoration: BoxDecoration(
        color: palette.surfaceElevated,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: expanded ? palette.borderStrong : palette.border,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: palette.ink,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  trailingPreview,
                  const SizedBox(width: 6),
                  AnimatedRotation(
                    turns: expanded ? 0.5 : 0.0,
                    duration: const Duration(milliseconds: 200),
                    child: Icon(
                      Icons.keyboard_arrow_down_rounded,
                      size: 20,
                      color: palette.inkSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
          AnimatedCrossFade(
            duration: const Duration(milliseconds: 220),
            sizeCurve: Curves.easeOutCubic,
            crossFadeState:
                expanded ? CrossFadeState.showSecond : CrossFadeState.showFirst,
            firstChild: const SizedBox.shrink(),
            secondChild: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Divider(height: 1, color: palette.divider),
                Padding(
                  padding: const EdgeInsets.fromLTRB(13, 12, 13, 13),
                  child: child,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CompactCardPreviewBar extends StatelessWidget {
  const _CompactCardPreviewBar({
    required this.label,
    required this.balanceText,
    required this.brand,
    required this.fallbackColor,
    required this.palette,
  });

  final String label;
  final String balanceText;
  final WalletBrand? brand;
  final Color fallbackColor;
  final AstralithPalette palette;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: palette.surfaceElevated,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: palette.border),
      ),
      child: Row(
        children: [
          if (brand != null)
            WalletBrandBadge(
              brand: brand!,
              size: 24,
              bareOnCard: true,
              tintColor: palette.ink,
              surfaceColor: palette.surfaceElevated,
            )
          else
            Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                color: fallbackColor.withOpacity(0.22),
                borderRadius: BorderRadius.circular(8),
              ),
              alignment: Alignment.center,
              child: AstralithIcon(
                AwesomeIcon.wallet,
                size: 14,
                color: fallbackColor,
              ),
            ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AstralithTheme.displayStyle(
                color: palette.ink,
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            balanceText,
            maxLines: 1,
            style: AstralithTheme.numericStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: palette.inkSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _SheetTextField extends StatefulWidget {
  const _SheetTextField({
    required this.controller,
    required this.label,
    this.hint,
    this.keyboardType,
    this.textInputAction,
    this.inputFormatters,
  });

  final TextEditingController controller;
  final String label;
  final String? hint;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final List<TextInputFormatter>? inputFormatters;

  @override
  State<_SheetTextField> createState() => _SheetTextFieldState();
}

class _SheetTextFieldState extends State<_SheetTextField> {
  final FocusNode _focusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(_onFocusChanged);
  }

  void _onFocusChanged() {
    if (_focusNode.hasFocus) {
      Future<void>.delayed(const Duration(milliseconds: 240), () {
        if (!mounted || !_focusNode.hasFocus) return;
        Scrollable.ensureVisible(
          context,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          alignment: 0.35,
        );
      });
    }
  }

  @override
  void dispose() {
    _focusNode.removeListener(_onFocusChanged);
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = AstralithPalette.of(context);
    return TextField(
      controller: widget.controller,
      focusNode: _focusNode,
      keyboardType: widget.keyboardType,
      textInputAction: widget.textInputAction,
      inputFormatters: widget.inputFormatters,
      scrollPadding: const EdgeInsets.only(bottom: 130),
      style: TextStyle(
        color: p.ink,
        fontSize: 15,
        fontWeight: FontWeight.w600,
      ),
      decoration: InputDecoration(
        labelText: widget.label,
        hintText: widget.hint,
        counterText: '',
        labelStyle: TextStyle(color: p.inkSecondary),
        hintStyle: TextStyle(color: p.inkTertiary),
        filled: true,
        fillColor: p.surfaceElevated,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: p.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: p.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: p.ink, width: 1.5),
        ),
      ),
    );
  }
}
