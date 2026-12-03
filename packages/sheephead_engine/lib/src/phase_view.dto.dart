import 'card.dart';
import 'played_card.dto.dart';
import 'player_id.dart';
import 'player_score.dart';
import 'taken_trick.dto.dart';
import 'tricks_taken.dart';

sealed class PhaseViewDto {
  const PhaseViewDto();
}

class PickPhaseViewDto extends PhaseViewDto {
  const PickPhaseViewDto();
}

class AllPassPhaseViewDto extends PhaseViewDto {
  const AllPassPhaseViewDto({this.isRedealDoubles = true});

  /// The redeal is a doubles hand; false when the hand is simply scrapped.
  final bool isRedealDoubles;
}

class BuryPhaseViewDto extends PhaseViewDto {
  const BuryPhaseViewDto({
    required this.isChopAllowed,
    this.announcedBuryCards = const [],
  });

  final bool isChopAllowed;

  /// Cards in the viewer's hand that may only be buried with the going-alone
  /// announcement. Empty for everyone but the picker.
  final List<Card> announcedBuryCards;
}

class StealPhaseViewDto extends PhaseViewDto {
  const StealPhaseViewDto();
}

class TrickPlayPhaseViewDto extends PhaseViewDto {
  const TrickPlayPhaseViewDto({
    this.leadSuit,
    this.trick = const [],
    this.legalCards = const [],
    this.history = const [],
  });

  /// The fail suit that was led; null when trump was led or nothing is led.
  final Suit? leadSuit;

  /// The cards on the table, in the order played.
  final List<PlayedCardDto> trick;

  /// The cards in the viewer's hand that may be played onto [trick].
  final List<Card> legalCards;

  /// The tricks already taken this hand, oldest first.
  final List<TakenTrickDto> history;
}

class TrickResultPhaseViewDto extends PhaseViewDto {
  const TrickResultPhaseViewDto({
    required this.cardPlayed,
    required this.trickWinnerId,
    this.layingDownId,
  });

  /// The card the viewer played to this trick.
  final Card cardPlayed;
  final PlayerId trickWinnerId;

  /// The player who laid down: certain to take every remaining trick, so the
  /// engine plays out the hand. Null while tricks are played by hand.
  final PlayerId? layingDownId;
}

class HandResultPhaseViewDto extends PhaseViewDto {
  const HandResultPhaseViewDto({
    required this.results,
    this.pickingSideCardPoints = 0,
    this.pickingSideTricks = TricksTaken.some,
    this.isNoTrickPenalty = false,
    this.isTiedHand = false,
  });

  final List<PlayerScore> results;

  /// Card points taken by the picker's (or stealer's) side, bury included.
  final int pickingSideCardPoints;

  /// All, some or none of the tricks: a sweep, or a side shut out, is told
  /// by tricks, not by card points.
  final TricksTaken pickingSideTricks;
  final bool isNoTrickPenalty;

  /// The hand ended 60/60: a round of doubles follows.
  final bool isTiedHand;
}

/// A finished Leaster: the fewest card points won.
class LeasterResultPhaseViewDto extends PhaseViewDto {
  const LeasterResultPhaseViewDto({
    required this.results,
    required this.blind,
    this.winnerId,
  });

  final List<PlayerScore> results;

  /// The blind nobody took, shown now the hand is over.
  final List<Card> blind;

  /// Null when players tied for the fewest points and nobody was paid.
  final PlayerId? winnerId;
}

class GameResultPhaseViewDto extends PhaseViewDto {
  const GameResultPhaseViewDto({
    required this.standings,
    this.endedOnPassedOutHand = false,
  });

  final List<PlayerScore> standings;
  final bool endedOnPassedOutHand;
}
