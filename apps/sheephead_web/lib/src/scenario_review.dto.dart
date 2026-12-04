import 'package:sheephead_engine/sheephead_engine.dart';

/// A decision of our AI to review: the hand dealt from [seed], watched
/// from [seat] up to that seat's [decision]-th choice (from 0), where the
/// AI chose [aiChoice].
class ScenarioTicketDto {
  const ScenarioTicketDto({
    required this.seed,
    required this.seat,
    required this.decision,
    required this.aiChoice,
  });
  final int seed;
  final int seat;
  final int decision;
  final CommandDto aiChoice;
}

/// What the AI's choice cost on that deal, told once the review is in:
/// [better] instead, the AI playing on, scores [betterPoints], not
/// [aiPoints].
class ScenarioOutcomeDto {
  const ScenarioOutcomeDto({
    required this.better,
    required this.aiPoints,
    required this.betterPoints,
  });
  final CommandDto better;
  final int aiPoints;
  final int betterPoints;
}
