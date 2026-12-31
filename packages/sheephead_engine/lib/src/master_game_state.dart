import 'card.dart';
import 'passed_hand.dto.dart';
import 'trick_play.dart';
import 'tricks_taken.dart';

enum InternalPhase {
  notDealt,
  pick,
  allPass,
  bury,
  steal,
  trickPlay,
  trickResult,
  handResult,
  leasterResult,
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
    this.pickingSideTricks = TricksTaken.some,
    this.isNoTrickPenalty = false,
    this.isTiedHand = false,
    this.totals = const [],
    this.handsPlayed = 0,
    this.pendingDoubles = 0,
    this.isDoublesHand = false,
    this.isCutCardDoubles = false,
    this.isEndedOnPassedOutHand = false,
    this.isLeaster = false,
    this.leasterWinnerIndex,
    this.layingDownIndex,
    this.dealNumber = 0,
    this.passOuts = 0,
    this.passedHands = const [],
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
  final TricksTaken pickingSideTricks;
  final bool isNoTrickPenalty;

  /// The hand that just finished ended 60/60.
  final bool isTiedHand;

  /// By seat: the running tally across the session.
  final List<int> totals;

  /// Hands played to a settlement. A passed-out hand is not counted.
  final int handsPlayed;

  /// How many upcoming played hands (this one included) pay double.
  final int pendingDoubles;
  final bool isDoublesHand;

  /// This hand's cut card started a round of doubles.
  final bool isCutCardDoubles;
  final bool isEndedOnPassedOutHand;

  /// Everyone passed and this hand is played as a Leaster.
  final bool isLeaster;

  /// The Leaster just settled was won by this seat; null for a tie.
  final int? leasterWinnerIndex;

  /// This seat laid down: it is certain to take every remaining trick, and
  /// the engine is playing the rest of the hand.
  final int? layingDownIndex;

  /// Which deal of the game this is, from 1; a redeal is a deal of its own.
  final int dealNumber;

  /// Hands this game that everyone passed.
  final int passOuts;

  /// Every hand passed and then played out this game, oldest first.
  final List<PassedHandDto> passedHands;
}
