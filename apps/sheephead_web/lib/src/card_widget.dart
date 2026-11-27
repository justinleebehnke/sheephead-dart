import 'package:flutter/material.dart' hide Card;
import 'package:sheephead_engine/sheephead_engine.dart';

String rankText(Rank rank) => switch (rank) {
  Rank.seven => '7',
  Rank.eight => '8',
  Rank.nine => '9',
  Rank.ten => '10',
  Rank.jack => 'J',
  Rank.queen => 'Q',
  Rank.king => 'K',
  Rank.ace => 'A',
};

String suitText(Suit suit) => switch (suit) {
  Suit.clubs => '♣',
  Suit.diamonds => '♦',
  Suit.hearts => '♥',
  Suit.spades => '♠',
};

/// A playing card: corner indices and a large centre pip. Dimmed when
/// [enabled] is false, lifted when [selected]; trump cards carry a gold edge
/// so new players learn which cards are trump.
class CardWidget extends StatelessWidget {
  const CardWidget(
    this.card, {
    super.key,
    this.onTap,
    this.enabled = true,
    this.selected = false,
    this.small = false,
    this.isTrump = false,
    this.width,
  });

  final Card card;
  final VoidCallback? onTap;
  final bool enabled;
  final bool selected;
  final bool small;
  final bool isTrump;

  /// Overrides the size [small] would give, to fit a narrow screen.
  final double? width;

  @override
  Widget build(BuildContext context) {
    final isRed = card.suit == Suit.hearts || card.suit == Suit.diamonds;
    final color = isRed ? const Color(0xFFC62828) : const Color(0xFF212121);
    final w = width ?? (small ? 44.0 : 64.0);
    final rank = rankText(card.rank);
    final suit = suitText(card.suit);
    final corner = TextStyle(
      color: color,
      fontSize: w * 0.24,
      fontWeight: FontWeight.bold,
      height: 1,
    );
    final borderColor = selected
        ? Colors.amber
        : isTrump
        ? const Color(0xFFD4A017)
        : Colors.black26;
    return Semantics(
      button: onTap != null,
      label: '$rank$suit${isTrump ? ', trump' : ''}',
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        curve: Curves.easeOut,
        margin: EdgeInsets.only(bottom: selected ? 16 : 0),
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 150),
          opacity: enabled ? 1 : 0.4,
          child: Material(
            color: Colors.white,
            elevation: selected ? 8 : 2,
            borderRadius: BorderRadius.circular(w * 0.12),
            child: InkWell(
              borderRadius: BorderRadius.circular(w * 0.12),
              onTap: enabled ? onTap : null,
              child: Container(
                width: w,
                height: w * 1.4,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(w * 0.12),
                  border: Border.all(
                    color: borderColor,
                    width: selected || isTrump ? 2.5 : 1,
                  ),
                ),
                child: Stack(
                  children: [
                    Positioned(
                      left: w * 0.07,
                      top: w * 0.06,
                      child: Text('$rank\n$suit', style: corner),
                    ),
                    Positioned(
                      right: w * 0.07,
                      bottom: w * 0.06,
                      child: RotatedBox(
                        quarterTurns: 2,
                        child: Text('$rank\n$suit', style: corner),
                      ),
                    ),
                    Center(
                      child: Text(
                        suit,
                        style: TextStyle(color: color, fontSize: w * 0.5),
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
