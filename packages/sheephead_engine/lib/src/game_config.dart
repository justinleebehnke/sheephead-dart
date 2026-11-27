import 'card.dart';
import 'deck_composition.dart';
import 'trump_orders.dart';

class GameConfig {
  const GameConfig({
    required this.playerCount,
    required this.handSize,
    required this.blindSize,
    required this.roundsPerGame,
    required this.deckComposition,
    this.trumpOrder = TrumpOrders.spitzer,
    this.partnerCard = const Card(Suit.diamonds, Rank.jack),
    this.isStealTheBlindEnabled = true,
    this.pickerNoTrickMultiplier = 4,
  });

  final int playerCount;
  final int handSize;
  final int blindSize;

  /// A round is one trip around the table: every player deals once.
  final int roundsPerGame;
  final DeckComposition deckComposition;

  /// Every trump card, strongest first. See `TrumpOrders`.
  final List<Card> trumpOrder;

  /// Whoever holds this card is the picker's partner, unless the picker goes
  /// alone.
  final Card partnerCard;
  final bool isStealTheBlindEnabled;

  /// Applied to a lost hand in which the picker (or stealer) took no trick.
  /// A value of 1 switches the penalty off.
  final int pickerNoTrickMultiplier;

  static GameConfig spitzer4({
    int roundsPerGame = 4,
    bool isStealTheBlindEnabled = true,
    int pickerNoTrickMultiplier = 4,
  }) => GameConfig(
    playerCount: 4,
    handSize: 6,
    blindSize: 2,
    roundsPerGame: roundsPerGame,
    deckComposition: DeckComposition.spitzer(),
    trumpOrder: TrumpOrders.spitzer,
    isStealTheBlindEnabled: isStealTheBlindEnabled,
    pickerNoTrickMultiplier: pickerNoTrickMultiplier,
  );
}
