import '../card.dart';

/// One trick of a simulated hand: who led, the cards in play order, who won.
typedef SimTrick = ({int leader, List<Card> cards, int winner});

/// A hand partly played: what each seat still holds and the tricks so far.
typedef SimHand = ({List<List<Card>> hands, List<SimTrick> tricks});

/// Deals hands and plays legal, random tricks from them.
abstract interface class IHandSimulator {
  /// Deals [handSize] cards to each of [players] seats from a shuffled deck
  /// and plays [tricks] tricks, seat [leader] leading the first; each next
  /// trick is led by the last winner.
  SimHand play({
    required int players,
    required int handSize,
    required int tricks,
    int leader = 0,
  });
}
