import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../../../core/theme/astralith_theme.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/utils/wallet_brand_registry.dart';
import '../../../core/widgets/astralith_icon.dart';
import '../../../core/widgets/wallet_brand_badge.dart';
import '../../../data/models/wallet_card.dart';
import '../../../services/card_design_service.dart';
import '../../../services/card_skin_catalog_service.dart';
import '../../../services/privacy_mode_service.dart';
import 'card_skin_backdrop.dart';

/// Hyper-realistic physical debit/credit/e-wallet/crypto card widget:
/// - Bare vector brand logo stamped directly on the card surface (ZERO background plate)
/// - Detailed metallic EMV smart chip (Gold / Silver / Obsidian) + Contactless NFC waves
/// - Rich abstract & tactile surface textures (Abstract Waves, Topographic, Aurora Mesh,
///   Brushed Metal, Matte Silk, Frosted Glass, Carbon, Holo)
/// - Privacy-first face (no 4-digit card number) with crisp bordered balance badge on right
/// - Fully responsive, readable on every card color, and supports optional 3D tilt + shimmer.
class PhysicalWalletCard extends StatefulWidget {
  const PhysicalWalletCard({
    super.key,
    required this.card,
    required this.style,
    required this.holderName,
    required this.displayCurrency,
    required this.languageCode,
    this.hideAmounts = false,
    this.height = 212,
    this.enable3DTilt = false,
    this.enableShimmer = true,
    this.isStackedPeek = false,
    this.onTap,
  });

  final WalletCard card;
  final CardVisualStyle style;
  final String holderName;
  final String displayCurrency;
  final String languageCode;
  final bool hideAmounts;
  final double height;
  final bool enable3DTilt;
  final bool enableShimmer;
  final bool isStackedPeek;
  final VoidCallback? onTap;

  @override
  State<PhysicalWalletCard> createState() => _PhysicalWalletCardState();
}

