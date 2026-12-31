import '../card.dart';
import '../command.dto.dart';
import '../played_card.dto.dart';
import '../player_id.dart';
import '../player_score.dart';
import '../revealed_cards.dto.dart';

/// One step of a finished hand, every card face up: the table just after
/// [move], and what the AI would have done instead.
class HandReviewStepDto {
  const HandReviewStepDto({
    required this.hands,
    this.blind = const [],
    this.buried = const [],
    this.trick = const [],
    this.trickNumber = 0,
    this.trickWinnerId,
    this.dealerId,
    this.pickerId,
    this.partnerId,
    this.stealerId,
    this.isGoingAlone = false,
    this.move,
    this.aiChoice,
    this.isAsAi = false,
    this.summary = '',
    this.reasons = const [],
    this.results = const [],
  });

  /// The cards still held by each player in the hand.
  final List<RevealedHandDto> hands;

  /// The blind, until someone picks it up.
  final List<Card> blind;
  final List<Card> buried;

  /// The cards on the table, in the order played.
  final List<PlayedCardDto> trick;

  /// Which trick [trick] is, from 1; 0 before the first card.
  final int trickNumber;

  /// Who took [trick], once it is complete.
  final PlayerId? trickWinnerId;
  final PlayerId? dealerId;
  final PlayerId? pickerId;

  /// The picker's partner, known here as soon as there is a picker, though
  /// the table only learned it when the partner card was played.
  final PlayerId? partnerId;
  final PlayerId? stealerId;
  final bool isGoingAlone;

  /// What was done; null at the deal, for a trick the game played by
  /// itself, and at the result.
  final CommandDto? move;

  /// What the AI would have done in that seat, seeing only what its player
  /// saw; null when [move] is, or when there is no advice.
  final CommandDto? aiChoice;

  /// [move] is the AI's choice, or a card that does exactly the same.
  final bool isAsAi;
  final String summary;
  final List<String> reasons;

  /// Each player's points; only on the last step, and empty when the hand
  /// was passed out.
  final List<PlayerScore> results;
}

/// A finished hand to step through, from the deal to the result.
class HandReviewDto {
  const HandReviewDto({required this.steps});
  final List<HandReviewStepDto> steps;
}
