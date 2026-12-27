import 'package:sheephead_engine/sheephead_engine.dart';

import 'refusal_text.interface.dart';

/// Teaches the rule behind the mistake: what was led, and the trap of queens
/// and jacks being trump rather than the suit printed on them.
class RefusalText implements IRefusalText {
  const RefusalText(this._trump);

  final ITrumpEvaluator _trump;

  @override
  String text(Card card, {required Card lead}) {
    if (_trump.isTrump(lead)) {
      return lead.suit == Suit.diamonds
          ? 'Trump was led, and you have trump.'
          : '${lead.label} is trump, and you have trump.';
    }
    final (suits, suit) = switch (lead.suit) {
      Suit.clubs => ('Clubs', 'club'),
      Suit.diamonds => ('Diamonds', 'diamond'),
      Suit.hearts => ('Hearts', 'heart'),
      Suit.spades => ('Spades', 'spade'),
    };
    return card.suit == lead.suit
        ? '${card.label} is trump. You still have a $suit.'
        : '$suits were led, and you have a $suit.';
  }
}