class _PhysicalWalletCardState extends State<PhysicalWalletCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _shimmerCtrl;
  Offset _tilt = Offset.zero; // normalized [-1..1]

  @override
  void initState() {
    super.initState();
    _shimmerCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 5200),
    );
    if (widget.enableShimmer) {
      _shimmerCtrl.repeat();
    }
  }

  @override
  void didUpdateWidget(covariant PhysicalWalletCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.enableShimmer && !_shimmerCtrl.isAnimating) {
      _shimmerCtrl.repeat();
    } else if (!widget.enableShimmer && _shimmerCtrl.isAnimating) {
      _shimmerCtrl.stop();
    }
  }

  @override
  void dispose() {
    _shimmerCtrl.dispose();
    super.dispose();
  }

  void _updateTilt(Offset localPos, Size size) {
    if (!widget.enable3DTilt || size.width <= 0 || size.height <= 0) return;
    final dx = ((localPos.dx / size.width) * 2 - 1).clamp(-1.0, 1.0);
    final dy = ((localPos.dy / size.height) * 2 - 1).clamp(-1.0, 1.0);
    setState(() => _tilt = Offset(dx, dy));
  }

  void _resetTilt() {
    if (_tilt == Offset.zero) return;
    setState(() => _tilt = Offset.zero);
  }

  @override
  Widget build(BuildContext context) {
    final brand = WalletBrandRegistry.match(widget.card.label);
    final skin = CardSkinCatalogService.byId(widget.style.skinId);
    final (grad, fg) = widget.style.resolveColors(
      card: widget.card,
      brand: brand,
    );
    final effectiveFinish = widget.style.resolveEffectiveFinish(brand);
    final effectiveNetwork = widget.style.resolveEffectiveNetwork(brand);
    final isLightFg =
        skin != null ? skin.isDarkSurface : fg.computeLuminance() > 0.5;
    final isId = widget.languageCode == 'id';

    final dispBal = CurrencyFormatter.convert(
      amount: widget.card.balance,
      fromCurrency: widget.card.currency,
      toCurrency: widget.displayCurrency,
    );
    final balanceText = widget.hideAmounts
        ? PrivacyModeService.maskedAmount(widget.displayCurrency)
        : CurrencyFormatter.formatInline(
            dispBal,
            currency: widget.displayCurrency,
            languageCode: widget.languageCode,
            compact: widget.isStackedPeek,
          );

    final textShadow = isLightFg
        ? const [
            Shadow(
              color: Color(0x40000000),
              blurRadius: 6,
              offset: Offset(0, 1),
            ),
          ]
        : const [
            Shadow(
              color: Color(0x38FFFFFF),
              blurRadius: 4,
              offset: Offset(0, 1),
            ),
          ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth.isFinite ? constraints.maxWidth : 340.0;
        // Real bank card skins strictly honor ISO/IEC 7810 ID-1 ratio (1.586:1).
        final h = skin != null && !widget.isStackedPeek
            ? (w / kPhysicalCardAspectRatio).clamp(168.0, 232.0)
            : widget.height;
        final cardSize = Size(w, h);

        Widget cardBody;
        if (skin != null) {
          cardBody = _buildRealSkinCard(
            skin: skin,
            height: h,
            balanceText: balanceText,
            isId: isId,
          );
        } else {
          cardBody = AnimatedBuilder(
          animation: _shimmerCtrl,
          builder: (context, child) {
            final shimmerPhase =
                widget.enableShimmer ? _shimmerCtrl.value : 0.25;
            return Container(
              height: h,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment(-1.0 + _tilt.dx * 0.25, -1.0 + _tilt.dy * 0.2),
                  end: Alignment(1.0 + _tilt.dx * 0.25, 1.0 + _tilt.dy * 0.2),
                  colors: grad,
                ),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(
                  color: isLightFg
                      ? Colors.white.withOpacity(0.24)
                      : Colors.black.withOpacity(0.14),
                  width: 1.0,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(
                      widget.isStackedPeek ? 0.30 : 0.34,
                    ),
                    blurRadius: widget.isStackedPeek ? 16 : 24,
                    offset: Offset(
                      -_tilt.dx * 6,
                      widget.isStackedPeek ? -4 : 12 - _tilt.dy * 4,
                    ),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(23),
                child: CustomPaint(
                  painter: CardSurfaceTexturePainter(
                    finish: effectiveFinish,
                    isLightFg: isLightFg,
                    shimmerPhase: shimmerPhase,
                    tilt: _tilt,
                    isFrozen: widget.card.isFrozen,
                    seed: widget.card.id.hashCode,
                  ),
                  child: child,
                ),
              ),
            );
          },
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              18,
              widget.isStackedPeek ? 14 : 17,
              18,
              15,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ROW 1: Top-Left Bare Brand Logo (NO box, NO blob!) + Top-Right Balance (peek) OR Network/NFC (full)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    if (brand != null)
                      Flexible(
                        flex: 3,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            WalletBrandBadge(
                              brand: brand,
                              size: widget.isStackedPeek ? 20 : 23,
                              bareOnCard: true,
                              tintColor: fg,
                              surfaceColor: grad.first,
                            ),
                            if (brand.svgAsset == null ||
                                brand.category == WalletBrandCategory.crypto ||
                                WalletBrandBadge.isIconOnlySvg(brand.id)) ...[
                              const SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  widget.card.label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AstralithTheme.displayStyle(
                                    color: fg,
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: -0.3,
                                    shadows: textShadow,
                                  ),
                                ),
                              ),
                            ] else if (widget.card.label.toLowerCase() !=
                                brand.displayName.toLowerCase()) ...[
                              const SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  widget.card.label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: fg.withOpacity(0.84),
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    shadows: textShadow,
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
                              AwesomeIcon.wallet,
                              size: 19,
                              color: fg,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                widget.card.label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: fg,
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.2,
                                  shadows: textShadow,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    const SizedBox(width: 10),
                    if (widget.isStackedPeek)
                      // Stacked Peek (Opsi 1): Bordered balance pill pinned to right edge!
                      Flexible(
                        flex: 3,
                        child: Align(
                          alignment: Alignment.centerRight,
                          child: _CardBalanceBorderPill(
                            balanceText: balanceText,
                            foreground: fg,
                            isLightFg: isLightFg,
                            textShadow: textShadow,
                            compact: true,
                          ),
                        ),
                      )
                    else
                      // Full Card Top-Right: Status/Frozen or Network Badge + NFC waves
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (widget.card.isFrozen)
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
                                  AstralithIcon(
                                    AwesomeIcon.snow,
                                    size: 11,
                                    color: fg,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    isId ? 'BEKU' : 'FROZEN',
                                    style: TextStyle(
                                      color: fg,
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 0.7,
                                    ),
                                  ),
                                ],
                              ),
                            )
                          else
                            CardNetworkMark(
                              badge: effectiveNetwork,
                              foreground: fg,
                            ),
                        ],
                      ),
                  ],
                ),

                SizedBox(height: widget.isStackedPeek ? 12 : 16),

                // ROW 2: Authentic Metallic EMV Smart Chip + Contactless NFC Waves on left
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    if (widget.style.hasChip) ...[
                      PhysicalEmvChip(
                        chipStyle: widget.style.chipStyle,
                        width: widget.isStackedPeek ? 34 : 42,
                        height: widget.isStackedPeek ? 25 : 30,
                      ),
                      const SizedBox(width: 9),
                    ],
                    Transform.rotate(
                      angle: math.pi / 2,
                      child: AstralithIcon(
                        AwesomeIcon.wifi,
                        size: widget.isStackedPeek ? 15 : 18,
                        color: fg.withOpacity(0.75),
                      ),
                    ),
                    const Spacer(),
                    if (!widget.isStackedPeek)
                      Text(
                        widget.style.customTag.trim().isNotEmpty
                            ? widget.style.customTag.trim().toUpperCase()
                            : (brand?.categoryLabel ?? 'ASTRALITH'),
                        style: TextStyle(
                          color: fg.withOpacity(0.68),
                          fontSize: 9.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.1,
                          shadows: textShadow,
                        ),
                      ),
                  ],
                ),

                const Spacer(),

                // ROW 3: Privacy-first bottom row (NO 4-digit card number!)
                // Bottom-Left: Holder Name | Bottom-Right: Bordered Balance Pill (full) or Network Badge (peek)
                if (widget.isStackedPeek)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: Text(
                          widget.holderName.isEmpty
                              ? 'ASTRALITH MEMBER'
                              : widget.holderName.toUpperCase(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: fg.withOpacity(0.84),
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.0,
                            shadows: textShadow,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      CardNetworkMark(
                        badge: effectiveNetwork,
                        foreground: fg,
                      ),
                    ],
                  )
                else
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      // Bottom-Left: Cardholder Name only (4-digit card number hidden for clean privacy)
                      Expanded(
                        flex: 4,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              isId ? 'PEMILIK' : 'CARDHOLDER',
                              style: TextStyle(
                                color: fg.withOpacity(0.56),
                                fontSize: 8.5,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 1.1,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              widget.holderName.isEmpty
                                  ? 'ASTRALITH MEMBER'
                                  : widget.holderName.toUpperCase(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: fg.withOpacity(0.90),
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.9,
                                shadows: textShadow,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      // Bottom-Right (Opsi 1): Sleek bordered balance badge on right corner!
                      Flexible(
                        flex: 6,
                        child: Align(
                          alignment: Alignment.centerRight,
                          child: _CardBalanceBorderPill(
                            label: isId ? 'SALDO' : 'BALANCE',
                            balanceText: balanceText,
                            foreground: fg,
                            isLightFg: isLightFg,
                            textShadow: textShadow,
                            compact: false,
                          ),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        );
        }

        if (widget.enable3DTilt) {
          cardBody = TweenAnimationBuilder<Offset>(
            tween: Tween(begin: Offset.zero, end: _tilt),
            duration: const Duration(milliseconds: 140),
            curve: Curves.easeOutCubic,
            builder: (_, animTilt, child) {
              final matrix = Matrix4.identity()
                ..setEntry(3, 2, 0.0012)
                ..rotateX(-animTilt.dy * 0.14)
                ..rotateY(animTilt.dx * 0.16);
              return Transform(
                alignment: Alignment.center,
                transform: matrix,
                child: child,
              );
            },
            child: cardBody,
          );
        }

        return GestureDetector(
          onTap: widget.onTap,
          onPanDown: widget.enable3DTilt
              ? (d) => _updateTilt(d.localPosition, cardSize)
              : null,
          onPanUpdate: widget.enable3DTilt
              ? (d) => _updateTilt(d.localPosition, cardSize)
              : null,
          onPanEnd: widget.enable3DTilt ? (_) => _resetTilt() : null,
          onPanCancel: widget.enable3DTilt ? _resetTilt : null,
          child: Opacity(
            opacity: widget.card.isActive ? 1.0 : 0.58,
            child: cardBody,
          ),
        );
      },
    );
  }

  /// Renders a real official bank card skin (1.586:1) with clean native Flutter
  /// overlays for wallet label & live balance + glossy border/sheen.
  Widget _buildRealSkinCard({
    required CardSkinEntry skin,
    required double height,
    required String balanceText,
    required bool isId,
  }) {
    final pillFg = Colors.white;
    const pillShadow = <Shadow>[
      Shadow(
        color: Color(0x66000000),
        blurRadius: 6,
        offset: Offset(0, 1),
      ),
    ];

    return AnimatedBuilder(
      animation: _shimmerCtrl,
      builder: (context, child) {
        final shimmerPhase = widget.enableShimmer ? _shimmerCtrl.value : 0.25;
        return Container(
          height: height,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: skin.isDarkSurface
                  ? Colors.white.withOpacity(0.24)
                  : Colors.black.withOpacity(0.16),
              width: 1.1,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(
                  widget.isStackedPeek ? 0.30 : 0.36,
                ),
                blurRadius: widget.isStackedPeek ? 16 : 24,
                offset: Offset(
                  -_tilt.dx * 6,
                  widget.isStackedPeek ? -4 : 12 - _tilt.dy * 4,
                ),
              ),
            ],
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              CardSkinBackdrop(
                skin: skin,
                borderRadius: BorderRadius.circular(19),
                shimmerPhase: shimmerPhase,
                tilt: _tilt,
                isFrozen: widget.card.isFrozen,
              ),
              if (child != null) child,
            ],
          ),
        );
      },
      child: ClipRRect(
        borderRadius: BorderRadius.circular(19),
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Subtle bottom gradient scrim so overlaid label & balance stay crisp
            // while leaving the bank logo, chip, and central card art 100% pure.
            Align(
              alignment: Alignment.bottomCenter,
              child: FractionallySizedBox(
                heightFactor: widget.isStackedPeek ? 0.50 : 0.44,
                widthFactor: 1.0,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.transparent,
                        Colors.black.withOpacity(0.54),
                      ],
                    ),
                  ),
                ),
              ),
            ),

            Padding(
              padding: EdgeInsets.fromLTRB(
                14,
                widget.isStackedPeek ? 10 : 12,
                14,
                widget.isStackedPeek ? 10 : 12,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (widget.isStackedPeek)
                    Row(
                      children: [
                        Flexible(
                          child: _RealSkinLabelChip(
                            label: widget.card.label,
                            compact: true,
                          ),
                        ),
                        const SizedBox(width: 8),
                        _RealSkinBalancePill(
                          balanceText: balanceText,
                          compact: true,
                          foreground: pillFg,
                          textShadow: pillShadow,
                        ),
                      ],
                    )
                  else if (widget.card.isFrozen)
                    Align(
                      alignment: Alignment.topRight,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withOpacity(0.58),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: Colors.white.withOpacity(0.28),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const AstralithIcon(
                              AwesomeIcon.snow,
                              size: 11,
                              color: Colors.white,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              isId ? 'BEKU' : 'FROZEN',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 9.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.7,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                  const Spacer(),

                  if (!widget.isStackedPeek)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          flex: 5,
                          child: _RealSkinLabelChip(
                            label: widget.card.label,
                            subLabel: widget.style.customTag.trim().isNotEmpty
                                ? widget.style.customTag.trim().toUpperCase()
                                : null,
                            compact: false,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Flexible(
                          flex: 6,
                          child: Align(
                            alignment: Alignment.centerRight,
                            child: _RealSkinBalancePill(
                              label: isId ? 'SALDO' : 'BALANCE',
                              balanceText: balanceText,
                              compact: false,
                              foreground: pillFg,
                              textShadow: pillShadow,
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
    );
  }
}

class _RealSkinLabelChip extends StatelessWidget {
  const _RealSkinLabelChip({
    required this.label,
    this.subLabel,
    required this.compact,
  });

  final String label;
  final String? subLabel;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 9 : 11,
        vertical: compact ? 5 : 6,
      ),
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.46),
        borderRadius: BorderRadius.circular(compact ? 10 : 12),
        border: Border.all(
          color: Colors.white.withOpacity(0.24),
          width: 0.9,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (subLabel != null) ...[
            Text(
              subLabel!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: Colors.white.withOpacity(0.72),
                fontSize: 8.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.0,
                height: 1.0,
              ),
            ),
            const SizedBox(height: 2),
          ],
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: Colors.white,
              fontSize: compact ? 11.5 : 13,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.2,
              height: 1.1,
            ),
          ),
        ],
      ),
    );
  }
}

