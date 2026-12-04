import 'package:sheephead_engine/sheephead_engine.dart';

/// One decision of the rules AI worth a human's review: in the stand-alone
/// hand dealt from [seed] (`GameConfig.daily()`, the AI in every seat
/// seeded `seed + seat`), the AI in [seat] made its [decision]-th choice
/// as [aiChoice] and scored [aiPoints]; making [better] instead, the AI
/// playing on, scores [betterPoints].
class ScenarioDto {
  const ScenarioDto({
    required this.seed,
    required this.seat,
    required this.decision,
    required this.aiChoice,
    required this.better,
    required this.aiPoints,
    required this.betterPoints,
    this.lookAhead,
  });

  final int seed;
  final int seat;

  /// Which of the seat's decisions, from 0.
  final int decision;
  final CommandDto aiChoice;
  final CommandDto better;
  final int aiPoints;
  final int betterPoints;

  /// A fair second opinion, from look-ahead over deals consistent with
  /// what the seat had seen; null if not judged.
  final LookAheadVerdict? lookAhead;
}

/// What look-ahead makes of a scenario's two choices.
enum LookAheadVerdict {
  /// The better choice is better on average, not only on this deal.
  mistake,

  /// The AI's choice is better on average: the deal was unlucky.
  luck,

  /// Too close to call.
  close,
}

/// Scenarios found against one AI: they hold only for that AI.
class ScenarioFileDto {
  const ScenarioFileDto({required this.aiVersion, required this.scenarios});

  /// The AI the scenarios were found against, e.g. `v9`.
  final String aiVersion;
  final List<ScenarioDto> scenarios;
}
