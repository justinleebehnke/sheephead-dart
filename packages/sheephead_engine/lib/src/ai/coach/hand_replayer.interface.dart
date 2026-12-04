import '../../command.dto.dart';
import '../../game_config.dart';
import 'hand_replay.dto.dart';

/// Replays a stand-alone hand from its seed, the AI in every other seat
/// and the player's [moves] in theirs.
abstract interface class IHandReplayer {
  /// With [switchAt], the player's own moves are used only before that
  /// decision; from it on, the AI plays their seat.
  HandReplayDto replay(
    GameConfig config,
    int seed,
    int seat,
    List<CommandDto> moves, {
    int? switchAt,
  });
}
