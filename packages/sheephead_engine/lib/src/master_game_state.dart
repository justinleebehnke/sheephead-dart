import 'card.dart';
import 'trick_play.dart';

enum InternalPhase {
  notDealt,
  pick,
  allPass,
  bury,
  steal,
  trickPlay,
  trickResult,
  handResult,
  gameResult,
}

class CompletedTrick {
  const CompletedTrick({
    required this.plays,
    required this.winnerIndex,
    required this.points,
  });
  final List<TrickPlay> plays;
  final int winnerIndex;
  final int points;
}

/// Engine-private, full-information state. Always derived by folding events;
/// never mutated in place. Lists indexed "by seat" hold one entry per player.
class MasterGameState {
  const MasterGameState({
    this.phase = InternalPhase.notDealt,
    this.hands = const [],
    this.blind = const [],
    this.dealerIndex = 0,
    this.actingIndex,
    this.passedIndices = const {},
    this.pickerIndex,
    this.buriedCards = const [],
    this.isPickerGoingAlone = false,
    this.isPartnerCardBuried = false,
    this.partnerIndex,
    this.isPartnerRevealed = false,
    this.stealDeclinedIndices = const {},
    this.stealerIndex,
    this.currentTrick = const [],
    this.completedTricks = const [],
    this.handPoints = const [],
    this.pickingSideCardPoints = 0,
    this.isNoTrickPenalty = false,
    this.totals = const [],
    this.handsPlayed = 0,
    this.pendingDoubles = 0,
    this.isDoublesHand = false,
    this.isEndedOnPassedOutHand = false,
  });

  final InternalPhase phase;

  /// By seat.
  final List<List<Card>> hands;
  final List<Card> blind;
  final int dealerIndex;

  /// The one player the engine needs a command from; null in a phase the
  /// engine passes through on its own.
  final int? actingIndex;
  final Set<int> passedIndices;
  final int? pickerIndex;
  final List<Card> buriedCards;
  final bool isPickerGoingAlone;
  final bool isPartnerCardBuried;
  final int? partnerIndex;
  final bool isPartnerRevealed;
  final Set<int> stealDeclinedIndices;
  final int? stealerIndex;
  final List<TrickPlay> currentTrick;
  final List<CompletedTrick> completedTricks;

  /// By seat: the settlement of the hand that just finished.
  final List<int> handPoints;
  final int pickingSideCardPoints;
  final bool isNoTrickPenalty;

  /// By seat: the running tally across the session.
  final List<int> totals;

  /// Hands played to a settlement. A passed-out hand is not counted.
  final int handsPlayed;

  /// How many upcoming played hands (this one included) pay double.
  final int pendingDoubles;
  final bool isDoublesHand;
  final bool isEndedOnPassedOutHand;
}
