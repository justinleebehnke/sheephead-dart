import 'card.dart';

class DeckComposition {
  const DeckComposition._(this.cards);

  final List<Card> cards;

  /// The full 32-card Sheephead deck: 7 through ace in every suit.
  static DeckComposition full() {
    return DeckComposition._(
      List.unmodifiable([
        for (final suit in Suit.values)
          for (final rank in Rank.values) Card(suit, rank),
      ]),
    );
  }

  /// The 26-card Spitzer deck: the full deck without the fail 7s and 8s.
  static DeckComposition spitzer() {
    return DeckComposition._(
      List.unmodifiable([
        for (final card in full().cards)
          if (card.suit == Suit.diamonds ||
              (card.rank != Rank.seven && card.rank != Rank.eight))
            card,
      ]),
    );
  }
}
