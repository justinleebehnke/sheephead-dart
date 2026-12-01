import 'command.dto.dart';
import 'command_result.dto.dart';
import 'game_observer.interface.dart';
import 'player_id.dart';
import 'player_view.dto.dart';

abstract interface class IGameSession {
  void addObserver(IGameObserver observer);
  void removeObserver(IGameObserver observer);
  PlayerViewDto viewFor(PlayerId id);

  /// Everything at the table, face up, for someone watching who does not
  /// play. Never hand this to a player.
  PlayerViewDto spectatorView();
  CommandResultDto submit(CommandDto command);
}
