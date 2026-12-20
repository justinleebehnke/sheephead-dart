import 'package:sheephead_engine/sheephead_engine.dart';

class CreateTableRequestDto {
  const CreateTableRequestDto({
    required this.rounds,
    this.handsPerGame,
    this.seed,
    this.deal,
    this.aiSeats = const {},
    this.gameEnd = GameEndRule.endOnSchedule,
    this.allPass = AllPassRule.doubles,
    this.isLeasterTricklessWinAllowed = false,
    this.isRoundOfDoublesCutEnabled = true,
    this.isTiedHandRoundOfDoubles = true,
    this.isPartnerOddsShown = false,
    this.isLastTrickAutoPlayed = true,
    this.isAutoLayDown = true,
    this.isObservingAllowed = false,
    this.isKeptUntilOver = false,
    this.isFaceUp = false,
    this.turnSeconds = 0,
    this.seatCount = 4,
    this.isCountingAidAllowed = true,
    this.isHumanOnly = false,
  });

  final int rounds;

  /// When set, the game is this many hands instead of [rounds] rounds.
  final int? handsPerGame;

  /// Test hook: a fixed seed for every shuffle.
  final int? seed;

  /// Test hook: the first hand's cards in dealing order.
  final List<Card>? deal;

  /// Seat number → the AI that sits there.
  final Map<int, AiKind> aiSeats;

  /// What happens once the scheduled hands are played.
  final GameEndRule gameEnd;

  /// What happens when everyone passes.
  final AllPassRule allPass;

  /// In a Leaster, whether a player without a trick can win.
  final bool isLeasterTricklessWinAllowed;

  /// A K♦ cut starts a round of doubles.
  final bool isRoundOfDoublesCutEnabled;

  /// A 60/60 hand starts a round of doubles.
  final bool isTiedHandRoundOfDoubles;

  /// Every player sees each other player's chance of being the partner.
  final bool isPartnerOddsShown;

  /// The engine plays the last trick itself.
  final bool isLastTrickAutoPlayed;

  /// The engine plays out the hand once a player is certain to take every
  /// remaining trick.
  final bool isAutoLayDown;

  /// People who don't play may watch, seeing every card; the players are
  /// told who is watching.
  final bool isObservingAllowed;

  /// The table is not forgotten while idle until its game is over: a daily
  /// hand waits for its player however long they are away.
  final bool isKeptUntilOver;

  /// A teaching table: every player sees every hand, the blind and the bury.
  final bool isFaceUp;

  /// Seconds each decision gets before the computer makes it; 0 for no
  /// turn timer.
  final int turnSeconds;

  /// Seats at the table: 4, or 5 when the dealer sits each hand out.
  final int seatCount;

  /// Players may switch on counting aids (card tracker, trump count, points
  /// this hand).
  final bool isCountingAidAllowed;

  /// Only people play here: no seat can be given to the computer, and no
  /// player can hand theirs to it (a human ranked match).
  final bool isHumanOnly;
}
