import 'package:flutter/material.dart';
import '../../../data/models/wallet_card.dart';

/// Peeking Stack of 3 glowing colored cards at the right edge of Home (PRD 4.2 & 5.1)
/// Acts as both a visual affordance and direct tap/drag trigger to open Cards.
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

    return GestureDetector(
      onTap: onOpenCards,
      onHorizontalDragEnd: (details) {
        if ((details.primaryVelocity ?? 0) < -180) {
          onOpenCards();
        }
      },
      child: SizedBox(
        width: 78,
        height: 156,
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.centerRight,
          children: [
            for (int i = visible.length - 1; i >= 0; i--)
              Positioned(
                right: -34 + (i * 10.0),
                top: 10 + (i * 16.0),
                child: Transform.rotate(
                  angle: -0.07 + (i * 0.055),
                  child: Container(
                    width: 82,
                    height: 108,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(20),
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          visible[i].colorTheme.primary,
                          visible[i].colorTheme.secondary,
                        ],
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: visible[i].colorTheme.glow,
                          blurRadius: 20,
                          spreadRadius: -2,
                          offset: const Offset(-4, 6),
                        ),
                      ],
                    ),
                    padding: const EdgeInsets.all(10),
                    child: Align(
                      alignment: Alignment.bottomLeft,
                      child: Text(
                        '••${visible[i].lastFour.substring(2)}',
                        style: TextStyle(
                          color: visible[i].colorTheme.onCard.withOpacity(0.85),
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
