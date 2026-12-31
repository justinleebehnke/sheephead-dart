import '../../card.dart';
import '../../taken_trick.dto.dart';
import 'hand_so_far.dto.dart';
import 'imagined_deal.dto.dart';

abstract interface class IHandPlayout {
  /// Every trick of the hand, those already taken included, had seat 0 now
  /// played [card] and the cards lain as in [deal].
  List<TakenTrickDto> play(HandSoFarDto so, ImaginedDealDto deal, Card card);
}
