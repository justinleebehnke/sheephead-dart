import 'card.dart';
import 'player_id.dart';
import 'relative_seat.dart';

class SeatedPlayer {
  const SeatedPlayer({
    required this.id,
    required this.seat,
    required this.isPassed,
    required this.isDealer,
    required this.isPicker,
    required this.isGoingAlone,
    this.isDeclinedSteal = false,
    this.isStealer = false,
    this.isRobbed = false,
    this.isPartner = false,
    this.isPartnerCardBuried = false,
    this.isHoldingPartnerCard = false,
    this.cardPlayed,
    this.isToAct = false,
  });

  final PlayerId id;
  final RelativeSeat seat;
  final bool isPassed;
  final bool isDealer;
  final bool isPicker;
  final bool isGoingAlone;
  final bool isDeclinedSteal;
  final bool isStealer;
  final bool isRobbed;
  final bool isPartner;

  /// This picker went alone by burying the partner card, announced.
  final bool isPartnerCardBuried;

  /// This picker held the partner card themselves, which the table learns
  /// when they play it (or when the hand is over): alone, though no one
  /// chopped. Not a partner: there is none.
  final bool isHoldingPartnerCard;
  final Card? cardPlayed;

  /// The game is waiting for this player to act.
  final bool isToAct;

  @override
  bool operator ==(Object other) =>
      other is SeatedPlayer &&
      other.id == id &&
      other.seat == seat &&
      other.isPassed == isPassed &&
      other.isDealer == isDealer &&
      other.isPicker == isPicker &&
      other.isGoingAlone == isGoingAlone &&
      other.isDeclinedSteal == isDeclinedSteal &&
      other.isStealer == isStealer &&
      other.isRobbed == isRobbed &&
      other.isPartner == isPartner &&
      other.isPartnerCardBuried == isPartnerCardBuried &&
      other.isHoldingPartnerCard == isHoldingPartnerCard &&
      other.cardPlayed == cardPlayed &&
      other.isToAct == isToAct;

  @override
  int get hashCode => Object.hash(
    id,
    seat,
    isPassed,
    isDealer,
    isPicker,
    isGoingAlone,
    isDeclinedSteal,
    isStealer,
    isRobbed,
    isPartner,
    isPartnerCardBuried,
    isHoldingPartnerCard,
    cardPlayed,
    isToAct,
  );
}
