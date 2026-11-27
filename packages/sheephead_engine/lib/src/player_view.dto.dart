import 'card.dart';
import 'phase_view.dto.dart';
import 'player_id.dart';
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
    this.isIPartner = false,
    this.isIStealer = false,
    this.isIRobbed = false,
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
  final bool isIPartner;
  final bool isIStealer;
  final bool isIRobbed;
}
