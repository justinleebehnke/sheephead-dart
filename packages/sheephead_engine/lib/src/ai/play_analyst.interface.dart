import '../phase_view.dto.dart';
import '../player_view.dto.dart';
import 'play_situation.dto.dart';

abstract interface class IPlayAnalyst {
  PlaySituationDto analyze(PlayerViewDto view, TrickPlayPhaseViewDto phase);
}
