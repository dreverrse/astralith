import 'dart:math';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import '../../../core/theme/astralith_colors.dart';
import '../../../core/theme/astralith_theme.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/utils/haptics.dart';
import '../../../core/utils/wallet_brand_registry.dart';
import '../../../core/widgets/astralith_icon.dart';
import '../../../core/widgets/astralith_money_text.dart';
import '../../../core/widgets/wallet_brand_badge.dart';
import '../../../data/models/wallet_card.dart';
import '../../../services/card_design_service.dart';
import '../../../services/card_skin_catalog_service.dart';
import '../../../services/privacy_mode_service.dart';
import 'card_skin_backdrop.dart';
import 'physical_wallet_card.dart';

/// Interactive "Astralith Glass Wallet" Component (PRD v1.11.0)
///
/// Visual architecture:
/// 1. Outer Wallet Backplate: 36dp squircle, dark matte charcoal (#1A1A1D),
///    subtle outer border & elevation, muted grey (#8E8E93) "Wallet" top-center title.
/// 2. Fanned Card Stack: 3-4 peeking cards with 1.5dp crisp white borders, 20dp radius,
///    vivid Royal Blue-Cyan / White-Coral / Mint gradients, top-left badge icon,
///    and organic rotations (+14°, -3°, 0°).
/// 3. Frosted Glass Front Pocket: Covers ~60% bottom with real-time BackdropFilter blur,
///    rgba(35, 35, 40, 0.55) dark acrylic base, 20% white top specular highlight,
///    and soft 3D molded inner shadow.
/// 4. Centered Balance Typography: 14sp Regular 75% white label + 34sp Bold tabular
///    balance with solid #FFFFFF integer & 50% white decimals.
///
/// Interactions:
/// - Tap a peeking card -> Spring physics (damping ratio 0.75) slides card up out of
///   the pocket, dims other cards, updates displayed balance, and reveals quick actions
///   (Freeze, Card Details, Limit).
/// - Tap or pull down on the frosted glass pocket -> expands to vertical Card Stack View.
class AstralithGlassWallet extends StatefulWidget {
  const AstralithGlassWallet({
    super.key,
    required this.cards,
    required this.totalActiveBalance,
    required this.displayCurrency,
    required this.languageCode,
    required this.totalBalanceLabel,
    required this.freezeLabel,
    required this.unfreezeLabel,
    required this.detailsLabel,
    required this.limitLabel,
    required this.pullHintLabel,
    required this.tapCardHintLabel,
    required this.onFreezeCard,
    required this.onCardDetails,
    required this.onCardLimit,
    required this.onExpandToStack,
    this.hideAmounts = false,
    this.cardStyles = const {},
  });

  final List<WalletCard> cards;
  final double totalActiveBalance;
  final String displayCurrency;
  final String languageCode;
  final bool hideAmounts;
  final Map<String, CardVisualStyle> cardStyles;
  final String totalBalanceLabel;
  final String freezeLabel;
  final String unfreezeLabel;
  final String detailsLabel;
  final String limitLabel;
  final String pullHintLabel;
  final String tapCardHintLabel;
  final ValueChanged<WalletCard> onFreezeCard;
  final ValueChanged<WalletCard> onCardDetails;
  final ValueChanged<WalletCard> onCardLimit;
  final VoidCallback onExpandToStack;

  @override
  State<AstralithGlassWallet> createState() => _AstralithGlassWalletState();
}

