import '../../player_view.dto.dart';
import 'thought.interface.dart';

/// Thinks a card decision through by playing the hand out many ways.
abstract interface class IThinker {
  /// Null when there is nothing to think about: not this player's card to
  /// play, only one card (or several equal ones) to choose, or a Leaster.
  IThought? begin(PlayerViewDto view);
}
