import '../../player_view.dto.dart';
import 'blind_estimate.dto.dart';

abstract interface class IBlindEstimator {
  /// Estimates the blind for the player about to decide whether to pick.
  BlindEstimateDto estimate(PlayerViewDto view);
}