class _AstralithGlassWalletState extends State<AstralithGlassWallet>
    with TickerProviderStateMixin {
  String? _selectedCardId;
  late final AnimationController _cardSpringCtrl;
  late final AnimationController _pocketDragCtrl;
  double _pocketDragOffset = 0.0;

  /// Critically tuned spring with exact damping ratio 0.75 per PRD.
  static final SpringDescription _cardSpring =
      SpringDescription.withDampingRatio(
    mass: 1.0,
    stiffness: 260.0,
    ratio: 0.75,
  );

  @override
  void initState() {
    super.initState();
    _cardSpringCtrl = AnimationController.unbounded(vsync: this, value: 0.0);
    _pocketDragCtrl = AnimationController.unbounded(vsync: this, value: 0.0)
      ..addListener(() {
        setState(() {
          _pocketDragOffset = _pocketDragCtrl.value;
        });
      });
  }

  @override
  void dispose() {
    _cardSpringCtrl.dispose();
    _pocketDragCtrl.dispose();
    super.dispose();
  }

  void _animateCardSelection(double target) {
    final sim = SpringSimulation(
      _cardSpring,
      _cardSpringCtrl.value,
      target,
      _cardSpringCtrl.velocity,
    );
    _cardSpringCtrl.animateWith(sim);
  }

  void _onTapCard(WalletCard card) {
    AstralithHaptics.light();
    if (_selectedCardId == card.id) {
      setState(() => _selectedCardId = null);
      _animateCardSelection(0.0);
    } else {
      final wasAlreadyOpen = _selectedCardId != null;
      setState(() => _selectedCardId = card.id);
      if (wasAlreadyOpen) {
        // Gentle re-bounce when switching from one selected card to another
        _cardSpringCtrl.value = 0.35;
      }
      _animateCardSelection(1.0);
    }
  }

  void _clearSelection() {
    if (_selectedCardId == null) return;
    AstralithHaptics.light();
    setState(() => _selectedCardId = null);
    _animateCardSelection(0.0);
  }

  void _springPocketBack() {
    final sim = SpringSimulation(
      _cardSpring,
      _pocketDragOffset,
      0.0,
      0.0,
    );
    _pocketDragCtrl.animateWith(sim);
  }

  void _onPocketVerticalDragUpdate(DragUpdateDetails details) {
    _pocketDragCtrl.stop();
    final next = (_pocketDragOffset + details.delta.dy).clamp(0.0, 72.0);
    setState(() => _pocketDragOffset = next);
  }

  void _onPocketVerticalDragEnd(DragEndDetails details) {
    final velocity = details.primaryVelocity ?? 0.0;
    if (_pocketDragOffset >= 32.0 || velocity > 320.0) {
      AstralithHaptics.medium();
      _springPocketBack();
      widget.onExpandToStack();
    } else {
      _springPocketBack();
    }
  }

  /// Auto-matches E-Wallet, Digital Bank & Crypto Wallet official brand gradients first,
  /// falling back to vivid PRD Glass Wallet gradients (Mint, White-Coral, Royal Blue-Cyan, Gold).
  static _VividCardStyle _vividStyleForSlot(
    int slotIndex,
    WalletCard card,
    WalletBrand? brand,
  ) {
    if (card.isFrozen) {
      return const _VividCardStyle(
        gradient: [Color(0xFFD6EEF8), Color(0xFF6BA6C9), Color(0xFF3E6F91)],
        foreground: Color(0xFF0E1D28),
        badgeBg: Color(0x380E1D28),
      );
    }
    if (brand != null) {
      return _VividCardStyle(
        gradient: brand.gradient,
        foreground: brand.foreground,
        badgeBg: brand.foreground.withOpacity(0.18),
      );
    }
    switch (slotIndex % 4) {
      case 0:
        // Front card: Mint Emerald vivid gradient
        return const _VividCardStyle(
          gradient: [Color(0xFF53F2BE), Color(0xFF22D3A0), Color(0xFF0C9E74)],
          foreground: Color(0xFF09241B),
          badgeBg: Color(0x2809241B),
        );
      case 1:
        // Middle card: White-Coral / Peach vivid gradient
        return const _VividCardStyle(
          gradient: [Color(0xFFFFF5F0), Color(0xFFFFB199), Color(0xFFFF6E61)],
          foreground: Color(0xFF2B1210),
          badgeBg: Color(0x222B1210),
        );
      case 2:
        // Back card: Royal Blue-Cyan vivid gradient
        return const _VividCardStyle(
          gradient: [Color(0xFF295BFF), Color(0xFF2B95FF), Color(0xFF42E8FF)],
          foreground: Color(0xFFFFFFFF),
          badgeBg: Color(0x30FFFFFF),
        );
      default:
        // 4th card: Solar Gold-Amber vivid gradient
        return const _VividCardStyle(
          gradient: [Color(0xFFFFF1A8), Color(0xFFFAD02C), Color(0xFFE58A17)],
          foreground: Color(0xFF221A05),
          badgeBg: Color(0x24221A05),
        );
    }
  }

  static AwesomeIcon _iconForCard(WalletCard card) {
    final l = card.label.toLowerCase();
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

  /// Exact organic rotation angles per PRD:
  /// - Back card (slot 2): +14° clockwise
  /// - Middle card (slot 1): -3° counter-clockwise
  /// - Front card (slot 0): 0° straight
  /// - Optional 4th card (slot 3): -10° counter-clockwise
  static double _rotationRadForSlot(int slotIndex) {
    switch (slotIndex) {
      case 0:
        return 0.0;
      case 1:
        return -3.0 * pi / 180.0;
      case 2:
        return 14.0 * pi / 180.0;
      default:
        return -10.0 * pi / 180.0;
    }
  }

  static double _baseTopForSlot(int slotIndex, double walletHeight) {
    final pocketTop = walletHeight * 0.42;
    switch (slotIndex) {
      case 0:
        return pocketTop - 52.0; // Front Mint card peeks ~52px clearly showing top-left badge
      case 1:
        return pocketTop - 80.0; // Middle White-Coral card peeks ~80px
      case 2:
        return pocketTop - 106.0; // Back Royal Blue-Cyan card peeks ~106px
      default:
        return pocketTop - 118.0; // 4th card peeks cleanly at the back
    }
  }

  static double _horizontalOffsetForSlot(int slotIndex) {
    switch (slotIndex) {
      case 0:
        return 0.0;
      case 1:
        return -5.0;
      case 2:
        return 14.0;
      default:
        return -14.0;
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = AstralithPalette.of(context);
    final visibleCards = widget.cards.take(4).toList();
    final selectedCard = _selectedCardId == null
        ? null
        : widget.cards.cast<WalletCard?>().firstWhere(
              (c) => c?.id == _selectedCardId,
              orElse: () => null,
            );

    final shownAmount = selectedCard != null
        ? CurrencyFormatter.convert(
            amount: selectedCard.balance,
            fromCurrency: selectedCard.currency,
            toCurrency: widget.displayCurrency,
          )
        : widget.totalActiveBalance;

    final shownLabel =
        selectedCard != null ? selectedCard.label : widget.totalBalanceLabel;

    final drawOrder = <int>[
      for (int i = visibleCards.length - 1; i >= 0; i--) i,
    ];
    final selectedSlot = selectedCard != null
        ? visibleCards.indexWhere((c) => c.id == selectedCard.id)
        : -1;
    if (selectedSlot != -1) {
      drawOrder.remove(selectedSlot);
      drawOrder.add(selectedSlot);
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // 1. OUTER WALLET BACKPLATE (Adapts cleanly to Dark OLED & Light Mode)
        LayoutBuilder(
          builder: (context, constraints) {
            final walletWidth = constraints.maxWidth.clamp(280.0, 390.0);
            final walletHeight = (walletWidth * 1.08).clamp(360.0, 404.0);
            final pocketHeight = walletHeight * 0.58;

            return Center(
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onTap: _clearSelection,
                child: Container(
                  width: walletWidth,
                  height: walletHeight,
                  decoration: BoxDecoration(
                    color: p.isDark
                        ? const Color(0xFF18181C)
                        : const Color(0xFFE7E9F0),
                    borderRadius: BorderRadius.circular(36),
                    border: Border.all(
                      color: p.isDark
                          ? Colors.white.withOpacity(0.11)
                          : Colors.black.withOpacity(0.07),
                      width: 1.2,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: p.isDark
                            ? const Color(0x78000000)
                            : const Color(0x22000000),
                        blurRadius: 28,
                        offset: const Offset(0, 14),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(35),
                    child: AnimatedBuilder(
                      animation: _cardSpringCtrl,
                      builder: (context, _) {
                        final springVal = _cardSpringCtrl.value;

                        return Stack(
                          clipBehavior: Clip.hardEdge,
                          children: [
                            // Subtle top-to-bottom matte backplate depth
                            Positioned.fill(
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: p.isDark
                                        ? const [
                                            Color(0xFF202024),
                                            Color(0xFF1A1A1D),
                                            Color(0xFF141417),
                                          ]
                                        : const [
                                            Color(0xFFEDF0F6),
                                            Color(0xFFE3E7F0),
                                            Color(0xFFD9DEE9),
                                          ],
                                  ),
                                ),
                              ),
                            ),

                            // Top-center "Wallet" label
                            Positioned(
                              top: 18,
                              left: 0,
                              right: 0,
                              child: Text(
                                'Wallet',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: p.inkSecondary,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  letterSpacing: 0.3,
                                ),
                              ),
                            ),

                            // 2. FANNED CARD STACK (Peeking above & bleeding through frosted pocket)
                            for (final slot in drawOrder)
                              _buildFannedCard(
                                card: visibleCards[slot],
                                slotIndex: slot,
                                walletWidth: walletWidth,
                                walletHeight: walletHeight,
                                isSelected: slot == selectedSlot,
                                hasAnySelection: selectedSlot != -1,
                                springVal: springVal,
                              ),

                            // 3. FROSTED GLASS FRONT POCKET (~60% bottom overlay)
                            Positioned(
                              left: 0,
                              right: 0,
                              bottom: -_pocketDragOffset,
                              height: pocketHeight,
                              child: RepaintBoundary(
                                child: GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  onTap: () {
                                    AstralithHaptics.light();
                                    widget.onExpandToStack();
                                  },
                                  onVerticalDragUpdate:
                                      _onPocketVerticalDragUpdate,
                                  onVerticalDragEnd: _onPocketVerticalDragEnd,
                                  child: ClipRRect(
                                    borderRadius: const BorderRadius.vertical(
                                      top: Radius.circular(26),
                                      bottom: Radius.circular(35),
                                    ),
                                    child: BackdropFilter(
                                      filter: ImageFilter.blur(
                                        sigmaX: 26,
                                        sigmaY: 26,
                                      ),
                                      child: CustomPaint(
                                        foregroundPainter:
                                            const _MoldedGlassRimPainter(),
                                        child: Container(
                                          decoration: const BoxDecoration(
                                            color: Color.fromRGBO(
                                              35,
                                              35,
                                              40,
                                              0.55,
                                            ),
                                            borderRadius: BorderRadius.vertical(
                                              top: Radius.circular(26),
                                              bottom: Radius.circular(35),
                                            ),
                                          ),
                                          padding: const EdgeInsets.fromLTRB(
                                            22,
                                            16,
                                            22,
                                            14,
                                          ),
                                          child: Column(
                                            children: [
                                              // Subtle molded top pill notch
                                              Container(
                                                width: 36,
                                                height: 3.5,
                                                decoration: BoxDecoration(
                                                  color: Colors.white
                                                      .withOpacity(0.22),
                                                  borderRadius:
                                                      BorderRadius.circular(2),
                                                ),
                                              ),

                                              // 4. CENTERED BALANCE TYPOGRAPHY
                                              Expanded(
                                                child: Center(
                                                  child: Column(
                                                    mainAxisSize:
                                                        MainAxisSize.min,
                                                    children: [
                                                      AnimatedSwitcher(
                                                        duration:
                                                            const Duration(
                                                          milliseconds: 220,
                                                        ),
                                                        child: Text(
                                                          shownLabel,
                                                          key: ValueKey(
                                                            shownLabel,
                                                          ),
                                                          maxLines: 1,
                                                          overflow: TextOverflow
                                                              .ellipsis,
                                                          textAlign:
                                                              TextAlign.center,
                                                          style: TextStyle(
                                                            color: Colors.white
                                                                .withOpacity(
                                                              0.75,
                                                            ),
                                                            fontSize: 14,
                                                            fontWeight:
                                                                FontWeight.w400,
                                                          ),
                                                        ),
                                                      ),
                                                      const SizedBox(height: 6),
                                                      FittedBox(
                                                        fit: BoxFit.scaleDown,
                                                        child: widget.hideAmounts
                                                            ? Text(
                                                                PrivacyModeService
                                                                    .maskedAmount(
                                                                  widget
                                                                      .displayCurrency,
                                                                ),
                                                                style: AstralithTheme
                                                                    .numericStyle(
                                                                  fontSize: 30,
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .w700,
                                                                  color:
                                                                      const Color(
                                                                    0xFFFFFFFF,
                                                                  ),
                                                                ),
                                                              )
                                                            : AstralithMoneyText(
                                                                amount:
                                                                    shownAmount,
                                                                currency: widget
                                                                    .displayCurrency,
                                                                languageCode:
                                                                    widget
                                                                        .languageCode,
                                                                compact: shownAmount
                                                                        .abs() >=
                                                                    1e9,
                                                                fontSize: 34,
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w700,
                                                                color:
                                                                    const Color(
                                                                  0xFFFFFFFF,
                                                                ),
                                                                decimalColor:
                                                                    Colors.white
                                                                        .withOpacity(
                                                                  0.50,
                                                                ),
                                                                duration:
                                                                    const Duration(
                                                            milliseconds: 360,
                                                          ),
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              ),

                                              // Subtle pull/tap hint to expand to full vertical list
                                              Row(
                                                mainAxisAlignment:
                                                    MainAxisAlignment.center,
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Flexible(
                                                    child: Text(
                                                      widget.pullHintLabel,
                                                      maxLines: 1,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      style: TextStyle(
                                                        color: Colors.white
                                                            .withOpacity(0.46),
                                                        fontSize: 11,
                                                        fontWeight:
                                                            FontWeight.w500,
                                                      ),
                                                    ),
                                                  ),
                                                  const SizedBox(width: 4),
                                                  AstralithIcon(
                                                    AwesomeIcon.arrowDown,
                                                    size: 13,
                                                    color: Colors.white
                                                        .withOpacity(0.48),
                                                  ),
                                                ],
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                ),
              ),
            );
          },
        ),

        const SizedBox(height: 16),

        // 5. CONTEXTUAL QUICK ACTION BAR (Appears smoothly when a card is popped up)
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 260),
          switchInCurve: Curves.easeOutCubic,
          switchOutCurve: Curves.easeInCubic,
          transitionBuilder: (child, anim) => FadeTransition(
            opacity: anim,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0, 0.14),
                end: Offset.zero,
              ).animate(anim),
              child: child,
            ),
          ),
          child: selectedCard != null
              ? _QuickActionsTray(
                  key: ValueKey('actions_${selectedCard.id}'),
                  card: selectedCard,
                  freezeLabel: selectedCard.isFrozen
                      ? widget.unfreezeLabel
                      : widget.freezeLabel,
                  detailsLabel: widget.detailsLabel,
                  limitLabel: widget.limitLabel,
                  onFreeze: () => widget.onFreezeCard(selectedCard),
                  onDetails: () => widget.onCardDetails(selectedCard),
                  onLimit: () => widget.onCardLimit(selectedCard),
                )
              : Padding(
                  key: const ValueKey('tap_card_hint'),
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      AstralithIcon(
                        AwesomeIcon.cardsLinear,
                        size: 15,
                        color: p.inkSecondary,
                      ),
                      const SizedBox(width: 7),
                      Flexible(
                        child: Text(
                          widget.tapCardHintLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: p.inkSecondary,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w500,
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

  Widget _buildFannedCard({
    required WalletCard card,
    required int slotIndex,
    required double walletWidth,
    required double walletHeight,
    required bool isSelected,
    required bool hasAnySelection,
    required double springVal,
  }) {
    final brand = WalletBrandRegistry.match(card.label);
    final customStyle = widget.cardStyles[card.id] ?? const CardVisualStyle();
    final skin = CardSkinCatalogService.byId(customStyle.skinId);
    final (customGrad, customFg) =
        customStyle.resolveColors(card: card, brand: brand);
    final fallback = _vividStyleForSlot(slotIndex, card, brand);
    final useCustomOrBrand =
        customStyle.paletteId != CardPalettePreset.autoId ||
            brand != null ||
            card.isFrozen;
    final gradient = useCustomOrBrand ? customGrad : fallback.gradient;
    final foreground = useCustomOrBrand ? customFg : fallback.foreground;

    final baseTop = _baseTopForSlot(slotIndex, walletHeight);
    final baseRot = _rotationRadForSlot(slotIndex);
    final baseDx = _horizontalOffsetForSlot(slotIndex);

    final liftProgress = isSelected ? springVal : 0.0;
    final targetTop = 44.0;
    final currentTop = lerpDouble(baseTop, targetTop, liftProgress)!;
    final currentRot = lerpDouble(baseRot, 0.0, liftProgress.clamp(0.0, 1.0))!;
    final currentDx = lerpDouble(baseDx, 0.0, liftProgress.clamp(0.0, 1.0))!;
    final currentScale =
        lerpDouble(1.0, 1.03, liftProgress.clamp(0.0, 1.0))!;
    final targetOpacity =
        (hasAnySelection && !isSelected) ? 0.36 : (card.isActive ? 1.0 : 0.55);

    final cardWidth = walletWidth - 52;
    const cardHeight = 166.0;

    return Positioned(
      top: currentTop,
      left: (walletWidth - cardWidth) / 2 + currentDx,
      width: cardWidth,
      height: cardHeight,
      child: GestureDetector(
        onTap: () => _onTapCard(card),
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 220),
          opacity: targetOpacity,
          child: Transform.scale(
            scale: currentScale,
            child: Transform.rotate(
              angle: currentRot,
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: Colors.white.withOpacity(0.45),
                    width: 1.1,
                  ),
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: gradient,
                  ),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x4A000000),
                      blurRadius: 16,
                      offset: Offset(0, 8),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(19),
                  child: skin != null
                      ? Stack(
                          fit: StackFit.expand,
                          children: [
                            CardSkinBackdrop(
                              skin: skin,
                              borderRadius: BorderRadius.circular(19),
                              shimmerPhase: 0.35,
                              isFrozen: card.isFrozen,
                            ),
                            Align(
                              alignment: Alignment.topCenter,
                              child: FractionallySizedBox(
                                heightFactor: 0.48,
                                widthFactor: 1.0,
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      begin: Alignment.topCenter,
                                      end: Alignment.bottomCenter,
                                      colors: [
                                        Colors.black.withOpacity(0.42),
                                        Colors.transparent,
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            Padding(
                              padding:
                                  const EdgeInsets.fromLTRB(14, 11, 14, 12),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Flexible(
                                        flex: 3,
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 4,
                                          ),
                                          decoration: BoxDecoration(
                                            color:
                                                Colors.black.withOpacity(0.46),
                                            borderRadius:
                                                BorderRadius.circular(10),
                                            border: Border.all(
                                              color: Colors.white
                                                  .withOpacity(0.24),
                                            ),
                                          ),
                                          child: Text(
                                            card.label,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 12,
                                              fontWeight: FontWeight.w800,
                                              letterSpacing: -0.2,
                                            ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Flexible(
                                        flex: 3,
                                        child: Align(
                                          alignment: Alignment.centerRight,
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 9,
                                              vertical: 4,
                                            ),
                                            decoration: BoxDecoration(
                                              color: Colors.black
                                                  .withOpacity(0.54),
                                              borderRadius:
                                                  BorderRadius.circular(11),
                                              border: Border.all(
                                                color: Colors.white
                                                    .withOpacity(0.32),
                                                width: 1.0,
                                              ),
                                            ),
                                            child: FittedBox(
                                              fit: BoxFit.scaleDown,
                                              alignment: Alignment.centerRight,
                                              child: Text(
                                                widget.hideAmounts
                                                    ? PrivacyModeService
                                                        .maskedAmount(
                                                        widget.displayCurrency,
                                                      )
                                                    : CurrencyFormatter
                                                        .formatInline(
                                                        CurrencyFormatter
                                                            .convert(
                                                          amount: card.balance,
                                                          fromCurrency:
                                                              card.currency,
                                                          toCurrency: widget
                                                              .displayCurrency,
                                                        ),
                                                        currency: widget
                                                            .displayCurrency,
                                                        languageCode: widget
                                                            .languageCode,
                                                        compact: true,
                                                      ),
                                                maxLines: 1,
                                                textAlign: TextAlign.right,
                                                style: AstralithTheme
                                                    .numericStyle(
                                                  fontSize: 13.5,
                                                  fontWeight: FontWeight.w800,
                                                  color: Colors.white,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        )
                      : CustomPaint(
                    painter: CardSurfaceTexturePainter(
                      finish: customStyle.resolveEffectiveFinish(brand),
                      isLightFg: foreground.computeLuminance() > 0.5,
                      shimmerPhase: 0.35,
                      tilt: Offset.zero,
                      isFrozen: card.isFrozen,
                      seed: card.id.hashCode,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 13, 16, 14),
                      child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Top row: Bare Brand Logo (top-left) + Balance neatly at Top-Right corner!
                    Row(
                      children: [
                        if (brand != null)
                          Flexible(
                            flex: 3,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                WalletBrandBadge(
                                  brand: brand,
                                  size: 19,
                                  bareOnCard: true,
                                  tintColor: foreground,
                                  surfaceColor: gradient.first,
                                ),
                                if (brand.svgAsset == null ||
                                    WalletBrandBadge.isIconOnlySvg(brand.id) ||
                                    card.label.toLowerCase() !=
                                        brand.displayName.toLowerCase()) ...[
                                  const SizedBox(width: 7),
                                  Flexible(
                                    child: Text(
                                      card.label,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: foreground,
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: -0.2,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          )
                        else
                          Expanded(
                            child: Row(
                              children: [
                                AstralithIcon(
                                  _iconForCard(card),
                                  size: 17,
                                  color: foreground,
                                ),
                                const SizedBox(width: 7),
                                Expanded(
                                  child: Text(
                                    card.label,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: foreground,
                                      fontSize: 14,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: -0.2,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        const SizedBox(width: 8),
                        Flexible(
                          flex: 3,
                          child: Align(
                            alignment: Alignment.centerRight,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: foreground.computeLuminance() > 0.5
                                    ? Colors.black.withOpacity(0.24)
                                    : Colors.white.withOpacity(0.36),
                                borderRadius: BorderRadius.circular(11),
                                border: Border.all(
                                  color: foreground.withOpacity(0.40),
                                  width: 1.05,
                                ),
                              ),
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerRight,
                                child: Text(
                                  widget.hideAmounts
                                      ? PrivacyModeService.maskedAmount(
                                          widget.displayCurrency,
                                        )
                                      : CurrencyFormatter.formatInline(
                                          CurrencyFormatter.convert(
                                            amount: card.balance,
                                            fromCurrency: card.currency,
                                            toCurrency: widget.displayCurrency,
                                          ),
                                          currency: widget.displayCurrency,
                                          languageCode: widget.languageCode,
                                          compact: true,
                                        ),
                                  maxLines: 1,
                                  textAlign: TextAlign.right,
                                  style: AstralithTheme.numericStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w800,
                                    color: foreground,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    // Metallic EMV Chip + NFC Waves visible when card rises out of pocket
                    Row(
                      children: [
                        if (customStyle.hasChip) ...[
                          PhysicalEmvChip(
                            chipStyle: customStyle.chipStyle,
                            width: 34,
                            height: 24,
                          ),
                          const SizedBox(width: 8),
                        ],
                        Transform.rotate(
                          angle: pi / 2,
                          child: AstralithIcon(
                            AwesomeIcon.wifi,
                            size: 14,
                            color: foreground.withOpacity(0.76),
                          ),
                        ),
                        if (card.isFrozen) ...[
                          const Spacer(),
                          AstralithIcon(
                            AwesomeIcon.snow,
                            size: 14,
                            color: foreground,
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _VividCardStyle {
  const _VividCardStyle({
    required this.gradient,
    required this.foreground,
    required this.badgeBg,
  });

  final List<Color> gradient;
  final Color foreground;
  final Color badgeBg;
}

/// Paints the 3D molded glass specular highlight on the top edge (20% white)
/// and soft inner shadow along the side/bottom rims.
class _MoldedGlassRimPainter extends CustomPainter {
  const _MoldedGlassRimPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndCorners(
      rect.deflate(0.75),
      topLeft: const Radius.circular(26),
      topRight: const Radius.circular(26),
      bottomLeft: const Radius.circular(35),
      bottomRight: const Radius.circular(35),
    );

    // 1. Soft inner shadow at sides & bottom for 3D molded acrylic depth
    final bottomInnerShadow = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        stops: const [0.0, 0.14, 0.80, 1.0],
        colors: [
          Colors.white.withOpacity(0.10),
          Colors.transparent,
          Colors.transparent,
          Colors.black.withOpacity(0.32),
        ],
      ).createShader(rect);
    canvas.drawRRect(rrect, bottomInnerShadow);

    // 2. Top specular highlight border (20% white fading cleanly along sides)
    final rimStroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        stops: const [0.0, 0.25, 0.75, 1.0],
        colors: [
          Colors.white.withOpacity(0.24),
          Colors.white.withOpacity(0.12),
          Colors.white.withOpacity(0.05),
          Colors.black.withOpacity(0.25),
        ],
      ).createShader(rect);
    canvas.drawRRect(rrect, rimStroke);
  }

  @override
  bool shouldRepaint(covariant _MoldedGlassRimPainter oldDelegate) => false;
}

class _QuickActionsTray extends StatelessWidget {
  const _QuickActionsTray({
    super.key,
    required this.card,
    required this.freezeLabel,
    required this.detailsLabel,
    required this.limitLabel,
    required this.onFreeze,
    required this.onDetails,
    required this.onLimit,
  });

  final WalletCard card;
  final String freezeLabel;
  final String detailsLabel;
  final String limitLabel;
  final VoidCallback onFreeze;
  final VoidCallback onDetails;
  final VoidCallback onLimit;

  @override
  Widget build(BuildContext context) {
    final p = AstralithPalette.of(context);
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: p.border),
        boxShadow: p.cardShadow,
      ),
      child: Row(
        children: [
          Expanded(
            child: _QuickActionPillButton(
              icon: AwesomeIcon.snow,
              label: freezeLabel,
              active: card.isFrozen,
              activeColor: const Color(0xFF7CC8EB),
              onTap: onFreeze,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _QuickActionPillButton(
              icon: AwesomeIcon.receipt,
              label: detailsLabel,
              active: false,
              onTap: onDetails,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _QuickActionPillButton(
              icon: AwesomeIcon.settings,
              label: limitLabel,
              active: false,
              onTap: onLimit,
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickActionPillButton extends StatelessWidget {
  const _QuickActionPillButton({
    required this.icon,
    required this.label,
    required this.active,
    required this.onTap,
    this.activeColor = AstralithColors.solarYellow,
  });

  final AwesomeIcon icon;
  final String label;
  final bool active;
  final Color activeColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = AstralithPalette.of(context);
    return Material(
      color: active ? activeColor : p.surfaceElevated,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                AstralithIcon(
                  icon,
                  size: 16,
                  color: active ? AstralithColors.obsidianBg : p.ink,
                ),
                const SizedBox(width: 6),
                Text(
                  label,
                  maxLines: 1,
                  softWrap: false,
                  style: TextStyle(
                    color: active ? AstralithColors.obsidianBg : p.ink,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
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
