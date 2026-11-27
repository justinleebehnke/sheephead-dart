import 'package:sheephead_engine/sheephead_engine.dart';

class CreateTableRequestDto {
  const CreateTableRequestDto({
    required this.rounds,
    this.seed,
    this.deal,
    this.aiSeats = const {},
    this.gameEnd = GameEndRule.endOnSchedule,
    this.allPass = AllPassRule.doubles,
    this.isLeasterTricklessWinAllowed = false,
    this.isRoundOfDoublesCutEnabled = true,
    this.isTiedHandRoundOfDoubles = true,
  });

  final int rounds;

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
}