class _RealSkinBalancePill extends StatelessWidget {
  const _RealSkinBalancePill({
    this.label,
    required this.balanceText,
    required this.compact,
    required this.foreground,
    required this.textShadow,
  });

  final String? label;
  final String balanceText;
  final bool compact;
  final Color foreground;
  final List<Shadow> textShadow;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 10 : 12,
        vertical: compact ? 5 : 6,
      ),
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.54),
        borderRadius: BorderRadius.circular(compact ? 11 : 13),
        border: Border.all(
          color: Colors.white.withOpacity(0.32),
          width: 1.0,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x30000000),
            blurRadius: 8,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (label != null) ...[
            Text(
              label!,
              textAlign: TextAlign.right,
              style: TextStyle(
                color: foreground.withOpacity(0.72),
                fontSize: 8.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.0,
                height: 1.0,
              ),
            ),
            const SizedBox(height: 2),
          ],
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerRight,
            child: Text(
              balanceText,
              maxLines: 1,
              textAlign: TextAlign.right,
              style: AstralithTheme.numericStyle(
                fontSize: compact ? 13 : 16,
                fontWeight: FontWeight.w800,
                color: foreground,
              ).copyWith(shadows: textShadow),
            ),
          ),
        ],
      ),
    );
  }
}

/// Hyper-detailed metallic EMV smart chip widget (Gold / Silver / Obsidian).
class PhysicalEmvChip extends StatelessWidget {
  const PhysicalEmvChip({
    super.key,
    required this.chipStyle,
    this.width = 42,
    this.height = 30,
  });

