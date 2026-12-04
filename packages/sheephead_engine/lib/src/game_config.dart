import 'card.dart';
import 'deck_composition.dart';
import 'trump_orders.dart';

/// How a game ends once its scheduled hands are played.
enum GameEndRule {
  /// After the last scheduled hand; a passed-out last hand ends the game, and
  /// doubles still queued are dropped.
  endOnSchedule,

  /// Keep dealing (passing the deal left as usual) until no doubles hands
  /// remain queued; a passed-out last hand is redealt as doubles.
  playOutDoubles,
}

/// What happens when every player passes.
enum AllPassRule {
  /// The same dealer redeals, and the redeal is a doubles hand.
  doubles,

  /// The same hand is played as a Leaster: no picker, no blind, the fewest
  /// card points wins.
  leaster,

  /// The hand is scrapped and the same dealer redeals: no doubles, and the
  /// scrapped hand does not count as one of the game's hands.
  redeal,
}

class GameConfig {
  const GameConfig({
    required this.playerCount,
    int? seatCount,
    required this.handSize,
    required this.blindSize,
    required this.roundsPerGame,
    int? handsPerGame,
    required this.deckComposition,
    this.trumpOrder = TrumpOrders.spitzer,
    this.partnerCard = const Card(Suit.diamonds, Rank.jack),
    this.isStealTheBlindEnabled = true,
    this.noTrickPenalty = 4,
    this.loneMultiplier = 3,
    this.roundOfDoublesCutCard = const Card(Suit.diamonds, Rank.king),
    this.isTiedHandRoundOfDoubles = true,
    this.gameEnd = GameEndRule.endOnSchedule,
    this.allPass = AllPassRule.doubles,
    this.isLeasterTricklessWinAllowed = false,
    this.isPartnerOddsShown = false,
    this.isLastTrickAutoPlayed = false,
    this.isAutoLayDown = false,
    this.isFaceUp = false,
    this.isCountingAidAllowed = true,
  }) : seatCount = seatCount ?? playerCount,
       handsPerGame =
           handsPerGame ?? roundsPerGame * (seatCount ?? playerCount);

  /// Players in each hand.
  final int playerCount;

  /// Seats at the table. One more than [playerCount] means the dealer sits
  /// each hand out ("dealer sits"); a round is still one deal per seat.
  final int seatCount;
  final int handSize;
  final int blindSize;

  /// A round is one trip around the table: every player deals once.
  final int roundsPerGame;

  /// How many hands the game is: [roundsPerGame] rounds unless set
  /// otherwise (a daily match is played one hand at a time).
  final int handsPerGame;
  final DeckComposition deckComposition;

  /// Every trump card, strongest first. See `TrumpOrders`.
  final List<Card> trumpOrder;

  /// Whoever holds this card is the picker's partner, unless the picker goes
  /// alone.
  final Card partnerCard;
  final bool isStealTheBlindEnabled;

  /// What a picker (or stealer) who personally takes no trick pays each
  /// other player, win or lose. Never doubled. Zero switches it off.
  final int noTrickPenalty;

  /// A lone picker's (or stealer's) payout per defender, as a multiple of
  /// the 2v2 payout.
  final int loneMultiplier;

  /// The dealer's last-dealt card (the card seen when the deck is cut). When
  /// it is this card, a round of doubles starts with that hand. Null
  /// switches the rule off.
  final Card? roundOfDoublesCutCard;

  /// Whether a hand that ends 60/60 queues a round of doubles, starting with
  /// the next hand.
  final bool isTiedHandRoundOfDoubles;
  final GameEndRule gameEnd;
  final AllPassRule allPass;

  /// In a Leaster, whether a player who took no trick can win. Ties for the
  /// fewest points pay nothing.
  final bool isLeasterTricklessWinAllowed;

  /// A table setting: every player's view carries each other player's chance
  /// of being the hidden partner, with the evidence. Display only; it does
  /// not change the rules.
  final bool isPartnerOddsShown;

  /// A table setting: once five tricks are taken, the engine plays the last
  /// one itself (every player has one card, so nothing is left to decide).
  final bool isLastTrickAutoPlayed;

  /// A table setting: once a player is certain, from what they have seen, to
  /// take every remaining trick, the engine plays the rest of the hand.
  final bool isAutoLayDown;

  /// A table setting for teaching: every player sees every hand, the blind
  /// and the bury, so the table can talk each choice through.
  final bool isFaceUp;

  /// A table setting: players may switch on counting aids (a card tracker,
  /// a trump count, points taken this hand). Display only.
  final bool isCountingAidAllowed;

  static GameConfig spitzer4({
    int roundsPerGame = 4,
    int? handsPerGame,
    bool isStealTheBlindEnabled = true,
    int noTrickPenalty = 4,
    bool isRoundOfDoublesCutEnabled = true,
    bool isTiedHandRoundOfDoubles = true,
    GameEndRule gameEnd = GameEndRule.endOnSchedule,
    AllPassRule allPass = AllPassRule.doubles,
    bool isLeasterTricklessWinAllowed = false,
    bool isPartnerOddsShown = false,
    bool isLastTrickAutoPlayed = false,
    bool isAutoLayDown = false,
    bool isFaceUp = false,
    int seatCount = 4,
    bool isCountingAidAllowed = true,
  }) => GameConfig(
    playerCount: 4,
    seatCount: seatCount,
    handSize: 6,
    blindSize: 2,
    roundsPerGame: roundsPerGame,
    handsPerGame: handsPerGame,
    deckComposition: DeckComposition.spitzer(),
    trumpOrder: TrumpOrders.spitzer,
    isStealTheBlindEnabled: isStealTheBlindEnabled,
    noTrickPenalty: noTrickPenalty,
    roundOfDoublesCutCard: isRoundOfDoublesCutEnabled
        ? const Card(Suit.diamonds, Rank.king)
        : null,
    isTiedHandRoundOfDoubles: isTiedHandRoundOfDoubles,
    gameEnd: gameEnd,
    allPass: allPass,
    isLeasterTricklessWinAllowed: isLeasterTricklessWinAllowed,
    isPartnerOddsShown: isPartnerOddsShown,
    isLastTrickAutoPlayed: isLastTrickAutoPlayed,
    isAutoLayDown: isAutoLayDown,
    isFaceUp: isFaceUp,
    isCountingAidAllowed: isCountingAidAllowed,
  );

  /// A daily-match hand: the house game, played as a single hand, so no
  /// round of doubles from the cut, and a hand everyone passes is thrown
  /// out and the same dealer redeals, without doubles and without counting
  /// it.
  static GameConfig daily() => spitzer4(
    handsPerGame: 1,
    isRoundOfDoublesCutEnabled: false,
    allPass: AllPassRule.redeal,
  );
}
