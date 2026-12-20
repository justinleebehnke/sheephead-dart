import '../../card.dart';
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
    this.trick = 0,
    this.table = const [],
  });
  final CommandDto played;
  final CommandDto aiChoice;
  final bool isAsAi;
  final String summary;
  final List<String> reasons;

  /// Every choice the player had at this decision.
  final List<CommandDto> options;

  /// The trick this card was played to, from 1; 0 for a decision that
  /// is not a card (pick, bury, steal).
  final int trick;

  /// The cards already on the table when this card was played, in order.
  final List<Card> table;
}

/// A replayed hand: the player's score and each of their decisions.
class HandReplayDto {
  const HandReplayDto({required this.points, required this.decisions});
  final int points;
  final List<ReplayedDecisionDto> decisions;
}

/// A decision that cost the player: in hindsight, doing what the AI did
/// there, and nothing else differently, would have scored [inHindsight]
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
    this.trick = 0,
    this.table = const [],
  });

  /// Which of the player's decisions, from 0.
  final int decision;
  final CommandDto played;
  final CommandDto aiChoice;
  final int points;
  final int inHindsight;
  final String summary;
  final List<String> reasons;

  /// The trick of this choice, from 1; 0 when it is not a card.
  final int trick;

  /// The cards already on the table when it was made.
  final List<Card> table;
}
