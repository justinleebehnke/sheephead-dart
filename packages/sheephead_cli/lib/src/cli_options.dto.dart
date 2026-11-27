import 'package:sheephead_engine/sheephead_engine.dart';

/// Everything the composition root can be told from the command line.
class CliOptionsDto {
  const CliOptionsDto({
    required this.seed,
    this.rounds = 4,
    this.opponents = AiKind.rules,
    this.isPlain = false,
    this.statedDeal,
    this.server,
    this.joinCode,
    this.name = 'Player',
    this.aiSeats = 0,
    this.gameEnd = GameEndRule.endOnSchedule,
    this.allPass = AllPassRule.doubles,
    this.isLeasterTricklessWinAllowed = false,
    this.isRoundOfDoublesCutEnabled = true,
    this.isTiedHandRoundOfDoubles = true,
  });

  /// Seeds the shuffles and any random opponents: the same seed and the
  /// same input replay the same game.
  final int seed;
  final int rounds;
  final AiKind opponents;

  /// Plain output: no escape codes, one screen below the other.
  final bool isPlain;

  /// The whole deck in dealing order for the first hand only: each seat's
  /// cards in turn (you first), then the blind. Null to shuffle.
  final List<Card>? statedDeal;

  /// Play at a table on this server instead of in this process.
  final Uri? server;

  /// Join this table on [server]; without it, open a new one.
  final String? joinCode;

  /// The name other players see.
  final String name;

  /// When opening a table on [server]: how many seats an AI takes (the
  /// last seats), the rest left for friends.
  final int aiSeats;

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
}
