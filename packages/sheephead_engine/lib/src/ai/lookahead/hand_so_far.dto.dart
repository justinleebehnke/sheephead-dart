import '../../card.dart';
import '../../played_card.dto.dart';
import '../../player_id.dart';
import '../../taken_trick.dto.dart';

/// What one player knows for certain about a hand in trick play, seat by
/// seat in playing order: seat 0 is the player themselves.
class HandSoFarDto {
  const HandSoFarDto({
    required this.players,
    required this.declarer,
    required this.picker,
    required this.isGoingAlone,
    required this.isStolen,
    required this.isPartnerCardBuried,
    required this.isDoubles,
    required this.hand,
    required this.legalCards,
    required this.trick,
    required this.history,
    required this.unseen,
    required this.cardsHeld,
    required this.shownOutOf,
    required this.shownOutOfTrump,
    required this.knownBury,
    this.partnerCardSeat,
  });

  final List<PlayerId> players;

  /// Who the hand is settled around: the stealer, or else the picker.
  final int declarer;
  final int picker;

  /// The picker declared it: a chop, or the partner card buried.
  final bool isGoingAlone;
  final bool isStolen;
  final bool isPartnerCardBuried;
  final bool isDoubles;

  final List<Card> hand;
  final List<Card> legalCards;
  final List<PlayedCardDto> trick;
  final List<TakenTrickDto> history;

  /// Cards that could be in another hand or, unless known, the bury.
  final List<Card> unseen;

  /// How many unseen cards each seat holds; 0 for seat 0.
  final List<int> cardsHeld;

  /// The fail suits each seat has failed to follow.
  final List<List<Suit>> shownOutOf;
  final List<bool> shownOutOfTrump;

  /// The bury when this player made it, else empty.
  final List<Card> knownBury;

  /// The seat that has played the partner card, if anyone has.
  final int? partnerCardSeat;
}
