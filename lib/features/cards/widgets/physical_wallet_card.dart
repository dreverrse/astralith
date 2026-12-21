import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../../core/theme/astralith_theme.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/utils/wallet_brand_registry.dart';
import '../../../core/widgets/astralith_icon.dart';
import '../../../core/widgets/wallet_brand_badge.dart';
import '../../../data/models/wallet_card.dart';
import '../../../services/card_design_service.dart';
import '../../../services/privacy_mode_service.dart';

/// Hyper-realistic physical debit/credit/e-wallet/crypto card widget:
/// - Bare vector brand logo stamped directly on the card surface (ZERO background plate)
/// - Detailed metallic EMV smart chip (Gold / Silver / Obsidian) + Contactless NFC waves
/// - Real-world surface textures (Brushed Metal, Matte Guilloché, Frosted Glass, Carbon, Holo)
/// - Embossed card number, cardholder name, and network mark (VISA, Mastercard, GPN, DEBIT)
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

  String _formattedDigits(WalletCard card) {
    final clean = card.lastFour.replaceAll(RegExp(r'[^0-9A-Za-z]'), '');
    if (clean.length >= 4) {
      final tail = clean.substring(clean.length - 4);
      return '••••  ••••  ••••  $tail';
    }
    // Deterministic subtle 4-digit serial derived from card.id for cards without manual lastFour
    final hash = card.id.codeUnits.fold<int>(0, (acc, c) => (acc * 31 + c) % 9000);
    final tail = (1000 + hash).toString();
    return '••••  ••••  ••••  $tail';
  }

  @override
  Widget build(BuildContext context) {
    final brand = WalletBrandRegistry.match(widget.card.label);
    final (grad, fg) = widget.style.resolveColors(
      card: widget.card,
      brand: brand,
    );
    final effectiveFinish = widget.style.resolveEffectiveFinish(brand);
    final effectiveNetwork = widget.style.resolveEffectiveNetwork(brand);
    final isLightFg = fg.computeLuminance() > 0.5;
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
        final h = widget.height;
        final cardSize = Size(w, h);

        Widget cardBody = AnimatedBuilder(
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
                  painter: _CardSurfaceTexturePainter(
                    finish: effectiveFinish,
                    isLightFg: isLightFg,
                    shimmerPhase: shimmerPhase,
                    tilt: _tilt,
                    isFrozen: widget.card.isFrozen,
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
                                  style: TextStyle(
                                    color: fg,
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -0.2,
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
                      // Stacked Peek: Money neatly pinned to Top-Right corner!
                      Flexible(
                        flex: 2,
                        child: Align(
                          alignment: Alignment.centerRight,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerRight,
                            child: Text(
                              balanceText,
                              maxLines: 1,
                              textAlign: TextAlign.right,
                              style: AstralithTheme.numericStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w800,
                                color: fg,
                              ).copyWith(shadows: textShadow),
                            ),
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
                            _CardNetworkMark(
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

                // ROW 3 & 4: Bottom-Left (Card Number + Holder Name) | Bottom-Right (POJOK KANAN: Balance!)
                if (widget.isStackedPeek) ...[
                  Text(
                    _formattedDigits(widget.card),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AstralithTheme.numericStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: fg.withOpacity(0.90),
                      letterSpacing: 1.8,
                    ).copyWith(shadows: textShadow),
                  ),
                  const SizedBox(height: 6),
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
                      _CardNetworkMark(
                        badge: effectiveNetwork,
                        foreground: fg,
                      ),
                    ],
                  ),
                ] else
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      // Bottom-Left: Embossed masked digits + Cardholder name
                      Expanded(
                        flex: 5,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              _formattedDigits(widget.card),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AstralithTheme.numericStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: fg.withOpacity(0.88),
                                letterSpacing: 1.3,
                              ).copyWith(shadows: textShadow),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              widget.holderName.isEmpty
                                  ? 'ASTRALITH MEMBER'
                                  : widget.holderName.toUpperCase(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: fg.withOpacity(0.76),
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.9,
                                shadows: textShadow,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      // Bottom-Right (POJOK KANAN): Clean right-aligned Money/Balance!
                      Expanded(
                        flex: 5,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              isId ? 'SALDO' : 'BALANCE',
                              textAlign: TextAlign.right,
                              style: TextStyle(
                                color: fg.withOpacity(0.68),
                                fontSize: 9,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 1.0,
                              ),
                            ),
                            const SizedBox(height: 1),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerRight,
                              child: Text(
                                balanceText,
                                maxLines: 1,
                                textAlign: TextAlign.right,
                                style: AstralithTheme.numericStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w900,
                                  color: fg,
                                ).copyWith(shadows: textShadow),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        );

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

class _CardNetworkMark extends StatelessWidget {
  const _CardNetworkMark({
    required this.badge,
    required this.foreground,
  });

  final CardNetworkBadge badge;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    switch (badge) {
      case CardNetworkBadge.none:
      case CardNetworkBadge.auto:
        return const SizedBox.shrink();
      case CardNetworkBadge.mastercard:
        return SizedBox(
          width: 36,
          height: 22,
          child: Stack(
            children: [
              Positioned(
                left: 0,
                child: Container(
                  width: 22,
                  height: 22,
                  decoration: const BoxDecoration(
                    color: Color(0xFFEB001B),
                    shape: BoxShape.circle,
                  ),
                ),
              ),
              Positioned(
                left: 13,
                child: Container(
                  width: 22,
                  height: 22,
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
        return Text(
          'VISA',
          style: TextStyle(
            color: foreground,
            fontSize: 17,
            fontWeight: FontWeight.w900,
            fontStyle: FontStyle.italic,
            letterSpacing: 1.1,
            height: 1.0,
          ),
        );
      case CardNetworkBadge.gpn:
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2.5),
          decoration: BoxDecoration(
            border: Border.all(color: foreground.withOpacity(0.55), width: 1.1),
            borderRadius: BorderRadius.circular(5),
          ),
          child: Text(
            'GPN',
            style: TextStyle(
              color: foreground,
              fontSize: 10,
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
            fontSize: 10.5,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.4,
            height: 1.0,
          ),
        );
    }
  }
}

/// Real-world physical card finish & specular sheen painter.
class _CardSurfaceTexturePainter extends CustomPainter {
  const _CardSurfaceTexturePainter({
    required this.finish,
    required this.isLightFg,
    required this.shimmerPhase,
    required this.tilt,
    required this.isFrozen,
  });

  final CardFinish finish;
  final bool isLightFg;
  final double shimmerPhase;
  final Offset tilt;
  final bool isFrozen;

  @override
  void paint(Canvas canvas, Size size) {
    final highlightBase = isLightFg ? Colors.white : Colors.black;

    switch (finish) {
      case CardFinish.brushedMetal:
        final linePaint = Paint()
          ..color = highlightBase.withOpacity(0.035)
          ..strokeWidth = 0.8;
        for (double y = 2; y < size.height; y += 3.5) {
          canvas.drawLine(Offset(0, y), Offset(size.width, y), linePaint);
        }
        break;
      case CardFinish.carbon:
        final weavePaint = Paint()
          ..color = highlightBase.withOpacity(0.055)
          ..style = PaintingStyle.fill;
        const step = 10.0;
        for (double y = 0; y < size.height; y += step) {
          for (double x = 0; x < size.width; x += step) {
            final shift = ((y ~/ step) % 2 == 0) ? 0.0 : step / 2;
            canvas.drawRect(Rect.fromLTWH(x + shift, y, 4.5, 4.5), weavePaint);
          }
        }
        break;
      case CardFinish.holographic:
        final shift = (shimmerPhase * 2 - 1) + tilt.dx * 0.4;
        final holoPaint = Paint()
          ..shader = LinearGradient(
            begin: Alignment(-1.2 + shift, -1.0),
            end: Alignment(1.2 + shift, 1.0),
            colors: const [
              Color(0x00FF7CE5),
              Color(0x28FF7CE5),
              Color(0x2848E5FF),
              Color(0x2867FFA8),
              Color(0x28FFE066),
              Color(0x00FFE066),
            ],
          ).createShader(Offset.zero & size);
        canvas.drawRect(Offset.zero & size, holoPaint);
        break;
      case CardFinish.frostedGlass:
        final arcPaint = Paint()
          ..shader = RadialGradient(
            center: Alignment(0.75 + tilt.dx * 0.25, -0.75 + tilt.dy * 0.2),
            radius: 1.15,
            colors: [
              Colors.white.withOpacity(isLightFg ? 0.22 : 0.34),
              Colors.white.withOpacity(0.0),
            ],
          ).createShader(Offset.zero & size);
        canvas.drawRect(Offset.zero & size, arcPaint);
        break;
      case CardFinish.matte:
      case CardFinish.brand:
        // Subtle bank-grade guilloché concentric arcs on right edge
        final arcPaint = Paint()
          ..color = highlightBase.withOpacity(0.055)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.0;
        final center = Offset(size.width * 0.92, size.height * 0.90);
        for (double r = 46; r <= 190; r += 22) {
          canvas.drawCircle(center, r, arcPaint);
        }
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
          Colors.white.withOpacity(isLightFg ? 0.11 : 0.22),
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
  }

  @override
  bool shouldRepaint(covariant _CardSurfaceTexturePainter old) =>
      old.finish != finish ||
      old.isLightFg != isLightFg ||
      old.shimmerPhase != shimmerPhase ||
      old.tilt != tilt ||
      old.isFrozen != isFrozen;
}
