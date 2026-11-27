import 'card.dart';
import 'played_card.dto.dart';
import 'player_id.dart';
import 'player_score.dart';
import 'taken_trick.dto.dart';

sealed class PhaseViewDto {
  const PhaseViewDto();
}

class PickPhaseViewDto extends PhaseViewDto {
  const PickPhaseViewDto();
}

class AllPassPhaseViewDto extends PhaseViewDto {
  const AllPassPhaseViewDto();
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
  });

  /// The card the viewer played to this trick.
  final Card cardPlayed;
  final PlayerId trickWinnerId;
}

class HandResultPhaseViewDto extends PhaseViewDto {
  const HandResultPhaseViewDto({
    required this.results,
    this.pickingSideCardPoints = 0,
    this.isNoTrickPenalty = false,
  });

  final List<PlayerScore> results;

  /// Card points taken by the picker's (or stealer's) side, bury included.
  final int pickingSideCardPoints;
  final bool isNoTrickPenalty;
}

class GameResultPhaseViewDto extends PhaseViewDto {
  const GameResultPhaseViewDto({
    required this.standings,
    this.endedOnPassedOutHand = false,
  });

  final List<PlayerScore> standings;
  final bool endedOnPassedOutHand;
}
