import '../../card.dart';
import '../../game_config.dart';
import '../../phase_view.dto.dart';
import '../../played_card.dto.dart';
import '../../player_view.dto.dart';
import '../../relative_seat.dart';
import '../../seated_player.dart';
import '../../taken_trick.dto.dart';
import 'hand_so_far.dto.dart';
import 'imagined_deal.dto.dart';
import 'imagined_view.interface.dart';

class ImaginedView implements IImaginedView {
  const ImaginedView(this._config);

  final GameConfig _config;

  @override
  PlayerViewDto of(
    int seat,
    HandSoFarDto so,
    ImaginedDealDto deal, {
    required List<Card> hand,
    required List<Card> legalCards,
    required List<PlayedCardDto> trick,
    required List<TakenTrickDto> history,
  }) {
    final count = so.players.length;
    final isPicker = seat == so.picker;
    return PlayerViewDto(
      id: so.players[seat],
      hand: hand,
      isMyTurnToAct: true,
      isDoublesHand: so.isDoubles,
      isIPicker: isPicker,
      isIGoingAlone: isPicker && so.isGoingAlone,
      isIPartnerCardBuried: isPicker && so.isPartnerCardBuried,
      isIPartner:
          !so.isStolen &&
          !so.isGoingAlone &&
          !isPicker &&
          (deal.hands[seat].contains(_config.partnerCard) ||
              so.partnerCardSeat == seat),
      isIStealer: so.isStolen && seat == so.declarer,
      isIRobbed: so.isStolen && isPicker,
      myBury: isPicker ? deal.bury : const [],
      opponents: [
        for (final relative in RelativeSeat.values)
          if ((seat + 1 + relative.index) % count case final other)
            SeatedPlayer(
              id: so.players[other],
              seat: relative,
              isPassed: false,
              isDealer: false,
              isPicker: other == so.picker,
              isGoingAlone: other == so.picker && so.isGoingAlone,
              isStealer: so.isStolen && other == so.declarer,
              isRobbed: so.isStolen && other == so.picker,
              isPartnerCardBuried: other == so.picker && so.isPartnerCardBuried,
            ),
      ],
      phase: TrickPlayPhaseViewDto(
        trick: trick,
        legalCards: legalCards,
        history: history,
      ),
    );
  }
}
