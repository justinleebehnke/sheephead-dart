import '../../command.dto.dart';

/// One of the player's decisions in a replayed hand: what they did, what
/// the AI would have done (and whether that is the same), and the
/// adviser's account of the AI's choice.
class ReplayedDecisionDto {
  const ReplayedDecisionDto({
    required this.played,
    required this.aiChoice,
    required this.isAsAi,
    required this.summary,
    required this.reasons,
    this.options = const [],
  });
  final CommandDto played;
  final CommandDto aiChoice;
  final bool isAsAi;
  final String summary;
  final List<String> reasons;

  /// Every choice the player had at this decision.
  final List<CommandDto> options;
}

/// A replayed hand: the player's score and each of their decisions.
class HandReplayDto {
  const HandReplayDto({required this.points, required this.decisions});
  final int points;
  final List<ReplayedDecisionDto> decisions;
}

/// A decision that cost the player: in hindsight, doing what the AI did
/// there (and playing on as the AI) would have scored [inHindsight]
/// instead of [points].
class CostlyMomentDto {
  const CostlyMomentDto({
    required this.decision,
    required this.played,
    required this.aiChoice,
    required this.points,
    required this.inHindsight,
    required this.summary,
    required this.reasons,
  });

  /// Which of the player's decisions, from 0.
  final int decision;
  final CommandDto played;
  final CommandDto aiChoice;
  final int points;
  final int inHindsight;
  final String summary;
  final List<String> reasons;
}