  final CardChipStyle chipStyle;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    final colors = switch (chipStyle) {
      CardChipStyle.gold => const [
          Color(0xFFFBE79A),
          Color(0xFFD8AF4E),
          Color(0xFFB5862A),
          Color(0xFFEFD27E),
        ],
      CardChipStyle.silver => const [
          Color(0xFFF3F5F8),
          Color(0xFFC5CBD6),
          Color(0xFF98A0AE),
          Color(0xFFE6EBF2),
        ],
      CardChipStyle.obsidian => const [
          Color(0xFF474A54),
          Color(0xFF282A31),
          Color(0xFF17181D),
          Color(0xFF3A3D47),
        ],
      CardChipStyle.none => const [Colors.transparent, Colors.transparent],
    };

    if (chipStyle == CardChipStyle.none) return const SizedBox.shrink();

    final lineColor = chipStyle == CardChipStyle.obsidian
        ? Colors.white.withOpacity(0.24)
        : Colors.black.withOpacity(0.28);

    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: colors,
        ),
        borderRadius: BorderRadius.circular(height * 0.22),
        border: Border.all(
          color: chipStyle == CardChipStyle.obsidian
              ? Colors.white.withOpacity(0.18)
              : Colors.black.withOpacity(0.18),
          width: 0.7,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x28000000),
            blurRadius: 3,
            offset: Offset(0, 1),
          ),
        ],
      ),
      child: CustomPaint(
        painter: _EmvPadLinesPainter(lineColor: lineColor),
      ),
    );
  }
}

