import '../../taken_trick.dto.dart';
import 'hand_so_far.dto.dart';
import 'imagined_deal.dto.dart';
import 'playout_score.dto.dart';

abstract interface class IPlayoutScorer {
  /// The hand as seat 0 would be paid for it.
  PlayoutScoreDto score(
    HandSoFarDto so,
    ImaginedDealDto deal,
    List<TakenTrickDto> tricks,
  );
}
