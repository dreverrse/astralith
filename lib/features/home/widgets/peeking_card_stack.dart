import 'package:flutter/material.dart';
import '../../../core/utils/wallet_brand_registry.dart';
import '../../../core/widgets/wallet_brand_badge.dart';
import '../../../data/models/wallet_card.dart';

/// Flush Right-Edge Peeking Stack of 3 cards on the Home tab (ZERO neon glow).
/// Anchored cleanly to the right viewport edge with ClipRect so cards peek like
/// a real wallet pocket and never bleed across PageView boundaries.
class PeekingCardStack extends StatelessWidget {
  const PeekingCardStack({
    super.key,
    required this.cards,
    required this.onOpenCards,
    this.displayCurrency = 'IDR',
  });

  final List<WalletCard> cards;
  final VoidCallback onOpenCards;
  final String displayCurrency;

  @override
  Widget build(BuildContext context) {
    final visible = cards.take(3).toList();
    if (visible.isEmpty) return const SizedBox.shrink();

    return RepaintBoundary(
      child: ClipRect(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onOpenCards,
          onHorizontalDragEnd: (details) {
            if ((details.primaryVelocity ?? 0) < -160) {
              onOpenCards();
            }
          },
          child: SizedBox(
            width: 88,
            height: 162,
            child: Stack(
              clipBehavior: Clip.hardEdge,
              alignment: Alignment.centerRight,
              children: [
                for (int i = visible.length - 1; i >= 0; i--)
                  Builder(
                    builder: (_) {
                      final brand =
                          WalletBrandRegistry.match(visible[i].label);
                      final gradColors = brand != null
                          ? brand.gradient
                          : [
                              Color.lerp(
                                visible[i].colorTheme.primary,
                                Colors.white,
                                0.14,
                              )!,
                              visible[i].colorTheme.primary,
                              visible[i].colorTheme.secondary,
                            ];
                      final fgColor =
                          brand?.foreground ?? visible[i].colorTheme.onCard;

                      return Positioned(
                        right: -52 + (i * 9.0),
                        top: 6 + (i * 14.0),
                        child: Transform.rotate(
                          angle: -0.07 + (i * 0.045),
                          child: Container(
                            width: 108,
                            height: 120,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: Colors.white.withOpacity(0.28),
                                width: 1,
                              ),
                              gradient: LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: gradColors,
                              ),
                              boxShadow: const [
                                BoxShadow(
                                  color: Color(0x52000000),
                                  blurRadius: 12,
                                  offset: Offset(-4, 5),
                                ),
                              ],
                            ),
                            padding: const EdgeInsets.fromLTRB(11, 11, 11, 11),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Container(
                                  width: 19,
                                  height: 13,
                                  decoration: BoxDecoration(
                                    color: Colors.white.withOpacity(0.46),
                                    borderRadius: BorderRadius.circular(4),
                                    border: Border.all(
                                      color: Colors.black.withOpacity(0.22),
                                      width: 0.6,
                                    ),
                                  ),
                                ),
                                brand != null
                                    ? WalletBrandBadge(
                                        brand: brand,
                                        size: 18,
                                        onColoredSurface: true,
                                      )
                                    : Text(
                                        displayCurrency,
                                        style: TextStyle(
                                          color: fgColor.withOpacity(0.92),
                                          fontSize: 10,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
