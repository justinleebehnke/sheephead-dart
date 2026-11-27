import 'package:sheephead_engine/sheephead_engine.dart';

/// Everything the composition root can be told from the command line.
class CliOptionsDto {
  const CliOptionsDto({
    required this.seed,
    this.rounds = 4,
    this.opponents = AiKind.rules,
    this.isPlain = false,
    this.statedDeal,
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
}