class _EmvPadLinesPainter extends CustomPainter {
  const _EmvPadLinesPainter({required this.lineColor});
  final Color lineColor;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = lineColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.85;

    final w = size.width;
    final h = size.height;

    // Inner contact island rectangle
    final centerRect = RRect.fromRectAndRadius(
      Rect.fromLTRB(w * 0.30, h * 0.22, w * 0.70, h * 0.78),
      Radius.circular(h * 0.12),
    );
    canvas.drawRRect(centerRect, p);

    // Horizontal contact traces (left & right)
    canvas.drawLine(Offset(0, h * 0.35), Offset(w * 0.30, h * 0.35), p);
    canvas.drawLine(Offset(0, h * 0.65), Offset(w * 0.30, h * 0.65), p);
    canvas.drawLine(Offset(w * 0.70, h * 0.35), Offset(w, h * 0.35), p);
    canvas.drawLine(Offset(w * 0.70, h * 0.65), Offset(w, h * 0.65), p);

    // Vertical split lines top & bottom
    canvas.drawLine(Offset(w * 0.50, 0), Offset(w * 0.50, h * 0.22), p);
    canvas.drawLine(Offset(w * 0.50, h * 0.78), Offset(w * 0.50, h), p);
  }

  @override
  bool shouldRepaint(covariant _EmvPadLinesPainter old) =>
      old.lineColor != lineColor;
}

/// Official vector card network mark (authentic Visa SVG, Mastercard circles, GPN, Debit).
class CardNetworkMark extends StatelessWidget {
  const CardNetworkMark({
    super.key,
    required this.badge,
    required this.foreground,
    this.scale = 1.0,
  });

  final CardNetworkBadge badge;
  final Color foreground;
  final double scale;

  @override
  Widget build(BuildContext context) {
    switch (badge) {
      case CardNetworkBadge.none:
      case CardNetworkBadge.auto:
        return const SizedBox.shrink();
      case CardNetworkBadge.mastercard:
        return SizedBox(
          width: 36 * scale,
          height: 22 * scale,
          child: Stack(
            children: [
              Positioned(
                left: 0,
                child: Container(
                  width: 22 * scale,
                  height: 22 * scale,
                  decoration: const BoxDecoration(
                    color: Color(0xFFEB001B),
                    shape: BoxShape.circle,
                  ),
                ),
              ),
              Positioned(
                left: 13 * scale,
                child: Container(
                  width: 22 * scale,
                  height: 22 * scale,
                  decoration: BoxDecoration(
                    color: const Color(0xFFF79E1B).withOpacity(0.92),
                    shape: BoxShape.circle,
                  ),
                ),
              ),
            ],
          ),
        );
      case CardNetworkBadge.visa:
        return SvgPicture.asset(
          'assets/wallet_logos/visa_bare.svg',
          width: 44 * scale,
          height: 26 * scale,
          fit: BoxFit.contain,
          colorFilter: ColorFilter.mode(foreground, BlendMode.srcIn),
        );
      case CardNetworkBadge.gpn:
        return Container(
          padding: EdgeInsets.symmetric(
            horizontal: 6 * scale,
            vertical: 2.5 * scale,
          ),
          decoration: BoxDecoration(
            border: Border.all(
              color: foreground.withOpacity(0.55),
              width: 1.1,
            ),
            borderRadius: BorderRadius.circular(5 * scale),
          ),
          child: Text(
            'GPN',
            style: TextStyle(
              color: foreground,
              fontSize: 10 * scale,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.9,
              height: 1.0,
            ),
          ),
        );
      case CardNetworkBadge.debit:
        return Text(
          'DEBIT',
          style: TextStyle(
            color: foreground.withOpacity(0.84),
            fontSize: 10.5 * scale,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.4,
            height: 1.0,
          ),
        );
    }
  }
}

