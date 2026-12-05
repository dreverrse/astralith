import 'package:flutter/material.dart';
import '../../../data/models/wallet_card.dart';

/// Clean Peeking Stack of 3 metallic cards at the right edge of Home (ZERO neon glow).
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
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onOpenCards,
        child: SizedBox(
          width: 82,
          height: 156,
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
                      height: 110,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: Colors.white.withOpacity(0.28),
                          width: 1,
                        ),
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            Color.lerp(
                              visible[i].colorTheme.primary,
                              Colors.white,
                              0.12,
                            )!,
                            visible[i].colorTheme.primary,
                            visible[i].colorTheme.secondary,
                          ],
                        ),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x45000000),
                            blurRadius: 12,
                            offset: Offset(-3, 5),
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
                              color:
                                  visible[i].colorTheme.onCard.withOpacity(0.88),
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
