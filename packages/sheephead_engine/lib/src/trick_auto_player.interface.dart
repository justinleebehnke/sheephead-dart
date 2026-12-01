import 'event.dart';
import 'master_game_state.dart';

abstract interface class ITrickAutoPlayer {
  /// The next trick, played by the engine itself, when a trick has just been
  /// taken in [state] and the next one's outcome is certain; otherwise null.
  TrickAutoPlayedEvent? next(MasterGameState state);
}
