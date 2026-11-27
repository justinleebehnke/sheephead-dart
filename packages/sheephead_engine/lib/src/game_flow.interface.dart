import 'event.dart';
import 'master_game_state.dart';

abstract interface class IGameFlow {
  /// The event the engine produces on its own from [state], or null when the
  /// game rests there until a command arrives.
  Event? next(MasterGameState state);
}