/// Sleek frosted bordered pill for right-aligned balance display on physical cards.
class _CardBalanceBorderPill extends StatelessWidget {
  const _CardBalanceBorderPill({
    this.label,
    required this.balanceText,
    required this.foreground,
    required this.isLightFg,
    required this.textShadow,
    required this.compact,
  });

  final String? label;
  final String balanceText;
  final Color foreground;
  final bool isLightFg;
  final List<Shadow> textShadow;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 10 : 12,
        vertical: compact ? 5 : 6,
      ),
      decoration: BoxDecoration(
        color: isLightFg
            ? Colors.black.withOpacity(0.24)
            : Colors.white.withOpacity(0.36),
        borderRadius: BorderRadius.circular(compact ? 12 : 14),
        border: Border.all(
          color: foreground.withOpacity(isLightFg ? 0.36 : 0.28),
          width: 1.1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(isLightFg ? 0.14 : 0.06),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (label != null) ...[
            Text(
              label!,
              textAlign: TextAlign.right,
              style: TextStyle(
                color: foreground.withOpacity(0.68),
                fontSize: 8.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.0,
                height: 1.0,
              ),
            ),
            const SizedBox(height: 2),
          ],
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerRight,
            child: Text(
              balanceText,
              maxLines: 1,
              textAlign: TextAlign.right,
              style: AstralithTheme.numericStyle(
                fontSize: compact ? 14 : 18.5,
                fontWeight: FontWeight.w900,
                color: foreground,
              ).copyWith(shadows: textShadow),
            ),
          ),
        ],
      ),
    );
  }
}

/// Real-world physical card finish, abstract vector art & specular sheen painter.
class CardSurfaceTexturePainter extends CustomPainter {
  const CardSurfaceTexturePainter({
    required this.finish,
    required this.isLightFg,
    required this.shimmerPhase,
    required this.tilt,
    required this.isFrozen,
    this.seed = 0,
  });

  final CardFinish finish;
  final bool isLightFg;
  final double shimmerPhase;
  final Offset tilt;
  final bool isFrozen;
  final int seed;

  @override
  void paint(Canvas canvas, Size size) {
    final highlightBase = isLightFg ? Colors.white : Colors.black;
    final w = size.width;
    final h = size.height;
    final phaseShift = ((seed.abs() % 7) - 3) * 0.04;

    switch (finish) {
      case CardFinish.abstractWaves:
        // 1. Soft atmospheric radial light orb (top-right & bottom-left)
        final orb1 = Paint()
          ..shader = RadialGradient(
            center: Alignment(0.65 + tilt.dx * 0.18, -0.55 + tilt.dy * 0.18),
            radius: 0.95,
            colors: [
              highlightBase.withOpacity(isLightFg ? 0.22 : 0.14),
              highlightBase.withOpacity(0.0),
            ],
          ).createShader(Offset.zero & size);
        canvas.drawRect(Offset.zero & size, orb1);

        // 2. Layered fluid silk abstract waves
        final wave1 = Path()
          ..moveTo(0, h * (0.64 + phaseShift))
          ..cubicTo(
            w * 0.28,
            h * (0.34 - phaseShift),
            w * 0.56,
            h * 0.92,
            w,
            h * (0.42 + phaseShift),
          )
          ..lineTo(w, h)
          ..lineTo(0, h)
          ..close();
        canvas.drawPath(
          wave1,
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                highlightBase.withOpacity(isLightFg ? 0.13 : 0.09),
                highlightBase.withOpacity(0.02),
              ],
            ).createShader(Offset.zero & size),
        );

        final wave2 = Path()
          ..moveTo(0, h * 0.84)
          ..cubicTo(
            w * 0.34,
            h * (0.58 + phaseShift),
            w * 0.68,
            h * 0.28,
            w,
            h * 0.66,
          )
          ..lineTo(w, h)
          ..lineTo(0, h)
          ..close();
        canvas.drawPath(
          wave2,
          Paint()
            ..color = (isLightFg ? Colors.black : Colors.white)
                .withOpacity(0.11),
        );

