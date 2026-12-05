import '../card.dart';

/// "Which card is stronger?": one pair at a time.
abstract interface class IPairDrill {
  /// The pair to judge, or null once the drill is finished.
  (Card, Card)? get current;

  /// Pairs still to judge, the current one included.
  int get remaining;

  int get mistakes;

  /// Picks [chosen] as the stronger and moves on. Returns whether it was
  /// right; after the last pair it does nothing and returns false.
  bool answer(Card chosen);
}
