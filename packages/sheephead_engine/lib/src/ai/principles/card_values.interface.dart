import '../../card.dart';

/// How much a card is worth in play, so principles can compare cards
/// without knowing the trump order.
abstract interface class ICardValues {
  bool isTrump(Card card);

  /// Card points: ace 11, ten 10, king 4, queen 3, jack 2.
  int points(Card card);

  /// Trick-taking power: any trump beats any fail card, higher beats lower.
  int power(Card card);

  /// Lower is cheaper to give away: points first, then power.
  int cheapness(Card card);

  /// Place in the trump order, highest first counting down from the top
  /// (the top trump has the largest rank); null for a fail card.
  int? trumpRank(Card card);

  /// Whether [challenger], played later, beats [defender] in a trick that
  /// [lead] opened.
  bool beats(Card challenger, Card defender, Card lead);

  /// The card of [cards] cheapest to give away. [cards] is not empty.
  Card cheapest(List<Card> cards);

  /// The card of [cards] with the least power. [cards] is not empty.
  Card weakest(List<Card> cards);

  /// The card of [cards] with the most power. [cards] is not empty.
  Card strongest(List<Card> cards);

  /// The card of [cards] worth the most points; among equals, the weakest.
  /// [cards] is not empty.
  Card richest(List<Card> cards);
}
