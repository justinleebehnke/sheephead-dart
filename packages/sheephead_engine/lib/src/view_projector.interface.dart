import 'master_game_state.dart';
import 'player_id.dart';
import 'player_view.dto.dart';

abstract interface class IViewProjector {
  /// Pure: what [viewer] is allowed to see of [state], and nothing more.
  PlayerViewDto project(MasterGameState state, PlayerId viewer);
}
