import 'hand_so_far.dto.dart';
import 'imagined_deal.dto.dart';

abstract interface class IDealImaginer {
  /// Deals the unseen cards at random in a way that fits everything played,
  /// or null when this attempt found none.
  ImaginedDealDto? imagine(HandSoFarDto so);
}
