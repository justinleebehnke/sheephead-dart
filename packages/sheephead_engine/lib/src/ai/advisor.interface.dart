import '../player_view.dto.dart';
import 'advice.dto.dart';

abstract interface class IAdvisor {
  /// The recommended action for the decision [view] is facing, or null when
  /// there is nothing to decide.
  AdviceDto? advise(PlayerViewDto view);
}
