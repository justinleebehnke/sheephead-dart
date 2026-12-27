import 'package:flutter/material.dart' hide Card;
import 'package:sheephead_engine/sheephead_engine.dart';

import 'card_guide.dart';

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

/// Whether cards below show the beginner's guide (the trump star, strength
/// and points).
class CardGuideScope extends InheritedWidget {
  const CardGuideScope({super.key, required this.isOn, required super.child});
  final bool isOn;

  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<CardGuideScope>()?.isOn ??
      false;

  @override
  bool updateShouldNotify(CardGuideScope old) => old.isOn != isOn;
}

/// A playing card, always shown upright, so it is drawn to be read at a
/// glance rather than from both ends: a large rank and suit at the top
/// left, and a big suit filling the lower card. Dimmed when
/// [enabled] is false, lifted when [isLifted], lifted with a gold edge when
/// [selected]. With the guide on, the card shows its strength and points,
/// and trump carries a small gold star.
class CardWidget extends StatelessWidget {
  const CardWidget(
    this.card, {
    super.key,
    this.onTap,
    this.enabled = true,
    this.selected = false,
    this.isLifted = false,
    this.small = false,
    this.width,
    this.isHintShown = true,
  });

  final Card card;
  final VoidCallback? onTap;
  final bool enabled;
  final bool selected;

  /// Raised to point it out, without being chosen.
  final bool isLifted;
  final bool small;

  /// Overrides the size [small] would give, to fit a narrow screen.
  final double? width;

  /// False in a training drill, where the guide would give the answer
  /// away.
  final bool isHintShown;

  @override
  Widget build(BuildContext context) {
    final isRed = card.suit == Suit.hearts || card.suit == Suit.diamonds;
    final color = isRed ? const Color(0xFFC62828) : const Color(0xFF212121);
    final w = width ?? (small ? 44.0 : 64.0);
    final rank = rankText(card.rank);
    final suit = suitText(card.suit);
    final index = TextStyle(
      color: color,
      fontSize: w * (rank.length > 1 ? 0.36 : 0.42),
      fontWeight: FontWeight.w900,
      letterSpacing: rank.length > 1 ? -w * 0.03 : 0,
      height: 1,
    );
    final guide = isHintShown && CardGuideScope.of(context);
    final isTrump = guide && isTrumpCard(card);
    final borderColor = selected ? Colors.amber : Colors.black26;
    final stat = TextStyle(
      fontSize: w * 0.19,
      fontWeight: FontWeight.w900,
      height: 1.1,
    );
    return Semantics(
      button: onTap != null,
      label:
          '$rank$suit${isTrump ? ', trump' : ''}'
          '${guide ? ', strength ${cardStrength(card)}, '
                    '${cardPoints(card)} points' : ''}',
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        curve: Curves.easeOut,
        margin: EdgeInsets.only(bottom: selected || isLifted ? 16 : 0),
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 150),
          opacity: enabled ? 1 : 0.4,
          child: Material(
            color: Colors.white,
            elevation: selected || isLifted ? 8 : 2,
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
                    width: selected ? 2.5 : 1,
                  ),
                ),
                child: Stack(
                  children: [
                    Positioned(
                      left: w * 0.08,
                      top: w * 0.05,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Text(rank, style: index),
                          Text(
                            suit,
                            style: index.copyWith(
                              fontSize: w * 0.3,
                              letterSpacing: 0,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Align(
                      alignment: const Alignment(0.35, 0.7),
                      child: Text(
                        suit,
                        style: TextStyle(
                          color: color,
                          fontSize: w * 0.62,
                          height: 1,
                        ),
                      ),
                    ),
                    if (guide)
                      Positioned(
                        right: w * 0.04,
                        top: w * 0.05,
                        child: ExcludeSemantics(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              _Stat(
                                Icons.fitness_center,
                                const Color(0xFF4E342E),
                                Colors.white,
                                cardStrength(card),
                                stat,
                              ),
                              SizedBox(height: w * 0.03),
                              _Stat(
                                Icons.monetization_on,
                                const Color(0xFFFFC107),
                                Colors.black,
                                cardPoints(card),
                                stat,
                              ),
                            ],
                          ),
                        ),
                      ),
                    if (isTrump)
                      Positioned(
                        left: w * 0.07,
                        bottom: w * 0.05,
                        child: ExcludeSemantics(
                          // A big gold star, outlined dark so it reads on
                          // white at any size.
                          child: Stack(
                            children: [
                              Text(
                                '★',
                                style: TextStyle(
                                  fontSize: w * 0.32,
                                  height: 1,
                                  foreground: Paint()
                                    ..style = PaintingStyle.stroke
                                    ..strokeWidth = w * 0.04
                                    ..color = const Color(0xFF6D4C00),
                                ),
                              ),
                              Text(
                                '★',
                                style: TextStyle(
                                  color: const Color(0xFFFFB300),
                                  fontSize: w * 0.32,
                                  height: 1,
                                ),
                              ),
                            ],
                          ),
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

/// One guide figure on a card: an icon and its number on a solid, high
/// contrast badge, readable without sharp eyes.
class _Stat extends StatelessWidget {
  const _Stat(this.icon, this.fill, this.ink, this.value, this.style);
  final IconData icon;
  final Color fill;
  final Color ink;
  final int value;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final size = style.fontSize!;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: size * 0.2),
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(size * 0.5),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: size, color: ink),
          Text('$value', style: style.copyWith(color: ink)),
        ],
      ),
    );
  }
}
