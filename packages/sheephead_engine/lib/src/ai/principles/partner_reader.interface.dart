import '../../partner_estimate.dto.dart';
import '../../player_view.dto.dart';

abstract interface class IPartnerReader {
  /// Each other player's chance of being the hidden partner, judged only
  /// from what [view] shows. Empty when no partner is possible or the hand
  /// is not in trick play.
  List<PartnerEstimateDto> estimate(PlayerViewDto view);
}
