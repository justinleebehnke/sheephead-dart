import '../../command.dto.dart';
import '../../game_config.dart';
import 'hand_replay.dto.dart';

/// Looks back over a hand the player has finished for the decisions that
/// cost them most, in hindsight.
abstract interface class IHindsightCoach {
  List<CostlyMomentDto> costlyMoments(
    GameConfig config,
    int seed,
    int seat,
    List<CommandDto> moves,
  );
}