        // 3. Crisp floating luminous contour ribbon lines
        final ribbonPaint = Paint()
          ..color = highlightBase.withOpacity(isLightFg ? 0.17 : 0.13)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.1;
        for (int k = 0; k < 3; k++) {
          final dy = k * 9.5;
          final ribbon = Path()
            ..moveTo(-10, h * 0.72 + dy)
            ..cubicTo(
              w * 0.32,
              h * 0.38 + dy,
              w * 0.62,
              h * 0.86 + dy,
              w + 10,
              h * 0.32 + dy,
            );
          canvas.drawPath(ribbon, ribbonPaint);
        }
        break;

      case CardFinish.topographic:
        // Organic luxury fintech topographic elevation contours
        final topoPaint = Paint()
          ..color = highlightBase.withOpacity(isLightFg ? 0.11 : 0.09)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.05;
        final cx = w * (0.80 + phaseShift * 0.4);
        final cy = h * 0.30;
        for (int ring = 1; ring <= 8; ring++) {
          final rx = ring * 26.0;
          final ry = ring * 18.0;
          final path = Path()
            ..moveTo(cx - rx, cy)
            ..cubicTo(
              cx - rx * 0.9,
              cy - ry * 1.18,
              cx + rx * 0.6,
              cy - ry * 0.92,
              cx + rx,
              cy - ry * 0.12,
            )
            ..cubicTo(
              cx + rx * 1.12,
              cy + ry * 0.85,
              cx - rx * 0.35,
              cy + ry * 1.16,
              cx - rx,
              cy,
            );
          canvas.drawPath(path, topoPaint);
        }

        // Secondary contour cluster on bottom-left
        final cx2 = w * 0.14;
        final cy2 = h * 0.92;
        for (int ring = 1; ring <= 5; ring++) {
          final r = ring * 22.0;
          canvas.drawOval(
            Rect.fromCenter(
              center: Offset(cx2, cy2),
              width: r * 2.1,
              height: r * 1.35,
            ),
            topoPaint..color = highlightBase.withOpacity(isLightFg ? 0.08 : 0.06),
          );
        }

        // Subtle satin horizontal grain overlay
        final grain = Paint()
          ..color = highlightBase.withOpacity(0.025)
          ..strokeWidth = 0.7;
        for (double y = 3; y < h; y += 5.0) {
          canvas.drawLine(Offset(0, y), Offset(w, y), grain);
        }
        break;

      case CardFinish.auroraMesh:
        // Multi-point futuristic glowing abstract mesh blobs
        final blob1 = Paint()
          ..shader = RadialGradient(
            center: Alignment(-0.55 + tilt.dx * 0.25, -0.65 + tilt.dy * 0.2),
            radius: 0.95,
            colors: [
              const Color(0xFF56E0FF).withOpacity(isLightFg ? 0.28 : 0.18),
              Colors.transparent,
            ],
          ).createShader(Offset.zero & size);
        canvas.drawRect(Offset.zero & size, blob1);

        final blob2 = Paint()
          ..shader = RadialGradient(
            center: Alignment(0.75 - tilt.dx * 0.22, 0.55 - tilt.dy * 0.2),
            radius: 0.95,
            colors: [
              const Color(0xFFFF6EC7).withOpacity(isLightFg ? 0.24 : 0.15),
              Colors.transparent,
            ],
          ).createShader(Offset.zero & size);
        canvas.drawRect(Offset.zero & size, blob2);

        final blob3 = Paint()
          ..shader = RadialGradient(
            center: Alignment(0.10 + tilt.dx * 0.15, 0.85),
            radius: 0.8,
            colors: [
              const Color(0xFFFFD166).withOpacity(isLightFg ? 0.18 : 0.12),
              Colors.transparent,
            ],
          ).createShader(Offset.zero & size);
        canvas.drawRect(Offset.zero & size, blob3);

        // Subtle geometric prism mesh lines
        final meshLine = Paint()
          ..color = highlightBase.withOpacity(0.09)
          ..strokeWidth = 0.85
          ..style = PaintingStyle.stroke;
        for (int i = -2; i <= 6; i++) {
          canvas.drawLine(
            Offset(i * 58.0, 0),
            Offset(i * 58.0 + 78.0, h),
            meshLine,
          );
        }
        break;

      case CardFinish.brushedMetal:
        final linePaint = Paint()
          ..color = highlightBase.withOpacity(0.045)
          ..strokeWidth = 0.85;
        for (double y = 2; y < h; y += 3.2) {
          canvas.drawLine(Offset(0, y), Offset(w, y), linePaint);
        }
        // Subtle metallic satin reflection band
        final satin = Paint()
          ..shader = LinearGradient(
            begin: const Alignment(-0.8, -1.0),
            end: const Alignment(0.8, 1.0),
            colors: [
              Colors.transparent,
              highlightBase.withOpacity(0.09),
              Colors.transparent,
            ],
          ).createShader(Offset.zero & size);
        canvas.drawRect(Offset.zero & size, satin);
        break;

