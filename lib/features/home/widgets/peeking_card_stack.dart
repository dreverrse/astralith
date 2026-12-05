import 'package:flutter/material.dart';
import '../../../core/widgets/spring_pressable.dart';
import '../../../data/models/wallet_card.dart';

/// Luxury Peeking Stack of 3 holographic metallic cards at the right edge of Home (PRD 4.2 & 5.1)
class PeekingCardStack extends StatelessWidget {
  const PeekingCardStack({
    super.key,
    required this.cards,
    required this.onOpenCards,
  });

  final List<WalletCard> cards;
  final VoidCallback onOpenCards;

  @override
  Widget build(BuildContext context) {
    final visible = cards.take(3).toList();
    if (visible.isEmpty) return const SizedBox.shrink();

    return RepaintBoundary(
      child: SpringPressable(
        pressedScale: 0.94,
        onTap: onOpenCards,
        child: SizedBox(
          width: 82,
          height: 158,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.centerRight,
            children: [
              for (int i = visible.length - 1; i >= 0; i--)
                Positioned(
                  right: -34 + (i * 11.0),
                  top: 8 + (i * 16.0),
                  child: Transform.rotate(
                    angle: -0.08 + (i * 0.06),
                    child: Container(
                      width: 86,
                      height: 112,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: Colors.white.withOpacity(0.32),
                          width: 1,
                        ),
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            Color.lerp(
                              visible[i].colorTheme.primary,
                              Colors.white,
                              0.14,
                            )!,
                            visible[i].colorTheme.primary,
                            visible[i].colorTheme.secondary,
                          ],
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: visible[i].colorTheme.primary.withOpacity(0.34),
                            blurRadius: 16,
                            spreadRadius: -3,
                            offset: const Offset(-4, 6),
                          ),
                        ],
                      ),
                      padding: const EdgeInsets.all(10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Container(
                            width: 18,
                            height: 13,
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.45),
                              borderRadius: BorderRadius.circular(4),
                              border: Border.all(
                                color: Colors.black.withOpacity(0.22),
                                width: 0.6,
                              ),
                            ),
                          ),
                          Text(
                            '••${visible[i].lastFour.substring(2)}',
                            style: TextStyle(
                              color: visible[i].colorTheme.onCard.withOpacity(0.88),
                              fontSize: 10.5,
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
    );
  }
}
