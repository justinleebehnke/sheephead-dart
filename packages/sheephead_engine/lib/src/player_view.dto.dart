import 'card.dart';
import 'partner_estimate.dto.dart';
import 'passed_hand.dto.dart';
import 'phase_view.dto.dart';
import 'player_id.dart';
import 'player_score.dart';
import 'revealed_cards.dto.dart';
import 'seated_player.dart';

class PlayerViewDto {
  const PlayerViewDto({
    required this.id,
    required this.hand,
    required this.opponents,
    required this.isMyTurnToAct,
    required this.phase,
    this.isDoublesHand = false,
    this.isCutCardDoubles = false,
    this.queuedDoublesHands = 0,
    this.isLeaster = false,
    this.isIDealer = false,
    this.isIPicker = false,
    this.isIGoingAlone = false,
    this.isIPartnerCardBuried = false,
    this.isIPartner = false,
    this.isIStealer = false,
    this.isIRobbed = false,
    this.partnerEstimates = const [],
    this.standings = const [],
    this.handsRemaining = 0,
    this.revealed,
    this.sittingOutId,
    this.isISittingOut = false,
    this.isCountingAidAllowed = false,
    this.myBury = const [],
    this.dealNumber = 0,
    this.passOuts = 0,
    this.passedHands = const [],
  });

  final PlayerId id;
  final List<Card> hand;

  final List<SeatedPlayer> opponents;

  final bool isMyTurnToAct;
  final PhaseViewDto phase;
  final bool isDoublesHand;

  /// The dealer's cut card started a round of doubles with this hand.
  final bool isCutCardDoubles;

  /// Doubles hands still to come after this one.
  final int queuedDoublesHands;

  /// Everyone passed: this hand is played as a Leaster.
  final bool isLeaster;
  final bool isIDealer;
  final bool isIPicker;
  final bool isIGoingAlone;

  /// This picker buried the partner card, announced: alone, not a chop.
  final bool isIPartnerCardBuried;
  final bool isIPartner;
  final bool isIStealer;
  final bool isIRobbed;

  /// Each other player's chance of being the picker's hidden partner, as
  /// this viewer can judge it. Empty unless the table shows partner odds and
  /// a partner is possible in the current trick play.
  final List<PartnerEstimateDto> partnerEstimates;

  /// Every player's running total so far this game.
  final List<PlayerScore> standings;

  /// Hands left in the game, the current one included. When doubles are
  /// played out, a doubles hand queued later can still add to it.
  final int handsRemaining;

  /// Every hand, the blind and the bury, face up. Only a spectator's view
  /// carries it; a player's never does.
  final RevealedCardsDto? revealed;

  /// The dealer sitting this hand out, at a table with one seat more than a
  /// hand needs; null when everyone plays. They are not among [opponents].
  final PlayerId? sittingOutId;

  /// The viewer deals and sits this hand out: they watch it face up (from
  /// the chair on their left, whose id this view carries) and never act.
  final bool isISittingOut;

  /// The table lets players switch on counting aids (card tracker, trump
  /// count, points this hand); each player chooses for themselves.
  final bool isCountingAidAllowed;

  /// The cards this player buried, once they have: only the picker who
  /// buried them, never a stealer (who never saw the blind).
  final List<Card> myBury;

  /// Which deal of the game this is, from 1: a hand everyone passed and its
  /// redeal are two. Names a finished hand to review.
  final int dealNumber;

  /// How many hands this game everyone passed.
  final int passOuts;

  /// Every hand passed earlier this game and then played, oldest first. The
  /// current hand is never among them: its cards are not all seen yet.
  final List<PassedHandDto> passedHands;
}
