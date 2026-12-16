import '../../partner_estimate.dto.dart';
import '../../card.dart';
import '../../played_card.dto.dart';
import '../../player_id.dart';

/// The viewer's side of the hand.
enum PlayRole {
  /// The picker, or a stealer: the one who plays for the blind.
  picker,

  /// The picker's partner (the J♦ holder), revealed or not.
  partner,

  defender,
}

/// Everything a player can know at this moment of the hand from their own
/// view: their cards and every card played so far, read for what it means.
class TableReadDto {
  const TableReadDto({
    required this.playerId,
    required this.hand,
    required this.legalCards,
    required this.trick,
    required this.isLeaster,
    required this.role,
    required this.isGoingAlone,
    required this.isPartnerRevealed,
    required this.friends,
    required this.playersAfter,
    required this.isPickerLast,
    required this.outstandingTrump,
    required this.bossTrump,
    required this.ledSuits,
    required this.pickerVoidSuits,
    required this.winning,
    required this.trickPoints,
    required this.winningCards,
    required this.isWinnerUnbeatable,
    this.friendThrowSuits = const [],
    this.partnerEstimates = const [],
    this.trumpVoids = const [],
    this.isWinnerSafe = false,
    this.isPickerOutOfTrump = false,
    this.areEnemiesOutOfTrump = false,
    this.isTrickTaken = false,
    this.sidePoints = 0,
    this.enemyPoints = 0,
  });

  final PlayerId playerId;
  final List<Card> hand;
  final List<Card> legalCards;

  /// The cards on the table, in the order played. Empty when leading.
  final List<PlayedCardDto> trick;

  /// A Leaster: no picker, fewest points wins.
  final bool isLeaster;
  final PlayRole role;

  /// The picking side is one player alone: a chop, a steal, or the picker
  /// holding or burying the J♦.
  final bool isGoingAlone;

  /// The J♦ has been played, so the whole table knows the partner.
  final bool isPartnerRevealed;

  /// Players this player believes are on their side. The picker counts the
  /// partner once revealed, or a player at least 90% likely to be it; the
  /// partner counts the picker; a defender counts everyone but the picker
  /// and that partner ("unsure? the picker is your enemy").
  final List<PlayerId> friends;

  /// Players still to play to this trick after this player, in order.
  final List<PlayerId> playersAfter;

  /// When leading: the picker plays last to this trick.
  final bool isPickerLast;

  /// Trump neither played nor in this hand, highest first.
  final List<Card> outstandingTrump;

  /// This player's card that is the highest trump still unplayed, if any.
  final Card? bossTrump;

  /// Fail suits led to earlier tricks this hand.
  final List<Suit> ledSuits;

  /// Fail suits the picker has shown out of.
  final List<Suit> pickerVoidSuits;

  /// The card now taking the trick; null when leading.
  final PlayedCardDto? winning;

  /// Points already on the table.
  final int trickPoints;

  /// The legal cards that would take the trick as it stands.
  final List<Card> winningCards;

  /// No card still unseen can beat [winning].
  final bool isWinnerUnbeatable;

  /// Each other player's chance of being the hidden partner, while it is
  /// hidden (see `PartnerReader`); empty once revealed or with no partner.
  final List<PartnerEstimateDto> partnerEstimates;

  /// Fail suits a friend threw off when another fail suit was led, in the
  /// order thrown: a friend short in a suit may trump it.
  final List<Suit> friendThrowSuits;

  /// Players known to be out of trump: each failed to follow a trump lead.
  /// The trump still out are all held by the others.
  final List<PlayerId> trumpVoids;

  /// No one still to play can take the trick: either no card still out
  /// beats the winner, or the winner is a trump and everyone still to play
  /// is out of trump.
  final bool isWinnerSafe;

  /// The picker (or stealer) has shown out of trump.
  final bool isPickerOutOfTrump;

  /// Every other player not known to be a friend has shown out of trump.
  final bool areEnemiesOutOfTrump;

  /// This player has taken a trick this hand.
  final bool isTrickTaken;

  /// Card points this player's side has taken in tricks (this player and
  /// their friends), plus the picker's own bury.
  final int sidePoints;

  /// Card points everyone else has taken in tricks.
  final int enemyPoints;
}