      case CardFinish.carbon:
        final weaveLight = Paint()
          ..color = highlightBase.withOpacity(0.075)
          ..style = PaintingStyle.fill;
        final weaveDark = Paint()
          ..color = Colors.black.withOpacity(0.14)
          ..style = PaintingStyle.fill;
        const step = 10.0;
        for (double y = 0; y < h; y += step) {
          for (double x = 0; x < w; x += step) {
            final shift = ((y ~/ step) % 2 == 0) ? 0.0 : step / 2;
            canvas.drawRect(Rect.fromLTWH(x + shift, y, 4.6, 4.6), weaveLight);
            canvas.drawRect(
              Rect.fromLTWH(x + shift + 4.8, y + 4.8, 4.2, 4.2),
              weaveDark,
            );
          }
        }
        break;

      case CardFinish.holographic:
        final shift = (shimmerPhase * 2 - 1) + tilt.dx * 0.45;
        final holoPaint = Paint()
          ..shader = LinearGradient(
            begin: Alignment(-1.2 + shift, -1.0),
            end: Alignment(1.2 + shift, 1.0),
            colors: const [
              Color(0x00FF7CE5),
              Color(0x34FF7CE5),
              Color(0x3448E5FF),
              Color(0x3467FFA8),
              Color(0x34FFE066),
              Color(0x00FFE066),
            ],
          ).createShader(Offset.zero & size);
        canvas.drawRect(Offset.zero & size, holoPaint);
        // Subtle iridescent prism triangle facets
        final facet = Path()
          ..moveTo(w * 0.55, 0)
          ..lineTo(w, h * 0.52)
          ..lineTo(w * 0.72, h)
          ..close();
        canvas.drawPath(
          facet,
          Paint()..color = Colors.white.withOpacity(0.07),
        );
        break;

      case CardFinish.frostedGlass:
        final arcPaint = Paint()
          ..shader = RadialGradient(
            center: Alignment(0.75 + tilt.dx * 0.25, -0.75 + tilt.dy * 0.2),
            radius: 1.15,
            colors: [
              Colors.white.withOpacity(isLightFg ? 0.24 : 0.36),
              Colors.white.withOpacity(0.0),
            ],
          ).createShader(Offset.zero & size);
        canvas.drawRect(Offset.zero & size, arcPaint);
        final glassBand = Path()
          ..moveTo(w * 0.15, 0)
          ..lineTo(w * 0.52, 0)
          ..lineTo(w * 0.22, h)
          ..lineTo(-w * 0.10, h)
          ..close();
        canvas.drawPath(
          glassBand,
          Paint()..color = Colors.white.withOpacity(0.06),
        );
        break;

      case CardFinish.matte:
      case CardFinish.brand:
        // Soft velvet matte sheen + refined curved guilloché arcs
        final arcPaint = Paint()
          ..color = highlightBase.withOpacity(0.07)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.05;
        final center = Offset(w * 0.90, h * 0.88);
        for (double r = 42; r <= 210; r += 20) {
          canvas.drawCircle(center, r, arcPaint);
        }
        // Subtle soft diagonal paper/silk shading
        final silk = Paint()
          ..shader = RadialGradient(
            center: const Alignment(-0.7, -0.8),
            radius: 1.3,
            colors: [
              highlightBase.withOpacity(0.08),
              Colors.transparent,
            ],
          ).createShader(Offset.zero & size);
        canvas.drawRect(Offset.zero & size, silk);
        break;
    }

    // Diagonal animated specular metallic glint
    final sweep = -0.6 + shimmerPhase * 2.2 + tilt.dx * 0.35;
    final glintPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment(sweep - 0.55, -1.0),
        end: Alignment(sweep + 0.55, 1.0),
        colors: [
          Colors.white.withOpacity(0.0),
          Colors.white.withOpacity(isLightFg ? 0.12 : 0.22),
          Colors.white.withOpacity(0.0),
        ],
      ).createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, glintPaint);

    // Subtle frosted ice sheen when card is frozen
    if (isFrozen) {
      final frostPaint = Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.white.withOpacity(0.22),
            const Color(0xFF9AD9F5).withOpacity(0.14),
          ],
        ).createShader(Offset.zero & size);
      canvas.drawRect(Offset.zero & size, frostPaint);
    }

    // Crisp inner metallic edge rim
    final rimPaint = Paint()
      ..color = highlightBase.withOpacity(isLightFg ? 0.14 : 0.08)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        (Offset.zero & size).deflate(0.8),
        const Radius.circular(22.5),
      ),
      rimPaint,
    );
  }

  @override
  bool shouldRepaint(covariant CardSurfaceTexturePainter old) =>
      old.finish != finish ||
      old.isLightFg != isLightFg ||
      old.shimmerPhase != shimmerPhase ||
      old.tilt != tilt ||
      old.isFrozen != isFrozen ||
      old.seed != seed;
}
