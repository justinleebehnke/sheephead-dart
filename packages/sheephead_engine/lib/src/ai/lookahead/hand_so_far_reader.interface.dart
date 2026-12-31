import '../../player_view.dto.dart';
import 'hand_so_far.dto.dart';

abstract interface class IHandSoFarReader {
  /// Null outside trick play, and in a Leaster (nobody picked).
  HandSoFarDto? read(PlayerViewDto view);
}
