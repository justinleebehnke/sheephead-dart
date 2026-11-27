import 'event.dart';
import 'master_game_state.dart';

abstract interface class IEventReducer {
  /// Pure: the state that results from [event] happening in [state].
  MasterGameState apply(MasterGameState state, Event event);
}
