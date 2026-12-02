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

/// Whether cards below show the beginner's guide (strength and points).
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
/// [enabled] is false, lifted when [selected]. Trump carries a small gold
/// star; with the guide on, the card shows its strength and points.
class CardWidget extends StatelessWidget {
  const CardWidget(
    this.card, {
    super.key,
    this.onTap,
    this.enabled = true,
    this.selected = false,
    this.small = false,
    this.width,
  });

  final Card card;
  final VoidCallback? onTap;
  final bool enabled;
  final bool selected;
  final bool small;

  /// Overrides the size [small] would give, to fit a narrow screen.
  final double? width;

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
    final isTrump = isTrumpCard(card);
    final guide = CardGuideScope.of(context);
    final borderColor = selected ? Colors.amber : Colors.black26;
    final stat = TextStyle(
      color: Colors.black54,
      fontSize: w * 0.15,
      fontWeight: FontWeight.bold,
      height: 1.15,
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
                        right: w * 0.06,
                        top: w * 0.06,
                        child: ExcludeSemantics(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              _Stat(
                                Icons.fitness_center,
                                const Color(0xFF8D6E63),
                                cardStrength(card),
                                stat,
                              ),
                              _Stat(
                                Icons.monetization_on,
                                const Color(0xFFD4A017),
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
                          child: Text(
                            '★',
                            style: TextStyle(
                              color: const Color(0xFFD4A017),
                              fontSize: w * 0.22,
                              height: 1,
                            ),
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

/// One guide figure on a card: an icon and its number.
class _Stat extends StatelessWidget {
  const _Stat(this.icon, this.color, this.value, this.style);
  final IconData icon;
  final Color color;
  final int value;
  final TextStyle style;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: style.fontSize! * 1.1, color: color),
      Text('$value', style: style),
    ],
  );
}
