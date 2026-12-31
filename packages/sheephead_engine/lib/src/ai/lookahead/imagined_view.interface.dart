import '../../card.dart';
import '../../played_card.dto.dart';
import '../../player_view.dto.dart';
import '../../taken_trick.dto.dart';
import 'hand_so_far.dto.dart';
import 'imagined_deal.dto.dart';

abstract interface class IImaginedView {
  /// What the player in [seat] would see in [deal]: their own [hand] and
  /// the public play, never another's cards.
  PlayerViewDto of(
    int seat,
    HandSoFarDto so,
    ImaginedDealDto deal, {
    required List<Card> hand,
    required List<Card> legalCards,
    required List<PlayedCardDto> trick,
    required List<TakenTrickDto> history,
  });
}
